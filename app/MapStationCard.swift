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
    /// Station also serves a national-railway station
    /// (user 2026-12-17 「带有火车站的直接就写一个站」):
    /// the title shows a plain 「站」 mark.
    @Published var isRailway: Bool = false
    @Published var firstLast: [String] = []
    @Published var transferLabel: String = ""
    @Published var firstLastTitle: String = ""
    @Published var exitsTitle: String = ""
    @Published var facilitiesTitle: String = ""
    @Published var noDataText: String = ""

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
        self.isRailway = RailwayStationMark.isRailway(city: city, station: name)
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
        .background(bg)
        .cornerRadius(2)
        .overlay {
            if line.pinned {
                RoundedRectangle(cornerRadius: 2)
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


/// 「站」 mark for stations that also serve a national-
/// railway station (user 2026-12-17 「带有火车站的直接就
/// 写一个站」, e.g. 北京站 / 北京西站): one plain character,
/// no icon artwork. Membership is the existing railway
/// table (TransferTables.railwayStations, same set that
/// drives the 中国铁路 route button, air-rail stations
/// included); the card name may arrive in traditional
/// characters, so the hant form matches too. Only one
/// 「站」 ever shows (user 2026-12-17 「只保留一个站不写
/// 站站」): a name already ending in 站 (北京西站) gets
/// no chip; the chip is for names without it (西直门).
enum RailwayStationMark {
    static func isRailway(city: String, station: String) -> Bool {
        if station.hasSuffix("站") { return false }
        let list = TransferTables.railwayStations[city] ?? []
        return list.contains(station)
            || list.contains { transferToHant($0) == station }
    }
}

struct RailwayStationChip: View {
    @Environment(\.colorScheme) private var colorScheme
    var body: some View {
        Text("站")
            .font(.caption.weight(.bold))
            .foregroundColor(colorScheme == .dark
                ? Color(red: 0.65, green: 0.82, blue: 1.0)
                : Color(red: 0.08, green: 0.32, blue: 0.62))
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Color(red: 0.15, green: 0.45, blue: 0.85)
                            .opacity(colorScheme == .dark ? 0.34 : 0.16),
                        in: Capsule())
            .fixedSize()
            .accessibilityLabel("火车站")
    }
}

struct StationCardTitle: View {
    let name: String
    let englishName: String
    let isTransfer: Bool
    let transferLabel: String
    var elevationLabel: String = ""
    var elevationUnderground: Bool = false
    var isRailway: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(name)
                    .font(.title.weight(.bold))
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                if isRailway {
                    RailwayStationChip()
                }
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
        LineBadgeView(parts: parts, colorHex: colorHex,
                      textHex: textHex, large: true, locked: pinned)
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
            }
            .presentationDetents([.medium, .large])
        }
    }
}

/// Bottom endpoint buttons, scheme B (user 2026-12-17):
/// one plate, blue-ring 出发 on the left, green-square
/// 到达 on the right, hairline divider between. The icons
/// are redrawn here with SwiftUI shapes — hollow blue
/// circle ring / hollow green square ring only, no centre
/// marks (user 2026-12-17 「去掉中间实心点，只留空心
/// 圈框」) — not the supplied image, no image asset.
/// Shared by the line-map card and the real-map sheet.
///
/// Plate (user 2026-12-17 「出发到达条与站卡玻璃融为
/// 一体」): NO plate of its own — no glass, no material,
/// no backing, no border. The two halves sit directly on
/// the station card's own glass surface, so the bar and
/// the card read as one piece of glass; only the middle
/// hairline divider separates 出发 from 到达. (Earlier
/// same-day steps — white plate, then its own static
/// glass plate — are superseded.) The button style adds
/// no pressed wash — taps register with no visual press
/// effect (user 2026-12-17 「不要按钮按压效果」).
///
/// Hit-testing (user 2026-12-17 「点不了」 on an earlier
/// version): plain Buttons whose labels carry
/// .contentShape(Rectangle()) over the full half-bar, so
/// nothing intercepts the tap.
struct StationEndpointButtons: View {
    let fromTitle: String
    let toTitle: String
    let onFrom: () -> Void
    let onTo: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button(action: onFrom) {
                HStack(spacing: 8) {
                    // Departure: hollow blue ring only.
                    Circle()
                        .stroke(Color(red: 0.10, green: 0.45,
                                      blue: 0.95),
                                lineWidth: 3)
                        .frame(width: 18, height: 18)
                        .allowsHitTesting(false)
                    Text(fromTitle)
                        .font(.body.weight(.semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .frame(height: 48)
                .contentShape(Rectangle())
            }
            // Frame the Button itself, not just its label: with
            // only the label framed, each button sized to its
            // content and the two icon+label groups bunched
            // toward the divider instead of centring in their
            // halves (user 2026-12-17 时光街截图「没对齐」).
            .frame(maxWidth: .infinity)
            .buttonStyle(EndpointHalfButtonStyle())
            // Middle divider.
            Rectangle()
                .fill(Color.primary.opacity(0.14))
                .frame(width: 1, height: 28)
                .allowsHitTesting(false)
            Button(action: onTo) {
                HStack(spacing: 8) {
                    // Destination: hollow green square ring only.
                    RoundedRectangle(cornerRadius: 3)
                        .stroke(Color(red: 0.08, green: 0.65,
                                      blue: 0.35),
                                lineWidth: 3)
                        .frame(width: 17, height: 17)
                        .allowsHitTesting(false)
                    Text(toTitle)
                        .font(.body.weight(.semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .frame(height: 48)
                .contentShape(Rectangle())
            }
            // Frame the Button itself, not just its label: with
            // only the label framed, each button sized to its
            // content and the two icon+label groups bunched
            // toward the divider instead of centring in their
            // halves (user 2026-12-17 时光街截图「没对齐」).
            .frame(maxWidth: .infinity)
            .buttonStyle(EndpointHalfButtonStyle())
        }
        // No plate modifier: fused into the card glass.
    }
}

/// No press effect for one half of the endpoint bar
/// (user 2026-12-17 「不要按钮按压效果」): the label is
/// returned unchanged whether pressed or not — no wash,
/// no dimming, no scale.
private struct EndpointHalfButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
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
                                 elevationUnderground: model.elevationUnderground,
                                 isRailway: model.isRailway)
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
