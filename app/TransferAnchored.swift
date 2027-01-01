import Foundation

// MARK: - Anchored legs (2026-12-06 「确定的班次」 batch)
//
// Per-train anchoring layer on top of the time-independent
// Dijkstra engine. Given a routed RouteOption and an anchor
// (depart-at / arrive-by), every ride segment is bound to a
// concrete scheduled train:
//
//   - Beijing (timetable/bj-full.json): real departures plus
//     the per-train terminus (tw/te colour-legend map). A
//     train whose terminus falls short of the alighting
//     station is unrideable for that segment. Arrival at the
//     alighting station is modelled as departure + stops*2
//     (the harvest carries no train IDs; sequence pairing is
//     deferred — the same 2-min/stop model the rest of the
//     app uses).
//   - Other cities: first/last + headway grid (Shanghai's
//     official period headways where published; Line 16's
//     official express departures merged as real). Every
//     grid train is flagged `estimated` — never presented as
//     a real scheduled train.
//
// Cross-line through running （跨线免换乘）:
//   - All-day pairs (table below, from the 2026-12-06 survey):
//     the boundary at the shared station is not a transfer —
//     walk 0, the next leg departs when the train arrives.
//     济南 4/8 only 06:00–20:00.
//   - 北京 房山线↔9号线 (timetable/bj-through-fs9.json,
//     weekday peaks only): a segment is through only when
//     the anchored train is one of the 9+9 published through
//     departures; the paired 郭公庄 minute comes from the
//     same index-aligned table.
//   - Sparse fixed-time through services （南京三线贯通 2列/日、
//     成都双机场 6对/日、金华贯通快车、重庆直快） are NOT wired
//     yet — their per-station minutes are not in app data and
//     must not be fabricated. Deferred (see batch report).

struct AnchoredTrain: Equatable {
    var departMin: Int        // service-day minute at the boarding station
    var arriveMin: Int        // service-day minute at the alighting station (model)
    var direction: String     // timetable direction （开往X / 内环 / 外环）
    var terminus: String?     // this train's actual terminus; nil = direction terminus
    var isShort: Bool = false
    var isFirst: Bool = false
    var isLast: Bool = false
    var estimated: Bool = false
    var reachable: Bool = true  // terminus covers the alighting station
    var through: Bool = false   // cross-line through train
}

struct AnchoredLeg: Equatable {
    var segIndex: Int
    var train: AnchoredTrain?       // chosen train; nil = none usable
    var walkMin: Int = 0            // transfer walk before this leg (0 = first / through)
    var missed: Bool = false        // ready time past the last usable train
    var beforeFirst: Bool = false   // ready time precedes the first train
    var hasData: Bool = true        // timetable data exists for this leg
    var through: Bool = false       // boarded without a transfer (through running)
    var lastTrainMin: Int?          // last usable departure (for warnings)
    var alternatives: [AnchoredTrain] = []  // window around the chosen train
    /// B03/B05 service state at the ready moment, with the
    /// next departure when known. Unknown legs carry no
    /// train and must not promise an arrival or a reminder.
    var state: TransferEngine.SegServiceState = .unknown
    var nextTrainMin: Int? = nil
}

enum AnchorMode {
    case depart(Date)
    case arrive(Date)
}

/// Memo for anchoredLegs — card rendering asks for the same
/// route+anchor repeatedly; the function is pure in (city,
/// segments, anchor minute, picks), so a small process-wide
/// cache is safe. Cleared wholesale past 96 entries.
private var anchoredLegsMemo: [String: [AnchoredLeg]] = [:]

/// All-day cross-line through-running pair (survey 2026-12-06).
/// `window` = service-day minutes during which through running
/// applies (济南 4/8: 06:00–20:00); nil = all day.
struct ThroughPair {
    var a: String
    var b: String
    var station: String
    var window: (Int, Int)?
}

extension TransferEngine {

