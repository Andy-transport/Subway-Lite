import SwiftUI
import UIKit
import Combine

// 依赖 LiquidGlassSettings.swift 里的 GlassSettings / .glassTintChanged

// MARK: - 全局可观察模型（滑块值变化时，所有用到的 SwiftUI 视图自动刷新）

@MainActor
final class GlassTintModel: ObservableObject {
    static let shared = GlassTintModel()

    @Published var tint: CGFloat = GlassSettings.tint
    /// Liquid Glass on/off (default on); every SwiftUI glass
    /// modifier observes this model, so flipping the switch
    /// re-renders them all to material/solid at once.
    @Published var enabled: Bool = GlassSettings.enabled
    /// Partial glass off, effective value (iOS 26 only;
    /// always false on iOS 27 / below 26). Minute circles
    /// observe this via the shared model.
    @Published var partialOff: Bool = GlassSettings.partialOffEffective
    /// Refresh native minute-glass identity once after returning from
    /// background, never on every settings notification. A single slider
    /// movement used to recreate every minute chip, including on iOS 26.
    @Published var refreshTick: Int = 0
    /// UIKit snapshots an inactive app for the app switcher. Tinted
    /// system glass may lose its colour there; coloured surfaces use
    /// their solid fallback temporarily, without changing settings.
    @Published private(set) var isSnapshotInactive = false
    @Published var timetableTransparency: CGFloat =
        GlassSettings.timetableTransparency
    /// Legacy alias of the map scope, kept for the map
    /// call sites that still read it (RealMapView
    /// construction badges / station-card tint).
    @Published var constructionBadgeTransparency: CGFloat =
        GlassSettings.constructionBadgeTransparency
    /// Three badge-transparency scopes (C44, user
    /// 2026-12-21): 查询 / 主页 / 地图， each its own
    /// slider and persisted key (GlassSettings).
    /// Reading (C45): 0 = most transparent, 1 = opaque
    /// （数值越大越不透明）; 主页 also drives the two
    /// home cards （出发/到达 + 四入口）, not Search/
    /// Cancel. Tint strength is fixed, text opaque.
    @Published var badgeQueryTransparency: CGFloat =
        GlassSettings.badgeQueryTransparency
    @Published var badgeHomeTransparency: CGFloat =
        GlassSettings.badgeHomeTransparency
    @Published var badgeMapTransparency: CGFloat =
        GlassSettings.badgeMapTransparency
    /// 地图站卡透明度 (2026-12-22): station cards
    /// (geographic + line map), default 0.85 = much more
    /// solid; separate from the badge/label slider.
    @Published var mapStationCardTransparency: CGFloat =
        GlassSettings.mapStationCardTransparency
    @Published var homeEnabled: Bool = GlassSettings.homeEnabled
    /// 标识玻璃 switch (C72): line-badge plates only.
    /// Published here so flipping it in Settings
    /// re-renders every badge at once (previously the
    /// switch gated general buttons instead and badges
    /// never reacted — user 2026-12-24 无反应）.
    /// Effective value: forced off on exactly iOS 26
    /// (26C81, see GlassSettings.badgeGlassEffective);
    /// other versions follow the stored switch.
    @Published var badgeGlassEnabled: Bool =
        GlassSettings.badgeGlassEffective

    func badgeTransparency(
        scope: LineBadgeScope
    ) -> CGFloat {
        switch scope {
        case .query: return badgeQueryTransparency
        case .home: return badgeHomeTransparency
        case .map: return badgeMapTransparency
        }
    }
    private var bag = Set<AnyCancellable>()

