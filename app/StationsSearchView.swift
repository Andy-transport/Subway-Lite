import UIKit
import SwiftUI
import Combine
import WidgetKit

// MARK: - Native Search page (搜索 tab -> SwiftUI, SDK 27.2)
//
// Mirrors the web station panel (web/template.html #stationPanel):
// search field + 取消 button (dropped 2026-12-01 at user
// request, restored 2026-12-02 at user request; pick mode
// keeps a back chevron instead of the 取消 button), pick
// banner (选择出发站/选择到达站） when the page was opened as an
// endpoint picker, count line, station rows (name +
// English/pinyin subtitle) ordered by line order, empty state.
// Matching reuses TransferEngine.filteredStations (name /
// Hant / pinyin / initials — the web 搜索 tab's exact semantics).
//
// Row taps (and the pick-mode back chevron) keep the web
// behaviour single-sourced: they call the web's goStation /
// closeStations over the bridge, so the
// endpoint-pick flow (set endpoint -> transfer tab), the map
// locate flow (setTab('map') + locateStation) and the no-coordinate
// error path all run exactly as before; the resulting tabChanged
// posts present/dismiss the native pages.
//
// Note: the OD search history （搜索历史， per-city cap 10) lives on
// the Transfer page in the web UI — the 搜索 tab itself has no
// history list — so none is added here either; the native Transfer
// page already owns it (TransferHistory).

/// Featured stations （特色站， user 2026-12-06 「都加」):
/// featured/<city>.json ({ "stations": [{station, lines,
/// feature, source}] }, Beijing only for now) drives the
/// station-page tag + description here and the line-map
/// star marks in web/template.html (same file inlined as
/// FEATURED_SEED). Cached per city; a missing file or
/// station simply means "not featured" — nothing invented.
enum FeaturedStationStore {
    private static var cacheCity: String?
    private static var byStation: [String: String] = [:] // station -> feature text (may be empty)

    static func feature(city: String, station: String) -> String? {
        if cacheCity != city {
            cacheCity = city
            byStation = [:]
            if let url = TransferDataLoader.urlForPath("featured/\(city).json"),
               let data = try? Data(contentsOf: url),
               let root = TransferJSON.parse(data),
               let list = root["stations"]?.arr {
                for item in list {
                    if let name = item["station"]?.str {
                        byStation[name] = item["feature"]?.str ?? ""
                    }
                }
            }
        }
        return byStation[station]
    }
}

protocol StationsSearchBridge: AnyObject {
    var stationsCurrentCity: String { get }
    var stationsSettingsStore: SettingsStore? { get }
    func stationsEvaluateJS(_ js: String, completion: ((Any?) -> Void)?)
    func stationsGoStation(_ name: String, pickFor: String?)
    /// Set one transfer endpoint ('from' / 'to') to this
    /// station and jump to the transfer tab (line station
    /// list 出发/到达 buttons, user 2026-12-16).
    func stationsSetEndpoint(_ name: String, which: String)
    func stationsClose()
}

/// Line-stations page view mode: the plain station list
/// or the embedded 车站通长 diagram (user 2026-12-03:
/// 车站通长融入搜索）.
enum LineStationsViewMode: String {
    case list
    case diagram
}

final class StationsSearchStore: ObservableObject {
    weak var bridge: StationsSearchBridge?

    private(set) var engine: TransferEngine?
    @Published var dataReady = false
    @Published var dataVersion = 0
    private var loadGeneration = 0
    /// 建设图检索 state the loaded engine was built with;
    /// toggling the plan map / 通用 switch reloads.
    /// Data variant the engine was built with
    /// (ConstructionMap48.searchDataVariant: 0 operating,
    /// 1 建设图 full, 2 建设地图 packed, 3 December
    /// 22号线 only); a face switch reloads on change.
    private var dataVariant = 0

    @Published var city: String = "bj"
    @Published var query: String = "" {
        didSet {
            // Same watcher as the timetable page: editing the
            // query while a station detail is open returns to
            // the results list (pickStation keeps it untouched).
            if query != oldValue, station != nil { station = nil }
        }
    }
    /// Web pickFor ('from' / 'to') when opened as an endpoint
    /// picker (web openPick); nil for a plain tab entry.
    @Published var pickFor: String?
    /// Line-first navigation (2026-11-30, user: 汇总为1～燕房线，
    /// 再打开是车站）: nil = line list (or cross-line results
    /// while querying); set = that line's station list.
    @Published var lineKey: String?
    /// Open station detail (timetable merged into Search).
    @Published var station: String?
    /// First switch to Beijing Line 22 (user 2026-12-23):
    /// one-time 人票合一 notice, persisted seen flag.
    @Published var showLine22Notice = false
    /// Line-stations page view mode （列表 / 通长）; remembered
    /// across launches, default 列表.
    @Published var lineViewMode: LineStationsViewMode = .list {
        didSet { UserDefaults.standard.set(lineViewMode.rawValue, forKey: "metro-line-view-mode") }
    }

    private var pendingStationName: String?
    private var pendingLineName: String?

    init() {
        if let raw = UserDefaults.standard.string(forKey: "metro-line-view-mode"),
           let m = LineStationsViewMode(rawValue: raw) {
            lineViewMode = m
        }
    }

    func t(_ key: String, _ vars: [String: String] = [:]) -> String {
        if let e = engine { return e.t(key, vars) }
        let lang = bridge?.stationsSettingsStore?.effectiveLanguage ?? .zhHans
        return SettingsStrings.t(key, lang: lang, vars: vars)
    }

    // MARK: Shell sync

    func syncFromShell() {
        guard let bridge = bridge else { return }
        let c = bridge.stationsCurrentCity
        if c != city || engine == nil || ConstructionMap48.searchDataVariant(city: c) != dataVariant {
            cityDidChange(c)
        } else {
            syncEngineLang()
        }
        // Adopt the web pick mode (openPick sets pickFor before
        // setTab('stations')).
        bridge.stationsEvaluateJS("window.metroApp ? window.metroApp.pickFor : null") { [weak self] result in
            DispatchQueue.main.async { self?.pickFor = result as? String }
        }
    }

    func syncEngineLang() {
        guard let e = engine, let ss = bridge?.stationsSettingsStore else { return }
        let lang = ss.effectiveLanguage
        if e.lang != lang {
            e.lang = lang
            dataVersion += 1
        }
    }

    private func cityDidChange(_ c: String) {
        city = c
        query = ""
        lineKey = nil
        station = nil
        loadCity(c)
    }

    private func loadCity(_ c: String) {
        dataReady = false
        loadGeneration += 1
        let gen = loadGeneration
        NativeCityDataCache.shared.load(c) { [weak self] data in
            guard let self = self, gen == self.loadGeneration else { return }
            if let data = data {
                let lang = self.bridge?.stationsSettingsStore?.effectiveLanguage ?? .zhHans
                self.dataVariant = ConstructionMap48.searchDataVariant(city: c)
                // 建设地图 mode: packed construction lines
                // join search + 通长 (user 2026-12-20);
                // Beijing 建设图 schematic keeps the
                // BjPlanData augmentation alone.
                // December face: 22号线-only variant, never
                // the full construction set (C73).
                self.engine = TransferEngine(
                    data: self.dataVariant == 2
                        ? ConstructionMap48.augmentedForSearch(data)
                        : (self.dataVariant == 3
                            ? BjPlanData.augmented(
                                data, dec2026Only: true)
                            : (self.dataVariant == 1
                                ? BjPlanData.augmented(data)
                                : data)),
                    lang: lang)
                self.dataReady = true
                self.dataVersion += 1
                if let name = self.pendingStationName {
                    self.pendingStationName = nil
                    self.openStationDeepLink(name)
                }
                if let line = self.pendingLineName {
                    self.pendingLineName = nil
                    self.openLineDeepLink(line)
                }
            } else {
                self.dataReady = false
            }
        }
    }

    /// subwaymotion://first-train|last-train?station=X (formerly
    /// the timetable tab) — resolve like the web: found opens
    /// the station detail here; not found prefills the search
    /// so the user picks from the filtered list.
    func openStationDeepLink(_ name: String) {
        if dataReady, let e = engine {
            if let st = e.resolveStation(name) {
                station = st.n
                lineKey = nil
            } else {
                station = nil
                lineKey = nil
                query = name
            }
        } else {
            pendingStationName = name
        }
    }

    /// subwaymotion://timetable?line=X (formerly the timetable
    /// tab) — open that line's station list; unresolved names
    /// prefill the search instead.
    func openLineDeepLink(_ name: String) {
        if dataReady, let e = engine {
            let q = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let hit = e.ttLineList().first {
                $0.name.lowercased() == q || $0.key.lowercased() == q
                    || e.lineName($0.name, $0.key).lowercased() == q
            } ?? e.ttLineFiltered(query: name).first
            if let hit = hit {
                maybeLine22Notice(hit.key)
                lineKey = hit.key
                station = nil
                query = ""
            } else {
                station = nil
                lineKey = nil
                query = name
            }
        } else {
            pendingLineName = name
        }
    }

    // MARK: Line-first picks

    func maybeLine22Notice(_ key: String) {
        guard city == "bj", key == "22" else { return }
        let k = "metro-line22-renpiao-notice-seen"
        guard !UserDefaults.standard.bool(forKey: k) else { return }
        UserDefaults.standard.set(true, forKey: k)
        showLine22Notice = true
    }

    func pickLine(_ key: String, diagram: Bool = false) {
        if diagram { lineViewMode = .diagram }
        maybeLine22Notice(key)
        lineKey = key
        station = nil
        query = ""
    }

    func pickStation(_ st: TransferStation) {
        station = st.n
    }

    /// Station-detail 出发/到达 button (user 2026-12-17:
    /// buttons moved off the station list into the detail,
    /// beside each line). Explicit choice wins over any
    /// pick mode the page was opened with; the bridge sets
    /// the endpoint and jumps to the transfer tab, same
    /// chain as the pick-mode detail button.
    func setEndpoint(_ st: TransferStation, which: String) {
        setEndpoint(name: st.n, which: which)
    }

    /// Station-detail 出发/到达 buttons (user 2026-12-17:
    /// 把出发和到达两个按钮移到这里面 — beside each line
    /// badge on the detail page).
    func setEndpoint(name: String, which: String) {
        pickFor = nil
        bridge?.stationsSetEndpoint(name, which: which)
    }

    /// Diagram station tap: open the detail in this stack
    /// (same push as a list-row tap).
    func openStationDetail(_ name: String) {
        station = name
    }

    /// Detail back: return to the line's station list when the
    /// detail was opened from one, else to the list/results.
    func backFromStation() {
        station = nil
    }

    func backToLines() {
        station = nil
        lineKey = nil
        query = ""
    }
}

// MARK: - View

/// Push routes for the search stack. The stack path is derived
/// from the store (lineKey -> station), so every existing state
/// change (row taps, deep links, city switch) drives real
/// NavigationStack pushes/pops — and the system interactive
/// pop gesture (left-edge swipe back) works on the pushed
/// pages. Before this, the line/station levels were in-place
/// state switches at stack depth 1, so there was nothing to
/// pop and swipe-back did nothing.
enum SearchRoute: Hashable {
    case line(String)
    case station(String)
}

/// Owns the NavigationStack so the path binding re-evaluates
/// whenever the store's lineKey/station change.
///
/// Depth is reported through onSubPageChanged (2026-12-01, user
/// "进入二级菜单后不再显示底栏"): a pushed line-stations or
/// station-detail page hides the floating tab bar, the root
/// line list / results keep it — the same contract as the
/// Settings stack (SettingsRootView -> setSettingsSubPageOpen).
/// Pushes here are store-driven (pickLine / pickStation / deep
/// links never touch the binding setter), so onChange on the
/// two store fields is the primary signal; the binding setter
/// also reports, covering system pops. The sink
/// (setSearchSubPageOpen) early-returns on no-change.
// iOS 26 phone search always uses push navigation and a full-width
// column, regardless of viewport width. Keep real measurement for iPad,
// Duo and every other OS; skip unused geometry-to-state writers on the
// affected phone OS during this layout-only isolation test.
@MainActor
private var stationsSearchNeedsWidthMeasurement: Bool {
    !GlassSettings.isIOS26
        || UIDevice.current.userInterfaceIdiom != .phone
        || DuoLayout.isDuoWindow
}

struct StationsSearchRootView: View {
    @EnvironmentObject var store: StationsSearchStore
    var onSubPageChanged: (Bool) -> Void = { _ in }
    @State private var pageWidth: CGFloat = DuoLayout.windowWidth

    // B30 tiled layout (user 2026-12-17 「主页面和次页面
    // 平铺」, iPad included): unfolded Duo / iPad tile
    // the line-stations / station-detail page beside
    // the search home instead of pushing over it, so
    // the outer stack carries no path in that layout
    // (the home view renders the right pane itself)
    // and the tab bar stays up — the main page is
    // still on screen.
    private var tiledLayout: Bool {
        DuoLayout.isTiled(contentWidth: pageWidth)
    }

    var body: some View {
        Group {
            if tiledLayout {
                NavigationStack {
                    StationsSearchHomeView(tiled: true)
                }
            } else {
                NavigationStack(path: pathBinding) {
                    StationsSearchHomeView()
                }
            }
        }
        // Duo unfolded portrait bottom bar (full-matrix
        // audit: tab-stations / station-detail /
        // tongchang / timetable 底栏压 in full/half
        // portrait): end-of-scroll clearance alone left
        // mid-list rows scrolling under the floating
        // pill. Shrink the page viewport by the bar
        // clearance so no row ever sits under it; the
        // hosting page background fills the strip
        // below. Other postures: clearance 0.
        .duoBottomBarViewport()
        .alert(store.t("line22.notice.title"),
               isPresented: $store.showLine22Notice) {
            Button(store.t("line22.notice.ok"), role: .cancel) {}
        } message: {
            Text(store.t("line22.notice.body"))
        }
        .background {
            if stationsSearchNeedsWidthMeasurement {
                GeometryReader { g in
                    Color.clear
                        .onAppear { pageWidth = g.size.width }
                        .onChange(of: g.size.width) { if abs($0 - pageWidth) > 0.5 { pageWidth = $0 } }
                }
            }
        }
        // Re-presenting the page can land straight on a
        // sub-page the store still holds (dismiss resets
        // the shell flag) — report the depth on appear too.
        .onAppear { reportDepth() }
        .onChange(of: store.lineKey) { _ in reportDepth() }
        .onChange(of: store.station) { _ in reportDepth() }
        .onChange(of: pageWidth) { _ in reportDepth() }
    }

    private func reportDepth() {
        onSubPageChanged(!tiledLayout
            && (store.lineKey != nil || store.station != nil))
    }

    private var pathBinding: Binding<[SearchRoute]> {
        Binding(
            get: {
                var p: [SearchRoute] = []
                if let k = store.lineKey { p.append(.line(k)) }
                if let s = store.station { p.append(.station(s)) }
                return p
            },
            set: { newPath in
                // System pop (swipe back / back button) shrinks
                // the path — mirror it into the store.
                var newLine: String? = nil
                var newStation: String? = nil
                for r in newPath {
                    switch r {
                    case .line(let k): newLine = k
                    case .station(let s): newStation = s
                    }
                }
                if store.lineKey != newLine { store.lineKey = newLine }
                if store.station != newStation { store.station = newStation }
                onSubPageChanged(newLine != nil || newStation != nil)
            })
    }
}

struct StationsSearchHomeView: View {
    /// B30: tile the secondary page beside this home
    /// page (unfolded Duo / iPad, decided by the root).
    var tiled: Bool = false
    @EnvironmentObject var store: StationsSearchStore
    @EnvironmentObject var lineDiagramStore: LineDiagramStore
    @ObservedObject private var favorites = FavoriteLinesStore.shared
    @ObservedObject private var favoriteStations = FavoriteStationsStore.shared
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var searchFocused: Bool
    /// Line-page station search (user 2026-12-06): filters
    /// the current line's stations by name / pinyin /
    /// English on the line-stations page.
    @State private var lineQuery = ""
    @FocusState private var lineSearchFocused: Bool
    // Measured page width for the iPad column below,
    // seeded with the screen width so the column is
    // right on the first frame; the background measure
    // in body then keeps it at the real page width
    // (split view / rotation). Mirrors TransferHomeView.
    @State private var pageWidth: CGFloat = DuoLayout.windowWidth
    // iPad content column (user 2026-12-16: 搜索页内容
    // 居中限宽约65%，不贴左，横竖屏都居中): on iPad the
    // home content (search field / pick banner / line
    // list / results, unchanged) sits in a centred
    // column 65% of the page width instead of stretching
    // edge to edge. iPhone keeps .infinity (full width); Duo unfolded
    // follows the iPad column (user 2026-12-17);
    // a narrow iPad window (split view / slide over,
    // < 700pt) also stays full width rather than
    // squeezing into 65% of an already narrow window.
    // Only this home root is framed here — station
    // detail carries the same column itself (user
    // 2026-12-17); other pushed pages keep full width.
    private var padColumnWidth: CGFloat {
        // Tiled secondary pane fills its pane (B30).
        if tiled && secondaryOpen { return .infinity }
        // Centred 65% column is iPad-only. Duo run #21
        // (full/half landscape tab-stations): the old
        // guard also caught unfolded Duo, leaving the
        // search home a centred narrow column with a
        // blank right side instead of tiling full
        // width. Duo fills the safe-area width (left
        // 20pt, right 84pt reserve column holding the
        // exit xmark / sidebar, per the 2026-12-19
        // spec); isWideColumnLayout already excludes
        // Duo. Narrow iPhone windows stay full width.
        guard DuoLayout.isWideColumnLayout(
                contentWidth: pageWidth)
        else { return .infinity }
        return pageWidth * 0.65
    }

    /// Bottom scroll tail. Unfolded-portrait bottom-bar
    /// clearance is the root viewport's job
    /// (duoBottomBarViewport ends the page at the pill
    /// top); stacking a second 112pt tail inside left
    /// a blank strip below the last row (C41
    /// tab-stations 截断下空白). Settled 24pt tail in
    /// every posture.
    private var scrollBottomClearance: CGFloat { 24 }
    private var pageBackground: Color {
        colorScheme == .dark ? .black : .white
    }

    private var secondaryOpen: Bool {
        store.lineKey != nil || store.station != nil
    }

    /// Active vertical hinge division (half-folded Duo),
    /// same rule as TransferView.hingeDivision: only an
    /// ACTIVE division counts, flat / iPad / pre-27.1
    /// report none and keep the 40% column. Without this
    /// the fixed 40% left column could end mid-crease
    /// and the detail pane's cards straddle the fold
    /// (KKA Duo guide §3 折叠避让).
    private var hingeDivision: CGRect? {
        DuoLayout.reservedFrames(kind: .division)
            .first { $0.isActive
                && $0.frame.height > $0.frame.width
                && $0.frame.minX > 300
                && $0.frame.minX < pageWidth - 300 }?
            .frame
    }
    private var tiledLeftWidth: CGFloat {
        hingeDivision?.minX
            ?? max(340, min(460, pageWidth * 0.40))
    }
    private var hingeGapWidth: CGFloat {
        hingeDivision?.width ?? 0
    }

    private var secondaryPane: some View {
        NavigationStack {
            Group {
                if let e = store.engine {
                    if let name = store.station {
                        StationsStationDetailView(engine: e, station: name)
                    } else if let key = store.lineKey {
                        lineStations(engine: e, lineKey: key)
                    }
                } else {
                    ProgressView()
                }
            }
            // No toolbar exit here (Duo run #20 group 6):
            // the pane nav bar is hidden, so a toolbar
            // chevron beside the in-page xmark was a
            // second, invisible exit control. The single
            // visible exit is the in-page xmark in the
            // line-page search row / station-detail
            // title row, in the right 84pt reserve
            // column below the status stack (user
            // 2026-12-19 button-placement spec).
        }
    }

    var body: some View {
        Group {
            if tiled && secondaryOpen {
                HStack(spacing: 0) {
                    homeColumn
                        .frame(width: tiledLeftWidth)
                    // Half-folded: leave the crease strip
                    // blank so the detail pane starts
                    // clear of the hinge (see
                    // hingeDivision); 0 when flat.
                    if hingeGapWidth > 0 {
                        Color.clear
                            .frame(width: hingeGapWidth)
                    }
                    Divider()
                    secondaryPane
                        .frame(maxWidth: .infinity)
                }
                .environment(\.tiledPane, true)
            } else {
                homeColumn
                    .frame(maxWidth: padColumnWidth)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: secondaryOpen)
        .duoScreenCentered()
        .background {
            if stationsSearchNeedsWidthMeasurement {
                GeometryReader { g in
                    Color.clear
                        .onAppear { pageWidth = g.size.width }
                        .onChange(of: g.size.width) { if abs($0 - pageWidth) > 0.5 { pageWidth = $0 } }
                }
            }
        }
        .background(pageBackground)
        .overlay(alignment: .top) { duoSearchSideStack }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: store.lineKey) { _ in
            lineQuery = ""
        }
        .onChange(of: store.city) { _ in
            lineQuery = ""
        }
        .navigationDestination(for: SearchRoute.self) { route in
            if let e = store.engine {
                switch route {
                case .line(let key):
                    lineStations(engine: e, lineKey: key)
                case .station(let name):
                    StationsStationDetailView(engine: e, station: name)
                }
            } else {
                ProgressView()
            }
        }
    }

