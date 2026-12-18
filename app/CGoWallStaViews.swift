import SwiftUI

// MARK: - 墙面标志 / 站名站牌设计器 (native replica, phase 2)
//
// Form-driven editors with live preview, mirroring the original
// mobile editors: dark grid canvas on top, editing form below,
// bottom status bar. All code is original Swift; line badges use
// the app's LineBadgeView over the bundled Beijing data.

// MARK: - Shared line menu

struct CGoLineMenu: View {
    let engine: TransferEngine?
    var currentName: String
    var onSelect: (TransferEngine.TtLineInfo) -> Void

    var body: some View {
        if let engine = engine {
            Menu {
                ForEach(engine.ttLineList(), id: \.key) { ln in
                    Button(ln.name) { onSelect(ln) }
                }
            } label: {
                HStack(spacing: 5) {
                    Text(currentName.isEmpty ? "选择线路" : currentName).font(.system(size: 13))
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

/// Zoom controls shared by the form editors' previews.
struct CGoZoomControls: View {
    @Binding var zoom: CGFloat
    var body: some View {
        HStack(spacing: 6) {
            button("minus") { zoom = max(0.5, zoom - 0.25) }
            Text("\(Int(zoom * 100))%")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(CGoEditorTheme.textPrimary)
                .frame(width: 44)
            button("plus") { zoom = min(2.5, zoom + 0.25) }
        }
    }
    private func button(_ glyph: String, action: @escaping () -> Void) -> some View {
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
}

// MARK: - Wall board rendering (canvas + export)

struct CGoWallBoardView: View {
    let state: CGoWallState

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width / CGFloat(state.boardW)
            VStack(spacing: 0) {
                // 模块1 箭头区
                VStack(spacing: 14 * s) {
                    CGoPictogramView(kind: arrowKind, color: .white)
                        .frame(width: 120 * s, height: 120 * s)
                    if state.showBadge {
                        CGoClassicBadgeView(parts: state.badgeParts, colorHex: state.lineColorHex,
                                            textHex: state.lineTextHex, large: true)
                            .scaleEffect((64 * s) / 34)
                            .frame(height: 64 * s)
                    }
                }
                .frame(height: geo.size.height * 0.30)
                .frame(maxWidth: .infinity)
                // 模块2 信息区
                VStack(spacing: 8 * s) {
                    Text(state.infoTitle.isEmpty ? "信息" : state.infoTitle)
                        .font(.system(size: CGFloat(state.infoFontSize) * s, weight: .bold))
                        .multilineTextAlignment(.center)
                    if !state.infoSub.isEmpty {
                        Text(state.infoSub)
                            .font(.system(size: CGFloat(state.infoFontSize) * 0.42 * s))
                            .multilineTextAlignment(.center)
                    }
                }
                .foregroundColor(.white)
                .padding(.horizontal, 20 * s)
                .frame(height: geo.size.height * 0.42)
                .frame(maxWidth: .infinity)
                // 模块3 底部色带
                VStack(spacing: 4 * s) {
                    Text(state.bottomText.isEmpty ? "北京地铁" : state.bottomText)
                        .font(.system(size: 44 * s, weight: .bold))
                    if !state.bottomSub.isEmpty {
                        Text(state.bottomSub)
                            .font(.system(size: 20 * s))
                    }
                }
                .foregroundColor(Color(hex: state.lineTextHex))
                .frame(height: geo.size.height * 0.28)
                .frame(maxWidth: .infinity)
                .background(Color(hex: state.effectiveBandHex))
            }
            .background(Color(hex: state.bgHex))
        }
    }

    private var arrowKind: String {
        switch state.arrowDir {
        case "left": return "arrowLeft"
        case "up": return "arrowUp"
        case "down": return "arrowDown"
        default: return "arrowRight"
        }
    }
}

// MARK: - Wall editor page

struct CGoWallDesignerView: View {
    var documentID: String?
    @EnvironmentObject var store: SettingsStore
    @State private var state = CGoWallState()
    @State private var docID: String?
    @State private var docName = ""
    @State private var engine: TransferEngine?
    @State private var module = 0
    @State private var zoom: CGFloat = 1
    @State private var showStationPicker = false
    @State private var showSaveAlert = false
    @State private var saveName = ""
    @State private var showSavedToast = false

    private let sizePresets: [(String, Double, Double)] = [
        ("标准 360×1080", 360, 1080), ("小 300×900", 300, 900),
        ("大 480×1440", 480, 1440), ("矮 360×720", 360, 720),
    ]

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            preview
            formArea
            CGoStatusBar(sizeText: "\(Int(state.boardW))×\(Int(state.boardH))",
                         colorText: CGoColors.name(forHex: state.bgHex),
                         zoomText: "\(Int(zoom * 100))%")
        }
        .background(CGoEditorTheme.bg)
        .environment(\.colorScheme, .dark)
        .navigationTitle(docName.isEmpty ? "墙面标志设计器" : docName)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            loadDocument()
            CGoEngineLoader.load(lang: store.effectiveLanguage) { engine = $0 }
        }
        .sheet(isPresented: $showStationPicker) {
            CGoStationPickerView(engine: engine) { pick in
                state.infoTitle = pick.station
                state.infoSub = pick.stationEn
                applyLine(key: pick.lineKey, name: pick.lineName,
                          color: pick.lineColorHex, text: pick.lineTextHex)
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

    private var toolbar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Menu {
                    ForEach(sizePresets, id: \.0) { p in
                        Button(p.0) { state.boardW = p.1; state.boardH = p.2 }
                    }
                } label: { toolLabel("牌体规格", glyph: "aspectratio") }
                Menu {
                    ForEach(CGoColors.swatches, id: \.hex) { sw in
                        Button(sw.name) { state.bgHex = sw.hex }
                    }
                } label: { toolLabel("配色", glyph: "paintpalette") }
                CGoToolButton(title: "导入车站", glyph: "mappin.and.ellipse") { showStationPicker = true }
                Menu {
                    Button("新建") { newDocument() }
                    Button("保存") { requestSave() }
                    Button("导出PNG") { exportPNG() }
                    Button("恢复示例") { state = CGoWallState() }
                } label: { toolLabel("文件", glyph: "doc") }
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

    private var preview: some View {
        GeometryReader { geo in
            let fit = min(geo.size.width / CGFloat(state.boardW),
                          geo.size.height / CGFloat(state.boardH))
            let bw = CGFloat(state.boardW) * fit * zoom
            let bh = CGFloat(state.boardH) * fit * zoom
            ZStack(alignment: .bottomTrailing) {
                ScrollView([.horizontal, .vertical], showsIndicators: false) {
                    ZStack {
                        CGoGridBackground()
                        CGoWallBoardView(state: state)
                            .frame(width: bw, height: bh)
                            .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
                    }
                    .frame(minWidth: geo.size.width, minHeight: geo.size.height)
                }
                CGoZoomControls(zoom: $zoom).padding(8)
            }
        }
        .frame(maxHeight: .infinity)
    }

    private var formArea: some View {
        VStack(spacing: 0) {
            Picker("", selection: $module) {
                Text("模块1 箭头").tag(0)
                Text("模块2 信息").tag(1)
                Text("模块3 底部").tag(2)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 12).padding(.top, 10)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    switch module {
                    case 0: module1Form
                    case 1: module2Form
                    default: module3Form
                    }
                }
                .padding(14)
            }
        }
        .frame(height: 300)
        .background(CGoEditorTheme.panel)
        .overlay(Rectangle().frame(height: 1).foregroundColor(CGoEditorTheme.panelBorder), alignment: .top)
    }

    private var module1Form: some View {
        VStack(alignment: .leading, spacing: 14) {
            formLabel("箭头方向")
            Picker("", selection: $state.arrowDir) {
                Text("左").tag("left")
                Text("右").tag("right")
                Text("上").tag("up")
                Text("下").tag("down")
            }
            .pickerStyle(.segmented)
            Toggle("显示线路徽章", isOn: $state.showBadge)
                .foregroundColor(CGoEditorTheme.textPrimary)
            HStack(spacing: 8) {
                formLabel("线路")
                CGoLineMenu(engine: engine, currentName: state.lineName) { ln in
                    applyLine(key: ln.key, name: ln.name, color: ln.color, text: ln.text)
                }
            }
        }
    }

    private var module2Form: some View {
        VStack(alignment: .leading, spacing: 14) {
            formLabel("信息文字")
            TextField("主文字", text: $state.infoTitle).textFieldStyle(.roundedBorder)
            TextField("副文字（英文）", text: $state.infoSub).textFieldStyle(.roundedBorder)
            HStack(spacing: 6) {
                formLabel("字号")
                Slider(value: $state.infoFontSize, in: 32...110)
                Text("\(Int(state.infoFontSize))")
                    .font(.system(size: 11)).foregroundColor(CGoEditorTheme.textSecondary)
                    .frame(width: 30, alignment: .trailing)
            }
        }
    }

    private var module3Form: some View {
        VStack(alignment: .leading, spacing: 14) {
            formLabel("底部文字")
            TextField("底部主文字", text: $state.bottomText).textFieldStyle(.roundedBorder)
            TextField("底部副文字（英文）", text: $state.bottomSub).textFieldStyle(.roundedBorder)
            Toggle("色带跟随线路色", isOn: $state.bandFollowLine)
                .foregroundColor(CGoEditorTheme.textPrimary)
            if !state.bandFollowLine {
                formLabel("色带颜色")
                CGoSwatchRow(hex: $state.bandHex)
            }
        }
    }

    private func formLabel(_ text: String) -> some View {
        Text(text).font(.system(size: 13, weight: .medium))
            .foregroundColor(CGoEditorTheme.textSecondary)
    }

    private func applyLine(key: String, name: String, color: String, text: String) {
        state.lineKey = key
        state.lineName = name
        state.lineColorHex = color
        state.lineTextHex = text
        if let engine = engine {
            let parts = engine.badgeParts(lineKey: key, lineName: name)
            state.badgeLeft = parts.left
            state.badgeTop = parts.top
            state.badgeBottom = parts.bottom
            state.badgeNamed = parts.named
        }
    }

    private func newDocument() {
        state = CGoWallState()
        docID = nil
        docName = ""
        zoom = 1
    }

    private func loadDocument() {
        guard let id = documentID, docID == nil,
              let doc = CGoDesignStore.shared.document(id: id),
              let loaded = CGoDesignStore.decode(CGoWallState.self, from: doc.payload) else { return }
        state = loaded
        docID = doc.id
        docName = doc.name
    }

    private func requestSave() {
        if docID != nil {
            performSave()
        } else {
            saveName = docName.isEmpty ? "墙面标志 \(CGoMainSignDesignerView.dateStamp())" : docName
            showSaveAlert = true
        }
    }

    private func performSave() {
        let name = saveName.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = name.isEmpty ? (docName.isEmpty ? "墙面标志 \(CGoMainSignDesignerView.dateStamp())" : docName) : name
        let doc = CGoDesignStore.shared.save(id: docID, kind: .wall, name: finalName,
                                             payload: CGoDesignStore.encode(state))
        docID = doc.id
        docName = doc.name
        showSavedToast = true
    }

    @MainActor
    private func exportPNG() {
        let size = CGSize(width: state.boardW, height: state.boardH)
        if let url = CGoExport.renderPNG(CGoWallBoardView(state: state), size: size, scale: 3,
                                         name: docName.isEmpty ? "墙面标志" : docName) {
            CGoExport.presentShare(url: url)
        }
    }
}

// MARK: - StaSign board rendering (canvas + export)

struct CGoStaSignBoardView: View {
    let state: CGoStaSignState
    static let boardW: Double = 1200
    static let boardH: Double = 520

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width / CGFloat(Self.boardW)
            VStack(spacing: 0) {
                // 本站区：徽章 + 站名
                HStack(alignment: .center, spacing: 28 * s) {
                    CGoClassicBadgeView(parts: state.badgeParts, colorHex: state.lineColorHex,
                                        textHex: state.lineTextHex, large: true)
                        .scaleEffect((92 * s) / 34)
                        .frame(width: 230 * s, height: 92 * s)
                    VStack(alignment: .leading, spacing: 6 * s) {
                        Text(state.cnName.isEmpty ? "站名" : state.cnName)
                            .font(.system(size: 104 * s, weight: .bold))
                            .lineLimit(1)
                        if !state.enName.isEmpty {
                            Text(state.enName)
                                .font(.system(size: 40 * s, weight: .medium))
                                .lineLimit(1)
                        }
                    }
                    Spacer()
                    if state.isTerminus {
                        Text("终点站")
                            .font(.system(size: 40 * s, weight: .bold))
                            .padding(.horizontal, 18 * s).padding(.vertical, 8 * s)
                            .overlay(RoundedRectangle(cornerRadius: 10 * s, style: .continuous).stroke(Color.white, lineWidth: 3 * s))
                    }
                }
                .foregroundColor(.white)
                .padding(.horizontal, 44 * s)
                .frame(height: geo.size.height * 0.46)
                // 线路色带 + 方向
                HStack {
                    Text(state.directionText)
                        .font(.system(size: 40 * s, weight: .semibold))
                        .foregroundColor(Color(hex: state.lineTextHex))
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 44 * s)
                .frame(height: geo.size.height * 0.20)
                .background(Color(hex: state.lineColorHex))
                // 导向区：上一站 / 下一站
                HStack(alignment: .center) {
                    if !state.prevStation.isEmpty {
                        VStack(alignment: .leading, spacing: 4 * s) {
                            Text("上一站：\(state.prevStation)")
                                .font(.system(size: 40 * s, weight: .semibold))
                            if !state.prevEn.isEmpty {
                                Text(state.prevEn).font(.system(size: 26 * s))
                            }
                        }
                    }
                    Spacer()
                    if !state.nextStation.isEmpty {
                        VStack(alignment: .trailing, spacing: 4 * s) {
                            Text("下一站：\(state.nextStation)")
                                .font(.system(size: 40 * s, weight: .semibold))
                            if !state.nextEn.isEmpty {
                                Text(state.nextEn).font(.system(size: 26 * s))
                            }
                        }
                    }
                }
                .foregroundColor(.white)
                .padding(.horizontal, 44 * s)
                .frame(height: geo.size.height * 0.34)
            }
            .background(Color(hex: state.bgHex))
        }
    }
}

