import SwiftUI

// MARK: - Central Go 设计工作室 (native replica, phase 1 + 2)
//
// Native SwiftUI re-implementation of the Central Go design studio
// (centralgo.site/vitool/index.html), built from the site's public
// layout/features only — no site code is used. Phase 1 shipped the
// toolbox entry, the studio home page, and framework pages for the
// three available designers （导向标志 / 墙面标志 / 站名站牌）; the
// four designers the original site has not opened yet （线路通长 /
// 导向工程管理器 / 报站屏幕 / 导向设计台） are shown greyed out,
// exactly as on the original home page. Phase 2 completes the
// editing features (see CGoDesigners.swift / CGoMainSignView.swift /
// CGoWallStaViews.swift) and wires the home page's 最近使用项 to
// locally saved designs. Strings are hard-coded Chinese: the
// original studio UI is Chinese-only.

// MARK: - Designer kinds

enum CGoDesignerKind: String, Hashable, CaseIterable {
    case mainsign   // 导向标志设计器
    case wall       // 墙面标志设计器
    case stasign    // 站名站牌设计器

    var name: String {
        switch self {
        case .mainsign: return "导向标志设计器"
        case .wall: return "墙面标志设计器"
        case .stasign: return "站名站牌设计器"
        }
    }
    var intro: String {
        switch self {
        case .mainsign: return "设计横向排版的主要导向标志"
        case .wall: return "设计安装在墙面的辅助导向标志"
        case .stasign: return "设计站内站名站牌和车站灯箱"
        }
    }
    var glyph: String {
        switch self {
        case .mainsign: return "arrow.right.square.fill"
        case .wall: return "rectangle.portrait.fill"
        case .stasign: return "signpost.right.fill"
        }
    }
    /// Top toolbar items, mirroring the original editors.
    var toolbarItems: [String] {
        switch self {
        case .mainsign: return ["画板尺寸", "配色", "导入车站", "文件", "更多"]
        case .wall: return ["牌体规格", "配色", "导入车站", "文件", "更多"]
        case .stasign: return ["文件", "更多"]
        }
    }
    /// Left material-panel categories (mainsign / wall).
    var materialCategories: [String] {
        switch self {
        case .mainsign:
            return ["经典线路标 / 车头标", "色带线路标 / 色带信息", "方向指示",
                    "车站设施", "字母与其他", "文本与布局", "预置与导入"]
        case .wall:
            return ["方向箭头", "大线路号", "小线路号", "车站设施", "出口信息", "文本框"]
        case .stasign:
            return []
        }
    }
}

// MARK: - Palette (original studio: light grey page, white cards,
// blue #2563eb accent, purple #6353b8 header gradient)

enum CGoPalette {
    static let accent = Color(hex: "#2563eb")
    static let accentSoft = Color(hex: "#378ef0")
    static let purple = Color(hex: "#6353b8")
    static let purpleDeep = Color(hex: "#4b3b8c")
    static let green = Color(hex: "#22c55e")
    static let pageLight = Color(hex: "#f3f5f8")
    static let mutedText = Color(hex: "#64748b")
    static let border = Color(hex: "#e2e8f0")
}

// MARK: - Studio home

struct CGoStudioHomeView: View {
    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var designStore = CGoDesignStore.shared
    @State private var recentFilter = "全部"
    @State private var deleteTarget: CGoDesignDocument?

    private var pageBG: Color { scheme == .dark ? Color.black : CGoPalette.pageLight }
    private var cardBG: Color { scheme == .dark ? Color(hex: "#1c1c1e") : Color.white }

