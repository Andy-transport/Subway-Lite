import UIKit
import SwiftUI
import MapKit
import CoreLocation
import Combine

// MARK: - Native real map page (车站地图 tab -> SwiftUI MapKit)
//
// The 车站地图 tab shows the current city's network on a real
// MapKit map: one polyline per line in the line's own colour,
// a dot per station (bigger for interchanges), the user's blue
// dot when location is already authorised. Data is the same
// bundled set the native Transfer/Search pages use — station
// lat/lng merged in TransferDataLoader (latlng/latlng-<city>.json),
// line order/colours from routes.json — loaded through
// NativeCityDataCache, no new parsing.
//
// Tapping a station opens a bottom card (station name + line
// badges + first/last summary per direction) with 设为出发站 /
// 设为到达站 buttons. The buttons run the same endpoint chain as
// the line-map station card: the web endpoint is set, then the
// transfer tab opens and the native Transfer store pulls it back
// (presentNativeTransfer webInitiated pull) — see RealMapHosting.
//
// iOS 17+ uses the SwiftUI Map content API; iOS 16 falls back to
// an MKMapView representable (deployment target stays 16.0).

// MARK: - Coordinate conversion for display (WGS-84 -> GCJ-02)
//
// The bundled station lat/lng are WGS-84 (Wikidata/OSM sourced;
// e.g. 东四十条 39.932287,116.428007 matches Wikidata P625),
// while Apple Maps tiles in mainland China are GCJ-02 shifted.
// Plotting WGS-84 directly puts every station ~500 m southwest
// of its real spot on the basemap, so display coordinates are
// converted here — display only: data files and every other
// page's coordinates stay untouched. The user blue dot comes
// from the system (already aligned with the basemap) and is
// NOT converted. Standard WGS-84 -> GCJ-02 algorithm; coords
// outside China pass through unchanged.

func realMapDisplayCoord(lat: Double, lng: Double) -> CLLocationCoordinate2D {
    func outOfChina(_ lat: Double, _ lng: Double) -> Bool {
        !(lng >= 72.004 && lng <= 137.8347 && lat >= 0.8293 && lat <= 55.8271)
    }
    func transformLat(_ x: Double, _ y: Double) -> Double {
        var ret = -100.0 + 2.0 * x + 3.0 * y + 0.2 * y * y + 0.1 * x * y + 0.2 * sqrt(abs(x))
        ret += (20.0 * sin(6.0 * x * .pi) + 20.0 * sin(2.0 * x * .pi)) * 2.0 / 3.0
        ret += (20.0 * sin(y * .pi) + 40.0 * sin(y / 3.0 * .pi)) * 2.0 / 3.0
        ret += (160.0 * sin(y / 12.0 * .pi) + 320.0 * sin(y * .pi / 30.0)) * 2.0 / 3.0
        return ret
    }
    func transformLng(_ x: Double, _ y: Double) -> Double {
        var ret = 300.0 + x + 2.0 * y + 0.1 * x * x + 0.1 * x * y + 0.1 * sqrt(abs(x))
        ret += (20.0 * sin(6.0 * x * .pi) + 20.0 * sin(2.0 * x * .pi)) * 2.0 / 3.0
        ret += (20.0 * sin(x * .pi) + 40.0 * sin(x / 3.0 * .pi)) * 2.0 / 3.0
        ret += (150.0 * sin(x / 12.0 * .pi) + 300.0 * sin(x / 30.0 * .pi)) * 2.0 / 3.0
        return ret
    }
    if outOfChina(lat, lng) {
        return CLLocationCoordinate2D(latitude: lat, longitude: lng)
    }
    let a = 6378245.0
    let ee = 0.00669342162296594323
    var dLat = transformLat(lng - 105.0, lat - 35.0)
    var dLng = transformLng(lng - 105.0, lat - 35.0)
    let radLat = lat / 180.0 * .pi
    var magic = sin(radLat)
    magic = 1 - ee * magic * magic
    let sqrtMagic = sqrt(magic)
    dLat = (dLat * 180.0) / ((a * (1 - ee)) / (magic * sqrtMagic) * .pi)
    dLng = (dLng * 180.0) / (a / sqrtMagic * cos(radLat) * .pi)
    return CLLocationCoordinate2D(latitude: lat + dLat, longitude: lng + dLng)
}

/// Inverse of realMapDisplayCoord, for device fixes: CoreLocation
/// returns GCJ-02-shifted coordinates in mainland China, while the
/// bundled station lat/lng are WGS-84 — distance math (nearby
/// stations, Siri nearest station) must convert the fix back to
/// WGS-84 first or every distance is off by the local GCJ shift
/// (~300–600 m). Fixed-point iteration on the forward transform;
/// three rounds land within a metre. Out-of-China coords pass
/// through (the forward transform is the identity there).
func deviceCoordToWGS84(lat: Double, lng: Double) -> (lat: Double, lng: Double) {
    var wLat = lat, wLng = lng
    for _ in 0..<3 {
        let g = realMapDisplayCoord(lat: wLat, lng: wLng)
        wLat -= g.latitude - lat
        wLng -= g.longitude - lng
    }
    return (wLat, wLng)
}

// Zoom gates for the station dots / name labels (latitude span,
// degrees). At the full-city framing the padded span runs
// ~0.32–1.39° across the 29 cities (洛阳 0.14° and 石家庄 0.22°
// are the small-network exceptions), and hundreds of dots merge
// into one blob — so the city view shows lines only. Dots appear
// once the user zooms to district level (span < 0.3°, ≈33 km
// tall); name labels need the tighter zoom they already had
// (span < 0.16°). The selected station's dot always shows, so
// the user can still find the station whose card is open.
let realMapPinSpanThreshold: CLLocationDegrees = 0.3
let realMapLabelSpanThreshold: CLLocationDegrees = 0.16

/// Tap-to-select tolerance for the real map, in metres: the web
/// line map's mapTapAt accepts the nearest station within
/// 26 screen px; mirror that here by converting 26 pt of the
/// visible latitude span to metres, with a 120 m floor so a
/// deeply zoomed-in tap stays forgiving.
func realMapTapThresholdMeters(spanLatitudeDelta: CLLocationDegrees,
                               viewHeight: CGFloat) -> CLLocationDistance {
    let metersPerPoint = spanLatitudeDelta * 111_320 / max(Double(viewHeight), 1)
    return max(120, 26 * metersPerPoint)
}

protocol RealMapBridge: AnyObject {
    var realMapCurrentCity: String { get }
    var realMapSettingsStore: SettingsStore? { get }
    /// The route currently marked on the line-map page
    /// (active trip first, then the picked/selected route —
    /// the same state the web trace draws).
    var realMapRoute: RouteOption? { get }
    /// This map was entered by jumping from the route detail
    /// （地图 button, mapJumpMode on) rather than manually via
    /// the map tab. In that state the top-right 取消 button
    /// is a way BACK to the detail page, not a route/trip
    /// cancel (user 2026-12-13: 「点击地图点取消回不到原
    /// 页面」 — it only cleared the trace and stayed here).
    var realMapJumpFromDetail: Bool { get }
    /// Leave the jump and land back on the route detail
    /// (same exit as the shell's top-left X).
    func realMapExitJumpToDetail()
    /// Set one transfer endpoint (web state, like the map card)
    /// and switch to the transfer tab.
    func realMapSetEndpoint(isFrom: Bool, stationName: String)
    /// The traced route appeared / disappeared on the real map
    /// (syncRoute / cancelRoute). The shell uses this to dedupe
    /// its trip-cancel button against the map's own top-right
    /// 取消 button (user 2026-12-06: 「按钮重复了」).
    func realMapRouteDidChange()
    /// A trip is running (its route is the traced one) and
    /// ending it — the map's 取消 button must end the trip
    /// (and its Live Activity / 灵动岛), not just hide the
    /// trace (user 2026-12-08: 退出行程，取消灵动岛).
    var realMapTripActive: Bool { get }
    func realMapEndTrip()
}

final class RealMapStore: ObservableObject {
    weak var bridge: RealMapBridge?

    private(set) var engine: TransferEngine?
    @Published var dataReady = false
    @Published var dataVersion = 0
    private var loadGeneration = 0

