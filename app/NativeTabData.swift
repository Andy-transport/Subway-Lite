import Foundation

// MARK: - Shared data/logic for the native Timetable + Search tabs
//
// The 时刻表 (timetable) and 搜索 (stations) tabs are native SwiftUI
// now, on top of the same TransferEngine + bundled JSON the native
// Transfer page uses (transfer/<city>/*.json + timetable/<city>.json,
// bundled by build.sh). Everything here is a direct port of the web
// timetable/search logic in web/template.html — same data, same
// rules, estimates stay labelled 预估.

// MARK: City data cache (shared by the two tab stores)

final class NativeCityDataCache {
    static let shared = NativeCityDataCache()
    private var cache: [String: TransferCityData] = [:]
    private let queue = DispatchQueue(label: "metro.nativeCityData", qos: .userInitiated)

    /// Load (or reuse) the parsed city data off the main thread;
    /// completion runs on the main queue. Callers guard staleness
    /// with their own generation counter, like TransferStore.
    func load(_ city: String, completion: @escaping (TransferCityData?) -> Void) {
        // 石家庄1号线 2026-12-26 启用 (C73): the stamp
        // flips at activation and at weekday↔weekend
        // first-train changes, so a process running across
        // midnight never serves the stale table.
        let key = city == "sjz" ? city + "|" + SjzLine1Dec26.stamp : (city == "gz" ? city + "|" + GzDec30.stamp : (city == "jn" ? city + "|" + JnDec27.stamp : (city == "nb" ? city + "|" + NbDec28.stamp : (city == "hz" ? city + "|" + HzDec30.stamp : (city == "bj" && Dec2026MapSwitch.active ? "bj|dec2026" : city)))))
        if let hit = cache[key] {
            DispatchQueue.main.async { completion(hit) }
            return
        }
        queue.async { [weak self] in
            // 22号线 opened 2026-12-26: base routes.json has no
            // "22" line (it rides in via BjPlanData.augmented),
            // so bare-cache consumers （客流徽章/条、交通函数、
            // 时刻表） missed it entirely — grey flow chip, no
            // 22 in 交通函数. Serve the December (22-only)
            // variant as the ordinary Beijing data set from
            // the opening date; augmented() is idempotent for
            // the faces that augment again (search/乘车/地图）.
            let loaded = TransferDataLoader.loadCity(city)
            let data = (city == "bj" && Dec2026MapSwitch.active)
                ? loaded.map { BjPlanData.augmented($0, dec2026Only: true) }
                : loaded
            DispatchQueue.main.async {
                if let data = data { self?.cache[key] = data }
                completion(data)
            }
        }
    }
}

// MARK: Service alerts (web visibleServiceAlerts feed)

struct ServiceAlertItem: Identifiable {
    var id: String { city + "|" + title + "|" + from }
    var city: String
    var type: String   // extension / adjustment / notice
    var title: String
    var body: String
    var from: String
    var to: String
    var upcoming: Bool

    /// Parse the JSON the web's visibleServiceAlerts() returns
    /// (already filtered to the current city and unexpired).
    static func parse(_ json: String) -> [ServiceAlertItem] {
        guard let root = TransferJSON.parse(Data(json.utf8)), let arr = root.arr else { return [] }
        return arr.compactMap { a in
            guard let city = a["city"]?.str, let title = a["title"]?.str,
                  let body = a["body"]?.str, let from = a["from"]?.str,
                  let to = a["to"]?.str else { return nil }
            return ServiceAlertItem(city: city, type: a["type"]?.str ?? "notice",
                                    title: title, body: body, from: from, to: to,
                                    upcoming: a["upcoming"]?.bool ?? false)
        }
    }
}

// MARK: Timetable ports (web template.html)

extension TransferEngine {

    // MARK: Line list (web ttLineList)

    struct TtLineInfo {
        var key: String
        var name: String
        var color: String
        var text: String
        var stations: [String]
        var loop: Bool
    }

    /// All lines for the current city, plus the timetable-only
    /// Shanghai lines (Maglev + Airport Link, not in routes.json)
    /// with their station order. Display order (user 2026-12-04:
    /// 「18放17后面」): numbered lines ascending by number first,
    /// named lines after, each group keeping routes order (stable).
    /// Data order itself is untouched.
    func ttLineList() -> [TtLineInfo] {
        var out: [TtLineInfo] = []
        // 22号线 opens 2026-12-26 (unified): from that date
        // it lists in ordinary mode when the data carries it.
        let planInactive = city == "bj" && !BjPlanData.isActive(city: city)
            && !BjPlanData.isDec2026Active(city: city)
            && !Dec2026MapSwitch.active
        for k in data.lineOrder {
            // JXB （昝岗支线） is merged into 大兴机场线-京雄快线
            // for display (user 2026-12-12 合二为一）: the line
            // list shows one line; 昝岗 appears as the branch
            // station off 雄安 in the DAX station list.
            // 26C30: 22号线线路加回. C65: timetable restored
            // (首末班 + 推算逐分钟， labelled 预估); ordinary
            // mode hides the line until the unified opening
            // date 2026-12-26, 建设图 mode lists it before.
            // C72: same-name branch spurs (BR-*) never
            // list separately; their stations ride the
            // main line's list/detail badges.
            if k == "JXB" || k.hasPrefix("BR-")
                || (planInactive && k == "22") { continue }
            // Packed construction lines (CON*) and the
            // 京雄快线 search line (JX) list only while
            // the 建设地图 is selected (user 2026-12-20);
            // a stale augmented engine must not leak them
            // into ordinary search/通长.
            if k.hasPrefix("CON") || k == "JX",
               !ConstructionMap48.isSearchActive(city: city) { continue }
            guard let l = data.lines[k] else { continue }
            // DAX display stations: ordinary/建设图 data
            // shows the operating sequence only
            // (displayedDaxStations); in 建设地图 search
            // data the 北延 has merged in (C72), so the
            // line's own sequence 丽泽商务区—草桥—大兴新城
            // —大兴机场 lists, with 京雄快线 separate (JX).
            var stations = (k == "DAX"
                && !ConstructionMap48.isSearchActive(city: city))
                ? BjPlanData.displayedDaxStations : l.stations
            // Stale augmented engine after construction
            // search closes: merged construction-only
            // stations leave the listed sequences too.
            if !ConstructionMap48.isSearchActive(city: city),
               !data.constructionOnlyStations.isEmpty {
                stations = stations.filter {
                    !data.constructionOnlyStations.contains($0)
                }
            }
            // December face (C73): construction-insertion
            // stations leave the listed sequences even on
            // a stale full engine; 红庙 stays on 14号线,
            // 广渠门外 stays on 7号线 only.
            if BjPlanData.isDec2026Active(city: city) {
                let excluded =
                    BjPlanData.dec2026ExcludedStationNames
                stations = stations.filter {
                    !excluded.contains($0)
                        && !(k == "17" && $0 == "广渠门外")
                }
            }
            out.append(TtLineInfo(key: k, name: l.name, color: l.color,
                                  text: lineTextColor(l.color, k),
                                  stations: stations, loop: l.loop))
        }
        if city == "sh" {
            out.append(TtLineInfo(key: "MAG", name: "磁浮线", color: "009944",
                                  text: "#ffffff", stations: ["龙阳路", "浦东1号2号航站楼"], loop: false))
            out.append(TtLineInfo(key: "AIR", name: "市域机场线", color: "0066CC",
                                  text: "#ffffff",
                                  stations: ["虹桥2号航站楼", "中春路", "景洪路", "三林南", "康桥东", "上海国际旅游度假区", "浦东1号2号航站楼"],
                                  loop: false))
        }
        func lineNumber(_ name: String) -> Int? {
            let digits = name.prefix(while: { $0.isNumber })
            return digits.isEmpty ? nil : Int(digits)
        }
        return out.enumerated().sorted { a, b in
            let na = lineNumber(a.element.name), nb = lineNumber(b.element.name)
            switch (na, nb) {
            case let (x?, y?): return x != y ? x < y : a.offset < b.offset
            case (_?, nil): return true
            case (nil, _?): return false
            case (nil, nil): return a.offset < b.offset
            }
        }.map { $0.element }
    }

