import SwiftUI

// MARK: - Update-notes page (native SwiftUI)
//
// 26C36 redesign (user reference image, 2026-12-20): pure
// black page in BOTH colour schemes — white serrated seal
// badge at the top left (the existing what's-new icon
// inside, not redrawn), small blue "UPDATES" label and the
// big version number to its right, white "- " list items
// aligned with the badge's right-hand column, and a
// full-width rounded confirm button pinned at the bottom.
// The button is single-layer system Liquid Glass on
// iOS 26+ (when glass is enabled); otherwise it falls back
// to the old solid fill. No hand-built backing, border or
// shadow under the glass.
//
// Copy: for build 26C36 the page shows the C35 notes below
// (Simplified / Traditional / English, written for this
// build) instead of the web payload, because the payload
// copy lives in web/template.html, which this batch must
// not touch. Other builds — and other languages — keep
// rendering the payload items in the same layout, so the
// next build only needs its notes added here (or the
// payload updated) and nothing else changes shape.

struct UpdateNotesItem: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let body: String
}

struct UpdateNotesView: View {
    let title: String
    let subtitle: String
    let items: [UpdateNotesItem]
    let footnote: String
    let confirmTitle: String
    /// Effective app language from the shell
    /// ("zh-Hans" / "zh-Hant" / "en" / ...), used to pick
    /// the C35 copy. Other languages keep the payload copy.
    let language: String
    let onConfirm: () -> Void

    // MARK: Version (existing display convention: short
    // version big, train build beside it; bundle values win,
    // SettingsData fallbacks match Info.plist).

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"]
            as? String ?? SettingsData.fallbackShortVersion
    }
    private var build: String {
        Bundle.main.infoDictionary?["MetroTrainBuild"]
            as? String ?? SettingsData.fallbackBuild
    }

    // MARK: 26C36 copy (zh-Hans / zh-Hant / en)

    private static let c35Lines: [String: [String]] = [
        "zh-Hans": [
            "延伸线路与改造车站并入既有线路，搜索与线路列表不再单列；S6叫21号线、M101叫101线、CBD一期叫28号线、20号线叫20号线。",
            "全部换乘通道改灰色实线，连接两车站中点；搜索条件与配线图关闭按钮恢复液态玻璃，搜索条件顶部不再被裁切。",
            "删除关闭标识比例开关；标识玻璃开关改名并真实生效。",
        ],
        "zh-Hant": [
            "延伸線路與改造車站併入既有線路，搜尋與線路列表不再單列；S6叫21號線、M101叫101線、CBD一期叫28號線、20號線叫20號線。",
            "全部換乘通道改灰色實線，連接兩車站中點；搜尋條件與配線圖關閉按鈕恢復液態玻璃，搜尋條件頂部不再被裁切。",
            "刪除關閉標識比例開關；標識玻璃開關改名並真實生效。",
        ],
        "en": [
            "Extensions and rebuilt stations are merged into their existing lines in search and line lists. S6 is Line 21, M101 is Line 101, CBD Phase 1 is Line 28, and Line 20 stays Line 20.",
            "All transfer links are now solid grey lines joining station midpoints. Liquid Glass restored on search-condition and diagram close buttons; search-condition top clipping fixed.",
            "Badge-ratio switch removed; the badge-glass switch is renamed and now takes effect.",
        ],
    ]
    private static let c35Confirm: [String: String] = [
        "zh-Hans": "确定",
        "zh-Hant": "確定",
        "en": "Done",
    ]

    /// Non-nil only on the C35 build in a language the C35
    /// copy covers; nil keeps the web payload copy.
    private var c35Copy: [String]? {
        guard build == "26C72" else { return nil }
        return Self.c35Lines[language]
    }

    private var lines: [String] {
        if let copy = c35Copy { return copy }
        return items.compactMap { item in
            let parts = [item.title, item.body]
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            guard !parts.isEmpty else { return nil }
            var text = parts.joined(separator: "：")
            // The list adds its own "- " prefix.
            for prefix in ["- ", "•", "·"] where text.hasPrefix(prefix) {
                text = String(text.dropFirst(prefix.count))
                    .trimmingCharacters(in: .whitespaces)
                break
            }
            return text
        }
    }

    private var confirmText: String {
        if c35Copy != nil, let text = Self.c35Confirm[language] {
            return text
        }
        return confirmTitle.isEmpty ? "确定" : confirmTitle
    }

    // MARK: Layout

    var body: some View {
        GeometryReader { proxy in
            page(bottomInset: proxy.safeAreaInsets.bottom,
                 topInset: proxy.safeAreaInsets.top,
                 pageWidth: proxy.size.width)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(UIColor.systemBackground))
        .ignoresSafeArea()
    }

    private func page(bottomInset: CGFloat, topInset: CGFloat,
                      pageWidth: CGFloat) -> some View {
        // ~65% centred column on iPad, full width on iPhone /
        // narrow windows; unfolded Duo fills the page (same
        // rule as the previous layout).
        let columnWidth: CGFloat =
            DuoLayout.isWideColumnLayout(contentWidth: pageWidth)
            ? pageWidth * 0.65 : .infinity
        return VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("UPDATES")
                            .font(.system(size: 12, weight: .bold))
                            .kerning(0.8)
                            .foregroundColor(
                                Color(red: 0.0, green: 0.66, blue: 0.95))
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(version)
                                .font(.system(size: 30))
                                .foregroundColor(.primary)
                            Text("Build \(build)")
                                .font(.system(size: 14))
                                .foregroundColor(.secondary)
                        }
                        .padding(.top, 2)
                        if c35Copy == nil, !subtitle.isEmpty {
                            Text(subtitle)
                                .font(.system(size: 15))
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, 6)
                        }
                        VStack(alignment: .leading, spacing: 24) {
                            ForEach(Array(lines.enumerated()),
                                    id: \.offset) { _, line in
                                Text("- \(line)")
                                    .font(.system(size: 17))
                                    .foregroundColor(.primary)
                                    .lineSpacing(4)
                                    .fixedSize(horizontal: false,
                                               vertical: true)
                                    .frame(maxWidth: .infinity,
                                           alignment: .leading)
                            }
                        }
                        .padding(.top, 28)
                        if c35Copy == nil, !footnote.isEmpty {
                            Text(footnote)
                                .font(.system(size: 13))
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, 24)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                // Duo outer occlusion (camera/time/Wi-Fi
                // right reserve column) covered line ends
                // (user 2026-12-20 screenshot): keep text
                // left of the 84pt reserve column.
                .padding(.trailing,
                         DuoLayout.isDuoWindow ? 60 : 0)
                .padding(.top, topInset + 64)
                .padding(.bottom, 24)
            }
            confirmButton
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 16 + bottomInset)
        }
        .frame(maxWidth: columnWidth, maxHeight: .infinity)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .duoScreenCentered()
    }

    /// White serrated seal with the existing what's-new icon
    /// inside (bundle SettingsIconWhatsNew.png, unaltered).
    private var badge: some View {
        ZStack {
            UpdateNotesSealShape()
                .fill(Color.white)
            if let icon = UIImage(named: "SettingsIconWhatsNew") {
                Image(uiImage: icon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 30, height: 30)
            } else {
                Image(systemName: "sparkles")
                    .font(.system(size: 24))
                    .foregroundColor(.black)
            }
        }
        .frame(width: 56, height: 56)
        .accessibilityHidden(true)
    }

    private var confirmButton: some View {
        Button(action: onConfirm) {
            Text(confirmText)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.primary)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .contentShape(
                    RoundedRectangle(cornerRadius: 27,
                                     style: .continuous))
        }
        .buttonStyle(.plain)
        .modifier(UpdateNotesConfirmGlass())
    }
}