// MARK: - StaSign editor page

struct CGoStaSignDesignerView: View {
    var documentID: String?
    @EnvironmentObject var store: SettingsStore
    @State private var state = CGoStaSignState()
    @State private var docID: String?
    @State private var docName = ""
    @State private var engine: TransferEngine?
    @State private var step = 0
    @State private var zoom: CGFloat = 1
    @State private var showStationPicker = false
    @State private var showSaveAlert = false
    @State private var saveName = ""
    @State private var showSavedToast = false

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            preview
            wizard
            CGoStatusBar(sizeText: "\(Int(CGoStaSignBoardView.boardW))×\(Int(CGoStaSignBoardView.boardH))",
                         colorText: CGoColors.name(forHex: state.bgHex),
                         zoomText: "\(Int(zoom * 100))%")
        }
        .background(CGoEditorTheme.bg)
        .environment(\.colorScheme, .dark)
        .navigationTitle(docName.isEmpty ? "站名站牌设计器" : docName)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            loadDocument()
            CGoEngineLoader.load(lang: store.effectiveLanguage) { engine = $0 }
        }
        .sheet(isPresented: $showStationPicker) {
            CGoStationPickerView(engine: engine) { pick in applyPick(pick) }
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

    private var toolbar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Menu {
                    Button("新建") { newDocument() }
                    Button("保存") { requestSave() }
                    Button("导出PNG") { exportPNG() }
                } label: { toolLabel("文件", glyph: "doc") }
                Menu {
                    ForEach(CGoColors.swatches, id: \.hex) { sw in
                        Button("底色 · \(sw.name)") { state.bgHex = sw.hex }
                    }
                } label: { toolLabel("底色", glyph: "paintpalette") }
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

    private var preview: some View {
        GeometryReader { geo in
            let fit = min(geo.size.width / CGFloat(CGoStaSignBoardView.boardW),
                          geo.size.height / CGFloat(CGoStaSignBoardView.boardH))
            let bw = CGFloat(CGoStaSignBoardView.boardW) * fit * zoom
            let bh = CGFloat(CGoStaSignBoardView.boardH) * fit * zoom
            ZStack(alignment: .bottomTrailing) {
                ScrollView([.horizontal, .vertical], showsIndicators: false) {
                    ZStack {
                        CGoGridBackground()
                        CGoStaSignBoardView(state: state)
                            .frame(width: bw, height: bh)
                            .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
                    }
                    .frame(minWidth: geo.size.width, minHeight: geo.size.height)
                }
                CGoZoomControls(zoom: $zoom).padding(8)
            }
        }
        .frame(maxHeight: .infinity)
    }

    private var wizard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                ForEach(["1 起步", "2 本站", "3 导向"], id: \.self) { label in
                    let idx = ["1 起步", "2 本站", "3 导向"].firstIndex(of: label) ?? 0
                    Button { step = idx } label: {
                        Text(label)
                            .font(.system(size: 13, weight: step == idx ? .semibold : .regular))
                            .foregroundColor(step == idx ? .white : CGoEditorTheme.textSecondary)
                            .padding(.horizontal, 14).padding(.vertical, 7)
                            .background(step == idx ? CGoEditorTheme.accent : CGoEditorTheme.bg)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(CGoEditorTheme.panelBorder, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .padding(.horizontal, 12).padding(.top, 10)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    switch step {
                    case 0: stepStart
                    case 1: stepStation
                    default: stepGuide
                    }
                }
                .padding(14)
            }
        }
        .frame(height: 300)
        .background(CGoEditorTheme.panel)
        .overlay(Rectangle().frame(height: 1).foregroundColor(CGoEditorTheme.panelBorder), alignment: .top)
    }

    private var stepStart: some View {
        VStack(alignment: .leading, spacing: 14) {
            formLabel("城市模板")
            HStack {
                Text("北京地铁").foregroundColor(CGoEditorTheme.textPrimary)
                Spacer()
                Text("当前").font(.system(size: 12)).foregroundColor(CGoEditorTheme.textSecondary)
            }
            .padding(12)
            .background(CGoEditorTheme.bg)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(CGoEditorTheme.panelBorder, lineWidth: 1))
            Button { showStationPicker = true } label: {
                HStack(spacing: 8) {
                    Image(systemName: "mappin.and.ellipse")
                    Text("导入车站（自动填本站/上下站/方向）")
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                }
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.white)
                .padding(12)
                .background(CGoEditorTheme.accent)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            Text("选站后自动填入站名、英文名、线路与相邻站，之后可在「本站」「导向」里修改。")
                .font(.system(size: 12)).foregroundColor(CGoEditorTheme.textSecondary)
        }
    }

    private var stepStation: some View {
        VStack(alignment: .leading, spacing: 14) {
            formLabel("中文站名")
            TextField("中文站名", text: $state.cnName).textFieldStyle(.roundedBorder)
            formLabel("英文站名")
            TextField("英文站名", text: $state.enName).textFieldStyle(.roundedBorder)
            HStack(spacing: 8) {
                formLabel("线路")
                CGoLineMenu(engine: engine, currentName: state.lineName) { ln in
                    applyLine(key: ln.key, name: ln.name, color: ln.color, text: ln.text)
                }
            }
            Toggle("终点站", isOn: $state.isTerminus)
                .foregroundColor(CGoEditorTheme.textPrimary)
            formLabel("牌面底色")
            CGoSwatchRow(hex: $state.bgHex)
        }
    }

    private var stepGuide: some View {
        VStack(alignment: .leading, spacing: 14) {
            formLabel("方向文字（色带）")
            TextField("如：开往 环球度假区", text: $state.directionText).textFieldStyle(.roundedBorder)
            formLabel("下一站")
            HStack(spacing: 8) {
                TextField("下一站", text: $state.nextStation).textFieldStyle(.roundedBorder)
                TextField("英文", text: $state.nextEn).textFieldStyle(.roundedBorder)
            }
            formLabel("上一站（可选）")
            HStack(spacing: 8) {
                TextField("上一站", text: $state.prevStation).textFieldStyle(.roundedBorder)
                TextField("英文", text: $state.prevEn).textFieldStyle(.roundedBorder)
            }
        }
    }

    private func formLabel(_ text: String) -> some View {
        Text(text).font(.system(size: 13, weight: .medium))
            .foregroundColor(CGoEditorTheme.textSecondary)
    }

    private func applyPick(_ pick: CGoStationPick) {
        state.cnName = pick.station
        state.enName = pick.stationEn
        state.nextStation = pick.nextStation
        state.nextEn = pick.nextEn
        state.prevStation = pick.prevStation
        state.prevEn = pick.prevEn
        state.isTerminus = pick.isTerminus
        state.directionText = pick.terminusName.isEmpty ? "" : "开往 \(pick.terminusName)"
        applyLine(key: pick.lineKey, name: pick.lineName,
                  color: pick.lineColorHex, text: pick.lineTextHex)
        step = 1
    }

    private func applyLine(key: String, name: String, color: String, text: String) {
        state.lineKey = key
        state.lineName = name
        state.lineColorHex = color
        state.lineTextHex = text
        if let engine = engine {
            let parts = engine.badgeParts(lineKey: key, lineName: name)
            state.badgeLeft = parts.left
            state.badgeTop = parts.top
            state.badgeBottom = parts.bottom
            state.badgeNamed = parts.named
        }
    }

    private func newDocument() {
        state = CGoStaSignState()
        docID = nil
        docName = ""
        zoom = 1
        step = 0
    }

    private func loadDocument() {
        guard let id = documentID, docID == nil,
              let doc = CGoDesignStore.shared.document(id: id),
              let loaded = CGoDesignStore.decode(CGoStaSignState.self, from: doc.payload) else { return }
        state = loaded
        docID = doc.id
        docName = doc.name
    }

    private func requestSave() {
        if docID != nil {
            performSave()
        } else {
            saveName = docName.isEmpty ? "站名站牌 \(CGoMainSignDesignerView.dateStamp())" : docName
            showSaveAlert = true
        }
    }

    private func performSave() {
        let name = saveName.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = name.isEmpty ? (docName.isEmpty ? "站名站牌 \(CGoMainSignDesignerView.dateStamp())" : docName) : name
        let doc = CGoDesignStore.shared.save(id: docID, kind: .stasign, name: finalName,
                                             payload: CGoDesignStore.encode(state))
        docID = doc.id
        docName = doc.name
        showSavedToast = true
    }

    @MainActor
    private func exportPNG() {
        let size = CGSize(width: CGoStaSignBoardView.boardW, height: CGoStaSignBoardView.boardH)
        if let url = CGoExport.renderPNG(CGoStaSignBoardView(state: state), size: size, scale: 2,
                                         name: docName.isEmpty ? "站名站牌" : docName) {
            CGoExport.presentShare(url: url)
        }
    }
}
