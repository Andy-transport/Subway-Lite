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
// Unfolded Duo reserves a right-hand strip for the system
// sidebar / time / status column. Hosted pages already stop
// 88pt short of the window's right edge (duoTrailingConstant),
// so a column centred in the page sits 44pt left of the
// screen's true centre axis. Duo unfolded follows the iPad
// layout (sidebar + capped centred column); on top of that,
// centred columns get a leading pad equal to the reserved
// strip, which moves their centre onto the screen axis while
// the trailing edge still stops clear of the time/status
// strip (the pad shrinks the available width, never pushes
// content into the strip).
enum DuoLayout {
    /// Right strip reserved for the Duo sidebar/status column;
    /// matches duoTrailingConstant's 88pt reservation.
    static let stripWidth: CGFloat = 88

    /// True when a page of this content width is running on an
    /// unfolded Duo: phone idiom, wide page, and the screen is
    /// wider than the page by roughly the reserved strip.
    /// iPhone landscape (page == screen) and iPad (pad idiom,
    /// page == screen) both return false.
    static func isUnfolded(contentWidth: CGFloat) -> Bool {
        guard UIDevice.current.userInterfaceIdiom == .phone,
              contentWidth >= 700 else { return false }
        let diff = UIScreen.main.bounds.width - contentWidth
        return diff > 40 && diff < 160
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
private struct PadContentColumn: ViewModifier {
    let background: Color?
    @State private var width: CGFloat = UIScreen.main.bounds.width
    private var columnWidth: CGFloat {
        guard width >= 700,
              UIDevice.current.userInterfaceIdiom == .pad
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
