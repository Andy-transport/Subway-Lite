import UIKit
import SwiftUI

// MARK: - Map station card, SwiftUI edition (26H08)
//
// The station tap card on the line-map page, rebuilt as a SwiftUI
// view (SDK 27.2 Apple UI) in place of the 26E124 UIKit card. The
// bridge is unchanged: the web posts the card state through
// `mapCardFrame` (name + line badges + the two button labels, all
// already localized by the web's i18n), and taps come back through
// `window.__mapCardTap('from'|'to'|'pin', key)` — the exact web
// methods the old card ran. State (mapCard / pinKey) still lives in
// the web; this side only renders and forwards taps.
//
// Layout mirrors the UIKit card it replaces: 20pt corner radius,
// 16pt side / 14pt vertical insets, 8pt row spacing, badges at the
// 26F129 footprint (38pt number, 14pt zh, 9pt en, official line
// colour, pinned = white 3.5pt ring, no border otherwise
// (user 2026-12-02 「都不要」; the pinned ring stays as the
// only state mark).
//
// 26H08 (user 2026-11-29 "把这个改原生"): the two action buttons
// are real system buttons now — Liquid Glass style (.glass) on
// iOS 26+, .bordered below — tinted system blue (from) / the same
// red as before (to), at the native large control size, replacing
// the hand-drawn 12%-grey plates. The station name uses the native
// title3 text style so it follows Dynamic Type like system UI.
//
// The card's glass backplate stays UIKit (native untinted
// UIGlassEffect .regular on iOS 26+ since 26A17,
// solidCardColor() below); the SwiftUI content rides
// transparent above it. The container is
// pinned 16pt from both edges and 84pt above the safe-area bottom
// — above the native tab bar, never under it
// (native_fullscreen_gating_pages skill).
//
// 26A17 (user 2026-12-05 「线路图和配线图也加上出入口和
// 服务设施」): the card gains the real-map card's two
// collapsible sections (RealMapInfoSection, collapsed by
// default), fed natively from station-info/<city>.json via
// TransferDataLoader — Beijing + Shenyang bundled, other
// cities show 暂无数据. This one card serves both the
// 线路图 and 配线图 modes of the line-map page, so both
// get the sections.
//
// 26A18 (user 2026-12-05 「右上角的关闭按钮呢？」): title row
// gains the real-map card's top-right ✕ (native glass circle),
// closing through the bridge's existing 'close' action.
//
// 26A22 (user 2026-12-06 前门截图：服务设施展开后卡片顶出
// 屏幕、站名挤到状态栏；同日「卡片背景太透、文字看不清」):
// badges + sections moved into CardScrollArea (capped +
// scrollable, title/buttons fixed), and the UIKit glass
// container got its 0.85 readability plate back
// (AppDelegate setupMapCard) plus a top ceiling constraint
// so the card can never reach the status bar.

struct MapStationCardLine: Identifiable {
    let key: String
    var name: String = ""
    let colorHex: String
    let textHex: String
    let left: String
    let top: String
    let bottom: String
    var named: Bool = false
    let pinned: Bool
    var id: String { key }
}

/// 换乘形式 shared provider (C44 line-map card; C45
/// map card): directed line-pair forms from the
/// existing transfer-form table only
/// (transfer/<city>/transfer-form.json — Beijing +
/// Shanghai; the same BjTransferForm data route detail
/// shows). No file / no station entry = empty items =
/// the row is not shown; nothing is invented. Both
/// station cards (line-map MapStationCardView and the
/// real-map RealMapStationCard) read through here so
/// they can never drift apart.
enum StationTransferFormProvider {
    // Per-city cache: city -> station -> directed pair
    // "A>B" -> form entry. Loaded once per city.
    private struct Entry {
        var form: String
        /// Shanghai distance wording （约…/估算…–…米）,
        /// shown verbatim when present.
        var distText: String?
    }
    private static var cache: [String: [String: [String: Entry]]] = [:]
    // Measured per-pair metres (transfer-dist.json,
    // Beijing + Shanghai — the same table route detail
    // shows as 约X米). Loaded once per city.
    private static var distCache: [String: [String: [String: Int]]] = [:]

