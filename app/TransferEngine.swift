import Foundation

// MARK: - TransferEngine (native Transfer page, 26H08)
//
// A line-for-line Swift port of the web transfer page's routing +
// fare engine (template.html: findRoute / findRoutes / shortestRoute
// / odFare / routeFare / segKm / shScaleFor and the label helpers).
// The JS is the reference: costs, tie-breaking (stable order),
// filter rules and every city fare branch mirror it exactly. The
// offline comparison harness (Node running the extracted JS vs this
// code compiled on Linux) verifies parity over 181 OD cases.
//
// Foundation-only so it can be compiled and tested off-device.

struct RouteSegment: Equatable {
    var line: String
    var name: String
    var color: String
    var text: String
    var from: String
    var to: String
    var stops: Int
    var virtual: Bool
    /// Cross-line through running (2026-12-06): this segment
    /// continues from the previous one on the same train —
    /// no transfer, no walk. Set by findRoute for the all-day
    /// pairs and by the FS-9 decoration pass when the anchored
    /// train is a published through departure.
    var through: Bool = false
}

struct RouteOption: Equatable {
    var stops: Int = 0
    var transfers: Int = 0
    var segments: [RouteSegment] = []
    var minutes: Int = 0
    var stations: [String] = []
    var pinMatch: Bool = false
    var depart: String = ""
    var arrive: String = ""
    var fare: Int?
    var km: Double?
    var hasVirtual: Bool = false
    var hasRepeat: Bool = false
    var isEarly: Bool = false
    var isShortest: Bool = false
    var isCheap: Bool = false
    var isFirstTrain: Bool = false   // first ride segment boards the first train
    var isLastTrain: Bool = false    // last ride segment boards the last train
    /// Same-station out-of-station transfer （木樨地 1->16,
    /// user 2026-12-15): the route is one walk segment, so
    /// the two lines it connects live here for the badge
    /// chain / detail head instead of on ride segments.
    var sameStationFromLine: String?
    var sameStationToLine: String?
}

/// C82 prebuilt suggestion index entry: haystack fields
/// (name / Traditional / pinyin / initials / aliases,
/// exactly the fields suggestList matched per keystroke
/// before, Traditional conversion included) computed once
/// per engine instead of per key. Entries are presorted
/// by line rank / position / original order, so a query
/// scan that dedupes by name and stops at 8 yields the
/// same list as match-all + sortByLineOrder + cap 8.
/// The construction/December guard is NOT baked in: it is
/// re-evaluated per query (switches flip without an
/// engine rebuild).
struct TransferSuggestIndexEntry {
    var station: TransferStation
    var fields: [String]
    var originalIndex: Int
}

struct LineBadgeInfo: Equatable {
    var key: String
    var name: String
    var color: String
    var text: String
}

struct BadgeParts: Equatable {
    var left: String
    var top: String
    var bottom: String
    var named: Bool
}

final class TransferEngine {
    let data: TransferCityData
    var lang: SettingsLanguage
    var departTime: String?   // "HH:mm" (web departTime; nil = now)
    var searchDate: String?   // "yyyy-MM-dd"
    var fromLineKey: String?
    var toLineKey: String?
    /// Ring-direction pins (line key → 内环/外环） from the
    /// Notes chain syntax 10内环/10外环 (user-confirmed
    /// 2026-12-06). Applied by findRoute.
    var ringPin: [String: String]?
    /// 「避开出站换乘」 (2026-12-06): demotes out-of-station
    /// routes in sorting (never deletes them). Set by
    /// TransferStore from the search-conditions switch.
    var avoidOutTransfers: Bool = false

    private var odFareCache: (key: String, fare: Int?)?
    private var rideMinCache: [String: Int] = [:]
    var lineRankCache: (rank: [String: Int], pos: [String: Int])?
    /// C82: built once in init (see TransferSearch).
    var suggestIndex: [TransferSuggestIndexEntry] = []

    init(data: TransferCityData, lang: SettingsLanguage) {
        self.data = data
        self.lang = lang
        buildSuggestIndex()
    }

    var city: String { data.city }

    func t(_ key: String, _ vars: [String: String] = [:]) -> String {
        SettingsStrings.t(key, lang: lang, vars: vars)
    }

    /// Web li(arr): pick by language index, empty falls back to [0].
    func li(_ arr: [String]) -> String {
        let i = lang.i18nIndex
        if i < arr.count, !arr[i].isEmpty { return arr[i] }
        return arr.first ?? ""
    }

    /// JS String(number) for t() vars: integral doubles print bare.
    static func jsNum(_ v: Double) -> String {
        if v == v.rounded(), abs(v) < 1e15 { return String(Int(v)) }
        return "\(v)"
    }

    /// Route distance for display: exactly one decimal. km values can
    /// be sums of rounded legs (Notes total), so raw Double printing
    /// leaks binary float noise (18.400000000000002).
    static func kmText(_ v: Double) -> String {
        String(format: "%.1f", v)
    }

    // MARK: Line helpers

    func lineTextColor(_ hex: String, _ key: String?) -> String {
        // 26H04 (user 2026-11-29): Beijing 7/9/13/14/19/22/昌平线/首都机场线
        // badges use dark-blue text.
        if city == "bj", let key = key, ["7", "9", "13", "14", "19", "22", "CP", "AP"].contains(key) {
            return "#0C2C54"
        }
        // Official badge grid (2026-12-02 check): Beijing 11号线
        // (ED796B, luma 0.604) carries WHITE text on the official
        // plate, just past the generic 0.6 threshold.
        if city == "bj", key == "11" {
            return "#ffffff"
        }
        func comp(_ s: Int) -> Double {
            let start = hex.index(hex.startIndex, offsetBy: min(s, hex.count))
            let end = hex.index(start, offsetBy: min(2, hex.distance(from: start, to: hex.endIndex)))
            return Double(Int(hex[start..<end], radix: 16) ?? 0)
        }
        let lum = (0.299 * comp(0) + 0.587 * comp(2) + 0.114 * comp(4)) / 255
        return lum > 0.6 ? "#1a1a1a" : "#ffffff"
    }

    func stationLines(_ name: String) -> [LineBadgeInfo] {
        // Construction gating at the badge source (user
        // 2026-12-13: 丽泽商务区 circled 大兴机场线-京雄快线
        // badge 「不显示」): with 建设图检索 inactive, 22号线/
        // 京雄快线 badges never render — even if this engine
        // still holds the augmented data set built before the
        // switch closed (pages sync on present, but a stale
        // engine must not leak). DAX itself is an operating
        // line: only its operating stations keep the plain
        // 大兴机场线 badge; the merged name and the 丽泽商务区
        // north end are construction-only. Construction mode
        // active = unchanged.
        // 2026-12-23: badge gating follows the 建设图检索
        // switch itself, not the selected map mode, so the
        // homepage from/to badges carry 22号线 etc. whenever
        // the switch is on （红庙「22呢」).
        // 22号线 opens 2026-12-26 (unified): badge shows in
        // ordinary mode from that date.
        let planInactive = city == "bj" && !BjPlanData.switchOn
            && !Dec2026MapSwitch.active
        let constructionInactive = !BjPlanData.switchOn
        // December face (C73): badges are the operating
        // lines plus 22号线 (and 红庙's 14号线) only —
        // 京雄快线 / construction-insertion badges never
        // render here, even on a stale full-construction
        // or packed engine. 建设地图/建设图 unchanged.
        let decFace = BjPlanData.isDec2026Active(city: city)
        if decFace,
           BjPlanData.dec2026ExcludedStationNames.contains(name)
            || data.constructionOnlyStations.contains(name) {
            return []
        }
        // C72: a merged construction-only station （南彩
        // on 15号线 etc.) carries no badge at all once
        // construction search is off, even on a stale
        // augmented engine — it has no operating line.
        if constructionInactive,
           data.constructionOnlyStations.contains(name) {
            return []
        }
        var out: [LineBadgeInfo] = []
        for k in data.lineOrder {
            guard let l = data.lines[k], l.stations.contains(name) else { continue }
            if constructionInactive,
               k.hasPrefix("CON") || k.hasPrefix("BR-")
                || k == "JX" { continue }
            if decFace {
                if k == "JXB" || k == "JX"
                    || k.hasPrefix("CON")
                    || k.hasPrefix("BR-") { continue }
                // 广渠门外's 17号线 is a construction
                // insertion; its operating 7号线 stays.
                if k == "17", name == "广渠门外" { continue }
                if k == "DAX",
                   !BjPlanData.operatingDaxStations
                    .contains(name) { continue }
            }
            if planInactive {
                if k == "22" || k == "JXB" || k == "JX" { continue }
                if k == "DAX" && !BjPlanData.operatingDaxStations.contains(name) {
                    continue
                }
            }
            // User 2026-12-27: 大兴机场以南是京雄快线，
            // 不是大兴机场线 — south stations （永清临空…
            // 雄安城际 + 昝岗支线） badge 京雄快线 only,
            // even on the merged DAX/JXB routing data.
            let jingxiongSouth = city == "bj"
                && (BjPlanData.jingxiong.dropFirst().contains(name)
                    || name == "昝岗")
            let displayName = jingxiongSouth
                && (k == "DAX" || k == "JXB" || k == "JX")
                ? "京雄快线"
                : (((planInactive || decFace)
                    && k == "DAX") ? "大兴机场线" : l.name)
            // Merged branch lines share the main line's name
            // (大兴机场线-京雄快线 + 昝岗支线 JXB, user
            // 2026-12-12 合二为一）: one badge, not two.
            if out.contains(where: { $0.name == displayName }) { continue }
            out.append(LineBadgeInfo(key: k, name: displayName, color: l.color,
                                     text: lineTextColor(l.color, k)))
        }
        // 大兴机场 itself is the DAX/京雄快线 interchange:
        // both badges while construction data is live.
        if city == "bj", name == "大兴机场",
           !planInactive, !decFace,
           out.contains(where: { $0.key == "DAX" }),
           !out.contains(where: { $0.name == "京雄快线" }) {
            let hex = data.lines["DAX"]?.color ?? "004E9B"
            out.append(LineBadgeInfo(
                key: "JX", name: "京雄快线", color: hex,
                text: lineTextColor(hex, "JX")))
        }
        return out
    }

