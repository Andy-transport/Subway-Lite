import Foundation

// Departure-time adjustment (user 2026-12-19): the
// timetable minute is the departure minute with about
// a 1-minute error; the user may shift next-departure
// estimates by -3...+3 minutes (default 0, local only).
// Timetable minutes themselves are never changed.
enum DepartureAdjust {
    static let key = "metro-departure-adjust-min"
    static var minutes: Int {
        max(-3, min(3, UserDefaults.standard.integer(forKey: key)))
    }
    static func set(_ v: Int) {
        UserDefaults.standard.set(max(-3, min(3, v)), forKey: key)
    }
}

// MARK: - Transfer labels, operating checks, trip math (26H08)
//
// Ports of the web's label helpers (virtualInfoFor / transferEstFor /
// transferNodeText / fast+tidal tables / carriage+door guides /
// vtExitText), operating-hours checks (segOperatingAt /
// routeOperable / routeOpWarning), trip progress math, fare-note
// text and the route-tab sorting. Fast/tidal entries come ONLY from
// the user-named tables below — never derived.

extension TransferEngine {

    // MARK: Virtual / out-of-gate / nc labels

    func virtualInfoFor(_ r: RouteOption, _ i: Int) -> String {
        let segs = r.segments
        if i >= segs.count { return "" }
        if segs[i].virtual {
            // Same-station out-of-gate walk （木樨地 1->16):
            // registry keyed by the station, no `other`.
            if segs[i].from == segs[i].to,
               let vinfo = data.transfers[segs[i].from], vinfo.other == nil {
                return vinfo.dist.map { t("tr.virtual", ["dist": $0]) }
                    ?? t("tr.virtualUnknownDist")
            }
            if let vinfo = data.transfers[segs[i].from], vinfo.other == segs[i].to {
                if vinfo.corridor { return t("tr.corridor") }
                // Unknown walking distance says so — never a
                // blank that reads like zero (2026-12-06).
                return vinfo.dist.map { t("tr.virtual", ["dist": $0]) } ?? t("tr.virtualUnknownDist")
            }
            if let vrev = data.transfers[segs[i].to], vrev.other == segs[i].from {
                if vrev.corridor { return t("tr.corridor") }
                return vrev.dist.map { t("tr.virtual", ["dist": $0]) } ?? t("tr.virtualUnknownDist")
            }
            return t("tr.virtualTag")
        }
        if i == 0 { return "" }
        let st = segs[i].from
        guard let info = data.transfers[st] else { return "" }
        if info.other != nil { return "" }
        let prev = segs[i - 1].line, cur = segs[i].line
        if let pairs = info.pairs {
            let ok = pairs.contains { $0.count >= 2 && (($0[0] == prev && $0[1] == cur) || ($0[0] == cur && $0[1] == prev)) }
            if !ok { return "" }
        } else {
            if info.lines.isEmpty { return "" }
            if !info.lines.contains(prev) || !info.lines.contains(cur) { return "" }
        }
        if let dist = info.dist { return t("tr.virtual", ["dist": dist]) }
        return t("tr.virtualUnknownDist")
    }

    func virtualDistFor(_ r: RouteOption, _ i: Int) -> String {
        let segs = r.segments
        if i >= segs.count { return "" }
        if segs[i].virtual {
            if segs[i].from == segs[i].to,
               let vinfo = data.transfers[segs[i].from], vinfo.other == nil {
                return vinfo.dist ?? ""
            }
            if let vinfo = data.transfers[segs[i].from], vinfo.other == segs[i].to {
                return vinfo.dist ?? ""
            }
            if let vrev = data.transfers[segs[i].to], vrev.other == segs[i].from {
                return vrev.dist ?? ""
            }
            return ""
        }
        if i == 0 { return "" }
        let st = segs[i].from
        guard let info = data.transfers[st], let dist = info.dist else { return "" }
        if info.other != nil { return "" }
        let prev = segs[i - 1].line, cur = segs[i].line
        if let pairs = info.pairs {
            let ok = pairs.contains { $0.count >= 2 && (($0[0] == prev && $0[1] == cur) || ($0[0] == cur && $0[1] == prev)) }
            if !ok { return "" }
        } else {
            if info.lines.isEmpty { return "" }
            if !info.lines.contains(prev) || !info.lines.contains(cur) { return "" }
        }
        return dist
    }

    func transferDistFor(_ r: RouteOption, _ i: Int) -> Int? {
        if city != "bj" && city != "sh" { return nil }
        if i == 0 { return nil }
        let segs = r.segments
        if i >= segs.count { return nil }
        if segs[i].virtual || segs[i - 1].virtual { return nil }
        // 复兴门 1→2: user tidal table supersedes both
        // harvested tables for this pair (2026-12-06).
        if segs[i].from == "复兴门", segs[i - 1].line == "1", segs[i].line == "2" {
            let ctx = svcContext(for: departBase())
            return fuxingmenTidal(atSvc: ctx.svcMin, weekend: ctx.weekend).metres
        }
        guard let info = data.bjTransferDist?[segs[i].from] else { return nil }
        return info[segs[i - 1].line + ">" + segs[i].line]
    }

    /// Transfer form + estimated walk seconds for the boundary
    /// before segment i (Beijing/Shanghai, display only).
    /// Different-name virtual transfers are keyed "A-B" in the
    /// table （复兴门-太平桥 / 牛街-广安门内）, not by a single
    /// station name, and the stored key/line-pair direction is
    /// not consistent （牛街-广安门内 carries "7>19", the reverse
    /// of its station order), so a walk segment (or the ride
    /// segment right after it) tries both station orders with
    /// both line-pair orders — exact travel direction first.
    /// Single-station keys stay strictly directional: no reverse
    /// fallback, their form/seconds differ by direction.
    func transferFormFor(_ r: RouteOption, _ i: Int) -> BjTransferForm? {
        if (city != "bj" && city != "sh") || i < 0 || i >= r.segments.count { return nil }
        let segs = r.segments
        guard let table = data.bjTransferForm else { return nil }
        // Walk segment index: i itself, or i - 1 when i is the
        // ride segment boarding after the walk.
        let walkIdx = segs[i].virtual ? i
            : (i > 0 && segs[i - 1].virtual ? i - 1 : -1)
        if walkIdx >= 0 {
            guard walkIdx > 0, walkIdx + 1 < segs.count,
                  !segs[walkIdx - 1].virtual, !segs[walkIdx + 1].virtual
            else { return nil }
            let a = segs[walkIdx].from, b = segs[walkIdx].to
            let prev = segs[walkIdx - 1].line, next = segs[walkIdx + 1].line
            for (key, pair) in [(a + "-" + b, prev + ">" + next),
                                (b + "-" + a, next + ">" + prev),
                                (a + "-" + b, next + ">" + prev),
                                (b + "-" + a, prev + ">" + next)] {
                if let hit = table[key]?[pair] { return hit }
            }
            return nil
        }
        if i == 0 { return nil }
        return table[segs[i].from]?[segs[i - 1].line + ">" + segs[i].line]
    }

    func transferFormText(_ form: String) -> String {
        let slugs = ["通道换乘": "corridor", "站厅换乘": "concourse",
                     "节点换乘": "node", "同台换乘": "samePlatform",
                     "虚拟换乘(出站)": "virtualOut", "扶梯换乘": "escalator",
                     "平行站厅换乘": "parallelConcourse", "超长通道换乘": "longCorridor",
                     "长通道(自动人行道)": "movingWalkway", "天桥换乘": "footbridge",
                     "出站+通道换乘": "outCorridor", "跨层扶梯换乘": "crossEscalator",
                     "通道换乘(平峰节点150m)": "corridorOffpeak",
                     "扶梯+通道换乘": "escalatorCorridor", "站厅+同台换乘": "concoursePlatform",
                     "双侧式站厅换乘": "doubleConcourse", "扶梯+站厅换乘": "escalatorConcourse",
                     "扶梯+节点换乘": "escalatorNode",
                     "站厅+通道换乘": "concourseCorridor",
                     "通道/节点换乘": "corridorNode",
                     "站厅/通道换乘": "concourseSlashCorridor",
                     "节点/站厅换乘": "nodeConcourse",
                     "站厅换乘(四线)": "concourse4",
                     "节点+出站换乘": "nodeOut",
                     "N字形通道换乘": "nCorridor",
                     "虚拟→通道换乘": "virtualToCorridor",
                     "跨站台/通道换乘": "crossPlatformCorridor",
                     "跨站台/出站换乘": "crossPlatformOut",
                     "通道/立体换乘": "corridor3d",
                     "同台/节点换乘": "samePlatformNode",
                     "同台/站厅换乘": "samePlatformConcourse",
                     "通道/出站换乘": "corridorOut",
                     "超长通道/出站换乘": "longCorridorOut",
                     "叠岛换乘": "stackedIsland",
                     "出站虚拟换乘": "virtualOut", "出站换乘": "virtualOut"]
        if let slug = slugs[form] { return t("tr.form." + slug) }
        return form
    }

    func walkTimeText(_ sec: Int) -> String {
        let m = sec / 60, s = sec % 60
        if m > 0, s > 0 { return t("tr.walkTimeMS", ["m": String(m), "s": String(s)]) }
        if m > 0 { return t("tr.walkTimeM", ["m": String(m)]) }
        return t("tr.walkTimeS", ["s": String(s)])
    }

    /// "form · about N m · about T" when form data exists.
    /// Shanghai entries carry their own distText/timeText
    /// （约 for measured, 估算 for interval estimates) and
    /// win over the midpoint dist / sec figures; a sec of
    /// 0 (form known, time not in the data) omits the time.
    func transferFormDistText(_ r: RouteOption, _ i: Int, dist: Int? = nil) -> String? {
        guard let f = transferFormFor(r, i) else { return nil }
        var parts = [transferFormText(f.form)]
        if let dt = f.distText { parts.append(dt) }
        else if let dist = dist { parts.append(t("tr.transferDistOnly", ["dist": String(dist)])) }
        if let tt = f.timeText { parts.append(tt) }
        else if f.sec > 0 { parts.append(t("tr.transferTimeOnly", ["time": walkTimeText(f.sec)])) }
        return parts.joined(separator: " · ")
    }

    /// Transfer explanation for the expanded detail
    /// (tidal windows, hub routing, virtual-transfer
    /// walking route / billing); "" when none is recorded.
    func transferNoteText(_ r: RouteOption, _ i: Int) -> String {
        transferFormFor(r, i)?.note ?? ""
    }

    func tdWalkDist(_ r: RouteOption, _ i: Int) -> String {
        let d = virtualDistFor(r, i)
        if !d.isEmpty { return d }
        let segs = r.segments
        if i > 0, i < segs.count, segs[i - 1].virtual {
            if let info = data.transfers[segs[i - 1].from], info.other == segs[i - 1].to {
                return info.dist ?? ""
            }
        }
        return ""
    }

    func transferEstFor(_ r: RouteOption, _ i: Int) -> TransferEst? {
        if city != "bj" { return nil }
        if i == 0 { return nil }
        let segs = r.segments
        if i >= segs.count { return nil }
        // 复兴门 1→2: user tidal table supersedes (2026-12-06).
        if segs[i].from == "复兴门", segs[i - 1].line == "1", segs[i].line == "2",
           !segs[i].virtual, !segs[i - 1].virtual {
            let ctx = svcContext(for: departBase())
            let info = fuxingmenTidal(atSvc: ctx.svcMin, weekend: ctx.weekend)
            return TransferEst(min: info.minutes, dist: info.metres)
        }
        guard let info = data.bjTransferTimes?[segs[i].from] else { return nil }
        return info[segs[i - 1].line + ">" + segs[i].line]
    }

    private func estVars(_ e: TransferEst) -> [String: String] {
        var v: [String: String] = [:]
        if let d = e.dist { v["dist"] = String(d) }
        if let m = e.min { v["min"] = String(m) }
        return v
    }

    func transferNodeText(_ r: RouteOption, _ i: Int) -> String {
        let gd = transferDistFor(r, i)
        let est = transferEstFor(r, i)
        if let est = est, est.nc {
            return gd != nil ? t("tr.transferNcDist", ["dist": String(gd!)]) : t("tr.transferNc", estVars(est))
        }
        if let gd = gd {
            if let ft = transferFormDistText(r, i, dist: gd) { return ft }
            return t("tr.transferDist", ["dist": String(gd)])
        }
        // Form known but no measured distance (e.g. Shanghai
        // same-platform / stacked-island): show the form
        // line with its 约 / 估算 wording instead of the
        // bare in-station label.
        if let ft = transferFormDistText(r, i) { return ft }
        if let est = est, est.out { return t("tr.transferOut", estVars(est)) }
        if let est = est { return t("tr.transferEst", estVars(est)) }
        return t("tr.inStation")
    }

    func isVirtualAt(_ r: RouteOption, _ i: Int) -> Bool {
        if i == 0 || i >= r.segments.count { return false }
        if r.segments[i].virtual { return true }
        if !virtualInfoFor(r, i).isEmpty || !virtualDistFor(r, i).isEmpty { return true }
        if let e = transferEstFor(r, i) { return e.out }
        return false
    }

    func isNcAt(_ r: RouteOption, _ i: Int) -> Bool {
        if i == 0 || i >= r.segments.count { return false }
        if let e = transferEstFor(r, i) { return e.nc }
        return false
    }

