import AppIntents
import CoreSpotlight
import CoreLocation
import Foundation
import SwiftUI
import UIKit
import UserNotifications

// Siri switch control removed (user 2026-12-12): Siri is
// always on; only the China-mainland storefront gate below
// disables the intents.
enum SiriGate {
    static var enabled: Bool {
        !UserDefaults.standard.bool(forKey: "metro-storefront-chn")
    }
    static func check() throws {
        if !enabled { throw SiriDisabledError() }
    }
}
struct SiriDisabledError: Error, CustomLocalizedStringResourceConvertible {
    var localizedStringResource: LocalizedStringResource {
        "Siri功能当前不可用"
    }
}

// 26H05 (test line, user 2026-11-29 "用swift代码定义一下Siri
// 快捷指令" + deep links): the intents are back on the test
// line (removed in 26F128), plus 打开线路图 below. Deep-link
// hosts on the subwaymotion:// scheme: nearest-station
// （查询最近车站）, line-map （打开线路图） — handled in
// AppDelegate applyDeepLink alongside the older hosts.

// Subway tools — Siri Shortcuts via App Intents (user 2026-11-18,
// "在设置里面加入Siri快捷指令功能").
//
// This is the iPhone's own Siri / Shortcuts app integration. There is
// NO in-app AI search box or voice parser here.
//
// 26E113 REWRITE — why the shortcuts were all dead, and what changed.
// Root cause (found 2026-11-22 by unzipping the shipped 26E112 IPA):
// the intents were compiled in (the binary carries every intent type)
// and appintentsmetadataprocessor produced a COMPLETE
// extract.actionsdata (all 6 actions, phrases, provider) — but
// build.sh passed --output "<App>.app/Metadata.appintents" and the
// processor treats --output as a PARENT directory, so the bundle
// shipped Metadata.appintents/Metadata.appintents/extract.actionsdata,
// one level deeper than the path iOS reads
// (<App>.app/Metadata.appintents/extract.actionsdata). The
// AppShortcutsProvider therefore never registered: the Shortcuts app
// listed no actions for this app, and every Settings Siri row led to
// a donation + an alert describing steps that could not work.
// build.sh now flattens the layout and FAILS THE BUILD if the
// canonical files or any intent are missing.
//
// Behaviour (26E113): the query intents (FirstTrain / LastTrain /
// Timetable / NearestStation) now ANSWER IN PLACE from the app's own
// data — perform() reads the bundled copies of the very same
// web/timetable/*.json and web/latlng/*.json files the web pages use
// (build.sh step 3b copies them verbatim and generates a small
// lines/stations index from the same routes/stations sources; no
// second hand-copied dataset) and returns the answer as the intent's
// dialog, without opening the app and without any web search.
// PlanRoute keeps the deep-link form: the routing engine lives in
// the web layer, so the intent opens the app with from/to applied
// and the search run (MapViewController.handleDeepLink, host
// "route": setNativeQuery x2 + doSearch when both are present).
// OpenSubwayTools just opens the app.
//
// The 6 shortcut ids below are the contract with the web Settings
// UI: the web posts {id} to the native "addShortcut" handler, and
// SubwayToolsShortcuts exposes the same 6 intents to Siri and the
// Shortcuts app.
//
// Style (26C101, following the user's supplied sample): plain
// AppIntent structs with title / IntentDescription / @Parameter and
// an in-process perform() — NOT OpenURLIntent (which needs iOS
// 18.0+). Plain AppIntent only needs iOS 16.0 (the app's deployment
// target), so there is no version gate: on iOS 16/17 the intents run
// the same way; openAppWhenRun (iOS 16+) and, where the SDK provides
// it, supportedModes (iOS 26+; availability-scoped) declare the
// foreground/background behaviour.

// The 6 shortcut ids (do not change — the web side posts these exact
// strings to the "addShortcut" message handler).
enum SubwayShortcutID: String, CaseIterable {
    case openApp
    case firstTrain
    case lastTrain
    case lastTrainAlert
    case nextTrainArrival
    case planRoute
    case planViaRoute
    case nearestStation
    case timetable
    case lineMap

    /// A fresh instance of the AppIntent for this shortcut, used for
    /// donation from the "addShortcut" handler.
    func makeIntent() -> any AppIntent {
        switch self {
        case .openApp: return OpenSubwayToolsIntent()
        case .firstTrain: return FirstTrainIntent()
        case .lastTrain: return LastTrainIntent()
        case .lastTrainAlert: return LastTrainAlertIntent()
        case .nextTrainArrival: return NextTrainArrivalIntent()
        case .planRoute: return PlanRouteIntent()
        case .planViaRoute: return PlanViaRouteIntent()
        case .nearestStation: return NearestStationIntent()
        case .timetable: return TimetableIntent()
        case .lineMap: return OpenLineMapIntent()
        }
    }

    /// Display name for the in-app "add to Siri" flow. Matches the
    /// shortTitles in SubwayToolsShortcuts below.
    var displayTitle: String {
        switch self {
        case .openApp: return "打开轻地铁"
        case .firstTrain: return "查询首班车"
        case .lastTrain: return "查询末班车"
        case .lastTrainAlert: return "末班车通知"
        case .nextTrainArrival: return "列车还有多久到站"
        case .planRoute: return "规划路线"
        case .planViaRoute: return "规划完整行程"
        case .nearestStation: return "最近的车站"
        case .timetable: return "查看时刻表"
        case .lineMap: return "打开线路图"
        }
    }
}

// Builds a subwaymotion:// deep link and delivers it in-process.
// Query values are percent-encoded by URLComponents (station names
// are Chinese). The hosts are fixed ASCII strings, so the fallback
// bare URL cannot fail either.
//
// Delivery mirrors the URL-open path exactly, so both entry points
// converge on MapViewController.handleDeepLink:
// - the running app is notified immediately (NotificationCenter);
// - the URL is also stashed in UserDefaults, and
//   MapViewController consumes the stash on didBecomeActive — this
//   covers a cold start, where perform() can run before the view
//   controller has registered its observer.
enum SubwayDeepLink {
    static let notification = Notification.Name("SubwayToolsDeepLink")
    static let pendingKey = "metro-pending-deeplink"

    static func url(host: String, query: [String: String] = [:]) -> URL {
        var components = URLComponents()
        components.scheme = "subwaymotion"
        components.host = host
        if !query.isEmpty {
            components.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        if let url = components.url { return url }
        // Fixed ASCII hosts make this unreachable in practice; the
        // fallback is built the same way so it cannot trap either
        // (was a force-unwrapped URL(string:) — the only force
        // unwrap in the intent path).
        var bare = URLComponents()
        bare.scheme = "subwaymotion"
        bare.host = "open"
        return bare.url ?? URL(fileURLWithPath: "/")
    }

    /// Hand a deep link to the app (called from each intent's
    /// perform()).
    static func open(_ url: URL) {
        UserDefaults.standard.set(url.absoluteString, forKey: pendingKey)
        // NotificationCenter delivers on the posting thread and the
        // handler (handleIntentDeepLink) does UIKit work, while
        // perform()'s thread is not guaranteed to be the main one —
        // post on the main queue. The pending-key check keeps the
        // didBecomeActive consume from double-applying the link if
        // it wins the race.
        if Thread.isMainThread {
            NotificationCenter.default.post(name: notification, object: nil, userInfo: ["url": url])
        } else {
            DispatchQueue.main.async {
                guard UserDefaults.standard.string(forKey: pendingKey) == url.absoluteString else { return }
                NotificationCenter.default.post(name: notification, object: nil, userInfo: ["url": url])
            }
        }
    }

    /// Read and clear the stashed deep link, if any.
    static func consumePending() -> URL? {
        guard let string = UserDefaults.standard.string(forKey: pendingKey) else { return nil }
        UserDefaults.standard.removeObject(forKey: pendingKey)
        return URL(string: string)
    }
}

// MARK: - Bundled timetable / lat-lng data (single source: web/)

/// Reads the bundled copies of web/timetable/*.json (the same files
/// the web timetable page inlines), web/latlng/latlng-*.json, and the
/// build-generated timetable/index.json (city names, line display
/// names and station lists derived by build.sh from the same
/// routes.json / stations.json sources). Loaded lazily, once, per
/// process. A city whose timetable file is absent or empty simply
/// has no entries — answers then say so instead of inventing times.
enum SubwayTimetable {
    struct DirEntry {
        let dir: String
        let first: String?
        let last: String?
    }

    static let cityOrder = ["bj", "sy", "sh", "hb", "dl", "jh", "cz", "cq", "cc", "sz", "cd", "qd", "sjz", "tj", "wx", "gz", "nj", "wh", "hz", "zz", "xa", "su", "hf", "jn", "cs", "fz", "km", "nc", "ly", "dg", "ty", "nt", "lz", "hhht", "tz", "chuzhou", "fs", "gy", "nn", "nb", "sx", "wlmq", "wz", "wuhu", "xm", "xz", "hk", "mo"]

    /// Direction-copy station name (user 2026-12-17): only a
    /// railway station takes a trailing 站 （西直门站； 朝阳站
    /// already ends in 站， never doubled); ordinary termini
    /// take none. Loop directions （内环/外环） are written as
    /// the next station from `station` on `lineKey`, same
    /// rule; without that context the ring name stands.
    /// Self-contained copies (this file compiles alone for
    /// the appex harvest): ring orientation mirrors
    /// TransferEngine.ringForwardIsInner, and the suffix
    /// list is the railway-table names not already ending
    /// in 站 (airport entries excluded — not railway
    /// stations).
    private static let ringForwardIsInner: [String: [String: Bool]] = [
        "bj": ["2": false, "10": true], "sh": ["4": true],
        "cd": ["7": false], "cq": ["0": true], "gz": ["11": false],
        "hb": ["3": true], "wh": ["12": true], "xa": ["8": false],
        "zz": ["5": true],
    ]
    private static let railwaySuffixStations: [String: [String]] = [
        "bj": ["西直门", "雄安", "雄安城际"],
        "gz": ["新塘", "庆盛"],
        "sz": ["罗湖", "福田", "布吉", "光明城", "坪山围"],
        "cd": ["犀浦"],
        "cq": ["沙坪坝"],
    ]

    static func dirStationName(city: String? = nil, dir: String,
                               lineKey: String? = nil,
                               station: String? = nil) -> String {
        var raw = dir
        if raw == "内环" || raw == "外环" {
            guard let city, let lineKey, let station,
                  let forwardInner = ringForwardIsInner[city]?[lineKey]
            else { return raw }
            let sts = stationsOnLine(city: city, key: lineKey).map { $0.name }
            guard sts.count > 1, let idx = sts.firstIndex(of: station)
            else { return raw }
            let forward = (raw == "内环") == forwardInner
            let n = sts.count
            raw = forward ? sts[(idx + 1) % n] : sts[(idx - 1 + n) % n]
        }
        if raw.hasSuffix("站") { return raw }
        let lists = city.map { [railwaySuffixStations[$0] ?? []] }
            ?? Array(railwaySuffixStations.values)
        return lists.contains(where: { $0.contains(raw) }) ? raw + "站" : raw
    }

    /// Next-train subject (user 2026-12-17 「以XX为终点的
    /// 列车」): terminus directions name the terminus;
    /// loop directions name the next station and a
    /// short-route train whose own terminus is not parsed
    /// here keep 开往X方向 — neither may claim a terminus.
    static func nextTrainSubject(city: String, dir: String,
                                 lineKey: String, station: String,
                                 forceDirection: Bool = false) -> String {
        let name = dirStationName(city: city, dir: dir,
                                  lineKey: lineKey, station: station)
        if forceDirection || dir == "内环" || dir == "外环" {
            return "开往\(name)方向的下一班列车"
        }
        return "以\(name)为终点的下一班列车"
    }

    /// Closed / deferred timetable gate (user 2026-12-18,
    /// mirror of TransferEngine.timetableHiddenReason;
    /// this file compiles alone): Beijing only, per line.
    /// Returns the spoken prompt, nil when times may show.
    /// Construction lines keep estimated first/last for
    /// non-deferred stations; only deferred stations on
    /// them are gated.
    static func timetableHiddenPrompt(city: String,
                                      station: String,
                                      lineKey: String) -> String? {
        guard city == "bj" else { return nil }
        if station == "八角游乐园" && lineKey == "1" {
            return "施工封闭，暂无时刻表"
        }
        let deferred: [String: [String]] = [
            "陶然桥": ["14"], "八角游乐园": ["1"],
            "老观里": ["T1"], "台湖西": ["YZ"],
            "昝岗": ["JXB", "DAX"],
            "雄州": ["DAX"], "大学": ["DAX"],
            "金融岛": ["DAX"], "丽泽商务区": ["DAX"],
        ]
        if deferred[station]?.contains(lineKey) == true {
            return "暂缓开通，暂无时刻表"
        }
        return nil
    }
    // AppIntents entry points (entities(for:) / entities(matching:) /
    // suggestedEntities() / perform()) can be invoked concurrently
    // by the system — e.g. tapping a Shortcuts tile resolves the
    // saved station parameters and vends picker suggestions at the
    // same time in a cold process. The load below mutates five
    // static collections, so it runs under a lock; without it two
    // threads racing into load() corrupt the dictionaries and the
    // process dies ("App 意外退出" from the Shortcuts tile).
    private static let loadLock = NSLock()
    private static var loaded = false
    private static var cityNames: [String: String] = [:]
    private static var lineNames: [String: [String: String]] = [:]
    private static var cityStations: [String: [String]] = [:]
    private static var timetables: [String: [String: [String: [DirEntry]]]] = [:]
    /// Beijing full-day departures (timetable/bj-full.json):
    /// station -> line -> app direction -> bucket ("w"/"e"
    /// departures, "sw"/"se" short-route subsets) -> minutes
    /// since 00:00. Self-contained parsing (this file compiles
    /// alone for the appex const harvest).
    private static var bjFull: [String: [String: [String: [String: [Int]]]]] = [:]
    /// Shanghai official period headways (timetable/
    /// sh-headway.json): line -> segments with period tables
    /// by day set + station -> segment index. Period times
    /// are service-day minutes (04:00 = 240 ... 28:00 = 1680).
    /// Self-contained parsing (this file compiles alone).
    struct ShPeriod {
        let from: Int
        let to: Int
        let hw: Double
        let hwDir: [String: Double]
    }
    struct ShSegment {
        let periods: [String: [ShPeriod]]
    }
    struct ShLine {
        let segments: [ShSegment]
        let stationSeg: [String: Int]
    }
    private static var shHeadway: [String: ShLine] = [:]
    /// Shanghai Fri/Sat extended last trains (sh-headway.json
    /// lastExt): line -> station -> app direction -> "HH:mm".
    /// sh.json keeps the standard Sun–Thu lasts.
    private static var shLastExt: [String: [String: [String: String]]] = [:]
    /// Shanghai Line 16 express (direct) departures
    /// (sh-headway.json express16): day group ("g1"/"g2") ->
    /// app direction -> station -> ["HH:mm", ...].
    private static var shExpress16: [String: [String: [String: [String]]]] = [:]
    private static var coords: [(city: String, station: String, lat: Double, lng: Double)] = []
    /// Station pinyin + initials (transfer/<city>/stations.json
    /// n/py/ini — the same bundled files the native transfer
    /// page searches by): city -> station -> (py, ini), both
    /// normalized to [a-z0-9]. Used only by the Siri matching
    /// fallback tiers in matchStations (homophone slips and
    /// typed initials); a city whose file is absent simply has
    /// no pinyin tier.
    private static var stationPinyin: [String: [String: (py: String, ini: String)]] = [:]