    /// Web ttLineFiltered: name / Hant name / display name / key.
    func ttLineFiltered(query: String) -> [TtLineInfo] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let list = ttLineList()
        if q.isEmpty { return list }
        return list.filter { ln in
            ln.name.lowercased().contains(q)
                || transferToHant(ln.name).lowercased().contains(q)
                || lineName(ln.name, ln.key).lowercased().contains(q)
                || ln.key.lowercased().contains(q)
        }
    }

    /// Web ttStationFiltered (timetable tab): station-level search
    /// while no line/station is open — name / Hant / pinyin /
    /// initials, slice 200, line-order sorted.
    func ttStationFiltered(query: String) -> [TransferStation] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return [] }
        let list = Array(data.stations.filter {
            $0.n.contains(q) || transferToHant($0.n).contains(q)
                || $0.py.contains(q) || $0.ini.contains(q) || $0.matchesAlias(q)
        }.prefix(200))
        return sortByLineOrder(list)
    }

    // MARK: Operating status (web opStatus/opLabel/opClass)

    struct OpStatus {
        var running: Bool?   // nil = unknown (no data)
        var last: Bool = false
        var label: String = ""
    }

    func opStatus(_ d: TimetableDir, now: Date = Date()) -> OpStatus {
        guard let f = toMin(d.first), let l = toMin(d.last) else {
            return OpStatus(running: nil, label: "")
        }
        let cal = Calendar.current
        let nowMin = cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now)
        let running: Bool
        if l < f { running = nowMin >= f || nowMin <= l }
        else { running = nowMin >= f && nowMin <= l }
        if running {
            let untilLast = (l < f) ? (nowMin <= l ? l - nowMin : (l + 1440) - nowMin) : (l - nowMin)
            if untilLast <= 30 { return OpStatus(running: true, last: true, label: t("tr.op.last")) }
            return OpStatus(running: true, label: t("tr.op.running"))
        }
        if l < f { return OpStatus(running: false, label: t("tr.op.notyet", ["t": d.first ?? ""])) }
        if nowMin < f { return OpStatus(running: false, label: t("tr.op.notyet", ["t": d.first ?? ""])) }
        return OpStatus(running: false, label: t("tr.op.over"))
    }


    /// Operating status with station/line context: where a
    /// usable full-day table exists it decides, so the badge
    /// agrees with the 全天时刻表 / next trains below it.
    /// The first/last summary can disagree — e.g. 积水潭
    /// 2号线内环 summary last 22:15 is the full-loop last,
    /// while the full table still has departures to 22:55,
    /// which made the badge claim 末班车已过 at 22:19 with
    /// next trains listed underneath (user 2026-12-11).
    /// Directions without a usable full table (fullNext nil,
    /// incl. corrupt tables it rejects) keep the summary rule.
    func opStatus(station: String, line: String, dir d: TimetableDir,
                  now: Date = Date()) -> OpStatus {
        // Closed / deferred station: no operating badge
        // (the red 施工封闭 / 暂缓开通 label carries it).
        if timetableHiddenReason(station: station,
                                 lineKey: line) != nil {
            return OpStatus(running: nil, label: "")
        }
        guard let fn = fullNext(station: station, line: line,
                                dir: d.dir, now: now) else {
            return opStatus(d, now: now)
        }
        switch fn.kind {
        case .before:
            return OpStatus(running: false,
                            label: t("tr.op.notyet", ["t": fn.first]))
        case .over:
            return OpStatus(running: false, label: t("tr.op.over"))
        case .run:
            let (_, _, nowSvc) = fullServiceContext(now: now)
            if Double(fn.lastSvcMin) - nowSvc <= 30 {
                return OpStatus(running: true, last: true,
                                label: t("tr.op.last"))
            }
            return OpStatus(running: true, label: t("tr.op.running"))
        }
    }

    /// Whole-line operating state for the line page header
    /// (user 2026-12-17: 线路页加运营状态，已结束显示
    /// 已结束运营）: true while any known station/direction
    /// on the line is still running, false once every known
    /// direction has ended, nil when the line has no usable
    /// first/last data at all (nothing invented — the header
    /// then shows no status). Deferred / construction-closed
    /// stations do not vote. Short-turn lasts count too: a
    /// 区间车 can still be running after the full-route last
    /// at a station. Shanghai Fri/Sat extended lasts and
    /// Beijing full-day tables are honoured via the same
    /// effectiveDir / opStatus path as the station badges.
    func lineOperatingStatus(lineKey: String, stations: [String],
                             now: Date = Date()) -> Bool? {
        var sawKnown = false
        for station in stations
        where !isDeferred(station: station, lineKey: lineKey) {
            for rawDir in data.timetable[station]?[lineKey] ?? [] {
                let dir = effectiveDir(rawDir, line: lineKey,
                                       station: station, now: now)
                let s = opStatus(station: station, line: lineKey,
                                 dir: dir, now: now)
                if s.running == true { return true }
                if s.running == false { sawKnown = true }
                if let shortLast = dir.shortLast, dir.first != nil {
                    var short = dir
                    short.last = shortLast
                    let ss = opStatus(short, now: now)
                    if ss.running == true { return true }
                    if ss.running == false { sawKnown = true }
                }
            }
        }
        return sawKnown ? false : nil
    }

    // MARK: Next trains (web nextTrains — up to 3 departures)

    struct NextTrainsResult {
        enum Kind { case before, over, run }
        struct Item {
            var time: String
            var mins: Int
            var est: Bool
            var last: Bool
            var short: Bool = false   // 区间车 (full-table data only)
            var terminus: String? = nil  // 区间车终点站 (when known)
            var express: Bool = false // 直达车 (Shanghai Line 16 express16)
        }
        var kind: Kind
        var first: String = ""
        var last: String = ""
        var mins: Int = 0
        var items: [Item] = []
    }

    /// Direct port of template.html nextTrains(d): the bundled
    /// timetable only carries first/last times, so in-service
    /// departures sit on a grid anchored at the first train with an
    /// assumed 6-minute headway (labelled 预估); the real last
    /// train is appended when the grid would pass it. Service-day
    /// rule matches the web: after midnight the previous day's
    /// service still counts until the last train.
    func nextTrains(_ d: TimetableDir, now: Date = Date(),
                    headwayAt: ((Double) -> Double)? = nil) -> NextTrainsResult? {
        guard let f = toMin(d.first), let l = toMin(d.last) else { return nil }
        // Assumed minutes between trains when no headway data
        // exists; Shanghai passes its official period headways
        // via headwayAt (service-minute -> minutes).
        let headway = 6.0
        let cal = Calendar.current
        let nowM = Double(cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now))
            + Double(cal.component(.second, from: now)) / 60
        let last = l < f ? l + 1440 : l
        var svc = nowM
        if svc < Double(f), svc + 1440 <= Double(last) { svc += 1440 }
        func fmt(_ m: Double) -> String {
            let v = ((Int(m.rounded()) % 1440) + 1440) % 1440
            return String(format: "%02d:%02d", v / 60, v % 60)
        }
        if svc < Double(f) {
            return NextTrainsResult(kind: .before, first: fmt(Double(f)),
                                    mins: Int((Double(f) - svc).rounded(.up)))
        }
        if svc > Double(last) {
            return NextTrainsResult(kind: .over, last: fmt(Double(last)))
        }
        var items: [NextTrainsResult.Item] = []
        // Walk the departure grid from the first train, stepping
        // by the headway in force at each departure (constant 6
        // without headway data -- identical to the old grid).
        func step(_ t: Double) -> Double { max(0.5, headwayAt?(t) ?? headway) }
        var t = Double(f)
        var steps = 0
        while t < svc && steps < 4000 { t += step(t); steps += 1 }
        for _ in 0..<3 {
            if t > Double(last) { break }
            items.append(NextTrainsResult.Item(
                time: fmt(t), mins: max(0, Int((t - svc).rounded(.up))),
                est: t != Double(last), last: t == Double(last)))
            t += step(t)
        }
        if (items.isEmpty || !items[items.count - 1].last), items.count < 3 {
            items.append(NextTrainsResult.Item(
                time: fmt(Double(last)), mins: max(0, Int((Double(last) - svc).rounded(.up))),
                est: false, last: true))
        }
        return NextTrainsResult(kind: .run, items: items)
    }

    // MARK: Full-day timetable (Beijing, bj-full.json)

    /// One direction's real departures from the harvested
    /// full-day table. `time` is "HH:mm"; `mins` minutes away.
    struct FullNext {
        enum Kind { case before, run, over }
        struct Dep {
            var time: String
            var mins: Int
            var isLast: Bool
            var isShort: Bool
            var terminus: String? = nil
            var isFirst: Bool = false   // first departure of the service day
        }
        var kind: Kind
        var first: String = ""
        var last: String = ""
        var mins: Int = 0
        var deps: [Dep] = []
        var lastSvcMin: Int = 0   // last departure, service-day minutes
        /// Minutes come from a derived grid (22号线推算版),
        /// not an operator table — label 预估.
        var estimated: Bool = false
    }

    func fullTimes(station: String, line: String, dir: String) -> FullDirTimes? {
        data.fullTimetable[station]?[line]?[dir]
    }

    func hasFullTimetable(station: String) -> Bool {
        !(data.fullTimetable[station]?.isEmpty ?? true)
    }

    /// B63 XJ-1: per station+line real harvested slots.
    /// Unlike hasFullTimetable(line:) this never falls
    /// back to the B34 estimated table, so footnote
    /// wording can tell a real line （巴沟 10号线） from an
    /// estimated one （巴沟 西郊线 / 荣昌东街 亦庄T1) at the
    /// same station.
    func hasFullTimetable(station: String, line: String) -> Bool {
        data.fullTimetable[station]?[line]?.values.contains {
            !$0.weekday.isEmpty || !$0.weekend.isEmpty
        } ?? false
    }

    /// Line-level full-table presence (user 2026-12-17
    /// 「没有时刻表就不留时刻表入口了」): true when any
    /// station on the line has a harvested full-day table.
    /// Line-level, not station-level — a station missing
    /// its own table on a covered line keeps its entry and
    /// the page falls back to first/last there.
    /// Lines with no table anywhere （亦庄T1 / 西郊线，
    /// and every line in cities without a `-full.json`) get
    /// no timetable entry at all.
    func hasFullTimetable(line: String) -> Bool {
        if data.fullTimetable.values.contains(where: { byLine in
            byLine[line]?.values.contains {
                !$0.weekday.isEmpty || !$0.weekend.isEmpty
            } ?? false
        }) { return true }
        // B34 (user 2026-12-17 「咱们也推算整体补齐」
        // 「47城市都补齐」): every other city/line gets an
        // estimated full-day table derived from its
        // first/last times and headways, labelled 预估 —
        // so the timetable entry shows wherever the line
        // has any first/last anchor to derive from.
        return data.timetable.values.contains { byLine in
            (byLine[line] ?? []).contains {
                $0.first != nil && $0.last != nil
            }
        }
    }

    /// Service-day context for the full table: before 04:00 the
    /// previous day's service still runs, so the day type and
    /// the "now" minute both roll back (same 04:00 rule as the
    /// rest of the app). Weekday/weekend follows the service
    /// date (Mon–Fri weekday, Sat/Sun weekend; public holidays
    /// are not modelled and follow the weekday rule).
    /// `weekend` is the table-bucket selector: true picks
    /// the `e` table, false the `w` table. For every line
    /// except Beijing 首都机场线 that is Sat/Sun vs Mon–Fri.
    /// AP posters publish only 周五 (stored in `w`) and
    /// 周一至周四+双休日 (stored in `e`), so for AP the
    /// selector is "not Friday" (B62 residual fix).
    private func fullServiceContext(now: Date, line: String? = nil)
        -> (weekend: Bool, holiday: Bool, nowSvc: Double) {
        let cal = Calendar.current
        let hour = cal.component(.hour, from: now)
        let nowM = Double(hour * 60 + cal.component(.minute, from: now))
            + Double(cal.component(.second, from: now)) / 60
        let svcDate = hour < 4
            ? (cal.date(byAdding: .day, value: -1, to: now) ?? now) : now
        // 26D19: statutory holiday / 调休 makeup judgement
        // (22号线 holiday table); other lines keep the
        // exact pre-D19 bucket (see bjDayBucket).
        let bucket = TransferEngine.bjDayBucket(
            city: data.city, line: line, serviceDate: svcDate,
            calendar: cal)
        return (bucket.weekend, bucket.holiday,
                hour < 4 ? nowM + 1440 : nowM)
    }

    /// Departures of one direction in service-day minutes
    /// (after-midnight <04:00 rolls past 1440), sorted, plus the
    /// short-route subset. Falls back to the other day type
    /// when the requested one has no table (a few directions
    /// were published with a single table).
    private func fullDepartures(_ ft: FullDirTimes, weekend: Bool,
                                holiday: Bool = false)
        -> (deps: [Int], short: Set<Int>, terminus: [Int: String]) {
        // 26D19: holiday table when the line publishes one
        // (22号线); empty holiday data falls through to
        // the weekend/weekday rule below.
        if holiday, !ft.holiday.isEmpty {
            func svcH(_ m: Int) -> Int { m < 240 ? m + 1440 : m }
            var termSvc: [Int: String] = [:]
            for (m, t) in ft.terminusHoliday { termSvc[svcH(m)] = t }
            return (ft.holiday.map(svcH).sorted(),
                    Set(ft.shortHoliday.map(svcH)), termSvc)
        }
        var raw = weekend ? ft.weekend : ft.weekday
        var short = weekend ? ft.shortWeekend : ft.shortWeekday
        var term = weekend ? ft.terminusWeekend : ft.terminusWeekday
        if raw.isEmpty {
            raw = weekend ? ft.weekday : ft.weekend
            short = weekend ? ft.shortWeekday : ft.shortWeekend
            term = weekend ? ft.terminusWeekday : ft.terminusWeekend
        }
        func svc(_ m: Int) -> Int { m < 240 ? m + 1440 : m }
        var termSvc: [Int: String] = [:]
        for (m, t) in term { termSvc[svc(m)] = t }
        return (raw.map(svc).sorted(), Set(short.map(svc)), termSvc)
    }

    /// Real next departures (up to 3) for one Beijing
    /// direction; nil when the direction has no full table —
    /// callers then keep the 6-minute-grid estimate, labelled
    /// 预估 as before.
    func fullNext(station: String, line: String, dir: String,
                  now: Date = Date()) -> FullNext? {
        guard let ft = fullTimes(station: station, line: line, dir: dir) else { return nil }
        let (weekend, holiday, nowSvc) = fullServiceContext(now: now, line: line)
        let (allDeps, short, term) = fullDepartures(ft, weekend: weekend, holiday: holiday)
        // Harvest sanity check (same rule as anchoredDeps): some
        // bj-full lists are truncated/shifted — e.g. 人民大学
        // 12号线往东坝北 weekday ends 19:03 against an official
        // last of 23:36, which made the route-detail trip card
        // claim 末班车已过·末班 19:03 at 22:05. A usable full
        // list must cover the official first/last window;
        // otherwise return nil so callers fall back to the
        // first/last headway grid instead of corrupt minutes.
        var deps = allDeps
        if let entry = data.timetable[station]?[line]?
            .first(where: { $0.dir == dir }),
           let f0 = toMin(entry.first), let l0 = toMin(entry.last) {
            func svc(_ m: Int) -> Int { m < 240 ? m + 1440 : m }
            let f = svc(f0)
            var l = svc(l0)
            if l < f { l += 1440 }
            deps = allDeps.filter { $0 >= f - 90 && $0 <= l + 90 }
            if deps.isEmpty
                || (deps.min() ?? Int.max) > f + 60
                || (deps.max() ?? Int.min) < l - 60 {
                return nil
            }
        }
        guard let first = deps.first, let last = deps.last else { return nil }
        func fmt(_ m: Int) -> String {
            let v = ((m % 1440) + 1440) % 1440
            return String(format: "%02d:%02d", v / 60, v % 60)
        }
        if nowSvc < Double(first) {
            return FullNext(kind: .before, first: fmt(first),
                            mins: Int((Double(first) - nowSvc).rounded(.up)),
                            lastSvcMin: last, estimated: ft.estimated)
        }
        if nowSvc > Double(last) {
            return FullNext(kind: .over, last: fmt(last), lastSvcMin: last,
                            estimated: ft.estimated)
        }
        let upcoming = deps.filter { Double($0) >= nowSvc }.prefix(3).map { m in
            FullNext.Dep(time: fmt(m),
                         mins: max(0, Int((Double(m) - nowSvc).rounded(.up))),
                         isLast: m == last, isShort: short.contains(m),
                         terminus: term[m], isFirst: m == first)
        }
        return FullNext(kind: .run, deps: Array(upcoming), lastSvcMin: last,
                        estimated: ft.estimated)
    }

    /// Estimated current station of the train that next
    /// departs `station` at `depSvcMin` (service-day minute)
    /// towards `dir`, inferred by chaining the same train's
    /// departures backwards through upstream stations' full
    /// tables (user 2026-12-17 「目前已到达YY站」). Nil when
    /// it cannot be inferred — no full table, unknown travel
    /// direction, branch/interval origin not yet departed,
    /// or the chain breaks — callers then keep the
    /// 即将进站 wording. The result is an estimate from the
    /// timetable, never a live position.
    func fullTrainCurrentStation(station: String, line: String,
                                 dir: String, depSvcMin: Int,
                                 now: Date = Date()) -> String? {
        guard let ln = data.lines[line],
              let idx = ln.stations.firstIndex(of: station) else { return nil }
        // Travel sign along the station list. Loop directions
        // are named 内环/外环, not a terminus: Beijing station
        // order runs 外环 on 2号线 and 内环 on 10号线
        // (convert_bj_full ring rule); other loops have no
        // full table, so they stay uninferred.
        let step: Int
        if dir == "内环" || dir == "外环" {
            guard line == "2" || line == "10" else { return nil }
            let plusIsInner = line == "10"
            step = (dir == "内环") == plusIsInner ? 1 : -1
        } else if let termIdx = ln.stations.firstIndex(of: dir) {
            guard termIdx != idx else { return nil }
            step = termIdx > idx ? 1 : -1
        } else {
            return nil
        }
        let (weekend, holiday, nowSvc) = fullServiceContext(now: now, line: line)
        var curIdx = idx
        var curTime = depSvcMin
        // Walk upstream matching the same train: at each
        // previous station its departure is the latest one
        // before the time at the next station, within a
        // plausible inter-station gap. The first upstream
        // station whose matched departure is already past
        // is where the train roughly is now.
        for _ in 0..<ln.stations.count {
            var prevIdx = curIdx - step
            if ln.loop {
                prevIdx = (prevIdx + ln.stations.count) % ln.stations.count
            } else if prevIdx < 0 || prevIdx >= ln.stations.count {
                return nil   // origin not reached yet / terminus
            }
            let prev = ln.stations[prevIdx]
            guard let ft = fullTimes(station: prev, line: line, dir: dir),
                  let curFt = fullTimes(station: ln.stations[curIdx],
                                        line: line, dir: dir)
            else { return nil }
            let deps = fullDepartures(ft, weekend: weekend, holiday: holiday).deps
            let curDeps = fullDepartures(curFt, weekend: weekend, holiday: holiday).deps
            // Typical inter-station gap from the two tables
            // (median first-departure-after gap). Matching by
            // latest departure before curTime alone would pick
            // the FOLLOWING train at peak headways shorter
            // than the inter-station run, so match nearest to
            // curTime minus the typical gap instead.
            var gaps: [Int] = []
            var j = 0
            for d in deps {
                while j < curDeps.count && curDeps[j] <= d { j += 1 }
                if j < curDeps.count && curDeps[j] - d <= 15 {
                    gaps.append(curDeps[j] - d)
                }
            }
            guard !gaps.isEmpty else { return nil }
            let typical = gaps.sorted()[gaps.count / 2]
            let target = curTime - typical
            guard let t = deps.min(by: { abs($0 - target) < abs($1 - target) }),
                  abs(t - target) <= 2, t < curTime else { return nil }
            if Double(t) <= nowSvc {
                return prev == station ? nil : prev
            }
            curIdx = prevIdx
            curTime = t
        }
        return nil
    }

    /// Shanghai Fri/Sat extended last train for one direction
    /// (sh-headway.json lastExt), when the service day of
    /// `now` (04:00 rule) is Friday or Saturday. Nil otherwise
    /// — callers keep the standard Sun–Thu last from sh.json.
    func shExtLast(line: String, station: String, dir: String, now: Date) -> String? {
        guard data.city == "sh" else { return nil }
        let cal = Calendar.current
        let hour = cal.component(.hour, from: now)
        let svcDate = hour < 4
            ? (cal.date(byAdding: .day, value: -1, to: now) ?? now) : now
        let wd = cal.component(.weekday, from: svcDate)   // 1=Sun ... 7=Sat
        guard wd == 6 || wd == 7 else { return nil }
        return data.shLastExt[line]?[station]?[dir]
    }

    /// The direction entry with its last train replaced by the
    /// Fri/Sat extended last where one applies (Shanghai
    /// lastExt); unchanged otherwise. Display, operating
    /// badge and next-train estimates all read through this,
    /// so a Fri/Sat night no longer "closes" ~1.5 h early.
    /// The extended last only wins when it is actually later
    /// (service-day minutes) than the standard one.
    func effectiveDir(_ d: TimetableDir, line: String, station: String,
                      now: Date) -> TimetableDir {
        guard let ext = shExtLast(line: line, station: station, dir: d.dir, now: now),
              let extM = toMin(ext) else {
            return filledEstimatedDir(d, line: line, station: station)
        }
        if let std = d.last, let stdM = toMin(std) {
            func svc(_ m: Int) -> Int { m < 240 ? m + 1440 : m }
            guard svc(extM) > svc(stdM) else {
                return filledEstimatedDir(d, line: line, station: station)
            }
        }
        var out = d
        out.last = ext
        return filledEstimatedDir(out, line: line, station: station)
    }

    /// Fill missing first/last by derivation along the
    /// line (B34 estimated tables), marked estimated so
    /// every display labels it 预估. Terminus direction
    /// (dir == station, no departures) stays empty.
    func filledEstimatedDir(_ d: TimetableDir, line: String,
                            station: String) -> TimetableDir {
        guard d.first == nil || d.last == nil, d.dir != station,
              let fl = estimatedFirstLast(station: station,
                                          line: line, dir: d.dir)
        else { return d }
        var out = d
        func fmt(_ m: Int) -> String {
            let v = ((m % 1440) + 1440) % 1440
            return String(format: "%02d:%02d", v / 60, v % 60)
        }
        if out.first == nil { out.first = fmt(fl.first) }
        if out.last == nil { out.last = fmt(fl.last) }
        out.estimated = true
        return out
    }

    /// Next trains with station/line context: Beijing
    /// directions with a full table answer from real
    /// departures (est=false, 区间车 flagged); everything else
    /// keeps the grid estimate above.
    func nextTrains(station: String, line: String, dir d0: TimetableDir,
                    now: Date = Date()) -> NextTrainsResult? {
        if timetableHiddenReason(station: station,
                                 lineKey: line) != nil {
            return nil
        }
        let d = effectiveDir(d0, line: line, station: station, now: now)
        if let fn = fullNext(station: station, line: line, dir: d.dir, now: now) {
            switch fn.kind {
            case .before:
                return NextTrainsResult(kind: .before, first: fn.first, mins: fn.mins)
            case .over:
                return NextTrainsResult(kind: .over, last: fn.last)
            case .run:
                return NextTrainsResult(kind: .run, items: fn.deps.map {
                    NextTrainsResult.Item(time: $0.time, mins: $0.mins,
                                          est: fn.estimated, last: $0.isLast,
                                          short: $0.isShort,
                                          terminus: $0.terminus)
                })
            }
        }
        // Shanghai: official period headways (sh-headway.json)
        // replace the assumed 6-minute grid; still labelled
        // as estimates.
        var result: NextTrainsResult?
        if let hw = shHeadwayContext(line: line, station: station,
                                     dir: d.dir, now: now) {
            result = nextTrains(d, now: now, headwayAt: hw)
        } else {
            // B34: same estimated headway model as the
            // estimated full-day table (HK/Macau public
            // frequencies, generic period model elsewhere),
            // still labelled 预估.
            let weekend = fullServiceContext(now: now).weekend
            result = nextTrains(
                d, now: now,
                headwayAt: estimatedHeadway(line: line,
                                            station: station,
                                            dir: d.dir,
                                            weekend: weekend))
        }
        // Shanghai Line 16: merge the official express
        // (direct) departures into the estimate.
        if line == "16", let r = result, r.kind == .run {
            return mergeExpress16(r, station: station, dir: d.dir, now: now)
        }
        return result
    }

    /// Merge Line 16's official express (direct) departures
    /// (sh-headway.json express16) into the headway-grid
    /// estimate: real times, flagged 直达 (est=false); only
    /// at stations the expresses stop at — the data simply
    /// has no entry elsewhere, so non-stop stations never
    /// see one. The official page lists two unlabeled day
    /// groups: g1 carries the peak extras (07:30/07:45/
    /// 12:30/17:20 and the non-stop trains), so g1 is read
    /// as Mon–Fri service days and g2 (clean hourly) as
    /// Sat/Sun — flagged for on-device verification against
    /// the official site, which does not label the groups.
    private func mergeExpress16(_ r: NextTrainsResult, station: String,
                                dir: String, now: Date) -> NextTrainsResult {
        let (weekend, _, nowSvc) = fullServiceContext(now: now)
        guard let times = data.shExpress16[weekend ? "g2" : "g1"]?[dir]?[station],
              !times.isEmpty else { return r }
        func svc(_ m: Int) -> Int { m < 240 ? m + 1440 : m }
        var byMinute: [Int: NextTrainsResult.Item] = [:]
        for it in r.items {
            guard let m = toMin(it.time) else { continue }
            byMinute[svc(m)] = it
        }
        for ts in times {
            guard let m0 = toMin(ts) else { continue }
            let m = svc(m0)
            guard Double(m) >= nowSvc else { continue }
            // The real express departure wins over a grid
            // estimate landing on the same minute.
            byMinute[m] = NextTrainsResult.Item(
                time: ts, mins: max(0, Int((Double(m) - nowSvc).rounded(.up))),
                est: false, last: false, express: true)
        }
        var out = r
        out.items = byMinute.keys.sorted().prefix(3).map { byMinute[$0]! }
        return out
    }

    /// Headway lookup closure for one Shanghai direction:
    /// service-minute -> minutes between trains. Day set by
    /// service date (04:00 rule): Fri/Sat late window uses the
    /// extended-operation table when the segment has one;
    /// Sat/Sun weekend; Friday its own table where published;
    /// else weekday. Nil when the line/station has no table.
    func shHeadwayContext(line: String, station: String, dir: String,
                          now: Date,
                          weekendOverride: Bool? = nil) -> ((Double) -> Double)? {
        guard data.city == "sh", let hl = data.shHeadway[line],
              let segIdx = hl.stationSeg[station],
              hl.segments.indices.contains(segIdx) else { return nil }
        let seg = hl.segments[segIdx]
        let cal = Calendar.current
        let hour = cal.component(.hour, from: now)
        let svcDate = hour < 4
            ? (cal.date(byAdding: .day, value: -1, to: now) ?? now) : now
        let wd = cal.component(.weekday, from: svcDate)   // 1=Sun ... 7=Sat
        let base: [ShHeadwayPeriod]?
        if let weekendOverride {
            base = weekendOverride
                ? (seg.periods["we"] ?? seg.periods["wd"])
                : seg.periods["wd"]
        } else if wd == 1 || wd == 7 {
            base = seg.periods["we"] ?? seg.periods["wd"]
        } else if wd == 6, let fri = seg.periods["fri"] {
            base = fri
        } else {
            base = seg.periods["wd"]
        }
        guard let base = base, !base.isEmpty else { return nil }
        let ext = (weekendOverride == nil && (wd == 6 || wd == 7))
            ? seg.periods["ext"] : nil
        let extFrom = ext?.first.map { Double($0.from) } ?? .infinity
        func pick(_ periods: [ShHeadwayPeriod], _ t: Double) -> Double {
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


    // MARK: Estimated full-day tables (B34, all cities)
    //
    // User 2026-12-17: 「咱们也推算整体补齐」「47城市都
    // 补齐」「香港澳门公开时刻表用」. Beijing keeps its
    // harvested official table; every other city/line
    // (and Beijing lines without one: 亦庄T1 / 西郊线 /
    // 22号线） gets a full-day minute grid derived from
    // the first/last times already in the app plus a
    // headway model, always labelled 预估/估算:
    //  - Shanghai: official period headways
    //    (sh-headway.json, service.shmetro.com).
    //  - Hong Kong: MTR published average frequencies
    //    (mtr.com.hk Service Hours / Average Train
    //    Frequency, read 2026-12-17; ranges midpointed).
    //  - Macau: MLM published intervals （氹仔线约
    //    5–10.5 分， 石排灣/橫琴约 6 分；周五至日末班
    //    23:59, read 2026-12-17).
    //  - Elsewhere: generic period model by city size
    //    (assumed intervals, labelled as such).
    // Missing per-station first/last (e.g. 佛山/温州/厦门
    // only termini published, 澳门 intermediate stations)
    // are interpolated along the line's station order
    // from the known anchors (~2 min/stop fit).

    /// Directions for a station/line, synthesising
    /// terminus directions when the timetable file has
    /// no entry at this station (澳门 intermediate
    /// stations etc.). Synthesised rows are estimated.
    func dirsFor(station: String, line: String) -> [TimetableDir] {
        // 22号线首末班/逐分钟推算表接入 (C65, 2026-12-23,
        // reversing the 26C29 cancellation). Opening is
        // unified 2026-12-26: before that the timetable
        // shows only with the 建设图检索 switch on
        // (construction / December-map preview, pink-station
        // and per-minute values labelled 预估); from
        // 2026-12-26 it shows in ordinary mode too.
        if line == "22", city == "bj",
           !BjPlanData.switchOn, !Dec2026MapSwitch.active {
            return []
        }
        let real = data.timetable[station]?[line] ?? []
        if !real.isEmpty { return real }
        // Branch keys whose timetable lives under the
        // parent line (Shanghai 5B/10B/11B under 5/10/11):
        // the parent block already covers this station.
        if line.hasSuffix("B") {
            let parent = String(line.dropLast())
            if !(data.timetable[station]?[parent] ?? []).isEmpty {
                return []
            }
        }
        guard let ln = data.lines[line], ln.stations.count >= 2,
              ln.stations.contains(station),
              let firstStation = ln.stations.first,
              let lastStation = ln.stations.last else { return [] }
        let names = ln.loop ? ["内环", "外环"]
            : [firstStation, lastStation]
        return names.map { name in
            var d = TimetableDir(dir: name, first: nil, last: nil)
            d.estimated = true
            return filledEstimatedDir(d, line: line, station: station)
        }
    }

    /// First/last in service-day minutes for one
    /// direction, derived when the file has no value at
    /// this station. Nil for the terminus direction and
    /// when the line has no anchor at all.
    func estimatedFirstLast(station: String, line: String,
                            dir: String)
        -> (first: Int, last: Int, estimated: Bool)? {
        if dir == station { return nil }
        func svc(_ m: Int) -> Int { m < 240 ? m + 1440 : m }
        let entry = data.timetable[station]?[line]?
            .first { $0.dir == dir }
        var first = entry?.first.flatMap(toMin).map(svc)
        var last = entry?.last.flatMap(toMin).map(svc)
        if let f = first, let l = last {
            return (f, l < f ? l + 1440 : l, entry?.estimated ?? false)
        }
        guard let ln = data.lines[line],
              let idx = ln.stations.firstIndex(of: station)
        else { return nil }
        // Known anchors for this direction along the line.
        var firstPts: [(Int, Double)] = []
        var lastPts: [(Int, Double)] = []
        for (i, st) in ln.stations.enumerated() {
            guard let e = data.timetable[st]?[line]?
                .first(where: { $0.dir == dir }) else { continue }
            if let f = e.first.flatMap(toMin) {
                firstPts.append((i, Double(svc(f))))
            }
            if let l = e.last.flatMap(toMin) {
                var v = svc(l)
                if let f = e.first.flatMap(toMin), v < svc(f) {
                    v += 1440
                }
                lastPts.append((i, Double(v)))
            }
        }
        // Travel sign along the station list (+1 / -1);
        // loops and branches fall back to the anchors'
        // own gradient.
        var sign = 0.0
        if let t = ln.stations.firstIndex(of: dir), t != idx {
            sign = t > idx ? 1 : -1
        }
        func fit(_ pts: [(Int, Double)]) -> Int? {
            guard !pts.isEmpty else { return nil }
            if pts.count == 1 {
                let step = sign == 0 ? 2.0 : sign * 2.0
                return Int((pts[0].1
                    + Double(idx - pts[0].0) * step).rounded())
            }
            guard let firstPt = pts.first, let lastPt = pts.last
            else { return nil }
            var slope = (lastPt.1 - firstPt.1)
                / Double(max(1, lastPt.0 - firstPt.0))
            if sign != 0 {
                slope = sign * min(4.0, max(0.5, abs(slope)))
            } else {
                slope = min(4.0, max(-4.0, slope))
                if abs(slope) < 0.5 { slope = slope < 0 ? -2 : 2 }
            }
            let intercepts = pts.map { $0.1 - slope * Double($0.0) }
                .sorted()
            let mid = intercepts[intercepts.count / 2]
            return Int((mid + slope * Double(idx)).rounded())
        }
        if first == nil { first = fit(firstPts) }
        if last == nil { last = fit(lastPts) }
        if first == nil || last == nil {
            // Mirror fallback: opposite directions' anchors
            // (e.g. 乌鲁木齐机场捷运 only one direction
            // published) — same window, estimated.
            var ofs: [Int] = []
            var ols: [Int] = []
            for st in ln.stations {
                for e in data.timetable[st]?[line] ?? []
                where e.dir != dir {
                    if let f = e.first.flatMap(toMin) {
                        ofs.append(svc(f))
                    }
                    if let l = e.last.flatMap(toMin) {
                        ols.append(svc(l))
                    }
                }
            }
            if first == nil { first = ofs.min() }
            if last == nil { last = ols.max() }
        }
        guard var f = first, var l = last else { return nil }
        f = min(720, max(240, f))
        if l < f { l += 1440 }
        l = min(1560, max(f + 60, l))
        return (f, l, true)
    }

    // MARK: Shenyang Line 1 大小交路 (26C35)
    //
    // Since the east extension opened 2025-06-30, Line 1
    // runs 大交路 十三号街—双马 and 小交路 十三号街—东大营街
    // alternating 1:1 (辽宁日报 2025-07-01). The 7 stations
    // east of 东大营街 see only the big routing, so their
    // headway is twice the small-routing range: weekday
    // morning peak 3/6 min, evening peak 4/8 min (official
    // minimums); other periods keep the existing estimated
    // model for the small range and double it east of
    // 东大营街 (labelled 预估 wherever shown — no per-train
    // minutes are invented; first/last stay sy.json's).
    // Data mirror: web/timetable/sy-line1-routing.json.

    /// 2 when only big-routing trains serve the ride
    /// (either endpoint east of 东大营街， or eastbound
    /// departures from 东大营街 itself), 1 inside the
    /// small-routing range, nil when not Shenyang Line 1.
    func syLine1HeadwayFactor(line: String, station: String,
                              dir: String,
                              destination: String? = nil) -> Double? {
        guard data.city == "sy", line == "1",
              let sts = data.lines[line]?.stations,
              let si = sts.firstIndex(of: station),
              let di = sts.firstIndex(of: "东大营街") else { return nil }
        if let destination, let ti = sts.firstIndex(of: destination) {
            return (si > di || ti > di) ? 2 : 1
        }
        if si > di { return 2 }
        if si == di, dir == "双马" { return 2 }
        return 1
    }

    /// Station-detail 交路 annotation for Shenyang Line 1;
    /// nil elsewhere.
    func syLine1RoutingNote(line: String, station: String) -> String? {
        guard data.city == "sy", line == "1",
              let sts = data.lines[line]?.stations,
              let si = sts.firstIndex(of: station),
              let di = sts.firstIndex(of: "东大营街") else { return nil }
        if si > di {
            return li(["交路：本站只有大交路（十三号街—双马），间隔约为小交路范围的2倍（预估）",
                       "交路：本站只有大交路（十三號街—雙馬），間隔約為小交路範圍的2倍（預估）",
                       "Routing: big routing only here (Shisanjie–Shuangma); headway about twice the small-routing section (estimated)"])
        }
        if si == di {
            return li(["交路：本站为小交路终点；东行只有大交路开往双马，西行大小交路1:1交替",
                       "交路：本站為小交路終點；東行只有大交路開往雙馬，西行大小交路1:1交替",
                       "Routing: small-routing terminus; eastbound big routing only to Shuangma, westbound big/small alternate 1:1"])
        }
        return li(["交路：大小交路1:1交替（大 十三号街—双马／小 十三号街—东大营街）；东行去东大营街以东请乘开往双马的列车",
                   "交路：大小交路1:1交替（大 十三號街—雙馬／小 十三號街—東大營街）；東行去東大營街以東請乘開往雙馬的列車",
                   "Routing: big/small alternate 1:1 (big Shisanjie–Shuangma / small Shisanjie–Dongdayingjie); east of Dongdayingjie take a Shuangma train"])
    }

    /// Line-detail 交路 annotation for Shenyang Line 1;
    /// nil elsewhere.
    func syLine1LineNote(line: String) -> String? {
        guard data.city == "sy", line == "1" else { return nil }
        return li(["交路：大交路 十三号街—双马 · 小交路 十三号街—东大营街，1:1交替（2025-06-30起）；东大营街以东7站只有大交路，间隔约为小交路范围2倍（工作日早高峰3/6分、晚高峰4/8分，其余时段预估）",
                   "交路：大交路 十三號街—雙馬 · 小交路 十三號街—東大營街，1:1交替（2025-06-30起）；東大營街以東7站只有大交路，間隔約為小交路範圍2倍（工作日早高峰3/6分、晚高峰4/8分，其餘時段預估）",
                   "Routing: big Shisanjie–Shuangma · small Shisanjie–Dongdayingjie, alternating 1:1 since 2025-06-30; the 7 stations east of Dongdayingjie have big-routing trains only, about twice the headway (weekday peaks 3/6 and 4/8 min, other periods estimated)"])
    }

    /// Headway model (service-minute -> minutes between
    /// trains) for estimated tables / next trains.
    /// `destination` lets route planning price the wait by
    /// the section actually ridden (Shenyang Line 1 rides
    /// crossing 东大营街 wait for a big-routing train).
    func estimatedHeadway(line: String, station: String,
                          dir: String,
                          weekend: Bool,
                          destination: String? = nil) -> (Double) -> Double {
        if data.city == "sh",
           let hw = shHeadwayContext(line: line, station: station,
                                     dir: dir, now: Date(),
                                     weekendOverride: weekend) {
            return hw
        }
        // (peak, off-peak, weekend-day) minutes.
        let base: (Double, Double, Double)
        switch data.city {
        case "hk":
            // MTR Average Train Frequency (public table,
            // ranges midpointed; early/late capped 12).
            let table: [String: (Double, Double, Double)] = [
                "ISL": (2.0, 4.3, 4.1), "TWL": (2.1, 4.3, 3.6),
                "KTL": (2.2, 4.3, 3.9), "TKL": (3.3, 5.3, 4.5),
                "TKLB": (6.7, 11.5, 10.0),
                "SIL": (3.3, 6.3, 5.7), "TCL": (6.5, 8.5, 8.3),
                "DRL": (5, 10, 7.5), "TML": (3.1, 6.5, 6.3),
                "EAL": (4.0, 6.0, 5.9), "EALB": (10, 11, 11),
                "AEL": (10, 10, 10),
            ]
            base = table[line] ?? (3, 6, 6)
        case "mo":
            // MLM published intervals: 氹仔线约 5–10.5 分，
            // 石排灣/橫琴约 6 分.
            base = line == "TPL" ? (6, 8, 7) : (6, 6, 6)
        default:
            if data.city == "bj" {
                // 亦庄T1 图定 15 分 (user口径）; 西郊线
                // ~12; 大兴机场线 ~11; 首都机场线 ~10.
                switch line {
                case "T1": base = (15, 15, 15)
                case "XJ": base = (12, 12, 12)
                case "DAX": base = (11, 11, 11)
                case "AP": base = (10, 10, 10)
                default: base = (5, 7, 6.5)
                }
            } else if data.city == "wx", line == "S1" {
                // Public: weekday peak ~10, off-peak ~15,
                // weekend peak ~12.
                base = (10, 15, 12)
            } else if ["gz", "sz", "cd", "cq", "tj", "wh",
                       "hz", "xa", "nj", "zz", "cs", "su",
                       "qd", "nb", "sy", "dl", "hf", "jn",
                       "km", "nc", "fz", "xm", "nn", "gy",
                       "cc", "wx"].contains(data.city) {
                base = (5, 7, 6.5)
            } else if ["chuzhou", "tz", "wuhu", "sx", "dg",
                       "nt", "lz", "hhht", "ly", "jh",
                       "cz", "wz"].contains(data.city) {
                base = (8, 11, 10)
            } else {
                base = (6, 8.5, 8)
            }
        }
        // B62: fixed-interval Beijing lines keep their
        // published interval all day (T1 图定15±10, 西郊线12,
        // 机场线) — the generic early/late widening made
        // T1/XJ 14 minutes at the ends, contradicting the
        // stated interval.
        let fixedInterval = data.city == "bj"
            && ["T1", "XJ", "DAX", "AP"].contains(line)
        // Shenyang Line 1 大小交路： factor 2 east of
        // 东大营街 (see syLine1HeadwayFactor); weekday
        // peaks use the official minimums 3/6 (morning)
        // and 4/8 (evening) instead of the generic peak.
        let syFactor = syLine1HeadwayFactor(
            line: line, station: station, dir: dir,
            destination: destination)
        return { t in
            // t: service-day minutes (04:00 = 240).
            if fixedInterval { return base.1 }
            if let syFactor {
                if !weekend, t >= 420, t < 570 {
                    return 3 * syFactor
                }
                if !weekend, t >= 1020, t < 1170 {
                    return 4 * syFactor
                }
                if weekend {
                    if t < 480 || t >= 1320 {
                        return min(12, base.2 * 1.6) * syFactor
                    }
                    return base.2 * syFactor
                }
                if t < 420 || t >= 1320 {
                    return min(14, base.1 * 1.5) * syFactor
                }
                return base.1 * syFactor
            }
            if weekend {
                if t < 480 || t >= 1320 {
                    return min(12, base.2 * 1.6)
                }
                return base.2
            }
            if (t >= 420 && t < 570) || (t >= 1020 && t < 1170) {
                return base.0
            }
            if t < 420 || t >= 1320 {
                return min(14, base.1 * 1.5)
            }
            return base.1
        }
    }

    /// Estimated full-day minute grid for one direction.
    func estimatedDayTable(station: String, line: String,
                           dir: String,
                           weekend: Bool) -> FullDayTable? {
        guard dir != station,
              var fl = estimatedFirstLast(station: station,
                                          line: line, dir: dir)
        else { return nil }
        // Macau Fri–Sun/public-holiday last 23:59
        // (published); weekend table uses it.
        if data.city == "mo", weekend {
            fl.last = max(fl.last, 23 * 60 + 59)
        }
        let hw = estimatedHeadway(line: line, station: station,
                                  dir: dir, weekend: weekend)
        var deps: [Int] = []
        var t = Double(fl.first)
        var guardSteps = 0
        while t <= Double(fl.last) && guardSteps < 600 {
            let m = Int(t.rounded())
            if deps.last != m { deps.append(m) }
            t += max(1.0, hw(t))
            guardSteps += 1
        }
        if deps.last != fl.last { deps.append(fl.last) }
        var byHour: [Int: [Int]] = [:]
        for m in deps {
            let clock = ((m % 1440) + 1440) % 1440
            byHour[clock / 60, default: []].append(clock % 60)
        }
        let hours = byHour.keys.sorted {
            ($0 < 4 ? $0 + 24 : $0) < ($1 < 4 ? $1 + 24 : $1)
        }
        var table = FullDayTable(
            byHour: hours.map {
                (hour: $0, minutes: byHour[$0]!.sorted())
            },
            short: [], weekend: weekend)
        table.estimated = true
        return table
    }

    // MARK: Shanghai short-turn directions + headway table

    /// One short-turn direction row for the station page
    /// (sh-headway.json shortDirs): the short terminus, its
    /// first/last at this station, and the fixed 定点班车
    /// departures where published instead.
    struct ShShortDirRow {
        var terminus: String         // raw data key
        var displayTerminus: String  // B of 定点班车（A→B）, else terminus
        var isFixed: Bool            // 定点班车
        var first: String?
        var last: String?
        var lastExt: String?         // Fri/Sat extended-operation last
        var deps: [String] = []
    }

    /// Short-turn direction rows for one station on one line,
    /// earliest time first. Empty for non-Shanghai cities and
    /// stations without short-turn columns.
    func shShortDirRows(line: String, station: String) -> [ShShortDirRow] {
        guard data.city == "sh", let byTerm = data.shShortDirs[line] else { return [] }
        var rows: [ShShortDirRow] = []
        for (term, byStation) in byTerm {
            guard let sd = byStation[station] else { continue }
            var display = term
            var fixed = false
            // 定点班车（A→B）: the direction is B.
            if term.hasPrefix("定点班车（"), let arrow = term.range(of: "→") {
                var b = String(term[arrow.upperBound...])
                if b.hasSuffix("）") { b = String(b.dropLast()) }
                display = b
                fixed = true
            }
            rows.append(ShShortDirRow(terminus: term, displayTerminus: display,
                                      isFixed: fixed, first: sd.first,
                                      last: sd.last, lastExt: sd.lastExt,
                                      deps: sd.deps))
        }
        func svc(_ s: String?) -> Int {
            guard let m = toMin(s) else { return Int.max }
            return m < 240 ? m + 1440 : m
        }
        return rows.sorted {
            min(svc($0.first), svc($0.last), svc($0.lastExt), svc($0.deps.first))
                < min(svc($1.first), svc($1.last), svc($1.lastExt), svc($1.deps.first))
        }
    }

    /// One station's official headway table for display: the
    /// period tables of the station's own segment, by day
    /// set (sh-headway.json lines). Shown verbatim on the
    /// station page, labelled as official headways — never
    /// dressed up as a per-train timetable.
    struct ShHeadwayTable {
        var segmentFrom: String
        var segmentTo: String
        var multiSegment: Bool
        var daysets: [String]   // ordered subset of wd/fri/we/ext present
        var periods: [String: [ShHeadwayPeriod]]

        /// The day set in force for `now`'s service day
        /// (04:00 rule), falling back to the first available.
        func defaultDayset(now: Date) -> String {
            let cal = Calendar.current
            let hour = cal.component(.hour, from: now)
            let svcDate = hour < 4
                ? (cal.date(byAdding: .day, value: -1, to: now) ?? now) : now
            let wd = cal.component(.weekday, from: svcDate)   // 1=Sun ... 7=Sat
            let want: String
            if wd == 1 || wd == 7 { want = "we" }
            else if wd == 6 { want = "fri" }
            else { want = "wd" }
            if daysets.contains(want) { return want }
            if daysets.contains("wd") { return "wd" }
            return daysets.first ?? "wd"
        }
    }

    func shHeadwayTable(line: String, station: String) -> ShHeadwayTable? {
        guard data.city == "sh", let hl = data.shHeadway[line],
              let segIdx = hl.stationSeg[station],
              hl.segments.indices.contains(segIdx) else { return nil }
        let seg = hl.segments[segIdx]
        let order = ["wd", "fri", "we", "ext"]
        let daysets = order.filter { !(seg.periods[$0]?.isEmpty ?? true) }
        guard !daysets.isEmpty else { return nil }
        return ShHeadwayTable(segmentFrom: seg.from, segmentTo: seg.to,
                              multiSegment: hl.segments.count > 1,
                              daysets: daysets, periods: seg.periods)
    }

    /// One direction's full-day table for display: departures
    /// grouped by clock hour (0..23), short-route minutes kept
    /// in `short` (clock minutes, matching `byHour` values).
    struct FullDayTable {
        var byHour: [(hour: Int, minutes: [Int])]
        var short: Set<Int>
        var weekend: Bool
        /// 26D19: this is the statutory-holiday table
        /// (22号线 only).
        var holiday: Bool = false
        /// Short-route terminus by clock minute (hour*60+min).
        var terminus: [Int: String] = [:]
        /// Colour legend (hex, terminus) for display.
        var legend: [(color: String, terminus: String)] = []
        /// Express pattern text by clock minute （快车）.
        var express: [Int: String] = [:]
        /// Express colour legend (hex, pattern text).
        var expressLegend: [(color: String, terminus: String)] = []
        /// Origin mark text by clock minute (official wording).
        var origin: [Int: String] = [:]
        var originLegend: [(color: String, terminus: String)] = []
        /// Temporary-dwell mark text by clock minute.
        var dwell: [Int: String] = [:]
        var dwellLegend: [(color: String, terminus: String)] = []
        /// B34: derived table (first/last + headway
        ///推算）, never presented as official — the page
        /// labels it 预估/估算.
        var estimated: Bool = false
    }

    func fullDayTable(station: String, line: String, dir: String,
                      weekend: Bool,
                      holiday: Bool = false) -> FullDayTable? {
        // Closed / deferred: no minute grid (poster data
        // stays in bj-full.json, display hides it); the
        // timetable page shows the prompt instead. This
        // also closes route-detail 其他班次 picking at
        // such a boarding station.
        if timetableHiddenReason(station: station,
                                 lineKey: line) != nil {
            return nil
        }
        guard let ft = fullTimes(station: station, line: line, dir: dir) else {
            return estimatedDayTable(station: station, line: line,
                                     dir: dir, weekend: weekend)
        }
        // Derived grid (22号线推算版): same grid display,
        // labelled 预估 like the B34 derived tables.
        let gridEstimated = ft.estimated
        // 26D19: holiday table (22号线) when requested and
        // published; express/origin/dwell marks do not
        // exist on the holiday poster.
        let useHoliday = holiday && !ft.holiday.isEmpty
        var raw = useHoliday ? ft.holiday
            : (weekend ? ft.weekend : ft.weekday)
        var short = useHoliday ? ft.shortHoliday
            : (weekend ? ft.shortWeekend : ft.shortWeekday)
        var term = useHoliday ? ft.terminusHoliday
            : (weekend ? ft.terminusWeekend : ft.terminusWeekday)
        var express = useHoliday ? [:]
            : (weekend ? ft.expressWeekend : ft.expressWeekday)
        var origin = useHoliday ? [:]
            : (weekend ? ft.originWeekend : ft.originWeekday)
        var dwell = useHoliday ? [:]
            : (weekend ? ft.dwellWeekend : ft.dwellWeekday)
        var effectiveWeekend = weekend
        if raw.isEmpty {
            effectiveWeekend = !weekend
            raw = weekend ? ft.weekday : ft.weekend
            short = weekend ? ft.shortWeekday : ft.shortWeekend
            term = weekend ? ft.terminusWeekday : ft.terminusWeekend
            express = weekend ? ft.expressWeekday : ft.expressWeekend
            origin = weekend ? ft.originWeekday : ft.originWeekend
            dwell = weekend ? ft.dwellWeekday : ft.dwellWeekend
        }
        guard !raw.isEmpty else { return nil }
        // Legend must cover every terminus actually used in
        // this day type's table, or those circles fall back
        // to grey (4号线 新宫/黄村西大街 were missing from
        // most stations' lg, 1526 grey circles, 2026-12-17).
        // Synthesise any missing entry; the display palette
        // recolours by terminus name, so the placeholder
        // colour here is never what the user sees.
        // B62: per-day legend when present (Line 7 colours
        // swap between weekday/weekend posters); filter to
        // termini actually used that day so a day with no
        // short workings shows no orphan legend entries.
        var legend = ((useHoliday ? ft.legendHoliday
            : (effectiveWeekend
               ? ft.legendWeekend : ft.legendWeekday)) ?? ft.legend)
            .filter { Set(term.values).contains($0.terminus) }
        let legendTermini = Set(legend.map(\.terminus))
        for t in Set(term.values).subtracting(legendTermini).sorted() {
            legend.append((color: "#888888", terminus: t))
        }
        var byHour: [Int: [Int]] = [:]
        for m in raw { byHour[m / 60, default: []].append(m % 60) }
        // Service-day order: 04:00 first, after-midnight last.
        let hours = byHour.keys.sorted { ($0 < 4 ? $0 + 24 : $0) < ($1 < 4 ? $1 + 24 : $1) }
        return FullDayTable(
            byHour: hours.map { (hour: $0, minutes: byHour[$0]!.sorted()) },
            short: short,
            weekend: weekend,
            holiday: useHoliday,
            terminus: term,
            legend: legend,
            express: express,
            expressLegend: ft.expressLegend.filter {
                Set(express.values).contains($0.terminus)
            },
            origin: origin,
            originLegend: (useHoliday ? []
                : ((effectiveWeekend
                    ? ft.originLegendWeekend : ft.originLegendWeekday)
                   ?? ft.originLegend)).filter {
                Set(origin.values).contains($0.terminus)
            },
            dwell: dwell,
            dwellLegend: ft.dwellLegend.filter {
                Set(dwell.values).contains($0.terminus)
            },
            estimated: gridEstimated)
    }

    /// Whether "today" (service-day) uses the weekend table.
    func fullIsWeekend(now: Date = Date(), line: String? = nil) -> Bool {
        fullServiceContext(now: now, line: line).weekend
    }

    /// 26D19: whether "today" (service-day) is a statutory
    /// holiday for this line's holiday table (22号线 only;
    /// 调休 makeup workdays answer false).
    func fullIsHoliday(now: Date = Date(), line: String? = nil) -> Bool {
        fullServiceContext(now: now, line: line).holiday
    }

    /// 26D19: whether this station/line/direction has a
    /// published holiday table (drives the 节日 button —
    /// 22号线 only, other lines never show it).
    func fullHasHolidayTable(station: String, line: String,
                             dir: String) -> Bool {
        !(fullTimes(station: station, line: line, dir: dir)?
            .holiday.isEmpty ?? true)
    }

    // MARK: Last-train countdown (web ttNextLast)

    struct NextLastInfo {
        var dir: String
        var lineKey: String = ""
        var text: String   // "H:MM:SS" or "MM:SS"
        var seconds: Int   // seconds until that last train
    }

    /// The soonest upcoming last train across the station's lines
    /// (times before 04:00 belong to tomorrow, web rule).
    func nextLast(station: String, now: Date = Date()) -> NextLastInfo? {
        let cal = Calendar.current
        var best: (dir: String, lineKey: String, diff: Int)?
        for ln in stationLines(station)
        where timetableHiddenReason(station: station,
                                    lineKey: ln.key) == nil {
            for d0 in data.timetable[station]?[ln.key] ?? [] {
                // Fri/Sat extended last where one applies
                // (Shanghai lastExt).
                let d = effectiveDir(d0, line: ln.key, station: station, now: now)
                guard let last = d.last, let mins = toMin(last) else { continue }
                var comps = cal.dateComponents([.year, .month, .day], from: now)
                comps.hour = mins / 60
                comps.minute = mins % 60
                comps.second = 0
                guard var date = cal.date(from: comps) else { continue }
                // After-midnight last (<04:00): still ahead
                // today it belongs to the service day that
                // started yesterday; once past, it is tonight's
                // (tomorrow's date). The old rule always added
                // a day, so the countdown never fired in the
                // 00:00–04:00 window.
                if mins / 60 < 4, date <= now {
                    date = cal.date(byAdding: .day, value: 1, to: date) ?? date
                }
                let diff = Int(date.timeIntervalSince(now))
                if diff <= 0 { continue }
                if best == nil || diff < best!.diff { best = (d.dir, ln.key, diff) }
            }
        }
        guard let b = best else { return nil }
        let hh = b.diff / 3600, mm = (b.diff % 3600) / 60, ss = b.diff % 60
        func pad(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
        let text = (hh > 0 ? "\(hh):\(pad(mm))" : "\(mm)") + ":" + pad(ss)
        return NextLastInfo(dir: b.dir, lineKey: b.lineKey, text: text, seconds: b.diff)
    }

    // MARK: Reserved-structure chips (web reservedOpenedChips)

    /// Opened-line chips for a reserved entry, colours from the
    /// routes table (web flowLineChip); unknown lines fall back to
    /// the web's grey chip. 八通线 borrows Line 1's chip.
    func reservedChips(for entry: ReservedEntry) -> [LineBadgeInfo] {
        if entry.lines == "规划层面的预留废弃" || entry.lines == "规划层面已取消的预留/设站" { return [] }
        let parts = (entry.lines ?? "")
            .split(whereSeparator: { $0 == "/" || $0 == "-" })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return parts.map { raw in
            var nm = raw
            if !nm.isEmpty, nm.allSatisfy({ $0.isNumber }) { nm += "号线" }
            if nm == "八通线" {
                var c = flowLineChip("1号线")
                c.name = "八通线"
                return c
            }
            if nm == "磁浮线" {
                return LineBadgeInfo(key: "maglev", name: "磁浮线", color: "009944", text: "#ffffff")
            }
            return flowLineChip(nm)
        }
    }

    func flowLineChip(_ name: String) -> LineBadgeInfo {
        var hit: TransferLine?
        var hitKey = ""
        for k in data.lineOrder {
            if let l = data.lines[k], l.name == name { hit = l; hitKey = k; break }
        }
        if hit == nil, name.contains("-") {
            let parts = name.split(separator: "-").map(String.init)
            if parts.count >= 2 {
                let cand = [parts[0] + "号线", parts[1]]
                outer: for c in cand {
                    for k in data.lineOrder {
                        if let l = data.lines[k], l.name == c { hit = l; hitKey = k; break outer }
                    }
                }
            }
        }
        guard let l = hit else {
            return LineBadgeInfo(key: "", name: name, color: "8e8e93", text: "#ffffff")
        }
        return LineBadgeInfo(key: hitKey, name: name, color: l.color,
                             text: lineTextColor(l.color, hitKey))
    }
}