    static let throughPairs: [String: [ThroughPair]] = [
        // 大兴机场线-京雄快线 is one merged line in
        // construction mode (user 2026-12-12), so no through
        // pair at 大兴机场. 昝岗支线 joins at 雄安站 and is
        // managed as part of the main line （纳入正线管理）:
        // through, no transfer counted at the junction. JXB
        // only exists in construction-augmented data, so
        // normal mode never sees this pair.
        "bj": [ThroughPair(a: "DAX", b: "JXB", station: "雄安", window: nil)],
        "sz": [ThroughPair(a: "2", b: "8", station: "莲塘", window: nil)],
        "su": [ThroughPair(a: "3", b: "11", station: "唯亭", window: nil)],
        "wx": [ThroughPair(a: "1", b: "S1", station: "堰桥", window: nil)],
        "zz": [ThroughPair(a: "2", b: "CJ", station: "南四环", window: nil)],
        "km": [ThroughPair(a: "1", b: "2", station: "环城南路", window: nil)],
        "tj": [ThroughPair(a: "JJ", b: "5", station: "京华东道", window: nil)],
        "cd": [ThroughPair(a: "19", b: "18", station: "天府站", window: nil)],
        "nj": [ThroughPair(a: "6", b: "S1", station: "南京南站", window: nil)],
        "cq": [ThroughPair(a: "JT", b: "5", station: "跳磴", window: nil)],
        "jn": [ThroughPair(a: "4", b: "8", station: "邢村立交桥东", window: (360, 1200))],
    ]

    /// The all-day through pair for a line switch at `station`,
    /// when the switch is exactly that pair (either direction).
    func throughPairAt(lineA: String, lineB: String, station: String) -> ThroughPair? {
        guard let pairs = Self.throughPairs[city] else { return nil }
        return pairs.first {
            $0.station == station &&
            (($0.a == lineA && $0.b == lineB) || ($0.a == lineB && $0.b == lineA))
        }
    }

    /// Service-day context for an arbitrary moment (04:00 rule,
    /// same as fullServiceContext in NativeTabData — replicated
    /// here because that one is file-private).
    /// `weekend` is the table-bucket selector (true = `e`
    /// table). Beijing 首都机场线 publishes 周五 (`w`) vs
    /// 周一至周四+双休日 (`e`), so for AP it is "not
    /// Friday" (B62, mirrors NativeTabData).
    func svcContext(for date: Date, line: String? = nil)
        -> (weekend: Bool, holiday: Bool, svcMin: Double) {
        let cal = Calendar.current
        let hour = cal.component(.hour, from: date)
        let nowM = Double(hour * 60 + cal.component(.minute, from: date))
            + Double(cal.component(.second, from: date)) / 60
        let svcDate = hour < 4
            ? (cal.date(byAdding: .day, value: -1, to: date) ?? date) : date
        // 26D19: statutory holiday / 调休 makeup judgement
        // (22号线 holiday table); other lines keep the
        // exact pre-D19 bucket (see bjDayBucket).
        let bucket = TransferEngine.bjDayBucket(
            city: city, line: line, serviceDate: svcDate,
            calendar: cal)
        return (bucket.weekend, bucket.holiday,
                hour < 4 ? nowM + 1440 : nowM)
    }

    func fmtSvcMin(_ m: Int) -> String {
        let v = ((m % 1440) + 1440) % 1440
        return String(format: "%02d:%02d", v / 60, v % 60)
    }

    /// Calendar date for a service-day minute on the service
    /// day containing `date` (04:00 rule: minutes ≥1440 roll
    /// into the next calendar day).
    func dateFromSvcMin(_ m: Int, serviceDayOf date: Date) -> Date {
        let cal = Calendar.current
        let hour = cal.component(.hour, from: date)
        let svcDate = hour < 4
            ? (cal.date(byAdding: .day, value: -1, to: date) ?? date) : date
        let start = cal.startOfDay(for: svcDate)
        return start.addingTimeInterval(Double(m) * 60)
    }

    // segDirEntry lives in TransferLabels.swift with the
    // shared loop/branch/travel-side resolver (B01/B02).

    /// Whether a train terminating at `terminus` reaches
    /// `seg.to`. Unknown terminus (nil) counts as reaching —
    /// the app never guesses a short turn it has no data for.
    func trainCovers(_ seg: RouteSegment, terminus: String?) -> Bool {
        guard let term = terminus, !term.isEmpty, term != "始发空车" else { return true }
        guard let line = data.lines[seg.line] else { return true }
        let sts = line.stations
        guard let fi = sts.firstIndex(of: seg.from),
              let ti = sts.firstIndex(of: seg.to),
              let xi = sts.firstIndex(of: term) else { return true }
        if isLoopLineKey(seg.line) {
            guard let ring = segRingDirection(seg, line),
                  let forwardInner = Self.ringForwardIsInner[city]?[seg.line]
            else { return true }
            let forward = (ring == "内环") == forwardInner
            let n = sts.count
            let distTo = forward ? (ti - fi + n) % n : (fi - ti + n) % n
            let distTerm = forward ? (xi - fi + n) % n : (fi - xi + n) % n
            return distTerm >= distTo
        }
        return ti > fi ? xi >= ti : xi <= ti
    }

