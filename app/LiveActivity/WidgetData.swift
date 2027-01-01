import Foundation

// Lightweight data layer for the home-screen first/last-train widget
// (user 2026-11-29 "加首末班车小组件"). Compiled ONLY into the widget
// extension — deliberately NOT AppIntents.swift: that file imports
// UIKit/CoreLocation/UserNotifications/ImageIO and carries the Siri
// intents + AppShortcutsProvider, none of which belong (or safely
// compile with -application-extension) in the appex. This file
// re-implements just the timetable reading SubwayTimetable does,
// against the SAME data files. Since 26C74 the widget appex
// bundles ONLY timetable/index.json (dedup: the per-city tables
// were a second ~5 MB copy of the app's); the main app syncs its
// timetable/*.json into the App Group container on every launch
// (WidgetTimetableSync) and timetableURL below reads there
// first, falling back to Bundle.main — which is where the Watch
// companion (unchanged, still bundles its own copies) and the
// pre-first-launch widget (index + empty data -> placeholder,
// no crash) read from.
//
// Language: the appex cannot read the app's UserDefaults (no App
// Group — sideload signing may not support one), so the metro-lang
// explicit choice is invisible here. Language therefore follows the
// SYSTEM language only, using the same prefix rules as
// SubwayTimetable.currentLanguage()'s system branch. Strings are a
// local trilingual table in the intentT style.

enum WidgetData {
    struct DirEntry {
        let dir: String
        let first: String?
        let last: String?
    }

    struct LineTimes {
        let key: String
        let name: String
        let colorHex: String
        let dirs: [DirEntry]
    }

    // Same order as SubwayTimetable.cityOrder (AppIntents.swift).
    static let cityOrder = ["bj", "sy", "sh", "hb", "dl", "jh", "cz", "cq", "cc", "sz", "cd", "qd", "sjz", "tj", "wx", "gz", "nj", "wh", "hz", "zz", "xa", "su", "hf", "jn", "cs", "fz", "km", "nc", "ly", "dg", "ty", "nt", "lz", "hhht", "tz", "chuzhou", "fs", "gy", "nn", "nb", "sx", "wlmq", "wz", "wuhu", "xm", "xz", "hk", "mo"]

    /// Resolve one timetable file by base name ("index", "bj",
    /// "bj-full", "sh-headway", "sjz-20261226", ...): App Group
    /// container first (26C74 dedup — the main app syncs its
    /// bundled timetable there on launch), then this bundle's
    /// own timetable/ copy. The bundle fallback is load-bearing
    /// for the Watch companion (its group container is
    /// watch-local and never synced; its bundle still carries
    /// every file) and for the widget before the app's first
    /// launch / when a re-signing tool stripped the group
    /// (only index.json is bundled then; the rest resolve to
    /// nil and callers degrade to empty data, never crash).
    private static func timetableURL(_ name: String) -> URL? {
        if let group = FileManager.default.containerURL(
                forSecurityApplicationGroupIdentifier:
                    "group.com.SubwayLite.Au") {
            let url = group
                .appendingPathComponent("timetable",
                                        isDirectory: true)
                .appendingPathComponent(name + ".json")
            if FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }
        return Bundle.main.url(forResource: name,
                               withExtension: "json",
                               subdirectory: "timetable")
    }