    /// 22号线 opening is unified 2026-12-26 (C65): its
    /// first/last + derived minute grid (bj.json/bj-full
    /// "22") stay out of Siri answers before that date.
    /// Self-contained copy (this file compiles alone);
    /// mirrors Dec2026MapSwitch in PlanData.swift.
    static var line22Opened: Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        guard let day = cal.date(from: DateComponents(
            year: 2026, month: 12, day: 26)) else { return false }
        return Date() >= day
    }

    /// 石家庄1号线东洋—槐安西路 2026-12-26 启用 (C73):
    /// same gate; from it timetable/sjz-20261226.json
    /// replaces line 1 whole in load() below (dual
    /// weekday / weekend-holiday firsts resolved to
    /// today, shared lasts). Self-contained copies.
    static var sjzWeekendHoliday: Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let now = Date()
        let wd = cal.component(.weekday, from: now)
        if wd == 1 || wd == 7 { return true }
        let c = cal.dateComponents([.year, .month, .day], from: now)
        let key = String(format: "%04d-%02d-%02d",
                         c.year ?? 0, c.month ?? 0, c.day ?? 0)
        // Statutory-holiday rest days 2026/2027; mirror of
        // TransferEngine.bjHolidayRestDays — keep in sync.
        return [
            "2026-01-01", "2026-01-02",
            "2026-02-16", "2026-02-17", "2026-02-18",
            "2026-02-19", "2026-02-20", "2026-02-23",
            "2026-04-06", "2026-05-01", "2026-05-04",
            "2026-05-05", "2026-06-19", "2026-09-25",
            "2026-10-01", "2026-10-02", "2026-10-05",
            "2026-10-06", "2026-10-07",
            "2027-01-01",
            "2027-02-05", "2027-02-08", "2027-02-09",
            "2027-02-10", "2027-02-11", "2027-02-12",
            "2027-04-05", "2027-05-03", "2027-05-04",
            "2027-05-05", "2027-06-09", "2027-09-15",
            "2027-10-01", "2027-10-04", "2027-10-05",
            "2027-10-06", "2027-10-07",
        ].contains(key)
    }


    /// 26D19: Beijing 22号线 statutory-holiday table
    /// bucket. Complete 2026/2027 holiday ranges +
    /// 调休 makeup workdays (国办发明电〔2025〕7号 /
    /// 〔2026〕10号, checked 2027-01-01); mirror of
    /// TransferEngine.bjHolidayDays/bjMakeupWorkDays —
    /// keep in sync. Other lines keep the pre-D19 rule.
    static func bjDayBucket(line: String, serviceDate: Date,
                            calendar: Calendar = .current)
        -> (weekend: Bool, holiday: Bool) {
        let wd = calendar.component(.weekday, from: serviceDate)
        if line == "AP" { return (wd != 6, false) }
        let weekend = wd == 1 || wd == 7
        guard line == "22" else { return (weekend, false) }
        let c = calendar.dateComponents([.year, .month, .day],
                                        from: serviceDate)
        let key = String(format: "%04d-%02d-%02d",
                         c.year ?? 0, c.month ?? 0, c.day ?? 0)
        let makeup: Set<String> = [
            "2026-01-04", "2026-02-14", "2026-02-28", "2026-05-09",
            "2026-09-20", "2026-10-10", "2027-01-31", "2027-02-14",
            "2027-05-08", "2027-09-26", "2027-10-09",
        ]
        if makeup.contains(key) { return (false, false) }
        let holidays: Set<String> = [
            "2026-01-01", "2026-01-02", "2026-01-03", "2026-02-15",
            "2026-02-16", "2026-02-17", "2026-02-18", "2026-02-19",
            "2026-02-20", "2026-02-21", "2026-02-22", "2026-02-23",
            "2026-04-04", "2026-04-05", "2026-04-06", "2026-05-01",
            "2026-05-02", "2026-05-03", "2026-05-04", "2026-05-05",
            "2026-06-19", "2026-06-20", "2026-06-21", "2026-09-25",
            "2026-09-26", "2026-09-27", "2026-10-01", "2026-10-02",
            "2026-10-03", "2026-10-04", "2026-10-05", "2026-10-06",
            "2026-10-07", "2027-01-01", "2027-01-02", "2027-01-03",
            "2027-02-05", "2027-02-06", "2027-02-07", "2027-02-08",
            "2027-02-09", "2027-02-10", "2027-02-11", "2027-02-12",
            "2027-02-13", "2027-04-03", "2027-04-04", "2027-04-05",
            "2027-05-01", "2027-05-02", "2027-05-03", "2027-05-04",
            "2027-05-05", "2027-06-09", "2027-09-15", "2027-10-01",
            "2027-10-02", "2027-10-03", "2027-10-04", "2027-10-05",
            "2027-10-06", "2027-10-07",
        ]
        return (weekend, holidays.contains(key))
    }

    static let sjzLine1NewStations = ["槐安西路", "上庄", "东上泽", "东洋"]

    static func load() {
        loadLock.lock()
        defer { loadLock.unlock() }
        guard !loaded else { return }
        loaded = true
        if let url = Bundle.main.url(forResource: "index", withExtension: "json", subdirectory: "timetable"),
           let data = try? Data(contentsOf: url),
           let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
            for (city, raw) in root {
                guard let entry = raw as? [String: Any] else { continue }
                cityNames[city] = entry["name"] as? String ?? city
                lineNames[city] = (entry["lines"] as? [String: String]) ?? [:]
                cityStations[city] = (entry["stations"] as? [String]) ?? []
            }
        }
        if let url = Bundle.main.url(forResource: "bj-full", withExtension: "json", subdirectory: "timetable"),
           let data = try? Data(contentsOf: url),
           let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
            for (station, rawLines) in root {
                guard let lines = rawLines as? [String: Any] else { continue }
                var byLine: [String: [String: [String: [Int]]]] = [:]
                for (lineKey, rawDirs) in lines {
                    if lineKey == "22", !line22Opened { continue }
                    guard let dirs = rawDirs as? [String: Any] else { continue }
                    var byDir: [String: [String: [Int]]] = [:]
                    for (dir, rawBuckets) in dirs {
                        guard let buckets = rawBuckets as? [String: Any] else { continue }
                        var b: [String: [Int]] = [:]
                        for (k, v) in buckets {
                            b[k] = (v as? [NSNumber])?.map { $0.intValue } ?? []
                        }
                        byDir[dir] = b
                    }
                    byLine[lineKey] = byDir
                }
                bjFull[station] = byLine
            }
        }
        if let url = Bundle.main.url(forResource: "sh-headway", withExtension: "json", subdirectory: "timetable"),
           let data = try? Data(contentsOf: url),
           let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
           let linesObj = root["lines"] as? [String: Any] {
            for (lineKey, rawLine) in linesObj {
                guard let lv = rawLine as? [String: Any] else { continue }
                var segments: [ShSegment] = []
                for rawSeg in (lv["segments"] as? [[String: Any]]) ?? [] {
                    var periods: [String: [ShPeriod]] = [:]
                    for (dayset, rawList) in (rawSeg["periods"] as? [String: Any]) ?? [:] {
                        var list: [ShPeriod] = []
                        for rawP in (rawList as? [Any]) ?? [] {
                            guard let a = rawP as? [Any], a.count >= 3,
                                  let f = (a[0] as? NSNumber)?.intValue,
                                  let t = (a[1] as? NSNumber)?.intValue,
                                  let h = (a[2] as? NSNumber)?.doubleValue
                            else { continue }
                            var hwDir: [String: Double] = [:]
                            if a.count >= 4, let dm = a[3] as? [String: Any] {
                                for (dk, dv) in dm {
                                    if let v = (dv as? NSNumber)?.doubleValue { hwDir[dk] = v }
                                }
                            }
                            list.append(ShPeriod(from: f, to: t, hw: h, hwDir: hwDir))
                        }
                        periods[dayset] = list
                    }
                    segments.append(ShSegment(periods: periods))
                }
                var stationSeg: [String: Int] = [:]
                for (st, sv) in (lv["stationSeg"] as? [String: Any]) ?? [:] {
                    if let i = (sv as? NSNumber)?.intValue { stationSeg[st] = i }
                }
                shHeadway[lineKey] = ShLine(segments: segments, stationSeg: stationSeg)
            }
            // Fri/Sat extended last trains (lastExt).
            for (lineKey, rawLine) in (root["lastExt"] as? [String: Any]) ?? [:] {
                guard let lv = rawLine as? [String: Any] else { continue }
                var byStation: [String: [String: String]] = [:]
                for (st, rawDirs) in lv {
                    guard let dv = rawDirs as? [String: Any] else { continue }
                    var byDir: [String: String] = [:]
                    for (dir, tv) in dv {
                        if let t = tv as? String { byDir[dir] = t }
                    }
                    if !byDir.isEmpty { byStation[st] = byDir }
                }
                if !byStation.isEmpty { shLastExt[lineKey] = byStation }
            }
            // Line 16 express departures (express16).
            for (grp, rawGrp) in (root["express16"] as? [String: Any]) ?? [:] {
                guard let gv = rawGrp as? [String: Any] else { continue }
                var byDir: [String: [String: [String]]] = [:]
                for (dir, rawSts) in gv {
                    guard let sv = rawSts as? [String: Any] else { continue }
                    var byStation: [String: [String]] = [:]
                    for (st, tv) in sv {
                        byStation[st] = (tv as? [String]) ?? []
                    }
                    byDir[dir] = byStation
                }
                shExpress16[grp] = byDir
            }
        }
        for city in cityOrder {
            if let url = Bundle.main.url(forResource: city, withExtension: "json", subdirectory: "timetable"),
               let data = try? Data(contentsOf: url),
               let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
                var stations: [String: [String: [DirEntry]]] = [:]
                for (station, rawLines) in root {
                    guard let lines = rawLines as? [String: Any] else { continue }
                    var byLine: [String: [DirEntry]] = [:]
                    for (lineKey, rawDirs) in lines {
                        if city == "bj", lineKey == "22",
                           !line22Opened { continue }
                        guard let dirs = rawDirs as? [[String: Any]] else { continue }
                        byLine[lineKey] = dirs.map { d in
                            DirEntry(dir: (d["dir"] as? String) ?? "",
                                     first: d["first"] as? String,
                                     last: d["last"] as? String)
                        }
                    }
                    stations[station] = byLine
                }
                if !stations.isEmpty { timetables[city] = stations }
            }
            if let url = Bundle.main.url(forResource: "latlng-\(city)", withExtension: "json", subdirectory: "latlng"),
               let data = try? Data(contentsOf: url),
               let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
                for (station, raw) in root {
                    if let pair = raw as? [NSNumber], pair.count == 2 {
                        coords.append((city: city, station: station, lat: pair[0].doubleValue, lng: pair[1].doubleValue))
                    }
                }
            }
            if let url = Bundle.main.url(forResource: "stations", withExtension: "json", subdirectory: "transfer/\(city)"),
               let data = try? Data(contentsOf: url),
               let arr = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] {
                var m: [String: (py: String, ini: String)] = [:]
                for e in arr {
                    if let n = e["n"] as? String {
                        m[n] = (py: normalizedPinyin(e["py"] as? String ?? ""),
                                ini: normalizedPinyin(e["ini"] as? String ?? ""))
                    }
                }
                if !m.isEmpty { stationPinyin[city] = m }
            }
        }
        // 石家庄1号线 2026-12-26 整表替换 (C73). Load
        // runs once per process; intent processes are
        // short-lived, so the midnight flip lands on the
        // next invocation.
        if line22Opened {
            var sjzStations = cityStations["sjz"] ?? []
            for name in sjzLine1NewStations
            where !sjzStations.contains(name) {
                sjzStations.append(name)
            }
            cityStations["sjz"] = sjzStations
            if let url = Bundle.main.url(
                   forResource: "sjz-20261226",
                   withExtension: "json",
                   subdirectory: "timetable"),
               let data = try? Data(contentsOf: url),
               let root = (try? JSONSerialization.jsonObject(
                   with: data)) as? [String: Any] {
                let we = sjzWeekendHoliday
                var stations = timetables["sjz"] ?? [:]
                for (station, rawLines) in root {
                    guard let lines = rawLines as? [String: Any],
                          let dirs = lines["1"] as? [[String: Any]]
                    else { continue }
                    var byLine = stations[station] ?? [:]
                    byLine["1"] = dirs.map { d in
                        DirEntry(
                            dir: (d["dir"] as? String) ?? "",
                            first: (we ? d["firstWeekendHoliday"]
                                        : d["firstWeekday"])
                                as? String,
                            last: d["last"] as? String)
                    }
                    stations[station] = byLine
                }
                timetables["sjz"] = stations
            }
        }
    }

    static func currentCity() -> String {
        let saved = UserDefaults.standard.string(forKey: "metro-city") ?? "bj"
        return cityOrder.contains(saved) ? saved : "bj"
    }

    /// Language for intent answers. Deliberately NOT SettingsLanguage /
    /// SettingsStrings (SettingsStore.swift / SettingsStrings.swift):
    /// build.sh's const-values harvest compiles this file ALONE, so any
    /// reference to types in other files breaks the harvest (and with
    /// it Siri metadata) — build #196. Logic mirrors SettingsStore +
    /// MapViewController.systemLang(); strings below are copied
    /// verbatim from SettingsStrings.swift (keep in sync if they change).
    enum IntentLanguage {
        case zhHans, zhHant, english
        var i18nIndex: Int {
            switch self {
            case .zhHans: return 0
            case .zhHant: return 1
            case .english: return 2
            }
        }
    }

    /// Effective UI language, mirroring SettingsStore: an explicit
    /// choice lives in metro-lang (gated by metro-lang-explicit),
    /// otherwise follow the system language.
    static func currentLanguage() -> IntentLanguage {
        let d = UserDefaults.standard
        var pref = "system"
        if d.bool(forKey: "metro-lang-explicit"), let l = d.string(forKey: "metro-lang") {
            pref = l
        }
        switch pref {
        case "zh-Hant": return .zhHant
        case "en": return .english
        case "zh-Hans": return .zhHans
        default: break // "system" or unknown -> follow system below
        }
        let sys = Locale.preferredLanguages.first ?? Bundle.main.preferredLocalizations.first ?? ""
        if sys.hasPrefix("zh-Hant") || sys.hasPrefix("zh-HK") || sys.hasPrefix("zh-TW") || sys.hasPrefix("zh-MO") { return .zhHant }
        if sys.hasPrefix("en") { return .english }
        return .zhHans
    }

    private static let intentStrings: [String: [String]] = [
        "siri.nearestStation.none15": ["当前1.5公里之内没有车站", "當前1.5公里之內沒有車站", "No station within 1.5 km"],
        "siri.planVia.addAsk": ["要加途径站吗？", "要加途經站嗎？", "Add a via station?"],
        "siri.planVia.ask": ["途径哪个站？", "途經哪個站？", "Which via station?"],
        "siri.planVia.askNext": ["下一个途径哪个站？", "下一個途經哪個站？", "Which via station next?"],
        "siri.planVia.moreAsk": ["还要加途径站吗？", "還要加途經站嗎？", "Add another via station?"],
        "siri.planVia.toAsk": ["到达哪个站？", "到達哪個站？", "Which destination station?"],
    ]

    /// Localised string for the few keys the intents speak. Mirrors
    /// SettingsStrings.t (vars replace {name} placeholders).
    static func intentT(_ key: String, lang: IntentLanguage, vars: [String: String] = [:]) -> String {
        let arr = intentStrings[key] ?? [key, key, key]
        var s = arr[lang.i18nIndex]
        for (k, v) in vars { s = s.replacingOccurrences(of: "{" + k + "}", with: v) }
        return s
    }

    static func cityName(_ city: String) -> String { cityNames[city] ?? city }

    static func lineName(city: String, key: String) -> String {
        lineNames[city]?[key] ?? key
    }

    /// Line keys in display order: numeric keys ascending first,
    /// then the rest alphabetically (JSON object order is not kept).
    static func sortedLineKeys(_ keys: [String]) -> [String] {
        keys.sorted { a, b in
            switch (Int(a), Int(b)) {
            case let (x?, y?): return x < y
            case (_?, nil): return true
            case (nil, _?): return false
            default: return a < b
            }
        }
    }

    /// Name variants to try for a spoken/typed station name: as
    /// given, and without a trailing 站 (users say "西局站"; the data
    /// keys are "西局").
    static func candidates(_ name: String) -> [String] {
        var out = [name]
        if name.hasSuffix("站"), name.count > 1 {
            out.append(String(name.dropLast()))
        }
        return out
    }

    // MARK: Station entity support (26H06: Siri station-name
    // parameters). The entity id is "city|station" so same-name
    // stations in different cities stay distinct.

    static func allStations() -> [(city: String, station: String)] {
        load()
        let cur = currentCity()
        let ordered = [cur] + cityOrder.filter { $0 != cur }
        var out: [(city: String, station: String)] = []
        for city in ordered {
            for st in cityStations[city] ?? [] { out.append((city, st)) }
        }
        return out
    }

    static func stationEntity(city: String, station: String) -> StationEntity {
        StationEntity(id: "\(city)|\(station)", name: station, cityKey: city)
    }

    static func entity(forID id: String) -> StationEntity? {
        load()
        let parts = id.split(separator: "|", maxSplits: 1).map(String.init)
        guard parts.count == 2, (cityStations[parts[0]] ?? []).contains(parts[1]) else { return nil }
        return stationEntity(city: parts[0], station: parts[1])
    }

    /// Match normalization for spoken/typed station names:
    /// drop whitespace (incl. full-width), zero-width chars and
    /// sentence punctuation. Dictation turns a mid-name pause
    /// into a space ("石佛 营" for 石佛营， user 2026-12-06) and
    /// adds trailing 。， — none of that is part of a station
    /// name. A few names do carry （）· qualifiers （东风（贵黔医
    /// 院）); stripping the punctuation characters (not their
    /// content) on BOTH sides keeps those names exact-matching.
    static func normalizedForMatch(_ s: String) -> String {
        let strip = CharacterSet.whitespacesAndNewlines
            .union(CharacterSet(charactersIn: "，。！？；：、·…—「」『』《》〈〉\"'“”‘’（）()【】[]{}<>"))
            .union(CharacterSet(charactersIn: "\u{200B}\u{200C}\u{200D}\u{FEFF}"))
        return s.components(separatedBy: strip).joined()
    }

    /// Pinyin strings from stations.json, reduced to [a-z0-9]
    /// (a few carry （）· qualifiers, mirroring the names).
    static func normalizedPinyin(_ s: String) -> String {
        s.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    /// Homophone aliases for Siri mistranscriptions of
    /// polyphonic station names. Only user-confirmed readings
    /// are listed (2026-12-06: 十里堡/马家堡 read pù, Siri often
    /// writes the homophone 铺； 长椿街/长阳 read cháng, Siri
    /// writes 常； 朝阳门/朝阳公园/朝阳站 read cháo, Siri
    /// writes 潮）; the pinyin tier in matchStations covers
    /// other homophone slips generically wherever the bundled
    /// py data carries the spoken reading — these entries exist
    /// because the bundled py for the targets carries the other
    /// reading (majiabao / zhang… / zhao…).
    private static let stationAliases: [String: String] = [
        "十里铺": "十里堡",
        "马家铺": "马家堡",
        "常椿街": "长椿街",
        "常阳": "长阳",
        "潮阳门": "朝阳门",
        "潮阳公园": "朝阳公园",
        "潮阳站": "朝阳站",
        // Underlying alias (display name stays 通州北关).
        "运河商务区": "通州北关",
    ]

    /// Toneless pinyin + syllable initials for a Chinese
    /// string, via the system Mandarin-Latin transliteration
    /// (no hand-built character table). Nil when the string
    /// has no Han characters or transliteration fails.
    static func pinyinForms(_ s: String) -> (py: String, ini: String)? {
        guard s.range(of: "\\p{Han}", options: .regularExpression) != nil,
              let latin = s.applyingTransform(StringTransform(rawValue: "Mandarin-Latin"), reverse: false) else { return nil }
        let plain = latin.applyingTransform(.stripDiacritics, reverse: false) ?? latin
        let syllables = plain.lowercased()
            .components(separatedBy: CharacterSet.whitespacesAndNewlines)
            .filter { !$0.isEmpty }
        guard !syllables.isEmpty else { return nil }
        let py = syllables.joined().filter { $0.isLetter || $0.isNumber }
        let ini = syllables.compactMap { $0.first }.map(String.init).joined()
        return (py, ini)
    }

    /// Pinyin fallback tier: full-pinyin equality first (a
    /// homophone mistranscription like 十里铺 transliterates to
    /// the same toneless pinyin as 十里堡's bundled py), then
    /// initials equality; typed-ASCII queries additionally get
    /// initials/pinyin prefix matches (sfy -> 石佛营）. Chinese
    /// queries get no prefix tier here — matchStations' own
    /// name prefix tier already ran.
    private static func pinyinMatches(_ q: String, city: String, names: [String]) -> [StationEntity] {
        guard let table = stationPinyin[city], !table.isEmpty else { return [] }
        let asciiOnly = q.unicodeScalars.allSatisfy { $0.isASCII }
        var queryPy = ""
        var queryIni = ""
        if asciiOnly {
            let t = normalizedPinyin(q)
            guard t.count >= 2 else { return [] }
            queryPy = t
            queryIni = t
        } else if let forms = pinyinForms(q) {
            queryPy = forms.py
            queryIni = forms.ini
        }
        guard !queryPy.isEmpty else { return [] }
        var pyExact: [StationEntity] = []
        var iniExact: [StationEntity] = []
        var iniPrefix: [StationEntity] = []
        var pyPrefix: [StationEntity] = []
        for st in names {
            guard let p = table[st], !p.py.isEmpty else { continue }
            let e = stationEntity(city: city, station: st)
            if p.py == queryPy {
                pyExact.append(e)
            } else if !queryIni.isEmpty, p.ini == queryIni {
                iniExact.append(e)
            } else if asciiOnly, queryIni.count >= 2, p.ini.hasPrefix(queryIni) {
                iniPrefix.append(e)
            } else if asciiOnly, p.py.hasPrefix(queryPy) {
                pyPrefix.append(e)
            }
        }
        if !pyExact.isEmpty { return Array(pyExact.prefix(10)) }
        if !iniExact.isEmpty { return Array(iniExact.prefix(10)) }
        if !iniPrefix.isEmpty { return Array(iniPrefix.prefix(10)) }
        return Array(pyPrefix.prefix(10))
    }

    static func entities(matching raw: String) -> [StationEntity] {
        // Dictation may hand back Traditional characters; the
        // station data is Simplified. Unknown transform -> nil ->
        // fall back to the raw string. Space/punctuation
        // normalization happens inside matchStations.
        let q = raw.applyingTransform(StringTransform(rawValue: "Traditional-Simplified"), reverse: false) ?? raw
        let result = matchStations(q)
        recordSiriQuery(raw: raw, count: result.count)
        return result
    }

    private static func matchStations(_ rawQ: String) -> [StationEntity] {
        let q = normalizedForMatch(rawQ)
        guard !q.isEmpty else { return [] }
        var variants = candidates(q)
        for v in variants {
            if let alias = stationAliases[v] {
                variants.append(normalizedForMatch(alias))
            }
        }
        // Current city ONLY (user 2026-12-03): same-name stations
        // in other cities must never surface — asking Siri for
        // 「奥体中心」used to resolve against every city's
        // 奥体中心. Same scope as suggestedEntities (current
        // city's stations), so the two paths agree.
        let cur = currentCity()
        let names = cityStations[cur] ?? []
        var exact: [StationEntity] = []
        var prefix: [StationEntity] = []
        var contains: [StationEntity] = []
        var contained: [(pos: Int, len: Int, e: StationEntity)] = []
        for st in names {
            let e = stationEntity(city: cur, station: st)
            // Compare normalized forms on both sides so a query
            // with dictation spaces/punctuation ("石佛 营。")
            // still exact-matches, and names carrying （）·
            // qualifiers match their punctuation-free typing.
            let nst = normalizedForMatch(st)
            if variants.contains(nst) {
                exact.append(e)
            } else if nst.hasPrefix(q) {
                prefix.append(e)
            } else if nst.contains(q) {
                contains.append(e)
            } else if nst.count >= 2, let r = q.range(of: nst) {
                contained.append((q.distance(from: q.startIndex, to: r.lowerBound), nst.count, e))
            }
        }
        // Exact name (incl. dropped 站 suffix) wins ALONE: mixing
        // substring hits in made Siri ask "哪一个？" for every name
        // that is a substring of another （六里桥 vs 六里桥东， 东四
        // vs 东四十条）.
        if !exact.isEmpty { return exact }
        // Siri sometimes passes a whole spoken fragment instead of
        // just the station name ("从东直门到西直门" for the from
        // parameter): a station name contained in the fragment is
        // a far better hit than substring fuzz, and returning it
        // keeps Siri from falling back to the suggested-entities
        // picker (the full alphabetical list). Earliest position
        // first, longest name breaks ties.
        if !contained.isEmpty {
            let sorted = contained.sorted { ($0.pos, -$0.len) < ($1.pos, -$1.len) }
            return Array(sorted.prefix(10).map { $0.e })
        }
        // Prefix matches next （东 -> 东直门、东单…), then the
        // pinyin tier (homophone slips like 十里铺 -> 十里堡，
        // typed initials like sfy), then substring — only a few
        // closest candidates, never the whole table; an empty
        // result lets Siri run its not-found flow instead of
        // listing stations.
        if !prefix.isEmpty { return Array(prefix.prefix(10)) }
        let pinyinHits = pinyinMatches(q, city: cur, names: names)
        if !pinyinHits.isEmpty { return pinyinHits }
        return Array(contains.prefix(10))
    }

    /// Diagnostics (26H08 Siri disambiguation hunt): what string
    /// did the system actually pass, and how many entities came
    /// back? Readable in UserDefaults "siriLastQuery" — shown in
    /// Settings > About next to the Live Activity diagnostic.
    static func recordSiriQuery(raw: String, count: Int) {
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm:ss"
        UserDefaults.standard.set("\(f.string(from: Date())) q=\(raw) n=\(count)", forKey: "siriLastQuery")
    }

    // MARK: Next last train (26H06 notifications + countdown)

    /// The soonest upcoming last-train departure at a station,
    /// across every line/direction. Times before 04:00 count as
    /// after-midnight (next day). Nil when every last train has
    /// already gone (or the station is unknown).
    static func nextLastTrain(station rawName: String, city cityOverride: String? = nil) -> (minutes: Int, line: String, dir: String, time: String, date: Date)? {
        load()
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        // One city only (user 2026-12-03): same-name stations in
        // other cities must not win over the queried station.
        let city = cityOverride ?? currentCity()
        let now = Date()
        let cal = Calendar.current
        var best: (minutes: Int, line: String, dir: String, time: String, date: Date)? = nil
        let serviceStart = serviceDayStart(now)
        if let stations = timetables[city] {
            for cand in candidates(name) {
                guard let lines = stations[cand] else { continue }
                for (lineKey, dirs) in lines {
                    if timetableHiddenPrompt(city: city,
                                             station: cand,
                                             lineKey: lineKey) != nil {
                        continue
                    }
                    for d in dirs {
                        // Fri/Sat extended last where one
                        // applies (Shanghai lastExt).
                        guard let last = effectiveLast(city: city, line: lineKey,
                                                       station: cand, dir: d.dir,
                                                       standard: d.last,
                                                       serviceStart: serviceStart) else { continue }
                        let parts = last.split(separator: ":").compactMap { Int($0) }
                        guard parts.count == 2 else { continue }
                        var comps = cal.dateComponents([.year, .month, .day], from: now)
                        comps.hour = parts[0]; comps.minute = parts[1]; comps.second = 0
                        guard var date = cal.date(from: comps) else { continue }
                        // After-midnight last: still ahead today
                        // it is the running service day's train;
                        // once past, tonight's (tomorrow's date).
                        if parts[0] < 4, date <= now { date = cal.date(byAdding: .day, value: 1, to: date) ?? date }
                        let delta = date.timeIntervalSince(now)
                        guard delta > 0 else { continue }
                        let mins = Int(delta / 60)
                        if best == nil || mins < best!.minutes {
                            best = (mins, lineName(city: city, key: lineKey), d.dir, last, date)
                        }
                    }
                }
            }
        }
        return best
    }

    /// The LATEST last-train departure of the current service day
    /// at a station, across every line/direction. The service day
    /// runs 04:00 → next 04:00 (same after-midnight rule as
    /// nextLastTrain): before 04:00 the running service day began
    /// yesterday, so a 23:17 last train at 00:12 belongs to
    /// yesterday and has already gone, while a 00:30 last train
    /// is still ahead tonight. Nil when the station is unknown
    /// or has no last-train rows. Used by LastTrainAlertIntent to
    /// answer 「末班车已过」 instead of rolling over to tomorrow's
    /// last train with a four-digit minute count.
    static func latestLastTrainToday(station rawName: String, city cityOverride: String? = nil) -> (line: String, dir: String, time: String, date: Date)? {
        load()
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        // One city only (user 2026-12-03), same as nextLastTrain.
        let city = cityOverride ?? currentCity()
        let now = Date()
        let cal = Calendar.current
        let serviceStart = cal.date(byAdding: .day,
                                     value: cal.component(.hour, from: now) < 4 ? -1 : 0,
                                     to: cal.startOfDay(for: now)) ?? now
        var latest: (line: String, dir: String, time: String, date: Date)? = nil
        if let stations = timetables[city] {
            for cand in candidates(name) {
                guard let lines = stations[cand] else { continue }
                for (lineKey, dirs) in lines {
                    if timetableHiddenPrompt(city: city,
                                             station: cand,
                                             lineKey: lineKey) != nil {
                        continue
                    }
                    for d in dirs {
                        // Fri/Sat extended last where one
                        // applies (Shanghai lastExt).
                        guard let last = effectiveLast(city: city, line: lineKey,
                                                       station: cand, dir: d.dir,
                                                       standard: d.last,
                                                       serviceStart: serviceStart) else { continue }
                        let parts = last.split(separator: ":").compactMap { Int($0) }
                        guard parts.count == 2 else { continue }
                        var comps = cal.dateComponents([.year, .month, .day], from: serviceStart)
                        comps.hour = parts[0]; comps.minute = parts[1]; comps.second = 0
                        guard var date = cal.date(from: comps) else { continue }
                        if parts[0] < 4 { date = cal.date(byAdding: .day, value: 1, to: date) ?? date }
                        if latest == nil || date > latest!.date {
                            latest = (lineName(city: city, key: lineKey), d.dir, last, date)
                        }
                    }
                }
            }
        }
        return latest
    }

    /// Every direction's last-train departure of the current
    /// service day for ONE line at a station (same 04:00 →
    /// next 04:00 service-day rule as latestLastTrainToday),
    /// earliest first. Directions with no last-train row are
    /// skipped. Used by LastTrainAlertIntent's 已过 answer so it
    /// can list both directions of the picked line instead of
    /// only the single latest one.
    static func lastTrainsToday(city: String, station rawName: String, lineKey: String) -> [(dir: String, time: String, date: Date)] {
        load()
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, let stations = timetables[city] else { return [] }
        let now = Date()
        let cal = Calendar.current
        let serviceStart = cal.date(byAdding: .day,
                                     value: cal.component(.hour, from: now) < 4 ? -1 : 0,
                                     to: cal.startOfDay(for: now)) ?? now
        var out: [(dir: String, time: String, date: Date)] = []
        for cand in candidates(name) {
            if timetableHiddenPrompt(city: city, station: cand,
                                     lineKey: lineKey) != nil {
                return []
            }
            guard let dirs = stations[cand]?[lineKey] else { continue }
            for d in dirs {
                // Fri/Sat extended last where one applies
                // (Shanghai lastExt).
                guard let last = effectiveLast(city: city, line: lineKey,
                                               station: cand, dir: d.dir,
                                               standard: d.last,
                                               serviceStart: serviceStart) else { continue }
                let parts = last.split(separator: ":").compactMap { Int($0) }
                guard parts.count == 2 else { continue }
                var comps = cal.dateComponents([.year, .month, .day], from: serviceStart)
                comps.hour = parts[0]; comps.minute = parts[1]; comps.second = 0
                guard var date = cal.date(from: comps) else { continue }
                if parts[0] < 4 { date = cal.date(byAdding: .day, value: 1, to: date) ?? date }
                out.append((d.dir, last, date))
            }
            if !out.isEmpty { break }
        }
        return out.sorted { $0.date < $1.date }
    }

    /// Next-train answer for ONE line at a station, per direction
    /// (列车还有多久到站）. The bundled timetable only carries
    /// first/last times — there is no headway data. Before the
    /// first train the answer gives the first-train time and the
    /// wait, after the last train it says 末班车已过. In between
    /// it estimates the next departure on the same grid as the
    /// in-app timetable page (template.html nextTrains): anchored
    /// at the first train with an assumed 6-minute headway,
    /// labelled 预估； when the next grid slot would pass the
    /// last train, the real last-train time is used instead.
    /// Same 04:00 → next 04:00 service-day rule as
    /// lastTrainsToday.
    static func nextTrainAnswer(city: String, station rawName: String, lineKey: String) -> String {
        load()
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let line = lineName(city: city, key: lineKey)
        guard !name.isEmpty, let stations = timetables[city] else {
            return "「\(name)」在\(line)上查不到时刻表数据。"
        }
        var dirs: [DirEntry] = []
        var matchedStation = name
        for cand in candidates(name) {
            if let rows = stations[cand]?[lineKey] { dirs = rows; matchedStation = cand; break }
        }
        for cand in candidates(name) {
            if let prompt = timetableHiddenPrompt(
                city: city, station: cand, lineKey: lineKey) {
                return "\(line)\(cand)站：\(prompt)。"
            }
        }
        guard !dirs.isEmpty else {
            return "「\(name)」在\(line)上查不到时刻表数据。"
        }
        let now = Date()
        let cal = Calendar.current
        let serviceStart = cal.date(byAdding: .day,
                                     value: cal.component(.hour, from: now) < 4 ? -1 : 0,
                                     to: cal.startOfDay(for: now)) ?? now
        func serviceDate(_ time: String?) -> Date? {
            guard let time else { return nil }
            let parts = time.split(separator: ":").compactMap { Int($0) }
            guard parts.count == 2 else { return nil }
            var comps = cal.dateComponents([.year, .month, .day], from: serviceStart)
            comps.hour = parts[0]; comps.minute = parts[1]; comps.second = 0
            guard var date = cal.date(from: comps) else { return nil }
            if parts[0] < 4 { date = cal.date(byAdding: .day, value: 1, to: date) ?? date }
            return date
        }
        var parts: [String] = []
        for d in dirs {
            // Fri/Sat extended last where one applies
            // (Shanghai lastExt).
            let effLast = effectiveLast(city: city, line: lineKey,
                                        station: matchedStation, dir: d.dir,
                                        standard: d.last,
                                        serviceStart: serviceStart)
            let firstDate = serviceDate(d.first)
            let lastDate = serviceDate(effLast)
            if let lastDate, now > lastDate, let last = effLast {
                parts.append("开往\(dirStationName(city: city, dir: d.dir, lineKey: lineKey, station: matchedStation))方向末班车已过（\(last)）")
            } else if let firstDate, now < firstDate, let first = d.first {
                let mins = max(1, Int(firstDate.timeIntervalSince(now) / 60))
                parts.append("开往\(dirStationName(city: city, dir: d.dir, lineKey: lineKey, station: matchedStation))方向首班车还没发车，首班发车\(first)，还有约\(mins)分钟发车")
            } else if city == "bj",
                      let buckets = bjFull[matchedStation]?[lineKey]?[d.dir],
                      let full = fullNextDeparture(buckets: buckets,
                                                   lineKey: lineKey,
                                                   serviceStart: serviceStart,
                                                   now: now,
                                                   officialFirst: d.first,
                                                   officialLast: effLast) {
                // Beijing full-day table (bj-full.json): real
                // departure, no 预估 label; 区间车 flagged.
                var seg = "\(nextTrainSubject(city: city, dir: d.dir, lineKey: lineKey, station: matchedStation, forceDirection: full.isShort))还有约\(full.mins)分钟发车（\(full.timeText)"
                if full.isLast { seg += "，末班车" }
                if full.isShort { seg += "，区间车" }
                seg += "）"
                parts.append(seg)
            } else if let firstDate, let lastDate {
                // In service: estimate the next departure on the
                // same grid the in-app timetable page uses
                // (template.html nextTrains): anchored at the
                // first train, assumed 6-minute headway, labelled
                // 预估. When the next grid slot would pass the
                // last train, the real last-train time is used
                // instead (no estimate label).
                // Shanghai uses its official period headways
                // (sh-headway.json); elsewhere the assumed
                // 6-minute grid. Walk from the first train by
                // the headway in force at each departure.
                let hwAt = shHeadwayAt(lineKey: lineKey, station: matchedStation,
                                       dir: d.dir, serviceStart: serviceStart)
                    ?? syLine1HeadwayAt(city: city, lineKey: lineKey,
                                        station: matchedStation,
                                        dir: d.dir, serviceStart: serviceStart)
                var next = firstDate
                var steps = 0
                while next < now && steps < 4000 {
                    let svcMin = next.timeIntervalSince(serviceStart) / 60
                    next = next.addingTimeInterval(max(0.5, hwAt?(svcMin) ?? 6) * 60)
                    steps += 1
                }
                var isRealLast = false
                if next >= lastDate {
                    next = lastDate
                    isRealLast = true
                }
                // Shanghai Line 16: the official express
                // (direct) departures are real trains — when
                // the next one beats the grid estimate, answer
                // with it, labelled 直达车. Day groups as in
                // the app: g1 (peak extras) Mon–Fri, g2
                // (hourly) Sat/Sun; the official page does not
                // label them.
                var expressNext: Date? = nil
                if city == "sh", lineKey == "16" {
                    let wd = cal.component(.weekday, from: serviceStart)
                    let grp = (wd == 1 || wd == 7) ? "g2" : "g1"
                    if let times = shExpress16[grp]?[d.dir]?[matchedStation] {
                        expressNext = times.compactMap { serviceDate($0) }
                            .filter { $0 >= now }.min()
                    }
                }
                if let expressNext, expressNext <= next {
                    let mins = max(1, Int((expressNext.timeIntervalSince(now) / 60).rounded(.up)))
                    let hh = cal.component(.hour, from: expressNext)
                    let mm = cal.component(.minute, from: expressNext)
                    let timeText = String(format: "%02d:%02d", hh, mm)
                    parts.append("\(nextTrainSubject(city: city, dir: d.dir, lineKey: lineKey, station: matchedStation, forceDirection: true))还有约\(mins)分钟发车（\(timeText)，直达车）")
                    continue
                }
                let mins = max(1, Int((next.timeIntervalSince(now) / 60).rounded(.up)))
                let hh = cal.component(.hour, from: next)
                let mm = cal.component(.minute, from: next)
                let timeText = String(format: "%02d:%02d", hh, mm)
                if isRealLast {
                    parts.append("\(nextTrainSubject(city: city, dir: d.dir, lineKey: lineKey, station: matchedStation))还有约\(mins)分钟发车（\(timeText)，末班车）")
                } else {
                    parts.append("\(nextTrainSubject(city: city, dir: d.dir, lineKey: lineKey, station: matchedStation))还有约\(mins)分钟发车（\(timeText)，预估）")
                }
            } else if d.first != nil || effLast != nil {
                var seg = "开往\(dirStationName(city: city, dir: d.dir, lineKey: lineKey, station: matchedStation))方向正在运营"
                if let first = d.first { seg += "，首班\(first)" }
                if let last = effLast { seg += "，末班\(last)" }
                parts.append(seg)
            }
            // Both null = that direction does not run from this
            // station — skipped, as everywhere else.
        }
        if parts.isEmpty {
            return "\(line)\(name)站：这个站的时刻表数据暂时还没有。"
        }
        return "\(line)\(name)站：" + parts.joined(separator: "；") + "。如遇大型活动及天气临时调整，请查询官方信息。"
    }

    /// Start (00:00) of the service day containing `now`
    /// (04:00 rule: before 04:00 belongs to yesterday).
    private static func serviceDayStart(_ now: Date) -> Date {
        let cal = Calendar.current
        return cal.date(byAdding: .day,
                        value: cal.component(.hour, from: now) < 4 ? -1 : 0,
                        to: cal.startOfDay(for: now)) ?? now
    }

    /// Shanghai Fri/Sat extended last train (sh-headway.json
    /// lastExt) for one direction of the service day starting
    /// at `serviceStart`, when that service day is Friday or
    /// Saturday; nil otherwise (caller keeps the standard
    /// Sun–Thu last). The extended last only wins when it is
    /// actually later (service-day minutes).
    private static func shExtLast(line: String, station: String, dir: String,
                                  standard: String?, serviceStart: Date) -> String? {
        let wd = Calendar.current.component(.weekday, from: serviceStart) // 1=Sun ... 7=Sat
        guard wd == 6 || wd == 7,
              let ext = shLastExt[line]?[station]?[dir] else { return nil }
        func svc(_ s: String?) -> Int? {
            guard let s else { return nil }
            let p = s.split(separator: ":").compactMap { Int($0) }
            guard p.count == 2 else { return nil }
            let m = p[0] * 60 + p[1]
            return m < 240 ? m + 1440 : m
        }
        if let std = svc(standard), let extM = svc(ext), extM <= std { return nil }
        return ext
    }

    /// Effective last-train time string for one direction:
    /// the Fri/Sat extended last where one applies (Shanghai
    /// lastExt), else the standard last from sh.json.
    private static func effectiveLast(city: String, line: String, station: String,
                                      dir: String, standard: String?,
                                      serviceStart: Date) -> String? {
        guard city == "sh" else { return standard }
        return shExtLast(line: line, station: station, dir: dir,
                         standard: standard, serviceStart: serviceStart) ?? standard
    }

    /// Shanghai headway lookup: service-minute (since the
    /// service day's 00:00; after-midnight departures run past
    /// 1440) -> minutes between trains. Day set by service
    /// date: Fri/Sat late window uses the extended table when
    /// present; Sat/Sun weekend; Friday its own table where
    /// published; else weekday. Nil without data (caller
    /// keeps the 6-minute grid).
    private static func shHeadwayAt(lineKey: String, station: String,
                                    dir: String, serviceStart: Date)
        -> ((Double) -> Double)? {
        guard let hl = shHeadway[lineKey],
              let segIdx = hl.stationSeg[station],
              hl.segments.indices.contains(segIdx) else { return nil }
        let seg = hl.segments[segIdx]
        let wd = Calendar.current.component(.weekday, from: serviceStart) // 1=Sun ... 7=Sat
        let base: [ShPeriod]?
        if wd == 1 || wd == 7 {
            base = seg.periods["we"] ?? seg.periods["wd"]
        } else if wd == 6, let fri = seg.periods["fri"] {
            base = fri
        } else {
            base = seg.periods["wd"]
        }
        guard let base = base, !base.isEmpty else { return nil }
        let ext = (wd == 6 || wd == 7) ? seg.periods["ext"] : nil
        let extFrom = ext?.first.map { Double($0.from) } ?? .infinity
        func pick(_ periods: [ShPeriod], _ t: Double) -> Double {
            for p in periods where t >= Double(p.from) && t < Double(p.to) {
                return p.hwDir[dir] ?? p.hw
            }
            let last = periods[periods.count - 1]
            return last.hwDir[dir] ?? last.hw
        }
        return { t in
            if let ext = ext, t >= extFrom { return pick(ext, t) }
            return pick(base, t)
        }
    }

    /// Shenyang Line 1 大小交路 headway (26C35, mirror of
    /// WidgetData.syLine1HeadwayAt): east of 东大营街 only
    /// big-routing trains run, grid doubles there; weekday
    /// peaks official minimums 3/6 and 4/8, else the
    /// assumed 6-minute grid (预估). Nil elsewhere.
    private static func syLine1HeadwayAt(city: String, lineKey: String,
                                         station: String, dir: String,
                                         serviceStart: Date)
        -> ((Double) -> Double)? {
        guard city == "sy", lineKey == "1" else { return nil }
        let eastOnly: Set<String> = ["农业大学", "前陵", "东陵公园",
                                     "水泉", "伯官北大街", "植物园", "双马"]
        let factor: Double = (eastOnly.contains(station)
            || (station == "东大营街" && dir == "双马")) ? 2 : 1
        let wd = Calendar.current.component(.weekday, from: serviceStart)
        let weekend = wd == 1 || wd == 7
        return { t in
            if !weekend, t >= 420, t < 570 { return 3 * factor }
            if !weekend, t >= 1020, t < 1170 { return 4 * factor }
            return 6 * factor
        }
    }

    /// Next real departure from one bj-full.json direction
    /// bucket set, in service-day terms (serviceStart is the
    /// 04:00-rule day start; after-midnight minutes <240 roll
    /// past 1440). Weekday/weekend follows the service date.
    /// Nil when the bucket has no upcoming departure — the
    /// caller then keeps the grid estimate.
    private static func fullNextDeparture(buckets: [String: [Int]],
                                          lineKey: String,
                                          serviceStart: Date, now: Date,
                                          officialFirst: String? = nil,
                                          officialLast: String? = nil)
        -> (timeText: String, mins: Int, isLast: Bool, isShort: Bool)? {
        let cal = Calendar.current
        // B62: 首都机场线 w=周五表, e=周一至周四+双休日表.
        // 26D19: 22号线 statutory holiday -> "h"/"sh"
        // bucket, 调休 makeup -> weekday table.
        let bucket = bjDayBucket(line: lineKey,
                                 serviceDate: serviceStart,
                                 calendar: cal)
        let weekend = bucket.weekend
        var raw = bucket.holiday ? (buckets["h"] ?? [])
            : (buckets[weekend ? "e" : "w"] ?? [])
        var short = Set(bucket.holiday ? (buckets["sh"] ?? [])
            : (buckets[weekend ? "se" : "sw"] ?? []))
        if raw.isEmpty {
            raw = buckets[weekend ? "w" : "e"] ?? []
            short = Set(buckets[weekend ? "sw" : "se"] ?? [])
        }
        guard !raw.isEmpty else { return nil }
        func svc(_ m: Int) -> Int { m < 240 ? m + 1440 : m }
        func mins(_ s: String?) -> Int? {
            guard let s else { return nil }
            let p = s.split(separator: ":").compactMap { Int($0) }
            return p.count == 2 ? p[0] * 60 + p[1] : nil
        }
        var deps = raw.map(svc).sorted()
        // Truncated/shifted harvest lists (e.g. 人民大学 12号线
        // weekday ending 19:03 vs official 23:36) must not
        // answer — same coverage rule as the app; caller keeps
        // the grid estimate.
        if let f0 = mins(officialFirst), let l0 = mins(officialLast) {
            let f = svc(f0)
            var l = svc(l0)
            if l < f { l += 1440 }
            deps = deps.filter { $0 >= f - 90 && $0 <= l + 90 }
            if deps.isEmpty
                || (deps.min() ?? Int.max) > f + 60
                || (deps.max() ?? Int.min) < l - 60 {
                return nil
            }
        }
        let shortSvc = Set(short.map(svc))
        let nowSvc = now.timeIntervalSince(serviceStart) / 60
        guard let dep = deps.first(where: { Double($0) >= nowSvc }) else { return nil }
        let v = ((dep % 1440) + 1440) % 1440
        return (String(format: "%02d:%02d", v / 60, v % 60),
                max(1, Int((Double(dep) - nowSvc).rounded(.up))),
                dep == deps.last, shortSvc.contains(dep))
    }

    // MARK: Line entity support (26H08 末班车提醒)
    // The 末班车提醒 intent asks 线路 first, then 车站. Same bundled
    // data as above; no new sources. Kept self-contained
    // (Foundation only) so the const-values harvest still compiles
    // this file alone.

    /// Line keys that have timetable rows in a city, display order.
    static func lineKeys(city: String) -> [String] {
        load()
        var keys = Set<String>()
        for (_, lines) in timetables[city] ?? [:] { keys.formUnion(lines.keys) }
        return sortedLineKeys(Array(keys))
    }

    static func lineEntity(city: String, key: String) -> LineEntity {
        LineEntity(id: "\(city)|\(key)", name: lineName(city: city, key: key), cityKey: city)
    }

    static func lineEntity(forID id: String) -> LineEntity? {
        load()
        let parts = id.split(separator: "|", maxSplits: 1).map(String.init)
        guard parts.count == 2, lineKeys(city: parts[0]).contains(parts[1]) else { return nil }
        return lineEntity(city: parts[0], key: parts[1])
    }

    /// All lines of the current city (LineQuery suggestions — the
    /// Siri voice path matches speech against this list).
    static func currentCityLines() -> [LineEntity] {
        load()
        let cur = currentCity()
        return lineKeys(city: cur).map { lineEntity(city: cur, key: $0) }
    }

    // MARK: Pending line selection (26H08 末班车提醒: after the
    // line is picked, the station list shows only that line's
    // stations). suggestedEntities() cannot see sibling parameter
    // values, so LineQuery records the resolved line here (with a
    // timestamp) and StationQuery.suggestedEntities() filters by
    // it while it is fresh. LastTrainAlertIntent.perform() clears
    // it; the short TTL keeps an abandoned flow from leaking the
    // filter into the other station intents （查询首/末班车， 规划路线）
    // that share StationQuery. Only LastTrainAlertIntent has a
    // LineEntity parameter, so the record can only be written
    // inside that flow.
    private static let pendingLineCityKey = "metro-pendingLineCity"
    private static let pendingLineKeyKey = "metro-pendingLineKey"
    private static let pendingLineAtKey = "metro-pendingLineAt"
    private static let pendingLineTTL: TimeInterval = 300

    static func recordLineSelection(city: String, key: String) {
        let d = UserDefaults.standard
        d.set(city, forKey: pendingLineCityKey)
        d.set(key, forKey: pendingLineKeyKey)
        d.set(Date().timeIntervalSince1970, forKey: pendingLineAtKey)
    }

    static func clearLineSelection() {
        let d = UserDefaults.standard
        d.removeObject(forKey: pendingLineCityKey)
        d.removeObject(forKey: pendingLineKeyKey)
        d.removeObject(forKey: pendingLineAtKey)
    }

    /// The freshly picked line, if any (nil once the TTL lapses).
    static func pendingLineSelection() -> (city: String, key: String)? {
        let d = UserDefaults.standard
        guard let city = d.string(forKey: pendingLineCityKey),
              let key = d.string(forKey: pendingLineKeyKey) else { return nil }
        let at = d.double(forKey: pendingLineAtKey)
        guard at > 0, Date().timeIntervalSince1970 - at <= pendingLineTTL else { return nil }
        return (city, key)
    }

    /// Stations of one line in line order, from the bundled
    /// transfer/<city>/routes.json (the same file the native
    /// transfer page loads). Names not in the timetable index are
    /// dropped so every returned entity stays resolvable through
    /// entity(forID:). Falls back to timetable membership (in
    /// cityStations order) when routes.json is unavailable.
    static func stationsOnLine(city: String, key: String) -> [StationEntity] {
        load()
        let known = Set(cityStations[city] ?? [])
        if let url = Bundle.main.url(forResource: "routes", withExtension: "json", subdirectory: "transfer/\(city)"),
           let data = try? Data(contentsOf: url),
           let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
           let lines = root["lines"] as? [String: Any],
           let line = lines[key] as? [String: Any],
           let names = line["stations"] as? [String] {
            let out = names.filter { known.contains($0) }
                .map { stationEntity(city: city, station: $0) }
            if !out.isEmpty { return out }
        }
        return (cityStations[city] ?? [])
            .filter { timetables[city]?[$0]?[key] != nil }
            .map { stationEntity(city: city, station: $0) }
    }

    /// Lines matching a spoken/typed name ("10号线", "昌平线", "S1线").
    /// Current city ONLY (user 2026-12-03) — same scope as
    /// LineQuery.suggestedEntities (currentCityLines); exact
    /// name/key hits win alone.
    static func lines(matching raw: String) -> [LineEntity] {
        load()
        let q = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: CharacterSet.whitespacesAndNewlines
                .union(CharacterSet(charactersIn: "，。！？；：")))
            .joined()
        guard !q.isEmpty else { return [] }
        let city = currentCity()
        var exact: [LineEntity] = []
        var fuzzy: [LineEntity] = []
        for key in lineKeys(city: city) {
            let name = lineName(city: city, key: key)
            let e = lineEntity(city: city, key: key)
            if name == q || key == q || q == key + "号线" {
                exact.append(e)
            } else if name.contains(q) || q.contains(name) {
                fuzzy.append(e)
            }
        }
        return exact.isEmpty ? Array(fuzzy.prefix(10)) : exact
    }

    // MARK: Station query — first/last per line and direction

    /// Which times a station answer lists. 查询首班车 asks for
    /// first trains only, 查询末班车 for last trains only
    /// (user direction 2026-11-30); 查看时刻表 keeps both.
    enum StationAnswerMode {
        case firstOnly, lastOnly, both
    }

    /// Station answer for ONE city (user 2026-12-03): the entity
    /// intents pass the picked station's own city; the free-text
    /// path defaults to the current city. Same-name stations in
    /// other cities are never listed — asking for 「奥体中心」
    /// used to read out every city's 奥体中心.
    static func stationAnswer(_ rawName: String, city cityOverride: String? = nil, mode: StationAnswerMode = .both) -> String {
        load()
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty { return "请告诉我要查询的车站名称。" }
        let cur = currentCity()
        let city = cityOverride ?? cur
        if let tt = timetables[city] {
            for cand in candidates(name) where tt[cand] != nil {
                return sectionText(city: city, station: cand, noteCity: city != cur, mode: mode)
            }
        }
        // Fuzzy fallback (2026-12-06): dictation spaces ("石佛
        // 营") and homophone slips （十里铺 for 十里堡） miss the
        // exact lookup above — resolve through the same
        // tiered matcher the entity query uses. Current-city
        // scoped, like matchStations; only when the answer's
        // city IS the current city (entity intents pass a
        // canonical name and never reach here).
        if city == cur, let hit = matchStations(name).first {
            return sectionText(city: city, station: hit.name, noteCity: false, mode: mode)
        }
        // A real station of this city, but with no timetable
        // rows (its city has no data yet, or the station itself
        // is one of the known gaps — e.g. Qingdao Line 6 middle
        // stations): say so plainly, never invent times.
        let list = cityStations[city] ?? []
        if candidates(name).contains(where: { list.contains($0) }) {
            return "「\(name)」是\(cityName(city))的车站，这个站的时刻表数据暂时还没有，查不到首末班车。"
        }
        // Not in this city at all, but a real station elsewhere:
        // name its city and point at the city switch instead of
        // answering with another city's times.
        for other in cityOrder where other != city {
            let otherList = cityStations[other] ?? []
            if candidates(name).contains(where: { otherList.contains($0) }) {
                return "「\(name)」是\(cityName(other))的车站，当前城市是\(cityName(city))，请先在轻地铁里切换城市再查。"
            }
        }
        return "没有找到「\(name)」这个车站，请确认站名后再试一次。"
    }

    private static func sectionText(city: String, station: String, noteCity: Bool, mode: StationAnswerMode = .both) -> String {
        let lines = timetables[city]?[station] ?? [:]
        let serviceStart = serviceDayStart(Date())
        var parts: [String] = []
        for key in sortedLineKeys(Array(lines.keys)) {
            if let prompt = timetableHiddenPrompt(
                city: city, station: station, lineKey: key) {
                parts.append("\(lineName(city: city, key: key))\(prompt)")
                continue
            }
            for d in lines[key] ?? [] {
                // Fri/Sat extended last where one applies
                // (Shanghai lastExt).
                let effLast = effectiveLast(city: city, line: key,
                                            station: station, dir: d.dir,
                                            standard: d.last,
                                            serviceStart: serviceStart)
                switch mode {
                case .firstOnly:
                    if let f = d.first {
                        parts.append("\(lineName(city: city, key: key))开往\(dirStationName(city: city, dir: d.dir, lineKey: key, station: station))方向，首班车\(f)")
                    }
                case .lastOnly:
                    if let l = effLast {
                        parts.append("\(lineName(city: city, key: key))开往\(dirStationName(city: city, dir: d.dir, lineKey: key, station: station))方向，末班车\(l)")
                    }
                case .both:
                    if let f = d.first, let l = effLast {
                        parts.append("\(lineName(city: city, key: key))开往\(dirStationName(city: city, dir: d.dir, lineKey: key, station: station))方向，首班车\(f)，末班车\(l)")
                    } else if let l = effLast {
                        parts.append("\(lineName(city: city, key: key))开往\(dirStationName(city: city, dir: d.dir, lineKey: key, station: station))方向，末班车\(l)（首班时间暂无记录）")
                    } else if let f = d.first {
                        parts.append("\(lineName(city: city, key: key))开往\(dirStationName(city: city, dir: d.dir, lineKey: key, station: station))方向，首班车\(f)")
                    }
                }
                // Both null = that direction does not run from this
                // station (the outward direction at a terminus) —
                // skipped, exactly as the web timetable page shows.
            }
        }
        let head = noteCity ? "\(cityName(city)) · \(station)站：" : "\(station)站："
        if parts.isEmpty {
            return head + "这个站的时刻表数据暂时还没有。"
        }
        return head + parts.joined(separator: "；") + "。"
    }

    // MARK: Line query — first/last from the line's termini

    /// TimetableIntent entry point: the parameter accepts a line
    /// ("1号线" / "大兴机场线" / "1") or a station name. A line
    /// match in the CURRENT city wins (user 2026-12-03: only the
    /// current city's lines/stations are answered); otherwise
    /// the text is treated as a station query (also current-city
    /// scoped via stationAnswer).
    static func lineOrStationAnswer(_ raw: String) -> String {
        load()
        let q = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty { return "请告诉我要查询的线路或车站名称。" }
        let cur = currentCity()
        if let key = matchLineKey(city: cur, query: q) {
            return lineSummary(city: cur, key: key)
        }
        return stationAnswer(q)
    }

    private static func matchLineKey(city: String, query: String) -> String? {
        let names = lineNames[city] ?? [:]
        for (key, name) in names where name == query || key == query {
            return key
        }
        if query.hasSuffix("号线") {
            let bare = String(query.dropLast(2))
            if names[bare] != nil { return bare }
        }
        return nil
    }

    private static func lineSummary(city: String, key: String) -> String {
        let name = lineName(city: city, key: key)
        guard let tt = timetables[city], !tt.isEmpty else {
            return "\(cityName(city))的时刻表正在整理，暂时还查不到\(name)的首末班车。"
        }
        let serviceStart = serviceDayStart(Date())
        // Termini = the direction targets used by this line.
        var termini: [String] = []
        for (_, lines) in tt {
            for d in lines[key] ?? [] where !termini.contains(d.dir) {
                termini.append(d.dir)
            }
        }
        var parts: [String] = []
        if !termini.isEmpty, termini.allSatisfy({ $0 == "内环" || $0 == "外环" }) {
            // Loop line: report one real station's two directions.
            let sample = tt.keys.filter { tt[$0]?[key] != nil }.sorted().first
            if let s = sample {
                for d in tt[s]?[key] ?? [] {
                    let effLast = effectiveLast(city: city, line: key,
                                                station: s, dir: d.dir,
                                                standard: d.last,
                                                serviceStart: serviceStart)
                    if let f = d.first, let l = effLast {
                        parts.append("\(dirStationName(city: city, dir: d.dir, lineKey: key, station: s))方向，首班车\(f)，末班车\(l)")
                    }
                }
                if !parts.isEmpty {
                    return "\(cityName(city))\(name)（环线），以\(s)站为例：" + parts.joined(separator: "；") + "。"
                }
            }
        }
        for t in termini.sorted() {
            for d in tt[t]?[key] ?? [] {
                let effLast = effectiveLast(city: city, line: key,
                                            station: t, dir: d.dir,
                                            standard: d.last,
                                            serviceStart: serviceStart)
                if let f = d.first, let l = effLast {
                    parts.append("从\(t)站开往\(dirStationName(city: city, dir: d.dir, lineKey: key, station: t))方向，首班车\(f)，末班车\(l)")
                } else if let l = effLast {
                    parts.append("从\(t)站开往\(dirStationName(city: city, dir: d.dir, lineKey: key, station: t))方向，末班车\(l)（首班时间暂无记录）")
                }
            }
        }
        if parts.isEmpty {
            return "\(cityName(city))\(name)的时刻表数据暂时还没有。"
        }
        return "\(cityName(city))\(name)首末班车：" + parts.joined(separator: "；") + "。"
    }

    // MARK: Nearest station (lat/lng, same data as the web 附近车站）

    /// GCJ-02 -> WGS-84 for device fixes. CoreLocation returns
    /// GCJ-02-shifted coordinates in mainland China, while the
    /// bundled latlng-*.json station coords are WGS-84 — comparing
    /// them raw puts every distance off by the local GCJ shift
    /// (~300–600 m). Self-contained copy of the transform (this
    /// file compiles alone for the appex harvest; the app-side
    /// twin is deviceCoordToWGS84 in RealMapView.swift).
    /// Out-of-China coords pass through unchanged.
    static func wgs84FromDevice(lat: Double, lng: Double) -> (lat: Double, lng: Double) {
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
        func wgsToGCJ(_ lat: Double, _ lng: Double) -> (lat: Double, lng: Double) {
            if outOfChina(lat, lng) { return (lat, lng) }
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
            return (lat + dLat, lng + dLng)
        }
        var wLat = lat, wLng = lng
        for _ in 0..<3 {
            let g = wgsToGCJ(wLat, wLng)
            wLat -= g.lat - lat
            wLng -= g.lng - lng
        }
        return (wLat, wLng)
    }

    static func nearestAnswer(location: CLLocation) -> String {
        load()
        let w = wgs84FromDevice(lat: location.coordinate.latitude, lng: location.coordinate.longitude)
        let loc = CLLocation(latitude: w.lat, longitude: w.lng)
        var best: (city: String, station: String, distance: CLLocationDistance)?
        for c in coords {
            let d = loc.distance(from: CLLocation(latitude: c.lat, longitude: c.lng))
            if best == nil || d < best!.distance {
                best = (city: c.city, station: c.station, distance: d)
            }
        }
        guard let b = best else {
            return "暂时查不到附近的车站，请打开轻地铁查看附近车站。"
        }
        // 26H08 (user): beyond 1.5 km the answer is just "no station
        // within 1.5 km" instead of naming a far-away station.
        // b.distance is the straight-line CLLocationDistance
        // (metres) to the nearest station in the bundled lat/lng
        // table — the same value formatted into the answer below.
        if b.distance > 1500 {
            return intentT("siri.nearestStation.none15", lang: currentLanguage())
        }
        let distText: String
        if b.distance < 1000 {
            distText = "约\(Int((b.distance / 10).rounded() * 10))米"
        } else {
            distText = String(format: "约%.1f公里", b.distance / 1000)
        }
        return "离你最近的车站是\(cityName(b.city))的\(b.station)站，\(distText)。"
    }
}

