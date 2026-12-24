import UIKit
import SwiftUI
import Combine

// MARK: - Native Line Diagram （车站通长， embedded in Search -> SwiftUI, SDK 27.2)
//
// Vertical line diagram in the style of the in-train signage the
// user supplied (2026-12-01): navy banner with the line badge +
// 开往X → / To X, a vertical line in the official line colour,
// station names (Chinese + English), plain white dots for normal
// stations and a transfer marker + coloured arrow + 换乘X号线 for
// interchanges. Out-of-station transfers （木樨地 1<->16, user
// 2026-12-15, restyled 2026-12-16) grey only the arrows
// inside the interchange circle — the arrow band keeps the
// target line's colour （木樨地换16号线带为16号线色） — and
// append 「·出站换乘」. Same rule every city (registry-driven,
// no per-city list). Loop lines are drawn as a ring instead (user
// 2026-12-02): stations equally spaced on an official-colour
// circle, names radial outside, direction arrowheads on the
// ring. Rendered natively from the same TransferEngine data as
// the Search tab (routes order, station English names, official
// colours) — no images. Since 2026-12-03 (user: 车站通长融入搜索）
// the diagram is embedded in the Search tab's line-stations
// page behind a 列表 / 通长 toggle — there is no standalone
// tab any more. Tapping a station opens its detail inside
// the Search stack (LineDiagramStore.onOpenStation).

// MARK: - Diagram fonts （通长字体， user 2026-12-13)
//
// 车站通长 text is set in 思源黑体 for Chinese and Arial for
// Latin/digits (user: 「把通长字体统一换成这两种 思源黑（中）
// 和Arival（英）」 — Arival read as Arial). The Chinese face
// is a subset of Noto Sans CJK SC (the Source Han Sans family)
// bundled as QingMetroSansSC-Regular/Bold (SIL OFL 1.1, renamed
// per the reserved-name rule; see app/fonts/make_diagram_font.py
// and app/fonts/OFL.txt, registered via UIAppFonts). Arial is
// commercial and must not be bundled — iOS ships ArialMT /
// Arial-BoldMT, called by name. Mixed strings （换乘10号线，
// 暂缓开通 To Be opened) are split into per-script runs so
// digits/Latin really render in Arial and Chinese in 思源黑.
// Characters outside the subset (future station names) fall
// back to PingFang through the descriptor cascade list.
// Line badges are NOT diagram text and keep their own font
// (badge style rule).

enum DiagramFont {
    static func uiFont(size: CGFloat, bold: Bool, cjk: Bool) -> UIFont {
        let primary = cjk
            ? (bold ? "QingMetroSansSC-Bold" : "QingMetroSansSC-Regular")
            : (bold ? "Arial-BoldMT" : "ArialMT")
        let fallbacks = cjk
            ? [bold ? "PingFangSC-Semibold" : "PingFangSC-Regular",
               bold ? "Arial-BoldMT" : "ArialMT"]
            : [bold ? "PingFangSC-Semibold" : "PingFangSC-Regular"]
        let descriptor = UIFontDescriptor(name: primary, size: size)
            .addingAttributes([.cascadeList: fallbacks.map {
                UIFontDescriptor(name: $0, size: size)
            }])
        return UIFont(descriptor: descriptor, size: size)
    }

    static func isCJK(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x3400...0x9FFF,   // CJK unified + extension A
             0xF900...0xFAFF,   // compatibility ideographs
             0x3040...0x30FF,   // hiragana / katakana
             0xAC00...0xD7AF,   // hangul
             0x3000...0x303F,   // CJK punctuation
             0xFF00...0xFFEF:   // fullwidth forms
            return true
        default:
            return false
        }
    }

    /// Per-script runs: CJK in 思源黑， everything else in Arial.
    static func attributed(_ text: String, size: CGFloat, bold: Bool) -> AttributedString {
        var result = AttributedString()
        var run = ""
        var runCJK: Bool? = nil
        func flush() {
            guard let cjk = runCJK, !run.isEmpty else { return }
            var part = AttributedString(run)
            part.font = Font(uiFont(size: size, bold: bold, cjk: cjk))
            result += part
            run = ""
        }
        for ch in text {
            let cjk = ch.unicodeScalars.first.map(isCJK) ?? false
            if runCJK == nil || runCJK == cjk {
                runCJK = cjk
                run.append(ch)
            } else {
                flush()
                runCJK = cjk
                run.append(ch)
            }
        }
        flush()
        return result
    }
}

/// Diagram text in 思源黑/Arial. `size` is the point size at
/// the default Dynamic Type setting; with `dynamic` it scales
/// like the system text style it replaces (.body/.caption/…),
/// otherwise it stays fixed (ring labels, which were fixed
/// .system(size:) before).
struct DiagramText: View {
    let text: String
    let bold: Bool
    @ScaledMetric private var scaledSize: CGFloat
    private let fixedSize: CGFloat?
    private let baseSize: CGFloat

    init(_ text: String, size: CGFloat, bold: Bool = false,
         relativeTo style: Font.TextStyle = .body, dynamic: Bool = true) {
        self.text = text
        self.bold = bold
        self.baseSize = size
        self.fixedSize = dynamic ? nil : size
        _scaledSize = ScaledMetric(wrappedValue: size, relativeTo: style)
    }

    var body: some View {
        Text(DiagramFont.attributed(text, size: fixedSize ?? scaledSize, bold: bold))
    }
}

protocol LineDiagramBridge: AnyObject {
    var lineDiagramCurrentCity: String { get }
    var lineDiagramSettingsStore: SettingsStore? { get }
    func lineDiagramOpenStation(_ name: String)
}

final class LineDiagramStore: ObservableObject {
    weak var bridge: LineDiagramBridge?

    private(set) var engine: TransferEngine?
    @Published var dataReady = false
    @Published var dataVersion = 0
    private var loadGeneration = 0
    /// 建设图检索 state the loaded engine was built with;
    /// toggling the plan map / 通用 switch reloads. Without
    /// this the diagram kept the operating network only, so
    /// plan-only lines （22号线/京雄快线） never resolved and
    /// the 通长 page spun forever (user 2026-12-10).
    /// Data variant the engine was built with
    /// (ConstructionMap48.searchDataVariant: 0 operating,
    /// 1 建设图 full, 2 建设地图 packed, 3 December
    /// 22号线 only); a face switch reloads on change.
    private var dataVariant = 0

    @Published var city: String = "bj"
    /// Line shown by the diagram, driven by the Search
    /// page (the diagram is embedded in its line-stations
    /// view since 2026-12-03); nil before the first show.
    @Published var lineKey: String?
    /// false = travel towards the last station in data order
    /// (loop lines: 内环， +1 order per TransferLabels.loopRing);
    /// true = the other direction （外环 / towards the first).
    @Published var reversed: Bool = false

    /// Station-tap handler installed by the Search page
    /// (opens the station detail inside the Search stack).
    /// Falls back to the bridge when unset.
    var onOpenStation: ((String) -> Void)?

    func openStation(_ name: String) {
        if let onOpenStation = onOpenStation {
            onOpenStation(name)
        } else {
            bridge?.lineDiagramOpenStation(name)
        }
    }

    /// The Search page drives which line is shown; a line
    /// change resets the direction (same as picking the
    /// line in the old standalone line list did).
    func showLine(_ key: String) {
        if lineKey != key {
            lineKey = key
            reversed = false
        }
    }

    func t(_ key: String, _ vars: [String: String] = [:]) -> String {
        if let e = engine { return e.t(key, vars) }
        let lang = bridge?.lineDiagramSettingsStore?.effectiveLanguage ?? .zhHans
        return SettingsStrings.t(key, lang: lang, vars: vars)
    }

    // MARK: Shell sync

    func syncFromShell() {
        guard let bridge = bridge else { return }
        let c = bridge.lineDiagramCurrentCity
        if c != city || engine == nil {
            cityDidChange(c)
        } else if ConstructionMap48.searchDataVariant(city: c) != dataVariant {
            // Plan-mode toggle only: swap the engine data,
            // keep the shown line / direction untouched.
            loadCity(c)
        } else {
            syncEngineLang()
        }
    }

    func syncEngineLang() {
        guard let e = engine, let ss = bridge?.lineDiagramSettingsStore else { return }
        let lang = ss.effectiveLanguage
        if e.lang != lang {
            e.lang = lang
            dataVersion += 1
        }
    }

    private func cityDidChange(_ c: String) {
        city = c
        lineKey = nil
        reversed = false
        loadCity(c)
    }

