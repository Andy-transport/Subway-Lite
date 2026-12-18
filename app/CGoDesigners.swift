import SwiftUI
import UIKit

// MARK: - Central Go 设计工作室 (native replica, phase 2)
//
// Phase 2 completes the editing features of the three designers
// （导向标志 / 墙面标志 / 站名站牌）: real canvas editing, form
// editing with live preview, PNG export, and local persistence
// feeding the home page's 最近使用项 list. All code is written
// from scratch in Swift; only the original studio's public layout
// and feature set are mirrored. Line badges are rendered with the
// app's own LineBadgeView from the bundled Beijing line data — no
// site code or artwork is used. Strings are hard-coded Chinese:
// the original studio UI is Chinese-only.

// MARK: - Saved documents

struct CGoDesignDocument: Codable, Identifiable {
    var id: String
    var kindRaw: String          // CGoDesignerKind.rawValue
    var name: String
    var updatedAt: Double        // timeIntervalSince1970
    var payload: String          // JSON of the kind-specific state

    var kind: CGoDesignerKind? { CGoDesignerKind(rawValue: kindRaw) }
    var updatedDate: Date { Date(timeIntervalSince1970: updatedAt) }
}

final class CGoDesignStore: ObservableObject {
    static let shared = CGoDesignStore()
    @Published private(set) var documents: [CGoDesignDocument] = []
    private let key = "metro-cgo-designs"

    private init() { reload() }

    func reload() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let docs = try? JSONDecoder().decode([CGoDesignDocument].self, from: data) else {
            documents = []
            return
        }
        documents = docs.sorted { $0.updatedAt > $1.updatedAt }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(documents) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    func document(id: String) -> CGoDesignDocument? {
        documents.first { $0.id == id }
    }

    /// Insert or replace; returns the stored document.
    @discardableResult
    func save(id: String?, kind: CGoDesignerKind, name: String, payload: String) -> CGoDesignDocument {
        let doc = CGoDesignDocument(id: id ?? UUID().uuidString,
                                    kindRaw: kind.rawValue,
                                    name: name,
                                    updatedAt: Date().timeIntervalSince1970,
                                    payload: payload)
        if let i = documents.firstIndex(where: { $0.id == doc.id }) {
            documents[i] = doc
        } else {
            documents.insert(doc, at: 0)
        }
        documents.sort { $0.updatedAt > $1.updatedAt }
        persist()
        return doc
    }

    func delete(id: String) {
        documents.removeAll { $0.id == id }
        persist()
    }

    static func encode<T: Encodable>(_ value: T) -> String {
        guard let data = try? JSONEncoder().encode(value) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    static func decode<T: Decodable>(_ type: T.Type, from payload: String) -> T? {
        guard let data = payload.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}

// MARK: - Shared state models

/// One element on the mainsign free canvas. Positions are the
/// element centre as a fraction of the board (0…1), sizes are in
/// board units, so the design survives board-size changes.
struct CGoElement: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var kind: String = "text"        // badge / headsign / band / text / arrow / icon / rect / line
    var x: Double = 0.5
    var y: Double = 0.5
    var scale: Double = 1
    var text: String = ""
    var subText: String = ""
    var colorHex: String = "#ffffff" // foreground
    var bgHex: String = ""           // element background (badge / band / rect)
    var textHex: String = "#ffffff"  // badge text colour
    var fontSize: Double = 72        // board units
    var w: Double = 520              // board units (band / rect / line)
    var h: Double = 72               // board units (band / rect)
    var glyph: String = ""           // pictogram key (arrow / icon, see CGoPictogram)
    // Badge parts snapshot (rendering needs no engine).
    var badgeLeft: String = ""
    var badgeTop: String = ""
    var badgeBottom: String = ""
    var badgeNamed: Bool = false
    var lineKey: String = ""
    var lineName: String = ""

    var badgeParts: BadgeParts {
        BadgeParts(left: badgeLeft, top: badgeTop, bottom: badgeBottom, named: badgeNamed)
    }
}

struct CGoMainSignState: Codable, Equatable {
    var boardW: Double = 1200
    var boardH: Double = 320
    var bgHex: String = "#092f52"
    var elements: [CGoElement] = []

