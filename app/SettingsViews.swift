import SwiftUI
import ActivityKit
import PhotosUI
import UIKit
import WebKit
import SafariServices
import LinkPresentation

// MARK: - Native Settings pages (SDK 27.2 Apple UI, SwiftUI) — 26H08 sync
//
// Structure mirrors the test-line 26H06 web Settings (#moreSheet):
// account card first, then ONE fused card — 切换城市 → 通用 → 定位 →
// 隐私政策 → 功能介绍 → 即将开通 → 里程排名 → 客流 → 信息通知 →
// 车型检索 → 联系我们 → 创作团队 → 关于 (预留检索 moved into 通用,
// 2026-12-13; 信息通知/轨道视野 entries swapped places 2026-12-16,
// 轨道视野 now sits in 通用 where 信息通知 was). Every row is a
// real NavigationLink push (the web's fake-push
// stacking bug cannot occur here). Row icons are the test line's own
// tile artwork (web/seticon-*.b64, decoded by build.sh to
// SetIcon*.png); the formal-line glyph PNGs (SettingsIcon*) remain
// only as a fallback for a row without a seticon. City rows use the
// city logos. Nothing is redrawn. All strings come from
// SettingsStrings (the web I18N triples, verbatim).

extension Color {
    init(hex: String) {
        var h = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if h.hasPrefix("#") { h.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: h).scanHexInt64(&v)
        let r = Double((v >> 16) & 0xFF) / 255, g = Double((v >> 8) & 0xFF) / 255, b = Double(v & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
    /// White or black text on a hex background (same luminance rule as the web's lineTextColor).
    static func textOn(hex: String) -> Color {
        var h = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if h.hasPrefix("#") { h.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: h).scanHexInt64(&v)
        let lum = (0.299 * Double((v >> 16) & 0xFF) + 0.587 * Double((v >> 8) & 0xFF) + 0.114 * Double(v & 0xFF)) / 255
        return lum > 0.6 ? .black : .white
    }
}

/// Format a flow number the way JS prints it (no trailing zeros).
func flowNum(_ v: Double?) -> String {
    guard let v = v else { return "" }
    if v == v.rounded() && abs(v) < 1e15 { return String(Int(v)) }
    var s = String(format: "%.4f", v)
    while s.hasSuffix("0") { s.removeLast() }
    if s.hasSuffix(".") { s.removeLast() }
    return s
}

/// One-click logo stop-loss switch. Operator city logos are shown
/// in the second-level city/data-package selection lists, on the
/// Settings home city row, in the transfer-page header and in the
/// passenger-flow page header (user 2026-12-12 「加上图标」).
/// Flip this single flag to replace every remaining operator logo
/// with an original text badge (city initial) in the next build.
enum CityLogoPolicy {
    static let useOriginalTextBadges = false
}

struct CityLogoImage: View {
    let imageName: String
    var size: CGFloat = 28
    var label: String? = nil
    /// Places outside the logo surfaces above always use the
    /// original text badge instead of an operator logo.
    var forceTextBadge: Bool = false
    /// Transfer-page city capsule (user 2026-12-12): circular
    /// cut-out with no backing disc — the transparent logo sits
    /// directly on the capsule glass, so it adapts to light/dark
    /// mode by itself.
    var circularAdaptive: Bool = false
    /// Switch-city lists (user 2026-12-12: 切换城市图标也适配
    /// 深浅模式): cut-out with no backing plate, opposite-tone
    /// halo shadow so white parts read in light mode and dark
    /// parts in dark mode — same treatment as the map pill.
    var adaptiveCutout: Bool = false
    @Environment(\.colorScheme) private var scheme

    private var badgeText: String {
        let source = (label?.isEmpty == false ? label! : imageName)
        return String(source.prefix(1))
    }

    var body: some View {
        // C71 pink window: Beijing's Temple-of-Heaven
        // mark swaps to the supplied pink artwork on
        // every CityLogoImage surface (home capsule,
        // city-switch lists, Duo side button); outside
        // the window the original logo returns.
        let resolvedName = (imageName == "BeijingLogo"
            && Dec26PinkTheme.active
            && UIImage(named: "BeijingLogoDec26Pink") != nil)
            ? "BeijingLogoDec26Pink" : imageName
        if !forceTextBadge && !CityLogoPolicy.useOriginalTextBadges,
           let img = UIImage(named: resolvedName) {
            if adaptiveCutout {
                Image(uiImage: img)
                    .resizable().scaledToFit()
                    .frame(width: size - 4, height: size - 4)
                    .shadow(color: scheme == .dark
                                ? Color.white.opacity(0.55)
                                : Color.black.opacity(0.35),
                            radius: 1)
                    .frame(width: size, height: size)
            } else if circularAdaptive {
                // No background: the logo asset is already cut out
                // (near-white turned transparent), so clip it to a
                // circle and let the capsule glass show through —
                // light/dark adaptation comes from the capsule.
                Image(uiImage: img)
                    .resizable().scaledToFit()
                    .frame(width: size, height: size)
                    .clipShape(Circle())
            } else {
                // Fidelity-pack logos are transparent, aspect-fit with padding
                // (wide logos like Chongqing/Chengdu are letterboxed, not
                // square). No circular clip — it cut wide logos to a
                // half-disc. White rounded backing keeps dark/white logo
                // parts readable in both colour schemes.
                Image(uiImage: img)
                    .resizable().scaledToFit().frame(width: size, height: size)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
            }
        } else {
            Circle().fill(Color.secondary.opacity(0.18))
                .frame(width: size, height: size)
                .overlay(Text(badgeText).font(.system(size: size * 0.45, weight: .semibold)).foregroundColor(.primary))
        }
    }
}

/// Test-line tile icon (web/seticon-*.b64 -> SetIcon*.png, 28pt,
/// 7pt corner radius like the web's .more-row-icon). Falls back to
/// the formal-line glyph template (SettingsIcon*) when no tile
/// exists for the row. `darkName` swaps by colour scheme.
struct SetIcon: View {
    @Environment(\.colorScheme) private var scheme
    let name: String
    var darkName: String? = nil
    var fallbackGlyph: String? = nil
    var size: CGFloat = 28
    var body: some View {
        let imgName = (scheme == .dark ? (darkName ?? name) : name)
        if let img = UIImage(named: imgName) {
            Image(uiImage: img).resizable().scaledToFit()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        } else if let fb = fallbackGlyph, let img = UIImage(named: fb) {
            Image(uiImage: img).renderingMode(.template)
                .resizable().scaledToFit().frame(width: size, height: size)
                .foregroundColor(scheme == .dark ? Color(hex: "#e9e9ee") : Color(hex: "#3a3a3c"))
        } else {
            Color.clear.frame(width: size, height: size)
        }
    }
}


/// 车型检索 settings tile (B98): white train lines; when a
/// line is favourited the tile takes that line's colour
/// (most recent favourite), otherwise the bundled tile.
struct TrainsSettingsIcon: View {
    @ObservedObject private var favorites = FavoriteLinesStore.shared
    var body: some View {
        // C01 (user 2026-12-18 supplied the white train
        // glyph image; cut out as an alpha template):
        // user glyph at full 28pt tile size; only the tile
        // colour (deep blue #0A2E52 from the user's
        // chart) and the line colour (most recent
        // favourite, white when none) change.
        if let img = UIImage(named: "SettingsIconTrains") {
            Image(uiImage: img).renderingMode(.template)
                .resizable().scaledToFit()
                .frame(width: 28, height: 28)
                .foregroundColor(favorites.items.first.map {
                    Color(hex: $0.colorHex)
                } ?? .white)
                .frame(width: 28, height: 28)
                .background(Color(hex: "#0A2E52"),
                            in: RoundedRectangle(cornerRadius: 7,
                                                 style: .continuous))
        } else {
            SetIcon(name: "SetIconTrains",
                    fallbackGlyph: "SettingsIconTrains")
        }
    }
}

/// BETA pill (web .beta-badge). Orange by default; `grey`
/// matches the web badge (#8e8e93) for 预留检索 (2026-12-13).
struct BetaBadge: View {
    var grey: Bool = false
    var body: some View {
        Text("BETA")
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 5).padding(.vertical, 1)
            .background(grey ? Color(hex: "#8e8e93") : Color.orange)
            .clipShape(Capsule())
    }
}

/// PRO pill (C45, user 2026-12-21): research-oriented
/// advanced features for rail-transit research users.
/// Indigo, distinct from the orange BETA pill; same
/// footprint so rows keep their height.
struct ProBadge: View {
    var body: some View {
        Text("PRO")
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 5).padding(.vertical, 1)
            .background(Color(hex: "#5E5CE6"))
            .clipShape(Capsule())
    }
}

// MARK: - Home

/// B90: settings-home row link. In the tiled split
/// layout the row sets the detail selection (right
/// pane) instead of pushing inside the sidebar
/// column — value links in the sidebar never reached
/// the detail column, so rows looked dead on iPad
/// (user 2026-12-18 通用里一堆行点不进去）. Push
/// layout (onSelect nil) keeps the value link.
struct SettingsNavLink<Label: View>: View {
    let value: SettingsRoute
    var onSelect: ((SettingsRoute) -> Void)? = nil
    var selected: Bool = false
    @ViewBuilder var label: Label
    var body: some View {
        if let onSelect {
            // B91 iPad system-Settings style: sidebar
            // rows sit on the grey sidebar, the
            // selected category gets a grey pill
            // highlight like 通用 in the screenshot.
            Button { onSelect(value) } label: {
                HStack(spacing: 0) {
                    label
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .foregroundColor(.primary)
            .listRowBackground(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(selected
                          ? Color(uiColor: .tertiarySystemFill)
                          : Color.clear)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2))
        } else {
            NavigationLink(value: value) { label }
        }
    }
}

struct SettingsHomeView: View {
    @EnvironmentObject var store: SettingsStore
    var onSelect: ((SettingsRoute) -> Void)? = nil
    var selectedRoute: SettingsRoute? = nil

    var body: some View {
        List {
            // Fused card — row order identical to web 26H06.
            Section {
                SettingsNavLink(value: SettingsRoute.city, onSelect: onSelect, selected: selectedRoute == .city) {
                    HStack(spacing: 12) {
                        CityLogoImage(imageName: SettingsData.cities.first(where: { $0.key == store.city })?.logoImageName ?? "BeijingLogo", label: SettingsData.cityName(store.city, lang: store.effectiveLanguage))
                        Text(SettingsData.cityName(store.city, lang: store.effectiveLanguage))
                    }
                }
                SettingsNavLink(value: SettingsRoute.general, onSelect: onSelect, selected: selectedRoute == .general) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconGeneral", fallbackGlyph: "SettingsIconGeneral")
                        Text(store.t("more.general"))
                    }
                }
                SettingsNavLink(value: SettingsRoute.location, onSelect: onSelect, selected: selectedRoute == .location) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconLocation")
                        Text(store.t("more.loc")).foregroundColor(.primary)
                        Spacer()
                        Text(store.locationStatusText()).foregroundColor(.secondary)
                    }
                }
                SettingsNavLink(value: SettingsRoute.privacy, onSelect: onSelect, selected: selectedRoute == .privacy) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconPrivacy")
                        Text(store.t("more.privacy")).foregroundColor(.primary)
                    }
                }
                SettingsNavLink(value: SettingsRoute.whatsNew, onSelect: onSelect, selected: selectedRoute == .whatsNew) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconFeatures", fallbackGlyph: "SettingsIconWhatsNew")
                        Text(store.t("more.whatsnew.title")).foregroundColor(.primary)
                        Spacer()
                        Text(store.shortVersion).foregroundColor(.secondary)
                    }
                }
                SettingsNavLink(value: SettingsRoute.upcoming, onSelect: onSelect, selected: selectedRoute == .upcoming) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconUpcoming", fallbackGlyph: "SettingsIconUpcoming")
                        Text(store.t("more.upcoming")).foregroundColor(.primary)
                        Spacer()
                        Text(store.t("more.upcoming.count", vars: ["n": "\(SettingsData.upcoming(for: store.city).count)"]))
                            .foregroundColor(.secondary)
                    }
                }
                SettingsNavLink(value: SettingsRoute.ranking, onSelect: onSelect, selected: selectedRoute == .ranking) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconMileage", fallbackGlyph: "SettingsIconRanking")
                        Text(store.t("more.ranking"))
                    }
                }
                SettingsNavLink(value: SettingsRoute.flow, onSelect: onSelect, selected: selectedRoute == .flow) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconFlow")
                        Text(store.t("more.flow"))
                    }
                }
                // 信息通知 (2026-12-06, user): service notices
                // list (same service-alerts.json as the timetable
                // cards), pull-to-refresh. Swapped with 轨道视野
                // 2026-12-16 (user): this row takes 轨道视野's
                // former Settings-home slot, 轨道视野 takes this
                // row's former 通用 slot; rows unchanged.
                SettingsNavLink(value: SettingsRoute.notice, onSelect: onSelect, selected: selectedRoute == .notice) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconNotice")
                        Text(store.t("more.notice")).foregroundColor(.primary)
                    }
                }
                SettingsNavLink(value: SettingsRoute.trains, onSelect: onSelect, selected: selectedRoute == .trains) {
                    HStack(spacing: 12) {
                        TrainsSettingsIcon()
                        Text(store.t("more.trains"))
                    }
                }
                // 2026-12-06 (user): 联系我们 right above 关于; all
                // contact channels live on its page (moved out of
                // About's second group the same day).
                SettingsNavLink(value: SettingsRoute.contact, onSelect: onSelect, selected: selectedRoute == .contact) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconContact")
                        Text(store.t("more.contact"))
                    }
                }
                // 创作团队 (2026-12-13, user): credits page,
                // icon is the user's grey three-people tile
                // (cut out, not redrawn). Sits where 预留检索
                // used to be in row count, so the home still
                // fits one screen.
                SettingsNavLink(value: SettingsRoute.team, onSelect: onSelect, selected: selectedRoute == .team) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconTeam")
                        Text(store.t("more.team")).foregroundColor(.primary)
                    }
                }
                SettingsNavLink(value: SettingsRoute.about, onSelect: onSelect, selected: selectedRoute == .about) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconAbout", fallbackGlyph: "SettingsIconAbout")
                        Text(store.t("more.about"))
                    }
                }
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    if store.locationStatus == .denied || store.locationStatus == .restricted {
                        Text(store.t("more.loc.hint")).font(.footnote)
                    }
                }
            }
            // Tighten row insets so the home still
            // fits one screen without scrolling (user 2026-11-29
            // 「不要上下滑动」).
            .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 20))
        }
        .navigationTitle(store.t("app.name"))
        // C31 iPad: tiled sidebar title inline so
        // 「轻地铁」 sits up by the tab capsule
        // instead of a large-title drop (user
        // 2026-12-19 标题往上一点/整体上移).
        .navigationBarTitleDisplayMode(
            onSelect == nil ? .large : .inline)
        .scrollContentBackground(onSelect == nil ? .automatic : .hidden)
        .background(onSelect == nil ? Color.clear
                    : Color(uiColor: .secondarySystemGroupedBackground))
        .onAppear {
            store.refreshFromWeb()
        }
        .padContentColumn()
    }
}

// MARK: - City switcher (downloaded cities + download mechanism, 26E128 J)

// Language list (2026-11-30): 跟随系统 + the three explicit
// languages, checkmark on the current one. Picking goes through
// store.setLanguage -> web setLang -> langChanged -> native
// persists metro-lang / metro-lang-explicit, so the choice
// survives relaunch (web savedLang + native currentLang both
// restore it). System colours only — follows light/dark.
// LanguagePickerView (renamed 2026-11-30: plain LanguageView
// collides with the UIKit LanguageView: UIView in
// LanguageView.swift, which AppDelegate still uses for the
// web "openLanguage" post).
struct LanguagePickerView: View {
    @EnvironmentObject var store: SettingsStore

    var body: some View {
        List {
            Section {
                langRow(key: "system", title: store.t("more.lang.system"), detail: store.systemLangDisplayName())
                langRow(key: "zh-Hans", title: store.t("more.lang.hans"), detail: nil)
                langRow(key: "zh-Hant", title: store.t("more.lang.hant"), detail: nil)
                langRow(key: "en", title: store.t("more.lang.en"), detail: nil)
                langRow(key: "es-MX", title: store.t("more.lang.es"), detail: nil)
                langRow(key: "ja", title: store.t("more.lang.ja"), detail: nil)
                langRow(key: "de", title: store.t("more.lang.de"), detail: nil)
                langRow(key: "pt-BR", title: store.t("more.lang.pt"), detail: nil)
            }
        }
        .navigationTitle(store.t("more.lang"))
        .padContentColumn()
    }

    private func langRow(key: String, title: String, detail: String?) -> some View {
        Button(action: { store.setLanguage(key) }) {
            HStack(spacing: 12) {
                Text(title).foregroundColor(.primary)
                Spacer()
                if let detail = detail {
                    Text(detail).foregroundColor(.secondary)
                }
                if store.langPref == key {
                    Image(systemName: "checkmark").foregroundColor(.accentColor)
                }
            }
        }
    }
}

/// Shared city search (user 2026-12-13): Settings CityView and
/// the transfer-page city capsule picker both filter with this.
/// The capsule path (TransferCityPickerView) originally never got
/// the search field — only Settings did — so entering from the
/// city pill showed no search box at all.
enum CitySearch {
    /// City search (user 2026-12-13): Chinese name, pinyin,
    /// pinyin initials, English name or city key.
    static let cityPinyin: [String: String] = [
        "bj": "beijing", "sy": "shenyang", "sh": "shanghai", "hb": "haerbin",
        "dl": "dalian", "jh": "jinhua", "cz": "changzhou", "cq": "chongqing",
        "cc": "changchun", "sz": "shenzhen", "cd": "chengdu", "qd": "qingdao",
        "sjz": "shijiazhuang", "tj": "tianjin", "wx": "wuxi", "ly": "luoyang",
        "dg": "dongguan", "ty": "taiyuan", "nt": "nantong", "lz": "lanzhou",
        "hhht": "huhehaote", "tz": "taizhou", "gz": "guangzhou", "nj": "nanjing",
        "wh": "wuhan", "hz": "hangzhou", "zz": "zhengzhou", "xa": "xian",
        "su": "suzhou", "hf": "hefei", "jn": "jinan", "cs": "changsha",
        "fz": "fuzhou", "km": "kunming", "nc": "nanchang", "hk": "xianggang",
        "xz": "xuzhou", "xm": "xiamen", "wuhu": "wuhu", "wz": "wenzhou",
        "wlmq": "wulumuqi", "sx": "shaoxing", "nb": "ningbo", "nn": "nanning",
        "gy": "guiyang", "fs": "foshan", "chuzhou": "chuzhou", "mo": "aomen",
    ]
    static func matches(_ city: SettingsData.City, _ q: String) -> Bool {
        if q.isEmpty { return true }
        let py = cityPinyin[city.key] ?? ""
        // initials: first letter of each pinyin syllable is not
        // stored; the city key serves as the common initials
        // (bj/sh/gz...) and full pinyin covers the rest.
        let hay = [city.nameHans, city.nameHant, city.nameEn.lowercased(),
                   city.nameEn.lowercased().replacingOccurrences(of: " ", with: ""),
                   py, city.key]
        return hay.contains { $0.contains(q) }
    }
    static func filtered(_ query: String) -> [SettingsData.City] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return SettingsData.cities.filter { matches($0, q) }
    }
}

struct CityView: View {
    @EnvironmentObject var store: SettingsStore
    @State private var cityQuery = ""
    @State private var soonNote: String? = nil
    // Beijing 建设图 row is collapsed by default (user
    // 2026-12-17: 切换城市点北京展开/折叠才显示建设图行）:
    // the chevron on the Beijing row (or re-tapping Beijing
    // while it is already the current city) expands it;
    // leaving the page collapses it again.
    @State private var bjPlanExpanded = false

    @State private var confirmDeleteAllMaps = false
    @State private var pollTimer: Timer? = nil

    var body: some View {
        List {
            Section {
                Text(store.t("map.downloadTitle")).font(.headline)
                Button(action: { store.downloadAllMaps() }) {
                    HStack {
                        Text(store.mapDownloadingAll ? store.t("map.downloadingShort") + (store.mapDownloadAllPercentText.isEmpty ? "" : " " + store.mapDownloadAllPercentText) : store.t("map.downloadAll"))
                        Spacer()
                        // Size of the not-yet-downloaded maps (what
                        // tapping would fetch); hidden once all are in.
                        let remaining = store.remainingMapSizeText()
                        if !remaining.isEmpty {
                            Text(remaining).font(.footnote).foregroundColor(.secondary)
                        }
                    }
                }
                .disabled(store.mapDownloadingAll)
                // 删除所有线路图 (user 2026-12-13): red row under
                // 下载全部， confirmation first; hidden when
                // nothing is downloaded.
                if store.downloadedMapCount() > 0 {
                    Button(role: .destructive) { confirmDeleteAllMaps = true } label: {
                        Text(store.t("map.deleteAll")).foregroundColor(.red)
                    }
                    .disabled(store.mapDownloadingAll)
                }
                Text(store.t("map.downloadedCount", vars: ["n": "\(store.downloadedMapCount())"]))
                    .font(.footnote).foregroundColor(.secondary)
            }
            Section(store.t("more.switchCity")) {
                if CitySearch.filtered(cityQuery).isEmpty {
                    Text(store.t("city.noResult")).foregroundColor(.secondary)
                }
                ForEach(CitySearch.filtered(cityQuery), id: \.key) { city in
                    HStack(spacing: 12) {
                        Button(action: {
                            // Every row switches at once (Beijing
                            // included; its map-type choice lives
                            // on the map page) — except re-tapping
                            // Beijing while it is already current
                            // with 建设图检索 on, which expands /
                            // collapses the 建设图 row instead
                            // (user 2026-12-17).
                            if city.key == "bj" && store.planSearch
                                && store.city == "bj" {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    bjPlanExpanded.toggle()
                                }
                            } else {
                                // B48 切换城市动画: same
                                // transaction as the transfer
                                // city picker.
                                withAnimation(.easeInOut(duration: 0.3)) {
                                    store.setCity(city.key)
                                }
                            }
                        }) {
                            HStack(spacing: 12) {
                                CityLogoImage(imageName: city.logoImageName, size: 26, label: store.effectiveLanguage.usesLatinNames ? city.nameEn : (store.effectiveLanguage == .zhHant ? city.nameHant : city.nameHans), adaptiveCutout: true)
                                Text(store.effectiveLanguage.usesLatinNames ? city.nameEn :
                                     (store.effectiveLanguage == .zhHant ? city.nameHant : city.nameHans))
                                    .foregroundColor(.primary)
                                Spacer()
                                if store.city == city.key {
                                    Image(systemName: "checkmark").foregroundColor(.accentColor)
                                        .transition(.scale.combined(with: .opacity))
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        // Plain style so this row button and the
                        // borderless download/delete button beside
                        // it keep separate tap areas in the List
                        // row (same as TransferCityPickerView) —
                        // without it, tapping 删除 on an already-
                        // downloaded map also fired the row switch,
                        // closing Settings and popping the tab bar
                        // over this sub-page.
                        .buttonStyle(.plain)
                        // Map file size (download cost / stored size
                        // once ready), from the bundled manifest.
                        let size = store.mapSizeText(for: city.key)
                        if !size.isEmpty {
                            Text(size).font(.footnote).foregroundColor(.secondary)
                        }
                        downloadButton(for: city.key)
                        // Expand/collapse affordance for the
                        // 建设图 row below (Beijing only, and
                        // only while 建设图检索 is on).
                        if city.key == "bj" && store.planSearch {
                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    bjPlanExpanded.toggle()
                                }
                            } label: {
                                Image(systemName: bjPlanExpanded
                                      ? "chevron.down" : "chevron.right")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundColor(.secondary)
                                    .frame(width: 28, height: 28)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel(store.t("more.planmap"))
                        }
                    }
                    // Beijing 建设图 download row: only while the
                    // 建设图检索 switch is on (off = no construction
                    // content anywhere, same gate as the map-type
                    // menu entry) AND the Beijing row is expanded
                    // (collapsed by default, user 2026-12-17).
                    // The plan map is not a city line map, so
                    // without this row it had no download button
                    // at all — the Beijing row above only shows
                    // one once its line map is ready.
                    if city.key == "bj" && store.planSearch && bjPlanExpanded {
                        HStack(spacing: 12) {
                            Text((store.effectiveLanguage.usesLatinNames ? city.nameEn :
                                  (store.effectiveLanguage == .zhHant ? city.nameHant : city.nameHans))
                                 + " · " + store.t("more.planmap"))
                                .foregroundColor(.primary)
                            Spacer()
                            planDownloadButton()
                        }
                        .padding(.leading, 38)
                    }
                }
            }
            Section(store.t("more.citiesSoon")) {
                ForEach(SettingsData.soonCities.indices, id: \.self) { idx in
                    let city = SettingsData.soonCities[idx]
                    Button(action: {
                        // Web showSoonCity: grey row, tap shows the note 2.5s.
                        soonNote = city.name
                        Task {
                            try? await Task.sleep(nanoseconds: 2_500_000_000)
                            if soonNote == city.name { soonNote = nil }
                        }
                    }) {
                        HStack(spacing: 12) {
                            CityLogoImage(imageName: city.logoStem == "xiongan" ? "XionganLogo" : "", size: 26, label: city.name, forceTextBadge: city.logoStem != "xiongan")
                            Text(city.name).foregroundColor(.secondary)
                        }
                    }
                }
                if let note = soonNote {
                    Text(store.t("more.citiesSoonNote", vars: ["c": note]))
                        .font(.footnote).foregroundColor(.secondary)
                }
            }
        }
        .navigationTitle(store.t("more.switchCity"))
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $cityQuery, placement: .navigationBarDrawer(displayMode: .always), prompt: store.t("city.searchPh"))
        .onChange(of: store.city) { _ in cityQuery = "" }
        .confirmationDialog(store.t("map.deleteAllConfirm"), isPresented: $confirmDeleteAllMaps, titleVisibility: .visible) {
            Button(store.t("map.deleteAll"), role: .destructive) { store.deleteAllMaps() }
            Button(store.t("native.cancel"), role: .cancel) {}
        }
        .onAppear {
            store.fetchMapState()
            // Keep download states fresh while this page is up.
            pollTimer?.invalidate()
            pollTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
                store.fetchMapState()
            }
        }
        .onDisappear {
            pollTimer?.invalidate(); pollTimer = nil
            bjPlanExpanded = false
        }
        // 切换城市也铺满 (2026-12-18): full width on
        // Duo and iPad, sidebar/top bar floats over.
        .padContentColumn(fullBleed: true)
    }

    /// Per-city map button (web .more-city-dl states): ready -> 删除,
    /// loading -> 下载中， error -> 重试， else 下载. B20: Beijing's
    /// line map is bundled in the app, so it gets no download/
    /// delete button at all (web slot rule matches).
    @ViewBuilder
    private func downloadButton(for key: String) -> some View {
        let state = store.mapState[key] ?? ""
        if key != "bj" {
            if state == "ready" {
                Button(store.t("map.delete")) { store.deleteCityMap(key) }
                    .font(.subheadline).foregroundColor(.red)
                    .buttonStyle(.borderless)
            } else if state == "loading" {
                Text(store.t("map.downloadingShort") + ((store.mapBytesProgress[key]?.text.isEmpty == false) ? " " + (store.mapBytesProgress[key]?.text ?? "") : "")).font(.subheadline).foregroundColor(.secondary)
            } else {
                Button(state == "error" ? store.t("map.retry") : store.t("map.download")) {
                    store.downloadCityMap(key)
                }
                .font(.subheadline)
                .buttonStyle(.borderless)
            }
        }
    }

    /// Beijing 建设图 button, same states as the per-city
    /// button but keyed on planMapState / the 'bjplan' byte
    /// progress. Only rendered while planSearch is on (the
    /// row above is gated); tapping downloads/deletes only.
    @ViewBuilder
    private func planDownloadButton() -> some View {
        let state = store.planMapState
        if state == "ready" {
            Button(store.t("map.delete")) { store.deletePlanMap() }
                .font(.subheadline).foregroundColor(.red)
                .buttonStyle(.borderless)
        } else if state == "loading" {
            Text(store.t("map.downloadingShort") + ((store.mapBytesProgress["bjplan"]?.text.isEmpty == false) ? " " + (store.mapBytesProgress["bjplan"]?.text ?? "") : "")).font(.subheadline).foregroundColor(.secondary)
        } else {
            Button(state == "error" ? store.t("map.retry") : store.t("map.download")) {
                store.downloadPlanMap()
            }
            .font(.subheadline)
            .buttonStyle(.borderless)
        }
    }
}