    private init() {
        // Do not register automatic snapshot tree rebuilds on iOS 26.x.
        // D11 exit watchdog was sampled in SwiftUI SDF rendering.
        if GlassSettings.glassLifecycleRefreshAllowed {
            // UIKit scene/application lifecycle notifications arrive on the main
            // thread. Do not defer resign-active: update before iOS captures
            // its background preview. Cold activation stays a no-op.
            NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)
                .merge(with: NotificationCenter.default.publisher(for: UIScene.willDeactivateNotification))
                .sink { [weak self] _ in
                    self?.setSnapshotInactive(true)
                }
                .store(in: &bag)
            NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)
                .merge(with: NotificationCenter.default.publisher(for: UIScene.didEnterBackgroundNotification))
                .sink { [weak self] _ in
                    self?.setSnapshotInactive(true)
                }
                .store(in: &bag)
            NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)
                .merge(with: NotificationCenter.default.publisher(for: UIScene.didActivateNotification))
                .sink { [weak self] _ in
                    guard let self, self.isSnapshotInactive else { return }
                    // Restore after scene activation rather than re-entering
                    // SwiftUI layout synchronously on this notification.
                    DispatchQueue.main.async { [weak self] in
                        guard UIApplication.shared.applicationState == .active
                            || UIApplication.shared.connectedScenes.contains(where: {
                                $0.activationState == .foregroundActive
                            }) else { return }
                        self?.setSnapshotInactive(false)
                    }
                }
                .store(in: &bag)

        }

        NotificationCenter.default.publisher(for: .glassTintChanged)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                // B52: only publish real changes. The
                // foreground glass refresh posts this
                // notification on every return to the app;
                // re-assigning the same values re-rendered
                // every SwiftUI glass surface at once.
                guard let self else { return }
                let tint = GlassSettings.tint
                let enabled = GlassSettings.enabled
                let partialOff = GlassSettings.partialOffEffective
                if self.tint != tint { self.tint = tint }
                if self.enabled != enabled { self.enabled = enabled }
                if self.partialOff != partialOff { self.partialOff = partialOff }
                let tt = GlassSettings.timetableTransparency
                if self.timetableTransparency != tt {
                    self.timetableTransparency = tt
                }
                let bt = GlassSettings.constructionBadgeTransparency
                if self.constructionBadgeTransparency != bt {
                    self.constructionBadgeTransparency = bt
                }
                let bq = GlassSettings.badgeQueryTransparency
                if self.badgeQueryTransparency != bq {
                    self.badgeQueryTransparency = bq
                }
                let bh = GlassSettings.badgeHomeTransparency
                if self.badgeHomeTransparency != bh {
                    self.badgeHomeTransparency = bh
                }
                let bm = GlassSettings.badgeMapTransparency
                if self.badgeMapTransparency != bm {
                    self.badgeMapTransparency = bm
                }
                let mc = GlassSettings.mapStationCardTransparency
                if self.mapStationCardTransparency != mc {
                    self.mapStationCardTransparency = mc
                }
                let he = GlassSettings.homeEnabled
                if self.homeEnabled != he { self.homeEnabled = he }
                let bg = GlassSettings.badgeGlassEffective
                if self.badgeGlassEnabled != bg {
                    self.badgeGlassEnabled = bg
                }
            }
            .store(in: &bag)
    }

    private func setSnapshotInactive(_ inactive: Bool) {
        guard GlassSettings.glassLifecycleRefreshAllowed,
              isSnapshotInactive != inactive else { return }
        // UIKit tinted surfaces first (synchronous swap
        // before the snapshot), then the SwiftUI publish.
        GlassSnapshotState.setInactive(inactive)
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            isSnapshotInactive = inactive
            if !inactive { refreshTick &+= 1 }
        }
    }
}

// MARK: - 系统原生玻璃修饰器（2026-12-17 全 App 玻璃审计）
//
// 只留系统原生一层：iOS 26+ .regular glassEffect（interactive
// 按调用方），无手搭衬底/描边/阴影/滑杆染色叠层。关玻璃或
// iOS 26 以下 = regularMaterial 单层。集结点卡片/添加第三人
// 是仅剩的调用方。
struct AdjustableGlass<S: Shape>: ViewModifier {
    @ObservedObject private var model = GlassTintModel.shared
    let shape: S
    let interactive: Bool

    func body(content: Content) -> some View {
        Group {
            if interactive, #available(iOS 26.0, *), model.enabled {
                // 按钮保留系统原生玻璃（2026-12-18 定案）。
                content.glassEffect(.regular.interactive(), in: shape)
            } else {
                // 非按钮大卡去玻璃改系统实色。
                content.background(Color.metroWhiteCard, in: shape)
            }
        }
    }
}