// MARK: - One-shot location for NearestStationIntent

/// CLLocationManager one-shot fetch with a 12 s timeout. All manager
/// interaction happens on the main queue (its delegate callbacks are
/// delivered there). The static `active` box keeps the instance
/// alive until the continuation resumes.
final class OneShotLocation: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocation?, Never>?
    private let lock = NSLock()
    private static var active: OneShotLocation?

    static var authorizationStatus: CLAuthorizationStatus {
        CLLocationManager().authorizationStatus
    }

    static func fetch() async -> CLLocation? {
        let box = OneShotLocation()
        active = box
        return await withCheckedContinuation { cont in
            box.begin(cont)
        }
    }

    private func begin(_ cont: CheckedContinuation<CLLocation?, Never>) {
        continuation = cont
        DispatchQueue.main.async { [self] in
            manager.delegate = self
            manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
            if manager.authorizationStatus == .notDetermined {
                manager.requestWhenInUseAuthorization()
            }
            manager.requestLocation()
        }
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 12_000_000_000)
            self?.finish(nil)
        }
    }

    private func finish(_ location: CLLocation?) {
        lock.lock()
        let cont = continuation
        continuation = nil
        lock.unlock()
        OneShotLocation.active = nil
        cont?.resume(returning: location)
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        finish(locations.last)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        finish(nil)
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted {
            finish(nil)
        }
    }
}

