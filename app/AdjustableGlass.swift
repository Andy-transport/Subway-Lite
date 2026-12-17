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
    private var bag = Set<AnyCancellable>()

    private init() {
        NotificationCenter.default.publisher(for: .glassTintChanged)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.tint = GlassSettings.tint
                self?.enabled = GlassSettings.enabled
            }
            .store(in: &bag)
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
            if #available(iOS 26.0, *), model.enabled {
                if interactive {
                    content.glassEffect(.regular.interactive(), in: shape)
                } else {
                    content.glassEffect(.regular, in: shape)
                }
            } else {
                content.background(.regularMaterial, in: shape)
            }
        }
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
// backgrounds run full-bleed under the floating capsule and
// a centred column already sits on the screen axis. Duo
// unfolded still follows the iPad capped centred column,
// which keeps tappable content clear of the capsule.
enum DuoLayout {
    /// No strip reserved: the sidebar floats over content.
    static let stripWidth: CGFloat = 0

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
    static func isUnfolded(contentWidth: CGFloat) -> Bool {
        guard UIDevice.current.userInterfaceIdiom == .phone,
              contentWidth >= 600 else { return false }
        let win = windowSize
        return min(win.width, win.height) >= 600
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
            || (UIDevice.current.userInterfaceIdiom == .pad
                && contentWidth >= 700)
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
                    .onChange(of: g.size.width) { width = $0 }
            })
    }
}

/// iPad content column (user 2026-12-17 screenshot:
/// 总体按这个宽度优化，页面布局不变): page content sits
/// in a centred column about 65% of the page width on
/// iPad and unfolded Duo, layout inside unchanged.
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
    @Environment(\.tiledPane) private var tiledPane
    @State private var width: CGFloat = DuoLayout.windowWidth
    private var columnWidth: CGFloat {
        if tiledPane { return .infinity }
        guard (width >= 700
                && UIDevice.current.userInterfaceIdiom == .pad)
                || DuoLayout.isUnfolded(contentWidth: width)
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
                    .onChange(of: g.size.width) { width = $0 }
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

    /// Centred ~65% content column on iPad / unfolded
    /// Duo (see PadContentColumn). Default background
    /// matches grouped List pages; pass nil where the
    /// page paints its own background after this, or a
    /// colour where it does not.
    func padContentColumn(
        background: Color? = Color(uiColor: .systemGroupedBackground)
    ) -> some View {
        modifier(PadContentColumn(background: background))
    }
}
