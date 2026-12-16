import SwiftUI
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