    @Published var city: String = "bj"
    /// 建设地图 overlay (2026-12-12, user): Beijing + the
    /// 建设图检索 switch on + 建设地图 picked — the MapKit
    /// （高德） basemap also draws 22号线/京雄快线 (solid, like
    /// operating lines — user 2026-12-12) and their stations.
    /// Plain 地图 never shows them.
    @Published var planOverlay = false
    private var loadedPlanOverlay = false
    /// Tapped station (card open); nil = no card.
    @Published var selected: String?
    /// Route marked on the line-map page, mirrored here so
    /// the real map traces it too (user 2026-12-04: 「地图
    /// 也能显示路线」). Same state as the web trace:
    /// active trip > selected route; nil clears the trace.
    @Published var route: RouteOption? {
        didSet { bridge?.realMapRouteDidChange() }
    }
    @Published var routeVersion = 0
    /// 快速定位 (user 2026-12-13: 切换为地图模式时快速定位
    /// 失效): shell locate button centres the real map here.
    @Published var centerVersion = 0
    private(set) var centerCoord: CLLocationCoordinate2D?
    @Published var fitVersion = 0
    func centerOnUser(lat: Double, lng: Double) {
        centerCoord = CLLocationCoordinate2D(latitude: lat, longitude: lng)
        centerVersion += 1
    }
    func requestFitCity() { fitVersion += 1 }
    /// The route the user cancelled on this map (top-right
    /// 取消 button, user 2026-12-05): syncRoute keeps that
    /// exact route hidden until the shell's route changes —
    /// a newly planned route shows again. Display-only for a
    /// merely selected route; while a trip is running the
    /// same button ends the trip instead (user 2026-12-08:
    /// 退出行程，取消灵动岛) — the shell's own trip-cancel
    /// button is hidden on this page, so this was the one
    /// 取消 that left the Live Activity up. Exception: when
    /// the map was jumped to from the route detail, 取消
    /// returns to that detail page and neither dismisses the
    /// route nor ends the trip (user 2026-12-13: 「点击地图
    /// 点取消回不到原页面」).
    private var dismissedRoute: RouteOption?

    func cancelRoute() {
        guard let r = route else { return }
        if bridge?.realMapJumpFromDetail == true {
            bridge?.realMapExitJumpToDetail()
            return
        }
        if bridge?.realMapTripActive == true {
            bridge?.realMapEndTrip()
            route = nil
            routeVersion += 1
            return
        }
        dismissedRoute = r
        route = nil
        routeVersion += 1
    }

    func syncRoute() {
        var r = bridge?.realMapRoute
        if let d = dismissedRoute {
            if r == d {
                r = nil
            } else {
                dismissedRoute = nil
            }
        }
        if r != route {
            route = r
            routeVersion += 1
        }
    }

    func t(_ key: String, _ vars: [String: String] = [:]) -> String {
        if let e = engine { return e.t(key, vars) }
        let lang = bridge?.realMapSettingsStore?.effectiveLanguage ?? .zhHans
        return SettingsStrings.t(key, lang: lang, vars: vars)
    }

    // MARK: Shell sync

    func syncFromShell() {
        guard let bridge = bridge else { return }
        syncRoute()
        let c = bridge.realMapCurrentCity
        let d = UserDefaults.standard
        planOverlay = c == "bj" && d.bool(forKey: "metro-map-plangeo")
            && ((d.object(forKey: "metro-plan-search") as? Bool) ?? false)
        if c != city || engine == nil || planOverlay != loadedPlanOverlay {
            city = c
            selected = nil
            loadCity(c)
        } else {
            syncEngineLang()
        }
    }

    func syncEngineLang() {
        guard let e = engine, let ss = bridge?.realMapSettingsStore else { return }
        let lang = ss.effectiveLanguage
        if e.lang != lang {
            e.lang = lang
            dataVersion += 1
        }
    }

    private func loadCity(_ c: String) {
        dataReady = false
        loadGeneration += 1
        let gen = loadGeneration
        NativeCityDataCache.shared.load(c) { [weak self] data in
            guard let self = self, gen == self.loadGeneration else { return }
            if let data = data {
                let lang = self.bridge?.realMapSettingsStore?.effectiveLanguage ?? .zhHans
                self.loadedPlanOverlay = self.planOverlay
                if self.planOverlay {
                    // Augmented copy carries 22号线/京雄快线;
                    // give their stations real coordinates so
                    // the lines/pins plot on the basemap.
                    let aug = BjPlanData.augmented(data)
                    for (name, coord) in BjPlanData.geoCoords {
                        if var st = aug.stationByName[name] {
                            st.lat = coord.0; st.lng = coord.1
                            aug.stationByName[name] = st
                            if let i = aug.stations.firstIndex(where: { $0.n == name }) {
                                aug.stations[i] = st
                            }
                        }
                    }
                    if var st = aug.stationByName["运河商务区"],
                       let op = data.stationByName["通州北关"] {
                        st.lat = op.lat; st.lng = op.lng
                        aug.stationByName["运河商务区"] = st
                        if let i = aug.stations.firstIndex(where: { $0.n == "运河商务区" }) {
                            aug.stations[i] = st
                        }
                    }
                    self.engine = TransferEngine(data: aug, lang: lang)
                } else {
                    self.engine = TransferEngine(data: data, lang: lang)
                }
                self.dataReady = true
                self.dataVersion += 1
            } else {
                self.dataReady = false
            }
        }
    }

    // MARK: Map model

    struct LinePath: Identifiable {
        var id: String
        var colorHex: String
        var coords: [CLLocationCoordinate2D]
        /// Construction line （建设地图）: drawn solid, same
        /// style as operating lines (user 2026-12-12).
        var plan: Bool = false
    }

    struct StationPin: Identifiable {
        var id: String { name }
        var name: String
        var coord: CLLocationCoordinate2D
        var interchange: Bool
        var colorHex: String
        /// Every line serving the station (official colours, in
        /// stationLines order) — the dot's ring is split into
        /// one arc per line at interchanges.
        var colorHexes: [String] = []
    }

    // MARK: Octilinear （45°/135°) line drawing
    //
    // User 2026-12-12: 「这个图能不能改成和线路图差不多的
    // 效果，不要都是直角改成45度135度」. Every inter-station
    // segment is drawn schematic-style: at most one inserted
    // bend point so both legs run horizontal, vertical or at
    // 45°/135°, like the line diagram. Station positions are
    // never moved (standing rule) — only the line between
    // them bends, display only. Segments already within ~4°
    // of an axis or a diagonal stay straight instead of
    // growing a tiny kink next to a station.
    //
    // The two candidate bends (diagonal-first vs axis-first)
    // are scored by continuity with the neighbouring
    // segments, so a mostly-horizontal line stays horizontal
    // through the bend instead of zig-zagging. The bend is
    // chosen in line-order direction and reused reversed, so
    // the route trace lies exactly on the line underneath
    // whichever way the trip runs. Virtual-transfer walks
    // stay straight dashed (they are walks, not lines).
    //
    // This supersedes the real-alignment L-bends added
    // earlier the same day （6号线拐弯拐的不对 / 6号线呢）:
    // Line 6 南锣鼓巷→东四 is near-perfect 45° as a straight
    // diagonal now, and Line 8 南锣鼓巷→中国美术馆 gets a
    // south-then-diagonal corner (below) so it does not run
    // on top of Line 6's diagonal and hide it again.

    private func stationDisplayCoord(_ name: String) -> CLLocationCoordinate2D? {
        guard let st = engine?.data.stationByName[name],
              let la = st.lat, let lo = st.lng else { return nil }
        return realMapDisplayCoord(lat: la, lng: lo)
    }

    /// Unit direction in local metres (x east, y north).
    private func mapDirection(from a: CLLocationCoordinate2D,
                              to b: CLLocationCoordinate2D)
        -> (x: Double, y: Double)? {
        let mPerDegLng = 111_320 * cos((a.latitude + b.latitude) / 2 * .pi / 180)
        let dx = (b.longitude - a.longitude) * mPerDegLng
        let dy = (b.latitude - a.latitude) * 111_320
        let len = hypot(dx, dy)
        guard len > 1 else { return nil }
        return (dx / len, dy / len)
    }

