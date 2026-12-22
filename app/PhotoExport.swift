import SwiftUI
import Photos
import PhotosUI

// MARK: - 照片记录 (user 2026-12-19)
//
// 车型详情 / 车站详情右上角「照片记录」: pick photos from
// the album, stored locally per key (train model /
// city+station) in Documents, view + delete, never uploaded.

enum PhotoRecordStore {
    static func directory(for key: String) -> URL {
        let docs = FileManager.default.urls(
            for: .documentDirectory, in: .userDomainMask)[0]
        let safe = key.unicodeScalars.map {
            CharacterSet.alphanumerics.contains($0)
                ? Character($0) : "_"
        }
        let dir = docs.appendingPathComponent(
            "PhotoRecords/" + String(safe), isDirectory: true)
        try? FileManager.default.createDirectory(
            at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func files(for key: String) -> [URL] {
        let dir = directory(for: key)
        let items = (try? FileManager.default.contentsOfDirectory(
            at: dir, includingPropertiesForKeys: [.creationDateKey])) ?? []
        return items
            .filter { ["jpg", "jpeg", "png", "heic"]
                .contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    @discardableResult
    static func save(_ data: Data, key: String) -> Bool {
        // 26C30: actually atomic (26C29 comment claimed it,
        // code did not) + verify the file landed with the
        // full byte count before reporting success.
        let name = String(Int(Date().timeIntervalSince1970 * 1000))
            + "-" + UUID().uuidString.prefix(8) + ".jpg"
        let url = directory(for: key).appendingPathComponent(name)
        do {
            try data.write(to: url, options: [.atomic])
            let size = (try? FileManager.default
                .attributesOfItem(atPath: url.path)[.size] as? Int) ?? nil
            return size == data.count
        } catch {
            return false
        }
    }

    static func delete(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
    }

    static func note(for key: String) -> String {
        let url = directory(for: key)
            .appendingPathComponent("note.txt")
        return (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }

    static func saveNote(_ note: String, key: String) {
        let url = directory(for: key)
            .appendingPathComponent("note.txt")
        try? note.write(to: url, atomically: true,
                        encoding: .utf8)
    }

    static let changedNotification =
        Notification.Name("PhotoRecordChanged")
}

struct PhotoRecordsView: View {
    let title: String
    let recordKey: String
    @State private var files: [URL] = []
    @State private var picked: [PhotosPickerItem] = []
    @State private var viewing: URL?
    // C58 Duo P2: photo-grid container width for
    // even-column hinge avoidance (evenGridItems).
    @State private var gridWidth: CGFloat = 0

    var body: some View {
        Group {
            if files.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 44))
                        .foregroundColor(.secondary)
                    Text("还没有照片记录")
                        .font(.headline).foregroundColor(.secondary)
                    Text("从相册选自制/自拍照片，按\(title)保存在本机，不上传。")
                        .font(.footnote).foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: DuoLayout.evenGridItems(
                                  minimum: 110,
                                  width: max(0, gridWidth - 24),
                                  spacing: 8),
                              spacing: 8) {
                        ForEach(files, id: \.path) { url in
                            if let img = UIImage(contentsOfFile: url.path) {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(height: 110)
                                    .clipShape(RoundedRectangle(
                                        cornerRadius: 10,
                                        style: .continuous))
                                    .onTapGesture { viewing = url }
                                    .contextMenu {
                                        Button(role: .destructive) {
                                            PhotoRecordStore.delete(url)
                                            reload()
                                        } label: {
                                            Label("删除", systemImage: "trash")
                                        }
                                    }
                            }
                        }
                    }
                    .padding(12)
                    .measureGridWidth($gridWidth)
                }
            }
        }
        .navigationTitle("照片记录")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                PhotosPicker(selection: $picked,
                             matching: .images) {
                    Label("添加照片", systemImage: "plus")
                }
            }
        }
        // Keep 删除图片/加备注 inside the screen (user
        // 2026-12-19 右侧截断）: full-width column with
        // horizontal padding, buttons trailing inside it.
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 16)
        .padding(.horizontal, 16)
        .onAppear { reload() }
        .onChange(of: picked) { items in
            guard !items.isEmpty else { return }
            Task {
                for item in items {
                    if let data = try? await item.loadTransferable(
                        type: Data.self),
                       let img = UIImage(data: data),
                       let jpg = img.jpegData(compressionQuality: 0.9) {
                        PhotoRecordStore.save(jpg, key: recordKey)
                    }
                }
                picked = []
                reload()
            }
        }
        .sheet(item: Binding(
            get: { viewing.map { PhotoRecordItem(url: $0) } },
            set: { viewing = $0?.url })) { item in
            NavigationView {
                Group {
                    if let img = UIImage(contentsOfFile: item.url.path) {
                        Image(uiImage: img)
                            .resizable().scaledToFit()
                    }
                }
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button(role: .destructive) {
                            PhotoRecordStore.delete(item.url)
                            viewing = nil
                            reload()
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                    }
                }
            }
        }
    }

    private func reload() {
        files = PhotoRecordStore.files(for: recordKey)
    }
}

