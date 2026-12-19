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

    static func save(_ data: Data, key: String) {
        let name = String(Int(Date().timeIntervalSince1970 * 1000))
            + "-" + UUID().uuidString.prefix(8) + ".jpg"
        try? data.write(to: directory(for: key)
            .appendingPathComponent(name))
    }

    static func delete(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
    }
}

struct PhotoRecordsView: View {
    let title: String
    let recordKey: String
    @State private var files: [URL] = []
    @State private var picked: [PhotosPickerItem] = []
    @State private var viewing: URL?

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
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 110),
                                                 spacing: 8)],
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

/// Right-top 照片记录 entry (train detail / station detail).
struct PhotoRecordsToolbarLink: View {
    let title: String
    let recordKey: String
    var body: some View {
        NavigationLink {
            PhotoRecordsView(title: title, recordKey: recordKey)
        } label: {
            Label("照片记录", systemImage: "photo.on.rectangle")
                .labelStyle(.iconOnly)
        }
        .accessibilityLabel("照片记录")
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
    @MainActor
    static func image<V: View>(_ view: V, width: CGFloat = 900) -> UIImage? {
        let renderer = ImageRenderer(content:
            view.frame(width: width)
                .background(Color.white)
                .environment(\.colorScheme, .light))
        renderer.scale = 2
        return renderer.uiImage
    }

    static func pdfData(from image: UIImage) -> Data {
        let bounds = CGRect(origin: .zero,
                            size: CGSize(width: image.size.width / 2,
                                         height: image.size.height / 2))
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
    @ViewBuilder var exportView: () -> V
    @State private var shareItem: ExportShareItem?
    @State private var status: String = ""

    var body: some View {
        Menu {
            Button {
                guard let img = ExportRenderer.image(exportView())
                else { status = "生成图片失败"; return }
                ExportRenderer.saveToPhotos(img) { ok in
                    status = ok ? "已存入相册" : "存相册失败，请检查相册权限"
                }
            } label: {
                Label("图片模式 · 存相册", systemImage: "photo")
            }
            Button {
                guard let img = ExportRenderer.image(exportView()),
                      let data = img.pngData(),
                      let url = ExportRenderer.tempFile(
                        data: data, name: fileBaseName + ".png")
                else { status = "生成图片失败"; return }
                shareItem = ExportShareItem(url: url)
            } label: {
                Label("图片模式 · 存文件", systemImage: "doc.image")
            }
            Button {
                guard let img = ExportRenderer.image(exportView()),
                      let url = ExportRenderer.tempFile(
                        data: ExportRenderer.pdfData(from: img),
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