extension Color {
    /// Glass-off white card (user 2026-12-19 「关闭玻璃
    /// 之后，把玻璃切换为白色卡片」): pure white in
    /// light mode, system dark card colour in dark —
    /// never the grey material wash.
    static var metroWhiteCard: Color {
        Color(uiColor: UIColor {
            $0.userInterfaceStyle == .dark
                ? .secondarySystemGroupedBackground : .white
        })
    }
}

extension View {
    func adjustableGlass<S: Shape>(in shape: S,
                                   interactive: Bool = false) -> some View {
        modifier(AdjustableGlass(shape: shape, interactive: interactive))
    }

    /// 默认胶囊形
    func adjustableGlass(interactive: Bool = false) -> some View {
        modifier(AdjustableGlass(shape: Capsule(), interactive: interactive))
    }
}

// MARK: - SwiftUI 版滑块（可直接放进你的设置页）

struct GlassTintSlider: View {
    @ObservedObject private var model = GlassTintModel.shared

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "square.on.square")
                .foregroundStyle(.secondary)
            Slider(
                value: Binding(
                    get: { Double(model.tint) },
                    set: { GlassSettings.tint = CGFloat($0) }   // 同时通知 UIKit 的 GlassBackgroundView
                ),
                in: 0...1
            )
            Image(systemName: "square.on.square.fill")
                .foregroundStyle(.secondary)
            Text("\(Int((model.tint * 100).rounded()))%")
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 52, alignment: .trailing)
        }
    }
}

// MARK: - iPhone Duo unfolded centering (user 2026-12-17)
//
// B27 (user 2026-12-17 「侧栏做成悬浮」, expanded Duo
// included): the sidebar floats OVER the page — no
// right-hand strip is reserved any more (duoTrailingConstant
// extends hosted pages to the window edge), so page
// backgrounds run full-bleed under the floating capsule.
// 2026-12-18 「铺满悬浮」: Duo content itself铺满 too
// (no iPad 65% column); the 88pt safe-area yield keeps
// tappable content clear of the capsule.
enum DuoLayout {
    // Design calibration (user 2026-12-18): unfolded
    // landscape 951x669pt (11pt shorter than folded
    // 678pt height) — layout keys off measured container
    // size, never hardcode 669/678; left safe 20pt,
    // right reserve 84pt, middle scrolls vertically.
    /// No strip reserved: the sidebar floats over content.
    static let stripWidth: CGFloat = 0