// MARK: - 规划图 (ex-线路图下载, user 2026-12-17 按图改)
//
// Two-level page after the user's screenshots: a searchable
// city list (logo + city name, green 有更新 on the right,
// chevron) and, per city, stacked map cards (cropped preview,
// centred title, 更新： date / 作者： author under it).
// Downloading a card keeps the B18 behaviour exactly: the map
// is rendered to a PNG file and offered through the system
// share sheet （存储到文件）; the Beijing 建设图 and the
// 远期规划建设图 downloads are watermarked, others are not.
// Cards are the maps the app already has — every city's
// 线网图， plus Beijing 配线图， 建设图 (the original planning
// SVG, restored 2026-12-17) and 远期规划建设图 (the user PPT
// image, which appears ONLY on this page, never as the
// line-map menu's 建设图） — no new map artwork is invented.
//
// Metadata (title / updated / author / version) comes from
// the cloud manifest web/plan-maps/manifest.json on
// native-26h (jsDelivr primary, GitHub raw backup, cached in
// Caches/PlanMaps), so a cloud update lands without an app
// update, like 车站档案. Before the first fetch (or offline)
// the seed below stands in: dates are the maps' own verInfo
// dates from web/template.html. Authors are per actual map
// (user 2026-12-17 「不是每个城市作者都闫总，按实际」):
// Beijing network map langonginc / RMP Gallery (RMP
// Gallery beijing entry, user 2026-12-18 「作者看这里」),
// Beijing 建设图 闫总，
// Beijing 配线图 SierraQin (CC0, credited in the SDK list),
// 远期规划建设图 寒 (user 2026-12-18 final credits, seed and
// cloud manifest aligned); other cities' individual authors are
// not in the map files, so author stays blank (never
// invented) and the team credit is RMP Gallery, the source
// those maps came from. Every card carries a team credit
// (user 「每城作者加团队」), shown folded under 作者.
//
// 有更新 (user 2026-12-17 「不显示有更新」「云端换文件才
// 显示有更新」): the label shows ONLY when the cloud
// manifest version for that city differs from the baseline
// version this device has already seen
// (UserDefaults metro-planmap-seen-<city>). No baseline yet
// (first fetch) or seed-only data never shows it — the
// first cloud fetch silently baselines every city, opening
// a city marks its version seen, and only a later cloud
// file change brings the green label back.

struct PlanMapCard: Codable, Identifiable {
    let id: String
    // line / track / plan （建设图） / plan2050 （远期规划建设图，
    // this page only) — also the web export type.
    let type: String
    let titleHans: String
    let titleHant: String
    let titleEn: String
    let updated: String
    let author: String
    /// Team credit shown with the author (folded). Older
    /// cached manifests have no team key — decode as blank.
    let team: String
    let lines: Int
    let stations: Int
    let size: Int
    let path: String
    let ref: String

    enum CodingKeys: String, CodingKey {
        case id, type, titleHans, titleHant, titleEn, updated
        case author, team, lines, stations, size, path, ref
    }

    init(id: String, type: String, titleHans: String,
         titleHant: String, titleEn: String, updated: String,
         author: String, team: String, lines: Int,
         stations: Int, size: Int, path: String, ref: String) {
        self.id = id; self.type = type
        self.titleHans = titleHans; self.titleHant = titleHant
        self.titleEn = titleEn; self.updated = updated
        self.author = author; self.team = team
        self.lines = lines; self.stations = stations
        self.size = size; self.path = path; self.ref = ref
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        type = try c.decode(String.self, forKey: .type)
        titleHans = try c.decode(String.self, forKey: .titleHans)
        titleHant = try c.decode(String.self, forKey: .titleHant)
        titleEn = try c.decode(String.self, forKey: .titleEn)
        updated = try c.decode(String.self, forKey: .updated)
        author = try c.decode(String.self, forKey: .author)
        team = try c.decodeIfPresent(String.self, forKey: .team) ?? ""
        lines = try c.decode(Int.self, forKey: .lines)
        stations = try c.decode(Int.self, forKey: .stations)
        size = try c.decode(Int.self, forKey: .size)
        path = try c.decode(String.self, forKey: .path)
        ref = try c.decode(String.self, forKey: .ref)
    }
}

struct PlanMapCityEntry: Codable {
    let version: String
    let cards: [PlanMapCard]
}

struct PlanMapManifest: Codable {
    let version: Int
    let updated: String
    let cities: [String: PlanMapCityEntry]
}

enum PlanMapStore {
    static let manifestPath = "web/plan-maps/manifest.json"
    static let ref = RemoteData.cardFaceRef

    /// Seed verInfo per city: key:date,lines,stations —
    /// verbatim from web/template.html map.verInfo.
    private static let seedVerInfo =
        "bj:2026-07,27,417;sy:2026-06,6,144;sh:2026-11,22,413;"
        + "hb:2026-08,3,73;dl:2026-11,6,100;jh:2026-11,2,29;"
        + "cz:2026-11,2,43;cq:2026-11,14,282;cc:2026-11,8,142;"
        + "sz:2026-11,17,351;cd:2026-11,17,364;qd:2026-11,8,176;"
        + "sjz:2026-11,3,60;tj:2026-11,12,229;wx:2026-12,5,94;"
        + "ly:2026-11,2,33;dg:2026-12,2,39;ty:2026-12,2,46;"
        + "nt:2026-12,2,43;lz:2026-12,2,27;hhht:2026-12,2,43;"
        + "tz:2026-12,1,15;gz:2026-11,19,317;nj:2026-11,15,263;"
        + "wh:2026-11,13,297;hz:2026-11,12,259;zz:2026-11,13,233;"
        + "xa:2026-11,13,248;su:2026-11,9,235;hf:2026-11,9,204;"
        + "jn:2026-11,6,102;cs:2026-11,7,151;fz:2026-11,6,102;"
        + "km:2026-11,6,103;nc:2026-11,4,113;hk:2026-12,12,98;"
        + "xz:2026-12,4,70;xm:2026-12,5,92;wuhu:2026-12,2,35;"
        + "wz:2026-12,2,36;wlmq:2026-12,3,31;sx:2026-12,3,40;"
        + "nb:2026-12,9,179;nn:2026-12,5,95;gy:2026-12,4,93;"
        + "fs:2026-12,3,75;chuzhou:2026-12,1,10;mo:2026-12,3,15"

    /// City key -> web/<dir>/map.svg directory (same table as
    /// web mapUrlFor).
    private static let dirs: [String: String] = [
        "sy": "shenyang", "sh": "shanghai", "hb": "harbin",
        "dl": "dalian", "jh": "jinhua", "cz": "changzhou",
        "cq": "chongqing", "cc": "changchun", "sz": "shenzhen",
        "cd": "chengdu", "qd": "qingdao", "sjz": "shijiazhuang",
        "tj": "tianjin", "wx": "wuxi", "ly": "luoyang",
        "dg": "dongguan", "ty": "taiyuan", "nt": "nantong",
        "lz": "lanzhou", "hhht": "hohhot", "tz": "taizhou",
        "gz": "guangzhou", "nj": "nanjing", "wh": "wuhan",
        "hz": "hangzhou", "zz": "zhengzhou", "xa": "xian",
        "su": "suzhou", "hf": "hefei", "jn": "jinan",
        "cs": "changsha", "fz": "fuzhou", "km": "kunming",
        "nc": "nanchang", "chuzhou": "chuzhou", "mo": "macau",
        "fs": "foshan", "gy": "guiyang", "nn": "nanning",
        "nb": "ningbo", "sx": "shaoxing", "wlmq": "urumqi",
        "wz": "wenzhou", "wuhu": "wuhu", "xm": "xiamen",
        "xz": "xuzhou", "hk": "hongkong",
    ]

    /// Seed entry for one city (pre-manifest / offline).
    static func seedEntry(_ city: SettingsData.City) -> PlanMapCityEntry {
        var date = "", lines = 0, stations = 0
        for part in seedVerInfo.split(separator: ";") {
            let kv = part.split(separator: ":", maxSplits: 1)
            guard kv.count == 2, String(kv[0]) == city.key else { continue }
            let f = kv[1].split(separator: ",")
            if f.count == 3 {
                date = String(f[0])
                lines = Int(f[1]) ?? 0
                stations = Int(f[2]) ?? 0
            }
        }
        let path = city.key == "bj" ? "web/beijing/map-line.svg"
            : "web/" + (dirs[city.key] ?? city.key) + "/map.svg"
        // Per-actual authors: Beijing network map author is
        // langonginc / RMP Gallery per the RMP Gallery
        // beijing entry (user 2026-12-18); other cities'
        // authors stay blank locally, team RMP Gallery.
        let isBj = city.key == "bj"
        var cards = [PlanMapCard(
            id: city.key + "-line", type: "line",
            titleHans: city.nameHans + "地铁线网图",
            titleHant: city.nameHant + "地鐵線網圖",
            titleEn: city.nameEn + " Metro network map",
            updated: isBj ? "2026-12" : date,
            author: isBj ? "langonginc" : "",
            team: "RMP Gallery",
            lines: lines, stations: stations, size: 0,
            path: path, ref: RemoteData.dataRef)]
        if isBj {
            cards.append(PlanMapCard(
                id: "bj-track", type: "track",
                titleHans: "北京地铁配线图",
                titleHant: "北京地鐵配線圖",
                titleEn: "Beijing Metro track layout",
                updated: "2026-07-14", author: "SierraQin",
                team: "SierraQin/metro",
                lines: 0, stations: 0, size: 0,
                path: "web/vendor/MTR2.8.0.svg", ref: ref))
            // 建设图 restored to the original planning SVG
            // (user 2026-12-17 「改回去」); author 闫总
            // (user 2026-12-18).
            cards.append(PlanMapCard(
                id: "bj-plan", type: "plan",
                titleHans: "北京建设图",
                titleHant: "北京建設圖",
                titleEn: "Beijing construction map",
                updated: "", author: "闫总",
                team: "轻地铁创作团队",
                lines: 0, stations: 0, size: 0,
                path: "web/beijing/map-plan.svg",
                ref: RemoteData.dataRef))
            // 远期规划建设图 (PPT image): only on this page.
            cards.append(PlanMapCard(
                id: "bj-plan2050", type: "plan2050",
                titleHans: "北京远期规划建设图",
                titleHant: "北京遠期規劃建設圖",
                titleEn: "Beijing long-term construction plan 2050+",
                updated: "2026-12-17", author: "寒",
                team: "轻地铁创作团队",
                lines: 0, stations: 0, size: 0,
                path: "web/beijing/map-plan-2050.b64", ref: ref))
        }
        let version = cards.map { $0.updated + ":" + String($0.size) }
            .joined(separator: "|")
        return PlanMapCityEntry(version: version, cards: cards)
    }

    private static func cacheURL() -> URL? {
        guard let caches = FileManager.default.urls(
            for: .cachesDirectory, in: .userDomainMask).first
        else { return nil }
        let dir = caches.appendingPathComponent("PlanMaps",
                                               isDirectory: true)
        try? FileManager.default.createDirectory(
            at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("manifest.json")
    }

    /// Last successfully fetched manifest, if any.
    /// B85: manifest v1 carried swapped Beijing credits
    /// （建设图寒/远期闫总） on device; v2 is the corrected
    /// cloud manifest. Older cached copies are invalid —
    /// seed (correct credits) stands in until v2 lands.
    static let minManifestVersion = 2
    static func cachedManifest() -> PlanMapManifest? {
        guard let url = cacheURL(),
              let data = try? Data(contentsOf: url),
              let m = try? JSONDecoder().decode(
                  PlanMapManifest.self, from: data),
              m.version >= minManifestVersion
        else { return nil }
        return m
    }

    /// Force-refresh the manifest from the cloud; failure
    /// keeps the cached copy (seed covers a cold start).
    static func refreshManifest() async -> PlanMapManifest? {
        // B85: do not take the first host that answers — a
        // stale jsDelivr edge copy (v1, swapped credits)
        // used to win and get written back over the cache,
        // pinning the wrong authors forever. Fetch every
        // host, keep the highest manifest version, and
        // never cache a downgrade.
        var best: (PlanMapManifest, Data)? = nil
        for url in RemoteData.urls(path: manifestPath, ref: ref,
                                   forceRefresh: true) {
            var req = URLRequest(url: url)
            req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            req.timeoutInterval = 15
            req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
            guard let (data, response) = try? await URLSession.shared.data(for: req),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  let m = try? JSONDecoder().decode(
                      PlanMapManifest.self, from: data),
                  m.version >= minManifestVersion
            else { continue }
            if best == nil || m.version > best!.0.version {
                best = (m, data)
            }
            break // v1 stale copies are rejected above; first v2+ wins
        }
        if let (m, data) = best {
            if let dest = cacheURL() {
                try? data.write(to: dest, options: .atomic)
            }
            return m
        }
        return cachedManifest()
    }

    static func entry(_ city: SettingsData.City,
                      manifest: PlanMapManifest?) -> PlanMapCityEntry {
        guard let e = manifest?.cities[city.key] else {
            return seedEntry(city)
        }
        // B85: Beijing credits are settled （线网图
        // langonginc、配线图 SierraQin、建设图闫总、
        // 远期寒） — seed wins over any manifest copy so a
        // stale cloud/cache manifest can never show them
        // swapped again. Other fields stay cloud-driven.
        guard city.key == "bj" else { return e }
        let seed = Dictionary(uniqueKeysWithValues:
            seedEntry(city).cards.map { ($0.id, $0) })
        let cards = e.cards.map { card -> PlanMapCard in
            guard let sc = seed[card.id] else { return card }
            return PlanMapCard(
                id: card.id, type: card.type,
                titleHans: card.titleHans,
                titleHant: card.titleHant, titleEn: card.titleEn,
                updated: card.updated, author: sc.author,
                team: sc.team, lines: card.lines,
                stations: card.stations, size: card.size,
                path: card.path, ref: card.ref)
        }
        return PlanMapCityEntry(version: e.version, cards: cards)
    }

    /// 有更新： only a cloud manifest version that differs
    /// from this device's seen baseline (see header).
    static func seenVersions() -> [String: String] {
        var out: [String: String] = [:]
        for city in SettingsData.cities {
            if let v = UserDefaults.standard.string(
                forKey: "metro-planmap-seen-" + city.key) {
                out[city.key] = v
            }
        }
        return out
    }

    static func hasUpdate(_ city: SettingsData.City,
                          manifest: PlanMapManifest?,
                          seen: String?) -> Bool {
        guard let manifest, let seen,
              let cloud = manifest.cities[city.key] else {
            return false
        }
        return seen != cloud.version
    }

    /// First cloud fetch baselines every city silently, so
    /// 有更新 only appears when the cloud file later changes.
    static func baselineSeen(_ manifest: PlanMapManifest) {
        for (key, entry) in manifest.cities {
            let k = "metro-planmap-seen-" + key
            if UserDefaults.standard.string(forKey: k) == nil {
                UserDefaults.standard.set(entry.version, forKey: k)
            }
        }
    }

    static func markSeen(_ city: SettingsData.City,
                         manifest: PlanMapManifest?) {
        UserDefaults.standard.set(
            entry(city, manifest: manifest).version,
            forKey: "metro-planmap-seen-" + city.key)
    }
}

struct MapDownloadView: View {
    @EnvironmentObject var store: SettingsStore
    @State private var query = ""
    @State private var manifest: PlanMapManifest? =
        PlanMapStore.cachedManifest()
    /// Seen versions snapshot, refreshed on appear so 有更新
    /// labels clear after returning from a city page.
    @State private var seenVersions: [String: String] =
        PlanMapStore.seenVersions()

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                searchField
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 12)
                ForEach(filteredCities, id: \.key) { city in
                    NavigationLink {
                        PlanMapCityView(city: city, manifest: manifest)
                    } label: {
                        cityRow(city)
                    }
                    .buttonStyle(.plain)
                    Divider().padding(.leading, 76)
                }
                if filteredCities.isEmpty {
                    Text(store.t("city.noResult"))
                        .foregroundColor(.secondary)
                        .padding(.top, 40)
                }
                Text(store.t("map.exportDesc"))
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
            }
        }
        .padContentColumn(background: nil)
        .background(Color(uiColor: .systemBackground))
        .navigationTitle(store.t("map.planTitle"))
        .navigationBarTitleDisplayMode(.inline)
        .alert(store.t("map.downloadFailed"), isPresented: $store.mapExportFailed) {
            Button(store.t("map.confirm"), role: .cancel) {}
        }
        .onAppear { seenVersions = PlanMapStore.seenVersions() }
        .task {
            if let m = await PlanMapStore.refreshManifest() {
                PlanMapStore.baselineSeen(m)
                manifest = m
                seenVersions = PlanMapStore.seenVersions()
            }
        }
    }

    /// Search capsule from the screenshot: magnifier +
    /// 城市名·拼音·首字母 placeholder, light-grey fill.
    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.secondary)
            TextField(store.t("map.planSearchPh"), text: $query)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
        .background(Color(uiColor: .secondarySystemFill),
                    in: Capsule())
    }

    private func cityRow(_ city: SettingsData.City) -> some View {
        HStack(spacing: 16) {
            CityLogoImage(imageName: city.logoImageName, size: 44,
                          label: cityName(city), adaptiveCutout: true)
            Text(cityName(city))
                .font(.title3.weight(.semibold))
                .foregroundColor(.primary)
            Spacer()
            if PlanMapStore.hasUpdate(city, manifest: manifest,
                                      seen: seenVersions[city.key]) {
                Text(store.t("map.planHasUpdate"))
                    .font(.subheadline)
                    .foregroundColor(.green)
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundColor(Color(uiColor: .tertiaryLabel))
        }
        .padding(.horizontal, 16)
        .frame(height: 72)
        .contentShape(Rectangle())
    }

    /// Current city first, the rest in the usual city order.
    private var orderedCities: [SettingsData.City] {
        let all = SettingsData.cities
        guard let cur = all.first(where: { $0.key == store.city })
        else { return all }
        return [cur] + all.filter { $0.key != cur.key }
    }

    private var filteredCities: [SettingsData.City] {
        let q = query.lowercased()
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "'", with: "")
        guard !q.isEmpty else { return orderedCities }
        return orderedCities.filter { city in
            let forms = Self.pinyinForms(city)
            let haystacks = [city.nameHans, city.nameHant,
                             city.nameEn.lowercased()
                                .replacingOccurrences(of: " ", with: "")
                                .replacingOccurrences(of: "'", with: "")
                                .replacingOccurrences(of: "’", with: ""),
                             city.key, forms.full, forms.initials]
            return haystacks.contains { $0.contains(q) }
        }
    }

    private func cityName(_ city: SettingsData.City) -> String {
        store.effectiveLanguage.usesLatinNames ? city.nameEn
            : (store.effectiveLanguage == .zhHant ? city.nameHant : city.nameHans)
    }

    /// Toneless pinyin + syllable initials for the city name
    /// （北京 -> beijing / bj), via the system transliteration;
    /// polyphonic city names get their reading pinned.
    static func pinyinForms(_ city: SettingsData.City)
        -> (full: String, initials: String) {
        let pinned: [String: [String]] = [
            "cq": ["chong", "qing"],
            "xm": ["xia", "men"],
            "cc": ["chang", "chun"],
            "hk": ["xiang", "gang"],
            "mo": ["ao", "men"],
        ]
        if let syllables = pinned[city.key] {
            return (syllables.joined(),
                    syllables.compactMap { $0.first }.map(String.init).joined())
        }
        let latin = city.nameHans.applyingTransform(
            StringTransform(rawValue: "Mandarin-Latin"), reverse: false)
            ?? city.nameHans
        let plain = latin.applyingTransform(.stripDiacritics,
                                            reverse: false) ?? latin
        let syllables = plain.lowercased()
            .components(separatedBy: CharacterSet.whitespacesAndNewlines)
            .filter { !$0.isEmpty }
        return (syllables.joined(),
                syllables.compactMap { $0.first }.map(String.init).joined())
    }
}

/// One city's planning-map cards (screenshot 2): cropped
/// preview, centred title, 更新/作者 line, download button.
struct PlanMapCityView: View {
    @EnvironmentObject var store: SettingsStore
    let city: SettingsData.City
    @State private var manifest: PlanMapManifest?
    /// Cards whose 作者 row is expanded (folded by default,
    /// user 2026-12-17 「作者折叠」).
    @State private var authorExpanded: Set<String> = []

    init(city: SettingsData.City, manifest: PlanMapManifest?) {
        self.city = city
        _manifest = State(initialValue: manifest)
    }

    var body: some View {
        let entry = PlanMapStore.entry(city, manifest: manifest)
        ScrollView {
            VStack(spacing: 28) {
                ForEach(entry.cards) { card in
                    cardView(card)
                }
                Text(store.t("map.exportDesc"))
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
        }
        .refreshable {
            // 下拉刷新 manifest（作者/卡片），失败保留旧数据。
            if let m = await PlanMapStore.refreshManifest() {
                manifest = m
                PlanMapStore.markSeen(city, manifest: m)
            }
        }
        .padContentColumn(background: nil)
        .background(Color(uiColor: .systemBackground))
        .navigationTitle(cityName)
        .navigationBarTitleDisplayMode(.inline)
        .alert(store.t("map.downloadFailed"), isPresented: $store.mapExportFailed) {
            Button(store.t("map.confirm"), role: .cancel) {}
        }
        .onAppear {
            PlanMapStore.markSeen(city, manifest: manifest)
        }
        .task {
            // Always refresh, even with a cached manifest: a
            // stale cached copy (e.g. the pre-split Beijing
            // card whose 远期规划 image was still type "plan"
            // pointing at a .b64 file) otherwise pins the
            // page to broken covers forever — the list page
            // refresh alone does not reach an already-pushed
            // city page (user 2026-12-17 「封面呢」).
            if let m = await PlanMapStore.refreshManifest() {
                manifest = m
                PlanMapStore.markSeen(city, manifest: m)
            }
        }
    }

    private var cityName: String {
        store.effectiveLanguage.usesLatinNames ? city.nameEn
            : (store.effectiveLanguage == .zhHant ? city.nameHant : city.nameHans)
    }

    private func cardTitle(_ card: PlanMapCard) -> String {
        if store.effectiveLanguage.usesLatinNames { return card.titleEn }
        return store.effectiveLanguage == .zhHant
            ? card.titleHant : card.titleHans
    }

    /// 更新： {date} — omitted when the manifest has no real
    /// value for it. 作者/团队 live in the folded row below.
    private func cardSubtitle(_ card: PlanMapCard) -> String {
        card.updated.isEmpty ? ""
            : store.t("map.planUpdated", vars: ["d": card.updated])
    }

    /// 作者折叠 (user 2026-12-17): folded by default to a
    /// single 作者 row with a chevron; tapping expands the
    /// actual author and the team credit, tapping again
    /// folds it back. Blank author (other cities) shows the
    /// team only — no author is invented.
    @ViewBuilder
    private func authorRow(_ card: PlanMapCard) -> some View {
        if !card.author.isEmpty || !card.team.isEmpty {
            let expanded = authorExpanded.contains(card.id)
            VStack(spacing: 4) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        if expanded {
                            authorExpanded.remove(card.id)
                        } else {
                            authorExpanded.insert(card.id)
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(store.t("map.planAuthorFold"))
                        Image(systemName: expanded
                              ? "chevron.up" : "chevron.down")
                            .font(.caption.weight(.semibold))
                    }
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if expanded {
                    if !card.author.isEmpty {
                        Text(store.t("map.planAuthor",
                                     vars: ["a": card.author]))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    if !card.team.isEmpty {
                        Text(store.t("map.planTeam",
                                     vars: ["t": card.team]))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
    }

    /// "北京线路图.png" / "北京配线图.png" / "北京建设图.png" /
    /// "北京远期规划建设图.png" in the UI language.
    private func filename(_ card: PlanMapCard) -> String {
        let kind = store.t(card.type == "track" ? "map.type.track"
                           : card.type == "plan" ? "map.type.plan"
                           : card.type == "plan2050"
                               ? "map.type.plan2050"
                               : "map.type.line")
        return cityName + kind + ".png"
    }

    private func cardView(_ card: PlanMapCard) -> some View {
        let busy = store.exportingMapFile == city.key + ":" + card.type
        // 图和底板层次感 (user 2026-12-17): the card sits on
        // a raised backing plate (grouped background, soft
        // shadow), and the preview image is lifted off the
        // plate with its own shadow + hairline edge — three
        // readable layers instead of one flat stack. No
        // download button on the preview's top-right corner
        // any more (user 「去掉右上角下载按钮」); the single
        // download button below is system Liquid Glass
        // (user 「下载按钮液态玻璃」, single layer, follows
        // the one-tap glass switch via adjustableGlass).
        return VStack(spacing: 10) {
            PlanMapPreview(card: card, city: city)
                .aspectRatio(2.35, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(
                            Color(uiColor: .separator).opacity(0.5),
                            lineWidth: 0.5))
                .shadow(color: Color.black.opacity(0.18),
                        radius: 10, y: 4)
            Text(cardTitle(card))
                .font(.title3.weight(.bold))
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)
            if !cardSubtitle(card).isEmpty {
                Text(cardSubtitle(card))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            authorRow(card)
            Button {
                store.exportMapFile(city: city.key, type: card.type,
                                    filename: filename(card))
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.down.circle")
                    Text(busy ? store.t("map.exportDownloading",
                                        vars: ["n": "\(store.exportMapProgress ?? 0)"])
                                : store.t("map.download"))
                }
                .font(.subheadline.weight(.semibold))
                // B85 (user 2026-12-18): download text + icon green.
                .foregroundColor(.green)
                .padding(.horizontal, 22)
                .frame(height: 40)
                .adjustableGlass(in: Capsule(), interactive: true)
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(store.exportingMapFile != nil)
        }
        .padding(14)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: Color.black.opacity(0.10),
                radius: 12, y: 4)
    }
}

/// Cropped card preview. Line/track/建设图 maps are remote
/// SVGs shown cover-cropped in a non-interactive web view;
/// the 远期规划建设图 card is the user-supplied PPT image
/// (base64 JPEG in the repo), decoded natively. A failed
/// preview leaves the city logo placeholder — the download
/// button below the card still works through the web export.
struct PlanMapPreview: View {
    let card: PlanMapCard
    let city: SettingsData.City
    @State private var planImage: UIImage?

    /// Base64 image cards decode natively. Decide by path
    /// extension as well as type: manifests cached by older
    /// builds carry the 远期规划 image as type "plan" with a
    /// .b64 path, and feeding that to the SVG <img> preview
    /// showed a broken-image cover (user 2026-12-17
    /// 「封面呢」).
    private var isBase64Image: Bool {
        card.type == "plan2050" || card.path.hasSuffix(".b64")
    }

    var body: some View {
        ZStack {
            Color(uiColor: .secondarySystemBackground)
            CityLogoImage(imageName: city.logoImageName, size: 56,
                          label: city.nameHans, adaptiveCutout: true)
            if isBase64Image {
                if let planImage {
                    Image(uiImage: planImage)
                        .resizable()
                        .scaledToFill()
                }
            } else if let url = RemoteData.urls(
                        path: card.path, ref: card.ref,
                        forceRefresh: false).first {
                PlanMapSVGPreview(url: url)
            }
        }
        .clipped()
        .task(id: card.id + "|" + card.path) {
            if isBase64Image {
                planImage = await Self.loadPlanImage(card)
            }
        }
    }

    private static func loadPlanImage(_ card: PlanMapCard) async -> UIImage? {
        for url in RemoteData.urls(path: card.path, ref: card.ref,
                                   forceRefresh: false) {
            var req = URLRequest(url: url)
            req.timeoutInterval = 30
            guard let (data, response) = try? await URLSession.shared.data(for: req),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  let text = String(data: data, encoding: .utf8),
                  let jpeg = Data(base64Encoded: text.trimmingCharacters(
                      in: .whitespacesAndNewlines),
                      options: .ignoreUnknownCharacters),
                  let image = UIImage(data: jpeg)
            else { continue }
            return image
        }
        return nil
    }
}

struct PlanMapSVGPreview: UIViewRepresentable {
    let url: URL

    final class Coordinator { var loadedURL: URL? }
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let web = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.isScrollEnabled = false
        web.isUserInteractionEnabled = false
        load(web, context: context)
        return web
    }

    /// Reload when the card's path changes under the same
    /// card id (manifest refresh swapping a stale cached
    /// card for the current one) — a no-op update kept the
    /// old broken cover on screen.
    func updateUIView(_ uiView: WKWebView, context: Context) {
        if context.coordinator.loadedURL != url {
            load(uiView, context: context)
        }
    }

    private func load(_ web: WKWebView, context: Context) {
        context.coordinator.loadedURL = url
        // onerror hides the broken-image glyph; the city
        // logo placeholder behind stays visible instead.
        let html = "<meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">"
            + "<style>html,body{margin:0;padding:0;height:100%;background:transparent}"
            + "img{width:100%;height:100%;object-fit:cover;display:block}</style>"
            + "<img src=\"" + url.absoluteString
            + "\" onerror=\"this.style.display='none'\">"
        web.loadHTMLString(html, baseURL: nil)
    }
}

// MARK: - Appearance (pushed)

/// 外观 page pushed inside the Settings NavigationStack
/// (2026-12-13, user: 把这个按钮和其他按钮改成一样的): the
/// back button and centred title are the system navigation
/// bar's, identical to Siri / 法律声明 / every other sub-page.
/// The page body is the existing native AppearanceView
/// (theme + timed schedule), embedded below the bar. Its
/// inner page （定时切换外观） keeps its back-to-main
/// behaviour: while it is open the
/// system back button is swapped for a same-style toolbar
/// chevron that returns to the appearance main page instead
/// of popping to 通用.
struct AppearancePageView: View {
    @EnvironmentObject var store: SettingsStore
    @State private var page = "main"
    @State private var showGlass = false
    @State private var box = AppearancePickerBox()

    private var title: String {
        switch page {
        case "options": return store.t("more.theme.timed")
        default: return store.t("more.appearance")
        }
    }

    var body: some View {
        AppearancePickerRepresentable(store: store, page: $page, box: box,
                                      onLiquidGlassTap: { showGlass = true })
            // 2026-12-13 fix (user screenshot: 最下面bug — the
            // last row was cut in half with blank space
            // below it): this is a pushed sub-page, so the tab
            // bar is hidden, but hiding it does not release the
            // bottom safe-area inset. SwiftUI clipped this UIKit
            // representable at the safe-area edge, so the
            // picker's scroll viewport ended ~a tab-bar height
            // above the screen bottom and the last row sat on
            // that fold. Extend under the (hidden) bar; the
            // picker's own scroll view + 24pt bottom padding
            // keep the last caption clear of the home indicator.
            .ignoresSafeArea(.container, edges: .bottom)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(page != "main")
            .toolbar {
                if page != "main" {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .cancel) {
                            _ = box.picker?.handleBack()
                        } label: {
                            Label(store.t("search.cancel"),
                                  systemImage: "chevron.left")
                                .labelStyle(.iconOnly)
                                .font(.body.weight(.semibold))
                        }
                    }
                }
            }
        // Liquid Glass entry restored (user 2026-12-16): the
        // row lives inside the picker's scroll content below
        // the caption (a fixed row here overlapped the caption
        // at the scroll fold, user screenshot 2026-12-17);
        // tapping it pushes the one-tap on/off page.
        .navigationDestination(isPresented: $showGlass) {
            LiquidGlassToggleView()
        }
        .padContentColumn(background: nil)
        .background(Color(uiColor: .systemBackground))
    }
}

/// Liquid Glass page: one-tap on/off switch (default on)
/// plus sliders (re-added user 2026-12-20 「给这里面加
/// 几个滑杆」: 总/通用/线路查询 opacity, 时刻表透明度,
/// and 建设地图标识透明度 shown only while 建设图检索
/// is on). Off = app glass controls fall back to ordinary
/// material / solid; the system tab bar is decided by the
/// system and unaffected.
private struct LiquidGlassTopMargin: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.contentMargins(.top, 12, for: .scrollContent)
        } else {
            content
        }
    }
}