    /// The single bend making a→b horizontal/vertical/45°,
    /// or nil when the chord is already near enough to one
    /// of those directions to draw straight.
    private func octilinearBend(from a: CLLocationCoordinate2D,
                                to b: CLLocationCoordinate2D,
                                prevDir: (x: Double, y: Double)?,
                                nextDir: (x: Double, y: Double)?)
        -> CLLocationCoordinate2D? {
        let mPerDegLng = 111_320 * cos((a.latitude + b.latitude) / 2 * .pi / 180)
        let dx = (b.longitude - a.longitude) * mPerDegLng
        let dy = (b.latitude - a.latitude) * 111_320
        let ax = abs(dx), ay = abs(dy)
        guard ax >= 1, ay >= 1 else { return nil }
        let short = min(ax, ay), long = max(ax, ay)
        // Near-axis or near-diagonal: straight, no kink.
        if short < 60 || short / long < 0.07 { return nil }
        if abs(ax - ay) < 60 || abs(ax - ay) / long < 0.07 { return nil }
        let sx: Double = dx >= 0 ? 1 : -1
        let sy: Double = dy >= 0 ? 1 : -1
        let diag = 0.7071067811865476
        // (bend offset in metres, first leg dir, second leg dir)
        let options: [(x: Double, y: Double,
                       first: (x: Double, y: Double),
                       second: (x: Double, y: Double))]
        if ax > ay {
            options = [(sx * ay, sy * ay, (sx * diag, sy * diag), (sx, 0)),
                       (sx * (ax - ay), 0, (sx, 0), (sx * diag, sy * diag))]
        } else {
            options = [(sx * ax, sy * ax, (sx * diag, sy * diag), (0, sy)),
                       (0, sy * (ay - ax), (0, sy), (sx * diag, sy * diag))]
        }
        var best = options[0]
        var bestScore = -Double.infinity
        for o in options {
            var score = 0.0
            if let p = prevDir { score += o.first.x * p.x + o.first.y * p.y }
            if let n = nextDir { score += o.second.x * n.x + o.second.y * n.y }
            if score > bestScore { bestScore = score; best = o }
        }
        return CLLocationCoordinate2D(latitude: a.latitude + best.y / 111_320,
                                      longitude: a.longitude + best.x / mPerDegLng)
    }

    /// Hand-placed waypoint where the generic bend would
    /// overlap another line: Line 8 南锣鼓巷→中国美术馆
    /// runs south from 南锣鼓巷 first, then 45° into
    /// 中国美术馆 — the diagonal-first bend would lie
    /// exactly on Line 6's 南锣鼓巷→东四 diagonal.
    private func specialBendCoords(line: String, from: String, to: String)
        -> [CLLocationCoordinate2D] {
        guard city == "bj", line == "8",
              Set([from, to]) == ["南锣鼓巷", "中国美术馆"],
              let nan = engine?.data.stationByName["南锣鼓巷"],
              let mei = engine?.data.stationByName["中国美术馆"],
              let nLat = nan.lat, let nLng = nan.lng,
              let mLat = mei.lat, let mLng = mei.lng else { return [] }
        let cornerLat = mLat + abs(mLng - nLng) * cos(nLat * .pi / 180)
        return [realMapDisplayCoord(lat: cornerLat, lng: nLng)]
    }

    /// Bend points between two adjacent stations, ordered
    /// for the direction of travel (endpoints excluded).
    private func segmentBendCoords(line: String, fromName: String, toName: String,
                                   from: CLLocationCoordinate2D,
                                   to: CLLocationCoordinate2D)
        -> [CLLocationCoordinate2D] {
        // Canonicalise to line-order direction so the same
        // segment always bends the same way.
        var canonFromName = fromName, canonToName = toName
        var canonFrom = from, canonTo = to
        var reversed = false
        var prevNeighbour: CLLocationCoordinate2D?
        var nextNeighbour: CLLocationCoordinate2D?
        if let l = engine?.data.lines[line],
           let iF = l.stations.firstIndex(of: fromName),
           let iT = l.stations.firstIndex(of: toName) {
            let n = l.stations.count
            let wrap = l.loop && n > 2 && Set([iF, iT]) == [0, n - 1]
            if abs(iF - iT) == 1 || wrap {
                let canonIsFrom = wrap ? iF == n - 1 : iF < iT
                if !canonIsFrom {
                    swap(&canonFromName, &canonToName)
                    swap(&canonFrom, &canonTo)
                    reversed = true
                }
                let iCF = canonIsFrom ? iF : iT
                let iCT = canonIsFrom ? iT : iF
                if iCF > 0 {
                    prevNeighbour = stationDisplayCoord(l.stations[iCF - 1])
                } else if l.loop {
                    prevNeighbour = stationDisplayCoord(l.stations[n - 1])
                }
                if iCT < n - 1 {
                    nextNeighbour = stationDisplayCoord(l.stations[iCT + 1])
                } else if l.loop {
                    nextNeighbour = stationDisplayCoord(l.stations[0])
                }
            }
        }
        let waypoints = [canonFrom]
            + specialBendCoords(line: line, from: canonFromName, to: canonToName)
            + [canonTo]
        var bends: [CLLocationCoordinate2D] = []
        for j in 0..<(waypoints.count - 1) {
            let a = waypoints[j], b = waypoints[j + 1]
            let prevDir = j == 0
                ? prevNeighbour.flatMap { mapDirection(from: $0, to: a) }
                : mapDirection(from: waypoints[j - 1], to: a)
            let nextDir = j == waypoints.count - 2
                ? nextNeighbour.flatMap { mapDirection(from: b, to: $0) }
                : mapDirection(from: b, to: waypoints[j + 2])
            if let bend = octilinearBend(from: a, to: b,
                                         prevDir: prevDir, nextDir: nextDir) {
                bends.append(bend)
            }
            if j < waypoints.count - 2 { bends.append(b) }
        }
        return reversed ? Array(bends.reversed()) : bends
    }

    // Cached map model (user 2026-12-12: 高德地图放大稍微有点卡）:
    // linePaths/stationPins/route paths used to be recomputed on
    // every SwiftUI body pass — and the continuous camera-change
    // handler triggered a body pass per zoom frame, redoing the
    // GCJ-02 trig for every station plus an O(stations x lines)
    // stationLines scan each frame. Cache per data/route version;
    // the arrays only change when the city/route does.
    private var cachedLinePaths: [LinePath] = []
    private var cachedPins: [StationPin] = []
    private var cachedModelVersion = -1
    private var cachedRouteSegs: [RouteSegPath] = []
    private var cachedRouteDots: [RouteDot] = []
    private var cachedRouteModelVersion = -1
    private var cachedCityRegion: MKCoordinateRegion?
    private var cachedCityRegionVersion = -1

    /// One polyline per line, stations in line order (loop lines
    /// close back to the first station). Stations without lat/lng
    /// are skipped (the segment just bridges them).
    func linePaths() -> [LinePath] {
        if cachedModelVersion == dataVersion { return cachedLinePaths }
        let paths = computeLinePaths()
        cachedLinePaths = paths
        cachedPins = computeStationPins()
        cachedModelVersion = dataVersion
        return paths
    }

    private func computeLinePaths() -> [LinePath] {
        guard let e = engine else { return [] }
        var out: [LinePath] = []
        for k in e.data.lineOrder {
            guard let l = e.data.lines[k] else { continue }
            var coords: [CLLocationCoordinate2D] = []
            var prevName: String?
            var prevCoord: CLLocationCoordinate2D?
            var firstName: String?
            var firstCoord: CLLocationCoordinate2D?
            for name in l.stations {
                if let st = e.data.stationByName[name], let la = st.lat, let lo = st.lng {
                    let coord = realMapDisplayCoord(lat: la, lng: lo)
                    if let prev = prevName, let pc = prevCoord {
                        coords.append(contentsOf: segmentBendCoords(
                            line: k, fromName: prev, toName: name, from: pc, to: coord))
                    }
                    coords.append(coord)
                    if firstName == nil { firstName = name; firstCoord = coord }
                    prevName = name
                    prevCoord = coord
                }
            }
            if l.loop, let fName = firstName, let fCoord = firstCoord,
               let pName = prevName, let pCoord = prevCoord,
               coords.count > 2, pName != fName {
                coords.append(contentsOf: segmentBendCoords(
                    line: k, fromName: pName, toName: fName, from: pCoord, to: fCoord))
                coords.append(fCoord)
            }
            if coords.count >= 2 {
                out.append(LinePath(id: k, colorHex: l.color, coords: coords,
                                    plan: k == "22" || k == "JXB"))
            }
        }
        return out
    }

    func stationPins() -> [StationPin] {
        if cachedModelVersion == dataVersion { return cachedPins }
        _ = linePaths()
        return cachedPins
    }

    private func computeStationPins() -> [StationPin] {
        guard let e = engine else { return [] }
        return e.data.stations.compactMap { st in
            guard let la = st.lat, let lo = st.lng else { return nil }
            let lines = e.stationLines(st.n)
            return StationPin(name: st.n,
                              coord: realMapDisplayCoord(lat: la, lng: lo),
                              interchange: lines.count > 1,
                              colorHex: lines.first?.color ?? "8e8e93",
                              colorHexes: lines.map { $0.color })
        }
    }