    struct DepCandidate {
        var min: Int
        var terminus: String?
        var isShort: Bool = false
        var estimated: Bool = false
        var through: Bool = false
    }

    /// Candidate departures for one ride segment in service-day
    /// minutes, sorted. Beijing full-table directions answer
    /// with real departures (+ the FS-9 through minutes merged
    /// in — several of those trains were dropped from bj-full
    /// by the purple-disc parse loss, so the official through
    /// table is the only source for them). Everything else
    /// walks the first/last headway grid, flagged estimated;
    /// Shanghai Line 16's official express departures merge as
    /// real. Returns nil when the segment has no timetable
    /// data at all.
    func anchoredDeps(_ seg: RouteSegment, nextStation: String?, now: Date)
        -> (deps: [DepCandidate], direction: String)? {
        guard let entry0 = segDirEntry(seg, nextStation: nextStation) else { return nil }
        let ttKey = timetableLineKey(seg.line)
        let d = effectiveDir(entry0, line: ttKey, station: seg.from, now: now)
        let (weekend, holiday, _) = svcContext(for: now, line: ttKey)
        func svc(_ m: Int) -> Int { m < 240 ? m + 1440 : m }

        if let ft = fullTimes(station: seg.from, line: ttKey, dir: d.dir) {
            // 26D19: holiday table (22号线) on statutory
            // holidays; empty holiday data falls through.
            let useHoliday = holiday && !ft.holiday.isEmpty
            var raw = useHoliday ? ft.holiday
                : (weekend ? ft.weekend : ft.weekday)
            var short = useHoliday ? ft.shortHoliday
                : (weekend ? ft.shortWeekend : ft.shortWeekday)
            var term = useHoliday ? ft.terminusHoliday
                : (weekend ? ft.terminusWeekend : ft.terminusWeekday)
            if raw.isEmpty {
                raw = weekend ? ft.weekday : ft.weekend
                short = weekend ? ft.shortWeekday : ft.shortWeekend
                term = weekend ? ft.terminusWeekday : ft.terminusWeekend
            }
            // Harvest sanity check: some bj-full lists are
            // truncated/shifted (e.g. 北太平庄 12号线 weekday
            // runs 03:11–18:02 against an official
            // 05:29–23:02). The 03:11 entry then rolled to
            // next-day 03:11 and produced a 319-minute route.
            // A usable full list must cover the official
            // first/last window (short workings may sit a
            // little outside it); otherwise fall through to
            // the estimated headway grid instead of anchoring
            // to corrupt minutes.
            var usableRaw = raw
            if let f0 = toMin(d.first), let l0 = toMin(d.last) {
                let f = svc(f0)
                var l = svc(l0)
                if l < f { l += 1440 }
                usableRaw = raw.filter {
                    let s = svc($0)
                    return s >= f - 90 && s <= l + 90
                }
                let svcMins = usableRaw.map(svc)
                if svcMins.isEmpty
                    || (svcMins.min() ?? Int.max) > f + 60
                    || (svcMins.max() ?? Int.min) < l - 60 {
                    usableRaw = []
                }
            }
            if !usableRaw.isEmpty {
                var byMin: [Int: DepCandidate] = [:]
                for m in usableRaw {
                    let s = svc(m)
                    byMin[s] = DepCandidate(min: s, terminus: term[m],
                                            isShort: short.contains(m),
                                            estimated: ft.estimated)
                }
                // FS-9 through minutes (weekday only) merge in:
                // official departures, flagged through.
                if city == "bj", !weekend, let thru = fs9Deps(seg: seg, dir: d.dir) {
                    for m in thru where m > 0 {
                        let s = svc(m)
                        var c = byMin[s] ?? DepCandidate(min: s)
                        c.through = true
                        byMin[s] = c
                    }
                }
                return (byMin.keys.sorted().map { byMin[$0]! }, d.dir)
            }
        }

        guard let f0 = toMin(d.first), let l0 = toMin(d.last) else { return nil }
        let f = svc(f0), l = svc(l0)
        var last = l < f ? l + 1440 : l
        // Short-turn last （区间车） extends the estimated grid
        // when it reaches the alighting station （红庙→燕郊
        // 23:00; 18号线 →霍营东）.
        if let sd = d.shortDir, let sl0 = toMin(d.shortLast),
           let line = data.lines[seg.line],
           let fi = line.stations.firstIndex(of: seg.from),
           let ti = line.stations.firstIndex(of: seg.to),
           let si = line.stations.firstIndex(of: sd),
           ti > fi ? si >= ti : si <= ti {
            var sl = svc(sl0)
            if sl < f { sl += 1440 }
            last = max(last, sl)
        }
        // B62: no-slot directions use the same estimated
        // headway model as the estimated day table (西郊线
        // 12, 亦庄T1 15, …) instead of a flat 6-minute grid
        // that made transfers look twice as frequent.
        // 26C35: destination is passed so a Shenyang Line 1
        // ride crossing 东大营街 only anchors to big-routing
        // trains (doubled headway), not every small train.
        let hwAt = shHeadwayContext(line: ttKey, station: seg.from,
                                    dir: d.dir, now: now)
            ?? estimatedHeadway(line: ttKey, station: seg.from,
                                dir: d.dir,
                                weekend: svcContext(for: now).weekend,
                                destination: seg.to)
        var byMin: [Int: DepCandidate] = [:]
        var t = Double(f)
        var steps = 0
        while t <= Double(last) && steps < 4000 {
            let m = Int(t.rounded())
            byMin[m] = DepCandidate(min: m, estimated: true)
            t += max(0.5, hwAt(t))
            steps += 1
        }
        byMin[last] = DepCandidate(min: last, estimated: true)
        // Shanghai Line 16 express: official per-train times.
        if seg.line == "16",
           let times = data.shExpress16[weekend ? "g2" : "g1"]?[d.dir]?[seg.from] {
            for ts in times {
                if let m0 = toMin(ts) { byMin[svc(m0)] = DepCandidate(min: svc(m0)) }
            }
        }
        return (byMin.keys.sorted().map { byMin[$0]! }, d.dir)
    }