    /// Sample board shown on a fresh canvas.
    static func sample() -> CGoMainSignState {
        var s = CGoMainSignState()
        var arrow = CGoElement(kind: "arrow", x: 0.16, y: 0.5, scale: 1.2, glyph: "arrowRight")
        arrow.colorHex = "#ffffff"
        var title = CGoElement(kind: "text", x: 0.42, y: 0.5, text: "换乘 2号线",
                               subText: "Transfer to Line 2", fontSize: 76)
        title.colorHex = "#ffffff"
        var badge = CGoElement(kind: "badge", x: 0.78, y: 0.5, scale: 1.15,
                               bgHex: "#0057a8", textHex: "#ffffff",
                               badgeLeft: "2", badgeTop: "号线", badgeBottom: "Line 2",
                               badgeNamed: false, lineKey: "2", lineName: "2号线")
        badge.colorHex = "#ffffff"
        s.elements = [arrow, title, badge]
        return s
    }
}

struct CGoWallState: Codable, Equatable {
    var boardW: Double = 360
    var boardH: Double = 1080
    var bgHex: String = "#092f52"
    var arrowDir: String = "right"   // left / right / up / down
    var showBadge: Bool = true
    var lineKey: String = "2"
    var lineName: String = "2号线"
    var lineColorHex: String = "#0057a8"
    var lineTextHex: String = "#ffffff"
    var badgeLeft: String = "2"
    var badgeTop: String = "号线"
    var badgeBottom: String = "Line 2"
    var badgeNamed: Bool = false
    var infoTitle: String = "换乘 2号线"
    var infoSub: String = "Transfer to Line 2"
    var infoFontSize: Double = 64
    var bottomText: String = "北京地铁"
    var bottomSub: String = "Beijing Subway"
    var bandFollowLine: Bool = true
    var bandHex: String = "#0057a8"

    var badgeParts: BadgeParts {
        BadgeParts(left: badgeLeft, top: badgeTop, bottom: badgeBottom, named: badgeNamed)
    }
    var effectiveBandHex: String { bandFollowLine ? lineColorHex : bandHex }
}

struct CGoStaSignState: Codable, Equatable {
    var cnName: String = "苹果园"
    var enName: String = "Pingguoyuan"
    var lineKey: String = "1"
    var lineName: String = "1号线"
    var lineColorHex: String = "#c23a30"
    var lineTextHex: String = "#ffffff"
    var badgeLeft: String = "1"
    var badgeTop: String = "号线-八通线"
    var badgeBottom: String = "Line 1-Batong Line"
    var badgeNamed: Bool = false
    var isTerminus: Bool = false
    var nextStation: String = "古城"
    var nextEn: String = "Gucheng"
    var prevStation: String = ""
    var prevEn: String = ""
    var directionText: String = "开往 环球度假区"
    var bgHex: String = "#092f52"

    var badgeParts: BadgeParts {
        BadgeParts(left: badgeLeft, top: badgeTop, bottom: badgeBottom, named: badgeNamed)
    }
}

// MARK: - Colour helpers

enum CGoColors {
    static let swatches: [(name: String, hex: String)] = [
        ("深蓝", "#092f52"), ("黑", "#000000"), ("白", "#ffffff"),
        ("深灰", "#2c2c2e"), ("灰", "#8e8e93"), ("红", "#c23a30"),
        ("橙", "#e67e22"), ("黄", "#f1c40f"), ("绿", "#1a9e54"),
        ("青", "#009b9b"), ("蓝", "#0057a8"), ("紫", "#6353b8"),
        ("粉", "#d6336c"),
    ]

    static func name(forHex hex: String) -> String {
        swatches.first { $0.hex.lowercased() == hex.lowercased() }?.name ?? "自定义"
    }

    static func hex(from color: Color) -> String {
        let ui = UIColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02x%02x%02x", Int(r * 255), Int(g * 255), Int(b * 255))
    }