    func routeHasVirtual(_ r: RouteOption) -> Bool {
        for seg in r.segments where seg.virtual { return true }
        for i in 1..<r.segments.count where isVirtualAt(r, i) { return true }
        return false
    }

    func walkMinutesAt(_ r: RouteOption, _ i: Int) -> Int {
        guard i >= 0, i < r.segments.count, r.segments[i].virtual else { return 0 }
        let w = walkMinutesFor(r.segments[i].from, r.segments[i].to)
        return w == 0 ? 5 : w
    }

    func walkDistTotal(_ r: RouteOption) -> String {
        if r.segments.isEmpty { return "" }
        if r.segments.count == 1, r.segments[0].virtual {
            if let info = data.transfers[r.segments[0].from],
               info.other == r.segments[0].to || info.other == nil {
                return info.dist ?? ""
            }
            return ""
        }
        var total = 0, count = 0, single = ""
        for i in 1..<r.segments.count {
            let d = virtualDistFor(r, i)
            if d.isEmpty { continue }
            // /(\d+)\s*米/
            var digits = ""
            var found = false
            var prevWasDigit = false
            for ch in d {
                if ch.isNumber {
                    digits.append(ch)
                    prevWasDigit = true
                } else if ch == "米", prevWasDigit {
                    found = true
                    break
                } else if ch != " " {
                    digits = ""
                    prevWasDigit = false
                }
            }
            if !found { continue }
            total += Int(digits) ?? 0
            count += 1
            single = d
        }
        if count == 0 { return "" }
        return count == 1 ? single : "约" + String(total) + "米"
    }

    // MARK: Total walking distance (2026-12-06 步行距离 batch)
    //
    // Route-card walking total across ALL transfer boundaries:
    // measured metres (transfer-dist) win over estimated ones
    // (transfer-times dist, banded); a boundary with no data
    // stays blank — metres are never reverse-derived from
    // minutes. `complete` false = at least one boundary has
    // no figure, so the total is a lower bound and is marked
    // （部分）; `hasEstimate` marks （含预估）. Through-running
    // boundaries walk 0 and count as complete.

    struct WalkTotal {
        var metres: Int
        var hasEstimate: Bool
        var complete: Bool
    }

    /// "NNN米" inside a dist string (the walkDistTotal scan).
    func parseMetres(_ d: String) -> Int? {
        var digits = ""
        var prevWasDigit = false
        for ch in d {
            if ch.isNumber {
                digits.append(ch)
                prevWasDigit = true
            } else if ch == "米", prevWasDigit {
                return Int(digits)
            } else if ch != " " {
                digits = ""
                prevWasDigit = false
            }
        }
        return nil
    }

    func walkTotalMeters(_ r: RouteOption) -> WalkTotal? {
        // Walk-only route (same-station out-of-gate): its
        // one segment IS the walk.
        if r.segments.count == 1, r.segments[0].virtual {
            if let m = parseMetres(virtualDistFor(r, 0)) {
                return WalkTotal(metres: m, hasEstimate: false, complete: true)
            }
            return nil
        }
        if r.segments.count < 2 { return nil }
        var total = 0, hasEst = false, complete = true, any = false
        for i in 1..<r.segments.count {
            if r.segments[i].through { continue }
            if r.segments[i].virtual {
                if let m = parseMetres(virtualDistFor(r, i)) {
                    total += m; any = true
                } else { complete = false }
                continue
            }
            if r.segments[i - 1].virtual { continue }  // counted above
            if let gd = transferDistFor(r, i) {
                total += gd; any = true
                // Shanghai interval estimates store the
                // midpoint in the dist table — the total
                // must say it contains an estimate.
                if transferFormFor(r, i)?.est == true { hasEst = true }
                continue
            }
            if let est = transferEstFor(r, i), let d = est.dist {
                total += d; hasEst = true; any = true; continue
            }
            complete = false
        }
        guard any else { return nil }
        return WalkTotal(metres: total, hasEstimate: hasEst, complete: complete)
    }

    func walkTotalText(_ r: RouteOption) -> String {
        guard let w = walkTotalMeters(r) else { return "" }
        var s = t("tr.walkTotal", ["m": String(w.metres)])
        if w.hasEstimate { s += t("tr.walkEst") }
        if !w.complete { s += t("tr.walkPartial") }
        return s
    }

    /// Tradeoff copy （步行取舍）: this route is at most 2 min
    /// slower than the fastest listed route but walks at
    /// least 100 m less — "只晚X分钟，步行少走Y米". Figures
    /// come from our own tables, never from poster copy.
    func walkTradeoffText(_ r: RouteOption, in list: [RouteOption]) -> String {
        guard let w = walkTotalMeters(r) else { return "" }
        var best: (RouteOption, WalkTotal)? = nil
        for o in list where o != r {
            if let ow = walkTotalMeters(o),
               best == nil || routeTiming(o).totalMin < routeTiming(best!.0).totalMin {
                best = (o, ow)
            }
        }
        guard let b = best else { return "" }
        let slower = routeTiming(r).totalMin - routeTiming(b.0).totalMin
        let lessWalk = b.1.metres - w.metres
        if slower >= 0, slower <= 2, lessWalk >= 100 {
            return t("tr.walkTradeoff", ["min": String(slower), "m": String(lessWalk)])
        }
        return ""
    }

    /// Indoor-preference copy （出站换乘 batch): this route is
    /// fully in-station and at most 3 min slower than the
    /// fastest out-of-station route listed.
    func indoorTradeoffText(_ r: RouteOption, in list: [RouteOption]) -> String {
        if r.hasVirtual { return "" }
        var fastestOut: RouteOption? = nil
        for o in list where o != r && o.hasVirtual {
            if fastestOut == nil || routeTiming(o).totalMin < routeTiming(fastestOut!).totalMin { fastestOut = o }
        }
        guard let f = fastestOut else { return "" }
        let slower = routeTiming(r).totalMin - routeTiming(f).totalMin
        if slower >= 0, slower <= 3 {
            return t("tr.indoorTradeoff", ["min": String(slower)])
        }
        return ""
    }

    /// Out-of-station transfer station names on this route
    /// (card annotation, 2026-12-06).
    func outStations(_ r: RouteOption) -> [String] {
        var out: [String] = []
        if let first = r.segments.first, first.virtual {
            out.append(first.from)
        }
        for i in 1..<r.segments.count where isVirtualAt(r, i) {
            let st = r.segments[i].virtual ? r.segments[i].from : r.segments[i].from
            if !out.contains(st) { out.append(st) }
        }
        return out
    }

    // MARK: Fast / tidal transfer tables (user-named only)

    struct FastEntry {
        var city: String
        var st: String
        var lines: [String]
        var noteKey: String
        var typeKey: String?
        var dir: Bool = false
    }

    func fastTransferTable() -> [FastEntry] {
        [
            FastEntry(city: "bj", st: "苏州街", lines: ["10", "16"], noteKey: "tr.fastNote.suzhoujie"),
            FastEntry(city: "bj", st: "二里沟", lines: ["6", "16"], noteKey: "tr.fastNote.erligou"),
            FastEntry(city: "bj", st: "永安里", lines: ["1", "17"], noteKey: "tr.fastNote.yonganli", typeKey: "tr.fastType.lift"),
            FastEntry(city: "bj", st: "蒲黄榆", lines: ["5", "14"], noteKey: "tr.fastNote.channel"),
            FastEntry(city: "bj", st: "磁器口", lines: ["5", "7"], noteKey: "tr.fastNote.channel"),
            FastEntry(city: "bj", st: "东大桥", lines: ["6", "17"], noteKey: "tr.fastNote.dongdaqiao", typeKey: "tr.fastType.short"),
            FastEntry(city: "bj", st: "望京西", lines: ["13", "15"], noteKey: "tr.fastNote.wangjingxi", typeKey: "tr.fastType.hub3"),
            FastEntry(city: "bj", st: "望京西", lines: ["13", "17"], noteKey: "tr.fastNote.wangjingxi", typeKey: "tr.fastType.hub3"),
            FastEntry(city: "bj", st: "望京西", lines: ["15", "17"], noteKey: "tr.fastNote.wangjingxi", typeKey: "tr.fastType.hub3"),
            FastEntry(city: "bj", st: "慈寿寺", lines: ["6", "10"], noteKey: "tr.fastNote.cishousi", typeKey: "tr.fastType.timed"),
            FastEntry(city: "bj", st: "首经贸", lines: ["10", "FS"], noteKey: "tr.fastNote.shoujingmao", typeKey: "tr.fastType.timed"),
            FastEntry(city: "bj", st: "珠市口", lines: ["7", "8"], noteKey: "tr.fastNote.zhushikou", typeKey: "tr.fastType.timed"),
            FastEntry(city: "bj", st: "蓟门桥", lines: ["12", "CP"], noteKey: "tr.fastNote.jimenqiao", typeKey: "tr.fastType.timed"),
            FastEntry(city: "bj", st: "东四十条", lines: ["2", "3"], noteKey: "tr.fastNote.dongsishitiao", typeKey: "tr.fastType.dualNode"),
            FastEntry(city: "bj", st: "北土城", lines: ["8", "10"], noteKey: "tr.fastNote.beitucheng"),
            // 26F131 J (user 2026-11-26): nine more user-named entries.
            // 复兴门 is DIRECTIONAL: 2→1 only.
            FastEntry(city: "bj", st: "复兴门", lines: ["2", "1"], noteKey: "tr.fastNote.fuxingmen", dir: true),
            FastEntry(city: "bj", st: "六里桥", lines: ["9", "10"], noteKey: "tr.fastNote.liuliqiao"),
            FastEntry(city: "bj", st: "白石桥南", lines: ["9", "6"], noteKey: "tr.fastNote.baishiqiaonan"),
            FastEntry(city: "bj", st: "崇文门", lines: ["2", "5"], noteKey: "tr.fastNote.chongwenmen"),
            FastEntry(city: "bj", st: "东单", lines: ["1", "5"], noteKey: "tr.fastNote.dongdan"),
            FastEntry(city: "bj", st: "惠新西街南口", lines: ["5", "10"], noteKey: "tr.fastNote.huixinxi"),
            FastEntry(city: "bj", st: "七里庄", lines: ["9", "14"], noteKey: "tr.fastNote.qilizhuang"),
            FastEntry(city: "bj", st: "西局", lines: ["10", "14"], noteKey: "tr.fastNote.xiju"),
            FastEntry(city: "bj", st: "东坝北", lines: ["3", "12"], noteKey: "tr.fastNote.dongbabei"),
            // User 2026-12-26: 运河商务区 6⇔22 lift fast
            // transfer — auto-pop card on route detail.
            FastEntry(city: "bj", st: "运河商务区", lines: ["6", "22"], noteKey: "tr.fastNote.yunheshangwuqu", typeKey: "tr.fastType.lift"),
        ]
    }

    func fastTransferEntry(_ r: RouteOption, _ i: Int) -> FastEntry? {
        if i == 0 || i >= r.segments.count { return nil }
        let segs = r.segments
        if segs[i].virtual || segs[i - 1].virtual { return nil }
        let st = segs[i].from, a = segs[i - 1].line, b = segs[i].line
        for e in fastTransferTable() {
            if e.city != city || e.st != st { continue }
            if e.dir {
                if e.lines[0] == a, e.lines[1] == b { return e }
            } else if (e.lines[0] == a && e.lines[1] == b) || (e.lines[0] == b && e.lines[1] == a) {
                return e
            }
        }
        return nil
    }

    func fastTransferAt(_ r: RouteOption, _ i: Int) -> Bool {
        fastTransferEntry(r, i) != nil
    }

    func fastNoteText(_ e: FastEntry?) -> String {
        guard let e = e else { return "" }
        if let tk = e.typeKey { return t(tk) + "\n" + t(e.noteKey) }
        return t(e.noteKey)
    }

    struct TidalEntry {
        var city: String
        var st: String
        var lines: [String]
        var dir: Bool = false
    }

    func tidalTransferTable() -> [TidalEntry] {
        [
            TidalEntry(city: "bj", st: "复兴门", lines: ["1", "2"], dir: true),
            TidalEntry(city: "bj", st: "建国门", lines: ["1", "2"]),
            TidalEntry(city: "bj", st: "东四十条", lines: ["3", "2"]),
        ]
    }

    func tidalTransferEntry(_ r: RouteOption, _ i: Int) -> TidalEntry? {
        if i == 0 || i >= r.segments.count { return nil }
        let segs = r.segments
        if segs[i].virtual || segs[i - 1].virtual { return nil }
        let st = segs[i].from, a = segs[i - 1].line, b = segs[i].line
        for e in tidalTransferTable() {
            if e.city != city || e.st != st { continue }
            if e.dir {
                if e.lines[0] == a, e.lines[1] == b { return e }
            } else if (e.lines[0] == a && e.lines[1] == b) || (e.lines[0] == b && e.lines[1] == a) {
                return e
            }
        }
        return nil
    }