    /// Tiled secondary-pane header placement on Duo
    /// (user 2026-12-18 「原生退出按钮呢」): the pane
    /// has no visible navigation bar and the unfolded
    /// window's top safe area is 0 (time / Wi-Fi live
    /// in the right reserve column), so the in-content
    /// title + exit row sat at the very top, level
    /// with the time. Per the Duo design spec the
    /// toolbar row goes BELOW the right status column:
    /// extra top inset pushes the whole header row
    /// under the time / Wi-Fi stack, and the exit
    /// button shifts right into the 84pt reserve
    /// column, centred under the status icons (pane
    /// content stops at the reserve's leading edge).
    /// iPad tiling / iPhone: both 0, unchanged.
    /// Unfolded portrait (run #20): the status bar is
    /// a top bar again and there is no right reserve
    /// column, so no 104 drop either — the header row
    /// sits under the top status bar (safe area) and
    /// the exit button below the time / Wi-Fi, not
    /// 104pt down the pane.
    static var tiledHeaderTopInset: CGFloat {
        hasRightReserveColumn ? 104 : 0
    }
    // Button-placement spec (user 2026-12-19, design
    // diagrams 04/05): left safe distance 20pt, right
    // reserve column 84pt, middle content scrolls
    // vertically; tool buttons live IN the right
    // 84pt column below the status stack (camera /
    // time / Wi-Fi), upper tool group over the lower
    // sidebar group. A 44pt round tool button centred
    // in the column sits 20pt from the window edge
    // (84/2 - 44/2). Tiled headers pad 16pt inside
    // content that stops at the reserve's leading
    // edge, so the exit button's shift must cancel
    // reserve + 16 down to the side-tool edge inset.
    // C74 (user 2026-12-24 内屏按钮都没对齐): that
    // inset is the MEASURED sidebar axis
    // (sideToolEdgeInset), not the fixed 20 the old
    // +80 assumed — unfolded landscape's real axis
    // sits a few points off the 84pt column centre,
    // so every tiled exit / trailing tool button
    // (transfer results / detail / city picker,
    // meeting header, search line / station /
    // timetable headers — all pad trailing 16 inside
    // the reserve) was off-axis by that difference.
    // Fallback inset 20 reproduces the old +80
    // exactly when the system bar is not measurable.
    static let reserveColumnWidth: CGFloat = 84
    static let contentLeadingDistance: CGFloat = 20
    static let toolButtonSize: CGFloat = 44
    static var tiledExitTrailingShift: CGFloat {
        if hasRightReserveColumn {
            return reserveColumnWidth + 16
                - sideToolEdgeInset(for: .trailing)
        }
        // Unfolded portrait (run #20 无退出×): no
        // reserve column, pane content already ends
        // 16pt from the window edge, so the landscape
        // shift would push the whole 44pt button
        // off-screen. Shift by 16 - inset instead so
        // its trailing edge lands on the same
        // top-trailing axis as the home / search side
        // stacks in this posture (fallback inset 27,
        // was a fixed -4 landing at 20, 7pt right of
        // the side-stack axis). iPad tiling: 0.
        return isUnfoldedPortrait
            ? 16 - sideToolEdgeInset(for: .trailing)
            : 0
    }

    /// Ride-home city + depart-time buttons on Duo
    /// (user 2026-12-18 23:07 「不是下移动」 +
    /// 「放侧栏上面」): NOT a content header row
    /// pushed down — the two buttons live in the
    /// side reserve column, below the status stack
    /// and directly above the floating sidebar
    /// capsule, same column as back / exit buttons.
    /// Folded portrait: right column under the
    /// 174pt occlusion stack. Unfolded / half
    /// landscape: right column under the 124pt
    /// stack. Folded left-landscape: status column
    /// and sidebar are on the LEFT, buttons go
    /// above the left sidebar. Inner portrait:
    /// status bar is on top, buttons sit at the
    /// top-right below it. Non-Duo: no side stack,
    /// the in-content header row stays.
    enum HomeSideStack { case trailing, leading, topTrailing }
    static var homeSideStack: HomeSideStack? {
        guard isDuoWindow else { return nil }
        let win = windowSize
        if win.height > win.width {
            return win.width < 550 ? .trailing : .topTrailing
        }
        return win.width >= 900 ? .trailing : .leading
    }
    /// Absolute top offset of the side stack from
    /// the window top (overlay ignores safe area):
    /// just below each posture's status stack.
    static var homeSideStackTop: CGFloat {
        let win = windowSize
        if win.height > win.width {
            return win.width < 550 ? 186 : 94
        }
        return win.width >= 900 ? 136 : 94
    }

    /// Current key-window size (26B31, Duo rule 01: never
    /// screen bounds — the window is the container
    /// the layout actually lives in, split view included).
    /// Used only to seed measured widths and to tell an
    /// unfolded Duo (both window dimensions wide) from a
    /// landscape iPhone; layout itself keys off measured
    /// container widths, size class and safe area.
    static var windowSize: CGSize {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap { $0.windows }
            .first { $0.isKeyWindow }
            ?? scenes.first?.windows.first
        return window?.bounds.size ?? .zero
    }

    static var windowWidth: CGFloat { windowSize.width }