    /// Map-tap selection (user 2026-12-06: 「配线图和地图也要
    /// 显示这个卡片」): station pins only render once zoomed in
    /// (span < realMapPinSpanThreshold), so at full-city view
    /// there was nothing tappable and the station card could
    /// never open. A tap anywhere on the map now selects the
    /// nearest station within the screen-space threshold —
    /// the same nearest-dot rule as the web map's mapTapAt —
    /// and a tap on empty map (nothing within threshold)
    /// closes the card, also like the web. Pin/route-dot taps
    /// keep working unchanged: they sit on their station's
    /// coordinate, so the nearest station is the same one.
    /// Coordinates here are display (GCJ-02) on both sides —
    /// the tap comes from MapKit, the pins are plotted in
    /// display coords — so the distance is consistent.
    func selectNearest(to coord: CLLocationCoordinate2D,
                       thresholdMeters: CLLocationDistance) {
        let tap = CLLocation(latitude: coord.latitude, longitude: coord.longitude)
        var bestName: String?
        var bestDist = CLLocationDistance.greatestFiniteMagnitude
        for pin in stationPins() {
            let d = tap.distance(from: CLLocation(latitude: pin.coord.latitude,
                                                  longitude: pin.coord.longitude))
            if d < bestDist {
                bestDist = d
                bestName = pin.name
            }
        }
        selected = (bestName != nil && bestDist <= thresholdMeters) ? bestName : nil
    }

    // MARK: Route trace model
    //
    // Same slicing as the web line map's drawJumpRoute: walk
    // the route's station sequence, cut one polyline per
    // segment (segment colour; virtual segments dashed), and
    // collect one dot per route station (origin / transfer /
    // destination marked bigger).

    struct RouteSegPath: Identifiable {
        var id: Int
        var colorHex: String
        var virtual: Bool
        var coords: [CLLocationCoordinate2D]
    }

    struct RouteDot: Identifiable {
        enum Kind { case origin, transfer, normal, destination }
        var id: String { name }
        var name: String
        var coord: CLLocationCoordinate2D
        var colorHex: String
        var kind: Kind
    }

    func routeSegPaths() -> [RouteSegPath] {
        let v = routeVersion &* 100000 &+ dataVersion
        if cachedRouteModelVersion == v { return cachedRouteSegs }
        let segs = computeRouteSegPaths()
        cachedRouteSegs = segs
        cachedRouteDots = computeRouteDots()
        cachedRouteModelVersion = v
        return segs
    }

    private func computeRouteSegPaths() -> [RouteSegPath] {
        guard let e = engine, let r = route else { return [] }
        var out: [RouteSegPath] = []
        var idx = 0
        for (si, seg) in r.segments.enumerated() {
            var coords: [CLLocationCoordinate2D] = []
            var prevName: String?
            var prevCoord: CLLocationCoordinate2D?
            var j = idx
            while j < r.stations.count {
                let name = r.stations[j]
                if let st = e.data.stationByName[name], let la = st.lat, let lo = st.lng {
                    let coord = realMapDisplayCoord(lat: la, lng: lo)
                    // Same 45°/135° bends as the line underneath;
                    // virtual-transfer walks stay straight.
                    if let prev = prevName, let pc = prevCoord, !seg.virtual {
                        coords.append(contentsOf: segmentBendCoords(
                            line: seg.line, fromName: prev, toName: name,
                            from: pc, to: coord))
                    }
                    coords.append(coord)
                    prevName = name
                    prevCoord = coord
                }
                if name == seg.to { j += 1; break }
                j += 1
            }
            idx = max(idx, j - 1)
            if coords.count >= 2 {
                out.append(RouteSegPath(id: si, colorHex: seg.color,
                                        virtual: seg.virtual, coords: coords))
            }
        }
        return out
    }

    func routeDots() -> [RouteDot] {
        let v = routeVersion &* 100000 &+ dataVersion
        if cachedRouteModelVersion == v { return cachedRouteDots }
        _ = routeSegPaths()
        return cachedRouteDots
    }

    private func computeRouteDots() -> [RouteDot] {
        guard let e = engine, let r = route, !r.stations.isEmpty else { return [] }
        // Dot ring colour = the last segment covering the
        // station (mirrors the web trace's dedupe).
        var colorByName: [String: String] = [:]
        var idx = 0
        for seg in r.segments {
            var j = idx
            while j < r.stations.count {
                colorByName[r.stations[j]] = seg.color
                if r.stations[j] == seg.to { j += 1; break }
                j += 1
            }
            idx = max(idx, j - 1)
        }
        let transferNames = Set(r.segments.dropFirst().map { $0.from })
        var seen = Set<String>()
        var out: [RouteDot] = []
        for name in r.stations {
            guard !seen.contains(name) else { continue }
            seen.insert(name)
            guard let st = e.data.stationByName[name], let la = st.lat, let lo = st.lng else { continue }
            let kind: RouteDot.Kind = name == r.stations.first ? .origin
                : name == r.stations.last ? .destination
                : transferNames.contains(name) ? .transfer : .normal
            out.append(RouteDot(name: name,
                                coord: realMapDisplayCoord(lat: la, lng: lo),
                                colorHex: colorByName[name] ?? "888888",
                                kind: kind))
        }
        return out
    }

    // MARK: Exits / facilities
    //
    // The card's two sections read station-info/<city>.json
    // shaped { "<station>": { "exits": [...], "facilities": [...] } }
    // through the same bundle path resolver. Beijing's file is
    // bundled since 2026-12-01 (web/station-info/bj.json, from
    // the bjsubway.com harvest); cities without the file stay
    // empty and the card shows 暂无数据 — no content invented.

    private var stationInfoCache: [String: TransferJSON] = [:]

    private func stationInfo(_ name: String) -> TransferJSON? {
        if stationInfoCache.isEmpty {
            if let url = TransferDataLoader.urlForPath("station-info/\(city).json"),
               let data = try? Data(contentsOf: url),
               let root = TransferJSON.parse(data), let pairs = root.obj {
                for (k, v) in pairs { stationInfoCache[k] = v }
            }
        }
        return stationInfoCache[name]
    }

    func stationExits(_ name: String) -> [String] {
        (stationInfo(name)?["exits"]?.arr ?? []).compactMap { $0.str }
    }

    func stationFacilities(_ name: String) -> [String] {
        (stationInfo(name)?["facilities"]?.arr ?? []).compactMap { $0.str }
    }

    /// Bounding region over all located stations, padded ~12%.
    func cityRegion() -> MKCoordinateRegion? {
        if cachedCityRegionVersion == dataVersion { return cachedCityRegion }
        let r = computeCityRegion()
        cachedCityRegion = r
        cachedCityRegionVersion = dataVersion
        return r
    }

    private func computeCityRegion() -> MKCoordinateRegion? {
        guard let e = engine else { return nil }
        var minLat = Double.greatestFiniteMagnitude, maxLat = -Double.greatestFiniteMagnitude
        var minLng = Double.greatestFiniteMagnitude, maxLng = -Double.greatestFiniteMagnitude
        var found = false
        for st in e.data.stations {
            guard let la = st.lat, let lo = st.lng else { continue }
            // Bounds in display (GCJ-02) coords, matching the pins.
            let c = realMapDisplayCoord(lat: la, lng: lo)
            found = true
            minLat = min(minLat, c.latitude); maxLat = max(maxLat, c.latitude)
            minLng = min(minLng, c.longitude); maxLng = max(maxLng, c.longitude)
        }
        guard found else { return nil }
        let center = CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2,
                                            longitude: (minLng + maxLng) / 2)
        let span = MKCoordinateSpan(latitudeDelta: max(0.02, (maxLat - minLat) * 1.24),
                                    longitudeDelta: max(0.02, (maxLng - minLng) * 1.24))
        return MKCoordinateRegion(center: center, span: span)
    }
}

// MARK: - View