    func tidalBlockedAt(_ when: Date?) -> Bool {
        let d = when ?? departBase()
        let c = Calendar.current.dateComponents([.weekday, .hour, .minute], from: d)
        // JS getDay: 0=Sun..6=Sat; Calendar weekday: 1=Sun..7=Sat.
        let day = (c.weekday ?? 1) - 1
        if day == 0 || day == 6 { return false }
        let mins = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        return (mins >= 7 * 60 + 20 && mins < 9 * 60 + 20) || (mins >= 16 * 60 + 30 && mins < 20 * 60)
    }

    func tidalBlockedAtRoute(_ r: RouteOption, _ i: Int, when: Date? = nil) -> Bool {
        tidalTransferEntry(r, i) != nil && tidalBlockedAt(when)
    }

    // MARK: 复兴门 1→2 tidal door/walk (user data 2026-12-06)
    //
    // Weekday peaks 07:20–09:00 / 17:00–19:30 → door 2,
    // 4 min, 178 m (long corridor under tidal one-way flow);
    // all other times + weekends → door 21, 1 min, 13 m.
    // TODO(user decision pending, asked 2026-12-06): these
    // door-data windows differ from the tidal WARNING windows
    // in tidalBlockedAt above (7:20–09:20 / 16:30–20:00). The
    // warning口径 is intentionally NOT changed here — only
    // the door/walk data follows the new windows.

    struct TidalDoorInfo {
        var door: Int
        var minutes: Int
        var metres: Int
    }

    func fuxingmenTidal(atSvc: Double, weekend: Bool) -> TidalDoorInfo {
        let m = ((Int(atSvc) % 1440) + 1440) % 1440
        let peak = !weekend && ((m >= 440 && m < 540) || (m >= 1020 && m < 1170))
        return peak ? TidalDoorInfo(door: 2, minutes: 4, metres: 178)
                    : TidalDoorInfo(door: 21, minutes: 1, metres: 13)
    }

    /// Walk-minutes override for the 复兴门 1→2 boundary
    /// (used by anchoredLegs' transferWalkMinutes).
    func tidalWalkOverride(_ r: RouteOption, _ i: Int, atSvc: Double,
                           weekend: Bool) -> Int? {
        guard city == "bj", i > 0, i < r.segments.count else { return nil }
        guard r.segments[i].from == "复兴门",
              r.segments[i - 1].line == "1", r.segments[i].line == "2" else { return nil }
        return fuxingmenTidal(atSvc: atSvc, weekend: weekend).minutes
    }

    /// Door-guide line for 复兴门 1→2 at the search base time;
    /// supersedes the generic doors table for this pair.
    func tidalDoorLine(_ r: RouteOption, _ i: Int) -> String? {
        guard city == "bj", i > 0, i < r.segments.count else { return nil }
        guard r.segments[i].from == "复兴门",
              r.segments[i - 1].line == "1", r.segments[i].line == "2" else { return nil }
        let ctx = svcContext(for: departBase())
        let info = fuxingmenTidal(atSvc: ctx.svcMin, weekend: ctx.weekend)
        return t("tr.tidalDoor", ["door": String(info.door),
                                  "min": String(info.minutes),
                                  "m": String(info.metres)])
    }

    // MARK: Carriage / door / tip guides (Beijing)

    struct TransferNodeSegs {
        var prev: RouteSegment
        var next: RouteSegment
        var station: String
    }

    func transferNodeSegs(_ r: RouteOption, _ i: Int) -> TransferNodeSegs? {
        let segs = r.segments
        if i >= 0, i < segs.count, segs[i].virtual {
            if i == 0 || i + 1 >= segs.count { return nil }
            let prev = segs[i - 1], next = segs[i + 1]
            if prev.virtual || next.virtual { return nil }
            return TransferNodeSegs(prev: prev, next: next, station: segs[i].from)
        }
        if i == 0 || i >= segs.count { return nil }
        let prev = segs[i - 1], next = segs[i]
        if prev.virtual || next.virtual { return nil }
        return TransferNodeSegs(prev: prev, next: next, station: segs[i].from)
    }

    func lineDirection(_ lineKey: String, _ from: String, _ to: String) -> String? {
        guard let l = data.lines[lineKey], !isLoopLineKey(lineKey) else { return nil }
        let ch = l.stations
        guard let a = ch.firstIndex(of: from), let b = ch.firstIndex(of: to), a != b else { return nil }
        return b > a ? ch[ch.count - 1] : ch[0]
    }

    // MARK: Loop / branch direction resolution (B01/B02)
    //
    // One resolver for every direction judgement (operating
    // state, anchored trains, next-train estimate, first/last
    // lookup). Two data facts drive it:
    //
    // 1. Loop lines are NOT all flagged `loop` in routes.json
    //    (only Beijing 2/10 and Chengdu 7 are); Shanghai 4,
    //    Chongqing 环线， Guangzhou 11, Harbin 3, Wuhan 12,
    //    Xi'an 8 and Zhengzhou 5 close the ring with a
    //    wrap edge instead, and their timetable directions
    //    are 内环/外环. isLoopLine (wrap-edge test) therefore
    //    decides, not the flag alone.
    // 2. The station-array order is NOT uniformly the 内环
    //    direction: Beijing 2, Chengdu 7, Guangzhou 11 and
    //    Xi'an 8 run 内环 against the array order, the other
    //    six with it. The table below is read off the bundled
    //    timetable itself — 内环 first/last times increase
    //    station by station in the travel direction (checked
    //    by web/regression_b01_b05.py) — never assumed.
    //    An unlisted loop line resolves to nil (unknown),
    //    never to a guessed ring or the first timetable row.
    static let ringForwardIsInner: [String: [String: Bool]] = [
        "bj": ["2": false, "10": true],
        "sh": ["4": true],
        "cd": ["7": false],
        "cq": ["0": true],
        "gz": ["11": false],
        "hb": ["3": true],
        "wh": ["12": true],
        "xa": ["8": false],
        "zz": ["5": true],
    ]

    func isLoopLineKey(_ lineKey: String) -> Bool {
        (data.lines[lineKey]?.loop ?? false) || isLoopLine(lineKey)
    }

    /// Ring ridden from `from` to the ADJACENT station `to`
    /// on a loop line; nil when not adjacent / not a known
    /// loop orientation.
    func loopRing(_ lineKey: String, _ from: String, _ to: String) -> String? {
        guard let l = data.lines[lineKey], isLoopLineKey(lineKey),
              let forwardInner = Self.ringForwardIsInner[city]?[lineKey]
        else { return nil }
        let ch = l.stations, n = ch.count
        guard let a = ch.firstIndex(of: from), let b = ch.firstIndex(of: to), a != b else { return nil }
        if (a + 1) % n == b { return forwardInner ? "内环" : "外环" }
        if (a - 1 + n) % n == b { return forwardInner ? "外环" : "内环" }
        return nil
    }

    /// Shanghai branch lines (B02): routes.json keys the
    /// branches 5B/10B/11B, timetable/headway data keys them
    /// under the main line with the branch terminus as a
    /// direction. The mapping is explicit per branch and
    /// orientation — stripping the B and indexing the main
    /// station list cannot work (branch stations are not on
    /// it) and would confuse main-line windows with branch
    /// ones. forward = riding towards the branch list's
    /// last station; the direction named is the timetable
    /// direction a train ridden that way actually carries
    /// (e.g. 11B 花桥→嘉定新城 trains run 往迪士尼；
    /// 5B 闵行开发区→东川路 trains run 往莘庄， not 往奉贤新城）.
    struct BranchTimetable {
        var ttKey: String
        var forwardDir: String
        var backwardDir: String
    }
    static let branchTimetables: [String: [String: BranchTimetable]] = [
        "sh": [
            "5B": BranchTimetable(ttKey: "5", forwardDir: "闵行开发区", backwardDir: "莘庄"),
            "10B": BranchTimetable(ttKey: "10", forwardDir: "基隆路", backwardDir: "航中路"),
            "11B": BranchTimetable(ttKey: "11", forwardDir: "迪士尼", backwardDir: "花桥"),
        ],
    ]

    func branchTimetable(_ lineKey: String) -> BranchTimetable? {
        Self.branchTimetables[city]?[lineKey]
    }

    /// Key under which timetable / headway / full-table data
    /// for `lineKey` is stored (branch → main line).
    func timetableLineKey(_ lineKey: String) -> String {
        branchTimetable(lineKey)?.ttKey ?? lineKey
    }

    func guideDirMatches(_ en: TransferJSON, _ n: TransferNodeSegs) -> Bool {
        guard let dirLine = en["dirLine"]?.str else { return false }
        let seg: RouteSegment?
        if dirLine == n.prev.line { seg = n.prev }
        else if dirLine == n.next.line { seg = n.next }
        else { seg = nil }
        guard let seg = seg else { return false }
        let dir = en["dir"]?.str ?? ""
        if dir == "内环" || dir == "外环" {
            guard let l = data.lines[dirLine] else { return false }
            return segRingDirection(seg, l) == dir
        }
        return lineDirection(dirLine, seg.from, seg.to) == dir
    }

    func carriageLines(_ r: RouteOption, _ i: Int) -> [String] {
        if city != "bj" { return [] }
        guard let n = transferNodeSegs(r, i) else { return [] }
        guard let carriage = data.bjCarriage?[n.station] else { return [] }
        guard let entry = carriage[n.next.line] else { return [] }
        var d: TransferJSON?
        if let dir = lineDirection(n.prev.line, n.prev.from, n.station) {
            d = entry[dir]
        }
        if d == nil {
            if let dir = lineDirection(n.next.line, n.next.from, n.next.to) {
                d = entry[dir]
            }
        }
        guard let d = d else { return [] }
        func noteStr(_ e: TransferJSON) -> String {
            guard let note = e["note"]?.arr else { return "" }
            let n2 = li(note.compactMap { $0.str })
            if n2.isEmpty { return "" }
            return lang.usesLatinNames ? " (" + n2 + ")" : "（" + n2 + "）"
        }
        func carVars(_ e: TransferJSON) -> [String: String] {
            var v: [String: String] = ["line": n.next.line, "note": noteStr(e)]
            if let c = e["car"]?.num { v["car"] = TransferEngine.jsNum(c) }
            else if let c = e["car"]?.str { v["car"] = c }
            return v
        }
        func carLine(_ e: TransferJSON) -> String {
            if e["car"]?.num != nil { return t("tr.carriage", carVars(e)) }
            return t("tr.carriageText", carVars(e))
        }
        if d["内环"] != nil || d["外环"] != nil {
            guard let nl = data.lines[n.next.line],
                  let ring = segRingDirection(n.next, nl) else { return [] }
            guard let re = d[ring] else { return [] }
            var v = carVars(re)
            v["ring"] = t(ring == "内环" ? "tr.carriageRingInner" : "tr.carriageRingOuter")
            return [t("tr.carriageRing", v)]
        }
        if d["非高峰"] != nil || d["高峰"] != nil {
            var out: [String] = []
            if let e = d["非高峰"] { out.append(t("tr.carriageOffpeak", carVars(e))) }
            if let e = d["高峰"] { out.append(t("tr.carriagePeak", carVars(e))) }
            return out
        }
        return [carLine(d)]
    }

    func doorLines(_ r: RouteOption, _ i: Int) -> [String] {
        // 复兴门 1→2: the user's tidal door table supersedes
        // the generic doors entry for this pair.
        if let tidal = tidalDoorLine(r, i) { return [tidal] }
        var lines = transferGuideLines(r, i, kind: "doors")
        // Out-of-station boundaries say so on the door line
        // too (2026-12-06 出站换乘 batch).
        if isVirtualAt(r, i) {
            lines = lines.map { $0 + t("tr.outSuffix") }
        }
        return lines
    }

    /// Restroom nearest-door line for alighting at `station`
    /// riding `seg` (web/restroom-doors-bj.json, harvested
    /// 2026-12-06). Only "high" confidence (directly sourced
    /// positions) is shown; "medium" mirror derivations stay
    /// hidden until the user spot-checks the口径. Direction
    /// keys in the data are the travel-direction terminus,
    /// the ring name, or the next station — tried in that
    /// order (loops: ring, then next station).
    func restroomDoorText(station: String, seg: RouteSegment) -> String {
        guard city == "bj", let root = data.bjRestroom,
              let dirs = root["stations"]?[station]?[seg.line]?["directions"]
        else { return "" }
        var keys: [String] = []
        if let line = data.lines[seg.line] {
            let sts = line.stations
            if isLoopLineKey(seg.line) {
                if let ring = segRingDirection(seg, line) {
                    keys.append(ring)
                    if let ti = sts.firstIndex(of: station),
                       let forwardInner = Self.ringForwardIsInner[city]?[seg.line] {
                        let n = sts.count
                        let forward = (ring == "内环") == forwardInner
                        keys.append(forward ? sts[(ti + 1) % n] : sts[(ti - 1 + n) % n])
                    }
                }
            } else {
                let d = segDirection(seg)
                if !d.isEmpty { keys.append(d) }
                if let fi = sts.firstIndex(of: seg.from),
                   let ti = sts.firstIndex(of: station), fi != ti {
                    let nxt = ti > fi ? ti + 1 : ti - 1
                    if sts.indices.contains(nxt) { keys.append(sts[nxt]) }
                }
            }
        }
        for k in keys {
            if let e = dirs[k], e["confidence"]?.str == "high",
               let door = e["door"]?.int {
                return t("tr.restroomDoor", ["door": String(door)])
            }
        }
        return ""
    }