    /// Search-scene badges (user 2026-12-13 「就搜索里边
    /// 不显示」): in search surfaces only — transfer-page
    /// from/to selected-station badge rows and suggestion
    /// candidate rows — construction-line badges never show,
    /// even with 建设图检索 on （丽泽商务区 shows 14/16 only,
    /// no 大兴机场线-京雄快线）. Operating DAX stations
    /// （草桥/大兴新城/大兴机场） keep the plain 大兴机场线
    /// badge. A station served only by construction lines
    /// （平谷 22号线、雄安城际 京雄快线） keeps its badge so
    /// the candidate row is never badgeless. Non-search
    /// scenes （车站详情/地图卡/路线/通长/集结点） keep using
    /// stationLines, where construction mode shows the
    /// merged badge normally; construction-off gating for
    /// every scene stays in stationLines.
    func searchStationLines(_ name: String) -> [LineBadgeInfo] {
        let all = stationLines(name)
        // C61 (user 2026-12-22): with 建设地图 /
        // 2026年12月线网图 (construction search) on,
        // search surfaces DO carry the construction
        // badges (运河商务区 shows 22号线 too) —
        // reversing the 2026-12-13 hide-in-search
        // rule for the construction-on state only.
        // Off = unchanged below.
        if BjPlanData.switchOn
            || BjPlanData.isDec2026Active(city: city) {
            // The homepage engine may hold operating-only
            // data (map mode not 建设图/建设地图), so append
            // any construction badge the data lacks —
            // badge only, never routable/searchable here.
            var out = all
            func add(_ key: String, _ name: String,
                     _ color: String) {
                guard !out.contains(where: {
                    $0.key == key || $0.name == name
                }) else { return }
                out.append(LineBadgeInfo(
                    key: key, name: name, color: color,
                    text: lineTextColor(color, key)))
            }
            if city == "bj", BjPlanData.line22.contains(name) {
                add("22", "22号线", "F4C1CA")
            }
            // Unopened west segment badges 22号线 only
            // on a live construction face （建设图/
            // 建设地图）, never on the ordinary/
            // December face (user 2026-12-27: 建设地图
            // 乘车东大桥缺22号线）.
            if city == "bj",
               BjPlanData.line22WestConstruction.contains(name),
               BjPlanData.isActive(city: city)
                || ConstructionMap48.isSearchActive(city: city) {
                add("22", "22号线", "F4C1CA")
            }
            // December face: 22号线 is the only addition —
            // no packed construction badges (C73).
            if BjPlanData.isDec2026Active(city: city) {
                return out
            }
            for (i, packed) in ConstructionMap48
                .packedLines(city: city).enumerated() {
                guard packed.stations.contains(where: {
                    $0.name == name
                }) else { continue }
                // Ride/search copy already carries the real
                // CON/BR badges (actual keys) via
                // stationLines; appending packed-index
                // badges would duplicate them under
                // possibly wrong keys (segment-suffix
                // display names do not dedupe by name).
                // Operating-only data has no such line, so
                // every packed badge still appends there.
                if data.lineOrder.contains(where: { k in
                    (k.hasPrefix("CON") || k.hasPrefix("BR-"))
                        && (data.lines[k]?.stations
                            .contains(name) ?? false)
                }) { continue }
                if city == "bj" {
                    // C72: extension/remodel stations badge
                    // the existing line they merged into,
                    // new lines badge their 定案名
                    // (21/28/101/20号线/京雄快线）; 福寿岭/
                    // 亦庄联络线 carry no badge at all.
                    guard let display = ConstructionMap48
                        .beijingDisplayName(packed: packed.line)
                    else { continue }
                    let target = ConstructionMap48
                        .beijingMergeTargetKey(packed: packed.line)
                    let key = target
                        ?? (packed.line.hasPrefix("京雄快线")
                            ? "JX" : "CON\(i)")
                    add(key, display,
                        target.flatMap { data.lines[$0]?.color }
                            ?? ConstructionMap48.searchColorHex(
                                city: city, packed: packed,
                                base: data))
                } else if let display = ConstructionMap48
                    .badgeLineName(city: city,
                                   packed: packed.line) {
                    // Line name only on the badge (user
                    // 2026-12-27 「标志就写线路」), same
                    // as the 建设地图 station card.
                    add("CON\(i)", display,
                        ConstructionMap48.searchColorHex(
                            city: city, packed: packed, base: data))
                }
            }
            return out
        }
        func isConstruction(_ ln: LineBadgeInfo) -> Bool {
            ln.key.hasPrefix("CON")
                || ln.key.hasPrefix("BR-")
                || ln.key == "22" || ln.key == "JXB"
                || ln.key == "JX"
                || (ln.key == "DAX"
                    && !BjPlanData.operatingDaxStations.contains(name))
        }
        let kept = all.filter { !isConstruction($0) }.map { ln -> LineBadgeInfo in
            // 草桥 etc.: merged name -> plain operating name.
            guard ln.key == "DAX", ln.name != "大兴机场线" else { return ln }
            return LineBadgeInfo(key: ln.key, name: "大兴机场线",
                                 color: ln.color, text: ln.text)
        }
        return kept.isEmpty ? all : kept
    }

    /// Deferred-opening stations （暂缓开通， user 2026-12-12:
    /// 写暂缓开通 + 虚线圆形；supersedes the same-day
    /// 不要显示暂缓开通 reversal): trains pass through but
    /// the station is not open on that line. Beijing list:
    /// construction-inserted stations on operating lines
    /// （陶然桥14号线、八角游乐园1号线、老观里亦庄T1、
    /// 台湖西亦庄线）. B63: 九号村 is an operating T1
    /// station and 经海路/同济南路/荣京东街 are not T1
    /// stations at all (real T1 = 14 stations), so none
    /// of the four is deferred any more; 老观里 stays.
    /// 红庙 is NOT listed (user 2026-12-13 去掉）:
    /// it only appears with construction mode on, where the
    /// 14号线 station opens together with 22号线， so no
    /// deferred label on its 14号线 rows / diagram.
    /// Line-specific: 经海路 on 亦庄线 is
    /// open. Construction-map
    /// deferred stations (user 2026-12-13: 车站要按建设图中
    /// 暂缓开通标暂缓开通）: the 建设图 source
    /// (RMP_1797072892226.json) marks exactly six stations
    /// open=false — 陶然桥/老观里 (already above) plus
    /// 昝岗/雄州/大学/金融岛 on 大兴机场线-京雄快线.
    /// 昝岗 carries both keys: JXB in station detail / list,
    /// DAX in the merged-line diagram / web list.
    static let deferredLineKeys: [String: [String: [String]]] = [
        "bj": [
            "陶然桥": ["14"], "八角游乐园": ["1"],
            "老观里": ["T1"], "台湖西": ["YZ"],
            "昝岗": ["JXB", "DAX"], "雄州": ["DAX", "JX"],
            "大学": ["DAX", "JX"], "金融岛": ["DAX", "JX"],
            "广渠门外": ["17"],
        ],
    ]

    func isDeferred(station: String, lineKey: String?) -> Bool {
        // December face (C73): none of these construction
        // stations/lines is present there （广渠门外 shows
        // as its operating 7号线 station only).
        if BjPlanData.isDec2026Active(city: city) { return false }
        guard let byStation = Self.deferredLineKeys[city],
              let keys = byStation[station] else { return false }
        if let lineKey = lineKey { return keys.contains(lineKey) }
        return true
    }

    /// Construction-closed stations （施工封闭， red label —
    /// user 2026-12-13: 八角游乐园应该标施工封闭，标红色字）.
    /// 八角游乐园 stays in deferredLineKeys so the dashed
    /// circle marker keeps rendering everywhere; label
    /// sites check this first and show red 施工封闭 instead
    /// of grey 暂缓开通.
    static let constructionClosedLineKeys: [String: [String: [String]]] = [
        "bj": ["八角游乐园": ["1"]],
    ]

    func isConstructionClosed(station: String, lineKey: String?) -> Bool {
        if BjPlanData.isDec2026Active(city: city) { return false }
        guard let byStation = Self.constructionClosedLineKeys[city],
              let keys = byStation[station] else { return false }
        if let lineKey = lineKey { return keys.contains(lineKey) }
        return true
    }

    /// Timetable display gate (user 2026-12-18 「封闭的
    /// 车站应该没有时刻表」「暂缓开通的车站应该也没有
    /// 时刻表」): a construction-closed or deferred-opening
    /// station on that line shows no minutes / first-last /
    /// next trains anywhere — only the red bilingual
    /// 施工封闭 / 暂缓开通 prompt. Display layer only: the
    /// harvested poster minutes stay in the data files
    /// and internal derivation (passing
    /// trains, anchors) is untouched. Construction lines
    /// as a whole keep their estimated first/last
    /// (22号线 / 京雄快线 non-deferred stations return
    /// nil here); only the deferred stations on them
    /// （昝岗 / 雄州 / 大学 / 金融岛 / 丽泽商务区 on
    /// DAX·JXB) are gated, per line — 丽泽商务区
    /// 14/16号线 stay normal.
    enum TimetableHiddenReason {
        case constructionClosed
        case deferred
        var labelKey: String {
            switch self {
            case .constructionClosed: return "tt.constructionClosed"
            case .deferred: return "tt.deferred"
            }
        }
    }

    func timetableHiddenReason(station: String,
                               lineKey: String?)
        -> TimetableHiddenReason? {
        if isConstructionClosed(station: station,
                                lineKey: lineKey) {
            return .constructionClosed
        }
        if isDeferred(station: station, lineKey: lineKey) {
            return .deferred
        }
        return nil
    }

    /// Route boards/alights/transfers at a deferred-opening
    /// station on the deferred line （丽泽商务区 on DAX,
    /// user 2026-12-13 「大兴机场线丽泽商务区也没开」):
    /// passing through mid-segment is fine, using it as a
    /// segment endpoint is not rideable today.
    func routeUsesDeferredStop(_ r: RouteOption) -> Bool {
        r.segments.contains { seg in
            !seg.virtual
                && (isDeferred(station: seg.from, lineKey: seg.line)
                    || isDeferred(station: seg.to, lineKey: seg.line))
        }
    }

    /// Airport-line detour (user 2026-12-13 「不予推荐」):
    /// a route riding AP/DAX/JXB although neither endpoint
    /// is an airport-line station and the user did not pin
    /// that line — e.g. 木樨地->牛街 via 丽泽商务区-草桥.
    func routeAirportDetour(_ r: RouteOption) -> Bool {
        guard let first = r.segments.first, let last = r.segments.last else { return false }
        let airportLines: Set<String> = ["AP", "DAX", "JXB"]
        guard r.segments.contains(where: { airportLines.contains($0.line) }) else { return false }
        if let fl = fromLineKey, airportLines.contains(fl) { return false }
        if let tl = toLineKey, airportLines.contains(tl) { return false }
        let airportStations: Set<String> = [
            "丽泽商务区", "草桥", "大兴新城", "大兴机场",
            "2号航站楼", "3号航站楼", "永清临空", "霸州开发区",
            "雄安", "雄州", "大学", "金融岛", "雄安城际", "昝岗"]
        return !airportStations.contains(first.from)
            && !airportStations.contains(last.to)
    }

    /// Garbage-route tier (user 2026-12-13 「把这种特别
    /// 垃圾的方案去掉」, superseding the same-day
    /// 「不予推荐」 demotion): tier > 0 routes are not
    /// shown at all — findRoutes' add() drops them, so
    /// they never occupy a candidate slot. Tier 2 boards/
    /// alights/transfers at a deferred-opening station
    /// (not rideable); tier 1 detours via an airport line
    /// although neither endpoint is an airport-line
    /// station and the user did not pin that line. The
    /// tier/text/sort plumbing stays as a safety net for
    /// user-specified merged/custom routes that bypass
    /// findRoutes.
    func routeDemoteTier(_ r: RouteOption) -> Int {
        if routeUsesDeferredStop(r) { return 2 }
        if routeAirportDetour(r) { return 1 }
        return 0
    }

    func lineNameByKey(_ key: String) -> String {
        if let ln = data.lines[key] { return ln.name.isEmpty ? key : ln.name }
        return key
    }

    func lineKeyByName(_ name: String) -> String {
        for k in data.lineOrder where data.lines[k]?.name == name { return k }
        return ""
    }

    /// 26H08 (user 2026-11-29): English names for named lines —
    /// badge English subtitles and en-mode display names use
    /// these instead of "Line <code>" (web LINE_EN_NAMES).
    /// Airport lines keep their I18N keys; 燕房线 spelling per user.
    static let lineEnNames: [String: String] = [
        "S1线": "S1 Line",
        "西郊线": "Xijiao Line",
        "亦庄线": "Yizhuang Line",
        "亦庄T1线": "Yizhuang T1 Line",
        "昌平线": "Changping Line",
        "房山线": "Fangshan Line",
        "燕房线": "Yanfang Line",
        "京雄快线": "Beijing-Xiongan Express",
        "京雄快线支线": "Beijing-Xiongan Express Branch",
        "大兴机场线-京雄快线": "Daxing Airport Express-Beijing-Xiongan Express",
        "大兴机场线-京雄快线支线": "Daxing Airport Express-Beijing-Xiongan Express Branch",
        "港島綫": "Island Line",
        "觀塘綫": "Kwun Tong Line",
        "荃灣綫": "Tsuen Wan Line",
        "將軍澳綫": "Tseung Kwan O Line",
        "將軍澳綫康城支綫": "Tseung Kwan O Line",
        "南港島綫": "South Island Line",
        "東涌綫": "Tung Chung Line",
        "迪士尼綫": "Disneyland Resort Line",
        "東鐵綫": "East Rail Line",
        "東鐵綫落馬洲支綫": "East Rail Line",
        "屯馬綫": "Tuen Ma Line",
        "機場快綫": "Airport Express",
        "机场捷运": "Airport MRT",
    ]