// MARK: - Intents

// Station as an AppEntity (26H06, user direction): Siri can
// then fill the station from speech — "轻地铁查询东四十条末班车"
// resolves 东四十条 through StationQuery. suggestedEntities
// carries ALL of the current city's stations (no cap — device
// evidence 2026-11-29: the Siri voice path never calls
// entities(matching:), it matches speech against the suggested
// list as its vocabulary, so a capped list leaves stations like
// 石佛营 unrecognisable and Siri falls back to listing the
// whole table). Matching is current-city ONLY everywhere
// (user 2026-12-03): entities(matching:) searches the same
// current-city scope, so same-name stations in other cities
// never resolve.
struct StationEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "车站"
    static var defaultQuery = StationQuery()
    var id: String
    var name: String
    var cityKey: String
    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(SubwayTimetable.cityName(cityKey))")
    }
}

struct StationQuery: EntityStringQuery {
    func entities(for ids: [String]) async throws -> [StationEntity] {
        ids.compactMap { SubwayTimetable.entity(forID: $0) }
    }
    func entities(matching s: String) async throws -> [StationEntity] {
        SubwayTimetable.entities(matching: s)
    }
    func suggestedEntities() async throws -> [StationEntity] {
        SubwayTimetable.load()
        // 末班车提醒 flow: a line was just picked (LineQuery
        // recorded it) — show only that line's stations, in line
        // order. The record is short-lived and cleared by
        // LastTrainAlertIntent.perform(), so the other station
        // intents keep the full-city list below.
        if let pending = SubwayTimetable.pendingLineSelection() {
            let lineStations = SubwayTimetable.stationsOnLine(city: pending.city, key: pending.key)
            if !lineStations.isEmpty {
                let f = DateFormatter()
                f.dateFormat = "MM-dd HH:mm:ss"
                UserDefaults.standard.set("\(f.string(from: Date())) n=\(lineStations.count)", forKey: "siriLastSuggested")
                return lineStations
            }
        }
        let cur = SubwayTimetable.currentCity()
        let result = SubwayTimetable.allStations()
            .filter { $0.city == cur }
            .map { SubwayTimetable.stationEntity(city: $0.city, station: $0.station) }
        // Diagnostics: pair with siriLastQuery to tell whether the
        // system even called entities(matching:) (see recordSiriQuery).
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm:ss"
        UserDefaults.standard.set("\(f.string(from: Date())) n=\(result.count)", forKey: "siriLastSuggested")
        return result
    }
}