    private func loadCity(_ c: String) {
        dataReady = false
        loadGeneration += 1
        let gen = loadGeneration
        NativeCityDataCache.shared.load(c) { [weak self] data in
            guard let self = self, gen == self.loadGeneration else { return }
            if let data = data {
                let lang = self.bridge?.lineDiagramSettingsStore?.effectiveLanguage ?? .zhHans
                self.dataVariant = ConstructionMap48.searchDataVariant(city: c)
                // 建设地图 mode: packed construction lines
                // get a 通长 diagram too (user 2026-12-20).
                // December face: 22号线-only variant, never
                // the full construction set (C73).
                self.engine = TransferEngine(
                    data: self.dataVariant == 2
                        ? ConstructionMap48.augmentedForSearch(data)
                        : (self.dataVariant == 3
                            ? BjPlanData.augmented(
                                data, dec2026Only: true)
                            : (self.dataVariant == 1
                                ? BjPlanData.augmented(data)
                                : data)),
                    lang: lang)
                self.dataReady = true
                self.dataVersion += 1
            } else {
                self.dataReady = false
            }
        }
    }

    // MARK: Derived line data

    var lines: [TransferEngine.TtLineInfo] {
        engine?.ttLineList() ?? []
    }

    var currentLine: TransferEngine.TtLineInfo? {
        guard let k = lineKey else { return lines.first }
        return lines.first { $0.key == k } ?? lines.first
    }

    /// Stations in travel order for the selected direction.
    func travelStations(_ line: TransferEngine.TtLineInfo) -> [String] {
        // DAX diagram: ordinary/建设图 data shows the
        // operating sequence (displayedDaxStations guard
        // against a stale augmented list); 建设地图
        // search data carries the merged 北延 sequence
        // 丽泽商务区—草桥—大兴新城—大兴机场 (C72), 京雄快线
        // diagrams separately under JX.
        let sts = (line.key == "DAX"
            && !ConstructionMap48.isSearchActive(city: city))
            ? BjPlanData.displayedDaxStations : line.stations
        return reversed ? Array(sts.reversed()) : sts
    }

    /// Destination terminus for the banner / direction picker
    /// (non-loop lines only).
    func destination(_ line: TransferEngine.TtLineInfo) -> String {
        reversed ? (travelStations(line).first ?? "") : (travelStations(line).last ?? "")
    }

    func station(_ name: String) -> TransferStation? {
        engine?.data.stationByName[name]
    }

    /// Other lines serving a station (transfer arrows).
    /// An extension/phase entry of another listed line is
    /// the same line continuing, not a second interchange
    /// line: 东坝北 on 3号线一期东段 listed 3号线/12号线/
    /// 12号线东延（剩余段）, truncating the label and
    /// stacking two same-colour arrow strips (user
    /// 2026-12-22). Drop the extension entry, keep the
    /// base line; branch/link lines with their own
    /// identity （支线/联络线） keep their entry.
    func transferLines(_ name: String, excluding key: String) -> [LineBadgeInfo] {
        guard let e = engine else { return [] }
        let others = e.stationLines(name).filter { $0.key != key }
        let markers = ["一期", "二期", "三期", "四期",
                       "东延", "西延", "南延", "北延",
                       "加站", "站启用改造", "改造拆分"]
        func isExtension(_ packed: String, of base: String) -> Bool {
            var heads = [base]
            if let dash = base.firstIndex(of: "-") {
                heads.append(String(base[..<dash]))
            }
            for head in heads where head.count >= 2
                && packed.hasPrefix(head) {
                let rest = packed.dropFirst(head.count)
                if let next = rest.first, next.isNumber { continue }
                if markers.contains(where: { rest.hasPrefix($0) })
                    || rest.hasSuffix("加站")
                    || rest.contains("启用改造") {
                    return true
                }
            }
            return false
        }
        var seen = Set<String>()
        return others.filter { other in
            if !seen.insert(other.name).inserted { return false }
            return !others.contains {
                $0.key != other.key && isExtension(other.name, of: $0.name)
            }
        }
    }

    /// Out-of-station transfer between two lines at one station
    /// name （木樨地 1<->16: user 2026-12-15 「木樨地是出站换乘，
    /// 提示出站换乘，箭头灰色」; 2026-12-16 clarified the grey
    /// is the arrows inside the circle, the band keeps the
    /// target line colour). Judged from the same
    /// transfers.json registry the router uses — no second
    /// hand-kept list: a same-name entry (no `other`) whose
    /// `pairs` (Shanghai) or `lines` cover both keys, or a
    /// different-name entry whose otherLines cover the target.
    /// `corridor` entries are in-station passages （杭州火车东站）
    /// and never count; 复兴门 1<->2 stays in-station because
    /// its entry's otherLines is only 19 （太平桥）.
    func isOutOfStationTransfer(station: String, from: String, to: String) -> Bool {
        guard let e = engine else { return false }
        if let info = e.data.transfers[station], !info.corridor {
            if info.other != nil {
                if info.lines.contains(from), info.otherLines.contains(to) { return true }
            } else if let pairs = info.pairs {
                if pairs.contains(where: { $0.count >= 2 &&
                    (($0[0] == from && $0[1] == to) || ($0[0] == to && $0[1] == from)) }) {
                    return true
                }
            } else if info.lines.contains(from), info.lines.contains(to) {
                return true
            }
        }
        // Reverse side of a different-name entry （牛街/太平桥）.
        for (name, info) in e.data.transfers where info.other == station && !info.corridor {
            _ = name
            if info.otherLines.contains(from), info.lines.contains(to) { return true }
        }
        return false
    }

    /// Arrow-band colours for a station's transfer bar:
    /// always the connecting (target) line's own colour,
    /// out-of-station included (user 2026-12-16: 木樨地换
    /// 16号线带为16色 — the grey moved to the arrows inside
    /// the interchange circle, see InterchangeIcon).
    func transferArrowColors(station: String, from: String,
                             others: [LineBadgeInfo]) -> [Color] {
        _ = station; _ = from
        // Same-colour strips never stack: two entries in
        // one colour read as one double-height strip
        // （东坝北 12号线+12号线东延， user 2026-12-22).
        var seen = Set<String>()
        return others.compactMap {
            seen.insert($0.color.uppercased()).inserted
                ? transferColor(fromHex: $0.color) : nil
        }
    }

    func hasOutOfStationTransfer(station: String, from: String,
                                 others: [LineBadgeInfo]) -> Bool {
        others.contains {
            isOutOfStationTransfer(station: station, from: from, to: $0.key)
        }
    }

    /// Primary/secondary station labels for the current language:
    /// signage always shows Chinese + English; English UI swaps
    /// the order, Traditional converts the Chinese.
    func stationLabels(_ name: String) -> (primary: String, secondary: String) {
        let st = station(name)
        let cn = st?.n ?? name
        let en = st?.en ?? ""
        switch engine?.lang ?? .zhHans {
        case .english, .spanishMX, .japanese, .german, .portugueseBR:
            return (en.isEmpty ? cn : en, cn)
        case .zhHant:
            return (transferToHant(cn), en)
        default:
            return (cn, en)
        }
    }

    /// Direction-copy terminus name （开往X）: Chinese UI
    /// follows the railway-only 站 rule (user 2026-12-17,
    /// TransferEngine.dirStationStr); Latin UI keeps the
    /// English station name. Loop lines show 内环/外环
    /// here — the diagram has no current station, so no
    /// next station can be named.
    func terminusLabel(_ name: String) -> String {
        if let engine, !engine.lang.usesLatinNames {
            return engine.dirStationStr(name)
        }
        return stationLabels(name).primary
    }
}

// MARK: - View

/// The diagram itself, embedded in the Search tab's
/// line-stations page （列表 / 通长 toggle, user 2026-12-03:
/// 车站通长融入搜索）. The line comes from the Search page
/// (lineKey init param); the store mirrors it so the
/// vertical diagram's scroll reset and direction state
/// keep working. The old standalone tab (its own
/// NavigationStack + line list) is gone — line picking
/// happens in the Search tab's line list, and the Search
/// page owns the navigation title / back behaviour.
struct LineDiagramContentView: View {
    @EnvironmentObject var store: LineDiagramStore
    @Environment(\.colorScheme) private var colorScheme
    let lineKey: String
    /// Measured canvas width for the ring diagram's
    /// outer frame height (Duo run #21): the frame
    /// height must follow the ACTUAL width, not the
    /// old fixed 280pt estimate — in folded
    /// left-landscape the real canvas is ~506pt wide,
    /// so the 280pt-estimated height was far taller
    /// than the ring needed and the ring body sank to
    /// the bottom of the tall canvas （主体沉底）.
    /// 0 = not measured yet (first frame estimates).
    @State private var ringMeasuredWidth: CGFloat = 0

    var body: some View {
        let line = store.lines.first(where: { $0.key == lineKey })
        return Group {
            if let line = line, store.dataReady {
                // The direction picker and navy banner live
                // in the Search page's menu block; since
                // 2026-12-08 the whole page (menu + fully
                // expanded diagram) is ONE ScrollView there,
                // so this view renders at full height with
                // no scroll view of its own.
                diagram(line)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .frame(height: 200)
            }
        }
        .background(colorScheme == .dark ? Color.black : Color.white)
        .onAppear { store.showLine(lineKey) }
        .onChange(of: lineKey) { store.showLine($0) }
    }

    // MARK: Diagram dispatch

    @ViewBuilder
    private func diagram(_ line: TransferEngine.TtLineInfo) -> some View {
        if line.loop {
            ringDiagram(line)
        } else {
            verticalDiagram(line)
        }
    }