    func tipLines(_ r: RouteOption, _ i: Int) -> [String] {
        transferGuideLines(r, i, kind: "tip")
    }

    func transferGuideLines(_ r: RouteOption, _ i: Int, kind: String) -> [String] {
        if city != "bj" { return [] }
        guard let n = transferNodeSegs(r, i) else { return [] }
        guard let data = data.bjDoors?[n.station] else { return [] }
        let list = data[n.prev.line]?.arr ?? []
        var out: [String] = []
        for en in list {
            let toArr = (en["to"]?.arr ?? []).compactMap { $0.str }
            if !toArr.contains(n.next.line) { continue }
            let val = kind == "doors" ? en["doors"]?.str : en["tip"]?.str
            guard let val = val, !val.isEmpty else { continue }
            if kind == "doors", let lines = en["lines"]?.arr {
                let ls = lines.compactMap { $0.str }
                if !ls.contains(n.prev.line) { continue }
            }
            if let dir = en["dir"]?.str {
                if dir == "4A" || dir == "8A" {
                    out.append(t("tr.doorsBranch", [
                        "line": n.next.line,
                        "branch": t(dir == "4A" ? "tr.doorsForm4A" : "tr.doorsForm8A"),
                        "doors": val,
                    ]))
                    continue
                }
                if let tag = en["tag"]?.str {
                    if !guideDirMatches(en, n) { continue }
                    out.append(t("tr.doorsBranch", ["line": n.next.line, "branch": tag, "doors": val]))
                    continue
                }
                if !guideDirMatches(en, n) { continue }
            }
            var line = kind == "doors" ? t("tr.doors", ["line": n.next.line, "doors": val]) : val
            // Door-opening side （开门侧）: no harvested data
            // carries it yet — shown only when an entry gains
            // a "side" field, never guessed.
            if kind == "doors", let side = en["side"]?.str, !side.isEmpty {
                line += t("tr.doorSide", ["side": side])
            }
            out.append(line)
        }
        return out
    }

    func vtExitText(_ r: RouteOption, _ i: Int) -> String {
        if city != "bj" { return "" }
        let list = data.bjVtExits
        if list.isEmpty { return "" }
        let segs = r.segments
        let aSt: String, bSt: String
        let aLine: String?, bLine: String?
        if i >= 0, i < segs.count, segs[i].virtual {
            aSt = segs[i].from; bSt = segs[i].to
            aLine = i > 0 ? segs[i - 1].line : nil
            bLine = (i + 1 < segs.count) ? segs[i + 1].line : nil
            if aLine == nil || bLine == nil { return "" }
        } else {
            if i == 0 || i >= segs.count { return "" }
            aSt = segs[i].from; bSt = segs[i].from
            aLine = segs[i - 1].line; bLine = segs[i].line
            guard let info = data.transfers[aSt], info.dist != nil, info.other == nil else { return "" }
        }
        for e in list {
            if e.exit.isEmpty || e.entrance.isEmpty { continue }
            if e.fromStation == aSt, e.toStation == bSt, e.fromLine == aLine, e.toLine == bLine {
                return e.exit + "口出 → " + e.entrance + "口进"
            }
            if e.fromStation == bSt, e.toStation == aSt, e.fromLine == bLine, e.toLine == aLine {
                return e.entrance + "口出 → " + e.exit + "口进"
            }
        }
        return ""
    }

    // MARK: Operating hours / service state (B01-B05)
    //
    // Every segment is in exactly one state at its boarding
    // moment: rideable (a train window covers it), beforeFirst
    // (known first train still ahead — waiting is possible and
    // counted), afterLast (known last train gone), or unknown
    // (no timetable entry resolves for the ridden direction).
    // Unknown is never silently rideable (the old anyData=false
    // shortcut made loop lines, Shanghai branches and
    // timetable-less stations all "operating" at 03:00), and
    // never silently停运 either: it renders as 时刻待确认 with
    // no definite arrival. Direction resolution is shared by
    // the operating check, anchored trains, next-train
    // estimate and first/last lookup — one resolver, no
    // first-row fallback anywhere.

    enum SegServiceState: Equatable {
        case rideable, beforeFirst, afterLast, unknown
    }

    struct SegService: Equatable {
        var state: SegServiceState = .unknown
        var nextMin: Int? = nil    // next usable departure (service-day minute)
        var firstMin: Int? = nil
        var lastMin: Int? = nil
    }

    /// Timetable direction entries that a train ridden on
    /// `seg` (boarding at seg.from, next station
    /// `nextStation` when known) can carry. Empty = no data
    /// resolves for this direction (unknown state).
    func segDirCandidates(_ seg: RouteSegment, nextStation: String?) -> [TimetableDir] {
        guard !seg.virtual, let line = data.lines[seg.line] else { return [] }
        // Boarding at a closed / deferred station gets no
        // timetable entry (routes there are already
        // dropped; custom routes must not resurrect one).
        // Passing through mid-segment is unaffected.
        if timetableHiddenReason(station: seg.from,
                                 lineKey: seg.line) != nil {
            return []
        }
        let sts = line.stations
        if let branch = branchTimetable(seg.line) {
            // Orientation inside the branch station list; the
            // junction edge can leave the list (10B 龙柏新村→
            // 龙溪路）, where the end the segment exits/enters
            // pins the orientation.
            let fi = sts.firstIndex(of: seg.from)
            let ti = sts.firstIndex(of: seg.to)
            let forward: Bool?
            if let fi = fi, let ti = ti, fi != ti {
                forward = ti > fi
            } else if let fi = fi {
                forward = fi == sts.count - 1 ? true : (fi == 0 ? false : nil)
            } else if let ti = ti {
                forward = ti == 0 ? true : (ti == sts.count - 1 ? false : nil)
            } else {
                forward = nil
            }
            guard let fwd = forward else { return [] }
            let dir = fwd ? branch.forwardDir : branch.backwardDir
            return dirsFor(station: seg.from, line: branch.ttKey)
                .filter { $0.dir == dir && ($0.first != nil || $0.last != nil) }
        }
        if isLoopLineKey(seg.line) {
            let ring = nextStation.flatMap { loopRing(seg.line, seg.from, $0) }
                ?? segRingDirection(seg, line)
            guard let ring = ring else { return [] }
            return dirsFor(station: seg.from, line: seg.line)
                .filter { $0.dir == ring && ($0.first != nil || $0.last != nil) }
        }
        guard let fi = sts.firstIndex(of: seg.from) else { return [] }
        // Travel side from seg.to, or from the adjacent next
        // station when seg.to sits off this line's list
        // (through segment into a branch).
        let ti = sts.firstIndex(of: seg.to)
            ?? nextStation.flatMap { sts.firstIndex(of: $0) }
        guard let ti = ti, ti != fi else { return [] }
        // dirsFor, not the raw table: a station with no
        // timetable row at all （澳门中间站 etc.) gets the
        // same synthesised estimated terminus directions
        // the station page shows, instead of reading as
        // unknown all day and failing Notes/via with
        // 不在运营时间 during operating hours. A line
        // with no anchor anywhere （京雄快线） still
        // synthesises nil/nil and stays unknown.
        let dirs = dirsFor(station: seg.from, line: seg.line)
        let sameSide = dirs.filter { d in
            guard d.first != nil || d.last != nil,
                  let di = sts.firstIndex(of: d.dir) else { return false }
            return ti > fi ? di > fi : di < fi
        }
        if !sameSide.isEmpty { return sameSide }
        // Terminus off the station list (through/branch
        // terminus: 房山线往燕山， 杭州3号线往吴山前村，
        // 苏州3号线往花桥， 上海市域机场线往浦东1号2号航站楼）:
        // when every in-list entry points the other way and
        // exactly one external entry remains, elimination —
        // not row order — identifies it. Two or more external
        // entries stay unknown rather than guessed.
        let external = dirs.filter {
            ($0.first != nil || $0.last != nil)
                && $0.dir != seg.from && !sts.contains($0.dir)
        }
        return external.count == 1 ? external : []
    }

    /// The single direction entry anchoring `seg`: the
    /// candidate whose terminus is seg.to, else the nearest
    /// terminus at-or-beyond seg.to, else the first candidate
    /// (shared-section entries all serve the ridden stretch).
    func segDirEntry(_ seg: RouteSegment, nextStation: String?) -> TimetableDir? {
        let cands = segDirCandidates(seg, nextStation: nextStation)
        guard !cands.isEmpty else { return nil }
        if let exact = cands.first(where: { $0.dir == seg.to }) { return exact }
        if let line = data.lines[seg.line] {
            let sts = line.stations
            if let fi = sts.firstIndex(of: seg.from),
               let ti = sts.firstIndex(of: seg.to), fi != ti {
                let beyond = cands.compactMap { d -> (TimetableDir, Int)? in
                    guard let di = sts.firstIndex(of: d.dir) else { return nil }
                    return (ti > fi ? di >= ti : di <= ti) ? (d, abs(di - ti)) : nil
                }
                if let best = beyond.min(by: { $0.1 < $1.1 }) { return best.0 }
            }
        }
        return cands[0]
    }

    /// First/last window of one direction entry in
    /// service-day minutes (04:00 rule; short-turn last
    /// extends it only when the short working reaches
    /// seg.to). Nil when either end is missing.
    func dirWindow(_ d: TimetableDir, seg: RouteSegment) -> (first: Int, last: Int)? {
        guard let f0 = toMin(d.first), let l0 = toMin(d.last) else { return nil }
        func svc(_ m: Int) -> Int { m < 240 ? m + 1440 : m }
        let f = svc(f0)
        var l = svc(l0)
        if l < f { l += 1440 }
        if let sd = d.shortDir, let sl0 = toMin(d.shortLast),
           let line = data.lines[seg.line], !isLoopLineKey(seg.line),
           branchTimetable(seg.line) == nil {
            let sts = line.stations
            if let fi = sts.firstIndex(of: seg.from),
               let ti = sts.firstIndex(of: seg.to),
               let si = sts.firstIndex(of: sd),
               ti > fi ? si >= ti : si <= ti {
                var sl = svc(sl0)
                if sl < f { sl += 1440 }
                l = max(l, sl)
            }
        }
        return (f, l)
    }

    /// Service state of `seg` boarded at service-day minute
    /// `atSvc` (04:00 rule: 03:00 is 1620, the previous
    /// service day's small hours).
    func segService(_ seg: RouteSegment, atSvc: Double,
                    nextStation: String? = nil) -> SegService {
        // effectiveDir, not the raw entry: it fills a
        // one-sided first/last by the same labelled
        // estimation the station page / next trains use
        // （兰州五里铺 2号线只有末班、白天曾全天 unknown),
        // and applies Shanghai's Fri/Sat extended last
        // (lastExt) — without it the gate closed ~1.5 h
        // early on Fri/Sat nights （莘庄往富锦路标准末班
        // 22:32、延时末班 00:00, 23:00 仍报不在运营）.
        // The boarding date is rebuilt on the search
        // base's service day so a chosen future Friday
        // (and a post-midnight leg of a Friday service
        // day) judges by that day, not by today.
        let boardDate = dateFromSvcMin(Int(atSvc),
                                       serviceDayOf: departBase())
        let windows = segDirCandidates(seg, nextStation: nextStation)
            .map { effectiveDir($0, line: timetableLineKey(seg.line),
                                station: seg.from, now: boardDate) }
            .compactMap { dirWindow($0, seg: seg) }
        guard let firstMin = windows.map({ $0.first }).min(),
              let lastMin = windows.map({ $0.last }).max() else {
            return SegService(state: .unknown)
        }
        var out = SegService(state: .unknown, firstMin: firstMin, lastMin: lastMin)
        if windows.contains(where: { Double($0.first) <= atSvc && atSvc <= Double($0.last) }) {
            out.state = .rideable
            return out
        }
        // A later first train today (shared-section windows
        // can gap) is a wait, not a missed last train.
        if let next = windows.map({ $0.first }).filter({ Double($0) > atSvc }).min() {
            out.state = .beforeFirst
            out.nextMin = next
            return out
        }
        // Past the last train but before opening clock time:
        // the next train is today's first (03:00 search) —
        // 未到首班 with that time, not 已过末班. After an
        // evening last train (23:59) it stays 已过末班， with
        // the next first train still named.
        let clock = Int(atSvc) % 1440
        if clock < firstMin % 1440 {
            out.state = .beforeFirst
            out.nextMin = firstMin + 1440
        } else {
            out.state = .afterLast
            out.nextMin = firstMin + 1440
        }
        return out
    }

    /// Clock-minute wrapper kept for existing callers:
    /// rideable only — unknown and not-yet/over all read as
    /// not operating here; callers that must tell them apart
    /// use segService / routeServiceRank.
    func segOperatingAt(_ seg: RouteSegment, _ tMin: Int,
                        nextStation: String? = nil) -> Bool {
        let svc = tMin < 240 ? tMin + 1440 : tMin
        return segService(seg, atSvc: Double(svc),
                          nextStation: nextStation).state == .rideable
    }