    /// Display name with the 试乘中 tag for trial-ride lines
    /// (routes.json "trial": true — Xiamen Lines 4/6, user
    /// 2026-12-05). Badges keep the plain name (badgeParts reads
    /// the raw data name, never this).
    func lineName(_ name: String, _ key: String?) -> String {
        let base = lineNameBase(name, key)
        if base.isEmpty { return base }
        let k = (key?.isEmpty == false) ? key! : lineKeyByName(name)
        if data.lines[k]?.trial == true { return base + t("line.trial") }
        return base
    }

    func lineNameBase(_ name: String, _ key: String?) -> String {
        if name.isEmpty { return "" }
        if name == "磁浮线" { return t("line.maglev") }
        if name == "磁浮快线" { return t("line.maglevExpress") }
        if name == "市域机场线" { return t("line.airport") }
        if name == "大兴机场线" { return t("line.daxingAirport") }
        if name == "首都机场线" { return t("line.capitalAirport") }
        // 26H08 (user 2026-11-29): Beijing Line 1 / 4 display
        // names merge their through-running sections — display
        // only, data keys unchanged (web lineName).
        if city == "bj", name == "1号线" {
            return lang.usesLatinNames ? "Line 1-Batong Line" : (lang == .zhHant ? transferToHant("1号线-八通线") : "1号线-八通线")
        }
        if city == "bj", name == "4号线" {
            return lang.usesLatinNames ? "Line 4-Daxing Line" : (lang == .zhHant ? transferToHant("4号线-大兴线") : "4号线-大兴线")
        }
        if lang.usesLatinNames, let en = TransferEngine.lineEnNames[name] { return en }
        if let m = TransferEngine.numberedLineMatch(name) {
            if lang.usesLatinNames { return "Line " + m.num + (m.branch ? " Branch" : "") }
            if lang == .zhHant { return transferToHant(name) }
            return name
        }
        if lang == .zhHant { return transferToHant(name) }
        return name
    }

    /// ^(\d+)号线（支线）?$  (web lineName regex).
    static func numberedLineMatch(_ name: String) -> (num: String, branch: Bool)? {
        var digits = ""
        var idx = name.startIndex
        while idx < name.endIndex, name[idx].isNumber {
            digits.append(name[idx])
            idx = name.index(after: idx)
        }
        guard !digits.isEmpty else { return nil }
        let rest = String(name[idx...])
        if rest == "号线" { return (digits, false) }
        if rest == "号线支线" { return (digits, true) }
        return nil
    }

    /// Web badgeParts: numeric lines split into number / 号线 / Line N;
    /// named lines render as one run.
    func badgeParts(lineKey: String, lineName name0: String?) -> BadgeParts {
        var name = name0 ?? ""
        var key = lineKey
        if name.isEmpty, !key.isEmpty { name = lineNameByKey(key) }
        if key.isEmpty, !name.isEmpty { key = lineKeyByName(name) }
        var left = "", top = "", bottom = ""
        var isNumbered = false
        // ^(\d+)号线(.*)$
        var digits = ""
        var idx = name.startIndex
        while idx < name.endIndex, name[idx].isNumber {
            digits.append(name[idx])
            idx = name.index(after: idx)
        }
        if !digits.isEmpty, String(name[idx...]).hasPrefix("号线") {
            isNumbered = true
            left = digits
            let suffix = String(name[idx...].dropFirst(2))
            top = "号线" + suffix
            bottom = "Line " + digits
            // 26H08 (user 2026-11-29): Beijing merged display
            // names (see lineName).
            if city == "bj", suffix.isEmpty, digits == "1" {
                top = "号线-八通线"
                bottom = "Line 1-Batong Line"
            } else if city == "bj", suffix.isEmpty, digits == "4" {
                top = "号线-大兴线"
                bottom = "Line 4-Daxing Line"
            }
        } else if name.hasSuffix("线") || key.hasPrefix("CON") {
            // Construction lines carry internal CONn keys
            // (PlanData.augmentedForSearch) — never show the
            // key on the badge (user 2026-12-20 crossed out
            // CON8/CON9/CON10/CON15 and "Line CON3"): the
            // full line name is the badge, English subtitle
            // only when a real one is known (lineEnNames
            // below), otherwise blank.
            left = name
            top = ""
            bottom = key.hasPrefix("CON") ? "" : "Line " + key
        } else {
            left = key
            top = name
            bottom = "Line " + key
        }
        // Airport lines have official English names — the badge's
        // English subtitle (always English, like "Line 5") must
        // use them, not "Line AP" / "Line DAX" (user 2026-11-29).
        if key == "AP" || name == "首都机场线" {
            bottom = "Capital Airport Express"
        } else if name == "大兴机场线" || (key == "DAX" && !name.contains("京雄")) {
            bottom = "Daxing Airport Express"
        } else if let en = TransferEngine.lineEnNames[name] {
            bottom = en
        }
        if lang == .zhHant {
            left = transferToHant(left)
            top = transferToHant(top)
        }
        return BadgeParts(left: left, top: top, bottom: bottom, named: !isNumbered)
    }

    func badgeParts(_ line: LineBadgeInfo) -> BadgeParts {
        badgeParts(lineKey: line.key, lineName: line.name)
    }

    /// 26H08 (user 2026-11-29): sub-line badge definitions for
    /// Beijing's through-running sections — 八通线 (Line 1 red,
    /// Batong Line) east of 四惠东， 大兴线 (Line 4 teal, Daxing
    /// Line) south of 公益西桥. Display only: data line keys stay
    /// '1' / '4'. A segment fully inside the section (both
    /// endpoints at or past the boundary station in the line's
    /// station order) gets the sub-line badge; a segment spanning
    /// the boundary keeps the merged 1号线-八通线 / 4号线-大兴线
    /// badge (web segBadgeParts).
    func segBadgeParts(_ seg: RouteSegment) -> BadgeParts {
        if city == "bj", !seg.virtual {
            var sub: (boundary: String, name: String, en: String)?
            if seg.line == "1" { sub = ("四惠东", "八通线", "Batong Line") }
            else if seg.line == "4" { sub = ("公益西桥", "大兴线", "Daxing Line") }
            if let sub = sub {
                let sts = data.lines[seg.line]?.stations ?? []
                if let bi = sts.firstIndex(of: sub.boundary),
                   let fi = sts.firstIndex(of: seg.from),
                   let ti = sts.firstIndex(of: seg.to),
                   min(fi, ti) >= bi {
                    let left = lang == .zhHant ? transferToHant(sub.name) : sub.name
                    return BadgeParts(left: left, top: "", bottom: sub.en, named: true)
                }
            }
        }
        return badgeParts(lineKey: seg.line, lineName: seg.name)
    }

    // MARK: Station display names

    func stName(_ st: TransferStation?) -> String {
        guard let st = st else { return "" }
        if lang.usesLatinNames { return transferTitlePy(st.py) }
        if lang == .zhHant { return transferToHant(st.n) }
        return st.n
    }

    func stNameStr(_ name: String) -> String {
        if lang == .zhHant { return transferToHant(name) }
        if lang.usesLatinNames {
            let p = pyFor(name)
            return p.isEmpty ? name : transferTitlePy(p)
        }
        return name
    }

    /// Direction-copy station name （开往X方向 / X方向）,
    /// user 2026-12-17: only a railway station's name takes
    /// a trailing 站 （西直门 -> 西直门站； 朝阳站 stays one
    /// 站， never 站站）; ordinary termini take none
    /// （东坝北方向， not 东坝北站方向）. Loop directions
    /// （内环/外环） are written as the NEXT station from
    /// `station` on `lineKey`, same railway rule; without
    /// that context the ring name stands as-is. Airport
    /// entries in the railway table （大兴机场/航站楼） are
    /// not railway stations and never take the suffix.
    func dirStationStr(_ direction: String,
                       lineKey: String? = nil,
                       station: String? = nil) -> String {
        var raw = direction
        if raw == "内环" || raw == "外环" {
            guard let lineKey, let station,
                  let line = data.lines[lineKey],
                  let forwardInner = Self.ringForwardIsInner[city]?[lineKey],
                  let idx = line.stations.firstIndex(of: station),
                  line.stations.count > 1
            else { return stNameStr(raw) }
            let forward = (raw == "内环") == forwardInner
            let n = line.stations.count
            raw = forward ? line.stations[(idx + 1) % n]
                          : line.stations[(idx - 1 + n) % n]
        }
        let s = stNameStr(raw)
        guard !lang.usesLatinNames,
              !raw.hasSuffix("站"),
              !raw.hasSuffix("）"), !raw.hasSuffix(")"),
              !raw.contains("机场"), !raw.contains("航站楼"),
              (TransferTables.railwayStations[city] ?? []).contains(raw)
        else { return s }
        return s + "站"
    }

    /// 「目前约已到达{y}」 station name: exactly one trailing
    /// 站 in Chinese — 北京西站 stays 北京西站 (never 北京西站站,
    /// user 2026-12-17), 通州北关 gains one （通州北关站）.
    /// Latin-name languages take the plain name, no suffix.
    func arrivedStationStr(_ name: String) -> String {
        let s = stNameStr(name)
        if lang.usesLatinNames || s.hasSuffix("站") { return s }
        return s + "站"
    }

    /// Next-train sentence wording (user 2026-12-17
    /// 「以XX为终点的列车即将进站」): the base key's
    /// template names {d} as the train's terminus, so {d}
    /// is the actual terminus — a short-route train's own
    /// terminus when known. Loop directions name the NEXT
    /// station (see dirStationStr), which is not a
    /// terminus, and a short-route train with no known
    /// terminus must not claim the full-route terminus:
    /// both take the base key's ".loop" variant
    /// （开往{d}方向的列车） instead.
    func nextTrainWording(base: String, direction: String,
                          lineKey: String? = nil,
                          station: String? = nil,
                          shortTerminus: String? = nil,
                          isShort: Bool = false)
        -> (key: String, d: String) {
        if let term = shortTerminus, !term.isEmpty,
           term != "始发空车" {
            return (base, dirStationStr(term))
        }
        if direction == "内环" || direction == "外环" || isShort {
            return (base + ".loop",
                    dirStationStr(direction, lineKey: lineKey,
                                  station: station))
        }
        return (base, dirStationStr(direction, lineKey: lineKey,
                                    station: station))
    }

    func pyFor(_ name: String) -> String {
        data.stationByName[name]?.py ?? ""
    }

    /// Official English station name from the data's `en`
    /// field, cleaned for display under the station-card
    /// title （首经贸 -> Capital Univ. of Economics &
    /// Business). Nil when the data has no English name —
    /// never invented, never an empty pair of parentheses
    /// (some en values carry "()" / newlines from the map
    /// export; both are stripped).
    func stationEnglishName(_ name: String) -> String? {
        guard let en = data.stationByName[name]?.en else { return nil }
        var s = en.replacingOccurrences(of: "\n", with: " ")
        s = s.replacingOccurrences(of: "()", with: "")
        s = s.replacingOccurrences(of: "（）", with: "")
        s = s.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        if s.isEmpty || s == name { return nil }
        return s
    }

    func stSub(_ st: TransferStation) -> String {
        // Alias English is search-only, never a subtitle
        // (通州北关 shows Tongzhou Beiguan only; construction
        // map keeps 运河商务区 / Canal Business District).
        st.en.isEmpty ? st.py : st.en
    }

    // MARK: Time helpers

    func toMin(_ s: String?) -> Int? {
        guard let s = s, !s.isEmpty else { return nil }
        let p = s.split(separator: ":", omittingEmptySubsequences: false)
        guard p.count == 2, let h = Int(p[0]), let m = Int(p[1]) else { return nil }
        return h * 60 + m
    }

    func parseDateTime(_ dateStr: String?, _ timeStr: String?) -> Date? {
        guard let dateStr = dateStr, let timeStr = timeStr else { return nil }
        let p = dateStr.split(separator: "-", omittingEmptySubsequences: false)
        let q = timeStr.split(separator: ":", omittingEmptySubsequences: false)
        guard p.count == 3, q.count == 2,
              let y = Int(p[0]), let mo = Int(p[1]), let d = Int(p[2]),
              let h = Int(q[0]), let mi = Int(q[1]) else { return nil }
        var c = DateComponents()
        c.year = y; c.month = mo; c.day = d; c.hour = h; c.minute = mi; c.second = 0
        return Calendar.current.date(from: c)
    }