    // MARK: Vertical diagram (origin at top, destination at bottom)

    private func verticalDiagram(_ line: TransferEngine.TtLineInfo) -> some View {
        // Display order follows travel: the origin terminus at
        // the top, the destination at the bottom, so reading
        // top-to-bottom matches the selected direction (user
        // 2026-12-06: 逻辑错误 — the old destination-at-top
        // signage layout read as the opposite direction's
        // station order). Start scrolled to the origin.
        let display = store.travelStations(line)
        // Plain VStack, not LazyVStack (user 2026-12-09:
        // 滑动时候偶尔会出现箭头段错位/断开）: the whole
        // diagram is fully expanded inside the page
        // ScrollView anyway, and lazy rows materialising
        // mid-scroll occasionally rendered a recycled
        // row's segment/arrowhead at a stale position
        // (destination arrow showing under the origin).
        // Eager rows + the fixed row height in stationRow
        // make every segment position deterministic.
        // Row identity includes line + direction so a
        // direction flip never reuses a terminus row with
        // the other end's origin/destination drawing.
        return VStack(spacing: 0) {
            ForEach(Array(display.enumerated()), id: \.offset) { idx, name in
                ZStack(alignment: .topLeading) {
                    stationRow(line: line, name: name,
                               isDestination: idx == display.count - 1,
                               isOrigin: idx == 0)
                    // 昝岗 branch drawn as the user sketched it
                    // (2026-12-13): the spur leaves the main
                    // line between 霸州开发区 and 雄安 and runs
                    // diagonally down-right to the 昝岗 dot
                    // beside/below 雄安 — not a main-line
                    // station, never in the sequence. Flips
                    // vertically with the direction picker so
                    // the junction always sits in the
                    // 霸州开发区–雄安 gap.
                    if false, line.key == "DAX", name == "雄安",
                       store.engine?.data.lines["JXB"] != nil,
                       store.station("昝岗") != nil {
                        zangangBranch(line: line)
                    }
                }
                .id("\(line.key)-\(store.reversed)-\(name)")
            }
        }
        // First station hugs the banner; generous bottom
        // room so the last station clears the home
        // indicator at the end of the page scroll. No
        // inner ScrollView (user 2026-12-08: 整页滚动，
        // 能显示整体通长） — the Search page's single
        // ScrollView scrolls menu + whole diagram.
        .padding(.top, 2)
        .padding(.bottom, 32)
    }

    // MARK: Ring diagram (loop lines, user 2026-12-02)

    /// Orientation of the station polygon in data order, from
    /// the schematic x/y in stations.json (y grows downward):
    /// +1 = data order runs clockwise on screen, -1 =
    /// counterclockwise. Beijing Line 2's data order is
    /// counterclockwise, Line 10's clockwise — placing stations
    /// in data order with this sign keeps the ring un-mirrored
    /// against the map for every loop line.
    private func ringOrientation(_ stations: [String]) -> Double {
        let pts = stations.compactMap { store.station($0) }
        guard pts.count == stations.count, pts.count > 2 else { return 1 }
        var area = 0.0
        for i in pts.indices {
            let a = pts[i], b = pts[(i + 1) % pts.count]
            area += a.x * b.y - b.x * a.y
        }
        return area >= 0 ? 1 : -1
    }

    /// Capsule ("running track") ring geometry (user
    /// 2026-12-03, from the Line 10 loop-diagram photo):
    /// two vertical straights joined by semicircular
    /// ends. `sample` returns point, outward normal and
    /// clockwise tangent at an arc length measured
    /// clockwise from the top-centre (screen coordinates,
    /// y down), so stations placed by equal arc length
    /// stay evenly spaced around the ends.
    private struct RingCapsule {
        let center: CGPoint
        let width: CGFloat   // diameter of the semicircular ends
        let height: CGFloat  // total height, ends included

        var radius: CGFloat { width / 2 }
        var straight: CGFloat { max(height - width, 0) }  // one vertical straight
        var perimeter: CGFloat { 2 * straight + 2 * .pi * radius }

        func sample(_ sRaw: CGFloat) -> (point: CGPoint, normal: CGPoint, tangent: CGPoint) {
            let P = perimeter
            var s = sRaw.truncatingRemainder(dividingBy: P)
            if s < 0 { s += P }
            let r = radius, L = straight
            let cx = center.x, cy = center.y
            let hh = height / 2
            let topCtr = CGPoint(x: cx, y: cy - hh + r)
            let botCtr = CGPoint(x: cx, y: cy + hh - r)
            let quarter = CGFloat.pi * r / 2
            func arcSample(_ ctr: CGPoint, _ a0: CGFloat, _ t: CGFloat)
                -> (point: CGPoint, normal: CGPoint, tangent: CGPoint) {
                let a = a0 + t / r
                let n = CGPoint(x: cos(a), y: sin(a))
                return (CGPoint(x: ctr.x + r * n.x, y: ctr.y + r * n.y), n,
                        CGPoint(x: -n.y, y: n.x))
            }
            // Clockwise from top-centre: top semicircle
            // (right half), right straight, bottom
            // semicircle, left straight, top semicircle
            // (left half).
            if s < quarter {
                return arcSample(topCtr, -.pi / 2, s)
            }
            s -= quarter
            if s < L {
                return (CGPoint(x: cx + r, y: topCtr.y + s), CGPoint(x: 1, y: 0), CGPoint(x: 0, y: 1))
            }
            s -= L
            if s < 2 * quarter {
                return arcSample(botCtr, 0, s)
            }
            s -= 2 * quarter
            if s < L {
                return (CGPoint(x: cx - r, y: botCtr.y - s), CGPoint(x: -1, y: 0), CGPoint(x: 0, y: -1))
            }
            s -= L
            return arcSample(topCtr, .pi, s)
        }
    }

    /// Rounded-rectangle ring geometry (Beijing Line 2
    /// only, user 2026-12-04: 「圆角矩形」 — the Line 2
    /// loop reads as a rounded rectangle, not a
    /// near-circle capsule): flat top/bottom and side
    /// straights joined by quarter-circle corners of
    /// radius ~width/4, on a wider aspect than the
    /// capsule. Same sampling convention as RingCapsule
    /// (arc length clockwise from the top-centre), so
    /// station placement, arrowheads and the label
    /// layout are shared unchanged.
    private struct RingRoundedRect {
        let center: CGPoint
        let width: CGFloat
        let height: CGFloat
        let cornerRadius: CGFloat

        var radius: CGFloat { min(cornerRadius, width / 2, height / 2) }
        var topStraight: CGFloat { max(width - 2 * radius, 0) }
        var sideStraight: CGFloat { max(height - 2 * radius, 0) }
        var perimeter: CGFloat { 2 * topStraight + 2 * sideStraight + 2 * .pi * radius }

        func sample(_ sRaw: CGFloat) -> (point: CGPoint, normal: CGPoint, tangent: CGPoint) {
            let P = perimeter
            var s = sRaw.truncatingRemainder(dividingBy: P)
            if s < 0 { s += P }
            let r = radius
            let cx = center.x, cy = center.y
            let hw = width / 2, hh = height / 2
            let ts = topStraight, ss = sideStraight
            let quarter = CGFloat.pi * r / 2
            func arcSample(_ ctr: CGPoint, _ a0: CGFloat, _ t: CGFloat)
                -> (point: CGPoint, normal: CGPoint, tangent: CGPoint) {
                let a = a0 + t / r
                let n = CGPoint(x: cos(a), y: sin(a))
                return (CGPoint(x: ctr.x + r * n.x, y: ctr.y + r * n.y), n,
                        CGPoint(x: -n.y, y: n.x))
            }
            // Clockwise from top-centre: top straight
            // (right half), top-right corner, right
            // straight, bottom-right corner, bottom
            // straight, bottom-left corner, left straight,
            // top-left corner, top straight (left half).
            if s < ts / 2 {
                return (CGPoint(x: cx + s, y: cy - hh), CGPoint(x: 0, y: -1), CGPoint(x: 1, y: 0))
            }
            s -= ts / 2
            if s < quarter {
                return arcSample(CGPoint(x: cx + ts / 2, y: cy - hh + r), -.pi / 2, s)
            }
            s -= quarter
            if s < ss {
                return (CGPoint(x: cx + hw, y: cy - hh + r + s), CGPoint(x: 1, y: 0), CGPoint(x: 0, y: 1))
            }
            s -= ss
            if s < quarter {
                return arcSample(CGPoint(x: cx + ts / 2, y: cy + hh - r), 0, s)
            }
            s -= quarter
            if s < ts {
                return (CGPoint(x: cx + ts / 2 - s, y: cy + hh), CGPoint(x: 0, y: 1), CGPoint(x: -1, y: 0))
            }
            s -= ts
            if s < quarter {
                return arcSample(CGPoint(x: cx - ts / 2, y: cy + hh - r), .pi / 2, s)
            }
            s -= quarter
            if s < ss {
                return (CGPoint(x: cx - hw, y: cy + hh - r - s), CGPoint(x: -1, y: 0), CGPoint(x: 0, y: -1))
            }
            s -= ss
            if s < quarter {
                return arcSample(CGPoint(x: cx - ts / 2, y: cy - hh + r), .pi, s)
            }
            s -= quarter
            return (CGPoint(x: cx - ts / 2 + s, y: cy - hh), CGPoint(x: 0, y: -1), CGPoint(x: 1, y: 0))
        }
    }

