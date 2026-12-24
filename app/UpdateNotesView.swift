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
            "出发/到达去掉清除按钮，点击已选车站重新切换；建设地图标识：S6线改21号线、CBD一期叫28号线、19号线北延南延叫19号线。",
            "17号线广渠门外加入建设图（暂缓开通）；7号线建设地图补车站结构；珠市口两站体中点灰色实线连接；22号线东段站体恢复真轮廓。",
            "北京早间低峰半价：工作日7:00前在25座指定站持一卡通进站，路线查询票价按5折显示（机场线除外）。",
        ],
        "zh-Hant": [
            "出發/到達去掉清除按鈕，點擊已選車站重新切換；建設地圖標識：S6線改21號線、CBD一期叫28號線、19號線北延南延叫19號線。",
            "17號線廣渠門外加入建設圖（暫緩開通）；7號線建設地圖補車站結構；珠市口兩站體中點灰色實線連接；22號線東段站體恢復真輪廓。",
            "北京早間低峰半價：工作日7:00前在25座指定站持一卡通進站，路線查詢票價按5折顯示（機場線除外）。",
        ],
        "en": [
            "Clear buttons removed from From/To — tap a chosen station to switch it. Construction-map badges: S6 now reads Line 21, CBD Phase 1 reads Line 28, Line 19 extensions read Line 19.",
            "Guangqumen Wai (Line 17, deferred) added to the construction diagram; Line 7 station outlines restored on the construction map; Zhushikou bodies joined midpoint to midpoint in solid grey; Line 22 east bodies use their real outlines again.",
            "Beijing early off-peak half fare: weekday Yikatong entry before 07:00 at 25 designated stations shows half fare in route search (airport lines excluded).",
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
        guard build == "26C70" else { return nil }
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