struct RealMapHomeView: View {
    @EnvironmentObject var store: RealMapStore
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack(alignment: .bottom) {
            if store.dataReady {
                if #available(iOS 17.0, *) {
                    RealMap17View()
                } else {
                    RealMap16View()
                }
            } else {
                Color(uiColor: .systemBackground)
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            if let name = store.selected, let e = store.engine {
                RealMapStationCard(engine: e, name: name) { isFrom in
                    store.bridge?.realMapSetEndpoint(isFrom: isFrom, stationName: name)
                    store.selected = nil
                } onClose: {
                    store.selected = nil
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        // Route cancel button (user 2026-12-05: 「地图规划
        // 路线之后，右上角加取消按钮」): shown only while a
        // route is traced; tapping clears the trace on this
        // map (store.cancelRoute) — except in jump mode
        // (entered from the route detail), where it returns
        // to that detail page instead (user 2026-12-13).
        // Top-trailing inside the
        // hosting view, whose trailing edge is pinned to the
        // safe area (RealMapHosting) — on Duo the safe area
        // already stops before the system sidebar, the same
        // right-edge rule the shell chrome follows.
        .overlay(alignment: .topTrailing) {
            if store.route != nil {
                Button(store.t("native.cancel")) {
                    store.cancelRoute()
                }
                .modifier(NativeGlassCapsuleButtonStyle())
                .controlSize(.regular)
                .padding(.top, 8)
                .padding(.trailing, 16)
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.22), value: store.selected)
        .animation(.easeInOut(duration: 0.22), value: store.route)
    }
}

// MARK: iOS 17+ SwiftUI Map

@available(iOS 17.0, *)
struct RealMap17View: View {
    @EnvironmentObject var store: RealMapStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var position: MapCameraPosition = .automatic
    /// Station dots only when zoomed in past the pin threshold —
    /// the full-city view shows lines only (dots would pile up).
    /// The selected station's dot always shows.
    @State private var showPins = false
    /// Station-name labels only when zoomed in enough that they
    /// don't pile up (city-wide view shows dots only).
    @State private var showLabels = false
    /// Visible latitude span, for the tap-to-select threshold
    /// (26 pt of screen, like the web map's mapTapAt). Kept in
    /// a plain box, NOT @State: writing it on every continuous
    /// camera-change frame re-evaluated the whole map body
    /// (all polylines + hundreds of annotations) per zoom
    /// frame — the zoom stutter (user 2026-12-12).
    @State private var spanBox = RealMapSpanBox()
    /// Last camera region the pin culling was computed for.
    /// Only stations inside it (padded) get annotations, so
    /// zooming at street level doesn't keep hundreds of
    /// off-screen glass label chips alive. Updated only when
    /// the camera moves/zooms well past the padded area, not
    /// per frame.
    @State private var cullRegion: MKCoordinateRegion?

    var body: some View {
        // MapReader + tap-to-select (user 2026-12-06: 「配线图
        // 和地图也要显示这个卡片」): pins are zoom-gated, so
        // at full-city view a tap on the map itself must select
        // the nearest station (store.selectNearest); a tap on
        // empty map closes the card. Pin/route-dot taps below
        // are unchanged and select the same station (they sit
        // on its coordinate).
        GeometryReader { geo in
        MapReader { proxy in
        Map(position: $position, interactionModes: .all) {
            ForEach(store.linePaths()) { path in
                MapPolyline(coordinates: path.coords)
                    .stroke(transferColor(fromHex: path.colorHex),
                            style: StrokeStyle(lineWidth: 3, lineCap: .round,
                                               lineJoin: .round))
            }
            // Route trace (same route the line-map page
            // marks): per-segment polylines in segment
            // colours over a thin halo hugging the line —
            // white in dark mode, grey in light (mirrors the
            // web trace); virtual segments dashed.
            ForEach(store.routeSegPaths()) { seg in
                MapPolyline(coordinates: seg.coords)
                    .stroke(colorScheme == .dark ? Color.white
                            : Color(red: 136.0 / 255.0, green: 136.0 / 255.0, blue: 136.0 / 255.0),
                            style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round))
                MapPolyline(coordinates: seg.coords)
                    .stroke(transferColor(fromHex: seg.colorHex),
                            style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round,
                                               dash: seg.virtual ? [8, 6] : []))
            }
            ForEach(visiblePins()) { pin in
                // Title-less Annotation: the titled form draws
                // the title as its own label next to the content,
                // and RealMapPinView draws the station name
                // itself — that doubled every station name.
                //
                // The anchor is the dot's centre inside the pin
                // view, NOT the content centre: with the name
                // label shown, the VStack (dot + spacing + label
                // chip) is taller than the dot, and centring the
                // whole content on the coordinate pushed the dot
                // off the line crossing. Heights here must match
                // RealMapPinView: dot 10/6, spacing 1, label
                // chip 17 (13 text + 2×2 padding).
                let labelShown = showLabels || store.selected == pin.name
                let d: CGFloat = pin.interchange ? 10 : 6
                let anchorY: CGFloat = labelShown ? (d / 2) / (d + 1 + 17) : 0.5
                // Empty title on purpose: this SDK has no
                // coordinate-only Annotation init, and a real
                // title would make MapKit draw its own station
                // label next to ours (doubled names). An empty
                // string draws no visible text.
                Annotation("", coordinate: pin.coord,
                           anchor: UnitPoint(x: 0.5, y: anchorY)) {
                    RealMapPinView(pin: pin, selected: store.selected == pin.name,
                                   showLabel: labelShown)
                        .onTapGesture { store.selected = pin.name }
                }
            }
            // Route station dots on top of the network pins,
            // always shown (no zoom gate — the route is the
            // focus). White fill; ring grey in light mode,
            // segment colour in dark (web trace rule).
            // Origin / transfer / destination dots bigger.
            ForEach(store.routeDots()) { dot in
                Annotation("", coordinate: dot.coord, anchor: .center) {
                    RealMapRouteDotView(dot: dot)
                        .onTapGesture { store.selected = dot.name }
                }
            }
            UserAnnotation()
        }
        // Exclude Apple's own transit POIs (blue train icons +
        // station labels): they duplicate our station dots and
        // name chips, and Apple's POI point for a station often
        // sits a platform-length away from our data point, which
        // reads as an offset between the two labels. Other POI
        // categories (shops etc.) stay; road names are basemap
        // rendering and unaffected by the POI filter.
        .mapStyle(.standard(pointsOfInterest: .excluding([.publicTransport])))
        .onAppear { fitCity() }
        .onChange(of: store.dataVersion) { _, _ in fitCity() }
        .onChange(of: store.fitVersion) { _, _ in fitCity() }
        .onChange(of: store.centerVersion) { _, _ in
            if let c = store.centerCoord {
                position = .region(MKCoordinateRegion(center: c,
                    span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)))
            }
        }
        .onMapCameraChange(frequency: .continuous) { context in
            let span = context.region.span.latitudeDelta
            spanBox.spanLat = span
            // Hysteresis so hovering at a threshold during a
            // pinch doesn't rebuild all annotations repeatedly.
            let pins = showPins ? span < realMapPinSpanThreshold * 1.15
                                : span < realMapPinSpanThreshold
            if pins != showPins { showPins = pins }
            let show = showLabels ? span < realMapLabelSpanThreshold * 1.15
                                  : span < realMapLabelSpanThreshold
            if show != showLabels { showLabels = show }
            if pins, needsRecull(context.region) {
                cullRegion = context.region
            }
        }
        .onTapGesture { location in
            if let coord = proxy.convert(location, from: .local) {
                store.selectNearest(to: coord,
                                    thresholdMeters: realMapTapThresholdMeters(spanLatitudeDelta: spanBox.spanLat,
                                                                               viewHeight: geo.size.height))
            }
        }
        }
        }
    }

    private func fitCity() {
        cullRegion = nil
        if let r = store.cityRegion() {
            position = .region(r)
        }
    }

    /// Pins to render: zoom gate + visible-area culling (the
    /// selected station always renders). The cull bounds are
    /// padded ~90% past the camera region the culling was
    /// computed for, so pins are already there when panning.
    private func visiblePins() -> [RealMapStore.StationPin] {
        let all = store.stationPins()
        guard showPins else {
            return all.filter { store.selected == $0.name }
        }
        guard let c = cullRegion else { return all }
        let padLat = c.span.latitudeDelta * 0.95
        let padLng = c.span.longitudeDelta * 0.95
        return all.filter {
            store.selected == $0.name
                || (abs($0.coord.latitude - c.center.latitude) <= padLat
                    && abs($0.coord.longitude - c.center.longitude) <= padLng)
        }
    }

    private func needsRecull(_ r: MKCoordinateRegion) -> Bool {
        guard let c = cullRegion else { return true }
        return abs(r.center.latitude - c.center.latitude) > c.span.latitudeDelta * 0.45
            || abs(r.center.longitude - c.center.longitude) > c.span.longitudeDelta * 0.45
            || r.span.latitudeDelta > c.span.latitudeDelta * 1.6
            || r.span.latitudeDelta < c.span.latitudeDelta * 0.45
    }
}

/// Non-observable holder for the visible span (see spanBox).
final class RealMapSpanBox {
    var spanLat: CLLocationDegrees = 0.5
}

// MARK: iOS 16 MKMapView fallback

struct RealMap16View: UIViewRepresentable {
    @EnvironmentObject var store: RealMapStore