    /// Which side of the ring a station label sits on,
    /// decided by the dominant component of the outward
    /// normal at the station.
    private enum RingSide { case left, right, top, bottom }

    /// Station-gap indices for the 4 direction arrowheads,
    /// evenly spaced around the ring; with the half-gap
    /// station phase each arrow at arc k × P / n sits at a
    /// gap midpoint (k = 0 is the top centre).
    private func ringArrowIndices(_ n: Int) -> [Int] {
        guard n > 0 else { return [] }
        var out: [Int] = []
        for k in [0, n / 4, n / 2, 3 * n / 4] where k < n && !out.contains(k) {
            out.append(k)
        }
        return out
    }

    /// Stagger row (0/1) for top/bottom ring labels,
    /// alternating by order along the ring; left/right
    /// stations keep 0. Kept out of the GeometryReader
    /// builder closure — a for loop there is a control-
    /// flow statement the ViewBuilder rejects.
    private func ringStaggers(sides: [RingSide]) -> [Int] {
        var staggers = [Int](repeating: 0, count: sides.count)
        var sideCount: [RingSide: Int] = [:]
        for i in sides.indices where sides[i] == .top || sides[i] == .bottom {
            staggers[i] = (sideCount[sides[i]] ?? 0) % 2
            sideCount[sides[i]] = (sideCount[sides[i]] ?? 0) + 1
        }
        return staggers
    }

    /// Transfer bar length; shorter on the top/bottom edges
    /// where the radial label fan needs the room. Kept small
    /// against the dot (user 2026-12-03: the bars read as
    /// big wedges next to an 11pt dot).
    private func ringBarLength(_ count: Int, side: RingSide) -> CGFloat {
        let base = 10 + 6 * CGFloat(count)
        return (side == .top || side == .bottom) ? min(base, 18) : min(base, 30)
    }

    /// Ring layout: stations equally spaced by arc length on
    /// an official-colour capsule (two vertical straights
    /// with semicircular ends, user 2026-12-03; Beijing
    /// Line 2 alone uses a wider rounded rectangle with
    /// corner radius ~width/4, user 2026-12-04), station
    /// gaps straddling the top/bottom centres, names
    /// horizontal outside the ring — left column
    /// right-aligned, right column left-aligned, top/bottom
    /// centred above/below the dot. The capsule is sized
    /// from the station count (user 2026-12-03: the
    /// 45-station Line 10 ring squeezed every label into
    /// one screen and they all overlapped): each station
    /// gets at least one three-line label block of arc, and
    /// the canvas scrolls when that no longer fits the
    /// screen. Top/bottom labels fan out along each dot's
    /// outward normal (user 2026-12-04: the old two-band
    /// alignment left arc labels floating far from their
    /// dots and the two rows only ~4pt apart, so they read
    /// as overlapping), the outer stagger row sits only
    /// 0.3 of a block plus 2pt further out (user
    /// 2026-12-04: a full block of stagger left arc names
    /// too far from their dots to match), and a separation
    /// pass resolves any residual collisions, so no two
    /// labels collide (verified against Beijing 2/10,
    /// Chengdu 7, Chongqing ring).
    /// Interchanges keep the official pictogram with the
    /// banded arrow bar pointing inward under it (user
    /// 2026-12-04); the name stays outside the ring.
    /// Arrowheads on the ring show
    /// the travel direction: 内环 follows data order
    /// (loopRing +1), 外环 reverses it, so they flip with
    /// the picker.
    private func ringDiagram(_ line: TransferEngine.TtLineInfo) -> some View {
        let stations = line.stations
        let n = stations.count
        let lineColor = transferColor(fromHex: line.color)
        let dir = ringOrientation(stations)
        let english = (store.engine?.lang.usesLatinNames ?? false)
        let fontSize: CGFloat = (n <= 24 ? 13 : n <= 36 ? 12 : 11) - (english ? 1.5 : 0)
        // Ring labels carry the same three lines as the
        // vertical diagram (user 2026-12-02): station name,
        // secondary name (English, or Chinese in English UI),
        // and the transfer line names at interchanges. The
        // secondary/transfer sizes are scaled-down versions
        // of the vertical caption styles.
        let subSize = max(fontSize * 0.62, 6)
        let trSize = max(fontSize * 0.75, 7)
        let maxBlockH = (fontSize + subSize + trSize) * 1.3
        // Arc length budgeted per station: one full label
        // block plus breathing room, so adjacent side
        // labels never overlap vertically.
        let minArc = maxBlockH + 10
        // Reserve above/below the capsule: top transfer
        // bar (≤18) + gap (5) + outer stagger row (0.3
        // block + 2 beyond the inner row) + one label
        // block + slack, so the outermost arc label
        // never reaches the canvas edge (user
        // 2026-12-04: 苏州街 clipped). The old 24pt
        // 内环/外环 label band is gone with those labels
        // (Duo run #21: direction lives in the segmented
        // picker + banner only).
        let reserve = 18 + 5 + (maxBlockH * 0.3 + 2) + maxBlockH + 12
        let dotSize: CGFloat = n <= 24 ? 15 : n <= 36 ? 13 : 11
        // Interchange pictogram at the dot size, same rule as
        // the vertical diagram (user 2026-12-02).
        let iconSize: CGFloat = dotSize
        // Tangent sign for travel: 内环 = data order, 外环 = reverse.
        let travel: Double = (store.reversed ? -1 : 1) * dir
        // Beijing Line 2 only (user 2026-12-04): rounded
        // rectangle instead of the capsule — wider
        // aspect, corner radius ~width/4. Every other
        // loop line keeps the capsule.
        let roundedRect = store.city == "bj" && line.key == "2"
        // Ring width: the settled fraction of the canvas,
        // capped so each side keeps a 96pt label column
        // (Duo run #21 标签截断： in the ~334pt tiled
        // portrait pane the 0.54 fraction left ~55pt for
        // side labels and 换乘13号线/首都机场线 truncated
        // to an ellipsis). The 0.36 floor keeps the ring
        // itself from degenerating on very narrow
        // canvases; labels then scale via their
        // minimumScaleFactor instead.
        let ringWidth: (CGFloat) -> CGFloat = { w in
            min(w * (roundedRect ? 0.54 : 0.46),
                max(w - 192, w * 0.36))
        }
        // Full-height canvas inside the page ScrollView
        // (user 2026-12-08: 整页滚动）: GeometryReader gets
        // no height proposal there, so pin an explicit
        // height — computed from the MEASURED canvas
        // width once known (Duo run #21 主体沉底： the old
        // fixed 280pt estimate made the outer frame far
        // taller than the ring in folded left-landscape,
        // ~506pt wide, and the ring centred itself at
        // the bottom of the tall canvas). First frame
        // still estimates at 280pt, then the measured
        // width (onAppear/onChange below) re-pins the
        // frame to the actual width's needed height.
        let estW: CGFloat = ringMeasuredWidth > 0
            ? ringMeasuredWidth : 280
        let estRingW = ringWidth(estW)
        let estCorner = estRingW * 0.25
        let estNeededRingH = roundedRect
            ? max((CGFloat(n) * minArc - 2 * estRingW + 8 * estCorner - 2 * .pi * estCorner) / 2,
                  2 * estCorner + 40)
            : max((CGFloat(n) * minArc - .pi * estRingW) / 2, 40) + estRingW
        let estCanvasH = estNeededRingH + reserve * 2 + 16
        return GeometryReader { geo in
            let ringW = ringWidth(geo.size.width)
            let cornerRadius = ringW * 0.25
            // Ring height from the station count: the
            // perimeter must give every station `minArc`
            // of arc (capsule: 2·straight + π·width;
            // rounded rect: 2·(width+height) − 8r + 2πr).
            // The canvas is the ring's full height; the
            // page ScrollView scrolls through all of it.
            let neededRingH = roundedRect
                ? max((CGFloat(n) * minArc - 2 * ringW + 8 * cornerRadius - 2 * .pi * cornerRadius) / 2,
                      2 * cornerRadius + 40)
                : max((CGFloat(n) * minArc - .pi * ringW) / 2, 40) + ringW
            // Canvas is exactly the needed ring height
            // plus the label reserve top and bottom
            // (Duo run #21): the old max(geo.height - 16,
            // …) stretched the canvas to the estimated
            // outer frame, sinking the ring body to the
            // bottom in wide-short postures. The outer
            // frame now follows the measured width (see
            // estW above), so canvas and frame agree.
            let canvasH = neededRingH + reserve * 2
            let ringH = neededRingH
            let c = CGPoint(x: geo.size.width / 2, y: canvasH / 2)
            let capsule = RingCapsule(center: c, width: ringW, height: ringH)
            let rect = RingRoundedRect(center: c, width: ringW, height: ringH,
                                       cornerRadius: cornerRadius)
            let P = roundedRect ? rect.perimeter : capsule.perimeter
            // Half-gap phase: stations straddle the
            // top/bottom centres like the reference photo,
            // leaving both centres free for the direction
            // arrowheads.
            let samples = (0..<n).map { i in
                let s = CGFloat(dir) * (CGFloat(i) + 0.5) * P / CGFloat(n)
                return roundedRect ? rect.sample(s) : capsule.sample(s)
            }
            let sides: [RingSide] = samples.map { sm in
                if abs(sm.normal.x) >= abs(sm.normal.y) {
                    return sm.normal.x >= 0 ? .right : .left
                }
                return sm.normal.y < 0 ? .top : .bottom
            }
            let staggers = ringStaggers(sides: sides)
            let layout = ringLabelLayout(stations: stations, lineKey: line.key,
                                         samples: samples, sides: sides,
                                         staggers: staggers,
                                         fontSize: fontSize, subSize: subSize, trSize: trSize,
                                         maxBlockH: maxBlockH, dotSize: dotSize,
                                         canvas: CGSize(width: geo.size.width, height: canvasH))
                ZStack {
                    Group {
                        if roundedRect {
                            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                .stroke(lineColor, lineWidth: 7)
                        } else {
                            Capsule()
                                .stroke(lineColor, lineWidth: 7)
                        }
                    }
                    .frame(width: ringW, height: ringH)
                    .position(c)
                    // Direction arrowheads on the ring, at the
                    // station-gap midpoints (top/bottom centres
                    // included); they flip with the picker.
                    Path { p in
                        for k in ringArrowIndices(n) {
                            let s = CGFloat(dir) * CGFloat(k) * P / CGFloat(n)
                            let sm = roundedRect ? rect.sample(s) : capsule.sample(s)
                            let t = CGPoint(x: sm.tangent.x * CGFloat(travel),
                                            y: sm.tangent.y * CGFloat(travel))
                            let u = sm.normal
                            let ctr = sm.point
                            p.move(to: CGPoint(x: ctr.x + t.x * 8, y: ctr.y + t.y * 8))
                            p.addLine(to: CGPoint(x: ctr.x - t.x * 5 + u.x * 6, y: ctr.y - t.y * 5 + u.y * 6))
                            p.addLine(to: CGPoint(x: ctr.x - t.x * 5 - u.x * 6, y: ctr.y - t.y * 5 - u.y * 6))
                            p.closeSubpath()
                        }
                    }
                    .fill(lineColor)
                    .frame(width: geo.size.width, height: canvasH)
                    // No 内环/外环 labels above/below the
                    // ring (Duo run #21: direction showed
                    // four times — nav title, segmented
                    // picker, banner, and here; it now
                    // lives only in the segmented picker +
                    // banner). The arrowheads above still
                    // flip with the picker.
                    // Transfer bars (under the interchange icons),
                    // pointing inward toward the ring centre
                    // (user 2026-12-04); the name labels stay
                    // outside the ring.
                    ForEach(Array(stations.enumerated()), id: \.offset) { i, name in
                        let others = store.transferLines(name, excluding: line.key)
                        if !others.isEmpty {
                            let sm = samples[i]
                            let barLen = ringBarLength(others.count, side: sides[i])
                            SegmentedArrowBar(colors: store.transferArrowColors(station: name, from: line.key, others: others))
                                .frame(width: barLen, height: max(iconSize - 2, 8))
                                .rotationEffect(.radians(atan2(Double(-sm.normal.y), Double(-sm.normal.x))))
                                .position(CGPoint(x: sm.point.x - sm.normal.x * barLen / 2,
                                                  y: sm.point.y - sm.normal.y * barLen / 2))
                        }
                    }
                    // Dots + horizontal name labels.
                    ForEach(Array(stations.enumerated()), id: \.offset) { i, name in
                        ringStation(line: line, name: name, sample: samples[i],
                                    side: sides[i],
                                    labelCenter: layout.centers[i],
                                    labelWidth: layout.widths[i],
                                    blockH: layout.blockHs[i],
                                    fontSize: fontSize, subSize: subSize, trSize: trSize,
                                    dotSize: dotSize, iconSize: iconSize)
                    }
                }
                .frame(width: geo.size.width, height: canvasH)
                // Breathing room below the canvas so the
                // bottom arc labels are never flush with
                // the screen edge at the end of the
                // scroll (user 2026-12-06: 通长滑动显示
                // 不全 — same end-clearance rule as the
                // vertical diagram; the page adds its
                // bottom-tab-bar clearance on top in
                // unfolded portrait, run #21).
                .padding(.bottom, 16)
                // Feed the actual canvas width back so
                // the outer frame height follows it
                // (estW above; posture/rotation changes
                // re-pin it the same way).
                .onAppear {
                    if ringMeasuredWidth != geo.size.width {
                        ringMeasuredWidth = geo.size.width
                    }
                }
                .onChange(of: geo.size.width) { w in
                    if ringMeasuredWidth != w {
                        ringMeasuredWidth = w
                    }
                }
        }
        .frame(height: estCanvasH)
    }