    private var homeColumn: some View {
        // Search bar in flow (user 2026-12-12: 不要悬浮了):
        // fixed header above the list, content no longer
        // scrolls beneath the pill.
        // One header set only (Duo run #20 group 6): while
        // a tiled secondary pane is open （通长 / station
        // detail beside this home column), the right pane
        // owns the search field and the exit xmark, so
        // this home header (global search + exit / pick
        // back) is not rendered beside it — the two
        // identical 「输入车站/首字母」 fields and two
        // xmarks in the run #20 tiled screenshots. The
        // left column keeps only its list as the line /
        // result switcher; closing the pane (right xmark)
        // restores this header with the global search and
        // exit. Non-tiled push layout is unchanged: the
        // pushed page covers this column, one header.
        VStack(spacing: 0) {
            if !(tiled && secondaryOpen) {
                header
            }
            if store.dataReady, let e = store.engine {
                content(engine: e)
            } else {
                VStack {
                    Spacer()
                    ProgressView()
                    Spacer()
                }
            }
        }
        // Duo left safe distance 20pt total (user
        // 2026-12-19 spec): rows/header already pad
        // 16pt, so the main container adds 4pt on Duo
        // whenever it runs full width (folded, or the
        // tiled left pane flush with the window edge).
        // The centred 65% column (unfolded, no
        // secondary) already sits well past 20pt and
        // stays centred; non-Duo unchanged.
        .padding(.leading,
                 DuoLayout.isDuoWindow
                     && padColumnWidth == .infinity ? 4 : 0)
        // Headerless tiled left column (above): keep the
        // list's first row off the window's top edge in
        // unfolded landscape, where the top safe area
        // is 0 and the removed header supplied the gap.
        .padding(.top, tiled && secondaryOpen ? 8 : 0)
    }