    func makeCoordinator() -> Coordinator { Coordinator(store: store) }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.showsUserLocation = true
        // Same as the iOS 17 path: hide Apple's transit POIs so
        // they don't duplicate our station dots/labels.
        map.pointOfInterestFilter = MKPointOfInterestFilter(excluding: [.publicTransport])
        // Tap-to-select (user 2026-12-06: 「配线图和地图也要
        // 显示这个卡片」): pins are zoom-gated (hidden at
        // full-city view, and hidden annotation views can't be
        // selected), so a tap on the map itself selects the
        // nearest station — same rule as the iOS 17 path and
        // the web map's mapTapAt. cancelsTouchesInView stays
        // false so annotation selection (didSelect) still
        // fires for visible pins; both paths select the same
        // station for a pin tap.
        let tap = UITapGestureRecognizer(target: context.coordinator,
                                         action: #selector(Coordinator.handleTap(_:)))
        tap.cancelsTouchesInView = false
        map.addGestureRecognizer(tap)
        context.coordinator.reload(map, force: true)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        if context.coordinator.seenCenterVersion != store.centerVersion {
            context.coordinator.seenCenterVersion = store.centerVersion
            if let c = store.centerCoord {
                map.setRegion(MKCoordinateRegion(center: c,
                    span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)), animated: true)
            }
        }
        if context.coordinator.seenFitVersion != store.fitVersion {
            context.coordinator.seenFitVersion = store.fitVersion
            if let r = store.cityRegion() { map.setRegion(r, animated: true) }
        }
        context.coordinator.reload(map, force: false)
        // Selection changes arrive here (reload skips when the
        // data version is unchanged), so re-apply dot/label
        // visibility against the current selection too.
        context.coordinator.applyPinVisibility(map)
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        let store: RealMapStore
        private var loadedVersion = -1
        private var loadedRouteVersion = -1
        var seenCenterVersion = 0
        var seenFitVersion = 0

        init(store: RealMapStore) { self.store = store }

        func reload(_ map: MKMapView, force: Bool) {
            let dataChanged = force || loadedVersion != store.dataVersion
            guard dataChanged || loadedRouteVersion != store.routeVersion else { return }
            loadedVersion = store.dataVersion
            loadedRouteVersion = store.routeVersion
            map.removeOverlays(map.overlays)
            map.removeAnnotations(map.annotations.filter { !($0 is MKUserLocation) })
            for path in store.linePaths() {
                let line = RealMapPolyline(coordinates: path.coords, count: path.coords.count)
                line.colorHex = path.colorHex
                map.addOverlay(line)
            }
            // Route trace over the network lines: halo first
            // (white in dark mode, grey in light — dynamic
            // colour so it tracks the appearance), then the
            // segment-coloured line, dashed for virtual
            // segments. Overlay order = draw order.
            let haloColor = UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? .white
                    : UIColor(red: 136.0 / 255.0, green: 136.0 / 255.0, blue: 136.0 / 255.0, alpha: 1)
            }
            for seg in store.routeSegPaths() {
                let halo = RealMapPolyline(coordinates: seg.coords, count: seg.coords.count)
                halo.strokeUIColor = haloColor
                halo.lineWidth = 8
                map.addOverlay(halo)
                let line = RealMapPolyline(coordinates: seg.coords, count: seg.coords.count)
                line.colorHex = seg.colorHex
                line.lineWidth = 5
                line.dashed = seg.virtual
                map.addOverlay(line)
            }
            for pin in store.stationPins() {
                let ann = RealMapAnnotation(pin: pin)
                map.addAnnotation(ann)
            }
            for dot in store.routeDots() {
                map.addAnnotation(RealMapRouteAnnotation(dot: dot))
            }
            // Re-fit only on data (city/language) reloads —
            // a route-only change must not yank the camera
            // away from where the user is looking.
            if dataChanged, let r = store.cityRegion() {
                map.setRegion(r, animated: false)
            }
        }

        /// Station dots only when zoomed in past the pin
        /// threshold (full-city view = lines only); the selected
        /// station's dot always shows. Name labels keep their
        /// tighter gate, and the selected station's label shows
        /// too (same rule as the iOS 17 path).
        func applyPinVisibility(_ map: MKMapView) {
            let span = map.region.span.latitudeDelta
            let showPins = span < realMapPinSpanThreshold
            let showLabels = span < realMapLabelSpanThreshold
            for ann in map.annotations {
                guard let a = ann as? RealMapAnnotation,
                      let v = map.view(for: a) else { continue }
                let selected = store.selected == a.pin.name
                v.isHidden = !(showPins || selected)
                if let label = v.subviews.first(where: { $0.tag == 77 }) {
                    label.isHidden = !(showLabels || selected)
                }
            }
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let line = overlay as? RealMapPolyline {
                let r = MKPolylineRenderer(polyline: line)
                r.strokeColor = line.strokeUIColor ?? UIColor(transferColor(fromHex: line.colorHex))
                r.lineWidth = line.lineWidth
                r.lineCap = .round
                r.lineJoin = .round
                if line.dashed { r.lineDashPattern = [8, 6] }
                return r
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if let ann = annotation as? RealMapRouteAnnotation {
                // Route station dot: white-filled ring (grey
                // ring in light mode, segment colour in dark
                // — dynamic colour), bigger at origin /
                // transfer / destination. Always visible (no
                // zoom gate, unlike the network pins).
                let id = "routeDot"
                let view = mapView.dequeueReusableAnnotationView(withIdentifier: id)
                    ?? MKAnnotationView(annotation: ann, reuseIdentifier: id)
                view.annotation = ann
                view.canShowCallout = false
                let big = ann.dot.kind != .normal
                let d: CGFloat = big ? 13 : 9
                view.frame = CGRect(x: 0, y: 0, width: d, height: d)
                view.centerOffset = .zero
                view.backgroundColor = .clear
                let ring = (view.subviews.first { $0.tag == 78 } as? RealMapRingView) ?? {
                    let r = RealMapRingView()
                    r.tag = 78
                    r.isOpaque = false
                    view.addSubview(r)
                    return r
                }()
                ring.frame = view.bounds
                ring.fillOverride = .white
                let segColor = UIColor(transferColor(fromHex: ann.dot.colorHex))
                ring.colors = [UIColor { trait in
                    trait.userInterfaceStyle == .dark
                        ? segColor
                        : UIColor(red: 136.0 / 255.0, green: 136.0 / 255.0, blue: 136.0 / 255.0, alpha: 1)
                }]
                ring.lineWidth = big ? 2.5 : 2
                ring.setNeedsDisplay()
                return view
            }
            guard let ann = annotation as? RealMapAnnotation else { return nil }
            let id = "station"
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: id)
                ?? MKAnnotationView(annotation: ann, reuseIdentifier: id)
            view.annotation = ann
            view.canShowCallout = false
            // Tap target keeps the old 13/8 footprint; the
            // visible dot inside is smaller (10/6).
            let tap: CGFloat = ann.pin.interchange ? 13 : 8
            let d: CGFloat = ann.pin.interchange ? 10 : 6
            view.frame = CGRect(x: 0, y: 0, width: tap, height: tap)
            // The view is exactly the dot, and MapKit centres
            // the view on the coordinate — keep the offset at
            // zero so the dot's centre sits on the line
            // crossing, and let the name chip below overflow
            // the bounds unclipped.
            view.centerOffset = .zero
            view.clipsToBounds = false
            view.backgroundColor = .clear
            // The dot itself (fill + ring split into one arc per
            // serving line) is drawn by RealMapRingView — a
            // plain layer border can only carry one colour.
            let ring = (view.subviews.first { $0.tag == 78 } as? RealMapRingView) ?? {
                let r = RealMapRingView()
                r.tag = 78
                r.isOpaque = false
                view.addSubview(r)
                return r
            }()
            ring.frame = CGRect(x: (tap - d) / 2, y: (tap - d) / 2, width: d, height: d)
            let hexes = ann.pin.colorHexes.isEmpty ? [ann.pin.colorHex] : ann.pin.colorHexes
            ring.colors = hexes.map { UIColor(transferColor(fromHex: $0)) }
            ring.lineWidth = ann.pin.interchange ? 1.6 : 1.2
            ring.isInterchange = ann.pin.interchange
            ring.setNeedsDisplay()
            // Station-name label under the dot, on a small
            // ultra-thin-material chip (the iOS 16 stand-in for
            // the iOS 17 path's liquid glass), shown only when
            // zoomed in (regionDidChange toggles it).
            let chip = (view.subviews.first { $0.tag == 77 } as? UIVisualEffectView) ?? {
                let c = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterial))
                c.tag = 77
                c.layer.cornerRadius = 5
                c.clipsToBounds = true
                let l = UILabel()
                l.tag = 79
                l.font = .systemFont(ofSize: 10, weight: .medium)
                l.textAlignment = .center
                c.contentView.addSubview(l)
                view.addSubview(c)
                return c
            }()
            let label = chip.contentView.subviews.first { $0.tag == 79 } as? UILabel
            label?.text = ann.pin.name
            label?.sizeToFit()
            let lw = (label?.frame.width ?? 0) + 10
            let lh = (label?.frame.height ?? 0) + 4
            chip.frame = CGRect(x: (tap - lw) / 2, y: (tap + d) / 2 + 1, width: lw, height: lh)
            label?.frame = CGRect(x: 5, y: 2,
                                  width: lw - 10, height: lh - 4)
            // Dot/label zoom gates (selected station always
            // shows its dot and label).
            let span = mapView.region.span.latitudeDelta
            let selected = store.selected == ann.pin.name
            view.isHidden = !(span < realMapPinSpanThreshold || selected)
            chip.isHidden = !(span < realMapLabelSpanThreshold || selected)
            return view
        }

        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            applyPinVisibility(mapView)
        }

        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            if let ann = view.annotation as? RealMapAnnotation {
                store.selected = ann.pin.name
            } else if let ann = view.annotation as? RealMapRouteAnnotation {
                store.selected = ann.dot.name
            }
        }

        /// Map tap → nearest station (see makeUIView). The
        /// threshold mirrors the iOS 17 path: 26 pt of the
        /// visible span, 120 m floor.
        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let map = gesture.view as? MKMapView else { return }
            let point = gesture.location(in: map)
            let coord = map.convert(point, toCoordinateFrom: map)
            let threshold = realMapTapThresholdMeters(spanLatitudeDelta: map.region.span.latitudeDelta,
                                                      viewHeight: map.bounds.height)
            store.selectNearest(to: coord, thresholdMeters: threshold)
        }
    }
}