    /// The search-condition departure moment (searchDate +
    /// departTime), or nil when departing now (no condition set).
    /// Route-detail estimates that answer "at my planned time"
    /// use this; live answers fall back to Date().
    func conditionMoment() -> Date? {
        guard let dt = departTime, !dt.isEmpty else { return nil }
        return departBase()
    }

    func departBase() -> Date {
        guard let dt = departTime, !dt.isEmpty else { return Date() }
        let p = dt.split(separator: ":", omittingEmptySubsequences: false)
        guard p.count == 2, let h = Int(p[0]), let mi = Int(p[1]) else { return Date() }
        var d = Date()
        if let sd = searchDate, !sd.isEmpty, let parsed = parseDateTime(sd, "00:00") {
            d = parsed
        }
        var c = Calendar.current.dateComponents([.year, .month, .day], from: d)
        c.hour = h; c.minute = mi; c.second = 0
        return Calendar.current.date(from: c) ?? d
    }

    func fmtDate(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    func fmtTime(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    // MARK: Walk links (routable different-name virtual transfers)

    struct WalkLink {
        var a: String
        var aLines: [String]
        var b: String
        var bLines: [String]
    }

    func virtualLinks() -> [WalkLink] {
        var out: [WalkLink] = []
        // JS iterates `for (var k in T)` — insertion order of the
        // transfers object. Dictionary order is not guaranteed; the
        // walk links only add adjacency entries, and adjacency order
        // can affect Dijkstra tie-breaking. transfers.json key order
        // is preserved at load into `transferOrder`.
        for k in data.transferOrder {
            guard let info = data.transfers[k], let other = info.other, info.routable else { continue }
            out.append(WalkLink(a: k, aLines: info.lines, b: other, bLines: info.otherLines))
        }
        return out
    }

    func walkStepKeys() -> Set<String> {
        var s = Set<String>()
        for l in virtualLinks() {
            for bl in l.bLines { s.insert(l.a + "|" + l.b + "|" + bl) }
            for al in l.aLines { s.insert(l.b + "|" + l.a + "|" + al) }
        }
        return s
    }

    func walkMinutesFor(_ a: String, _ b: String) -> Int {
        // Same-name out-of-gate pair （木樨地 1<->16): the
        // registry entry is keyed by the station itself.
        if a == b, let e = data.transfers[a], e.other == nil,
           let w = e.walkMin { return w }
        if let e = data.transfers[a], e.other == b, let w = e.walkMin { return w }
        if let e2 = data.transfers[b], e2.other == a, let w = e2.walkMin { return w }
        return 0
    }

    // MARK: findRoute (Dijkstra over (station, line))

    enum RouteMode { case time, fewest, shortest }

    /// User 2026-12-26 「22-6优先推荐运河商务区换乘」:
    /// 6号线/22号线 interchange at both 运河商务区 and
    /// 北运河东； the 运河商务区 transfer is the lift
    /// fast-transfer (see TransferLabels fast table), so
    /// routes changing 6⇔22 there are preferred in
    /// routing cost and in Recommended order — bounded,
    /// never forced when the detour is large (e.g.
    /// 平谷→潞城 still changes at 北运河东）. Displayed
    /// minutes are untouched; this is a preference key,
    /// not a fabricated transfer time.
    static func transfers62AtYunhe(_ r: RouteOption) -> Bool {
        guard r.segments.count >= 2 else { return false }
        for i in 1..<r.segments.count {
            let a = r.segments[i - 1].line, b = r.segments[i].line
            if r.segments[i].from == "运河商务区",
               Set([a, b]) == ["6", "22"] { return true }
        }
        return false
    }

    static func transfers62Elsewhere(_ r: RouteOption) -> Bool {
        guard r.segments.count >= 2 else { return false }
        for i in 1..<r.segments.count {
            let a = r.segments[i - 1].line, b = r.segments[i].line
            if r.segments[i].from != "运河商务区",
               Set([a, b]) == ["6", "22"] { return true }
        }
        return false
    }

    func findRoute(fromName: String, toName: String, mode: RouteMode = .time,
                   banned: [String]? = nil, fromLine: String? = nil,
                   toLine: String? = nil, passThrough: Bool = false,
                   ringPin: [String: String]? = nil) -> RouteOption? {
        let bannedSet = Set(banned ?? [])
        var adj: [String: [(String, String)]] = [:]
        for e in data.edges {
            adj[e.0, default: []].append((e.1, e.2))
            adj[e.1, default: []].append((e.0, e.2))
        }
        let walkKeys = walkStepKeys()
        for l in virtualLinks() {
            for bl in l.bLines { adj[l.a, default: []].append((l.b, bl)) }
            for al in l.aLines { adj[l.b, default: []].append((l.a, al)) }
        }
        func costOf(_ stops: Int, _ transfers: Int) -> Int {
            switch mode {
            case .fewest: return transfers * 1000 + stops
            case .shortest: return stops
            case .time: return stops * 2 + transfers * 5
            }
        }
        struct State {
            var cost: Int; var stops: Int; var transfers: Int
            var st: String; var ln: String?
            var path: [(String, String?)]
            var extra: Int
            /// Preference bias (运河商务区 6⇔22, see
            /// transfers62AtYunhe): routing cost only,
            /// never folded into displayed minutes.
            var bias: Int = 0
        }
        var queue: [State] = [State(cost: 0, stops: 0, transfers: 0, st: fromName, ln: nil,
                                    path: [(fromName, nil)], extra: 0)]
        var best: [String: Int] = [:]
        while !queue.isEmpty {
            // JS: queue.sort by cost (stable) + shift. First-minimum
            // linear scan over the push-ordered array is equivalent.
            var mi = 0
            for i in 1..<queue.count where queue[i].cost < queue[mi].cost { mi = i }
            let cur = queue.remove(at: mi)
            let key = cur.st + "|" + (cur.ln ?? "null")
            if let b = best[key], b <= cur.cost { continue }
            best[key] = cur.cost
            if cur.st == toName, toLine == nil || cur.ln == toLine {
                var segs: [RouteSegment] = []
                for i in 1..<cur.path.count {
                    let s = cur.path[i].0
                    let l = cur.path[i].1 ?? ""
                    if walkKeys.contains(cur.path[i - 1].0 + "|" + s + "|" + l) {
                        segs.append(RouteSegment(line: "VT", name: "", color: "8a8a8a",
                                                 text: "#ffffff", from: cur.path[i - 1].0,
                                                 to: s, stops: 0, virtual: true))
                    } else if !segs.isEmpty, segs[segs.count - 1].line == l {
                        segs[segs.count - 1].to = s
                        segs[segs.count - 1].stops += 1
                    } else {
                        let hex = data.lines[l]?.color ?? ""
                        var seg = RouteSegment(line: l, name: data.lines[l]?.name ?? "",
                                               color: hex, text: lineTextColor(hex, l),
                                               from: cur.path[i - 1].0, to: s, stops: 1,
                                               virtual: false)
                        // Cross-line through running: the line
                        // switch at the shared station rides the
                        // same train — not a transfer.
                        if let prev = segs.last, !prev.virtual,
                           let pair = throughPairAt(lineA: prev.line, lineB: l,
                                                    station: seg.from) {
                            var ok = true
                            if let w = pair.window {
                                let elapsed = segs.reduce(0) { $0 + $1.stops } * 2
                                    + (segs.count - 1) * 5 + cur.extra
                                let m = Int(svcContext(for: departBase()).svcMin) + elapsed
                                ok = (m % 1440) >= w.0 && (m % 1440) <= w.1
                            }
                            seg.through = ok
                        }
                        segs.append(seg)
                    }
                }
                var nTransfers = segs.count - 1
                for wi in 0..<segs.count where segs[wi].virtual && wi > 0 && wi < segs.count - 1 {
                    nTransfers -= 1
                }
                for wi in 1..<segs.count where segs[wi].through {
                    nTransfers -= 1
                }
                if segs.count == 1, segs[0].virtual { nTransfers = 1 }
                return RouteOption(stops: cur.stops, transfers: nTransfers, segments: segs,
                                   minutes: segs.reduce(0) { $0 + segRideMinutes($1) } + nTransfers * 5 + cur.extra,
                                   stations: cur.path.map { $0.0 })
            }
            if cur.st == toName, !passThrough { continue }
            for nb in adj[cur.st] ?? [] {
                if bannedSet.contains(nb.0) { continue }
                if cur.ln == nil, let fl = fromLine, nb.1 != fl { continue }
                // Ring-direction pin （备忘录 10内环/10外环）: on a
                // pinned loop line only edges running in the
                // pinned ring may be taken, by the shared
                // per-line orientation table (array order is
                // 内环 on some loops, 外环 on others — B01).
                if let pin = ringPin?[nb.1], isLoopLineKey(nb.1) {
                    if loopRing(nb.1, cur.st, nb.0) != pin { continue }
                }
                let isWalk = walkKeys.contains(cur.st + "|" + nb.0 + "|" + nb.1)
                var isTransfer = isWalk || (cur.ln != nil && nb.1 != cur.ln)
                // Cross-line through running: switching lines
                // at the pair's shared station is not a
                // transfer (no +5, no count). Jinan's pair is
                // windowed (06:00–20:00) — judged on the
                // estimated boundary minute; anchoredLegs
                // re-checks precisely.
                if isTransfer, !isWalk, let cl = cur.ln,
                   let pair = throughPairAt(lineA: cl, lineB: nb.1, station: cur.st) {
                    var ok = true
                    if let w = pair.window {
                        let elapsed = cur.stops * 2 + cur.transfers * 5 + cur.extra
                        let m = Int(svcContext(for: departBase()).svcMin) + elapsed
                        ok = (m % 1440) >= w.0 && (m % 1440) <= w.1
                    }
                    if ok { isTransfer = false }
                }
                let nStops = cur.stops + (isWalk ? 0 : 1)
                let nTransfers = cur.transfers + (isTransfer ? 1 : 0)
                let wm = isWalk ? walkMinutesFor(cur.st, nb.0) : 0
                var nExtra = cur.extra + (wm > 5 ? wm - 5 : 0)
                // Same-name out-of-gate transfer: cost the real
                // walk (transfer-times out.min / transfers.json
                // walkMin), not the flat 5 — the old flat cost
                // underestimated 木樨地/大钟寺-style routes and
                // let them outrank in-station ones.
                if isTransfer, !isWalk, let cl = cur.ln {
                    var outMin: Int? = nil
                    if let est = data.bjTransferTimes?[cur.st]?[cl + ">" + nb.1],
                       est.out, let m = est.min {
                        outMin = m
                    } else if let info = data.transfers[cur.st], info.other == nil,
                              let w = info.walkMin,
                              info.lines.contains(cl), info.lines.contains(nb.1) {
                        outMin = w
                    }
                    if let om = outMin, om > 5 { nExtra += om - 5 }
                }
                // 运河商务区 6⇔22 preference (user
                // 2026-12-26): −6 cost-minutes in time mode
                // (−3 stops-equivalent in fewest; shortest
                // stays pure stops), enough to beat the
                // 北运河东 change on parallel-section trips
                // （红庙→潞城： 2 stops longer via 运河商务区）
                // but not a large detour （平谷→潞城）.
                var nBias = cur.bias
                if isTransfer, !isWalk, data.city == "bj",
                   cur.st == "运河商务区", let cl = cur.ln,
                   Set([cl, nb.1]) == ["6", "22"] {
                    switch mode {
                    case .time: nBias -= 6
                    case .fewest: nBias -= 3
                    case .shortest: break
                    }
                }
                let nCost = costOf(nStops, nTransfers) + (mode == .time ? nExtra : 0) + nBias
                queue.append(State(cost: nCost, stops: nStops, transfers: nTransfers,
                                   st: nb.0, ln: nb.1, path: cur.path + [(nb.0, nb.1)],
                                   extra: nExtra, bias: nBias))
            }
        }
        // 26G135 pinned-arrival retry (see web comment).
        if !passThrough, toLine != nil {
            return findRoute(fromName: fromName, toName: toName, mode: mode,
                             banned: banned, fromLine: fromLine, toLine: toLine,
                             passThrough: true, ringPin: ringPin)
        }
        return nil
    }

    /// Strict dominance on (total minutes incl. first-train
    /// waiting, transfers, km): no worse in any of the three
    /// and strictly better in at least one. km
    /// must be known on both sides (routeKm nil = unmeasurable,
    /// never dominates and is never dominated).
    static func strictlyDominates(_ a: RouteOption, _ b: RouteOption,
                                  total: (RouteOption) -> Int = { $0.minutes }) -> Bool {
        // 运河商务区 6⇔22 preference (user 2026-12-26):
        // a 北运河东-change route never dominance-jumps
        // ahead of the preferred 运河商务区-change route
        // the Recommended sort put first.
        if transfers62AtYunhe(b), transfers62Elsewhere(a) { return false }
        guard let ka = a.km, let kb = b.km else { return false }
        let le = total(a) <= total(b) && a.transfers <= b.transfers && ka <= kb
        let lt = total(a) < total(b) || a.transfers < b.transfers || ka < kb
        return le && lt
    }

    /// 2026-12-02 (user report: a route worse on time, transfers
    /// AND distance ranked first in Recommended): stable
    /// dominance correction applied after the recommended sort.
    /// Repeatedly emits the first route not strictly dominated by
    /// any remaining route, so the incoming order is preserved
    /// except where dominance forces a change — a dominated
    /// route never ranks ahead of its dominator. (The comparator
    /// alone cannot express this: pinMatch outranks everything,
    /// and km is not a sort key.)
    static func dominanceCorrected(_ list: [RouteOption],
                                   total: (RouteOption) -> Int = { $0.minutes }) -> [RouteOption] {
        var remaining = list
        var out: [RouteOption] = []
        out.reserveCapacity(list.count)
        while !remaining.isEmpty {
            var pick = 0
            outer: for i in remaining.indices {
                for j in remaining.indices where j != i {
                    if strictlyDominates(remaining[j], remaining[i], total: total) { continue outer }
                }
                pick = i
                break
            }
            out.append(remaining.remove(at: pick))
        }
        return out
    }


    // MARK: Same-station out-of-station transfer

    /// Out-of-station line pairs at one station name, from
    /// the same transfers.json registry the router and the
    /// 通长 grey-arrow judgement use — no second list.
    /// `pairs` (Shanghai) restricts to the listed pairs;
    /// otherwise every ordered pair of `lines`. Corridor
    /// entries （杭州火车东站） are in-station, never out.
    /// Different-name entries are not same-station pairs
    /// （复兴门 1<->2 stays in-station; its entry points at
    /// 太平桥）.
    func outOfStationPairs(station: String) -> [(String, String)] {
        guard let info = data.transfers[station],
              info.other == nil, !info.corridor else { return [] }
        let serving = Set(stationLines(station).map { $0.key })
        var out: [(String, String)] = []
        func add(_ a: String, _ b: String) {
            guard a != b, serving.contains(a), serving.contains(b),
                  !out.contains(where: { $0.0 == a && $0.1 == b }) else { return }
            out.append((a, b))
        }
        if let pairs = info.pairs {
            for pr in pairs where pr.count >= 2 {
                add(pr[0], pr[1]); add(pr[1], pr[0])
            }
        } else {
            for a in info.lines { for b in info.lines { add(a, b) } }
        }
        return out
    }

    /// Badge infos for a same-station walk route's two
    /// lines (chain / detail head); empty for ride routes.
    func sameStationBadges(_ r: RouteOption) -> [LineBadgeInfo] {
        guard let a = r.sameStationFromLine, let b = r.sameStationToLine,
              let st = r.segments.first?.from else { return [] }
        let lines = stationLines(st)
        return [a, b].compactMap { k in lines.first { $0.key == k } }
    }

    func isOutOfStationTransfer(station: String, from: String, to: String) -> Bool {
        outOfStationPairs(station: station).contains { $0.0 == from && $0.1 == to }
    }

    /// 木樨地 1号线 -> 木樨地 16号线 (user 2026-12-15
    /// 「修复所有出站换乘无法搜索」): same station name,
    /// different pinned lines, registered out-of-gate pair
    /// — the answer is the exit-and-walk transfer itself,
    /// not 「出发和到达是同一站」. One pin pinned: every
    /// registered counterpart; no pins: every directed
    /// pair. Same line both ends, or a pair that is not
    /// registered out-of-gate, yields nothing (the caller
    /// keeps the same-station error).
    func sameStationTransferRoutes(station: String) -> [RouteOption] {
        let pairs = outOfStationPairs(station: station).filter { pr in
            (fromLineKey == nil || fromLineKey == pr.0)
                && (toLineKey == nil || toLineKey == pr.1)
        }
        let now = departBase()
        return pairs.map { pr in
            let mins = max(5, walkMinutesFor(station, station))
            var r = RouteOption(
                stops: 0, transfers: 1,
                segments: [RouteSegment(line: "VT", name: "", color: "8a8a8a",
                                        text: "#ffffff", from: station,
                                        to: station, stops: 0, virtual: true)],
                minutes: mins, stations: [station, station])
            r.pinMatch = true
            r.depart = fmtTime(now)
            r.arrive = fmtTime(now.addingTimeInterval(Double(mins) * 60))
            r.hasVirtual = true
            r.sameStationFromLine = pr.0
            r.sameStationToLine = pr.1
            return r
        }
    }

    // MARK: findRoutes (candidates + filters + recommended order)

    func findRoutes(fromName: String, toName: String) -> [RouteOption] {
        if fromName == toName {
            return sameStationTransferRoutes(station: fromName)
        }
        var list: [RouteOption] = []
        var seen = Set<String>()
        func keyOf(_ r: RouteOption) -> String {
            r.segments.map { $0.line + ":" + $0.from + "-" + $0.to }.joined(separator: "|")
        }
        func add(_ r: RouteOption?) {
            guard let r = r else { return }
            // Garbage routes are dropped, not demoted
            // (user 2026-12-13 「把这种特别垃圾的方案
            // 去掉」): deferred-stop and airport-detour
            // candidates never enter the list, so ordinary
            // candidates fill the slots instead. An empty
            // result surfaces as tr.err.noroute upstream,
            // never a blank list.
            if routeDemoteTier(r) > 0 { return }
            let k = keyOf(r)
            if seen.contains(k) { return }
            seen.insert(k)
            list.append(r)
        }
        let fl = fromLineKey
        let tl = toLineKey
        add(findRoute(fromName: fromName, toName: toName, mode: .time, ringPin: ringPin))
        add(findRoute(fromName: fromName, toName: toName, mode: .fewest, ringPin: ringPin))
        add(findRoute(fromName: fromName, toName: toName, mode: .shortest, ringPin: ringPin))
        let fromLineKeys = stationLines(fromName).map { $0.key }
        let toLineKeys = stationLines(toName).map { $0.key }
        for a in fromLineKeys {
            for b in toLineKeys {
                add(findRoute(fromName: fromName, toName: toName, mode: .time, fromLine: a, toLine: b, ringPin: ringPin))
                add(findRoute(fromName: fromName, toName: toName, mode: .fewest, fromLine: a, toLine: b, ringPin: ringPin))
            }
        }
        // 运河商务区 6⇔22 option (user 2026-12-26
        // 「22-6优先推荐运河商务区换乘」): explicitly
        // build the via-运河商务区 candidate whenever one
        // endpoint is on 22号线 and the other on 6号线, so
        // it is always in the list for the Recommended
        // preference to rank — the optima above may all
        // change at 北运河东. Filters/sort still decide
        // its place; a large detour is dropped/demoted
        // by the usual rules, never forced first.
        if data.city == "bj", fromName != "运河商务区",
           toName != "运河商务区" {
            for (a, b) in [("22", "6"), ("6", "22")]
            where fromLineKeys.contains(a) && toLineKeys.contains(b) {
                guard let leg1 = findRoute(fromName: fromName,
                                           toName: "运河商务区",
                                           mode: .time, fromLine: a,
                                           toLine: a, ringPin: ringPin),
                      let leg2 = findRoute(fromName: "运河商务区",
                                           toName: toName,
                                           mode: .time, fromLine: b,
                                           toLine: b, ringPin: ringPin),
                      !leg1.segments.isEmpty, !leg2.segments.isEmpty,
                      !leg1.segments.contains(where: { $0.virtual }),
                      !leg2.segments.contains(where: { $0.virtual })
                else { continue }
                add(RouteOption(
                    stops: leg1.stops + leg2.stops,
                    transfers: leg1.transfers + leg2.transfers + 1,
                    segments: leg1.segments + leg2.segments,
                    minutes: leg1.minutes + leg2.minutes + 5,
                    stations: leg1.stations + Array(leg2.stations.dropFirst())))
            }
        }
        // Out-of-station option (user 2026-12-13 「把出站
        // 换成方案也加上」): explicitly build the best
        // route through each routable walk link, so a
        // virtual-transfer option exists even when the
        // time/fewest/shortest optima never pick it. The
        // filter below keeps the best virtual route even
        // when an in-station route dominates it.
        if !list.contains(where: { routeHasVirtual($0) }) {
            let baseMin = list.map { $0.minutes }.min() ?? Int.max
            var bestWalk: RouteOption?
            for link in virtualLinks() {
                for (a, b) in [(link.a, link.b), (link.b, link.a)] {
                    guard a != fromName, b != toName,
                          let leg1 = findRoute(fromName: fromName, toName: a, mode: .time, ringPin: ringPin),
                          let leg2 = findRoute(fromName: b, toName: toName, mode: .time, ringPin: ringPin),
                          !leg1.segments.isEmpty, !leg2.segments.isEmpty,
                          !leg1.segments.contains(where: { $0.virtual }),
                          !leg2.segments.contains(where: { $0.virtual })
                    else { continue }
                    let walk = RouteSegment(line: "VT", name: "", color: "8a8a8a",
                                            text: "#ffffff", from: a, to: b,
                                            stops: 0, virtual: true)
                    let merged = RouteOption(
                        stops: leg1.stops + leg2.stops,
                        transfers: leg1.transfers + leg2.transfers + 1,
                        segments: leg1.segments + [walk] + leg2.segments,
                        minutes: leg1.minutes + leg2.minutes
                            + max(5, walkMinutesFor(a, b)),
                        stations: leg1.stations + leg2.stations)
                    if routeDemoteTier(merged) == 0,
                       merged.minutes <= baseMin * 3 / 2 + 20,
                       bestWalk == nil || merged.minutes < bestWalk!.minutes {
                        bestWalk = merged
                    }
                }
            }
            add(bestWalk)
        }
        var tried = Set<String>()
        var ri = 0
        while list.count < 6, ri < list.count {
            let base = list[ri]; ri += 1
            var trs: [String] = []
            for i in 1..<base.segments.count { trs.append(base.segments[i].from) }
            for j in 0..<trs.count where list.count < 6 {
                if tried.contains(trs[j]) { continue }
                tried.insert(trs[j])
                add(findRoute(fromName: fromName, toName: toName, mode: .time, banned: [trs[j]], ringPin: ringPin))
            }
        }
        let now = departBase()
        let odf = odFare(fromName, toName)
        for i in list.indices {
            var r = list[i]
            applyThroughDecoration(&r)
            r.pinMatch = (fl == nil || (!r.segments.isEmpty && r.segments[0].line == fl))
                && (tl == nil || (!r.segments.isEmpty && r.segments[r.segments.count - 1].line == tl))
            r.depart = fmtTime(now)
            r.arrive = fmtTime(now.addingTimeInterval(Double(r.minutes) * 60))
            r.fare = odf
            r.km = routeKm(r)
            r.hasVirtual = routeHasVirtual(r)
            var seenSt = Set<String>()
            r.hasRepeat = r.stations.contains { st in
                if seenSt.contains(st) { return true }
                seenSt.insert(st)
                return false
            }
            let fl = routeFirstLastFlags(r)
            r.isFirstTrain = fl.first
            r.isLastTrain = fl.last
            list[i] = r
        }
        // 26E110 T filter block.
        if list.count >= 2 {
            var minMin = Int.max, minTr = Int.max
            var minFare = Int.max, minKm = Double.greatestFiniteMagnitude
            for r in list {
                minMin = min(minMin, r.minutes)
                minTr = min(minTr, r.transfers)
                if let f = r.fare { minFare = min(minFare, f) }
                if let k = r.km { minKm = min(minKm, k) }
            }
            var fastest: RouteOption?
            var fewestTrRoute: RouteOption?
            for r in list {
                if r.minutes == minMin, fastest == nil || r.transfers < fastest!.transfers { fastest = r }
                if r.transfers == minTr, fewestTrRoute == nil || r.minutes < fewestTrRoute!.minutes { fewestTrRoute = r }
            }
            let inStationRoutes = list.filter { !$0.hasVirtual }
            func dominatedByInStation(_ r: RouteOption) -> Bool {
                inStationRoutes.contains { $0.minutes <= r.minutes && $0.transfers <= r.transfers }
            }
            // Best out-of-station option survives dominance
            // (user 2026-12-13): it is shown and labelled
            // 出站换乘, just not recommended over in-station.
            let bestVirtual = list.filter { $0.hasVirtual && !$0.hasRepeat }
                .min { $0.minutes < $1.minutes }
            var kept = list.filter { r in
                if r.hasVirtual, !inStationRoutes.isEmpty, dominatedByInStation(r),
                   r != bestVirtual { return false }
                if r.hasRepeat { return false }
                var capRatio = 1.5, capAbs = 20
                if let f = fastest, r.transfers < f.transfers { capRatio = 1.75; capAbs = 30 }
                if Double(r.minutes) > Double(minMin) * capRatio, r.minutes - minMin >= capAbs { return false }
                if let ftr = fewestTrRoute, r.transfers - minTr >= 2, r.minutes >= ftr.minutes { return false }
                // Pointless transfer (user 2026-12-12 「北运河东
                // 不可以换乘吗？」): a direct (0-transfer) route
                // exists and this route transfers yet is no
                // faster — e.g. 田村->北运河东 direct on 6号线
                // (26 stops, ~52 min) vs transferring at
                // 运河商务区 onto 22号线 for the last 2 stops
                // (25 stops, ~55 min). 北运河东 is itself a
                // 6/22 interchange, so staying on 6号线 to the
                // destination is the transfer-free ride; the
                // parallel-line hop only earns its place when
                // it is actually faster. Pinned-line routes are
                // re-added by the pin floor below.
                if minTr == 0, r.transfers >= 1,
                   let ftr = fewestTrRoute, r.minutes >= ftr.minutes { return false }
                if let k = r.km, minKm != .greatestFiniteMagnitude, k > minKm * 1.5, k - minKm >= 10,
                   r.minutes >= minMin, r.transfers >= minTr { return false }
                if let f = r.fare, minFare != Int.max, f > minFare,
                   r.minutes > minMin || r.transfers > minTr { return false }
                return true
            }
            if kept.isEmpty { kept = [fastest ?? list[0]] }
            for c in [1, 2] {
                if kept.contains(where: { $0.transfers <= c }) { continue }
                var pool = list.filter { r in
                    if r.transfers > c || r.hasRepeat { return false }
                    if Double(r.minutes) > Double(minMin) * 2 { return false }
                    var capRatio = 1.5, capAbs = 20
                    if let f = fastest, r.transfers < f.transfers { capRatio = 1.75; capAbs = 30 }
                    if Double(r.minutes) > Double(minMin) * capRatio, r.minutes - minMin >= capAbs { return false }
                    if r.hasVirtual, !inStationRoutes.isEmpty, dominatedByInStation(r) { return false }
                    return true
                }
                if pool.isEmpty { continue }
                pool.sort { a, b in
                    if a.transfers != b.transfers { return a.transfers < b.transfers }
                    return a.minutes < b.minutes
                }
                kept.append(pool[0])
            }
            if (fl != nil || tl != nil), !kept.contains(where: { $0.pinMatch }) {
                var ppool = list.filter { r in
                    if !r.pinMatch || r.hasRepeat { return false }
                    if Double(r.minutes) > Double(minMin) * 2 { return false }
                    if r.hasVirtual, !inStationRoutes.isEmpty, dominatedByInStation(r) { return false }
                    return true
                }
                if !ppool.isEmpty {
                    ppool.sort { a, b in
                        if a.minutes != b.minutes { return a.minutes < b.minutes }
                        return a.transfers < b.transfers
                    }
                    kept.append(ppool[0])
                }
            }
            list = kept
        }
        applyServiceBadges(&list)
        // Service-state grouping before every other key
        // (B04): rideable, wait-for-first, unknown,
        // after-last; waiting time counts in the duration
        // keys, so a not-yet-running route cannot take the
        // recommended slot from a rideable one.
        // Canonical total (B04/N01): in-transit + first-train
        // waiting — same figure as card/detail.
        func effMinutes(_ r: RouteOption) -> Int {
            routeTiming(r).totalMin
        }
        var recMin = Int.max
        for r in list { recMin = min(recMin, effMinutes(r)) }
        let ranks = list.map { routeServiceRank($0) }
        var rankOf: [String: Int] = [:]
        for (i, r) in list.enumerated() {
            rankOf[r.segments.map { $0.line + ":" + $0.from + "-" + $0.to }
                .joined(separator: "|")] = ranks[i]
        }
        func rank(_ r: RouteOption) -> Int {
            rankOf[r.segments.map { $0.line + ":" + $0.from + "-" + $0.to }
                .joined(separator: "|")] ?? routeServiceRank(r)
        }
        // 运河商务区 6⇔22 preference (user 2026-12-26):
        // within the same transfer count, a
        // via-运河商务区 route ranks as if 8 minutes
        // faster — bounded, so a large detour still
        // ranks behind （平谷→潞城）. Adjusted key only;
        // displayed minutes and the 2x gate use real
        // effMinutes.
        func recKey(_ r: RouteOption) -> Int {
            effMinutes(r)
                - (TransferEngine.transfers62AtYunhe(r) ? 8 : 0)
        }
        list.sort { a, b in
            let ra = rank(a), rb = rank(b)
            if ra != rb { return ra < rb }
            let ta = routeDemoteTier(a), tb = routeDemoteTier(b)
            if ta != tb { return ta < tb }
            let pa = a.pinMatch ? 1 : 0, pb = b.pinMatch ? 1 : 0
            if pa != pb { return pb < pa }
            let ga = Double(effMinutes(a)) <= Double(recMin) * 2 ? 0 : 1
            let gb = Double(effMinutes(b)) <= Double(recMin) * 2 ? 0 : 1
            if ga != gb { return ga < gb }
            if a.transfers != b.transfers { return a.transfers < b.transfers }
            if recKey(a) != recKey(b) { return recKey(a) < recKey(b) }
            if effMinutes(a) != effMinutes(b) { return effMinutes(a) < effMinutes(b) }
            return a.stops < b.stops
        }
        // 2026-12-02: strict-dominance correction (see
        // dominanceCorrected) — before the cap, so a dominator
        // is never sliced off while a dominated route
        // survives; applied within each service group only,
        // so it can never pull a demoted route back up.
        var grouped: [RouteOption] = []
        var start = 0
        while start < list.count {
            var end = start + 1
            while end < list.count, rank(list[end]) == rank(list[start]),
                  routeDemoteTier(list[end]) == routeDemoteTier(list[start]) { end += 1 }
            grouped += TransferEngine.dominanceCorrected(
                Array(list[start..<end])) { self.routeTiming($0).totalMin }
            start = end
        }
        list = grouped
        return Array(list.prefix(6))
    }

    func decorateRoute(_ r: inout RouteOption, fromName: String, toName: String) {
        applyThroughDecoration(&r)
        let now = departBase()
        r.depart = fmtTime(now)
        r.arrive = fmtTime(now.addingTimeInterval(Double(r.minutes) * 60))
        r.fare = odFare(fromName, toName)
        r.km = routeKm(r)
        r.hasVirtual = routeHasVirtual(r)
        var seenSt = Set<String>()
        r.hasRepeat = r.stations.contains { st in
            if seenSt.contains(st) { return true }
            seenSt.insert(st)
            return false
        }
        let fl = routeFirstLastFlags(r)
        r.isFirstTrain = fl.first
        r.isLastTrain = fl.last
    }

    /// Badges by service group (B04): 早 only inside the
    /// rideable group, on effective duration including any
    /// wait — a not-yet-running or unknown route never
    /// carries it while a rideable route exists, and with
    /// no rideable route nobody does. 短/省 compare only
    /// routes that are not after-last; 首/末 clear on
    /// unknown/after-last routes (no timetable promise).
    func applyServiceBadges(_ list: inout [RouteOption]) {
        guard !list.isEmpty else { return }
        // Canonical total (B04/N01): in-transit + first-train
        // waiting — same figure as card/detail.
        func effMinutes(_ r: RouteOption) -> Int {
            routeTiming(r).totalMin
        }
        let ranks = list.map { routeServiceRank($0) }
        var minEff = Int.max, minStops = Int.max
        var minFare = Int.max, maxFare = Int.min
        for (i, r) in list.enumerated() {
            if ranks[i] == 0 { minEff = min(minEff, effMinutes(r)) }
            if ranks[i] < 3 {
                minStops = min(minStops, r.stops)
                if let f = r.fare { minFare = min(minFare, f); maxFare = max(maxFare, f) }
            }
        }
        let hasOrdinary = list.contains { routeDemoteTier($0) == 0 }
        for i in list.indices {
            let demoted = hasOrdinary && routeDemoteTier(list[i]) > 0
            list[i].isEarly = !demoted && ranks[i] == 0 && effMinutes(list[i]) == minEff
            list[i].isShortest = ranks[i] < 3 && list[i].stops == minStops
            list[i].isCheap = !demoted && ranks[i] < 3 && list[i].fare != nil
                && list[i].fare == minFare && minFare < maxFare
            if ranks[i] >= 2 {
                list[i].isFirstTrain = false
                list[i].isLastTrain = false
            }
        }
    }

    func refreshRouteBadges(_ list: inout [RouteOption]) {
        applyServiceBadges(&list)
    }

    // MARK: shortestRoute / odFare

    func shortestRoute(fromName: String, toName: String) -> RouteOption? {
        // Fare basis = shortest IN-STATION path. Virtual
        // walk links and separately-priced airport /
        // construction lines must not shorten the basis:
        // 木樨地->牛街 via 广安门内 walk priced 3+3=¥6,
        // and a DAX shortcut would price its ¥10 leg into
        // an ordinary OD (2026-12-13). Fall back to the
        // full graph only when no in-station path exists
        // (airport / construction-only endpoints).
        if let r = shortestRouteSearch(fromName: fromName, toName: toName,
                                       excludeSpecial: true) {
            return r
        }
        return shortestRouteSearch(fromName: fromName, toName: toName,
                                   excludeSpecial: false)
    }

    private func shortestRouteSearch(fromName: String, toName: String,
                                     excludeSpecial: Bool) -> RouteOption? {
        let special: Set<String> = ["AP", "DAX", "JXB", "22"]
        var adj: [String: [(String, String)]] = [:]
        for e in data.edges {
            if excludeSpecial, special.contains(e.2) { continue }
            adj[e.0, default: []].append((e.1, e.2))
            adj[e.1, default: []].append((e.0, e.2))
        }
        let walkKeys = walkStepKeys()
        if !excludeSpecial {
            for l in virtualLinks() {
                for bl in l.bLines { adj[l.a, default: []].append((l.b, bl)) }
                for al in l.aLines { adj[l.b, default: []].append((l.a, al)) }
            }
        }
        struct State {
            var cost: Double; var stops: Int; var st: String; var ln: String?
            var path: [(String, String?)]
        }
        var queue: [State] = [State(cost: 0, stops: 0, st: fromName, ln: nil, path: [(fromName, nil)])]
        var best: [String: Double] = [:]
        while !queue.isEmpty {
            var mi = 0
            for i in 1..<queue.count where queue[i].cost < queue[mi].cost { mi = i }
            let cur = queue.remove(at: mi)
            let key = cur.st + "|" + (cur.ln ?? "null")
            if let b = best[key], b <= cur.cost { continue }
            best[key] = cur.cost
            if cur.st == toName {
                var segs: [RouteSegment] = []
                for i in 1..<cur.path.count {
                    let s = cur.path[i].0
                    let l = cur.path[i].1 ?? ""
                    if walkKeys.contains(cur.path[i - 1].0 + "|" + s + "|" + l) {
                        segs.append(RouteSegment(line: "VT", name: "", color: "8a8a8a",
                                                 text: "#ffffff", from: cur.path[i - 1].0,
                                                 to: s, stops: 0, virtual: true))
                    } else if !segs.isEmpty, segs[segs.count - 1].line == l {
                        segs[segs.count - 1].to = s
                        segs[segs.count - 1].stops += 1
                    } else {
                        let hex = data.lines[l]?.color ?? ""
                        segs.append(RouteSegment(line: l, name: data.lines[l]?.name ?? "",
                                                 color: hex, text: lineTextColor(hex, l),
                                                 from: cur.path[i - 1].0, to: s, stops: 1,
                                                 virtual: false))
                    }
                }
                return RouteOption(stops: cur.stops, transfers: segs.count - 1,
                                   segments: segs, stations: cur.path.map { $0.0 })
            }
            for nb in adj[cur.st] ?? [] {
                var w: Double
                if city == "sy" {
                    w = 1
                } else if let ek = edgeKm(cur.st, nb.0, nb.1), ek >= 0 {
                    w = ek
                } else {
                    w = 1
                }
                queue.append(State(cost: cur.cost + w, stops: cur.stops + 1, st: nb.0,
                                   ln: nb.1, path: cur.path + [(nb.0, nb.1)]))
            }
        }
        return nil
    }

    func odFare(_ fromName: String, _ toName: String) -> Int? {
        if fromName.isEmpty || toName.isEmpty { return nil }
        let key = city + "|" + fromName + "|" + toName + "|" + (searchDate ?? "")
            + "|v\(BjPlanData.dataVariant(city: city))"
        if let c = odFareCache, c.key == key { return c.fare }
        let sr = shortestRoute(fromName: fromName, toName: toName)
        let fare = sr.flatMap { routeFare($0) }
        odFareCache = (key, fare)
        return fare
    }

    // MARK: Distance (segKm / edgeKm / shScaleFor)

    func isLoopLine(_ key: String) -> Bool {
        guard let line = data.lines[key], line.stations.count >= 3 else { return false }
        let first = line.stations[0], last = line.stations[line.stations.count - 1]
        for e in data.edges where e.2 == key {
            if (e.0 == first && e.1 == last) || (e.0 == last && e.1 == first) { return true }
        }
        return false
    }

    /// Map-pixel distance in km. nil = missing station; -1 = zero
    /// coordinates (web sentinel, callers treat <0 as failure).
    /// B96 ride minutes for one segment (user 2026-12-18:
    /// 宋家庄→同济南路 showed 18 min, official/Gaode 24 —
    /// the old flat stops*2 model underestimates every
    /// long-spacing line). Beijing: sum of per-edge median
    /// timetable differences (official bj-full, sequence-
    /// paired where both stations list the same trains).
    /// Fallback: distance-based (official bj distances /
    /// schematic km elsewhere) at a calibrated min/km,
    /// bounded per stop; last resort 2.5 min/stop.
    /// Second-precise ride seconds for a segment, only
    /// where a second-level source exists: 22号线梯形表
    /// (user-supplied photo 2026-12-27, non-official).
    /// Other lines have no second-level source — nil,
    /// keep minute precision, never invent seconds
    /// (user order 2026-12-27).
    func segRideSeconds(_ seg: RouteSegment) -> Int? {
        guard city == "bj", seg.line == "22", !seg.virtual,
              seg.stops > 0 else { return nil }
        return BjPlanData.line22RideSeconds(from: seg.from, to: seg.to)
    }

    /// Route ride seconds when EVERY ride segment has a
    /// second-level source (pure 22号线 today); nil for
    /// mixed routes so the total stays minute-precise
    /// instead of fabricating seconds for other lines.
    func routeRideSeconds(_ r: RouteOption) -> Int? {
        let rides = r.segments.filter { !$0.virtual && $0.stops > 0 }
        guard !rides.isEmpty else { return nil }
        var total = 0
        for seg in rides {
            guard let s = segRideSeconds(seg) else { return nil }
            total += s
        }
        return total
    }

    /// Approx total seconds (ride + 5-min transfer model)
    /// for pure second-source routes; nil otherwise.
    func routeTotalSeconds(_ r: RouteOption) -> Int? {
        routeRideSeconds(r).map { $0 + r.transfers * 300 }
    }

    /// 74'29" format (user order 2026-12-27).
    func fmtRideSeconds(_ s: Int) -> String {
        String(format: "%d'%02d\"", s / 60, s % 60)
    }

    func segRideMinutes(_ seg: RouteSegment) -> Int {
        if seg.virtual || seg.stops == 0 { return 0 }
        // 22号线:梯形表 seconds win over timetable-minute
        // means / distance model (stored in seconds;
        // minute consumers get the rounded value).
        if let s = segRideSeconds(seg) {
            return Int((Double(s) / 60).rounded())
        }
        let cacheKey = seg.line + "|" + seg.from + "|" + seg.to
        if let hit = rideMinCache[cacheKey] { return hit }
        var result: Int? = nil
        if city == "bj", let line = data.lines[seg.line],
           let a = line.stations.firstIndex(of: seg.from),
           let b = line.stations.firstIndex(of: seg.to), a != b {
            // Station sequence in travel direction; loops
            // take the shorter arc.
            var seq: [String] = []
            if isLoopLine(seg.line) {
                let n = line.stations.count
                var fwd: [String] = [seg.from]
                var j = a
                while j != b { j = (j + 1) % n; fwd.append(line.stations[j]) }
                var rev: [String] = [seg.from]
                j = a
                while j != b { j = (j - 1 + n) % n; rev.append(line.stations[j]) }
                seq = fwd.count <= rev.count ? fwd : rev
            } else if a < b {
                seq = Array(line.stations[a...b])
            } else {
                seq = Array(line.stations[b...a].reversed())
            }
            if seq.count - 1 == seg.stops {
                // Per-edge: timetable median (either
                // direction — running time is symmetric),
                // else that edge's official distance at
                // the calibrated rate. One unresolved edge
                // must not discard the whole segment to
                // the distance model (17号线/机场线 are
                // far faster than 1.55 min/km).
                var total = 0.0
                var ok = true
                for i in 0..<(seq.count - 1) {
                    if let m = bjEdgeMinutes(seq[i], seq[i + 1],
                                             line: seg.line)
                        ?? bjEdgeMinutes(seq[i + 1], seq[i],
                                         line: seg.line) {
                        total += m
                    } else if let km = edgeKm(seq[i], seq[i + 1],
                                              seg.line), km > 0 {
                        total += km * ((seg.line == "DAX" || seg.line == "AP") ? 0.55 : 1.55)
                    } else {
                        ok = false; break
                    }
                }
                if ok, total > 0 {
                    result = Int(total.rounded())
                }
            }
        }
        if result == nil, let km = segKm(seg), km > 0 {
            let perKm = (seg.line == "DAX" || seg.line == "AP")
                ? 0.55 : (city == "bj" ? 1.55 : 1.7)
            let est = Int((km * perKm).rounded())
            result = min(max(est, Int((Double(seg.stops) * 1.5).rounded())),
                         seg.stops * 5)
        }
        let value = result ?? Int((Double(seg.stops) * 2.5).rounded())
        rideMinCache[cacheKey] = value
        return value
    }

    /// Median timetable minutes for one Beijing edge
    /// (adjacent stations, same direction, sequence-paired
    /// departures). Nil when the two stations do not list
    /// the same trains (short workings) — caller falls back
    /// to the distance model rather than guessing.
    private func bjEdgeMinutes(_ from: String, _ to: String,
                               line: String) -> Double? {
        guard let fromDirs = data.fullTimetable[from]?[line],
              let toDirs = data.fullTimetable[to]?[line] else {
            return nil
        }
        for (dir, ft) in fromDirs {
            guard let tt = toDirs[dir] else { continue }
            for (a, b) in [(ft.weekday, tt.weekday),
                           (ft.weekend, tt.weekend)] {
                guard a.count == b.count, a.count > 10 else { continue }
                var diffs: [Int] = []
                for i in a.indices {
                    let d = b[i] - a[i]
                    if d >= 1, d <= 20 { diffs.append(d) }
                }
                guard diffs.count > a.count / 2 else { continue }
                // Mean, not median: poster minutes are
                // rounded, and per-edge medians bias a
                // long segment up by ~0.5 min per edge.
                return Double(diffs.reduce(0, +))
                    / Double(diffs.count)
            }
        }
        return nil
    }

    func segKm(_ seg: RouteSegment) -> Double? {
        if seg.virtual {
            guard let p1 = data.stationByName[seg.from], let p2 = data.stationByName[seg.to] else { return 0 }
            if (p1.x == 0 && p1.y == 0) || (p2.x == 0 && p2.y == 0) { return 0 }
            let px = hypot(p2.x - p1.x, p2.y - p1.y)
            return px / shScaleFor(seg.line, (p1.x + p2.x) / 2, (p1.y + p2.y) / 2)
        }
        guard let line = data.lines[seg.line],
              let a = line.stations.firstIndex(of: seg.from),
              let b = line.stations.firstIndex(of: seg.to) else { return nil }
        func pos(_ name: String) -> TransferStation? { data.stationByName[name] }
        func pxTot(_ pairs: [(String, String)]) -> Double? {
            var t = 0.0
            for (n1, n2) in pairs {
                guard let q1 = pos(n1), let q2 = pos(n2) else { return nil }
                if (q1.x == 0 && q1.y == 0) || (q2.x == 0 && q2.y == 0) { return -1 }
                t += hypot(q2.x - q1.x, q2.y - q1.y)
            }
            return t
        }
        let lo = min(a, b), hi = max(a, b)
        var pairs: [(String, String)] = []
        for i in lo..<hi { pairs.append((line.stations[i], line.stations[i + 1])) }
        // Beijing official inter-station distances (bjmoa.cn
        // 路网车站站间距信息， harvested 2026-12-02; web twin in
        // template.html segKm): sum per pair — official value
        // where published, pixel estimate only for the pairs
        // without one (e.g. 大望路-金台路 / 大望路-红庙）.
        // The former all-or-nothing fallback discarded every
        // official value in the segment when one pair was
        // missing and, with plan-mode mixed coordinates,
        // produced ~243 km for 中关村->红庙 (2026-12-11).
        // Loops take the shorter way round.
        if city == "bj", let dists = data.bjDistances?[seg.line] {
            func pairSum(_ ps: [(String, String)]) -> Double? {
                var t = 0.0
                for (n1, n2) in ps {
                    if let m = dists[n1 + "|" + n2] ?? dists[n2 + "|" + n1] {
                        t += Double(m) / 1000
                    } else {
                        guard let p1 = pos(n1), let p2 = pos(n2) else { return nil }
                        if (p1.x == 0 && p1.y == 0) || (p2.x == 0 && p2.y == 0) { return -1 }
                        t += hypot(p2.x - p1.x, p2.y - p1.y)
                            / shScaleFor(seg.line, (p1.x + p2.x) / 2, (p1.y + p2.y) / 2)
                    }
                }
                return t
            }
            if isLoopLine(seg.line) {
                let n = line.stations.count
                var rev: [(String, String)] = []
                var j = hi
                while j != lo {
                    rev.append((line.stations[j], line.stations[(j + 1) % n]))
                    j = (j + 1) % n
                }
                let f = pairSum(pairs), r = pairSum(rev)
                if let f = f, let r = r, f >= 0, r >= 0 { return min(f, r) }
                if let f = f, f >= 0 { return f }
                if let r = r, r >= 0 { return r }
                return f ?? r
            }
            return pairSum(pairs)
        }
        if isLoopLine(seg.line) {
            let n = line.stations.count
            var rev: [(String, String)] = []
            var j = hi
            while j != lo {
                rev.append((line.stations[j], line.stations[(j + 1) % n]))
                j = (j + 1) % n
            }
            guard let pf = pxTot(pairs), let pr = pxTot(rev) else { return nil }
            if pf < 0 || pr < 0 { return -1 }
            if pr < pf { pairs = rev }
        }
        var totKm = 0.0
        for (n1, n2) in pairs {
            guard let p1 = pos(n1), let p2 = pos(n2) else { return nil }
            if (p1.x == 0 && p1.y == 0) || (p2.x == 0 && p2.y == 0) { return -1 }
            let px = hypot(p2.x - p1.x, p2.y - p1.y)
            totKm += px / shScaleFor(seg.line, (p1.x + p2.x) / 2, (p1.y + p2.y) / 2)
        }
        return totKm
    }

    func edgeKm(_ a: String, _ b: String, _ lineKey: String) -> Double? {
        // Beijing: official inter-station distance when published
        // (bjmoa.cn, 2026-12-02); pixel estimate otherwise.
        if city == "bj",
           let m = data.bjDistances?[lineKey]?[a + "|" + b] ?? data.bjDistances?[lineKey]?[b + "|" + a] {
            return Double(m) / 1000
        }
        guard let p1 = data.stationByName[a], let p2 = data.stationByName[b] else { return nil }
        if (p1.x == 0 && p1.y == 0) || (p2.x == 0 && p2.y == 0) { return nil }
        let px = hypot(p2.x - p1.x, p2.y - p1.y)
        return px / shScaleFor(lineKey, (p1.x + p2.x) / 2, (p1.y + p2.y) / 2)
    }

    /// Per-city px/km calibration tables, verbatim from the web's
    /// shScaleFor (fares from the schematic are estimates).
    func shScaleFor(_ lineKey: String, _ mx: Double, _ my: Double) -> Double {
        switch city {
        case "hb":
            let t: [String: Double] = ["1": 43.94, "2": 41.64, "3": 51.08]
            return t[lineKey] ?? 45.82
        case "dl":
            let t: [String: Double] = ["1": 24.36, "2": 27.37, "3": 13.77, "3B": 9.22, "5": 23.40, "12": 8.31, "13": 9.30]
            return t[lineKey] ?? 16.53
        case "jh":
            if lineKey == "JY" { return 11.90 }
            if lineKey == "YD", my < 422 { return 19.06 }
            return 13.06
        case "cz":
            return lineKey == "1" ? 38.12 : 42.22
        case "cq":
            let t: [String: Double] = ["0": 29.76, "1": 19.34, "2": 22.18, "3": 23.63, "3B": 23.63,
                                       "4": 20.21, "5": 19.60, "6": 16.80, "6B": 16.80, "6C": 16.80,
                                       "9": 26.99, "10": 28.90, "15": 20.11, "18": 20, "JT": 20, "BT": 8.97]
            return t[lineKey] ?? 20
        case "cc":
            let t: [String: Double] = ["1": 35.14, "2": 31.99, "3": 33.44, "4": 34.92,
                                       "5": 32.95, "6": 34.15, "7": 35.81, "8": 28.69]
            return t[lineKey] ?? 33.5
        case "sz":
            return 35
        case "cd":
            let t: [String: Double] = ["1": 36.84, "2": 32.77, "3": 34.34, "4": 34.00, "5": 30.35,
                                       "6": 31.53, "7": 53.06, "8": 40.62, "9": 39.54, "10": 21.85,
                                       "13": 36.32, "17": 42.83, "18": 13.10, "19": 25.23, "27": 36.92,
                                       "30": 47.19, "S3": 7.66]
            return t[lineKey] ?? 31.32
        case "qd":
            return 18.8
        case "sjz":
            return 46.8
        case "tj":
            if lineKey == "9", mx > 895 { return 14.14 }
            return 45.3
        case "wx":
            let t: [String: Double] = ["1": 42.23, "2": 55.13, "3": 52.22, "4": 57.16, "S1": 14.80]
            return t[lineKey] ?? 57.16
        case "ly":
            let t: [String: Double] = ["1": 41.244, "2": 45.907]
            return t[lineKey] ?? 43.58
        case "dg":
            let t: [String: Double] = ["1": 21.569, "2": 22.445]
            return t[lineKey] ?? 22.007
        case "ty":
            let t: [String: Double] = ["1": 67.942, "2": 70.055]
            return t[lineKey] ?? 68.999
        case "nt":
            let t: [String: Double] = ["1": 36.45, "2": 34.799]
            return t[lineKey] ?? 35.625
        case "lz":
            let t: [String: Double] = ["1": 57.846, "2": 60.766]
            return t[lineKey] ?? 59.306
        case "hhht":
            let t: [String: Double] = ["1": 37.975, "2": 33.423]
            return t[lineKey] ?? 35.699
        case "tz":
            let t: [String: Double] = ["S1": 16.587]
            return t[lineKey] ?? 16.587
        case "hk":
            let t: [String: Double] = ["ISL": 66.081, "KTL": 69.829, "TWL": 55.231, "TKL": 37.652, "SIL": 47.99, "TCL": 22.529, "DRL": 22.749, "EAL": 22.756, "TML": 38.605, "AEL": 17.613]
            return t[lineKey] ?? 40.103
        case "xz":
            let t: [String: Double] = ["1": 39.515, "2": 41.37, "3": 50.073, "6": 35.502]
            return t[lineKey] ?? 41.615
        case "xm":
            let t: [String: Double] = ["1": 33.769, "2": 34.324, "3": 40.993, "4": 29.128, "6": 36.172]
            return t[lineKey] ?? 34.877
        case "wuhu":
            let t: [String: Double] = ["1": 31.517, "2": 31.902]
            return t[lineKey] ?? 31.709
        case "wz":
            let t: [String: Double] = ["S1": 16.111, "S2": 13.827]
            return t[lineKey] ?? 14.969
        case "wlmq":
            let t: [String: Double] = ["1": 55.264, "2": 66.181, "APM": 25.449]
            return t[lineKey] ?? 48.965
        case "sx":
            let t: [String: Double] = ["1": 40.024, "1B": 47.615, "2": 51.074]
            return t[lineKey] ?? 46.238
        case "nb":
            let t: [String: Double] = ["1": 30.708, "2": 46.868, "3": 37.324, "4": 44.095, "5": 41.467, "6": 43.905, "7": 48.584, "8": 55.712, "12": 10.724]
            return t[lineKey] ?? 39.932
        case "nn":
            let t: [String: Double] = ["1": 81.099, "2": 84.054, "3": 81.046, "4": 92.683, "5": 94.304]
            return t[lineKey] ?? 86.637
        case "gy":
            let t: [String: Double] = ["1": 25.831, "2": 27.241, "3": 22.973, "S1": 17.167]
            return t[lineKey] ?? 23.303
        case "fs":
            let t: [String: Double] = ["1": 42.255, "2": 35.065, "3": 32.708]
            return t[lineKey] ?? 36.676
        case "chuzhou":
            let t: [String: Double] = ["S4": 17.663]
            return t[lineKey] ?? 17.663
        case "mo":
            // Estimate: schematic pixel path length / line length
            // (TPL 12.5 km; SPV 1.6 km; HQL 2.2 km).
            let t: [String: Double] = ["TPL": 84.322, "SPV": 83.853, "HQL": 75.651]
            return t[lineKey] ?? 81.275
        case "gz":
            let t: [String: Double] = ["1": 61.821, "2": 40.947, "3": 31.92, "4": 23.574, "5": 51.333,
                                       "6": 51.415, "7": 41.039, "8": 49.915, "9": 39.859, "10": 48.786,
                                       "11": 54.328, "12": 47.82, "13": 34.145, "14": 24.955, "18": 21.642,
                                       "21": 21.145, "22": 39.691, "APM": 84.316, "GF": 38.267]
            return t[lineKey] ?? 42.47
        case "nj":
            let t: [String: Double] = ["1": 23.49, "2": 28.396, "3": 24.962, "4": 24.027, "5": 31.958,
                                       "6": 24.594, "7": 27.69, "10": 31.391, "S1": 13.752, "S2": 8.549,
                                       "S3": 25.068, "S6": 13.865, "S7": 15.303, "S8": 20.262, "S9": 4.397]
            return t[lineKey] ?? 21.18
        case "wh":
            let t: [String: Double] = ["1": 41.9, "2": 34.458, "3": 45.124, "4": 42.37, "5": 39.183,
                                       "6": 42.598, "7": 31.594, "8": 37.812, "11": 37.375, "12": 48.188,
                                       "16": 19.882, "19": 36.781, "21": 34.705]
            return t[lineKey] ?? 37.84
        case "hz":
            let t: [String: Double] = ["1": 51.87, "2": 52.1, "3": 40.51, "3B": 39.45, "4": 49.14,
                                       "5": 54.28, "6": 41.31, "6B": 41.31, "7": 49.84, "8": 47.96,
                                       "9": 39.7, "10": 51.16, "16": 23.84, "19": 49.21]
            return t[lineKey] ?? 45.12
        case "zz":
            let t: [String: Double] = ["1": 31.92, "2": 27.53, "3": 28.55, "4": 31.89, "5": 38.36,
                                       "6": 27.78, "7": 29.2, "8": 26.36, "CJ": 21.04, "10": 22.66,
                                       "12": 33.83, "14": 31.51, "ZX": 22.786]
            return t[lineKey] ?? 28.72
        case "xa":
            let t: [String: Double] = ["1": 66.462, "2": 56.89, "3": 63.147, "4": 59.426, "5": 62.066,
                                       "6": 63.26, "8": 67.105, "9": 53.118, "10": 50.772, "14": 50.595,
                                       "15": 65.683, "16": 52.477]
            return t[lineKey] ?? 59.25
        case "su":
            let t: [String: Double] = ["1": 35.435, "2": 36.664, "3": 37.739, "4": 34.165, "5": 30.874,
                                       "6": 36.339, "7": 39.924, "8": 37.642, "11": 13.789]
            return t[lineKey] ?? 33.62
        case "hf":
            let t: [String: Double] = ["1": 30.765, "2": 28.108, "3": 30.445, "4": 31.653, "5": 30.221,
                                       "6": 28.248, "7": 26.335, "8": 22.227, "S1": 14.542]
            return t[lineKey] ?? 26.95
        case "jn":
            let t: [String: Double] = ["1": 14.552, "2": 17.985, "3": 17.359, "4": 21.077, "6": 21.589, "8": 14.506]
            return t[lineKey] ?? 17.84
        case "cs":
            let t: [String: Double] = ["1": 37.838, "2": 55.396, "3": 41.586, "4": 52.504, "5": 41.194, "6": 50.897]
            return t[lineKey] ?? 46.57
        case "fz":
            let t: [String: Double] = ["1": 44.355, "2": 48.4, "4": 57.094, "5": 50.054, "6": 26.997, "F1": 31.976]
            return t[lineKey] ?? 43.15
        case "km":
            let t: [String: Double] = ["1": 25.325, "1B": 41.235, "2": 45.811, "3": 47.528, "4": 39.652, "5": 40.312, "6": 22.361]
            return t[lineKey] ?? 37.46
        case "nc":
            let t: [String: Double] = ["1": 33.002, "2": 45.854, "3": 41.067, "4": 39.109]
            return t[lineKey] ?? 39.76
        default:
            break
        }
        if city != "sh" { return 44 }
        let shSub: [String: Double] = ["1": 8.60, "2": 11.92, "3": 8.86, "5": 19.23, "5B": 19.23,
                                       "6": 16.56, "7": 12.33, "8": 13.21, "9": 10.19, "10": 18.67,
                                       "10B": 18.67, "11": 13.58, "11B": 13.58, "12": 14.50, "13": 17.54,
                                       "14": 8.23, "15": 15.15, "16": 7.11, "17": 10.32, "18": 14.29,
                                       "PJ": 26.50]
        let dx = mx - 652, dy = my - 421
        if dx * dx + dy * dy < 260 * 260 { return 38 }
        return shSub[lineKey] ?? 38
    }

    func routeKm(_ r: RouteOption) -> Double? {
        if r.segments.isEmpty { return nil }
        if city == "sy" { return (Double(r.stops) * 1.4 * 10).rounded() / 10 }
        var tot = 0.0
        for seg in r.segments {
            guard let k = segKm(seg), k >= 0 else { return nil }
            tot += k
        }
        return (tot * 10).rounded() / 10
    }
}