private struct PhotoRecordItem: Identifiable {
    let url: URL
    var id: String { url.path }
}

/// Detail-top photo record (对标途行 CR450BF, user
/// 2026-12-19): latest photo large at the top, red
/// 删除图片 under it, note below. Train + station alike.
struct PhotoRecordHeader: View {
    let recordKey: String
    @State private var files: [URL] = []
    @State private var note: String = ""
    @State private var noteDraft: String = ""
    @State private var editingNote = false

    @State private var topIndex: Int = 0
    var body: some View {
        Group {
            if !files.isEmpty {
                VStack(alignment: .trailing, spacing: 6) {
                    // 26C31 wallet stack (user: 两张就折叠像
                    // 钱包，上下滑动观看): cards peek below
                    // the top photo; vertical drag cycles.
                    ZStack {
                        ForEach(Array(files.enumerated()), id: \.offset) { i, url in
                            if let img = UIImage(contentsOfFile: url.path) {
                                let rel = (i - topIndex + files.count) % max(files.count, 1)
                                if rel < 3 {
                                    Image(uiImage: img)
                                        .resizable().scaledToFit()
                                        .frame(maxWidth: .infinity)
                                        .clipShape(RoundedRectangle(
                                            cornerRadius: 12, style: .continuous))
                                        .scaleEffect(1 - CGFloat(rel) * 0.04)
                                        .offset(y: CGFloat(rel) * 10)
                                        .opacity(rel == 0 ? 1 : 0.85)
                                        .zIndex(Double(10 - rel))
                                }
                            }
                        }
                    }
                    .padding(.bottom, files.count > 1 ? 20 : 0)
                    .gesture(DragGesture(minimumDistance: 24)
                        .onEnded { v in
                            guard files.count > 1 else { return }
                            if v.translation.height < 0 {
                                topIndex = (topIndex + 1) % files.count
                            } else if v.translation.height > 0 {
                                topIndex = (topIndex - 1 + files.count) % files.count
                            }
                        })
                    if files.count > 1 {
                        Text("\(topIndex + 1)/\(files.count)")
                            .font(.caption2).foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                    Button("删除图片", role: .destructive) {
                        if files.indices.contains(topIndex) {
                            PhotoRecordStore.delete(files[topIndex])
                        }
                        topIndex = 0
                        reload()
                    }
                    .font(.caption)
                    .foregroundColor(.red)
                    .fixedSize()
                    .padding(.trailing, 4)
                    noteBlock
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 4)
            } else if !note.isEmpty || editingNote {
                noteBlock
            }
        }
        .onAppear { reload() }
        .onReceive(NotificationCenter.default.publisher(
            for: PhotoRecordStore.changedNotification)) { _ in
            reload()
        }
    }

    @ViewBuilder private var noteBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            if editingNote {
                TextField("备注", text: $noteDraft, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                HStack {
                    Spacer()
                    Button("取消") { editingNote = false }
                    Button("保存备注") {
                        PhotoRecordStore.saveNote(
                            noteDraft, key: recordKey)
                        note = noteDraft
                        editingNote = false
                    }
                    .fontWeight(.semibold)
                }
                .font(.subheadline)
            } else {
                if !note.isEmpty {
                    Text(note)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity,
                               alignment: .leading)
                }
                Button(note.isEmpty ? "加备注" : "修改备注") {
                    noteDraft = note
                    editingNote = true
                }
                .font(.caption)
                .fixedSize()
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 4)
            }
        }
    }

    private func reload() {
        files = PhotoRecordStore.files(for: recordKey)
        note = PhotoRecordStore.note(for: recordKey)
    }
}

/// Right-top add-photo button (train detail / station
/// detail): picks from the album, saves locally, the
/// header below shows it large. Never uploaded.
struct PhotoRecordsToolbarLink: View {
    let title: String
    let recordKey: String
    @State private var picked: [PhotosPickerItem] = []
    var body: some View {
        PhotosPicker(selection: $picked, matching: .images) {
            Label("添加照片", systemImage: "photo.badge.plus")
                .labelStyle(.iconOnly)
        }
        .accessibilityLabel("添加照片")
        .onChange(of: picked) { items in
            guard !items.isEmpty else { return }
            Task {
                for item in items {
                    if let data = try? await item.loadTransferable(
                        type: Data.self),
                       let img = UIImage(data: data),
                       let jpg = img.jpegData(compressionQuality: 0.9) {
                        PhotoRecordStore.save(jpg, key: recordKey)
                    }
                }
                picked = []
                NotificationCenter.default.post(
                    name: PhotoRecordStore.changedNotification,
                    object: nil)
            }
        }
    }
}

// MARK: - 下载导出 PDF / 图片 (user 2026-12-19)
//
// 时刻表 / 运行图 / 交通函数图像可下载：PDF 模式与图片
// 模式（存相册 / 文件分享），导出图面标注发车口径与
// 仅供参考（由调用方 export view 自带注脚）。