    /// True when a page of this content width is running on
    /// an unfolded Duo (either orientation): phone idiom and
    /// BOTH screen dimensions wide — an iPhone's short side
    /// stays <= ~430pt in landscape, a Duo's short side is
    /// ~600pt+. iPad (pad idiom) returns false. With the
    /// floating sidebar the page is full width, so the old
    /// screen-vs-page width difference no longer applies.
    /// Key window view (for traits / reserved regions).
    static var keyWindow: UIWindow? {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
        return scenes.flatMap { $0.windows }
            .first { $0.isKeyWindow }
            ?? scenes.first?.windows.first
    }

    /// Reserved-region frames from the system (iOS 27.1+):
    /// .division is the hinge (active only partly folded,
    /// includeInactive surfaces it flat for even-column
    /// decisions), .occlusion is camera hardware. Empty
    /// before 27.1 / without a window — callers fall back
    /// to safe-area geometry, never to idiom.
    static func reservedFrames(
        kind: ReservedKind
    ) -> [(frame: CGRect, isActive: Bool)] {
        guard #available(iOS 27.1, *), let win = keyWindow
        else { return [] }
        let regions = kind == .division
            ? win.reservedRegions(kind: .division,
                                  options: [.includeInactive])
            : win.reservedRegions(kind: .occlusion,
                                  options: [.includeInactive])
        return regions.map { ($0.frame, $0.isActive) }
    }
    enum ReservedKind { case division, occlusion }

    /// True on a Duo window in any posture, judged by
    /// system geometry: a hinge division region, or a
    /// vertical bar / oversized side safe area on a
    /// squarish window (folded outer 466x678; a regular
    /// iPhone short side stays <= ~440pt). No idiom.
    static var isDuoWindow: Bool {
        if !reservedFrames(kind: .division).isEmpty {
            return true
        }
        let win = windowSize
        guard win.width > 0,
              min(win.width, win.height) > 445
        else { return false }
        // Inner-display portrait (669x951, run #18 B98):
        // no division region surfaced, verticalBarEdge
        // unspecified (bottom bar), side safe areas ~0 —
        // every signal above missed, usesTopBarChrome
        // misread it as iPad and the tab items went
        // text-only. Duo windows top out at 951pt on
        // the long side; a full iPad window's long side
        // is >= 1133pt, so Duo-sized geometry alone
        // identifies it. (A narrow iPad split window
        // mimicking these bounds would also match —
        // accepted: it then gets Duo chrome, icons
        // included, instead of text-only items.)
        if max(win.width, win.height) <= 1000 {
            return true
        }
        if #available(iOS 27.1, *),
           let traits = keyWindow?.traitCollection,
           traits.verticalBarEdge != .unspecified {
            return true
        }
        let safe = keyWindow?.safeAreaInsets ?? .zero
        return max(safe.left, safe.right) > 60
    }

    /// Top-bar chrome layout (iPad-style system tab bar at
    /// the top): regular/regular size classes and not a
    /// Duo vertical-bar window. Narrow split windows fall
    /// back to compact chrome, matching the space given.
    static func usesTopBarChrome(
        _ traits: UITraitCollection
    ) -> Bool {
        !isDuoWindow
            && traits.horizontalSizeClass == .regular
            && traits.verticalSizeClass == .regular
    }

    /// Wide centred-column layout (the former iPad 65%
    /// column): enough width, a tall-enough window (a
    /// landscape iPhone is wide but short), and not Duo
    /// (unfolded Duo fills the page, sidebar floating).
    static func isWideColumnLayout(
        contentWidth: CGFloat
    ) -> Bool {
        let win = windowSize
        return contentWidth >= 700 && !isDuoWindow
            && min(win.width, win.height) >= 600
    }

    /// Even grid columns when a hinge division region
    /// exists (HIG: prefer even counts so the fold falls
    /// between columns); plain adaptive count otherwise.
    static func evenColumnCount(
        minimum: CGFloat, width: CGFloat,
        spacing: CGFloat
    ) -> Int {
        var count = max(1, Int((width + spacing)
            / (minimum + spacing)))
        if !reservedFrames(kind: .division).isEmpty,
           count > 1, count % 2 == 1 {
            count -= 1
        }
        return count
    }

