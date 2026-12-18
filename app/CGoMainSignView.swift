import SwiftUI

// MARK: - 导向标志设计器 (native replica, phase 2)
//
// Free-canvas editor mirroring the original mobile editor's layout:
// top tool buttons, dark grid canvas, bottom material drawer with
// category capsules + badge grid, bottom status bar. All editing
// logic is original Swift; line badges render with the app's own
// LineBadgeView from the bundled Beijing data.

// MARK: - Board rendering (shared by canvas + PNG export)

struct CGoMainSignBoardView: View {
    @Binding var state: CGoMainSignState
    @Binding var selectedID: String?
    var interactive: Bool = true
    @State private var dragBase: (id: String, x: Double, y: Double)?

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width / CGFloat(state.boardW)
            ZStack {
                Rectangle()
                    .fill(Color(hex: state.bgHex))
                    .onTapGesture { if interactive { selectedID = nil } }
                ForEach(state.elements) { e in
                    elementView(e, s: s, boardSize: geo.size)
                        .position(x: CGFloat(e.x) * geo.size.width,
                                  y: CGFloat(e.y) * geo.size.height)
                }
            }
        }
    }

    private func elementSize(_ e: CGoElement, s: CGFloat) -> CGSize {
        let sc = CGFloat(e.scale)
        switch e.kind {
        case "badge":
            let h = 84 * s * sc
            return CGSize(width: h * 2.4, height: h)
        case "headsign":
            let h = 110 * s * sc
            return CGSize(width: h * 1.6, height: h)
        case "band", "rect":
            return CGSize(width: CGFloat(e.w) * s * sc, height: CGFloat(e.h) * s * sc)
        case "line":
            return CGSize(width: CGFloat(e.w) * s * sc, height: max(3, 8 * s * sc))
        case "arrow":
            let d = 110 * s * sc
            return CGSize(width: d, height: d)
        case "icon":
            let d = 150 * s * sc
            return CGSize(width: d * 1.4, height: d)
        default: // text
            let fs = CGFloat(e.fontSize) * s * sc
            let chars = max(e.text.count, e.subText.count)
            return CGSize(width: max(140 * s, fs * 0.72 * CGFloat(chars)),
                          height: fs * (e.subText.isEmpty ? 1.3 : 1.9))
        }
    }

    @ViewBuilder
    private func elementView(_ e: CGoElement, s: CGFloat, boardSize: CGSize) -> some View {
        let size = elementSize(e, s: s)
        let sc = CGFloat(e.scale)
        Group {
            switch e.kind {
            case "badge":
                CGoClassicBadgeView(parts: e.badgeParts, colorHex: e.bgHex, textHex: e.textHex,
                                    large: true)
                    .scaleEffect(size.height / 34)
            case "headsign":
                headsignView(e, size: size)
            case "band":
                ZStack {
                    Rectangle().fill(Color(hex: e.bgHex))
                    Text(e.text.isEmpty ? e.lineName : e.text)
                        .font(.system(size: size.height * 0.52, weight: .bold))
                        .foregroundColor(Color(hex: e.textHex))
                        .lineLimit(1)
                }
                .frame(width: size.width, height: size.height)
            case "rect":
                Rectangle().fill(Color(hex: e.bgHex))
                    .frame(width: size.width, height: size.height)
            case "line":
                Rectangle().fill(Color(hex: e.colorHex))
                    .frame(width: size.width, height: size.height)
            case "arrow":
                CGoPictogramView(kind: e.glyph.isEmpty ? "arrowRight" : e.glyph,
                                 color: Color(hex: e.colorHex))
                    .frame(width: 96 * s * sc, height: 96 * s * sc)
            case "icon":
                VStack(spacing: 4 * s) {
                    CGoPictogramView(kind: e.glyph.isEmpty ? "info" : e.glyph,
                                     color: Color(hex: e.colorHex))
                        .frame(width: 72 * s * sc, height: 72 * s * sc)
                    if !e.text.isEmpty {
                        Text(e.text)
                            .font(.system(size: CGFloat(e.fontSize) * 0.5 * s * sc, weight: .semibold))
                            .lineLimit(1)
                    }
                    if !e.subText.isEmpty {
                        Text(e.subText)
                            .font(.system(size: CGFloat(e.fontSize) * 0.32 * s * sc))
                            .lineLimit(1)
                    }
                }
                .foregroundColor(Color(hex: e.colorHex))
            default: // text
                VStack(spacing: 2 * s) {
                    Text(e.text.isEmpty ? "文本" : e.text)
                        .font(.system(size: CGFloat(e.fontSize) * s * sc, weight: .bold))
                        .lineLimit(1)
                    if !e.subText.isEmpty {
                        Text(e.subText)
                            .font(.system(size: CGFloat(e.fontSize) * 0.45 * s * sc))
                            .lineLimit(1)
                    }
                }
                .foregroundColor(Color(hex: e.colorHex))
            }
        }
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle())
        .overlay {
            if interactive && selectedID == e.id {
                Rectangle()
                    .stroke(CGoEditorTheme.accent, lineWidth: 2)
                    .padding(-3)
            }
        }
        .modifier(CGoElementGestures(enabled: interactive,
                                     onTouch: { selectedID = e.id },
                                     onDrag: { t in drag(e, translation: t, boardSize: boardSize) },
                                     onDragEnd: { dragBase = nil }))
    }

    private func headsignView(_ e: CGoElement, size: CGSize) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: size.height * 0.12, style: .continuous)
                .fill(Color(hex: e.bgHex))
            if e.badgeNamed {
                VStack(spacing: 0) {
                    Text(e.badgeLeft)
                        .font(.system(size: size.height * 0.34, weight: .bold))
                    Text(e.badgeBottom)
                        .font(.system(size: size.height * 0.16, weight: .semibold))
                }
                .foregroundColor(Color(hex: e.textHex))
                .lineLimit(1)
            } else {
                HStack(spacing: size.height * 0.08) {
                    Text(e.badgeLeft)
                        .font(.system(size: size.height * 0.62, weight: .bold))
                    VStack(alignment: .leading, spacing: 0) {
                        Text(e.badgeTop)
                            .font(.system(size: size.height * 0.26, weight: .bold))
                        Text(e.badgeBottom)
                            .font(.system(size: size.height * 0.15, weight: .semibold))
                    }
                }
                .foregroundColor(Color(hex: e.textHex))
                .lineLimit(1)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private func drag(_ e: CGoElement, translation: CGSize, boardSize: CGSize) {
        guard let idx = state.elements.firstIndex(where: { $0.id == e.id }) else { return }
        if dragBase?.id != e.id {
            dragBase = (e.id, e.x, e.y)
            selectedID = e.id
        }
        guard let base = dragBase, boardSize.width > 0, boardSize.height > 0 else { return }
        // Gesture translation is in points of the rendered board;
        // element positions are fractions of the board.
        state.elements[idx].x = min(1, max(0, base.x + Double(translation.width / boardSize.width)))
        state.elements[idx].y = min(1, max(0, base.y + Double(translation.height / boardSize.height)))
    }
}