    static func binding(_ hex: Binding<String>) -> Binding<Color> {
        Binding(get: { Color(hex: hex.wrappedValue) },
                set: { hex.wrappedValue = CGoColors.hex(from: $0) })
    }
}

/// A row of preset colour swatches plus a system ColorPicker.
struct CGoSwatchRow: View {
    @Binding var hex: String
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(CGoColors.swatches, id: \.hex) { sw in
                    Button { hex = sw.hex } label: {
                        Circle()
                            .fill(Color(hex: sw.hex))
                            .frame(width: 30, height: 30)
                            .overlay(Circle().stroke(Color.primary.opacity(0.25), lineWidth: 1))
                            .overlay {
                                if hex.lowercased() == sw.hex.lowercased() {
                                    Circle().stroke(Color.primary, lineWidth: 2).padding(-3)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
                ColorPicker("", selection: CGoColors.binding($hex), supportsOpacity: false)
                    .labelsHidden()
                    .frame(width: 34, height: 30)
            }
            .padding(.vertical, 2)
        }
    }
}

/// Studio-only classic line badge: the original studio's
/// 经典线路标 plates carry a white frame (user screenshot
/// 2026-12-04), unlike the app's borderless LineBadgeView.
/// Same badge underneath; the frame is an overlay stroke at
/// ~1/16 of the badge height, drawn in badge-local points so
/// it scales with the studio's scaleEffect rendering. Used by
/// the material drawer and the three boards only — the app's
/// LineBadgeView stays borderless everywhere else.
struct CGoClassicBadgeView: View {
    let parts: BadgeParts
    let colorHex: String
    let textHex: String
    var large: Bool = false

    var body: some View {
        LineBadgeView(parts: parts, colorHex: colorHex, textHex: textHex,
                      large: large, lockedRing: false)
            .overlay {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .strokeBorder(Color.white, lineWidth: large ? 2 : 1.6)
            }
    }
}

// MARK: - Engine loading (Beijing data drives the studio)

/// Loads the bundled Beijing transfer data once and hands back a
/// TransferEngine for line / station lookups.
struct CGoEngineLoader {
    static func load(lang: SettingsLanguage, completion: @escaping (TransferEngine?) -> Void) {
        NativeCityDataCache.shared.load("bj") { data in
            guard let data = data else { completion(nil); return }
            completion(TransferEngine(data: data, lang: lang))
        }
    }
}

// MARK: - Station picker (导入车站）

struct CGoStationPick {
    var lineKey: String
    var lineName: String
    var lineColorHex: String
    var lineTextHex: String
    var station: String
    var stationEn: String
    var prevStation: String
    var prevEn: String
    var nextStation: String
    var nextEn: String
    var isTerminus: Bool
    var terminusName: String
}

/// Line → station two-step picker over the bundled Beijing data.
struct CGoStationPickerView: View {
    let engine: TransferEngine?
    var onPick: (CGoStationPick) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var lineKey: String?