final class RealMapPolyline: MKPolyline {
    var colorHex: String = ""
    /// Explicit stroke colour (route halo); nil = colour
    /// from colorHex.
    var strokeUIColor: UIColor?
    var lineWidth: CGFloat = 3
    var dashed = false
}

final class RealMapRouteAnnotation: NSObject, MKAnnotation {
    let dot: RealMapStore.RouteDot
    init(dot: RealMapStore.RouteDot) { self.dot = dot }
    var coordinate: CLLocationCoordinate2D { dot.coord }
    var title: String? { nil }
}

final class RealMapAnnotation: NSObject, MKAnnotation {
    let pin: RealMapStore.StationPin
    init(pin: RealMapStore.StationPin) { self.pin = pin }
    var coordinate: CLLocationCoordinate2D { pin.coord }
    // No title: the name is drawn by the annotation view's own
    // label, and a title would invite the system to render a
    // second copy of the name.
    var title: String? { nil }
}

/// Station dot for the iOS 16 map path: filled circle whose
/// ring is split into one arc per serving line (two lines =
/// two half rings, three = three thirds), each arc in that
/// line's official colour. Fill follows the appearance (app
/// theme via the hosting controller's
/// overrideUserInterfaceStyle): white in light mode; at
/// night every station (ordinary and interchange alike) is
/// grey — redrawn on trait changes so reused views track
/// theme switches without a reload.
final class RealMapRingView: UIView {
    var colors: [UIColor] = []
    var lineWidth: CGFloat = 1.5
    /// Kept for the ring split / sizes; the night fill no
    /// longer differs by interchange (all stations grey).
    var isInterchange = false
    /// Fixed fill (route dots stay white in both modes);
    /// nil = appearance fill (white light / grey dark).
    var fillOverride: UIColor?

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        let d = min(rect.width, rect.height)
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let fill: UIColor = fillOverride
            ?? (traitCollection.userInterfaceStyle == .dark ? .gray : .white)
        fill.setFill()
        UIBezierPath(ovalIn: CGRect(x: center.x - d / 2, y: center.y - d / 2,
                                    width: d, height: d)).fill()
        let n = max(colors.count, 1)
        let radius = d / 2 - lineWidth / 2
        // Station pins (no fill override) get a bold outer
        // border so the dot stands out on the basemap
        // (user 2026-12-06 「不够明显边框用黑色标注」, then
        // 「变成灰色」): mid grey in light mode, white at
        // night (a dark rim would vanish on the dark
        // basemap). Drawn wider than the line-colour arcs
        // and underneath them, so a grey/white rim hugs the
        // ring on both sides. Route dots (fillOverride set)
        // keep their old look.
        if fillOverride == nil {
            let border = UIBezierPath(arcCenter: center, radius: radius,
                                      startAngle: 0, endAngle: 2 * .pi,
                                      clockwise: true)
            border.lineWidth = lineWidth + 1.6
            (traitCollection.userInterfaceStyle == .dark
                ? UIColor.white
                : UIColor(red: 136.0 / 255.0, green: 136.0 / 255.0,
                          blue: 136.0 / 255.0, alpha: 1)).setStroke()
            border.stroke()
        }
        for i in 0..<n {
            let start = -CGFloat.pi / 2 + CGFloat(i) * 2 * .pi / CGFloat(n)
            let end = start + 2 * .pi / CGFloat(n)
            let arc = UIBezierPath(arcCenter: center, radius: radius,
                                   startAngle: start, endAngle: end, clockwise: true)
            arc.lineWidth = lineWidth
            (colors.isEmpty ? UIColor.systemGray : colors[i]).setStroke()
            arc.stroke()
        }
    }
}

// MARK: Station pin (iOS 17)

struct RealMapPinView: View {
    @Environment(\.colorScheme) private var colorScheme
    let pin: RealMapStore.StationPin
    let selected: Bool
    var showLabel: Bool = false

    /// The dot's ring, split into one arc per serving line at
    /// interchanges (two lines = two half rings, three = three
    /// thirds, ...), each arc in that line's official colour.
    /// Ordinary stations keep a single full ring.
    private var ring: some View {
        let colors = pin.colorHexes.isEmpty ? [pin.colorHex] : pin.colorHexes
        let lw: CGFloat = pin.interchange ? 2 : 1.2
        return ZStack {
            ForEach(colors.indices, id: \.self) { i in
                Circle()
                    .trim(from: CGFloat(i) / CGFloat(colors.count),
                          to: CGFloat(i + 1) / CGFloat(colors.count))
                    .stroke(transferColor(fromHex: colors[i]), lineWidth: lw)
                    .rotationEffect(.degrees(-90))
            }
        }
    }

    var body: some View {
        let d: CGFloat = pin.interchange ? 10 : 6
        VStack(spacing: 1) {
            Circle()
                // Fill follows the appearance (app theme, via
                // the hosting controller's
                // overrideUserInterfaceStyle): white in light
                // mode; at night every station (ordinary and
                // interchange alike) is grey; the ring
                // carries the line colour(s). The selected
                // ring already uses Color.primary, so it
                // adapts on its own.
                .fill(colorScheme == .dark ? Color.gray : Color.white)
                .frame(width: d, height: d)
                // Bold outer border under the line-colour ring
                // so the dot stands out on the basemap (user
                // 2026-12-06 「不够明显边框用黑色标注」, then
                // 「变成灰色」): mid grey in light mode, white
                // at night (a dark rim would vanish on the
                // dark basemap). Wider than the ring arcs, so
                // a rim shows on both sides of them.
                .overlay(Circle().stroke(colorScheme == .dark
                                         ? Color.white
                                         : Color(red: 136.0 / 255.0,
                                                 green: 136.0 / 255.0,
                                                 blue: 136.0 / 255.0),
                                         lineWidth: 3))
                .overlay(ring)
                .overlay(Circle().stroke(Color.primary.opacity(selected ? 0.55 : 0),
                                         lineWidth: 2)
                            .frame(width: d + 6, height: d + 6))
            if showLabel {
                // Station name floats on a small liquid-glass
                // chip (NativeGlassCardBackground: glassEffect
                // on iOS 26+, ultraThinMaterial below) so it
                // stays readable over the basemap. The chip's
                // height is fixed (13 text + 2×2 padding = 17)
                // because RealMap17View's annotation anchor is
                // computed from it to keep the dot's centre on
                // the station coordinate.
                Text(pin.name)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .frame(height: 13)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .modifier(NativeGlassCardBackground(cornerRadius: 6))
            }
        }
        .contentShape(Rectangle().inset(by: -12))
    }
}

/// Route station dot for the iOS 17 map path: white-filled
/// ring (grey ring in light mode, segment colour in dark —
/// the web trace's rule), bigger at the origin, transfer
/// stations and the destination.
@available(iOS 17.0, *)
struct RealMapRouteDotView: View {
    @Environment(\.colorScheme) private var colorScheme
    let dot: RealMapStore.RouteDot

    var body: some View {
        let big = dot.kind != .normal
        let d: CGFloat = big ? 13 : 9
        Circle()
            .fill(Color.white)
            .frame(width: d, height: d)
            .overlay(Circle().stroke(colorScheme == .dark
                                     ? transferColor(fromHex: dot.colorHex)
                                     : Color(red: 136.0 / 255.0, green: 136.0 / 255.0, blue: 136.0 / 255.0),
                                     lineWidth: big ? 2.5 : 2))
            .contentShape(Rectangle().inset(by: -10))
    }
}

