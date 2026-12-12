import SwiftUI
import CoreLocation

// 轻地铁 / Subway Pulse — watchOS companion (user 2026-12-09
// 「加入」Watch 版). Single-target SwiftUI watch app embedded
// by build.sh at Subway Tools.app/Watch/ (step 2e).
//
// Data: the SAME offline subset the first/last-train widget
// uses — build.sh copies web/timetable/*.json + the generated
// timetable/index.json and web/latlng/*.json into this bundle,
// and WidgetData.swift (app/LiveActivity/, Foundation-only) is
// compiled in unchanged, so first/last times, Beijing full-day
// departures and Shanghai headways answer identically to the
// widget. No network, no fabricated times: mid-service next
// trains outside Beijing are the first-train + headway grid
// estimate, labelled 预估 exactly like the widget.
//
// State is watch-local: current city (watch.city), favorites
// (watch.favorites, "city|station"). The iPhone app's city /
// widget-station pick does NOT sync here yet — App Group
// containers are per-device and WatchConnectivity is not wired
// on the iPhone side; the App Group suite is still read as a
// best-effort seed (it is empty on the watch in practice) and
// the defaults match the widget's （北京 / 安贞门）.

// MARK: - Next-train estimate (mirror of FirstLastTrainWidget)
//
// WidgetData.fullNextEstimate returns NextTrainEstimate, whose
// type + grid estimator live in FirstLastTrainWidget.swift —
// that file imports WidgetKit and cannot compile for watchOS,
// so the type and estimator are mirrored here verbatim.

enum NextTrainKind {
    case beforeFirst // next departure is the real first train
    case estimated   // grid estimate between first and last
    case scheduled   // real departure from the full-day table (Beijing)
    case lastTrain   // next departure is the real last train
    case passed      // last train already gone
}

struct NextTrainEstimate {
    let kind: NextTrainKind
    /// "HH:MM" of the relevant departure (first / next / last).
    let timeText: String
    /// Minutes until that departure (0 when passed).
    let waitMinutes: Int
    /// Service-day minute of the departure, for picking the
    /// soonest across directions.
    let serviceMinute: Double
    /// 区间车 (full-table data only).
    var isShort: Bool = false
}

private func minutes(of text: String?) -> Int? {
    guard let text else { return nil }
    let parts = text.split(separator: ":").compactMap { Int($0) }
    guard parts.count == 2 else { return nil }
    return parts[0] * 60 + parts[1]
}

/// Mirror of the web nextTrains() single-next logic: last
/// before first means cross-midnight (+1440); after midnight
/// still counts as yesterday's service day while within it.
func nextTrainEstimate(first: String?, last: String?, at date: Date,
                       headwayAt: ((Double) -> Double)? = nil) -> NextTrainEstimate? {
    guard let f0 = minutes(of: first), let l0 = minutes(of: last) else { return nil }
    let f = Double(f0)
    let L = Double(l0 < f0 ? l0 + 1440 : l0)
    let cal = Calendar.current
    let nowM = Double(cal.component(.hour, from: date) * 60 + cal.component(.minute, from: date))
        + Double(cal.component(.second, from: date)) / 60
    var svc = nowM
    if svc < f && svc + 1440 <= L { svc += 1440 }
    func fmt(_ m: Double) -> String {
        let t = ((Int(m.rounded()) % 1440) + 1440) % 1440
        return String(format: "%02d:%02d", t / 60, t % 60)
    }
    if svc < f {
        return NextTrainEstimate(kind: .beforeFirst, timeText: fmt(f),
                                 waitMinutes: Int(ceil(f - svc)), serviceMinute: f)
    }
    if svc > L {
        return NextTrainEstimate(kind: .passed, timeText: fmt(L),
                                 waitMinutes: 0, serviceMinute: L)
    }
    var t = f
    var steps = 0
    while t < svc && steps < 4000 {
        t += max(0.5, headwayAt?(t) ?? 6.0); steps += 1
    }
    if t <= L {
        return NextTrainEstimate(kind: t == L ? .lastTrain : .estimated, timeText: fmt(t),
                                 waitMinutes: max(0, Int(ceil(t - svc))), serviceMinute: t)
    }
    return NextTrainEstimate(kind: .lastTrain, timeText: fmt(L),
                             waitMinutes: max(0, Int(ceil(L - svc))), serviceMinute: L)
}