    private static let lock = NSLock()
    private static var indexLoaded = false
    private static var cityNames: [String: String] = [:]
    private static var lineNames: [String: [String: String]] = [:]
    private static var lineColors: [String: [String: String]] = [:]
    private static var cityStations: [String: [String]] = [:]
    /// Per-line station sequences in line order (city -> line
    /// key -> stations), from the index's lineStations field
    /// (build.sh generates it from routes.json). The static
    /// widget's 上一站/下一站 stepping follows these; an index
    /// without the field (older build) leaves this empty and
    /// stepping falls back to the city station list.
    private static var lineStationSequences: [String: [String: [String]]] = [:]
    private static var allStationsCache: [(city: String, station: String)]? = nil
    private static var timetableCache: [String: [String: [String: [DirEntry]]]] = [:]
    /// Beijing full-day departures (timetable/bj-full.json,
    /// read via timetableURL — App Group since 26C74):
    /// station -> line -> app direction ->
    /// bucket ("w"/"e"/"sw"/"se") -> minutes since 00:00.
    private static var bjFullCache: [String: [String: [String: [String: [Int]]]]]? = nil
    /// Shanghai official period headways (timetable/
    /// sh-headway.json): line -> segments (period tables by
    /// day set) + station -> segment index. Period times are
    /// service-day minutes (04:00 = 240 ... 28:00 = 1680).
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
    private static var shHeadwayCache: [String: ShLine]? = nil
    /// Shanghai Fri/Sat extended last trains (same
    /// sh-headway.json, lastExt): line -> station -> app
    /// direction -> "HH:mm". Filled by shHeadway()'s load.
    private static var shLastExtCache: [String: [String: [String: String]]]? = nil

    // Static city-name fallback (same names build.sh writes into
    // index.json). Lets displayRepresentation / headers render
    // WITHOUT triggering the index load — the AppIntents runtime
    // may ask for display representations while constructing the
    // configuration intent, and that path must never do file IO.
    private static let fallbackCityNames: [String: String] = [
        "bj": "北京", "sy": "沈阳", "sh": "上海", "hb": "哈尔滨",
        "dl": "大连", "jh": "金华", "cz": "常州", "cq": "重庆",
        "cc": "长春", "sz": "深圳", "cd": "成都", "qd": "青岛",
        "sjz": "石家庄", "tj": "天津", "wx": "无锡", "gz": "广州",
        "nj": "南京", "wh": "武汉", "hz": "杭州", "zz": "郑州",
        "xa": "西安", "su": "苏州", "hf": "合肥", "jn": "济南",
        "cs": "长沙", "fz": "福州", "km": "昆明", "nc": "南昌",
        "ly": "洛阳",
        "dg": "东莞",
        "ty": "太原",
        "nt": "南通",
        "lz": "兰州",
        "hhht": "呼和浩特",
        "tz": "台州",
        "hk": "香港",
        "xz": "徐州",
        "xm": "厦门",
        "wuhu": "芜湖",
        "wz": "温州",
        "wlmq": "乌鲁木齐",
        "sx": "绍兴",
        "nb": "宁波",
        "nn": "南宁",
        "gy": "贵阳",
        "fs": "佛山",
        "chuzhou": "滁州",
        "mo": "澳门",
    ]

    /// City display name WITHOUT loading the index (cached index
    /// value if already loaded, else the static fallback, else
    /// the key). Safe to call from intent/entity construction.
    static func cityNameFast(_ city: String) -> String {
        lock.lock()
        let cached = cityNames[city]
        lock.unlock()
        return cached ?? fallbackCityNames[city] ?? city
    }