    /// GridItems for a card/photo grid (C58 Duo P2):
    /// the adaptive item until the container width is
    /// measured, then a fixed flexible count from
    /// evenColumnCount so a hinge division falls
    /// between columns instead of through a card.
    /// Off-Duo the count equals the adaptive count, so
    /// iPhone/iPad layout is unchanged. Small-chip
    /// grids （分钟格 34/52pt) stay adaptive — a fold
    /// through a minute chip is negligible and forcing
    /// even counts there would reflow timetables.
    static func evenGridItems(
        minimum: CGFloat, maximum: CGFloat? = nil,
        width: CGFloat, spacing: CGFloat
    ) -> [GridItem] {
        guard width > 0 else {
            return [GridItem(
                .adaptive(minimum: minimum,
                          maximum: maximum ?? .infinity),
                spacing: spacing)]
        }
        let count = evenColumnCount(
            minimum: minimum, width: width,
            spacing: spacing)
        return Array(
            repeating: GridItem(
                .flexible(minimum: minimum,
                          maximum: maximum ?? .infinity),
                spacing: spacing),
            count: count)
    }

    static func isUnfolded(contentWidth: CGFloat) -> Bool {
        guard contentWidth >= 600, isDuoWindow
        else { return false }
        let win = windowSize
        return min(win.width, win.height) >= 600
    }

    /// Unfolded Duo in portrait (inner 669x951, run
    /// #20): status bar is a top bar, tab bar at the
    /// bottom, and there is NO right 84pt reserve
    /// column — unlike unfolded landscape (951x669),
    /// where time / Wi-Fi / sidebar stack on the
    /// right edge and content stops 84pt short of it.
    /// Tiled-header placement (above) and the Notes /
    /// Settings two-column layout key off this: at
    /// 669pt wide the system NavigationSplitView
    /// will not tile its columns side by side even
    /// with .balanced + .doubleColumn — it overlays
    /// the sidebar (320 / 380pt) over a full-width
    /// detail column and dims the exposed detail
    /// with its scrim (run #20 右半灰遮罩), so those
    /// two pages tile with a plain HStack here, the
    /// same tiling Transfer / Stations already use.
    static var isUnfoldedPortrait: Bool {
        guard isDuoWindow else { return false }
        let win = windowSize
        return win.height > win.width
            && min(win.width, win.height) >= 600
    }

    /// The right 84pt reserve column (status stack +
    /// tool buttons) exists only on an unfolded Duo
    /// in landscape. Portrait Duo, folded Duo, iPad
    /// and iPhone have none: content runs to the
    /// window's trailing edge.
    static var hasRightReserveColumn: Bool {
        guard isDuoWindow else { return false }
        let win = windowSize
        return win.width > win.height
            && min(win.width, win.height) >= 600
    }

    /// B30 (user 2026-12-17 「主页面和次页面平铺」 +
    /// 「iPad改这种新版UI」): main and secondary pages
    /// tile side by side instead of the secondary page
    /// covering the main one — unfolded Duo (either
    /// orientation) and iPad at regular width (>= 700pt).
    /// iPhone and narrow iPad windows (split view /
    /// slide over) keep the push layout.
    static func isTiled(contentWidth: CGFloat) -> Bool {
        isUnfolded(contentWidth: contentWidth)
            || isWideColumnLayout(contentWidth: contentWidth)
    }

    /// Align round tools with the actual system sidebar, rather than
    /// assuming the 84pt reserve is the width of the visible capsule.
    /// Folded portrait: sidebar axis is ~48pt from the edge, so the
    /// 44pt tool's edge is ~26pt from the edge. Use this fallback if
    /// the system bar has not appeared yet or is temporarily hidden.
    static func sideToolEdgeInset(for side: HomeSideStack) -> CGFloat {
        let winSize = windowSize
        let leading = side == .leading
        let fallback: CGFloat = !leading && winSize.height > winSize.width
            ? (isUnfoldedPortrait ? 27 : 26) : 20
        guard let win = keyWindow,
              let f = visibleSystemTabBarFrame(in: win),
              f.height > f.width, f.width > 0,
              f.width <= 120 else { return fallback }
        let distance = leading ? f.midX - win.bounds.minX
            : win.bounds.maxX - f.midX
        // Reject a transient frame on the opposite edge or mid-window.
        guard distance >= toolButtonSize / 2,
              distance <= 75 else { return fallback }
        return distance - toolButtonSize / 2
    }