// MARK: Station card

/// Liquid Glass card background for the station card: native
/// glassEffect on iOS 26+ (map shows through, blurred), older
/// systems fall back to ultraThinMaterial so the card still
/// reads as a floating surface in both colour schemes.
struct NativeGlassCardBackground: ViewModifier {
    var cornerRadius: CGFloat = 20
    // 26A22 (user 2026-12-06 「卡片背景太透，底下线路图透
    // 出来、文字看不清」): optional readability floor — a
    // systemBackground fill at this opacity BEHIND the
    // glass/material (the glass frosts it, same structure
    // as the map card's UIKit plate, mapCardBaseColor
    // 0.85). Glass style unchanged, only opacity up.
    // Default 0 keeps the other cards (Notes, chips)
    // exactly as before; the station cards pass 0.85.
    var backingOpacity: Double = 0

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            // Native glass (26A17, user 2026-12-05 「车站卡片
            // 也用原生液态玻璃优化」): the system's own
            // .regular glassEffect, untinted — no slider tint,
            // no custom blur.
            content
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .background {
                    if backingOpacity > 0 {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(Color(uiColor: .systemBackground).opacity(backingOpacity))
                    }
                }
        } else {
            content
                .background(.ultraThinMaterial,
                            in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .background {
                    if backingOpacity > 0 {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(Color(uiColor: .systemBackground).opacity(backingOpacity))
                    }
                }
        }
    }
}

struct RealMapStationCard: View {
    @EnvironmentObject var store: RealMapStore
    @Environment(\.colorScheme) private var colorScheme
    let engine: TransferEngine
    let name: String
    var onEndpoint: (Bool) -> Void
    var onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Text(engine.stNameStr(name))
                    .font(.title3.weight(.semibold))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .layoutPriority(1)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 36, height: 36)
                }
                .modifier(NativeGlassCircleButtonStyle())
                .controlSize(.regular)
            }
            // 26A22 (user 2026-12-06 前门截图：服务设施展开后
            // 卡片顶出屏幕、站名挤到状态栏）: badges +
            // first/last rows + the two info sections scroll
            // inside CardScrollArea (height-capped); the title
            // row above (✕) and the endpoint buttons below
            // stay fixed and always tappable.
            CardScrollArea {
            let lines = engine.stationLines(name)
            if !lines.isEmpty {
                MapBadgeFlowLayout(spacing: 6) {
                    ForEach(lines, id: \.key) { line in
                        LineBadgeView(parts: engine.badgeParts(line),
                                      colorHex: line.color, textHex: line.text)
                    }
                }
            }
            // First/last summary per line & direction (Fri/Sat
            // extended last applied where one exists —
            // Shanghai lastExt, same as the station page).
            ForEach(lines, id: \.key) { line in
                // Deferred-opening lines are labelled
                // 暂缓开通 with a dashed circle (user
                // 2026-12-12); first/last data still shows —
                // estimated rows （红庙 14号线 from 大望路/
                // 金台路， 安贞门 8号线 etc.) carry 预估.
                if engine.isDeferred(station: name, lineKey: line.key) {
                    HStack(spacing: 6) {
                        Circle()
                            .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                            .foregroundColor(.secondary)
                            .frame(width: 12, height: 12)
                        Text(engine.lineName(line.name, line.key))
                            .font(.caption.weight(.semibold))
                            .foregroundColor(transferColor(fromHex: line.color))
                            .fixedSize(horizontal: false, vertical: true)
                        Text(store.t(engine.isConstructionClosed(station: name, lineKey: line.key)
                                     ? "tt.constructionClosed" : "tt.deferred"))
                            .font(.subheadline)
                            .foregroundColor(.red)
                        Spacer()
                    }
                }
                ForEach(engine.data.timetable[name]?[line.key] ?? [], id: \.dir) { dir0 in
                    let dir = engine.effectiveDir(dir0, line: line.key,
                                                  station: name, now: Date())
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(engine.lineName(line.name, line.key))
                            .font(.caption.weight(.semibold))
                            .foregroundColor(transferColor(fromHex: line.color))
                            .fixedSize(horizontal: false, vertical: true)
                            .layoutPriority(1)
                        Text(store.t("tt.to", ["d": engine.stNameStr(dir.dir)]))
                            .font(.subheadline.weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)
                        if dir.first != nil || dir.last != nil {
                            Text("\(store.t("tt.first")) \(dir.first ?? "—")  \(store.t("tt.last")) \(dir.last ?? "—")\(dir.shortLast.map { "（\(store.t("tt.shortRouteTerminus", ["s": engine.stNameStr(dir.shortDir ?? "")])) \($0)）" } ?? "")\(dir.estimated ? "（\(store.t("tt.est"))）" : "")")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        } else {
                            Text(store.t("tt.terminus"))
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
            // 出入口 / 服务设施（station-info 数据，见 RealMapStore
            // 说明）：内容长，默认折叠，点标题展开；无数据时
            // 直接显示暂无数据。.id 带站名，换站后回到收起。
            RealMapInfoSection(title: store.t("map.exits"),
                               items: store.stationExits(name),
                               noDataText: store.t("tt.nodata"))
                .id(name + "|exits")
            RealMapInfoSection(title: store.t("map.facilities"),
                               items: store.stationFacilities(name),
                               noDataText: store.t("tt.nodata"))
                .id(name + "|facilities")
            }
            HStack(spacing: 10) {
                cardButton(title: store.t("map.setFrom"),
                           tint: Color(uiColor: .systemBlue)) { onEndpoint(true) }
                cardButton(title: store.t("map.setTo"),
                           tint: Color(red: 229.0 / 255.0, green: 72.0 / 255.0, blue: 77.0 / 255.0)) { onEndpoint(false) }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .modifier(NativeGlassCardBackground(cornerRadius: 20, backingOpacity: 0.85))
        // No custom shadow (26A17): the system glass carries
        // its own depth, like stock iOS 26 floating cards.
    }

    // 出入口 / 服务设施折叠节：独立子 View 以便自带展开状态，
    // 两节各自折叠，互不影响。

    // Same native glass capsule buttons as the search page
    // chrome (NativeGlassCapsuleButtonStyle: .glass on iOS 26+,
    // bordered capsule below); tint keeps blue/red text.
    private func cardButton(title: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .modifier(NativeGlassCapsuleButtonStyle())
            .tint(tint)
            .controlSize(.large)
            .frame(maxWidth: .infinity)
    }
}

/// Collapsible 出入口 / 服务设施 section of the station card:
/// title row with a chevron, collapsed by default, tap the
/// title to expand/collapse with animation. No data → the
/// section shows 暂无数据 directly without a chevron.
struct RealMapInfoSection: View {
    let title: String
    let items: [String]
    let noDataText: String
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if items.isEmpty {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(noDataText)
                    .font(.footnote)
                    .foregroundColor(.secondary)
            } else {
                Button {
                    withAnimation(.easeInOut(duration: 0.22)) {
                        expanded.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.secondary)
                            .rotationEffect(.degrees(expanded ? 90 : 0))
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if expanded {
                    ForEach(items, id: \.self) { item in
                        Text(item)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
    }
}

/// Scrollable middle of the station cards (26A22, user
/// 2026-12-06 前门截图：服务设施展开后文字满屏、卡片顶出
/// 屏幕、站名挤到状态栏）. The title row (✕) and the
/// 设为出发/到达 buttons stay fixed outside this area; the
/// badges / first-last rows / 出入口・服务设施 sections live
/// inside it. The height hugs the content while it fits and
/// stops at ~45% of the screen height, scrolling beyond
/// that — with the fixed header/footer the card stays well
/// clear of the status bar on every device. Content height
/// is measured with a preference key so the area collapses
/// back when the sections fold or the station changes (a
/// bare ScrollView is greedy and would pin the card at full
/// height; ViewThatFits would drop the sections' expanded
/// state on every branch switch).
struct CardScrollArea<Content: View>: View {
    @ViewBuilder var content: Content
    @State private var contentHeight: CGFloat = 0

    private var cap: CGFloat {
        UIScreen.main.bounds.height * 0.45
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                GeometryReader { geo in
                    Color.clear.preference(key: CardContentHeightKey.self,
                                           value: geo.size.height)
                }
            )
        }
        .frame(height: min(contentHeight, cap))
        .animation(.easeInOut(duration: 0.22), value: contentHeight)
        .onPreferenceChange(CardContentHeightKey.self) { contentHeight = $0 }
    }
}

private struct CardContentHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}