    static func loadIndex() {
        // Double-checked locking: parse OUTSIDE the lock so a
        // concurrent snapshot/timeline/query call is never stuck
        // behind file IO + JSON parsing (chronod kills the whole
        // extension session when a timeline request overruns its
        // budget — 2026-11-29 grey-placeholder root-cause hunt).
        lock.lock()
        let already = indexLoaded
        lock.unlock()
        guard !already else { return }
        var names: [String: String] = [:]
        var lines: [String: [String: String]] = [:]
        var colors: [String: [String: String]] = [:]
        var stations: [String: [String]] = [:]
        var sequences: [String: [String: [String]]] = [:]
        if let url = timetableURL("index"),
           let data = try? Data(contentsOf: url),
           let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
            for (city, raw) in root {
                guard let entry = raw as? [String: Any] else { continue }
                names[city] = entry["name"] as? String ?? city
                lines[city] = (entry["lines"] as? [String: String]) ?? [:]
                colors[city] = (entry["colors"] as? [String: String]) ?? [:]
                stations[city] = (entry["stations"] as? [String]) ?? []
                if let rawSeq = entry["lineStations"] as? [String: Any] {
                    var byLine: [String: [String]] = [:]
                    for (line, rawStations) in rawSeq {
                        byLine[line] = (rawStations as? [String]) ?? []
                    }
                    sequences[city] = byLine
                }
            }
        }
        // 石家庄1号线 2026-12-26 启用 (C73): the index
        // still carries the 26-station sequence; extend
        // the station list + line-1 sequence in memory.
        if sjzLine1Opened {
            var sjzStations = stations["sjz"] ?? []
            for name in sjzLine1Stations
            where !sjzStations.contains(name) {
                sjzStations.append(name)
            }
            stations["sjz"] = sjzStations
            var sjzSeq = sequences["sjz"] ?? [:]
            sjzSeq["1"] = sjzLine1Stations
            sequences["sjz"] = sjzSeq
        }
        lock.lock()
        if !indexLoaded {
            cityNames = names
            lineNames = lines
            lineColors = colors
            cityStations = stations
            lineStationSequences = sequences
            indexLoaded = true
        }
        lock.unlock()
    }

    /// One city's timetable, loaded on demand (the widget only ever
    /// shows one station, so there is no reason to parse all 29
    /// files in the extension's tight memory budget).
    /// 22号线 opening is unified 2026-12-26 (C65): its
    /// first/last + derived minute grid stay out of the
    /// widget before that date. Mirrors Dec2026MapSwitch.
    static var line22Opened: Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        guard let day = cal.date(from: DateComponents(
            year: 2026, month: 12, day: 26)) else { return false }
        return Date() >= day
    }

    /// 石家庄1号线东洋—槐安西路 2026-12-26 启用 (C73):
    /// same Asia/Shanghai date gate as the app's
    /// SjzLine1Dec26 (self-contained copy — this file
    /// compiles into the widget/Watch appexes alone).
    /// Before it the bundled 26-station table stands;
    /// from it timetable/sjz-20261226.json replaces
    /// line 1 whole (dual weekday / weekend-holiday
    /// firsts resolved to today, shared lasts).
    static var sjzLine1Opened: Bool { line22Opened }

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
        // 调休 weekend workdays follow the weekend rule
        // (posters do not say; residual).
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

    static let sjzLine1Stations = [
        "槐安西路", "上庄", "西王", "时光街", "长城桥",
        "和平医院", "烈士陵园", "新百广场", "解放广场",
        "平安大街", "北国商城", "博物院", "体育场", "北宋",
        "谈固", "朝晖桥", "白佛", "留村", "火炬广场",
        "石家庄东站", "南村", "洨河大道", "西庄", "东庄",
        "会展中心", "商务中心", "园博园", "福泽", "东上泽",
        "东洋",
    ]

    private static func timetable(city: String) -> [String: [String: [DirEntry]]] {
        // Same double-checked pattern as loadIndex: never hold
        // the lock across file IO / JSON parsing.
        // 石家庄 stamp flips at the 2026-12-26 activation
        // and weekday↔weekend first changes (C73).
        let cacheKey = city == "sjz"
            ? city + (sjzLine1Opened
                ? (sjzWeekendHoliday ? "|26we" : "|26wd") : "|old")
            : city
        lock.lock()
        let cached = timetableCache[cacheKey]
        lock.unlock()
        if let cached = cached { return cached }
        var stations: [String: [String: [DirEntry]]] = [:]
        if let url = timetableURL(city),
           let data = try? Data(contentsOf: url),
           let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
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
        }
        // 石家庄1号线 2026-12-26 整表替换 (C73).
        if city == "sjz", sjzLine1Opened,
           let url = timetableURL("sjz-20261226"),
           let data = try? Data(contentsOf: url),
           let root = (try? JSONSerialization.jsonObject(with: data))
               as? [String: Any] {
            let we = sjzWeekendHoliday
            for (station, rawLines) in root {
                guard let lines = rawLines as? [String: Any],
                      let dirs = lines["1"] as? [[String: Any]]
                else { continue }
                var byLine = stations[station] ?? [:]
                byLine["1"] = dirs.map { d in
                    DirEntry(
                        dir: (d["dir"] as? String) ?? "",
                        first: (we ? d["firstWeekendHoliday"]
                                    : d["firstWeekday"]) as? String,
                        last: d["last"] as? String)
                }
                stations[station] = byLine
            }
        }
        lock.lock()
        // Never cache an empty table: before the app's first
        // launch syncs the App Group copy (26C74) the file is
        // simply absent, and caching that emptiness would pin
        // the placeholder for this process's lifetime.
        if timetableCache[cacheKey] == nil, !stations.isEmpty {
            timetableCache[cacheKey] = stations
        }
        let result = timetableCache[cacheKey] ?? stations
        lock.unlock()
        return result
    }

    private static func bjFull() -> [String: [String: [String: [String: [Int]]]]] {
        lock.lock()
        let cached = bjFullCache
        lock.unlock()
        if let cached = cached { return cached }
        var out: [String: [String: [String: [String: [Int]]]]] = [:]
        if let url = timetableURL("bj-full"),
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
                out[station] = byLine
            }
        }
        lock.lock()
        if bjFullCache == nil, !out.isEmpty { bjFullCache = out }
        let result = bjFullCache ?? out
        lock.unlock()
        return result
    }

    private static func shHeadway() -> [String: ShLine] {
        lock.lock()
        let cached = shHeadwayCache
        lock.unlock()
        if let cached = cached { return cached }
        var out: [String: ShLine] = [:]
        var extOut: [String: [String: [String: String]]] = [:]
        if let url = timetableURL("sh-headway"),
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
                out[lineKey] = ShLine(segments: segments, stationSeg: stationSeg)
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
                if !byStation.isEmpty { extOut[lineKey] = byStation }
            }
        }
        lock.lock()
        if shHeadwayCache == nil, !out.isEmpty {
            shHeadwayCache = out
            shLastExtCache = extOut
        }
        let result = shHeadwayCache ?? out
        lock.unlock()
        return result
    }

    /// Effective last-train time for one direction at `date`:
    /// Shanghai's Fri/Sat extended last (sh-headway.json
    /// lastExt) when the service day of `date` (04:00 rule)
    /// is Friday or Saturday and one is published — and only
    /// when it is actually later (service-day minutes) than
    /// the standard last. Otherwise the standard last.
    static func effectiveLast(city: String, line: String, station: String,
                              dir: String, standard: String?, at date: Date) -> String? {
        guard city == "sh" else { return standard }
        _ = shHeadway()   // ensures the lastExt cache is filled
        lock.lock()
        let ext = shLastExtCache?[line]?[station]?[dir]
        lock.unlock()
        guard let ext else { return standard }
        let cal = Calendar.current
        let hour = cal.component(.hour, from: date)
        let svcDate = hour < 4
            ? (cal.date(byAdding: .day, value: -1, to: date) ?? date) : date
        let wd = cal.component(.weekday, from: svcDate)   // 1=Sun ... 7=Sat
        guard wd == 6 || wd == 7 else { return standard }
        func svc(_ s: String?) -> Int? {
            guard let s else { return nil }
            let p = s.split(separator: ":").compactMap { Int($0) }
            guard p.count == 2 else { return nil }
            let m = p[0] * 60 + p[1]
            return m < 240 ? m + 1440 : m
        }
        if let std = svc(standard), let extM = svc(ext), extM <= std { return standard }
        return ext
    }

    /// Shanghai headway lookup: service-minute -> minutes
    /// between trains (same day-set rules as the app). Nil
    /// for other cities / missing data (caller keeps the
    /// 6-minute grid).
    static func shHeadwayAt(city: String, line: String, station: String,
                            dir: String, at date: Date) -> ((Double) -> Double)? {
        guard city == "sh", let hl = shHeadway()[line],
              let segIdx = hl.stationSeg[station],
              hl.segments.indices.contains(segIdx) else { return nil }
        let seg = hl.segments[segIdx]
        let cal = Calendar.current
        let hour = cal.component(.hour, from: date)
        let svcDate = hour < 4
            ? (cal.date(byAdding: .day, value: -1, to: date) ?? date) : date
        let wd = cal.component(.weekday, from: svcDate)   // 1=Sun ... 7=Sat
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

    /// Shenyang Line 1 大小交路 headway (26C35): big
    /// 十三号街—双马 / small 十三号街—东大营街 alternate
    /// 1:1 since 2025-06-30; east of 东大营街 only big
    /// trains run, so the grid doubles there (weekday
    /// peaks official minimums 3/6 morning, 4/8 evening;
    /// other periods the assumed 6-minute grid, doubled
    /// east — 预估, first/last unchanged). Nil elsewhere.
    static func syLine1HeadwayAt(city: String, line: String,
                                 station: String, dir: String,
                                 at date: Date) -> ((Double) -> Double)? {
        guard city == "sy", line == "1" else { return nil }
        let eastOnly: Set<String> = ["农业大学", "前陵", "东陵公园",
                                     "水泉", "伯官北大街", "植物园", "双马"]
        let factor: Double = (eastOnly.contains(station)
            || (station == "东大营街" && dir == "双马")) ? 2 : 1
        let cal = Calendar.current
        let hour = cal.component(.hour, from: date)
        let svcDate = hour < 4
            ? (cal.date(byAdding: .day, value: -1, to: date) ?? date) : date
        let wd = cal.component(.weekday, from: svcDate)
        let weekend = wd == 1 || wd == 7
        return { t in
            if !weekend, t >= 420, t < 570 { return 3 * factor }
            if !weekend, t >= 1020, t < 1170 { return 4 * factor }
            return 6 * factor
        }
    }

    /// Real next departure from the Beijing full-day table, or
    /// nil when the direction has no usable full table (caller
    /// keeps the grid estimate, labelled 预估）. Same 04:00
    /// service-day rule as the app: before 04:00 counts as
    /// yesterday's service, after-midnight minutes roll past
    /// 1440. A harvested list that does not cover the official
    /// first/last window (truncated/shifted buckets exist,
    /// e.g. a first departure ~1 h after the official first)
    /// is rejected exactly like the app's fullNext — corrupt
    /// minutes must never override the official first/last or
    /// dress an estimate up as a real departure.
    static func fullNextEstimate(city: String, station: String,
                                 line: String, dir: String,
                                 officialFirst: String? = nil,
                                 officialLast: String? = nil,
                                 at date: Date) -> NextTrainEstimate? {
        fullNextEstimates(city: city, station: station, line: line, dir: dir,
                          officialFirst: officialFirst,
                          officialLast: officialLast, at: date, limit: 1).first
    }

    /// The next `limit` real departures from the Beijing
    /// full-day table (2026-12-18 widget redesign: the
    /// medium/large widgets show 之后7分钟 / 之后7、12分钟，
    /// so one departure is not enough). Empty when the
    /// direction has no usable full table. Same rejection
    /// rules as fullNextEstimate above.
    static func fullNextEstimates(city: String, station: String,
                                  line: String, dir: String,
                                  officialFirst: String? = nil,
                                  officialLast: String? = nil,
                                  at date: Date, limit: Int) -> [NextTrainEstimate] {
        guard city == "bj",
              let buckets = bjFull()[station]?[line]?[dir] else { return [] }
        let cal = Calendar.current
        let hour = cal.component(.hour, from: date)
        let nowM = Double(hour * 60 + cal.component(.minute, from: date))
            + Double(cal.component(.second, from: date)) / 60
        let svcDate = hour < 4
            ? (cal.date(byAdding: .day, value: -1, to: date) ?? date) : date
        // B62: 首都机场线 w=周五表, e=周一至周四+双休日表.
        // 26D19: 22号线 statutory holiday -> "h"/"sh"
        // bucket, 调休 makeup -> weekday table.
        let bucket = bjDayBucket(line: line, serviceDate: svcDate,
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
        guard !raw.isEmpty else { return [] }
        func svc(_ m: Int) -> Int { m < 240 ? m + 1440 : m }
        var deps = raw.map(svc).sorted()
        func mins(_ s: String?) -> Int? {
            guard let s else { return nil }
            let p = s.split(separator: ":").compactMap { Int($0) }
            return p.count == 2 ? p[0] * 60 + p[1] : nil
        }
        if let f0 = mins(officialFirst), let l0 = mins(officialLast) {
            let f = svc(f0)
            var l = svc(l0)
            if l < f { l += 1440 }
            deps = deps.filter { $0 >= f - 90 && $0 <= l + 90 }
            if deps.isEmpty
                || (deps.min() ?? Int.max) > f + 60
                || (deps.max() ?? Int.min) < l - 60 {
                return []
            }
        }
        let shortSvc = Set(short.map(svc))
        let nowSvc = hour < 4 ? nowM + 1440 : nowM
        func fmt(_ m: Int) -> String {
            let v = ((m % 1440) + 1440) % 1440
            return String(format: "%02d:%02d", v / 60, v % 60)
        }
        guard let first = deps.first, let last = deps.last else { return [] }
        if nowSvc > Double(last) {
            return [NextTrainEstimate(kind: .passed, timeText: fmt(last),
                                      waitMinutes: 0, serviceMinute: Double(last))]
        }
        // Before the first train the first departure keeps its
        // .beforeFirst kind; the ones after it are ordinary
        // scheduled departures (the 之后 row).
        return deps.filter { Double($0) >= nowSvc }.prefix(max(1, limit)).map { dep in
            NextTrainEstimate(kind: dep == last ? .lastTrain
                                   : (nowSvc < Double(first) && dep == first ? .beforeFirst : .scheduled),
                              timeText: fmt(dep),
                              waitMinutes: max(0, Int(ceil(Double(dep) - nowSvc))),
                              serviceMinute: Double(dep),
                              isShort: shortSvc.contains(dep))
        }
    }

    static func cityName(_ city: String) -> String {
        loadIndex()
        lock.lock()
        defer { lock.unlock() }
        return cityNames[city] ?? fallbackCityNames[city] ?? city
    }

    static func lineName(city: String, key: String) -> String {
        loadIndex()
        lock.lock()
        defer { lock.unlock() }
        return lineNames[city]?[key] ?? key
    }

    static func lineColor(city: String, key: String) -> String {
        loadIndex()
        lock.lock()
        defer { lock.unlock() }
        return lineColors[city]?[key] ?? ""
    }

    static func allStations() -> [(city: String, station: String)] {
        // Flattened once and cached: suggestedEntities() and
        // entities(matching:) are called by the AppIntents
        // runtime during intent construction / picker builds and
        // must stay cheap on every call after the first.
        lock.lock()
        let cached = allStationsCache
        lock.unlock()
        if let cached = cached { return cached }
        loadIndex()
        lock.lock()
        let snapshot = cityStations
        lock.unlock()
        var out: [(city: String, station: String)] = []
        for city in cityOrder {
            for st in snapshot[city] ?? [] { out.append((city, st)) }
        }
        lock.lock()
        if allStationsCache == nil { allStationsCache = out }
        let result = allStationsCache ?? out
        lock.unlock()
        return result
    }

    static func stationExists(city: String, station: String) -> Bool {
        loadIndex()
        lock.lock()
        defer { lock.unlock() }
        return (cityStations[city] ?? []).contains(station)
    }

    /// One line's stations in line order (routes.json order,
    /// carried in the index's lineStations field). Filtered to
    /// the city's known station list so stepping never lands
    /// on a station the index does not carry. Empty when the
    /// index has no sequence for the line (older index) —
    /// callers fall back to the city station list.
    static func lineStationSequence(city: String, lineKey: String) -> [String] {
        loadIndex()
        lock.lock()
        let seq = lineStationSequences[city]?[lineKey] ?? []
        let known = Set(cityStations[city] ?? [])
        lock.unlock()
        if known.isEmpty { return seq }
        return seq.filter { known.contains($0) }
    }

    /// Line keys serving one station, in display order: the
    /// timetable's lines first (same order as lines()), then
    /// any sequence-only lines (station in the routes sequence
    /// but without timetable data). The static widget steps
    /// along the first of these unless a line was persisted.
    static func lineKeys(city: String, station: String) -> [String] {
        var keys = lines(city: city, station: station).map { $0.key }
        loadIndex()
        lock.lock()
        let byLine = lineStationSequences[city] ?? [:]
        lock.unlock()
        for key in sortedLineKeys(Array(byLine.keys)) where (byLine[key] ?? []).contains(station) && !keys.contains(key) {
            keys.append(key)
        }
        return keys
    }

    /// The station strip for the redesigned widget
    /// (2026-12-18): `station` plus the next stations toward
    /// `dir` on `lineKey`, at most `count` names. Direction
    /// is resolved from the terminus position in the line
    /// sequence; loop directions （内环/外环） use the same
    /// ring orientation table as directionLabel and wrap
    /// around. A terminus not in the sequence (branch
    /// workings) falls back to sequence order. Fewer than
    /// `count` names near a terminus is fine — the strip
    /// just ends there; names are never invented.
    static func nextStations(city: String, lineKey: String, station: String,
                             dir: String, count: Int) -> [String] {
        let seq = lineStationSequence(city: city, lineKey: lineKey)
        guard seq.count > 1, let idx = seq.firstIndex(of: station) else { return [station] }
        if dir == "内环" || dir == "外环",
           let forwardInner = ringForwardIsInner[city]?[lineKey] {
            let forward = (dir == "内环") == forwardInner
            let n = seq.count
            return (0..<min(count, n)).map { k in
                forward ? seq[(idx + k) % n] : seq[(idx - k % n + n) % n]
            }
        }
        let forward: Bool
        if let dirIdx = seq.firstIndex(of: dir) {
            forward = dirIdx >= idx
        } else {
            forward = idx < seq.count - 1
        }
        var out: [String] = []
        var i = idx
        while out.count < count && seq.indices.contains(i) {
            out.append(seq[i])
            i += forward ? 1 : -1
        }
        return out
    }

    /// Line keys in display order: numeric keys ascending first,
    /// then the rest alphabetically (same rule as SubwayTimetable).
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

    /// First/last trains for one station, grouped by line. Empty
    /// when the station has no timetable data — the widget then
    /// shows a placeholder instead of inventing times.
    static func lines(city: String, station: String) -> [LineTimes] {
        loadIndex()
        let byLine = timetable(city: city)[station] ?? [:]
        return sortedLineKeys(Array(byLine.keys)).map { key in
            LineTimes(key: key,
                      name: lineName(city: city, key: key),
                      colorHex: lineColor(city: city, key: key),
                      dirs: byLine[key] ?? [])
        }
    }

    // MARK: - Language (system-only; see file header)

    enum WidgetLanguage {
        case zhHans, zhHant, english
        var i18nIndex: Int {
            switch self {
            case .zhHans: return 0
            case .zhHant: return 1
            case .english: return 2
            }
        }
    }

    static func currentLanguage() -> WidgetLanguage {
        let sys = Locale.preferredLanguages.first ?? Bundle.main.preferredLocalizations.first ?? ""
        if sys.hasPrefix("zh-Hant") || sys.hasPrefix("zh-HK") || sys.hasPrefix("zh-TW") || sys.hasPrefix("zh-MO") { return .zhHant }
        if sys.hasPrefix("en") { return .english }
        return .zhHans
    }

    private static let widgetStrings: [String: [String]] = [
        "widget.title": ["首末班车", "首末班車", "First & Last Trains"],
        "widget.first": ["首", "首", "First"],
        "widget.last": ["末", "末", "Last"],
        "widget.firstCol": ["首班", "首班", "First"],
        "widget.lastCol": ["末班", "末班", "Last"],
        "widget.toward": ["开往", "開往", "To "],
        "widget.noData": ["暂无时刻表数据", "暫無時刻表資料", "No timetable data yet"],
        "widget.notFound": ["未找到该车站", "未找到該車站", "Station not found"],
        "widget.pickHint": ["长按小组件选择车站", "長按小工具選擇車站", "Long-press to pick a station"],
        "widget.moreLines": ["还有 {n} 条线路", "還有 {n} 條線路", "{n} more lines"],
        "widget.next": ["下一班", "下一班", "Next"],
        "widget.est": ["预估", "預估", "est."],
        "widget.short": ["区间车", "區間車", "short-route"],
        "widget.aboutMins": ["约 {n} 分钟", "約 {n} 分鐘", "in ~{n} min"],
        "widget.inMins": ["还有 {n} 分钟", "還有 {n} 分鐘", "in {n} min"],
        "widget.soon": ["即将发车", "即將發車", "departing"],
        "widget.passed": ["末班车已过", "末班車已過", "Last train gone"],
        "widget.lastTrain": ["末班车", "末班車", "last train"],
        "widget.minutes": ["分钟", "分鐘", "min"],
        "widget.after": ["之后", "之後", "then"],
        "widget.rideCode": ["乘车码", "乘車碼", "Ride code"],
        "widget.transitCard": ["一卡通", "一卡通", "Transit card"],
        "widget.transitCardGeneric": ["交通卡", "交通卡", "Transit card"],
        "widget.tapOpen": ["点击打开", "點擊打開", "Tap to open"],
        "widget.openTransit": ["打开一卡通", "打開一卡通", "Open transit app"],
        "widget.openRideCode": ["打开乘车码", "打開乘車碼", "Open ride code"],
        "widget.wechatRideCode": ["微信乘车码", "微信乘車碼", "WeChat ride code"],
        "widget.nearby": ["附近车站", "附近車站", "Nearby"],
        "widget.meeting": ["集结点", "集結點", "Meeting Point"],
        "widget.inHoursMins": ["还有 {h} 小时 {m} 分钟", "還有 {h} 小時 {m} 分鐘", "in {h}h {m}min"],
    ]

    static func t(_ key: String, lang: WidgetLanguage, vars: [String: String] = [:]) -> String {
        let arr = widgetStrings[key] ?? [key, key, key]
        var s = arr[lang.i18nIndex]
        for (k, v) in vars { s = s.replacingOccurrences(of: "{" + k + "}", with: v) }
        return s
    }

    /// Direction-copy station name (user 2026-12-17): only a
    /// railway station takes a trailing 站 （西直门站； 朝阳站
    /// never doubled); ordinary termini take none. Loop
    /// directions （内环/外环） are written as the next station
    /// from `station` on `lineKey`, same rule. Mirrors
    /// TransferEngine.dirStationStr; the small tables are
    /// duplicated because the widget/Watch targets do not
    /// compile TransferTables/TransferLabels (ring
    /// orientation = ringForwardIsInner there, suffix list =
    /// railway-table names not already ending in 站， airport
    /// entries excluded).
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

    static func directionLabel(city: String, dir: String,
                               lineKey: String? = nil,
                               station: String? = nil,
                               lang: WidgetLanguage = .zhHans) -> String {
        var raw = dir
        if raw == "内环" || raw == "外环" {
            guard let lineKey, let station,
                  let forwardInner = ringForwardIsInner[city]?[lineKey]
            else { return raw }
            let sts = lineStationSequence(city: city, lineKey: lineKey)
            guard sts.count > 1, let idx = sts.firstIndex(of: station)
            else { return raw }
            let forward = (raw == "内环") == forwardInner
            let n = sts.count
            raw = forward ? sts[(idx + 1) % n] : sts[(idx - 1 + n) % n]
        }
        if lang == .english || raw.hasSuffix("站") { return raw }
        return (railwaySuffixStations[city] ?? []).contains(raw) ? raw + "站" : raw
    }
}