/// Best next departure for one direction: Beijing full-day
/// table first, else the grid estimate (Shanghai headways via
/// WidgetData.shHeadwayAt), with the effective (extended) last.
func watchNextEstimate(city: String, station: String, line: String,
                       dir: WidgetData.DirEntry, at date: Date) -> NextTrainEstimate? {
    if let full = WidgetData.fullNextEstimate(city: city, station: station,
                                              line: line, dir: dir.dir, at: date) {
        return full
    }
    let last = WidgetData.effectiveLast(city: city, line: line, station: station,
                                        dir: dir.dir, standard: dir.last, at: date)
    return nextTrainEstimate(first: dir.first, last: last, at: date,
                             headwayAt: WidgetData.shHeadwayAt(city: city, line: line,
                                                                station: station,
                                                                dir: dir.dir, at: date))
}

// MARK: - Store

final class WatchStore: ObservableObject {
    @Published var city: String {
        didSet { UserDefaults.standard.set(city, forKey: "watch.city") }
    }
    @Published var favorites: [String] {
        didSet { UserDefaults.standard.set(favorites, forKey: "watch.favorites") }
    }

    init() {
        let saved = UserDefaults.standard.string(forKey: "watch.city")
        city = (saved.flatMap { WidgetData.cityOrder.contains($0) ? $0 : nil }) ?? "bj"
        favorites = UserDefaults.standard.stringArray(forKey: "watch.favorites") ?? []
    }

    func isFavorite(city: String, station: String) -> Bool {
        favorites.contains("\(city)|\(station)")
    }

    func toggleFavorite(city: String, station: String) {
        let key = "\(city)|\(station)"
        if let i = favorites.firstIndex(of: key) {
            favorites.remove(at: i)
        } else {
            favorites.append(key)
        }
    }

    var favoritePairs: [(city: String, station: String)] {
        favorites.compactMap { key in
            let parts = key.split(separator: "|", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { return nil }
            return (parts[0], parts[1])
        }
    }
}

// MARK: - Location (nearby stations)

final class WatchLocation: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var location: CLLocation?
    @Published var denied = false
    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func request() {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            denied = true
        default:
            manager.requestLocation()
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            denied = false
            manager.requestLocation()
        case .denied, .restricted:
            denied = true
        default:
            break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        location = locations.last
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Keep the last fix / empty state; the view shows 定位中.
    }
}

/// Nearest stations of one city from the bundled
/// latlng/latlng-<city>.json (WGS-84, same files the app
/// bundles for Siri nearest-station).
func nearbyStations(city: String, from location: CLLocation,
                    limit: Int = 6) -> [(station: String, meters: Double)] {
    guard let url = Bundle.main.url(forResource: "latlng-\(city)",
                                    withExtension: "json", subdirectory: "latlng"),
          let data = try? Data(contentsOf: url),
          let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    else { return [] }
    var out: [(station: String, meters: Double)] = []
    for (station, raw) in root {
        guard let pair = raw as? [NSNumber], pair.count >= 2 else { continue }
        let coord = CLLocation(latitude: pair[0].doubleValue,
                               longitude: pair[1].doubleValue)
        out.append((station, location.distance(from: coord)))
    }
    return Array(out.sorted { $0.meters < $1.meters }.prefix(limit))
}

// MARK: - Views

private extension Color {
    init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        guard s.count == 6 else { self = .gray; return }
        self = Color(red: Double((v >> 16) & 0xFF) / 255,
                     green: Double((v >> 8) & 0xFF) / 255,
                     blue: Double(v & 0xFF) / 255)
    }
}