    func routeOperable(_ r: RouteOption) -> Bool {
        if r.segments.isEmpty || r.depart.isEmpty { return false }
        guard let dep = toMin(r.depart) else { return false }
        // Same walk as routeTiming (the Transfer gate's
        //口径）: the adjacent next station is passed so
        // a half-loop ride （西直门→北京站 2号线 9 站）
        // resolves its ring instead of reading unknown,
        // and a through-running segment adds no 5-minute
        // transfer wait that could push its boarding
        // past the last train. Notes/via filter on this,
        // so any divergence showed there as 不在运营时间
        // while the Transfer page showed the route fine.
        var elapsed = 0
        var stIdx = 0
        for (k, seg) in r.segments.enumerated() {
            if seg.virtual {
                elapsed += walkMinutesAt(r, k)
                stIdx += 1
                continue
            }
            let nextStation = stIdx + 1 < r.stations.count
                ? r.stations[stIdx + 1] : nil
            stIdx += seg.stops
            if k > 0, !r.segments[k - 1].virtual, !seg.through {
                elapsed += 5
            }
            if !segOperatingAt(seg, (dep + elapsed) % 1440,
                               nextStation: nextStation) { return false }
            elapsed += segRideMinutes(seg)
        }
        return true
    }

    /// Canonical route timing (B04/N01, mirror of web
    /// routeServiceInfo — one algorithm both sides):
    /// total = in-transit model minutes (r.minutes) + waiting
    /// for a not-yet-started leg's first train. Normal
    /// headway waiting is NOT added (the model minutes are
    /// the 在途 figure everywhere), so 北京南站→国贸 05:10
    /// reads 4转1 = 27 (rideable, wait 0) and the 14号线
    /// option = 等候17 + 在途23 = 40 in list, detail and
    /// every sort key. Leg states are simulated on the
    /// model clock (stops*2, +5 per transfer, virtual-walk
    /// minutes, wait inserted before a beforeFirst leg) —
    /// the same walk routeOperable uses. Anchored trains
    /// remain the detail timeline's per-train truth; they
    /// no longer define a second, different duration.
    struct RouteTimingLeg {
        var segIndex: Int
        var state: SegServiceState
        var nextMin: Int? = nil    // first/next departure (service-day)
        var lastMin: Int? = nil
        var boardSvc: Int = 0      // model boarding minute (after any wait)
        var waitMin: Int = 0
    }

    struct RouteTiming {
        var rank: Int = 2          // 0 rideable 1 wait 2 unknown 3 afterLast
        var waitMin: Int = 0
        var rideMin: Int = 0       // 在途 (model minutes)
        var totalMin: Int = 0      // wait + ride
        var baseSvc: Int = 0       // search base (service-day minute)
        var arriveSvc: Int { baseSvc + totalMin }
        var legs: [RouteTimingLeg] = []
    }

    func routeTiming(_ r: RouteOption) -> RouteTiming {
        var out = RouteTiming(rideMin: r.minutes, totalMin: r.minutes)
        let baseSvc = Int(svcContext(for: departBase()).svcMin)
        out.baseSvc = baseSvc
        guard !r.segments.isEmpty else { return out }
        var elapsed = 0
        var stIdx = 0
        var rank = 0
        for (k, seg) in r.segments.enumerated() {
            if seg.virtual {
                elapsed += walkMinutesAt(r, k)
                stIdx += 1
                continue
            }
            let nextStation = stIdx + 1 < r.stations.count
                ? r.stations[stIdx + 1] : nil
            stIdx += seg.stops
            if k > 0, !r.segments[k - 1].virtual, !seg.through {
                elapsed += 5
            }
            var board = baseSvc + elapsed
            let svc = segService(seg, atSvc: Double(board),
                                 nextStation: nextStation)
            var wait = 0
            if svc.state == .beforeFirst, let next = svc.nextMin,
               next - board <= 720 {
                wait = max(0, next - board)
                elapsed += wait
                board = next
            }
            out.legs.append(RouteTimingLeg(
                segIndex: k, state: svc.state, nextMin: svc.nextMin,
                lastMin: svc.lastMin, boardSvc: board, waitMin: wait))
            out.waitMin += wait
            let v: Int
            switch svc.state {
            case .rideable: v = 0
            case .beforeFirst: v = 1
            case .unknown: v = 2
            case .afterLast: v = 3
            }
            rank = max(rank, v)
            elapsed += segRideMinutes(seg)
        }
        // Walk-only (same-station out-of-gate): no train to
        // wait for — rideable now, never 时刻待确认.
        out.rank = out.legs.isEmpty
            ? (r.segments.allSatisfy { $0.virtual } ? 0 : 2) : rank
        out.totalMin = out.rideMin + out.waitMin
        return out
    }

    /// Route-level service rank for sorting/badges (B04):
    /// 0 rideable now, 1 wait-for-first (arrival includes
    /// the wait), 2 unknown （时刻待确认）, 3 after last.
    /// The worst leg decides.
    func routeServiceRank(_ r: RouteOption) -> Int {
        routeTiming(r).rank
    }

    /// 等候X分钟 · 在途Y分钟 breakdown for detail (and the
    /// card when waiting); "" when there is no wait to
    /// explain — the total alone is unambiguous then.
    /// B96 预估耗时区间 (user 2026-12-18): 最少 = 刚好
    /// 赶上车 (ride minutes incl. dwell at every stop —
    /// Beijing from official timetable edge times, other
    /// cities distance/stop estimates), 最多 = 前车刚走,
    /// wait one headway at the boarding station + ride.
    /// Headway from the Beijing full timetable around the
    /// search base where available; elsewhere the assumed
    /// 6-minute grid the app already labels 预估.
    func routeDurationRange(_ r: RouteOption) -> (Int, Int)? {
        let tm = routeTiming(r)
        guard tm.rank <= 1, tm.rideMin > 0 else { return nil }
        var headway = 6
        // 26C35 Shenyang Line 1 大小交路： the just-missed
        // wait follows the section ridden — east of
        // 东大营街 (or crossing it) only big-routing trains
        // run, so the wait doubles (peaks 6/8, else the
        // estimated model doubled; still 预估).
        if city == "sy",
           let seg = r.segments.first(where: { !$0.virtual }),
           seg.line == "1",
           let entry = segDirEntry(seg, nextStation: nil) {
            let weekend = svcContext(for: departBase()).weekend
            let hw = estimatedHeadway(line: seg.line,
                                      station: seg.from,
                                      dir: entry.dir,
                                      weekend: weekend,
                                      destination: seg.to)
            headway = max(1, Int(hw(Double(tm.baseSvc)).rounded()))
        }
        if city == "bj",
           let seg = r.segments.first(where: { !$0.virtual }),
           let dirs = data.fullTimetable[seg.from]?[seg.line] {
            let ctx = svcContext(for: departBase(), line: seg.line)
            var best: Int? = nil
            for ft in dirs.values {
                let deps = (ctx.holiday && !ft.holiday.isEmpty
                    ? ft.holiday
                    : (ctx.weekend ? ft.weekend : ft.weekday))
                    .map { $0 < 240 ? $0 + 1440 : $0 }
                    .sorted()
                for i in deps.indices where deps[i] >= tm.baseSvc {
                    if i + 1 < deps.count {
                        let gap = deps[i + 1] - deps[i]
                        if gap >= 1, gap <= 30 {
                            best = min(best ?? gap, gap)
                        }
                    }
                    break
                }
            }
            if let best { headway = best }
        }
        return (tm.rideMin, tm.rideMin + headway)
    }

    func routeDurationRangeText(_ r: RouteOption) -> String {
        guard let range = routeDurationRange(r) else { return "" }
        return li(["预估耗时约{a}–{b}分钟（刚好赶上–刚错过一班，含停站）",
                   "預估耗時約{a}–{b}分鐘（剛好趕上–剛錯過一班，含停站）",
                   "Estimated {a}–{b} min (just catch it – just miss it, incl. stops)"])
            .replacingOccurrences(of: "{a}", with: String(range.0))
            .replacingOccurrences(of: "{b}", with: String(range.1))
    }

    func routeTimingBreakdownText(_ r: RouteOption) -> String {
        let tm = routeTiming(r)
        guard tm.waitMin > 0, tm.rank <= 1 else { return "" }
        // Pure-22 ride time is second-precise （梯形表）;
        // wait stays minute-precise (timetable clocks).
        if let s = routeRideSeconds(r) {
            return li(["等候{w}分钟 · 在途{n}",
                       "等候{w}分鐘 · 在途{n}",
                       "Wait {w} min · ride {n}"])
                .replacingOccurrences(of: "{w}", with: String(tm.waitMin))
                .replacingOccurrences(of: "{n}", with: fmtRideSeconds(s))
        }
        return li(["等候{w}分钟 · 在途{n}分钟",
                   "等候{w}分鐘 · 在途{n}分鐘",
                   "Wait {w} min · ride {n} min"])
            .replacingOccurrences(of: "{w}", with: String(tm.waitMin))
            .replacingOccurrences(of: "{n}", with: String(tm.rideMin))
    }

    /// Per-leg reason text (B05): 未到首班 / 已过末班 /
    /// 时刻待确认， with the next train time when data
    /// carries one. "" for a rideable leg.
    func legReasonText(_ leg: AnchoredLeg, seg: RouteSegment, isFirst: Bool) -> String {
        let line = lineNameByKey(seg.line)
        let st = stNameStr(seg.from)
        switch leg.state {
        case .rideable:
            return ""
        case .beforeFirst:
            let t = leg.nextTrainMin.map { fmtSvcMin($0) } ?? ""
            if isFirst { return t.isEmpty ? li(["未到首班", "未到首班", "Before first train"])
                                          : self.t("tr.op.notyet", ["t": t]) }
            return li(["{line}在{st}未到首班 · 首班 {t}",
                       "{line}在{st}未到首班 · 首班 {t}",
                       "{line} at {st}: before first train · first {t}"])
                .replacingOccurrences(of: "{line}", with: line)
                .replacingOccurrences(of: "{st}", with: st)
                .replacingOccurrences(of: "{t}", with: t)
        case .afterLast:
            var s = isFirst ? self.t("tr.op.over")
                : self.t("tr.op.segOver", [
                    "line": line, "st": st,
                    "t": leg.lastTrainMin.map { fmtSvcMin($0) } ?? "",
                ])
            if let n = leg.nextTrainMin {
                s += li([" · 下一班 {t}", " · 下一班 {t}", " · next {t}"])
                    .replacingOccurrences(of: "{t}", with: fmtSvcMin(n))
            }
            return s
        case .unknown:
            return li(["{line}在{st}时刻待确认",
                       "{line}在{st}時刻待確認",
                       "{line} at {st}: timetable to be confirmed"])
                .replacingOccurrences(of: "{line}", with: line)
                .replacingOccurrences(of: "{st}", with: st)
        }
    }

    /// Card/detail time slot for a route with no definite
    /// anchored arrival (unknown or after-last): a label,
    /// never a fabricated clock time (B03).
    func unknownTimeText() -> String {
        li(["时刻待确认", "時刻待確認", "Timetable to be confirmed"])
    }

    func approxMinutesText(_ n: Int) -> String {
        li(["约{n}分钟", "約{n}分鐘", "approx. {n} min"])
            .replacingOccurrences(of: "{n}", with: String(n))
    }

    /// First non-rideable leg's reason (card/detail warning).
    /// Unknown legs warn too (B03) instead of passing silent.
    func routeOpWarning(_ r: RouteOption) -> String {
        if r.segments.isEmpty || r.depart.isEmpty { return "" }
        let legs = anchoredLegs(route: r, anchor: .depart(departBase()))
        for (i, leg) in legs.enumerated() where leg.state != .rideable {
            guard r.segments.indices.contains(leg.segIndex) else { continue }
            return legReasonText(leg, seg: r.segments[leg.segIndex], isFirst: i == 0)
        }
        return ""
    }

    /// Pre-search gate: block only when every candidate is
    /// KNOWN not rideable at the departure time (before
    /// first / after last). An unknown route still shows as
    /// a线路参考 with 时刻待确认 (B03), so it never blocks.
    func noOperableRoute(_ list: [RouteOption]) -> Bool {
        !list.isEmpty && list.allSatisfy {
            let rank = routeServiceRank($0)
            return rank == 1 || rank == 3
        }
    }

    // Strict names kept for existing callers; the unified
    // resolver above is the strict logic now (loop/branch
    // directions included), so these are plain aliases.
    func segOperatingStrict(_ seg: RouteSegment, _ tMin: Int) -> Bool {
        segOperatingAt(seg, tMin)
    }

    func routeOperableStrict(_ r: RouteOption) -> Bool {
        routeOperable(r)
    }

    func noOperableRouteStrict(_ list: [RouteOption]) -> Bool {
        noOperableRoute(list)
    }

    /// 内环/外环 for riding `seg` on a loop line, by actual
    /// travel direction: the segment's stop count pins the
    /// arc exactly (crossing the array seam included);
    /// without it the shorter arc wins. Nil only for an
    /// exact half-loop ride or an unlisted loop orientation.
    func segRingDirection(_ seg: RouteSegment, _ line: TransferLine) -> String? {
        guard let forwardInner = Self.ringForwardIsInner[city]?[seg.line]
        else { return nil }
        let sts = line.stations, n = sts.count
        guard n > 1, let fi = sts.firstIndex(of: seg.from),
              let ti = sts.firstIndex(of: seg.to), fi != ti else { return nil }
        func ring(forward: Bool) -> String {
            forward == forwardInner ? "内环" : "外环"
        }
        if seg.stops > 0 {
            let fwdHit = (fi + seg.stops) % n == ti
            let bwdHit = (fi - seg.stops % n + n) % n == ti
            if fwdHit && bwdHit { return nil }
            if fwdHit { return ring(forward: true) }
            if bwdHit { return ring(forward: false) }
        }
        let fwd = (ti - fi + n) % n, bwd = (fi - ti + n) % n
        if fwd == bwd { return nil }
        return ring(forward: fwd < bwd)
    }

