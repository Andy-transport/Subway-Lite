import Foundation
import Combine
import UIKit
import CoreLocation
import UserNotifications
import StoreKit
import CryptoKit

// MARK: - Native Settings state (Settings tab, SDK 27.2 Apple UI)
//
// Single source of truth (evidence, all in this copy):
//  * city / theme / language live in UserDefaults — AppDelegate.swift
//    ~896-904: "UserDefaults is now the single source of truth" (the
//    web's file:// localStorage did not survive on the user's device,
//    so the native side injects _metroInitCity/_metroInitTheme/
//    _metroInitDark at document start and the web prefers them).
//  * Theme: applyAppearanceTheme (AppDelegate ~1749) writes
//    metro-theme + metro-dark to UserDefaults FIRST, then calls the
//    web's setTheme(). The web's themeState post only re-persists.
//  * City: pickCity (AppDelegate ~2117) writes metro-city to
//    UserDefaults FIRST, then calls the web's switchCity().
//  * Language is the one asymmetric case, by design (AppDelegate
//    ~1742 comment): applyLanguageChoice does NOT persist natively —
//    it calls the web's setLang(), the web posts langChanged, and
//    native setLang() (~795) persists metro-lang / metro-lang-explicit.
//    This store preserves that exact flow: setLanguage() only calls
//    the web, and refreshFromNative() picks up the persisted result.
//  * nearbySmart lives ONLY in the web (Vue + localStorage
//    'metro-nearby-smart', default on, template.html ~3238/~5435).
//    There is no UserDefaults key for it. The native Siri page reads
//    it through the web and writes it through window.__setNearbySmart,
//    which is the web's own setter (template.html ~7105).
//  * Beijing map type lives ONLY in the web (localStorage
//    'metro-bj-maptype', default 'track', template.html ~3250).
//    The native City page mirrors it in UserDefaults under the same
//    key name AND writes the web's localStorage + pickBjMapType()
//    through JS, so the two can never drift apart.
/// The currently armed last-train alert, as stored by
/// SubwayNotify (AppIntents.swift) under UserDefaults key
/// "metro-lastTrainAlert" when the user sets one via Siri.
/// `line` is the line's display name; `date` is the last
/// train's departure time.
struct LastTrainAlertState {
    let station: String
    let line: String
    let dir: String
    let time: String
    let date: Date
}

enum SettingsLanguage: String, CaseIterable {
    case system
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case english = "en"
    case spanishMX = "es-MX"
    case japanese = "ja"
    case german = "de"
    case portugueseBR = "pt-BR"

    /// Index into the web I18N triples (0 = zh-Hans, 1 = zh-Hant, 2 = en).
    var i18nIndex: Int {
        switch self {
        case .zhHans, .system: return 0 // resolved by effectiveLanguage
        case .zhHant: return 1
        case .english, .spanishMX, .japanese, .german, .portugueseBR: return 2 // en fallback; ExtraStrings overlays
        }
    }

    /// Non-Chinese UI: station/city/line names use English/pinyin forms.
    var usesLatinNames: Bool { self != .zhHans && self != .zhHant && self != .system }

    static func systemLanguage() -> SettingsLanguage {
        switch MapViewController.systemLang() {
        case "zh-Hant": return .zhHant
        case "en": return .english
        case "es-MX": return .spanishMX
        case "ja": return .japanese
        case "de": return .german
        case "pt-BR": return .portugueseBR
        default: return .zhHans
        }
    }
}

/// The narrow bridge the native Settings pages use to reach the
/// MapViewController (city/theme/language application, Siri, location,
/// cache, external URLs, JS evaluation). Implemented by
/// MapViewController in SettingsHosting.swift so the store never
/// retains the controller and never touches the web view directly.
protocol SettingsBridge: AnyObject {
    var settingsCurrentCity: String { get }
    func settingsPickCity(_ key: String)
    /// Called after a city switch: the web lands on the transfer tab
    /// (web onCityRowTap), so the native Settings page closes too.
    func settingsCitySwitched()
    var settingsThemePref: String { get }
    func settingsApplyTheme(_ key: String)
    /// Timed theme (26H06): persist metro-theme=schedule + the two
    /// times natively, then hand them to the web (setThemeSchedule).
    func settingsApplySchedule(lightAt: String, darkAt: String)
    /// Liquid Glass slider (percent 0-100) -> web setGlass(), which
    /// posts glassSettings back so native persists metro-glass-*.
    func settingsApplyGlass(scope: String, percent: Int)
    /// Present the existing native AppearanceView (theme + schedule +
    /// Liquid Glass module) — reused, never rewritten.
    func settingsPresentAppearance()
    /// Build the same AppearanceView embedded for a NavigationStack
    /// push (2026-12-13, user: 把这个按钮和其他按钮改成一样的 —
    /// the pushed page uses the system navigation bar back
    /// button/title like every other Settings sub-page).
    func settingsMakeAppearanceView(onPageChange: @escaping (String) -> Void) -> AppearanceView
    /// Last-train notification permission (notifAuth flow).
    func settingsRequestNotif()
    var settingsLangPref: String { get }
    func settingsApplyLanguage(_ key: String)
    func settingsEvaluateJS(_ js: String, completion: ((Any?) -> Void)?)
    func settingsPresentShortcut(_ id: String)
    func settingsRequestLocationPermission()
    func settingsClearCache()
    /// 建设图检索 toggled: shell drops 建设地图 overlay at once.
    func settingsPlanSearchChanged(_ on: Bool)
    func settingsOpenExternal(_ url: URL, fallback: URL?)
    /// B18: export a map as a PNG file via the
    /// system share sheet (Save to Files), not Photos and
    /// not the offline pack.
    func settingsExportMapFile(city: String, type: String, filename: String)
}

/// Byte progress for one download (user 2026-12-08: every
/// download page shows a percentage). Percent only from a real
/// Content-Length (total > 0); without one the UI shows bytes
/// received instead of an invented percent. Capped at 99%
/// while streaming (gzip can exceed the compressed length).
struct DownloadProgressState: Decodable, Equatable {
    var loaded: Int = 0
    var total: Int = 0
    var percent: Int? { total > 0 ? min(99, loaded * 100 / total) : nil }
    var text: String {
        if let percent { return "\(percent)%" }
        if loaded > 0 { return SettingsStore.fmtMapSize(loaded) }
        return ""
    }
}

/// URLSession download reporting byte progress to the caller.
enum ProgressDownloader {
    static func data(for request: URLRequest,
                     progress: @escaping (DownloadProgressState) -> Void) async throws -> (Data, URLResponse) {
        let delegate = Delegate(progress: progress)
        let session = URLSession(configuration: .default, delegate: delegate, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        return try await withCheckedThrowingContinuation { cont in
            delegate.continuation = cont
            session.dataTask(with: request).resume()
        }
    }

    private final class Delegate: NSObject, URLSessionDataDelegate {
        let progress: (DownloadProgressState) -> Void
        var continuation: CheckedContinuation<(Data, URLResponse), Error>?
        private var buffer = Data()
        private var response: URLResponse?
        private var lastPercent = -1
        private var lastBucket = -1
        init(progress: @escaping (DownloadProgressState) -> Void) { self.progress = progress }
        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask,
                        didReceive response: URLResponse,
                        completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
            self.response = response
            let total = response.expectedContentLength > 0 ? Int(response.expectedContentLength) : 0
            progress(DownloadProgressState(loaded: 0, total: total))
            completionHandler(.allow)
        }
        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
            buffer.append(data)
            let total = (response?.expectedContentLength ?? -1) > 0 ? Int(response!.expectedContentLength) : 0
            let state = DownloadProgressState(loaded: buffer.count, total: total)
            let pct = state.percent ?? -1
            let bucket = buffer.count / 65536
            if pct != lastPercent || bucket != lastBucket {
                lastPercent = pct; lastBucket = bucket
                progress(state)
            }
        }
        func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
            if let error {
                continuation?.resume(throwing: error)
            } else if let response {
                let total = response.expectedContentLength > 0 ? Int(response.expectedContentLength) : 0
                progress(DownloadProgressState(loaded: buffer.count, total: total))
                continuation?.resume(returning: (buffer, response))
            } else {
                continuation?.resume(throwing: URLError(.badServerResponse))
            }
            continuation = nil
        }
    }
}


// MARK: - Remote data sources (2026-12-13 user: 正式版不要依赖测试分支、
// 固定正式数据版本、主源备用源、重要数据 SHA-256 校验、网络失败用本地缓存)
//
// Single configuration point for every remote data file the app pulls.
// TODAY the live data still sits on the test/structure branch (flow /
// alerts / fare / version / QR / line maps, pushed by the daily jobs)
// and briefing.json on main; switching the formal release to a fixed
// data branch/version is a one-line change to dataRef/briefingRef here
// (and METRO_REMOTE in web/template.html) once that branch exists —
// creating it needs the maintainer's push approval, so it is NOT done
// in code. Primary source is jsDelivr; backups are the alternate
// jsDelivr hosts and GitHub raw, same repo/ref/path (same version).
enum RemoteData {
    static let repo = "Andy-transport/Subway-Tools"
    /// Ref carrying flow/alerts/fare/version/QR/maps. TODO(正式版):
    /// point at the fixed formal data branch/tag once created.
    static let dataRef = "test/structure"
    /// briefing.json lives on main (daily briefing job).
    static let briefingRef = "main"
    /// 特色卡面 artwork: web/cardface-*.b64 on native-26h
    /// (verified 2026-12-16: all 37 files present there; the
    /// branch root carries no CardFace*.jpg). Downloaded on
    /// demand, never bundled. Repo name stays the old
    /// Andy-transport/Subway-Tools (hardcoded data address).
    static let cardFaceRef = "native-26h"
    /// Expected SHA-256 (hex) per path, from a future signed/pinned
    /// manifest. Empty today: no manifest exists yet, so no hash is
    /// invented — downloads are checked for HTTP 200, non-empty,
    /// sane size and caller validation (JSON decode / image decode /
    /// SVG shape) instead. Fill this from the manifest when it lands
    /// and mismatches will be rejected automatically.
    static let expectedSHA256: [String: String] = [:]
    /// Hard size ceiling for small data files (maps use their own
    /// web path); anything larger is treated as a bad response.
    static let maxBytes = 20 * 1024 * 1024

    static func urls(path: String, ref: String, forceRefresh: Bool) -> [URL] {
        let stamp = Int(Date().timeIntervalSince1970 * 1000)
        let q = forceRefresh ? "?t=\(stamp)" : ""
        // Manual refresh cannot rely on the main jsDelivr host alone:
        // it was verified to ignore the timestamp query for branch
        // files and keep serving the cached copy, so refresh tries
        // the alternate hosts + raw first (previous behaviour).
        let hosts = forceRefresh
            ? ["https://fastly.jsdelivr.net/gh/\(repo)@\(ref)/\(path)\(q)",
               "https://gcore.jsdelivr.net/gh/\(repo)@\(ref)/\(path)\(q)",
               "https://raw.githubusercontent.com/\(repo)/\(ref)/\(path)\(q)",
               "https://cdn.jsdelivr.net/gh/\(repo)@\(ref)/\(path)\(q)"]
            : ["https://cdn.jsdelivr.net/gh/\(repo)@\(ref)/\(path)",
               "https://fastly.jsdelivr.net/gh/\(repo)@\(ref)/\(path)",
               "https://gcore.jsdelivr.net/gh/\(repo)@\(ref)/\(path)",
               "https://raw.githubusercontent.com/\(repo)/\(ref)/\(path)"]
        return hosts.compactMap { URL(string: $0) }
    }

    static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private static func cacheKey(_ path: String) -> String { "metro-remote-cache:" + path }
    static func cached(_ path: String) -> Data? {
        UserDefaults.standard.data(forKey: cacheKey(path))
    }
    private static func storeCache(_ data: Data, path: String) {
        UserDefaults.standard.set(data, forKey: cacheKey(path))
    }