// MARK: - Siri AI / Apple Intelligence (2026-12-11, user "接")
// Apple publishes no transit assistant schema; the applicable
// Siri-AI surface is: (1) the system.search schema intent below
// (natural-language in-app search), (2) StationEntity as an
// IndexedEntity so Siri/Spotlight semantic search can find and
// act on stations, (3) an OpenIntent so a found station opens
// in-app. The existing AppShortcut phrases stay for classic Siri.
@available(iOS 18.0, *)
extension StationEntity: IndexedEntity {
    var attributeSet: CSSearchableItemAttributeSet {
        let attrs = defaultAttributeSet
        attrs.keywords = [name, SubwayTimetable.cityName(cityKey), "地铁", "车站", "首班车", "末班车"]
        attrs.contentDescription = "\(SubwayTimetable.cityName(cityKey))地铁车站\(name)，可查询首末班车与时刻表"
        return attrs
    }
}

struct OpenStationIntent: OpenIntent {
    static var title: LocalizedStringResource = "打开车站"
    static var openAppWhenRun: Bool = true
    @Parameter(title: "车站")
    var target: StationEntity
    func perform() async throws -> some IntentResult {
        try SiriGate.check()
        SubwayDeepLink.open(SubwayDeepLink.url(host: "search", query: ["station": target.name]))
        return .result()
    }
}