    /// First/last train at `from` riding towards `to`, via
    /// the shared resolver. No entry resolves → "" — the
    /// old first-row fallback （环线反向也取首行） is gone.
    func firstLastAt(from: String, line: String, to: String, mode: String) -> String {
        if timetableHiddenReason(station: from,
                                 lineKey: line) != nil {
            return ""
        }
        let seg = RouteSegment(line: line, name: "", color: "", text: "",
                               from: from, to: to, stops: 0, virtual: false)
        guard let entry = segDirEntry(seg, nextStation: nil) else { return "" }
        if mode == "first" { return entry.first ?? "" }
        var last = entry.last ?? ""
        // Short-turn last counts when it reaches `to`
        // （红庙→燕郊 23:00, not the 22:10 full last).
        if let sd = entry.shortDir, let sl = entry.shortLast,
           let l = data.lines[line], !isLoopLineKey(line),
           branchTimetable(line) == nil,
           let fi = l.stations.firstIndex(of: from),
           let ti = l.stations.firstIndex(of: to),
           let si = l.stations.firstIndex(of: sd),
           ti > fi ? si >= ti : si <= ti, sl > last {
            last = sl
        }
        return last
    }

    // MARK: Trip math

    // Auto-advance trip model (user 2026-12-09: 不再靠手动点击，
    // 按时间表估算切换；换乘时乘坐下一条线路后先手动点击确认
    // 上车，之后再自动切换). Within one boarding unit — a ride
    // segment plus any cross-line through continuations on the
    // same train — the next station / remaining stops / remaining
    // minutes advance on their own from the boarding moment at
    // the route model's 2 min per stop (the same estimate the
    // anchored legs use: arrive = depart + stops * 2). When the
    // unit ends at a transfer the trip PAUSES in
    // awaitingBoarding: nothing advances (card or island) until
    // the rider taps 确认上车 after boarding the next line, which
    // re-anchors that unit's clock at the tap. Remaining minutes
    // = this unit's remaining ride time + 5 min per later
    // transfer + virtual-walk minutes, ticking down with the
    // clock; while awaiting, the unknown wait is not counted.

    /// Station index where segment `segIndex` starts (a virtual
    /// walking segment spans one station step).
    func tripSegStartIndex(_ r: RouteOption, _ segIndex: Int) -> Int {
        var acc = 0
        for i in 0..<min(segIndex, r.segments.count) {
            acc += r.segments[i].virtual ? 1 : r.segments[i].stops
        }
        return acc
    }

    /// First ride segment at or after `from`, skipping virtual
    /// walking segments; nil when the ride is over.
    func tripNextRideSeg(_ r: RouteOption, from: Int) -> Int? {
        var i = from
        while i < r.segments.count {
            if !r.segments[i].virtual { return i }
            i += 1
        }
        return nil
    }

    /// Segment indices of the boarding unit starting at ride
    /// segment `segIndex`: itself plus following through
    /// continuations (same train, no transfer, no confirm).
    func tripUnitSegs(_ r: RouteOption, _ segIndex: Int) -> [Int] {
        var unit = [segIndex]
        var i = segIndex + 1
        while i < r.segments.count, !r.segments[i].virtual, r.segments[i].through {
            unit.append(i)
            i += 1
        }
        return unit
    }

    /// Estimated minutes from the start of boarding unit
    /// `segIndex` to the destination: ride time (2 min/stop),
    /// 5 min per later transfer, virtual-walk minutes.
    func tripRemainMinutesFromUnit(_ r: RouteOption, _ segIndex: Int) -> Int {
        var total = 0
        var i = segIndex
        var firstUnit = true
        while let ride = tripNextRideSeg(r, from: i) {
            if !firstUnit { total += 5 }
            // Virtual walk(s) before this ride segment.
            for v in i..<ride { total += walkMinutesAt(r, v) }
            for u in tripUnitSegs(r, ride) { total += segRideMinutes(r.segments[u]) }
            i = (tripUnitSegs(r, ride).last ?? ride) + 1
            firstUnit = false
        }
        return total
    }

    struct TripProgress {
        var next: String
        var remaining: Int
        var etaMs: Double
        var cur: Int
        var done: Bool
        var awaitingBoarding: Bool = false
        var segIndex: Int = -1   // current / pending ride segment
        var remainMin: Int = 0
    }

    func tripProgress(route: RouteOption?, segIndex: Int, segStartMs: Double,
                      awaitingBoarding: Bool, nowMs: Double) -> TripProgress {
        guard let r = route, !r.stations.isEmpty,
              let ride = tripNextRideSeg(r, from: max(0, segIndex)) else {
            return TripProgress(next: "", remaining: 0, etaMs: nowMs, cur: -1, done: true)
        }
        let total = r.stations.count - 1
        let startIdx = tripSegStartIndex(r, ride)
        if awaitingBoarding {
            // Paused at the transfer station (before any virtual
            // walk into the pending segment) until 确认上车.
            let cur = (ride > 0 && r.segments[ride - 1].virtual)
                ? max(0, startIdx - 1) : startIdx
            let remainMin = tripRemainMinutesFromUnit(r, (ride > 0 && r.segments[ride - 1].virtual) ? ride - 1 : ride)
            return TripProgress(next: cur < total ? stNameStr(r.stations[cur + 1]) : "",
                                remaining: total - cur,
                                etaMs: nowMs + Double(remainMin) * 60000,
                                cur: cur, done: false,
                                awaitingBoarding: true, segIndex: ride,
                                remainMin: remainMin)
        }
        let unit = tripUnitSegs(r, ride)
        let unitStops = unit.reduce(0) { $0 + r.segments[$1].stops }
        let elapsedMin = max(0, (nowMs - segStartMs) / 60000)
        let advanced = Int(elapsedMin / 2)
        if advanced < unitStops {
            let cur = min(startIdx + advanced, total)
            let remainMin = max(0, Int((Double(tripRemainMinutesFromUnit(r, ride)) - elapsedMin).rounded(.up)))
            return TripProgress(next: cur < total ? stNameStr(r.stations[cur + 1]) : "",
                                remaining: total - cur,
                                etaMs: nowMs + Double(remainMin) * 60000,
                                cur: cur, done: false,
                                awaitingBoarding: false, segIndex: ride,
                                remainMin: remainMin)
        }
        // Unit finished: arrived, or pause for the transfer.
        let endIdx = min(startIdx + unitStops, total)
        let afterUnit = (unit.last ?? ride) + 1
        guard let nextRide = tripNextRideSeg(r, from: afterUnit) else {
            return TripProgress(next: "", remaining: 0, etaMs: nowMs,
                                cur: endIdx, done: true,
                                awaitingBoarding: false, segIndex: ride,
                                remainMin: 0)
        }
        let remainMin = tripRemainMinutesFromUnit(r, afterUnit)
        return TripProgress(next: endIdx < total ? stNameStr(r.stations[endIdx + 1]) : "",
                            remaining: total - endIdx,
                            etaMs: nowMs + Double(remainMin) * 60000,
                            cur: endIdx, done: false,
                            awaitingBoarding: true, segIndex: nextRide,
                            remainMin: remainMin)
    }

    func tripSegForStation(_ r: RouteOption, _ stationIdx: Int) -> Int {
        if r.segments.isEmpty { return -1 }
        var acc = 0
        for i in 0..<r.segments.count {
            let span = r.segments[i].virtual ? 1 : r.segments[i].stops
            if stationIdx < acc + span { return i }
            acc += span
        }
        return r.segments.count - 1
    }

    func tripRiddenSeg(_ r: RouteOption?, _ stationIdx: Int) -> RouteSegment? {
        guard let r = r else { return nil }
        let i = tripSegForStation(r, stationIdx)
        if i < 0 { return nil }
        let segs = r.segments
        if !segs[i].virtual { return segs[i] }
        for j in (i + 1)..<segs.count where !segs[j].virtual { return segs[j] }
        for k in stride(from: i - 1, through: 0, by: -1) where !segs[k].virtual { return segs[k] }
        return segs[i]
    }

    func tripThemeHex(_ seg: RouteSegment?, route: RouteOption?) -> String {
        if let seg = seg, !seg.color.isEmpty { return seg.color }
        if let r = route {
            for s in r.segments where !s.virtual && !s.color.isEmpty { return s.color }
        }
        let m = ["bj": "003380", "sy": "D4B686", "sh": "E60012",
                 "hb": "C00030", "dl": "0D579A", "jh": "D8273D"]
        return m[city] ?? "003380"
    }

    struct TripInfo {
        var next: String?
        var current: String
        var remainStops: Int
        var remainMin: Int
        var arrived: Bool
        var awaitingBoarding: Bool = false
        var nextLineName: String = ""   // pending line while awaiting
        var segIndex: Int = -1          // current / pending ride segment
    }

    /// Static info at a station index (arrived card after the
    /// trip auto-ends; the live card uses tripProgress).
    func tripInfo(route: RouteOption, pageTripIdx: Int) -> TripInfo {
        let idx = min(max(0, pageTripIdx), max(0, route.stations.count - 1))
        let total = route.stations.count - 1
        let arrived = idx >= total
        return TripInfo(next: arrived ? nil : route.stations[idx + 1],
                        current: route.stations[idx],
                        remainStops: total - idx,
                        remainMin: 0,
                        arrived: arrived)
    }

    // MARK: Next-train estimate (route-detail trip card)

    /// One direction's next departure at a station, estimated the
    /// same way as the timetable page (template.html nextTrains)
    /// and AppIntents nextTrainAnswer: the bundled timetable only
    /// carries first/last times, so in-service departures sit on
    /// a grid anchored at the first train with an assumed
    /// 6-minute headway and are labelled 预估； when the next grid
    /// slot would pass the last train the real last-train time is
    /// used instead (isLast, no estimate label). Service-day rule
    /// matches the web: after midnight the previous day's service
    /// still counts until the last train.
    struct NextTrainEstimate {
        enum Kind { case beforeFirst, running, afterLast }
        var kind: Kind
        var time: String   // "HH:mm" (first / next / last train)
        var mins: Int      // minutes until `time` (0 = arriving now)
        var isLast: Bool   // running && `time` is the real last train
        var isFirst: Bool = false   // `time` is the first train (beforeFirst, or running on it)
        var isEstimate: Bool = true   // false = real full-table time (Beijing)
        var isShort: Bool = false     // 区间车 (full-table data only)
        var terminus: String? = nil   // 区间车终点站 (when known)
        var direction: String = ""     // 方向终点站 (开往XX)
    }

    /// Pick the timetable direction entry for riding `seg` from
    /// `station` towards `nextStation`, via the shared
    /// resolver (loop ring / branch map / travel-side /
    /// external-terminus elimination). Returns nil when the
    /// station/line/direction has no usable data: never guess.
    func nextTrainEstimate(station: String, seg: RouteSegment,
                           nextStation: String?, now: Date = Date()) -> NextTrainEstimate? {
        guard !seg.virtual else { return nil }
        if timetableHiddenReason(station: station,
                                 lineKey: seg.line) != nil {
            return nil
        }
        var boardSeg = seg
        boardSeg.from = station
        guard let entry0 = segDirEntry(boardSeg, nextStation: nextStation)
        else { return nil }
        let ttKey = timetableLineKey(seg.line)
        // Fri/Sat extended last where one applies (Shanghai
        // lastExt) — the grid below must not stop at the
        // standard last on extended-operation nights.
        let d = effectiveDir(entry0, line: ttKey, station: station, now: now)
        // Beijing directions with a harvested full-day table
        // answer from real departures (no 预估 label, 区间车
        // flagged); the grid estimate below remains the
        // fallback for everything else.
        if let fn = fullNext(station: station, line: ttKey, dir: d.dir, now: now) {
            switch fn.kind {
            case .before:
                return NextTrainEstimate(kind: .beforeFirst, time: fn.first,
                                         mins: fn.mins, isLast: false,
                                         isFirst: true,
                                         isEstimate: fn.estimated,
                                         direction: d.dir)
            case .over:
                return NextTrainEstimate(kind: .afterLast, time: fn.last,
                                         mins: 0, isLast: true,
                                         isEstimate: fn.estimated,
                                         direction: d.dir)
            case .run:
                guard let dep = fn.deps.first else { return nil }
                return NextTrainEstimate(kind: .running, time: dep.time,
                                         mins: dep.mins, isLast: dep.isLast,
                                         isFirst: dep.isFirst,
                                         isEstimate: fn.estimated,
                                         isShort: dep.isShort,
                                         terminus: dep.terminus, direction: d.dir)
            }
        }
        guard let f = toMin(d.first), let l = toMin(d.last) else { return nil }
        // Shanghai directions use the official period headways
        // (sh-headway.json); elsewhere the assumed 6-minute grid.
        let hwAt = shHeadwayContext(line: ttKey, station: station,
                                    dir: d.dir, now: now)
        let headway = 6.0   // assumed minutes between trains (no data)
        let cal = Calendar.current
        let nowM = Double(cal.component(.hour, from: now) * 60
                          + cal.component(.minute, from: now))
                   + Double(cal.component(.second, from: now)) / 60
        let last = l < f ? l + 1440 : l
        var svc = nowM
        if svc < Double(f), svc + 1440 <= Double(last) { svc += 1440 }
        func fmt(_ m: Double) -> String {
            let v = ((Int(m.rounded()) % 1440) + 1440) % 1440
            return String(format: "%02d:%02d", v / 60, v % 60)
        }
        if svc < Double(f) {
            return NextTrainEstimate(kind: .beforeFirst, time: fmt(Double(f)),
                                     mins: Int((Double(f) - svc).rounded(.up)),
                                     isLast: false, isFirst: true, direction: d.dir)
        }
        if svc > Double(last) {
            return NextTrainEstimate(kind: .afterLast, time: fmt(Double(last)),
                                     mins: 0, isLast: true, direction: d.dir)
        }
        // Walk from the first train by the headway in force at
        // each departure (constant 6 without headway data --
        // identical to the old grid).
        var t = Double(f)
        var steps = 0
        while t < svc && steps < 4000 {
            t += max(0.5, hwAt?(t) ?? headway); steps += 1
        }
        var isLast = false
        if t >= Double(last) { t = Double(last); isLast = true }
        return NextTrainEstimate(kind: .running, time: fmt(t),
                                 mins: max(0, Int((t - svc).rounded(.up))),
                                 isLast: isLast, isFirst: t == Double(f),
                                       direction: d.dir)
    }