    /// FS-9 through departure minutes at the segment's boarding
    /// station for the ridden direction, when the segment is
    /// one side of the 房山线↔9号线 through service. The
    /// direction key in bj-through-fs9.json is the FIRST line
    /// ridden ("FS>9" boards FS toward 东管头南； "9>FS" boards
    /// 9号线 toward 郭公庄）; the continuation leg at 郭公庄
    /// reads the same table's 郭公庄 row.
    func fs9Deps(seg: RouteSegment, dir: String) -> [Int]? {
        guard city == "bj", let table = data.bjThroughFS9 else { return nil }
        if seg.line == "FS", dir == "东管头南" {
            return table["FS>9"]?[seg.from]
        }
        if seg.line == "9", dir == "郭公庄" {
            return table["9>FS"]?[seg.from]
        }
        if seg.from == "郭公庄", seg.line == "9", dir == "国家图书馆" {
            return table["FS>9"]?["郭公庄"]
        }
        if seg.from == "郭公庄", seg.line == "FS", dir == "燕山" {
            return table["9>FS"]?["郭公庄"]
        }
        return nil
    }

    /// Index-aligned FS-9 pairing: the ordinal of `departMin`
    /// in the through list at `station` under `dirKey`, and the
    /// paired minute at 郭公庄 for the same ordinal.
    func fs9Ordinal(dirKey: String, station: String, departMin: Int) -> Int? {
        guard let list = data.bjThroughFS9?[dirKey]?[station] else { return nil }
        func svc(_ m: Int) -> Int { m < 240 ? m + 1440 : m }
        return list.firstIndex(where: { $0 > 0 && svc($0) == departMin })
    }

    func fs9PairedMinute(dirKey: String, ordinal: Int) -> Int? {
        guard let list = data.bjThroughFS9?[dirKey]?["郭公庄"],
              list.indices.contains(ordinal), list[ordinal] > 0 else { return nil }
        let m = list[ordinal]
        return m < 240 ? m + 1440 : m
    }

