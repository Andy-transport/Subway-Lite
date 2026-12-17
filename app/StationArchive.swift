import UIKit
import SwiftUI
import PDFKit

// MARK: - 车站档案 (station archive, user 2026-12-17)
//
// Station documents (e.g. 北京地铁3号线换乘站完整段施工图纸）
// are NOT bundled in the IPA. They live in the repo under
// web/station-archive/ on native-26h and are downloaded on
// demand via jsDelivr (primary) / alternate jsDelivr hosts /
// GitHub raw (backup, RemoteData.urls), then cached under
// Caches/StationArchive/. Updating a document = replacing its
// .b64 + bumping manifest.json (version/sha256/size/station
// pages); the app re-reads the manifest every time a station
// page with an archive entry appears and re-downloads when
// the sha256 changes — no app update needed （动态调整）.
//
// Documents ship as base64 text (.b64, like card faces)
// because the push channel cannot carry binaries; the decoded
// PDF is verified against the manifest sha256 before caching.
//
// The seed index below only decides whether the entry shows
// before the first successful manifest fetch; once a manifest
// has been fetched it is authoritative (cached on disk), so
// removing a doc/station from the manifest removes the entry.

struct StationArchiveDoc: Codable, Identifiable {
    let id: String
    let city: String
    let title: String
    let path: String
    /// Optional split of the .b64 into ordered part files
    /// (push channel caps a batch at ~1.8 MB, so a large doc
    /// ships as parts the app concatenates before decoding).
    /// Absent/nil = single file at `path`.
    let parts: [String]?
    let format: String
    let sha256: String
    let size: Int
    let pages: Int
    /// Station name -> 1-based PDF page.
    let stations: [String: Int]
}

struct StationArchiveManifest: Codable {
    let version: Int
    let updated: String
    let docs: [StationArchiveDoc]
}

enum StationArchiveStore {
    static let manifestPath = "web/station-archive/manifest.json"
    /// Same ref as card faces: native-26h carries web/ data
    /// files that must not enter the bundle.
    static let ref = RemoteData.cardFaceRef

    /// Pre-manifest seed (entry visibility only, no document
    /// bytes): Beijing Line 3 transfer-station drawings.
    static let seed = StationArchiveManifest(
        version: 1, updated: "2026-12-17",
        docs: [StationArchiveDoc(
            id: "bj-line3-transfer", city: "bj",
            title: "北京地铁3号线换乘站完整段施工图纸",
            path: "web/station-archive/bj-line3-transfer.b64",
            parts: ["web/station-archive/bj-line3-transfer.part1.b64",
                    "web/station-archive/bj-line3-transfer.part2.b64",
                    "web/station-archive/bj-line3-transfer.part3.b64",
                    "web/station-archive/bj-line3-transfer.part4.b64"],
            format: "pdf-b64",
            sha256: "13ff70bc633099b4e09b6bf9539c9adce9707ae97fd38beaee225696bbdec458",
            size: 4516746, pages: 16,
            stations: ["田村": 3, "西钓鱼台": 4, "白堆子": 5,
                       "甘家口": 6, "阜成门": 7, "平安里": 8,
                       "南锣鼓巷": 9, "张自忠路": 10, "东四十条": 11,
                       "工人体育场": 12, "团结湖": 13, "朝阳公园": 14,
                       "朝阳站": 15, "东坝北": 16])])

    private static func cacheDir() -> URL? {
        guard let caches = FileManager.default.urls(
            for: .cachesDirectory, in: .userDomainMask).first
        else { return nil }
        let dir = caches.appendingPathComponent("StationArchive",
                                               isDirectory: true)
        try? FileManager.default.createDirectory(
            at: dir, withIntermediateDirectories: true)
        return dir
    }

    private static func manifestCacheURL() -> URL? {
        cacheDir()?.appendingPathComponent("manifest.json")
    }