    /// Freshness stamp of a JSON data file, comparable as a
    /// plain string. C94 (2026-12-27, user: 所有云端数据刷新
    /// 全源竞速同戳比新): every cloud type carries one —
    /// `updated` (flow / briefing / trains / manifests, with
    /// manifest `version` prefixed so a version bump always
    /// wins), version+build (version.json), or the newest
    /// entry date (service-alerts published/from,
    /// construction-progress sourceDate). Nil only for files
    /// with no date at all (fare-info); those still race and
    /// the raw origin copy wins ties (see fetch).
    static func updatedStamp(_ data: Data) -> String? {
        guard let obj = try? JSONSerialization.jsonObject(with: data)
        else { return nil }
        func dateString(_ v: Any?) -> String? {
            guard let str = v as? String, str.count >= 7,
                  str.prefix(4).allSatisfy({ $0.isNumber })
            else { return nil }
            return str
        }
        if let dict = obj as? [String: Any] {
            if let version = dict["version"] as? NSNumber,
               dict["cities"] != nil || dict["docs"] != nil {
                return String(format: "%010d|%@", version.intValue,
                              dateString(dict["updated"]) ?? "")
            }
            if let version = dict["version"] as? String {
                let segs = version.split(separator: ".").map {
                    String(format: "%04d", Int($0) ?? 0)
                }.joined(separator: ".")
                let build = (dict["build"] as? String) ?? ""
                let year = Int(build.prefix(while: { $0.isNumber })) ?? 0
                let rest = build.drop(while: { $0.isNumber })
                let letters = String(rest.prefix(while: { $0.isLetter }))
                let num = Int(rest.drop(while: { $0.isLetter })) ?? 0
                return segs + "|" + String(format: "%04d%@%04d",
                                           year, letters, num)
            }
            if let stamp = dateString(dict["updated"]) { return stamp }
            return nil
        }
        if let list = obj as? [Any] {
            var best: String? = nil
            for el in list {
                guard let dict = el as? [String: Any] else { continue }
                for key in ["published", "from", "sourceDate",
                            "date", "updated"] {
                    if let d = dateString(dict[key]),
                       best == nil || d > best! { best = d }
                }
            }
            return best
        }
        return nil
    }

    /// C94 same-stamp tie-break score for every cloud type:
    /// date-only stamps tie on a same-day second push (Beijing
    /// flow 665.75 / 22号线 18.18 after the morning sync, the
    /// fastly mirror still serving the morning copy after
    /// purge, ?t= ignored), so copies are scored by the dates
    /// and entry counts inside them — the copy carrying more
    /// entries on newer dates wins. Flow keeps its per-city
    /// date sum + line count; briefing / alerts / construction
    /// score their entry dates + count; manifests score card /
    /// doc counts; dateless files (fare-info) score structure
    /// size. The raw origin copy outranks every mirror
    /// regardless of score (deletions / corrections shrink a
    /// file), so score only arbitrates mirror-vs-mirror and
    /// the cache guard for mirror copies.
    static func freshnessScore(_ data: Data) -> Int {
        guard let obj = try? JSONSerialization.jsonObject(with: data)
        else { return 0 }
        if let dict = obj as? [String: Any],
           let cities = dict["cities"] as? [String: Any],
           cities.values.contains(where: {
               ($0 as? [String: Any])?["date"] is String
           }) {
            var score = 0
            for (_, v) in cities {
                guard let city = v as? [String: Any] else { continue }
                if let date = city["date"] as? String {
                    let digits = date.filter { $0.isNumber }
                    if digits.count == 8, let n = Int(digits) {
                        score += n * 1000
                    }
                }
                if let lines = city["lines"] as? [Any] {
                    score += lines.count
                }
                if let history = city["history"] as? [Any] {
                    score += history.count
                }
            }
            return score
        }
        func scoreValue(_ v: Any) -> Int {
            switch v {
            case let dict as [String: Any]:
                return dict.count
                    + dict.values.reduce(0) { $0 + scoreValue($1) }
            case let list as [Any]:
                return list.count * 10
                    + list.reduce(0) { $0 + scoreValue($1) }
            case let str as String:
                let digits = str.filter { $0.isNumber }
                if str.count == 10, digits.count == 8,
                   str[str.index(str.startIndex, offsetBy: 4)] == "-",
                   let n = Int(digits) {
                    return n * 10
                }
                return min(str.count, 200)
            default:
                return 0
            }
        }
        return scoreValue(obj)
    }

    /// Source priority for ties: GitHub raw is the origin the
    /// jsDelivr mirrors copy from, so a valid raw copy is by
    /// definition the newest cloud state; mirrors rank below
    /// it in host order.
    static func sourcePriority(_ url: URL) -> Int {
        let host = url.host ?? ""
        if host.hasPrefix("raw.") { return 3 }
        if host.hasPrefix("gcore.") { return 2 }
        if host.hasPrefix("fastly.") { return 1 }
        return 0
    }

    /// Fetch one data file racing ALL sources in parallel —
    /// automatic and manual refresh alike (C94, user
    /// 2026-12-27: 客流/运营通知/简报/地图等所有云端数据
    /// 刷新均全源竞速同戳比新). Each response must be HTTP
    /// 200, non-empty, within size ceiling, pass the caller's
    /// validation and (when a manifest hash is configured)
    /// the SHA-256 check. The winner is the raw origin copy
    /// when it answers validly; otherwise the newest
    /// (stamp, score) mirror. A mirror copy older than the
    /// cached copy (stamp, then same-stamp score) is never
    /// accepted or stored — jsDelivr branch files carry
    /// s-maxage=43200, so a mirror can serve yesterday's copy
    /// for hours after a push. If every source fails, the
    /// last good cached copy is returned (re-validated),
    /// else nil. `forceRefresh` only picks the cache-busted
    /// URL order; racing itself is unconditional.
    static func fetch(path: String, ref: String = dataRef,
                      forceRefresh: Bool = false, timeout: TimeInterval = 15,
                      progress: @escaping (DownloadProgressState) -> Void = { _ in },
                      validate: @escaping (Data) -> Bool = { _ in true }) async -> Data? {
        func acceptable(_ data: Data) -> Bool {
            guard !data.isEmpty, data.count <= maxBytes, validate(data) else { return false }
            if let expected = expectedSHA256[path] {
                return sha256Hex(data) == expected.lowercased()
            }
            return true
        }
        let cachedData = cached(path).flatMap { acceptable($0) ? $0 : nil }
        let cachedStamp = cachedData.flatMap { updatedStamp($0) }
        let cachedScore = cachedData.map { freshnessScore($0) } ?? 0
        func notOlderThanCache(_ data: Data, isRaw: Bool) -> Bool {
            // The origin copy is the cloud truth even when a
            // correction / deletion makes it score lower than
            // the cache; only mirrors are cache-guarded.
            if isRaw { return true }
            guard let cachedStamp, let stamp = updatedStamp(data) else { return true }
            if stamp != cachedStamp { return stamp > cachedStamp }
            return freshnessScore(data) >= cachedScore
        }
        func download(_ url: URL, reportProgress: Bool = false) async -> Data? {
            var req = URLRequest(url: url)
            req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            req.timeoutInterval = timeout
            req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
            // Only one source reports progress (four racing
            // callbacks overwrote each other and pinned the
            // label at 99%, C50).
            guard let (data, response) = try? await ProgressDownloader.data(for: req, progress: reportProgress ? progress : { _ in }),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  acceptable(data),
                  notOlderThanCache(data, isRaw: sourcePriority(url) == 3)
            else { return nil }
            return data
        }
        let allURLs = urls(path: path, ref: ref, forceRefresh: forceRefresh)
        // No early exit: a same-day second push shares the
        // date-only stamp, and a mirror kept serving the
        // morning copy after purge (C94b 北京客流没有22).
        // Wait for every source (timeout-bounded) and keep
        // the best (raw, stamp, score, priority).
        let results: [(Int, URL, Data)] = await withTaskGroup(
            of: (Int, URL, Data?).self) { group in
            for (i, url) in allURLs.enumerated() {
                group.addTask {
                    (i, url, await download(url, reportProgress: i == 0))
                }
            }
            var out: [(Int, URL, Data)] = []
            for await (i, url, data) in group {
                if let data { out.append((i, url, data)) }
            }
            return out
        }
        if let best = results.max(by: {
            let a = (sourcePriority($0.1) == 3 ? 1 : 0,
                     updatedStamp($0.2) ?? "", freshnessScore($0.2),
                     sourcePriority($0.1))
            let b = (sourcePriority($1.1) == 3 ? 1 : 0,
                     updatedStamp($1.2) ?? "", freshnessScore($1.2),
                     sourcePriority($1.1))
            if a.0 != b.0 { return a.0 < b.0 }
            if a.1 != b.1 { return a.1 < b.1 }
            if a.2 != b.2 { return a.2 < b.2 }
            return a.3 < b.3
        }) {
            storeCache(best.2, path: path)
            return best.2
        }
        return cachedData
    }

    /// Binary / artwork variant of fetch (card faces, plan-map
    /// images, station-archive parts): same all-source race,
    /// no UserDefaults cache (callers own file caches). A
    /// valid raw origin copy wins immediately and cancels the
    /// mirrors still downloading; if raw fails, the mirrors
    /// finish and the highest-priority valid copy wins.
    /// Progress reports from the raw source only.
    static func fetchBinary(path: String, ref: String,
                            timeout: TimeInterval = 30,
                            progress: @escaping (DownloadProgressState) -> Void = { _ in },
                            validate: @escaping (Data) -> Bool = { _ in true }) async -> Data? {
        let allURLs = urls(path: path, ref: ref, forceRefresh: true)
        return await withTaskGroup(of: (URL, Data?).self) { group in
            for url in allURLs {
                group.addTask {
                    var req = URLRequest(url: url)
                    req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
                    req.timeoutInterval = timeout
                    req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
                    let isRaw = sourcePriority(url) == 3
                    guard let (data, response) = try? await ProgressDownloader.data(
                              for: req, progress: isRaw ? progress : { _ in }),
                          (response as? HTTPURLResponse)?.statusCode == 200,
                          !data.isEmpty, data.count <= maxBytes,
                          validate(data)
                    else { return (url, nil) }
                    return (url, data)
                }
            }
            var best: (URL, Data)? = nil
            for await (url, data) in group {
                guard let data else { continue }
                if sourcePriority(url) == 3 {
                    group.cancelAll()
                    return data
                }
                if best == nil
                    || sourcePriority(url) > sourcePriority(best!.0) {
                    best = (url, data)
                }
            }
            return best?.1
        }
    }
}

