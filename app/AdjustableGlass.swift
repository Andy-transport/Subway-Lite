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

// MARK: - 替代 .glassEffect(...) 的修饰器

// S 约束 InsettableShape：backing 的发丝边用 strokeBorder，
// 该 API 只在 InsettableShape 上（普通 Shape 没有，26A61/62
// 编译失败即此）。调用方全是 Capsule/RoundedRectangle。
struct AdjustableGlass<S: InsettableShape>: ViewModifier {
    @ObservedObject private var model = GlassTintModel.shared
    @Environment(\.colorScheme) private var scheme

    let shape: S
    let interactive: Bool
    // 2026-12-06 乘车页动作行四钮（一卡通/附近车站/Apple Pay/
    // 集结点）用户反馈「不太透明」：.regular 玻璃材质本身偏
    // 磨砂，浅色再叠白染色，白底上显得像实色。这两个参数让
    // 单个控件把染色强度打折（tintScale）、并把 .clear 玻璃
    // 的滑杆阈值抬高（clearUntil，滑杆过此值才切 .regular），
    // 仍跟随全局滑杆。默认值 = 原行为，其他控件不受影响。
    var tintScale: CGFloat = 1
    var clearUntil: CGFloat = 0.001
    // 2026-12-13 用户截图：线路页搜索框、乘车页四钮/交换钮/
    // 城市胶囊「有时候不是液态玻璃」白底描边。共同原因：
    // 这些控件都在纯白/纯黑实色页上（不悬浮、底下没有
    // 内容可折射），浅色染色又是白色——滑杆低时 .clear
    // 玻璃在白底上几乎隐形，滑杆高时白染色 alpha 最高
    // 0.65 把玻璃染成实色白，两种极端都只剩一圈描边；
    // 深色同理（灰染色叠黑底）。系统 .glass 按钮之所以
    // 一直看得出玻璃，是系统给它带了中性衬底+高光边+
    // 阴影。backing = 给手搭玻璃补上同样的衬底：中性
    // 灰衬底（玻璃在其上磨砂）+ 发丝描边 + 软阴影，
    // 强制 .regular（不再随滑杆切 .clear），染色强度
    // 封顶 ×0.35 防染成实色；滑杆仍调染色深浅。只给
    // 实色底上的玻璃控件开（搜索框/四钮/交换钮/顶栏
    // 胶囊/提示气泡），悬浮在地图/内容上的玻璃不变。
    var backing: Bool = false

    func body(content: Content) -> some View {
        // 中性磨砂方向（2026-12-04 用户：「推动拉杆是深色
        // 不应该是加透明度的模糊吗？」）：深色模式用中性灰
        // 不是黑，推高更磨砂/更不透明，不变深。backing 时
        // 浅色基色也不用纯白（白染白正是变实色的元凶），
        // 改中性浅灰，染色只加磨砂感不洗掉衬底。
        let base: Color = scheme == .dark
            ? Color(white: 0.5)
            : (backing ? Color(white: 0.92) : .white)
        let scale = backing ? min(tintScale, 0.35) : tintScale
        let color = base.opacity(Double(GlassSettings.maxTintAlpha * model.tint * scale))
        // 0% 时 .clear 全透明；推高切 .regular，用材质本身
        // 的磨砂/不透明度呈现（与 AppDelegate 通用面一致）。
        // backing 时始终 .regular：实色底上 .clear 等于
        // 没玻璃。Glass 类型 iOS 26+ 才有，样式选择必须
        // 留在可用性块内。
        let useClear = !backing && model.tint <= clearUntil
        Group {
            if !model.enabled {
                // Glass off: ordinary material (backing plate
                // below still applies when requested).
                content.background(.regularMaterial, in: shape)
            } else if #available(iOS 26.0, *) {
                if useClear {
                    if interactive {
                        content
                            .glassEffect(.clear.tint(color).interactive(), in: shape)
                            .animation(.smooth(duration: 0.2), value: model.tint)
                    } else {
                        content
                            .glassEffect(.clear.tint(color), in: shape)
                            .animation(.smooth(duration: 0.2), value: model.tint)
                    }
                } else {
                    if interactive {
                        content
                            .glassEffect(.regular.tint(color).interactive(), in: shape)
                            .animation(.smooth(duration: 0.2), value: model.tint)
                    } else {
                        content
                            .glassEffect(.regular.tint(color), in: shape)
                            .animation(.smooth(duration: 0.2), value: model.tint)
                    }
                }
            } else {
                content
                    .background(.ultraThinMaterial, in: shape)
                    .background(color, in: shape)
            }
        }
        .background {
            if backing {
                // 中性衬底 + 软阴影垫在玻璃下（同
                // NativeGlassCardBackground backingOpacity
                // 结构）：secondarySystemGroupedBackground
                // 是系统设置卡片层（浅色白/深色深灰），
                // 在 systemGroupedBackground 灰页底和
                // 纯白/纯黑页上都与页面拉开一档，玻璃
                // 磨砂它，控件形状始终可辨；阴影只挂
                // 衬底形状，不糊文字。
                shape
                    .fill(Color(uiColor: .secondarySystemGroupedBackground)
                        .opacity(scheme == .dark ? 0.75 : 0.85))
                    .shadow(color: Color.black.opacity(scheme == .dark ? 0.35 : 0.08),
                            radius: 8, y: 2)
            }
        }
        .overlay {
            if backing {
                // 发丝高光边：浅色用主色低透明、深色用
                // 白低透明，模拟系统玻璃的边缘高光，
                // 聚焦/滚动/深浅切换都不消失。
                shape.strokeBorder(
                    scheme == .dark ? Color.white.opacity(0.16)
                                    : Color.primary.opacity(0.10),
                    lineWidth: 1)
            }
        }
    }
}

extension View {
    /// 用法：把 .glassEffect(.regular, in: X) 换成 .adjustableGlass(in: X)
    /// tintScale/clearUntil 见 AdjustableGlass 注释，默认原行为。
    func adjustableGlass<S: InsettableShape>(in shape: S, interactive: Bool = false,
                                   tintScale: CGFloat = 1, clearUntil: CGFloat = 0.001,
                                   backing: Bool = false) -> some View {
        modifier(AdjustableGlass(shape: shape, interactive: interactive,
                                 tintScale: tintScale, clearUntil: clearUntil,
                                 backing: backing))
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