    /// Last successfully fetched manifest, else the seed.
    static func currentManifest() -> StationArchiveManifest {
        if let url = manifestCacheURL(),
           let data = try? Data(contentsOf: url),
           let m = try? JSONDecoder().decode(
               StationArchiveManifest.self, from: data) {
            return m
        }
        return seed
    }

    /// Docs covering this station (entry visibility).
    static func docs(city: String, station: String)
        -> [(doc: StationArchiveDoc, page: Int)] {
        currentManifest().docs.compactMap { doc in
            guard doc.city == city, let page = doc.stations[station]
            else { return nil }
            return (doc, page)
        }
    }

    /// Re-read the manifest from the cloud (force-refresh so a
    /// just-pushed update is picked up despite jsDelivr branch
    /// caching). Failure keeps the cached/seed manifest.
    static func refreshManifest() async {
        for url in RemoteData.urls(path: manifestPath, ref: ref,
                                   forceRefresh: true) {
            var req = URLRequest(url: url)
            req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            req.timeoutInterval = 15
            req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
            guard let (data, response) = try? await URLSession.shared.data(for: req),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  (try? JSONDecoder().decode(
                      StationArchiveManifest.self, from: data)) != nil
            else { continue }
            if let dest = manifestCacheURL() {
                try? data.write(to: dest, options: .atomic)
            }
            return
        }
    }

    private static func pdfURL(_ doc: StationArchiveDoc) -> URL? {
        cacheDir()?.appendingPathComponent(doc.id + ".pdf")
    }

    /// Cached PDF only when its sha256 still matches the
    /// manifest (a cloud update invalidates the old copy).
    static func cachedPDF(_ doc: StationArchiveDoc) -> URL? {
        guard let url = pdfURL(doc),
              let data = try? Data(contentsOf: url),
              data.count == doc.size,
              RemoteData.sha256Hex(data) == doc.sha256.lowercased()
        else { return nil }
        return url
    }

    /// Cache first, then download .b64 -> decode -> sha256
    /// verify -> cache. Nil on every failure path.
    static func pdf(_ doc: StationArchiveDoc,
                    progress: @escaping (DownloadProgressState) -> Void)
        async -> URL? {
        if let url = cachedPDF(doc) { return url }
        // Single file, or ordered parts concatenated (split
        // docs: each part tries the same host fallbacks).
        let paths = (doc.parts?.isEmpty == false) ? doc.parts! : [doc.path]
        var text = ""
        for path in paths {
            var partText: String?
            for url in RemoteData.urls(path: path, ref: ref,
                                       forceRefresh: true) {
                var req = URLRequest(url: url)
                req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
                req.timeoutInterval = 60
                req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
                guard let (data, response) = try? await ProgressDownloader.data(
                          for: req, progress: progress),
                      (response as? HTTPURLResponse)?.statusCode == 200,
                      let s = String(data: data, encoding: .utf8)
                else { continue }
                partText = s
                break
            }
            guard let partText else { return nil }
            text += partText
        }
        guard let pdf = Data(base64Encoded: text.trimmingCharacters(
                  in: .whitespacesAndNewlines),
                  options: .ignoreUnknownCharacters),
              pdf.count == doc.size,
              RemoteData.sha256Hex(pdf) == doc.sha256.lowercased(),
              pdf.starts(with: [0x25, 0x50, 0x44, 0x46]) // %PDF
        else { return nil }
        guard let dest = pdfURL(doc) else { return nil }
        do {
            try pdf.write(to: dest, options: .atomic)
            return dest
        } catch { return nil }
    }
}

// MARK: - Entry row (station detail)

/// 「车站档案」 row on the station detail page; renders only
/// when a doc covers this station. Icon is the user's
/// folder+gear tile (SetIconArchive, cut out from their
/// image, same tile style as the settings icons).
struct StationArchiveSection: View {
    let city: String
    let station: String
    let translate: (String, [String: String]) -> String
    @State private var manifestTick = 0