    private var filteredDocs: [CGoDesignDocument] {
        switch recentFilter {
        case "导向标志": return designStore.documents.filter { $0.kind == .mainsign }
        case "墙面标志": return designStore.documents.filter { $0.kind == .wall }
        case "站名站牌": return designStore.documents.filter { $0.kind == .stasign }
        case "全部": return designStore.documents
        default: return []   // 线路通长 / 报站屏幕 / 导向工程：暂无设计器
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                headerBanner
                featureCards
                toolsSection
                recentSection
                footerNote
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .padContentColumn(background: nil)
        .background(pageBG)
        .navigationTitle("Central Go 设计工作室")
        .navigationBarTitleDisplayMode(.inline)
    }

    // Header banner: studio title + welcome line (original home top).
    private var headerBanner: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Central Go 设计工作室")
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(.white)
            Text("Central Go Design Studio")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.white.opacity(0.75))
            Text("欢迎使用 Central Go 设计工作室")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)
                .padding(.top, 8)
            Text("轨道交通导向标志一体化在线设计中心 · 支持自动识别本地设计文件")
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.85))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(
            LinearGradient(colors: [CGoPalette.purple, CGoPalette.purpleDeep],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // v5.0 新功能 card (original home: 智能文件识别）.
    private var featureCards: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("v5.0 新功能")
            featureCard(title: "智能文件识别与 v2 设计规范",
                        body: "直接打开或拖入 CGoVi 文件，或任意受支持的 ZIP / JSON，自动识别所属设计器并一键跳转还原编辑。",
                        glyph: "doc.badge.gearshape.fill")
        }
    }

    private func featureCard(title: String, body: String, glyph: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: glyph)
                .font(.system(size: 20))
                .foregroundColor(CGoPalette.accent)
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.primary)
            Text(body)
                .font(.system(size: 12))
                .foregroundColor(CGoPalette.mutedText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(cardBG)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(CGoPalette.border.opacity(scheme == .dark ? 0.25 : 1), lineWidth: 1))
    }

    // 快速打开设计工具： 3 available designers + 4 not-yet-open.
    private var toolsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("快速打开设计工具")
            Text("选择独立设计器，或点击「新建」按规格参数起步")
                .font(.system(size: 13))
                .foregroundColor(CGoPalette.mutedText)
            VStack(spacing: 10) {
                ForEach(CGoDesignerKind.allCases, id: \.self) { kind in
                    NavigationLink(value: SettingsRoute.cgoDesigner(kind: kind)) {
                        toolCard(name: kind.name, intro: kind.intro, glyph: kind.glyph, enabled: true)
                    }
                    .buttonStyle(.plain)
                }
                toolCard(name: "线路通长设计器", intro: "横向与纵向版本的线路通长标志",
                         glyph: "rectangle.split.3x1.fill", enabled: false)
                toolCard(name: "导向工程管理器", intro: "导向标志工程统一管理台",
                         glyph: "folder.fill", enabled: false)
                toolCard(name: "报站屏幕设计器", intro: "地铁列车车门上方 LCD 报站屏幕设计与模拟运行器",
                         glyph: "tv.fill", enabled: false)
                toolCard(name: "导向设计台", intro: "导向设计桌面",
                         glyph: "sparkles", enabled: false)
            }
        }
    }

    private func toolCard(name: String, intro: String, glyph: String, enabled: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: glyph)
                .font(.system(size: 22))
                .foregroundColor(enabled ? CGoPalette.accent : CGoPalette.mutedText)
                .frame(width: 44, height: 44)
                .background((enabled ? CGoPalette.accent : CGoPalette.mutedText).opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(enabled ? .primary : CGoPalette.mutedText)
                Text(intro)
                    .font(.system(size: 13))
                    .foregroundColor(CGoPalette.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if enabled {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(CGoPalette.mutedText)
            } else {
                Text("暂未开放")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(CGoPalette.mutedText)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(CGoPalette.mutedText.opacity(0.15))
                    .clipShape(Capsule())
            }
        }
        .padding(12)
        .background(cardBG)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(CGoPalette.border.opacity(scheme == .dark ? 0.25 : 1), lineWidth: 1))
        .opacity(enabled ? 1 : 0.65)
    }

    // 最近使用项： locally saved designs (phase 2), filter chips
    // functional; tap opens the designer with the design loaded.
    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                sectionTitle("最近使用项")
                Text("\(designStore.documents.count)")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(CGoPalette.mutedText)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(["全部", "导向标志", "墙面标志", "站名站牌", "线路通长", "报站屏幕", "导向工程"], id: \.self) { tab in
                        Button { recentFilter = tab } label: {
                            Text(tab)
                                .font(.system(size: 13, weight: recentFilter == tab ? .semibold : .regular))
                                .foregroundColor(recentFilter == tab ? .white : CGoPalette.mutedText)
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .background(recentFilter == tab ? CGoPalette.accent : CGoPalette.mutedText.opacity(0.12))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            if filteredDocs.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "tray")
                        .font(.system(size: 28))
                        .foregroundColor(CGoPalette.mutedText)
                    Text("暂无最近使用项")
                        .font(.system(size: 14))
                        .foregroundColor(CGoPalette.mutedText)
                    Text("在设计器中打开或新建的设计文件会显示在这里")
                        .font(.system(size: 12))
                        .foregroundColor(CGoPalette.mutedText)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 22)
                .background(cardBG)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(CGoPalette.border.opacity(scheme == .dark ? 0.25 : 1), lineWidth: 1))
            } else {
                VStack(spacing: 10) {
                    ForEach(filteredDocs) { doc in
                        recentRow(doc)
                    }
                }
            }
        }
        .alert("删除这个设计？", isPresented: Binding(
            get: { deleteTarget != nil },
            set: { if !$0 { deleteTarget = nil } })) {
            Button("取消", role: .cancel) { deleteTarget = nil }
            Button("删除", role: .destructive) {
                if let doc = deleteTarget { designStore.delete(id: doc.id) }
                deleteTarget = nil
            }
        } message: {
            Text(deleteTarget?.name ?? "")
        }
    }

    private func recentRow(_ doc: CGoDesignDocument) -> some View {
        HStack(spacing: 12) {
            NavigationLink(value: SettingsRoute.cgoDesignerDoc(id: doc.id)) {
                HStack(spacing: 12) {
                    Image(systemName: doc.kind?.glyph ?? "doc")
                        .font(.system(size: 20))
                        .foregroundColor(CGoPalette.accent)
                        .frame(width: 42, height: 42)
                        .background(CGoPalette.accent.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(doc.name)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        Text("\(doc.kind?.name ?? "") · \(Self.dateText(doc.updatedDate))")
                            .font(.system(size: 12))
                            .foregroundColor(CGoPalette.mutedText)
                    }
                    Spacer()
                }
            }
            .buttonStyle(.plain)
            Button { deleteTarget = doc } label: {
                Image(systemName: "trash")
                    .font(.system(size: 15))
                    .foregroundColor(.red)
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .background(cardBG)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(CGoPalette.border.opacity(scheme == .dark ? 0.25 : 1), lineWidth: 1))
    }

    private static func dateText(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "M月d日 HH:mm"
        return f.string(from: date)
    }

    private var footerNote: some View {
        Text("集成横向导向标志、墙面辅助导向、站名站牌灯箱、线路通长标志及工程管理于一体的轨道交通视觉设计套件。")
            .font(.system(size: 12))
            .foregroundColor(CGoPalette.mutedText)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 4)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 17, weight: .bold))
            .foregroundColor(.primary)
    }
}

// MARK: - Designer dispatcher (phase 2: real editors)

struct CGoDesignerView: View {
    let kind: CGoDesignerKind
    var documentID: String? = nil

    var body: some View {
        switch kind {
        case .mainsign: CGoMainSignDesignerView(documentID: documentID)
        case .wall: CGoWallDesignerView(documentID: documentID)
        case .stasign: CGoStaSignDesignerView(documentID: documentID)
        }
    }
}

// Grid backdrop for the designer canvas.
struct CGoGridBackground: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Canvas { ctx, size in
            let step: CGFloat = 24
            let line = Color.gray.opacity(scheme == .dark ? 0.22 : 0.16)
            var path = Path()
            var x: CGFloat = 0
            while x <= size.width {
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
                x += step
            }
            var y: CGFloat = 0
            while y <= size.height {
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
                y += step
            }
            ctx.stroke(path, with: .color(line), lineWidth: 1)
        }
        .background(scheme == .dark ? Color(hex: "#101012") : Color(hex: "#eef2f7"))
    }
}