@available(iOS 18.0, *)
@AppIntent(schema: .system.search)
struct SearchStationIntent: ShowInAppSearchResultsIntent {
    static var searchScopes: [StringSearchScope] = [.general]
    var criteria: StringSearchCriteria
    func perform() async throws -> some IntentResult {
        try SiriGate.check()
        let term = criteria.term.trimmingCharacters(in: .whitespacesAndNewlines)
        SubwayDeepLink.open(SubwayDeepLink.url(host: "search", query: ["station": term]))
        return .result()
    }
}

enum SubwaySpotlightIndex {
    /// Index the current city's stations for Siri/Spotlight
    /// semantic search (iOS 18+; no-op below).
    static func indexCurrentCityStations() {
        guard SiriGate.enabled, #available(iOS 18.0, *) else { return }
        Task.detached(priority: .utility) {
            SubwayTimetable.load()
            let cur = SubwayTimetable.currentCity()
            let entities = SubwayTimetable.allStations()
                .filter { $0.city == cur }
                .map { SubwayTimetable.stationEntity(city: $0.city, station: $0.station) }
            try? await CSSearchableIndex.default().indexAppEntities(entities)
        }
    }
    static func clear() {
        guard #available(iOS 18.0, *) else { return }
        Task.detached(priority: .utility) {
            try? await CSSearchableIndex.default().deleteAllSearchableItems()
        }
    }
}

