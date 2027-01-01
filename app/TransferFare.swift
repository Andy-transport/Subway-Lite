import Foundation

// MARK: - Fare engine (native Transfer page, 26H08)
//
// Line-for-line port of the web's routeFare (template.html). Every
// city branch, band edge and cap mirrors the JS. Fares are estimates
// from the schematic map distance, exactly as on the web.

extension TransferEngine {

    /// C70 早间低峰半价指定进站站 (25座: 八通线11 +
    /// 昌平线5 + 6号线9, 通运门 2026-06-30 加入).
    /// Judged by entry station name, not line ridden.
    static let bjOffPeakHalfStations: Set<String> = [
        "土桥", "临河里", "梨园", "九棵树", "果园",
        "通州北苑", "八里桥", "管庄", "双桥", "传媒大学",
        "高碑店", "南邵", "沙河高教园", "沙河", "巩华城",
        "朱辛庄", "北运河西", "通运门", "通州北关",
        "物资学院路", "草房", "常营", "黄渠", "褡裢坡",
        "青年路",
    ]
    /// Weekday (Mon-Fri) statutory-holiday rest days,
    /// State Council notices for 2026 and 2027 (checked
    /// 2026-12-24). Years beyond the table fall back to
    /// plain weekday judgement; update yearly.
    static let bjHolidayRestDays: Set<String> = [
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
    ]