    /// Transfer walk (minutes) before boarding segment `i` of
    /// route `r` at service minute `atSvc`. In-station pairs
    /// use the harvested per-pair minutes (transfer-times),
    /// same-name out-of-gate pairs their real out.min, virtual
    /// segments their walkMin; the flat 5 stays only as the
    /// no-data fallback. 复兴门 1→2 follows the user's tidal
    /// table (see tidalWalkOverride in TransferLabels).
    func transferWalkMinutes(_ r: RouteOption, _ i: Int, atSvc: Double,
                             weekend: Bool) -> Int {
        if i <= 0 || i >= r.segments.count { return 0 }
        let seg = r.segments[i]
        if seg.virtual { return 0 }   // walk counted on the virtual segment itself
        if r.segments[i - 1].virtual {
            return walkMinutesAt(r, i - 1)
        }
        if let tw = tidalWalkOverride(r, i, atSvc: atSvc, weekend: weekend) {
            return tw
        }
        if let est = transferEstFor(r, i), let m = est.min { return m }
        return 5
    }

    /// Bind every ride segment of `route` to a concrete train.
    /// `picks` (segIndex -> chosen departure minute) overrides
    /// the automatic choice per segment （灵活班次）; later
    /// segments re-anchor from the picked train's arrival.
    /// In arrive mode the walk runs backwards from the target
    /// and picks are ignored (the latest usable train wins).
    func anchoredLegs(route r: RouteOption, anchor: AnchorMode,
                      picks: [Int: Int] = [:]) -> [AnchoredLeg] {
        // Memo key: city + segment chain + anchor service
        // minute + picks. Departure/arrival anchors are
        // distinguished; the anchor's own day type is inside
        // the service minute via the 04:00 rule only when the
        // caller passes the real date — the weekend flag is
        // part of the key to be exact.
        let anchorDate0: Date
        let forward0: Bool
        switch anchor {
        case .depart(let d): anchorDate0 = d; forward0 = true
        case .arrive(let d): anchorDate0 = d; forward0 = false
        }
        let ctx0 = svcContext(for: anchorDate0)
        // B63 AP-2: the generic weekend flag alone collides
        // Thu vs Fri for AP (both "w" generically, different
        // buckets), so the service-day weekday (04:00 rule,
        // 1=Sun … 7=Sat, same as svcContext) is in the key.
        let cal0 = Calendar.current
        let svcDate0 = cal0.component(.hour, from: anchorDate0) < 4
            ? (cal0.date(byAdding: .day, value: -1, to: anchorDate0)
               ?? anchorDate0)
            : anchorDate0
        let svcWeekday = cal0.component(.weekday, from: svcDate0)
        let segKey = r.segments.map { $0.line + ":" + $0.from + "-" + $0.to }.joined(separator: "|")
        let pickKey = picks.keys.sorted().map { "\($0)=\(picks[$0]!)" }.joined(separator: ",")
        // 26D19: service date in the key — a holiday Monday
        // (22号线 holiday table) must not reuse an ordinary
        // Monday's anchored legs from a long-lived engine.
        let svcDayKey = String(format: "%04d-%02d-%02d",
            cal0.component(.year, from: svcDate0),
            cal0.component(.month, from: svcDate0),
            cal0.component(.day, from: svcDate0))
        let memoKey = city + "#" + segKey + "#" + (forward0 ? "D" : "A")
            + String(Int(ctx0.svcMin)) + (ctx0.weekend ? "e" : "w")
            + "wd\(svcWeekday)" + svcDayKey + "#" + pickKey
        if let hit = anchoredLegsMemo[memoKey] { return hit }
        let result = anchoredLegsUncached(route: r, anchor: anchor, picks: picks)
        if anchoredLegsMemo.count > 96 { anchoredLegsMemo.removeAll() }
        anchoredLegsMemo[memoKey] = result
        return result
    }

