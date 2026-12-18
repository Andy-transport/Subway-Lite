// SpeedometerView.swift — wired 2026-12-06 （确定的班次 batch).
// Entry: Settings → 通用 → 实时测速 (secondary page; the Settings
// home stays one screen and the toolbox entry was removed in
// 26A21). Icon: SetIconSpeedometer (user-supplied artwork,
// web/seticon-speedometer.b64).
//
// Native GPS speedometer （实时测速） for 轻地铁， modelled on the RailGo
// speed page layout (big km/h number + coordinate/altitude card) but
// implemented with CoreLocation directly.
//
// Why native instead of the RailGo H5 version: uni-h5's getLocation
// returns altitude as speed (verified 2026-12-06: stationary device
// showed 182 km/h = 50.6 m altitude × 3.6). CLLocation.speed is the
// real Doppler/GPS speed in m/s, -1 when invalid.
//
// iOS public API limits (do not fabricate):
// - Satellite count is NOT available. The card shows horizontal
//   accuracy (metres) instead — real data, and more useful.
// - CLLocation.speedAccuracy exists on iOS 14+; used to weight
//   the speed estimate (2026-12-07), not shown directly.

import SwiftUI
import CoreLocation

// MARK: - Store

final class SpeedometerStore: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var speedKmh: Double = 0
    @Published var latitude: Double?
    @Published var longitude: Double?
    @Published var altitude: Double?
    @Published var course: Double?          // degrees, nil when invalid
    @Published var horizontalAccuracy: Double?
    @Published var status: CLAuthorizationStatus = .notDetermined
    @Published var hasFix = false
    @Published var refreshing = false

    private let manager = CLLocationManager()
    // Kalman-style speed estimate (m/s) + its variance. Replaces
    // the old median-of-3 (2026-12-07 user report: steady
    // ~9-10 km/h displayed 13.34). Root cause was NOT a unit
    // error (CLLocation.speed m/s × 3.6 was already correct)
    // and NOT distance/time (never used): at low speed a
    // single GPS Doppler fix can err by ~1 m/s (= 3.6 km/h),
    // errors stay correlated for seconds, and a median of 3
    // barely smooths that. The old code also took the MAX of
    // the first two samples (sorted[count/2] with count == 2)
    // and fed 0 into the window whenever speed was invalid.
    private var estimateMs: Double?
    private var estimateVar: Double = 1
    private var lastEstimateTime: Date?
    private var lastValidSpeedTime: Date?
    private var lastFixTime: Date?
    private var fallbackAnchor: CLLocation?
    private var exceedStreak = 0          // consecutive outlier fixes, same sign
    private var exceedSign: Double = 0
    private var innovStreak = 0           // consecutive same-sign innovations (manoeuvre)
    private var innovSign: Double = 0
    // Stationary clamp (2026-12-07 follow-up: non-zero speed
    // shown while standing still). GPS Doppler jitter at rest
    // can report 0.8-1.5 m/s, above the 0.5 m/s display snap,
    // so rest is detected from position: displacement over a
    // >= 2.5 s window smaller than the horizontal accuracy while
    // Doppler speed is low. Hysteresis on exit (sustained
    // > 1.2 m/s or real displacement) so slow walking is not
    // zeroed by a single jittery fix either way.
    private var recentFixes: [CLLocation] = []
    private var stationary = false
    private var moveStreak = 0
    private var lowStreak = 0   // consecutive low-speed fixes (entry needs 3)
    private var ignoreFixesBefore: Date?  // set by refresh(): drop cached fixes
    private var refreshTimeout: DispatchWorkItem?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.distanceFilter = kCLDistanceFilterNone
        manager.activityType = .otherNavigation   // train/car use
        manager.pausesLocationUpdatesAutomatically = false
        status = manager.authorizationStatus
    }

    func start() {
        status = manager.authorizationStatus
        switch status {
        case .notDetermined:
            // Same one-shot prompt the app already spends at first
            // launch (requestFirstLaunchLocation); iOS only ever
            // shows it once per install, so this is a no-op after.
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.startUpdatingLocation()
        default:
            break   // denied/restricted: view shows the Settings hint
        }
    }

    func stop() {
        manager.stopUpdatingLocation()
        resetEstimate()
        refreshing = false
        refreshTimeout?.cancel()
    }

    /// Refresh button (2026-12-07): restart定位 from scratch —
    /// clear the speed estimate, drop cached fixes, and ask the
    /// system for a fresh one-shot fix on top of continuous
    /// updates.
    func refresh() {
        resetEstimate()
        speedKmh = 0
        hasFix = false
        ignoreFixesBefore = Date()
        manager.stopUpdatingLocation()
        status = manager.authorizationStatus
        switch status {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            refreshing = true
            manager.startUpdatingLocation()
            manager.requestLocation()
            refreshTimeout?.cancel()
            let timeout = DispatchWorkItem { [weak self] in self?.refreshing = false }
            refreshTimeout = timeout
            DispatchQueue.main.asyncAfter(deadline: .now() + 10, execute: timeout)
        default:
            refreshing = false   // denied/restricted: hint already shown
        }
    }

    private func resetEstimate() {
        estimateMs = nil
        estimateVar = 1
        lastEstimateTime = nil
        lastValidSpeedTime = nil
        lastFixTime = nil
        fallbackAnchor = nil
        exceedStreak = 0
        exceedSign = 0
        innovStreak = 0
        innovSign = 0
        recentFixes = []
        stationary = false
        moveStreak = 0
        lowStreak = 0
    }

    // MARK: CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        status = manager.authorizationStatus
        if status == .authorizedWhenInUse || status == .authorizedAlways {
            manager.startUpdatingLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        // Process every fix in order (the old code took only
        // .last, so batched delivery made the smoothing window
        // span an irregular, longer interval).
        for loc in locations {
            // Ignore stale/cached fixes and out-of-order delivery.
            guard abs(loc.timestamp.timeIntervalSinceNow) < 5 else { continue }
            if let cutoff = ignoreFixesBefore, loc.timestamp < cutoff { continue }
            if let last = lastFixTime, loc.timestamp <= last { continue }
            lastFixTime = loc.timestamp
            hasFix = true
            if refreshing {
                refreshing = false
                refreshTimeout?.cancel()
            }
            latitude = loc.coordinate.latitude
            longitude = loc.coordinate.longitude
            altitude = loc.verticalAccuracy >= 0 ? loc.altitude : nil
            horizontalAccuracy = loc.horizontalAccuracy >= 0 ? loc.horizontalAccuracy : nil
            course = loc.course >= 0 ? loc.course : nil

            // Stationary detection (see state comment above).
            recentFixes.append(loc)
            while recentFixes.count > 1,
                  loc.timestamp.timeIntervalSince(recentFixes[0].timestamp) > 4 {
                recentFixes.removeFirst()
            }
            let anchorFix = recentFixes[0]
            let span = loc.timestamp.timeIntervalSince(anchorFix.timestamp)
            let displacement = loc.distance(from: anchorFix)
            let hAcc = loc.horizontalAccuracy >= 0 ? loc.horizontalAccuracy : 10
            if stationary {
                moveStreak = loc.speed > 1.2 ? moveStreak + 1 : 0
                if loc.speed > 2.0 || moveStreak >= 2 || displacement > max(hAcc * 1.5, 10) {
                    stationary = false
                    moveStreak = 0
                    estimateMs = nil   // re-init from next measurement
                    lastEstimateTime = nil
                }
            } else {
                // Entry needs sustained low speed (3 fixes), so a
                // single dip while slow-walking cannot trigger it.
                lowStreak = loc.speed < 1.0 ? lowStreak + 1 : 0
                if span >= 2.5, displacement < max(hAcc, 5), lowStreak >= 3 {
                    stationary = true
                    lowStreak = 0
                }
            }
            if stationary {
                // Smooth decay to 0 instead of feeding jitter
                // measurements into the estimate.
                if let v = estimateMs, let last = lastEstimateTime {
                    let dt = max(loc.timestamp.timeIntervalSince(last), 0)
                    estimateMs = v * exp(-dt / 0.5)
                }
                lastEstimateTime = loc.timestamp
                if loc.speed >= 0 { lastValidSpeedTime = loc.timestamp }
                fallbackAnchor = loc
                publish()
                continue
            }

            if loc.speed >= 0 {
                // Primary: GPS Doppler speed (m/s), weighted by
                // the system's own speedAccuracy when present.
                let sigma = loc.speedAccuracy >= 0 ? max(loc.speedAccuracy, 0.2) : 0.8
                updateEstimate(measurement: loc.speed, sigma: sigma, at: loc.timestamp)
                lastValidSpeedTime = loc.timestamp
                fallbackAnchor = loc
            } else if let anchor = fallbackAnchor {
                // Fallback only while Doppler speed is invalid:
                // displacement over >= 2.5 s. Raw distance/time
                // is biased HIGH at low speed (position noise
                // only ever adds displacement), so subtract a
                // noise allowance and feed it with a large sigma
                // so it can only nudge the estimate.
                let dt = loc.timestamp.timeIntervalSince(anchor.timestamp)
                if dt >= 2.5 {
                    let hAcc = max(loc.horizontalAccuracy, anchor.horizontalAccuracy)
                    if hAcc >= 0 && hAcc <= 30 {
                        let d = loc.distance(from: anchor)
                        let corrected = sqrt(max(d * d - 2 * hAcc * hAcc, 0))
                        let sigma = max(sqrt(2) * hAcc / dt, 0.8)
                        updateEstimate(measurement: corrected / dt, sigma: sigma, at: loc.timestamp)
                        lastValidSpeedTime = loc.timestamp
                    }
                    fallbackAnchor = loc
                }
            } else {
                fallbackAnchor = loc
            }

            // No usable speed for a while: fall back to 0 rather
            // than freezing on a stale number. (Invalid fixes
            // are never fed in as 0 — that was an old jitter bug.)
            if let lastValid = lastValidSpeedTime,
               loc.timestamp.timeIntervalSince(lastValid) > 6 {
                estimateMs = nil
                lastEstimateTime = nil
                speedKmh = 0
            }
        }
    }

    /// One Kalman update. Gain adapts to speedAccuracy: accurate
    /// fixes move the estimate quickly, noisy ones are smoothed
    /// over several seconds. A single wild fix is clamped; two
    /// in a row in the same direction are treated as a real
    /// acceleration/braking and trusted.
    private func updateEstimate(measurement z: Double, sigma: Double, at t: Date) {
        guard let v = estimateMs, let last = lastEstimateTime,
              t.timeIntervalSince(last) <= 5 else {
            estimateMs = z
            estimateVar = max(sigma * sigma, 0.04)
            lastEstimateTime = t
            exceedStreak = 0
            innovStreak = 0
            publish()
            return
        }
        let dt = max(t.timeIntervalSince(last), 0.01)
        // Process noise: allow ~0.5 m/s² of unmodelled accel
        // (tuned by simulation: steady-noise smoothing vs
        // ~2 km/h max lag under 1 m/s² acceleration).
        var p = estimateVar + pow(0.5 * dt, 2)
        let r = sigma * sigma
        var innovation = z - v
        let bound = 2 * sqrt(p + r)
        // Lag fix (2026-12-07): sustained same-sign innovation
        // means real acceleration/braking, not noise — inflate
        // the variance so the gain rises and the display keeps
        // up. Simulated accel lag 2.2 -> 1.2 km/h with steady
        // noise unchanged.
        if abs(innovation) > 0.6 * sigma {
            let sign: Double = innovation > 0 ? 1 : -1
            innovStreak = (sign == innovSign) ? innovStreak + 1 : 1
            innovSign = sign
            if innovStreak >= 2 { p *= 3 }
        } else {
            innovStreak = 0
        }
        if abs(innovation) > bound {
            let sign: Double = innovation > 0 ? 1 : -1
            exceedStreak = (sign == exceedSign) ? exceedStreak + 1 : 1
            exceedSign = sign
            if exceedStreak >= 2 {
                p *= 4   // sustained: real manoeuvre, trust it
                exceedStreak = 0
            } else {
                innovation = sign * bound   // lone spike: clamp
            }
        } else {
            exceedStreak = 0
        }
        let gain = p / (p + r)
        estimateMs = max(v + gain * innovation, 0)
        estimateVar = (1 - gain) * p
        lastEstimateTime = t
        publish()
    }

    private func publish() {
        guard let v = estimateMs else { speedKmh = 0; return }
        // Stationary snap: below ~1.8 km/h treat as stopped so
        // the number does not jitter at a platform.
        speedKmh = v < 0.5 ? 0 : v * 3.6
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Keep last values; the view shows "no fix yet" until hasFix.
        if refreshing {
            refreshing = false
            refreshTimeout?.cancel()
        }
    }

    /// Accuracy level like RailGo's 低/中/高， driven by real
    /// accuracy: 0 = high, 1 = medium, 2 = low.
    var accuracyLevel: Int? {
        guard let acc = horizontalAccuracy else { return nil }
        if acc <= 10 { return 0 }
        if acc <= 30 { return 1 }
        return 2
    }
}