    /// Absolute estimated arrival of the next train at `station`
    /// for riding `seg`, for the Live Activity waiting countdown.
    /// Derived from nextTrainEstimate's minute count (rounded up,
    /// so within a minute of the grid time). Nil when there is no
    /// timetable data or the last train has already gone — the
    /// island then shows no countdown rather than a fabricated one.
    func nextTrainDate(station: String, seg: RouteSegment,
                       nextStation: String?, now: Date = Date()) -> Date? {
        guard let est = nextTrainEstimate(station: station, seg: seg,
                                          nextStation: nextStation, now: now),
              est.kind != .afterLast else { return nil }
        return now.addingTimeInterval(Double(max(0, est.mins + DepartureAdjust.minutes)) * 60)
    }

    /// Trip-card line for the estimate above; "" when there is no
    /// timetable data for the station/line/direction.
    func nextTrainText(station: String, seg: RouteSegment,
                       nextStation: String?, now: Date = Date()) -> String {
        guard let est = nextTrainEstimate(station: station, seg: seg,
                                          nextStation: nextStation, now: now) else { return "" }
        // 以{d}为终点 wording; loop next-station / unknown
        // short-route terminus take the .loop direction
        // variant (nextTrainWording).
        let w = { (base: String) -> (key: String, d: String) in
            self.nextTrainWording(base: base, direction: est.direction,
                                  lineKey: seg.line, station: station,
                                  shortTerminus: est.isShort ? est.terminus : nil,
                                  isShort: est.isShort)
        }
        // Departure wording (user 2026-12-19: 官方时刻表
        // 是发车时间）: est.mins already counts to the
        // departure minute, so 约{n}分钟后发车 uses it
        // as-is — no invented dwell/arrival offset, and
        // 即将发车 starts in the departure minute itself.
        // Live Activity countdown / nextTrainDate use the
        // same departure minute.
        let arriveMins = max(0, est.mins + DepartureAdjust.minutes)
        switch est.kind {
        case .beforeFirst:
            if arriveMins == 0 {
                let x = w(est.isEstimate
                          ? "trip.nextTrainSoon"
                          : "trip.nextTrainSoonReal")
                return t(x.key, ["d": x.d])
                    + "（\(t("tt.firstTrain"))）"
            }
            let x = w("trip.nextTrainFirst")
            return t(x.key, ["d": x.d, "n": String(arriveMins)])
        case .afterLast:
            return "\(t("tr.op.over")) · \(t("tt.last")) \(est.time)"
        case .running:
            var s: String
            if arriveMins == 0 {
                // Departure minute: 即将发车 (trip.nextTrainSoon*),
                // never 约 0 分钟后到站 — including when that
                // train is the last one, which keeps its marker.
                // A last train's time is the real last time even
                // on the grid fallback, so it takes the non-预估
                // wording like trip.nextTrainLast did.
                let x = w(est.isEstimate && !est.isLast
                          ? "trip.nextTrainSoon" : "trip.nextTrainSoonReal")
                s = t(x.key, ["d": x.d])
                if est.isLast { s += "（\(t("tr.op.last"))）" }
            } else if !est.isEstimate,
                      let dep0 = toMin(est.time),
                      let cur = fullTrainCurrentStation(
                          station: station, line: timetableLineKey(seg.line),
                          dir: est.direction,
                          depSvcMin: dep0 < 240 ? dep0 + 1440 : dep0,
                          now: now) {
                // Current station inferred from the full
                // timetable chain (user 2026-12-17); wording
                // keeps 约 on both the minutes and the station.
                let x = w("trip.nextTrainAt")
                s = t(x.key,
                      ["d": x.d,
                       "n": String(arriveMins), "y": arrivedStationStr(cur)])
                if est.isLast { s += "（\(t("tr.op.last"))）" }
                if est.isFirst { s += "（\(t("tt.firstTrain"))）" }
            } else if est.isLast {
                let x = w("trip.nextTrainLast")
                s = t(x.key, ["d": x.d, "n": String(arriveMins)])
            } else {
                let x = w(est.isEstimate ? "trip.nextTrain" : "trip.nextTrainReal")
                s = t(x.key,
                      ["d": x.d, "n": String(arriveMins)])
            }
            if est.isShort {
                // Known terminus is already the sentence's
                // 以{d}为终点 — mark 区间车 only, no repeat.
                s += "（\(t("tt.shortRoute"))）"
            }
            // 亦庄T1 next times are estimates only
            // (user 2026-12-17).
            if seg.line == "T1", est.isEstimate {
                s += "（\(t("tt.yizhuangT1Note"))）"
            }
            if DepartureAdjust.minutes != 0 {
                let v = DepartureAdjust.minutes
                s += "（\(t("tt.adjusted", ["n": (v > 0 ? "+" : "") + String(v)]))）"
            }
            return s
        }
    }

    /// 首/末班车标记 (user 2026-12-04): whether the train
    /// boarded on the route's FIRST ride segment is that
    /// direction's first train, and whether the train boarded
    /// on the LAST ride segment is its last train. Boarding
    /// moments follow routeOperable's elapsed walk from the
    /// search base time (virtual walk minutes, +5 transfer,
    /// stops×2 ride); the verdict itself comes from
    /// nextTrainEstimate — Beijing full-table real departures,
    /// other cities the first/last grid. No timetable data for
    /// a segment → false for that end, never guessed.
    func routeFirstLastFlags(_ r: RouteOption) -> (first: Bool, last: Bool) {
        guard !r.segments.isEmpty else { return (false, false) }
        let base = departBase()
        var boardAt: [Int: Date] = [:]
        var boardStIdx: [Int: Int] = [:]
        var elapsed = 0
        var stIdx = 0
        for (k, seg) in r.segments.enumerated() {
            if seg.virtual {
                let w = walkMinutesAt(r, k)
                elapsed += w == 0 ? 5 : w
                stIdx += 1
                continue
            }
            if k > 0, !r.segments[k - 1].virtual { elapsed += 5 }
            boardAt[k] = base.addingTimeInterval(Double(elapsed) * 60)
            boardStIdx[k] = stIdx
            elapsed += segRideMinutes(seg)
            stIdx += seg.stops
        }
        guard let firstK = boardAt.keys.min(), let lastK = boardAt.keys.max() else {
            return (false, false)
        }
        func flag(_ k: Int, first: Bool) -> Bool {
            let seg = r.segments[k]
            guard let at = boardAt[k], let si = boardStIdx[k] else { return false }
            let next = si + 1 < r.stations.count ? r.stations[si + 1] : nil
            guard let est = nextTrainEstimate(station: seg.from, seg: seg,
                                              nextStation: next, now: at) else { return false }
            return first ? est.isFirst : est.isLast
        }
        return (flag(firstK, first: true), flag(lastK, first: false))
    }

    func tripSegIndex(route: RouteOption, pageTripIdx: Int) -> Int {
        var acc = 0
        for i in 0..<route.segments.count {
            let span = route.segments[i].virtual ? 1 : route.segments[i].stops
            if pageTripIdx < acc + span { return i }
            acc += span
        }
        return route.segments.count - 1
    }

    // MARK: Route detail helpers

    func segDirection(_ seg: RouteSegment) -> String {
        if seg.virtual { return "" }
        guard let l = data.lines[seg.line] else { return "" }
        // Loop lines have no chain-end terminus: the ring
        // name is the direction (开往内环/外环）, resolved by
        // actual travel direction. Branch lines carry the
        // main-line direction a through train shows
        // (11B 往迪士尼/花桥）, not the branch list end.
        if isLoopLineKey(seg.line) {
            return segRingDirection(seg, l) ?? ""
        }
        if branchTimetable(seg.line) != nil {
            return segDirEntry(seg, nextStation: nil)?.dir ?? ""
        }
        guard let a = l.stations.firstIndex(of: seg.from),
              let b = l.stations.firstIndex(of: seg.to), a != b else { return "" }
        return b > a ? l.stations[l.stations.count - 1] : l.stations[0]
    }

    func transferAlternatives(_ r: RouteOption, _ i: Int) -> [String] {
        if i <= 0 || i >= r.segments.count { return [] }
        let a = r.segments[i - 1].line, b = r.segments[i].line
        if a.isEmpty || b.isEmpty || a == "VT" || b == "VT" { return [] }
        guard let la = data.lines[a], let lb = data.lines[b] else { return [] }
        let inB = Set(lb.stations)
        let cur = r.segments[i].from
        return la.stations.filter { inB.contains($0) && $0 != cur }
    }

    /// Pure part of the web's applyTransferEdit: returns the merged
    /// route, or nil when either leg fails (web shows tr.editFailed).
    func editedRoute(_ r: RouteOption, at i: Int, alt: String) -> RouteOption? {
        if i <= 0 || i >= r.segments.count { return nil }
        let origin = r.segments[0].from
        let dest = r.segments[r.segments.count - 1].to
        let lineA = r.segments[i - 1].line, lineB = r.segments[i].line
        guard let leg1 = findRoute(fromName: origin, toName: alt, mode: .time,
                                   fromLine: fromLineKey, toLine: lineA),
              let leg2 = findRoute(fromName: alt, toName: dest, mode: .time,
                                   fromLine: lineB, toLine: toLineKey),
              !leg1.segments.isEmpty, !leg2.segments.isEmpty,
              leg1.segments[leg1.segments.count - 1].line == lineA,
              leg2.segments[0].line == lineB else { return nil }
        var merged = RouteOption(
            stops: leg1.stops + leg2.stops,
            transfers: leg1.transfers + leg2.transfers + 1,
            segments: leg1.segments + leg2.segments,
            minutes: leg1.minutes + leg2.minutes + 5,
            stations: leg1.stations + Array(leg2.stations.dropFirst()))
        decorateRoute(&merged, fromName: origin, toName: dest)
        return merged
    }

    // MARK: Fare note text

    func cityMinFare() -> Int {
        (city == "bj" || city == "sh") ? 3 : 2
    }

    // 2026-12-02 (user): fares display as the single computed
    // price — the old ±¥1 range (¥10 -> ¥9–11) is gone.
    // DISPLAY ONLY: the stored point value is untouched, so
    // odFare uniformity and the cheap sort keep using it.
    // Function names kept (fareRangeNum/fareRangeText) so all
    // call sites stay unchanged.
    func fareRangeNum(_ f: Int?) -> String {
        guard let f = f else { return "" }
        return String(f)
    }

    func fareRangeText(_ f: Int?) -> String {
        guard let f = f else { return "" }
        return "¥" + fareRangeNum(f)
    }

    /// C70: half fares can land on .5 (¥5 -> ¥2.5).
    func fareRangeNum(_ f: Double?) -> String {
        guard let f = f else { return "" }
        return f == f.rounded() ? String(Int(f))
            : String(format: "%.1f", f)
    }

    func fareRangeText(_ f: Double?) -> String {
        guard let f = f else { return "" }
        return "¥" + fareRangeNum(f)
    }

    func hasAirportLine(_ r: RouteOption?) -> Bool {
        guard let r = r else { return false }
        return r.segments.contains { $0.line == "AP" || $0.line == "DAX" }
    }

    func hasTramLine(_ r: RouteOption?) -> Bool {
        guard let r = r else { return false }
        return r.segments.contains { $0.line == "XJ" || $0.line == "T1" }
    }

    func hasVirtual(_ r: RouteOption?) -> Bool {
        guard let r = r else { return false }
        if r.segments.contains(where: { $0.virtual }) { return true }
        for i in 1..<r.segments.count where !virtualInfoFor(r, i).isEmpty { return true }
        return false
    }