    var body: some View {
        let entries = StationArchiveStore.docs(city: city, station: station)
        if !entries.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    if let img = UIImage(named: "SetIconArchive") {
                        Image(uiImage: img).resizable().scaledToFit()
                            .frame(width: 28, height: 28)
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                    }
                    Text(translate("archive.title", [:]))
                        .font(.headline)
                }
                ForEach(entries, id: \.doc.id) { entry in
                    NavigationLink {
                        StationArchiveViewer(doc: entry.doc,
                                             page: entry.page,
                                             translate: translate)
                    } label: {
                        HStack(spacing: 8) {
                            Text(entry.doc.title)
                                .font(.subheadline)
                                .foregroundColor(.primary)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color.secondary.opacity(0.12),
                                    in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .task {
                // 动态调整: re-read the cloud manifest so doc
                // updates/removals land without an app update.
                await StationArchiveStore.refreshManifest()
                manifestTick += 1
            }
            .id(manifestTick)
        }
    }
}

// MARK: - Archive file list (Settings -> General)

/// 「车站档案」 in 通用 (user 2026-12-17: 不应该在通用吗；
/// then: 做成可下载文件列表，下载 PDF 存文件): every cloud
/// doc as a downloadable FILE row — tap 下载, the PDF is
/// fetched (jsDelivr parts, sha256-verified, cached) and
/// offered through the system share sheet as a file URL
/// named after the doc title, so 存储到文件 saves
/// 「北京地铁3号线换乘站完整段施工图纸.pdf」. Tapping the
/// title still opens the in-app viewer. The manifest is
/// force-refreshed on appear （动态调整）, so cloud
/// additions/removals land without an app update.
struct StationArchiveListView: View {
    @EnvironmentObject var store: SettingsStore
    @State private var manifestTick = 0
    @State private var downloadingID: String?
    @State private var progressText = ""
    @State private var shareURL: URL?
    @State private var failed = false

    var body: some View {
        let docs = StationArchiveStore.currentManifest().docs
        List {
            Section {
                if docs.isEmpty {
                    Text(store.t("archive.empty"))
                        .foregroundColor(.secondary)
                }
                ForEach(docs) { doc in
                    HStack(spacing: 12) {
                        if let img = UIImage(named: "SetIconArchive") {
                            Image(uiImage: img).resizable().scaledToFit()
                                .frame(width: 28, height: 28)
                                .clipShape(RoundedRectangle(cornerRadius: 7))
                        }
                        NavigationLink {
                            StationArchiveViewer(
                                doc: doc, page: 1,
                                translate: { key, _ in store.t(key) })
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(doc.title)
                                    .foregroundColor(.primary)
                                    .multilineTextAlignment(.leading)
                                Text(SettingsData.cityName(
                                        doc.city, lang: store.effectiveLanguage)
                                     + " · PDF · "
                                     + String(format: "%.1f MB",
                                              Double(doc.size) / 1_000_000))
                                    .font(.footnote)
                                    .foregroundColor(.secondary)
                            }
                        }
                        Spacer(minLength: 8)
                        downloadButton(doc)
                    }
                }
            } footer: {
                Text(store.t("archive.listDesc"))
            }
        }
        .navigationTitle(store.t("archive.title"))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await StationArchiveStore.refreshManifest()
            manifestTick += 1
        }
        .id(manifestTick)
        .sheet(item: Binding(
            get: { shareURL.map { ArchiveShareItem(url: $0) } },
            set: { shareURL = $0?.url })) { item in
            ArchiveActivityView(url: item.url)
        }
        .alert(store.t("archive.failed"), isPresented: $failed) {
            Button(store.t("map.confirm"), role: .cancel) {}
        }
    }

    @ViewBuilder
    private func downloadButton(_ doc: StationArchiveDoc) -> some View {
        let busy = downloadingID == doc.id
        Button(busy
               ? (progressText.isEmpty
                  ? store.t("archive.downloading") : progressText)
               : store.t("map.download")) {
            Task { await download(doc) }
        }
        .font(.subheadline)
        .buttonStyle(.borderless)
        .disabled(downloadingID != nil)
        .fixedSize()
    }

    private func download(_ doc: StationArchiveDoc) async {
        downloadingID = doc.id
        progressText = ""
        defer { downloadingID = nil }
        // Refresh first so a cloud update (new sha256)
        // replaces the cache instead of saving the old copy.
        await StationArchiveStore.refreshManifest()
        let fresh = StationArchiveStore.currentManifest().docs
            .first { $0.id == doc.id } ?? doc
        guard let cached = await StationArchiveStore.pdf(fresh, progress: { p in
            DispatchQueue.main.async { progressText = p.text }
        }) else {
            failed = true
            return
        }
        // Share a copy named after the title (the cache file
        // is named by doc id); file URL so 存储到文件
        // appears and the filename is kept.
        let safe = fresh.title.components(
            separatedBy: CharacterSet(charactersIn: "/\\:"))
            .joined(separator: "-")
        let dest = FileManager.default.temporaryDirectory
            .appendingPathComponent((safe.isEmpty ? fresh.id : safe) + ".pdf")
        do {
            if FileManager.default.fileExists(atPath: dest.path) {
                try FileManager.default.removeItem(at: dest)
            }
            try FileManager.default.copyItem(at: cached, to: dest)
            shareURL = dest
        } catch {
            failed = true
        }
    }
}