// MARK: - 特色卡面 on-demand download + file cache
//
// Card artwork is NOT bundled (37 JPEGs, ~11.9 MiB decoded).
// The remote source of truth is web/cardface-*.b64 on
// native-26h (all 37 verified present 2026-12-16; no
// CardFace*.jpg exists at that branch's root, so no new
// files need pushing). First view downloads the .b64 via
// jsDelivr (primary) / alternate jsDelivr hosts / GitHub
// raw (backup, RemoteData.urls), decodes it, validates it
// as an image and caches the JPEG under
// Caches/CardFaces/<name>.jpg; later views (and the
// download-to-Photos button) read the cache, so the page
// works offline once a card has been seen. No network and
// no cache -> nil, and the UI shows cardface.offline.
enum CardFaceRemote {
    /// Bundled-name (UI identity) -> remote .b64 path.
    static let files: [String: String] = [
        "CardFaceBJCITY": "web/cardface-bj-city.b64",
        "CardFaceBJ22V2": "web/cardface-bj-22-v2.b64", // 2026-12-20 user供图换蜜桃版; new name/file busts cache-first file cache + jsDelivr
        "CardFaceBJ22Route": "web/cardface-bj-22-route.b64", // 2026-12-23 user供图22号线纪念卡原图不重绘
        "CardFaceBJXiong": "web/cardface-bj-xiong.b64",
        "CardFaceSY": "web/cardface-sy.b64",
        "CardFaceSH": "web/cardface-sh.b64",
        "CardFaceSHRED": "web/cardface-sh-red.b64",
        "CardFaceKM": "web/cardface-km.b64",
        "CardFaceNC": "web/cardface-nc.b64",
        "CardFaceHK": "web/cardface-hk.b64",
        "CardFaceXZ": "web/cardface-xz.b64",
        "CardFaceXM": "web/cardface-xm.b64",
        "CardFaceWUHU": "web/cardface-wuhu.b64",
        "CardFaceWZ": "web/cardface-wz.b64",
        "CardFaceWLMQ": "web/cardface-wlmq.b64",
        "CardFaceSX": "web/cardface-sx.b64",
        "CardFaceNB": "web/cardface-nb.b64",
        "CardFaceMO": "web/cardface-mo.b64",
        "CardFaceHB": "web/cardface-hb.b64",
        "CardFaceDL": "web/cardface-dl.b64",
        "CardFaceJH": "web/cardface-jh.b64",
        "CardFaceCZ": "web/cardface-cz.b64",
        "CardFaceCQ": "web/cardface-cq.b64",
        "CardFaceSZ": "web/cardface-sz.b64",
        "CardFaceCC": "web/cardface-cc.b64",
        "CardFaceCD": "web/cardface-cd.b64",
        "CardFaceQD": "web/cardface-qd.b64",
        "CardFaceSJZ": "web/cardface-sjz.b64",
        "CardFaceTJ": "web/cardface-tj.b64",
        "CardFaceWX": "web/cardface-wx.b64",
        "CardFaceLY": "web/cardface-ly.b64",
        "CardFaceDG": "web/cardface-dg.b64",
        "CardFaceTY": "web/cardface-ty.b64",
        "CardFaceNT": "web/cardface-nt.b64",
        "CardFaceLZ": "web/cardface-lz.b64",
        "CardFaceHHHT": "web/cardface-hhht.b64",
        "CardFaceTZ": "web/cardface-tz.b64",
        "CardFaceGZ": "web/cardface-gz.b64",
        "CardFaceGZ13": "web/cardface-gz13.b64",
    ]

    private static func cacheURL(_ name: String) -> URL? {
        guard files[name] != nil,
              let caches = FileManager.default.urls(
                for: .cachesDirectory, in: .userDomainMask).first
        else { return nil }
        return caches.appendingPathComponent("CardFaces", isDirectory: true)
            .appendingPathComponent(name + ".jpg")
    }

    /// Cached copy only (no network); nil when never downloaded
    /// or the cached file no longer decodes as an image.
    static func cachedImage(_ name: String) -> UIImage? {
        guard let url = cacheURL(name),
              let data = try? Data(contentsOf: url), !data.isEmpty
        else { return nil }
        return UIImage(data: data)
    }

    /// Cache first, then jsDelivr -> GitHub raw download.
    /// A successful download is written to the file cache
    /// before returning; every failure path returns nil.
    /// 下载按钮百分比 (user 2026-12-20): the download-to-
    /// Photos button passes progress so it can show the
    /// real byte percentage (ProgressDownloader, percent
    /// only from a real Content-Length) instead of
    /// downloading silently; page-load callers pass nil.
    static func image(_ name: String,
                      progress: ((DownloadProgressState) -> Void)? = nil)
        async -> UIImage? {
        if let img = cachedImage(name) { return img }
        guard let path = files[name] else { return nil }
        // C94: all-source race (raw origin wins, mirrors
        // cancelled) instead of first-good sequential hosts.
        let data = await RemoteData.fetchBinary(
            path: path, ref: RemoteData.cardFaceRef, timeout: 20,
            progress: progress ?? { _ in },
            validate: { data in
                guard let text = String(data: data, encoding: .utf8),
                      let jpeg = Data(base64Encoded: text.trimmingCharacters(
                        in: .whitespacesAndNewlines),
                        options: .ignoreUnknownCharacters)
                else { return false }
                return UIImage(data: jpeg) != nil
            })
        guard let data,
              let text = String(data: data, encoding: .utf8),
              let jpeg = Data(base64Encoded: text.trimmingCharacters(
                in: .whitespacesAndNewlines),
                options: .ignoreUnknownCharacters),
              let img = UIImage(data: jpeg)
        else { return nil }
        if let dest = cacheURL(name) {
            try? FileManager.default.createDirectory(
                at: dest.deletingLastPathComponent(),
                withIntermediateDirectories: true)
            try? jpeg.write(to: dest, options: .atomic)
        }
        return img
        return nil
    }
}

final class SettingsStore: ObservableObject {
    weak var bridge: SettingsBridge?

    // Published state — the single values the whole native Settings UI reads.
    @Published var city: String = "bj"
    @Published var langPref: String = "system"
    @Published var theme: String = "system"
    @Published var nearbySmart: Bool = true
    @Published var bjMapType: String = "track"
    @Published var cacheCleared: Bool = false
    /// Last-train notification authorization (26H08: the 通用 row shows
    /// live status; refreshed on page appear + after every request).
    @Published var notifStatus: UNAuthorizationStatus = .notDetermined
    /// Currently armed last-train alert (set via Siri's 末班车通知
    /// or a last-train query), read from the UserDefaults state
    /// SubwayNotify stores in AppIntents.swift. Shown on the Siri
    /// page's 「开启末班车通知」 card with a 关闭 button.
    @Published var lastTrainAlert: LastTrainAlertState? = nil
    /// About page 版本更新 check (user 2026-12-06): true while the
    /// cloud version.json fetch is in flight; the row shows
    /// 「正在检查…」 and re-taps are ignored.
    @Published var updateChecking: Bool = false
    @Published var updateDownloadProgress: DownloadProgressState? = nil
    /// Result of the last update check; AboutView presents it.
    @Published var updateCheckResult: UpdateCheckResult? = nil
    // 26H06 additions: timed theme + Liquid Glass sliders (percent).
    @Published var themeLightAt: String = "07:00"
    @Published var themeDarkAt: String = "19:00"
    @Published var glassTab: Int = 0
    @Published var glassGeneral: Int = 0
    @Published var glassQuery: Int = 40
    // C72: no glassMasterOn mirror — the 标识比例
    // switch is removed and stays enhanced-on.
    @Published var glassGeneralOn: Bool = GlassSettings.generalEnabled
    @Published var glassQueryOn: Bool = GlassSettings.queryEnabled
    @Published var glassTimetableTransparency: Int = 50
    @Published var glassConstructionBadgeTransparency: Int = 45
    // Line-map download switches live in the web (localStorage),
    // mirrored here. They govern line-map downloads ONLY
    // (2026-12-13, 26A71 report: renamed 线路图蜂窝下载 /
    // 线路图无线局域网下载 so they no longer read as covering
    // every download).
    @Published var allowCellular: Bool = true
    @Published var allowWifi: Bool = true
    // 资讯自动刷新 (2026-12-13, 26A71 report): separate switch
    // for automatic briefing / service-notice / ridership
    // refresh, which the line-map switches never governed.
    // Native owns the value in UserDefaults
    // ('metro-info-refresh', default on); the web mirrors it in
    // localStorage under the same key. Manual refresh buttons
    // are never gated by it.
    @Published var infoRefresh: Bool = true
    // 建设图检索 switch （通用， default off, BETA — user
    // 2026-12-13 「默认关闭挂Beta图标」): plan-map mode
    // transfer/search/notes include 22号线/京雄快线. Native owns the
    // value in UserDefaults ('metro-plan-search'); web
    // mirrors it in localStorage under the same key. Only the
    // no-saved-value default is off: a stored value (user
    // turned it on by hand) is read back in reloadFromDefaults
    // and kept.
    @Published var planSearch: Bool = false
    /// Liquid Glass on/off （外观 → Liquid Glass, default on,
    /// user 2026-12-16). Mirrors GlassSettings.enabled, which
    /// every glass surface observes; tab bar untouched.
    @Published var liquidGlassEnabled: Bool = GlassSettings.enabled
    /// Partial glass off (iOS 26 only, user 2026-12-17):
    /// welcome-page button / this switch. Mirrors
    /// GlassSettings.partialOff; never effective on
    /// iOS 27 or below 26.
    @Published var liquidGlassPartialOff: Bool = GlassSettings.partialOff
    /// China-mainland App Store storefront (CHN): Siri entry
    /// hidden and intents disabled outright (2026-12-11 user).
    /// Cached in UserDefaults so AppIntents can gate synchronously;
    /// sideload/TestFlight (no storefront) stays enabled.
    @Published var storefrontCHN: Bool = UserDefaults.standard.bool(forKey: "metro-storefront-chn")
    // Per-city map download state (web mapState: '' / loading / ready / error).
    @Published var mapState: [String: String] = [:]
    // Beijing 建设图 download state (web mapPlanState, same
    // values). It lives outside mapState — the plan map is not
    // a city line map — so it needs its own published mirror or
    // the Switch City download button for it can never render
    // (the Beijing row itself only shows a button once its LINE
    // map is ready). Shown only while planSearch is on.
    @Published var planMapState: String = ""
    /// B18: "city:type" currently being exported as a file
    /// from the 线路图下载 page (button reads 生成中…).
    @Published var exportingMapFile: String? = nil
    /// 下载按钮百分比 (user 2026-12-20): real export
    /// progress 0...99 posted by the web at fetch-byte /
    /// rasterize / PNG-encode checkpoints (no fake timer);
    /// nil when idle. Button reads 下载中 N%.
    @Published var exportMapProgress: Int? = nil
    @Published var mapExportFailed = false
    @Published var mapDownloadingAll: Bool = false
    /// Per-city line-map byte progress mirrored from the web
    /// (mapBytesProgress), plus 下载全部 count progress.
    @Published var mapBytesProgress: [String: DownloadProgressState] = [:]
    @Published var mapDownloadAllDone: Int = 0
    @Published var mapDownloadAllTotal: Int = 0
    var mapDownloadAllPercentText: String {
        guard mapDownloadingAll, mapDownloadAllTotal > 0 else { return "" }
        return "\(mapDownloadAllDone * 100 / mapDownloadAllTotal)%"
    }
    // Per-city line-map sizes in bytes (bundled map-sizes.json,
    // generated at build time by web/gen_map_sizes.py from the
    // actual map files). Shown next to the Download buttons.
    let mapSizes: [String: Int] = {
        guard let url = Bundle.main.url(forResource: "map-sizes", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let dict = try? JSONDecoder().decode([String: Int].self, from: data) else { return [:] }
        return dict
    }()

    /// Effective language for strings (Follow System resolves to the iOS language).
    var effectiveLanguage: SettingsLanguage {
        if langPref == "system" { return SettingsLanguage.systemLanguage() }
        return SettingsLanguage(rawValue: langPref) ?? .zhHans
    }

    /// Name of the iOS system language, for the 跟随系统 row
    /// (mirrors the web's langDisplayName for the system language).
    func systemLangDisplayName() -> String {
        switch SettingsLanguage.systemLanguage() {
        case .zhHant: return t("more.lang.hant")
        case .english: return t("more.lang.en")
        case .spanishMX: return t("more.lang.es")
        case .japanese: return t("more.lang.ja")
        case .german: return t("more.lang.de")
        case .portugueseBR: return t("more.lang.pt")
        default: return t("more.lang.hans")
        }
    }

    /// Current language's display name for the 通用 row value:
    /// the explicit choice's name, or the system language's
    /// name while following the system.
    func langDisplayName() -> String {
        switch langPref {
        case "zh-Hans": return t("more.lang.hans")
        case "zh-Hant": return t("more.lang.hant")
        case "en": return t("more.lang.en")
        case "es-MX": return t("more.lang.es")
        case "ja": return t("more.lang.ja")
        case "de": return t("more.lang.de")
        case "pt-BR": return t("more.lang.pt")
        default: return systemLangDisplayName()
        }
    }

    var shortVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? SettingsData.fallbackShortVersion
    }
    /// Train build ("26A40") for display and the version.json
    /// compare. CFBundleVersion must be digits and dots only, so
    /// the plist carries its numeric form (26.1.40) and the custom
    /// MetroTrainBuild key keeps the train string. Mapping:
    /// <year>.<train-letter index>.<number> — A=1, future B=2,
    /// C=3, ... (e.g. 26B01 -> 26.2.1). Bump both keys together.
    var buildVersion: String {
        Bundle.main.infoDictionary?["MetroTrainBuild"] as? String ?? SettingsData.fallbackBuild
    }