struct WatchRootView: View {
    @StateObject private var store = WatchStore()
    @StateObject private var location = WatchLocation()

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        CityPickerView(store: store)
                    } label: {
                        HStack {
                            Image(systemName: "building.2")
                            Text(WidgetData.cityName(store.city))
                            Spacer()
                            Text("切换城市").foregroundStyle(.secondary)
                        }
                    }
                }
                Section("车站") {
                    NavigationLink {
                        NearbyView(store: store, location: location)
                    } label: {
                        Label("附近车站", systemImage: "location")
                    }
                    NavigationLink {
                        StationListView(store: store, city: store.city)
                    } label: {
                        Label("全部车站", systemImage: "tram.fill")
                    }
                }
                if !store.favoritePairs.isEmpty {
                    Section("收藏") {
                        ForEach(store.favoritePairs, id: \.station) { pair in
                            NavigationLink {
                                StationDetailView(store: store, city: pair.city,
                                                  station: pair.station)
                            } label: {
                                VStack(alignment: .leading) {
                                    Text(pair.station)
                                    Text(WidgetData.cityName(pair.city))
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("轻地铁")
        }
    }
}

struct CityPickerView: View {
    @ObservedObject var store: WatchStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List(WidgetData.cityOrder, id: \.self) { key in
            Button {
                store.city = key
                dismiss()
            } label: {
                HStack {
                    Text(WidgetData.cityName(key))
                    Spacer()
                    if key == store.city {
                        Image(systemName: "checkmark").foregroundStyle(.tint)
                    }
                }
            }
        }
        .navigationTitle("切换城市")
    }
}

struct StationListView: View {
    @ObservedObject var store: WatchStore
    let city: String

    var body: some View {
        List(WidgetData.allStations().filter { $0.city == city },
             id: \.station) { item in
            NavigationLink {
                StationDetailView(store: store, city: city, station: item.station)
            } label: {
                Text(item.station)
            }
        }
        .navigationTitle(WidgetData.cityName(city))
    }
}

struct NearbyView: View {
    @ObservedObject var store: WatchStore
    @ObservedObject var location: WatchLocation

    var body: some View {
        List {
            if location.denied {
                Text("定位未开启，请在手表设置中允许轻地铁定位。")
                    .font(.footnote).foregroundStyle(.secondary)
            } else if let fix = location.location {
                let near = nearbyStations(city: store.city, from: fix)
                if near.isEmpty {
                    Text("暂无附近车站数据").foregroundStyle(.secondary)
                } else {
                    ForEach(near, id: \.station) { item in
                        NavigationLink {
                            StationDetailView(store: store, city: store.city,
                                              station: item.station)
                        } label: {
                            HStack {
                                Text(item.station)
                                Spacer()
                                Text(item.meters < 1000
                                     ? "\(Int(item.meters.rounded())) m"
                                     : String(format: "%.1f km", item.meters / 1000))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            } else {
                HStack {
                    ProgressView()
                    Text("定位中…").foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("附近车站")
        .onAppear { location.request() }
    }
}

struct StationDetailView: View {
    @ObservedObject var store: WatchStore
    let city: String
    let station: String

    var body: some View {
        // Recompute every 30 s so the countdown stays honest
        // while the page is open.
        TimelineView(.periodic(from: .now, by: 30)) { context in
            List {
                Section {
                    Button {
                        store.toggleFavorite(city: city, station: station)
                    } label: {
                        Label(store.isFavorite(city: city, station: station)
                              ? "已收藏" : "收藏车站",
                              systemImage: store.isFavorite(city: city, station: station)
                              ? "star.fill" : "star")
                    }
                }
                let lines = WidgetData.lines(city: city, station: station)
                if lines.isEmpty {
                    Text("暂无时刻表数据").foregroundStyle(.secondary)
                } else {
                    ForEach(lines, id: \.key) { line in
                        Section {
                            ForEach(line.dirs, id: \.dir) { dir in
                                DirRow(city: city, station: station,
                                       line: line, dir: dir, now: context.date)
                            }
                        } header: {
                            HStack(spacing: 6) {
                                Circle().fill(Color(hex: line.colorHex))
                                    .frame(width: 10, height: 10)
                                Text(line.name)
                            }
                        }
                    }
                }
            }
            .navigationTitle(station)
        }
    }
}

struct DirRow: View {
    let city: String
    let station: String
    let line: WidgetData.LineTimes
    let dir: WidgetData.DirEntry
    let now: Date

    var body: some View {
        let estimate = watchNextEstimate(city: city, station: station,
                                         line: line.key, dir: dir, at: now)
        let last = WidgetData.effectiveLast(city: city, line: line.key,
                                            station: station, dir: dir.dir,
                                            standard: dir.last, at: now)
        VStack(alignment: .leading, spacing: 2) {
            Text("开往\(dir.dir)").font(.headline)
            Text("首 \(dir.first ?? "—") · 末 \(last ?? "—")")
                .font(.caption).foregroundStyle(.secondary)
            if let estimate {
                Text(nextText(estimate))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(estimate.kind == .passed ? .secondary : .primary)
            }
        }
    }

    private func nextText(_ e: NextTrainEstimate) -> String {
        switch e.kind {
        case .passed:
            return "末班车已过"
        case .beforeFirst:
            return "首班 \(e.timeText) · 还有 \(e.waitMinutes) 分钟"
        case .lastTrain:
            return "末班 \(e.timeText) · 还有 \(e.waitMinutes) 分钟"
        case .scheduled:
            return "下一班 \(e.timeText) · 还有 \(e.waitMinutes) 分钟"
                + (e.isShort ? " · 区间车" : "")
        case .estimated:
            return "下一班约 \(e.timeText) · 约 \(e.waitMinutes) 分钟（预估）"
        }
    }
}

@main
struct SubwayPulseWatchApp: App {
    var body: some Scene {
        WindowGroup {
            WatchRootView()
        }
    }
}