    private func anchoredLegsUncached(route r: RouteOption, anchor: AnchorMode,
                                      picks: [Int: Int] = [:]) -> [AnchoredLeg] {
        // Ride segments in order, with station offsets (for the
        // adjacent-station ring resolution), mirroring
        // routeFirstLastFlags.
        var rideIdx: [Int] = []
        var stIdxOf: [Int: Int] = [:]
        var stIdx = 0
        for (k, seg) in r.segments.enumerated() {
            if seg.virtual { stIdx += 1; continue }
            rideIdx.append(k)
            stIdxOf[k] = stIdx
            stIdx += seg.stops
        }
        guard !rideIdx.isEmpty else { return [] }

        let anchorDate: Date
        let forward: Bool
        switch anchor {
        case .depart(let d): anchorDate = d; forward = true
        case .arrive(let d): anchorDate = d; forward = false
        }
        let (weekend, _, anchorSvc) = svcContext(for: anchorDate)

        func nextStation(_ k: Int) -> String? {
            guard let si = stIdxOf[k], si + 1 < r.stations.count else { return nil }
            return r.stations[si + 1]
        }
        func makeTrain(_ seg: RouteSegment, _ c: DepCandidate,
                       direction: String, first: Int?, last: Int?) -> AnchoredTrain {
            AnchoredTrain(departMin: c.min,
                          arriveMin: c.min + segRideMinutes(seg),
                          direction: direction,
                          terminus: c.terminus,
                          isShort: c.isShort,
                          isFirst: first.map { c.min == $0 } ?? false,
                          isLast: last.map { c.min == $0 } ?? false,
                          estimated: c.estimated,
                          reachable: trainCovers(seg, terminus: c.terminus),
                          through: c.through)
        }
        func alternatives(_ seg: RouteSegment,
                          _ got: (deps: [DepCandidate], direction: String),
                          around chosenMin: Int) -> [AnchoredTrain] {
            let deps = got.deps
            guard !deps.isEmpty else { return [] }
            let ci = deps.firstIndex(where: { $0.min == chosenMin })
                ?? deps.firstIndex(where: { $0.min > chosenMin })
                ?? deps.count - 1
            let lo = max(0, ci - 2), hi = min(deps.count - 1, ci + 2)
            return (lo...hi).map {
                makeTrain(seg, deps[$0], direction: got.direction,
                          first: deps.first?.min, last: deps.last?.min)
            }
        }
        // Through-running classification for the boundary
        // before ride segment `k` (previous ride segment `pk`).
        // Returns (isThrough, fs9DirKey) — fs9 needs the chosen
        // train checked against the through table.
        func boundaryThrough(_ pk: Int, _ k: Int, atSvc: Double) -> (Bool, String?) {
            let a = r.segments[pk], b = r.segments[k]
            guard a.to == b.from else { return (false, nil) }
            if city == "bj", b.from == "郭公庄" {
                if a.line == "FS", b.line == "9" { return (true, "FS>9") }
                if a.line == "9", b.line == "FS" { return (true, "9>FS") }
            }
            if let pair = throughPairAt(lineA: a.line, lineB: b.line, station: b.from) {
                if let w = pair.window {
                    let m = Int(atSvc) % 1440
                    if m < w.0 || m > w.1 { return (false, nil) }
                }
                return (true, nil)
            }
            return (false, nil)
        }

        var legs: [Int: AnchoredLeg] = [:]

        if forward {
            var ready = anchorSvc
            var prevRide: Int? = nil
            var pendingThroughDep: Int? = nil   // FS-9 paired 郭公庄 minute
            for k in rideIdx {
                let seg = r.segments[k]
                var leg = AnchoredLeg(segIndex: k)
                var walk = 0
                var thru = false
                var fs9Key: String? = nil
                if let pk = prevRide {
                    let bt = boundaryThrough(pk, k, atSvc: ready)
                    thru = bt.0
                    fs9Key = bt.1
                    // FS-9 only counts when the previous leg's
                    // chosen train really is a through train
                    // (pendingThroughDep set below); an all-day
                    // pair always counts.
                    if fs9Key != nil && pendingThroughDep == nil { thru = false }
                    walk = thru ? 0 : transferWalkMinutes(r, k, atSvc: ready, weekend: weekend)
                }
                leg.walkMin = walk
                leg.through = thru
                ready += Double(walk)
                guard let got = anchoredDeps(seg, nextStation: nextStation(k), now: anchorDate),
                      !got.deps.isEmpty else {
                    leg.hasData = false
                    leg.state = .unknown
                    legs[k] = leg
                    prevRide = k
                    pendingThroughDep = nil
                    ready += Double(segRideMinutes(seg))
                    continue
                }
                let deps = got.deps
                leg.lastTrainMin = deps.last(where: { trainCovers(seg, terminus: $0.terminus) })?.min
                var chosen: DepCandidate? = nil
                if thru, let pd = pendingThroughDep {
                    chosen = deps.first(where: { $0.min == pd })
                        ?? DepCandidate(min: pd, through: true)
                } else if thru {
                    // All-day pair: the same train continues —
                    // depart when it arrives (grid cities have
                    // no train identity to look up).
                    chosen = DepCandidate(min: Int(ready.rounded()), estimated: true, through: true)
                } else if let pick = picks[k], Double(pick) >= ready {
                    // A picked train （灵活班次） only stands
                    // while it is still catchable; an earlier
                    // leg's change can invalidate it, in which
                    // case the first reachable train takes over.
                    // A minute picked in the 其他班次 timetable
                    // may not sit on this leg's candidate grid
                    // (estimated full-day tables are derived
                    // separately from the headway grid) — the
                    // timetable UI already greyed trains that
                    // do not reach the alighting station, so
                    // honour the picked minute as-is, flagged
                    // estimated when the grid is.
                    chosen = deps.first(where: { $0.min == pick })
                        ?? DepCandidate(
                            min: pick,
                            estimated: deps.first?.estimated ?? true)
                } else {
                    chosen = deps.first(where: { Double($0.min) >= ready && trainCovers(seg, terminus: $0.terminus) })
                }
                if let c = chosen {
                    var train = makeTrain(seg, c, direction: got.direction,
                                          first: deps.first?.min, last: deps.last?.min)
                    if thru { train.through = true }
                    leg.train = train
                    let firstUsable = deps.first(where: {
                        trainCovers(seg, terminus: $0.terminus)
                    })?.min ?? deps.first?.min ?? c.min
                    leg.beforeFirst = ready < Double(firstUsable)
                    leg.state = leg.beforeFirst ? .beforeFirst : .rideable
                    leg.nextTrainMin = leg.beforeFirst ? c.min : nil
                    leg.alternatives = alternatives(seg, got, around: c.min)
                    ready = Double(train.arriveMin)
                    // Arm the FS-9 pairing for the next leg —
                    // only when the next ride segment really is
                    // the cross-line continuation.
                    pendingThroughDep = nil
                    if let key = fs9DirKeyFor(seg: seg, dir: got.direction),
                       let nk = rideIdx.first(where: { $0 > k }),
                       boundaryThrough(k, nk, atSvc: ready).1 == key,
                       let ord = fs9Ordinal(dirKey: key, station: seg.from, departMin: c.min) {
                        pendingThroughDep = fs9PairedMinute(dirKey: key, ordinal: ord)
                        leg.train?.through = pendingThroughDep != nil
                    }
                } else {
                    // No usable train at/after ready: tell
                    // 未到首班 (pre-opening, next train is
                    // today's first) from 已过末班 (B05) via
                    // the shared window state, and name the
                    // next departure either way.
                    let svc = segService(seg, atSvc: ready,
                                         nextStation: nextStation(k))
                    leg.state = svc.state == .rideable ? .afterLast : svc.state
                    leg.missed = leg.state == .afterLast
                    leg.beforeFirst = leg.state == .beforeFirst
                    leg.nextTrainMin = svc.nextMin
                    if leg.lastTrainMin == nil { leg.lastTrainMin = svc.lastMin }
                    leg.alternatives = alternatives(seg, got, around: deps.last?.min ?? 0)
                    ready += Double(segRideMinutes(seg))
                    pendingThroughDep = nil
                }
                legs[k] = leg
                prevRide = k
            }
        } else {
            // Backward: latest usable train per leg so the final
            // arrival lands by the target. Through boundaries
            // (all-day pairs) collapse: the second leg departs
            // when the first arrives, so the pair is anchored
            // as one ride of combined stops.
            var ready = anchorSvc   // latest acceptable arrival at seg.to
            var idx = rideIdx.count - 1
            while idx >= 0 {
                let k = rideIdx[idx]
                let seg = r.segments[k]
                var leg = AnchoredLeg(segIndex: k)
                guard let got = anchoredDeps(seg, nextStation: nextStation(k), now: anchorDate),
                      !got.deps.isEmpty else {
                    leg.hasData = false
                    legs[k] = leg
                    idx -= 1
                    continue
                }
                let deps = got.deps
                leg.lastTrainMin = deps.last(where: { trainCovers(seg, terminus: $0.terminus) })?.min
                let chosen = deps.last(where: {
                    Double($0.min + segRideMinutes(seg)) <= ready && trainCovers(seg, terminus: $0.terminus)
                })
                if let c = chosen {
                    leg.train = makeTrain(seg, c, direction: got.direction,
                                          first: deps.first?.min, last: deps.last?.min)
                    leg.state = .rideable
                    leg.alternatives = alternatives(seg, got, around: c.min)
                    ready = Double(c.min)
                } else {
                    leg.missed = true
                    leg.state = .afterLast
                    leg.nextTrainMin = deps.first?.min
                    leg.alternatives = alternatives(seg, got, around: deps.first?.min ?? 0)
                    ready -= Double(segRideMinutes(seg))
                }
                legs[k] = leg
                // Step back over the boundary walk (and mark
                // through boundaries: walk 0).
                if idx > 0 {
                    let pk = rideIdx[idx - 1]
                    let bt = boundaryThrough(pk, k, atSvc: ready)
                    // FS-9 backward pairing is not attempted
                    // (the through train is fixed by the FS
                    // leg's departure, which the backward pass
                    // has not chosen yet) — treat as a normal
                    // transfer; the forward re-anchor after the
                    // search applies the pairing.
                    let thru = bt.0 && bt.1 == nil
                    legs[k]?.through = thru
                    let walk = thru ? 0 : transferWalkMinutes(r, k, atSvc: ready, weekend: weekend)
                    legs[k]?.walkMin = walk
                    ready -= Double(walk)
                }
                idx -= 1
            }
        }
        return rideIdx.map { legs[$0] ?? AnchoredLeg(segIndex: $0, hasData: false) }
    }