struct OpenSubwayToolsIntent: AppIntent {
    static var title: LocalizedStringResource = "打开轻地铁"
    static var description = IntentDescription("打开轻地铁")

    // 如果需要打开App，设置为 .foreground
    @available(iOS 26.0, *)
    static let supportedModes: IntentModes = .foreground
    static var openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        try SiriGate.check()
        SubwayDeepLink.open(SubwayDeepLink.url(host: "open"))
        return .result()
    }
}

// Line as an AppEntity (26H08 末班车提醒): the intent asks 线路
// first ("哪条线路？"), then 车站. The entity id is "city|lineKey"
// so same-number lines in different cities stay distinct.
// suggestedEntities carries the current city's lines (the Siri
// voice path matches speech against the suggested list).
struct LineEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "线路"
    static var defaultQuery = LineQuery()
    var id: String
    var name: String
    var cityKey: String
    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(SubwayTimetable.cityName(cityKey))")
    }
}

struct LineQuery: EntityStringQuery {
    func entities(for ids: [String]) async throws -> [LineEntity] {
        let out = ids.compactMap { SubwayTimetable.lineEntity(forID: $0) }
        // A single resolved line means the user just picked it in
        // the 末班车提醒 flow — remember it so the station list
        // that follows shows only that line's stations.
        if out.count == 1, let e = out.first {
            let parts = e.id.split(separator: "|", maxSplits: 1).map(String.init)
            if parts.count == 2 {
                SubwayTimetable.recordLineSelection(city: parts[0], key: parts[1])
            }
        }
        return out
    }
    func entities(matching s: String) async throws -> [LineEntity] {
        let out = SubwayTimetable.lines(matching: s)
        if out.count == 1, let e = out.first {
            let parts = e.id.split(separator: "|", maxSplits: 1).map(String.init)
            if parts.count == 2 {
                SubwayTimetable.recordLineSelection(city: parts[0], key: parts[1])
            }
        }
        return out
    }
    func suggestedEntities() async throws -> [LineEntity] {
        SubwayTimetable.currentCityLines()
    }
}

struct FirstTrainIntent: AppIntent {
    static var title: LocalizedStringResource = "查询首班车"
    static var description = IntentDescription("用轻地铁内置时刻表数据，直接报出所查车站各条线路、各方向的首班车时间")

    // 直接在 Siri 里回答，不打开 App。
    @available(iOS 26.0, *)
    static let supportedModes: IntentModes = .background
    static var openAppWhenRun: Bool = false

    @Parameter(title: "车站", requestValueDialog: "查哪个站？")
    var station: StationEntity

    static var parameterSummary: some ParameterSummary {
        Summary("查询\(\.$station)首班车")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        try SiriGate.check()
        let text = SubwayTimetable.stationAnswer(station.name, city: station.cityKey, mode: .firstOnly)
        return .result(value: text, dialog: IntentDialog("\(text)"))
    }
}

// Last-train local notifications (26H06, user direction):
// after a Siri last-train query, post an immediate notice with
// the minutes remaining, and schedule a time-sensitive warning
// 10 minutes before that last train departs. Local only — no
// server, no push. Silent when notification permission is not
// granted (the Siri settings page offers the permission ask).
enum SubwayNotify {
    /// Stored state of the currently armed last-train alert
    /// (2026-12-01): the Siri page's 「开启末班车通知」 card
    /// reads this to show which line/station the alert is for
    /// and to offer a 关闭 (cancel) button. UserDefaults.standard
    /// is shared between the intents and the app (same process /
    /// container). Keys: station, line (display name), dir, time
    /// ("HH:mm"), date (departure, seconds since 1970). The
    /// SettingsStore side reads the same key with the same field
    /// names — keep both in sync. This file is also compiled
    /// alone for the AppIntents harvest, so the state code here
    /// stays self-contained (no app-side types).
    static let alertStateKey = "metro-lastTrainAlert"

    static func storedAlert() -> [String: Any]? {
        UserDefaults.standard.dictionary(forKey: alertStateKey)
    }

    static func clearStoredAlert() {
        UserDefaults.standard.removeObject(forKey: alertStateKey)
    }

    /// Notification identifiers for a stored alert (must match
    /// the ones used when scheduling in lastTrainAlerts).
    static func alertIdentifiers(station: String, time: String) -> [String] {
        ["lasttrain-warn-\(station)-\(time)", "lasttrain-now-\(station)"]
    }

    /// Cancel the currently armed alert: drop its pending
    /// notifications and clear the stored state.
    static func cancelLastTrainAlert() {
        if let s = storedAlert(),
           let station = s["station"] as? String,
           let time = s["time"] as? String {
            UNUserNotificationCenter.current()
                .removePendingNotificationRequests(withIdentifiers: alertIdentifiers(station: station, time: time))
        }
        clearStoredAlert()
    }

    static func lastTrainAlerts(station: String, city: String? = nil) async {
        guard let next = SubwayTimetable.nextLastTrain(station: station, city: city) else { return }
        await armLastTrainAlert(station: station, line: next.line, dir: next.dir,
                                time: next.time, date: next.date)
    }

    /// Arm the alerts for ONE specific last-train departure:
    /// immediate minutes-remaining notice + time-sensitive
    /// warning 10 minutes before, replacing any previously
    /// armed alert and storing the state for the settings
    /// pages. Shared by the Siri station-wide path above
    /// (soonest last train across the station's lines) and the
    /// in-app picker (Settings 通用 switch, 2026-12-02), which
    /// arms the exact line/direction the user picked. When the
    /// departure is too close for the warning (<= ~10 min),
    /// nothing is stored — same as the Siri path.
    static func armLastTrainAlert(station: String, line: String, dir: String, time: String, date: Date) async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
        let minutes = max(0, Int(date.timeIntervalSinceNow / 60))
        let nowContent = UNMutableNotificationContent()
        nowContent.title = "\(station)末班车"
        nowContent.body = "还剩 \(minutes) 分钟（\(line) 开往\(SubwayTimetable.dirStationName(dir: dir)) \(time) 发车）"
        nowContent.sound = .default
        nowContent.interruptionLevel = .timeSensitive
        try? await center.add(UNNotificationRequest(identifier: "lasttrain-now-\(station)", content: nowContent, trigger: nil))
        let warnDate = date.addingTimeInterval(-600)
        if warnDate.timeIntervalSinceNow > 30 {
            let warn = UNMutableNotificationContent()
            warn.title = "\(station)末班车"
            warn.body = "10 分钟后发车（\(line) 开往\(SubwayTimetable.dirStationName(dir: dir)) \(time)）"
            warn.sound = .default
            warn.interruptionLevel = .timeSensitive
            let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: warnDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            // Replace any previously armed alert: drop its
            // pending warning first (its identifier carries the
            // old station/time, so it would otherwise linger).
            if let old = storedAlert(),
               let oldStation = old["station"] as? String,
               let oldTime = old["time"] as? String,
               !(oldStation == station && oldTime == time) {
                center.removePendingNotificationRequests(withIdentifiers: alertIdentifiers(station: oldStation, time: oldTime))
            }
            try? await center.add(UNNotificationRequest(identifier: "lasttrain-warn-\(station)-\(time)", content: warn, trigger: trigger))
            UserDefaults.standard.set([
                "station": station,
                "line": line,
                "dir": dir,
                "time": time,
                "date": date.timeIntervalSince1970,
            ], forKey: alertStateKey)
        } else {
            // No warning could be scheduled (departure too
            // close): nothing pending to cancel later, so no
            // stored state either.
            cancelLastTrainAlert()
        }
    }
}

struct LastTrainIntent: AppIntent {
    static var title: LocalizedStringResource = "查询末班车"
    static var description = IntentDescription("用轻地铁内置时刻表数据，直接报出所查车站各条线路、各方向的末班车时间")

    @available(iOS 26.0, *)
    static let supportedModes: IntentModes = .background
    static var openAppWhenRun: Bool = false

    @Parameter(title: "车站", requestValueDialog: "查哪个站？")
    var station: StationEntity

    static var parameterSummary: some ParameterSummary {
        Summary("查询\(\.$station)末班车")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        try SiriGate.check()
        let text = SubwayTimetable.stationAnswer(station.name, city: station.cityKey, mode: .lastOnly)
        await SubwayNotify.lastTrainAlerts(station: station.name, city: station.cityKey)
        return .result(value: text, dialog: IntentDialog("\(text)"))
    }
}

// 末班车提醒 (26H08, user direction): ask 线路 first, then 车站,
// then arm the same local alerts as a last-train query
// (SubwayNotify: immediate minutes-remaining notice + warning
// 10 minutes before departure). The line parameter drives the
// ask-line-first flow; the alerts themselves are station-scoped
// (soonest last train across the station's lines), exactly like
// LastTrainIntent. After the line is picked, the station list
// shows only that line's stations: LineQuery records the
// resolved line (SubwayTimetable.recordLineSelection) and
// StationQuery.suggestedEntities filters by it while fresh;
// perform() clears the record so the other station intents are
// never filtered.
struct LastTrainAlertIntent: AppIntent {
    static var title: LocalizedStringResource = "末班车通知"
    static var description = IntentDescription("为所选车站开启末班车通知：先通知还剩几分钟，临近发车再提醒一次")

    @available(iOS 26.0, *)
    static let supportedModes: IntentModes = .background
    static var openAppWhenRun: Bool = false

    @Parameter(title: "线路", requestValueDialog: "哪条线路？")
    var line: LineEntity

    @Parameter(title: "车站", requestValueDialog: "哪个站？")
    var station: StationEntity

    static var parameterSummary: some ParameterSummary {
        Summary("为\(\.$station)开启末班车通知")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        try SiriGate.check()
        // The picked-line record has served its purpose (station
        // list filtering) — drop it so no later intent inherits
        // the filter.
        defer { SubwayTimetable.clearLineSelection() }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
            return .result(dialog: IntentDialog("通知权限还没开，请先在轻地铁的设置里开启末班车通知。"))
        }
        // If every last train of the current service day has
        // already left, say so (with the passing times) instead
        // of rolling over to tomorrow's last train and quoting a
        // four-digit minute count. After-midnight last trains
        // (00:00, 00:30…) still count as tonight's service, so
        // they are not judged passed early. The answer lists
        // every direction of the picked line at this station
        // (user 2026-11-30: 不能就显示一个方向）, skipping any
        // direction with no data.
        let lineParts = line.id.split(separator: "|", maxSplits: 1).map(String.init)
        let lineCity = lineParts.count == 2 ? lineParts[0] : station.cityKey
        let lineKey = lineParts.count == 2 ? lineParts[1] : ""
        let todays = SubwayTimetable.lastTrainsToday(city: lineCity, station: station.name, lineKey: lineKey)
        if !todays.isEmpty, todays.allSatisfy({ $0.date <= Date() }) {
            let name = SubwayTimetable.lineName(city: lineCity, key: lineKey)
            let parts = todays.map { "开往\(SubwayTimetable.dirStationName(city: lineCity, dir: $0.dir, lineKey: lineKey, station: station.name)) \($0.time)" }
            return .result(dialog: IntentDialog("\(station.name)末班车已过，末班车通过时间：\(name)\(parts.joined(separator: "，"))。"))
        }
        // Fallback (picked line has no rows at this station):
        // the station-wide latest last train.
        if let latest = SubwayTimetable.latestLastTrainToday(station: station.name, city: station.cityKey),
           latest.date <= Date() {
            return .result(dialog: IntentDialog("\(station.name)末班车已过，末班车通过时间：\(latest.line)开往\(SubwayTimetable.dirStationName(city: station.cityKey, dir: latest.dir)) \(latest.time)。"))
        }
        guard let next = SubwayTimetable.nextLastTrain(station: station.name, city: station.cityKey) else {
            return .result(dialog: IntentDialog("\(station.name)今天的末班车已经开走了，不用提醒了。"))
        }
        await SubwayNotify.lastTrainAlerts(station: station.name, city: station.cityKey)
        return .result(dialog: IntentDialog("已为\(station.name)开启末班车通知：\(next.line)开往\(SubwayTimetable.dirStationName(city: station.cityKey, dir: next.dir))末班车\(next.time)，还剩\(next.minutes)分钟。"))
    }
}

// 列车还有多久到站 (user 2026-11-30): ask 线路 first, then 车站
// (same ask order as 末班车提醒， so the station list filters to
// the picked line the same way), then report each direction's
// next-train situation from the bundled first/last times. No
// headway data exists, so in-service directions state the
// service window instead of an invented countdown.
struct NextTrainArrivalIntent: AppIntent {
    static var title: LocalizedStringResource = "列车还有多久到站"
    static var description = IntentDescription("用轻地铁内置时刻表数据，报出所选线路在所选车站各方向的下一班发车情况")