    func tramLineName(_ r: RouteOption?) -> String {
        guard let r = r else { return "" }
        for seg in r.segments where seg.line == "XJ" || seg.line == "T1" {
            return seg.name.isEmpty ? seg.line : seg.name
        }
        return ""
    }

    func fareAmount(_ r: RouteOption?) -> Int? {
        guard let r = r, r.stations.count >= 2 else {
            return r.flatMap { routeFare($0) }
        }
        return odFare(r.stations[0], r.stations[r.stations.count - 1])
    }

    func fareText(_ r: RouteOption?,
                  displayNum: String? = nil,
                  offPeakNote: Bool = false) -> String {
        // Walk-only transfer: no ride, no fare to quote —
        // never 「票价连续计费」 over an empty ride.
        if let r = r, !r.segments.isEmpty,
           r.segments.allSatisfy({ $0.virtual }) {
            return t("tr.virtualTag")
        }
        let amt = fareAmount(r)
        var reasons: [String] = []
        if hasVirtual(r), city != "bj", city != "sh", city != "nj", city != "wh", city != "hz", city != "tj" {
            reasons.append(t("tr.fare.virtual"))
        }
        if hasAirportLine(r) { reasons.append(t("tr.fare.airport")) }
        if hasTramLine(r), let r = r {
            let tn = tramLineName(r)
            let sp = tramFareSplit(r)
            var tr = t("tr.fare.tramSep", ["line": tn])
            if let sp = sp, sp.metro > 0 {
                tr += "：" + t("tr.fare.split", ["line": tn, "m": String(sp.metro), "t": String(sp.tram)])
            }
            reasons.append(tr)
        }
        let cont = !reasons.isEmpty
            ? t("tr.fare.nocont") + " (" + reasons.joined(separator: ", ") + ")"
            : t("tr.fare.cont")
        guard let amt = amt else { return cont }
        var out = t("tr.fare.est",
                    ["n": displayNum ?? fareRangeNum(amt)])
        if offPeakNote {
            out += " · " + li([
                "低峰5折（一卡通进站，机场线除外；月度累计可叠加，满100元八折/满150元五折/达400元不再打折）",
                "低峰5折（一卡通進站，機場線除外；月度累計可疊加，滿100元八折/滿150元五折/達400元不再打折）",
                "Off-peak half fare (Yikatong entry, airport lines excluded; monthly cumulative discounts may stack)"])
        }
        return out + " · " + cont
    }

    func routeDemoteText(_ r: RouteOption) -> String {
        switch routeDemoteTier(r) {
        case 2: return t("tr.route.deferred")
        case 1: return t("tr.route.airportDetour")
        default: return ""
        }
    }

    func fareWarn(_ r: RouteOption?) -> Bool {
        hasVirtual(r) || hasAirportLine(r) || hasTramLine(r)
    }

    // MARK: Route tab sorting

    func sortedRoutes(_ list: [RouteOption], tab: String) -> [RouteOption] {
        var list = list
        func pinFirst(_ a: RouteOption, _ b: RouteOption) -> Int {
            (b.pinMatch ? 1 : 0) - (a.pinMatch ? 1 : 0)
        }
        // Canonical total duration (B04/N01): in-transit
        // model minutes + first-train waiting, the same
        // figure the card/detail print. The model minutes
        // alone erased the wait and let a not-yet-running
        // route outrank a rideable one.
        // Precompute once: routeTiming reads the clock, so
        // recomputing inside the comparator can give
        // inconsistent keys across comparisons (Swift sort
        // traps on inconsistent comparators) and repeats
        // engine work on every render.
        var effCache: [String: Int] = [:]
        for r in list {
            let k = r.segments.map { $0.line + ":" + $0.from + "-" + $0.to }
                .joined(separator: "|")
            if effCache[k] == nil { effCache[k] = routeTiming(r).totalMin }
        }
        func effMinutes(_ r: RouteOption) -> Int {
            let k = r.segments.map { $0.line + ":" + $0.from + "-" + $0.to }
                .joined(separator: "|")
            return effCache[k] ?? r.minutes
        }
        switch tab {
        case "early":
            list.sort { a, b in
                let p = pinFirst(a, b)
                if p != 0 { return p < 0 }
                let ea = effMinutes(a), eb = effMinutes(b)
                if ea != eb { return ea < eb }
                return a.transfers < b.transfers
            }
        case "fewest":
            list.sort { a, b in
                let p = pinFirst(a, b)
                if p != 0 { return p < 0 }
                if a.stops != b.stops { return a.stops < b.stops }
                if a.transfers != b.transfers { return a.transfers < b.transfers }
                return effMinutes(a) < effMinutes(b)
            }
        case "cheap":
            list.sort { a, b in
                let p = pinFirst(a, b)
                if p != 0 { return p < 0 }
                let fa = a.fare ?? 9999, fb = b.fare ?? 9999
                if fa != fb { return fa < fb }
                return effMinutes(a) < effMinutes(b)
            }
        default:
            var minMin = Int.max
            for r in list { minMin = min(minMin, effMinutes(r)) }
            // Indoor preference （出站换乘 batch): an all-in-
            // station route within 3 min of an out-of-station
            // one ranks first. Expressed as a penalised
            // minutes key (virtual +3.5 min) so the comparator
            // stays transitive.
            // 运河商务区 6⇔22 preference (user 2026-12-26
            // 「22-6优先推荐运河商务区换乘」): −8 min on
            // the same key (x2 scale), mirroring
            // findRoutes' Recommended order.
            func minKey(_ r: RouteOption) -> Int {
                effMinutes(r) * 2 + (r.hasVirtual ? 7 : 0)
                    - (TransferEngine.transfers62AtYunhe(r) ? 16 : 0)
            }
            list.sort { a, b in
                let p = pinFirst(a, b)
                if p != 0 { return p < 0 }
                let ga = Double(effMinutes(a)) <= Double(minMin) * 2 ? 0 : 1
                let gb = Double(effMinutes(b)) <= Double(minMin) * 2 ? 0 : 1
                if ga != gb { return ga < gb }
                if a.transfers != b.transfers { return a.transfers < b.transfers }
                if minKey(a) != minKey(b) { return minKey(a) < minKey(b) }
                if effMinutes(a) != effMinutes(b) { return effMinutes(a) < effMinutes(b) }
                return a.stops < b.stops
            }
        }
        // Service-state grouping first (B04), stable
        // partition applied to every tab: rideable routes,
        // then wait-for-first, then 时刻待确认， then
        // after-last. A not-yet-running route can no longer
        // take the recommended slot (or, via findRoutes'
        // badge pass, the 早 badge) from a rideable one.
        // 「避开出站换乘」 demotes within each group only.
        // Routes are demoted, never deleted.
        // Demotion tier (deferred stop / airport detour,
        // user 2026-12-13 「不予推荐」) partitions every
        // tab incl. 节省票价， within the service group.
        func rank(_ r: RouteOption) -> (Int, Int, Int) {
            (routeServiceRank(r), routeDemoteTier(r),
             avoidOutTransfers && r.hasVirtual ? 1 : 0)
        }
        let ranks = list.map(rank)
        if ranks.contains(where: { $0.0 > 0 || $0.1 > 0 || $0.2 > 0 }) {
            list = zip(list, ranks).enumerated()
                .sorted { a, b in
                    if a.element.1.0 != b.element.1.0 { return a.element.1.0 < b.element.1.0 }
                    if a.element.1.1 != b.element.1.1 { return a.element.1.1 < b.element.1.1 }
                    if a.element.1.2 != b.element.1.2 { return a.element.1.2 < b.element.1.2 }
                    return a.offset < b.offset
                }
                .map { $0.element.0 }
        }
        // 2026-12-02 strict-dominance correction (see
        // TransferEngine.dominanceCorrected), Recommended
        // only and WITHIN each service/demote group on
        // canonical total minutes — it can never pull a
        // waiting/unknown route back above a rideable one
        // (B04), which the old whole-list pass on model
        // minutes could.
        if tab != "early", tab != "fewest", tab != "cheap" {
            var grouped: [RouteOption] = []
            var start = 0
            while start < list.count {
                var end = start + 1
                while end < list.count,
                      rank(list[end]) == rank(list[start]) { end += 1 }
                grouped += TransferEngine.dominanceCorrected(
                    Array(list[start..<end])) { self.routeTiming($0).totalMin }
                start = end
            }
            list = grouped
        }
        return list
    }

    // MARK: Destination extras (railway / airport)

    /// Railway/airport extras (user 2026-12-13 「机场和高铁
    /// 提示的那些东西呢？」): the buttons used to key off the
    /// final destination only, so a construction-map route
    /// riding 大兴机场线-京雄快线 through 大兴机场 to
    /// 雄安城际 showed neither button. Now any station along
    /// the route counts, and riding an airport line
    /// （机场线 in the segment name — covers the merged
    /// 大兴机场线-京雄快线） counts for the airport button
    /// even when alighting before the airport. The matched
    /// station (destination preferred) drives the labels.
    func routeRailwayStation(_ r: RouteOption?) -> String? {
        guard let r = r, !r.segments.isEmpty else { return nil }
        let list = TransferTables.railwayStations[city] ?? []
        let dest = r.segments[r.segments.count - 1].to
        if list.contains(dest) { return dest }
        return r.stations.first { list.contains($0) }
    }

    func routeAirportStation(_ r: RouteOption?) -> String? {
        guard let r = r, !r.segments.isEmpty else { return nil }
        let list = TransferTables.airportStations[city] ?? []
        let dest = r.segments[r.segments.count - 1].to
        if list.contains(dest) { return dest }
        if let hit = r.stations.first(where: { list.contains($0) }) { return hit }
        // Airport-line segment without an airport station on
        // the ridden stretch: name that line's airport station
        // for the label.
        for seg in r.segments where seg.name.contains("机场线") {
            if let sts = data.lines[seg.line]?.stations,
               let hit = sts.first(where: { list.contains($0) }) { return hit }
        }
        return nil
    }

    func destIsRailway(_ r: RouteOption?) -> Bool {
        routeRailwayStation(r) != nil
    }

    func destIsAirport(_ r: RouteOption?) -> Bool {
        routeAirportStation(r) != nil
    }

    func railDestLabel(_ r: RouteOption?) -> String {
        guard let dest = routeRailwayStation(r) else { return "" }
        let cls = TransferTables.railwayClass[city]?[dest] ?? ""
        var s = t("tr.toStation", ["st": stNameStr(dest)])
        let en = lang.usesLatinNames
        if cls == "H" { s += (en ? " (" : "（") + t("tr.railH") + (en ? ")" : "）") }
        else if cls == "P" { s += (en ? " (" : "（") + t("tr.railP") + (en ? ")" : "）") }
        else if cls == "B" { s += (en ? " (" : "（") + t("tr.railB") + (en ? ")" : "）") }
        return s
    }

    func destAirportInfo(_ r: RouteOption?) -> [String]? {
        guard let dest = routeAirportStation(r) else { return nil }
        return TransferTables.airportInfo[city]?[dest]
    }

    func airportDestLabel(_ r: RouteOption?) -> String {
        guard let info = destAirportInfo(r), info.count >= 3 else { return "" }
        return info[0] + "（" + info[1] + "）（" + info[2] + "）"
    }

    // MARK: Transit app (一卡通 row)

    /// App Store id of the city's official transit app (web
    /// openTransitApp table; the native shell opens the app's own
    /// URL scheme first via the openTransitApp handler — the native
    /// page asks the bridge, which reuses that handler).
    func transitAppStoreId() -> String {
        switch city {
        case "sy": return "1441271928"
        case "sh": return "1202750238"
        case "hb": return "1448467024"
        case "dl": return "1383655806"
        case "jh": return "6503238645"
        case "cz": return "1474201266"
        case "cq": return "1491110313"
        case "cc": return "1481796811"
        case "sz": return "848926994"
        case "cd": return "1303414976"
        case "qd": return "1373547573"
        case "sjz": return "6444716093"
        case "tj": return "1445111714"
        case "wx": return "1213366120"
        case "ly": return "1533912596"
        case "dg": return "6753886295"
        case "ty": return "1502504199"
        case "nt": return "6738079737"
        case "lz": return "1464853298"
        case "hhht": return "1492333048"
        case "tz": return "1660913793"
        case "hk": return "369295276"
        case "xz": return "1478076915"
        case "xm": return "1320551178"
        case "wuhu": return "1569014620"
        case "wz": return "1446154869"
        case "wlmq": return "1392820823"
        case "sx": return "1616810165"
        case "nb": return "1029370787"
        case "nn": return "1317494555"
        case "gy": return "1503650045"
        case "fs": return "1566333852"
        case "chuzhou": return "1600886078"
        case "gz": return "580097761"
        case "nj": return "1600886078"
        case "wh": return "1121139634"
        case "hz": return "1131121104"
        case "zz": return "1451953437"
        case "xa": return "1325483350"
        case "su": return "1444380764"
        case "hf": return "1305647279"
        case "jn": return "1450891769"
        case "cs": return "1437869733"
        case "fz": return "1213366120"
        case "km": return "1567723215"
        case "nc": return "1434799948"
        default: return "1071038870"
        }
    }
}