    private static func forms(
        city: String, name: String
    ) -> [String: Entry] {
        if cache[city] == nil {
            var byStation: [String: [String: Entry]] = [:]
            if let url = TransferDataLoader.urlForPath(
                "transfer/\(city)/transfer-form.json"),
               let data = try? Data(contentsOf: url),
               let root = TransferJSON.parse(data),
               let pairs = root.obj {
                for (station, pv) in pairs {
                    var m: [String: Entry] = [:]
                    for (pair, mv) in pv.obj ?? [] {
                        if let f = mv["form"]?.str, !f.isEmpty {
                            m[pair] = Entry(
                                form: f,
                                distText: mv["distText"]?.str)
                        }
                    }
                    if !m.isEmpty { byStation[station] = m }
                }
            }
            cache[city] = byStation
        }
        return cache[city]?[name] ?? [:]
    }

    private static func dists(
        city: String, name: String
    ) -> [String: Int] {
        if distCache[city] == nil {
            var byStation: [String: [String: Int]] = [:]
            if let url = TransferDataLoader.urlForPath(
                "transfer/\(city)/transfer-dist.json"),
               let data = try? Data(contentsOf: url),
               let root = TransferJSON.parse(data),
               let pairs = root.obj {
                for (station, pv) in pairs {
                    var m: [String: Int] = [:]
                    for (pair, mv) in pv.obj ?? [] {
                        if let n = mv.int { m[pair] = n }
                    }
                    if !m.isEmpty { byStation[station] = m }
                }
            }
            distCache[city] = byStation
        }
        return distCache[city]?[name] ?? [:]
    }

    /// Distance wording for one directed pair: the form
    /// table's own distText wins (Shanghai 约/估算
    /// wording), else the measured metres as 约X米.
    /// Neither = nil (row shows form only, never
    /// invented — same-station pins share one point, so
    /// a pin straight-line would fabricate ~0 m).
    private static func distText(
        pair: String, entry: Entry,
        dists: [String: Int], lang: SettingsLanguage
    ) -> String? {
        if let dt = entry.distText, !dt.isEmpty { return dt }
        if let d = dists[pair] {
            return SettingsStrings.t(
                "tr.transferDistOnly", lang: lang,
                vars: ["dist": String(d)])
        }
        return nil
    }

    /// Effective UI language for the form row's title /
    /// form names, resolving metro-lang the same way
    /// SettingsStore does (callers that already hold a
    /// resolved language pass it in instead).
    static var currentLanguage: SettingsLanguage {
        let d = UserDefaults.standard
        if d.bool(forKey: "metro-lang-explicit"),
           let l = d.string(forKey: "metro-lang"),
           let lang = SettingsLanguage(rawValue: l) {
            return lang
        }
        return SettingsLanguage.systemLanguage()
    }

    /// Localised form name via the existing tr.form.*
    /// strings; slug map mirrors
    /// TransferEngine.transferFormText (TransferLabels)
    /// — keep the two in sync. Unknown form = raw data
    /// text, never invented.
    private static func formText(
        _ form: String, lang: SettingsLanguage
    ) -> String {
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
        if let slug = slugs[form] {
            return SettingsStrings.t(
                "tr.form." + slug, lang: lang)
        }
        return form
    }