struct ExportShareItem: Identifiable {
    let id = UUID()
    let url: URL
}

enum ExportRenderer {
    /// Raster scale for an export canvas: narrow exports
    /// (timetable / traffic-function, 900pt) render at
    /// 2x; wide exports default to 1x unless the caller
    /// asks for more (running diagram passes 2, C49).
    static func scale(width: CGFloat,
                      requested: CGFloat? = nil) -> CGFloat {
        requested ?? (width > 1500 ? 1 : 2)
    }

    @MainActor
    static func image<V: View>(_ view: V, width: CGFloat = 900,
                               scale requestedScale: CGFloat? = nil)
        -> UIImage? {
        // 26C31: width is the export canvas width; the
        // running-diagram canvas is ~3896pt wide and the
        // old fixed 900pt frame centre-cropped the left
        // station-name column out of the download.
        // C49 (user 2026-12-21 运行图下载清晰度提高）:
        // the wide canvas used to render at scale 1, so
        // its 9-11pt labels landed at 9-11 px and
        // blurred on zoom; the running diagram now
        // requests scale 2 (same layout, twice the
        // pixels per side). Other exports keep their
        // previous scale.
        let renderer = ImageRenderer(content:
            view.frame(width: width)
                .background(Color.white)
                .environment(\.colorScheme, .light))
        renderer.scale = scale(width: width,
                               requested: requestedScale)
        return renderer.uiImage
    }

    static func pdfData(from image: UIImage, scale: CGFloat = 2) -> Data {
        let bounds = CGRect(origin: .zero,
                            size: CGSize(width: image.size.width * 2 / scale,
                                         height: image.size.height * 2 / scale))
        let renderer = UIGraphicsPDFRenderer(bounds: bounds)
        return renderer.pdfData { ctx in
            ctx.beginPage()
            image.draw(in: bounds)
        }
    }

    static func tempFile(data: Data, name: String) -> URL? {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(name)
        do {
            try data.write(to: url)
            return url
        } catch { return nil }
    }

    static func saveToPhotos(_ image: UIImage,
                             done: @escaping (Bool) -> Void) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { done(false) }
                return
            }
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            } completionHandler: { ok, _ in
                DispatchQueue.main.async { done(ok) }
            }
        }
    }
}

/// Download menu: 图片存相册 / 图片分享（文件）/ PDF 分享（文件）.
struct ExportDownloadMenu<V: View>: View {
    let fileBaseName: String
    var exportWidth: CGFloat = 900
    /// Raster scale override (C49 running diagram: 2).
    /// Nil keeps the previous width-based default.
    /// The PDF embeds the same raster, so its scale
    /// follows this value too — page size in points
    /// stays the canvas size, effective DPI doubles.
    var exportScale: CGFloat? = nil
    @ViewBuilder var exportView: () -> V
    @State private var shareItem: ExportShareItem?
    @State private var status: String = ""

    private var resolvedScale: CGFloat {
        ExportRenderer.scale(width: exportWidth,
                             requested: exportScale)
    }

    var body: some View {
        Menu {
            Button {
                guard let img = ExportRenderer.image(
                    exportView(), width: exportWidth,
                    scale: exportScale)
                else { status = "生成图片失败"; return }
                ExportRenderer.saveToPhotos(img) { ok in
                    status = ok ? "已存入相册" : "存相册失败，请检查相册权限"
                }
            } label: {
                Label("图片模式 · 存相册", systemImage: "photo")
            }
            Button {
                guard let img = ExportRenderer.image(
                        exportView(), width: exportWidth,
                        scale: exportScale),
                      let data = img.pngData(),
                      let url = ExportRenderer.tempFile(
                        data: data, name: fileBaseName + ".png")
                else { status = "生成图片失败"; return }
                shareItem = ExportShareItem(url: url)
            } label: {
                Label("图片模式 · 存文件", systemImage: "doc.image")
            }
            Button {
                guard let img = ExportRenderer.image(
                        exportView(), width: exportWidth,
                        scale: exportScale),
                      let url = ExportRenderer.tempFile(
                        data: ExportRenderer.pdfData(
                            from: img, scale: resolvedScale),
                        name: fileBaseName + ".pdf")
                else { status = "生成 PDF 失败"; return }
                shareItem = ExportShareItem(url: url)
            } label: {
                Label("PDF 模式 · 存文件", systemImage: "doc.richtext")
            }
        } label: {
            Label("下载", systemImage: "arrow.down.circle")
                .labelStyle(.iconOnly)
        }
        .accessibilityLabel("下载")
        .sheet(item: $shareItem) { item in
            ExportActivityView(items: [item.url])
        }
        .alert(status, isPresented: Binding(
            get: { !status.isEmpty },
            set: { if !$0 { status = "" } })) {
            Button("好", role: .cancel) { status = "" }
        }
    }
}

struct ExportActivityView: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context)
        -> UIActivityViewController {
        UIActivityViewController(activityItems: items,
                                 applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController,
                                context: Context) {}
}