    func t(_ key: String, vars: [String: String] = [:]) -> String {
        SettingsStrings.t(key, lang: effectiveLanguage, vars: vars)
    }

    init() {
        reloadFromDefaults()
        refreshStorefront()
    }

    // MARK: - Load / refresh

    /// Read the UserDefaults-owned values (city/theme/language). Called
    /// at init and after the native side persists a language change.
    func reloadFromDefaults() {
        let d = UserDefaults.standard
        if let c = d.string(forKey: "metro-city"), SettingsData.cities.contains(where: { $0.key == c }) {
            city = c
        }
        if let th = d.string(forKey: "metro-theme"), ["system", "light", "dark", "schedule"].contains(th) {
            theme = th
        }
        // Timed theme (26H06): metro-theme-light-at / -dark-at.
        if let v = d.string(forKey: "metro-theme-light-at"), !v.isEmpty { themeLightAt = v }
        if let v = d.string(forKey: "metro-theme-dark-at"), !v.isEmpty { themeDarkAt = v }
        // Liquid Glass sliders: native persists 0-1 doubles
        // (metro-glass-tab/-general/-query); the UI works in percent.
        if let v = d.object(forKey: "metro-glass-tab") as? Double { glassTab = Int((v * 100).rounded()) }
        if let v = d.object(forKey: "metro-glass-general") as? Double { glassGeneral = Int((v * 100).rounded()) }
        if let v = d.object(forKey: "metro-glass-query") as? Double { glassQuery = Int((v * 100).rounded()) }
        // Language: only an explicit choice is stored (metro-lang-explicit).
        if d.bool(forKey: "metro-lang-explicit"), let l = d.string(forKey: "metro-lang") {
            langPref = l
        } else {
            langPref = "system"
        }
        if let m = d.string(forKey: "metro-bj-maptype"), ["track", "line", "plan"].contains(m) {
            bjMapType = m
        }
        if let v = d.object(forKey: "metro-plan-search") as? Bool {
            planSearch = v
        }
        glassTimetableTransparency = Int(
            (GlassSettings.timetableTransparency * 100).rounded())
        glassConstructionBadgeTransparency = Int(
            (GlassSettings.constructionBadgeTransparency * 100).rounded())
        liquidGlassEnabled = GlassSettings.enabled
        liquidGlassPartialOff = GlassSettings.partialOff
        // C72: re-read the enhanced-item switch mirrors
        // too — they were missing here, so after the
        // first-install enhanced-mode page (or any
        // out-of-Settings change) the Liquid Glass page
        // could show stale 标识玻璃/时刻表按钮玻璃
        // states. reloadFromDefaults runs on Settings
        // open, so the rows now always show the stored
        // truth.
        glassGeneralOn = GlassSettings.generalEnabled
        glassQueryOn = GlassSettings.queryEnabled
        if let v = d.object(forKey: "metro-info-refresh") as? Bool {
            infoRefresh = v
        }
        // C82: 'plan' artwork IS Beijing's 线路图 now, always
        // reachable — the 建设图检索 switch gates construction
        // search/data only, never the face. (The old fallback
        // flipped the native store to 'track' without telling
        // the web, so the menu checked 配线图 while the pane
        // still drew the 线路图 artwork, 2026-12-26 report.)
        // A stored legacy 'line' normalizes to 'plan'.
        if bjMapType == "line" {
            bjMapType = "plan"
            d.set("plan", forKey: "metro-bj-maptype")
        }
        // Login removed (26A18): drop any profile saved by older
        // builds instead of keeping it around unread.
        d.removeObject(forKey: "metro-profile")
    }

    /// Pull the web-only values (nearbySmart, bjMapType) from
    /// the running web page. No-ops gracefully when the
    /// web is not ready yet — the UserDefaults values above stand.
    func refreshFromWeb() {
        bridge?.settingsEvaluateJS("window.metroApp ? window.metroApp.nearbySmart : null") { [weak self] result in
            if let v = result as? Bool { DispatchQueue.main.async { self?.nearbySmart = v } }
        }
        bridge?.settingsEvaluateJS("window.metroApp ? window.metroApp.bjMapType : null") { [weak self] result in
            if let v = result as? String, ["track", "line", "plan"].contains(v) {
                // C82: 'plan' = 线路图 face, adopted regardless
                // of the 建设图检索 switch; legacy 'line' -> 'plan'.
                let t = v == "track" ? "track" : "plan"
                DispatchQueue.main.async {
                    self?.bjMapType = t
                    UserDefaults.standard.set(t, forKey: "metro-bj-maptype")
                }
            }
        }
        // Login removed (26A18): clear the web-side profile too.
        bridge?.settingsEvaluateJS("try{window.localStorage.removeItem('metro-profile')}catch(e){}", completion: nil)
        // Download switches (web-owned localStorage flags).
        bridge?.settingsEvaluateJS("window.metroApp ? window.metroApp.allowCellular : null") { [weak self] result in
            if let v = result as? Bool { DispatchQueue.main.async { self?.allowCellular = v } }
        }
        bridge?.settingsEvaluateJS("window.metroApp ? window.metroApp.allowWifi : null") { [weak self] result in
            if let v = result as? Bool { DispatchQueue.main.async { self?.allowWifi = v } }
        }
        fetchMapState()
        refreshNotifStatus()
    }

    /// Called after native setLang() persists a language change
    /// (web langChanged post). AppDelegate.applyLanguage() also calls
    /// reloadFromDefaults() on the store, so SwiftUI re-renders in the
    /// new language; this is just the store-side half of that.
    func refreshFromNative() {
        reloadFromDefaults()
    }

    // MARK: - Actions (each preserves the existing sync flow)

    func setCity(_ key: String) {
        guard SettingsData.cities.contains(where: { $0.key == key }) else { return }
        // Re-tapping the current (already-downloaded) city on
        // the Switch City sub-page must not close Settings or
        // pop the tab bar over the sub-page (user 2026-12-16
        // 「再点已下载地图，底栏会跳出来」): re-sync the web
        // (drift backstop, pickCity no-ops when already there)
        // and stay on this page, bar hidden.
        let sameCity = (key == city)
        city = key
        bridge?.settingsPickCity(key) // writes metro-city, then web switchCity()
        if !sameCity {
            bridge?.settingsCitySwitched() // web lands on the transfer tab -> close Settings
        }
    }

    func setTheme(_ key: String) {
        guard ["system", "light", "dark", "schedule"].contains(key) else { return }
        theme = key
        if key == "schedule" {
            bridge?.settingsApplySchedule(lightAt: themeLightAt, darkAt: themeDarkAt)
        } else {
            bridge?.settingsApplyTheme(key) // writes metro-theme/metro-dark, then web setTheme()
        }
    }

    /// Timed theme times (26H06): persisted natively by
    /// applyAppearanceSchedule, which also hands them to the web.
    func setThemeSchedule(lightAt: String, darkAt: String) {
        themeLightAt = lightAt
        themeDarkAt = darkAt
        theme = "schedule"
        bridge?.settingsApplySchedule(lightAt: lightAt, darkAt: darkAt)
    }

    /// Liquid Glass slider (percent 0-100). Goes through the web's
    /// setGlass(), which applies the CSS variables and posts
    /// glassSettings so native persists metro-glass-* (0-1).
    func setGlass(scope: String, percent: Int) {
        let v = max(0, min(100, percent))
        switch scope {
        case "tab": glassTab = v
        case "general": glassGeneral = v
        case "query": glassQuery = v
        default: return
        }
        bridge?.settingsApplyGlass(scope: scope, percent: v)
    }

    func setGlassScopeOn(scope: String, on: Bool) {
        switch scope {
        case "general": glassGeneralOn = on; GlassSettings.generalEnabled = on
        case "query": glassQueryOn = on; GlassSettings.queryEnabled = on
        default: return
        }
    }

    func setGlassMaster(percent: Int) {
        let v = max(0, min(100, percent))
        glassTab = v; glassGeneral = v; glassQuery = v
        GlassSettings.tint = CGFloat(v) / 100
        bridge?.settingsApplyGlass(scope: "master", percent: v)
    }

    func setGlassTimetableTransparency(percent: Int) {
        let v = max(0, min(100, percent))
        glassTimetableTransparency = v
        GlassSettings.timetableTransparency = CGFloat(v) / 100
    }

    func setGlassConstructionBadgeTransparency(percent: Int) {
        let v = max(0, min(100, percent))
        glassConstructionBadgeTransparency = v
        GlassSettings.constructionBadgeTransparency =
            CGFloat(v) / 100
    }

    var glassMaster: Int { Int(((Double(glassTab) + Double(glassGeneral) + Double(glassQuery)) / 3).rounded()) }

    // Download switches: the web owns them; write through its own
    // setters (window.__setAllowCellular/__setAllowWifi, the same
    // callbacks the native UISwitch overlays use).
    func setAllowCellular(_ on: Bool) {
        guard on != allowCellular else { return }
        allowCellular = on
        bridge?.settingsEvaluateJS("window.__setAllowCellular && window.__setAllowCellular(\(on))", completion: nil)
    }

    func setAllowWifi(_ on: Bool) {
        guard on != allowWifi else { return }
        allowWifi = on
        bridge?.settingsEvaluateJS("window.__setAllowWifi && window.__setAllowWifi(\(on))", completion: nil)
    }

    /// 资讯自动刷新 switch: persist natively (read synchronously
    /// by the entry notice check) and mirror into the web flag
    /// that gates its three launch refreshers.
    func setInfoRefresh(_ on: Bool) {
        guard on != infoRefresh else { return }
        infoRefresh = on
        UserDefaults.standard.set(on, forKey: "metro-info-refresh")
        bridge?.settingsEvaluateJS("window.__setInfoRefresh && window.__setInfoRefresh(\(on))", completion: nil)
    }

    /// Synchronous read for automatic-refresh gates outside the
    /// store (AppDelegate entry notice check). Default on when
    /// the user has never touched the switch.
    static var infoRefreshEnabled: Bool {
        (UserDefaults.standard.object(forKey: "metro-info-refresh") as? Bool) ?? true
    }

    // MARK: - City map downloads (web mapState mechanism)