/// Single-layer system Liquid Glass for the confirm button
/// (iOS 26+, glass enabled); solid dark fill otherwise —
/// the old non-glass look on the black page.
private struct UpdateNotesConfirmGlass: ViewModifier {
    @ObservedObject private var glass = GlassTintModel.shared

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 27,
                                     style: .continuous)
        if #available(iOS 26.0, *), glass.enabled {
            content.glassEffect(.regular.interactive(), in: shape)
        } else {
            content.background(Color(UIColor.secondarySystemBackground), in: shape)
        }
    }
}

/// Serrated seal outline: alternating outer/inner points
/// joined by quadratic curves through their midpoints, so
/// the teeth read rounded like the reference badge.
private struct UpdateNotesSealShape: Shape {
    var teeth: Int = 14
    var innerRatio: CGFloat = 0.87

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outer = min(rect.width, rect.height) / 2
        let inner = outer * innerRatio
        var points: [CGPoint] = []
        for i in 0..<(teeth * 2) {
            let radius = i.isMultiple(of: 2) ? outer : inner
            let angle = CGFloat(i) / CGFloat(teeth * 2) * 2 * .pi
                - .pi / 2
            points.append(CGPoint(
                x: center.x + radius * cos(angle),
                y: center.y + radius * sin(angle)))
        }
        func midpoint(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
            CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        }
        var path = Path()
        path.move(to: midpoint(points[points.count - 1], points[0]))
        for i in points.indices {
            let next = points[(i + 1) % points.count]
            path.addQuadCurve(to: midpoint(points[i], next),
                              control: points[i])
        }
        path.closeSubpath()
        return path
    }
}