    @available(iOS 26.0, *)
    static let supportedModes: IntentModes = .background
    static var openAppWhenRun: Bool = false

    @Parameter(title: "线路", requestValueDialog: "哪条线路？")
    var line: LineEntity

    @Parameter(title: "车站", requestValueDialog: "哪个站？")
    var station: StationEntity

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$station)列车还有多久到站")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        try SiriGate.check()
        // Same picked-line record lifecycle as LastTrainAlertIntent:
        // it filtered the station list; drop it so no later intent
        // inherits the filter.
        defer { SubwayTimetable.clearLineSelection() }
        let lineParts = line.id.split(separator: "|", maxSplits: 1).map(String.init)
        let lineCity = lineParts.count == 2 ? lineParts[0] : station.cityKey
        let lineKey = lineParts.count == 2 ? lineParts[1] : ""
        let text = SubwayTimetable.nextTrainAnswer(city: lineCity, station: station.name, lineKey: lineKey)
        return .result(dialog: IntentDialog("\(text)"))
    }
}

struct PlanRouteIntent: AppIntent {
    static var title: LocalizedStringResource = "规划路线"
    static var description = IntentDescription("规划从出发站到到达站的地铁路线")

    @available(iOS 26.0, *)
    static let supportedModes: IntentModes = .foreground
    static var openAppWhenRun: Bool = true

    @Parameter(title: "出发站", requestValueDialog: "从哪个站出发？")
    var from: StationEntity

    @Parameter(title: "到达站", requestValueDialog: "到达哪个站？")
    var to: StationEntity

    static var parameterSummary: some ParameterSummary {
        Summary("从\(\.$from)到\(\.$to)规划路线")
    }

    func perform() async throws -> some IntentResult {
        try SiriGate.check()
        // The routing engine lives in the web layer; the deep link
        // lands on the transfer tab with both stations applied and
        // the search already run (handleDeepLink, host "route").
        let url = SubwayDeepLink.url(host: "route", query: ["from": from.name, "to": to.name])
        SubwayDeepLink.open(url)
        return .result()
    }
}

// 规划完整行程 (user 2026-12-06): plan a route that passes
// through the named stations in order — 起始站 → 途径站… →
// 终到站， same station-chain semantics as the Notes editor.
// Two ways in:
//  - One utterance ("从A途径B到C"): the phrase fills from /
//    vias / to at once and perform() opens the route directly.
//  - Bare trigger ("规划完整行程"): the system asks 出发站
//    (the only required parameter), then perform() asks for
//    via stations ONE AT A TIME (user 2026-12-06 "途径站一
//    个一个问"): confirm whether to add vias, ask one station,
//    confirm whether to add another, … up to 6, and ask the
//    destination LAST — the route only shows once the
//    destination is named. vias carries a default and to is
//    optional so the system does not pre-ask them out of
//    order; the perform() dialog requests drive the questions.
// The deep link reuses host "route" with a "via" query item
// (station names joined by →, the Notes chain separator);
// the transfer store plans leg by leg and merges, exactly
// like Notes.
struct PlanViaRouteIntent: AppIntent {
    static var title: LocalizedStringResource = "规划完整行程"
    static var description = IntentDescription("规划一条依次经过指定车站的地铁路线")

    @available(iOS 26.0, *)
    static let supportedModes: IntentModes = .foreground
    static var openAppWhenRun: Bool = true

    @Parameter(title: "出发站", requestValueDialog: "从哪个站出发？")
    var from: StationEntity

    @Parameter(title: "途径站", default: [], requestValueDialog: "途径哪个站？可以连着说多个")
    var vias: [StationEntity]

    // Loop slot for the one-by-one via questions. Not in the
    // parameter summary, so it stays out of the Shortcuts
    // editor; perform() requests it once per via station.
    @Parameter(title: "途径站（逐个）", requestValueDialog: "途径哪个站？")
    var via: StationEntity?

    @Parameter(title: "到达站", requestValueDialog: "到达哪个站？")
    var to: StationEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("从\(\.$from)途径\(\.$vias)到\(\.$to)规划路线")
    }

    func perform() async throws -> some IntentResult {
        try SiriGate.check()
        let lang = SubwayTimetable.currentLanguage()
        var collected = vias
        if let via { collected.append(via) }
        var destination = to
        if #available(iOS 26.0, *) {
            if collected.isEmpty {
                // Ask via stations one at a time. The first
                // confirmation lets a plain A→C trip skip vias
                // entirely; each station is confirmed before
                // asking for the next. Declining (or cancelling
                // the confirmation) stops the loop; cancelling
                // a station ask throws out of perform() and
                // ends the intent without opening anything.
                func confirm(_ key: String) async -> Bool {
                    do {
                        try await requestConfirmation(
                            actionName: .add,
                            dialog: IntentDialog("\(SubwayTimetable.intentT(key, lang: lang))")
                        )
                        return true
                    } catch {
                        return false
                    }
                }
                if await confirm("siri.planVia.addAsk") {
                    while collected.count < 6 {
                        let askKey = collected.isEmpty ? "siri.planVia.ask" : "siri.planVia.askNext"
                        let next: StationEntity? = try await $via.requestValue(
                            IntentDialog("\(SubwayTimetable.intentT(askKey, lang: lang))")
                        )
                        guard let next else { break }
                        collected.append(next)
                        if collected.count >= 6 { break }
                        let more = await confirm("siri.planVia.moreAsk")
                        if !more { break }
                    }
                }
            }
            if destination == nil {
                destination = try await $to.requestValue(
                    IntentDialog("\(SubwayTimetable.intentT("siri.planVia.toAsk", lang: lang))")
                )
            }
        } else if destination == nil {
            // Pre-iOS 26 fallback: no inline dialog requests —
            // let the system ask for the destination and
            // re-run perform() with it set. Vias then only
            // come from the one-utterance phrase / Shortcuts.
            throw $to.needsValueError(
                IntentDialog("\(SubwayTimetable.intentT("siri.planVia.toAsk", lang: lang))")
            )
        }
        guard let destination else { return .result() }
        var query = ["from": from.name, "to": destination.name]
        let viaNames = collected.map { $0.name }.filter { !$0.isEmpty }
        if !viaNames.isEmpty {
            query["via"] = viaNames.joined(separator: "→")
        }
        SubwayDeepLink.open(SubwayDeepLink.url(host: "route", query: query))
        return .result()
    }
}

struct NearestStationIntent: AppIntent {
    static var title: LocalizedStringResource = "最近的车站"
    static var description = IntentDescription("用定位和轻地铁内置的车站坐标，直接报出离你最近的车站和距离")

    @available(iOS 26.0, *)
    static let supportedModes: IntentModes = .background
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        try SiriGate.check()
        let text: String
        let status = OneShotLocation.authorizationStatus
        if status == .denied || status == .restricted {
            text = "定位权限未开启，查不到最近的车站。请在系统设置里允许轻地铁使用定位，或打开轻地铁查看附近车站。"
        } else if let location = await OneShotLocation.fetch() {
            text = SubwayTimetable.nearestAnswer(location: location)
        } else {
            text = "暂时取不到当前位置，查不到最近的车站。请打开轻地铁查看附近车站。"
        }
        return .result(value: text, dialog: IntentDialog("\(text)"))
    }
}

struct TimetableIntent: AppIntent {
    static var title: LocalizedStringResource = "查看时刻表"
    static var description = IntentDescription("用轻地铁内置时刻表数据，直接报出一条线路的首末班车，或一个车站各方向的首末班车")

    @available(iOS 26.0, *)
    static let supportedModes: IntentModes = .background
    static var openAppWhenRun: Bool = false

    @Parameter(title: "线路或车站")
    var query: String

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        try SiriGate.check()
        let text = SubwayTimetable.lineOrStationAnswer(query)
        return .result(value: text, dialog: IntentDialog("\(text)"))
    }
}

struct OpenLineMapIntent: AppIntent {
    static var title: LocalizedStringResource = "打开线路图"
    static var description = IntentDescription("打开轻地铁的线路图页面")

    @available(iOS 26.0, *)
    static let supportedModes: IntentModes = .foreground
    static var openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        try SiriGate.check()
        SubwayDeepLink.open(SubwayDeepLink.url(host: "line-map"))
        return .result()
    }
}

// Exposes the intents to Siri and the Shortcuts app. No donation is
// needed for these to appear: AppShortcutsProvider entries are listed
// under the app in the Shortcuts app automatically (which is why the
// Metadata.appintents layout fixed in build.sh 26E113 matters —
// without registration at the canonical path, none of this exists
// on device).
struct SubwayToolsShortcuts: AppShortcutsProvider {
    // 26H08 (2026-11-29): CFBundleDisplayName used to be "Subway
    // Tools", so every shortcut also carries literal 轻地铁 phrases
    // first. Since 1.1.1 (26A01) the display name itself is
    // 「轻地铁」, so \(.applicationName) resolves to the same name;
    // both phrase forms stay.
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenSubwayToolsIntent(),
            phrases: ["打开 \(.applicationName)", "打开轻地铁", "打开地铁工具"],
            shortTitle: "打开轻地铁",
            systemImageName: "app"
        )
        AppShortcut(
            intent: FirstTrainIntent(),
            phrases: ["用轻地铁查询\(\.$station)首班车", "轻地铁查询\(\.$station)首班车", "\(.applicationName)查询\(\.$station)首班车", "\(.applicationName)\(\.$station)首班车", "查询\(\.$station)首班车", "\(.applicationName)首班车几点", "首班车几点", "查询首班车"],
            shortTitle: "查询首班车",
            systemImageName: "clock"
        )
        AppShortcut(
            intent: LastTrainIntent(),
            phrases: ["用轻地铁查询\(\.$station)末班车", "轻地铁查询\(\.$station)末班车", "\(.applicationName)查询\(\.$station)末班车", "\(.applicationName)\(\.$station)末班车", "查询\(\.$station)末班车", "\(.applicationName)末班车几点", "末班车几点", "查询末班车"],
            shortTitle: "查询末班车",
            systemImageName: "clock.fill"
        )
        // 末班车通知 restored to the Shortcuts library
        // (2026-12-12, user: 快捷指令的库都删除了，补上): it was
        // dropped 2026-12-06 when the system cap of 10 App
        // Shortcuts was hit with 11 entries (incl. the since-
        // cancelled StationDiagramIntent). With the diagram
        // shortcut gone a slot is free again, so all 10 in-app
        // Siri rows now have a library entry.
        AppShortcut(
            intent: LastTrainAlertIntent(),
            phrases: ["用轻地铁末班车通知", "轻地铁末班车通知", "用 \\(.applicationName) 末班车通知", "\\(.applicationName)末班车通知", "末班车通知"],
            shortTitle: "末班车通知",
            systemImageName: "bell.badge"
        )
        AppShortcut(
            intent: NextTrainArrivalIntent(),
            phrases: ["轻地铁列车还有多久到站", "用轻地铁查列车还有多久到站", "\(.applicationName)列车还有多久到站", "列车还有多久到站"],
            shortTitle: "列车还有多久到站",
            systemImageName: "timer"
        )
        AppShortcut(
            intent: PlanRouteIntent(),
            // 26H08 (user 2026-11-29 "提示词应该是从哪个站出发到达
            // 哪个站 不跳菜单"): the one-sentence two-station form
            // comes first so "从X出发到达Y" fills both parameters
            // in one utterance — no per-parameter follow-up, no
            // station picker. The older 从…到… forms stay as
            // alternates; the no-parameter forms still fall back
            // to the requestValueDialog questions.
            phrases: ["用轻地铁从\(\.$from)出发到达\(\.$to)", "轻地铁从\(\.$from)出发到达\(\.$to)", "\(.applicationName)从\(\.$from)出发到达\(\.$to)", "从\(\.$from)出发到达\(\.$to)", "\(.applicationName)从\(\.$from)到\(\.$to)", "从\(\.$from)到\(\.$to)怎么走", "用 \(.applicationName) 规划路线", "用轻地铁规划路线", "规划路线"],
            shortTitle: "规划路线",
            systemImageName: "arrow.triangle.2.circlepath"
        )
        AppShortcut(
            intent: PlanViaRouteIntent(),
            // One-utterance forms first (user 2026-12-06 "应该是我
            // 问Siri"): the user names 起始站、途径站、终到站 in a
            // single ask ("从A途径B到C") and all three parameters
            // fill at once. Renamed 规划完整行程 (user 2026-12-06):
            // with the bare trigger forms, Siri asks 出发站 first,
            // then perform() asks for via stations one at a time
            // (user 2026-12-06 "途径站一个一个问"), and 到达站
            // last; the route only shows once the destination is
            // named.
            phrases: ["用轻地铁从\(\.$from)途径\(\.$vias)到\(\.$to)", "轻地铁从\(\.$from)途径\(\.$vias)到\(\.$to)", "\(.applicationName)从\(\.$from)途径\(\.$vias)到\(\.$to)", "从\(\.$from)途径\(\.$vias)到\(\.$to)怎么走", "用轻地铁规划完整行程", "轻地铁规划完整行程", "\(.applicationName)规划完整行程", "规划完整行程"],
            shortTitle: "规划完整行程",
            systemImageName: "arrow.triangle.branch"
        )
        AppShortcut(
            intent: NearestStationIntent(),
            phrases: ["用轻地铁找最近的地铁站", "轻地铁最近的地铁站", "\(.applicationName)最近的地铁站", "最近的地铁站", "离我最近的地铁站", "最近的车站"],
            shortTitle: "最近的车站",
            systemImageName: "location"
        )
        AppShortcut(
            intent: OpenLineMapIntent(),
            phrases: ["用轻地铁打开线路图", "轻地铁打开线路图", "\(.applicationName)打开线路图", "打开线路图", "看线路图"],
            shortTitle: "打开线路图",
            systemImageName: "map"
        )
        AppShortcut(
            intent: TimetableIntent(),
            phrases: ["用轻地铁查看时刻表", "轻地铁查看时刻表", "\(.applicationName)查看时刻表", "查询车站首末班车时间", "查看时刻表", "时刻表"],
            shortTitle: "查看时刻表",
            systemImageName: "calendar"
        )
    }
}