    func fetchMapState() {
        bridge?.settingsEvaluateJS("(function(){var a=window.metroApp; if(!a) return JSON.stringify({}); if(a.refreshPlanMapState) a.refreshPlanMapState(); return JSON.stringify({state: a.mapState, plan: a.mapPlanState || '', all: a.mapDownloadingAll, bytes: a.mapBytesProgress || {}, prog: a.mapDownloadProgress});})()") { [weak self] result in
            guard let str = result as? String, let data = str.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
            DispatchQueue.main.async {
                guard let self else { return }
                // B52: assign only on change — this poll
                // runs every 0.5s while a city page is up,
                // and @Published re-renders the whole list
                // even when the values are identical.
                if let state = obj["state"] as? [String: String],
                   state != self.mapState { self.mapState = state }
                if let plan = obj["plan"] as? String,
                   plan != self.planMapState { self.planMapState = plan }
                if let all = obj["all"] as? Bool,
                   all != self.mapDownloadingAll { self.mapDownloadingAll = all }
                if let bytes = obj["bytes"] as? [String: [String: Any]] {
                    var parsed: [String: DownloadProgressState] = [:]
                    for (k, v) in bytes {
                        parsed[k] = DownloadProgressState(loaded: (v["loaded"] as? NSNumber)?.intValue ?? 0,
                                                          total: (v["total"] as? NSNumber)?.intValue ?? 0)
                    }
                    if parsed != self.mapBytesProgress {
                        self.mapBytesProgress = parsed
                    }
                }
                if let prog = obj["prog"] as? [String: Any] {
                    let done = (prog["done"] as? NSNumber)?.intValue ?? 0
                    let total = (prog["total"] as? NSNumber)?.intValue ?? 0
                    if done != self.mapDownloadAllDone {
                        self.mapDownloadAllDone = done
                    }
                    if total != self.mapDownloadAllTotal {
                        self.mapDownloadAllTotal = total
                    }
                } else if !self.mapDownloadingAll {
                    if self.mapDownloadAllDone != 0 {
                        self.mapDownloadAllDone = 0
                    }
                    if self.mapDownloadAllTotal != 0 {
                        self.mapDownloadAllTotal = 0
                    }
                }
            }
        }
    }

    func downloadedMapCount() -> Int { mapState.values.filter { $0 == "ready" }.count }

    /// "1.4 MB" / "36.7 KB" (one decimal, units identical in all
    /// three languages). Empty when the size is unknown.
    static func fmtMapSize(_ bytes: Int) -> String {
        if bytes <= 0 { return "" }
        if bytes >= 1_048_576 { return String(format: "%.1f MB", Double(bytes) / 1_048_576) }
        return String(format: "%.1f KB", Double(bytes) / 1024)
    }

    func mapSizeText(for key: String) -> String {
        Self.fmtMapSize(mapSizes[key] ?? 0)
    }

    /// Sum of the not-yet-downloaded maps — what 下载全部 would
    /// actually fetch (downloadAllMaps skips ready cities).
    func remainingMapSizeText() -> String {
        let total = mapSizes.reduce(0) { $0 + (mapState[$1.key] == "ready" ? 0 : $1.value) }
        return Self.fmtMapSize(total)
    }

    /// B18 （线路图下载 = save as file): ask the shell to
    /// render the map to a PNG file and present
    /// the system share sheet (存储到文件）. type is
    /// "line" / "track" （配线图） / "plan" （建设图） /
    /// "plan2050" （远期规划建设图， 规划图 page only).
    /// Completion comes back through
    /// mapFileExportFinished from the mapFileExport message.
    func exportMapFile(city: String, type: String, filename: String) {
        guard exportingMapFile == nil else { return }
        exportingMapFile = city + ":" + type
        exportMapProgress = 0
        bridge?.settingsExportMapFile(city: city, type: type, filename: filename)
        // Backstop: never leave the button stuck on 生成中…
        // if the web post is lost.
        DispatchQueue.main.asyncAfter(deadline: .now() + 120) { [weak self] in
            if self?.exportingMapFile == city + ":" + type {
                self?.exportingMapFile = nil
                self?.exportMapProgress = nil
            }
        }
    }

    func mapFileExportFinished(failed: Bool) {
        exportingMapFile = nil
        exportMapProgress = nil
        if failed { mapExportFailed = true }
    }

    /// Web checkpoint progress for the running export;
    /// monotonic so the button never counts backwards.
    func mapFileExportProgress(_ pct: Int) {
        guard exportingMapFile != nil else { return }
        let clamped = min(99, max(0, pct))
        if clamped > (exportMapProgress ?? 0) {
            exportMapProgress = clamped
        }
    }

    func downloadCityMap(_ key: String) {
        // B20: Beijing line map is bundled; never loading.
        mapState[key] = key == "bj" ? "ready" : "loading"
        bridge?.settingsEvaluateJS("window.metroApp && window.metroApp.downloadCityMap('\(key)')", completion: nil)
    }

    func deleteCityMap(_ key: String) {
        bridge?.settingsEvaluateJS("window.metroApp && window.metroApp.deleteCityMap('\(key)')", completion: nil)
        // B20: bundled Beijing seed survives delete.
        mapState[key] = key == "bj" ? "ready" : ""
    }

    /// Beijing 建设图 manual download (Switch City row under
    /// Beijing). Downloads only; never
    /// switches map type. Viewing/search stay gated by
    /// planSearch elsewhere.
    func downloadPlanMap() {
        planMapState = "loading"
        bridge?.settingsEvaluateJS("window.metroApp && window.metroApp.downloadPlanMap && window.metroApp.downloadPlanMap()", completion: nil)
    }

    func deletePlanMap() {
        bridge?.settingsEvaluateJS("window.metroApp && window.metroApp.deletePlanMap && window.metroApp.deletePlanMap()", completion: nil)
        planMapState = ""
    }

    /// Delete every downloaded line map (Switch City 删除所有
    /// 线路图， user 2026-12-13): web clears each city's cache,
    /// rows flip back to 下载. B20: the bundled Beijing map
    /// stays ready, so the count keeps 1.
    func deleteAllMaps() {
        bridge?.settingsEvaluateJS("window.metroApp && window.metroApp.deleteAllMaps()", completion: nil)
        for key in mapState.keys where key != "bj" && mapState[key] == "ready" { mapState[key] = "" }
        mapState["bj"] = "ready"
    }

    func downloadAllMaps() {
        mapDownloadingAll = true
        bridge?.settingsEvaluateJS("window.metroApp && window.metroApp.downloadAllMaps()", completion: nil)
    }

    func setLanguage(_ key: String) {
        guard SettingsLanguage(rawValue: key) != nil else { return }
        langPref = key
        bridge?.settingsApplyLanguage(key) // web setLang() -> langChanged -> native persists
    }

    func setNearbySmart(_ on: Bool) {
        nearbySmart = on
        // The web owns this value; __setNearbySmart calls its setNearbySmart(),
        // which writes localStorage 'metro-nearby-smart'.
        bridge?.settingsEvaluateJS("window.__setNearbySmart && window.__setNearbySmart(\(on))", completion: nil)
    }

    func setBjMapType(_ type: String) {
        // C82: 线路图 ('plan', former 建设图 artwork) always
        // reachable; legacy 'line' lands there too. Only
        // 'track' （配线图， SierraQin original) is the other face.
        let t = (type == "line" || type == "plan") ? "plan" : "track"
        bjMapType = t
        UserDefaults.standard.set(t, forKey: "metro-bj-maptype")
        // Write the web's localStorage too, then run its picker so an
        // already-Beijing map re-applies at once (web pickBjMapType).
        bridge?.settingsEvaluateJS(
            "try{window.localStorage.setItem('metro-bj-maptype','\(t)')}catch(e){};" +
            "window.metroApp && window.metroApp.pickBjMapType && window.metroApp.pickBjMapType('\(t)')",
            completion: nil)
    }

    /// 规划线网图 (2026-12-06, user): switch Beijing to the
    /// 'plan' map type (web downloads beijing/map-plan.svg on
    /// first use and caches it), land on the map tab, close
    /// Settings. View-only in the web (no station layer).
    func openPlanMap() {
        setBjMapType("plan")
        bridge?.settingsEvaluateJS(
            "window.metroApp && window.metroApp.setTab && window.metroApp.setTab('map')",
            completion: nil)
        bridge?.settingsCitySwitched() // dismisses Settings
    }

    func setLiquidGlassEnabled(_ on: Bool) {
        liquidGlassEnabled = on
        GlassSettings.enabled = on // posts glassEnabled/TintChanged -> all surfaces refresh
        bridge?.settingsEvaluateJS(
            "window.__setGlassEnabled && window.__setGlassEnabled(\(on))",
            completion: nil)
    }

    func setLiquidGlassPartialOff(_ off: Bool) {
        liquidGlassPartialOff = off
        GlassSettings.partialOff = off // posts glass notifications -> circles refresh
    }

    func setPlanSearch(_ on: Bool) {
        planSearch = on
        UserDefaults.standard.set(on, forKey: "metro-plan-search")
        bridge?.settingsEvaluateJS(
            "try{window.localStorage.setItem('metro-plan-search','\(on ? "1" : "0")')}catch(e){};" +
            "window.__setPlanSearch && window.__setPlanSearch(\(on))",
            completion: nil)
        // C82: turning 建设图检索 off no longer leaves the
        // 'plan' face — it is the 线路图 now. Construction
        // search/data still gates on the switch elsewhere.
        bridge?.settingsPlanSearchChanged(on)
    }

    func refreshStorefront() {
        Task { @MainActor in
            let chn = await Storefront.current?.countryCode == "CHN"
            storefrontCHN = chn
            UserDefaults.standard.set(chn, forKey: "metro-storefront-chn")
            if chn { SubwaySpotlightIndex.clear() }
        }
    }


    // MARK: - Location / Siri / cache / links

    var locationStatus: CLAuthorizationStatus { CLLocationManager.authorizationStatus() }

    func locationStatusText() -> String {
        switch locationStatus {
        case .authorizedWhenInUse, .authorizedAlways: return t("more.loc.granted")
        case .denied: return t("more.loc.denied")
        case .restricted: return t("more.loc.restricted")
        default: return t("more.loc.unknown")
        }
    }

    func requestLocation() {
        bridge?.settingsRequestLocationPermission()
    }

    func addShortcut(_ id: String) {
        bridge?.settingsPresentShortcut(id)
    }

    func presentAppearance() {
        bridge?.settingsPresentAppearance()
    }

    /// Appearance picker for the pushed Settings page; nil only
    /// if the bridge is not wired yet (page shows blank rather
    /// than crashing).
    func makeAppearanceView(onPageChange: @escaping (String) -> Void) -> AppearanceView? {
        bridge?.settingsMakeAppearanceView(onPageChange: onPageChange)
    }