    /// The FS-9 table key for a segment that STARTS a through
    /// pair (FS toward 东管头南 or 9号线 toward 郭公庄）.
    func fs9DirKeyFor(seg: RouteSegment, dir: String) -> String? {
        guard city == "bj" else { return nil }
        if seg.line == "FS", dir == "东管头南" { return "FS>9" }
        if seg.line == "9", dir == "郭公庄" { return "9>FS" }
        return nil
    }

    /// Ride-segment indices whose anchored leg cannot be
    /// ridden at the anchor (missed the last usable train).
    /// Legs without timetable data never count as missed.
    func routeMissedSegs(_ r: RouteOption, anchor: AnchorMode) -> [Int] {
        anchoredLegs(route: r, anchor: anchor)
            .filter { $0.missed && $0.hasData }
            .map { $0.segIndex }
    }

    /// Anchored departure/arrival "HH:mm" for the route
    /// summary, when every leg anchored to a train.
    func anchoredSummary(_ r: RouteOption, anchor: AnchorMode,
                         picks: [Int: Int] = [:]) -> (depart: String, arrive: String)? {
        let legs = anchoredLegs(route: r, anchor: anchor, picks: picks)
        // Every leg must anchor: a middle unknown/missed leg
        // voids the definite arrival (B03), even when the
        // first and last legs have trains.
        guard !legs.isEmpty, legs.allSatisfy({ $0.train != nil }),
              let first = legs.first?.train, let last = legs.last?.train else { return nil }
        return (fmtSvcMin(first.departMin), fmtSvcMin(last.arriveMin))
    }

    /// FS-9 decoration pass (Beijing): when the train anchored
    /// at the search base time is a published 房山线↔9号线
    /// through departure, mark the continuation segment
    /// `through` and drop the transfer (+5 min) from the
    /// route totals, so cards/sorting show 直通免换乘.
    /// All-day pairs are already marked by findRoute.
    func applyThroughDecoration(_ r: inout RouteOption) {
        guard city == "bj", r.segments.count > 1 else { return }
        var has = false
        for i in 1..<r.segments.count {
            let a = r.segments[i - 1], b = r.segments[i]
            if b.from == "郭公庄",
               (a.line == "FS" && b.line == "9") || (a.line == "9" && b.line == "FS") {
                has = true
            }
        }
        guard has else { return }
        let legs = anchoredLegs(route: r, anchor: .depart(departBase()))
        for leg in legs where leg.through && leg.train != nil {
            if !r.segments[leg.segIndex].through {
                r.segments[leg.segIndex].through = true
                r.transfers = max(0, r.transfers - 1)
                r.minutes = max(0, r.minutes - 5)
            }
        }
    }
}