// MARK: - View (strings via SettingsStrings speed.*)

struct SpeedometerView: View {
    @EnvironmentObject var store: SettingsStore
    @StateObject private var speed = SpeedometerStore()

    private var accuracyText: String? {
        switch speed.accuracyLevel {
        case 0: return store.t("speed.accHigh")
        case 1: return store.t("speed.accMid")
        case 2: return store.t("speed.accLow")
        default: return nil
        }
    }

    private var hemisphereText: String? {
        guard let lat = speed.latitude, let lng = speed.longitude else { return nil }
        let ns = store.t(lat >= 0 ? "speed.north" : "speed.south")
        let ew = store.t(lng >= 0 ? "speed.east" : "speed.west")
        return "\(ns) \(ew)"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Big speed card
                VStack(spacing: 4) {
                    HStack {
                        Spacer()
                        if let label = accuracyText {
                            Text(label)
                                .font(.caption.bold())
                                .padding(.horizontal, 8).padding(.vertical, 4)
                                .background(Circle().fill(Color.blue))
                                .foregroundColor(.white)
                        }
                    }
                    Text(String(format: "%.2f", speed.speedKmh))
                        .font(.system(size: 72, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text("km/h").foregroundColor(.secondary)
                    Text(store.t("speed.yours")).font(.footnote).foregroundColor(.secondary)
                }
                .padding()
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(.secondarySystemBackground)))

                // Detail card. NOTE: no 卫星数 row — iOS cannot provide
                // it. 定位精度 (horizontalAccuracy) replaces it.
                VStack(spacing: 12) {
                    HStack {
                        cell(store.t("speed.lng"), speed.longitude.map { String(format: "%.6f", $0) })
                        cell(store.t("speed.lat"), speed.latitude.map { String(format: "%.6f", $0) })
                        cell(store.t("speed.alt"), speed.altitude.map { String(format: "%.1fm", $0) })
                    }
                    HStack {
                        cell(store.t("speed.hemisphere"), hemisphereText)
                        cell(store.t("speed.accuracy"), speed.horizontalAccuracy.map { String(format: "%.0fm", $0) })
                        cell(store.t("speed.method"), store.t("speed.methodValue"))
                    }
                }
                .padding()
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(.secondarySystemBackground)))

                if speed.status == .denied || speed.status == .restricted {
                    Text(store.t("loc.perm"))   // existing string: go enable in Settings
                        .font(.footnote).foregroundColor(.secondary)
                } else if !speed.hasFix {
                    Text(store.t("speed.locating")).font(.footnote).foregroundColor(.secondary)
                }
            }
            .padding()
        }
        .navigationTitle(store.t("speed.title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                // Refresh (2026-12-07): icon-only glass circle,
                // same pattern as the flow/notice refresh buttons.
                Button(action: { speed.refresh() }) {
                    if speed.refreshing {
                        ProgressView()
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.body.weight(.semibold))
                    }
                }
                .disabled(speed.refreshing)
                .accessibilityLabel(store.t("flow.refresh"))
            }
        }
        .onAppear { speed.start() }
        .onDisappear { speed.stop() }   // stop on leave: battery
        .padContentColumn(background: Color(uiColor: .systemBackground))
    }

    private func cell(_ title: String, _ value: String?) -> some View {
        VStack(spacing: 4) {
            Text(title).font(.subheadline.bold())
            Text(value ?? "—").font(.body).monospacedDigit()
        }
        .frame(maxWidth: .infinity)
    }
}