    /// Refresh the published notification authorization status from
    /// UNUserNotificationCenter (page appear + after a request).
    func refreshNotifStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async { self?.notifStatus = settings.authorizationStatus }
        }
    }

    func notifStatusText() -> String {
        switch notifStatus {
        case .authorized, .provisional, .ephemeral: return t("more.loc.granted")
        case .denied: return t("more.loc.denied")
        default: return t("more.loc.unknown")
        }
    }

    /// Reload the armed last-train alert from the UserDefaults
    /// state SubwayNotify (AppIntents.swift) writes when an
    /// alert is set via Siri: key "metro-lastTrainAlert", fields
    /// station / line / dir / time / date. An alert whose
    /// departure has already passed counts as no alert (and the
    /// stale state is cleared).
    func refreshLastTrainAlert() {
        let key = "metro-lastTrainAlert"
        guard let d = UserDefaults.standard.dictionary(forKey: key),
              let station = d["station"] as? String,
              let line = d["line"] as? String,
              let dir = d["dir"] as? String,
              let time = d["time"] as? String,
              let ts = d["date"] as? Double else {
            lastTrainAlert = nil
            return
        }
        let date = Date(timeIntervalSince1970: ts)
        guard date > Date() else {
            UserDefaults.standard.removeObject(forKey: key)
            lastTrainAlert = nil
            return
        }
        lastTrainAlert = LastTrainAlertState(station: station, line: line,
                                             dir: dir, time: time, date: date)
    }

    /// 关闭 button on the Siri page's alert card: remove the
    /// pending last-train notifications (identifiers match the
    /// ones SubwayNotify schedules) and clear the stored state.
    func cancelLastTrainAlert() {
        if let a = lastTrainAlert {
            UNUserNotificationCenter.current()
                .removePendingNotificationRequests(withIdentifiers: [
                    "lasttrain-warn-\(a.station)-\(a.time)",
                    "lasttrain-now-\(a.station)",
                ])
        }
        UserDefaults.standard.removeObject(forKey: "metro-lastTrainAlert")
        lastTrainAlert = nil
    }

    /// 「开启末班车通知」permission step (26H08): always gives feedback.
    /// notDetermined -> system prompt, then refresh the row status;
    /// already decided (allowed or denied) -> jump to system Settings
    /// where the user can change it. Previously this only prompted
    /// when undecided and silently did nothing once decided.
    /// Completion reports whether notifications may be scheduled now.
    func requestNotif(completion: ((Bool) -> Void)? = nil) {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async { self?.notifStatus = settings.authorizationStatus }
            switch settings.authorizationStatus {
            case .notDetermined:
                center.requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] granted, _ in
                    self?.refreshNotifStatus()
                    DispatchQueue.main.async { completion?(granted) }
                }
            case .authorized, .provisional, .ephemeral:
                DispatchQueue.main.async { completion?(true) }
            default:
                DispatchQueue.main.async {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                    completion?(false)
                }
            }
        }
    }

    /// 「开启末班车通知」row tap (26H08): permission first (prompt
    /// when undecided, system Settings when denied — requestNotif),
    /// then present the 末班车提醒 shortcut's add/run entry
    /// (addShortcut flow; the shortcut asks 线路 then 车站 and arms
    /// the alerts via SubwayNotify).
    func openLastTrainAlertShortcut() {
        requestNotif { [weak self] granted in
            if granted { self?.addShortcut("lastTrainAlert") }
        }
    }

    /// Permission ask for the in-app last-train picker
    /// (2026-12-02, user: 不要跳转快捷指令）: prompt when
    /// undecided, report the outcome, never jump to system
    /// Settings — on denial the switch snaps back off and the
    /// row shows siri.notif.denied. Unlike requestNotif above
    /// (which opens system Settings when already denied).
    func requestNotifPermission(completion: @escaping (Bool) -> Void) {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async { self?.notifStatus = settings.authorizationStatus }
            switch settings.authorizationStatus {
            case .notDetermined:
                center.requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] granted, _ in
                    self?.refreshNotifStatus()
                    DispatchQueue.main.async { completion(granted) }
                }
            case .authorized, .provisional, .ephemeral:
                DispatchQueue.main.async { completion(true) }
            default:
                DispatchQueue.main.async { completion(false) }
            }
        }
    }

    /// Arm a last-train alert picked in-app (Settings 通用
    /// switch, 2026-12-02): the exact line/direction the user
    /// chose, scheduled through the same SubwayNotify logic
    /// as the Siri path (immediate notice + 10-minute warning,
    /// replaces any previously armed alert), then reload the
    /// stored state so the row/switch follow. Completion
    /// reports whether an alert is actually armed now (a
    /// departure too close for the warning stores nothing).
    func armLastTrainAlert(station: String, line: String, dir: String, time: String, date: Date,
                           completion: @escaping (Bool) -> Void) {
        Task { [weak self] in
            await SubwayNotify.armLastTrainAlert(station: station, line: line, dir: dir, time: time, date: date)
            await MainActor.run {
                self?.refreshLastTrainAlert()
                completion(self?.lastTrainAlert != nil)
            }
        }
    }

    func clearCache() {
        bridge?.settingsClearCache()
        // Native briefing/trains caches live in UserDefaults too; clear them.
        // Flow-daily + RemoteData caches included (2026-12-20: they
        // were missed, so 清除缓存 never actually cleared 客流 data
        // and a stale copy survived every clear).
        UserDefaults.standard.removeObject(forKey: "metro-briefing")
        UserDefaults.standard.removeObject(forKey: "metro-trains")
        UserDefaults.standard.removeObject(forKey: "metro-flow-daily")
        for key in UserDefaults.standard.dictionaryRepresentation().keys
        where key.hasPrefix("metro-remote-cache:") {
            UserDefaults.standard.removeObject(forKey: key)
        }
        cacheCleared = true
    }

    /// About page 去评分 row (26A99): system review prompt only;
    /// no external page. The system may choose not to show it.
    func requestReview() {
        if let scene = UIApplication.shared.connectedScenes
            .first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene {
            SKStoreReviewController.requestReview(in: scene)
        }
    }

    /// Numeric App Store ID for the future App Store listing
    /// (预埋，user 2026-12-06): EMPTY until the app is listed.
    /// To enable the App Store update button after listing, fill
    /// in the numeric ID from App Store Connect (the digits after
    /// "id" in https://apps.apple.com/app/id<APPID>) — nothing
    /// else needs changing.
    static let appStoreID = ""

    /// About page 版本更新 alert「去 App Store 更新」button
    /// (pre-buried 2026-12-06): while `appStoreID` is empty the
    /// no App Store page yet, so return false and let the view
    /// show the no-update-available message.
    /// Once the ID is filled in, open the App Store product page
    /// in the App Store app, falling back to the web page.
    @discardableResult
    func openAppStoreUpdate() -> Bool {
        guard !Self.appStoreID.isEmpty else { return false }
        let appURL = URL(string: "itms-apps://apps.apple.com/app/id\(Self.appStoreID)")
        let webURL = URL(string: "https://apps.apple.com/app/id\(Self.appStoreID)")
        if let appURL = appURL, UIApplication.shared.canOpenURL(appURL) {
            bridge?.settingsOpenExternal(appURL, fallback: webURL)
        } else if let webURL = webURL {
            bridge?.settingsOpenExternal(webURL, fallback: nil)
        }
        return true
    }

    /// Cloud version file for the About page 检查更新 (user
    /// 2026-12-06): {"version":"1.0.0","build":"26A24",
    /// "notes":"..."} on test/structure, updated by the maintainer
    /// at each release. Fetched cache-bypassed, like the briefing
    /// and flow-daily refreshes.
    static let versionCheckPath = "web/version.json"

    /// Outcome of one update check, published for AboutView.
    enum UpdateCheckResult: Equatable {
        case newVersion(version: String, build: String, notes: String)
        case upToDate
        case failed
    }

    private struct CloudVersion: Decodable {
        let version: String
        let build: String?
        let notes: String?
    }

    /// About page 版本更新 row: fetch the cloud version file and
    /// compare it with this build. Any fetch/parse failure reports
    /// .failed (never a false "new version").
    func checkForUpdate() {
        guard !updateChecking else { return }
        updateChecking = true
        updateDownloadProgress = DownloadProgressState()
        updateCheckResult = nil
        let localVersion = shortVersion
        let localBuild = buildVersion
        Task { [weak self] in
            let data = await RemoteData.fetch(path: Self.versionCheckPath,
                                              forceRefresh: true, timeout: 20,
                                              progress: { prog in
                DispatchQueue.main.async { self?.updateDownloadProgress = prog }
            }, validate: { (try? JSONDecoder().decode(CloudVersion.self, from: $0)) != nil })
            let result: UpdateCheckResult
            if let data = data,
               let cloud = try? JSONDecoder().decode(CloudVersion.self, from: data),
               !cloud.version.isEmpty {
                result = Self.isNewer(cloudVersion: cloud.version, cloudBuild: cloud.build ?? "",
                                      localVersion: localVersion, localBuild: localBuild)
                    ? .newVersion(version: cloud.version, build: cloud.build ?? "", notes: cloud.notes ?? "")
                    : .upToDate
            } else {
                result = .failed
            }
            DispatchQueue.main.async {
                self?.updateChecking = false
                self?.updateDownloadProgress = nil
                self?.updateCheckResult = result
            }
        }
    }

    /// Cloud wins when its marketing version is higher, or the
    /// versions tie and its build is higher.
    static func isNewer(cloudVersion: String, cloudBuild: String,
                        localVersion: String, localBuild: String) -> Bool {
        let v = compareVersions(cloudVersion, localVersion)
        if v != .orderedSame { return v == .orderedDescending }
        return compareBuilds(cloudBuild, localBuild) == .orderedDescending
    }

    /// Dotted version compare, numeric per segment ("1.9.0" <
    /// "1.10.0"); missing segments count as 0.
    static func compareVersions(_ a: String, _ b: String) -> ComparisonResult {
        let pa = a.split(separator: ".").map { Int($0) ?? 0 }
        let pb = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(pa.count, pb.count) {
            let x = i < pa.count ? pa[i] : 0
            let y = i < pb.count ? pb[i] : 0
            if x != y { return x < y ? .orderedAscending : .orderedDescending }
        }
        return .orderedSame
    }

    /// Apple-train build compare ("26A24"): leading year digits,
    /// then the train letter(s), then the trailing number —
    /// compared in that order (26A9 < 26A24 < 26B01 < 27A01).
    static func compareBuilds(_ a: String, _ b: String) -> ComparisonResult {
        func parts(_ s: String) -> (Int, String, Int) {
            let year = Int(s.prefix(while: { $0.isNumber })) ?? 0
            let rest = s.drop(while: { $0.isNumber })
            let letters = String(rest.prefix(while: { $0.isLetter }))
            let num = Int(rest.drop(while: { $0.isLetter })) ?? 0
            return (year, letters, num)
        }
        let x = parts(a), y = parts(b)
        if x.0 != y.0 { return x.0 < y.0 ? .orderedAscending : .orderedDescending }
        if x.1 != y.1 { return x.1 < y.1 ? .orderedAscending : .orderedDescending }
        if x.2 != y.2 { return x.2 < y.2 ? .orderedAscending : .orderedDescending }
        return .orderedSame
    }

    /// About page 加入QQ群 row (user 2026-12-06, group 619939041):
    /// try the QQ group-card scheme; when QQ is not installed (or
    /// the scheme cannot open), copy the group number instead and
    /// return false so the view shows the copied alert.
    @discardableResult
    func joinQQGroup() -> Bool {
        let group = "619939041"
        let appURL = URL(string: "mqqapi://card/show_pslcard?src_type=internal&version=1&uin=\(group)&card_type=group&source=qrcode")
        if let appURL = appURL, UIApplication.shared.canOpenURL(appURL) {
            bridge?.settingsOpenExternal(appURL, fallback: nil)
            return true
        }
        UIPasteboard.general.string = group
        return false
    }

    /// About page 小红书 row (user 2026-12-06, account 城轨通，
    /// Xiaohongshu ID 5950270134): try the Xiaohongshu profile
    /// scheme; when Xiaohongshu is not installed (or the scheme
    /// cannot open), copy the ID instead and return false so the
    /// view shows the copied alert.
    @discardableResult
    func openXiaohongshu() -> Bool {
        let xhsID = "5950270134"
        let appURL = URL(string: "xhsdiscover://user/\(xhsID)")
        if let appURL = appURL, UIApplication.shared.canOpenURL(appURL) {
            bridge?.settingsOpenExternal(appURL, fallback: nil)
            return true
        }
        UIPasteboard.general.string = xhsID
        return false
    }

    /// About page 微信公众号 row (user 2026-12-06, account 城轨通 app,
    /// WeChat ID Subway-tools-2026): WeChat has no reliable scheme to
    /// open a specific official account, so copy the ID instead and
    /// return false so the view shows the copied alert.
    @discardableResult
    func openWeChatOfficial() -> Bool {
        UIPasteboard.general.string = "Subway-tools-2026"
        return false
    }

    /// About page 抖音交流群 row (user 2026-12-06, group chat
    /// 城轨通 Subway Tools, group number 730396422283): Douyin has
    /// no reliable scheme to open a specific group by number (groups
    /// are joined by searching the number in-app or scanning the
    /// group QR code), so copy the number instead and return false
    /// so the view shows the copied alert.
    @discardableResult
    func joinDouyinGroup() -> Bool {
        UIPasteboard.general.string = "730396422283"
        return false
    }

    /// 联系我们 邮箱 row (user 2026-12-15): open mailto; when no
    /// mail app can handle it, copy the address and return false.
    @discardableResult
    func openEmail(subject: String? = nil) -> Bool {
        let email = "subwaylite.app@gmail.com"
        var comps = URLComponents()
        comps.scheme = "mailto"
        comps.path = email
        if let subject = subject, !subject.isEmpty {
            comps.queryItems = [URLQueryItem(name: "subject", value: subject)]
        }
        if let url = comps.url, UIApplication.shared.canOpenURL(url) {
            bridge?.settingsOpenExternal(url, fallback: nil)
            return true
        }
        UIPasteboard.general.string = email
        return false
    }

    func openDouyin(userID: String) {
        // Same mechanism as the web (template.html openDouyin*): try the
        // Douyin app scheme, fall back to the web search page.
        let appURL = URL(string: "snssdk1128://user/profile/\(userID)")
        let webURL = URL(string: "https://www.douyin.com/search/\(userID)")
        if let appURL = appURL, UIApplication.shared.canOpenURL(appURL) {
            bridge?.settingsOpenExternal(appURL, fallback: webURL)
        } else if let webURL = webURL {
            bridge?.settingsOpenExternal(webURL, fallback: nil)
        }
    }

}