    /// Display items + one-line summary for one station.
    /// Same form both ways collapses to one ↔ item;
    /// direction-dependent forms keep both → items,
    /// matching the data. `lineNames` maps line key ->
    /// the card's own localised line name; a pair whose
    /// line is not on the card keeps its data key. The
    /// table is keyed by Chinese station name, so
    /// `name` must be the data (Chinese) name, not a
    /// localised display name.
    static func items(
        city: String, name: String,
        lineNames: [String: String],
        lang: SettingsLanguage
    ) -> (items: [String], summary: String) {
        let forms = forms(city: city, name: name)
        let dists = dists(city: city, name: name)
        func lineLabel(_ key: String) -> String {
            lineNames[key] ?? key
        }
        // "form · 约X米" when a distance is on record.
        func withDist(_ text: String, _ dist: String?) -> String {
            dist.map { text + " · " + $0 } ?? text
        }
        var items: [String] = []
        var summaryForms: [String] = []
        var seenPairs = Set<String>()
        for pair in forms.keys.sorted() {
            let parts = pair.split(separator: ">")
                .map(String.init)
            guard parts.count == 2,
                  let entry = forms[pair] else { continue }
            let unordered = parts.sorted().joined(separator: "|")
            if seenPairs.contains(unordered) { continue }
            seenPairs.insert(unordered)
            let reverse = parts[1] + ">" + parts[0]
            let text = formText(entry.form, lang: lang)
            if !summaryForms.contains(text) {
                summaryForms.append(text)
            }
            let dist = distText(pair: pair, entry: entry,
                                dists: dists, lang: lang)
            if let revEntry = forms[reverse],
               revEntry.form != entry.form {
                let revText = formText(revEntry.form, lang: lang)
                if !summaryForms.contains(revText) {
                    summaryForms.append(revText)
                }
                let revDist = distText(
                    pair: reverse, entry: revEntry,
                    dists: dists, lang: lang)
                items.append(
                    "\(lineLabel(parts[0])) → \(lineLabel(parts[1]))：\(withDist(text, dist))")
                items.append(
                    "\(lineLabel(parts[1])) → \(lineLabel(parts[0]))：\(withDist(revText, revDist))")
            } else {
                // Same form both ways, one ↔ row. Distance:
                // both directions measured and different =
                // 约A–B米 range of the two real values;
                // one direction only = that value.
                var merged = dist
                let revEntry = forms[reverse]
                let revDist = revEntry.flatMap {
                    distText(pair: reverse, entry: $0,
                             dists: dists, lang: lang)
                } ?? dists[reverse].map {
                    SettingsStrings.t(
                        "tr.transferDistOnly", lang: lang,
                        vars: ["dist": String($0)])
                }
                if merged == nil {
                    merged = revDist
                } else if let a = dists[pair],
                          let b = dists[reverse], a != b,
                          entry.distText == nil,
                          revEntry?.distText == nil {
                    merged = SettingsStrings.t(
                        "tr.transferDistOnly", lang: lang,
                        vars: ["dist": "\(min(a, b))–\(max(a, b))"])
                }
                items.append(
                    "\(lineLabel(parts[0])) ↔ \(lineLabel(parts[1]))：\(withDist(text, merged))")
            }
        }
        return (items, summaryForms.joined(separator: "、"))
    }
}

/// 换乘形式 summary row for station cards (C45): the
/// real-map card (RealMapStationCard) drops this in
/// beside its 出入口/服务设施/首末班 rows — same data,
/// same wording as the line-map card. Renders nothing
/// when the transfer-form table has no entry for the
/// station (no data, no row, never invented).
struct StationTransferFormSection: View {
    let city: String
    /// Data (Chinese) station name — the table's key.
    let stationName: String
    /// Line key -> localised line name, from the card.
    var lineNames: [String: String] = [:]
    let noDataText: String
    var lang: SettingsLanguage? = nil

    var body: some View {
        let resolvedLang = lang
            ?? StationTransferFormProvider.currentLanguage
        let result = StationTransferFormProvider.items(
            city: city, name: stationName,
            lineNames: lineNames, lang: resolvedLang)
        if !result.items.isEmpty {
            StationSummarySection(
                title: SettingsStrings.t(
                    "map.transferForm", lang: resolvedLang),
                summary: result.summary,
                rawItems: result.items,
                noDataText: noDataText,
                icon: "arrow.left.arrow.right")
        }
    }
}

final class MapStationCardModel: ObservableObject {
    @Published var name: String = ""
    /// Official English name from the data (web st.en,
    /// cleaned); empty = not shown, never invented.
    @Published var englishName: String = ""
    @Published var lines: [MapStationCardLine] = []
    @Published var fromLabel: String = ""
    @Published var toLabel: String = ""
    // 26A17 (user 2026-12-05 「线路图和配线图也加上出入口和
    // 服务设施」): the two collapsible sections the real-map
    // card already has, fed from the same station-info data.
    // Titles/no-data copy arrive localized from AppDelegate's
    // L() table, like fromLabel/toLabel arrive from the web.
    @Published var exits: [String] = []
    @Published var facilities: [String] = []
    /// 地上站/高架站 tag (StationElevationStore, OSM-derived),
    /// already localized by AppDelegate; empty = no tag
    /// (underground or unknown — never invented).
    @Published var elevationLabel: String = ""
    @Published var elevationUnderground: Bool = false
    @Published var firstLast: [String] = []
    @Published var transferLabel: String = ""
    @Published var firstLastTitle: String = ""
    @Published var exitsTitle: String = ""
    @Published var facilitiesTitle: String = ""
    @Published var noDataText: String = ""
    /// 换乘形式 row (user 2026-12-21 C44): items derived
    /// from the existing transfer-form table only
    /// (transfer/<city>/transfer-form.json, Beijing +
    /// Shanghai directed line-pair forms — the same
    /// BjTransferForm data route detail shows). Empty =
    /// no data for this station = the row is not shown;
    /// nothing is invented.
    @Published var transferFormTitle: String = ""
    @Published var transferFormItems: [String] = []
    @Published var transferFormSummary: String = ""