    // Search pill only. The 取消 button at the field's right
    // (restored 2026-12-02) was removed again 2026-12-05 at
    // user request; the field now takes the full width.
    // Keyboard exits stay: field clear button,
    // scroll-to-dismiss keyboard, the search key, the tab
    // bar. Pick mode (opened from the transfer page) needs a
    // way back WITHOUT picking — web setTab does not clear
    // pickFor, so leaving via the tab bar would strand it —
    // and keeps the back chevron (web closeStations: clears
    // pickFor, returns to the transfer tab).
    private var header: some View {
        HStack(spacing: 10) {
            if store.pickFor != nil, !duoSideStackActive {
                pickBackButton
            }
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField(store.t("search.ph"), text: $store.query)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .submitLabel(.search)
                    .focused($searchFocused)
                    .onSubmit { searchFocused = false }
                if !store.query.isEmpty {
                    Button {
                        store.query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .modifier(NativeGlassSearchFieldBackground())
            // Exit button (user 2026-12-18 「退出按钮呢」):
            // native glass xmark circle. On Duo it is a
            // tool button and moves into the right 84pt
            // reserve column below the status stack
            // (duoSearchSideStack, user 2026-12-19
            // spec), so the search field keeps the full
            // content width and never presses the
            // reserve column; while a tiled secondary
            // pane is open this whole header is not
            // rendered (see homeColumn) and the pane's
            // own exit owns that column. Non-Duo:
            // header right,
            // inside the centred column on wide screens.
            if !duoSideStackActive {
                searchExitButton
            }
        }
        .padding(.leading, 16)
        // Inner portrait (run #21 tab-stations): the
        // exit xmark overlays the top-right below the
        // status bar (duoSearchSideStack .topTrailing),
        // but the search field ran full width under
        // it. Reserve the right 84pt column for the
        // xmark there so the field stops at the
        // column's leading edge (left 20 / right 84
        // spec). Landscape / folded postures already
        // stop at the safe-area reserve; non-Duo keeps
        // the settled 16pt.
        .padding(.trailing,
                 DuoLayout.homeSideStack == .topTrailing
                     ? DuoLayout.reserveColumnWidth : 16)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    /// Duo tool-button column active for this page:
    /// a Duo posture with a side stack, and no tiled
    /// secondary pane (its exit button owns the
    /// column then).
    private var duoSideStackActive: Bool {
        DuoLayout.homeSideStack != nil
            && !(tiled && secondaryOpen)
    }

    private var pickBackButton: some View {
        Button {
            store.bridge?.stationsClose()
        } label: {
            Image(systemName: "chevron.left")
                .font(.body.weight(.semibold))
                .frame(width: 30, height: 30)
        }
        .modifier(NativeGlassCircleButtonStyle())
        .foregroundColor(.accentColor)
    }

    /// Clears the query/keyboard and leaves search
    /// via web closeStations (pick mode back to
    /// transfer, plain mode to map tab).
    private var searchExitButton: some View {
        Button {
            searchFocused = false
            store.query = ""
            store.lineKey = nil
            store.station = nil
            store.bridge?.stationsClose()
        } label: {
            Image(systemName: "xmark")
                .font(.body.weight(.semibold))
                .frame(width: 30, height: 30)
        }
        .modifier(NativeGlassCircleButtonStyle())
        .foregroundColor(.primary)
        .accessibilityLabel(store.t("search.cancel"))
    }

    // Duo side-column tool buttons (user 2026-12-19
    // spec, same placement as the transfer home
    // side stack): exit (and the pick-mode back
    // chevron under it) vertically in the 84pt
    // reserve column, below the status stack and
    // above the sidebar capsule; a 44pt round button
    // on the measured sidebar axis sits centred.
    // Folded left-landscape mirrors to the left
    // column; inner portrait sits top-right below
    // the top status bar.
    @ViewBuilder
    private var duoSearchSideStack: some View {
        if duoSideStackActive,
           let side = DuoLayout.homeSideStack {
            VStack(spacing: 12) {
                searchExitButton
                    .frame(width: 44, height: 44)
                if store.pickFor != nil {
                    pickBackButton
                        .frame(width: 44, height: 44)
                }
            }
            .padding(.top, DuoLayout.homeSideStackTop)
            .padding(.leading, side == .leading
                     ? DuoLayout.sideToolEdgeInset(for: side) : 0)
            .padding(.trailing, side == .leading
                     ? 0 : DuoLayout.sideToolEdgeInset(for: side))
            .frame(maxWidth: .infinity,
                   alignment: side == .leading
                       ? .topLeading : .topTrailing)
            .ignoresSafeArea()
        }
    }

    @ViewBuilder
    private func content(engine e: TransferEngine) -> some View {
        VStack(spacing: 0) {
            if let pick = store.pickFor {
                Text(pick == "from" ? store.t("search.pickFrom") : store.t("search.pickTo"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.accentColor)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.top, 2)
                    .padding(.bottom, 6)
            }
            // Root level only: the line-stations and station
            // detail levels are NavigationStack pushes now
            // (SearchRoute), so swipe-back works there.
            if !store.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                searchResults(engine: e)
            } else {
                lineList(engine: e)
            }
        }
    }

    // MARK: Line list (default state, 1号线～燕房线 order)

    private func lineList(engine e: TransferEngine) -> some View {
        let lines = e.ttLineList()
        // No favourite-line pinned section (user
        // 2026-12-19): favourites keep only the star
        // beside the line in the full list below.
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                Text(store.t("tt.totalLines", ["n": String(lines.count)]))
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                ForEach(lines, id: \.key) { ln in
                    lineRow(engine: e, ln: ln)
                        .id("all-\(ln.key)")
                }
            }
            .padding(.bottom, scrollBottomClearance)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func lineRow(engine e: TransferEngine,
                         ln: TransferEngine.TtLineInfo) -> some View {
        VStack(spacing: 0) {
            Button {
                store.pickLine(ln.key)
            } label: {
                HStack(spacing: 10) {
                    LineBadgeView(parts: e.badgeParts(lineKey: ln.key, lineName: ln.name),
                                  colorHex: ln.color, textHex: ln.text)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(e.lineName(ln.name, ln.key))
                            .font(.body)
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        Text(store.t("tt.stations", ["n": String(ln.stations.count)]))
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    if favorites.isFavorite(city: store.city,
                                            lineKey: ln.key) {
                        Image(systemName: "star.fill")
                            .font(.footnote)
                            .foregroundColor(.yellow)
                    }
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Divider().padding(.leading, 16)
        }
    }

    // MARK: One line's stations (station order + first/last summary,
    // or the embedded 车站通长 diagram behind the 列表 / 通长 toggle)

    /// One merged-branch station row (C72): the branch
    /// line key (BR-<main>-<n>) plus the station, shown
    /// indented after the junction station in the main
    /// line's station list.
    private struct BranchSpurRow: Identifiable {
        var key: String
        var station: TransferStation
        var id: String { key + "|" + station.n }
    }

    /// Branch stations of `lineKey` whose junction is
    /// `after`: every BR-<lineKey>-* spur line in the
    /// search data, its non-junction stations in packed
    /// order. The junction is the spur station that sits
    /// in the main line's sequence （天通苑东/上清桥南/
    /// 八角游乐园）.
    private func branchSpurRows(engine e: TransferEngine,
                                lineKey: String,
                                after junction: String)
        -> [BranchSpurRow] {
        guard let main = e.data.lines[lineKey] else { return [] }
        var out: [BranchSpurRow] = []
        for k in e.data.lineOrder
        where k.hasPrefix("BR-" + lineKey + "-") {
            guard let branch = e.data.lines[k],
                  branch.stations.contains(junction),
                  main.stations.contains(junction)
            else { continue }
            for name in branch.stations where name != junction {
                if let st = e.data.stationByName[name] {
                    out.append(BranchSpurRow(key: k, station: st))
                }
            }
        }
        return out
    }

    private func lineStations(engine e: TransferEngine, lineKey: String) -> some View {
        let info = e.ttLineList().first(where: { $0.key == lineKey })
        let stations = (info?.stations ?? []).compactMap { e.data.stationByName[$0] }
        let lineSearching = !lineQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let shownStations = lineFilteredStations(stations)
        // Direction picker data (diagram mode only; the picker
        // lives in the page header above the diagram).
        let diagramLine = lineDiagramStore.dataReady
            ? lineDiagramStore.lines.first(where: { $0.key == lineKey })
            : nil
        // Whole-page scroll (user 2026-12-08): ONE ScrollView
        // owns the menu block (search, line info, 列表/通长，
        // direction, banner) AND the fully-expanded list /
        // diagram below it, search pill included (floating
        // reverted 2026-12-12: 不悬浮了).
        // Top bar like Settings (user 2026-12-12: 按钮不在
        // 安全区那个地方 / 把这个的效果做成和设置一样）: the
        // system navigation bar owns the back button and the
        // title in the top safe area — the line name only,
        // in both modes (Duo run #21: 内环 showed four
        // times on one screen — nav title, direction
        // segmented picker, banner and the ring's own
        // top/bottom labels; the direction now lives only
        // in the segmented picker + banner, so the nav
        // title no longer repeats 开往哪里 / 内环·外环） —
        // exactly like a Settings sub-page
        // (navigationTitle + inline display mode, system
        // back button, content scrolling beneath the bar).
        // No custom back/title row in the scroll content
        // and no floating title capsule any more. Bottom
        // stays full-bleed via ignoresSafeArea below.
        return ScrollView {
        VStack(spacing: 0) {
            // Menu header: search, badge row, 列表/通长 +
            // direction pickers and the navy banner — all
            // inside the page ScrollView, so they slide up
            // together with the diagram, under the nav bar.
            VStack(spacing: 0) {
                // Line-page station search (user 2026-12-06):
                // same glass field as the home search pill;
                // filters this line's stations by name /
                // pinyin / English. Shown in both modes — in
                // diagram mode the filtered list replaces
                // the diagram while searching (the diagram
                // itself is not redrawn filtered). At the
                // very top of the header, right under the
                // navigation bar (user 2026-12-06: 搜索框放到
                // 最上面）. In-flow (user 2026-12-12: 不悬浮
                // 了） — it scrolls with the menu block.
                HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField(store.t("search.ph"), text: $lineQuery)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .submitLabel(.search)
                        .focused($lineSearchFocused)
                        .onSubmit { lineSearchFocused = false }
                    if !lineQuery.isEmpty {
                        Button {
                            lineQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .modifier(NativeGlassSearchFieldBackground())
                if tiled {
                    // Exit button (user 2026-12-18 「补齐
                    // 所有的退出按钮」): the tiled right
                    // pane has no visible navigation bar
                    // (see the station-detail tiled
                    // header), so this line page had no
                    // way out. Native-glass xmark at the
                    // search row's right, same spot as
                    // the search home header, clear of
                    // the status strip / right sidebar.
                    // Push layout keeps the system back
                    // button and shows no extra button.
                    Button {
                        lineSearchFocused = false
                        lineQuery = ""
                        store.lineKey = nil
                    } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                            .frame(width: 30, height: 30)
                    }
                    .modifier(NativeGlassCircleButtonStyle())
                    .foregroundColor(.primary)
                    .frame(width: DuoLayout.toolButtonSize,
                           height: DuoLayout.toolButtonSize)
                    // Duo spec (user 2026-12-19): exit
                    // centred in the right 84pt reserve
                    // column (row pads 16pt inside
                    // content stopping at the reserve
                    // edge, the measured-axis shift lands it
                    // on the sidebar axis), below
                    // the status stack via the row's
                    // tiled top inset below — same as
                    // the detail / timetable headers.
                    .offset(x: DuoLayout.tiledExitTrailingShift)
                    .accessibilityLabel(store.t("search.cancel"))
                }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8 + (tiled
                    ? DuoLayout.tiledHeaderTopInset : 0))
                HStack(spacing: 8) {
                    if let info = info {
                        LineBadgeView(parts: e.badgeParts(lineKey: info.key, lineName: info.name),
                                      colorHex: info.color, textHex: info.text)
                    }
                    Text(store.t("tt.stations", ["n": String(stations.count)]))
                        .font(.footnote)
                        .foregroundColor(.secondary)
                    // Whole-line operating status (user
                    // 2026-12-17: 在这里加运营状态，如果已经
                    // 结束运营加已结束运营） — right of the
                    // station count, where the white box was.
                    if let info = info {
                        lineOperatingBadge(engine: e, lineKey: lineKey,
                                           stations: info.stations)
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                if lineKey == "22" {
                    // 26C30 交路结构 (user diagram
                    // 2026-12-19). C65: 首末班 + 推算逐分钟
                    // 时刻表已接入，逐分钟标预估.
                    Text("交路：常规 红庙—平谷 · 小交路1 红庙—潞源东 · 小交路2 红庙—高楼 · 快车停靠 红庙/北运河东/潞源/神威大街/平谷（下行另停管庄/运河商务区/潞源东/燕郊/国农港）")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 8)
                }
                if let syNote = e.syLine1LineNote(line: lineKey) {
                    // 26C35 Shenyang Line 1 大小交路
                    // annotation (same slot as the 22号线
                    // 交路 note above).
                    Text(syNote)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 8)
                }
                // 列表 / 通长 toggle (user 2026-12-03: 车站通长融入
                // 搜索） — the diagram is the former standalone tab's
                // content, embedded here; the mode is remembered.
                Picker("", selection: $store.lineViewMode) {
                    Text(store.t("ld.viewList")).tag(LineStationsViewMode.list)
                    Text(store.t("ld.viewDiagram")).tag(LineStationsViewMode.diagram)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
                if store.lineViewMode == .diagram, let dline = diagramLine {
                    Picker("", selection: $lineDiagramStore.reversed) {
                        if dline.loop {
                            Text(lineDiagramStore.t("ld.inner")).tag(false)
                            Text(lineDiagramStore.t("ld.outer")).tag(true)
                        } else {
                            Text(lineDiagramStore.t("ld.to", ["name": lineDiagramStore.terminusLabel(dline.stations.last ?? "")])).tag(false)
                            Text(lineDiagramStore.t("ld.to", ["name": lineDiagramStore.terminusLabel(dline.stations.first ?? "")])).tag(true)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)
                    .padding(.top, 2)
                    // Gap above the navy banner below, same
                    // 8pt as the 列表/通长 toggle's bottom
                    // padding (user 2026-12-06: 留距离 — the
                    // direction bar sat flush against the
                    // banner; supersedes the 2026-12-05
                    // hug-the-banner 2pt).
                    .padding(.bottom, 8)
                    // Navy banner in the menu block, inside
                    // the same page ScrollView as the diagram.
                    diagramBanner(engine: e, line: dline)
                }
            }
            if store.lineViewMode == .diagram && !lineSearching {
                LineDiagramContentView(lineKey: lineKey)
                    // Same end-of-scroll clearance as the
                    // list branch below (Duo run #21
                    // 全展竖/半展竖通长底栏压注）: unfolded
                    // portrait's floating bottom tab bar
                    // pressed the ring's bottom labels at
                    // the end of the scroll; the diagram
                    // branch had no bottom clearance at
                    // all. 112pt there, 24pt elsewhere,
                    // on top of the diagram's own 16pt.
                    .padding(.bottom, scrollBottomClearance)
            } else {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(shownStations, id: \.n) { st in
                            stationRow(engine: e, st: st, lineKey: lineKey)
                            // 昝岗 branch spur (user 2026-12-12:
                            // 应该是支出去一个站；支线与主线合二
                            // 为一）: shown indented right after
                            // 雄安， never in the main sequence.
                            // C72: 雄安 sits on the 京雄快线
                            // (JX) list in 建设地图 search data;
                            // DAX keeps the spur for 建设图 data.
                            if (lineKey == "JX" || lineKey == "DAX"),
                               st.n == "雄安", !lineSearching,
                               e.data.lines["JXB"] != nil,
                               let branch = e.data.stationByName["昝岗"] {
                                stationRow(engine: e, st: branch, lineKey: "JXB")
                                    .padding(.leading, 24)
                            }
                            // C72 merged branch spurs （17支线/
                            // 19北延支线/1支线）: branch stations
                            // list indented after the junction
                            // station, never in the main
                            // sequence and never as their own
                            // line.
                            if !lineSearching {
                                ForEach(branchSpurRows(engine: e,
                                                       lineKey: lineKey,
                                                       after: st.n)) { spur in
                                    stationRow(engine: e,
                                               st: spur.station,
                                               lineKey: spur.key)
                                        .padding(.leading, 24)
                                }
                            }
                        }
                        if lineSearching && shownStations.isEmpty {
                            Text(store.t("search.empty"))
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 24)
                        }
                    }
                    .padding(.bottom, scrollBottomClearance)
            }
        }
        // iPad centred column (user 2026-12-17 线路车站
        // 列表页也居中): same 65% column as the search
        // home / station detail, header and list (and
        // the embedded diagram) together; full width on
        // iPhone / narrow iPad windows.
        // Duo left safe 20pt total (user 2026-12-19):
        // content pads 16pt, main container adds 4pt
        // on Duo in push layout (window left edge).
        // Tiled right pane keeps 16pt from the divider
        // (its exit-button shift arithmetic assumes
        // the 16pt row padding); non-Duo unchanged.
        .padding(.leading,
                 DuoLayout.isDuoWindow && !tiled ? 4 : 0)
        .frame(maxWidth: padColumnWidth)
        .frame(maxWidth: .infinity, alignment: .center)
        .duoScreenCentered()
        }
        .scrollDismissesKeyboard(.interactively)
        .background {
            if stationsSearchNeedsWidthMeasurement {
                GeometryReader { g in
                    Color.clear
                        .onAppear { if !tiled { pageWidth = g.size.width } }
                        .onChange(of: g.size.width) { if !tiled, abs($0 - pageWidth) > 0.5 { pageWidth = $0 } }
                }
            }
        }
        .background(pageBackground)
        .ignoresSafeArea(.container, edges: .bottom)
        // System nav bar, same as Settings sub-pages: back
        // button + title in the top safe area, swipe-back
        // from the system interactive pop gesture.
        .navigationTitle(lineNavTitle(engine: e, info: info))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if let info = info {
                    let isFav = favorites.isFavorite(
                        city: store.city, lineKey: lineKey)
                    Button {
                        // No list jump on favorite toggle
                        // (user 2026-12-19 点击不要向上移动).
                        withTransaction(Transaction(animation: nil)) {
                            favorites.toggle(FavoriteLine(
                                city: store.city, lineKey: lineKey,
                                name: info.name, colorHex: info.color))
                        }
                    } label: {
                        Image(systemName: isFav ? "star.fill" : "star")
                            .foregroundColor(isFav ? .yellow : .primary)
                    }
                    .accessibilityLabel(store.t(
                        isFav ? "fav.remove" : "fav.add"))
                }
            }
        }
    }

    /// Navigation-bar title for the line page, Settings
    /// style: the line name only, both modes. The
    /// direction （开往<终点> / 内环·外环） used to follow
    /// the name here (user 2026-12-12), but Duo run #21
    /// showed 内环 four times on one screen — this
    /// title, the direction segmented picker, the
    /// banner and the ring diagram's top/bottom labels.
    /// Direction now lives only in the segmented picker
    /// + banner (the ring labels are gone too, see
    /// LineDiagramView.ringDiagram). No line badge
    /// (user 2026-12-12: 通长标题徽章去掉）.
    private func lineNavTitle(engine e: TransferEngine,
                              info: TransferEngine.TtLineInfo?) -> String {
        guard let info = info else { return "" }
        return e.lineName(info.name, info.key)
    }

    /// Line-page operating-status pill (see
    /// LineOperatingBadge below).
    private func lineOperatingBadge(engine e: TransferEngine,
                                    lineKey: String,
                                    stations: [String]) -> some View {
        LineOperatingBadge(engine: e, lineKey: lineKey,
                           stations: stations,
                           normalText: store.t("tt.normalRunning"),
                           endedText: store.t("tt.serviceEnded"),
                           statusText: store.t("tt.opStatus"))
    }

    /// Banner （开往X / To X, no arrow — user 2026-12-11) at the top of the diagram,
    /// in the menu block above it inside the page
    /// ScrollView. Per the strip-map standard (user
    /// 2026-12-10: 通长上面按图标准改，颜色自动匹配线路色）
    /// the banner background is the line colour itself,
    /// auto-matched per line, with the line's auto-contrast
    /// text colour on it; the badge sits on a thin (1pt) white plate
    /// so it stays visible against its own colour.
    private func diagramBanner(engine e: TransferEngine,
                               line: TransferEngine.TtLineInfo) -> some View {
        let dest = lineDiagramStore.destination(line)
        let destLabels = lineDiagramStore.stationLabels(dest)
        let fg = transferColor(fromHex: line.text)
        return HStack(spacing: 14) {
            LineBadgeView(
                parts: e.badgeParts(lineKey: line.key, lineName: line.name),
                colorHex: line.color,
                textHex: line.text,
                large: true
            )
            .padding(1)
            .background(Color.white)
            .cornerRadius(2)
            VStack(alignment: .leading, spacing: 2) {
                if line.loop {
                    // No 内环/外环 text in the banner
                    // (full-matrix audit: 通长内环重复
                    // in all six postures): the direction
                    // segmented picker directly above
                    // already names both directions and
                    // shows the selected one, so the
                    // banner repeating it was the second
                    // copy on screen. The banner keeps
                    // the line badge on the line-colour
                    // band; non-loop lines keep 开往X.
                    EmptyView()
                } else {
                    HStack(spacing: 8) {
                        DiagramText(lineDiagramStore.t("ld.to", ["name": lineDiagramStore.terminusLabel(dest)]),
                                    size: 22, bold: true, relativeTo: .title2)
                            .foregroundColor(fg)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    if !destLabels.secondary.isEmpty {
                        DiagramText("To \(destLabels.secondary)",
                                    size: 15, bold: true, relativeTo: .subheadline)
                            .foregroundColor(fg.opacity(0.85))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                }
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        // ignoresSafeAreaEdges: [] (Duo run #21): a plain
        // Color background auto-extends into the safe
        // area, so the banner bled across the right 84pt
        // reserve column to the window edge (folded
        // portrait / tiled landscape, under the back /
        // star / exit column) and off-screen in folded
        // left-landscape. The banner now ends at its
        // own frame — the content column's safe-area
        // edge — on both sides (left column checked:
        // no bleed into the left 84pt column either).
        .background(transferColor(fromHex: line.color),
                    ignoresSafeAreaEdges: []) // auto line colour
    }

    // MARK: Cross-line station search (query non-empty)

    private func searchResults(engine e: TransferEngine) -> some View {
        let list = e.filteredStations(query: store.query)
        // Station OR line (user 2026-12-09): line results are
        // lines matching the query by name/key plus the lines
        // serving matched stations (dsst -> 东四十条 + 2/3号线）.
        // Endpoint pick mode stays station-only.
        let lines = store.pickFor == nil ? searchLineResults(engine: e, stations: list) : []
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                Text(store.t("search.found", ["n": String(list.count + lines.count)]))
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    if !list.isEmpty {
                        if !lines.isEmpty { searchSectionHeader(store.t("tt.stationSection")) }
                        ForEach(list, id: \.n) { st in
                            stationRow(engine: e, st: st, lineKey: nil)
                        }
                    }
                    if !lines.isEmpty {
                        searchSectionHeader(store.t("search.lineSection"))
                        ForEach(lines, id: \.key) { ln in
                            searchLineRow(engine: e, line: ln)
                        }
                    }
                    if list.isEmpty && lines.isEmpty {
                        Text(store.t("search.empty"))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 24)
                    }
            }
            .padding(.bottom, scrollBottomClearance)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func searchLineResults(engine e: TransferEngine,
                                   stations: [TransferStation]) -> [TransferEngine.TtLineInfo] {
        // Exact name/key wins over substring (2号线 must not
        // also return 12号线）.
        let q = store.query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let substring = e.ttLineFiltered(query: store.query)
        let exact = substring.filter {
            $0.name.lowercased() == q || transferToHant($0.name).lowercased() == q
                || e.lineName($0.name, $0.key).lowercased() == q || $0.key.lowercased() == q
        }
        let matched = Set((exact.isEmpty ? substring : exact).map { $0.key })
        let names = Set(stations.map { $0.n })
        return e.ttLineList().filter { ln in
            matched.contains(ln.key) || ln.stations.contains(where: { names.contains($0) })
        }
    }

    private func searchSectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.footnote.weight(.semibold))
            .foregroundColor(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 4)
    }

    @ViewBuilder
    private func searchLineRow(engine e: TransferEngine,
                               line ln: TransferEngine.TtLineInfo) -> some View {
        Button {
            store.pickLine(ln.key, diagram: true)
        } label: {
            HStack(spacing: 10) {
                LineBadgeView(parts: e.badgeParts(lineKey: ln.key, lineName: ln.name),
                              colorHex: ln.color, textHex: ln.text)
                VStack(alignment: .leading, spacing: 2) {
                    Text(e.lineName(ln.name, ln.key))
                        .font(.body)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    Text(store.t("tt.stations", ["n": String(ln.stations.count)]))
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        Divider().padding(.leading, 16)
    }

    @ViewBuilder
    private func stationRow(engine e: TransferEngine, st: TransferStation, lineKey: String?) -> some View {
        HStack(spacing: 8) {
            Button {
                store.pickStation(st)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        // No dashed circle in the station list
                        // (user 2026-12-15); red label only.
                        Text(e.stName(st))
                            .font(.body)
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        if e.isConstructionClosed(station: st.n, lineKey: lineKey) {
                            Text(store.t("tt.constructionClosed"))
                                .font(.footnote)
                                .foregroundColor(.red)
                        } else if e.isDeferred(station: st.n, lineKey: lineKey) {
                            Text(store.t("tt.deferred"))
                                .font(.footnote)
                                .foregroundColor(.red)
                        }
                    }
                    // No line badges on station search
                    // result rows (user 2026-12-24:
                    // 车站不要带标志, e.g. 运河商务区/
                    // 北运河东 construction badges).
                    // Line list / detail / station-card
                    // badges are unchanged.
                    let sub = e.stSub(st)
                    if !sub.isEmpty {
                        Text(sub)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    // First/last data (estimated rows carry 预估）;
                    // deferred stations are labelled 暂缓开通
                    // above (user 2026-12-12).
                    if let lineKey = lineKey {
                        let parts = firstLastParts(engine: e, station: st.n, lineKey: lineKey)
                        if !parts.isEmpty {
                            // 首/末缩写一行放得下就一行，放不下
                            // 自然换行、不要截断 (user
                            // 2026-12-19). 26C81 watchdog
                            // mitigation: no ViewThatFits here —
                            // it measures every alternative on
                            // every layout pass, and this row
                            // repeats down the whole station
                            // list; a wrapping Text lays out once.
                            Text(parts.joined(separator: " · "))
                                .font(.footnote)
                                .foregroundColor(.secondary)
                                .lineLimit(2)
                                .fixedSize(horizontal: false,
                                           vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // Favourite-station star (user 2026-12-19):
            // beside the station, toggles in place, no
            // pinned section.
            Button {
                favoriteStations.toggle(city: store.city, name: st.n)
            } label: {
                Image(systemName: favoriteStations.isFavorite(
                        city: store.city, name: st.n)
                      ? "star.fill" : "star")
                    .font(.body)
                    .foregroundColor(favoriteStations.isFavorite(
                        city: store.city, name: st.n)
                      ? .yellow : .secondary)
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // No 出发/到达 buttons on the list rows (user
            // 2026-12-17: 车站列表外边出发到达按钮去掉，只留
            // 详情里) — they live beside each line badge on
            // the station detail page instead.
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        // 26C81: stable row height floor so LazyVStack
        // size estimation does not re-measure every row
        // stack on scroll/layout passes (watchdog ips:
        // StackLayout sizeThatFits churn). Content can
        // still grow past it (Dynamic Type, wrapping).
        .frame(minHeight: 56)
        Divider().padding(.leading, 16)
    }

    /// Line-page search filter: same matching fields as the
    /// cross-line search (name / traditional / pinyin /
    /// initials) plus the English name, scoped to this
    /// line's stations and keeping line order.
    private func lineFilteredStations(_ stations: [TransferStation]) -> [TransferStation] {
        let q = lineQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return stations }
        return stations.filter {
            $0.n.contains(q) || transferToHant($0.n).contains(q)
                || $0.py.contains(q) || $0.ini.contains(q)
                || $0.en.lowercased().contains(q) || $0.matchesAlias(q)
        }
    }

    /// Compact "往X 首05:35 末23:25 · 往Y 首.. 末.." for one line
    /// at one station (bundled timetable, same data as detail).
    private func firstLastParts(engine e: TransferEngine, station: String, lineKey: String) -> [String] {
        // Closed / deferred: row keeps only the red
        // label, no first/last summary.
        if e.timetableHiddenReason(station: station,
                                   lineKey: lineKey) != nil {
            return []
        }
        let dirs = e.dirsFor(station: station, line: lineKey)
        let parts = dirs.compactMap { d0 -> String? in
            // Fri/Sat extended last where one applies
            // (Shanghai lastExt), same as the detail page.
            let d = e.effectiveDir(d0, line: lineKey, station: station, now: Date())
            guard d.first != nil || d.last != nil else { return nil }
            return "\(store.t("tt.to", ["d": e.dirStationStr(d.dir, lineKey: lineKey, station: station)])) \(store.t("tt.firstShort")) \(d.first ?? "—") \(store.t("tt.lastShort")) \(d.last ?? "—")\(d.shortLast.map { "（\(store.t("tt.shortRouteTerminus", ["s": e.dirStationStr(d.shortDir ?? "")])) \($0)）" } ?? "")\(d.estimated ? "（\(store.t("tt.est"))）" : "")"
        }
        return parts
    }
}

// MARK: - Station detail (timetable merged into Search)
//
// Same content as the former timetable tab's station detail
// (per-line first/last, operating badge, next-train estimates,
// last-train countdown, reserved structures, notes), driven by
// the NativeTabData engine helpers; the original goStation
// behaviour stays as the action button at the top (pick mode:
// set the endpoint; plain mode: locate on the map).

struct StationsStationDetailView: View {
    @EnvironmentObject var store: StationsSearchStore
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tiledPane) private var tiledPane
    let engine: TransferEngine
    let station: String
    /// Set once the user taps 「设为小组件车站」 on this page
    /// (label flips to the done state; the pick itself is
    /// handed to the widget via the App Group suite).
    @State private var widgetStationSet = false
    /// C71 (user 2026-12-24): the per-line 出发/到达
    /// buttons are gone; tapping a line's badge row on
    /// this detail pops the departure/destination
    /// choice for this station on that line. Holds the
    /// tapped line's display name for the dialog title;
    /// the choice itself reuses store.setEndpoint.
    @State private var endpointPickLineName: String?
    /// Station-features paragraph starts collapsed to a
    /// two-line preview (user 2026-12-17 「站特色默认折叠
    /// 点开全文」); tapping it expands the full text,
    /// tapping again collapses. Reset per station below.
    @State private var featuredExpanded = false
    // Measured page width for the iPad column below,
    // seeded with the screen width so the column is
    // right on the first frame; the background measure
    // in body then keeps it at the real page width
    // (split view / rotation). Mirrors
    // StationsSearchHomeView.
    @State private var pageWidth: CGFloat = DuoLayout.windowWidth
    // iPad content column (user 2026-12-17 「优化到
    // 中间」, iPad landscape screenshot: detail content
    // stretched edge to edge): same centred column as
    // the search / transfer homes — 65% of the page
    // width on iPad and unfolded Duo, full width on
    // iPhone and in narrow iPad windows (< 700pt,
    // split view / slide over).
    private var padColumnWidth: CGFloat {
        columnWidth(viewportWidth: pageWidth)
    }
    /// Content-column width for a measured viewport.
    /// B28 fix (user screenshot: 西直门 detail shifted
    /// left and cropped, blank strip on the right): the
    /// old code capped the column with maxWidth and
    /// re-expanded with maxWidth .infinity inside the
    /// ScrollView, whose content width is not the
    /// viewport width — on unfolded Duo the column was
    /// centred on a wider virtual width than the visible
    /// page and slid off the left edge. The body now
    /// measures the real viewport with GeometryReader
    /// and gives the scroll content exactly that width,
    /// with the column explicitly sized and centred
    /// inside it, so it can never overflow either edge.
    /// Duo unfolded is detected from the SCREEN (the
    /// safe-area viewport is already narrowed by the
    /// sidebar strip, so it can read < 600pt in
    /// portrait); its column is 65% of the screen width,
    /// clamped to the viewport. iPad keeps 65% of the
    /// viewport at >= 700pt; iPhone / narrow windows
    /// stay full width.
    private func columnWidth(viewportWidth: CGFloat) -> CGFloat {
        // B30 tiled right pane: fill the pane.
        if tiledPane { return viewportWidth }
        if DuoLayout.isWideColumnLayout(
            contentWidth: viewportWidth) {
            return viewportWidth * 0.65
        }
        // 展开铺满 (2026-12-18): unfolded Duo detail
        // fills the viewport; no 65% column.
        return viewportWidth
    }
    private var isWideColumn: Bool {
        // Unfolded Duo铺满 but pills stay small (below).
        tiledPane
            || DuoLayout.isUnfolded(contentWidth: pageWidth)
            || columnWidth(viewportWidth: pageWidth) < pageWidth - 1
    }
    // Detail 出发 / 到达 / 时刻表 pills made smaller
    // (user 2026-12-17 「按钮变小」, following the
    // earlier iPad 「按钮不要这么大」 cap): wide
    // columns (iPad / unfolded Duo) cap each pill
    // at 140pt wide / 30pt tall, left-aligned under
    // the line badge; iPhone and narrow iPad
    // windows keep the equal-width row but at a
    // slimmer 32pt height. Label font drops to
    // footnote in both button builders below.
    /// Tiled portrait right pane is only ~328pt wide
    /// (669 - 340 home column - divider): four pills
    /// in one row get ~68pt each and 时刻表 / 运行图
    /// truncated to 时… / 运… (run #21 station
    /// detail, full/half portrait). Below 460pt pane
    /// width the four pills go 2x2 instead (see
    /// stationLineBlock), each ~144pt, labels whole.
    /// Landscape tiled pane (~486pt) and push layout
    /// keep the settled single row.
    private var narrowDetailButtonGrid: Bool {
        tiledPane && pageWidth > 0 && pageWidth < 460
    }
    private var detailButtonMaxWidth: CGFloat {
        if narrowDetailButtonGrid { return .infinity }
        return isWideColumn ? 140 : .infinity
    }
    private var detailButtonHeight: CGFloat {
        isWideColumn ? 30 : 32
    }

    var body: some View {
        // Measure the real viewport first (see
        // columnWidth): the scroll content is given
        // exactly this width so the centred column
        // cannot shift or crop on Duo / iPad.
        GeometryReader { geo in
        // B52: whole page ticks every 30s (next-train
        // minutes only); the last-train countdown below
        // has its own 1s TimelineView. A 1s whole-page
        // tick rebuilt every line block + glass button
        // each second and hitched scrolling on iOS 26.
        TimelineView(.periodic(from: Date(), by: 30)) { context in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if tiledPane {
                        // B55 station-name fix (user
                        // 2026-12-17 screenshot, 西直门
                        // detail in the tiled right pane):
                        // the pane has no visible nav bar,
                        // so the Chinese name that lives
                        // in the nav-bar title never showed
                        // — only the English subtitle
                        // floated at the top. Tiled panes
                        // carry the station name in-page:
                        // Chinese title centred, English
                        // subtitle under it. Pushed pages
                        // (iPhone / narrow) keep the
                        // nav-bar title as before.
                        // Exit button (user 2026-12-17
                        // 「退出按钮」 then 「加右边原生」):
                        // the pane's toolbar chevron sits
                        // in the hidden nav bar, so the
                        // tiled detail also had no visible
                        // way out. Native-glass close
                        // button at the right (system
                        // .glass circle via
                        // NativeGlassCircleButtonStyle,
                        // xmark like a sheet close), title
                        // stays centred; clearing the
                        // station returns to the line
                        // page when one is open under it,
                        // otherwise closes the pane.
                        ZStack {
                            Text(engine.stNameStr(station))
                                .font(.title2.weight(.bold))
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                                .minimumScaleFactor(0.7)
                                .padding(.horizontal, 56)
                            HStack {
                                Spacer()
                                Button {
                                    store.station = nil
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.body.weight(.semibold))
                                        .frame(width: 30, height: 30)
                                }
                                .modifier(NativeGlassCircleButtonStyle())
                                .foregroundColor(.primary)
                                .frame(width: DuoLayout.toolButtonSize,
                                       height: DuoLayout.toolButtonSize)
                                // Reserve-column shift in
                                // landscape (measured-axis shift
                                // into the reserve column);
                                // tiled portrait has no right
                                // column, so the shift is 16 - inset
                                // there (row pads 16, landing
                                // the 44pt button's trailing
                                // edge on the top-trailing axis,
                                // below the status bar).
                                // iPad tiling: shift 0.
                                // C74 height fix (user
                                // 2026-12-25 Duo screenshot):
                                // title/content start at
                                // the pane top; only the
                                // exit button offsets down
                                // below the time / Wi-Fi
                                // stack in the reserve
                                // column.
                                .offset(x: DuoLayout.tiledExitTrailingShift,
                                        y: DuoLayout.tiledHeaderTopInset)
                                .accessibilityLabel(store.t("search.cancel"))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 16)
                        .padding(.top, 14)
                        if let en = engine.stationEnglishName(station),
                           en != engine.stNameStr(station) {
                            StationEnglishSubtitle(engine: engine, station: station,
                                                   alignment: .center)
                                .padding(.horizontal, 16)
                                .padding(.top, 2)
                        }
                    }
                    // Non-tiled (Duo folded / iPhone): the
                    // English name sits beside the Chinese
                    // name in the nav-bar title row (user
                    // 2026-12-18 「把这个英文也放到侧面」),
                    // no longer a centred line under it —
                    // see the principal toolbar item below.
                    PhotoRecordHeader(
                        recordKey: "station-\(engine.data.city)-\(station)")
                        .padding(.horizontal, 16)
                    elevationSection
                    featuredSection
                    // Countdown only in the last 20 minutes before
                    // the soonest last train (user 2026-12-01).
                    // Countdown alone ticks every second.
                    TimelineView(.periodic(from: Date(), by: 1)) { cdContext in
                        if let cd = engine.nextLast(station: station, now: cdContext.date), cd.seconds <= 1200 {
                            Text("\(store.t("tt.countdown")) · \(store.t("tt.countdownTo", ["d": engine.dirStationStr(cd.dir, lineKey: cd.lineKey, station: station), "t": cd.text]))")
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(.orange)
                                .padding(.horizontal, 16)
                                .padding(.bottom, 10)
                        }
                    }
                    // Unopened / no-data lines at this station
                    // are not shown; lines with first/last
                    // data (incl. estimated, labelled 预估）
                    // show it — no 暂缓开通 label (user
                    // 2026-12-12 reversal).
                    ForEach(displayedLines, id: \.key) { ln in
                        stationLineBlock(line: ln, now: context.date)
                    }
                    // C61 (user 2026-12-22 运河商务区
                    // 「22呢」): construction lines at
                    // this station badge the detail too
                    // while construction search is on —
                    // badge only, no timetable/routing
                    // for an unopened line.
                    ForEach(constructionDetailLines, id: \.key) { ln in
                        HStack(spacing: 8) {
                            LineBadgeView(parts: engine.badgeParts(ln), colorHex: ln.color, textHex: ln.text)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    endpointPickLineName =
                                        engine.lineName(ln.name, ln.key)
                                }
                                .accessibilityAddTraits(.isButton)
                            Text(store.t("map.constructionInfo"))
                                .font(.footnote)
                                .foregroundColor(.secondary)
                            Spacer(minLength: 8)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                    }
                    reservedSection
                    // 在地图上查看 / 设为小组件车站 below the
                    // line info (user 2026-12-19).
                    actionButton
                    widgetStationButton
                    noteText
                }
                .padding(.bottom, 24)
                // Duo left safe 20pt total (user
                // 2026-12-19): content pads 16pt, main
                // container adds 4pt on Duo in push
                // layout. Tiled right pane keeps 16pt
                // from the divider (exit shift assumes
                // it); non-Duo unchanged.
                .padding(.leading,
                         DuoLayout.isDuoWindow
                             && !tiledPane ? 4 : 0)
                // Explicit column + viewport widths
                // (see columnWidth): centred inside the
                // measured viewport, never wider than
                // it, so nothing crops on either edge.
                .frame(width: columnWidth(viewportWidth: geo.size.width))
                .frame(width: geo.size.width, alignment: .center)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .onAppear { pageWidth = geo.size.width }
        .onChange(of: geo.size.width) { if abs($0 - pageWidth) > 0.5 { pageWidth = $0 } }
        .onChange(of: station) { _ in featuredExpanded = false }
        }
        // System back button + swipe-back (pushed page); the
        // station name moves into the nav bar title — hiding
        // the system back button would kill the pop gesture.
        .background(colorScheme == .dark ? Color.black : Color.white)
        // C71 endpoint choice, popped by tapping a
        // line's badge row; reuses the exact setEndpoint
        // chain the removed buttons ran.
        .confirmationDialog(
            endpointPickLineName.map {
                "\(engine.stNameStr(station)) · \($0)"
            } ?? engine.stNameStr(station),
            isPresented: Binding(
                get: { endpointPickLineName != nil },
                set: { if !$0 { endpointPickLineName = nil } }),
            titleVisibility: .visible) {
            Button(store.t("map.setFrom")) {
                endpointPickLineName = nil
                store.setEndpoint(name: station, which: "from")
            }
            Button(store.t("map.setTo")) {
                endpointPickLineName = nil
                store.setEndpoint(name: station, which: "to")
            }
            Button(store.t("search.cancel"), role: .cancel) {
                endpointPickLineName = nil
            }
        }
        .navigationTitle(engine.stNameStr(station))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                PhotoRecordsToolbarLink(
                    title: engine.stNameStr(station),
                    recordKey: "station-\(engine.data.city)-\(station)")
            }
            if !tiledPane {
                // Chinese name + English name on one
                // baseline in the title row (user
                // 2026-12-18): English grey and smaller,
                // right after the Chinese. Long names:
                // Chinese keeps priority, English shrinks
                // then truncates, so the row never runs
                // under the back button / status column.
                // Tiled panes keep their in-page centred
                // title + subtitle above, unchanged.
                ToolbarItem(placement: .principal) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(engine.stNameStr(station))
                            .font(.headline.weight(.semibold))
                            .lineLimit(1)
                            .layoutPriority(1)
                        if let en = engine.stationEnglishName(station),
                           en != engine.stNameStr(station) {
                            Text(en)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .truncationMode(.tail)
                        }
                    }
                }
            }
        }
    }

    /// The original row-tap behaviour, kept as an explicit
    /// action: pick mode sets the transfer endpoint, plain
    /// mode locates the station on the map (web goStation).
    private var actionButton: some View {
        Button {
            store.bridge?.stationsGoStation(station, pickFor: store.pickFor)
        } label: {
            Text(store.pickFor == "from" ? store.t("map.setFrom")
                 : store.pickFor == "to" ? store.t("map.setTo")
                 : store.t("search.viewOnMap"))
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .adjustableGlass(interactive: true)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 12)
    }

    /// 「设为小组件车站」 (user 2026-12-02: the static
    /// first/last-train widget should be customisable —
    /// long-press has no 编辑小组件 on this setup, the
    /// AppIntentConfiguration form tested grey twice).
    /// Writes city + station + first line into the App
    /// Group suite the widget reads first
    /// (StaticWidgetStationStore, same keys), then reloads
    /// widget timelines. If the user's signing tool strips
    /// the group, the suite write lands nowhere the widget
    /// can see and the widget keeps its own stored station
    /// (上一站/下一站 buttons) — no crash, no change.
    private var widgetStationButton: some View {
        Button {
            if let suite = UserDefaults(suiteName: "group.com.SubwayLite.Au") {
                suite.set(store.city, forKey: "staticWidget.city")
                suite.set(station, forKey: "staticWidget.stationName")
                if let lineKey = engine.stationLines(station).first?.key {
                    suite.set(lineKey, forKey: "staticWidget.lineKey")
                } else {
                    suite.removeObject(forKey: "staticWidget.lineKey")
                }
                suite.synchronize()
            }
            WidgetCenter.shared.reloadAllTimelines()
            widgetStationSet = true
        } label: {
            Label(widgetStationSet ? store.t("search.widgetStationSet")
                                   : store.t("search.setWidgetStation"),
                  systemImage: widgetStationSet ? "checkmark.circle.fill" : "square.grid.2x2")
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .adjustableGlass(interactive: true)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
    }

    /// Lines actually shown on this page (first/last data).
    private var displayedLines: [LineBadgeInfo] {
        // B34: lines whose first/last are derived
        // (estimated, labelled) show too.
        engine.stationLines(station).filter { ln in
            // Closed / deferred lines stay listed so the
            // block can show the prompt instead of times,
            // even with no first/last rows （昝岗 JXB).
            engine.timetableHiddenReason(station: station,
                                         lineKey: ln.key) != nil
                || engine.dirsFor(station: station, line: ln.key)
                    .contains { $0.first != nil || $0.last != nil }
        }
    }

    /// Construction lines serving this station that
    /// displayedLines filtered out (no timetable),
    /// shown as badges only while construction
    /// search is on (C61). Off = empty, detail
    /// unchanged. Keys: packed CON lines, Beijing
    /// 22/JXB, and the merged DAX name at
    /// non-operating stations.
    private var constructionDetailLines: [LineBadgeInfo] {
        // December face included (C73): stationLines
        // already filters it to 22号线 only there.
        guard BjPlanData.isActive(city: engine.data.city)
            || BjPlanData.isDec2026Active(city: engine.data.city)
            || ConstructionMap48.isSearchActive(
                city: engine.data.city)
        else { return [] }
        let shown = Set(displayedLines.map { $0.key })
        return engine.stationLines(station).filter { ln in
            !shown.contains(ln.key)
                && (ln.key.hasPrefix("CON")
                    || ln.key.hasPrefix("BR-")
                    || ln.key == "22" || ln.key == "JXB"
                    || ln.key == "JX"
                    || (ln.key == "DAX"
                        && !BjPlanData.operatingDaxStations
                            .contains(station)))
        }
    }

    /// Elevation chip placement (user 2026-12-17 「重复…
    /// 只留一个」): one aggregate chip at the top when every
    /// shown line shares a type; per-line chips (and no
    /// aggregate) only when shown lines differ — e.g. elevated
    /// on one line, underground on another.
    private var elevationPerLine: Bool {
        guard let entry = StationElevationStore.entry(city: store.city,
                                                      station: station)
        else { return false }
        let types = Set(displayedLines.compactMap { entry.lines[$0.key] })
        return types.count > 1
    }

    private func stationLineBlock(line ln: LineBadgeInfo, now: Date) -> some View {
        let dirs = engine.dirsFor(station: station, line: ln.key)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                LineBadgeView(parts: engine.badgeParts(ln), colorHex: ln.color, textHex: ln.text)
                // This line's own type at the station (a mixed
                // transfer station is elevated on one line,
                // underground on another — say which).
                if elevationPerLine,
                   let key = StationElevationStore.entry(city: store.city,
                                                         station: station)?.lineLabelKey(ln.key) {
                    StationElevationChip(text: store.t(key),
                                         isUnderground: key == "elev.underground")
                }
                Spacer(minLength: 8)
            }
            // C71: tap this line's station row to choose
            // 出发/到达 (dialog on body).
            .contentShape(Rectangle())
            .onTapGesture {
                endpointPickLineName =
                    engine.lineName(ln.name, ln.key)
            }
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(engine.lineName(ln.name, ln.key))
            .accessibilityHint(store.t("map.setFrom") + " / "
                               + store.t("map.setTo"))
            // C71 (user 2026-12-24): no per-line 出发/到达
            // buttons any more — tapping the line badge
            // row above pops the choice. 时刻表 / 运行图
            // keep their row exactly as before; a line
            // with neither entry shows no button row.
            if engine.hasFullTimetable(line: ln.key) {
                HStack(spacing: 8) {
                    lineTimetableButton(line: ln, dirs: dirs, now: now)
                    runningDiagramButton(line: ln)
                }
            } else {
                HStack(spacing: 8) {
                    runningDiagramButton(line: ln)
                    if narrowDetailButtonGrid {
                        Color.clear
                            .frame(maxWidth: .infinity,
                                   minHeight: detailButtonHeight)
                    }
                }
            }
            if let hidden = engine.timetableHiddenReason(
                station: station, lineKey: ln.key) {
                // No minutes / first-last / next trains:
                // red bilingual prompt only.
                Text(store.t(hidden.labelKey))
                    .font(.subheadline)
                    .foregroundColor(.red)
            } else if dirs.isEmpty {
                Text(store.t("tt.nodata"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            } else {
                ForEach(dirs, id: \.dir) { d in
                    StationsDirRow(engine: engine, station: station,
                                   lineKey: ln.key, dir: d, now: now)
                }
                // Shanghai short-turn direction columns
                // (sh-headway.json shortDirs), same row style.
                ForEach(engine.shShortDirRows(line: ln.key, station: station),
                        id: \.terminus) { row in
                    StationsShortDirRow(engine: engine, row: row)
                }
                // 26C35 Shenyang Line 1 大小交路 note
                // (east stations: big routing only,
                // doubled estimated headway).
                if let syNote = engine.syLine1RoutingNote(
                    line: ln.key, station: station) {
                    Text(syNote)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // Shanghai official headway table, verbatim.
                ShHeadwaySection(engine: engine, station: station,
                                 lineKey: ln.key, now: now)
                // Beijing peak-hour headways (approx.,
                // display only; 18/T1 blank, 12 gated).
                BjPeakHeadwaySection(engine: engine,
                                     lineKey: ln.key)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    /// The line's single 「时刻表」 pill, third button in
    /// the top 出发/到达/时刻表 row: deep grey-blue (#3A4858)
    /// tinted system Liquid Glass, pushes the timetable
    /// page starting at the first direction that actually
    /// has a full-day table (either day set), else the
    /// first direction with first/last data; other
    /// directions are reached with the page's own
    /// 切换方向. Only lines with a harvested full-day
    /// table get the button (user 2026-12-17 「没有时刻表
    /// 就不留时刻表入口了」; 19号线 / 大兴机场线 / 燕房线
    /// now have tables and keep it, 亦庄T1 / 西郊线 / 22号线
    /// and cities without a `-full.json` do not). A station
    /// missing its own table on a covered line still
    /// enters here and the page falls back
    /// to real first/last and labelled estimates.
    /// Four-button palette (user 2026-12-19 图1 橙/桃/蓝/紫）:
    /// light scheme pale tint + dark text, dark scheme deep
    /// tint + white text, contrast kept in both.
    private func quadColors(_ kind: String) -> (bg: Color, fg: Color) {
        let dark = colorScheme == .dark
        func c(_ h: UInt) -> Color { Color(red: Double((h >> 16) & 0xff) / 255, green: Double((h >> 8) & 0xff) / 255, blue: Double(h & 0xff) / 255) }
        switch kind {
        case "from": return dark ? (c(0x8A4B12), .white) : (c(0xFFE3C2), c(0x8A3D00))
        case "to": return dark ? (c(0x8A4632), .white) : (c(0xFFE0D6), c(0x8A3324))
        case "tt": return dark ? (c(0x17457A), .white) : (c(0xD6E9FF), c(0x0B3D91))
        default: return dark ? (c(0x4A3480), .white) : (c(0xE7DCFF), c(0x4527A0))
        }
    }

    private func runningDiagramButton(line ln: LineBadgeInfo) -> some View {
        NavigationLink {
            RunningDiagramView(translate: { store.t($0, $1) },
                               engine: engine,
                               lineKey: ln.key,
                               lineName: engine.lineName(ln.name, ln.key),
                               colorHex: ln.color)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "chart.xyaxis.line")
                Text(store.t("tt.runningDiagram"))
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
            }
            .font(.footnote.weight(.semibold))
            .foregroundColor(quadColors("run").fg)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: detailButtonHeight)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .modifier(DetailEndpointGlass(tint: quadColors("run").bg))
        .frame(maxWidth: detailButtonMaxWidth)
    }

    @ViewBuilder
    private func lineTimetableButton(line ln: LineBadgeInfo,
                                     dirs: [TimetableDir],
                                     now: Date) -> some View {
        if let first = dirs.first(where: { d in
            engine.fullDayTable(station: station, line: ln.key,
                                dir: d.dir, weekend: false) != nil
                || engine.fullDayTable(station: station, line: ln.key,
                                       dir: d.dir, weekend: true) != nil
        }) ?? dirs.first(where: { $0.first != nil || $0.last != nil })
            ?? dirs.first {
            NavigationLink {
                StationsFullDayTimetableView(translate: { store.t($0, $1) },
                                             engine: engine,
                                             station: station,
                                             lineKey: ln.key,
                                             dirName: first.dir,
                                             now: now)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "clock")
                    Text(store.t("tt.timetable"))
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                }
                .font(.footnote.weight(.semibold))
                .foregroundColor(quadColors("tt").fg)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: detailButtonHeight)
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .modifier(DetailEndpointGlass(tint: quadColors("tt").bg))
            .frame(maxWidth: detailButtonMaxWidth)
        }
    }

    // Beijing reserved structures at this station (same as the
    // former timetable detail).
    /// 地上/高架/地下 tag (StationElevationStore, OSM-derived):
    /// the single aggregate chip; suppressed when per-line
    /// chips carry it instead (mixed-type transfer). Unknown
    /// stations get no tag — nothing invented.
    @ViewBuilder
    private var elevationSection: some View {
        let elevKey = elevationPerLine ? nil
            : StationElevationStore.entry(city: store.city,
                                          station: station)?.labelKey
        if let key = elevKey {
            HStack(spacing: 6) {
                StationElevationChip(text: store.t(key),
                                     isUnderground: key == "elev.underground")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
        }
    }

    @ViewBuilder
    /// 特色站 tag + description (user 2026-12-06 「都加」):
    /// the tag shows whenever the station is on the
    /// featured list; the description paragraph only when
    /// the data file carries one (descriptions are being
    /// researched separately — empty stays hidden, never
    /// invented).
    private var featuredSection: some View {
        if let feature = FeaturedStationStore.feature(city: store.city, station: station) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Label(store.t("featured.tag"), systemImage: "star.fill")
                        .font(.caption.weight(.semibold))
                        // Dark mode needs a bright gold: the light-mode
                        // dark-brown text was nearly invisible on black
                        // (user 2026-12-12 「为什么这么暗？」).
                        .foregroundColor(colorScheme == .dark
                            ? Color(red: 1.0, green: 0.82, blue: 0.25)
                            : Color(red: 0.36, green: 0.26, blue: 0.0))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color(red: 0.96, green: 0.70, blue: 0.01)
                                        .opacity(colorScheme == .dark ? 0.32 : 0.22),
                                    in: Capsule())
                }
                if !feature.isEmpty {
                    // Default collapsed (user 2026-12-17):
                    // two-line preview; tap anywhere on
                    // the title / text / toggle to expand
                    // the full paragraph, tap again to
                    // collapse.
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            featuredExpanded.toggle()
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 6) {
                                Text(store.t("featured.title"))
                                    .font(.headline)
                                    .foregroundColor(.primary)
                                Spacer(minLength: 8)
                                Text(store.t(featuredExpanded
                                             ? "featured.collapse"
                                             : "featured.expand"))
                                    .font(.subheadline)
                                    .foregroundColor(.accentColor)
                                Image(systemName: featuredExpanded
                                      ? "chevron.up" : "chevron.down")
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(.accentColor)
                            }
                            Text(feature)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.leading)
                                .lineSpacing(2)
                                .lineLimit(featuredExpanded ? nil : 2)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(store.t("featured.title"))
                    .accessibilityValue(store.t(featuredExpanded
                                                ? "featured.collapse"
                                                : "featured.expand"))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    @ViewBuilder
    private var reservedSection: some View {
        if store.city == "bj" || store.city == "sh" || store.city == "sy" || store.city == "sz" {
            let entries = ReservedStore.seedEntries.filter { ($0.city ?? "bj") == store.city && $0.station == station }
            if !entries.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text(store.t("rsv.section"))
                        .font(.headline)
                    ForEach(entries, id: \.self) { e in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 4) {
                                ForEach(engine.reservedChips(for: e), id: \.name) { chip in
                                    LineBadgeView(parts: engine.badgeParts(chip),
                                                  colorHex: chip.color, textHex: chip.text)
                                }
                                if let r = e.reserved, !r.isEmpty {
                                    Text(r)
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundColor(.white)
                                        .lineLimit(1)
                                        .padding(.horizontal, 10)
                                        .frame(height: 32)
                                        .background(Color(hex: "8e8e93"),
                                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                }
                            }
                            if let loc = e.location, !loc.isEmpty {
                                Text("\(store.t("rsv.location"))：\(loc)")
                                    .font(.footnote)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            if let st = e.status, !st.isEmpty {
                                Text("\(store.t("rsv.status"))：\(st)")
                                    .font(.footnote)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
        }
    }

    private var noteText: some View {
        var s = store.t("tt.note")
        let cityNotes = ["sy", "hb", "dl", "cq", "cc", "cd", "qd", "sjz", "wx"]
        if cityNotes.contains(store.city) {
            s += store.t("tt.note." + store.city)
        }
        // B63 XJ-1: judge per displayed line, not per
        // station — 巴沟 (10号线 real + 西郊线 estimated)
        // and 荣昌东街 （亦庄线 real + 亦庄T1 estimated)
        // carry both notes; 香山/定海园 only the estimate
        // note, 东直门 only the official one.
        let lines = displayedLines
        if lines.isEmpty {
            if engine.hasFullTimetable(station: station) {
                s += store.t("tt.nextNote.bjFull")
            } else {
                s += store.t("tt.nextNote")
            }
        } else {
            if lines.contains(where: {
                engine.hasFullTimetable(station: station, line: $0.key)
            }) {
                s += store.t("tt.nextNote.bjFull")
            }
            if lines.contains(where: {
                !engine.hasFullTimetable(station: station, line: $0.key)
            }) {
                s += store.t("tt.nextNote")
            }
        }
        s += store.t("tt.nextNote.event")
        return Text(s)
            .font(.footnote)
            .foregroundColor(.secondary)
            .multilineTextAlignment(.leading)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.top, 12)
    }
}

/// System tinted Liquid Glass for the detail 出发/到达
/// capsules (iOS 26+ `.regular.tint(...).interactive()`,
/// same family as the search-row tinted glass); follows
/// the App's one-tap glass switch — off, or below iOS 26,
/// the capsule is the solid tint colour, white label
/// unchanged.
/// Operating-status pill glass (user 2026-12-19): system
/// single-layer tinted Liquid Glass — green while running,
/// red once ended — no solid backing. Below iOS 26 or
/// glass off, a light tint wash keeps the colour readable.
private struct OpStatusGlass: ViewModifier {
    var tint: Color
    @ObservedObject private var glass = GlassTintModel.shared
    func body(content: Content) -> some View {
        // C75: solid tint in the app-switcher snapshot.
        if #available(iOS 27.0, *), glass.enabled,
           !glass.isSnapshotInactive {
            content.glassEffect(.regular.tint(tint), in: Capsule())
        } else {
            content.background(tint, in: Capsule())
        }
    }
}

private struct DetailEndpointGlass: ViewModifier {
    var tint: Color
    @ObservedObject private var glass = GlassTintModel.shared
    func body(content: Content) -> some View {
        // C75: solid tint in the app-switcher snapshot.
        if #available(iOS 27.0, *), glass.enabled,
           !glass.isSnapshotInactive {
            content.glassEffect(.regular.tint(tint).interactive(),
                                in: Capsule())
        } else {
            content.background(tint, in: Capsule())
        }
    }
}

// MARK: Short-route palette （筛选调色盘 39 色去绢 = 38 色， user 2026-12-17)
//
// The user's latest 筛选调色盘·去深蓝/去浅色白/去灰银·39 色
// card, in card order (row by row), using the hex values
// printed on the card verbatim, minus 绢 at the
// user's direction (38 colours remain).
// This replaces the poster colours in
// the timetable data at display time only — the data's
// legend colours are untouched, and 始发空车 keeps its
// hollow red (it is not a terminus).
//
// Mapping is by terminus name, stable across launches and
// devices (no Swift Hasher — it is per-process seeded):
// FNV-1a 64 over the name's UTF-8, a splitmix64 finalizer
// for spread, mod 38 gives the base slot. Slot -> card
// index steps by 11 (coprime with 38): neighbouring
// slots land well apart on the card instead of
// near-identical neighbours. Within
// one table, termini are assigned in name order and a
// slot already taken by another terminus probes forward
// (+1 slot = +11 on the card) so one legend never shows
// two termini in the same colour; a terminus keeps its
// base colour except in those rare colliding tables.
// Legend dots and minute circles read the same assignment
// dictionary, so they always agree.
//
// Dark mode deepens the tint slightly (RGB x 0.85, hue
// preserved) so the bright card colours do not glow on
// black; the glass itself is kept quite transparent
// (see TintedGlassCircle.tintAlpha) and digit colour is
// picked from the blended glass luminance, so digits stay
// clear in both schemes.
enum ShortRoutePalette {
    // Light-mode 30 colours (user chart 2026-12-19, verbatim)
    static let hexes: [String] = [
        "#007AFF", "#FF9500", "#34C759", "#FFD60A", "#0A84FF",
        "#FF6B6B", "#AF52DE", "#FF69B4", "#00C7BE", "#FF8C00",
        "#98FB98", "#5AC8FA", "#66BB6A", "#FFE066", "#B388FF",
        "#5E6AD2", "#26C6DA", "#FFB347", "#90CAF9", "#FF6F91",
        "#9C7EDB", "#AED581", "#FDD835", "#A5D6A7", "#4DD0E1",
        "#CE93D8", "#81D4FA", "#FB8C00", "#00BFA5", "#F48FB1",
    ]
    // Dark-mode 30 colours (user chart 2026-12-19, verbatim)
    static let darkHexes: [String] = [
        "#00BFFF", "#FF9500", "#00C853", "#FFD700", "#007AFF",
        "#FF3B30", "#AF52DE", "#FF69B4", "#1E90FF", "#FF8C00",
        "#32D74B", "#8A2BE2", "#00E5FF", "#FFA500", "#DA70D6",
        "#00CED1", "#FFD60A", "#00D084", "#B19CD9", "#FF6F61",
        "#40E0D0", "#9ACD32", "#1F75FE", "#FF1493", "#BA55D3",
        "#00B894", "#9370DB", "#FFD166", "#48D1CC", "#FFB6C1",
    ]
    static func palette(dark: Bool) -> [String] {
        dark ? darkHexes : hexes
    }

    static func baseSlot(for terminus: String) -> Int {
        var h: UInt64 = 0xcbf29ce484222325
        for b in terminus.utf8 {
            h ^= UInt64(b)
            h &*= 0x100000001b3
        }
        // splitmix64 finalizer: FNV's low bits cluster,
        // this spreads them before the mod.
        h &+= 0x9e3779b97f4a7c15
        h = (h ^ (h >> 30)) &* 0xbf58476d1ce4e5b9
        h = (h ^ (h >> 27)) &* 0x94d049bb133111eb
        h ^= h >> 31
        return Int(h % UInt64(hexes.count))
    }

    /// Terminus -> palette hex for one table's legend.
    ///
    /// B97 (user 2026-12-18: 同一条线路不要色弱/相近难辨，
    /// 相邻图例色拉开、差别大一点): assign greedily in
    /// legend order, each terminus taking the unused colour
    /// whose distance to every colour already used in this
    /// table is largest — distance being the minimum over
    /// normal vision and protanopia/deuteranopia simulation,
    /// so red-green pairs that collapse for colour-blind
    /// readers score as near and are avoided; the previous
    /// legend entry counts extra so neighbours in the
    /// legend differ most. Ties break toward the terminus's
    /// stable hash slot. Legend dots and minute circles
    /// read this same dictionary, so they always agree.
    static func tints(legend: [(color: String, terminus: String)],
                      dark: Bool = false)
        -> [String: String] {
        let pal = palette(dark: dark)
        var order: [String] = []
        for item in legend
        where item.terminus != "始发空车"
            && !order.contains(item.terminus) {
            order.append(item.terminus)
        }
        var used: [Int] = []
        var out: [String: String] = [:]
        for terminus in order {
            let base = (baseSlot(for: terminus) * 11) % pal.count
            var best = base
            var bestScore = -1.0
            for idx in pal.indices where !used.contains(idx) {
                var score: Double
                if used.isEmpty {
                    score = idx == base ? 1 : 0
                } else {
                    let nearest = used.map {
                        colourDistance(pal[idx], pal[$0])
                    }.min() ?? 0
                    let prev = colourDistance(pal[idx],
                                              pal[used[used.count - 1]])
                    score = nearest + 0.5 * prev
                    // Stable tie-break toward the hash slot.
                    let ring = min(abs(idx - base),
                                   pal.count - abs(idx - base))
                    score -= Double(ring) * 0.001
                }
                if score > bestScore {
                    bestScore = score
                    best = idx
                }
            }
            used.append(best)
            out[terminus] = pal[best]
        }
        return out
    }

    /// Perceptual-ish distance, minimised over normal,
    /// protanopia and deuteranopia simulated RGB so
    /// colour-blind-confusable pairs count as close.
    private static func colourDistance(_ a: String,
                                       _ b: String) -> Double {
        let ca = rgb(a), cb = rgb(b)
        func dist(_ x: (Double, Double, Double),
                  _ y: (Double, Double, Double)) -> Double {
            // Redmean-weighted RGB distance.
            let rm = (x.0 + y.0) / 2
            let dr = x.0 - y.0, dg = x.1 - y.1, db = x.2 - y.2
            return ((2 + rm / 256) * dr * dr + 4 * dg * dg
                    + (2 + (255 - rm) / 256) * db * db)
                .squareRoot()
        }
        func protan(_ c: (Double, Double, Double))
            -> (Double, Double, Double) {
            (0.567 * c.0 + 0.433 * c.1,
             0.558 * c.0 + 0.442 * c.1,
             0.242 * c.1 + 0.758 * c.2)
        }
        func deutan(_ c: (Double, Double, Double))
            -> (Double, Double, Double) {
            (0.625 * c.0 + 0.375 * c.1,
             0.700 * c.0 + 0.300 * c.1,
             0.300 * c.1 + 0.700 * c.2)
        }
        return min(dist(ca, cb),
                   dist(protan(ca), protan(cb)),
                   dist(deutan(ca), deutan(cb)))
    }

    private static func rgb(_ hex: String)
        -> (Double, Double, Double) {
        var v: UInt64 = 0
        Scanner(string: String(hex.dropFirst()))
            .scanHexInt64(&v)
        return (Double((v >> 16) & 0xff),
                Double((v >> 8) & 0xff),
                Double(v & 0xff))
    }

    /// B96: palettes are already scheme-specific (light /
    /// dark 30-colour charts), so no further deepening.
    static func adjusted(_ hex: String, dark: Bool) -> String {
        hex
    }
}

// MARK: Tinted-glass circle （区间车圈， user 2026-12-16)
//
// Short-route minute circles and their legend dots: the
// terminus colour as a translucent tint over a frosted
// material （轻模糊）, a top-left highlight sweeping to the
// tint at the bottom, and a hairline highlight edge —
// glass, not the former solid disc. Alpha rises in dark
// mode so the tint still reads on black; `hollow` （始发空车）
// keeps only a whisper of tint and lets the coloured edge
// carry it, preserving the poster's hollow distinction.
// Geometry is the caller's frame (chip 24x20 -> 20pt circle,
// legend 11pt), unchanged from the solid version.
struct TintedGlassCircle: View {
    // C95: glass disc is decoration only — never intercept
    // taps meant for the minute chip button above it.
    @ObservedObject private var glass = GlassTintModel.shared
    @Environment(\.colorScheme) private var colorScheme
    let color: Color
    var hollow: Bool = false

    static func tintAlpha(dark: Bool, hollow: Bool) -> Double {
        // User 2026-12-17: deepen the tinted glass;
        // light solid 0.45 / hollow 0.18, dark a step
        // deeper again so it still reads on black.
        let base = hollow ? (dark ? 0.24 : 0.18)
                          : (dark ? 0.55 : 0.45)
        // 时刻表透明度 slider (user 2026-12-20): 50% keeps
        // the shipped alphas; higher = clearer, lower =
        // more opaque.
        let factor = (1 - Double(
            GlassSettings.timetableTransparency)) * 2
        // 提高透明度不是不染色 (user 2026-12-20): even at
        // full transparency the minute circle keeps 40% of
        // its shipped tint, so the terminus colour still
        // reads — clearer glass, not untinted glass.
        return min(max(base * factor, base * 0.4), 0.95)
    }

    var body: some View {
        let dark = colorScheme == .dark
        if !glass.enabled || glass.isSnapshotInactive {
            // Glass off (user 2026-12-19) / app-switcher
            // snapshot (C75): solid tinted disc
            // in the same palette/alpha as the tinted glass,
            // NOT a hollow ring. Only the origin annotation
            // (hollow) keeps its ring, over a whisper fill
            // so it still reads as the poster mark.
            let tint = color.opacity(
                Self.tintAlpha(dark: dark, hollow: hollow))
            if hollow {
                Circle().fill(tint)
                    .overlay(Circle().strokeBorder(
                        color.opacity(0.85), lineWidth: 1.5))
            } else {
                Circle().fill(tint)
            }
        } else if #available(iOS 26.0, *), glass.partialOff {
            // D14 exit-watchdog isolation on iOS 26.x:
            // keep the pre-existing same-colour/same-alpha
            // minute-disc fallback, including the hollow
            // origin ring. The stored preference is unchanged;
            // iOS 27 / below 26 never take this branch.
            let tint = color.opacity(
                Self.tintAlpha(dark: dark, hollow: hollow))
            if hollow {
                Circle().fill(tint)
                    .overlay(Circle().strokeBorder(
                        color.opacity(0.85), lineWidth: 1.5))
            } else {
                Circle().fill(tint)
            }
        } else if #available(iOS 27.0, *) {
            // System tinted Liquid Glass, single layer:
            // the terminus colour at the glass alpha as
            // the glass tint, no backing fill under it.
            // Hollow （始发空车） keeps its coloured ring
            // over a whisper of tinted glass.
            let tint = color.opacity(
                Self.tintAlpha(dark: dark, hollow: hollow))
            if hollow {
                Circle().strokeBorder(tint, lineWidth: 1.5)
                    .glassEffect(.clear.tint(tint), in: Circle())
                    .id(glass.refreshTick)
            } else {
                Circle().fill(Color.clear)
                    .glassEffect(.regular.tint(tint), in: Circle())
                    .id(glass.refreshTick)
            }
        } else {
            // Below iOS 26: single translucent tint disc.
            Circle().fill(color.opacity(
                Self.tintAlpha(dark: dark, hollow: hollow)))
        }
    }
}

// MARK: Tinted-glass square (B96, user 2026-12-18)
// Temporary-dwell （预计停靠时间） minutes and their legend
// swatches: square Liquid Glass in the legend colour,
// replacing the poster's dashed box. System native single
// layer, same tint/alpha rules as TintedGlassCircle;
// ordinary circular minute chips are unchanged.
struct TintedGlassSquare: View {
    @ObservedObject private var glass = GlassTintModel.shared
    @Environment(\.colorScheme) private var colorScheme
    let color: Color
    /// Legend swatches are 11pt: the minute chip's radius 5
    /// would round them into circles (user 2026-12-18
    /// 图例停靠图标仍是圆形）, so the legend passes a small
    /// radius and the swatch reads square like the minute.
    var cornerRadius: CGFloat = 5

    var body: some View {
        let dark = colorScheme == .dark
        let shape = RoundedRectangle(cornerRadius: cornerRadius,
                                     style: .continuous)
        if !glass.enabled || glass.isSnapshotInactive {
            // C75: solid tint in the app-switcher snapshot.
            shape.fill(color.opacity(
                TintedGlassCircle.tintAlpha(dark: dark,
                                            hollow: false)))
        } else if #available(iOS 26.0, *), glass.partialOff {
            shape.fill(color.opacity(
                TintedGlassCircle.tintAlpha(dark: dark,
                                            hollow: false)))
        } else if #available(iOS 27.0, *) {
            let tint = color.opacity(
                TintedGlassCircle.tintAlpha(dark: dark,
                                            hollow: false))
            shape.fill(Color.clear)
                .glassEffect(.regular.tint(tint), in: shape)
                .id(glass.refreshTick)
        } else {
            shape.fill(color.opacity(
                TintedGlassCircle.tintAlpha(dark: dark,
                                            hollow: false)))
        }
    }
}

// MARK: Direction row (first/last + operating badge + next trains)

struct StationsDirRow: View {
    @EnvironmentObject var store: StationsSearchStore
    @Environment(\.colorScheme) private var colorScheme
    /// Observed so minute digits re-pick black/white when
    /// the glass switch flips (solid disc vs tinted glass).
    @ObservedObject private var glass = GlassTintModel.shared
    let engine: TransferEngine
    let station: String
    let lineKey: String
    let dir: TimetableDir
    let now: Date

    /// The direction with the Fri/Sat extended last applied
    /// where one exists (Shanghai lastExt) — display, badge
    /// and next trains all read this.
    private var effDir: TimetableDir {
        engine.effectiveDir(dir, line: lineKey, station: station, now: now)
    }

    var body: some View {
        // No per-direction 「时刻表」 pill here any more:
        // one button per line lives in the line block
        // (user 2026-12-17).
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Text(store.t("tt.to", ["d": engine.dirStationStr(dir.dir, lineKey: lineKey, station: station)]))
                    .font(.subheadline.weight(.semibold))
                if engine.isDeferred(station: station, lineKey: lineKey) {
                    Circle()
                        .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                        .foregroundColor(.secondary)
                        .frame(width: 12, height: 12)
                    Text(store.t(engine.isConstructionClosed(station: station, lineKey: lineKey)
                                 ? "tt.constructionClosed" : "tt.deferred"))
                        .font(.subheadline)
                        .foregroundColor(.red)
                }
                if engine.timetableHiddenReason(station: station,
                                                lineKey: lineKey) != nil {
                    // Label above carries it; no times.
                    EmptyView()
                } else if effDir.first != nil || effDir.last != nil {
                    // C31: interval last-train note
                    // wraps onto its own line instead
                    // of squeezing the operating badge
                    // (user screenshot 747A6FB0).
                    Text("\(effDir.firstText { store.t($0) })  \(store.t("tt.last")) \(effDir.last ?? "—")\(effDir.estimated ? "（\(store.t("tt.est"))）" : "")")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .fixedSize(horizontal: true,
                                   vertical: false)
                    opBadge
                } else {
                    Text(store.t("tt.terminus"))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            if let shortLast = effDir.shortLast,
               engine.timetableHiddenReason(station: station,
                                            lineKey: lineKey) == nil {
                Text("（\(store.t("tt.shortRouteTerminus", ["s": engine.dirStationStr(effDir.shortDir ?? "")])) \(shortLast)）")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
            if let nt = engine.nextTrains(station: station, line: lineKey,
                                          dir: effDir, now: now) {
                Text(nextText(nt))
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
        }
    }

    static func hexColor(_ hex: String) -> Color {
        var s = hex
        if s.hasPrefix("#") { s.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        return Color(red: Double((v >> 16) & 0xFF) / 255,
                     green: Double((v >> 8) & 0xFF) / 255,
                     blue: Double(v & 0xFF) / 255)
    }

    /// Digit colour over the tinted glass: judge the colour
    /// the glass actually shows (terminus tint at the glass
    /// alpha blended over the page background — white in
    /// light mode, black in dark), not the solid terminus
    /// colour. With glass off the circle is a solid disc,
    /// so judge the solid colour instead (alpha 1) — the
    /// bright palette may need black digits there even in
    /// dark mode, where the glass blend needs white.
    static func glassTextColor(_ hex: String, dark: Bool,
                               glassEnabled: Bool) -> Color {
        var s = hex
        if s.hasPrefix("#") { s.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        let a = glassEnabled
            ? TintedGlassCircle.tintAlpha(dark: dark, hollow: false)
            : 1.0
        let bg = dark ? 0.0 : 255.0
        func blend(_ c: UInt64) -> Double { a * Double(c) + (1 - a) * bg }
        // WCAG relative luminance of the blended glass;
        // 0.18 is where black and white digits cross over,
        // so either choice keeps >= ~4.5:1 contrast.
        func lin(_ c: Double) -> Double {
            let x = c / 255
            return x <= 0.03928 ? x / 12.92
                : pow((x + 0.055) / 1.055, 2.4)
        }
        let lum = 0.2126 * lin(blend((v >> 16) & 0xFF))
            + 0.7152 * lin(blend((v >> 8) & 0xFF))
            + 0.0722 * lin(blend(v & 0xFF))
        return lum > 0.18 ? .black : .white
    }

    @ViewBuilder
    private var opBadge: some View {
        let s = engine.opStatus(station: station, line: lineKey, dir: effDir, now: now)
        if !s.label.isEmpty {
            Text(s.label)
                .font(.caption2.weight(.semibold))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .foregroundColor(opColors(s).fg)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(opColors(s).bg, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
    }

    // Same operating-badge colours as the former timetable page.
    private func opColors(_ s: TransferEngine.OpStatus) -> (bg: Color, fg: Color) {
        // White text on solid colour (user 2026-12-19).
        if s.last {
            return (Color(red: 178.0 / 255.0, green: 94.0 / 255.0, blue: 0.0), .white)
        }
        if s.running == true {
            return (Color(red: 26.0 / 255.0, green: 127.0 / 255.0, blue: 55.0 / 255.0), .white)
        }
        return (Color(red: 204.0 / 255.0, green: 0.0, blue: 0.0), .white)
    }

    private func nextText(_ nt: TransferEngine.NextTrainsResult) -> String {
        switch nt.kind {
        case .before:
            // Detail rows show times only — no
            // 「约多少分钟」 (user 2026-12-17).
            let s = "\(store.t("tt.first")) \(nt.first)"
            return lineKey == "T1"
                ? s + " · " + store.t("tt.yizhuangT1Note") : s
        case .over:
            return "\(store.t("tr.op.over")) · \(store.t("tt.last")) \(nt.last)"
        case .run:
            let parts = nt.items.map { it -> String in
                var s = it.time
                if it.est { s += "（\(store.t("tt.est"))）" }
                if it.express { s += "（\(store.t("tt.express"))）" }
                if it.short {
                    if let term = it.terminus {
                        if term == "始发空车" {
                            s += "（\(store.t("tt.emptyOriginShort"))）"
                        } else {
                            s += "（\(store.t("tt.shortRouteTerminus", ["s": engine.dirStationStr(term)]))）"
                        }
                    } else {
                        s += "（\(store.t("tt.shortRoute"))）"
                    }
                }
                if it.last { s += "（\(store.t("tr.op.last"))）" }
                // No 「约多少分钟」 in the detail
                // (user 2026-12-17); the timetable
                // page's next-train bar keeps it.
                return s
            }
            var s = store.t("tt.next") + " " + parts.joined(separator: "，")
            // 亦庄T1 has no full timetable; its next times
            // are estimates (user 2026-12-17).
            if lineKey == "T1", nt.items.contains(where: \.est) {
                s += " · " + store.t("tt.yizhuangT1Note")
            }
            return s
        }
    }
}


/// Whole-line operating-status pill for line-page headers
/// (user 2026-12-17: 线路页加运营状态，已结束显示
/// 已结束运营）: 正常运营 while any known direction on the
/// line is still running, 已结束运营 once every known
/// direction has ended. No usable first/last data = no
/// pill, nothing invented. Re-evaluated every minute so an
/// open line page flips over at the last train without
/// leaving and re-entering. Colours match the
/// station-detail operating badge. Shared by the Search
/// line page and the legacy timetable line page; labels
/// are passed in because the two pages have different
/// stores.
struct LineOperatingBadge: View {
    @Environment(\.colorScheme) private var colorScheme
    let engine: TransferEngine
    let lineKey: String
    let stations: [String]
    let normalText: String
    let endedText: String
    let statusText: String

    var body: some View {
        TimelineView(.periodic(from: Date(), by: 60)) { context in
            // 26C31: 22号线调试中 (user: green -> #F5A623,
            // text 调试中) until the unified opening date
            // 2026-12-26; from then the normal operating
            // status below takes over.
            if lineKey == "22", !Dec2026MapSwitch.active {
                HStack(spacing: 5) {
                    Circle().fill(Color.white)
                        .frame(width: 6, height: 6)
                    Text("调试中")
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                }
                .foregroundColor(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .modifier(OpStatusGlass(tint: Color(
                    red: 0xF5 / 255, green: 0xA6 / 255,
                    blue: 0x23 / 255)))
                .accessibilityLabel("\(statusText) 调试中")
            } else if let running = engine.lineOperatingStatus(
                lineKey: lineKey, stations: stations, now: context.date) {
                let dark = colorScheme == .dark
                let fg: Color = .white
                HStack(spacing: 5) {
                    Circle()
                        .fill(fg)
                        .frame(width: 6, height: 6)
                    Text(running ? normalText : endedText)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                }
                .foregroundColor(fg)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .modifier(OpStatusGlass(tint: running ? .green : .red))
                .accessibilityLabel(
                    "\(statusText) \(running ? normalText : endedText)")
            }
        }
    }
}

/// Deep grey-blue (#3A4858, user 2026-12-17) tinted system
/// Liquid Glass capsule for the 「时刻表」 button:
/// iOS 26+ `.regular.tint(blueGrey).interactive()`,
/// single layer, no backing plate; glass off / below
/// iOS 26 = solid blue-grey, white label unchanged.
private struct BlueGreyGlassCapsule: ViewModifier {
    @ObservedObject private var glass = GlassTintModel.shared
    private var blueGrey: Color {
        Color(red: 0x3A / 255, green: 0x48 / 255, blue: 0x58 / 255)
    }
    func body(content: Content) -> some View {
        // C75: solid blue-grey in the app-switcher snapshot.
        if #available(iOS 27.0, *), glass.enabled,
           !glass.isSnapshotInactive {
            content.glassEffect(.regular.tint(blueGrey).interactive(),
                                in: Capsule())
        } else {
            content.background(blueGrey, in: Capsule())
        }
    }
}

/// Blue-tinted system Liquid Glass for the selected
/// timetable day-type button (user 2026-12-17):
/// iOS 26+ `.regular.tint(.blue).interactive()`, single
/// layer, no backing plate; follows the one-tap glass
/// switch — off / below iOS 26 = solid blue, white label
/// unchanged in both schemes.
private struct ClearSegmentGlass: ViewModifier {
    @ObservedObject private var glass = GlassTintModel.shared
    func body(content: Content) -> some View {
        if #available(iOS 27.0, *), glass.enabled {
            // System native Liquid Glass, pure transparent
            // (user 2026-12-19 纯透明原生）: .regular glass
            // with no tint and no solid fill underneath, so
            // it refracts like the other native buttons
            // instead of reading as a white solid capsule.
            content.glassEffect(.regular.interactive(),
                                in: Capsule())
        } else {
            content
        }
    }
}

private struct DayTypeThumbGlass: ViewModifier {
    @ObservedObject private var glass = GlassTintModel.shared
    func body(content: Content) -> some View {
        // C75: solid blue in the app-switcher snapshot.
        if #available(iOS 27.0, *), glass.enabled,
           !glass.isSnapshotInactive {
            content.glassEffect(.regular.tint(.blue).interactive(),
                                in: Capsule())
        } else {
            content.background(Color.blue, in: Capsule())
        }
    }
}

// MARK: Full-day timetable page (pushed, not inline)
//
// User 2026-12-17: layout follows the supplied mock —
// large station name, line · direction, day-type segmented
// control, first/last/status summary card, then the
// next-train bar and direction/date-type cards, then the
// poster hour grid in one card. The next-train/direction/
// date-type group used to be pinned at the bottom, where it
// covered the grid; user 2026-12-17 circled it and pointed
// to below the summary card, so it now sits there in the
// scroll flow. Every card/control is system native
// single-layer Liquid Glass (adjustableGlass, no backing
// plate); short-route tinted-glass circles are unchanged.
// Data is real only: weekday/weekend sets; top segments
// 工作日 / 双休日 / 切换方向 (user 2026-12-17), tapping
// 双休日 directly shows the weekend table. First/last are the selected
// table's actual first/last departures, status/next train
// are derived from the selected direction's table at `now`
// and only claimed for today's service-day type.

struct StationsFullDayTimetableView: View {
    // Translator injected by the host page (station detail
    // or route detail 其他班次, user 2026-12-17) so this
    // page does not depend on either tab's store type.
    let translate: (String, [String: String]) -> String
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var glass = GlassTintModel.shared
    let engine: TransferEngine
    let station: String
    let lineKey: String
    let dirName: String
    let now: Date
    // Pick-a-train mode (user 2026-12-17 「点击其他班次，
    // 可以在这里边的时刻表调整时间」+「出行时间同步」):
    // pushed from route detail 其他班次, minute chips in
    // the pushed direction / service-day set become
    // buttons; tapping a usable one hands its service-day
    // minute back and pops to the route detail, whose
    // trip times re-anchor to the picked train. Chips
    // that do not reach the alighting station or cannot
    // be caught (pickReadySvcMin, transfer legs) are
    // greyed and disabled. Station-detail pushes leave
    // onPickSvcMin nil and stay read-only.
    var pickCurrentSvcMin: Int? = nil
    var pickWeekend: Bool? = nil
    /// 26D19: the ridden leg's day type is the holiday
    /// table (22号线 statutory holiday).
    var pickHoliday: Bool? = nil
    var pickReadySvcMin: Int? = nil
    var pickUsableSvcMins: Set<Int>? = nil
    var onPickSvcMin: ((Int) -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.tiledPane) private var tiledPane

    private func t(_ key: String,
                   _ vars: [String: String] = [:]) -> String {
        translate(key, vars)
    }
    /// Day-type state: 工作日 / 双休日 (user 2026-12-17
    /// replaced 节假日 with 双休日). Top segments show
    /// 工作日 / 双休日 (+ 切换方向 action); tapping
    /// 双休日 directly shows the weekend table. The
    /// 日期类型 card menu shares the same state.
    enum DayType: CaseIterable {
        case weekday, weekend, holiday
        var titleKey: String {
            switch self {
            case .weekday: return "tt.weekday"
            case .weekend: return "tt.weekend"
            case .holiday: return "tt.holiday"
            }
        }
    }

    /// 26D19: 节日 button only where a holiday table is
    /// published (22号线); other lines keep two buttons.
    private var hasHolidayTable: Bool {
        directions.contains {
            engine.fullHasHolidayTable(station: station,
                                       line: lineKey, dir: $0)
        }
    }

    /// Today's service-day type for this line: statutory
    /// holiday -> 节日 (22号线), 调休 makeup -> 工作日.
    private var todayDayType: DayType {
        if hasHolidayTable,
           engine.fullIsHoliday(now: now, line: lineKey) {
            return .holiday
        }
        return engine.fullIsWeekend(now: now, line: lineKey)
            ? .weekend : .weekday
    }

    /// Day-type picker; nil = follow today's service day.
    @State private var pickedDayType: DayType?
    /// Direction switch; nil = the direction pushed from.
    @State private var pickedDir: String?
    @State private var showAdjust = false
    @State private var adjustMin: Double =
        Double(DepartureAdjust.minutes)

    private var dir: String { pickedDir ?? dirName }

    /// Picking only applies to the direction and
    /// service-day set the route leg actually rides;
    /// switching direction / day type to browse another
    /// table never re-times the trip.
    private func pickEnabled(dayType: DayType) -> Bool {
        guard onPickSvcMin != nil, dir == dirName else {
            return false
        }
        if pickHoliday == true { return dayType == .holiday }
        if dayType == .holiday { return pickHoliday == nil && pickWeekend == nil }
        return pickWeekend == nil
            || pickWeekend == (dayType == .weekend)
    }

    /// Day type a rendered table belongs to.
    private func viewedDayType(table: TransferEngine.FullDayTable,
                               weekend: Bool) -> DayType {
        table.holiday ? .holiday : (weekend ? .weekend : .weekday)
    }

    /// Actual directions of this line at this station.
    /// Directions without a full-day table are included
    /// too (19号线 / 大兴机场线 etc. have none at all):
    /// switching to one shows its real first/last and
    /// labelled estimates instead of a minute grid.
    private var directions: [String] {
        var out: [String] = []
        for d in engine.dirsFor(station: station, line: lineKey) {
            if !out.contains(d.dir) { out.append(d.dir) }
        }
        if out.isEmpty { out = [dirName] }
        return out
    }

    /// Whether the selected direction has a full-day
    /// table in either day set.
    private var dirHasFullTable: Bool {
        engine.fullDayTable(station: station, line: lineKey,
                            dir: dir, weekend: false) != nil
            || engine.fullDayTable(station: station, line: lineKey,
                                   dir: dir, weekend: true) != nil
    }

    /// The selected direction's first/last entry, with
    /// the Fri/Sat extended last applied where one
    /// exists (same effectiveDir as the detail rows).
    private var dirEntry: TimetableDir? {
        engine.dirsFor(station: station, line: lineKey)
            .first { $0.dir == dir }
            .map { engine.effectiveDir($0, line: lineKey,
                                       station: station, now: now) }
    }

    /// Next actual direction the switch card leads to
    /// (cycles when a line has more than two).
    private var nextDirection: String? {
        let dirs = directions
        guard dirs.count > 1 else { return nil }
        if let i = dirs.firstIndex(of: dir) {
            return dirs[(i + 1) % dirs.count]
        }
        return dirs.first { $0 != dir }
    }

    var body: some View {
        let dayType = pickedDayType ?? todayDayType
        let weekend = dayType == .weekend
        let table = engine.fullDayTable(station: station,
                                        line: lineKey,
                                        dir: dir,
                                        weekend: weekend,
                                        holiday: dayType == .holiday)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                // Departure-time + reference-only note
                // (user 2026-12-19), in the scroll flow
                // under the header — never over the grid.
                Text(t("tt.departureNote"))
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity,
                           alignment: .leading)
                if engine.timetableHiddenReason(
                    station: station, lineKey: lineKey) == nil {
                    dayTypeControl(dayType: dayType)
                }
                if pickEnabled(dayType: dayType),
                   engine.timetableHiddenReason(
                    station: station, lineKey: lineKey) == nil {
                    Text(t("trd.pickTrainHint"))
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity,
                               alignment: .leading)
                }
                if let hidden = engine.timetableHiddenReason(
                    station: station, lineKey: lineKey) {
                    // Closed / deferred station: no minute
                    // grid, no first/last summary, no next
                    // train — red bilingual prompt only
                    // (poster minutes stay in the data).
                    Text(t(hidden.labelKey))
                        .font(.headline)
                        .foregroundColor(.red)
                        .frame(maxWidth: .infinity,
                               alignment: .leading)
                        .padding(16)
                        .background(colorScheme == .dark ? Color(uiColor: .secondarySystemGroupedBackground) : Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous)) // B85 timetable white card
                } else if let table = table {
                    summaryCard(table: table, weekend: weekend)
                    // Next-train bar: below the summary, above the
                    // grid (user 2026-12-17), in the scroll
                    // flow — no longer pinned over the grid.
                    topControls(table: table, weekend: weekend, dayType: dayType)
                    // Pick-a-train reason line directly
                    // above the grid (C44): why some
                    // minutes are grey, with the earliest
                    // catchable time when the route leg
                    // provides one (pickReadySvcMin).
                    if pickEnabled(dayType: dayType) {
                        Text(pickReadySvcMin.map {
                            t("trd.pickReadyAfter",
                              ["t": fmt($0 % 1440)])
                        } ?? t("trd.pickGreyReason"))
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity,
                                   alignment: .leading)
                    }
                    gridCard(table: table, weekend: weekend)
                    legend(table: table)
                    if table.estimated {
                        Text(t(engine.data.city == "sh"
                               || engine.data.city == "hk"
                               || engine.data.city == "mo"
                               ? "tt.estTableNote.public"
                               : "tt.estTableNote"))
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity,
                                   alignment: .leading)
                    }
                } else if dir == station {
                    // Terminus direction, no departures
                    // (user 2026-12-17): no empty
                    // first/last summary, no 暂无全天表
                    // note — just the terminus notice.
                    // Direction switch (top segments) stays.
                    Text(t("tt.atTerminus"))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .background(colorScheme == .dark ? Color(uiColor: .secondarySystemGroupedBackground) : Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous)) // B85 timetable white card
                } else if !dirHasFullTable {
                    // No full-day table for this direction
                    // at all (19号线 / 大兴机场线 / 西郊线 /
                    // 燕房线 / 亦庄T1, cities without a
                    // harvested table): real first/last +
                    // status summary, next trains as
                    // labelled estimates, and an explicit
                    // 暂无全天时刻表 note — no minute grid
                    // is invented.
                    fallbackSummaryCard()
                    fallbackNextCard()
                    Text(t("tt.noFullTable"))
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    // Selected day set has no table for
                    // this direction: 暂无数据.
                    Text(t("tt.nodata"))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .background(colorScheme == .dark ? Color(uiColor: .secondarySystemGroupedBackground) : Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous)) // B85 timetable white card
                }
            }
            // B91 Duo safe areas (user 2026-12-18):
            // content insets clear of the left edge
            // and the right sidebar/status strip.
            .padding(.leading, DuoLayout.isDuoWindow ? 20 : 16)
            // Trailing 16 (not 20) so the tiled exit
            // button's measured-axis shift lands it
            // on the sidebar axis, centred
            // in the right 84pt column like the other
            // tiled headers (user 2026-12-19 spec).
            .padding(.trailing, 16)
            .padding(.top, 8)
            // Normal scroll tail; unfolded-portrait
            // bottom-bar clearance is the root
            // viewport's (duoBottomBarViewport).
            .padding(.bottom, 16)
        }
        .padContentColumn(background: nil)
        // B86: grouped grey page so the pure-white timetable
        // cards read as white cards (B85 all-white page hid them).
        .background(colorScheme == .dark ? Color.black : Color(uiColor: .systemGroupedBackground))
        .navigationTitle(t("tt.timetable"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                ExportDownloadMenu(
                    fileBaseName: "时刻表-\(station)-\(dir)") {
                    timetableExportView(dayType: dayType)
                }
            }
        }
        // No top-right calendar button (user 2026-12-17).
        // Top segments: 工作日 / 双休日 (day-type state)
        // + 切换方向 (action, user 2026-12-17); the
        // No direction/date-type card row below
        // (removed user 2026-12-17).
    }

    /// Downloadable timetable (PDF/图片， user 2026-12-19):
    /// departure-time basis + reference-only note on the sheet.
    @ViewBuilder private func timetableExportView(dayType: DayType) -> some View {
        let table = engine.fullDayTable(station: station,
                                        line: lineKey,
                                        dir: dir,
                                        weekend: dayType == .weekend,
                                        holiday: dayType == .holiday)
        VStack(alignment: .leading, spacing: 10) {
            Text("\(engine.stNameStr(station)) · \(engine.lineNameByKey(lineKey)) · 开往\(dir)")
                .font(.title2.bold())
            Text((dayType == .holiday ? "节日"
                  : (dayType == .weekend ? "双休日" : "工作日"))
                 + (table?.estimated == true ? " · 预估" : ""))
                .font(.subheadline).foregroundColor(.secondary)
            Text(t("tt.departureNote"))
                .font(.footnote).foregroundColor(.secondary)
            if let table {
                ForEach(table.byHour, id: \.hour) { row in
                    HStack(alignment: .top, spacing: 12) {
                        Text(String(format: "%02d时", row.hour))
                            .font(.headline).frame(width: 56, alignment: .leading)
                        Text(row.minutes.map {
                            String(format: "%02d", $0)
                        }.joined(separator: "  "))
                            .font(.body)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            } else {
                Text(t("tt.nodata"))
            }
            Text("轻地铁 Subway Lite · 发车时间 · 时刻表仅供参考，误差约1分钟")
                .font(.caption).foregroundColor(.secondary)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 8) {
                Text(engine.stNameStr(station))
                    .font(.system(size: 34, weight: .bold))
                    .lineLimit(2)
                if tiledPane {
                    // Exit button (user 2026-12-18 「补齐
                    // 所有的退出按钮」): pushed inside a
                    // tiled right pane (station detail /
                    // route detail 其他班次）, the pane
                    // has no visible navigation bar, so
                    // there was no back button here.
                    // Native-glass xmark at the header's
                    // right pops back to the page under
                    // it. Push layout keeps the system
                    // back button, no extra button.
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                            .frame(width: 30, height: 30)
                    }
                    .modifier(NativeGlassCircleButtonStyle())
                    .foregroundColor(.primary)
                    .frame(width: DuoLayout.toolButtonSize,
                           height: DuoLayout.toolButtonSize)
                    .offset(x: DuoLayout.tiledExitTrailingShift)
                    .accessibilityLabel(t("search.cancel"))
                }
            }
            .padding(.top, tiledPane
                ? DuoLayout.tiledHeaderTopInset : 0)
            Text("\(engine.lineName(engine.lineNameByKey(lineKey), lineKey)) · \(t("tt.toDirection", ["d": engine.dirStationStr(dir, lineKey: lineKey, station: station)]))")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Top segments (工作日 / 双休日 / 切换方向,
    // user 2026-12-17). Tapping 双休日 directly shows
    // the weekend table. 切换方向 is an action: tap
    // cycles to the next actual direction; with a
    // single direction it is disabled/greyed. The
    // three buttons do not slide (user 2026-12-17
    // 「三按钮不滑动」): no sliding thumb, no drag
    // across them — tap only, the selected button
    // simply takes the blue tint where it sits.

    /// Three separate buttons — 工作日 / 双休日 / 切换方向
    /// (user 2026-12-17 「三个按钮」「三按钮不滑动」):
    /// each its own single-layer native-glass capsule,
    /// the selected one blue-tinted glass in place, no
    /// shared track, no sliding thumb, no drag gesture,
    /// no hand-built backing/border/shadow. Glass off
    /// or below iOS 26: unselected fall back to
    /// material, selected to solid blue.
    private func dayTypeControl(dayType: DayType) -> some View {
        HStack(spacing: 8) {
            dayTypeSegment(type: .weekday,
                           selected: dayType == .weekday)
            dayTypeSegment(type: .weekend,
                           selected: dayType == .weekend)
            if hasHolidayTable {
                dayTypeSegment(type: .holiday,
                               selected: dayType == .holiday)
            }
            switchDirectionSegment()
            adjustSegment()
        }
        .frame(height: 50)
        .sheet(isPresented: $showAdjust) {
            adjustSheet
        }
    }

    private func performSwitchDirection() {
        guard let next = nextDirection else { return }
        pickedDir = next
    }

    // Pure-transparent segments (user 2026-12-19): system
    // clear Liquid Glass, no white/blue solid fill;
    // selection reads from semibold blue text + blue
    // stroke only. Glass off / below iOS 26 stays clear
    // with the same stroke distinction.
    private func segmentLabel(_ title: String,
                              selected: Bool) -> some View {
        Text(title)
            .font(.body.weight(selected ? .semibold : .regular))
            .foregroundColor(selected ? .blue : .primary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity)
            .frame(height: 42)
            .background {
                Capsule()
                    .fill(Color.clear)
                    .modifier(ClearSegmentGlass())
            }
            .contentShape(Capsule())
    }

    private func adjustSegment() -> some View {
        Button {
            adjustMin = Double(DepartureAdjust.minutes)
            showAdjust = true
        } label: {
            segmentLabel(t("tt.adjust"),
                         selected: DepartureAdjust.minutes != 0)
        }
        .buttonStyle(.plain)
    }

    private var adjustSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {
                Text(t("tt.adjustNote"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                HStack {
                    Text("-3")
                    // Stepless feel, detent snap (user
                    // 2026-12-19 无极调节观感，档位吸附）:
                    // drags continuously, snaps to the
                    // nearest minute档 on release.
                    Slider(value: $adjustMin, in: -3...3) { editing in
                        if !editing {
                            withAnimation(.snappy) {
                                adjustMin = adjustMin.rounded()
                            }
                            DepartureAdjust.set(Int(adjustMin.rounded()))
                        }
                    }
                    Text("+3")
                }
                Text(t("tt.adjustValue",
                       ["n": (adjustMin > 0 ? "+" : "")
                             + String(Int(adjustMin.rounded()))]))
                    .font(.title3.weight(.semibold).monospacedDigit())
                    .frame(maxWidth: .infinity, alignment: .center)
                Button(t("tt.adjustReset")) {
                    adjustMin = 0
                    DepartureAdjust.set(0)
                }
                .frame(maxWidth: .infinity, alignment: .center)
                Spacer()
            }
            .padding(20)
            .navigationTitle(t("tt.adjustTitle"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium])
    }

    /// B63 AP-3: one label key for the day-type bucket,
    /// shared by the segments, the status pill and the
    /// next-train bar. `weekend` is the bucket selector
    /// (true = `e` table): AP reads 周五 / 周一至周四·
    /// 双休日 (B62 poster day types), other lines
    /// 工作日 / 双休日.
    private func dayTypeLabelKey(weekend: Bool) -> String {
        if engine.data.city == "bj" && lineKey == "AP" {
            return weekend ? "tt.nonFriday" : "tt.friday"
        }
        return weekend ? "tt.weekend" : "tt.weekday"
    }

    private func dayTypeLabelKey(dayType: DayType) -> String {
        dayType == .holiday ? "tt.holiday"
            : dayTypeLabelKey(weekend: dayType == .weekend)
    }

    private func dayTypeSegment(type: DayType,
                                selected: Bool) -> some View {
        Button {
            pickedDayType = type
        } label: {
            segmentLabel(t(dayTypeLabelKey(dayType: type)),
                         selected: selected)
        }
        .buttonStyle(.plain)
    }

    /// Action segment: cycles direction, never selected.
    /// Disabled (greyed) when this station/line has only
    /// one actual direction with a table.
    private func switchDirectionSegment() -> some View {
        let next = nextDirection
        return Button {
            performSwitchDirection()
        } label: {
            segmentLabel(t("tt.switchDirAction"),
                         selected: false)
                .opacity(next == nil ? 0.35 : 1)
        }
        .buttonStyle(.plain)
        .disabled(next == nil)
    }

    // MARK: Summary (first / last / status)

    /// Selected table's actual departures in service-day
    /// order (clock minutes; after-midnight last).
    private func departures(_ table: TransferEngine.FullDayTable) -> [Int] {
        table.byHour.flatMap { row in row.minutes.map { row.hour * 60 + $0 } }
    }

    private func fmt(_ clockMin: Int) -> String {
        String(format: "%02d:%02d", clockMin / 60, clockMin % 60)
    }

    /// Now in service-day minutes (04:00 rule, as the engine).
    private var nowSvc: Double {
        let cal = Calendar.current
        let h = cal.component(.hour, from: now)
        let m = Double(h * 60 + cal.component(.minute, from: now))
            + Double(cal.component(.second, from: now)) / 60
        return h < 4 ? m + 1440 : m
    }

    private func svc(_ clockMin: Int) -> Int {
        clockMin < 240 ? clockMin + 1440 : clockMin
    }

    private func summaryCard(table: TransferEngine.FullDayTable,
                             weekend: Bool) -> some View {
        let deps = departures(table)
        return HStack(alignment: .top, spacing: 0) {
            summaryCell(title: t("tt.firstTrain"),
                        value: deps.first.map(fmt) ?? "—")
            Divider().frame(height: 44)
            summaryCell(title: t("tt.lastTrain"),
                        value: deps.last.map(fmt) ?? "—")
            Divider().frame(height: 44)
            VStack(alignment: .leading, spacing: 6) {
                Text(t("tt.opStatus"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                statusPill(table: table, weekend: weekend)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 14)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 4)
        .background(colorScheme == .dark ? Color(uiColor: .secondarySystemGroupedBackground) : Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous)) // B85 timetable white card
    }

    private func summaryCell(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline)
                .foregroundColor(.secondary)
            Text(value)
                .font(.title2.weight(.bold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        // Tiled portrait pane (~292pt card): three
        // equal cells left the status pill ~80pt and
        // 正常运营 truncated to 正常… (run #21).
        // Cap the first/last cells at 88pt there
        // (time needs ~76pt incl. leading padding)
        // so the status cell takes the remainder.
        // Wider cards keep equal thirds.
        .padding(.leading, 14)
        .frame(maxWidth: DuoLayout.isUnfoldedPortrait
               ? 88 : .infinity, alignment: .leading)
    }

    /// Status from the selected table at `now`, claimed
    /// only when the selected set is today's service-day
    /// type; otherwise the pill just names the set viewed.
    private func statusInfo(table: TransferEngine.FullDayTable,
                            weekend: Bool) -> (label: String, running: Bool, ended: Bool) {
        let viewed = viewedDayType(table: table, weekend: weekend)
        let isToday = viewed == todayDayType
        let deps = departures(table).map(svc)
        if !isToday {
            return (t(dayTypeLabelKey(dayType: viewed)), false, false)
        }
        guard let first = deps.first, let last = deps.last else {
            return (t("tt.nodata"), false, false)
        }
        if nowSvc < Double(first) {
            return (t("tr.op.notyet", ["t": fmt(first % 1440)]), false, false)
        }
        if nowSvc > Double(last) {
            return (t("tt.ended"), false, true)
        }
        if Double(last) - nowSvc <= 30 {
            return (t("tr.op.last"), true, false)
        }
        return (t("tt.normalRunning"), true, false)
    }

    private func statusPill(table: TransferEngine.FullDayTable,
                            weekend: Bool) -> some View {
        let info = statusInfo(table: table, weekend: weekend)
        let label = info.label
        let color: Color = info.running ? .green
            : (info.ended ? .red : .secondary)
        // Footnote + tighter padding so 正常运营
        // fits the narrow tiled-portrait status
        // cell whole (run #21 正常… truncation);
        // see summaryCell's cell-width cap.
        return HStack(spacing: 5) {
            Circle()
                .fill(Color.white)
                .frame(width: 7, height: 7)
            Text(label)
                .font(.footnote.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .foregroundColor(.white)
        .padding(.horizontal, 8)
        .frame(height: 30)
        .modifier(OpStatusGlass(tint: color))
    }

    // MARK: No-full-table fallback (first/last + estimates)

    /// Summary card from the direction's real first/last
    /// entry (same layout as the table summary): first,
    /// last (interval last noted when later), status
    /// pill from the engine's operating status. A
    /// terminus direction with no departures shows —.
    @ViewBuilder
    private func fallbackSummaryCard() -> some View {
        if let d = dirEntry {
            let status = engine.opStatus(station: station,
                                         line: lineKey,
                                         dir: d, now: now)
            HStack(alignment: .top, spacing: 0) {
                summaryCell(title: t("tt.firstTrain"),
                            value: d.first ?? "—")
                Divider().frame(height: 44)
                summaryCell(title: t("tt.lastTrain"),
                            value: d.last ?? "—")
                Divider().frame(height: 44)
                VStack(alignment: .leading, spacing: 6) {
                    Text(t("tt.opStatus"))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    if !status.label.isEmpty {
                        let running = status.running == true
                        let ended = !running
                            && status.label == t("tr.op.over")
                        let color: Color = running ? .green
                            : (ended ? .red : .secondary)
                        HStack(spacing: 5) {
                            Circle()
                                .fill(Color.white)
                                .frame(width: 7, height: 7)
                            Text(ended ? t("tt.ended")
                                       : status.label)
                                .font(.footnote.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .frame(height: 30)
                        .modifier(OpStatusGlass(tint: color))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 14)
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 4)
            .background(colorScheme == .dark ? Color(uiColor: .secondarySystemGroupedBackground) : Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous)) // B85 timetable white card
            if let shortLast = d.shortLast, let shortDir = d.shortDir {
                Text("\(t("tt.shortRouteTerminus", ["s": engine.dirStationStr(shortDir)])) \(shortLast)")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if d.estimated {
                Text("（\(t("tt.est"))）")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// Next trains for a no-full-table direction: the
    /// engine's grid estimate, every estimated time
    /// labelled 预估 (same nextText wording as the
    /// station-detail direction rows), plus the
    /// estimate disclaimer. Terminus / no-data
    /// directions show nothing here.
    @ViewBuilder
    private func fallbackNextCard() -> some View {
        if let d = dirEntry,
           let nt = engine.nextTrains(station: station,
                                      line: lineKey,
                                      dir: d, now: now) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Circle().fill(Color.blue)
                        .frame(width: 10, height: 10)
                    Text(fallbackNextText(nt))
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                Text(t(lineKey == "T1"
                       ? "tt.yizhuangT1Note" : "tt.nextNote"))
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(colorScheme == .dark ? Color(uiColor: .secondarySystemGroupedBackground) : Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous)) // B85 timetable white card
        }
    }

    /// Same wording as StationsDirRow.nextText (kept
    /// local: that one is private to the row).
    private func fallbackNextText(
        _ nt: TransferEngine.NextTrainsResult) -> String {
        switch nt.kind {
        case .before:
            return "\(t("tt.first")) \(nt.first) · \(t("tt.nextInFirst", ["n": String(nt.mins)]))"
        case .over:
            return "\(t("tr.op.over")) · \(t("tt.last")) \(nt.last)"
        case .run:
            let parts = nt.items.map { it -> String in
                var s = it.time
                if it.est { s += "（\(t("tt.est"))）" }
                if it.express {
                    s += "（\(t("tt.express"))）"
                }
                if it.short {
                    if let term = it.terminus {
                        if term == "始发空车" {
                            s += "（\(t("tt.emptyOriginShort"))）"
                        } else {
                            s += "（\(t("tt.shortRouteTerminus", ["s": engine.dirStationStr(term)]))）"
                        }
                    } else {
                        s += "（\(t("tt.shortRoute"))）"
                    }
                }
                if it.last { s += "（\(t("tr.op.last"))）" }
                s += " · " + (it.mins == 0
                              ? t("tt.soon")
                              : t("tt.nextIn",
                                        ["n": String(it.mins)]))
                return s
            }
            return t("tt.next") + " "
                + parts.joined(separator: "，")
        }
    }

    // MARK: Hour grid

    private func gridCard(table: TransferEngine.FullDayTable,
                          weekend: Bool) -> some View {
        let tints = ShortRoutePalette.tints(legend: table.legend,
                                            dark: colorScheme == .dark)
        let next = nextDeparture(table: table, weekend: weekend)
        return VStack(spacing: 0) {
            ForEach(Array(table.byHour.enumerated()), id: \.offset) { idx, row in
                if idx > 0 { Divider().padding(.leading, 58) }
                fullHourRow(row: row, table: table, tints: tints,
                            nextClockMin: next?.clockMin,
                            weekend: weekend)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(colorScheme == .dark ? Color(uiColor: .secondarySystemGroupedBackground) : Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous)) // B85 timetable white card
    }

    private func fullHourRow(row: (hour: Int, minutes: [Int]),
                             table: TransferEngine.FullDayTable,
                             tints: [String: String],
                             nextClockMin: Int?,
                             weekend: Bool) -> some View {
        HStack(alignment: .top, spacing: 10) {
            // Hour column in the line's own colour
            // (user 2026-12-17: 契合线路标识色).
            Text(String(format: "%02d", row.hour))
                .font(.title3.weight(.semibold).monospacedDigit())
                // Route-detail pick timetable (2026-12-27
                // user screenshot): hour in the normal text
                // colour — the 22 pink read as unloaded.
                // Station-page grid keeps the line colour.
                .foregroundColor(pickEnabled(dayType: viewedDayType(table: table, weekend: weekend))
                    ? .primary
                    : (engine.data.lines[lineKey]
                        .map { transferColor(fromHex: $0.color) }
                        ?? .primary))
                .frame(width: 34, alignment: .leading)
                .padding(.top, 4)
            // B88 (user 2026-12-18 21时圈图): vertical
            // divider spans the full hour-row height, not
            // a fixed 30pt stub beside the hour label.
            Divider().frame(maxHeight: .infinity)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 34), spacing: 6)],
                      alignment: .leading, spacing: 6) {
                ForEach(row.minutes, id: \.self) { m in
                    fullMinuteChip(hour: row.hour, minute: m,
                                   table: table, tints: tints,
                                   isNext: nextClockMin == row.hour * 60 + m,
                                   weekend: weekend)
                }
            }
            .padding(.vertical, 4)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 6)
    }

    @ViewBuilder
    private func fullMinuteChip(hour: Int, minute: Int,
                                table: TransferEngine.FullDayTable,
                                tints: [String: String],
                                isNext: Bool,
                                weekend: Bool) -> some View {
        let key = hour * 60 + minute
        // Pick-a-train unusable minute (C44, user
        // 2026-12-21 10:33 分钟发淡): only the circle /
        // fill fades — the digits stay readable at
        // .secondary or stronger. (Was whole-chip
        // .opacity(0.35), which washed the digits out
        // on the light card.) Usable and current-pick
        // minutes are unchanged; ordinary (non-pick)
        // entry never dims.
        let pickSvcMin = svc(key)
        let pickUsable = (pickUsableSvcMins?.contains(pickSvcMin)
                          ?? true)
            && (pickReadySvcMin == nil
                || pickSvcMin >= pickReadySvcMin!)
        let dimmed = pickEnabled(dayType: viewedDayType(table: table, weekend: weekend))
            && !pickUsable && pickCurrentSvcMin != pickSvcMin
        // 2026-12-27 user screenshot (route-detail 22
        // timetable): dimmed short-route circles read as
        // unloaded — grey digits on a whisper of green.
        // Keep digits at full primary and the tint clearly
        // visible; unusable minutes stay distinguishable
        // by the lighter fill + disabled tap, legend kept.
        let digitColor: Color = .primary
        let fillOpacity: Double = dimmed ? 0.7 : 1
        // Short-route tinted-glass circles unchanged
        // (user 2026-12-17): same palette, alpha and
        // digit-colour rule as before the relayout.
        let circled = Text(String(format: "%02d", minute))
            .font(.subheadline.weight(.bold).monospacedDigit())
            .frame(width: 30, height: 26)
        // B96: temporary-dwell minute （预计停靠时间） —
        // square Liquid Glass in the legend colour instead
        // of the dashed box; legend text kept.
        let dwellHex = table.dwell[key].flatMap { text in
            table.dwellLegend.first(where: { $0.terminus == text })?.color
        }
        let chip = Group {
        if let dwellHex {
            circled
                .foregroundColor(digitColor)
                .background(TintedGlassSquare(
                    color: StationsDirRow.hexColor(dwellHex))
                    .opacity(fillOpacity))
        } else if let pattern = table.express[key] {
            // B99 (user 2026-12-18 不是交路/通过不停也用
            // 方形玻璃): express / through-nonstop minutes
            // are square Liquid Glass like dwell, not a
            // hollow circle. Legend swatch matches below.
            let hex = table.expressLegend
                .first(where: { $0.terminus == pattern })?.color
                ?? "#DB3029"
            circled
                .foregroundColor(digitColor)
                .background(TintedGlassSquare(
                    color: StationsDirRow.hexColor(hex))
                    .opacity(fillOpacity))
        } else if let origin = table.origin[key],
                  table.terminus[key] == nil {
            // Origin mark （始发空车 / 列车始发站为… / 始发站
            // table pair with full terminus): hollow ring in
            // the poster's legend colour, as printed. Pair
            // marks that also carry an interval terminus keep
            // the filled terminus circle below.
            let hex = table.originLegend
                .first(where: { $0.terminus == origin })?.color
                ?? "#888888"
            circled
                .foregroundColor(digitColor)
                .background(TintedGlassCircle(
                    color: StationsDirRow.hexColor(hex),
                    hollow: true)
                    .opacity(fillOpacity))
        } else if let term = table.terminus[key], term == "始发空车",
           let lg = table.legend.first(where: { $0.terminus == term }) {
            circled
                .foregroundColor(digitColor)
                .background(TintedGlassCircle(color: StationsDirRow.hexColor(lg.color),
                                              hollow: true)
                    .opacity(fillOpacity))
        } else if let term = table.terminus[key] {
            // Known terminus always gets a palette colour,
            // even if a data file's legend omitted it —
            // never the grey fallback (2026-12-17).
            let paletteHex = tints[term]
                ?? ShortRoutePalette.palette(dark: colorScheme == .dark)[
                    (ShortRoutePalette.baseSlot(for: term) * 11) % 30]
            let hex = ShortRoutePalette.adjusted(
                paletteHex, dark: colorScheme == .dark)
            circled
                .foregroundColor(dimmed ? .primary
                    : StationsDirRow.glassTextColor(
                        hex, dark: colorScheme == .dark,
                        glassEnabled: true))
                .background(TintedGlassCircle(color: StationsDirRow.hexColor(hex))
                    .opacity(fillOpacity))
        } else if table.short.contains(key) {
            circled
                .foregroundColor(digitColor)
                .background(TintedGlassCircle(color: Color(uiColor: .systemGray))
                    .opacity(fillOpacity))
        } else if isNext {
            // Next departure highlighted as in the mock;
            // circled minutes above keep their circle.
            Text(String(format: "%02d", minute))
                .font(.subheadline.weight(.bold).monospacedDigit())
                .foregroundColor(dimmed ? .primary : .white)
                .frame(width: 34, height: 26)
                .background(Color.blue.opacity(fillOpacity), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        } else {
            Text(String(format: "%02d", minute))
                .font(.subheadline.monospacedDigit())
                .foregroundColor(digitColor)
                .frame(width: 30, height: 26)
        }
        }
        // B99 (user 2026-12-18 当列车到达染色玻璃分钟
        // 时加蓝色框，贴合形状）: the next-departure
        // tinted minute gets a blue frame matching its
        // glass shape — round frame on circles, square
        // frame on dwell/express squares. Plain minutes
        // keep the blue fill above.
        .overlay {
            if isNext {
                if dwellHex != nil || table.express[key] != nil {
                    RoundedRectangle(cornerRadius: 5,
                                     style: .continuous)
                        .strokeBorder(Color.blue, lineWidth: 2)
                        .frame(width: 30, height: 26)
                        .opacity(fillOpacity)
                } else if table.origin[key] != nil
                            || table.terminus[key] != nil
                            || table.short.contains(key) {
                    Circle()
                        .strokeBorder(Color.blue, lineWidth: 2)
                        .frame(width: 30, height: 26)
                        .opacity(fillOpacity)
                }
            }
        }
        // C95 (2026-12-27 user screenshot): tinted-glass
        // minutes （区间车绿圈 etc.) could not be tapped in
        // pick-a-train mode — pickUsable disabled every
        // short-route train that does not reach the alighting
        // station, while ordinary minutes stayed tappable.
        // Glass chips are now tappable exactly like ordinary
        // minutes (picking one re-times the trip to that
        // train; the anchored engine re-checks coverage);
        // the dimmed fill still marks trains that do not
        // reach the alighting station. The glass layer also
        // stops intercepting hits so the tap always lands
        // on the button.
        let isGlassChip = dwellHex != nil
            || table.express[key] != nil
            || table.origin[key] != nil
            || table.terminus[key] != nil
            || table.short.contains(key)
        if pickEnabled(dayType: viewedDayType(table: table, weekend: weekend)), let onPick = onPickSvcMin {
            Button {
                onPick(pickSvcMin)
                dismiss()
            } label: {
                chip
                    .frame(minWidth: 34, minHeight: 30)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!pickUsable && !isGlassChip)
            .overlay {
                if pickCurrentSvcMin == pickSvcMin {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color.accentColor, lineWidth: 2)
                        .frame(width: 34, height: 30)
                }
            }
            .accessibilityLabel(fmt(key))
        } else {
            chip
        }
    }

    @ViewBuilder
    private func legend(table: TransferEngine.FullDayTable) -> some View {
        if !table.legend.isEmpty || !table.expressLegend.isEmpty
            || !table.originLegend.isEmpty || !table.dwellLegend.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                ForEach(table.legend, id: \.terminus) { lg in
                    HStack(spacing: 5) {
                        if lg.terminus == "始发空车" {
                            TintedGlassCircle(color: StationsDirRow.hexColor(lg.color),
                                              hollow: true)
                                .frame(width: 11, height: 11)
                            Text(t("tt.emptyOrigin"))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        } else {
                            TintedGlassCircle(color: StationsDirRow.hexColor(
                                ShortRoutePalette.adjusted(
                                    ShortRoutePalette.tints(legend: table.legend, dark: colorScheme == .dark)[lg.terminus] ?? lg.color,
                                    dark: colorScheme == .dark)))
                                .frame(width: 11, height: 11)
                            Text(t("tt.shortTerminus",
                                         ["s": engine.stNameStr(lg.terminus)]))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                ForEach(table.originLegend, id: \.terminus) { lg in
                    HStack(spacing: 5) {
                        TintedGlassCircle(
                            color: StationsDirRow.hexColor(lg.color),
                            hollow: true)
                            .frame(width: 11, height: 11)
                        Text(t("tt.officialMark", ["s": lg.terminus]))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
                ForEach(table.expressLegend, id: \.terminus) { lg in
                    HStack(spacing: 5) {
                        // B99: 通过不停 legend square glass,
                        // matching its minutes.
                        TintedGlassSquare(
                            color: StationsDirRow.hexColor(lg.color),
                            cornerRadius: 2.5)
                            .frame(width: 12, height: 12)
                        Text(t("tt.officialMark", ["s": lg.terminus]))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
                ForEach(table.dwellLegend, id: \.terminus) { lg in
                    HStack(spacing: 5) {
                        TintedGlassSquare(
                            color: StationsDirRow.hexColor(lg.color),
                            cornerRadius: 2.5)
                            .frame(width: 12, height: 12)
                        Text(t("tt.officialMark", ["s": lg.terminus]))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else if !table.short.isEmpty {
            Text(t("tt.shortNote"))
                .font(.caption2)
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: Next train bar (below summary)

    /// Next actual departure in the selected direction,
    /// only for today's service-day set. Before the first
    /// train it is the first train; after the last, nil
    /// (the bar then says the last train has passed).
    private func nextDeparture(table: TransferEngine.FullDayTable,
                               weekend: Bool)
        -> (clockMin: Int, mins: Int)? {
        guard viewedDayType(table: table, weekend: weekend)
                == todayDayType else { return nil }
        for clock in departures(table) where Double(svc(clock)) >= nowSvc {
            return (clock, max(0, Int((Double(svc(clock)) - nowSvc).rounded(.up))))
        }
        return nil
    }

    /// Next-train bar only. The direction-switch /
    /// date-type card row was removed (user 2026-12-17):
    /// the top three segments already cover both.
    private func topControls(table: TransferEngine.FullDayTable?,
                           weekend: Bool,
                           dayType: DayType) -> some View {
        Group {
            if let table = table {
                nextBar(table: table, weekend: weekend)
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func nextBar(table: TransferEngine.FullDayTable,
                         weekend: Bool) -> some View {
        let viewed = viewedDayType(table: table, weekend: weekend)
        let isToday = viewed == todayDayType
        HStack(alignment: .center, spacing: 10) {
            Circle().fill(Color.blue).frame(width: 14, height: 14)
            if let next = nextDeparture(table: table, weekend: weekend) {
                Text(nextBarText(table: table, next: next))
                    .font(.title3.weight(.semibold))
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if isToday {
                Text(t("tr.op.over"))
                    .font(.title3.weight(.semibold))
                    .foregroundColor(.secondary)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text(t(dayTypeLabelKey(dayType: viewed)))
                    .font(.title3.weight(.semibold))
                    .foregroundColor(.secondary)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .frame(minHeight: 68)
        .background(colorScheme == .dark ? Color(uiColor: .secondarySystemGroupedBackground) : Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous)) // B85 timetable white card
    }

    /// Next-train bar wording: with the train's current
    /// station inferred from the full-timetable chain when
    /// possible (user 2026-12-17 「目前已到达YY站」, 约
    /// kept), otherwise the 下一班发车 sentence. 以{d}为终点
    /// names the train's actual terminus (short-route
    /// terminus when this departure is one); loop
    /// next-station naming takes the .loop direction
    /// variant (nextTrainWording).
    private func nextBarText(table: TransferEngine.FullDayTable,
                             next: (clockMin: Int, mins: Int)) -> String {
        let isShort = table.short.contains(next.clockMin)
        let term = table.terminus[next.clockMin]
        let suffixKey = term == "始发空车" ? "tt.emptyOriginShort"
                                           : "tt.shortRoute"
        var suffix = isShort ? "（\(t(suffixKey))）" : ""
        if DepartureAdjust.minutes != 0 {
            let v = DepartureAdjust.minutes
            suffix += "（\(t("tt.adjusted", ["n": (v > 0 ? "+" : "") + String(v)]))）"
        }
        func wording(_ base: String) -> (key: String, d: String) {
            engine.nextTrainWording(base: base, direction: dir,
                                    lineKey: lineKey, station: station,
                                    shortTerminus: isShort ? term : nil,
                                    isShort: isShort)
        }
        // Departure wording (user 2026-12-19): the table
        // minute is the departure minute, so the countdown
        // runs to departure as-is and 即将发车 is said in
        // the departure minute itself.
        let arriveMins = max(0, next.mins + DepartureAdjust.minutes)
        if arriveMins == 0 {
            let x = wording(table.estimated
                            ? "trip.nextTrainSoon"
                            : "trip.nextTrainSoonReal")
            return t(x.key, ["d": x.d]) + suffix
        }
        if let cur = engine.fullTrainCurrentStation(
            station: station, line: lineKey, dir: dir,
            depSvcMin: svc(next.clockMin), now: now) {
            let x = wording("tt.nextTrainBarAt")
            return t(x.key,
                     ["n": String(arriveMins),
                      "d": x.d,
                      "y": engine.arrivedStationStr(cur)]) + suffix
        }
        let x = wording(table.estimated
                        ? "trip.nextTrain" : "tt.nextTrainBar")
        return t(x.key,
                 ["n": String(arriveMins),
                  "d": x.d]) + suffix
    }

}

// MARK: Shanghai short-turn direction row (shortDirs)
//
// Same first-line style as StationsDirRow (semibold
// direction + secondary times), with the 区间车 / 定点班车
// marker; Fri/Sat extended lasts carry their day note. No
// next-train estimate — the data is first/last only.

struct StationsShortDirRow: View {
    let engine: TransferEngine
    let row: TransferEngine.ShShortDirRow

    var body: some View {
        HStack(spacing: 8) {
            Text(engine.t("tt.to", ["d": engine.dirStationStr(row.displayTerminus)]))
                .font(.subheadline.weight(.semibold))
            Text("（\(engine.t(row.isFixed ? "tt.extraTrains" : "tt.shortRoute"))）")
                .font(.subheadline)
                .foregroundColor(.secondary)
            if !timeText.isEmpty {
                Text(timeText)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
    }

    private var timeText: String {
        var parts: [String] = []
        if let f = row.first { parts.append("\(engine.t("tt.first")) \(f)") }
        if let l = row.last { parts.append("\(engine.t("tt.last")) \(l)") }
        if let le = row.lastExt {
            parts.append("\(engine.t("tt.last")) \(le)（\(engine.t("tt.friSat"))）")
        }
        if !row.deps.isEmpty { parts.append(row.deps.joined(separator: "、")) }
        return parts.joined(separator: "  ")
    }
}

// MARK: Shanghai official headway table (sh-headway.json lines)
//
// The station's own segment periods, shown verbatim and
// labelled 官网发车间隔 — official headways, never dressed
// up as a per-train timetable. Day-set picker like the
// Beijing full-day table's 工作日/双休日 switch.

struct ShHeadwaySection: View {
    let engine: TransferEngine
    let station: String
    let lineKey: String
    let now: Date
    /// Day-set picker; nil = follow today's service day.
    @State private var dayset: String?

    var body: some View {
        if let table = engine.shHeadwayTable(line: lineKey, station: station) {
            let picked = dayset ?? table.defaultDayset(now: now)
            DisclosureGroup {
                VStack(alignment: .leading, spacing: 6) {
                    if table.daysets.count > 1 {
                        Picker("", selection: Binding(
                            get: { picked },
                            set: { dayset = $0 })) {
                            ForEach(table.daysets, id: \.self) { ds in
                                Text(engine.t(daysetKey(ds))).tag(ds)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                    if table.multiSegment {
                        Text("\(engine.stNameStr(table.segmentFrom))—\(engine.stNameStr(table.segmentTo))")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    ForEach(Array((table.periods[picked] ?? []).enumerated()),
                            id: \.offset) { _, p in
                        Text(periodText(p))
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.top, 4)
            } label: {
                Text(engine.t("tt.headway"))
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(.accentColor)
            }
        }
    }

    private func daysetKey(_ ds: String) -> String {
        switch ds {
        case "fri": return "tt.friday"
        case "we": return "tt.weekend"
        case "ext": return "tt.extended"
        default: return "tt.weekday"
        }
    }

    private func fmt(_ serviceMin: Int) -> String {
        let v = ((serviceMin % 1440) + 1440) % 1440
        return String(format: "%02d:%02d", v / 60, v % 60)
    }

    private func periodText(_ p: ShHeadwayPeriod) -> String {
        let range = (p.from == 240 && p.to == 1680)
            ? engine.t("tt.allDay")
            : "\(fmt(p.from))–\(fmt(p.to))"
        // Directional headways where published: one entry per
        // direction of this line at this station (hwDir
        // override, else the period's base headway); a single
        // shared value collapses to one 每X分钟.
        let dirs = (engine.data.timetable[station]?[lineKey] ?? []).map { $0.dir }
        let perDir = dirs.map { p.hwDir[$0] ?? p.hw }
        if dirs.isEmpty || Set(perDir).count <= 1 {
            let hw = perDir.first ?? p.hw
            return "\(range) · \(engine.t("tt.headwayEvery", ["n": TransferEngine.jsNum(hw)]))"
        }
        let parts = zip(dirs, perDir).map { dir, hw in
            "\(engine.t("tt.to", ["d": engine.dirStationStr(dir, lineKey: lineKey, station: station)])) \(engine.t("tt.headwayEvery", ["n": TransferEngine.jsNum(hw)]))"
        }
        return "\(range) · " + parts.joined(separator: " · ")
    }
}

// MARK: Beijing peak-hour headways (user-supplied approx.
// values, 2027-01-01; display only, never fed into route
// waiting-time maths, and never labelled official).
// 18号线 / 亦庄T1 have no supplied value: no row, no
// invented figure. 12号线 is unopened: its row shows only
// on a live construction face, never the ordinary face.

struct BjPeakHeadwaySection: View {
    let engine: TransferEngine
    let lineKey: String

    /// lineKey -> (zh value, en value). 1号线 key "1" is
    /// the merged 1/八通 display line and 4号线 key "4"
    /// the merged 4/大兴 display line, matching the
    /// supplied combined entries.
    private static let values: [String: (String, String)] = [
        "1": ("1分58秒–2分钟", "1 min 58 s–2 min"),
        "2": ("2分钟", "2 min"),
        "3": ("3–5分钟", "3–5 min"),
        "4": ("1分43秒–3分钟", "1 min 43 s–3 min"),
        "5": ("2分钟", "2 min"),
        "6": ("1分45秒", "1 min 45 s"),
        "7": ("2分30秒–4分钟", "2 min 30 s–4 min"),
        "8": ("2分30秒–4分钟", "2 min 30 s–4 min"),
        "9": ("2分钟", "2 min"),
        "10": ("2分钟", "2 min"),
        "11": ("4–6分钟", "4–6 min"),
        "12": ("3–5分钟", "3–5 min"),
        "13": ("2分钟", "2 min"),
        "14": ("2分30秒–4分钟", "2 min 30 s–4 min"),
        "15": ("2分30秒–4分钟", "2 min 30 s–4 min"),
        "16": ("3–4分钟", "3–4 min"),
        "17": ("3–4分钟", "3–4 min"),
        "19": ("3–4分钟", "3–4 min"),
        "22": ("3分钟", "3 min"),
        "YZ": ("2分30秒–5分钟", "2 min 30 s–5 min"),
        "FS": ("2分30秒–5分钟", "2 min 30 s–5 min"),
        "CP": ("2分钟", "2 min"),
        "S1": ("5–8分钟", "5–8 min"),
        "YF": ("5–8分钟", "5–8 min"),
        "AP": ("8–10分钟", "8–10 min"),
        "DAX": ("8–10分钟", "8–10 min"),
        "XJ": ("5–10分钟", "5–10 min"),
    ]

    var body: some View {
        if engine.data.city == "bj",
           let pair = Self.values[lineKey],
           lineKey != "12"
            || BjPlanData.isActive(city: "bj")
            || ConstructionMap48.isSearchActive(city: "bj") {
            let value = engine.lang.usesLatinNames
                ? pair.1
                : (engine.lang == .zhHant
                    ? pair.0.replacingOccurrences(of: "钟", with: "鐘")
                    : pair.0)
            VStack(alignment: .leading, spacing: 4) {
                Text(engine.t("tt.bjPeak"))
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(.accentColor)
                Text(engine.t("tt.bjPeakLine", ["v": value]))
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(engine.t("tt.bjPeakNote"))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: Running diagram （运行图， user 2026-12-19)
//
// Time-space diagram in the national-rail style （途行
// 运行图）: horizontal time axis, vertical station axis,
// one slanted line per train chained from the official
// departure timetable, direction/terminus labels.
// Lines without a full-day table use the first/last +
// headway estimated table and are labelled 预估 —
// no invented trains beyond that estimate.
struct RunningDiagramView: View {
    let translate: (String, [String: String]) -> String
    let engine: TransferEngine
    let lineKey: String
    let lineName: String
    let colorHex: String
    /// 0 工作日 / 1 双休日 / 2 节日 (26D19, 22号线 only);
    /// nil follows today.
    @State private var pickedDay: Int? = nil
    @State private var scale: CGFloat = 1
    @State private var trainQuery: String = ""

    private func t(_ k: String) -> String { translate(k, [:]) }

    struct TrainLine: Identifiable {
        let id = UUID()
        var points: [(stationIdx: Int, svcMin: Int)] = []
        var label: String = ""
        var down: Bool = true
        var short: Bool = false
    }

    private var stations: [String] {
        engine.data.lines[lineKey]?.stations ?? []
    }
    private var hasHolidayTable: Bool {
        stations.contains { st in
            directions.contains {
                engine.fullHasHolidayTable(station: st,
                                           line: lineKey, dir: $0)
            }
        }
    }
    private var dayIndex: Int {
        if let pickedDay { return pickedDay }
        if hasHolidayTable, engine.fullIsHoliday(line: lineKey) {
            return 2
        }
        return engine.fullIsWeekend(line: lineKey) ? 1 : 0
    }
    private var isWeekend: Bool { dayIndex == 1 }
    private var isHoliday: Bool { dayIndex == 2 }

    private func svc(_ clock: Int) -> Int {
        clock < 240 ? clock + 1440 : clock
    }

    /// All directions named anywhere on this line.
    private var directions: [String] {
        var out: [String] = []
        for st in stations {
            for d in engine.dirsFor(station: st, line: lineKey)
            where !out.contains(d.dir) { out.append(d.dir) }
        }
        return out
    }

    private func orderedStations(dir: String) -> [String] {
        let sts = stations
        guard sts.count >= 2 else { return sts }
        if dir == "内环" || dir == "外环" {
            let plusIsInner = lineKey == "10"
            let forward = (dir == "内环") == plusIsInner
            return forward ? sts : Array(sts.reversed())
        }
        if let ti = sts.firstIndex(of: dir) {
            return ti >= sts.count / 2 ? sts : Array(sts.reversed())
        }
        return sts
    }

    private func buildTrains() -> (trains: [TrainLine], estimated: Bool) {
        var trains: [TrainLine] = []
        var estimated = false
        let dirs = directions
        for (di, dir) in dirs.enumerated() {
            let order = orderedStations(dir: dir)
            // Departures per station (service-day minutes).
            var deps: [[Int]] = []
            var termAt: [[Int: String]] = []
            var shortAt: [Set<Int>] = []
            for st in order {
                if let table = engine.fullDayTable(
                    station: st, line: lineKey, dir: dir,
                    weekend: isWeekend, holiday: isHoliday) {
                    if table.estimated { estimated = true }
                    let all = table.byHour.flatMap {
                        row in row.minutes.map { svc(row.hour * 60 + $0) }
                    }.sorted()
                    deps.append(all)
                    var tm: [Int: String] = [:]
                    for (k, v) in table.terminus { tm[svc(k)] = v }
                    termAt.append(tm)
                    shortAt.append(Set(table.short.map(svc)))
                } else {
                    deps.append([]); termAt.append([:]); shortAt.append([])
                }
            }
            guard deps.contains(where: { !$0.isEmpty }) else { continue }
            // Typical gap between consecutive stations.
            func typicalGap(_ i: Int) -> Int {
                var gaps: [Int] = []
                var j = 0
                let a = deps[i], b = deps[i + 1]
                for d in a {
                    while j < b.count && b[j] <= d { j += 1 }
                    if j < b.count && b[j] - d <= 15 { gaps.append(b[j] - d) }
                }
                return gaps.isEmpty ? 2 : gaps.sorted()[gaps.count / 2]
            }
            var used: [Set<Int>] = Array(repeating: [], count: order.count)
            func chain(from startIdx: Int, dep: Int) -> TrainLine {
                var train = TrainLine(down: di % 2 == 0)
                var cur = dep
                var label = termAt[startIdx][dep] ?? dir
                train.short = shortAt[startIdx].contains(dep)
                for i in startIdx..<order.count {
                    train.points.append((stationIdx: stations.firstIndex(of: order[i]) ?? i,
                                         svcMin: cur))
                    used[i].insert(cur)
                    if let term = termAt[i][cur] { label = term }
                    if order[i] == label && i > startIdx { break }
                    guard i + 1 < order.count, !deps[i + 1].isEmpty else { break }
                    let target = cur + typicalGap(i)
                    guard let nxt = deps[i + 1]
                        .filter({ $0 > cur && $0 <= cur + 15 && !used[i + 1].contains($0) })
                        .min(by: { abs($0 - target) < abs($1 - target) })
                    else { break }
                    cur = nxt
                }
                train.label = label
                return train
            }
            // Trains from the first station with departures,
            // then mid-line short/origin workings still unused.
            let firstIdx = deps.firstIndex(where: { !$0.isEmpty }) ?? 0
            for dep in deps[firstIdx] where !used[firstIdx].contains(dep) {
                let tr = chain(from: firstIdx, dep: dep)
                if tr.points.count >= 2 { trains.append(tr) }
            }
            for i in order.indices where i != firstIdx {
                for dep in deps[i] where !used[i].contains(dep)
                    && (shortAt[i].contains(dep) || termAt[i][dep] != nil) {
                    let tr = chain(from: i, dep: dep)
                    if tr.points.count >= 2 { trains.append(tr) }
                }
            }
        }
        return (trains, estimated)
    }


    private func clockText(_ svcMin: Int) -> String {
        String(format: "%02d:%02d", (svcMin / 60) % 24, svcMin % 60)
    }

    /// Trains matching the search text: terminus contains
    /// the text, or any station departure clock equals /
    /// starts with the typed time (HH:mm or HHmm).
    private func matchingTrains(_ trains: [TrainLine]) -> [TrainLine] {
        let q = trainQuery.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return [] }
        let digits = q.filter { $0.isNumber }
        return trains.filter { tr in
            if tr.label.contains(q) { return true }
            guard digits.count >= 3 else { return false }
            return tr.points.contains { pt in
                let c = clockText(pt.svcMin)
                return c == q || c.replacingOccurrences(of: ":", with: "") == digits
                    || c.hasPrefix(q)
            }
        }
    }

    /// Terminus-label thinning (user 2026-12-19 标签重叠成
    /// 一片): label only the first/last train of each
    /// direction+origin row, trains whose terminus changes
    /// from the previous one, and otherwise at most one
    /// label per ~110pt of x — zooming in (larger pxPerMin)
    /// shows more. Returns indices into `trains`.
    private func labelIndices(_ trains: [TrainLine],
                              pxPerMin: CGFloat) -> Set<Int> {
        var show: Set<Int> = []
        var groups: [String: [Int]] = [:]
        for (i, tr) in trains.enumerated() {
            guard let first = tr.points.first else { continue }
            let key = "\(tr.down)-\(first.stationIdx)"
            groups[key, default: []].append(i)
        }
        for (_, idxs) in groups {
            let sorted = idxs.sorted {
                (trains[$0].points.first?.svcMin ?? 0)
                    < (trains[$1].points.first?.svcMin ?? 0)
            }
            var lastShownX: CGFloat = -1e9
            var prevLabel: String? = nil
            for (pos, i) in sorted.enumerated() {
                let tr = trains[i]
                let x = CGFloat(tr.points.first?.svcMin ?? 0) * pxPerMin
                let changed = prevLabel != nil && tr.label != prevLabel
                if pos == 0 || pos == sorted.count - 1 || changed
                    || x - lastShownX >= 110 {
                    show.insert(i)
                    lastShownX = x
                }
                prevLabel = tr.label
            }
        }
        return show
    }

    var body: some View {
        diagramContent
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    // C49: exportScale 2 — the 3960pt
                    // canvas rendered at 1x before, so
                    // labels blurred on zoom; now
                    // 7920px wide, same layout.
                    ExportDownloadMenu(
                        fileBaseName: "运行图-\(lineName)",
                        exportWidth: 3960,
                        exportScale: 2) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("\(lineName)运行图")
                                .font(.title2.bold())
                            Text(t("tt.departureNote"))
                                .font(.footnote)
                                .foregroundColor(.secondary)
                            diagramCanvasExport
                            Text("轻地铁 Subway Lite · 发车时间 · 仅供参考")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(24)
                    }
                }
            }
    }

    /// Export canvas: same trains, fixed geometry (no scroll).
    @ViewBuilder private var diagramCanvasExport: some View {
        let built = buildTrains()
        let sts = stations
        let rowH: CGFloat = 30
        let leftW: CGFloat = 112
        let pxPerMin: CGFloat = 2.6
        let startMin = 240, endMin = 28 * 60
        let width = leftW + CGFloat(endMin - startMin) * pxPerMin + 40
        let height = CGFloat(max(sts.count, 1)) * rowH + 56
        Canvas { ctx, _ in
            func x(_ svcMin: Int) -> CGFloat {
                leftW + CGFloat(svcMin - startMin) * pxPerMin
            }
            func y(_ idx: Int) -> CGFloat { 36 + CGFloat(idx) * rowH }
            for h in stride(from: 4, through: 28, by: 1) {
                let gx = x(h * 60)
                var p = Path()
                p.move(to: CGPoint(x: gx, y: 28))
                p.addLine(to: CGPoint(x: gx, y: height - 12))
                ctx.stroke(p, with: .color(.secondary.opacity(0.25)),
                           lineWidth: 0.5)
                ctx.draw(Text(String(format: "%02d:00", h % 24))
                            .font(.caption2).foregroundColor(.secondary),
                         at: CGPoint(x: gx, y: 16), anchor: .center)
            }
            for (i, st) in sts.enumerated() {
                var p = Path()
                p.move(to: CGPoint(x: leftW, y: y(i)))
                p.addLine(to: CGPoint(x: width - 20, y: y(i)))
                ctx.stroke(p, with: .color(.secondary.opacity(0.18)),
                           lineWidth: 0.5)
                ctx.draw(Text(engine.stNameStr(st))
                            .font(.system(size: 11)).foregroundColor(.primary),
                         at: CGPoint(x: leftW - 6, y: y(i)),
                         anchor: .trailing)
            }
            let lineColor = Color(hex: colorHex)
            let showLabels = labelIndices(built.trains, pxPerMin: pxPerMin)
            for (ti, tr) in built.trains.enumerated() {
                var p = Path()
                for (j, pt) in tr.points.enumerated() {
                    let c = CGPoint(x: x(pt.svcMin), y: y(pt.stationIdx))
                    if j == 0 { p.move(to: c) } else { p.addLine(to: c) }
                }
                ctx.stroke(p, with: .color(tr.down ? lineColor : .orange),
                           lineWidth: tr.short ? 1 : 1.4)
                if showLabels.contains(ti), let first = tr.points.first {
                    ctx.draw(Text(tr.label)
                                .font(.system(size: 9))
                                .foregroundColor(tr.down ? lineColor : .orange),
                             at: CGPoint(x: x(first.svcMin) + 3,
                                         y: y(first.stationIdx) - 7),
                             anchor: .leading)
                }
            }
        }
        .frame(width: width, height: height)
    }

    @ViewBuilder private var diagramContent: some View {
        let built = buildTrains()
        let sts = stations
        let rowH: CGFloat = 30
        let leftW: CGFloat = 118
        let pxPerMin: CGFloat = 2.6 * scale
        let startMin = 240, endMin = 28 * 60
        let width = leftW + CGFloat(endMin - startMin) * pxPerMin + 40
        let height = CGFloat(max(sts.count, 1)) * rowH + 56
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(lineName).font(.headline)
                if built.estimated {
                    Text(t("tt.est"))
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.orange)
                }
                Spacer()
                Button(t("tt.weekday")) { pickedDay = 0 }
                    .font(.subheadline.weight(dayIndex == 0 ? .semibold : .regular))
                Button(t("tt.weekend")) { pickedDay = 1 }
                    .font(.subheadline.weight(dayIndex == 1 ? .semibold : .regular))
                if hasHolidayTable {
                    Button(t("tt.holiday")) { pickedDay = 2 }
                        .font(.subheadline.weight(dayIndex == 2 ? .semibold : .regular))
                }
            }
            .padding(.horizontal, 16)
            Text(t("tt.departureNote"))
                .font(.footnote).foregroundColor(.secondary)
                .padding(.horizontal, 16)
            // Search a working by departure time / terminus
            // (user 2026-12-19): matching lines highlight,
            // others dim; summary lists the matches.
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField("搜索班次：发车时间或终点，如 08:30 / 环球度假区",
                          text: $trainQuery)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                if !trainQuery.isEmpty {
                    Button("清除") { trainQuery = "" }
                        .font(.subheadline)
                }
            }
            .padding(.horizontal, 16)
            if !trainQuery.trimmingCharacters(in: .whitespaces).isEmpty {
                let matches = matchingTrains(built.trains)
                Text(matches.isEmpty
                     ? "没有匹配的班次"
                     : "匹配 \(matches.count) 班：" + matches.prefix(6).map {
                         "\(clockText($0.points.first?.svcMin ?? 0)) 开往\($0.label)"
                       }.joined(separator: "；")
                       + (matches.count > 6 ? "…" : ""))
                    .font(.footnote)
                    .foregroundColor(matches.isEmpty ? .secondary : .primary)
                    .padding(.horizontal, 16)
            }
            if built.trains.isEmpty {
                Text(t("tt.nodata"))
                    .foregroundColor(.secondary)
                    .padding(16)
                Spacer()
            } else {
                // Fixed station axis (user 2026-12-19 运行图
                // 没有车站）: names stay pinned at the left
                // while the time axis scrolls horizontally;
                // vertical scroll moves both together.
                ScrollView(.vertical) {
                ZStack(alignment: .topLeading) {
                    ScrollView(.horizontal) {
                    Canvas { ctx, _ in
                        func x(_ svcMin: Int) -> CGFloat {
                            leftW + CGFloat(svcMin - startMin) * pxPerMin
                        }
                        func y(_ idx: Int) -> CGFloat {
                            36 + CGFloat(idx) * rowH
                        }
                        // Hour grid + time axis.
                        for h in stride(from: 4, through: 28, by: 1) {
                            let gx = x(h * 60)
                            var p = Path()
                            p.move(to: CGPoint(x: gx, y: 28))
                            p.addLine(to: CGPoint(x: gx, y: height - 12))
                            ctx.stroke(p, with: .color(.secondary.opacity(h % 2 == 0 ? 0.35 : 0.15)),
                                       lineWidth: 0.5)
                            ctx.draw(Text(String(format: "%02d:00", h % 24))
                                        .font(.caption2).foregroundColor(.secondary),
                                     at: CGPoint(x: gx, y: 16), anchor: .center)
                        }
                        // Station axis.
                        for (i, st) in sts.enumerated() {
                            var p = Path()
                            p.move(to: CGPoint(x: leftW, y: y(i)))
                            p.addLine(to: CGPoint(x: width - 20, y: y(i)))
                            ctx.stroke(p, with: .color(.secondary.opacity(0.18)),
                                       lineWidth: 0.5)
                        }
                        // Now line.
                        let cal = Calendar.current
                        let nowM = cal.component(.hour, from: Date()) * 60
                            + cal.component(.minute, from: Date())
                        let nowSvc = nowM < 240 ? nowM + 1440 : nowM
                        var np = Path()
                        np.move(to: CGPoint(x: x(nowSvc), y: 28))
                        np.addLine(to: CGPoint(x: x(nowSvc), y: height - 12))
                        ctx.stroke(np, with: .color(.red.opacity(0.7)), lineWidth: 1)
                        // Train lines.
                        let lineColor = Color(hex: colorHex)
                        let showLabels = labelIndices(built.trains,
                                                      pxPerMin: pxPerMin)
                        let matchIDs = Set(matchingTrains(built.trains)
                            .map { $0.id })
                        let searching = !trainQuery
                            .trimmingCharacters(in: .whitespaces).isEmpty
                        for (ti, tr) in built.trains.enumerated() {
                            var p = Path()
                            for (j, pt) in tr.points.enumerated() {
                                let c = CGPoint(x: x(pt.svcMin), y: y(pt.stationIdx))
                                if j == 0 { p.move(to: c) } else { p.addLine(to: c) }
                            }
                            let isMatch = matchIDs.contains(tr.id)
                            ctx.stroke(p, with: .color(
                                (tr.down ? lineColor : .orange)
                                    .opacity(searching && !isMatch ? 0.12 : 1)),
                                       lineWidth: searching && isMatch
                                           ? 3 : (tr.short ? 1 : 1.4))
                            if showLabels.contains(ti)
                                || (searching && isMatch),
                               let first = tr.points.first {
                                // Slanted terminus label, thinned
                                // above so they never pile up.
                                var labelCtx = ctx
                                let origin = CGPoint(
                                    x: x(first.svcMin) + 3,
                                    y: y(first.stationIdx) - 5)
                                labelCtx.translateBy(x: origin.x,
                                                     y: origin.y)
                                labelCtx.rotate(by: .degrees(45))
                                labelCtx.draw(
                                    Text(tr.label)
                                        .font(.system(size: 9))
                                        .foregroundColor(
                                            tr.down ? lineColor : .orange),
                                    at: .zero, anchor: .leading)
                            }
                        }
                    }
                    .frame(width: width, height: height)
                    }
                    // Pinned station-name column: overlays the
                    // scrolling canvas, never scrolls away
                    // horizontally, rows align with canvas y.
                    VStack(alignment: .trailing, spacing: 0) {
                        Color.clear.frame(height: 21)
                        ForEach(Array(sts.enumerated()), id: \.offset) { _, st in
                            Text(engine.stNameStr(st))
                                .font(.system(size: 11))
                                .lineLimit(1)
                                .frame(height: rowH, alignment: .center)
                        }
                    }
                    .frame(width: 104, alignment: .trailing)
                    .padding(.trailing, 6)
                    .background(Color(.systemBackground).opacity(0.92))
                }
                }
                .gesture(MagnificationGesture()
                    .onEnded { v in
                        scale = min(3, max(0.5, scale * v))
                    })
            }
        }
        .navigationTitle(t("tt.runningDiagram"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