// MARK: - Briefing / trains seed stores
//
// Seeds are the verbatim JSON embedded in SettingsSeedData.swift (the
// JSON files themselves are not bundle resources — build.sh copies only
// web/offline/index.html). Online refresh uses the same URLs as the web
// (briefing via RemoteData, briefingRef branch)
// and caches under the same key names the web uses in localStorage,
// but in UserDefaults (the native store).

struct BriefingItem: Decodable, Identifiable, Hashable {
    let id: String
    let city: String?
    let color: String
    let date: String
    let date_en: String?
    let source: String?
    let source_en: String?
    let title: String
    let title_en: String?
    let summary: String
    let summary_en: String?
    func text(_ zh: String, _ en: String?, lang: SettingsLanguage) -> String {
        lang.usesLatinNames ? (en ?? zh) : zh
    }
}

struct BriefingSeed: Decodable { let items: [BriefingItem]; let updated: String? }

final class BriefingStore: ObservableObject {
    @Published var items: [BriefingItem] = []
    @Published var updated: String = ""
    @Published var refreshing: Bool = false
    @Published var downloadProgress: DownloadProgressState? = nil

    init() {
        loadSeed()
        if let data = UserDefaults.standard.data(forKey: "metro-briefing"),
           let seed = try? JSONDecoder().decode(BriefingSeed.self, from: data), !seed.items.isEmpty {
            items = seed.items
            updated = seed.updated ?? updated
        }
    }

    func loadSeed() {
        guard let data = SettingsSeedData.briefingJSON.data(using: .utf8),
              let seed = try? JSONDecoder().decode(BriefingSeed.self, from: data) else { return }
        if items.isEmpty { items = seed.items }
        if updated.isEmpty { updated = seed.updated ?? "" }
    }

    func items(for cityKey: String) -> [BriefingItem] {
        items.filter { (($0.city ?? String(($0.id).prefix(2))).lowercased() == cityKey) }
    }

    /// Same refresh as the web (template.html refreshBriefing): fetch,
    /// replace, cache. Offline keeps the seed/cached copy. Cache bypass
    /// + in-flight flag mirror FlowStore.refreshDaily (web uses
    /// cache:'no-cache'), so the briefing page's refresh button always
    /// pulls the live file and can't be double-tapped; on failure the
    /// old content stays and the button re-enables (no error UI, same
    /// as before).
    func refresh() {
        guard !refreshing else { return }
        refreshing = true
        downloadProgress = DownloadProgressState()
        Task { [weak self] in
            let data = await RemoteData.fetch(path: "web/briefing.json",
                                              ref: RemoteData.briefingRef,
                                              forceRefresh: true,
                                              progress: { prog in
                DispatchQueue.main.async { self?.downloadProgress = prog }
            }, validate: {
                guard let seed = try? JSONDecoder().decode(BriefingSeed.self, from: $0)
                else { return false }
                return !seed.items.isEmpty
            })
            DispatchQueue.main.async { self?.refreshing = false; self?.downloadProgress = nil }
            guard let data = data,
                  let seed = try? JSONDecoder().decode(BriefingSeed.self, from: data), !seed.items.isEmpty else { return }
            DispatchQueue.main.async {
                self?.items = seed.items
                self?.updated = seed.updated ?? ""
                UserDefaults.standard.set(data, forKey: "metro-briefing")
            }
        }
    }
}


/// Favourite lines (B98, user 2026-12-18): star on the line
/// page, favourites pinned at the top of the line list with
/// a quick entry, and the Settings 车型检索 tile takes the
/// most recently favourited line's colour (white train
/// lines stay). Stored locally only, newest first.
struct FavoriteLine: Codable, Identifiable {
    let city: String
    let lineKey: String
    let name: String
    let colorHex: String
    var id: String { city + "|" + lineKey }
}

@MainActor
final class FavoriteLinesStore: ObservableObject {
    static let shared = FavoriteLinesStore()
    @Published private(set) var items: [FavoriteLine] = []
    private let key = "metro-favorite-lines"
    private init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode(
               [FavoriteLine].self, from: data) {
            items = decoded
        }
    }
    func isFavorite(city: String, lineKey: String) -> Bool {
        items.contains { $0.city == city && $0.lineKey == lineKey }
    }
    func toggle(_ item: FavoriteLine) {
        if isFavorite(city: item.city, lineKey: item.lineKey) {
            items.removeAll { $0.id == item.id }
        } else {
            items.insert(item, at: 0)
        }
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
    func items(forCity city: String) -> [FavoriteLine] {
        items.filter { $0.city == city }
    }
}

/// Favourite stations (user 2026-12-19): star beside the
/// station in search results / station lists, no pinned
/// section. Local only, keyed city + station name.
struct FavoriteStation: Codable, Identifiable {
    let city: String
    let name: String
    var id: String { city + "|" + name }
}

@MainActor
final class FavoriteStationsStore: ObservableObject {
    static let shared = FavoriteStationsStore()
    @Published private(set) var items: [FavoriteStation] = []
    private let key = "metro-favorite-stations"
    private init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode(
               [FavoriteStation].self, from: data) {
            items = decoded
        }
    }
    func isFavorite(city: String, name: String) -> Bool {
        items.contains { $0.city == city && $0.name == name }
    }
    func toggle(city: String, name: String) {
        if isFavorite(city: city, name: name) {
            items.removeAll { $0.city == city && $0.name == name }
        } else {
            items.insert(FavoriteStation(city: city, name: name), at: 0)
        }
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

/// Train search history (B98, user 2026-12-18): recently
/// viewed train models, newest first, capped at 20,
/// stored locally only; clearable from the history sheet.
struct TrainHistoryItem: Codable, Identifiable {
    let cityKey: String
    let cityName: String?
    let model: String
    let line: String
    var id: String { cityKey + "|" + model + "|" + line }
}

@MainActor
final class TrainHistoryStore: ObservableObject {
    static let shared = TrainHistoryStore()
    @Published private(set) var items: [TrainHistoryItem] = []
    private let key = "metro-train-history"
    private init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode(
               [TrainHistoryItem].self, from: data) {
            items = decoded
        }
    }
    func record(_ item: TrainHistoryItem) {
        items.removeAll { $0.id == item.id }
        items.insert(item, at: 0)
        if items.count > 20 { items = Array(items.prefix(20)) }
        save()
    }
    func clear() {
        items = []
        save()
    }
    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

struct TrainEntry: Decodable, Hashable {
    let model: String; let maker: String; let line: String; let spec: String?; let img: String?; let color: String?; let note: String?
    let motor: String?; let signalling: String?; let mt: String?; let power: String?; let opSpeed: String?; let desc: String?; let fleet: String?
    let tractionSystem: String?; let powerSupply: String?; let currentCollection: String?; let gauge: String?; let formationLength: String?; let carWidth: String?; let carHeight: String?; let doorsPerCar: String?; let ratedCapacity: String?; let fixedCapacity: String?; let maxCapacity: String?; let formationDetail: String?; let operatorName: String?

    // Tolerant decode (26C28 fix): research data wrote some
    // opSpeed values as bare numbers (80 instead of "80 km/h"),
    // which failed the WHOLE seed decode and emptied 车型检索
    // (「暂无数据」). Accept string or number for every field so
    // one bad value can never blank the page again.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func flex(_ key: CodingKeys) -> String? {
            if let v = try? c.decodeIfPresent(String.self, forKey: key) { return v }
            if let v = try? c.decodeIfPresent(Double.self, forKey: key) {
                return v == v.rounded() ? String(Int(v)) : String(v)
            }
            return nil
        }
        model = flex(.model) ?? ""
        maker = flex(.maker) ?? ""
        line = flex(.line) ?? ""
        spec = flex(.spec); img = flex(.img); color = flex(.color); note = flex(.note)
        motor = flex(.motor); signalling = flex(.signalling); mt = flex(.mt)
        power = flex(.power); desc = flex(.desc); fleet = flex(.fleet)
        tractionSystem = flex(.tractionSystem); powerSupply = flex(.powerSupply); currentCollection = flex(.currentCollection); gauge = flex(.gauge); formationLength = flex(.formationLength); carWidth = flex(.carWidth); carHeight = flex(.carHeight); doorsPerCar = flex(.doorsPerCar); ratedCapacity = flex(.ratedCapacity); fixedCapacity = flex(.fixedCapacity); maxCapacity = flex(.maxCapacity); formationDetail = flex(.formationDetail); operatorName = flex(.operator)
        if let v = flex(.opSpeed) {
            opSpeed = v.contains("km/h") ? v : v + " km/h"
        } else { opSpeed = nil }
    }
    private enum CodingKeys: String, CodingKey {
        case model, maker, line, spec, img, color, note
        case motor, signalling, mt, power, opSpeed, desc, fleet
        case tractionSystem, powerSupply, currentCollection, gauge, formationLength, carWidth, carHeight, doorsPerCar, ratedCapacity, fixedCapacity, maxCapacity, formationDetail, `operator`
    }
}
struct TrainCity: Decodable, Hashable {
    let key: String; let name: String; let name_en: String?; let trains: [TrainEntry]
}
struct TrainsSeed: Decodable { let cities: [TrainCity]; let updated: String?; let source: String? }

final class TrainsStore: ObservableObject {
    @Published var cities: [TrainCity] = []
    @Published var updated: String = ""

    // Fully offline (user 2026-12-04): bundled seed only — no network
    // refresh, no cached override, so the page opens with no network.
    init() {
        loadSeed()
    }

    func loadSeed() {
        guard let data = SettingsSeedData.trainsJSON.data(using: .utf8),
              let seed = try? JSONDecoder().decode(TrainsSeed.self, from: data) else { return }
        if cities.isEmpty { cities = seed.cities }
        if updated.isEmpty { updated = seed.updated ?? "" }
    }