    private static func visibleSystemTabBarFrame(in win: UIWindow) -> CGRect? {
        // Public UIKit bar only; no private system-subview inspection.
        func findTabBar(_ view: UIView, depth: Int) -> UITabBar? {
            guard !view.isHidden, view.alpha > 0.01 else { return nil }
            if let bar = view as? UITabBar { return bar }
            guard depth < 6 else { return nil }
            for sub in view.subviews {
                if let bar = findTabBar(sub, depth: depth + 1) { return bar }
            }
            return nil
        }
        guard let bar = findTabBar(win, depth: 0) else { return nil }
        return bar.convert(bar.bounds, to: win)
    }

    /// Bottom clearance under the floating bottom tab
    /// bar (run #21 / C41 audit: 全展竖 / 半展竖
    /// 669x951 底栏压末行/末卡, 设置右栏轨道视野半遮,
    /// tab-stations 列表截断下空白). Measured from the
    /// system tab bar's REAL frame in the key window —
    /// the same geometry reportBarFrame reports to the
    /// web as --bar-clear — never a guessed bar height:
    /// the old fixed 64+34 both under-cleared the pill
    /// on some pages and, stacked on the system safe
    /// area, double-counted into a blank strip below
    /// the stations list. Only the unfolded-portrait
    /// posture has a bottom bar; landscape / folded
    /// keep the side sidebar, iPhone/iPad keep their
    /// settled under-glass scrolling, and a hidden or
    /// side/top bar measures 0, so no padding is added
    /// there. Roots apply it via duoBottomBarViewport()
    /// below; inner scroll tails keep only their normal
    /// end padding (no second clearance stacked inside).
    static var bottomTabBarClearance: CGFloat {
        guard isUnfoldedPortrait, let win = keyWindow
        else { return 0 }
        guard let f = visibleSystemTabBarFrame(in: win)
        else { return 0 }
        // Horizontal bottom bar only (side/top bars and
        // a bar mid-hide animation measure 0).
        guard f.width > f.height,
              f.minY > win.bounds.height / 2,
              f.minY < win.bounds.height
        else { return 0 }
        return max(0, win.bounds.height - f.minY)
    }

    static func centerLeadingPadding(contentWidth: CGFloat) -> CGFloat {
        isUnfolded(contentWidth: contentWidth) ? stripWidth : 0
    }
}

private struct DuoScreenCentered: ViewModifier {
    @State private var width: CGFloat = 0
    func body(content: Content) -> some View {
        content
            .padding(.leading, DuoLayout.centerLeadingPadding(contentWidth: width))
            .background(GeometryReader { g in
                Color.clear
                    .onAppear { width = g.size.width }
                    .onChange(of: g.size.width) {
                        if abs($0 - width) > 0.5 { width = $0 }
                    }
            })
    }
}

/// Duo unfolded-portrait bottom-bar viewport (C47):
/// shrink the page viewport so its bottom edge rests
/// exactly at the floating pill's top edge — no list
/// row (mid-scroll or last) ever sits under the pill,
/// and no blank strip is left below the list either.
/// The padding amount is the measured system bar
/// clearance (DuoLayout.bottomTabBarClearance); the
/// ignoresSafeArea(.bottom) OUTSIDE the padding is
/// what makes the arithmetic land on the pill top:
/// a plain .padding(.bottom, clearance) is applied
/// inside the system safe area, so it stacked on the
/// safe-area inset the hosting already carried and
/// clipped the stations list a full clearance above
/// the pill (C41 tab-stations 截断下空白), while
/// pages whose List frame extends under the safe
/// area (settings detail column) still ran rows
/// under the pill. Clearance 0 (every other posture,
/// bar hidden/side/top) leaves the page untouched.
private struct DuoBottomBarViewport: ViewModifier {
    func body(content: Content) -> some View {
        let clearance = DuoLayout.bottomTabBarClearance
        if clearance > 0 {
            content
                .padding(.bottom, clearance)
                .ignoresSafeArea(.container, edges: .bottom)
        } else {
            content
        }
    }
}