    var body: some View {
        NavigationStack {
            Group {
                if let engine = engine {
                    if let key = lineKey, let line = engine.data.lines[key] {
                        List(line.stations, id: \.self) { st in
                            Button { pick(engine: engine, line: line, station: st) } label: {
                                HStack {
                                    Text(st).foregroundColor(.primary)
                                    Spacer()
                                    if let en = engine.data.stationByName[st]?.en, !en.isEmpty {
                                        Text(en).font(.system(size: 12)).foregroundColor(.secondary)
                                    }
                                }
                            }
                        }
                        .navigationTitle(line.name)
                    } else {
                        List(engine.ttLineList(), id: \.key) { ln in
                            Button { lineKey = ln.key } label: {
                                HStack(spacing: 10) {
                                    LineBadgeView(parts: engine.badgeParts(lineKey: ln.key, lineName: ln.name),
                                                  colorHex: ln.color, textHex: ln.text, lockedRing: false)
                                    Text(ln.name).foregroundColor(.primary)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        .navigationTitle("选择线路")
                    }
                } else {
                    VStack(spacing: 10) {
                        ProgressView()
                        Text("车站数据加载中…").font(.system(size: 13)).foregroundColor(.secondary)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                if lineKey != nil {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("线路") { lineKey = nil }
                    }
                }
            }
        }
    }

    private func pick(engine: TransferEngine, line: TransferLine, station: String) {
        let idx = line.stations.firstIndex(of: station) ?? 0
        func en(_ name: String) -> String {
            engine.data.stationByName[name]?.en ?? ""
        }
        let prev = idx > 0 ? line.stations[idx - 1] : ""
        let next = idx + 1 < line.stations.count ? line.stations[idx + 1] : ""
        let isTerm = idx == 0 || idx == line.stations.count - 1
        // Direction terminus: heading toward the far end.
        let terminus = idx <= line.stations.count / 2 ? (line.stations.last ?? "") : (line.stations.first ?? "")
        onPick(CGoStationPick(lineKey: line.key, lineName: line.name,
                              lineColorHex: line.color,
                              lineTextHex: engine.lineTextColor(line.color, line.key),
                              station: station, stationEn: en(station),
                              prevStation: prev, prevEn: en(prev),
                              nextStation: next, nextEn: en(next),
                              isTerminus: isTerm, terminusName: terminus))
        dismiss()
    }
}

// MARK: - PNG export

enum CGoExport {
    /// Render a board view to a PNG file in the temp directory.
    @MainActor
    static func renderPNG<V: View>(_ view: V, size: CGSize, scale: CGFloat = 2, name: String) -> URL? {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        renderer.scale = scale
        renderer.proposedSize = ProposedViewSize(size)
        guard let image = renderer.uiImage, let data = image.pngData() else { return nil }
        let safe = name.components(separatedBy: CharacterSet(charactersIn: "/\\:")).joined(separator: "-")
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent((safe.isEmpty ? "CentralGo" : safe) + ".png")
        do {
            try data.write(to: url)
            return url
        } catch {
            return nil
        }
    }

    /// Present the system share sheet for an exported file
    /// (same presentation pattern as the toolbox export).
    static func presentShare(url: URL) {
        DispatchQueue.main.async {
            guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
                  let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else { return }
            var top = root
            while let presented = top.presentedViewController { top = presented }
            // Image exports share as UIImage so the sheet offers
            // "Save Image" (a bare file URL never does); the file
            // name rides along as the subject. Other files share
            // as files, unchanged.
            let ext = url.pathExtension.lowercased()
            let items: [Any]
            if ["png", "jpg", "jpeg"].contains(ext),
               let image = UIImage(contentsOfFile: url.path) {
                items = [image]
            } else {
                items = [url]
            }
            let avc = UIActivityViewController(activityItems: items, applicationActivities: nil)
            avc.setValue(url.lastPathComponent, forKey: "subject")
            if let pop = avc.popoverPresentationController {
                pop.sourceView = top.view
                pop.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.midY, width: 0, height: 0)
                pop.permittedArrowDirections = []
            }
            top.present(avc, animated: true)
        }
    }
}

// MARK: - Shared editor chrome

/// Dark editor backdrop used by the three designers (the original
/// mobile editors are dark regardless of system appearance).
enum CGoEditorTheme {
    static let bg = Color(hex: "#101012")
    static let panel = Color(hex: "#1c1c1e")
    static let panelBorder = Color.white.opacity(0.12)
    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.55)
    static let accent = Color(hex: "#2563eb")
}

/// Bottom status bar: 当前：游客 / 尺寸 / 配色 / 缩放.
struct CGoStatusBar: View {
    var sizeText: String
    var colorText: String
    var zoomText: String
    var body: some View {
        HStack(spacing: 14) {
            item("person.crop.circle", "当前：游客")
            item("aspectratio", sizeText)
            item("paintpalette", colorText)
            Spacer()
            item("magnifyingglass", zoomText)
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(CGoEditorTheme.panel)
        .overlay(Rectangle().frame(height: 1).foregroundColor(CGoEditorTheme.panelBorder), alignment: .top)
    }
    private func item(_ glyph: String, _ text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: glyph).font(.system(size: 12))
            Text(text).font(.system(size: 12))
        }
        .foregroundColor(CGoEditorTheme.textSecondary)
    }
}

/// One top-toolbar button (capsule, dark editor style).
struct CGoToolButton: View {
    var title: String
    var glyph: String? = nil
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let glyph = glyph {
                    Image(systemName: glyph).font(.system(size: 13, weight: .semibold))
                }
                Text(title).font(.system(size: 14, weight: .medium))
            }
            .foregroundColor(CGoEditorTheme.textPrimary)
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(CGoEditorTheme.panel)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(CGoEditorTheme.panelBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