    var onFrom: (() -> Void)?
    var onTo: (() -> Void)?
    var onPin: ((String) -> Void)?
    // 26A18 (user 2026-12-05 「右上角的关闭按钮呢？」): the
    // top-right ✕ the card lost when the exits/facilities
    // sections landed (26A17) — closes through the same
    // __mapCardTap bridge ('close', already handled web-side).
    var onClose: (() -> Void)?

    // station-info/<city>.json, shaped
    // { "<station>": { "exits": [...], "facilities": [...] } } —
    // same source as RealMapStore.stationInfo (Beijing +
    // Shenyang bundled; cities without the file stay empty and
    // the sections show 暂无数据 — nothing invented). Cached
    // per city so a city switch reloads instead of serving the
    // previous city's data.
    private var infoCity: String?
    private var infoByStation: [String: TransferJSON] = [:]
    private func stationInfo(city: String, name: String) -> TransferJSON? {
        if infoCity != city {
            infoCity = city
            infoByStation = [:]
            if let url = TransferDataLoader.urlForPath("station-info/\(city).json"),
               let data = try? Data(contentsOf: url),
               let root = TransferJSON.parse(data), let pairs = root.obj {
                for (k, v) in pairs { infoByStation[k] = v }
            }
        }
        return infoByStation[name]
    }

    func update(name: String, englishName: String = "", city: String, rawLines: [[String: Any]],
                fromLabel: String, toLabel: String,
                elevationLabel: String = "",
                elevationUnderground: Bool = false,
                firstLast: [String] = [],
                transferLabel: String = "", firstLastTitle: String = "",
                exitsTitle: String, facilitiesTitle: String, noDataText: String) {
        self.elevationUnderground = elevationUnderground
        self.firstLast = firstLast
        self.transferLabel = transferLabel
        self.firstLastTitle = firstLastTitle
        self.name = name
        self.englishName = englishName
        self.elevationLabel = elevationLabel
        self.fromLabel = fromLabel
        self.toLabel = toLabel
        self.exitsTitle = exitsTitle
        self.facilitiesTitle = facilitiesTitle
        self.noDataText = noDataText
        let info = stationInfo(city: city, name: name)
        exits = (info?["exits"]?.arr ?? []).compactMap { $0.str }
        facilities = (info?["facilities"]?.arr ?? []).compactMap { $0.str }
        lines = rawLines.map { line in
            MapStationCardLine(
                key: line["key"] as? String ?? "",
                name: line["name"] as? String ?? "",
                colorHex: line["color"] as? String ?? "",
                textHex: line["text"] as? String ?? "",
                left: line["left"] as? String ?? "",
                top: line["top"] as? String ?? "",
                bottom: line["bottom"] as? String ?? "",
                named: (line["named"] as? Bool) == true,
                pinned: (line["pinned"] as? Bool) == true
            )
        }
        // 换乘形式 (C44; shared provider C45): same
        // data/wording as the real-map card. Note: the
        // table is keyed by Chinese station name, so a
        // localized (non-Chinese) card name finds no row
        // and the section stays hidden.
        let lang = StationTransferFormProvider.currentLanguage
        transferFormTitle = SettingsStrings.t(
            "map.transferForm", lang: lang)
        var nameByKey: [String: String] = [:]
        for line in lines where !line.name.isEmpty {
            nameByKey[line.key] = line.name
        }
        let formResult = StationTransferFormProvider.items(
            city: city, name: name,
            lineNames: nameByKey, lang: lang)
        transferFormItems = formResult.items
        transferFormSummary = formResult.summary
    }
}

// Same hex parsing as MapViewController.colorFromHex (kept local so
// this file stays self-contained).
private func mapCardColor(fromHex hex: String) -> Color? {
    var h = hex.trimmingCharacters(in: .whitespaces)
    if h.hasPrefix("#") { h = String(h.dropFirst()) }
    if h.count == 3 {
        var out = ""
        for ch in h { out.append(ch); out.append(ch) }
        h = out
    }
    guard h.count == 6, let v = UInt32(h, radix: 16) else { return nil }
    return Color(red: Double((v >> 16) & 0xff) / 255.0,
                 green: Double((v >> 8) & 0xff) / 255.0,
                 blue: Double(v & 0xff) / 255.0)
}

struct MapStationBadgeView: View {
    let line: MapStationCardLine
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var glass = GlassTintModel.shared