private struct ArchiveShareItem: Identifiable {
    let url: URL
    var id: String { url.path }
}

/// System share sheet with the PDF file URL （存储到文件）.
private struct ArchiveActivityView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let vc = UIActivityViewController(activityItems: [url],
                                          applicationActivities: nil)
        vc.setValue(url.lastPathComponent, forKey: "subject")
        return vc
    }

    func updateUIViewController(_ vc: UIActivityViewController,
                                context: Context) {
        // iPad / Duo popover anchor.
        if let pop = vc.popoverPresentationController,
           pop.sourceView == nil {
            pop.sourceView = vc.view
            pop.sourceRect = CGRect(x: vc.view.bounds.midX,
                                    y: vc.view.bounds.midY,
                                    width: 0, height: 0)
            pop.permittedArrowDirections = []
        }
    }
}

// MARK: - Viewer

struct StationArchiveViewer: View {
    let doc: StationArchiveDoc
    let page: Int
    let translate: (String, [String: String]) -> String
    @State private var fileURL: URL?
    @State private var progress: DownloadProgressState?
    @State private var failed = false

    var body: some View {
        Group {
            if let fileURL {
                ArchivePDFView(url: fileURL, page: page)
                    .ignoresSafeArea(edges: .bottom)
            } else if failed {
                VStack(spacing: 12) {
                    Text(translate("archive.failed", [:]))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    Button(translate("archive.retry", [:])) {
                        failed = false
                        Task { await load() }
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(24)
            } else {
                VStack(spacing: 12) {
                    ProgressView()
                    Text(translate("archive.downloading", [:])
                         + (progress.map { " " + $0.text } ?? ""))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(24)
            }
        }
        .navigationTitle(doc.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func load() async {
        // Refresh first so an updated cloud doc (new sha256)
        // replaces the cache instead of serving the old copy.
        await StationArchiveStore.refreshManifest()
        let fresh = StationArchiveStore.currentManifest().docs
            .first { $0.id == doc.id } ?? doc
        fileURL = await StationArchiveStore.pdf(fresh) { p in
            DispatchQueue.main.async { progress = p }
        }
        if fileURL == nil { failed = true }
    }
}

private struct ArchivePDFView: UIViewRepresentable {
    let url: URL
    let page: Int

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        if let document = PDFDocument(url: url) {
            view.document = document
            // Jump straight to this station's drawing page.
            if page >= 1, page <= document.pageCount,
               let target = document.page(at: page - 1) {
                DispatchQueue.main.async { view.go(to: target) }
            }
        }
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {}
}