    /// 26D19: complete statutory-holiday days 2026/2027,
    /// including holiday days falling on Sat/Sun — the
    /// full holiday ranges, not only Mon-Fri rest days
    /// (bjHolidayRestDays above stays as the fare
    /// half-price set). Sources, checked 2027-01-01:
    /// 国办发明电〔2025〕7号 (2026安排, 2025-11-04,
    /// gov.cn/zhengce/content/202511/content_7047090.htm)
    /// and 国办发明电〔2026〕10号 (2027安排, 2026-11-05,
    /// gov.cn/zhengce/content/202611/content_7085101.htm).
    /// Years beyond the table fall back to the plain
    /// weekday/weekend rule; update yearly.
    static let bjHolidayDays: Set<String> = [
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
    /// 26D19: 调休 makeup workdays (Sat/Sun worked for a
    /// holiday bridge), same two State Council notices.
    /// Beijing 22号线 runs its weekday table on these.
    static let bjMakeupWorkDays: Set<String> = [
        "2026-01-04", "2026-02-14", "2026-02-28", "2026-05-09",
        "2026-09-20", "2026-10-10", "2027-01-31", "2027-02-14",
        "2027-05-08", "2027-09-26", "2027-10-09",
    ]

    /// 26D19 service-day type for one Beijing line on a
    /// service date (04:00 rule applied by the caller):
    /// statutory holiday -> holiday table, 调休 makeup
    /// workday -> weekday table, else Sat/Sun weekend /
    /// Mon-Fri weekday. Only 22号线 publishes a holiday
    /// table, so `holiday` is true only for it; every
    /// other line keeps the exact pre-D19 bucket rule
    /// (AP: 周五 `w` vs 周一至周四+双休日 `e`).
    static func bjDayBucket(city: String, line: String?,
                            serviceDate: Date,
                            calendar: Calendar = .current)
        -> (weekend: Bool, holiday: Bool) {
        let wd = calendar.component(.weekday, from: serviceDate)
        if city == "bj", line == "AP" {
            return (wd != 6, false)
        }
        let weekend = wd == 1 || wd == 7
        guard city == "bj", line == "22" else {
            return (weekend, false)
        }
        let c = calendar.dateComponents([.year, .month, .day],
                                        from: serviceDate)
        let key = String(format: "%04d-%02d-%02d",
                         c.year ?? 0, c.month ?? 0, c.day ?? 0)
        if bjMakeupWorkDays.contains(key) { return (false, false) }
        if bjHolidayDays.contains(key) { return (weekend, true) }
        return (weekend, false)
    }

    /// Beijing distance bands (web fareForKm).
    func fareForKm(_ km: Double) -> Int {
        if km <= 6 { return 3 }
        if km <= 12 { return 4 }
        if km <= 22 { return 5 }
        if km <= 32 { return 6 }
        return 6 + Int(ceil((km - 32) / 20))
    }

    /// 大兴机场线 ordinary-class interval fare (official
    /// 2019 pricing: 丽泽商务区/草桥/大兴新城 mutual ¥10,
    /// 大兴新城-大兴机场 ¥25, 丽泽商务区/草桥-大兴机场
    /// ¥35). The old flat 25/35 overcharged 草桥-大兴新城.
    func daxFare(from: String, to: String) -> Int {
        if from == "大兴机场" || to == "大兴机场" {
            return (from == "大兴新城" || to == "大兴新城") ? 25 : 35
        }
        return 10
    }

    /// Shanghai bands with the 2026-12-01 revision switch (web
    /// fareForKmSh; the ¥15 cap is kept on both sides).
    func fareForKmSh(_ km: Double, dateStr: String?) -> Int {
        var f: Int
        if let ds = dateStr, ds >= "2026-12-01" {
            if km <= 4 { f = 3 }
            else if km <= 8 { f = 4 }
            else if km <= 12 { f = 5 }
            else if km <= 16 { f = 6 }
            else if km <= 23 { f = 7 }
            else if km <= 30 { f = 8 }
            else if km <= 40 { f = 9 }
            else if km <= 50 { f = 10 }
            else { f = 10 + Int(ceil((km - 50) / 15)) }
        } else {
            if km <= 6 { f = 3 }
            else if km <= 16 { f = 4 }
            else if km <= 26 { f = 5 }
            else { f = 5 + Int(ceil((km - 26) / 10)) }
        }
        return min(f, 15)
    }

    /// Sum of segKm over segments; nil when any segment fails
    /// (web: `if (d == null || d < 0) return null`).
    private func sumKm(_ r: RouteOption, skipVirtual: Bool = false) -> Double? {
        var tot = 0.0
        for seg in r.segments {
            if skipVirtual, seg.virtual { continue }
            guard let d = segKm(seg), d >= 0 else { return nil }
            tot += d
        }
        return tot
    }

    func routeFare(_ r: RouteOption) -> Int? {
        if r.segments.isEmpty { return nil }
        // 建设图 lines (plan-mode transfer/search/notes only).
        // Fare rules moved out of the fare-info text pile into
        // the calculation (user 2026-12-17, screenshot red-X):
        // 22号线河北段试行票价与北京路网一致、计程递远递减，
        // 跨区域按实际里程连续计价、不重复收起步价 — so a
        // 22号线 leg's mileage joins the operating-network
        // mileage in ONE Beijing band calculation (pure rides
        // touching 北运河东 keep the verified station-board
        // row). 京雄快线普通座区间票价 (0.79元/人公里） is the
        // published interval matrix as its own leg; crossing
        // 大兴机场 adds the airport-section flat fare, and any
        // operating-network part is band-priced on its mileage.
        // Monthly commuter discounts depend on the rider's
        // cumulative spend and are not applied; 人票合一核验
        // at the five Hebei stations is not a fare amount.
        let planSegs = r.segments.filter { !$0.virtual }
        let jxStations: Set<String> = ["永清临空", "霸州开发区", "雄安",
                                       "雄州", "大学", "金融岛",
                                       "雄安城际", "昝岗"]
        let hasJx = planSegs.contains {
            ($0.line == "DAX" || $0.line == "JXB")
                && (jxStations.contains($0.from) || jxStations.contains($0.to))
        }
        let has22 = planSegs.contains { $0.line == "22" }
        if hasJx || has22 {
            if has22, !hasJx,
               planSegs.allSatisfy({ $0.line == "22" }),
               let from = planSegs.first?.from,
               let to = planSegs.last?.to,
               let exact = BjPlanData.line22Fare(from: from, to: to) {
                return exact
            }
            var total = 0
            var continuousKm = 0.0
            var tramKm: [String: Double] = [:]
            if hasJx {
                let jxSegs = planSegs.filter {
                    $0.line == "DAX" || $0.line == "JXB"
                }
                guard let first = jxSegs.first,
                      let last = jxSegs.last else { return nil }
                let matrixStations = jxStations.union(["大兴机场"])
                let entry = matrixStations.contains(first.from)
                    ? first.from : "大兴机场"
                let exit = matrixStations.contains(last.to)
                    ? last.to : "大兴机场"
                guard let matrixFare = BjPlanData.jingxiongFare(
                    from: entry, to: exit) else { return nil }
                total += matrixFare
                if !matrixStations.contains(first.from) {
                    total += daxFare(from: first.from, to: "大兴机场")
                }
                if !matrixStations.contains(last.to) {
                    total += daxFare(from: "大兴机场", to: last.to)
                }
            }
            for seg in r.segments {
                if seg.virtual { continue }
                if seg.line == "DAX" || seg.line == "JXB" {
                    if !hasJx {
                        total += daxFare(from: seg.from, to: seg.to)
                    }
                    continue
                }
                if seg.line == "22" {
                    guard let km = BjPlanData.line22Km(
                        from: seg.from, to: seg.to) else { return nil }
                    continuousKm += km
                    continue
                }
                if seg.line == "AP" { total += 25; continue }
                if seg.line == "XJ" || seg.line == "T1" {
                    guard let td = segKm(seg), td >= 0 else { return nil }
                    tramKm[seg.line] = (tramKm[seg.line] ?? 0) + td
                    continue
                }
                guard let d = segKm(seg), d >= 0 else { return nil }
                continuousKm += d
            }
            if continuousKm > 0 { total += fareForKm(continuousKm) }
            for tk in tramKmOrder(r) {
                if let km = tramKm[tk] { total += fareForKm(km) }
            }
            return total > 0 ? total : nil
        }
        switch city {
        case "hk":
            // Hong Kong: station-pair HKD fare matrix (decimals,
            // Octopus) cannot be represented by the Int fare
            // engine — show no fare rather than a wrong one.
            // Matrix saved in ~/workspace/hongkong-city/.
            return nil
        case "mo":
            // Macau: MOP station-count fare cannot be represented
            // by the Int (RMB) fare engine — show no fare; the
            // fare rules live in fare-info.json (mo).
            return nil
        case "sy":
            let km = Double(r.stops) * 1.4
            var f: Int
            if km <= 6 { f = 2 }
            else if km <= 10 { f = 3 }
            else if km <= 14 { f = 4 }
            else if km <= 21 { f = 5 }
            else if km <= 28 { f = 6 }
            else { f = 6 + Int(ceil((km - 28) / 10)) }
            return min(f, 7)
        case "hb":
            guard let km = sumKm(r) else { return nil }
            if km <= 6 { return 2 }
            if km <= 10 { return 3 }
            if km <= 14 { return 4 }
            if km <= 21 { return 5 }
            if km <= 28 { return 6 }
            return 6 + Int(ceil((km - 28) / 10))
        case "dl":
            guard let km = sumKm(r) else { return nil }
            if km <= 6 { return 2 }
            if km <= 12 { return 3 }
            if km <= 18 { return 4 }
            if km <= 26 { return 5 }
            if km <= 34 { return 6 }
            if km <= 44 { return 7 }
            if km <= 54 { return 8 }
            return 8 + Int(ceil((km - 54) / 15))
        case "jh":
            guard let km = sumKm(r) else { return nil }
            if km <= 8 { return 2 }
            if km <= 28 { return 2 + Int(ceil((km - 8) / 4)) }
            if km <= 64 { return 7 + Int(ceil((km - 28) / 6)) }
            return 13 + Int(ceil((km - 64) / 8))
        case "cz":
            guard let km = sumKm(r) else { return nil }
            if km <= 5 { return 2 }
            if km <= 10 { return 3 }
            if km <= 15 { return 4 }
            if km <= 22 { return 5 }
            if km <= 29 { return 6 }
            return 6 + Int(ceil((km - 29) / 9))
        case "cq":
            guard let km = sumKm(r) else { return nil }
            if km <= 4 { return 2 }
            if km <= 8 { return 3 }
            if km <= 12 { return 4 }
            if km <= 17 { return 5 }
            if km <= 23 { return 6 }
            if km <= 30 { return 7 }
            if km <= 40 { return 8 }
            if km <= 55 { return 9 }
            return 9 + Int(ceil((km - 55) / 20))
        case "cc":
            guard let km = sumKm(r) else { return nil }
            if km <= 7 { return 2 }
            if km <= 13 { return 3 }
            if km <= 19 { return 4 }
            if km <= 27 { return 5 }
            if km <= 35 { return 6 }
            return 6 + Int(ceil((km - 35) / 10))
        case "sz":
            // Ordinary class only; Line 11 business class is NOT
            // modelled (same as the web).
            guard let km = sumKm(r) else { return nil }
            var f: Int
            if km <= 4 { f = 2 }
            else if km <= 12 { f = 2 + Int(ceil((km - 4) / 4)) }
            else if km <= 24 { f = 4 + Int(ceil((km - 12) / 6)) }
            else { f = 6 + Int(ceil((km - 24) / 8)) }
            return f // 26C29 cap removed (network max, not rule cap) was min(f, 14)
        case "cd":
            guard let km = sumKm(r) else { return nil }
            var f: Int
            if km <= 4 { f = 2 }
            else if km <= 12 { f = 2 + Int(ceil((km - 4) / 4)) }
            else if km <= 24 { f = 4 + Int(ceil((km - 12) / 6)) }
            else if km <= 40 { f = 6 + Int(ceil((km - 24) / 8)) }
            else if km <= 50 { f = 8 + Int(ceil((km - 40) / 10)) }
            else { f = 9 + Int(ceil((km - 50) / 20)) }
            return f // 26C29 cap removed (network max, not rule cap) was min(f, 13)
        case "qd":
            guard let km = sumKm(r) else { return nil }
            if km <= 5 { return 2 }
            if km <= 10 { return 3 }
            if km <= 17 { return 4 }
            if km <= 27 { return 5 }
            if km <= 38 { return 6 }
            return 6 + Int(ceil((km - 38) / 20))
        case "sjz":
            guard let km = sumKm(r) else { return nil }
            if km <= 6 { return 2 }
            if km <= 20 { return 2 + Int(ceil((km - 6) / 7)) }
            if km <= 36 { return 4 + Int(ceil((km - 20) / 8)) }
            if km <= 54 { return 6 + Int(ceil((km - 36) / 9)) }
            return 8 + Int(ceil((km - 54) / 10))
        case "tj":
            return tianjinFare(r)
        case "wx":
            guard let km = sumKm(r) else { return nil }
            var f: Int
            if km <= 5 { f = 2 }
            else if km <= 15 { f = 2 + Int(ceil((km - 5) / 5)) }
            else if km <= 29 { f = 4 + Int(ceil((km - 15) / 7)) }
            else { f = 6 + Int(ceil((km - 29) / 9)) }
            return f // 26C29 cap removed (network max, not rule cap) was min(f, 10)
        case "ly":
            guard let km = sumKm(r) else { return nil }
            var f: Int
            if km <= 6 { f = 2 }
            else if km <= 14 { f = 3 }
            else if km <= 22 { f = 4 }
            else { f = 4 + Int(ceil((km - 22) / 9)) }
            return f // 26C29 cap removed (network max, not rule cap) was min(f, 5)
        case "dg":
            guard let km = sumKm(r) else { return nil }
            var f: Int
            if km <= 4 { f = 2 }
            else if km <= 12 { f = 2 + Int(ceil((km - 4) / 4)) }
            else if km <= 24 { f = 4 + Int(ceil((km - 12) / 6)) }
            else { f = 6 + Int(ceil((km - 24) / 8)) }
            return f // 26C29 cap removed (network max, not rule cap) was min(f, 11)
        case "ty":
            guard let km = sumKm(r) else { return nil }
            var f: Int
            if km <= 5 { f = 2 }
            else if km <= 10 { f = 3 }
            else if km <= 15 { f = 4 }
            else if km <= 21 { f = 5 }
            else if km <= 27 { f = 6 }
            else if km <= 34 { f = 7 }
            else { f = 7 + Int(ceil((km - 34) / 7)) }
            return f
        case "nt":
            guard let km = sumKm(r) else { return nil }
            var f: Int
            if km <= 6 { f = 2 }
            else if km <= 11 { f = 3 }
            else if km <= 16 { f = 4 }
            else if km <= 23 { f = 5 }
            else if km <= 30 { f = 6 }
            else if km <= 45 { f = 7 }
            else { f = 7 + Int(ceil((km - 45) / 20)) }
            return f // 26C29 cap removed (network max, not rule cap) was min(f, 7)
        case "lz":
            guard let km = sumKm(r) else { return nil }
            var f: Int
            if km <= 4 { f = 2 }
            else if km <= 8 { f = 3 }
            else if km <= 12 { f = 4 }
            else if km <= 18 { f = 5 }
            else if km <= 24 { f = 6 }
            else if km <= 32 { f = 7 }
            else if km <= 40 { f = 8 }
            else { f = 8 + Int(ceil((km - 40) / 8)) }
            return f
        case "hhht":
            guard let km = sumKm(r) else { return nil }
            var f: Int
            if km <= 5 { f = 2 }
            else if km <= 10 { f = 3 }
            else if km <= 15 { f = 4 }
            else if km <= 21 { f = 5 }
            else if km <= 28 { f = 6 }
            else { f = 6 + Int(ceil((km - 28) / 10)) }
            return f
        case "chuzhou":
            guard let km = sumKm(r) else { return nil }
            var f: Int
            if km <= 4 { f = 2 }
            else if km <= 9 { f = 3 }
            else if km <= 14 { f = 4 }
            else if km <= 21 { f = 5 }
            else if km <= 28 { f = 6 }
            else if km <= 37 { f = 7 }
            else if km <= 48 { f = 8 }
            else { f = 8 }
            return min(f, 8)
        case "fs":
            guard let km = sumKm(r) else { return nil }
            var f: Int
            if km <= 4 { f = 2 }
            else if km <= 8 { f = 3 }
            else if km <= 12 { f = 4 }
            else if km <= 18 { f = 5 }
            else if km <= 24 { f = 6 }
            else if km <= 32 { f = 7 }
            else if km <= 40 { f = 8 }
            else if km <= 48 { f = 9 }
            else if km <= 56 { f = 10 }
            else if km <= 64 { f = 11 }
            else if km <= 72 { f = 12 }
            else { f = 12 + Int(ceil((km - 72) / 8.0)) }
            return f
        case "gy":
            guard let km = sumKm(r) else { return nil }
            var f: Int
            if km <= 4 { f = 2 }
            else if km <= 8 { f = 3 }
            else if km <= 12 { f = 4 }
            else if km <= 18 { f = 5 }
            else if km <= 24 { f = 6 }
            else if km <= 32 { f = 7 }
            else if km <= 40 { f = 8 }
            else if km <= 48 { f = 9 }
            else if km <= 56 { f = 10 }
            else if km <= 64 { f = 11 }
            else { f = 11 + Int(ceil((km - 64) / 8.0)) }
            return min(f, 11)
        case "nn":
            guard let km = sumKm(r) else { return nil }
            var f: Int
            if km <= 6 { f = 2 }
            else if km <= 12 { f = 3 }
            else if km <= 18 { f = 4 }
            else if km <= 26 { f = 5 }
            else if km <= 34 { f = 6 }
            else if km <= 44 { f = 7 }
            else { f = 7 + Int(ceil((km - 44) / 10.0)) }
            return f // 26C29 cap removed (network max, not rule cap) was min(f, 7)
        case "nb":
            guard let km = sumKm(r) else { return nil }
            var f: Int
            if km <= 4 { f = 2 }
            else if km <= 8 { f = 3 }
            else if km <= 13 { f = 4 }
            else if km <= 20 { f = 5 }
            else if km <= 29 { f = 6 }
            else if km <= 38 { f = 7 }
            else if km <= 47 { f = 8 }
            else if km <= 56 { f = 9 }
            else if km <= 65 { f = 10 }
            else if km <= 74 { f = 11 }
            else if km <= 83 { f = 12 }
            else if km <= 92 { f = 13 }
            else if km <= 101 { f = 14 }
            else { f = 14 + Int(ceil((km - 101) / 9.0)) }
            return f // 26C29 cap removed (network max, not rule cap) was min(f, 14)
        case "sx":
            guard let km = sumKm(r) else { return nil }
            var f: Int
            if km <= 4 { f = 2 }
            else if km <= 8 { f = 3 }
            else if km <= 12 { f = 4 }
            else if km <= 18 { f = 5 }
            else if km <= 24 { f = 6 }
            else if km <= 32 { f = 7 }
            else if km <= 40 { f = 8 }
            else if km <= 48 { f = 9 }
            else { f = 9 + Int(ceil((km - 48) / 8.0)) }
            return f
        case "wlmq":
            guard let km = sumKm(r) else { return nil }
            var f: Int
            if km <= 5 { f = 2 }
            else if km <= 9 { f = 3 }
            else if km <= 13 { f = 4 }
            else if km <= 19 { f = 5 }
            else if km <= 25 { f = 6 }
            else if km <= 33 { f = 7 }
            else if km <= 41 { f = 8 }
            else if km <= 49 { f = 9 }
            else { f = 9 + Int(ceil((km - 49) / 8.0)) }
            return f
        case "wz":
            guard let km = sumKm(r) else { return nil }
            var f: Int
            if km <= 4 { f = 2 }
            else if km <= 8 { f = 3 }
            else if km <= 12 { f = 4 }
            else if km <= 16 { f = 5 }
            else if km <= 20 { f = 6 }
            else if km <= 24 { f = 7 }
            else if km <= 28 { f = 8 }
            else if km <= 34 { f = 9 }
            else if km <= 40 { f = 10 }
            else if km <= 46 { f = 11 }
            else if km <= 52 { f = 12 }
            else if km <= 58 { f = 13 }
            else if km <= 64 { f = 14 }
            else if km <= 72 { f = 15 }
            else { f = 15 + Int(ceil((km - 72) / 8.0)) }
            return f
        case "wuhu":
            guard let km = sumKm(r) else { return nil }
            var f: Int
            if km <= 8 { f = 2 }
            else if km <= 14 { f = 3 }
            else if km <= 21 { f = 4 }
            else if km <= 29 { f = 5 }
            else if km <= 38 { f = 6 }
            else { f = 6 + Int(ceil((km - 38) / 9.0)) }
            return f
        case "xm":
            guard let km = sumKm(r) else { return nil }
            var f: Int
            if km <= 4 { f = 2 }
            else if km <= 8 { f = 3 }
            else if km <= 12 { f = 4 }
            else if km <= 18 { f = 5 }
            else if km <= 28 { f = 6 }
            else if km <= 43 { f = 7 }
            else if km <= 63 { f = 8 }
            else { f = 8 + Int(ceil((km - 63) / 20.0)) }
            return f // 26C29 cap removed (network max, not rule cap) was min(f, 8)
        case "xz":
            guard let km = sumKm(r) else { return nil }
            var f: Int
            if km <= 6 { f = 2 }
            else if km <= 12 { f = 3 }
            else if km <= 18 { f = 4 }
            else if km <= 26 { f = 5 }
            else if km <= 34 { f = 6 }
            else if km <= 44 { f = 7 }
            else if km <= 59 { f = 8 }
            else { f = 8 + Int(ceil((km - 59) / 20.0)) }
            return f
        case "tz":
            guard let km = sumKm(r) else { return nil }
            var f: Int
            if km <= 8 { f = 2 }
            else if km <= 28 { f = 2 + Int(ceil((km - 8) / 4)) }
            else if km <= 64 { f = 7 + Int(ceil((km - 28) / 6)) }
            else { f = 13 + Int(ceil((km - 64) / 8)) }
            return f
        case "gz":
            return guangzhouFare(r)
        case "nj":
            // Continuous billing through the out-of-gate virtual
            // transfer (竹山路） — all km in ONE leg.
            guard let km = sumKm(r) else { return nil }
            var f: Int
            if km <= 4 { f = 2 }
            else if km <= 9 { f = 3 }
            else if km <= 14 { f = 4 }
            else if km <= 21 { f = 5 }
            else if km <= 28 { f = 6 }
            else if km <= 37 { f = 7 }
            else if km <= 48 { f = 8 }
            else if km <= 61 { f = 9 }
            else { f = 9 + Int(ceil((km - 61) / 15)) }
            return f // 26C29 cap removed (network max, not rule cap) was min(f, 15)
        case "wh":
            guard let km = sumKm(r, skipVirtual: true) else { return nil }
            var f: Int
            if km <= 4 { f = 2 }
            else if km <= 12 { f = 2 + Int(ceil((km - 4) / 4)) }
            else if km <= 24 { f = 4 + Int(ceil((km - 12) / 6)) }
            else if km <= 40 { f = 6 + Int(ceil((km - 24) / 8)) }
            else if km <= 50 { f = 8 + Int(ceil((km - 40) / 10)) }
            else { f = 9 + Int(ceil((km - 50) / 20)) }
            return f // 26C29 cap removed (network max, not rule cap) was min(f, 12)
        case "hz":
            // 杭德全程官方票价 ¥10（杭州网转每日商报
            // 2026-12-27，预计2026-12-30开通）：示意里程
            // 压缩算出 ¥8，全程纯10号线用定值，其余仍
            // 按杭州分段计价估算，不编站间里程。
            let hzSegs = r.segments.filter { !$0.virtual }
            if hzSegs.allSatisfy({ $0.line == "10" }),
               let f = hzSegs.first?.from, let l = hzSegs.last?.to,
               Set([f, l]) == ["黄龙体育中心", "德清高铁站"] {
                return 10
            }
            guard let km = sumKm(r, skipVirtual: true) else { return nil }
            if km <= 4 { return 2 }
            if km <= 12 { return 2 + Int(ceil((km - 4) / 4)) }
            if km <= 24 { return 4 + Int(ceil((km - 12) / 6)) }
            return 6 + Int(ceil((km - 24) / 8))
        case "zz":
            guard let km = sumKm(r, skipVirtual: true) else { return nil }
            var f: Int
            if km <= 6 { f = 2 }
            else if km <= 13 { f = 3 }
            else if km <= 21 { f = 4 }
            else { f = 4 + Int(ceil((km - 21) / 9)) }
            return f // 26C29 cap removed (network max, not rule cap) was min(f, 12)
        case "xa":
            var kmXa = 0.0, xhFare = 0
            for seg in r.segments {
                if seg.virtual { continue }
                if seg.line == "XH" { xhFare = 6; continue }
                guard let d = segKm(seg), d >= 0 else { return nil }
                kmXa += d
            }
            var fXa = 0
            if kmXa > 0 {
                if kmXa <= 6 { fXa = 2 }
                else if kmXa <= 10 { fXa = 3 }
                else if kmXa <= 14 { fXa = 4 }
                else if kmXa <= 20 { fXa = 5 }
                else if kmXa <= 26 { fXa = 6 }
                else { fXa = 6 + Int(ceil((kmXa - 26) / 8)) }
                fXa = min(fXa, 13)
            }
            return fXa + xhFare
        case "su":
            guard let km = sumKm(r, skipVirtual: true) else { return nil }
            var f: Int
            if km <= 6 { f = 2 }
            else if km <= 11 { f = 3 }
            else if km <= 16 { f = 4 }
            else if km <= 23 { f = 5 }
            else if km <= 30 { f = 6 }
            else { f = 6 + Int(ceil((km - 30) / 9)) }
            return f // 26C29 cap removed (network max, not rule cap) was min(f, 13)
        case "hf":
            guard let km = sumKm(r, skipVirtual: true) else { return nil }
            var f: Int
            if km <= 8 { f = 2 }
            else if km <= 14 { f = 3 }
            else if km <= 21 { f = 4 }
            else if km <= 29 { f = 5 }
            else { f = 5 + Int(ceil((km - 29) / 9)) }
            return f // 26C29 cap removed (network max, not rule cap) was min(f, 9)
        case "jn":
            guard let km = sumKm(r, skipVirtual: true) else { return nil }
            var f: Int
            if km <= 5 { f = 2 }
            else if km <= 10 { f = 3 }
            else if km <= 15 { f = 4 }
            else if km <= 22 { f = 5 }
            else if km <= 29 { f = 6 }
            else if km <= 38 { f = 7 }
            else if km <= 47 { f = 8 }
            else { f = 8 + Int(ceil((km - 47) / 9)) }
            return f // 26C29 cap removed (network max, not rule cap) was min(f, 12)
        case "cs":
            var kmCs = 0.0, s2Fare = 0
            let s2Chain = data.lines["S2"]?.stations ?? []
            for seg in r.segments {
                if seg.virtual { continue }
                if seg.line == "S2" {
                    guard let a = s2Chain.firstIndex(of: seg.from),
                          let b = s2Chain.firstIndex(of: seg.to) else { return nil }
                    s2Fare += 10 * abs(b - a)
                    continue
                }
                guard let d = segKm(seg), d >= 0 else { return nil }
                kmCs += d
            }
            var fCs = 0
            if kmCs > 0 {
                if kmCs <= 6 { fCs = 2 }
                else if kmCs <= 11 { fCs = 3 }
                else if kmCs <= 16 { fCs = 4 }
                else if kmCs <= 23 { fCs = 5 }
                else if kmCs <= 30 { fCs = 6 }
                else { fCs = 6 + Int(ceil((kmCs - 30) / 9)) }
                fCs = min(fCs, 9)
            }
            return fCs + s2Fare
        case "fz":
            return fuzhouFare(r)
        case "km":
            guard let km = sumKm(r, skipVirtual: true) else { return nil }
            var f: Int
            if km <= 4 { f = 2 }
            else if km <= 8 { f = 3 }
            else if km <= 13 { f = 4 }
            else if km <= 19 { f = 5 }
            else if km <= 26 { f = 6 }
            else if km <= 34 { f = 7 }
            else if km <= 43 { f = 8 }
            else { f = 8 + Int(ceil((km - 43) / 10)) }
            return f // 26C29 cap removed (network max, not rule cap) was min(f, 9)
        case "nc":
            guard let km = sumKm(r, skipVirtual: true) else { return nil }
            var f: Int
            if km <= 6 { f = 2 }
            else if km <= 12 { f = 3 }
            else if km <= 20 { f = 4 }
            else if km <= 28 { f = 5 }
            else { f = 5 + Int(ceil((km - 28) / 10)) }
            return f // 26C29 cap removed (network max, not rule cap) was min(f, 8)
        default:
            return genericFare(r)
        }
    }

    /// Tianjin: interval-count urban fare + Line 9 east mileage.
    private func tianjinFare(_ r: RouteOption) -> Int? {
        let tjL9 = data.lines["9"]?.stations ?? []
        let tjZ = tjL9.firstIndex(of: "中山门") ?? -1
        var tjUrban = 0, tjEastInt = 0, tjEastKm = 0.0
        for seg in r.segments {
            let tstops = seg.stops
            if seg.line == "9", tjZ >= 0,
               let tia = tjL9.firstIndex(of: seg.from),
               let tib = tjL9.firstIndex(of: seg.to) {
                let tlo = min(tia, tib), thi = max(tia, tib)
                let teLo = max(tlo, tjZ)
                let teCount = max(0, thi - teLo)
                tjEastInt += teCount
                tjUrban += tstops - teCount
                for tei in teLo..<thi {
                    guard let tek = edgeKm(tjL9[tei], tjL9[tei + 1], "9"), tek >= 0 else { return nil }
                    tjEastKm += tek
                }
                continue
            }
            tjUrban += tstops
        }
        var tjUFare = 0
        if tjUrban > 0 { tjUFare = tjUrban <= 4 ? 2 : (tjUrban <= 9 ? 3 : (tjUrban <= 15 ? 4 : 5)) }
        var tjEFare = 0
        if tjEastInt > 0 { tjEFare = max(2, min(6, Int(ceil(0.13 * tjEastKm)))) }
        if tjEastInt == 0 { return tjUFare }
        if tjUrban == 0 { return tjEFare }
        return min(tjUFare + tjEFare, 11)
    }

    /// Guangzhou: APM flat ¥2 leg split + out-of-gate leg splits.
    private func guangzhouFare(_ r: RouteOption) -> Int? {
        func fareGz(_ km: Double) -> Int {
            if km <= 4 { return 2 }
            if km <= 12 { return 2 + Int(ceil((km - 4) / 4)) }
            if km <= 24 { return 4 + Int(ceil((km - 12) / 6)) }
            return 6 + Int(ceil((km - 24) / 8))
        }
        var total = 0, legKm = 0.0
        func closeLeg() {
            if legKm > 0 { total += fareGz(legKm); legKm = 0 }
        }
        for (i, seg) in r.segments.enumerated() {
            if seg.line == "APM" { closeLeg(); total += 2; continue }
            if i > 0, !virtualInfoFor(r, i).isEmpty { closeLeg() }
            guard let d = segKm(seg), d >= 0 else { return nil }
            legKm += d
        }
        closeLeg()
        return total
    }

    /// Fuzhou: F1 splits at 帝封江 (urban bands + suburban ¥0.3/km);
    /// virtual segments split journeys.
    private func fuzhouFare(_ r: RouteOption) -> Int? {
        let f1Chain = data.lines["F1"]?.stations ?? []
        let dfIdx = f1Chain.firstIndex(of: "帝封江") ?? -1
        func fzBand(_ d: Double) -> Int {
            if d <= 0 { return 0 }
            if d <= 5 { return 2 }
            if d <= 10 { return 3 }
            if d <= 15 { return 4 }
            if d <= 22 { return 5 }
            if d <= 29 { return 6 }
            return 6 + Int(ceil((d - 29) / 9))
        }
        var fzTotal = 0, fzBandKm = 0.0, fzSubKm = 0.0
        func fzCloseLeg() {
            if fzBandKm > 0 || fzSubKm > 0 {
                let lf = fzBand(fzBandKm) + (fzSubKm > 0 ? Int(floor(fzSubKm * 0.3 + 0.5)) : 0)
                fzTotal += max(lf, 2)
            }
            fzBandKm = 0; fzSubKm = 0
        }
        for seg in r.segments {
            if seg.virtual { fzCloseLeg(); continue }
            if seg.line == "F1", dfIdx >= 0 {
                guard let f1a = f1Chain.firstIndex(of: seg.from),
                      let f1b = f1Chain.firstIndex(of: seg.to) else { return nil }
                let f1Lo = min(f1a, f1b), f1Hi = max(f1a, f1b)
                if f1Hi <= dfIdx {
                    guard let fu = segKm(seg), fu >= 0 else { return nil }
                    fzBandKm += fu
                } else if f1Lo >= dfIdx {
                    guard let fs = segKm(seg), fs >= 0 else { return nil }
                    fzSubKm += fs
                } else {
                    let mid = f1Chain[dfIdx]
                    let p1 = segKm(RouteSegment(line: "F1", name: "", color: "", text: "",
                                                from: seg.from, to: mid, stops: 0, virtual: false))
                    let p2 = segKm(RouteSegment(line: "F1", name: "", color: "", text: "",
                                                from: mid, to: seg.to, stops: 0, virtual: false))
                    guard let p1 = p1, p1 >= 0, let p2 = p2, p2 >= 0 else { return nil }
                    if f1a < dfIdx { fzBandKm += p1; fzSubKm += p2 } else { fzSubKm += p1; fzBandKm += p2 }
                }
                continue
            }
            guard let d = segKm(seg), d >= 0 else { return nil }
            fzBandKm += d
        }
        fzCloseLeg()
        return min(fzTotal, 21)
    }

    /// Generic path (Beijing / Shanghai / others): leg splits at
    /// virtual transfers, airport flat fares, tram km priced per
    /// line with the Beijing bands at the end.
    private func genericFare(_ r: RouteOption) -> Int? {
        var total = 0, legKm = 0.0
        var tramKm: [String: Double] = [:]
        func closeLeg() {
            if legKm > 0 {
                total += (city == "sh" ? fareForKmSh(legKm, dateStr: fmtDate(departBase())) : fareForKm(legKm))
                legKm = 0
            }
        }
        for (i, seg) in r.segments.enumerated() {
            // Beijing/Shanghai virtual transfers bill
            // continuously within 30 min (official rule):
            // no leg split, and the walk itself is not
            // rail km. Splitting here priced 木樨地->牛街
            // as 3+3=¥6 (2026-12-13).
            if seg.virtual, city == "bj" || city == "sh" { continue }
            if seg.line == "AP" { closeLeg(); total += 25; continue }
            if seg.line == "DAX" {
                closeLeg()
                total += daxFare(from: seg.from, to: seg.to)
                continue
            }
            if seg.line == "XJ" || seg.line == "T1" {
                guard let td = segKm(seg), td >= 0 else { return nil }
                tramKm[seg.line] = (tramKm[seg.line] ?? 0) + td
                continue
            }
            if i > 0, city != "bj", city != "sh", !virtualInfoFor(r, i).isEmpty { closeLeg() }
            guard let d = segKm(seg), d >= 0 else { return nil }
            legKm += d
        }
        closeLeg()
        // JS iterates `for (var tk in tramKm)` — insertion order.
        for tk in tramKmOrder(r) {
            if let km = tramKm[tk] { total += fareForKm(km) }
        }
        return total
    }

    private func tramKmOrder(_ r: RouteOption) -> [String] {
        var order: [String] = []
        for seg in r.segments where (seg.line == "XJ" || seg.line == "T1") && !order.contains(seg.line) {
            order.append(seg.line)
        }
        return order
    }

    /// Web tramFareSplit: metro vs tram split for the fare note.
    func tramFareSplit(_ r: RouteOption) -> (metro: Int, tram: Int)? {
        // Construction-map legs price by their own rules
        // (continuous 22号线 mileage / 京雄 matrix); the
        // metro-vs-tram split note does not describe them.
        let jxStations: Set<String> = ["永清临空", "霸州开发区", "雄安",
                                       "雄州", "大学", "金融岛",
                                       "雄安城际", "昝岗"]
        if r.segments.contains(where: {
            $0.line == "22" || $0.line == "JXB"
                || ($0.line == "DAX"
                    && (jxStations.contains($0.from)
                        || jxStations.contains($0.to)))
        }) { return nil }
        var metro = 0, tram = 0, legKm = 0.0, hasTram = false
        var tramKm: [String: Double] = [:]
        func closeLeg() {
            if legKm > 0 { metro += fareForKm(legKm); legKm = 0 }
        }
        for (i, seg) in r.segments.enumerated() {
            // Beijing/Shanghai virtual transfers bill
            // continuously within 30 min (official rule):
            // no leg split, and the walk itself is not
            // rail km. Splitting here priced 木樨地->牛街
            // as 3+3=¥6 (2026-12-13).
            if seg.virtual, city == "bj" || city == "sh" { continue }
            if seg.line == "AP" { closeLeg(); metro += 25; continue }
            if seg.line == "DAX" {
                closeLeg()
                metro += daxFare(from: seg.from, to: seg.to)
                continue
            }
            if seg.line == "XJ" || seg.line == "T1" {
                guard let td = segKm(seg), td >= 0 else { return nil }
                tramKm[seg.line] = (tramKm[seg.line] ?? 0) + td
                hasTram = true
                continue
            }
            if i > 0, city != "bj", city != "sh", !virtualInfoFor(r, i).isEmpty { closeLeg() }
            guard let d = segKm(seg), d >= 0 else { return nil }
            legKm += d
        }
        closeLeg()
        for tk in tramKmOrder(r) {
            if let km = tramKm[tk] { tram += fareForKm(km) }
        }
        return hasTram ? (metro, tram) : nil
    }
}