    var body: some View {
        let bg = mapCardColor(fromHex: line.colorHex) ?? .gray
        let fg = mapCardColor(fromHex: line.textHex) ?? .white
        // Official rectangular plate (user 2026-12-01;
        // proportions re-measured against the official badge
        // grid 2026-12-02): NO border (user 2026-12-02 final:
        // 「不要边」); pinned keeps a white 3.5pt ring as the
        // only state mark — with borderless badges the ring
        // stays clearly visible. Named lines Chinese over
        // English, centred like the official plates.
        Group {
            if line.top.isEmpty {
                VStack(alignment: .center, spacing: 1) {
                    Text(line.left)
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(fg)
                        .lineLimit(1)
                        .fixedSize()
                    if !line.bottom.isEmpty {
                        Text(line.bottom)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(fg.opacity(0.92))
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
            } else {
                HStack(spacing: 6) {
                    Text(line.left)
                        .font(.system(size: 46, weight: .bold))
                        .foregroundColor(fg)
                        .lineLimit(1)
                        .fixedSize()
                    VStack(alignment: .leading, spacing: 1) {
                        Text(line.top)
                            .font(.system(size: 19, weight: .bold))
                            .foregroundColor(fg)
                            .lineLimit(1)
                            .fixedSize()
                        Text(line.bottom)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(fg.opacity(0.92))
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
            }
        }
        .padding(.leading, 8)
        .padding(.trailing, 8)
        // Fixed badge height (2026-12-16 user 宋家庄站卡):
        // numbered plates (46pt digit) and named plates
        // （亦庄线 24+11pt) must render the same height in
        // one row. Official shape/colours unchanged, no
        // border; width stays content-sized.
        .frame(height: 58)
        // 线路标识液态玻璃 (user 2026-12-21): same glass
        // plate as LineBadgeView; solid plate when off.
        .modifier(LineBadgeGlassPlate(
            bg: bg, radius: 2, glassOn: glass.enabled,
            scope: .map))
        .overlay {
            if line.pinned {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .stroke(Color.white, lineWidth: 3.5)
            }
        }
    }
}

// Left-aligned wrapping row layout for the badges (iOS 16 Layout
// protocol) — replaces the manual x/y packing the UIKit card did.
struct MapBadgeFlowLayout: Layout {
    var spacing: CGFloat = 6

    // One row-packing pass shared by measuring and placing, so the
    // reported height always matches the rows actually placed
    // (2026-12-06: the two passes used different widths — measured
    // with an unspecified proposal as one row, placed wrapped into
    // two — and the second badge row drew outside the fields card
    // onto the search button). Callers inside stacks should give
    // this layout a finite width (e.g. .frame(maxWidth: .infinity))
    // so the measure pass sees the same width as placement.
    private func pack(subviews: Subviews, maxWidth: CGFloat)
        -> (rows: [[(sub: LayoutSubview, size: CGSize, x: CGFloat)]],
            rowHeights: [CGFloat], height: CGFloat, width: CGFloat) {
        var rows: [[(sub: LayoutSubview, size: CGSize, x: CGFloat)]] = []
        var rowHeights: [CGFloat] = []
        var row: [(sub: LayoutSubview, size: CGSize, x: CGFloat)] = []
        var x: CGFloat = 0, rowH: CGFloat = 0, contentW: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                rows.append(row)
                rowHeights.append(rowH)
                contentW = max(contentW, x - spacing)
                row = []
                x = 0
                rowH = 0
            }
            row.append((sub, size, x))
            x += size.width + spacing
            rowH = max(rowH, size.height)
        }
        if !row.isEmpty {
            rows.append(row)
            rowHeights.append(rowH)
            contentW = max(contentW, x - spacing)
        }
        let height = rowHeights.reduce(0, +) + spacing * CGFloat(max(0, rowHeights.count - 1))
        return (rows, rowHeights, height, contentW)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        let packed = pack(subviews: subviews, maxWidth: maxWidth)
        return CGSize(width: maxWidth == .infinity ? packed.width : maxWidth,
                      height: packed.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        // Pack rows first, then place each item vertically centered
        // in its row (the transfer station names in the route chain
        // used to stick to the row top, user 2026-12-02).
        let packed = pack(subviews: subviews, maxWidth: bounds.width)
        var y = bounds.minY
        for (i, r) in packed.rows.enumerated() {
            for item in r {
                item.sub.place(at: CGPoint(x: bounds.minX + item.x,
                                           y: y + (packed.rowHeights[i] - item.size.height) / 2),
                               proposal: ProposedViewSize(item.size))
            }
            y += packed.rowHeights[i] + spacing
        }
    }
}


// MARK: - Station card redesign (user 2026-12-16, 按图)
//
// Shared by the line-map card and the real-map sheet: big
// station name + English + 换乘站 marker, line capsules
// (colour dot + line name, every line), three expandable
// summary rows （出入口 / 服务设施 / 首末班）, and blue/red
// endpoint bar fused into the card glass. Summaries are derived
// from the existing data only; no data = 暂无数据.


struct StationCardTitle: View {
    let name: String
    let englishName: String
    let isTransfer: Bool
    let transferLabel: String
    var elevationLabel: String = ""
    var elevationUnderground: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(name)
                    .font(.title.weight(.bold))
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                if isTransfer && !transferLabel.isEmpty {
                    Text(transferLabel)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color(uiColor: .tertiarySystemFill),
                                    in: Capsule())
                        .fixedSize()
                }
                if !elevationLabel.isEmpty {
                    StationElevationChip(text: elevationLabel,
                                         isUnderground: elevationUnderground)
                }
            }
            if !englishName.isEmpty && englishName != name {
                Text(englishName)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Official line badge plate (user 2026-12-17: the colour-dot
/// capsule lost the 线路标志 — restore LineBadgeView, the same
/// official plate used everywhere else; no border, pinned
/// keeps the locked ring).
struct StationLineCapsule: View {
    let parts: BadgeParts
    let colorHex: String
    let textHex: String
    var pinned: Bool = false

    var body: some View {
        // Map station cards (line-map / 配线图 and the
        // real-map card sharing this capsule) follow
        // 地图标识透明度 (C44).
        LineBadgeView(parts: parts, colorHex: colorHex,
                      textHex: textHex, large: true, locked: pinned,
                      scope: .map)
    }
}

/// Summary text derived from existing items only: the
/// labels before the first colon (exit names / facility
/// names), first three joined; falls back to the first
/// item clipped. Empty items = no summary (caller shows
/// 暂无数据）.
enum StationCardSummary {
    static func labels(_ items: [String]) -> String {
        let cleaned = items.map {
            $0.split(whereSeparator: { $0.isWhitespace })
                .joined(separator: " ")
        }.filter { !$0.isEmpty }
        guard let first = cleaned.first else { return "" }
        var labels: [String] = []
        for item in cleaned {
            let head = item.split(separator: "：", maxSplits: 1).first
                .map(String.init) ?? item
            let head2 = head.split(separator: ":", maxSplits: 1).first
                .map(String.init) ?? head
            let label = head2.trimmingCharacters(in: .whitespaces)
            if !label.isEmpty && label.count <= 14
                && !labels.contains(label) {
                labels.append(label)
            }
            if labels.count >= 3 { break }
        }
        if labels.isEmpty {
            return String(first.prefix(28))
        }
        var s = labels.joined(separator: "、")
        if cleaned.count > labels.count { s += "…" }
        return s
    }

    static func firstItem(_ items: [String]) -> String {
        guard let first = items.first else { return "" }
        return items.count > 1 ? first + "…" : first
    }
}

/// One summary row (user 2026-12-17 按图): icon + title +
/// one-line summary + chevron; tap opens a secondary page
/// (sheet) with the full items, not in-place expansion.
struct StationSummarySection: View {
    let title: String
    let summary: String
    let rawItems: [String]
    let noDataText: String
    var icon: String = "info.circle"
    @State private var showDetail = false

    private var items: [String] {
        var seen = Set<String>()
        return rawItems.compactMap { item in
            var t = item
            while t.contains("口口") {
                t = t.replacingOccurrences(of: "口口", with: "口")
            }
            t = t.split(whereSeparator: { $0.isWhitespace })
                .joined(separator: " ")
            guard !t.isEmpty else { return nil }
            return seen.insert(t).inserted ? t : nil
        }
    }

    var body: some View {
        Button { if !items.isEmpty { showDetail = true } } label: {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: icon)
                    .font(.body)
                    .foregroundColor(.blue)
                    .frame(width: 24)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                    .fixedSize()
                Spacer(minLength: 8)
                Text(items.isEmpty ? noDataText
                     : (summary.isEmpty
                        ? StationCardSummary.labels(items) : summary))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if !items.isEmpty {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.secondary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showDetail) {
            NavigationView {
                List(items, id: \.self) { item in
                    Text(item)
                        .font(.body)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .listStyle(.insetGrouped)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    // Exit button (user 2026-12-18 「补齐
                    // 所有的退出按钮」): this summary
                    // sheet only had swipe-to-dismiss.
                    // Native toolbar xmark (system glass
                    // circle in the sheet's nav bar).
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button(role: .cancel) {
                            showDetail = false
                        } label: {
                            Label(title, systemImage: "xmark")
                                .labelStyle(.iconOnly)
                                .font(.body.weight(.semibold))
                        }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }
}

/// Bottom endpoint bar (user 2026-12-17 「改回之前的
/// 样式」, reversing the B25 tinted-glass capsules):
/// restored to the earlier fused-into-the-card bar —
/// a hairline above, a vertical divider between the two
/// equal halves, blue hollow circle for departure and
/// green hollow square for destination, primary text,
/// no capsule plates. This shared component is used by
/// every station card: line-map / 配线图 and the
/// real-map normal / construction cards.
///
/// Pressed state (user 2026-12-17 「点击有阴影」):
/// while pressed, that half shows a light-grey rounded
/// plate with a soft shadow and scales down a touch;
/// released, it melts back into the card.
///
/// Hit-testing: plain Buttons whose labels carry
/// .contentShape(Rectangle()) over the full half, so
/// nothing intercepts the tap.
struct StationEndpointButtons: View {
    let fromTitle: String
    let toTitle: String
    let onFrom: () -> Void
    let onTo: () -> Void
    @ObservedObject private var glass = GlassTintModel.shared

    // C71 (user 2026-12-24): the departure circle /
    // destination square themselves become Liquid Glass
    // — same size, same blue/green outline, same text
    // and layout; only the hollow interior takes one
    // native tinted-glass layer. Glass off / below
    // iOS 26 keeps the original hollow outline.
    @ViewBuilder
    private func endpointGlyph(square: Bool,
                               color: Color) -> some View {
        let outline = Group {
            if square {
                RoundedRectangle(cornerRadius: 3,
                                 style: .continuous)
                    .stroke(color, lineWidth: 3)
                    .frame(width: 17, height: 17)
            } else {
                Circle()
                    .stroke(color, lineWidth: 3)
                    .frame(width: 18, height: 18)
            }
        }
        // C75: hollow outline only in the app-switcher
        // snapshot (the tinted interior glass washes out
        // there; the coloured outline carries the colour).
        if #available(iOS 26.0, *), glass.enabled,
           !glass.isSnapshotInactive {
            if square {
                outline.glassEffect(
                    .regular.tint(color.opacity(0.35))
                        .interactive(),
                    in: RoundedRectangle(cornerRadius: 3,
                                         style: .continuous))
            } else {
                outline.glassEffect(
                    .regular.tint(color.opacity(0.35))
                        .interactive(),
                    in: Circle())
            }
        } else {
            outline
        }
    }

    // 26C05 定案 (user 2026-12-19 06:35, replacing the
    // 26C04 solid square plates): icon + text sit
    // directly on the glass card with no button plate
    // at all, divider line above, shadow only while
    // pressed.
    var body: some View {
        VStack(spacing: 8) {
            Divider()
            HStack(spacing: 8) {
                endpointButton(title: fromTitle, action: onFrom) {
                    endpointGlyph(square: false, color: .blue)
                        .allowsHitTesting(false)
                }
                endpointButton(title: toTitle, action: onTo) {
                    endpointGlyph(
                        square: true,
                        color: Color(red: 0x30 / 255,
                                     green: 0xD1 / 255,
                                     blue: 0x58 / 255))
                        .allowsHitTesting(false)
                }
            }
        }
        .padding(.top, 2)
    }

    @ViewBuilder
    private func endpointButton<Icon: View>(
        title: String, action: @escaping () -> Void,
        @ViewBuilder icon: () -> Icon) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                icon()
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .frame(height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(EndpointOnGlassButtonStyle())
        .frame(maxWidth: .infinity)
    }
}

/// Endpoint entry directly on the glass card
/// (user 2026-12-19 06:35 就在玻璃上、不显示为按钮):
/// no plate, no fill, no border — icon + text only.
/// Shadow/feedback appears only while pressed
/// (按下才显示阴影，平时无阴影).
private struct EndpointOnGlassButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .shadow(color: .black.opacity(
                        configuration.isPressed ? 0.45 : 0),
                    radius: configuration.isPressed ? 6 : 0,
                    x: 0,
                    y: configuration.isPressed ? 2 : 0)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.15),
                       value: configuration.isPressed)
    }
}

struct MapStationCardView: View {
    @ObservedObject var model: MapStationCardModel

    var body: some View {
        // Redesigned station card (user 2026-12-16 按图):
        // big name + English + 换乘站 marker, line capsules,
        // three expandable summary rows, endpoint bar fused
        // into the card glass. Card backplate stays the UIKit
        // native glass + 0.90 readability plate (偏实）.
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                StationCardTitle(name: model.name,
                                 englishName: model.englishName,
                                 isTransfer: model.lines.count > 1,
                                 transferLabel: model.transferLabel,
                                 elevationLabel: model.elevationLabel,
                                 elevationUnderground: model.elevationUnderground)
                Spacer(minLength: 8)
                Button { model.onClose?() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Color(uiColor: .tertiarySystemFill)))
                }
                .buttonStyle(.plain)
            }
            CardScrollArea {
                if !model.lines.isEmpty {
                    MapBadgeFlowLayout(spacing: 6) {
                        ForEach(model.lines) { line in
                            Button {
                                model.onPin?(line.key)
                            } label: {
                                StationLineCapsule(
                                    parts: BadgeParts(left: line.left,
                                                      top: line.top,
                                                      bottom: line.bottom,
                                                      named: line.named),
                                    colorHex: line.colorHex,
                                    textHex: line.textHex,
                                    pinned: line.pinned)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                // 换乘形式 (C44): only when the existing
                // transfer-form data has this station —
                // no data, no row (never invented).
                if !model.transferFormItems.isEmpty {
                    StationSummarySection(
                        title: model.transferFormTitle,
                        summary: model.transferFormSummary,
                        rawItems: model.transferFormItems,
                        noDataText: model.noDataText,
                        icon: "arrow.left.arrow.right")
                        .id(model.name + "|transferform")
                }
                StationSummarySection(
                    title: model.exitsTitle,
                    summary: StationCardSummary.labels(model.exits),
                    rawItems: model.exits,
                    noDataText: model.noDataText, icon: "door.left.hand.open")
                    .id(model.name + "|exits")
                StationSummarySection(
                    title: model.facilitiesTitle,
                    summary: StationCardSummary.labels(model.facilities),
                    rawItems: model.facilities,
                    noDataText: model.noDataText, icon: "building.2")
                    .id(model.name + "|facilities")
                StationSummarySection(
                    title: model.firstLastTitle,
                    summary: StationCardSummary.firstItem(model.firstLast),
                    rawItems: model.firstLast,
                    noDataText: model.noDataText, icon: "clock")
                    .id(model.name + "|firstlast")
            }
            StationEndpointButtons(
                fromTitle: model.fromLabel,
                toTitle: model.toLabel,
                onFrom: { model.onFrom?() },
                onTo: { model.onTo?() })
        }
        .padding(.horizontal, 16)
        // Shorter card (user 2026-12-17): vertical insets
        // 14 -> 10 (with the 44pt buttons and the lower
        // CardScrollArea cap, the card sits noticeably
        // lower-profile over the map).
        .padding(.vertical, 10)
    }
}

// Owns the hosting controller so AppDelegate never needs SwiftUI
// types: it adds `viewController` as a child inside the existing
// glass container and forwards mapCardFrame dicts to `update`.
final class MapStationCardHost {
    let model = MapStationCardModel()
    let viewController: UIHostingController<MapStationCardView>

    init() {
        viewController = UIHostingController(rootView: MapStationCardView(model: model))
        viewController.view.backgroundColor = .clear
        // The card height follows the SwiftUI content (station name
        // + wrapped badge rows + buttons), same as the old stack.
        viewController.sizingOptions = [.intrinsicContentSize]
    }

    func update(name: String, englishName: String = "", city: String, rawLines: [[String: Any]],
                fromLabel: String, toLabel: String,
                elevationLabel: String = "",
                elevationUnderground: Bool = false,
                firstLast: [String] = [],
                transferLabel: String = "", firstLastTitle: String = "",
                exitsTitle: String, facilitiesTitle: String, noDataText: String) {
        model.update(name: name, englishName: englishName, city: city, rawLines: rawLines,
                     fromLabel: fromLabel, toLabel: toLabel,
                     elevationLabel: elevationLabel,
                     elevationUnderground: elevationUnderground,
                     firstLast: firstLast,
                     transferLabel: transferLabel, firstLastTitle: firstLastTitle,
                     exitsTitle: exitsTitle, facilitiesTitle: facilitiesTitle,
                     noDataText: noDataText)
    }
}