    /// Label boxes for the ring: centres, widths and block
    /// heights per station. Side labels hug their dot (or
    /// sit beyond the transfer bar) and then get a minimum
    /// vertical spacing pass per column. Top/bottom labels
    /// fan out along each dot's outward normal — beyond the
    /// transfer bar on the same ray, so the label-to-dot
    /// correspondence stays readable on the arcs (user
    /// 2026-12-04) — with the outer stagger row only 0.3
    /// of a block plus 2pt further out so names hug their
    /// dots. Widths come from the fanned centres' gaps to same-side neighbours, then a
    /// bounded separation pass (least-penetration axis,
    /// dots as obstacles) resolves any residual collisions
    /// and centres are clamped inside the canvas so arc
    /// labels are never clipped by the canvas edge. Kept
    /// out of the GeometryReader builder closure (loops
    /// there are rejected).
    private func ringLabelLayout(stations: [String], lineKey: String,
                                 samples: [(point: CGPoint, normal: CGPoint, tangent: CGPoint)],
                                 sides: [RingSide], staggers: [Int],
                                 fontSize: CGFloat, subSize: CGFloat, trSize: CGFloat,
                                 maxBlockH: CGFloat, dotSize: CGFloat,
                                 canvas: CGSize)
        -> (centers: [CGPoint], widths: [CGFloat], blockHs: [CGFloat]) {
        let n = stations.count
        let blockHs: [CGFloat] = stations.map { name in
            var h = fontSize * 1.3
            if !store.stationLabels(name).secondary.isEmpty { h += subSize * 1.3 }
            if !store.transferLines(name, excluding: lineKey).isEmpty { h += trSize * 1.3 }
            return h
        }
        var centers = [CGPoint](repeating: .zero, count: n)
        var widths = [CGFloat](repeating: 0, count: n)
        // Side labels: natural position beside the dot/bar.
        for i in 0..<n where sides[i] == .left || sides[i] == .right {
            let sm = samples[i]
            let others = store.transferLines(stations[i], excluding: lineKey)
            let isInterchange = !others.isEmpty
            let barLen = isInterchange ? ringBarLength(others.count, side: sides[i]) : 0
            if sides[i] == .right {
                let x0 = sm.point.x + (isInterchange ? barLen * sm.normal.x + 5 : 12)
                let w = max(canvas.width - x0 - 4, 24)
                centers[i] = CGPoint(x: x0 + w / 2, y: sm.point.y)
                widths[i] = w
            } else {
                let x1 = sm.point.x - (isInterchange ? barLen * abs(sm.normal.x) + 5 : 12)
                let w = max(x1 - 4, 24)
                centers[i] = CGPoint(x: x1 - w / 2, y: sm.point.y)
                widths[i] = w
            }
        }
        // Top/bottom labels: radial fan along the outward
        // normal, outer stagger row only slightly further
        // out (0.3 of a block + 2 — user 2026-12-04: a full
        // block of stagger left arc names floating far from
        // their dots; the separation pass below resolves
        // the residual collisions the tighter fan creates).
        let rowExtra = maxBlockH * 0.3 + 2
        for i in 0..<n where sides[i] == .top || sides[i] == .bottom {
            let sm = samples[i]
            let others = store.transferLines(stations[i], excluding: lineKey)
            let isInterchange = !others.isEmpty
            let barLen = isInterchange ? ringBarLength(others.count, side: sides[i]) : 0
            let base = (isInterchange ? barLen + 3 : 8) + blockHs[i] / 2
            let dist = base + (staggers[i] == 1 ? rowExtra : 0)
            centers[i] = CGPoint(x: sm.point.x + sm.normal.x * dist,
                                 y: sm.point.y + sm.normal.y * dist)
        }
        // Top/bottom widths from the horizontal gap to the
        // nearest same-side neighbour centre (either row —
        // fanned centres in different rows can sit closer
        // in x than same-row ones), with a 76pt minimum
        // (Duo run #21 标签截断： the old 24pt floor let
        // narrow-pane arc labels shrink to an ellipsis —
        // 北京站's English line truncated in both tiled
        // portrait postures). Wider boxes may overlap
        // neighbours on paper; the separation pass below
        // resolves that by moving centres, and the text
        // scales (minimumScaleFactor) inside the box.
        for i in 0..<n where sides[i] == .top || sides[i] == .bottom {
            var gap = CGFloat.greatestFiniteMagnitude
            for j in 0..<n where j != i && sides[j] == sides[i] {
                gap = min(gap, abs(centers[j].x - centers[i].x))
            }
            widths[i] = gap.isFinite ? min(max(gap, 76), 170) : 170
        }
        // Side columns: enforce minimum vertical spacing
        // (arc-adjacent stations project closer than one
        // block height near the 45° transitions).
        for side in [RingSide.left, .right] {
            let idx = (0..<n).filter { sides[$0] == side }
                .sorted { centers[$0].y < centers[$1].y }
            guard idx.count > 1 else { continue }
            for k in 1..<idx.count {
                let prev = idx[k - 1], cur = idx[k]
                let minGap = (blockHs[prev] + blockHs[cur]) / 2 + 7
                if centers[cur].y < centers[prev].y + minGap {
                    centers[cur].y = centers[prev].y + minGap
                }
            }
            if let last = idx.last, centers[last].y + blockHs[last] / 2 > canvas.height - 4 {
                centers[last].y = canvas.height - 4 - blockHs[last] / 2
                for k in stride(from: idx.count - 2, through: 0, by: -1) {
                    let cur = idx[k], next = idx[k + 1]
                    let minGap = (blockHs[cur] + blockHs[next]) / 2 + 7
                    if centers[cur].y > centers[next].y - minGap {
                        centers[cur].y = centers[next].y - minGap
                    }
                }
            }
        }
        // Arc labels: clamp inside the canvas, then resolve
        // residual collisions (against every label and every
        // dot) by pushing along the least-penetration axis;
        // only arc labels move (split when both are arc).
        let arcIdx = (0..<n).filter { sides[$0] == .top || sides[$0] == .bottom }
        let arcSet = Set(arcIdx)
        func labelBox(_ i: Int) -> CGRect {
            CGRect(x: centers[i].x - widths[i] / 2, y: centers[i].y - blockHs[i] / 2,
                   width: widths[i], height: blockHs[i])
        }
        func clampArc() {
            for i in arcIdx {
                centers[i].x = min(max(centers[i].x, widths[i] / 2 + 2),
                                   canvas.width - widths[i] / 2 - 2)
                centers[i].y = min(max(centers[i].y, blockHs[i] / 2 + 2),
                                   canvas.height - blockHs[i] / 2 - 2)
            }
        }
        clampArc()
        let pad: CGFloat = 3
        for _ in 0..<60 {
            var moved = false
            for i in arcIdx {
                for j in 0..<n where j != i {
                    let bi = labelBox(i), bj = labelBox(j)
                    let ox = min(bi.maxX, bj.maxX) - max(bi.minX, bj.minX) + pad
                    let oy = min(bi.maxY, bj.maxY) - max(bi.minY, bj.maxY) + pad
                    guard ox > pad, oy > pad else { continue }
                    let bothArc = arcSet.contains(j)
                    let share: CGFloat = bothArc ? 0.5 : 1
                    if ox < oy {
                        let sgn: CGFloat = centers[i].x >= centers[j].x ? 1 : -1
                        centers[i].x += sgn * ox * share
                        if bothArc { centers[j].x -= sgn * ox * 0.5 }
                    } else {
                        let sgn: CGFloat = centers[i].y >= centers[j].y ? 1 : -1
                        centers[i].y += sgn * oy * share
                        if bothArc { centers[j].y -= sgn * oy * 0.5 }
                    }
                    moved = true
                }
                // Dots are obstacles too: push outward along
                // the normal until the box clears the dot.
                let r = dotSize / 2
                for j in 0..<n {
                    let pt = samples[j].point
                    let b = labelBox(i)
                    let cx = min(max(pt.x, b.minX), b.maxX)
                    let cy = min(max(pt.y, b.minY), b.maxY)
                    let dx = pt.x - cx, dy = pt.y - cy
                    if dx * dx + dy * dy < (r + 1) * (r + 1) {
                        centers[i].x += samples[i].normal.x * 3
                        centers[i].y += samples[i].normal.y * 3
                        moved = true
                    }
                }
            }
            clampArc()
            if !moved { break }
        }
        return (centers, widths, blockHs)
    }

