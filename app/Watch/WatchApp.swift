import SwiftUI
import CoreLocation

// 轻地铁 / Subway Lite — watchOS companion (user 2026-12-09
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
//
// Station search （搜索车站， and the same searchable list behind
// 全部车站） covers every station of the CURRENT city from
// WidgetData.allStations() and pushes the existing
// StationDetailView （首/末班 + 下一班）. The system .searchable
// field provides the watch input controller （语音听写 / 手写 /
// 系统键盘， by model + locale); matching is on-device by
// station name, full pinyin and pinyin initials — the bundle
// carries no py/ini table, so initials are derived with the
// system Mandarin-Latin transliteration (same approach as
// AppIntents.pinyinForms) and cached per station name.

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
    let last = WidgetData.effectiveLast(city: city, line: line, station: station,
                                        dir: dir.dir, standard: dir.last, at: date)
    if let full = WidgetData.fullNextEstimate(city: city, station: station,
                                              line: line, dir: dir.dir,
                                              officialFirst: dir.first,
                                              officialLast: last, at: date) {
        return full
    }
    return nextTrainEstimate(first: dir.first, last: last, at: date,
                             headwayAt: WidgetData.shHeadwayAt(city: city, line: line,
                                                                station: station,
                                                                dir: dir.dir, at: date)
                                ?? WidgetData.syLine1HeadwayAt(city: city, line: line,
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
                        StationListView(store: store, city: store.city,
                                        title: "搜索车站")
                    } label: {
                        Label("搜索车站", systemImage: "magnifyingglass")
                    }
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

// MARK: - Station search matching
//
// Current-city stations only (the caller passes that city's
// slice of WidgetData.allStations()). Ranked tiers, original
// list order inside a tier: exact name, name prefix, name
// substring, then pinyin tiers — initials exact / initials
// prefix / full-pinyin prefix for typed ASCII (dzm / dongzhi…),
// and full-pinyin / initials equality for a Chinese query so a
// dictation homophone （十里铺 for 十里堡） still lands. A trailing
// 站 in the query is optional （东直门站 = 东直门）, Traditional
// dictation output is folded to Simplified first, and spaces /
// punctuation are ignored on both sides. Empty query = the
// full list, so 全部车站 browsing is unchanged.
enum StationSearch {
    private struct Forms {
        let norm: String
        let py: String
        let ini: String
    }

    /// Per station name, computed once per app session: the
    /// first typed query transliterates the current city's
    /// stations (a few hundred), later keystrokes and city
    /// revisits hit the cache. Main-thread only (SwiftUI body).
    private static var cache: [String: Forms] = [:]

    static func results(stations: [String], query rawQuery: String) -> [String] {
        let simplified = rawQuery.applyingTransform(
            StringTransform(rawValue: "Traditional-Simplified"), reverse: false) ?? rawQuery
        let q = normalized(simplified)
        guard !q.isEmpty else { return stations }
        var variants = [q]
        if q.count > 1, q.hasSuffix("站") {
            variants.append(String(q.dropLast()))
        }
        let ascii = q.unicodeScalars.allSatisfy { $0.isASCII }
        let queryForms = ascii ? nil : pinyinForms(q)
        var ranked: [(tier: Int, index: Int, station: String)] = []
        for (index, station) in stations.enumerated() {
            let f = forms(for: station)
            let tier: Int?
            if variants.contains(f.norm) {
                tier = 0
            } else if variants.contains(where: { f.norm.hasPrefix($0) }) {
                tier = 1
            } else if variants.contains(where: { f.norm.contains($0) }) {
                tier = 2
            } else if ascii {
                if f.ini == q {
                    tier = 3
                } else if f.ini.hasPrefix(q) {
                    tier = 4
                } else if f.py.hasPrefix(q) {
                    tier = 5
                } else if q.count >= 2, f.ini.contains(q) {
                    tier = 6
                } else if q.count >= 3, f.py.contains(q) {
                    tier = 7
                } else {
                    tier = nil
                }
            } else if let qf = queryForms {
                if !qf.py.isEmpty, f.py == qf.py {
                    tier = 3
                } else if !qf.ini.isEmpty, f.ini == qf.ini {
                    tier = 4
                } else if q.count >= 2, !qf.py.isEmpty, f.py.hasPrefix(qf.py) {
                    tier = 5
                } else {
                    tier = nil
                }
            } else {
                tier = nil
            }
            if let tier {
                ranked.append((tier, index, station))
            }
        }
        return ranked
            .sorted { ($0.tier, $0.index) < ($1.tier, $1.index) }
            .map { $0.station }
    }

    private static func forms(for station: String) -> Forms {
        if let cached = cache[station] { return cached }
        let norm = normalized(station)
        // No-Han names (pure Latin/digits) search by their own
        // letters; Han names use the transliterated forms.
        let fallback = norm.filter { $0.isLetter || $0.isNumber }
        let pyIni = pinyinForms(station)
        let f = Forms(norm: norm,
                      py: pyIni?.py ?? fallback,
                      ini: pyIni?.ini ?? fallback)
        cache[station] = f
        return f
    }

    /// Lowercased, with whitespace / punctuation / zero-width
    /// characters removed, so "东直 门。" and a name carrying
    /// （）· qualifiers compare equal to their plain typing.
    private static func normalized(_ s: String) -> String {
        let strip = CharacterSet.whitespacesAndNewlines
            .union(CharacterSet(charactersIn: "，。！？；：、·…—「」『』《》〈〉\"'“”‘’（）()【】[]{}<>-_/"))
            .union(CharacterSet(charactersIn: "\u{200B}\u{200C}\u{200D}\u{FEFF}"))
        return s.lowercased().components(separatedBy: strip).joined()
    }

    /// Toneless pinyin + syllable initials via the system
    /// Mandarin-Latin transliteration (mirror of
    /// AppIntents.pinyinForms, with attached punctuation
    /// cleaned off each syllable and digits kept: 2号航站楼
    /// -> ini 2hhzl, matching the iPhone search index). Nil
    /// when the string has no Han characters or the
    /// transliteration fails.
    /// Polyphonic names take the system reading, which can
    /// differ from the iPhone bundled py/ini for a few stations
    /// （长/朝/堡…); name and homophone tiers still find them.
    private static func pinyinForms(_ s: String) -> (py: String, ini: String)? {
        guard s.range(of: "\\p{Han}", options: .regularExpression) != nil,
              let latin = s.applyingTransform(
                StringTransform(rawValue: "Mandarin-Latin"), reverse: false)
        else { return nil }
        let plain = latin.applyingTransform(.stripDiacritics, reverse: false) ?? latin
        let syllables = plain.lowercased()
            .components(separatedBy: CharacterSet.whitespacesAndNewlines)
            .map { $0.filter { $0.isLetter || $0.isNumber } }
            .filter { !$0.isEmpty }
        guard !syllables.isEmpty else { return nil }
        let py = syllables.joined()
        let ini = syllables.compactMap { $0.first }.map(String.init).joined()
        return (py, ini)
    }
}

/// All stations of one city, searchable. Backs both 搜索车站
/// (title override) and 全部车站 (city-name title); tapping a
/// result pushes the existing StationDetailView （首/末班 +
/// 下一班 per line/direction). The .searchable field is the
/// system watch input — dictation, Scribble or the system
/// keyboard depending on model/locale — so voice and typed
/// initials both work without a custom keyboard.
struct StationListView: View {
    @ObservedObject var store: WatchStore
    let city: String
    var title: String? = nil
    @State private var query = ""

    var body: some View {
        let stations = WidgetData.allStations()
            .filter { $0.city == city }
            .map { $0.station }
        let results = StationSearch.results(stations: stations, query: query)
        List {
            if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text("当前城市：\(WidgetData.cityName(city))。输入站名、拼音首字母，或用语音输入搜索全部车站。")
                    .font(.caption).foregroundStyle(.secondary)
            } else if results.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("未找到「\(query)」")
                    Text("试试站名、拼音首字母，或换个说法语音输入。")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            ForEach(results, id: \.self) { station in
                NavigationLink {
                    StationDetailView(store: store, city: city, station: station)
                } label: {
                    Text(station)
                }
            }
        }
        .searchable(text: $query, prompt: "站名/首字母")
        .autocorrectionDisabled(true)
        .navigationTitle(title ?? WidgetData.cityName(city))
        // Query never carries into another city (user
        // 2026-12-17 搜索只搜当前城市）.
        .onChange(of: city) { _ in query = "" }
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
            Text("开往\(WidgetData.directionLabel(city: city, dir: dir.dir, lineKey: line.key, station: station))").font(.headline)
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
        // At the arrival minute the copy is 列车到站, never
        // 还有/约 0 分钟 (user 2026-12-16); the 预估 label stays
        // on grid estimates so an estimated arrival is not
        // dressed up as a real departure.
        switch e.kind {
        case .passed:
            return "末班车已过"
        case .beforeFirst:
            return "首班 \(e.timeText) · 还有 \(e.waitMinutes) 分钟"
        case .lastTrain:
            return e.waitMinutes == 0
                ? "末班 \(e.timeText) · 即将发车"
                : "末班 \(e.timeText) · 还有 \(e.waitMinutes) 分钟"
        case .scheduled:
            return (e.waitMinutes == 0
                    ? "下一班 \(e.timeText) · 即将发车"
                    : "下一班 \(e.timeText) · 还有 \(e.waitMinutes) 分钟")
                + (e.isShort ? " · 区间车" : "")
        case .estimated:
            return e.waitMinutes == 0
                ? "下一班约 \(e.timeText) · 即将发车（预估）"
                : "下一班约 \(e.timeText) · 约 \(e.waitMinutes) 分钟（预估）"
        }
    }
}

@main
struct SubwayLiteWatchApp: App {
    var body: some Scene {
        WindowGroup {
            WatchRootView()
        }
    }
}