struct LiquidGlassToggleView: View {
    @EnvironmentObject var store: SettingsStore
    // Badge-transparency scopes bind straight to the
    // shared glass model / GlassSettings (C44): the
    // three persisted keys live there, not in
    // SettingsStore.
    @ObservedObject private var glass = GlassTintModel.shared

    var body: some View {
        List {
            Section {
                Toggle(isOn: Binding(
                    get: { store.liquidGlassEnabled },
                    set: { store.setLiquidGlassEnabled($0) }
                )) {
                    Text(store.t("more.glass")).foregroundColor(.primary)
                }
            } footer: {
                Text(store.t("more.glass.desc"))
            }
            Section {
                // C72 (user 2026-12-24): 关闭标识比例 row
                // removed; badge ratio stays enhanced-on
                // permanently (GlassSettings.masterEnabled).
                // Labels below read positively — switch ON
                // = that glass is ON (the old 关闭… labels
                // read inverted against isOn).
                glassSwitchRow(
                    title: store.t("more.glass.offBadgeGlass"),
                    isOn: store.glassGeneralOn) {
                        store.setGlassScopeOn(scope: "general", on: $0)
                    }
                glassSwitchRow(
                    title: store.t("more.glass.offTimetableGlass"),
                    isOn: store.glassQueryOn) {
                        store.setGlassScopeOn(scope: "query", on: $0)
                    }
                glassSwitchRow(
                    title: store.t("more.glass.offHomeRatio"),
                    isOn: glass.homeEnabled) {
                        GlassSettings.homeEnabled = $0
                    }
                glassSliderRow(
                    title: store.t("more.glass.master"),
                    value: store.glassMaster) {
                        store.setGlassMaster(percent: $0)
                    }
                glassSliderRow(
                    title: store.t("more.glass.general"),
                    value: store.glassGeneral) {
                        store.setGlass(scope: "general", percent: $0)
                    }
                glassSliderRow(
                    title: store.t("more.glass.query"),
                    value: store.glassQuery) {
                        store.setGlass(scope: "query", percent: $0)
                    }
                glassSliderRow(
                    title: store.t("more.glass.timetable"),
                    value: store.glassTimetableTransparency) {
                        store.setGlassTimetableTransparency(percent: $0)
                    }
                // Badge transparency split into three
                // independent sliders (user 2026-12-21
                // C44): 查询 = search / line-query list
                // badges, 主页 = ride-home badges, 地图 =
                // map / construction-map badges and
                // station labels (third scope presumed).
                // Transparency only — the line-colour
                // tint strength is fixed (09:23 「改的是
                // 透明度，你不应该改染色」). Always shown,
                // not only with 建设图检索.
                glassSliderRow(
                    title: store.t("more.glass.badgeQuery"),
                    value: Int((glass.badgeQueryTransparency
                                * 100).rounded())) {
                        GlassSettings.badgeQueryTransparency =
                            CGFloat($0) / 100
                    }
                glassSliderRow(
                    title: store.t("more.glass.badgeHome"),
                    value: Int((glass.badgeHomeTransparency
                                * 100).rounded())) {
                        GlassSettings.badgeHomeTransparency =
                            CGFloat($0) / 100
                    }
                glassSliderRow(
                    title: store.t("more.glass.badgeMap"),
                    value: Int((glass.badgeMapTransparency
                                * 100).rounded())) {
                        GlassSettings.badgeMapTransparency =
                            CGFloat($0) / 100
                    }
                // 地图站卡透明度 (user 2026-12-22): the
                // station cards (geographic + line map)
                // have their own slider — 地图标识透明度 above is
                // badges/labels and could not make the
                // big card solid enough. Default 60%.
                glassSliderRow(
                    title: store.t("more.glass.mapStationCard"),
                    value: Int((glass.mapStationCardTransparency
                                * 100).rounded())) {
                        GlassSettings.mapStationCardTransparency =
                            CGFloat($0) / 100
                    }
            } footer: {
                Text(store.t("more.glass.hint"))
            }
            .disabled(!store.liquidGlassEnabled)
            // B53 (user 2026-12-17): partial glass off is
            // iOS 26 only — iOS 27 and below 26 do not
            // show this section and are unchanged.
            if GlassSettings.isIOS26 {
                Section {
                    Toggle(isOn: Binding(
                        get: { store.liquidGlassPartialOff },
                        set: { store.setLiquidGlassPartialOff($0) }
                    )) {
                        Text(store.t("more.glass.partial")).foregroundColor(.primary)
                    }
                } footer: {
                    Text(store.t("more.glass.partial.desc"))
                }
            }
        }
        .navigationTitle(store.t("more.glass"))
        .navigationBarTitleDisplayMode(.inline)
        // C45: the master toggle row sat half under the
        // translucent navigation bar (device screenshot);
        // give the list a top scroll-content margin so
        // the first section clears it.
        .modifier(LiquidGlassTopMargin())
        .padContentColumn()
    }

    /// Slider row only: name + percent + slider
    /// (user 2026-12-22 「单独做开关」: the enhanced
    /// switches squeezed into this row overlapped
    /// the percent/slider).
    private func glassSliderRow(
        title: String, value: Int,
        onChange: @escaping (Int) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).foregroundColor(.primary)
                Spacer()
                Text("\(value)%")
                    .monospacedDigit()
                    .foregroundColor(.secondary)
            }
            Slider(
                value: Binding(
                    get: { Double(value) },
                    set: { onChange(Int($0.rounded())) }),
                in: 0...100, step: 1)
        }
        .padding(.vertical, 4)
    }

    /// Each enhanced switch on its OWN row: label
    /// left, switch right, never sharing the slider
    /// row (user 2026-12-22 「单独做开关」). Label
    /// wraps instead of truncating in any language.
    private func glassSwitchRow(
        title: String, isOn: Bool,
        onToggle: @escaping (Bool) -> Void
    ) -> some View {
        Toggle(isOn: Binding(
            get: { isOn }, set: onToggle)
        ) {
            Text(title)
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Holds the embedded picker so the inner-page toolbar button
/// can ask it to step back to its main page.
final class AppearancePickerBox {
    weak var picker: AppearanceView?
}

struct AppearancePickerRepresentable: UIViewRepresentable {
    let store: SettingsStore
    @Binding var page: String
    let box: AppearancePickerBox
    var onLiquidGlassTap: (() -> Void)?

    func makeUIView(context: Context) -> UIView {
        guard let picker = store.makeAppearanceView(onPageChange: { newPage in
            DispatchQueue.main.async { page = newPage }
        }) else { return UIView() }
        picker.onLiquidGlassTap = onLiquidGlassTap
        box.picker = picker
        return picker
    }

    // Theme/schedule changes are applied inside the picker
    // itself (and flip the hosting trait via the store), so
    // SwiftUI updates must not re-configure it — that would
    // reset the checked card / inner page mid-interaction.
    func updateUIView(_ uiView: UIView, context: Context) {}
}

// MARK: - General

struct GeneralView: View {
    @EnvironmentObject var store: SettingsStore
    // 轨道视野 row's trailing updated date (row swapped into
    // 通用 from the Settings home 2026-12-16, user).
    @StateObject private var briefing = BriefingStore()
    // City engine for the armed alert's line badge (same
    // flowLineChip lookup as the Siri page card).
    @State private var engine: TransferEngine?

    var body: some View {
        List {
            // App name/version card first (user 2026-12-07:
            // 放最上面）; download switches right below it.
            Section {
                HStack { Text(store.t("app.name")) }
                HStack {
                    Text(store.t("more.version", vars: ["v": store.shortVersion]))
                        .foregroundColor(.primary)
                    Spacer()
                }
            }
            Section {
                HStack(spacing: 12) {
                    SetIcon(name: "SetIconCellular")
                    Toggle(store.t("more.cellularDl"), isOn: Binding(
                        get: { store.allowCellular },
                        set: { store.setAllowCellular($0) }
                    ))
                }
                HStack(spacing: 12) {
                    SetIcon(name: "SetIconWifi")
                    Toggle(store.t("more.wifiDl"), isOn: Binding(
                        get: { store.allowWifi },
                        set: { store.setAllowWifi($0) }
                    ))
                }
                // 资讯自动刷新 (2026-12-13): the two switches above
                // cover line-map downloads only; automatic
                // briefing / notice / ridership refresh is this
                // separate switch. Manual refresh stays available.
                HStack(spacing: 12) {
                    SetIcon(name: "SetIconBriefing", fallbackGlyph: "SettingsIconBriefing")
                    Toggle(store.t("more.infoRefresh"), isOn: Binding(
                        get: { store.infoRefresh },
                        set: { store.setInfoRefresh($0) }
                    ))
                }
            } footer: {
                Text(store.t("more.download.desc") + " " + store.t("more.infoRefresh.desc"))
            }
            Section {
                // Appearance reuses the existing native AppearanceView
                // (theme + timed schedule), pushed
                // like every other sub-page (2026-12-13, user: 把这个
                // 按钮和其他按钮改成一样的 — it used to be a UIKit
                // overlay with the hand-built sub-view chrome disc).
                NavigationLink(value: SettingsRoute.appearance) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconAppearance")
                        Text(store.t("more.appearance")).foregroundColor(.primary)
                    }
                }
                // Language picker (2026-11-30, user: App 内无法修改
                // 语言）: pushes the language list; the choice goes
                // through store.setLanguage -> web setLang ->
                // langChanged -> native persists metro-lang.
                NavigationLink(value: SettingsRoute.language) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconLanguage")
                        Text(store.t("more.lang")).foregroundColor(.primary)
                        Spacer()
                        Text(store.langDisplayName()).foregroundColor(.secondary)
                    }
                }
                if !store.storefrontCHN {
                NavigationLink(value: SettingsRoute.siri) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconSiri", darkName: "SetIconSiriDark")
                        Text(store.t("more.siri")).foregroundColor(.primary)
                    }
                }
                }
                // 实时测速 (2026-12-06): native GPS speedometer.
                // Entry lives on this secondary page — the
                // Settings home must stay one screen (user
                // rule), and the old toolbox entry was removed
                // in 26A21.
                NavigationLink(value: SettingsRoute.speedometer) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconSpeedometer")
                        Text(store.t("speed.title")).foregroundColor(.primary)
                    }
                }
                // 组件库 entry removed from 通用 (2026-12-15,
                // user 「通用里组件库去掉」). The bundled
                // @centralgo/cgo-ui library and its legal
                // credit stay; only this row is gone.
                // 建设图 BETA entry row removed (2026-12-10,
                // user); the plan map is reached from the
                // line-map type menu. Only the search switch
                // below stays.
                // 建设图检索 (2026-12-10, user; C45
                // 2026-12-21): only with this switch on does
                // plan-map mode add the unopened 22号线/
                // 京雄快线 stations to Transfer/Search/
                // Notes; off = operating network only.
                // Default off. The badge is PRO, not BETA
                // (C43 only added a PRO说明 button on the
                // About page and missed this row): the whole
                // row now pushes the PRO explanation page
                // (ProPlanSearchView) and the switch lives
                // inside that page — the list row shows the
                // current state only, no switch.
                NavigationLink(destination: ProPlanSearchView()) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconPlanMap")
                        HStack(spacing: 6) {
                            Text(store.t("more.plansearch"))
                                .foregroundColor(.primary)
                            ProBadge().fixedSize()
                        }
                        Spacer()
                        Text(store.t(store.planSearch
                                     ? "more.plansearch.state.on"
                                     : "more.plansearch.state.off"))
                            .foregroundColor(.secondary)
                    }
                }
                // 轨道视野: swapped with 信息通知 2026-12-16
                // (user) — this row takes 信息通知's former 通用
                // slot, 信息通知 takes this row's former
                // Settings-home slot; row unchanged (icon,
                // title, trailing updated date, route).
                NavigationLink(value: SettingsRoute.briefing) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconBriefing", fallbackGlyph: "SettingsIconBriefing")
                        Text(store.t("more.briefing")).foregroundColor(.primary)
                        Spacer()
                        Text(briefing.updated).foregroundColor(.secondary)
                    }
                }
                // 票价提示 (2026-12-06, user): per-city fare
                // rules; follows the current city.
                NavigationLink(value: SettingsRoute.fareTip) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconFareTip")
                        Text(store.t("more.faretip")).foregroundColor(.primary)
                    }
                }
                // 特色卡面 (2026-12-14, user: 做一个特色卡面
                // 页面放通用): per-city transit-card designs;
                // icon is the user's purple card tile, cut out
                // by the assistant (web/seticon-cardface.b64).
                NavigationLink(value: SettingsRoute.cardFace) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconCardFace")
                        Text(store.t("more.cardface")).foregroundColor(.primary)
                    }
                }
                // 线路图下载 (2026-12-17, user: 通用加一个线路图
                // 下载； B18 correction: save as a FILE via the
                // system share sheet / 存储到文件， not Photos,
                // not offline-pack management); icon is the
                // user's brown download tile, cut out by the
                // assistant (web/seticon-mapdownload.b64).
                // Beijing also lists 配线图 and 建设图 ·
                // 远期规划2050+ there.
                NavigationLink(value: SettingsRoute.mapDownload) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconMapDownload")
                        HStack(spacing: 6) {
                            Text(store.t("map.planTitle")).foregroundColor(.primary)
                            ProBadge().fixedSize()
                        }
                    }
                }
                // 车站档案 (2026-12-17, user: 不应该在通用吗):
                // archive entry also lives in General, beside
                // 线路图下载; icon is the user's blue folder+gear
                // tile, cut out by the assistant
                // (web/seticon-archive.b64 -> SetIconArchive).
                // Tapping opens the archive list (cloud docs,
                // not bundled); the station-detail entry stays.
                NavigationLink(value: SettingsRoute.stationArchive) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconArchive")
                        HStack(spacing: 6) {
                            Text(store.t("archive.title")).foregroundColor(.primary)
                            ProBadge().fixedSize()
                        }
                    }
                }
                // 预留检索 (2026-12-13, user: 把预留检索放到
                // 通用里边): moved off the Settings home into
                // General; original icon, same ReservedView.
                // Grey BETA badge removed 2026-12-15 (user:
                // 预留检索BETA去掉).
                // 交通函数 (2026-12-19, user): 时刻/票价/舒适度/
                // 运行图与发车间隔/客流与排队/基本图/BPR/广义
                // 费用/调度函数族, one entry with sub-items;
                // icon is the user's calculator tile, cut out
                // by the assistant (web/seticon-trafficfunction.b64).
                NavigationLink(value: SettingsRoute.trafficFunction) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconTrafficFunction")
                        HStack(spacing: 6) {
                            Text("交通函数").foregroundColor(.primary)
                            ProBadge().fixedSize()
                        }
                    }
                }
                // 人工智能 (2026-12-19, user): entry + Key
                // config only; the function itself lives in
                // 备忘录. Icon is the user's grey knot tile,
                // cut out by the assistant (web/seticon-ai.b64).
                // China-storefront gate kept, same as Siri.
                if !store.storefrontCHN {
                NavigationLink(value: SettingsRoute.ai) {
                    HStack(spacing: 12) {
                        AIIcon(size: 28)
                        Text("人工智能").foregroundColor(.primary)
                    }
                }
                }
                NavigationLink(value: SettingsRoute.construction) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconConstruction")
                        HStack(spacing: 6) {
                            Text("建设进度").foregroundColor(.primary)
                            ProBadge().fixedSize()
                        }
                    }
                }
                NavigationLink(value: SettingsRoute.reserved) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconReservedDark", darkName: "SetIconReserved") // C50: restore previous white-tile style in light mode (user: 还是之前的好看)
                        HStack(spacing: 6) {
                            Text(store.t("more.reserved")).foregroundColor(.primary)
                            ProBadge().fixedSize()
                        }
                    }
                }
                // Last-train notification row (2026-12-11,
                // user: 去掉按钮，点进去的二级菜单保留，选择
                // 之后在这块提示）: no switch — tapping the
                // row asks permission, then opens the in-app
                // picker （线路 -> 车站 -> 方向，
                // LastTrainAlertPickerView below) and arms
                // the picked departure directly — no jump to
                // Shortcuts (2026-12-02, user: 不要跳转快捷
                // 指令；the Siri path still arms the same
                // shared state). The armed line + station
                // show on the right of the row; turning off
                // lives at the top of the picker.
                // Pushes the picker as a secondary menu page
                // (2026-12-12, user: 点击进入二级菜单不是卡片） —
                // no sheet/card; permission is asked on the
                // picker page itself.
                NavigationLink(value: SettingsRoute.lastTrainAlert) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconLastTrain")
                        Text(store.t("siri.notif")).foregroundColor(.primary)
                        Spacer()
                        if let alert = store.lastTrainAlert {
                            alertLineBadge(alert.line)
                            Text(alert.station).foregroundColor(.secondary)
                        } else if store.notifStatus == .denied {
                            Text(store.t("siri.notif.denied")).font(.subheadline).foregroundColor(.secondary)
                        }
                    }
                }
            }
            Section {
                Button(action: { store.clearCache() }) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconClearCache")
                        Text(store.t("more.cache")).foregroundColor(.primary)
                        Spacer()
                        if store.cacheCleared {
                            Text(store.t("more.cache.cleared")).foregroundColor(.secondary)
                        }
                        Image(systemName: "chevron.right").font(.footnote).foregroundColor(.secondary)
                    }
                }
            } footer: {
                Text(store.t("more.cache.note")).font(.footnote)
            }
        }
        .navigationTitle(store.t("more.general"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            store.refreshFromWeb()
            if store.infoRefresh { briefing.refresh() }
            store.refreshNotifStatus()
            store.refreshLastTrainAlert()
            NativeCityDataCache.shared.load(store.city) { data in
                if let data = data {
                    engine = TransferEngine(data: data, lang: store.effectiveLanguage)
                }
            }
        }
        .padContentColumn()
    }

    /// Official-colour line badge for the armed alert's line
    /// (same flowLineChip lookup as the Siri page card; unknown
    /// lines get the grey fallback chip). Empty until the city
    /// data loads.
    @ViewBuilder private func alertLineBadge(_ name: String) -> some View {
        if let e = engine {
            let chip = e.flowLineChip(name)
            LineBadgeView(parts: e.badgeParts(lineKey: chip.key,
                                              lineName: chip.key.isEmpty ? name : nil),
                          colorHex: chip.color, textHex: chip.text)
        }
    }
}

// MARK: - 建设图检索 PRO 说明 (C45, user 2026-12-21)

/// PRO explanation page pushed from the 通用
/// 建设图检索 row: what PRO means (advanced features
/// for rail-transit research users), what the switch
/// does, and the switch itself. Pushed with a direct
/// destination link (no SettingsRoute case), like the
/// other in-page pushes in this file.
struct ProPlanSearchView: View {
    @EnvironmentObject var store: SettingsStore

    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    SetIcon(name: "SetIconPlanMap")
                    Text(store.t("more.plansearch"))
                        .foregroundColor(.primary)
                    ProBadge().fixedSize()
                }
                Text(store.t("more.pro.meaning"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Section {
                Toggle(isOn: Binding(
                    get: { store.planSearch },
                    set: { store.setPlanSearch($0) }
                )) {
                    Text(store.t("more.plansearch"))
                        .foregroundColor(.primary)
                }
            } footer: {
                Text(store.t("more.plansearch.desc"))
            }
        }
        .navigationTitle(store.t("more.about.pro"))
        .navigationBarTitleDisplayMode(.inline)
        .padContentColumn()
    }
}

// MARK: - 特色卡面 (transit card designs, 2026-12-14)

/// Current-city transit-card designs (user 2026-12-14
/// 「做一个特色卡面页面放通用」). Beijing shows the two
/// user-supplied commemorative designs (Beijing 22号线粉 /
/// 京雄快线蓝, Shenyang 金色地标, white border cropped,
/// adapted to the 1536x969 frame; artwork is NOT bundled —
/// CardFaceRemote downloads web/cardface-*.b64 on demand
/// (jsDelivr primary, GitHub raw backup) and caches the
/// JPEG in Caches/CardFaces), stacked
/// vertically, each with title + short introduction below
/// and a download button at the card's top-right that
/// saves the 1536x969 image to Photos (add-only). The
/// designs are unofficial concepts, not affiliated with
/// any operator — that declaration lives in the legal
/// notice (agreement.body §4), not on this page
/// (user 2026-12-15). Cities
/// without real card artwork show no placeholder
/// (user 2026-12-15 「没有卡面的不要做」): only
/// 「本城市暂不支持此功能」. Shows only the selected
/// city; switching city switches the card.
struct CardFaceView: View {
    @EnvironmentObject var store: SettingsStore
    @State private var saveMessage: String?
    /// Downloaded/cached artwork by card name; a name in
    /// `failed` finished loading with no image (offline and
    /// not cached) and shows the offline hint in its frame.
    @State private var images: [String: UIImage] = [:]
    @State private var failed: Set<String> = []
    /// 下载按钮百分比 (user 2026-12-20): card currently
    /// being saved to Photos and its real byte-progress
    /// text ("45%", or bytes when no Content-Length);
    /// the button shows it and cannot be re-tapped.
    @State private var savingImage: String?
    @State private var saveProgressText: String = ""

    private var currentCity: SettingsData.City? {
        SettingsData.cities.first { $0.key == store.city }
    }

    /// Commemorative designs by city (user images:
    /// Beijing/Shenyang 2026-12-14/15, 20 more cities + Beijing city card 2026-12-15 (豆包AI生成 watermark cropped out)):
    /// bundled image, title/intro keys.
    private func cards(for cityKey: String)
        -> [(image: String, title: String, desc: String)] {
        switch cityKey {
        case "bj":
            return [("CardFaceBJCITY", "cardface.bjcity.title", "cardface.bjcity.desc"),
                    ("CardFaceBJ22V2", "cardface.bj22.title", "cardface.bj22.desc"),
                    ("CardFaceBJ22Route", "cardface.bj22route.title", "cardface.bj22route.desc")]
        case "sy":
            return [("CardFaceSY", "cardface.sy.title", "cardface.sy.desc")]
        case "sh":
            return [("CardFaceSH", "cardface.sh.title", "cardface.sh.desc"),
                    ("CardFaceSHRED", "cardface.shred.title", "cardface.shred.desc")]
        case "km":
            return [("CardFaceKM", "cardface.km.title", "cardface.km.desc")]
        case "nc":
            return [("CardFaceNC", "cardface.nc.title", "cardface.nc.desc")]
        case "hk":
            return [("CardFaceHK", "cardface.hk.title", "cardface.hk.desc")]
        case "xz":
            return [("CardFaceXZ", "cardface.xz.title", "cardface.xz.desc")]
        case "xm":
            return [("CardFaceXM", "cardface.xm.title", "cardface.xm.desc")]
        case "wuhu":
            return [("CardFaceWUHU", "cardface.wuhu.title", "cardface.wuhu.desc")]
        case "wz":
            return [("CardFaceWZ", "cardface.wz.title", "cardface.wz.desc")]
        case "wlmq":
            return [("CardFaceWLMQ", "cardface.wlmq.title", "cardface.wlmq.desc")]
        case "sx":
            return [("CardFaceSX", "cardface.sx.title", "cardface.sx.desc")]
        case "nb":
            return [("CardFaceNB", "cardface.nb.title", "cardface.nb.desc")]
        case "mo":
            return [("CardFaceMO", "cardface.mo.title", "cardface.mo.desc")]
        case "hb":
            return [("CardFaceHB", "cardface.hb.title", "cardface.hb.desc")]
        case "dl":
            return [("CardFaceDL", "cardface.dl.title", "cardface.dl.desc")]
        case "jh":
            return [("CardFaceJH", "cardface.jh.title", "cardface.jh.desc")]
        case "cz":
            return [("CardFaceCZ", "cardface.cz.title", "cardface.cz.desc")]
        case "cq":
            return [("CardFaceCQ", "cardface.cq.title", "cardface.cq.desc")]
        case "sz":
            return [("CardFaceSZ", "cardface.sz.title", "cardface.sz.desc")]
        case "cc":
            return [("CardFaceCC", "cardface.cc.title", "cardface.cc.desc")]
        case "cd":
            return [("CardFaceCD", "cardface.cd.title", "cardface.cd.desc")]
        case "qd":
            return [("CardFaceQD", "cardface.qd.title", "cardface.qd.desc")]
        case "sjz":
            return [("CardFaceSJZ", "cardface.sjz.title", "cardface.sjz.desc")]
        case "tj":
            return [("CardFaceTJ", "cardface.tj.title", "cardface.tj.desc")]
        case "wx":
            return [("CardFaceWX", "cardface.wx.title", "cardface.wx.desc")]
        case "ly":
            return [("CardFaceLY", "cardface.ly.title", "cardface.ly.desc")]
        case "dg":
            return [("CardFaceDG", "cardface.dg.title", "cardface.dg.desc")]
        case "ty":
            return [("CardFaceTY", "cardface.ty.title", "cardface.ty.desc")]
        case "nt":
            return [("CardFaceNT", "cardface.nt.title", "cardface.nt.desc")]
        case "lz":
            return [("CardFaceLZ", "cardface.lz.title", "cardface.lz.desc")]
        case "hhht":
            return [("CardFaceHHHT", "cardface.hhht.title", "cardface.hhht.desc")]
        case "tz":
            return [("CardFaceTZ", "cardface.tz.title", "cardface.tz.desc")]
        case "gz":
            return [("CardFaceGZ", "cardface.gz.title", "cardface.gz.desc"),
                    ("CardFaceGZ13", "cardface.gz13.title", "cardface.gz13.desc")]
        default:
            return []
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let city = currentCity {
                    if !cards(for: city.key).isEmpty {
                        ForEach(cards(for: city.key), id: \.image) { item in
                            VStack(alignment: .leading, spacing: 8) {
                                imageCard(item.image)
                                Text(store.t(item.title))
                                    .font(.headline)
                                Text(store.t(item.desc))
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                        }
                    } else {
                        Text(store.t("cardface.unsupported"))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 40)
                    }
                }
                if let saveMessage {
                    Text(saveMessage)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 14)
        }
        .padContentColumn(background: nil)
        .background(Color(.systemGroupedBackground))
        .navigationTitle(store.t("more.cardface"))
        .navigationBarTitleDisplayMode(.inline)
        .task(id: store.city) { await loadCards() }
    }