    private func ringStation(line: TransferEngine.TtLineInfo, name: String,
                             sample sm: (point: CGPoint, normal: CGPoint, tangent: CGPoint),
                             side: RingSide,
                             labelCenter: CGPoint, labelWidth: CGFloat, blockH: CGFloat,
                             fontSize: CGFloat, subSize: CGFloat, trSize: CGFloat,
                             dotSize: CGFloat, iconSize: CGFloat) -> some View {
        let others = store.transferLines(name, excluding: line.key)
        let isInterchange = !others.isEmpty
        // Same label content as the vertical diagram: primary
        // name, secondary name (English / Chinese swapped in
        // English UI), and the merged transfer line names
        // (user 2026-12-02 — the ring used to show only the
        // Chinese name and the coloured bar).
        let labels = store.stationLabels(name)
        let transferText: String? = isInterchange
            ? store.t("ld.transferTo", ["name": mergedLineNames(others, station: name)])
                + (store.hasOutOfStationTransfer(station: name, from: line.key, others: others)
                   ? "·" + store.t("ld.outOfStation") : "")
            : nil
        let alignment: Alignment
        let stackAlignment: HorizontalAlignment
        switch side {
        case .right:
            alignment = .leading
            stackAlignment = .leading
        case .left:
            alignment = .trailing
            stackAlignment = .trailing
        case .top, .bottom:
            alignment = .center
            stackAlignment = .center
        }
        return ZStack {
            Button {
                store.openStation(name)
            } label: {
                // Bold name, grey secondary, bold transfer
                // line — the vertical diagram's 思源黑/Arial
                // set, scaled to ring sizes (user 2026-12-13).
                VStack(alignment: stackAlignment, spacing: 0) {
                    DiagramText(labels.primary, size: fontSize, bold: true, dynamic: false)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                    if !labels.secondary.isEmpty {
                        DiagramText(labels.secondary, size: subSize, dynamic: false)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                    }
                    if let transferText {
                        DiagramText(transferText, size: trSize, bold: true, dynamic: false)
                            .foregroundColor(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                    }
                }
                .frame(width: labelWidth, height: blockH, alignment: alignment)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .position(labelCenter)
            Button {
                store.openStation(name)
            } label: {
                Group {
                    if isInterchange {
                        InterchangeIcon(arrowColor: store.hasOutOfStationTransfer(
                            station: name, from: line.key, others: others)
                            ? Color(UIColor.systemGray) : .black)
                            .frame(width: iconSize, height: iconSize)
                    } else if store.engine?.isDeferred(station: name, lineKey: line.key) == true {
                        // Deferred-opening station: dashed
                        // circle (user 2026-12-12).
                        Circle()
                            .fill(Color.white)
                            .overlay(Circle().strokeBorder(Color.black,
                                                     style: StrokeStyle(lineWidth: 2, dash: [4, 3])))
                            .frame(width: dotSize, height: dotSize)
                    } else {
                        // strokeBorder: outer diameter stays
                        // exactly dotSize = iconSize, same
                        // rule as the vertical diagram (user
                        // 2026-12-13: 大小不一样).
                        Circle()
                            .fill(Color.white)
                            .overlay(Circle().strokeBorder(Color.black, lineWidth: 2))
                            .frame(width: dotSize, height: dotSize)
                    }
                }
                .frame(width: 30, height: 30)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .position(sm.point)
        }
    }

    /// 昝岗 spur on the 大兴机场线-京雄快线 diagram (user
    /// sketch 2026-12-13): diagonal segment in the line
    /// colour from the main line in the 霸州开发区–雄安 gap
    /// (row edge nearest 霸州开发区） down-right to a dashed
    /// deferred-opening dot （建设图 open=false, user
    /// 2026-12-13) with 昝岗 / Zangang / 暂缓开通
    /// (no 支线 label, dashed dot normal-station size,
    /// user 2026-12-13)
    /// beside it. Geometry is fixed like stationRow's dot
    /// column: main line x = 16 padding + 128 name + 10
    /// spacing + 17 dot centre = 171; branch dot 56pt right
    /// of it, 16pt past 雄安's dot centre away from
    /// 霸州开发区. Tapping opens the 昝岗 station detail.
    private func zangangBranch(line: TransferEngine.TtLineInfo) -> some View {
        let labels = store.stationLabels("昝岗")
        let lineColor = transferColor(fromHex: line.color)
        let forward = !store.reversed
        let mainX: CGFloat = 171
        let dotX = mainX + 56
        // Spur runs upward (user 2026-12-13: 改为向上):
        // junction at the row edge away from 霸州开发区,
        // diagonal up-right to the dot beside 雄安.
        let junctionY: CGFloat = forward ? 64 : 0
        let dotY: CGFloat = forward ? 16 : 48
        return ZStack(alignment: .topLeading) {
            Path { p in
                p.move(to: CGPoint(x: mainX, y: junctionY))
                p.addLine(to: CGPoint(x: dotX, y: dotY))
            }
            // Same 10pt width as the main line (user
            // 2026-12-13: 粗细一样 — the spur was 8pt and
            // visibly thinner); round cap centred on the
            // main line keeps the junction seamless.
            .stroke(lineColor,
                    style: StrokeStyle(lineWidth: 10, lineCap: .round))
            Button {
                store.openStation("昝岗")
            } label: {
                ZStack(alignment: .topLeading) {
                    stationDot(isTerminus: false, isInterchange: false,
                               isDeferred: true)
                        .offset(x: 0, y: 23)
                    VStack(alignment: .leading, spacing: 1) {
                        DiagramText(labels.primary, size: 17, bold: true)
                            .foregroundColor(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        if !labels.secondary.isEmpty {
                            DiagramText(labels.secondary, size: 12, relativeTo: .caption)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        DiagramText(store.t("tt.deferred"), size: 12, relativeTo: .caption)
                            .foregroundColor(.red)
                            .lineLimit(1)
                    }
                    .offset(x: 26, y: 4)
                }
                .frame(width: 170, height: 64, alignment: .topLeading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .offset(x: dotX - 9, y: dotY - 32)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(height: 64)
    }

    private func stationRow(line: TransferEngine.TtLineInfo, name: String,
                            isDestination: Bool, isOrigin: Bool) -> some View {
        let labels = store.stationLabels(name)
        let others = store.transferLines(name, excluding: line.key)
        let lineColor = transferColor(fromHex: line.color)
        // Fixed dot-column geometry (see ZStack below).
        let cx: CGFloat = 17
        let cy: CGFloat = 32
        // One dot size for every station (user 2026-12-13:
        // 大小不一样 — terminus dots were 22, normal 18,
        // and the centred stroke pushed normal dots to a
        // 20pt visual diameter against the 18pt
        // interchange icon). All dots are now exactly
        // 18pt outer diameter, termini included.
        let dotR: CGFloat = 9
        let tipY = min(63, cy + dotR + 20)
        let baseY = tipY - 12
        return Button {
            store.openStation(name)
        } label: {
            HStack(alignment: .center, spacing: 10) {
                // Station names (left, right-aligned like signage).
                // Bold 思源黑 name, grey Arial English below
                // (diagram fonts, user 2026-12-13).
                VStack(alignment: .trailing, spacing: 1) {
                    DiagramText(labels.primary, size: 17, bold: true)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if !labels.secondary.isEmpty {
                        DiagramText(labels.secondary, size: 12, relativeTo: .caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    // Deferred-opening label （暂缓开通， user
                    // 2026-12-12) under the station name.
                    if store.engine?.isConstructionClosed(station: name, lineKey: line.key) == true {
                        // 施工封闭 in red (user 2026-12-13).
                        DiagramText(store.t("tt.constructionClosed"), size: 12, relativeTo: .caption)
                            .foregroundColor(.red)
                            .lineLimit(1)
                    } else if store.engine?.isDeferred(station: name, lineKey: line.key) == true {
                        // 暂缓开通 in red (user 2026-12-13).
                        DiagramText(store.t("tt.deferred"), size: 12, relativeTo: .caption)
                            .foregroundColor(.red)
                            .lineLimit(1)
                    }
                }
                .frame(width: 128, alignment: .trailing)

                // Vertical line + dot. The dot column renders
                // ABOVE the transfer bars (user 2026-12-01: the
                // coloured arrow goes under the interchange icon,
                // the icon circle covers it). Segments are drawn
                // explicitly: the line runs only between the two
                // terminus dots — the origin row starts at its
                // dot, the destination row adds a short segment
                // below its dot ending in the downward arrowhead
                // (travel reads top-to-bottom since 2026-12-06).
                // The previous VStack + ∞-height Rectangle column
                // drew a full-height line in every row (stubs
                // past both termini) and put the arrowhead at
                // the origin end on device (user 2026-12-02).
                // Fixed 34×64 dot column with constant
                // coordinates — no GeometryReader and no
                // maxHeight .infinity (user 2026-12-09
                // scroll glitch): a GeometryReader inside a
                // lazy row could be handed a transient /
                // recycled height mid-scroll, drawing the
                // segment and destination arrowhead offset
                // from the dot and leaving a gap in the
                // line. Constants cannot drift.
                ZStack {
                    Path { p in
                        let top = isOrigin ? cy : 0
                        let bottom = isDestination ? baseY : 64
                        p.move(to: CGPoint(x: cx, y: top))
                        p.addLine(to: CGPoint(x: cx, y: bottom))
                    }
                    .stroke(lineColor, lineWidth: 10)
                    if isDestination {
                        Triangle()
                            .fill(lineColor)
                            .frame(width: 16, height: 12)
                            .rotationEffect(.degrees(180))
                            .position(x: cx, y: tipY - 6)
                    }
                    stationDot(isTerminus: isDestination || isOrigin,
                               isInterchange: !others.isEmpty,
                               isDeferred: store.engine?.isDeferred(station: name, lineKey: line.key) == true,
                               outOfStation: store.hasOutOfStationTransfer(
                                   station: name, from: line.key, others: others))
                }
                .frame(width: 34, height: 64)
                .zIndex(1)

                // Transfer arrow bar + label (right). One bar
                // only: for multi-line interchanges the bar is
                // split into stacked horizontal colour strips,
                // one per line, first line on top (user
                // 2026-12-06), and the label merges the lines
                // into one line. The bar starts at the dot's
                // centre (offset back) so it emerges from
                // behind the interchange circle.
                if !others.isEmpty {
                    HStack(spacing: 6) {
                        // Bar height = icon diameter (18) so it
                        // never peeks above/below the pictogram;
                        // proportions match the official sample
                        // (bar ≈ dot diameter tall, ~2.7× long).
                        // Width fixed at the single-line 48: the
                        // strips stack vertically now, so extra
                        // lines no longer widen the bar.
                        SegmentedArrowBar(colors: store.transferArrowColors(station: name, from: line.key, others: others))
                            .frame(width: 48, height: 18)
                        // Bold 思源黑 Chinese, grey Arial English
                        // below (diagram fonts, user 2026-12-13).
                        VStack(alignment: .leading, spacing: 0) {
                            DiagramText(store.t("ld.transferTo", ["name": mergedLineNames(others, station: name)])
                                        + (store.hasOutOfStationTransfer(station: name, from: line.key, others: others)
                                           ? "·" + store.t("ld.outOfStation") : ""),
                                        size: 15, bold: true, relativeTo: .subheadline)
                                .foregroundColor(.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                            DiagramText("Transfer to \(mergedLineNamesEn(others, station: name))"
                                        + (store.hasOutOfStationTransfer(station: name, from: line.key, others: others)
                                           ? "·Out-of-station transfer" : ""),
                                        size: 11, relativeTo: .caption2)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                        }
                    }
                    // Layout x of this section is dotColumn(34) +
                    // spacing(10) right of the dot column's left
                    // edge; shifting back 27 (= 34/2 + 10) puts the
                    // bar's left edge exactly on the dot centre,
                    // under the interchange icon (user rule).
                    .offset(x: -27)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .zIndex(0)
                }
            }
            // Every row must span the full width: without this,
            // normal-station rows (name + dot only, 172pt) get
            // centred by the LazyVStack while interchange rows
            // (transfer bar, maxWidth .infinity) stretch full
            // width, so the vertical line sat at two different
            // x positions and looked broken (user 2026-12-02).
            // Full-width rows keep the fixed 128pt name column
            // and 34pt dot column at the same x on every row.
            // Fixed 64pt row height matching the dot
            // column constants above — a minHeight let
            // rows stretch mid-scroll and shift segments.
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
    }

    /// 管庄 / 花庄 / 环球度假区 sit on the 八通线 section
    /// only, so their diagram transfer label reads just
    /// 换乘八通线 (not the merged 1号线-八通线) — user
    /// 2026-12-11. Display only; data keys unchanged.
    private func isBatongOnlyLabel(_ other: LineBadgeInfo, station: String) -> Bool {
        store.city == "bj"
            && ["管庄", "花庄", "环球度假区"].contains(station)
            && (other.key == "1" || other.name == "1号线")
    }


    /// 4号线-大兴线 transfer label by section (user
    /// 2026-12-11): stations north of 新宫 read just
    /// 换乘4号线; 新宫 itself and stations south of it read
    /// just 换乘大兴线 — never the merged 4号线-大兴线.
    /// Display only; data keys unchanged.
    private func daxingSectionLabel(_ other: LineBadgeInfo,
                                    station: String) -> (cn: String, en: String)? {
        guard store.city == "bj",
              other.key == "4" || other.name == "4号线",
              let sts = store.engine?.data.lines["4"]?.stations,
              let bi = sts.firstIndex(of: "新宫"),
              let si = sts.firstIndex(of: station) else { return nil }
        return si >= bi ? ("大兴线", "Daxing Line") : ("4号线", "Line 4")
    }

    /// Merged transfer label names: 「10号线/5号线」 in Chinese,
    /// "Line 10 / Line 5" in English (user 2026-12-01).
    private func mergedLineNames(_ others: [LineBadgeInfo], station: String) -> String {
        let names = others.map { other -> String in
            if isBatongOnlyLabel(other, station: station) {
                if store.engine?.lang.usesLatinNames ?? false { return "Batong Line" }
                if store.engine?.lang == .zhHant { return transferToHant("八通线") }
                return "八通线"
            }
            if let sec = daxingSectionLabel(other, station: station) {
                if store.engine?.lang.usesLatinNames ?? false { return sec.en }
                if store.engine?.lang == .zhHant { return transferToHant(sec.cn) }
                return sec.cn
            }
            return store.engine?.lineName(other.name, other.key) ?? other.name
        }
        let sep = ((store.engine?.lang.usesLatinNames ?? false)) ? " / " : "/"
        return names.joined(separator: sep)
    }

    /// English merged names for the secondary "Transfer to …"
    /// line, which stays English in every UI language (official
    /// signage). BadgeParts.bottom is the badge's English
    /// subtitle ("Line 10", "Fangshan Line", "Capital Airport
    /// Express") — the localized mergedLineNames above leaked
    /// Chinese names into this line (user 2026-12-02).
    private func mergedLineNamesEn(_ others: [LineBadgeInfo], station: String) -> String {
        others.map { other in
            isBatongOnlyLabel(other, station: station)
                ? "Batong Line"
                : (daxingSectionLabel(other, station: station)?.en
                   ?? store.engine?.badgeParts(other).bottom ?? other.name)
        }
        .joined(separator: " / ")
    }

    @ViewBuilder
    private func stationDot(isTerminus: Bool, isInterchange: Bool,
                            isDeferred: Bool = false,
                            outOfStation: Bool = false) -> some View {
        if isInterchange {
            // Official interchange pictogram (user-supplied
            // artwork, 2026-12-01): thick black ring, white disc,
            // two curved arrows — drawn natively to match. Same
            // diameter as a normal station dot (user 2026-12-02:
            // 换乘站图标和文字和其他站保持一致）, terminus
            // interchanges included. Out-of-station: the
            // arrows inside the circle go grey, ring stays
            // black and the band keeps the target colour
            // (user 2026-12-16).
            InterchangeIcon(arrowColor: outOfStation
                            ? Color(UIColor.systemGray) : .black)
                .frame(width: 18, height: 18)
        } else {
            // Same 18pt outer diameter as the interchange
            // icon for every station, terminus and
            // deferred-opening included (user 2026-12-13:
            // 大小不一样; deferred dashed dot normal size
            // 2026-12-13). strokeBorder keeps the ring
            // inside the frame — a centred stroke added
            // 1pt on every side, making normal dots read
            // 20pt against the 18pt icon.
            let size: CGFloat = 18
            if isDeferred {
                // Deferred-opening station: dashed circle
                // (user 2026-12-12).
                Circle()
                    .fill(Color.white)
                    .overlay(Circle().strokeBorder(Color.black,
                                             style: StrokeStyle(lineWidth: 2, dash: [4, 3])))
                    .frame(width: size, height: size)
            } else {
                Circle()
                    .fill(Color.white)
                    .overlay(Circle().strokeBorder(Color.black, lineWidth: 2))
                    .frame(width: size, height: size)
            }
        }
    }
}

/// Official interchange pictogram, transcribed 1:1 from the
/// vector extracted from the user's official-icon photo
/// (~/workspace/bj-line-diagrams/transfer-icon.svg, viewBox
/// 0 0 100 100): white disc r50, black annulus r50/r42.32
/// (even-odd fill, as in the SVG), and two FILLED curved
/// arrows. The previous version stroked thin arcs and did not
/// look like the official icon (user 2026-12-02); every part
/// here is a filled shape with the SVG's own geometry.
struct InterchangeIcon: View {
    /// Colour of the two curved arrows inside the circle:
    /// black normally, system grey for an out-of-station
    /// transfer (user 2026-12-16). Ring/disc unchanged.
    var arrowColor: Color = .black
    var body: some View {
        ZStack {
            Circle().fill(Color.white)
            InterchangeRing()
                .fill(Color.black, style: FillStyle(eoFill: true))
            InterchangeArrows()
                .fill(arrowColor)
        }
    }
}

/// Black annulus (SVG path 1): outer circle r50 minus inner
/// circle r42.32, centre (50,50), filled even-odd.
private struct InterchangeRing: Shape {
    func path(in rect: CGRect) -> Path {
        let s = rect.width / 100
        var p = Path()
        p.addEllipse(in: rect)
        let inset = (50 - 42.32) * s
        p.addEllipse(in: rect.insetBy(dx: inset, dy: inset))
        return p
    }
}

/// The two curved arrows (SVG paths 2 and 3, filled black).
/// `arrow1` holds SVG path 2's polygon vertices verbatim in
/// the 100-unit box; path 3 is path 2 rotated 180° about the
/// centre (verified exact against the SVG), so it is generated
/// by rotating the same vertices.
private struct InterchangeArrows: Shape {
    private static let arrow1: [(CGFloat, CGFloat)] = [
        (46.78, 22.90), (50.74, 22.88), (52.95, 23.41), (53.57, 23.80),
        (53.91, 24.28), (54.06, 24.99), (53.96, 25.72), (53.57, 26.34),
        (52.95, 26.77), (49.11, 28.07), (46.98, 29.25), (44.49, 31.24),
        (42.33, 33.59), (40.38, 36.67), (38.39, 41.61), (37.61, 45.92),
        (37.52, 49.26), (37.68, 50.87), (37.92, 51.17), (38.33, 51.28),
        (42.97, 50.01), (44.91, 49.93), (45.54, 50.31), (46.08, 51.01),
        (46.19, 51.74), (46.03, 52.46), (45.73, 52.97), (41.75, 57.14),
        (36.55, 62.23), (32.77, 66.19), (31.64, 66.91), (30.30, 66.89),
        (28.51, 65.53), (16.55, 53.37), (16.13, 52.76), (15.90, 52.05),
        (16.00, 50.88), (16.69, 50.15), (18.16, 49.90), (19.05, 50.02),
        (23.12, 51.22), (23.86, 51.26), (24.24, 51.08), (24.50, 50.58),
        (24.66, 45.42), (24.90, 43.16), (25.67, 39.91), (27.78, 35.19),
        (29.61, 32.41), (33.04, 28.74), (37.00, 25.93), (40.26, 24.31),
        (42.88, 23.56),
    ]

    func path(in rect: CGRect) -> Path {
        let s = rect.width / 100
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * s, y: rect.minY + y * s)
        }
        var p = Path()
        for rotated in [false, true] {
            let pts = Self.arrow1.map { rotated ? (100 - $0.0, 100 - $0.1) : $0 }
            guard let first = pts.first else { continue }
            p.move(to: pt(first.0, first.1))
            for q in pts.dropFirst() { p.addLine(to: pt(q.0, q.1)) }
            p.closeSubpath()
        }
        return p
    }
}

/// Right-pointing arrow band split into stacked horizontal
/// colour strips, one per connecting line, always in the
/// target line's colour — out-of-station included (user
/// 2026-12-16; only the circle's arrows go grey). The signage
/// transfer arrow: rectangle + triangular tip; multi-line
/// interchanges stack the strips top-to-bottom in label
/// order — first line on top — user 2026-12-06; was
/// side-by-side bands with the tip on the last band).
private struct SegmentedArrowBar: View {
    let colors: [Color]

    var body: some View {
        GeometryReader { geo in
            let tip: CGFloat = min(12, geo.size.width * 0.35)
            let n = max(colors.count, 1)
            let stripH = geo.size.height / CGFloat(n)
            ZStack(alignment: .topLeading) {
                ForEach(Array(colors.enumerated()), id: \.offset) { i, color in
                    Rectangle()
                        .fill(color)
                        .frame(width: geo.size.width, height: stripH)
                        .offset(y: stripH * CGFloat(i))
                }
            }
            // Mask with the full arrow outline so the tip
            // splits along the same strip boundaries.
            .mask {
                Path { p in
                    p.move(to: CGPoint(x: 0, y: 0))
                    p.addLine(to: CGPoint(x: geo.size.width - tip, y: 0))
                    p.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height / 2))
                    p.addLine(to: CGPoint(x: geo.size.width - tip, y: geo.size.height))
                    p.addLine(to: CGPoint(x: 0, y: geo.size.height))
                    p.closeSubpath()
                }
            }
        }
    }
}

/// Up-pointing arrowhead for the destination end of the line.
private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}