/// Touch-select + drag for canvas elements (disabled for export).
private struct CGoElementGestures: ViewModifier {
    var enabled: Bool
    var onTouch: () -> Void
    var onDrag: (CGSize) -> Void
    var onDragEnd: () -> Void
    func body(content: Content) -> some View {
        if enabled {
            content.highPriorityGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { v in onTouch(); onDrag(v.translation) }
                    .onEnded { _ in onDragEnd() }
            )
        } else {
            content
        }
    }
}

// MARK: - Editor page

struct CGoMainSignDesignerView: View {
    var documentID: String?
    @EnvironmentObject var store: SettingsStore
    @State private var state = CGoMainSignState.sample()
    @State private var docID: String?
    @State private var docName: String = ""
    @State private var engine: TransferEngine?
    @State private var selectedID: String?
    @State private var category = 0
    @State private var zoom: CGFloat = 1
    @State private var showStationPicker = false
    @State private var showSaveAlert = false
    @State private var saveName = ""
    @State private var showSavedToast = false

    private let categories = ["经典线路标", "经典车头标", "色带线路标", "方向指示", "车站设施", "文本与布局", "预置与导入"]
    private let boardPresets: [(String, Double, Double)] = [
        ("横版 1200×320", 1200, 320), ("横版大 1600×400", 1600, 400),
        ("窄横版 1200×240", 1200, 240), ("竖版 360×1080", 360, 1080),
        ("方形 800×800", 800, 800),
    ]

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            canvas
            drawer
            CGoStatusBar(sizeText: "\(Int(state.boardW))×\(Int(state.boardH))",
                         colorText: CGoColors.name(forHex: state.bgHex),
                         zoomText: "\(Int(zoom * 100))%")
        }
        .background(CGoEditorTheme.bg)
        .environment(\.colorScheme, .dark)
        .navigationTitle(docName.isEmpty ? "导向标志设计器" : docName)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            loadDocument()
            CGoEngineLoader.load(lang: store.effectiveLanguage) { engine = $0 }
        }
        .sheet(isPresented: $showStationPicker) {
            CGoStationPickerView(engine: engine) { pick in
                var el = CGoElement(kind: "text", x: 0.5, y: 0.5,
                                    text: pick.station, subText: pick.stationEn, fontSize: 76)
                el.colorHex = "#ffffff"
                addElement(el)
            }
        }
        .alert("保存设计", isPresented: $showSaveAlert) {
            TextField("设计名称", text: $saveName)
            Button("取消", role: .cancel) {}
            Button("保存") { performSave() }
        } message: {
            Text("保存后会出现在工作室主页的「最近使用项」中。")
        }
        .alert("已保存", isPresented: $showSavedToast) {
            Button("好", role: .cancel) {}
        }
    }

    // MARK: Toolbar

    private var toolbar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Menu {
                    ForEach(boardPresets, id: \.0) { p in
                        Button(p.0) { state.boardW = p.1; state.boardH = p.2 }
                    }
                } label: {
                    toolLabel("画板尺寸", glyph: "aspectratio")
                }
                Menu {
                    ForEach(CGoColors.swatches, id: \.hex) { sw in
                        Button(sw.name) { state.bgHex = sw.hex }
                    }
                } label: {
                    toolLabel("配色", glyph: "paintpalette")
                }
                CGoToolButton(title: "导入车站", glyph: "mappin.and.ellipse") { showStationPicker = true }
                Menu {
                    Button("新建") { newDocument() }
                    Button("保存") { requestSave() }
                    Button("导出PNG") { exportPNG() }
                } label: {
                    toolLabel("文件", glyph: "doc")
                }
                Menu {
                    Button("清空画布", role: .destructive) { state.elements = []; selectedID = nil }
                    Button("复制选中") { duplicateSelected() }
                    Button("删除选中", role: .destructive) { deleteSelected() }
                    Button("选中置顶") { moveSelected(toFront: true) }
                    Button("选中置底") { moveSelected(toFront: false) }
                } label: {
                    toolLabel("更多", glyph: "ellipsis.circle")
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
        }
    }

    private func toolLabel(_ title: String, glyph: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: glyph).font(.system(size: 13, weight: .semibold))
            Text(title).font(.system(size: 14, weight: .medium))
        }
        .foregroundColor(CGoEditorTheme.textPrimary)
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(CGoEditorTheme.panel)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(CGoEditorTheme.panelBorder, lineWidth: 1))
    }

    // MARK: Canvas

    private var canvas: some View {
        GeometryReader { geo in
            let fit = min(geo.size.width / CGFloat(state.boardW),
                          geo.size.height / CGFloat(state.boardH))
            let bw = CGFloat(state.boardW) * fit * zoom
            let bh = CGFloat(state.boardH) * fit * zoom
            ZStack(alignment: .bottomTrailing) {
                ScrollView([.horizontal, .vertical], showsIndicators: false) {
                    ZStack {
                        CGoGridBackground()
                        CGoMainSignBoardView(state: $state, selectedID: $selectedID, interactive: true)
                            .frame(width: bw, height: bh)
                            .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
                    }
                    .frame(minWidth: geo.size.width, minHeight: geo.size.height)
                }
                HStack(spacing: 6) {
                    zoomButton("minus") { zoom = max(0.25, zoom - 0.25) }
                    Text("\(Int(zoom * 100))%")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(CGoEditorTheme.textPrimary)
                        .frame(width: 44)
                    zoomButton("plus") { zoom = min(3, zoom + 0.25) }
                }
                .padding(8)
            }
        }
        .frame(maxHeight: .infinity)
        .background(CGoEditorTheme.bg)
    }

    private func zoomButton(_ glyph: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: glyph)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(CGoEditorTheme.textPrimary)
                .frame(width: 32, height: 32)
                .background(CGoEditorTheme.panel)
                .clipShape(Circle())
                .overlay(Circle().stroke(CGoEditorTheme.panelBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: Drawer

    private var drawer: some View {
        VStack(spacing: 0) {
            if let sel = selectedElement {
                propertyPanel(sel)
                Rectangle().frame(height: 1).foregroundColor(CGoEditorTheme.panelBorder)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(categories.enumerated()), id: \.offset) { i, cat in
                        Button { category = i } label: {
                            Text(cat)
                                .font(.system(size: 13, weight: category == i ? .semibold : .regular))
                                .foregroundColor(category == i ? .white : CGoEditorTheme.textSecondary)
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .background(category == i ? CGoEditorTheme.accent : CGoEditorTheme.panel)
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(CGoEditorTheme.panelBorder, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 10)
            }
            ScrollView {
                materialContent
                    .padding(.horizontal, 12).padding(.bottom, 12)
            }
        }
        .frame(height: selectedElement == nil ? 300 : 430)
        .background(CGoEditorTheme.panel)
        .overlay(Rectangle().frame(height: 1).foregroundColor(CGoEditorTheme.panelBorder), alignment: .top)
    }

    @ViewBuilder
    private var materialContent: some View {
        switch category {
        case 0: lineGrid(kind: "badge")
        case 1: lineGrid(kind: "headsign")
        case 2: lineGrid(kind: "band")
        case 3: arrowGrid
        case 4: facilityGrid
        case 5: layoutGrid
        default: presetList
        }
    }

    private func lineGrid(kind: String) -> some View {
        Group {
            if let engine = engine {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                    ForEach(engine.ttLineList(), id: \.key) { ln in
                        Button { addLineElement(kind: kind, line: ln, engine: engine) } label: {
                            VStack(spacing: 4) {
                                materialPreview(kind: kind, line: ln, engine: engine)
                                    .frame(height: 34)
                                Text(ln.name)
                                    .font(.system(size: 11))
                                    .foregroundColor(CGoEditorTheme.textSecondary)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(CGoEditorTheme.bg)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(CGoEditorTheme.panelBorder, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                ProgressView().tint(.white).padding(.top, 30)
            }
        }
    }

    @ViewBuilder
    private func materialPreview(kind: String, line: TransferEngine.TtLineInfo, engine: TransferEngine) -> some View {
        let parts = engine.badgeParts(lineKey: line.key, lineName: line.name)
        switch kind {
        case "headsign":
            ZStack {
                RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color(hex: line.color))
                Text(parts.named ? parts.left : parts.left)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(Color(hex: line.text))
                    .lineLimit(1)
            }
            .frame(width: 52, height: 30)
        case "band":
            ZStack {
                Rectangle().fill(Color(hex: line.color))
                Text(line.name)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(Color(hex: line.text))
                    .lineLimit(1)
            }
            .frame(width: 64, height: 22)
        default:
            CGoClassicBadgeView(parts: parts, colorHex: line.color, textHex: line.text)
        }
    }

    private var arrowGrid: some View {
        let glyphs = ["arrowLeft", "arrowRight", "arrowUp", "arrowDown",
                      "arrowUpLeft", "arrowUpRight", "arrowDownLeft", "arrowDownRight",
                      "turnLeft", "turnRight", "uturnLeft", "uturnRight"]
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
            ForEach(glyphs, id: \.self) { g in
                Button {
                    var el = CGoElement(kind: "arrow", glyph: g)
                    el.colorHex = "#ffffff"
                    addElement(el)
                } label: {
                    CGoPictogramView(kind: g, color: CGoEditorTheme.textPrimary)
                        .frame(width: 30, height: 30)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(CGoEditorTheme.bg)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(CGoEditorTheme.panelBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var facilityGrid: some View {
        let items: [(String, String, String)] = [
            ("exit", "出口", "Exit"),
            ("emergencyExit", "紧急出口", "Emergency Exit"),
            ("entranceExit", "出入口", "Entrance / Exit"),
            ("entry", "进站", "Entry"),
            ("transfer", "换乘", "Transfer"),
            ("toilet", "卫生间", "Toilet"),
            ("male", "男卫生间", "Men"),
            ("female", "女卫生间", "Women"),
            ("accessible", "无障碍", "Accessible"),
            ("elevator", "电梯", "Elevator"),
            ("escalator", "扶梯", "Escalator"),
            ("stairs", "楼梯", "Stairs"),
            ("tickets", "售票处", "Tickets"),
            ("info", "问询", "Information"),
            ("service", "客服中心", "Service"),
            ("police", "警务室", "Police"),
            ("storage", "寄存", "Storage"),
        ]
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
            ForEach(items, id: \.1) { it in
                Button {
                    var el = CGoElement(kind: "icon", text: it.1, subText: it.2, fontSize: 56, glyph: it.0)
                    el.colorHex = "#ffffff"
                    addElement(el)
                } label: {
                    VStack(spacing: 4) {
                        CGoPictogramView(kind: it.0, color: CGoEditorTheme.textPrimary)
                            .frame(width: 26, height: 26)
                        Text(it.1).font(.system(size: 12))
                    }
                    .foregroundColor(CGoEditorTheme.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(CGoEditorTheme.bg)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(CGoEditorTheme.panelBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var layoutGrid: some View {
        let items: [(String, String)] = [
            ("textBox", "文本框"), ("divider", "分隔线"),
            ("solidRect", "矩形色块"), ("outlineRect", "描边矩形"),
        ]
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 2), spacing: 8) {
            ForEach(items, id: \.1) { it in
                Button { addLayoutElement(it.1) } label: {
                    HStack(spacing: 8) {
                        CGoPictogramView(kind: it.0, color: CGoEditorTheme.textPrimary)
                            .frame(width: 22, height: 22)
                        Text(it.1).font(.system(size: 13))
                    }
                    .foregroundColor(CGoEditorTheme.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(CGoEditorTheme.bg)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(CGoEditorTheme.panelBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var presetList: some View {
        VStack(spacing: 8) {
            presetRow("换乘导向牌", desc: "箭头 + 换乘文字 + 线路徽章") { applyPreset(0) }
            presetRow("出口导向牌", desc: "出口文字 + 方向箭头") { applyPreset(1) }
            presetRow("进站导向牌", desc: "进站文字 + 线路徽章") { applyPreset(2) }
            presetRow("导入车站", desc: "从车站数据选站加入画布") { showStationPicker = true }
        }
    }

    private func presetRow(_ title: String, desc: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 14, weight: .semibold))
                    Text(desc).font(.system(size: 12)).foregroundColor(CGoEditorTheme.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                    .foregroundColor(CGoEditorTheme.textSecondary)
            }
            .foregroundColor(CGoEditorTheme.textPrimary)
            .padding(12)
            .background(CGoEditorTheme.bg)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(CGoEditorTheme.panelBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: Property panel

    private var selectedElement: CGoElement? {
        guard let id = selectedID else { return nil }
        return state.elements.first { $0.id == id }
    }

    private func binding(for id: String) -> Binding<CGoElement>? {
        guard state.elements.contains(where: { $0.id == id }) else { return nil }
        return Binding(
            get: { state.elements.first { $0.id == id } ?? CGoElement() },
            set: { v in
                if let i = state.elements.firstIndex(where: { $0.id == id }) { state.elements[i] = v }
            })
    }

    @ViewBuilder
    private func propertyPanel(_ sel: CGoElement) -> some View {
        if let b = binding(for: sel.id) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("属性 · \(kindName(sel.kind))")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(CGoEditorTheme.textPrimary)
                    Spacer()
                    panelButton("复制", glyph: "plus.square.on.square") { duplicateSelected() }
                    panelButton("置顶", glyph: "arrow.up.to.line") { moveSelected(toFront: true) }
                    panelButton("置底", glyph: "arrow.down.to.line") { moveSelected(toFront: false) }
                    panelButton("删除", glyph: "trash") { deleteSelected() }
                }
                if sel.kind == "text" || sel.kind == "band" || sel.kind == "icon" {
                    HStack(spacing: 8) {
                        TextField("文字", text: b.text)
                            .textFieldStyle(.roundedBorder)
                        if sel.kind != "band" {
                            TextField("副文字", text: b.subText)
                                .textFieldStyle(.roundedBorder)
                        }
                    }
                }
                if sel.kind == "badge" || sel.kind == "headsign" || sel.kind == "band" {
                    linePickerRow(b)
                }
                HStack(spacing: 12) {
                    sliderRow("缩放", value: b.scale, range: 0.3...3)
                    if sel.kind == "text" || sel.kind == "icon" {
                        sliderRow("字号", value: b.fontSize, range: 24...200)
                    }
                }
                if sel.kind == "band" || sel.kind == "rect" || sel.kind == "line" {
                    HStack(spacing: 12) {
                        sliderRow("宽度", value: b.w, range: 60...1600)
                        if sel.kind != "line" {
                            sliderRow("高度", value: b.h, range: 20...800)
                        }
                    }
                }
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("颜色").font(.system(size: 12)).foregroundColor(CGoEditorTheme.textSecondary)
                        CGoSwatchRow(hex: b.colorHex)
                    }
                    if sel.kind == "badge" || sel.kind == "headsign" || sel.kind == "band" || sel.kind == "rect" {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("背景").font(.system(size: 12)).foregroundColor(CGoEditorTheme.textSecondary)
                            CGoSwatchRow(hex: b.bgHex)
                        }
                    }
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
        }
    }

    private func kindName(_ kind: String) -> String {
        switch kind {
        case "badge": return "线路标"
        case "headsign": return "车头标"
        case "band": return "色带"
        case "arrow": return "方向箭头"
        case "icon": return "设施图标"
        case "rect": return "矩形"
        case "line": return "分隔线"
        default: return "文本"
        }
    }

    private func panelButton(_ title: String, glyph: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Image(systemName: glyph).font(.system(size: 11, weight: .semibold))
                Text(title).font(.system(size: 12))
            }
            .foregroundColor(CGoEditorTheme.textPrimary)
            .padding(.horizontal, 8).padding(.vertical, 5)
            .background(CGoEditorTheme.bg)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(CGoEditorTheme.panelBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func sliderRow(_ title: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        HStack(spacing: 6) {
            Text(title).font(.system(size: 12)).foregroundColor(CGoEditorTheme.textSecondary)
            Slider(value: value, in: range)
            Text("\(Int(value.wrappedValue * (range.upperBound <= 3 ? 100 : 1)))\(range.upperBound <= 3 ? "%" : "")")
                .font(.system(size: 11)).foregroundColor(CGoEditorTheme.textSecondary)
                .frame(width: 40, alignment: .trailing)
        }
    }

    private func linePickerRow(_ b: Binding<CGoElement>) -> some View {
        HStack(spacing: 8) {
            Text("线路").font(.system(size: 12)).foregroundColor(CGoEditorTheme.textSecondary)
            if let engine = engine {
                Menu {
                    ForEach(engine.ttLineList(), id: \.key) { ln in
                        Button(ln.name) {
                            let parts = engine.badgeParts(lineKey: ln.key, lineName: ln.name)
                            b.wrappedValue.lineKey = ln.key
                            b.wrappedValue.lineName = ln.name
                            b.wrappedValue.bgHex = ln.color
                            b.wrappedValue.textHex = ln.text
                            b.wrappedValue.badgeLeft = parts.left
                            b.wrappedValue.badgeTop = parts.top
                            b.wrappedValue.badgeBottom = parts.bottom
                            b.wrappedValue.badgeNamed = parts.named
                            if b.wrappedValue.kind == "band" { b.wrappedValue.text = ln.name }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(b.wrappedValue.lineName.isEmpty ? "选择线路" : b.wrappedValue.lineName)
                            .font(.system(size: 13))
                        Image(systemName: "chevron.up.chevron.down").font(.system(size: 10))
                    }
                    .foregroundColor(CGoEditorTheme.textPrimary)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(CGoEditorTheme.bg)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(CGoEditorTheme.panelBorder, lineWidth: 1))
                }
            } else {
                Text("加载中…").font(.system(size: 12)).foregroundColor(CGoEditorTheme.textSecondary)
            }
        }
    }

    // MARK: Actions

    private func addElement(_ el: CGoElement) {
        var e = el
        let off = Double(state.elements.count % 5) * 0.04
        e.x = min(0.95, max(0.05, e.x + off - 0.08))
        e.y = min(0.95, max(0.05, e.y + off - 0.08))
        state.elements.append(e)
        selectedID = e.id
    }

    private func addLineElement(kind: String, line: TransferEngine.TtLineInfo, engine: TransferEngine) {
        let parts = engine.badgeParts(lineKey: line.key, lineName: line.name)
        var e = CGoElement(kind: kind, bgHex: line.color, textHex: line.text,
                           badgeLeft: parts.left, badgeTop: parts.top, badgeBottom: parts.bottom,
                           badgeNamed: parts.named, lineKey: line.key, lineName: line.name)
        e.colorHex = "#ffffff"
        if kind == "band" { e.text = line.name; e.w = 560; e.h = 72 }
        addElement(e)
    }

    private func addLayoutElement(_ name: String) {
        switch name {
        case "文本框":
            var e = CGoElement(kind: "text", text: "文本", subText: "Text", fontSize: 72)
            e.colorHex = "#ffffff"
            addElement(e)
        case "分隔线":
            var e = CGoElement(kind: "line", w: 600, h: 8)
            e.colorHex = "#ffffff"
            addElement(e)
        case "矩形色块":
            var e = CGoElement(kind: "rect", bgHex: "#2563eb", w: 320, h: 160)
            e.colorHex = "#ffffff"
            addElement(e)
        default:
            var e = CGoElement(kind: "rect", bgHex: "#8e8e93", w: 320, h: 160)
            e.colorHex = "#ffffff"
            addElement(e)
        }
    }

    private func applyPreset(_ which: Int) {
        switch which {
        case 0: // 换乘导向牌
            var s = CGoMainSignState.sample()
            s.bgHex = state.bgHex
            state = s
        case 1: // 出口导向牌
            var arrow = CGoElement(kind: "arrow", x: 0.82, y: 0.5, scale: 1.2, glyph: "arrowUpRight")
            arrow.colorHex = "#ffffff"
            var t = CGoElement(kind: "text", x: 0.34, y: 0.5, text: "出口", subText: "Exit", fontSize: 96)
            t.colorHex = "#ffffff"
            state.elements = [t, arrow]
        default: // 进站导向牌
            var t = CGoElement(kind: "text", x: 0.3, y: 0.5, text: "进站", subText: "Entry", fontSize: 96)
            t.colorHex = "#ffffff"
            var arrow = CGoElement(kind: "arrow", x: 0.58, y: 0.5, scale: 1.2, glyph: "arrowDown")
            arrow.colorHex = "#ffffff"
            var badge = CGoElement(kind: "badge", x: 0.84, y: 0.5, scale: 1.1,
                                   bgHex: "#c23a30", textHex: "#ffffff",
                                   badgeLeft: "1", badgeTop: "号线-八通线",
                                   badgeBottom: "Line 1-Batong Line", badgeNamed: false,
                                   lineKey: "1", lineName: "1号线")
            badge.colorHex = "#ffffff"
            state.elements = [t, arrow, badge]
        }
        selectedID = nil
    }

    private func duplicateSelected() {
        guard let sel = selectedElement else { return }
        var copy = sel
        copy.id = UUID().uuidString
        copy.x = min(0.95, copy.x + 0.05)
        copy.y = min(0.95, copy.y + 0.05)
        state.elements.append(copy)
        selectedID = copy.id
    }

    private func deleteSelected() {
        guard let id = selectedID else { return }
        state.elements.removeAll { $0.id == id }
        selectedID = nil
    }

    private func moveSelected(toFront: Bool) {
        guard let id = selectedID,
              let i = state.elements.firstIndex(where: { $0.id == id }) else { return }
        let el = state.elements.remove(at: i)
        if toFront { state.elements.append(el) } else { state.elements.insert(el, at: 0) }
    }

    private func newDocument() {
        state = CGoMainSignState.sample()
        docID = nil
        docName = ""
        selectedID = nil
        zoom = 1
    }

    private func loadDocument() {
        guard let id = documentID, docID == nil,
              let doc = CGoDesignStore.shared.document(id: id),
              let loaded = CGoDesignStore.decode(CGoMainSignState.self, from: doc.payload) else { return }
        state = loaded
        docID = doc.id
        docName = doc.name
    }

    private func requestSave() {
        if docID != nil {
            performSave()
        } else {
            saveName = docName.isEmpty ? "导向标志 \(Self.dateStamp())" : docName
            showSaveAlert = true
        }
    }

    private func performSave() {
        let name = saveName.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = name.isEmpty ? (docName.isEmpty ? "导向标志 \(Self.dateStamp())" : docName) : name
        let doc = CGoDesignStore.shared.save(id: docID, kind: .mainsign, name: finalName,
                                             payload: CGoDesignStore.encode(state))
        docID = doc.id
        docName = doc.name
        showSavedToast = true
    }

    @MainActor
    private func exportPNG() {
        let view = CGoMainSignBoardView(state: .constant(state), selectedID: .constant(nil), interactive: false)
        let size = CGSize(width: state.boardW, height: state.boardH)
        if let url = CGoExport.renderPNG(view, size: size, scale: 2,
                                         name: docName.isEmpty ? "导向标志" : docName) {
            CGoExport.presentShare(url: url)
        }
    }

    static func dateStamp() -> String {
        let f = DateFormatter()
        f.dateFormat = "M月d日 HH:mm"
        return f.string(from: Date())
    }
}