    /// Same matching as the web (template.html trainResults), scoped to
    /// the current city only (user 2026-12-17 车型检索切换哪座城市只能看
    /// 哪座城市的列车）: strip 地铁/轨道交通/城市轨道交通 + whitespace,
    /// then city-name hit shows the whole city, city+line narrows by
    /// line, else model/maker/line hit — never another city's trains.
    func results(for rawQuery: String, city key: String) -> [(city: TrainCity, trains: [TrainEntry])] {
        var q = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return [] }
        q = q.replacingOccurrences(of: "城市轨道交通", with: "").replacingOccurrences(of: "轨道交通", with: "")
            .replacingOccurrences(of: "地铁", with: "").replacingOccurrences(of: " ", with: "")
        if q.isEmpty { return [] }
        var out: [(TrainCity, [TrainEntry])] = []
        for c in cities where c.key == key {
            let cn = c.name.lowercased(), en = (c.name_en ?? "").lowercased()
            let cityHit = (!cn.isEmpty && cn.contains(q)) || (!en.isEmpty && en.contains(q))
            var trains: [TrainEntry] = []
            if cityHit {
                trains = c.trains
            } else if (!cn.isEmpty && q.contains(cn)) || (!en.isEmpty && q.contains(en)) {
                var rest = q
                if !cn.isEmpty { rest = rest.replacingOccurrences(of: cn, with: "") }
                if !en.isEmpty { rest = rest.replacingOccurrences(of: en, with: "") }
                trains = c.trains.filter { lineMatches(rest, line: $0.line) }
            } else {
                // Paren-insensitive so SFM01B still finds SFM01(B).
                let qp = q.replacingOccurrences(of: "(", with: "").replacingOccurrences(of: ")", with: "")
                    .replacingOccurrences(of: "（", with: "").replacingOccurrences(of: "）", with: "")
                trains = c.trains.filter {
                    var hay = ($0.model + " " + $0.maker + " " + $0.line).lowercased()
                        .replacingOccurrences(of: "(", with: "").replacingOccurrences(of: ")", with: "")
                        .replacingOccurrences(of: "（", with: "").replacingOccurrences(of: "）", with: "")
                    if $0.model == "DKZ5（B）" { hay += " dkz5bg" } // 旧名可搜
                    return hay.contains(qp)
                }
            }
            if !trains.isEmpty { out.append((c, trains)) }
        }
        return out
    }

    private func lineMatches(_ rest: String, line: String) -> Bool {
        // Verbatim web rule (template.html lineMatches): a purely numeric
        // remainder matches only a line whose LEADING number equals it
        // (so "1" does not also match 10/11/12/13/16/17/18/19); otherwise
        // either string containing the other matches.
        let r = rest.lowercased(), l = line.lowercased()
        guard !r.isEmpty, !l.isEmpty else { return false }
        if r.allSatisfy({ $0.isNumber }) {
            let leading = l.prefix(while: { $0.isNumber })
            return !leading.isEmpty && String(leading) == r
        }
        return l.contains(r) || r.contains(l)
    }

    /// Trains of one city (empty when the city has no bundled data).
    func trains(forCity key: String) -> [TrainEntry] {
        cities.first { $0.key == key }?.trains ?? []
    }
}

// MARK: - Passenger flow (客流) seed store
//
// Seed = web/flow.json + web/flow-daily.json (SettingsSeedData).
// Daily figures refresh online from the same jsDelivr URL the web
// uses (template.html loadFlowDaily / manualRefreshFlowDaily), cached
// under the same key name in UserDefaults ('metro-flow-daily').

struct FlowLineAvg: Decodable, Hashable { let line: String; let dailyAvgWan: Double?; let period: String? }
struct FlowBusyStation: Decodable, Hashable { let station: String; let dailyWan: Double?; let period: String? }
struct FlowCity: Decodable, Hashable {
    let key: String
    let city: String?
    let dailyAvgWan: Double?
    let dailyAvgPeriod: String?
    let dailyAvgDerived: Bool?
    let annualYi: Double?
    let annualYear: Int?
    let peakDayWan: Double?
    let peakDayDate: String?
    let lines: [FlowLineAvg]?
    let busiestStations: [FlowBusyStation]?
}
struct FlowSeed: Decodable { let cities: [FlowCity] }
struct FlowDailyLine: Codable, Hashable { let line: String; let dailyWan: Double? }
/// One day of a city's flow history (flow-daily.json `history`,
/// appended daily by the daily-flow-sync cron, last 30 days;
/// 2026-12-06). Feeds the 本周平均客流 row.
struct FlowDailyHistory: Codable, Hashable { let date: String; let dailyWan: Double?; let lines: [FlowDailyLine]? }
struct FlowDailyEntry: Codable, Hashable { let date: String?; let dailyWan: Double?; let source: String?; let lines: [FlowDailyLine]?; let history: [FlowDailyHistory]? }
struct FlowDailySeed: Codable { let updated: String?; let cities: [String: FlowDailyEntry] }

final class FlowStore: ObservableObject {
    @Published var cities: [FlowCity] = []
    @Published var daily: [String: FlowDailyEntry] = [:]
    @Published var refreshing: Bool = false
    @Published var downloadProgress: DownloadProgressState? = nil

    init() {
        if let data = SettingsSeedData.flowJSON.data(using: .utf8),
           let seed = try? JSONDecoder().decode(FlowSeed.self, from: data) {
            cities = seed.cities
        }
        if let data = SettingsSeedData.flowDailyJSON.data(using: .utf8),
           let seed = try? JSONDecoder().decode(FlowDailySeed.self, from: data) {
            daily = seed.cities
        }
        if let data = UserDefaults.standard.data(forKey: "metro-flow-daily"),
           let seed = try? JSONDecoder().decode(FlowDailySeed.self, from: data), !seed.cities.isEmpty {
            // Per-city newest wins (2026-12-20): the bundled seed
            // must not be clobbered by an older cache after an app
            // update, nor a newer cache by the seed.
            daily = Self.merged(current: daily, incoming: seed.cities)
        }
    }

    /// Merge incoming daily entries over current ones city by
    /// city, keeping whichever entry carries the newer data
    /// `date` (ISO strings compare directly; missing date loses).
    /// A stale CDN copy can therefore never roll a city backwards.
    static func merged(current: [String: FlowDailyEntry],
                       incoming: [String: FlowDailyEntry]) -> [String: FlowDailyEntry] {
        var out = current
        for (key, entry) in incoming {
            if let old = out[key], (old.date ?? "") > (entry.date ?? "") { continue }
            out[key] = entry
        }
        return out
    }

    /// Ranked list (web flowList): sorted by daily average desc, rank = position.
    var ranked: [(city: FlowCity, rank: Int)] {
        let sorted = cities.sorted { ($0.dailyAvgWan ?? 0) > ($1.dailyAvgWan ?? 0) }
        return sorted.enumerated().map { (city: $0.element, rank: $0.offset + 1) }
    }

    func city(for key: String) -> (city: FlowCity, rank: Int)? {
        ranked.first(where: { $0.city.key == key })
    }

    func refreshDaily() {
        guard !refreshing else { return }
        refreshing = true
        downloadProgress = DownloadProgressState()
        Task { [weak self] in
            let data = await RemoteData.fetch(path: "web/flow-daily.json",
                                              forceRefresh: true,
                                              progress: { prog in
                DispatchQueue.main.async { self?.downloadProgress = prog }
            }, validate: {
                guard let seed = try? JSONDecoder().decode(FlowDailySeed.self, from: $0)
                else { return false }
                return !seed.cities.isEmpty
            })
            DispatchQueue.main.async { self?.refreshing = false; self?.downloadProgress = nil }
            guard let data = data,
                  let seed = try? JSONDecoder().decode(FlowDailySeed.self, from: data), !seed.cities.isEmpty else { return }
            DispatchQueue.main.async {
                guard let self else { return }
                // Per-city newest wins; only persist when the merged
                // result is at least as new as what was fetched, so
                // the stored cache can never regress either. The
                // merged dictionary is re-encoded from the fetched
                // seed shape when it differs from the raw download.
                let mergedDaily = Self.merged(current: self.daily, incoming: seed.cities)
                self.daily = mergedDaily
                if mergedDaily == seed.cities {
                    UserDefaults.standard.set(data, forKey: "metro-flow-daily")
                } else if let encoded = try? JSONEncoder().encode(
                    FlowDailySeed(updated: seed.updated, cities: mergedDaily)) {
                    UserDefaults.standard.set(encoded, forKey: "metro-flow-daily")
                }
            }
        }
    }
}

// MARK: - Reserved structures (预留检索) seed store
//
// Seed = the reservedData() list from web/template.html (30 Beijing
// + 46 Shanghai + 10 Shenyang + 13 Shenzhen entries; Beijing rows carry no city field). Opened-line chips (names + colours) come from the web's
// own reservedOpenedChips() so colours match the web exactly.

struct ReservedEntry: Decodable, Hashable {
    let city: String?
    let lines: String?
    let station: String
    let reserved: String?
    let location: String?
    let status: String?
}
struct ReservedChip: Decodable, Hashable { let name: String; let color: String; let text: String }

final class ReservedStore: ObservableObject {
    @Published var entries: [ReservedEntry] = []
    @Published var chips: [String: [ReservedChip]] = [:] // "station|lines" -> chips

    /// Seed entries without an instance (native Timetable page's
    /// station reserved section reads the same list).
    static let seedEntries: [ReservedEntry] = {
        guard let data = SettingsSeedData.reservedJSON.data(using: .utf8),
              let list = try? JSONDecoder().decode([ReservedEntry].self, from: data) else { return [] }
        return list
    }()

    init() {
        if let data = SettingsSeedData.reservedJSON.data(using: .utf8),
           let list = try? JSONDecoder().decode([ReservedEntry].self, from: data) {
            entries = list
        }
    }

    /// Sort key for a reserved group header: the first line's
    /// number ("13号线/昌平线" → 13, "4/16号线" → 4); named lines
    /// with no leading number （昌平线） sort last.
    static func lineSortKey(_ lines: String) -> Int {
        var digits = ""
        for ch in lines {
            if ch.isNumber { digits.append(ch) } else { break }
        }
        return Int(digits) ?? Int.max
    }

    /// Grouped + filtered like the web's reservedGroups.
    func groups(query: String, city: String) -> [(lines: String, items: [ReservedEntry])] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = entries.filter { e in
            (e.city ?? "bj") == city && (q.isEmpty || e.station.contains(q) || (e.reserved ?? "").contains(q)
                || (e.lines ?? "").contains(q) || (e.status ?? "").contains(q) || (e.location ?? "").contains(q))
        }
        var order: [String] = []
        var byKey: [String: [ReservedEntry]] = [:]
        for e in filtered {
            let k = e.lines ?? ""
            if byKey[k] == nil { order.append(k); byKey[k] = [] }
            byKey[k]?.append(e)
        }
        // 2026-12-04 (user): groups ordered by line number 1→18,
        // named lines （昌平线） last; multi-line entries sort by
        // their first line. Ties keep data order.
        let sorted = order.enumerated()
            .sorted { (Self.lineSortKey($0.element), $0.offset) < (Self.lineSortKey($1.element), $1.offset) }
            .map { $0.element }
        return sorted.map { (lines: $0, items: byKey[$0] ?? []) }
    }

    /// Opened-line chips with their line colours; the reserved
    /// badge stays grey in the view, after the opened chips.
    /// Compute natively from the bundled Beijing routes table —
    /// asking the web raced its routes load, so every opened
    /// chip fell back to grey (user screenshot 2026-12-08).
    /// The web answer below remains only as a fallback and
    /// never overwrites native chips.
    func fetchChips(city: String, bridge: SettingsBridge?) {
        NativeCityDataCache.shared.load(city) { [weak self] data in
            guard let self = self, let data = data else { return }
            let engine = TransferEngine(data: data, lang: .zhHans)
            for e in self.entries where (e.city ?? "bj") == city {
                self.chips[e.station + "|" + (e.lines ?? "")] = engine.reservedChips(for: e).map {
                    ReservedChip(name: $0.name, color: $0.color, text: $0.text)
                }
            }
        }
        bridge?.settingsEvaluateJS(
            "JSON.stringify((window.metroApp ? window.metroApp.reservedData() : []).filter(function(e){return (e.city||'bj')===window.metroApp.city}).map(function(e){return {station:e.station,lines:e.lines||'',chips:window.metroApp.reservedOpenedChips(e).map(function(c){return {name:c.name,color:c.color,text:c.text}})}}))") { [weak self] result in
            struct Row: Decodable { let station: String; let lines: String; let chips: [ReservedChip] }
            guard let s = result as? String, let data = s.data(using: .utf8),
                  let rows = try? JSONDecoder().decode([Row].self, from: data) else { return }
            DispatchQueue.main.async {
                for r in rows where self?.chips[r.station + "|" + r.lines] == nil {
                    self?.chips[r.station + "|" + r.lines] = r.chips
                }
            }
        }
    }
}