extension View {
    /// See DuoBottomBarViewport. Apply once at a tab
    /// page root (Transfer / Stations / Settings);
    /// inner scroll views keep normal end padding.
    func duoBottomBarViewport() -> some View {
        modifier(DuoBottomBarViewport())
    }
}

/// iPad content column (user 2026-12-17 screenshot:
/// 总体按这个宽度优化，页面布局不变): page content sits
/// in a centred column about 65% of the page width on
/// iPad, layout inside unchanged.
/// Unfolded Duo is FULL-BLEED (user 2026-12-18
/// 「铺满悬浮」): content铺满 the whole page width and
/// the sidebar floats over it (88pt safe-area yield in
/// AppDelegate duoExcessRightInset), no 65% column.
/// iPhone and narrow iPad windows (< 700pt, split view /
/// slide over) stay full width. The outer frame
/// re-expands to the full page so backgrounds applied
/// after this modifier still span edge to edge.
/// Set on a tiled secondary pane (B30): pages shown in
/// the right-hand pane fill the pane instead of
/// re-centring into a 65% column inside it.
private struct TiledPaneKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var tiledPane: Bool {
        get { self[TiledPaneKey.self] }
        set { self[TiledPaneKey.self] = newValue }
    }
}

private struct PadContentColumn: ViewModifier {
    let background: Color?
    /// 切换城市也铺满 (user 2026-12-18): switch-city
    /// pages fill the width on iPad too, no 65% column.
    var fullBleed: Bool = false
    @Environment(\.tiledPane) private var tiledPane
    @State private var width: CGFloat = DuoLayout.windowWidth
    private var columnWidth: CGFloat {
        if tiledPane || fullBleed { return .infinity }
        // 铺满悬浮: unfolded Duo fills the page; only
        // iPad keeps the centred 65% column.
        guard DuoLayout.isWideColumnLayout(
                contentWidth: width)
        else { return .infinity }
        return width * 0.65
    }
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: columnWidth)
            .frame(maxWidth: .infinity, alignment: .center)
            .duoScreenCentered()
            .background {
                if let background { background }
            }
            .background(GeometryReader { g in
                Color.clear
                    .onAppear { width = g.size.width }
                    .onChange(of: g.size.width) {
                        if abs($0 - width) > 0.5 { width = $0 }
                    }
            })
    }
}

extension View {
    /// Centre this (already width-capped, centre-aligned)
    /// column on the SCREEN axis on an unfolded Duo instead
    /// of the narrowed page axis. No-op elsewhere.
    func duoScreenCentered() -> some View {
        modifier(DuoScreenCentered())
    }

    /// Centred ~65% content column on iPad; unfolded
    /// Duo铺满 full width (see PadContentColumn).
    /// Default background
    /// matches grouped List pages; pass nil where the
    /// page paints its own background after this, or a
    /// colour where it does not.
    func padContentColumn(
        background: Color? = Color(uiColor: .systemGroupedBackground),
        fullBleed: Bool = false
    ) -> some View {
        modifier(PadContentColumn(background: background,
                                  fullBleed: fullBleed))
    }
}


/// Container-width measurement for evenGridItems: the
/// background geometry reader reports the laid-out
/// width without affecting layout (a GeometryReader
/// in a ScrollView body would stretch vertically).
struct GridWidthPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat,
                       nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

extension View {
    func measureGridWidth(
        _ width: Binding<CGFloat>
    ) -> some View {
        background(
            GeometryReader { geo in
                Color.clear.preference(
                    key: GridWidthPreferenceKey.self,
                    value: geo.size.width)
            }
        )
        .onPreferenceChange(GridWidthPreferenceKey.self) {
            if abs($0 - width.wrappedValue) > 0.5 {
                width.wrappedValue = $0
            }
        }
    }
}