    /// Load the current city's cards: cache hits appear
    /// immediately, misses download (jsDelivr -> raw).
    private func loadCards() async {
        guard let city = currentCity else { return }
        for item in cards(for: city.key) {
            if images[item.image] != nil { continue }
            if let cached = CardFaceRemote.cachedImage(item.image) {
                images[item.image] = cached
                failed.remove(item.image)
            }
        }
        for item in cards(for: city.key) where images[item.image] == nil {
            if let img = await CardFaceRemote.image(item.image) {
                images[item.image] = img
                failed.remove(item.image)
            } else {
                failed.insert(item.image)
            }
        }
    }

    /// Full-width 1536x969 frame per user screenshot
    /// 2026-12-14 (large corners, ~16pt side margins);
    /// download button top-right saves to Photos.
    /// Artwork loads on demand via CardFaceRemote (remote
    /// .b64 -> Caches/CardFaces JPEG); while loading the
    /// frame shows a spinner, and offline-without-cache
    /// shows the cardface.offline hint inside the frame.
    private func imageCard(_ imageName: String) -> some View {
        ZStack(alignment: .topTrailing) {
            // Frame always occupies the 1536x969 card box,
            // so the download button stays top-right even
            // while loading / when offline.
            RoundedRectangle(cornerRadius: 36, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
                .aspectRatio(1536.0 / 969.0, contentMode: .fit)
            if let img = images[imageName] {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .aspectRatio(1536.0 / 969.0, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
                    .accessibilityLabel(store.t("more.cardface"))
            } else if failed.contains(imageName) {
                Text(store.t("cardface.offline"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .aspectRatio(1536.0 / 969.0, contentMode: .fit)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .aspectRatio(1536.0 / 969.0, contentMode: .fit)
            }
            downloadButton(imageName)
        }
        .shadow(color: Color.black.opacity(0.16), radius: 6, y: 3)
    }

    /// Download-to-Photos, unchanged behaviour: saves the
    /// 1536x969 artwork (add-only). Uses the shown/cached
    /// image, downloading first if needed; offline without
    /// cache reports the offline hint instead of failing
    /// silently.
    private func saveCard(_ imageName: String) async {
        // One tap downloads directly; no re-entry while a
        // save is running (button also disables itself).
        guard savingImage == nil else { return }
        savingImage = imageName
        saveProgressText = ""
        defer { savingImage = nil; saveProgressText = "" }
        if let img = images[imageName] ?? CardFaceRemote.cachedImage(imageName) {
            images[imageName] = img
            save(img)
            return
        }
        if let img = await CardFaceRemote.image(imageName, progress: { p in
            DispatchQueue.main.async {
                if !p.text.isEmpty { saveProgressText = p.text }
            }
        }) {
            images[imageName] = img
            failed.remove(imageName)
            save(img)
        } else {
            failed.insert(imageName)
            saveMessage = store.t("cardface.offline")
        }
    }

    /// System-native Liquid Glass round button at the
    /// card's top-right (user 2026-12-15): real
    /// .glassEffect on iOS 26+, ultra-thin material
    /// circle below. Not the adjustable-glass slider —
    /// that page is preview-only.
    private func downloadButton(_ imageName: String) -> some View {
        let busy = savingImage == imageName
        return Button {
            Task { await saveCard(imageName) }
        } label: {
            // 下载中显示真实百分比 (user 2026-12-20):
            // busy swaps the arrow for the byte-progress
            // text in the same glass capsule; cached cards
            // save instantly so this only shows on a real
            // network download.
            Group {
                if busy {
                    Text(saveProgressText.isEmpty
                         ? store.t("map.downloadingShort")
                         : saveProgressText)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                        .padding(.horizontal, 12)
                        .frame(height: 44)
                } else {
                    Image(systemName: "arrow.down")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 44, height: 44)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(savingImage != nil)
        .modifier(CardFaceGlassCircle())
        .padding(14)
        .accessibilityLabel(store.t("cardface.download"))
    }

    private func save(_ image: UIImage) {
        CardFaceSaver.shared.save(image) { ok in
            saveMessage = store.t(ok ? "cardface.saved" : "cardface.failed")
        }
    }

}

private struct CardFaceGlassCircle: ViewModifier {
    @ObservedObject private var glass = GlassTintModel.shared
    func body(content: Content) -> some View {
        // Capsule, not Circle: idle 44x44 renders as the
        // same circle, and the busy percentage text
        // (下载按钮百分比) gets a capsule that fits it.
        if #available(iOS 26.0, *), glass.enabled {
            content.glassEffect(.regular.interactive(), in: Capsule())
        } else {
            content.background(Color.metroWhiteCard, in: Capsule())
        }
    }
}

/// Add-only Photos save for card-face downloads
/// (NSPhotoLibraryAddUsageDescription covers card-face
/// images; never reads the library). Retains itself for
/// the UIKit completion callback.
final class CardFaceSaver: NSObject {
    static let shared = CardFaceSaver()
    private var completion: ((Bool) -> Void)?

    func save(_ image: UIImage, completion: @escaping (Bool) -> Void) {
        self.completion = completion
        UIImageWriteToSavedPhotosAlbum(
            image, self,
            #selector(saved(_:didFinishSavingWithError:contextInfo:)), nil)
    }

    @objc private func saved(_ image: UIImage,
                             didFinishSavingWithError error: Error?,
                             contextInfo: UnsafeRawPointer?) {
        let ok = error == nil
        DispatchQueue.main.async { [completion] in completion?(ok) }
        completion = nil
    }
}


// MARK: - Last-train alert picker (in-app, 2026-12-02)

/// In-app last-train alert picker (2026-12-02, user: 不要跳转
/// 快捷指令）: 线路 -> 车站 -> 方向 from the current city's
/// bundled data (engine line order + ordered stations;
/// directions from the first/last timetable via
/// SubwayTimetable.lastTrainsToday). Picking a direction arms
/// that exact departure through the same SubwayNotify
/// scheduling as the Siri path (SettingsStore.armLastTrainAlert)
/// in place. Turning off lives at the top of the line
/// list (the General row has no switch since 2026-12-11).
struct LastTrainAlertPickerView: View {
    @EnvironmentObject var store: SettingsStore
    let engine: TransferEngine?
    @State private var loadedEngine: TransferEngine?
    @State private var arming = false
    @State private var query = ""
    @State private var stationQuery = ""
    @State private var permissionGranted: Bool?

    private var eng: TransferEngine? { engine ?? loadedEngine }

    var body: some View {
        Group {
            if permissionGranted == false {
                List {
                    Text(store.t("siri.notif.denied")).foregroundColor(.secondary)
                }
            } else if let e = eng {
                lineList(e)
            } else {
                ProgressView()
            }
        }
        .navigationTitle(store.t("siri.notif"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            store.refreshLastTrainAlert()
            if permissionGranted == nil {
                store.requestNotifPermission { granted in
                    permissionGranted = granted
                }
            }
            if eng == nil {
                NativeCityDataCache.shared.load(store.city) { data in
                    if let data = data {
                        loadedEngine = TransferEngine(data: data, lang: store.effectiveLanguage)
                    }
                }
            }
        }
        // Search isolation (user 2026-12-17 搜索只搜当前城市）:
        // a city switch clears both queries and reloads the
        // engine, so no line/station from the old city can
        // surface (or be armed) in the new one.
        .onChange(of: store.city) { newCity in
            query = ""
            stationQuery = ""
            loadedEngine = nil
            NativeCityDataCache.shared.load(newCity) { data in
                if let data = data, store.city == newCity {
                    loadedEngine = TransferEngine(data: data, lang: store.effectiveLanguage)
                }
            }
        }
        .padContentColumn()
    }

    /// Lines of the current city that actually have last-train
    /// data (SubwayTimetable.lineKeys), in engine display order.
    /// Search (2026-12-12, user: 加搜索功能）: typing filters
    /// lines by name and lists matching stations (name /
    /// pinyin / initials, engine.filteredStations) across
    /// lines, each row jumping straight to its directions.
    @ViewBuilder private func lineList(_ e: TransferEngine) -> some View {
        let ttKeys = Set(SubwayTimetable.lineKeys(city: store.city))
        let keys = e.data.lineOrder.filter {
            ttKeys.contains($0) && !(e.data.lines[$0]?.stations.isEmpty ?? true)
        }
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let shownKeys = q.isEmpty ? keys : keys.filter {
            (e.data.lines[$0]?.name ?? $0).localizedCaseInsensitiveContains(q)
                || $0.localizedCaseInsensitiveContains(q)
        }
        List {
            if let alert = store.lastTrainAlert {
                Section {
                    HStack(spacing: 6) {
                        LineBadgeView(parts: e.badgeParts(lineKey: e.flowLineChip(alert.line).key,
                                                          lineName: e.flowLineChip(alert.line).key.isEmpty ? alert.line : nil),
                                      colorHex: e.flowLineChip(alert.line).color,
                                      textHex: e.flowLineChip(alert.line).text)
                        Text(alert.station).foregroundColor(.primary)
                        Text(store.t("siri.notif.current",
                                     vars: ["dir": e.dirStationStr(alert.dir, station: alert.station), "time": alert.time]))
                            .font(.subheadline).foregroundColor(.secondary)
                        Spacer()
                        Button(store.t("siri.notif.off")) {
                            store.cancelLastTrainAlert()
                        }
                        .foregroundColor(.red)
                    }
                }
            }
            if !q.isEmpty {
                Section {
                    ForEach(stationResults(e, query: q, ttKeys: ttKeys), id: \.id) { r in
                        NavigationLink(destination: directionList(e, lineKey: r.lineKey, line: r.line, station: r.station)) {
                            HStack(spacing: 10) {
                                LineBadgeView(parts: e.badgeParts(lineKey: r.lineKey, lineName: nil),
                                              colorHex: r.line.color,
                                              textHex: e.lineTextColor(r.line.color, r.lineKey))
                                Text(r.station).foregroundColor(.primary)
                                Spacer()
                                Text(r.line.name.isEmpty ? r.lineKey : r.line.name)
                                    .font(.subheadline).foregroundColor(.secondary)
                            }
                        }
                    }
                }
            }
            ForEach(shownKeys, id: \.self) { key in
                if let line = e.data.lines[key] {
                    NavigationLink(destination: stationList(e, lineKey: key, line: line)) {
                        HStack(spacing: 10) {
                            LineBadgeView(parts: e.badgeParts(lineKey: key, lineName: nil),
                                          colorHex: line.color,
                                          textHex: e.lineTextColor(line.color, key))
                            Text(line.name.isEmpty ? key : line.name).foregroundColor(.primary)
                        }
                    }
                }
            }
        }
        .searchable(text: $query, prompt: store.t("search.ph"))
        .padContentColumn()
    }

    private struct StationResult: Identifiable {
        var id: String { lineKey + "|" + station }
        var lineKey: String
        var line: TransferLine
        var station: String
    }

    /// Station search rows: one per (station, line with
    /// last-train data), in engine station order.
    private func stationResults(_ e: TransferEngine, query: String, ttKeys: Set<String>) -> [StationResult] {
        var out: [StationResult] = []
        for st in e.filteredStations(query: query) {
            for info in e.stationLines(st.n) where ttKeys.contains(info.key) {
                if let line = e.data.lines[info.key], line.stations.contains(st.n) {
                    out.append(StationResult(lineKey: info.key, line: line, station: st.n))
                }
            }
            if out.count >= 60 { break }
        }
        return out
    }

    @ViewBuilder private func stationList(_ e: TransferEngine, lineKey: String, line: TransferLine) -> some View {
        let q = stationQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let stations = q.isEmpty ? line.stations : line.stations.filter { name in
            e.filteredStations(query: q).contains { $0.n == name }
        }
        List {
            ForEach(stations, id: \.self) { station in
                NavigationLink(destination: directionList(e, lineKey: lineKey, line: line, station: station)) {
                    Text(station).foregroundColor(.primary)
                }
            }
        }
        .searchable(text: $stationQuery, prompt: store.t("search.ph"))
        .padContentColumn()
        .navigationTitle(line.name.isEmpty ? lineKey : line.name)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { stationQuery = "" }
    }

    /// Directions of the picked line at the picked station,
    /// from the first/last timetable (current service day).
    /// Directions whose last train already left are shown
    /// greyed with 末班车已过 and cannot be picked. Picking
    /// arms in place (secondary-menu page, no card to
    /// dismiss) and the row shows 已开启.
    @ViewBuilder private func directionList(_ e: TransferEngine, lineKey: String, line: TransferLine, station: String) -> some View {
        let dirs = SubwayTimetable.lastTrainsToday(city: store.city, station: station, lineKey: lineKey)
        List {
            if dirs.isEmpty {
                Text(store.t("siri.notif.noData")).foregroundColor(.secondary)
            } else {
                ForEach(Array(dirs.enumerated()), id: \.offset) { _, d in
                    let passed = d.date <= Date()
                    let armed = store.lastTrainAlert?.station == station
                        && store.lastTrainAlert?.time == d.time
                        && store.lastTrainAlert?.dir == d.dir
                    Button(action: { arm(station: station, lineKey: lineKey, dir: d.dir, time: d.time, date: d.date) }) {
                        HStack(spacing: 6) {
                            LineBadgeView(parts: e.badgeParts(lineKey: lineKey, lineName: nil),
                                          colorHex: line.color,
                                          textHex: e.lineTextColor(line.color, lineKey))
                            Text(store.t("siri.notif.current", vars: ["dir": e.dirStationStr(d.dir, lineKey: lineKey, station: station), "time": d.time]))
                                .foregroundColor(passed ? .secondary : .primary)
                            Spacer()
                            if armed {
                                Image(systemName: "checkmark").foregroundColor(.blue)
                                Text(store.t("siri.notif.armed")).font(.subheadline).foregroundColor(.secondary)
                            } else if passed {
                                Text(store.t("tr.op.over")).font(.subheadline).foregroundColor(.secondary)
                            }
                        }
                    }
                    .disabled(passed || arming)
                }
            }
        }
        .padContentColumn()
        .navigationTitle(store.t("siri.notif.pickDir"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func arm(station: String, lineKey: String, dir: String, time: String, date: Date) {
        guard !arming else { return }
        arming = true
        // Stored line is the display name, same as the Siri
        // path stores (SubwayTimetable.lineName).
        let lineName = SubwayTimetable.lineName(city: store.city, key: lineKey)
        store.armLastTrainAlert(station: station, line: lineName, dir: dir, time: time, date: date) { _ in
            arming = false
            store.refreshLastTrainAlert()
        }
    }
}

// MARK: - Location (sub-page per 26H06: permission + smart nearby)

struct LocView: View {
    @EnvironmentObject var store: SettingsStore

    var body: some View {
        List {
            Section {
                Button(action: {
                    if store.locationStatus == .denied || store.locationStatus == .restricted {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } else {
                        store.requestLocation()
                    }
                }) {
                    HStack {
                        Text(store.t("more.loc.perm")).foregroundColor(.primary)
                        Spacer()
                        Text(store.locationStatusText()).foregroundColor(.secondary)
                        Image(systemName: "chevron.right").font(.footnote).foregroundColor(.secondary)
                    }
                }
            } footer: {
                if store.locationStatus == .denied || store.locationStatus == .restricted {
                    Text(store.t("more.loc.hint")).font(.footnote)
                }
            }
            Section {
                // Live Activity permission row (2026-12-16
                // user): status is the real system
                // authorization (ActivityAuthorizationInfo,
                // iOS 16.1+; unsupported below), tapping opens
                // this app's system Settings page where the
                // 实时活动 toggle lives. Duo has no Dynamic
                // Island (user 2026-12-18), so on a Duo window
                // the row names only the lock-screen trip
                // surface; other devices keep the island copy,
                // whose footer already covers lock-screen
                // display where no island exists.
                Button(action: {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }) {
                    HStack {
                        Text(store.t(DuoLayout.isDuoWindow
                            ? "privacy.perm.live.duo"
                            : "privacy.perm.live"))
                            .foregroundColor(.primary)
                        Spacer()
                        Text(store.t(PrivacyGate.liveActivityStatusKey()))
                            .foregroundColor(.secondary)
                        Image(systemName: "chevron.right").font(.footnote).foregroundColor(.secondary)
                    }
                }
            } footer: {
                Text(store.t(DuoLayout.isDuoWindow
                    ? "privacy.perm.liveDesc.duo"
                    : "privacy.perm.liveDesc")).font(.footnote)
            }
            Section {
                // Real UISwitch (SwiftUI Toggle). No web slot, no frame
                // sync — the 26E124 slot class of bug cannot occur.
                Toggle(store.t("more.nearbySmart"), isOn: Binding(
                    get: { store.nearbySmart },
                    set: { store.setNearbySmart($0) }
                ))
            } footer: {
                Text(store.t("more.nearbySmart.desc")).font(.footnote)
            }
        }
        .navigationTitle(store.t("more.loc"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { store.refreshFromWeb() }
        .padContentColumn()
    }
}

// MARK: - Legal documents (privacy policy / user agreement / SDK list /
// data sources / copyright — all share the same block format)

/// 组件库 page (user 2026-12-07 "用组件库做页面"): an offline
/// showcase page rendered WITH the bundled @centralgo/cgo-ui Web
/// Components (web/mainsign/cgoui/index.html, Apache-2.0), loaded
/// from the app bundle in a WKWebView. Falls back to the native
/// explanation doc if the bundled page is ever missing.
struct ComponentLibraryView: View {
    @EnvironmentObject var store: SettingsStore

    var body: some View {
        Group {
            if let url = Bundle.main.url(forResource: "index", withExtension: "html",
                                         subdirectory: "web/mainsign/cgoui") {
                ComponentLibraryWebView(url: url)
            } else {
                LegalDocView(bodyKey: "cgoui.body", titleKey: "more.test")
            }
        }
        .navigationTitle(store.t("more.test"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ComponentLibraryWebView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> WKWebView {
        let wv = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        wv.isOpaque = false
        wv.backgroundColor = .clear
        wv.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        return wv
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

/// Privacy policy and legal notice are shown from the
/// built-in on-device texts (user 2026-12-22 「隐私政策和
/// 法律政策本机」): no jump to the official site. The
/// .privacy / .agreement routes render LegalDocView with
/// privacy.body / agreement.body (SettingsHosting), the
/// same bodies the first-launch consent card shows.

struct LegalDocView: View {
    @EnvironmentObject var store: SettingsStore
    let bodyKey: String
    let titleKey: String

    // Document layout (user reference style): large centered title,
    // updated/effective lines, optional intro, then numbered bold
    // section headings with **bold label** markup inside the body.
    private var blocks: [String] {
        store.t(bodyKey)
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private var docTitle: String { blocks.first ?? store.t(titleKey) }
    private var metaLines: [String] {
        (blocks.dropFirst().first ?? "").components(separatedBy: "\n")
    }
    private var restBlocks: [String] { Array(blocks.dropFirst(2)) }

    private func isHeading(_ block: String) -> Bool {
        guard let first = block.first, first.isNumber else { return false }
        return block.contains(". ") || block.contains("．")
    }

    // Parse **bold** segments into a single Text.
    private func richText(_ s: String) -> Text {
        var result = Text("")
        var bold = false
        for part in s.components(separatedBy: "**") {
            if !part.isEmpty {
                result = result + Text(part).fontWeight(bold ? .bold : .regular)
            }
            bold.toggle()
        }
        return result
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(docTitle)
                    .font(.system(size: 24, weight: .bold))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(metaLines.indices, id: \.self) { i in
                        richText(metaLines[i])
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
                ForEach(restBlocks.indices, id: \.self) { i in
                    let block = restBlocks[i]
                    if isHeading(block) {
                        let lines = block.components(separatedBy: "\n")
                        VStack(alignment: .leading, spacing: 6) {
                            Text(lines.first ?? "")
                                .font(.headline)
                                .fontWeight(.bold)
                            if lines.count > 1 {
                                richText(lines.dropFirst().joined(separator: "\n"))
                                    .font(.body)
                                    .lineSpacing(5)
                            }
                        }
                        .padding(.top, 6)
                    } else {
                        richText(block)
                            .font(.body)
                            .lineSpacing(5)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .navigationTitle(store.t(titleKey))
        .navigationBarTitleDisplayMode(.inline)
        .padContentColumn(background: Color(uiColor: .systemBackground))
    }
}

// MARK: - Features （功能介绍）

/// New first-release Features page (user 2026-12-09): the old
/// 功能介绍 list/detail pages are deleted; this single page is
/// written for version 1.0.0, the first release, with no earlier
/// version entries.
struct WhatsNewView: View {
    @EnvironmentObject var store: SettingsStore

    /// One Home-style feature row (user 2026-12-17, Apple “家庭”
    /// 新功能 sheet): orange symbol, bold headline, grey body.
    private struct Row: Identifiable {
        let id: Int
        let icon: String
        let title: String
        let body: String
    }

    /// Icons chosen to fit each feature, in body order: 乘车 /
    /// 线路图 / 搜索 / 车站信息 / 运营信息 / 备忘录 / 系统功能,
    /// then the 如何使用 steps.
    private static let featureIcons = ["tram.fill", "map", "magnifyingglass",
                                       "mappin.and.ellipse", "bell.badge",
                                       "note.text", "square.grid.2x2"]
    private static let stepIcons = ["building.2", "arrow.triangle.swap",
                                    "location", "map"]

    /// Parse more.features.body (intro / 主要功能 bullets / 如何使用
    /// steps) into rows; the copy itself is unchanged.
    private var parsed: (intro: String, features: [Row], stepsTitle: String, steps: [Row]) {
        let lines = store.t("more.features.body")
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
        var intro = ""
        var features: [Row] = []
        var steps: [Row] = []
        var stepsTitle = ""
        var inSteps = false
        for line in lines where !line.isEmpty {
            if line.hasPrefix("·") || line.hasPrefix("•") {
                let text = String(line.dropFirst()).trimmingCharacters(in: .whitespaces)
                let parts = text.components(separatedBy: CharacterSet(charactersIn: "：:"))
                let title = parts.first ?? text
                let body = parts.dropFirst().joined(separator: "：")
                    .trimmingCharacters(in: .whitespaces)
                let icon = Self.featureIcons[min(features.count, Self.featureIcons.count - 1)]
                features.append(Row(id: features.count, icon: icon, title: title, body: body))
            } else if let first = line.first, first.isNumber, line.contains(".") {
                inSteps = true
                let text = line.drop(while: { $0.isNumber || $0 == "." || $0 == " " })
                let icon = Self.stepIcons[min(steps.count, Self.stepIcons.count - 1)]
                steps.append(Row(id: steps.count, icon: icon, title: String(text), body: ""))
            } else if intro.isEmpty {
                intro = line
            } else if !inSteps && features.isEmpty {
                // Section heading （主要功能 / Features): the rows
                // below carry it, no separate label like Home.
                continue
            } else {
                stepsTitle = line
            }
        }
        return (intro, features, stepsTitle, steps)
    }

    @ViewBuilder private func row(_ row: Row) -> some View {
        HStack(alignment: .top, spacing: 18) {
            // B91 (user 2026-12-18 更正）: keep the
            // first screenshot's bare line-icon style
            // and size, colour orange -> blue for the
            // whole page; only the 乘车 train takes
            // the second image's front shape (the
            // code-drawn TrainIcon: rounded front,
            // two windows, bar, headlights, rails),
            // same blue, no pink tile.
            Group {
                if row.icon == "tram.fill" {
                    TrainIcon(color: .blue)
                        .frame(width: 34, height: 34)
                } else {
                    Image(systemName: row.icon)
                        .font(.system(size: 30, weight: .regular))
                        .foregroundColor(.blue)
                }
            }
            .frame(width: 44, alignment: .center)
            .padding(.top, 2)
            VStack(alignment: .leading, spacing: 3) {
                Text(row.title)
                    .font(.system(size: 17, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
                if !row.body.isEmpty {
                    Text(row.body)
                        .font(.system(size: 17))
                        .foregroundColor(.secondary)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
    }

    var body: some View {
        let content = parsed
        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(store.t("wn.homeTitle"))
                        .font(.system(size: 28, weight: .bold))
                    Text(store.t("more.whatsnew.date"))
                        .font(.subheadline).foregroundColor(.secondary)
                    if !content.intro.isEmpty {
                        Text(content.intro)
                            .font(.system(size: 17))
                            .foregroundColor(.secondary)
                            .lineSpacing(3)
                            .padding(.top, 4)
                    }
                }
                ForEach(content.features) { row($0) }
                if !content.steps.isEmpty {
                    if !content.stepsTitle.isEmpty {
                        Text(content.stepsTitle)
                            .font(.system(size: 22, weight: .bold))
                            .padding(.top, 6)
                    }
                    ForEach(content.steps) { row($0) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 36)
            .padding(.top, 28)
            .padding(.bottom, 40)
        }
        .navigationTitle(store.t("more.whatsnew.title"))
        .navigationBarTitleDisplayMode(.inline)
        .padContentColumn(background: Color(uiColor: .systemBackground))
    }
}

struct WhatsNewDetailView: View {
    let release: SettingsData.ReleaseNote

    var body: some View { WhatsNewView() }
}

// MARK: - Upcoming

struct UpcomingView: View {
    @EnvironmentObject var store: SettingsStore
    /// 26C35 menu: 查看全国城市 (all entries grouped by
    /// city) / 查看当前所在市 (the existing page; 当前所在市
    /// = the city selected in the app, store.city).
    @State private var scope: Scope = .current
    enum Scope: Hashable { case all, current }
    private var lines: [SettingsData.UpcomingLine] { SettingsData.upcoming(for: store.city) }
    /// Cities with upcoming entries, in city-list order.
    private var groupedCities: [SettingsData.City] {
        SettingsData.cities.filter {
            !SettingsData.upcoming(for: $0.key).isEmpty
        }
    }

    var body: some View {
        List {
            Section {
                Picker("", selection: $scope) {
                    Text(store.t("more.upcoming.all")).tag(Scope.all)
                    Text(store.t("more.upcoming.current")).tag(Scope.current)
                }
                .pickerStyle(.segmented)
            }
            if scope == .all {
                ForEach(groupedCities, id: \.key) { city in
                    Section(SettingsData.cityName(city.key, lang: store.effectiveLanguage)) {
                        ForEach(SettingsData.upcoming(for: city.key),
                                id: \.key) { line in
                            upcomingRow(line)
                        }
                    }
                }
            } else {
                Section(SettingsData.cityName(store.city, lang: store.effectiveLanguage)) {
                    if lines.isEmpty {
                        Text(store.t("more.upcoming.none")).foregroundColor(.secondary)
                    }
                    ForEach(lines, id: \.key) { line in
                        upcomingRow(line)
                    }
                }
            }
            if scope == .all || store.city == "bj" {
                Section { Text(store.t("upcoming.note.bjjx")).font(.footnote).foregroundColor(.secondary) }
            }
            if scope == .all || store.city == "sh" {
                Section { Text(store.t("upcoming.note.sh22")).font(.footnote).foregroundColor(.secondary) }
            }
        }
        .navigationTitle(store.t("more.upcoming"))
        .navigationBarTitleDisplayMode(.inline)
        .padContentColumn()
    }

    private func upcomingRow(_ line: SettingsData.UpcomingLine) -> some View {
        HStack(spacing: 12) {
            LineBadgeView(parts: badgeParts(for: line),
                          colorHex: line.colorHex,
                          textHex: badgeTextHex(for: line))
            VStack(alignment: .leading, spacing: 2) {
                Text(store.t("upcoming.\(line.key)")).font(.headline)
                Text(metaText(for: line)).font(.subheadline).foregroundColor(.secondary)
            }
            Spacer()
            Text(store.t("upcoming.date.\(line.dateKey)"))
                .font(.subheadline).foregroundColor(.secondary)
        }
        .padding(.vertical, 2)
    }

    /// Official badge parts for an upcoming line (user 2026-12-02:
    /// same plates as the rest of the app, e.g. Beijing Line 22's
    /// pink plate — big number, 号线 top-right, Line 22 bottom-right).
    /// Numbered lines split into number / 号线 / Line N; letter lines
    /// (R1 京雄快线 / S5 / Z2) render as named plates (Chinese over
    /// English, English names from the localized titles).
    private func badgeParts(for line: SettingsData.UpcomingLine) -> BadgeParts {
        let b = line.badge
        if line.key == "bj1z" { var top = "号线"; if store.effectiveLanguage == .zhHant { top = transferToHant(top) }; return BadgeParts(left: "1", top: top, bottom: "Line 1", named: false) }
        if !b.isEmpty, b.allSatisfy({ $0.isNumber }) {
            var top = "号线"
            if store.effectiveLanguage == .zhHant { top = transferToHant(top) }
            return BadgeParts(left: b, top: top, bottom: "Line " + b, named: false)
        }
        let named: (cn: String, en: String)
        switch line.key {
        case "bjjx": named = ("京雄快线", "Beijing-Xiongan Express")
        case "cdS5": named = ("S5线", "S5 Line")
        case "tjZ2": named = ("Z2线", "Z2 Line")
        default: named = (b, "Line " + b)
        }
        var cn = named.cn
        if store.effectiveLanguage == .zhHant { cn = transferToHant(cn) }
        return BadgeParts(left: cn, top: "", bottom: named.en, named: true)
    }

    /// Badge text colour: dark blue on light plates (the official
    /// plates, e.g. Beijing Line 22), white on dark ones — same
    /// luminance rule as the app's other badges.
    private func badgeTextHex(for line: SettingsData.UpcomingLine) -> String {
        var h = line.colorHex
        if h.hasPrefix("#") { h.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: h).scanHexInt64(&v)
        let lum = (0.299 * Double((v >> 16) & 0xFF) + 0.587 * Double((v >> 8) & 0xFF) + 0.114 * Double(v & 0xFF)) / 255
        return lum > 0.6 ? "#0C2C54" : "#ffffff"
    }

    private func metaText(for line: SettingsData.UpcomingLine) -> String {
        var parts: [String] = []
        if !line.km.isEmpty { parts.append("\(line.km) km") }
        if !line.stations.isEmpty {
            parts.append(store.t("upcoming.meta.stations", vars: ["n": line.stations]))
        }
        if !line.interchanges.isEmpty {
            parts.append(store.t("upcoming.meta.interchanges", vars: ["n": line.interchanges]))
        }
        if line.approx, let first = parts.first { parts[0] = "≈" + first }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Mileage ranking

struct RankingView: View {
    @EnvironmentObject var store: SettingsStore

    var body: some View {
        List {
            ForEach(SettingsData.ranking, id: \.rank) { row in
                HStack(spacing: 12) {
                    Text("\(row.rank)").font(.headline).frame(width: 28, alignment: .trailing)
                        .foregroundColor(row.rank <= 3 ? .accentColor : .primary)
                    // 2026-12-13 user: 排行榜加图标，用新的那一批 —
                    // same CityLogoImage (fidelity/landmark pack) and
                    // adaptive cut-out as the switch-city list.
                    // Rows whose cityKey is empty resolve by name;
                    // cities not in the app fall back to the text
                    // badge inside CityLogoImage.
                    CityLogoImage(
                        imageName: SettingsData.cities.first(where: {
                            (!row.cityKey.isEmpty && $0.key == row.cityKey) || $0.nameHans == row.name
                        })?.logoImageName ?? "",
                        size: 26,
                        label: row.cityKey.isEmpty ? row.name : SettingsData.cityName(row.cityKey, lang: store.effectiveLanguage),
                        adaptiveCutout: true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.cityKey.isEmpty ? row.name : SettingsData.cityName(row.cityKey, lang: store.effectiveLanguage))
                            .font(.headline)
                        // Source line is not rendered (2026-12-05 user;
                        // row.source/date/note data kept in SettingsData).
                    }
                    Spacer()
                    Text(store.t("ranking.km", vars: ["n": row.km])).font(.headline)
                }
                .padding(.vertical, 2)
            }
            Section {
                Text(store.t("ranking.cutoff", vars: ["d": SettingsData.rankingCutoff]))
                    .font(.footnote).foregroundColor(.secondary)
                Text(store.t("ranking.note")).font(.footnote).foregroundColor(.secondary)
            }
        }
        .navigationTitle(store.t("more.ranking"))
        .navigationBarTitleDisplayMode(.inline)
        .padContentColumn()
    }
}

// MARK: - Passenger flow (客流) — current city only (26H05 rule)

struct FlowView: View {
    @EnvironmentObject var store: SettingsStore
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @StateObject private var flow = FlowStore()
    /// 截长图 (2026-12-06): rendered long image awaiting the
    /// share sheet; failure surfaces as an alert, never silent.
    @State private var flowSharePayload: FlowLongSharePayload?
    @State private var flowShareFailed = false
    @State private var flowRendering = false
    // Line badges in the 昨日各线客流 list need the city's line
    // colours/names — same TransferEngine the timetable/search
    // tabs build from NativeCityDataCache.
    @State private var engine: TransferEngine?

    var body: some View {
        List {
            if let entry = flow.city(for: store.city) {
                flowSections(entry)
            }
            Section {
                Text(store.t("flow.note")).font(.footnote).foregroundColor(.secondary)
            }
        }
        .navigationTitle(store.t("more.flow"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                // 截长图 (2026-12-06): same icon-only glass circle
                // as the refresh button beside it.
                Button(action: { shareFlowLongImage() }) {
                    if flowRendering {
                        ProgressView()
                    } else {
                        Image(systemName: "square.and.arrow.up")
                            .font(.body.weight(.semibold))
                    }
                }
                .disabled(flowRendering || flow.city(for: store.city) == nil)
                .accessibilityLabel(store.t("flow.shareLong"))
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                // Icon-only (2026-12-01 fix): the text label rendered
                // as an oversized glass capsule sitting above the
                // back button and clipped by the status bar. An
                // icon item gets the same glass circle as the back
                // button, at the same nav-bar height (same pattern
                // as the route-detail walk button).
                Button(action: { flow.refreshDaily() }) {
                    if flow.refreshing {
                        HStack(spacing: 4) {
                            ProgressView()
                            if let prog = flow.downloadProgress, !prog.text.isEmpty {
                                Text(prog.text).font(.caption)
                            }
                        }
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.body.weight(.semibold))
                    }
                }
                .disabled(flow.refreshing)
                .accessibilityLabel(store.t("flow.refresh"))
            }
        }
        .sheet(item: $flowSharePayload) { payload in
            FlowLongActivityView(items: payload.items, subject: payload.subject)
        }
        .alert(store.t("flow.shareFailed"), isPresented: $flowShareFailed) {
            Button(store.t("native.done")) {}
        }
        .onAppear {
            if store.infoRefresh { flow.refreshDaily() }
            NativeCityDataCache.shared.load(store.city) { data in
                if let data = data {
                    engine = TransferEngine(data: data, lang: store.effectiveLanguage)
                }
            }
        }
        .padContentColumn()
    }

    /// All flow sections for one city — shared verbatim between
    /// the on-screen List and the 截长图 export render, so the
    /// long image always carries exactly what the page shows
    /// （昨日客流/昨日各线/日均/本周平均/本周各线/走势图/全年/
    /// 单日最高/各线日均/最繁忙车站）.
    @ViewBuilder private func flowSections(_ entry: (city: FlowCity, rank: Int)) -> some View {
        let f = entry.city
        Section {
                    HStack(spacing: 12) {
                        CityLogoImage(imageName: SettingsData.cities.first(where: { $0.key == f.key })?.logoImageName ?? "BeijingLogo", size: 26, label: SettingsData.cityName(f.key, lang: store.effectiveLanguage))
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(SettingsData.cityName(f.key, lang: store.effectiveLanguage)).font(.headline)
                                Text(store.t("flow.current"))
                                    .font(.caption).foregroundColor(.accentColor)
                            }
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            HStack(spacing: 4) {
                                Text(store.t("flow.wanDay", vars: ["n": flowNum(f.dailyAvgWan)])).font(.headline)
                                if f.dailyAvgDerived == true {
                                    Text(store.t("flow.derived")).font(.caption).foregroundColor(.secondary)
                                }
                            }
                            Text(f.dailyAvgPeriod ?? "").font(.footnote).foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                }
                Section {
                    // 昨日线网客流在最前 (2026-12-06): yesterday's
                    // network total first, then its per-line bars,
                    // then the daily average and week average.
                    if let d = flow.daily[f.key] {
                        flowKV(store.t("flow.yesterday"), store.t("flow.wanDay", vars: ["n": flowNum(d.dailyWan)]),
                               sub: d.date ?? "")
                        intensityRow(cityKey: f.key, dailyWan: d.dailyWan)
                    }
                    if let d = flow.daily[f.key], let dlines = d.lines, !dlines.isEmpty {
                        Text(store.t("flow.yesterdayLines")).font(.subheadline).foregroundColor(.secondary)
                        let dmax = dlines.compactMap(\.dailyWan).max() ?? 0
                        ForEach(dlines, id: \.line) { ln in
                            flowBarRow(name: ln.line, value: ln.dailyWan, maxValue: dmax,
                                       valueText: store.t("flow.wan", vars: ["n": flowNum(ln.dailyWan)]))
                        }
                    }
                    flowKV(store.t("flow.daily"), store.t("flow.wanDay", vars: ["n": flowNum(f.dailyAvgWan)]),
                           sub: f.dailyAvgPeriod ?? "", derived: f.dailyAvgDerived == true)
                    intensityRow(cityKey: f.key, dailyWan: f.dailyAvgWan)
                    // 本周平均客流 (2026-12-06): average of this
                    // week's history entries (Monday → latest data
                    // day). History is appended daily by the
                    // daily-flow-sync cron (last 30 days kept);
                    // until 2 days of this week exist, show
                    // 数据积累中 instead of a one-day "average".
                    if let d = flow.daily[f.key] {
                        if let wa = weekAverage(d), wa.days >= 2 {
                            flowKV(store.t("flow.weekAvg"), store.t("flow.wanDay", vars: ["n": flowNum(wa.avg)]),
                                   sub: store.t("flow.weekAvgDays", vars: ["n": String(wa.days)]))
                            if !wa.lineAvgs.isEmpty {
                                Text(store.t("flow.weekAvgLines")).font(.subheadline).foregroundColor(.secondary)
                                let wmax = wa.lineAvgs.map(\.avg).max() ?? 0
                                ForEach(wa.lineAvgs, id: \.line) { la in
                                    flowBarRow(name: la.line, value: la.avg, maxValue: wmax,
                                               valueText: store.t("flow.wanDay", vars: ["n": flowNum(la.avg)]))
                                }
                            }
                        } else {
                            flowKV(store.t("flow.weekAvg"), store.t("flow.weekAvgPending"), sub: "")
                        }
                    }
                    // 客流走势折线图 (2026-12-06): daily totals
                    // from history (last 30 days, appended by
                    // the daily-flow-sync cron). Hand-drawn
                    // Path, not Swift Charts — build.sh links an
                    // explicit framework list (adding Charts
                    // would need a build.sh change) and it
                    // matches flowBarRow's hand-drawn bars. Total
                    // only, even where history carries per-line
                    // values (Beijing). Under 2 points there is
                    // no line to draw — same 数据积累中 placeholder
                    // as the week average.
                    if let d = flow.daily[f.key] {
                        let pts = trendPoints(d)
                        Text(store.t("flow.trend")).font(.subheadline).foregroundColor(.secondary)
                        if pts.count >= 2 {
                            FlowTrendChart(points: pts)
                        } else {
                            Text(store.t("flow.weekAvgPending")).font(.footnote).foregroundColor(.secondary)
                        }
                    }
                    if let yi = f.annualYi {
                        flowKV(store.t("flow.annual"), store.t("flow.yi", vars: ["n": flowNum(yi)]),
                               sub: f.annualYear.map(String.init) ?? "")
                    }
                    if let peak = f.peakDayWan {
                        flowKV(store.t("flow.peak"), store.t("flow.wan", vars: ["n": flowNum(peak)]),
                               sub: f.peakDayDate ?? "")
                    }
                    if let lines = f.lines, !lines.isEmpty {
                        Text(store.t("flow.lines")).font(.subheadline).foregroundColor(.secondary)
                        let lmax = lines.compactMap(\.dailyAvgWan).max() ?? 0
                        ForEach(lines, id: \.line) { ln in
                            flowBarRow(name: ln.line, value: ln.dailyAvgWan, maxValue: lmax,
                                       valueText: store.t("flow.wanDay", vars: ["n": flowNum(ln.dailyAvgWan)]),
                                       sub: ln.period ?? "")
                        }
                    }
                    Text(store.t("flow.intensityNote")).font(.footnote).foregroundColor(.secondary)
                    if let busy = f.busiestStations, !busy.isEmpty {
                        Text(store.t("flow.stations")).font(.subheadline).foregroundColor(.secondary)
                        ForEach(busy, id: \.station) { bs in
                            HStack {
                                Text(bs.station)
                                if let p = bs.period, !p.isEmpty {
                                    Text(p).font(.footnote).foregroundColor(.secondary)
                                }
                                Spacer()
                                Text(store.t("flow.wanDay", vars: ["n": flowNum(bs.dailyWan)])).foregroundColor(.secondary)
                            }
                        }
                    }
                }
            }

    /// 截长图 (user 2026-12-06): render every flow section at
    /// full height into one long image and open the system
    /// share sheet （保存图像 to Photos included). Same
    /// mechanism as the Notes result share: measured offscreen,
    /// sliced + stitched when tall, scale 3 unless the pixel
    /// caps pull it down. Failure shows an alert — never a
    /// silent dead tap.
    @MainActor
    private func shareFlowLongImage() {
        guard let entry = flow.city(for: store.city) else { return }
        flowRendering = true
        defer { flowRendering = false }
        let exportView = VStack(alignment: .leading, spacing: 14) {
            flowSections(entry)
            Text(store.t("flow.note")).font(.footnote).foregroundColor(.secondary)
        }
        .padding(16)
        .frame(width: 390)
        .background(Color(.systemBackground))
        .environmentObject(store)
        .environment(\.colorScheme, colorScheme)
        .environment(\.dynamicTypeSize, dynamicTypeSize)
        let cityName = SettingsData.cityName(entry.city.key, lang: store.effectiveLanguage)
        let title = cityName + " " + store.t("more.flow")
        if let image = renderFlowLongImage(exportView, width: 390) {
            flowSharePayload = FlowLongSharePayload(
                items: [FlowLongImageItemSource(image: image, title: title)],
                subject: title + ".png")
        } else {
            flowShareFailed = true
        }
    }

    /// Long-image renderer based on NotesView's
    /// renderLongResultImage (measured height, slice + stitch
    /// over 1200pt). Sharpness (user 2026-12-12 「图片保存有点
    /// 模糊」): a full Beijing flow page is roughly 6700pt tall,
    /// so the old 16000px / 16MP caps pulled the scale down to
    /// about 2.5 and text went soft on 3x screens. The flow
    /// export now keeps scale 3 up to 24000px height / 32MP,
    /// and slices are rendered and stitched one at a time so
    /// the sharper canvas does not also hold every slice bitmap
    /// in memory at once.
    @MainActor
    private func renderFlowLongImage(_ exportView: some View, width: CGFloat) -> UIImage? {
        let host = UIHostingController(rootView: exportView)
        let fitting = host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
        let totalHeight = ceil(fitting.height)
        guard totalHeight > 0, totalHeight.isFinite else {
            let r = ImageRenderer(content: exportView)
            r.proposedSize = ProposedViewSize(width: width, height: nil)
            r.scale = 3
            if let img = r.uiImage { return img }
            let r1 = ImageRenderer(content: exportView)
            r1.proposedSize = ProposedViewSize(width: width, height: nil)
            r1.scale = 2
            return r1.uiImage
        }
        let byHeight = 32000.0 / totalHeight
        let byPixels = (48_000_000.0 / (width * totalHeight)).squareRoot()
        let renderScale = max(min(4.0, byHeight, byPixels), 0.25) // C50: 3x->4x export sharpness
        if totalHeight <= 1200 {
            let r = ImageRenderer(content: exportView)
            r.proposedSize = ProposedViewSize(width: width, height: totalHeight)
            r.scale = renderScale
            if let img = r.uiImage { return img }
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = renderScale
        format.opaque = true
        let canvas = UIGraphicsImageRenderer(
            size: CGSize(width: width, height: totalHeight), format: format)
        var renderFailed = false
        let image = canvas.image { _ in
            let sliceHeight: CGFloat = 1000
            var y: CGFloat = 0
            while y < totalHeight {
                let h = min(sliceHeight, totalHeight - y)
                autoreleasepool {
                    let sliceView = exportView
                        .frame(width: width, height: totalHeight, alignment: .top)
                        .offset(y: -y)
                        .frame(width: width, height: h, alignment: .top)
                        .clipped()
                    let r = ImageRenderer(content: sliceView)
                    r.proposedSize = ProposedViewSize(width: width, height: h)
                    r.scale = renderScale
                    guard let slice = r.uiImage else {
                        renderFailed = true
                        return
                    }
                    slice.draw(at: CGPoint(x: 0, y: y))
                }
                if renderFailed { break }
                y += h
            }
        }
        return renderFailed ? nil : image
    }

    /// Official-colour line badge for a flow line name (web
    /// flowLineChip lookup via the engine; unknown lines get the
    /// grey fallback chip). Empty until the city data loads.
    @ViewBuilder private func lineBadge(_ name: String) -> some View {
        if let e = engine {
            let chip = e.flowLineChip(name)
            LineBadgeView(parts: e.badgeParts(lineKey: chip.key,
                                              lineName: chip.key.isEmpty ? name : nil),
                          colorHex: chip.color, textHex: chip.text)
        }
    }

    /// Bar-chart row for one line's flow (2026-12-05): badge, a
    /// line-coloured bar whose length is proportional to the
    /// value (max in the list = full width). Colour from the
    /// same flowLineChip lookup as the badge; grey fallback for
    /// unknown lines. Only rendered for cities that publish
    /// per-line data — total-only cities keep the plain total
    /// row, no invented split.
    ///
    /// Two-row layout (2026-12-06): badge/value/period on the
    /// first row, bar full-width on the second. The old single
    /// HStack squeezed the period text (the only non-fixedSize
    /// label) between fixed-size labels and the greedy
    /// GeometryReader bar, truncating e.g. 「2024年」 to
    /// 「202…」. Periods are not just a year — some cities carry
    /// long source notes (「2025全年日均（上海市交通委
    /// 《…》）」) — so a fixed width for the period would either
    /// still truncate those or crush the bar; giving the period
    /// the first row (wrapping to 2 lines) and the bar its own
    /// full-width row keeps every period complete and makes bar
    /// lengths directly comparable across rows.
    ///
    /// Value next to the badge, no line-name text (2026-12-06,
    /// user: 「客流显示放到图标的右侧」「不显示线名称」): the
    /// badge already carries the line number/name, so the row
    /// shows badge + value tight together, period (year) kept at
    /// the right end of the first row.
    private func flowBarRow(name: String, value: Double?, maxValue: Double,
                            valueText: String, sub: String = "") -> some View {
        // C50 (user): 标识—进度条—数量同一行, quantity after
        // the bar. Period (long source notes) drops to a
        // second line under the value so it never truncates
        // or crushes the bar.
        let colorHex = engine?.flowLineChip(name).color ?? ""
        let ratio = (maxValue > 0 && (value ?? 0) > 0) ? CGFloat((value ?? 0) / maxValue) : 0
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                lineBadge(name)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(Color.secondary.opacity(0.15))
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(colorHex.isEmpty ? Color.secondary : Color(hex: colorHex))
                            .frame(width: max(2, geo.size.width * ratio))
                    }
                }
                .frame(height: 14)
                Text(valueText).foregroundColor(.secondary)
                    .fixedSize(horizontal: true, vertical: false)
            }
            if !sub.isEmpty {
                Text(sub).font(.footnote).foregroundColor(.secondary)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// 客流强度 (C50): daily ridership / network route-km
    /// (SettingsData.ranking mileage table). Nil where the
    /// city has no mileage row — blank, never invented.
    /// Per-line route-km is not in the data set, so per-line
    /// intensity stays blank until a sourced table lands.
    private func networkIntensity(cityKey: String, dailyWan: Double?) -> Double? {
        guard let v = dailyWan, v > 0,
              let row = SettingsData.ranking.first(where: { $0.cityKey == cityKey }),
              let km = Double(row.km), km > 0 else { return nil }
        return v / km
    }
    @ViewBuilder private func intensityRow(cityKey: String, dailyWan: Double?) -> some View {
        if let inten = networkIntensity(cityKey: cityKey, dailyWan: dailyWan) {
            flowKV(store.t("flow.intensity"),
                   store.t("flow.intensityUnit", vars: ["n": String(format: "%.2f", inten)]),
                   sub: "")
        }
    }

    private func flowKV(_ k: String, _ v: String, sub: String, derived: Bool = false) -> some View {
        HStack(spacing: 8) {
            Text(k).foregroundColor(.secondary)
            Text(v).font(.headline)
            if derived {
                Text(store.t("flow.derived")).font(.caption).foregroundColor(.secondary)
            }
            Spacer()
            if !sub.isEmpty {
                Text(sub).font(.footnote).foregroundColor(.secondary)
            }
        }
    }

    /// This week's average ridership from a city's flow history:
    /// entries from the Monday of the latest data day's week up
    /// to that day. Returns the total average, how many days of
    /// this week have data, and per-line averages for lines the
    /// history carries (Beijing). nil when there is no usable
    /// history at all. Dates are plain yyyy-MM-dd calendar
    /// dates — parsed/compared in UTC so the device timezone
    /// can't shift a day boundary.
    private func weekAverage(_ d: FlowDailyEntry) -> (avg: Double, days: Int, lineAvgs: [(line: String, avg: Double)])? {
        guard let history = d.history, !history.isEmpty else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = TimeZone(identifier: "UTC")
        fmt.dateFormat = "yyyy-MM-dd"
        let dated: [(date: Date, entry: FlowDailyHistory)] = history.compactMap { h in
            fmt.date(from: h.date).map { ($0, h) }
        }
        guard let latest = dated.map(\.date).max() else { return nil }
        // Monday of latest's week (weekday: 1 = Sunday … 7 = Saturday).
        let weekday = cal.component(.weekday, from: latest)
        let daysSinceMonday = (weekday + 5) % 7
        guard let monday = cal.date(byAdding: .day, value: -daysSinceMonday, to: cal.startOfDay(for: latest)) else { return nil }
        let week = dated.filter { $0.date >= monday && $0.date <= latest }
        let totals = week.compactMap(\.entry.dailyWan)
        guard !totals.isEmpty else { return nil }
        let avg = totals.reduce(0, +) / Double(totals.count)
        // Per-line averages over the same days, in the order the
        // lines first appear in the week's history.
        var order: [String] = []
        var sums: [String: (sum: Double, n: Int)] = [:]
        for item in week.sorted(by: { $0.date < $1.date }) {
            for ln in item.entry.lines ?? [] {
                guard let v = ln.dailyWan else { continue }
                if sums[ln.line] == nil { order.append(ln.line) }
                let cur = sums[ln.line] ?? (0, 0)
                sums[ln.line] = (cur.sum + v, cur.n + 1)
            }
        }
        let lineAvgs = order.map { (line: $0, avg: sums[$0]!.sum / Double(sums[$0]!.n)) }
        return (avg, totals.count, lineAvgs)
    }

    /// Daily-total trend points from a city's flow history,
    /// oldest → newest, only days that carry a total. Same
    /// UTC yyyy-MM-dd parsing as weekAverage.
    private func trendPoints(_ d: FlowDailyEntry) -> [(date: Date, value: Double)] {
        guard let history = d.history else { return [] }
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = TimeZone(identifier: "UTC")
        fmt.dateFormat = "yyyy-MM-dd"
        return history.compactMap { h in
            guard let v = h.dailyWan, let date = fmt.date(from: h.date) else { return nil }
            return (date, v)
        }.sorted { $0.date < $1.date }
    }
}

/// Hand-drawn daily-ridership line chart (2026-12-06) for
/// the flow page: X = day, Y = daily total in 万人次.
/// Points are spaced evenly by entry (history is daily; a
/// missing day just shortens the run), Y is padded so the
/// line never touches the frame. Accent line + soft area
/// fill, a dot per day, max/min value labels, and
/// first/middle/last date labels (MM-dd). Pure SwiftUI
/// Path — no Charts framework (build.sh links an explicit
/// framework list). Caller guarantees ≥ 2 points.
struct FlowTrendChart: View {
    let points: [(date: Date, value: Double)]

    var body: some View {
        let values = points.map(\.value)
        let lo = values.min() ?? 0
        let hi = values.max() ?? 0
        let span = max(hi - lo, hi * 0.05, 1)
        let yMin = lo - span * 0.15
        let yMax = hi + span * 0.15
        VStack(spacing: 2) {
            HStack {
                Text(flowNum(hi)).font(.caption2).foregroundColor(.secondary)
                Spacer()
            }
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let xy: [CGPoint] = points.enumerated().map { i, p in
                    CGPoint(x: points.count > 1 ? w * CGFloat(i) / CGFloat(points.count - 1) : w / 2,
                            y: h - h * CGFloat((p.value - yMin) / (yMax - yMin)))
                }
                ZStack {
                    ForEach(0..<3, id: \.self) { g in
                        Path { path in
                            let y = h * CGFloat(g) / 2
                            path.move(to: CGPoint(x: 0, y: y))
                            path.addLine(to: CGPoint(x: w, y: y))
                        }
                        .stroke(Color.secondary.opacity(0.15),
                                style: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                    }
                    Path { path in
                        path.move(to: CGPoint(x: xy[0].x, y: h))
                        for pt in xy { path.addLine(to: pt) }
                        path.addLine(to: CGPoint(x: xy[xy.count - 1].x, y: h))
                        path.closeSubpath()
                    }
                    .fill(Color.accentColor.opacity(0.12))
                    Path { path in
                        path.move(to: xy[0])
                        for pt in xy.dropFirst() { path.addLine(to: pt) }
                    }
                    .stroke(Color.accentColor,
                            style: StrokeStyle(lineWidth: 2, lineJoin: .round))
                    ForEach(Array(xy.enumerated()), id: \.offset) { _, pt in
                        Circle().fill(Color.accentColor)
                            .frame(width: 5, height: 5)
                            .position(pt)
                    }
                }
            }
            .frame(height: 120)
            HStack {
                Text(flowNum(lo)).font(.caption2).foregroundColor(.secondary)
                Spacer()
            }
            HStack {
                Text(dayLabel(points.first!.date)).font(.caption2).foregroundColor(.secondary)
                Spacer()
                if points.count > 2 {
                    Text(dayLabel(points[points.count / 2].date)).font(.caption2).foregroundColor(.secondary)
                    Spacer()
                }
                Text(dayLabel(points.last!.date)).font(.caption2).foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private func dayLabel(_ d: Date) -> String {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = TimeZone(identifier: "UTC")
        fmt.dateFormat = "MM-dd"
        return fmt.string(from: d)
    }
}

// MARK: - Briefing

struct BriefingView: View {
    @EnvironmentObject var store: SettingsStore
    @StateObject private var briefing = BriefingStore()
    private var items: [BriefingItem] { briefing.items(for: store.city) }

    var body: some View {
        List {
            if items.isEmpty {
                Text(store.t("more.briefing.empty")).foregroundColor(.secondary)
            }
            ForEach(items) { item in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Circle().fill(Color(hex: item.color)).frame(width: 10, height: 10)
                        Text(item.text(item.title, item.title_en, lang: store.effectiveLanguage))
                            .font(.headline)
                    }
                    Text(item.text(item.summary, item.summary_en, lang: store.effectiveLanguage))
                        .font(.subheadline).foregroundColor(.secondary)
                    let srcText = item.text(item.source ?? "", item.source_en, lang: store.effectiveLanguage)
                    if !srcText.isEmpty {
                        Text(store.t("more.briefing.source", vars: ["s": srcText])).font(.footnote).foregroundColor(.secondary)
                    }
                    Text(item.text(item.date, item.date_en, lang: store.effectiveLanguage))
                        .font(.footnote).foregroundColor(.secondary)
                }
                .padding(.vertical, 4)
            }
            Section {
                Text(store.t("more.briefing.updated", vars: ["d": briefing.updated]))
                    .font(.footnote).foregroundColor(.secondary)
            }
        }
        .navigationTitle(store.t("more.briefing"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                // Same icon-only glass circle as FlowView's refresh
                // button (and the back button): re-pull briefing.json
                // bypassing cache; spins + disables while in flight.
                // Reuses the existing flow.refresh label — no new key.
                Button(action: { briefing.refresh() }) {
                    if briefing.refreshing {
                        HStack(spacing: 4) {
                            ProgressView()
                            if let prog = briefing.downloadProgress, !prog.text.isEmpty {
                                Text(prog.text).font(.caption)
                            }
                        }
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.body.weight(.semibold))
                    }
                }
                .disabled(briefing.refreshing)
                .accessibilityLabel(store.t("flow.refresh"))
            }
        }
        .onAppear { if store.infoRefresh { briefing.refresh() } }
        .padContentColumn()
    }
}

// MARK: - Train search

/// Offline train-model search (user 2026-12-04): bundled data only —
/// no embedded web page, no network, no source shown. Search filters
/// Custom search field for the settings subpages. While focused it
/// shows a round cancel ✕ to the right of the field — tapping it
/// dismisses the keyboard. Kept per user 2026-12-04 「不要去掉，
/// 优化动画」: it springs in/out (scale + fade) instead of popping.
/// The in-field clear ✕ only shows while text is present.
struct SettingsSearchBar: View {
    @Binding var text: String
    var prompt: String
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField(prompt, text: $text)
                    .focused($focused)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                if !text.isEmpty {
                    Button { text = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .modifier(SearchBarGlassBackground(shape: RoundedRectangle(cornerRadius: 10, style: .continuous)))
            if focused {
                Button { focused = false } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 30, height: 30)
                        .modifier(SearchBarGlassBackground(shape: Circle()))
                }
                .buttonStyle(SearchCancelButtonStyle())
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.38, dampingFraction: 0.86), value: focused)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}

/// Native Liquid Glass background for the search bar (26A18,
/// user 2026-12-05 「搜索栏改成原生液态玻璃」): the system's
/// own .regular glassEffect on iOS 26+, untinted — no slider
/// tint, matching the other native surfaces; older systems fall
/// back to ultraThinMaterial.
private struct SearchBarGlassBackground<S: Shape>: ViewModifier {
    var shape: S
    @ObservedObject private var glass = GlassTintModel.shared

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *), glass.enabled {
            content.glassEffect(.regular, in: shape)
        } else {
            content.background(Color.metroWhiteCard, in: shape)
        }
    }
}

/// Press feedback for the search cancel ✕, matching the Notes
/// editor buttons (scale 0.88 + opacity 0.72, spring 0.22/0.62).
private struct SearchCancelButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1.0)
            .opacity(configuration.isPressed ? 0.72 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.62), value: configuration.isPressed)
    }
}

/// by model / maker / line within the current city only (user
/// 2026-12-17: 切换哪座城市只能看哪座城市的列车）; with an empty query
/// the current city's trains are listed. Cities without bundled data show
/// 「暂无数据」. Tapping a train opens its detail page.
struct TrainsView: View {
    @EnvironmentObject var store: SettingsStore
    @StateObject private var trains = TrainsStore()
    @StateObject private var history = TrainHistoryStore.shared
    @State private var query = ""
    @State private var showHistory = false

    private var isSearching: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var groups: [(city: TrainCity, trains: [TrainEntry])] {
        isSearching ? trains.results(for: query, city: store.city) : []
    }

    /// Current city's trains grouped by line, in data order.
    private var currentCityGroups: [(line: String, trains: [TrainEntry])] {
        var order: [String] = []
        var byLine: [String: [TrainEntry]] = [:]
        for tr in trains.trains(forCity: store.city) {
            if byLine[tr.line] == nil { order.append(tr.line) }
            byLine[tr.line, default: []].append(tr)
        }
        return order.map { ($0, byLine[$0] ?? []) }
    }

    var body: some View {
        List {
            if isSearching {
                if groups.isEmpty {
                    Text(store.t(trains.trains(forCity: store.city).isEmpty
                                 ? "more.trains.nodata" : "more.trains.none"))
                        .foregroundColor(.secondary)
                }
                ForEach(groups.indices, id: \.self) { gi in
                    let group = groups[gi]
                    Section(store.effectiveLanguage.usesLatinNames ? (group.city.name_en ?? group.city.name) : group.city.name) {
                        ForEach(group.trains.indices, id: \.self) { ti in
                            trainRow(group.trains[ti], cityName: store.effectiveLanguage.usesLatinNames ? (group.city.name_en ?? group.city.name) : group.city.name, cityKey: group.city.key)
                        }
                    }
                }
            } else if currentCityGroups.isEmpty {
                Text(store.t("more.trains.nodata")).foregroundColor(.secondary)
            } else {
                ForEach(currentCityGroups.indices, id: \.self) { gi in
                    let group = currentCityGroups[gi]
                    Section {
                        ForEach(group.trains.indices, id: \.self) { ti in
                            trainRow(group.trains[ti], cityName: nil, cityKey: store.city)
                        }
                    } header: {
                        // 26C30 reference layout: line-colour
                        // vertical bar + group name.
                        HStack(spacing: 8) {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(Color(hex: group.trains.first?.color ?? "#888888"))
                                .frame(width: 4, height: 18)
                            Text(group.line)
                                .font(.headline)
                                .foregroundColor(.primary)
                                .textCase(nil)
                        }
                    }
                }
                Section {
                    Text(store.t("more.trains.hint"))
                        .font(.footnote).foregroundColor(.secondary)
                    Text(store.t("more.trains.note"))
                        .font(.footnote).foregroundColor(.secondary)
                }
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            SettingsSearchBar(text: $query, prompt: "搜索车型型号 / 线路")
                .background(.bar)
        }
        .navigationTitle(store.t("more.trains"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showHistory = true
                } label: {
                    Image(systemName: "clock.arrow.circlepath")
                }
                .accessibilityLabel(store.t("more.trains.history"))
            }
        }
        .sheet(isPresented: $showHistory) {
            NavigationStack {
                List {
                    if history.items.isEmpty {
                        Text(store.t("more.trains.history.empty"))
                            .foregroundColor(.secondary)
                    }
                    ForEach(history.items) { item in
                        if let entry = trains.trains(forCity: item.cityKey)
                            .first(where: {
                                $0.model == item.model
                                    && $0.line == item.line
                            }) {
                            trainRow(entry, cityName: item.cityName,
                                     cityKey: item.cityKey)
                        }
                    }
                }
                .navigationTitle(store.t("more.trains.history"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(store.t("search.cancel")) {
                            showHistory = false
                        }
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button(store.t("more.trains.history.clear"),
                               role: .destructive) {
                            history.clear()
                        }
                        .disabled(history.items.isEmpty)
                    }
                }
            }
        }
        // City switch clears the query (user 2026-12-17
        // 搜索只搜当前城市）: results already filter to the
        // current city; the typed text must not carry over.
        .onChange(of: store.city) { _ in query = "" }
        .padContentColumn()
    }

    private func trainRow(_ tr: TrainEntry, cityName: String?, cityKey: String) -> some View {
        NavigationLink(destination: TrainDetailView(train: tr, cityName: cityName, cityKey: cityKey)) {
            HStack(spacing: 10) {
                if TrainFrontIcon.hasIcon(tr) {
                    TrainFrontIcon(entry: tr)
                }
                VStack(alignment: .leading, spacing: 2) {
                    // C61 (user 2026-12-22): line badge
                    // above, model text below — beside
                    // each other they overlapped on long
                    // models (Innovia APM300R). Badge
                    // artwork itself unchanged.
                    TrainLineBadge(entry: tr, cityKey: cityKey, lang: store.effectiveLanguage).scaleEffect(0.66, anchor: .leading).frame(height: 24, alignment: .leading)
                    Text(tr.model).font(.headline)
                    Text("\(tr.maker) · \(tr.line)").font(.subheadline).foregroundColor(.secondary)
                    if let spec = tr.spec {
                        TrainSpecLine(spec: spec)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }
}

/// Official line badge (with the white frame, like the
/// studio's 经典线路标 plates — user 2026-12-04 「搜索列车
/// 图标改成这些」) for a train's line, built from the bundled
/// line string ("1号线(含八通线)", "13号线/18号线", "亦庄线
/// (24号线)" …): main line only, parenthetical dropped, parts
/// and text colour mirror TransferEngine.badgeParts /
/// lineTextColor. Falls back to the plain colour dot when the
/// entry carries no line name or colour.
/// Spec line with icons (26C30 reference): gauge + speed,
/// small train icon + formation, calendar + count/years.
/// Unparseable specs fall back to plain text.
struct TrainSpecLine: View {
    let spec: String
    private var parts: [String] { spec.components(separatedBy: " · ").filter { !$0.isEmpty } }
    private func formation(_ s: String) -> String {
        // 26C31: 6准B原样（1/2/13/18), other formations
        // drop 编字 — data already carries 6B/8A, never
        // synthesise 编. Display layer only.
        return s.replacingOccurrences(of: "编", with: "")
    }
    var body: some View {
        let speed = parts.first(where: { $0.contains("km/h") })
        let count = parts.first(where: { $0.hasSuffix("组") })
        let years = parts.first(where: { $0.hasSuffix("造") })
        let rest = parts.filter { $0 != speed && $0 != count && $0 != years }
        if speed == nil && count == nil {
            Text(spec).font(.footnote).foregroundColor(.secondary)
        } else {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    // 26C31 china-emu differentiation: our
                    // bottom line leads with formation, then
                    // speed — not their speed-first string.
                    if let first = rest.first {
                        if let ui = UIImage(named: "TrainSpecIcon.png") {
                            Image(uiImage: ui).renderingMode(.template)
                                .resizable().scaledToFit().frame(width: 16, height: 16)
                        } else {
                            Image(systemName: "tram.fill")
                        }
                        Text(formation(first))
                    }
                    ForEach(Array(rest.dropFirst().enumerated()), id: \.offset) { _, part in
                        Text("·")
                        Text(part)
                    }
                    if let speed {
                        Text("·")
                        Image(systemName: "gauge.with.dots.needle.33percent")
                        Text(speed)
                    }
                }
                if count != nil || years != nil {
                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                        Text([count, years].compactMap { $0 }.joined(separator: " · "))
                    }
                }
            }
            .font(.footnote).foregroundColor(.secondary)
        }
    }
}

/// Bundled train front illustration (26C28, user cut-outs)
/// when the entry carries an img; nil otherwise.
struct TrainFrontIcon: View {
    let entry: TrainEntry
    var size: CGFloat = 46
    var body: some View {
        if let img = entry.img, let ui = UIImage(named: img) {
            Image(uiImage: ui)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
        }
    }
    static func hasIcon(_ entry: TrainEntry) -> Bool {
        guard let img = entry.img else { return false }
        return UIImage(named: img) != nil
    }
}

struct TrainLineBadge: View {
    let entry: TrainEntry
    let cityKey: String
    let lang: SettingsLanguage

    private var mainLine: String {
        var name = entry.line
        if let slash = name.firstIndex(of: "/") { name = String(name[..<slash]) }
        if let comma = name.firstIndex(where: { $0 == "，" || $0 == "," }) { name = String(name[..<comma]) }
        if let p = name.firstIndex(where: { $0 == "（" || $0 == "(" }) { name = String(name[..<p]) }
        return name.trimmingCharacters(in: .whitespaces)
    }

    private var parts: BadgeParts {
        let name = mainLine
        // Numbered lines: "N号线…" anywhere in the string (some
        // bundled names carry a city prefix, e.g. 青岛地铁7号线).
        var digits = ""
        var suffix = ""
        var isNumbered = false
        if let firstDigit = name.firstIndex(where: { $0.isNumber }) {
            var idx = firstDigit
            while idx < name.endIndex, name[idx].isNumber {
                digits.append(name[idx])
                idx = name.index(after: idx)
            }
            if String(name[idx...]).hasPrefix("号线") {
                isNumbered = true
                suffix = String(name[idx...].dropFirst(2))
            } else {
                digits = ""
            }
        }
        var left = "", top = "", bottom = ""
        if isNumbered {
            left = digits
            top = "号线" + suffix
            bottom = "Line " + digits
            if cityKey == "bj", suffix.isEmpty, digits == "1" {
                top = "号线-八通线"
                bottom = "Line 1-Batong Line"
            } else if cityKey == "bj", suffix.isEmpty, digits == "4" {
                top = "号线-大兴线"
                bottom = "Line 4-Daxing Line"
            }
        } else {
            left = name
            top = ""
            if name == "首都机场线" {
                bottom = "Capital Airport Express"
            } else if name == "大兴机场线" {
                bottom = "Daxing Airport Express"
            } else {
                bottom = TransferEngine.lineEnNames[name] ?? ""
            }
        }
        if lang == .zhHant {
            left = transferToHant(left)
            top = transferToHant(top)
        }
        return BadgeParts(left: left, top: top, bottom: bottom, named: !isNumbered)
    }

    private var textHex: String {
        let name = mainLine
        if cityKey == "bj", ["7号线", "9号线", "13号线", "14号线", "19号线", "昌平线", "首都机场线"].contains(name) {
            return "#0C2C54"
        }
        if cityKey == "bj", name == "11号线" {
            return "#ffffff"
        }
        var h = entry.color ?? ""
        if h.hasPrefix("#") { h.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: h).scanHexInt64(&v)
        let lum = (0.299 * Double((v >> 16) & 0xFF) + 0.587 * Double((v >> 8) & 0xFF) + 0.114 * Double(v & 0xFF)) / 255
        return lum > 0.6 ? "#1a1a1a" : "#ffffff"
    }

    var body: some View {
        if let hex = entry.color, !mainLine.isEmpty {
            LineBadgeView(parts: parts, colorHex: hex, textHex: textHex, lockedRing: false)
        } else if let hex = entry.color {
            Circle().fill(Color(hex: hex)).frame(width: 10, height: 10)
        }
    }
}

/// One train's parameters, parsed out of the bundled spec string
/// ("80 km/h · 6准B · 3M3T · GoA2 · 31组 · 1998-2001造"). A part the
/// data does not carry is simply not shown.
struct TrainDetailView: View {
    @EnvironmentObject var store: SettingsStore
    let train: TrainEntry
    let cityName: String?
    let cityKey: String

    private var fields: [(label: String, value: String)] {
        var out: [(String, String)] = []
        out.append((store.t("more.trains.f.maker"), train.maker))
        out.append((store.t("more.trains.f.line"), train.line))
        var speed: String?, type: String?, form: String?, goa: String?, count: String?, years: String?
        var rest: [String] = []
        for part in (train.spec ?? "").components(separatedBy: " · ") where !part.isEmpty {
            if part.contains("km/h") { speed = part }
            else if part.hasPrefix("GoA") { goa = part }
            else if part.hasSuffix("组") { count = part }
            else if part.hasSuffix("造") { years = part }
            else { rest.append(part) }
        }
        if !rest.isEmpty { type = rest[0] }
        if rest.count > 1 { form = rest[1] }
        if let speed { out.append((store.t("more.trains.f.speed"), speed)) }
        if let type { out.append((store.t("more.trains.f.type"), type)) }
        if let form { out.append((store.t("more.trains.f.form"), form)) }
        if let goa { out.append((store.t("more.trains.f.goa"), goa)) }
        if let count { out.append((store.t("more.trains.f.count"), count)) }
        if let years { out.append((store.t("more.trains.f.years"), years)) }
        // Extra verified fields (user 2026-12-19): blank
        // stays blank — rows only when sourced data exists.
        if let v = train.motor, !v.isEmpty { out.append(("电机", v)) }
        if let v = train.signalling, !v.isEmpty { out.append(("列控系统", v)) }
        if let v = train.mt, !v.isEmpty { out.append(("动车/拖车", v)) }
        if let v = train.power, !v.isEmpty { out.append(("受电方式", v)) }
        if let v = train.opSpeed, !v.isEmpty { out.append(("运营速度", v)) }
        if let v = train.fleet, !v.isEmpty { out.append(("列车编号", v)) }
        // 26C29 new fields (48-city fill, '-' when unverified)
        func row(_ label: String, _ v: String?) { out.append((label, (v?.isEmpty == false) ? v! : "-")) }
        row("运营公司", train.operatorName)
        row("牵引系统", train.tractionSystem)
        row("供电制式", train.powerSupply)
        row("受电方式", train.currentCollection)
        row("轨距", train.gauge)
        row("编组形式明细", train.formationDetail)
        row("列车编组长度", train.formationLength)
        row("车体宽度", train.carWidth)
        row("车体高度", train.carHeight)
        row("每节车厢车门", train.doorsPerCar)
        row("额定载客量", train.ratedCapacity)
        row("固定载客量", train.fixedCapacity)
        row("最大载客量", train.maxCapacity)
        return out
    }

    var body: some View {
        List {
            Section {
                PhotoRecordHeader(
                    recordKey: "train-\(cityKey)-\(train.model)")
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            Section {
                // C75: long named-line badges (Innovia
                // APM100/300R 珠江新城…旅客自动输送系统）
                // overflowed the fixed 84pt frame and
                // overlapped the model name. Badge now sits
                // on its own row under icon+model, scaled
                // down further the longer the line name is.
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 10) {
                        if TrainFrontIcon.hasIcon(train) {
                            TrainFrontIcon(entry: train, size: 96)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(train.model).font(.title3.bold())
                            if let cityName {
                                Text(cityName).font(.subheadline).foregroundColor(.secondary)
                            }
                        }
                    }
                    let badgeScale: CGFloat = train.line.count > 14 ? 0.45 : 0.72
                    TrainLineBadge(entry: train, cityKey: cityKey, lang: store.effectiveLanguage)
                        .scaleEffect(badgeScale, anchor: .leading)
                        .frame(height: 34 * badgeScale, alignment: .leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 4)
            }
            Section {
                ForEach(fields.indices, id: \.self) { i in
                    HStack(alignment: .top, spacing: 12) {
                        Text(fields[i].label).foregroundColor(.secondary)
                            .fixedSize(horizontal: true, vertical: false)
                        Spacer(minLength: 12)
                        Text(fields[i].value).multilineTextAlignment(.trailing)
                    }
                }
            }
            if let desc = train.desc, !desc.isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("列车说明").font(.headline)
                        Text(desc).font(.subheadline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 2)
                }
            }
            if let note = train.note, !note.isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(store.t("more.trains.order")).font(.headline)
                        Text(note).font(.subheadline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 2)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(train.model)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                PhotoRecordsToolbarLink(
                    title: train.model,
                    recordKey: "train-\(cityKey)-\(train.model)")
            }
        }
        .padContentColumn()
        .onAppear {
            TrainHistoryStore.shared.record(TrainHistoryItem(
                cityKey: cityKey, cityName: cityName,
                model: train.model, line: train.line))
        }
    }
}

// MARK: - Toolbox （工具箱 BETA; 预留检索 lives in 通用
// since 2026-12-13)

struct ToolboxView: View {
    @EnvironmentObject var store: SettingsStore

    var body: some View {
        // Entry password gate removed (user 2026-12-03): tapping
        // 工具箱 opens the tool list directly.
        List {
            // 设计工具 moved to the General page (user
            // 2026-12-06: 不放工具箱了，直接放通用）.
            // Native Central Go studio replica (user 2026-12-03):
            // reference-only rebuild of centralgo.site/vitool, no
            // site code. Icon is the user's grey gp artwork.
            NavigationLink(value: SettingsRoute.cgoStudio) {
                HStack(spacing: 12) {
                    SetIcon(name: "SetIconCGoStudio")
                    Text("Central Go 设计工作室").foregroundColor(.primary)
                    BetaBadge()
                }
            }
        }
        .navigationTitle(store.t("more.moreTools"))
        .navigationBarTitleDisplayMode(.inline)
        .padContentColumn()
    }
}

/// No web tools remain in the toolbox: the RMP entry and its
/// third-party web-tool embed were removed.
/// The empty type + page stay only so SettingsHosting's existing
/// `.tool` route keeps compiling; nothing pushes it any more.
enum ToolboxTool: Hashable {}

struct ToolPageView: View {
    let tool: ToolboxTool
    var body: some View { EmptyView() }
}

// MARK: - Reserved structures （预留检索）


// MARK: - 建设进度 (user 2026-12-19)
// Cloud-updated JSON on the data branch via jsDelivr
// (construction-progress.json), cached on device; updating
// the JSON needs no app release. Entries carry source +
// date; missing fields stay blank, nothing invented.
struct ConstructionEntry: Decodable, Hashable {
    let city: String?
    let line: String
    let segment: String?
    let stations: Int?
    let stage: String?
    let detail: String?
    let expected: String?
    let source: String?
    let sourceDate: String?
    // 26C35: line colour for the 建设地图 strip, the
    // 建设图检索 gate (Shenyang Line 6), and the verified
    // station order for the schematic strip map. All
    // optional so older cloud JSON still decodes.
    var colorHex: String? = nil
    var gatedByPlanSearch: Bool? = nil
    var stationsList: [String]? = nil
    var interchanges: [String]? = nil
    // C58 建设地图站卡 (user 2026-12-22): verified
    // per-station platform type （岛式/分离岛式/侧式，
    // station name -> type) and construction-start
    // wording for the line. Both optional and blank
    // until a verified source fills them (seed or
    // cloud JSON) — the card shows nothing invented,
    // and expected opening stays the entry's own
    // 预计 text above.
    var platformTypes: [String: String]? = nil
    var constructionStart: String? = nil
    // Per-station progress (user 2026-12-22): station
    // name -> verified progress wording. Blank/absent
    // stays blank in the detail page, never invented.
    var stationProgress: [String: String]? = nil
}

struct ConstructionLineDetailView: View {
    let entry: ConstructionEntry
    var body: some View {
        List {
            Section {
                if let st = entry.stage, !st.isEmpty {
                    Text(st).foregroundColor(.orange)
                }
                if let d = entry.detail, !d.isEmpty { Text(d) }
                if let cs = entry.constructionStart, !cs.isEmpty {
                    Text("开工：\(cs)")
                }
                if let x = entry.expected, !x.isEmpty { Text(x) }
                if let src = entry.source, !src.isEmpty {
                    Text("来源：\(src)\(entry.sourceDate.map { "（\($0)）" } ?? "")")
                        .font(.caption).foregroundColor(.secondary)
                }
            }
            Section("逐站进度") {
                if let list = entry.stationsList, !list.isEmpty {
                    ForEach(Array(list.enumerated()), id: \.offset) { _, name in
                        HStack(alignment: .firstTextBaseline) {
                            Text(name)
                            Spacer()
                            // No verified per-station progress
                            // stays blank — nothing invented.
                            if let p = entry.stationProgress?[name],
                               !p.isEmpty {
                                Text(p).foregroundColor(.secondary)
                                    .multilineTextAlignment(.trailing)
                            }
                        }
                    }
                } else {
                    Text("暂无逐站确证数据")
                        .foregroundColor(.secondary)
                }
            }
        }
        .navigationTitle(entry.segment.map { "\(ConstructionMap48.displayLineName(city: entry.city, packed: entry.line)) · \($0)" } ?? ConstructionMap48.displayLineName(city: entry.city, packed: entry.line))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ConstructionProgressView: View {
    @EnvironmentObject var store: SettingsStore
    @State private var entries: [ConstructionEntry] = []
    @State private var loaded = false
    // 26C31: year-end lines already in cloud JSON
    // (bj22调试/gz12中段+13二期12-30/qd2二期/sjz1二期北段+三期).
    // 26C35: bundled seed (mirror of
    // web/structure/construction-progress.json) so every
    // city entry is reachable offline — 8 cities carry
    // the verified 即将开通 entries, the rest show 暂无
    // rather than invented data. Cloud entries merge over
    // the seed by city+line, keeping seed station order /
    // colour / gate when the cloud row lacks them.
    private var merged: [ConstructionEntry] {
        var byKey: [String: ConstructionEntry] = [:]
        var order: [String] = []
        func key(_ e: ConstructionEntry) -> String {
            (e.city ?? "bj") + "|" + e.line
        }
        for e in Self.seedEntries {
            byKey[key(e)] = e; order.append(key(e))
        }
        for e in entries {
            let k = key(e)
            if let seed = byKey[k] {
                var m = e
                if m.colorHex == nil { m.colorHex = seed.colorHex }
                if m.gatedByPlanSearch == nil {
                    m.gatedByPlanSearch = seed.gatedByPlanSearch
                }
                if m.stationsList == nil {
                    m.stationsList = seed.stationsList
                }
                if m.interchanges == nil {
                    m.interchanges = seed.interchanges
                }
                if m.platformTypes == nil {
                    m.platformTypes = seed.platformTypes
                }
                if m.constructionStart == nil {
                    m.constructionStart =
                        seed.constructionStart
                }
                if m.stationProgress == nil {
                    m.stationProgress = seed.stationProgress
                }
                if m.expected == nil {
                    m = ConstructionEntry(
                        city: m.city, line: m.line,
                        segment: m.segment,
                        stations: m.stations,
                        stage: m.stage ?? seed.stage,
                        detail: m.detail ?? seed.detail,
                        expected: seed.expected,
                        source: m.source ?? seed.source,
                        sourceDate: m.sourceDate
                            ?? seed.sourceDate,
                        colorHex: m.colorHex,
                        gatedByPlanSearch:
                            m.gatedByPlanSearch,
                        stationsList: m.stationsList,
                        interchanges: m.interchanges,
                        platformTypes: m.platformTypes,
                        constructionStart:
                            m.constructionStart,
                        stationProgress:
                            m.stationProgress)
                }
                byKey[k] = m
            } else {
                byKey[k] = e; order.append(k)
            }
        }
        // C82: opened Beijing 22号线 leaves every
        // construction face (建设进度/建设地图 list).
        return order.compactMap { byKey[$0] }.filter {
            !(Dec2026MapSwitch.active
              && ($0.city ?? "bj") == "bj"
              && $0.line.contains("22号线"))
        }
    }
    /// Shenyang Line 6 construction map is gated by the
    /// 建设图检索 switch (26C35): normal mode shows no
    /// trace of it here. The hard city+line check keeps
    /// the gate even if a cloud row omits the flag.
    private func isGated(_ e: ConstructionEntry) -> Bool {
        if e.gatedByPlanSearch == true { return true }
        return (e.city ?? "bj") == "sy" && e.line.contains("6号线")
    }
    var body: some View {
        List {
            let mine = merged.filter {
                ($0.city ?? "bj") == store.city
                    && (store.planSearch || !isGated($0))
            }
            // 26C31 建设地图 (user: 每城都加): schematic
            // strip map of this city's construction lines
            // from the same entries — no invented geography;
            // cities without data show 暂无. 26C35: entries
            // with a verified station order render the full
            // strip (Shenyang Line 6, yellow #F5B921 sampled
            // from the 大南边门 sign photo, gated above).
            Section("建设地图 · \(SettingsData.cityName(store.city, lang: store.effectiveLanguage))") {
                if mine.isEmpty {
                    Text("暂无该城市建设地图数据")
                        .foregroundColor(.secondary)
                } else {
                    ForEach(mine, id: \.self) { e in
                        constructionStrip(e)
                    }
                    if mine.contains(where: {
                        !($0.stationsList ?? []).isEmpty
                    }) {
                        Text("示意按站序排列，不代表地理位置与比例")
                            .font(.caption2).foregroundColor(.secondary)
                    }
                }
            }
            if mine.isEmpty {
                Text(loaded ? "暂无该城市建设进度数据" : "加载中…")
                    .foregroundColor(.secondary)
            }
            ForEach(mine, id: \.self) { e in
              NavigationLink {
                ConstructionLineDetailView(entry: e)
              } label: {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color(hex: e.colorHex ?? "FF9500"))
                            .frame(width: 22, height: 8)
                        Text(e.segment.map { "\(ConstructionMap48.displayLineName(city: e.city, packed: e.line)) · \($0)" } ?? ConstructionMap48.displayLineName(city: e.city, packed: e.line))
                            .font(.headline)
                    }
                    if let st = e.stage, !st.isEmpty {
                        Text(st).font(.subheadline).foregroundColor(.orange)
                    }
                    if let d = e.detail, !d.isEmpty {
                        Text(d).font(.footnote)
                    }
                    HStack(spacing: 8) {
                        if let n = e.stations { Text("\(n)站").font(.caption).foregroundColor(.secondary) }
                        if let x = e.expected, !x.isEmpty {
                            Text(x).font(.caption).foregroundColor(.secondary)
                        }
                    }
                    if let src = e.source, !src.isEmpty {
                        Text("来源：\(src)\(e.sourceDate.map { "（\($0)）" } ?? "")")
                            .font(.caption2).foregroundColor(.secondary)
                    }
                }
                .padding(.vertical, 2)
              }
            }
        }
        .navigationTitle("建设进度")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await refresh() }
        .onAppear { load() }
        .padContentColumn()
    }

    /// One construction line in the 建设地图 section: full
    /// station-order strip when verified stations exist,
    /// otherwise the endpoint schematic.
    @ViewBuilder
    private func constructionStrip(_ e: ConstructionEntry) -> some View {
        let color = Color(hex: e.colorHex ?? "FF9500")
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 3).fill(color)
                    .frame(width: 22, height: 8)
                VStack(alignment: .leading, spacing: 1) {
                    Text(e.segment.map { "\(ConstructionMap48.displayLineName(city: e.city, packed: e.line)) \($0)" } ?? ConstructionMap48.displayLineName(city: e.city, packed: e.line))
                        .font(.subheadline.weight(.semibold))
                    Text([e.stage, e.expected].compactMap { $0 }
                        .joined(separator: " · "))
                        .font(.caption).foregroundColor(.secondary)
                }
            }
            if let list = e.stationsList, !list.isEmpty {
                let inter = Set(e.interchanges ?? [])
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 0) {
                        ForEach(Array(list.enumerated()),
                                id: \.offset) { _, name in
                            VStack(spacing: 4) {
                                ZStack {
                                    Rectangle()
                                        .fill(color.opacity(0.65))
                                        .frame(height: 3)
                                    Circle()
                                        .fill(inter.contains(name)
                                              ? Color(uiColor: .systemBackground)
                                              : color)
                                        .overlay(Circle().stroke(
                                            color, lineWidth: 2))
                                        .frame(width: inter.contains(name) ? 12 : 9,
                                               height: inter.contains(name) ? 12 : 9)
                                }
                                .frame(height: 14)
                                Text(name)
                                    .font(.caption2)
                                    .fontWeight(inter.contains(name)
                                                ? .semibold : .regular)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false,
                                               vertical: true)
                            }
                            .frame(width: 48)
                        }
                    }
                    .padding(.vertical, 4)
                }
            } else {
                HStack(spacing: 8) {
                    Circle().fill(color).frame(width: 8, height: 8)
                    Rectangle().fill(color.opacity(0.5)).frame(height: 3)
                    Circle().stroke(color, lineWidth: 2)
                        .frame(width: 8, height: 8)
                }
                .padding(.vertical, 2)
            }
        }
        .padding(.vertical, 2)
    }

    /// Bundled seed mirroring
    /// web/structure/construction-progress.json (26C35).
    /// Only verified entries; missing fields stay blank.
    static let seedEntries: [ConstructionEntry] = [
        // 北京建设线种子（2026-12-22补齐：与云端
        // construction-progress 北京条目同名镜像 +
        // 云端未收线路，constructionStart/expected
        // 只写官方/权威媒体确证口径，预计写预计，
        // 查不到留空——站卡建设信息离线也显示）。
        ConstructionEntry(city: "bj", line: "22号线", segment: "红庙—平谷", stations: 20, stage: "调试/跑图试运行", detail: nil, expected: "预计2026年12月26日", source: "京投公司:22号线空载试运行,年底基本具备开通条件", sourceDate: "2026-08-26", colorHex: "F4C1CA", constructionStart: "2016-12-23首次开工"),
        ConstructionEntry(city: "bj", line: "28号线(CBD线)一期", segment: "东大桥—广渠东路", stations: 9, stage: "土建后加速/轨道·供电·机电安装招标", detail: nil, expected: "预计2029年左右全线通车", source: "轨道、供电等相继招标 地铁28号线建设提速(新京报)", sourceDate: "2026-10-21", colorHex: "476205", constructionStart: "2021-07-26首站光华路站开挖"),
        ConstructionEntry(city: "bj", line: "京雄快线（一期）", segment: "大兴机场—雄安航站楼(雄安城际)", stations: 8, stage: "调试/全线贯通试运行", detail: nil, expected: "预计2026年内具备与大兴机场线贯通运营条件", source: "Beijing-Xiongan Express Begins Full-Route Trial Operations", sourceDate: "2026-09-16", colorHex: "004E9B", constructionStart: "2021年初开工建设(发改委2021-02口径)"),
        ConstructionEntry(city: "bj", line: "3号线一期东段", segment: "管庄路西口—曹各庄北(远期预留)", stations: 5, stage: "土建启动", detail: nil, expected: nil, source: "地铁3号线一期东段启动建设(首都之窗/市重大项目办/京投)", sourceDate: "2025-12-19", colorHex: "C8102E", constructionStart: "2025-12-18正式进入建设阶段"),
        ConstructionEntry(city: "bj", line: "12号线东延(剩余段)", segment: "东坝北—东坝北街", stations: 1, stage: "建设中", detail: nil, expected: nil, source: "2026年北京市轨道交通建设计划(首都之窗)", sourceDate: "2026-02-03", colorHex: "9B5A1A"),
        ConstructionEntry(city: "bj", line: "7号线三期(北延)", segment: "北京西站—万寿寺", stations: nil, stage: "前期工作(一体化规划方案已公示)", detail: nil, expected: nil, source: "北京地铁7号线拟向北延伸四站规划方案公示(新京报)", sourceDate: "2026-01-27", colorHex: "F9C374"),
        ConstructionEntry(city: "bj", line: "15号线二期(东延)", segment: "俸伯—南彩", stations: nil, stage: "环评/前期工作", detail: nil, expected: nil, source: "地铁15号线东延工程启动环评(北京日报)", sourceDate: "2025-03-26", colorHex: "6B3777"),
        ConstructionEntry(city: "bj", line: "17号线二期(支线)", segment: "天通苑东—北七家", stations: nil, stage: "站线位方案研究(开工时间待定)", detail: nil, expected: nil, source: "市重大项目办回复市民咨询", sourceDate: "2026-11-19", colorHex: "00A9A9"),
        ConstructionEntry(city: "bj", line: "S6线一期(新城联络线)", segment: "3号航站楼—大兴新城", stations: nil, stage: "前期工作(设计招标/环评公示)", detail: nil, expected: nil, source: "北京市公共资源交易服务平台S6线一期工程设计招标计划", sourceDate: "2023-04-04", colorHex: "7CB342"),
        ConstructionEntry(city: "bj", line: "大兴机场线北延", segment: "草桥—丽泽商务区", stations: 1, stage: "土建收尾转设备安装/装修(丽泽航站楼枢纽)", detail: nil, expected: "预计2027年6月底具备初期投用条件", source: "丽泽航站楼明年6月底初期投用(首都之窗/京投)", sourceDate: "2026-03-13", colorHex: "004E9B", constructionStart: "2021年已在建(确切开工日未公布)"),
        ConstructionEntry(city: "bj", line: "R4线一期北段(20号线一期)", segment: "管庄路西口—燕京桥", stations: 5, stage: "土建启动", detail: nil, expected: "预计2029年底建成", source: "R4线一期北段开工(首都之窗英文版/北京发布)", sourceDate: "2026-06-05", colorHex: "193F5D", constructionStart: "2026-06-02正式开工"),
        ConstructionEntry(city: "bj", line: "19号线二期", segment: "牡丹园—生命谷/清河站", stations: 8, stage: "土建/全面开工", detail: nil, expected: "预计2029年底建成通车", source: "2025年轨道建设计划:19号线二期/R4启动(首都之窗/市重大项目办)", sourceDate: "2025-02-07", colorHex: "D6ABC1", constructionStart: "2026-02-24全面开工"),
        ConstructionEntry(city: "bj", line: "19号线二期(南延)", segment: "新宫—海子角", stations: 6, stage: "招标中(尚未开工)", detail: nil, expected: nil, source: "新京报2026年12月大兴区两会报道", sourceDate: "2026-12", colorHex: "D6ABC1"),
        ConstructionEntry(city: "bj", line: "1号线支线", segment: "青龙湖东—八角游乐园", stations: 10, stage: "土建/全面建设", detail: nil, expected: "预计2027年6月具备开通条件", source: "地铁1号线古城/八宝山封站公告(首都之窗)", sourceDate: "2026-02-09", colorHex: "BE3631", constructionStart: "2024-01-18开工"),
        ConstructionEntry(city: "bj", line: "M101线一期", segment: "商务园—张家湾东", stations: 14, stage: "土建施工", detail: nil, expected: "预计2028年底开通", source: "光明网(源:北京发布)M101线一期计划2028年底开通", sourceDate: "2026-09-15", colorHex: "D56827", constructionStart: "2024-12-10进入全面建设阶段"),
        ConstructionEntry(city: "bj", line: "11号线二期", segment: "新首钢—丽泽商务区", stations: 14, stage: "前期工作(环评公示)", detail: nil, expected: nil, source: "新京报11号线二期二次环评公示", sourceDate: "2025-07-31", colorHex: "ED796B"),
        ConstructionEntry(city: "bj", line: "25号线三期（丽金线）", segment: "东管头南—灵境胡同", stations: 8, stage: "前期工作", detail: nil, expected: nil, source: "北京市重大项目办回复(新京报)", sourceDate: "2026-10-26", colorHex: "E15C28"),
        ConstructionEntry(city: "bj", line: "13号线改造拆分（远期）", segment: "马连洼—东直门", stations: 15, stage: "扩能提升建设中(剩余部分)", detail: nil, expected: nil, source: "13号线扩能提升北部新建车站全部开工(新京报)", sourceDate: "2023-04-28", colorHex: "F8E114", constructionStart: "2023-04北部11座新建车站全部开工"),
        ConstructionEntry(city: "bj", line: "18号线改造拆分（远期）", segment: "车公庄—天通苑东", stations: 19, stage: "扩能提升拆分建设中", detail: nil, expected: nil, source: "13号线扩能提升北部新建车站全部开工(新京报)", sourceDate: "2023-04-28", colorHex: "5654A2", constructionStart: "2023-04北部11座新建车站全部开工"),
        ConstructionEntry(city: "bj", line: "亦庄线至5号线、10号线联络线", segment: "肖村(不含)—宋家庄(不含)", stations: 0, stage: "土建施工", detail: nil, expected: "预计2028年12月建成通车", source: "亦庄线5号线贯通改造环评(新京报)", sourceDate: "2025-10-22", colorHex: "E20072", constructionStart: "2025年正式开工(京投年度综述)"),
        ConstructionEntry(city: "bj", line: "亦庄线台湖车辆段加站", segment: "亦庄火车站—台湖", stations: nil, stage: "2026年实施建设，预计2027年完成加站工程", detail: nil, expected: nil, source: "2026年北京市重点工程计划(首都之窗)", sourceDate: "2026-02-03", colorHex: "E20072"),
        ConstructionEntry(city: "bj", line: "1号线福寿岭站启用改造(单站)", segment: "福寿岭—苹果园(相邻站)", stations: 1, stage: "主体改造完工,未通过消防验收;增安全出口改造设计阶段", detail: nil, expected: "待定", source: "代表建议开通福寿岭站,市交通委答复(新京报)", sourceDate: "2026-01-24", colorHex: "BE3631", constructionStart: "2021年改造施工,2023年完工"),
        ConstructionEntry(city: "sh", line: "22号线", segment: nil, stations: 8, stage: "建设中", detail: nil, expected: "预计2026年底", source: "App即将开通数据", sourceDate: "2026-12-20", colorHex: "401AA6"),
        ConstructionEntry(city: "gz", line: "12号线中段", segment: nil, stations: 7, stage: "建设中", detail: nil, expected: "预计2026年底", source: "App即将开通数据", sourceDate: "2026-12-20", colorHex: "59621D"),
        ConstructionEntry(city: "gz", line: "13号线二期西段", segment: nil, stations: 19, stage: "建设中", detail: nil, expected: "预计2026年底", source: "App即将开通数据", sourceDate: "2026-12-20", colorHex: "888600"),
        ConstructionEntry(city: "sy", line: "6号线一期", segment: "鸭绿江北街—沙柳路", stations: 29, stage: "建设中", detail: "全长34.51公里，全部地下线；黄色标识取自大南边门站牌图取样（约#F5B921）。建设图开关（通用·建设图检索）开启时显示。", expected: "预计2027年", source: "沈阳地铁6号线公开资料（中文维基百科引沈阳市发改委2023-02-10批复、沈阳市民政局站名）", sourceDate: "2026-12-20", colorHex: "F5B921", gatedByPlanSearch: true, stationsList: ["鸭绿江北街", "文储路", "观音路", "西窑", "金山北路", "英雄公园", "铁山路", "北塔", "沈阳大学", "中街", "大南门", "市妇婴医院", "大南边门", "南塔", "自动化所机器人中心", "市图书馆", "三好桥", "南堤西路", "长白岛", "马总", "竞赛", "浑河站", "族兴路", "下河湾", "满融", "高楼子", "葵松路", "雪松路", "沙柳路"], interchanges: ["北塔", "沈阳大学", "中街", "南塔", "市图书馆", "长白岛", "浑河站", "雪松路"]),
        ConstructionEntry(city: "sy", line: "9号线二期", segment: nil, stations: nil, stage: "建设中", detail: nil, expected: "预计2027年", source: "App即将开通数据", sourceDate: "2026-12-20", colorHex: "0095D2"),
        ConstructionEntry(city: "sz", line: "13号线南延", segment: nil, stations: 3, stage: "建设中", detail: nil, expected: "预计2027年", source: "App即将开通数据", sourceDate: "2026-12-20", colorHex: "DE7C00"),
        ConstructionEntry(city: "cq", line: "27号线一期", segment: nil, stations: 15, stage: "建设中", detail: nil, expected: "预计2027年", source: "App即将开通数据", sourceDate: "2026-12-20", colorHex: "0057B8"),
        ConstructionEntry(city: "cd", line: "S5线", segment: nil, stations: nil, stage: "建设中", detail: nil, expected: "预计2027年", source: "App即将开通数据", sourceDate: "2026-12-20", colorHex: "A7C6ED"),
        ConstructionEntry(city: "tj", line: "Z2线", segment: nil, stations: nil, stage: "建设中", detail: nil, expected: "预计2027年", source: "App即将开通数据", sourceDate: "2026-12-20", colorHex: "006BA6"),
        ConstructionEntry(city: "sjz", line: "1号线二期北段", segment: "福泽—东洋", stations: 2, stage: "建设中", detail: nil, expected: "预计2026年底", source: "石家庄轨道交通", sourceDate: "2026-12-20", colorHex: "E31D32"),
        ConstructionEntry(city: "sjz", line: "1号线三期", segment: "西王（不含）—槐安西路", stations: 2, stage: "建设中", detail: nil, expected: "预计2026年底", source: "石家庄轨道交通", sourceDate: "2026-12-20", colorHex: "E31D32"),
        ConstructionEntry(city: "sjz", line: "4号线一期", segment: "玉村南路—东垣东路", stations: 20, stage: "建设中", detail: nil, expected: "预计2027年9月", source: "石家庄轨道交通", sourceDate: "2026-12-20", colorHex: "9400D3"),
        ConstructionEntry(city: "sjz", line: "5号线一期", segment: "宫北路—谈固北大街", stations: 19, stage: "建设中", detail: nil, expected: "预计2027年底", source: "石家庄轨道交通", sourceDate: "2026-12-20", colorHex: "FF8C00"),
        ConstructionEntry(city: "sjz", line: "6号线一期", segment: "二十里铺—东佐路", stations: 9, stage: "建设中", detail: nil, expected: "预计2027年底", source: "石家庄轨道交通", sourceDate: "2026-12-20", colorHex: "00CED1"),
        // 11城补采 (user 2026-12-20 「那就踩上」): 规划/未批复, expected留空, 站序见 proactivity/construction-coords harvest-11a/b/c
        ConstructionEntry(city: "hb", line: "4号线一期", segment: "前沙—民族学院", stations: 30, stage: "规划/未批复", detail: nil, expected: nil, source: "https://gaoloumi.cc/forum.php?mod=viewthread&action=printable&tid=2763103", sourceDate: "2026-12-20", colorHex: "8E8E93"),
        ConstructionEntry(city: "hb", line: "5号线一期", segment: "南京路—东三环", stations: 25, stage: "规划/未批复", detail: nil, expected: nil, source: "https://news.qq.com/rain/a/20210312A08UDF00", sourceDate: "2026-12-20", colorHex: "8E8E93"),
        ConstructionEntry(city: "hb", line: "9号线一期（机场线）", segment: "哈尔滨西站—太平国际机场", stations: 2, stage: "规划/未批复", detail: nil, expected: nil, source: "https://zh.wikipedia.org/wiki/%E5%93%88%E7%88%BE%E6%BF%B1%E5%9C%B0%E9%90%B59%E8%99%9F%E7%B7%9A", sourceDate: "2026-12-20", colorHex: "8E8E93"),
        ConstructionEntry(city: "zz", line: "10号线二期", segment: "郑州西站—上街机场", stations: 10, stage: "规划/未批复（车站基础施工）", detail: nil, expected: nil, source: "https://zh.wikipedia.org/wiki/%E9%83%91%E5%B7%9E%E5%9C%B0%E9%93%8110%E5%8F%B7%E7%BA%BF", sourceDate: "2026-12-20", colorHex: "BD5A52"),
        ConstructionEntry(city: "xa", line: "3号线二期北段", segment: "保税区—水流", stations: 2, stage: "规划/未批复", detail: nil, expected: nil, source: "https://zh.wikipedia.org/wiki/%E8%A5%BF%E5%AE%89%E5%9C%B0%E9%93%813%E5%8F%B7%E7%BA%BF", sourceDate: "2026-12-20", colorHex: "B56CA1"),
        ConstructionEntry(city: "xa", line: "3号线二期西段", segment: "斗门南—鱼化寨", stations: 3, stage: "规划/未批复", detail: nil, expected: nil, source: "https://zh.wikipedia.org/wiki/%E8%A5%BF%E5%AE%89%E5%9C%B0%E9%93%813%E5%8F%B7%E7%BA%BF", sourceDate: "2026-12-20", colorHex: "B56CA1"),
        ConstructionEntry(city: "xa", line: "7号线一期", segment: "西北大学长安校区—耿镇", stations: 21, stage: "规划/未批复", detail: nil, expected: nil, source: "https://zh.wikipedia.org/wiki/%E8%A5%BF%E5%AE%89%E5%9C%B0%E9%93%817%E5%8F%B7%E7%BA%BF", sourceDate: "2026-12-20", colorHex: "8E8E93"),
        ConstructionEntry(city: "xa", line: "11号线一期", segment: "宝泉路—鱼化寨", stations: 12, stage: "规划/未批复", detail: nil, expected: nil, source: "http://www.rail-transit.com/file/upload/202402/18/1109095311197.pdf", sourceDate: "2026-12-20", colorHex: "8E8E93"),
        ConstructionEntry(city: "xa", line: "12号线一期", segment: "西晁—摆旗寨", stations: 8, stage: "规划/未批复", detail: nil, expected: nil, source: "http://www.rail-transit.com/file/upload/202402/18/1109095311197.pdf", sourceDate: "2026-12-20", colorHex: "8E8E93"),
        ConstructionEntry(city: "xa", line: "21号线一期", segment: "常家湾—港务大道", stations: 14, stage: "规划/未批复", detail: nil, expected: nil, source: "https://baike.quark.cn/baike?id=dcc20f541a5b4549b35410a17a6a8621", sourceDate: "2026-12-20", colorHex: "8E8E93"),
        ConstructionEntry(city: "nc", line: "5号线一期", segment: "双港—民园路西", stations: 33, stage: "规划/未批复", detail: nil, expected: nil, source: "https://zh.wikipedia.org/wiki/%E5%8D%97%E6%98%8C%E5%9C%B0%E9%93%815%E5%8F%B7%E7%BA%BF", sourceDate: "2026-12-20", colorHex: "8E8E93"),
        ConstructionEntry(city: "nc", line: "6号线一期", segment: "湾里—南昌大桥东", stations: 14, stage: "规划/未批复", detail: nil, expected: nil, source: "https://zh.wikipedia.org/wiki/%E5%8D%97%E6%98%8C%E5%9C%B0%E9%93%816%E5%8F%B7%E7%BA%BF", sourceDate: "2026-12-20", colorHex: "8E8E93"),
        ConstructionEntry(city: "nc", line: "3号线东延", segment: "京东大道—创新二路", stations: 2, stage: "规划/未批复", detail: nil, expected: nil, source: "https://zh.wikipedia.org/wiki/%E5%8D%97%E6%98%8C%E5%9C%B0%E9%93%813%E5%8F%B7%E7%BA%BF", sourceDate: "2026-12-20", colorHex: "0080C7"),
        ConstructionEntry(city: "jh", line: "金义线", segment: "塘雅—车辆段—综保区", stations: 3, stage: "规划/缓建", detail: nil, expected: nil, source: "https://zh.wikipedia.org/wiki/%E9%87%91%E5%8D%8E%E8%BD%A8%E9%81%93%E4%BA%A4%E9%80%9A", sourceDate: "2026-12-20", colorHex: "8E8E93"),
        ConstructionEntry(city: "jh", line: "义东线", segment: "明清宫—横店客运中心", stations: 2, stage: "规划/未批复", detail: nil, expected: nil, source: "https://zh.wikipedia.org/wiki/%E9%87%91%E5%8D%8E%E8%BD%A8%E9%81%93%E4%BA%A4%E9%80%9A", sourceDate: "2026-12-20", colorHex: "8E8E93"),
        ConstructionEntry(city: "jh", line: "金武永东线", segment: "罗店—明清宫", stations: 26, stage: "规划/未批复", detail: nil, expected: nil, source: "https://www.douyin.com/video/7149508187811482883?source=Baiduspider", sourceDate: "2026-12-20", colorHex: "8E8E93"),
        ConstructionEntry(city: "ly", line: "3号线", segment: "磁涧—诸葛", stations: 28, stage: "规划/未批复", detail: nil, expected: nil, source: "http://www.163.com/dy/article/HVHGQ2US0523OT4G.html", sourceDate: "2026-12-20", colorHex: "8E8E93"),
        ConstructionEntry(city: "ly", line: "4号线", segment: "邙岭大道—龙门石窟", stations: 12, stage: "规划/未批复", detail: nil, expected: nil, source: "http://www.163.com/dy/article/HVHGQ2US0523OT4G.html", sourceDate: "2026-12-20", colorHex: "8E8E93"),
        ConstructionEntry(city: "ty", line: "1号线二期", segment: "武宿1号2号航站楼—武宿3号航站楼", stations: 2, stage: "规划/未批复", detail: nil, expected: "预计2027年（未批复）", source: "https://zh.wikipedia.org/wiki/%E5%A4%AA%E5%8E%9F%E5%9C%B0%E9%93%81", sourceDate: "2026-12-20", colorHex: "8E8E93"),
        ConstructionEntry(city: "ty", line: "3号线一期", segment: "柴村—东峰", stations: 25, stage: "规划/未批复", detail: nil, expected: nil, source: "https://zh.wikipedia.org/wiki/%E5%A4%AA%E5%8E%9F%E5%9C%B0%E9%93%813%E5%8F%B7%E7%BA%BF", sourceDate: "2026-12-20", colorHex: "8E8E93"),
        ConstructionEntry(city: "nt", line: "3号线", segment: "华能路—锡通南区", stations: 23, stage: "规划/未批复", detail: nil, expected: nil, source: "https://www.travelchinaguide.com/cityguides/jiangsu/nantong/subway/", sourceDate: "2026-12-20", colorHex: "8E8E93"),
        ConstructionEntry(city: "nt", line: "4号线", segment: "东方大道—长江路", stations: 18, stage: "规划/未批复", detail: nil, expected: nil, source: "https://www.travelchinaguide.com/cityguides/jiangsu/nantong/subway/", sourceDate: "2026-12-20", colorHex: "8E8E93"),
        ConstructionEntry(city: "lz", line: "2号线二期", segment: "化工南路—东方红广场", stations: 24, stage: "规划/未批复", detail: nil, expected: nil, source: "https://zh.wikipedia.org/wiki/%E5%85%B0%E5%B7%9E%E8%BD%A8%E9%81%93%E4%BA%A4%E9%80%9A", sourceDate: "2026-12-20", colorHex: "FF0000"),
        ConstructionEntry(city: "lz", line: "3号线一期", segment: "火车站—陡道沟", stations: 14, stage: "规划/未批复", detail: nil, expected: nil, source: "https://zh.wikipedia.org/wiki/%E5%85%B0%E5%B7%9E%E8%BD%A8%E9%80%93%E4%BA%A4%E9%80%9A", sourceDate: "2026-12-20", colorHex: "8E8E93"),
        ConstructionEntry(city: "hhht", line: "1号线二期", segment: "金川客运中心—西二环路", stations: 5, stage: "规划/未批复", detail: nil, expected: nil, source: "https://gaoloumi.cc/forum.php?mod=viewthread&tid=2687669&extra=page%3D1", sourceDate: "2026-12-20", colorHex: "E82311"),
        ConstructionEntry(city: "hhht", line: "3号线一期", segment: "沙梁子村—西菜园", stations: 20, stage: "规划/未批复", detail: nil, expected: nil, source: "https://zh.wikipedia.org/wiki/%E5%91%BC%E5%92%8C%E6%B5%A9%E7%89%B9%E5%9C%B0%E9%93%81", sourceDate: "2026-12-20", colorHex: "8E8E93"),
        ConstructionEntry(city: "hhht", line: "4号线一期", segment: "沁苑路—炼油厂生活区", stations: 14, stage: "规划/未批复", detail: nil, expected: nil, source: "https://zh.wikipedia.org/wiki/%E5%91%BC%E5%92%8C%E6%B5%A9%E7%89%B9%E5%9C%B0%E9%93%81", sourceDate: "2026-12-20", colorHex: "8E8E93"),
        ConstructionEntry(city: "wuhu", line: "2号线二期", segment: "鸠兹广场—江北火车站", stations: 9, stage: "规划/未批复", detail: nil, expected: nil, source: "https://zh.wikipedia.org/wiki/%E8%8A%9C%E6%B9%96%E8%BD%A8%E9%80%9A2%E5%8F%B7%E7%BA%BF", sourceDate: "2026-12-20", colorHex: "2271B3"),
        ConstructionEntry(city: "wuhu", line: "3号线", segment: "官陡门—峨溪路", stations: 22, stage: "规划/未批复", detail: nil, expected: nil, source: "https://gaoloumi.cc/forum.php/url=http:/gaoloumi.cc/x-apple-data-detectors:/forum.php?mod=viewthread&action=printable&tid=3315872", sourceDate: "2026-12-20", colorHex: "8E8E93"),
    ]

    private func load() {
        if let cached = UserDefaults.standard.data(forKey: "metro-construction-json"),
           let list = try? JSONDecoder().decode([ConstructionEntry].self, from: cached) {
            entries = list; loaded = true
        }
        let urls = [
            "https://cdn.jsdelivr.net/gh/Andy-transport/Subway-Lite@test/structure/construction-progress.json",
            "https://fastly.jsdelivr.net/gh/Andy-transport/Subway-Lite@test/structure/construction-progress.json",
            "https://raw.githubusercontent.com/Andy-transport/Subway-Lite/test/structure/construction-progress.json",
        ]
        func tryNext(_ i: Int) {
            guard i < urls.count, let u = URL(string: urls[i]) else { loaded = true; return }
            URLSession.shared.dataTask(with: u) { data, _, _ in
                DispatchQueue.main.async {
                    if let data = data,
                       let list = try? JSONDecoder().decode([ConstructionEntry].self, from: data) {
                        entries = list; loaded = true
                        UserDefaults.standard.set(data, forKey: "metro-construction-json")
                    } else { tryNext(i + 1) }
                }
            }.resume()
        }
        tryNext(0)
    }
    /// Pull-to-refresh (user 2026-12-19): re-fetch the cloud
    /// JSON bypassing the on-device cache.
    private func refresh() async {
        let urls = [
            "https://cdn.jsdelivr.net/gh/Andy-transport/Subway-Lite@test/structure/construction-progress.json",
            "https://fastly.jsdelivr.net/gh/Andy-transport/Subway-Lite@test/structure/construction-progress.json",
            "https://raw.githubusercontent.com/Andy-transport/Subway-Lite/test/structure/construction-progress.json",
        ]
        for str in urls {
            guard let u = URL(string: str) else { continue }
            var req = URLRequest(url: u)
            req.cachePolicy = .reloadIgnoringLocalCacheData
            if let (data, _) = try? await URLSession.shared.data(for: req),
               let list = try? JSONDecoder().decode([ConstructionEntry].self, from: data) {
                entries = list; loaded = true
                UserDefaults.standard.set(data, forKey: "metro-construction-json")
                return
            }
        }
        loaded = true
    }
}

struct ReservedView: View {
    @EnvironmentObject var store: SettingsStore
    @StateObject private var reserved = ReservedStore()
    @State private var query = ""

    var body: some View {
        // All 48 cities have the entry (user 2026-12-19);
        // cities without verified reserved data show 暂无.
        Group {
        List {
            ForEach(reserved.groups(query: query, city: store.city), id: \.lines) { group in
                Section(group.lines) {
                    ForEach(group.items, id: \.self) { e in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Text(e.station).font(.headline)
                                Spacer()
                                ForEach(reserved.chips[e.station + "|" + (e.lines ?? "")] ?? [], id: \.name) { chip in
                                    Text(chip.name)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(Color(hex: chip.text))
                                        .lineLimit(1)
                                        .padding(.horizontal, 6)
                                        .frame(height: 20)
                                        .background(Color(hex: chip.color))
                                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                                }
                                if let r = e.reserved, !r.isEmpty {
                                    Text(r)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(.white)
                                        .lineLimit(1)
                                        .padding(.horizontal, 6)
                                        .frame(height: 20)
                                        .background(Color.gray)
                                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                                }
                            }
                            if let loc = e.location, !loc.isEmpty {
                                HStack(alignment: .top, spacing: 6) {
                                    Text(store.t("rsv.location")).foregroundColor(.secondary).font(.footnote)
                                    Text(loc).font(.footnote)
                                }
                            }
                            if let st = e.status, !st.isEmpty {
                                HStack(alignment: .top, spacing: 6) {
                                    Text(store.t("rsv.status")).foregroundColor(.secondary).font(.footnote)
                                    Text(st).font(.footnote)
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
            if reserved.groups(query: query, city: store.city).isEmpty {
                Text(store.t("rsv.empty")).foregroundColor(.secondary)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            SettingsSearchBar(text: $query, prompt: store.t("rsv.searchPh"))
                .background(.bar)
        }
        }
        .navigationTitle(store.t("more.reserved"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { reserved.fetchChips(city: store.city, bridge: store.bridge) }
        // City switch clears the query (user 2026-12-17
        // 搜索只搜当前城市）.
        .onChange(of: store.city) { _ in query = "" }
        .padContentColumn()
    }
}

// MARK: - Siri

struct SiriView: View {
    @EnvironmentObject var store: SettingsStore
    @Environment(\.colorScheme) var colorScheme
    /// City engine for the armed-alert line badge (same
    /// NativeCityDataCache load as FlowView); nil until loaded.
    @State private var engine: TransferEngine?
    private let featureIDs = ["openApp", "firstTrain", "lastTrain", "lastTrainAlert", "nextTrainArrival", "planRoute",
                               "planViaRoute", "nearestStation", "timetable", "lineMap"]
    private var headerIcon: UIImage? {
        // Dedup: header artwork was byte-identical to the settings-row
        // SetIconSiri pair; load that single bundled pair.
        if colorScheme == .dark, let dark = UIImage(named: "SetIconSiriDark") { return dark }
        return UIImage(named: "SetIconSiri")
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    if let img = headerIcon {
                        Image(uiImage: img).resizable().scaledToFit()
                            .frame(width: 60, height: 60)
                            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    }
                    Text(store.t("siri.header")).font(.title.weight(.bold))
                        .padding(.top, 8)
                    Text(store.t("siri.cardIntro")).font(.body).foregroundColor(.secondary)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(uiColor: .secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
            }
            Section {
                // Old logic restored (user 2026-12-12): tapping a
                // shortcut row enters the Shortcuts add page
                // (store.addShortcut -> donate + shortcuts://
                // create-shortcut).
                ForEach(featureIDs, id: \.self) { id in
                    Button(action: { store.addShortcut(id) }) {
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(store.t("siri.\(id)")).font(.headline)
                                    .foregroundColor(.primary)
                                Text(store.t("siri.say", vars: ["p": store.t("siri.\(id).p")]))
                                    .font(.subheadline).foregroundColor(.secondary)
                                Text(store.t("siri.help.\(id)")).font(.body)
                                    .foregroundColor(.primary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundColor(.secondary)
                        }
                        .padding(.vertical, 2)
                        .contentShape(Rectangle())
                    }
                }
            } header: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.t("siri.shortcuts.title"))
                    Text(store.t("siri.shortcuts.desc")).font(.footnote).textCase(nil)
                }
            }
            // C75: 上海地铁次卡快捷指令 (user 2026-12-25):
            // only when the current city is Shanghai, in the
            // shortcuts area; install page lists the five
            // iCloud shortcuts in install order (subroutines,
            // main, NFC).
            if store.city == "sh" {
                Section {
                    NavigationLink {
                        ShanghaiPassShortcutsView()
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("上海地铁次卡快捷指令").font(.headline)
                            Text("共 5 个，请按顺序逐个安装").font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
            Section {
                Text(store.t("siri.help.outro")).font(.body).foregroundColor(.secondary)
            }
            Section {
                Button(action: { store.openLastTrainAlertShortcut() }) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.t("siri.notif")).font(.headline).foregroundColor(.primary)
                            Text(store.t("siri.notif.desc")).font(.subheadline).foregroundColor(.secondary)
                        }
                        Spacer()
                        Text(store.notifStatusText()).foregroundColor(.secondary)
                    }
                    .padding(.vertical, 2)
                }
                // Currently armed alert (set via Siri's 末班车通知）:
                // line badge + station + last-train time, with a
                // 关闭 button that cancels the pending notifications.
                // Separate row so its button never conflicts with
                // the card's own tap (openLastTrainAlertShortcut).
                if let alert = store.lastTrainAlert {
                    HStack(spacing: 10) {
                        alertLineBadge(alert.line)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(alert.station).font(.subheadline).foregroundColor(.primary)
                            Text(store.t("siri.notif.current",
                                         vars: ["dir": engine?.dirStationStr(alert.dir, station: alert.station) ?? alert.dir, "time": alert.time]))
                                .font(.caption).foregroundColor(.secondary)
                        }
                        Spacer()
                        Button(store.t("siri.notif.off")) { store.cancelLastTrainAlert() }
                            .buttonStyle(.borderless)
                            .foregroundColor(.red)
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .navigationTitle(store.t("more.siri"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            store.refreshNotifStatus()
            store.refreshLastTrainAlert()
            NativeCityDataCache.shared.load(store.city) { data in
                if let data = data {
                    engine = TransferEngine(data: data, lang: store.effectiveLanguage)
                }
            }
        }
        .padContentColumn()
    }

    /// Official-colour line badge for the armed alert's line
    /// (same flowLineChip lookup as FlowView; unknown lines get
    /// the grey fallback chip). Empty until the city data loads.
    @ViewBuilder private func alertLineBadge(_ name: String) -> some View {
        if let e = engine {
            let chip = e.flowLineChip(name)
            LineBadgeView(parts: e.badgeParts(lineKey: chip.key,
                                              lineName: chip.key.isEmpty ? name : nil),
                          colorHex: chip.color, textHex: chip.text)
        }
    }
}

/// 上海地铁次卡快捷指令安装页 (C75): five iCloud shortcuts,
/// install order subroutines -> main -> NFC. Do not rename
/// them, do not change the payment card, and enable the
/// automation afterwards (user instructions verbatim).
struct ShanghaiPassShortcutsView: View {
    @Environment(\.colorScheme) var colorScheme
    /// 轻地铁 app icon for every row (user 2026-12-25).
    private var appIcon: UIImage? {
        if colorScheme == .dark, let dark = UIImage(named: "AppIcon60x60@3x~dark") { return dark }
        return UIImage(named: "AppIcon60x60@3x")
    }
    private let items: [(name: String, id: String)] = [
        ("查询（子程序）", "1429511c88aa4d5aabe65f15ee329012"),
        ("续购（子程序）", "ccfa73439eaf4783b789ccbc9566f8e8"),
        ("校准（子程序）", "99ffd41b9c89422eaf814d8fb76ab8fc"),
        ("主程序", "61c289a1991742298bc1d4c0a00efae4"),
        ("NFC", "73a1eb27ddac450b88f2054c03c48864"),
    ]

    var body: some View {
        List {
            Section {
                Text("请按下面顺序逐个点开安装：先装三个子程序，再装主程序，最后装 NFC。")
                    .font(.body).foregroundColor(.secondary)
                Text("安装后不要改名，不要改付款卡，并启用自动化。")
                    .font(.body).foregroundColor(.secondary)
            }
            Section {
                ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                    if let url = URL(string: "https://www.icloud.com/shortcuts/\(item.id)") {
                        Link(destination: url) {
                            HStack(spacing: 10) {
                                if let icon = appIcon {
                                    Image(uiImage: icon).resizable().scaledToFit()
                                        .frame(width: 36, height: 36)
                                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                }
                                Text("\(idx + 1). \(item.name)")
                                    .font(.headline).foregroundColor(.primary)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 2)
                            .contentShape(Rectangle())
                        }
                    }
                }
            }
        }
        .navigationTitle("上海地铁次卡快捷指令")
        .navigationBarTitleDisplayMode(.inline)
        .padContentColumn()
    }
}

struct SiriHelpView: View {
    @EnvironmentObject var store: SettingsStore
    // Same order as the feature list on SiriView.
    private let featureIDs = ["openApp", "firstTrain", "lastTrain", "lastTrainAlert", "nextTrainArrival", "planRoute",
                               "planViaRoute", "nearestStation", "timetable", "lineMap"]

    var body: some View {
        List {
            Section {
                Text(store.t("siri.help.intro")).font(.body)
            }
            ForEach(featureIDs, id: \.self) { id in
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(store.t("siri.\(id)")).font(.headline)
                        Text(store.t("siri.say", vars: ["p": store.t("siri.\(id).p")]))
                            .font(.subheadline).foregroundColor(.secondary)
                        Text(store.t("siri.help.\(id)")).font(.body)
                    }
                    .padding(.vertical, 2)
                }
            }
            Section {
                Text(store.t("siri.help.outro")).font(.body)
            }
        }
        .navigationTitle(store.t("siri.help.title"))
        .navigationBarTitleDisplayMode(.inline)
        .padContentColumn()
    }
}

// MARK: - About

// MARK: - About

/// About page in the WeChat layout (user 2026-12-06): centred icon +
/// app name + Version line on top, plain full-width rows below,
/// centred legal links + copyright line at the bottom. The four
/// WeChat rows come first （去评分 / 功能介绍 / 版本更新）;
/// 投诉 row removed (26B06, user 2026-12-16).
/// every pre-existing entry is kept in the second row group.
struct AboutView: View {
    @EnvironmentObject var store: SettingsStore
    @Environment(\.colorScheme) private var scheme
    @State private var showUpdateResult = false
    @State private var showProInfo = false

    private var appIcon: UIImage? {
        // Loose bundle files (decoded by build.sh from app/icons.json).
        // Dark variant by theme; light artwork as fallback.
        if scheme == .dark, let dark = UIImage(named: "AppIcon60x60@3x~dark") { return dark }
        return UIImage(named: "AppIcon60x60@3x")
    }

    /// "Version 1.0.0" only (user 2026-12-06: the tap-to-reveal
    /// build number is removed; the whatsnew marker still keys
    /// off CFBundleVersion in AppDelegate, untouched).
    private var versionText: String {
        store.t("more.about.versionLine", vars: ["v": store.shortVersion])
    }

    /// Message for the 版本更新 result alert (user 2026-12-06):
    /// new version (with release notes when the cloud file carries
    /// them), up to date (naming the current build), or failed.
    private var updateResultMessage: String {
        switch store.updateCheckResult {
        case .newVersion(let v, let b, let notes):
            // No App Store page to send the user to yet: do not
            // advertise a build they cannot get here (26A99).
            guard !SettingsStore.appStoreID.isEmpty else {
                return store.t("more.about.update.none")
            }
            let head = store.t("more.about.update.new", vars: ["v": v, "b": b])
            return notes.isEmpty ? head : head + "\n" + notes
        case .upToDate:
            return store.t("more.about.update.latest",
                           vars: ["v": store.shortVersion, "b": store.buildVersion])
        case .failed, nil:
            return store.t("more.about.update.failed")
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                mainRows
                secondaryRows
                footer
            }
            .padding(.bottom, 36)
        }
        .navigationTitle(store.t("more.about"))
        .navigationBarTitleDisplayMode(.inline)
        // 版本更新： tapping the row runs a real check against the
        // cloud version.json (SettingsStore.checkForUpdate); this
        // alert presents the result. Updates go through the App
        // Store (formal) / TestFlight (beta) only (26A99) — no
        // external download page is offered.
        .onChange(of: store.updateCheckResult) { result in
            if result != nil { showUpdateResult = true }
        }
        .alert(store.t("more.about.pro"), isPresented: $showProInfo) {
            Button(store.t("native.done"), role: .cancel) {}
        } message: {
            Text(store.t("more.about.pro.body"))
        }
        .alert(store.t("more.about.update"), isPresented: $showUpdateResult) {
            if case .newVersion = store.updateCheckResult,
               !SettingsStore.appStoreID.isEmpty {
                Button(store.t("more.about.update.appstore")) {
                    _ = store.openAppStoreUpdate()
                }
            }
            Button(store.t("native.done"), role: .cancel) {}
        } message: {
            Text(updateResultMessage)
        }
        .padContentColumn(background: Color(uiColor: .systemBackground))
    }

    private var header: some View {
        VStack(spacing: 10) {
            if let icon = appIcon {
                Image(uiImage: icon).resizable().scaledToFit().frame(width: 72, height: 72)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            Text(store.t("app.name")).font(.title3.weight(.semibold))
            Text(versionText).font(.body).foregroundColor(.primary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 48)
        .padding(.bottom, 36)
    }


    private var mainRows: some View {
        VStack(spacing: 0) {
            hairline
            actionRow(store.t("more.about.rate")) { store.requestReview() }
            // PRO说明 button (user 2026-12-21): explains PRO.
            actionRow(store.t("more.about.pro")) { showProInfo = true }
            navRow(store.t("more.whatsnew.title"), route: .whatsNew)
            actionRow(store.t("more.about.update"),
                      value: store.updateChecking ? store.t("more.about.update.checking") + ((store.updateDownloadProgress?.text.isEmpty == false) ? " " + (store.updateDownloadProgress?.text ?? "") : "") : nil) {
                store.checkForUpdate()
            }
        }
    }

    /// Legal documents that are not bottom links. The contact
    /// channels （QQ交流群/小红书/抖音/抖音交流群/微信公众号）
    /// moved to the 联系我们 page (user 2026-12-06
    /// 「都放到这个里面」) — About keeps only these three rows.
    private var secondaryRows: some View {
        VStack(spacing: 0) {
            // No leading hairline or top gap here: the last main
            // row already ends with a hairline, and the SDK row
            // must keep the same 52pt spacing as every other row
            // (user 2026-12-09).
            navRow(store.t("more.sdkList"), route: .sdkList)
            navRow(store.t("more.dataSources"), route: .dataSources)
            navRow(store.t("more.copyright"), route: .copyright)
        }
    }

    private var footer: some View {
        VStack(spacing: 10) {
            Text(store.t("more.about.disclaimer"))
                .font(.footnote).foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            HStack(spacing: 18) {
                NavigationLink(value: SettingsRoute.agreement) {
                    Text("《\(store.t("more.agreement"))》")
                }
                .buttonStyle(.plain)
                NavigationLink(value: SettingsRoute.privacy) {
                    Text("《\(store.t("more.privacy"))》")
                }
                .buttonStyle(.plain)
            }
            .font(.footnote)
            .foregroundColor(Color(red: 0.341, green: 0.420, blue: 0.584))
            Text(store.t("more.about.rights"))
                .font(.footnote).foregroundColor(.secondary)
            // Fixed English copyright line below the localized one
            // (user 2026-12-06). Hidden in English UI, where the
            // localized line already reads exactly this.
            if store.effectiveLanguage != .english {
                Text("Copyright © 2026 Subway Lite. All rights reserved.")
                    .font(.footnote).foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 44)
        .padding(.horizontal, 24)
    }

    // MARK: Row pieces

    private var hairline: some View {
        Divider().padding(.leading, 20)
    }

    private func rowLabel(_ title: String, value: String? = nil) -> some View {
        HStack(spacing: 8) {
            Text(title).foregroundColor(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer()
            if let value = value {
                Text(value).foregroundColor(.secondary)
            }
            Image(systemName: "chevron.right").font(.footnote).foregroundColor(.secondary)
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }

    private func actionRow(_ title: String, value: String? = nil, action: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            Button(action: action) { rowLabel(title, value: value) }
                .buttonStyle(.plain)
            hairline
        }
    }

    private func navRow(_ title: String, route: SettingsRoute) -> some View {
        VStack(spacing: 0) {
            NavigationLink(value: route) { rowLabel(title) }
                .buttonStyle(.plain)
            hairline
        }
    }
}

// MARK: - 创作团队 (user 2026-12-13)

/// Credits page (user 2026-12-13「创做团队」; restructured
/// 2026-12-16): three group entries （技术/测试/运营）, each
/// pushing a secondary menu page with that group's members
/// — not in-place folding. Group rows carry the user's grey
/// two-people tile (cut out, not redrawn); member rows keep
/// their per-group tiles. Names verbatim, not translated;
/// 卡布叻葳蕤在技术组，右侧标注技术顾问（无特别鸣谢分组）.
struct TeamView: View {
    @EnvironmentObject var store: SettingsStore

    private func groupRow(_ titleKey: String, icon: String,
                          members: [(name: String, noteKey: String?)],
                          hideTop: Bool = false,
                          hideBottom: Bool = false) -> some View {
        NavigationLink(destination: TeamGroupView(titleKey: titleKey,
                                                  icon: icon,
                                                  members: members)) {
            HStack(spacing: 12) {
                SetIcon(name: "SetIconTeamGroup")
                Text(store.t(titleKey)).foregroundColor(.primary)
                Spacer()
            }
        }
        // Separators stay inside the card (user 2026-12-19
        // 分隔线溢出卡片上下）: no line above first / below last.
        .listRowSeparator(hideTop ? .hidden : .visible, edges: .top)
        .listRowSeparator(hideBottom ? .hidden : .visible, edges: .bottom)
    }

    var body: some View {
        List {
            Section(store.t("more.team.dev")) {
                groupRow("more.team.tech", icon: "SetIconTeamTech", members: [
                    ("寒", "more.team.developer"),
                    ("Kevin", "more.team.advisor"),
                    ("卡布叻葳蕤", "more.team.advisor"),
                ], hideTop: true)
                groupRow("more.team.test", icon: "SetIconTeamTest", members: [
                    ("麻条条Matt", nil),
                    ("飞鱼-Dophin", nil),
                    ("白猫.Libing", nil),
                    ("小欣Cynthia", nil),
                    ("DKZ4G-01002", "more.team.art"),
                    ("京丰0006.📸", nil),
                    ("wma-ce", nil),
                    ("干什么", "more.team.art"),
                ])
                groupRow("more.team.ops", icon: "SetIconTeamOps", members: [
                    ("闫总", nil),
                    ("CRの瑞雪迎春", nil),
                    ("兔糖-栖燕影", "more.team.drawing"),
                ], hideBottom: true)
            }
        }
        .navigationTitle(store.t("more.team"))
        .navigationBarTitleDisplayMode(.inline)
        .padContentColumn()
    }
}

/// One 创作团队 group's secondary menu page: its members.
struct TeamGroupView: View {
    @EnvironmentObject var store: SettingsStore
    let titleKey: String
    let icon: String
    let members: [(name: String, noteKey: String?)]

    var body: some View {
        List {
            Section {
                ForEach(Array(members.enumerated()), id: \.offset) { idx, m in
                    HStack(spacing: 12) {
                        SetIcon(name: icon)
                        Text(m.name).foregroundColor(.primary)
                        Spacer()
                        if let noteKey = m.noteKey {
                            Text(store.t(noteKey))
                                .foregroundColor(.secondary)
                        }
                    }
                    // Divider lines between members (user
                    // 2026-12-17 「创作团队分隔线」).
                    .listRowSeparator(idx == 0 ? .hidden : .visible, edges: .top)
                    .listRowSeparator(idx == members.count - 1 ? .hidden : .visible, edges: .bottom)
                    .listRowSeparatorTint(
                        Color(uiColor: .separator))
                }
            }
        }
        .navigationTitle(store.t(titleKey))
        .navigationBarTitleDisplayMode(.inline)
        .padContentColumn()
    }
}

// MARK: - 联系我们 (user 2026-12-06)

/// All contact channels in one place (user 2026-12-06「都放到这个
/// 里面」): moved out of About's second group, same rows, same
/// store actions (joinQQGroup / openXiaohongshu / openDouyin /
/// joinDouyinGroup / openWeChatOfficial), same copy-fallback
/// alerts. （微信交流群入口已取消，user 2026-12-13.)
struct ContactView: View {
    @EnvironmentObject var store: SettingsStore
    @State private var showQQCopied = false
    @State private var showXhsCopied = false
    @State private var showWechatCopied = false
    @State private var showDouyinGroupCopied = false
    @State private var showEmailCopied = false

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                hairline
                actionRow(store.t("more.about.qq"), value: "619939041") {
                    if !store.joinQQGroup() { showQQCopied = true }
                }
                actionRow(store.t("more.about.xhs"), value: "5950270134") {
                    if !store.openXiaohongshu() { showXhsCopied = true }
                }
                actionRow(store.t("more.about.douyinOfficial"), value: "34505309448") { store.openDouyin(userID: "34505309448") }
                actionRow(store.t("more.about.douyinGroup"), value: "730396422283") {
                    if !store.joinDouyinGroup() { showDouyinGroupCopied = true }
                }
                actionRow(store.t("more.about.wechat"), value: "Subway-tools-2026") {
                    if !store.openWeChatOfficial() { showWechatCopied = true }
                }
                actionRow(store.t("more.about.email"), value: "subwaylite.app@gmail.com") {
                    if !store.openEmail() { showEmailCopied = true }
                }
            }
            .padding(.top, 28)
            .padding(.bottom, 36)
        }
        .navigationTitle(store.t("more.contact"))
        .navigationBarTitleDisplayMode(.inline)
        // QQ交流群 fallback: QQ not installed / scheme cannot open,
        // the group number was copied instead (SettingsStore).
        .alert(store.t("more.about.qq"), isPresented: $showQQCopied) {
            Button(store.t("native.done"), role: .cancel) {}
        } message: {
            Text(store.t("more.about.qq.copied"))
        }
        // 小红书 fallback: Xiaohongshu not installed / scheme cannot
        // open, the ID was copied instead (SettingsStore).
        .alert(store.t("more.about.xhs"), isPresented: $showXhsCopied) {
            Button(store.t("native.done"), role: .cancel) {}
        } message: {
            Text(store.t("more.about.xhs.copied"))
        }
        // 微信公众号： no reliable WeChat scheme for a specific
        // official account, the WeChat ID was copied instead
        // (SettingsStore).
        .alert(store.t("more.about.wechat"), isPresented: $showWechatCopied) {
            Button(store.t("native.done"), role: .cancel) {}
        } message: {
            Text(store.t("more.about.wechat.copied"))
        }
        // 抖音交流群： no reliable Douyin scheme to open a specific
        // group by number, the group number was copied instead
        // (SettingsStore).
        .alert(store.t("more.about.douyinGroup"), isPresented: $showDouyinGroupCopied) {
            Button(store.t("native.done"), role: .cancel) {}
        } message: {
            Text(store.t("more.about.douyinGroup.copied"))
        }
        .alert(store.t("more.about.email"), isPresented: $showEmailCopied) {
            Button(store.t("native.done"), role: .cancel) {}
        } message: {
            Text(store.t("more.about.email.copied"))
        }
        .padContentColumn(background: Color(uiColor: .systemBackground))
    }

    // MARK: Row pieces (same style as AboutView)

    private var hairline: some View {
        Divider().padding(.leading, 20)
    }

    private func rowLabel(_ title: String, value: String? = nil) -> some View {
        HStack(spacing: 8) {
            Text(title).foregroundColor(.primary)
            Spacer()
            if let value = value {
                Text(value).foregroundColor(.secondary)
            }
            Image(systemName: "chevron.right").font(.footnote).foregroundColor(.secondary)
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }

    private func actionRow(_ title: String, value: String? = nil, action: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            Button(action: action) { rowLabel(title, value: value) }
                .buttonStyle(.plain)
            hairline
        }
    }
}

/// 截长图 share payload (客流 page, 2026-12-06) — mirrors
/// NotesView's NotesSharePayload/NotesImageItemSource (those
/// are private to NotesView.swift): the image rides as an
/// activity item source so the sheet previews the image
/// itself and offers 保存图像 (NSPhotoLibraryAddUsageDescription
/// already in Info.plist).
private struct FlowLongSharePayload: Identifiable {
    let id = UUID()
    let items: [Any]
    let subject: String
}

private final class FlowLongImageItemSource: NSObject, UIActivityItemSource {
    private let image: UIImage
    private let title: String

    init(image: UIImage, title: String) {
        self.image = image
        self.title = title
        super.init()
    }

    func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any {
        image
    }

    func activityViewController(_ activityViewController: UIActivityViewController, itemForActivityType activityType: UIActivity.ActivityType?) -> Any? {
        image
    }

    func activityViewControllerLinkMetadata(_ activityViewController: UIActivityViewController) -> LPLinkMetadata? {
        let metadata = LPLinkMetadata()
        metadata.title = title
        metadata.imageProvider = NSItemProvider(object: image)
        return metadata
    }
}

private struct FlowLongActivityView: UIViewControllerRepresentable {
    let items: [Any]
    let subject: String

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
        vc.setValue(subject, forKey: "subject")
        return vc
    }

    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {
        if let pop = vc.popoverPresentationController, pop.sourceView == nil {
            pop.sourceView = vc.view
            pop.sourceRect = CGRect(x: vc.view.bounds.midX, y: vc.view.bounds.midY, width: 0, height: 0)
            pop.permittedArrowDirections = []
        }
    }
}


// MARK: - 信息通知 / 票价提示 (2026-12-06, user)

/// Fetch a small JSON data file (service-alerts / fare-info)
/// through RemoteData's central source configuration.
func fetchBranchJSON<T: Decodable>(_ type: T.Type, path: String,
                                           forceRefresh: Bool,
                                           progress: @escaping (DownloadProgressState) -> Void = { _ in }) async -> T? {
    // RemoteData: primary jsDelivr + alternate hosts + GitHub raw
    // (same ref/path), JSON-decode validation before a copy is
    // accepted or cached, last-good cache on total network failure.
    let data = await RemoteData.fetch(path: path,
                                      forceRefresh: forceRefresh, timeout: 8,
                                      progress: progress,
                                      validate: { (try? JSONDecoder().decode(T.self, from: $0)) != nil })
    guard let data = data else { return nil }
    return try? JSONDecoder().decode(T.self, from: data)
}

/// One service-alert entry (web/service-alerts.json schema —
/// same file the web timetable cards read).
struct NoticeAlertItem: Decodable, Identifiable, Equatable {
    var id: String { city + "|" + title + "|" + from }
    let city: String
    let type: String
    let title: String
    let body: String
    let from: String
    let to: String?
    let source: String?
    let lines: [String]?
    let published: String?
}

/// 信息通知： the current city's service notices, fetched from
/// the same jsDelivr file as the web cards. Pull-to-refresh
/// (user: 通知加刷新) plus a toolbar refresh button. Opens
/// with a cache-bypassing fetch and re-checks every 60s while
/// on screen (user: 自动更新）; the .task loop is cancelled
/// when the page is left. Unchanged data is not reassigned,
/// so polling never flickers or disturbs scrolling.
struct NoticeView: View {
    @EnvironmentObject var store: SettingsStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var alerts: [NoticeAlertItem] = []
    @State private var loaded = false
    @State private var downloadProgress: DownloadProgressState? = nil

    private var visible: [NoticeAlertItem] {
        let today = Self.todayString()
        return alerts.filter { a in
            a.city == store.city && (a.to == nil || a.to! >= today)
        }
    }

    static func todayString() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f.string(from: Date())
    }

    func load(forceRefresh: Bool = false) async {
        downloadProgress = DownloadProgressState()
        if let decoded = await fetchBranchJSON([NoticeAlertItem].self,
                                               path: "web/service-alerts.json",
                                               forceRefresh: forceRefresh,
                                               progress: { prog in DispatchQueue.main.async { downloadProgress = prog } }),
           decoded != alerts {
            alerts = decoded
        }
        loaded = true
        downloadProgress = nil
    }

    var body: some View {
        List {
            if visible.isEmpty {
                Text(store.t(loaded ? "notice.empty" : "map.downloadingShort") + (!loaded && (downloadProgress?.text.isEmpty == false) ? " " + (downloadProgress?.text ?? "") : ""))
                    .foregroundColor(.secondary)
            }
            ForEach(visible) { a in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(store.t("alerts.type." + a.type))
                            .font(.caption).bold()
                            .foregroundColor(.accentColor)
                        Spacer()
                        Text(a.to == nil ? a.from : a.from + " – " + a.to!)
                            .font(.caption).foregroundColor(.secondary)
                    }
                    Text(a.title).font(.headline)
                    Text(a.body).font(.subheadline).foregroundColor(.secondary)
                    if let s = a.source {
                        Text(store.t("alerts.source", vars: ["s": s]))
                            .font(.caption).foregroundColor(.secondary)
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .navigationTitle(store.t("more.notice"))
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: { Task { await load(forceRefresh: true) } }) {
                    Label(store.t("flow.refresh"),
                          systemImage: "arrow.clockwise")
                        .labelStyle(.iconOnly)
                }
            }
        }
        .refreshable { await load(forceRefresh: true) }
        .task {
            await load(forceRefresh: true)
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 60_000_000_000)
                if Task.isCancelled { break }
                // 资讯自动刷新 off: no 60s polling (initial load
                // and manual refresh above still work).
                if scenePhase == .active && store.infoRefresh {
                    await load(forceRefresh: true)
                }
            }
        }
        .padContentColumn()
    }
}

/// 票价提示： per-city fare rules (web/fare-info.json), shown
/// for the current city and following city switches. Same
/// auto-update as 信息通知： cache-bypassing fetch on open,
/// then every 60s while on screen; unchanged data is not
/// reassigned.
struct FareTipView: View {
    @EnvironmentObject var store: SettingsStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var fares: [String: String] = [:]
    @State private var loaded = false
    @State private var downloadProgress: DownloadProgressState? = nil

    func load(forceRefresh: Bool = false) async {
        downloadProgress = DownloadProgressState()
        if let decoded = await fetchBranchJSON([String: String].self,
                                               path: "web/fare-info.json",
                                               forceRefresh: forceRefresh,
                                               progress: { prog in DispatchQueue.main.async { downloadProgress = prog } }),
           decoded != fares {
            fares = decoded
        }
        loaded = true
        downloadProgress = nil
    }

    var body: some View {
        List {
            Section(header: Text(store.t("city." + store.city))) {
                if let text = fares[store.city] {
                    Text(text).font(.body)
                } else {
                    Text(store.t(loaded ? "faretip.empty" : "map.downloadingShort") + (!loaded && (downloadProgress?.text.isEmpty == false) ? " " + (downloadProgress?.text ?? "") : ""))
                        .foregroundColor(.secondary)
                }
            }
        }
        .navigationTitle(store.t("more.faretip"))
        .refreshable { await load(forceRefresh: true) }
        .task {
            await load(forceRefresh: true)
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 60_000_000_000)
                if Task.isCancelled { break }
                // 资讯自动刷新 off: no 60s polling (initial load
                // and manual refresh above still work).
                if scenePhase == .active && store.infoRefresh {
                    await load(forceRefresh: true)
                }
            }
        }
        .padContentColumn()
    }
}
