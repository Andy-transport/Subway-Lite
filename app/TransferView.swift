import UIKit
import SwiftUI
import Combine

// MARK: - Native Transfer page (26H08, full Swift port)
//
// The 换乘 tab rebuilt as native SwiftUI (SDK 27.2 Apple UI) on top
// of TransferEngine (the verified port of the web routing + fare
// engine). Page structure mirrors the web transfer panel: header
// (city + depart button), from/to fields card with swap, suggestion
// list, route-sort tabs, search button, 一卡通 / 附近车站 / Apple Pay
// row, smart-nearby card, route cards, search history — and the
// route detail page (summary, trip bar, timeline, transfer detail
// expansion, edit-transfer, fare note) as a NavigationStack push.
//
// Trip / Live Activity: the store drives the existing AppDelegate
// trip interface (handleLiveActivity) with the same payload shape
// the web posts (incl. destLine/destHex) — recordLAResult
// diagnostics untouched.
//
// Web state sync: the web page still exists underneath (hidden).
// Endpoint changes made natively are pushed into the web state so
// web-side flows (map-card endpoint setting, stations-tab pick)
// keep working; web-initiated entries pull the web endpoints back.

enum TransferField {
    case from, to
}

/// C82 small suggestion store (葳蕤方案 1d+2): owns ONLY
/// the suggestion domain — debounced query snapshot,
/// published results, generation token. Query/station
/// truth stays in TransferStore (many writers); this
/// store receives snapshots and publishes results, so a
/// result publish re-renders only observers of this
/// store, not via the big store's objectWillChange.
/// 80 ms debounce: rapid keys cancel the pending task;
/// the generation check drops any stale publish (field
/// switch / pick / clear / city change clear instantly
/// through clear(), never waiting out the debounce).
final class TransferSuggestStore: ObservableObject {
    @Published private(set) var field: TransferField?
    @Published private(set) var query: String = ""
    @Published private(set) var results:
        [TransferEngine.Suggestion] = []
    /// True when results correspond to field+query.
    @Published private(set) var settled = false
    private var task: Task<Void, Never>?
    private var generation = 0

    func schedule(field: TransferField?, query: String,
                  compute: @escaping ()
                      -> [TransferEngine.Suggestion]) {
        generation += 1
        let gen = generation
        task?.cancel()
        guard let field = field, !query.isEmpty else {
            clear()
            return
        }
        settled = false
        task = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 80_000_000)
            guard let self = self, !Task.isCancelled,
                  gen == self.generation else { return }
            self.results = compute()
            self.field = field
            self.query = query
            self.settled = true
        }
    }

    func clear() {
        generation += 1
        task?.cancel()
        task = nil
        field = nil
        query = ""
        results = []
        settled = false
    }
}

final class TransferStore: ObservableObject {
    weak var bridge: TransferBridge?
    /// C82 suggestion sub-store (see TransferSuggestStore).
    /// A child object: its publishes do NOT forward through
    /// this store, which is the isolation wanted; views
    /// observe it directly via the environment.
    let suggestStore = TransferSuggestStore()

    // Engine + data
    private(set) var engine: TransferEngine?
    @Published var dataReady = false
    @Published var dataVersion = 0
    private var dataCache: [String: TransferCityData] = [:]
    private var loadGeneration = 0
    /// Data variant the engine was built with
    /// (ConstructionMap48.rideDataVariant: 0 operating,
    /// 1 Beijing full construction 建设图 schematic,
    /// 2 December/ordinary 22号线 only, 3 construction-
    /// map ride copy). While the 建设地图 is selected
    /// (any city) the transfer page loads the packed
    /// construction lines as routable — unopened
    /// stations are selectable endpoints and same-name
    /// stations new interchanges (user 2026-12-27);
    /// leaving that face reloads and sanitizeAfterPlan-
    /// Reload clears construction-only endpoints/routes.
    /// Normal modes keep the operating-network data.
    private var dataVariant = 0
    private var planReloadPending = false
    private var pendingHistoryRun: SearchHistoryEntry?

    // Shell mirrors (set from bridge on present / city change)
    @Published var city: String = "bj"
    @Published var accentColor: UIColor = .systemBlue

    // Fields (web fromStation/toStation/fromQuery/toQuery/fromLine/toLine)
    @Published var fromQuery: String = ""
    @Published var toQuery: String = ""
    @Published var fromStation: TransferStation? { didSet { refreshServiceGate() } }
    @Published var toStation: TransferStation? { didSet { refreshServiceGate() } }
    @Published var fromLineKey: String? { didSet { engine?.fromLineKey = fromLineKey; refreshServiceGate() } }
    @Published var toLineKey: String? { didSet { engine?.toLineKey = toLineKey; refreshServiceGate() } }
    @Published var suggestFor: TransferField?
    // Via stations for the 规划途径车站 deep link (2026-12-06):
    // ordered station names the route must pass through between
    // from and to (Notes chain semantics). Set only by
    // applyDeepLinkRoute; any manual endpoint edit clears it, so
    // a hand-typed search is always point-to-point.
    @Published var viaStations: [String] = []

    // Search conditions (web departTime/searchDate/arriveTarget/pendingCond/payMethod)
    @Published var departTime: String? { didSet { engine?.departTime = departTime; refreshServiceGate() } }
    @Published var searchDate: String? { didSet { engine?.searchDate = searchDate; refreshServiceGate() } }
    var arriveTarget: (date: String?, time: String)?
    var pendingCond: (mode: String, date: String?)?
    @Published var payMethod: String = "cash"

    // Results (web routeList/routeResult/routeError/routeTab)
    @Published var routeList: [RouteOption] = [] {
        // Clearing the results (endpoint edit / cancel / city
        // switch) also pops the results page if it is up, so a
        // stale empty page can never sit over the home.
        didSet { if routeList.isEmpty, resultsOpen { resultsOpen = false } }
    }
    @Published var routeResult: RouteOption? {
        // Every selection change (pick, re-pick, transfer
        // edit, search, endpoint/city reset) re-syncs the
        // line map's selected-route trace (user 2026-12-03).
        didSet { bridge?.transferSyncSelectedRoute() }
    }
    @Published var routeResultIdx: Int = -1
    @Published var routeError: String = ""
    // B11: which endpoint failed validation on the last search
    // (nil = none). invalidToken increments on every failed
    // search so the view re-focuses that field even when the
    // same end fails twice in a row.
    @Published var invalidField: TransferField?
    @Published var invalidToken: Int = 0
    @Published var routeTab: String = "rec" {
        // 列表首项 = 默认选中 (B04/N01): switching sort tab
        // re-selects that tab's first route, so the highlighted
        // card is never a leftover from another ordering.
        didSet { if routeTab != oldValue { selectSortedFirst() } }
    }
    // Pre-search operating-hours gate: true when both endpoints are
    // picked but no candidate route has service at the chosen
    // departure time — the search button is disabled then.
    @Published var noServiceBlocked: Bool = false
    private var serviceGateKey: String = ""
    private var serviceGateTimer: Timer?

    // Detail (web routeDetailOpen/transferFocus/editAltFor/editMsg/showAirMenu)
    @Published var detailOpen: Bool = false {
        didSet {
            if detailOpen != oldValue {
                bridge?.transferSetDetailOpenNative(detailOpen)
                // Re-sync the picked route's line-map marking
                // (B46: it stays while the route is selected,
                // detail open or not).
                bridge?.transferSyncSelectedRoute()
            }
        }
    }
    // City picker second-level page (user 2026-12-02 "改成点击
    // 出现二级界面切换"): pushed from the header city pill,
    // replaces the old popover menu. The didSet mirrors
    // detailOpen's bridge report so the shell can hide the
    // floating tab bar while the picker is up (same rule as
    // the Settings/Search sub-pages).
    @Published var cityPickerOpen: Bool = false {
        didSet { if cityPickerOpen != oldValue { bridge?.transferSetCityPickerOpen(cityPickerOpen) } }
    }
    // Meeting-point page (user 2026-12-06 "加一个集结点功能"):
    // pushed from the home entry row; same bridge report as the
    // city picker so the shell hides the floating tab bar while
    // it is up (secondary-page rule).
    @Published var meetingOpen: Bool = false {
        didSet { if meetingOpen != oldValue { bridge?.transferSetMeetingOpen(meetingOpen) } }
    }
    // Route-results page (user 2026-12-17 "点击搜索进入新
    // 界面"): a successful search pushes the sort tabs +
    // route cards as their own page instead of listing them
    // under the home fields. Back returns home with the
    // endpoints/results kept (Search re-opens the page);
    // picking a card pushes the route detail on top of it.
    // Same bridge report as the meeting page so the shell
    // hides the floating tab bar while it is up (the detail
    // page on top of it keeps the bar — see AppDelegate).
    @Published var resultsOpen: Bool = false {
        didSet { if resultsOpen != oldValue { bridge?.transferSetResultsOpen(resultsOpen) } }
    }
    @Published var transferFocus: Int = -1
    @Published var editAltFor: Int = -1
    @Published var editMsg: String = ""
    @Published var showAirMenu: Bool = false
    // Anchored trains （确定的班次/灵活班次， 2026-12-06):
    // user-picked departure minute per segment index;
    // expandedTrains = segment whose 其他班次 list is open;
    // fullTrainsFor = segment whose 更多班次 full-day list
    // is open. latestBoarding = arrive-mode note
    // （最晚 HH:mm 上车） shown on the detail summary.
    @Published var pickedTrains: [Int: Int] = [:]
    @Published var expandedTrains: Int = -1
    @Published var fullTrainsFor: Int = -1
    @Published var latestBoarding: String = ""
    // 「避开出站换乘」 switch (search conditions; persisted
    // by AppDelegate under metro-avoid-out, mirrored here
    // for card greying + engine sorting).
    @Published var avoidOut: Bool = UserDefaults.standard.bool(forKey: "metro-avoid-out") {
        didSet { engine?.avoidOutTransfers = avoidOut }
    }

    // Trip (web pageTrip/tripActive/tripRoute/tripStartMs/tripEtaMs/…)
    @Published var pageTripIdx: Int?
    @Published var tripActive: Bool = false
    @Published var tripNext: String = ""
    @Published var tripRemaining: Int = 0
    @Published var tripEtaText: String = ""
    // Auto-advance state (user 2026-12-09): current boarding
    // unit's ride segment + its boarding moment; at a transfer
    // the trip pauses awaitingBoarding until 确认上车.
    @Published var tripAwaitingBoarding: Bool = false
    @Published var tripRemainMin: Int = 0
    private var tripRoute: RouteOption?
    private var tripSegIdx: Int = -1
    private var tripSegStartMs: Double = 0
    private var tripEtaMs: Double = 0
    private var tripTimer: Timer?
    private var tripLastPostedKey: String = ""
    // B07: endpoint snapshot taken at startTrip. Editing or
    // clearing the search fields afterwards must not rewrite
    // the running trip's island/reminder payload (an empty
    // from/to would also make AppDelegate skip rescheduling
    // the arrival reminder on update).
    private var tripFromName: String = ""
    private var tripToName: String = ""

    // Nearby (web nearbyList/smartList/nearbyMsg/nearbyNote/nearbyLoading/userLat)
    @Published var nearbyList: [TransferEngine.NearbyItem] = []
    @Published var smartList: [TransferEngine.NearbyItem] = []
    @Published var nearbyMsg: String = ""
    @Published var nearbyNote: String = ""
    @Published var nearbyLoading: Bool = false
    @Published var userLat: Double?
    @Published var userLng: Double?

    // History + fast-note alert. fastNoteQueue holds the
    // remaining auto-popped cards when a route detail
    // contains several fast-transfer stations (shown one
    // after another as each is dismissed);
    // fastNoteToken cancels a pending auto-pop when the
    // user taps a tag manually or leaves the detail.
    @Published var history: [SearchHistoryEntry] = []
    @Published var fastNote: FastNoteItem?
    private var fastNoteQueue: [FastNoteItem] = []
    private var fastNoteToken = 0

    struct FastNoteItem: Identifiable {
        let id = UUID()
        var station: String
        var entry: TransferEngine.FastEntry
    }

    init() {
        // C65 Live Activity recovery: a system-hidden
        // island (horizontal swipe on the Dynamic
        // Island hides it while the lock-screen card
        // stays) only comes back on a later update.
        // While awaiting a transfer the progress key
        // is frozen, so no tick ever posts one.
        // Returning to the foreground force-posts the
        // current state once (alert only if the state
        // actually changed while backgrounded, when
        // the 10 s timer was suspended).
        NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            // The operating-hours gate is time-based: a
            // page left open (or backgrounded) across the
            // first train kept the disabled Search button
            // + 不在运营时间 note until an endpoint was
            // re-picked. Re-judge on foreground, on every
            // present (syncFromShell) and, while blocked
            // on "depart now", once a minute below.
            self.refreshServiceGate()
            guard self.tripActive else { return }
            self.tripTick(forcePost: true, alertIfChanged: true)
        }
        serviceGateTimer = Timer.scheduledTimer(
            withTimeInterval: 30, repeats: true) { [weak self] _ in
            guard let self, self.noServiceBlocked,
                  self.departTime == nil else { return }
            self.refreshServiceGate()
        }
        history = TransferHistory.load()
        if let p = UserDefaults.standard.string(forKey: "metro-payment"),
           ["card", "cash", "applepay"].contains(p) {
            payMethod = p
        }
    }

    deinit {
        tripTimer?.invalidate()
        serviceGateTimer?.invalidate()
    }

    // MARK: Shell sync

    /// Called on every present: adopt the shell's city/language and
    /// make sure the engine for the current city is loaded.
    func syncFromShell() {
        guard let bridge = bridge else { return }
        let c = bridge.transferCurrentCity
        accentColor = bridge.transferAccentColor()
        if c != city || engine == nil || ConstructionMap48.rideDataVariant(city: c) != dataVariant {
            cityDidChange(c)
        } else {
            syncEngineLang()
        }
        refreshServiceGate()
        seedHistoryFromWebIfNeeded()
    }

    func syncEngineLang() {
        guard let e = engine, let ss = bridge?.transferSettingsStore else { return }
        let lang = ss.effectiveLanguage
        if e.lang != lang {
            e.lang = lang
            dataVersion += 1
        }
    }

    /// Web switchCity's transfer-state reset + engine reload.
    func cityDidChange(_ c: String) {
        if c == city, engine != nil {
            // Same city, but the 建设图 mode / 建设图检索 switch
            // changed since the engine was built: swap the data
            // set without wiping endpoints that remain valid.
            if ConstructionMap48.rideDataVariant(city: c) != dataVariant {
                reloadPlanMode()
            }
            return
        }
        city = c
        dataVariant = ConstructionMap48.rideDataVariant(city: c)
        accentColor = bridge?.transferAccentColor() ?? accentColor
        endTrip()
        fromStation = nil; toStation = nil
        fromQuery = ""; toQuery = ""
        fromLineKey = nil; toLineKey = nil
        viaStations = []
        routeList = []; routeResult = nil; routeResultIdx = -1; routeError = ""
        detailOpen = false
        cityPickerOpen = false
        meetingOpen = false
        departTime = nil; searchDate = nil; arriveTarget = nil; pendingCond = nil; routeTab = "rec"
        nearbyList = []; smartList = []; nearbyMsg = ""; nearbyLoading = false; nearbyNote = ""
        userLat = nil; userLng = nil
        suggestFor = nil
        suggestStore.clear()
        pageTripIdx = nil
        transferFocus = -1; editAltFor = -1; editMsg = ""
        loadCity(c)
    }

    /// Rebuild the engine for the current city after entering
    /// or leaving 建设图 mode. Endpoints/routes that still exist
    /// in the new data set are preserved; plan-only endpoints
    /// (and any route/trip using plan lines) are cleared when
    /// leaving plan mode, so normal modes cannot keep them.
    private func reloadPlanMode() {
        dataVariant = ConstructionMap48.rideDataVariant(city: city)
        planReloadPending = true
        if let cached = dataCache[city] {
            installEngine(data: cached)
        } else {
            loadCity(city)
        }
    }

    private func sanitizeAfterPlanReload() {
        guard let e = engine else { return }
        var invalidated = false
        if let st = fromStation {
            if let current = e.data.stationByName[st.n] {
                fromStation = current
                if let key = fromLineKey,
                   !e.stationLines(current.n).contains(where: { $0.key == key }) {
                    fromLineKey = nil
                }
            } else {
                fromStation = nil; fromQuery = ""; fromLineKey = nil
                invalidated = true
            }
        }
        if let st = toStation {
            if let current = e.data.stationByName[st.n] {
                toStation = current
                if let key = toLineKey,
                   !e.stationLines(current.n).contains(where: { $0.key == key }) {
                    toLineKey = nil
                }
            } else {
                toStation = nil; toQuery = ""; toLineKey = nil
                invalidated = true
            }
        }
        if viaStations.contains(where: { e.data.stationByName[$0] == nil }) {
            viaStations = []
            invalidated = true
        }
        nearbyList = nearbyList.filter { e.data.stationByName[$0.st.n] != nil }
        smartList = smartList.filter { e.data.stationByName[$0.st.n] != nil }
        func routeIsValid(_ r: RouteOption) -> Bool {
            r.stations.allSatisfy { e.data.stationByName[$0] != nil }
                && r.segments.allSatisfy { $0.virtual || e.data.lines[$0.line] != nil }
        }
        let routeValid = !invalidated
            && routeList.allSatisfy(routeIsValid)
            && (routeResult.map(routeIsValid) ?? true)
        if !routeValid {
            // B07: a 建设图 flip that only invalidates the
            // browsed endpoints/results must not kill a trip
            // whose own route is still valid in this data set.
            if tripActive, let tr = tripRoute, !routeIsValid(tr) {
                pageTripIdx = nil
                endTrip()
            }
            routeResult = nil; routeResultIdx = -1; routeList = []; routeError = ""
            detailOpen = false
            pickedTrains = [:]; expandedTrains = -1; fullTrainsFor = -1
            transferFocus = -1; editAltFor = -1; editMsg = ""
        }
        serviceGateKey = ""
        refreshServiceGate()
        pushEndpointsToWeb()
    }

    private func loadCity(_ c: String) {
        if let cached = dataCache[c] {
            installEngine(data: cached)
            return
        }
        dataReady = false
        loadGeneration += 1
        let gen = loadGeneration
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let data = TransferDataLoader.loadCity(c)
            DispatchQueue.main.async {
                guard let self = self, gen == self.loadGeneration else { return }
                if let data = data {
                    self.dataCache[c] = data
                    self.installEngine(data: data)
                } else {
                    self.dataReady = false
                    self.routeError = self.t("tr.err.noroute")
                }
            }
        }
    }

    private func installEngine(data: TransferCityData) {
        let lang = bridge?.transferSettingsStore?.effectiveLanguage ?? .zhHans
        let e = TransferEngine(
            data: dataVariant == 3
                ? ConstructionMap48.augmentedForRide(data)
                : (dataVariant == 2
                    ? BjPlanData.augmented(data, dec2026Only: true)
                    : (dataVariant == 1
                        ? BjPlanData.augmented(data) : data)),
            lang: lang)
        e.fromLineKey = fromLineKey
        e.toLineKey = toLineKey
        e.departTime = departTime
        e.searchDate = searchDate
        e.avoidOutTransfers = avoidOut
        engine = e
        suggestStore.clear()
        dataReady = true
        dataVersion += 1
        if planReloadPending {
            planReloadPending = false
            sanitizeAfterPlanReload()
        }
        refreshServiceGate()
        if let item = pendingHistoryRun {
            pendingHistoryRun = nil
            runHistory(item)
        }
        if let pending = pendingDeepLinkRoute {
            pendingDeepLinkRoute = nil
            applyDeepLinkRoute(from: pending.from, to: pending.to,
                               vias: pending.vias)
        }
    }

    func t(_ key: String, _ vars: [String: String] = [:]) -> String {
        if let e = engine { return e.t(key, vars) }
        let lang = bridge?.transferSettingsStore?.effectiveLanguage ?? .zhHans
        return SettingsStrings.t(key, lang: lang, vars: vars)
    }

    // MARK: Web endpoint sync

    /// Push the native endpoints into the web state (so web-side
    /// flows — map-card endpoint setting reads fromStation to decide
    /// the tab switch — see the same endpoints).
    func pushEndpointsToWeb(clearMissing: Bool = true) {
        bridge?.transferPushEndpoints(
            fromName: fromStation?.n, fromLineKey: fromLineKey,
            toName: toStation?.n, toLineKey: toLineKey,
            clearMissing: clearMissing)
    }

    /// Adopt endpoints the web set itself (map card / stations-tab
    /// pick). Only non-nil web values are adopted per end, so a
    /// stale empty web state can never wipe native endpoints.
    func adoptWebEndpoints(fromName: String?, fromLineKey webFromLine: String?,
                           toName: String?, toLineKey webToLine: String?) {
        guard let e = engine else { return }
        var changed = false
        if let n = fromName, let st = e.data.stations.first(where: { $0.n == n }) {
            if fromStation?.n != n || fromLineKey != webFromLine {
                fromStation = st
                fromQuery = e.stName(st)
                fromLineKey = webFromLine
                changed = true
            }
        }
        if let n = toName, let st = e.data.stations.first(where: { $0.n == n }) {
            if toStation?.n != n || toLineKey != webToLine {
                toStation = st
                toQuery = e.stName(st)
                toLineKey = webToLine
                changed = true
            }
        }
        if changed {
            suggestFor = nil
            suggestStore.clear()
            endTripIfRouteInvalidated()
            routeResult = nil; routeResultIdx = -1; routeList = []; routeError = ""
        }
    }

    private func seedHistoryFromWebIfNeeded() {
        guard history.isEmpty else { return }
        bridge?.transferEvaluateJS("window.localStorage && window.localStorage.getItem('metro-search-history')") { [weak self] result in
            guard let self = self, self.history.isEmpty,
                  let raw = result as? String, !raw.isEmpty,
                  let json = TransferJSON.parse(Data(raw.utf8)),
                  let arr = json.arr else { return }
            let entries = arr.compactMap { e -> SearchHistoryEntry? in
                guard let c = e["city"]?.str, let f = e["from"]?.str, let t = e["to"]?.str else { return nil }
                return SearchHistoryEntry(city: c, from: f, to: t, ts: e["ts"]?.num ?? 0)
            }
            if !entries.isEmpty {
                self.history = entries
                TransferHistory.save(entries)
            }
        }
    }

    /// B07: browsing/editing/clearing the search fields is NOT
    /// ending the trip. The running trip keeps its own route +
    /// endpoint snapshot (tripRoute / tripFromName /
    /// tripToName), its 10 s timer, the Live Activity and the
    /// arrival reminder. Only an explicit action replaces or
    /// ends it: exitPageTrip （结束行程）, startTrip on a new
    /// route, arrival, or a city switch. Kept as a named no-op
    /// so every field-edit call site documents that decision
    /// (supersedes the 2026-12-08 clear-ends-trip behaviour).
    private func endTripIfRouteInvalidated() {
    }

    /// B07: is `r` the route the running trip is on? Compared
    /// by station sequence + segments, not identity (a
    /// re-search rebuilds route objects). Lets a browsed
    /// second route show its own 开始行程 button instead of
    /// the old trip's bar.
    func isActiveTripRoute(_ r: RouteOption) -> Bool {
        guard tripActive, let t = tripRoute else { return false }
        return t.stations == r.stations && t.segments == r.segments
    }

    // MARK: Field actions (web onQueryInput/clearStation/clearLine/pinLine/swapStations)

    func onQueryInput(_ which: TransferField) {
        viaStations = []
        invalidField = nil
        switch which {
        case .from:
            if fromQuery.isEmpty || (fromStation != nil && fromQuery != fromStation!.n) {
                fromStation = nil; fromLineKey = nil
            }
            if !fromQuery.isEmpty { suggestFor = .from }
        case .to:
            if toQuery.isEmpty || (toStation != nil && toQuery != toStation!.n) {
                toStation = nil; toLineKey = nil
            }
            if !toQuery.isEmpty { suggestFor = .to }
        }
        endTripIfRouteInvalidated()
        routeResult = nil; routeResultIdx = -1; routeList = []; routeError = ""
    }

    func clearStation(_ which: TransferField) {
        viaStations = []
        switch which {
        case .from: fromStation = nil; fromQuery = ""; fromLineKey = nil
        case .to: toStation = nil; toQuery = ""; toLineKey = nil
        }
        endTripIfRouteInvalidated()
        routeResult = nil; routeResultIdx = -1; routeList = []; routeError = ""
        pushEndpointsToWeb()
    }

    /// Cancel button next to Search (user 2026-12-05): clear both
    /// endpoints and any picked route results, back to the
    /// untouched state. routeResult=nil also clears the line-map
    /// selected-route marking via its didSet. Also clears the
    /// nearby/smart-display block (user 2026-12-08: tapping
    /// 取消 dismisses the 智能显示 / 1.5 公里内暂无车站 card
    /// from the earlier nearby search).
    func clearInputsAndResults() {
        viaStations = []
        fromStation = nil; toStation = nil
        fromQuery = ""; toQuery = ""
        fromLineKey = nil; toLineKey = nil
        endTripIfRouteInvalidated()
        routeResult = nil; routeResultIdx = -1; routeList = []; routeError = ""
        nearbyList = []; smartList = []; nearbyMsg = ""; nearbyNote = ""
        nearbyLoading = false; userLat = nil; userLng = nil
        // Same clear on the hidden web panel so its smart card
        // cannot resurface from stale state.
        bridge?.transferEvaluateJS("window.metroApp && (window.metroApp.smartList = [], window.metroApp.nearbyList = [], window.metroApp.nearbyMsg = '', window.metroApp.nearbyNote = '', window.metroApp.nearbyLoading = false, window.metroApp.userLat = null, window.metroApp.userLng = null)", completion: nil)
        suggestFor = nil
        suggestStore.clear()
        pushEndpointsToWeb()
    }

    func clearLine(_ which: TransferField) {
        switch which {
        case .from: fromLineKey = nil
        case .to: toLineKey = nil
        }
        endTripIfRouteInvalidated()
        routeResult = nil; routeResultIdx = -1; routeList = []; routeError = ""
        pushEndpointsToWeb()
    }

    /// Web pinLine: pin a line for one end (field badge tap).
    func pinLine(_ which: TransferField, key: String) {
        switch which {
        case .from:
            guard fromStation != nil else { return }
            fromLineKey = key
        case .to:
            guard toStation != nil else { return }
            toLineKey = key
        }
        endTripIfRouteInvalidated()
        routeResult = nil; routeResultIdx = -1; routeList = []; routeError = ""
        pushEndpointsToWeb()
    }

    /// Field badge tap: pinned pill unpins, another pill moves the
    /// pin (web transferBadgeTapped semantics).
    func fieldBadgeTapped(_ which: TransferField, key: String) {
        let pinned = which == .from ? fromLineKey : toLineKey
        if key != pinned {
            pinLine(which, key: key)
        } else {
            clearLine(which)
        }
    }

    func swapStations() {
        viaStations = []
        suggestStore.clear()
        let st = fromStation; fromStation = toStation; toStation = st
        let q = fromQuery; fromQuery = toQuery; toQuery = q
        let ln = fromLineKey; fromLineKey = toLineKey; toLineKey = ln
        endTripIfRouteInvalidated()
        routeResult = nil; routeResultIdx = -1; routeList = []; routeError = ""
        pushEndpointsToWeb()
    }

    // MARK: Suggestions (web pickSuggest/pickSuggestLine/pickNearby)

    func suggestions(for which: TransferField) -> [TransferEngine.Suggestion] {
        guard let e = engine else { return [] }
        let list = e.suggestList(query: which == .from ? fromQuery : toQuery)
        // Plan data also carries other construction-map names
        // with no routable line yet; endpoints must be served
        // by a line (22号线/京雄快线 included), never isolated.
        return dataVariant != 0 ? list.filter { !$0.lines.isEmpty } : list
    }

    /// Whether the suggestion panel should show for a field. Hidden
    /// once the field already holds a picked station matching the
    /// query — every pick path (suggestion tap, search-tab pick,
    /// map card) ends with query == station name, so a stale panel
    /// can't hang around after a pick that didn't go through
    /// pickSuggest (user 2026-11-30 screenshot: 东直门 card still
    /// showing after both ends were set).
    func suggestVisible(for which: TransferField) -> Bool {
        // Non-operating gate up (C41 48-city audit, 27
        // cells): the destination suggestion strip hung
        // over the disabled Search / Cancel row while
        // the 不在运营时间 note showed below. Both ends
        // are already resolved in that state, so the
        // panel has nothing to pick — hide it until the
        // user edits a field (onQueryInput clears the
        // gate via the station reset).
        guard !noServiceBlocked else { return false }
        guard suggestFor == which else { return false }
        let st = which == .from ? fromStation : toStation
        let q = which == .from ? fromQuery : toQuery
        if let st = st, let e = engine, q == e.stName(st) { return false }
        return true
    }

    func pickSuggest(_ sug: TransferEngine.Suggestion, lineKey: String?) {
        viaStations = []
        guard let e = engine else { return }
        let which = suggestFor == .from ? TransferField.from : .to
        if which == .from {
            fromStation = sug.st; fromQuery = e.stName(sug.st); fromLineKey = lineKey
        } else {
            toStation = sug.st; toQuery = e.stName(sug.st); toLineKey = lineKey
        }
        suggestFor = nil
        suggestStore.clear()
        endTripIfRouteInvalidated()
        routeResult = nil; routeResultIdx = -1; routeList = []; routeError = ""
        pushEndpointsToWeb()
    }

    func sugLineLocked(_ sug: TransferEngine.Suggestion, lineKey: String) -> Bool {
        let which = suggestFor == .from ? TransferField.from : .to
        let st = which == .from ? fromStation : toStation
        let pin = which == .from ? fromLineKey : toLineKey
        return st != nil && pin != nil && st!.n == sug.st.n && pin == lineKey
    }

    func pickNearby(_ item: TransferEngine.NearbyItem) {
        viaStations = []
        fromStation = item.st
        fromQuery = item.st.n
        fromLineKey = nil
        suggestFor = nil
        suggestStore.clear()
        endTripIfRouteInvalidated()
        routeResult = nil; routeResultIdx = -1; routeList = []; routeError = ""
        nearbyList = []
        pushEndpointsToWeb()
    }

    // MARK: Search (web doSearch + conditions)

    /// Re-evaluate the pre-search operating-hours gate. Runs the
    /// candidate search internally (cached by endpoints + departure
    /// date/time + pinned lines) and blocks only when every
    /// candidate route is KNOWN not rideable at that time
    /// (noOperableRouteStrict / routeServiceRank: before-first or
    /// after-last on every candidate). An unknown-timetable route
    /// （时刻待确认） never blocks, so the gate never blocks on
    /// absent data.
    func refreshServiceGate() {
        guard let e = engine, dataReady,
              let fs = fromStation, let ts = toStation else {
            if noServiceBlocked { noServiceBlocked = false }
            serviceGateKey = ""
            return
        }
        // Via chains (规划途径车站 deep link) run their own
        // per-leg operating-hours check in doViaSearch; the
        // direct-route gate must not block them.
        if !viaStations.isEmpty {
            if noServiceBlocked { noServiceBlocked = false }
            serviceGateKey = ""
            return
        }
        let when = departTime ?? e.fmtTime(Date())
        // The effective date belongs in the key even with
        // no explicit searchDate: departBase() then means
        // today + departTime, so yesterday's cached verdict
        // (e.g. a Thursday standard last) must not survive
        // into Friday's extended-last service.
        let key = [city, fs.n, ts.n, searchDate ?? e.fmtDate(Date()), when, fromLineKey ?? "", toLineKey ?? "", String(dataVersion)]
            .joined(separator: "|")
        if key == serviceGateKey { return }
        serviceGateKey = key
        let list = e.findRoutes(fromName: fs.n, toName: ts.n)
        noServiceBlocked = e.noOperableRouteStrict(list)
    }

    func doSearch() {
        guard let e = engine else { return }
        // B07: validate FIRST, mutate after. An invalid search
        // (unresolved / same station / no route / outside
        // operating hours / bad via chain) only sets
        // routeError — it must not end a running trip, cancel
        // its Live Activity or arrival reminder, or wipe the
        // browsed results. A valid search only replaces the
        // browsed results; the trip is replaced solely by
        // 开始行程 (startTrip) or ended by 结束行程.
        let fs = e.resolveStation(fromQuery) ?? fromStation
        let ts = e.resolveStation(toQuery) ?? toStation
        guard let fs = fs, let ts = ts else {
            // B11: name the end that is actually wrong instead
            // of always asking for both. A resolved end is
            // kept untouched; only the failing end is
            // reported and re-focused, with its candidate
            // list reopened. Empty and unresolvable (unknown
            // name, or a partial/pinyin query matching several
            // stations) read differently; both ends failing
            // names both.
            let fromEmpty = fromQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            let toEmpty = toQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            let fromBad = fs == nil
            let toBad = ts == nil
            if fromBad && toBad && fromEmpty && toEmpty {
                routeError = t("tr.err.nostation")
            } else if fromBad && toBad && !fromEmpty && !toEmpty {
                routeError = t("tr.err.noBoth")
            } else {
                var parts: [String] = []
                if fromBad { parts.append(t(fromEmpty ? "tr.err.emptyFrom" : "tr.err.noFrom")) }
                if toBad { parts.append(t(toEmpty ? "tr.err.emptyTo" : "tr.err.noTo")) }
                routeError = parts.joined(separator: "；")
            }
            // iOS 26 crash defence (user 2026-12-21
            // 23:15, empty origin+destination, tap
            // Search): the button resigns focus, then
            // invalidToken's onChange immediately
            // re-focuses the failing field and reopens
            // the suggestion strip in the same
            // transaction as the routeError insertion
            // and the glass capsules' geometry group —
            // a focus flip-flop iOS 26 SwiftUI does not
            // survive. Both ends empty needs no
            // refocus/reopen: the error text alone is
            // the feedback, focus stays where the user
            // left it.
            if fromEmpty && toEmpty {
                invalidField = nil
                suggestFor = nil
                return
            }
            invalidField = fromBad ? .from : .to
            invalidToken += 1
            suggestFor = invalidField
            return
        }
        invalidField = nil
        // Same station name, different lines: a registered
        // out-of-gate pair （木樨地 1->16 / 大钟寺 12->13)
        // searches as the exit-and-walk transfer itself
        // (user 2026-12-15). Only when no such pair matches
        // the pinned lines is it still 同一站.
        if fs.n == ts.n, viaStations.isEmpty,
           e.sameStationTransferRoutes(station: fs.n).isEmpty {
            routeError = t("tr.err.same")
            suggestFor = nil
            return
        }
        // 规划途径车站 deep link: plan leg by leg through the
        // via stations (Notes chain semantics) and show the
        // merged route as the single result. doViaSearch
        // commits results only on success.
        if !viaStations.isEmpty {
            // B10: same 首班车/末班车 resolution for via chains,
            // from the first leg's candidates.
            if pendingCond != nil {
                let firstLeg = e.findRoutes(fromName: fs.n, toName: viaStations[0])
                if !applyPendingCond(from: firstLeg) { pendingCond = nil }
            }
            guard doViaSearch(e, chain: [fs.n] + viaStations + [ts.n]) else { return }
            commitSearchEndpoints(e, fs: fs, ts: ts)
            pushEndpointsToWeb()
            presentResults()
            return
        }
        let list = e.findRoutes(fromName: fs.n, toName: ts.n)
        if list.isEmpty {
            routeError = (fs.n == "潞阳" || ts.n == "潞阳") ? t("tr.err.luyang") : t("tr.err.noroute")
            suggestFor = nil
            return
        }
        // B10: a 首班车/末班车 condition must resolve BEFORE the
        // operating-hours gate — otherwise, exactly when no
        // route is running (the case the 首班车 entry exists
        // for), the gate returned first and the condition was
        // never applied. Resolve it from the candidate list,
        // then re-search at that departure time.
        if pendingCond != nil {
            if applyPendingCond(from: list) { doSearch(); return }
            pendingCond = nil
        }
        // Operating-hours gate on the actual candidate list
        // (same strict check refreshServiceGate caches), so a
        // typed-but-uncommitted endpoint is judged correctly
        // and a blocked search leaves trip + results intact.
        if e.noOperableRouteStrict(list) {
            routeError = t("tr.op.noService")
            // Both ends resolved: close the suggestion
            // strip so it cannot cover Search / Cancel
            // over the non-operating note (C41 audit).
            suggestFor = nil
            return
        }
        commitSearchEndpoints(e, fs: fs, ts: ts)
        routeList = list
        // Select the sorted (service-grouped) first route,
        // not the raw candidate order (B04).
        let first = e.sortedRoutes(list, tab: routeTab).first ?? list[0]
        routeResult = first
        routeResultIdx = list.firstIndex(of: first) ?? 0
        pushEndpointsToWeb()
        if arriveTarget != nil, applyArriveTarget() { doSearch(); return }
        if pendingCond != nil, applyFirstLast() { doSearch(); return }
        presentResults()
    }

    /// Present the results page after a successful search.
    /// B42 (user 2026-12-17 iPad screenshot 「操作逻辑bug」
    /// 「无法搜索」): in the tiled layout the home column
    /// stays visible and tappable while a secondary page
    /// (city picker in the screenshot) occupies the right
    /// pane, so the old push-layout gate — results only
    /// when no other page is up — silently swallowed the
    /// search: history was saved but no results appeared.
    /// A successful search now takes over the secondary
    /// slot: close the city picker / meeting / detail
    /// page first, then open the results, in both layouts.
    private func presentResults() {
        // B49 (user 2026-12-17 iPad: 点击搜索之后，上一页面
        // 应该立即消失): no slide/crossfade — the previous
        // secondary page (city picker / meeting / detail)
        // is gone the same frame the results take the pane.
        // The container no longer animates on secondaryOpen
        // (see TransferPage body); only the city picker /
        // meeting open-close paths opt into withAnimation.
        var txn = Transaction(animation: nil)
        txn.disablesAnimations = true
        withTransaction(txn) {
            cityPickerOpen = false
            meetingOpen = false
            detailOpen = false
            resultsOpen = true
        }
    }

    /// B42, same tiled-layout logic (iPad + unfolded Duo):
    /// the right pane shows ONE secondary page by priority
    /// (results > detail > meeting > city picker), and the
    /// home column stays tappable beside it. Opening a
    /// lower-priority page while a higher one is up (city
    /// pill / meeting entry tapped with results open) was
    /// swallowed the same way Search was. Opening either
    /// page now takes over the secondary slot exclusively.
    /// (Route detail over results stays a stack — pickRoute
    /// does not go through here.)
    func openCityPicker() {
        resultsOpen = false
        detailOpen = false
        meetingOpen = false
        cityPickerOpen = true
    }

    func openMeeting() {
        resultsOpen = false
        detailOpen = false
        cityPickerOpen = false
        meetingOpen = true
    }

    /// Commit a validated search's endpoints + reset the
    /// browsed-result chrome. Never touches trip state: a
    /// running trip keeps pageTripIdx/timer/island/reminder
    /// until 开始行程 replaces it or 结束行程 ends it (B07).
    private func commitSearchEndpoints(_ e: TransferEngine,
                                       fs: TransferStation, ts: TransferStation) {
        fromStation = fs; fromQuery = e.stName(fs)
        toStation = ts; toQuery = e.stName(ts)
        if !tripActive { pageTripIdx = nil }
        pickedTrains = [:]
        expandedTrains = -1
        fullTrainsFor = -1
        transferFocus = -1
        editAltFor = -1
        editMsg = ""
        latestBoarding = ""
        routeError = ""
        suggestFor = nil
        saveSearchHistory()
    }

    /// Via-chain search (规划途径车站， 2026-12-06): plan leg by
    /// leg in chain order — each leg departs when the previous
    /// arrives and takes the NEAREST rideable route (fewest
    /// minutes, then fewest transfers, then shortest km), the
    /// same picking as NotesStore.searchTrip — then merge into
    /// one RouteOption shown as the single result. A leg with
    /// no route at all fails with tr.err.noroute; routes exist
    /// but none is running at that leg's departure time fails
    /// with 不在运营时间 (the strict gate), never invented times.
    @discardableResult
    private func doViaSearch(_ e: TransferEngine, chain rawChain: [String]) -> Bool {
        var chain: [String] = []
        for n in rawChain where chain.last != n { chain.append(n) }
        guard chain.count >= 2 else {
            routeError = t("tr.err.same")
            return false
        }
        // Every via must resolve in this city; an unresolvable
        // name fails the whole chain instead of being silently
        // dropped (the route MUST pass through each named
        // station).
        for n in chain where e.resolveStation(n) == nil {
            routeError = t("tr.err.noroute")
            return false
        }
        func nearer(_ a: RouteOption, _ b: RouteOption) -> Bool {
            if a.minutes != b.minutes { return a.minutes < b.minutes }
            if a.transfers != b.transfers { return a.transfers < b.transfers }
            return (a.km ?? .greatestFiniteMagnitude) < (b.km ?? .greatestFiniteMagnitude)
        }
        let savedDepart = e.departTime
        var legs: [RouteOption] = []
        var depart: String? = savedDepart
        for i in 0..<(chain.count - 1) {
            e.departTime = depart
            let list = e.findRoutes(fromName: chain[i], toName: chain[i + 1])
            guard let leg = list.filter({ e.routeOperableStrict($0) }).min(by: nearer) else {
                // Judge unknown vs known-not-running at
                // this leg's departure time, before the
                // saved condition is restored: a route
                // whose timetable does not resolve is
                // 时刻待确认， not 不在运营时间 (the
                // Transfer gate lets such routes through
                // as a线路参考； via/Notes still do not
                // pick them, but must not mislabel them).
                let hasUnknown = list.contains {
                    e.routeServiceRank($0) == 2
                }
                e.departTime = savedDepart
                routeError = list.isEmpty ? t("tr.err.noroute")
                    : (hasUnknown ? e.unknownTimeText()
                                  : t("tr.op.noService"))
                suggestFor = nil
                return false
            }
            legs.append(leg)
            depart = leg.arrive
        }
        e.departTime = savedDepart
        let merged = Self.mergeLegs(legs)
        routeList = [merged]
        routeResult = merged
        routeResultIdx = 0
        return true
    }

    /// Merge leg routes into one (mirrors NotesStore.merge):
    /// segments concatenated, minutes/stops summed, a via where
    /// the line changes counts as a transfer, fare/km summed
    /// only when every leg has one.
    private static func mergeLegs(_ legs: [RouteOption]) -> RouteOption {
        var m = RouteOption()
        m.segments = legs.flatMap { $0.segments }
        m.minutes = legs.reduce(0) { $0 + $1.minutes }
        m.stops = legs.reduce(0) { $0 + $1.stops }
        var transfers = legs.reduce(0) { $0 + $1.transfers }
        for i in 1..<legs.count {
            if let a = legs[i - 1].segments.last, let b = legs[i].segments.first,
               a.line != b.line {
                transfers += 1
            }
        }
        m.transfers = transfers
        if legs.allSatisfy({ $0.fare != nil }) {
            m.fare = legs.reduce(0) { $0 + ($1.fare ?? 0) }
        }
        if legs.allSatisfy({ $0.km != nil }) {
            m.km = legs.reduce(0.0) { $0 + ($1.km ?? 0) }
        }
        m.depart = legs.first?.depart ?? ""
        m.arrive = legs.last?.arrive ?? ""
        var stations: [String] = []
        for leg in legs {
            for s in leg.stations where stations.last != s {
                stations.append(s)
            }
        }
        m.stations = stations
        m.hasVirtual = legs.contains { $0.hasVirtual }
        return m
    }

    func applySearchConditions(_ c: [String: Any]) {
        func okDate(_ s: Any?) -> Bool {
            guard let s = s as? String else { return false }
            return s.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil
        }
        func okTime(_ s: Any?) -> Bool {
            guard let s = s as? String else { return false }
            return s.range(of: #"^\d{2}:\d{2}$"#, options: .regularExpression) != nil
        }
        if let p = c["payment"] as? String, ["card", "cash", "applepay"].contains(p) {
            payMethod = p
        }
        if let av = c["avoidOut"] as? Bool {
            avoidOut = av
        }
        if okDate(c["date"]) { searchDate = c["date"] as? String }
        if (c["now"] as? Bool) == true {
            departTime = nil; searchDate = nil; arriveTarget = nil; pendingCond = nil
            if fromStation != nil, toStation != nil { doSearch() }
            return
        }
        let mode = c["mode"] as? String ?? "depart"
        if mode == "depart", okTime(c["time"]) {
            departTime = c["time"] as? String; arriveTarget = nil; pendingCond = nil
            if fromStation != nil, toStation != nil { doSearch() }
        } else if mode == "arrive", okTime(c["time"]) {
            arriveTarget = (date: okDate(c["date"]) ? (c["date"] as? String) : nil,
                            time: (c["time"] as? String) ?? "")
            pendingCond = nil
            if fromStation != nil, toStation != nil { doSearch() }
        } else if mode == "first" || mode == "last" {
            pendingCond = (mode: mode, date: okDate(c["date"]) ? (c["date"] as? String) : nil)
            arriveTarget = nil
            if fromStation != nil, toStation != nil { doSearch() }
        }
    }

    /// Departure label incl. the date when it is not today, so
    /// a future-date condition is visibly applied (2026-12-17
    /// 设置时间失败：只显示 13:34 看不出 12月19日已生效）.
    /// C70 早间低峰半价 (display layer only, route
    /// search surface): Beijing + card + designated
    /// entry station + weekday (not statutory holiday)
    /// entry by 07:00 + no airport/JXB/tram separately
    /// priced segment. r.fare itself is untouched, so
    /// sorting / meeting point / memo keep full fare.
    func offPeakHalf(_ r: RouteOption) -> Bool {
        guard city == "bj", payMethod == "card",
              let e = engine,
              let entry = r.segments
                  .first(where: { !$0.virtual })?.from,
              TransferEngine.bjOffPeakHalfStations
                  .contains(entry),
              !r.segments.contains(where: {
                  ["AP", "DAX", "JXB", "XJ", "T1"]
                      .contains($0.line)
              }) else { return false }
        let base = e.departBase()
        let c = Calendar.current.dateComponents(
            [.weekday, .hour, .minute], from: base)
        guard let wd = c.weekday, (2...6).contains(wd),
              !TransferEngine.bjHolidayRestDays
                  .contains(e.fmtDate(base))
        else { return false }
        return (c.hour ?? 99) * 60 + (c.minute ?? 99) <= 420
    }

    func displayFareText(_ r: RouteOption) -> String? {
        guard let f = r.fare, let e = engine
        else { return nil }
        return offPeakHalf(r)
            ? e.fareRangeText(Double(f) / 2)
            : e.fareRangeText(f)
    }

    var departLabel: String? {
        guard let dt = departTime else { return nil }
        if let sd = searchDate, !sd.isEmpty,
           sd != engine?.fmtDate(Date()) {
            let p = sd.split(separator: "-")
            if p.count == 3, let mo = Int(p[1]), let d = Int(p[2]) {
                return t("tr.departAt", ["t": "\(mo)月\(d)日 \(dt)"])
            }
        }
        return t("tr.departAt", ["t": dt])
    }

    /// 到达倒推 (2026-12-06): anchor backwards from the
    /// target arrival on real trains — the latest usable
    /// train per segment — and re-search from the resulting
    /// latest boarding time. Replaces the old fake
    /// target-minus-estimated-minutes arithmetic. When no
    /// train can make the target (it precedes first service),
    /// fall back to the first train and say so.
    private func applyArriveTarget() -> Bool {
        guard let e = engine, let at = arriveTarget, !at.time.isEmpty else { return false }
        guard let r = routeResult else { return false }
        guard let d = e.parseDateTime(at.date, at.time) else { return false }
        let legs = e.anchoredLegs(route: r, anchor: .arrive(d))
        arriveTarget = nil
        if !legs.isEmpty, legs.allSatisfy({ $0.train != nil }),
           let first = legs.first?.train, let last = legs.last?.train {
            let dep = e.dateFromSvcMin(first.departMin, serviceDayOf: d)
            searchDate = e.fmtDate(dep)
            departTime = e.fmtTime(dep)
            latestBoarding = t("tr.latestBoard", [
                "t": e.fmtSvcMin(first.departMin),
                "a": e.fmtSvcMin(last.arriveMin),
            ])
            return true
        }
        // No train arrives by the target: ride the first
        // train instead and report the actual arrival.
        if let seg = r.segments.first(where: { !$0.virtual }) {
            let ft = e.firstLastAt(from: seg.from, line: seg.line, to: seg.to, mode: "first")
            if !ft.isEmpty {
                if let dd = at.date { searchDate = dd }
                departTime = ft
                let fwd = e.anchoredLegs(route: r, anchor: .depart(e.departBase()))
                if !fwd.isEmpty, fwd.allSatisfy({ $0.train != nil }),
                   let arr = fwd.last?.train {
                    latestBoarding = t("tr.arriveTooEarly", [
                        "a": e.fmtSvcMin(arr.arriveMin),
                    ])
                }
                return true
            }
        }
        return false
    }

    /// Anchored legs for display (cards + detail), honouring
    /// the user's per-segment train picks.
    func anchoredLegsFor(_ r: RouteOption) -> [AnchoredLeg] {
        guard let e = engine else { return [] }
        return e.anchoredLegs(route: r, anchor: .depart(e.departBase()),
                              picks: pickedTrains)
    }

    /// 灵活班次 pick: choose another train on segment `i`;
    /// later segments re-anchor from its arrival (their own
    /// picks are dropped so nothing goes stale).
    func pickTrain(segIndex i: Int, departMin: Int) {
        pickedTrains = pickedTrains.filter { $0.key < i }
        pickedTrains[i] = departMin
    }

    /// Pick a train in the 其他班次 timetable (user
    /// 2026-12-17 「可以调整时间」+「出行时间同步」).
    /// First ride segment: the search departure condition
    /// itself moves to the picked train (minus any walk
    /// before boarding), so the detail summary, route
    /// cards, next-train line and later legs all re-time
    /// around it — picking an earlier train than now is
    /// a plan change, not a missed train. Transfer
    /// segments keep the original departure and only
    /// re-anchor this and later legs (the timetable
    /// greys trains that cannot be caught).
    func pickTrainFromTimetable(route r: RouteOption,
                                segIndex i: Int,
                                departMin: Int) {
        guard let e = engine else { return }
        let firstRide = r.segments.enumerated()
            .first(where: { !$0.element.virtual })?.offset
        if i == firstRide {
            var walkBefore = 0
            for k in 0..<i where r.segments[k].virtual {
                walkBefore += e.walkMinutesAt(r, k)
            }
            let base = e.dateFromSvcMin(departMin - walkBefore,
                                        serviceDayOf: e.departBase())
            arriveTarget = nil
            pendingCond = nil
            latestBoarding = ""
            searchDate = e.fmtDate(base)
            departTime = e.fmtTime(base)
            pickedTrains = [i: departMin]
        } else {
            pickTrain(segIndex: i, departMin: departMin)
        }
        expandedTrains = -1
        fullTrainsFor = -1
    }

    private func applyFirstLast() -> Bool {
        guard let e = engine, let pc = pendingCond else { return false }
        guard let r = routeResult, let seg = r.segments.first else { return false }
        let t = e.firstLastAt(from: seg.from, line: seg.line, to: seg.to, mode: pc.mode)
        if t.isEmpty { return false }
        if let d = pc.date { searchDate = d }
        departTime = t
        pendingCond = nil
        return true
    }

    /// B10: resolve a pending 首班车/末班车 condition from a
    /// candidate list (before any route is committed): the
    /// sorted-first route's first ridden segment, mirroring
    /// applyFirstLast's routeResult basis. Returns false when
    /// no timetable entry resolves — never invents a time.
    private func applyPendingCond(from list: [RouteOption]) -> Bool {
        guard let e = engine, let pc = pendingCond else { return false }
        guard let r = e.sortedRoutes(list, tab: routeTab).first ?? list.first,
              let seg = r.segments.first(where: { !$0.virtual }) else { return false }
        let t = e.firstLastAt(from: seg.from, line: seg.line, to: seg.to, mode: pc.mode)
        if t.isEmpty { return false }
        if let d = pc.date { searchDate = d }
        departTime = t
        pendingCond = nil
        return true
    }

    /// B10 all-out-of-service entry: re-search by first train.
    func searchByFirstTrain() {
        applySearchConditions(["mode": "first"])
    }

    var sortedRoutes: [RouteOption] {
        engine?.sortedRoutes(routeList, tab: routeTab) ?? []
    }

    /// Default selection follows the visible list's first
    /// item (search + sort-tab switch, B04/N01). Browsing
    /// only: never opens the detail, never ends a trip (B07).
    func selectSortedFirst() {
        guard !detailOpen, let first = sortedRoutes.first else { return }
        routeResult = first
        routeResultIdx = routeList.firstIndex(of: first) ?? 0
        if !tripActive { pageTripIdx = nil }
    }

    var noOperable: Bool {
        engine?.noOperableRouteStrict(routeList) ?? false
    }

    // MARK: Route picking / detail (web pickRoute/closeRouteDetail/showTransferAt)

    func pickRoute(index: Int) {
        guard index >= 0, index < routeList.count else { return }
        let r = routeList[index]
        // B07: picking/browsing another route does not end
        // the running trip; only 开始行程 on it replaces it.
        routeResult = r
        routeResultIdx = index
        transferFocus = -1
        detailOpen = true
        if !tripActive { pageTripIdx = nil }
        editAltFor = -1
        editMsg = ""
        showAirMenu = false
        pickedTrains = [:]
        expandedTrains = -1
        fullTrainsFor = -1
        // Detail contains a fast-transfer station -> pop its
        // card directly (user 2026-12-16), every such station
        // on the route, not only on a tag tap.
        presentFastTransferNotes(for: r)
    }

    /// Sorted-list index -> routeList index (sortedRoutes reorders).
    func pickSortedRoute(_ r: RouteOption) {
        if let idx = routeList.firstIndex(of: r) {
            pickRoute(index: idx)
        }
    }

    func closeRouteDetail() {
        detailOpen = false
        showAirMenu = false
        editAltFor = -1
        clearFastTransferNotes()
    }

    func showTransferAt(_ r: RouteOption, segIndex si: Int) {
        let idx = si + 1
        if routeResult == r, transferFocus == idx {
            transferFocus = -1
            return
        }
        pickSortedRoute(r)
        transferFocus = idx
    }

    func toggleTd(_ i: Int) {
        transferFocus = transferFocus == i ? -1 : i
    }

    func toggleEditTransfer(_ i: Int) {
        editAltFor = editAltFor == i ? -1 : i
        editMsg = ""
    }

    func applyTransferEdit(at i: Int, alt: String) {
        guard let e = engine, let r = routeResult else { return }
        guard let merged = e.editedRoute(r, at: i, alt: alt) else {
            editMsg = t("tr.editFailed")
            return
        }
        if routeResultIdx >= 0, routeResultIdx < routeList.count {
            routeList[routeResultIdx] = merged
        }
        routeResult = merged
        transferFocus = -1
        editAltFor = -1
        editMsg = ""
        // B07: editing the browsed route does not end a
        // running trip (it keeps its route snapshot);
        // 开始行程 on the edited route replaces it.
        if !tripActive { pageTripIdx = nil }
        pickedTrains = [:]
        expandedTrains = -1
        fullTrainsFor = -1
        e.refreshRouteBadges(&routeList)
        if routeResultIdx >= 0, routeResultIdx < routeList.count {
            routeResult = routeList[routeResultIdx]
        }
        // The edited route is the detail now shown: same
        // auto-pop rule as opening the detail.
        if detailOpen, let r = routeResult {
            presentFastTransferNotes(for: r)
        }
    }

    // MARK: Trip (web startPageTrip/confirmBoarding/exitPageTrip/startTrip/endTrip/tripTick)
    //
    // Auto-advance (user 2026-12-09): no manual 到站 tapping —
    // within a line the next station / remaining stops /
    // remaining minutes switch by the timetable estimate
    // (2 min/stop from the boarding moment). At a transfer the
    // trip pauses; after boarding the next line the rider taps
    // 确认上车 once and auto-advance resumes. The island gets
    // the same state on every change.

    func startPageTrip() {
        // B03 trip state: after-last never starts. Before
        // first / 时刻待确认 start into awaitingBoarding —
        // no auto-advance, no countdown, no ETA promise —
        // until the rider taps 确认已上车 (or 查看首班）.
        guard let r = routeResult, let e = engine,
              r.segments.contains(where: { !$0.virtual }),
              e.routeServiceRank(r) <= 2 else { return }
        pageTripIdx = 0
        startTrip()
    }

    /// Pending-leg service state for the trip bar / island
    /// label while awaitingBoarding (B03): the timing leg
    /// for the segment about to be boarded.
    func tripPendingLeg(_ r: RouteOption, segIndex: Int)
        -> TransferEngine.RouteTimingLeg? {
        engine?.routeTiming(r).legs.first { $0.segIndex == segIndex }
    }

    /// 确认上车 at a transfer: re-anchor the pending line's
    /// clock at the tap and resume auto-advance.
    func confirmBoarding() {
        guard tripActive, tripAwaitingBoarding, let e = engine,
              let r = tripRoute else { return }
        tripAwaitingBoarding = false
        tripSegStartMs = Date().timeIntervalSince1970 * 1000
        pageTripIdx = e.tripSegStartIndex(r, tripSegIdx)
        // Confirming boarding is a meaningful state
        // change: alert update so a system-hidden
        // island re-presents (C65).
        tripTick(forcePost: true, alert: true)
    }

    func exitPageTrip() {
        // B97 (user 2026-12-18 点击取消还是会弹一下): end the
        // trip with animations disabled so the trip bar /
        // cancel button removal does not bounce the layout.
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) {
            pageTripIdx = nil
            endTrip()
        }
    }

    func startTrip() {
        guard let e = engine, let r = routeResult, !r.stations.isEmpty,
              fromStation != nil, toStation != nil,
              let firstRide = e.tripNextRideSeg(r, from: 0) else { return }
        // Explicit replacement: starting a new trip is the
        // action that ends the previous one (B07). The trip
        // timer is always invalidated before re-creation in
        // endTrip/below, so repeats never stack (B06).
        if tripActive { endTrip() }
        tripRoute = r
        tripFromName = e.stName(fromStation)
        tripToName = e.stName(toStation)
        tripSegIdx = firstRide
        tripSegStartMs = Date().timeIntervalSince1970 * 1000
        // A leading virtual walk means the first boarding is
        // still ahead — pause for 确认上车 like a transfer.
        // Same pause when the first leg has not started yet
        // （未到首班） or its timetable is unknown （时刻待确认，
        // B03): starting the trip must not erase the wait
        // and count down as if already aboard.
        let firstLegState = e.routeTiming(r).legs
            .first { $0.segIndex == firstRide }?.state
        tripAwaitingBoarding = firstRide > 0 || firstLegState != .rideable
        tripActive = true
        tripLastPostedKey = ""
        let p = currentProgress()
        applyProgress(p)
        bridge?.transferTripPost(tripPayload(action: "start", p: p))
        tripLastPostedKey = progressKey(p)
        bridge?.transferSyncSelectedRoute()
        tripTimer?.invalidate()
        tripTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            self?.tripTick()
        }
    }

    func endTrip() {
        // No tripActive guard (user 2026-12-07: 点击结束行程应该
        // 关闭灵动岛): the Live Activity can outlive this store's
        // tripActive flag (app relaunch, state reset), and the
        // "end" post must still go out so native ends it. Posting
        // "end" with nothing running is a harmless no-op natively.
        tripTimer?.invalidate()
        tripTimer = nil
        tripActive = false
        tripRoute = nil
        tripSegIdx = -1
        tripAwaitingBoarding = false
        tripNext = ""
        tripRemaining = 0
        tripRemainMin = 0
        tripEtaText = ""
        tripLastPostedKey = ""
        tripFromName = ""
        tripToName = ""
        bridge?.transferTripPost(["action": "end"])
        // Trip over: the selected-route trace falls back to
        // the picked route (B46: marked while selected).
        bridge?.transferSyncSelectedRoute()
    }

    func tripTick(forcePost: Bool = false, alert: Bool = false,
                  alertIfChanged: Bool = false) {
        guard tripActive else { return }
        let p = currentProgress()
        if p.done {
            // Auto-arrived: keep the card on 已到达目的地
            // (pageTripIdx stays at the last station) and end
            // the island.
            pageTripIdx = p.cur
            endTrip()
            return
        }
        applyProgress(p)
        // Post to the island only when something visible
        // changed (next station / awaiting / remaining), not
        // on every 10 s tick.
        // C65: a visible change (entering a transfer,
        // next station advancing, segment switch) is a
        // meaningful state change — its update carries
        // relevanceScore 100 + an alert configuration
        // natively so an island the system temporarily
        // hid (swipe-away; lock-screen card remains)
        // re-presents instead of staying gone while
        // the state is frozen. Ordinary ticks post
        // nothing; a forced re-post of an unchanged
        // state (foreground return) stays silent.
        let key = progressKey(p)
        let changed = key != tripLastPostedKey
        if forcePost || changed {
            tripLastPostedKey = key
            bridge?.transferTripPost(tripPayload(
                action: "update", p: p,
                alert: alert || changed && (alertIfChanged || !forcePost)))
        }
    }

    private func progressKey(_ p: TransferEngine.TripProgress) -> String {
        "\(p.cur)|\(p.awaitingBoarding)|\(p.remaining)|\(p.segIndex)"
    }

    private func applyProgress(_ p: TransferEngine.TripProgress) {
        tripSegIdx = p.segIndex
        tripAwaitingBoarding = p.awaitingBoarding
        pageTripIdx = p.cur
        tripNext = p.next
        tripRemaining = p.remaining
        tripRemainMin = p.remainMin
        tripEtaMs = p.etaMs
        tripEtaText = tripFmtTime(tripEtaMs)
    }

    private func currentProgress() -> TransferEngine.TripProgress {
        guard let e = engine else {
            return TransferEngine.TripProgress(next: "", remaining: 0,
                                               etaMs: tripEtaMs, cur: -1, done: true)
        }
        return e.tripProgress(route: tripRoute, segIndex: tripSegIdx,
                              segStartMs: tripSegStartMs,
                              awaitingBoarding: tripAwaitingBoarding,
                              nowMs: Date().timeIntervalSince1970 * 1000)
    }

    private func tripPayload(action: String, p: TransferEngine.TripProgress,
                             alert: Bool = false) -> [String: Any] {
        guard let e = engine, let r = tripRoute else { return ["action": action] }
        let seg = (p.segIndex >= 0 && p.segIndex < r.segments.count)
            ? r.segments[p.segIndex] : e.tripRiddenSeg(r, p.cur + 1)
        var destSeg: RouteSegment?
        for s in r.segments.reversed() where !s.virtual { destSeg = s; break }
        // While awaiting boarding at a transfer the island
        // pauses too (user 2026-12-09 灵动岛同理): label
        // switches to 换乘 and the name slot shows the pending
        // line, badge already on that line.
        let awaiting = p.awaitingBoarding
        var payload: [String: Any] = [
            "action": action,
            "from": tripFromName.isEmpty ? e.stName(fromStation) : tripFromName,
            "to": tripToName.isEmpty ? e.stName(toStation) : tripToName,
            "line": seg.map { e.lineName($0.name, $0.line) } ?? "",
            "themeHex": e.tripThemeHex(seg, route: r),
            "destLine": destSeg.map { e.lineName($0.name, $0.line) } ?? "",
            "destHex": e.tripThemeHex(destSeg, route: r),
            "totalStops": r.stations.count - 1,
            "minutes": e.routeTiming(r).totalMin,
            "nextStation": awaiting
                ? (seg.map { e.lineName($0.name, $0.line) } ?? p.next)
                : p.next,
            "nextLabel": awaiting ? pendingLabel(e, r, p) : t("trip.next"),
            // C65: compact island text. While awaiting,
            // nextStation carries the full pending line
            // name for the lock screen / expanded island,
            // which truncated to 「1号…」 in the narrow
            // compact pill — compact shows the short
            // pending label （换乘 / 未到首班 / 时刻待确认）
            // instead; riding, it is the next station.
            "compactText": awaiting ? pendingLabel(e, r, p) : p.next,
            // Meaningful-change update: native posts it
            // with relevanceScore 100 + alert so a
            // system-hidden island re-presents.
            "alert": alert,
            "awaitingBoarding": awaiting,
            "remainingStops": p.remaining,
            "arrivalMs": tripEtaMs,
        ]
        // At trip start, when the next train reaches the origin
        // station (same source as the trip-card line, at real
        // now — the island is real-time, not the search-
        // condition moment): Beijing full-table real departure
        // where one exists, else the first-train + grid
        // estimate — an external/assumed headway never
        // overrides a real departure. The island counts down
        // to it while waiting to board, then reads 列车到站;
        // nil (no data / last train gone) sends nothing, so no
        // countdown is shown.
        if action == "start", !awaiting,
           let firstSeg = r.segments.first(where: { !$0.virtual }),
           let from = r.stations.first,
           let trainDate = e.nextTrainDate(station: from, seg: firstSeg,
                                           nextStation: r.stations.dropFirst().first) {
            payload["trainArrivalMs"] = trainDate.timeIntervalSince1970 * 1000
        }
        return payload
    }

    /// Island label while awaiting boarding: 未到首班 /
    /// 时刻待确认 for a not-yet-started or unknown pending
    /// leg (B03, no countdown is sent in that state), else
    /// the transfer pause label.
    private func pendingLabel(_ e: TransferEngine, _ r: RouteOption,
                              _ p: TransferEngine.TripProgress) -> String {
        switch tripPendingLeg(r, segIndex: p.segIndex)?.state {
        case .beforeFirst?:
            return e.li(["未到首班", "未到首班", "Before first train"])
        case .unknown?:
            return e.unknownTimeText()
        default:
            return t("trip.transfer")
        }
    }

    func tripFmtTime(_ ms: Double) -> String {
        let d = Date(timeIntervalSince1970: ms / 1000)
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    /// Route being ridden while a trip is active — the web
    /// line-map trace sync (TransferHosting) reads it on
    /// trip start so the map page can mark the trip route.
    var activeTripRoute: RouteOption? { tripActive ? tripRoute : nil }

    /// Route to mark on the line map as the selected one
    /// (user 2026-12-03: picking a route marks it on the
    /// line-map page without starting a trip). B46 (user
    /// 2026-12-17 iPad screenshot 「为什么没有规划路线？」:
    /// endpoints marked on the 配线图 but no route trace):
    /// the trace used to require detailOpen, so it vanished
    /// whenever the user went to the map from the results
    /// page (search now lands there, detail closed) or the
    /// SwiftUI teardown wrote detailOpen=false on the tab
    /// switch. The selected planned route now stays marked
    /// while it exists — endpoint edits, cancel and city
    /// switches clear routeResult, which clears the marking
    /// through the sync calls.
    var mapSelectedRoute: RouteOption? {
        // B07: while a trip runs the map traces the trip route,
        // not a browsed second route.
        if tripActive, let t = tripRoute { return t }
        return routeResult
    }

    var currentTripInfo: TransferEngine.TripInfo? {
        // B07: an active trip reads its snapshot route; the
        // arrived card (trip ended itself) reads routeResult.
        guard let e = engine,
              let r = tripActive ? tripRoute : routeResult,
              let idx = pageTripIdx, !r.stations.isEmpty else { return nil }
        if !tripActive {
            // Auto-arrived card (trip ended itself at the last
            // station; pageTripIdx kept for 已到达目的地).
            return e.tripInfo(route: r, pageTripIdx: idx)
        }
        let p = currentProgress()
        let seg = (p.segIndex >= 0 && p.segIndex < r.segments.count)
            ? r.segments[p.segIndex] : nil
        return TransferEngine.TripInfo(
            next: p.done ? nil : r.stations[min(max(0, p.cur + 1), r.stations.count - 1)],
            current: r.stations[min(max(0, p.cur), r.stations.count - 1)],
            remainStops: p.remaining,
            remainMin: p.remainMin,
            arrived: p.done,
            awaitingBoarding: p.awaitingBoarding,
            nextLineName: seg.map { e.lineName($0.name, $0.line) } ?? "",
            segIndex: p.segIndex)
    }

    // MARK: Nearby (web requestNearbyStations/showNearbyStations/nearbyError)

    func requestNearby() {
        nearbyMsg = ""
        nearbyList = []
        nearbyNote = ""
        nearbyLoading = true
        bridge?.transferRequestNearbyLocation()
    }

    func didReceiveLocation(lat: Double, lng: Double) {
        nearbyLoading = false
        userLat = lat
        userLng = lng
        guard let e = engine else { return }
        let res = e.computeNearby(lat: lat, lng: lng)
        smartList = res.smartList
        nearbyList = res.nearbyList
        nearbyMsg = res.msg
        nearbyNote = res.note
    }

    func locationFailed(_ msg: String) {
        nearbyLoading = false
        nearbyMsg = msg.isEmpty ? t("tr.nearby.failed") : msg
    }

    // MARK: History (web saveSearchHistory/runHistory/delete/clear)

    func saveSearchHistory() {
        guard let fs = fromStation, let ts = toStation else { return }
        TransferHistory.record(&history, city: city, from: fs.n, to: ts.n)
    }

    var historyForCity: [SearchHistoryEntry] {
        // Display-only filter (user 2026-12-12): entries naming
        // stations absent from the current map's data set —
        // e.g. unopened 建设图 stations after switching to
        // 线路图/配线图/地图 — disappear, and reappear when
        // switching back to the 建设图. Stored history is
        // never deleted by a map switch.
        guard let e = engine else { return [] }
        return history.filter {
            $0.city == city
                && e.data.stationByName[$0.from] != nil
                && e.data.stationByName[$0.to] != nil
        }
    }

    func runHistory(_ item: SearchHistoryEntry) {
        if item.city != city {
            pendingHistoryRun = item
            bridge?.transferPickCity(item.city)
            return
        }
        guard let e = engine else {
            pendingHistoryRun = item
            return
        }
        guard let fs = e.resolveStation(item.from), let ts = e.resolveStation(item.to) else {
            routeError = t("tr.err.nocity")
            return
        }
        fromStation = fs; fromQuery = e.stName(fs)
        toStation = ts; toQuery = e.stName(ts)
        doSearch()
    }

    func deleteHistoryItem(_ item: SearchHistoryEntry) {
        guard let i = history.firstIndex(of: item) else { return }
        history.remove(at: i)
        TransferHistory.save(history)
    }

    func clearSearchHistory() {
        // Clear only the entries visible on the current map;
        // hidden unopened-station entries survive until the
        // 建设图 shows them again.
        let visible = Set(historyForCity)
        history = history.filter { !visible.contains($0) }
        TransferHistory.save(history)
    }

    // MARK: Deep link (subwaymotion://route)

    /// Cold-start deep-link race (Duo run#20 fix batch,
    /// 2026-12-19): route/island links can arrive before the
    /// engine is ready; cityDidChange then cleared the
    /// endpoints and nothing re-applied them (Siri/widget
    /// same path). Stash and replay from installEngine.
    var pendingDeepLinkRoute: (from: String, to: String, vias: [String])?

    func applyDeepLinkRoute(from: String, to: String, vias: [String] = []) {
        guard engine != nil, dataReady else {
            pendingDeepLinkRoute = (from, to, vias)
            return
        }
        if !from.isEmpty {
            fromQuery = from
            onQueryInput(.from)
        }
        if !to.isEmpty {
            toQuery = to
            onQueryInput(.to)
        }
        // Set AFTER onQueryInput (which clears vias on manual
        // edits) so the deep link's chain survives into doSearch.
        viaStations = vias
        guard !from.isEmpty, !to.isEmpty, let e = engine else { return }
        if e.resolveStation(from) != nil, e.resolveStation(to) != nil {
            doSearch()
        }
    }

    func showFastTransfer(_ r: RouteOption, _ i: Int) {
        guard let e = engine, let entry = e.fastTransferEntry(r, i) else { return }
        // A manual tag tap replaces any pending/queued
        // auto-pop cards with just this station's card.
        fastNoteToken += 1
        fastNoteQueue = []
        fastNote = FastNoteItem(station: e.stNameStr(entry.st), entry: entry)
    }

    /// Auto-pop (user 2026-12-16): opening a route detail
    /// that contains fast-transfer stations pops the
    /// 快速换乘 card directly — for EVERY station in the
    /// user-named fast-transfer table the route transfers
    /// at （苏州街 10↔16 included), one card per station in
    /// route order, each shown as the previous is
    /// dismissed. The table itself is unchanged: no entry
    /// is derived beyond the user-named ones. The short
    /// delay lets the detail push animation finish first;
    /// the token + detail/route guards drop the pop if the
    /// user backs out or picks another route meanwhile.
    func presentFastTransferNotes(for r: RouteOption) {
        guard let e = engine else { return }
        var items: [FastNoteItem] = []
        var seen = Set<String>()
        for i in r.segments.indices.dropFirst() {
            guard let entry = e.fastTransferEntry(r, i),
                  !seen.contains(entry.st) else { continue }
            seen.insert(entry.st)
            items.append(FastNoteItem(station: e.stNameStr(entry.st), entry: entry))
        }
        fastNoteToken += 1
        fastNoteQueue = []
        guard !items.isEmpty else { return }
        let token = fastNoteToken
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
            guard let self = self, self.fastNoteToken == token,
                  self.detailOpen, self.routeResult == r else { return }
            self.fastNoteQueue = Array(items.dropFirst())
            self.fastNote = items.first
        }
    }

    /// Alert dismissal: show the next queued fast-transfer
    /// card (after a beat, so SwiftUI finishes dismissing
    /// the current alert before presenting the next), or
    /// clear when the queue is empty / the detail is gone.
    func fastNoteDismissed() {
        guard !fastNoteQueue.isEmpty else {
            fastNote = nil
            return
        }
        let next = fastNoteQueue.removeFirst()
        fastNote = nil
        let token = fastNoteToken
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self = self, self.fastNoteToken == token,
                  self.fastNote == nil, self.detailOpen else { return }
            self.fastNote = next
        }
    }

    func clearFastTransferNotes() {
        fastNoteToken += 1
        fastNoteQueue = []
        fastNote = nil
    }
}

// MARK: - Shared bits

func transferColor(fromHex hex: String) -> Color {
    var h = hex.trimmingCharacters(in: .whitespaces)
    if h.hasPrefix("#") { h = String(h.dropFirst()) }
    if h.count == 3 {
        var out = ""
        for ch in h { out.append(ch); out.append(ch) }
        h = out
    }
    guard h.count == 6, let v = UInt32(h, radix: 16) else { return .gray }
    return Color(red: Double((v >> 16) & 0xff) / 255.0,
                 green: Double((v >> 8) & 0xff) / 255.0,
                 blue: Double(v & 0xff) / 255.0)
}

/// Per-city transit-app icon for the 一卡通 buttons — the same
/// App Store artwork the web inlines as transitIcon (web/*-icon.b64,
/// decoded by build.sh to TransitIcon<CITY>.png; Beijing =
/// yikatong-icon.b64). Falls back to the city logo when a city has
/// no app icon (Chengdu has no icon file, same as web; the fallback
/// is an original text badge, never an operator city logo). Sized 18pt on every page to
/// match the 中国铁路 button icon slot (user request 2026-11-29);
/// corner radius 0.23×size ≈ 4pt at 18pt.
struct TransitAppIcon: View {
    let city: String
    var size: CGFloat = 18
    var body: some View {
        if let img = UIImage(named: "TransitIcon" + city.uppercased()) {
            Image(uiImage: img)
                .resizable().scaledToFit()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.23, style: .continuous))
        } else {
            CityLogoImage(imageName: SettingsData.cities.first(where: { $0.key == city })?.logoImageName ?? "BeijingLogo", size: size, label: SettingsData.cities.first(where: { $0.key == city })?.nameHans, forceTextBadge: true)
        }
    }
}

/// Traveler icon before the route-detail destination label
/// （前往{站}（高速）/ airport label) — mirrors the web
/// .trd-dest-label img (18px, travelerIcon in dark /
/// travelerIconInk in light). Falls back to the SF symbol if the
/// bundled artwork is missing.
struct TravelerDestIcon: View {
    @Environment(\.colorScheme) private var colorScheme
    var body: some View {
        if let img = UIImage(named: colorScheme == .dark ? "TravelerIcon" : "TravelerIconInk") {
            Image(uiImage: img)
                .resizable().scaledToFit()
                .frame(width: 18, height: 18)
        } else {
            Image(systemName: "person.fill.turn.right")
                .foregroundColor(.secondary)
        }
    }
}

/// Fare-note icon before 预计 ¥X · 票价连续计费 — mirrors the web
/// .tr-fare img (18px, wallet artwork, same in both modes).
/// Falls back to the SF symbol if the bundled artwork is missing.
struct FareNoteIcon: View {
    var body: some View {
        if let img = UIImage(named: "FareIcon") {
            Image(uiImage: img)
                .resizable().scaledToFit()
                .frame(width: 18, height: 18)
        } else {
            Image(systemName: "banknote")
                .font(.subheadline)
        }
    }
}

/// Line badge in the official Beijing rectangular plate style
/// (user 2026-12-01; proportions re-measured against the
/// official badge grid 2026-12-02): line colour plate, NO
/// border (user 2026-12-02 final: 「不要边」), near-square
/// corners; numbered lines = dominant number left + 号线 /
/// Line N stacked right; named lines = Chinese name over
/// English, both centred. Font-size ratios follow the
/// official plates (number : 号线 : Line N ≈ 1 : 0.45 :
/// 0.25). Mirrors the web .ln-badge; name parts come from
/// badgeParts (never redrawn artwork). Two sizes:
/// field/suggestion (22pt number) and route-chain/chip (25pt).
/// A locked (pinned) line's badge carries a 2pt inset ring in
/// the badge's own text colour — white in dark mode so it stays
/// visible (26H03 style; ring removed 2026-12-02 with the badge
/// frames, restored the same day for the transfer page at the
/// user's request 「这里的选中框保留」). Callers that must not
/// show the ring (the 车站通长 line picker) pass
/// `lockedRing: false`. Mirrors the web .ln-badge.locked.
struct LineBadgeView: View {
    let parts: BadgeParts
    let colorHex: String
    let textHex: String
    var large: Bool = false
    var locked: Bool = false
    var lockedRing: Bool = true
    /// Which transparency slider drives this badge
    /// (C44): default 查询 (search / line-query lists);
    /// ride-home call sites pass .home, map station
    /// cards pass .map.
    var scope: LineBadgeScope = .query
    // Used only by the endpoint card as a fallback when three
    // ordinary numbered plates are a few points too wide.
    var compact: Bool = false
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var glass = GlassTintModel.shared

    var body: some View {
        let bg = transferColor(fromHex: colorHex)
        let fg = transferColor(fromHex: textHex)
        // B91 Duo folded (user 2026-12-18): long
        // letter badges (TML 屯馬綫 / TWL 荃灣綫)
        // shrink type + padding so the whole plate
        // fits the folded width without clipping;
        // numbered plates unchanged.
        let longLetter = parts.left.count >= 3
            && parts.left.allSatisfy { $0.isLetter }
        let numSize: CGFloat = longLetter
            ? (large ? 17 : 15) : (large ? 25 : (compact ? 20 : 22))
        // Official plate corner: one radius for every badge size
        // (web .ln-badge = 2px), never a capsule (2026-12-11
        // user: candidate badges showed mixed square/pill corners).
        let radius: CGFloat = 2
        Group {
            if parts.named && parts.top.isEmpty {
                // Named line （八通线 / 首都机场线 …): Chinese over
                // English, centred like the official plates.
                VStack(alignment: .center, spacing: 0) {
                    Text(parts.left)
                        .font(.system(size: large ? 18 : 16, weight: .bold))
                        .foregroundColor(fg)
                        .lineLimit(1)
                        .fixedSize()
                    if !parts.bottom.isEmpty {
                        Text(parts.bottom)
                            .font(.system(size: large ? 9.5 : 8.5, weight: .semibold))
                            .foregroundColor(fg.opacity(0.92))
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
            } else {
                HStack(spacing: large ? 5 : (compact ? 3 : 4)) {
                    if !parts.left.isEmpty {
                        Text(parts.left)
                            .font(.system(size: numSize, weight: .bold))
                            .foregroundColor(fg)
                            .lineLimit(1)
                            .fixedSize()
                    }
                    if parts.top.isEmpty {
                        if !parts.bottom.isEmpty {
                            Text(parts.bottom)
                                .font(.system(size: large ? 7 : 6, weight: .semibold))
                                .foregroundColor(fg.opacity(0.92))
                                .lineLimit(1)
                                .fixedSize()
                        }
                    } else if parts.named {
                        Text(parts.top)
                            .font(.system(size: numSize, weight: .bold))
                            .foregroundColor(fg)
                            .lineLimit(1)
                            .fixedSize()
                    } else {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(parts.top)
                                .font(.system(size: large ? 11 : 9, weight: .bold))
                                .foregroundColor(fg)
                                .lineLimit(1)
                                .fixedSize()
                            Text(parts.bottom)
                                .font(.system(size: large ? 7 : 6, weight: .semibold))
                                .foregroundColor(fg.opacity(0.92))
                                .lineLimit(1)
                                .fixedSize()
                        }
                    }
                }
            }
        }
        .padding(.horizontal, longLetter ? 5 : (large ? 8 : (compact ? 5 : 7)))
        // Fixed badge height (2026-12-16 user 宋家庄站卡:
        // 5/10号线 vs 亦庄线 badges rendered different
        // heights). Numbered and named plates share one
        // height per size; official shape/colours unchanged,
        // no border. Width stays content-sized.
        .frame(height: large ? 36 : 32)
        // 线路标识液态玻璃 (user 2026-12-21): single-layer
        // system liquid glass tinted with the line colour
        // (not particularly transparent, tint kept), plate
        // shape/text unchanged. Glass off / pre-26: the
        // official solid plate as before.
        .modifier(LineBadgeGlassPlate(
            bg: bg, radius: radius, glassOn: glass.enabled,
            scope: scope))
        .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay {
            if locked && lockedRing {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(colorScheme == .dark ? Color.white : fg, lineWidth: 2)
            }
        }
    }
}

/// Muse A/B experiment: one native tinted glass surface, matching
/// the original thin-edged plate. No solid underlay, rim mask, gradient,
/// overlay or additional stroke. The caller alone controls plate opacity;
/// official colour data, foreground text and selected-line ring are unchanged.
@available(iOS 27.0, *)
struct MuseNativeBadgeTestPlate<S: Shape>: View {
    let shape: S
    let color: Color

    var body: some View {
        shape.fill(Color.clear)
            .glassEffect(.regular.tint(color), in: shape)
            .clipShape(shape)
            .allowsHitTesting(false)
    }
}

/// Liquid-glass plate for line badges (user 2026-12-21
/// 线路标识液态玻璃): iOS 26 + glass on = system glass
/// tinted with the FULL line colour (tint alpha fixed
/// at 1, never scaled by a slider); otherwise the
/// solid official plate. One layer, no hand-built
/// backing/border/shadow — the glass shape itself is
/// the plate, drawn as the content's background so
/// the badge text / number / locked ring on top stay
/// fully opaque at every slider value.
struct LineBadgeGlassPlate: ViewModifier {
    let bg: Color
    let radius: CGFloat
    let glassOn: Bool
    /// Which transparency slider drives this plate
    /// (C44): 查询 / 主页 / 地图， default 查询.
    var scope: LineBadgeScope = .query
    @ObservedObject private var glass = GlassTintModel.shared
    @AppStorage(GlassSettings.nativeBadgeGlassTestKey)
    private var nativeBadgeGlassTest = false
    func body(content: Content) -> some View {
        // C72: the 标识玻璃 switch (badgeGlassEnabled)
        // gates THIS plate — on = tinted glass, off =
        // solid official plate below. General buttons
        // no longer follow it (see generalGlassOn).
        if #available(iOS 26.0, *), glassOn,
           glass.badgeGlassEnabled, !glass.partialOff, !glass.isSnapshotInactive {
            // C66: iOS 26 partial-off must also cover the numerous
            // search/list badges; minute circles alone left search crashing.
            // C45 (user 2026-12-21 11:27 「是改透明度
            // 不是染色」; C44 device: query badges all
            // washed out, white text unreadable). Two
            // C44 root causes, both fixed here:
            // (1) Direction was inverted against the
            //     page footnote （数值越大越不透明）:
            //     opacity was 1 - 0.5 * value, so
            //     pushing the slider up to make badges
            //     more opaque faded them to 50%. Now
            //     0% = most transparent, 100% = opaque,
            //     same reading as the 总/通用 sliders.
            // (2) .opacity sat on the WHOLE badge
            //     (glass + tint + text) and the tint
            //     itself was diluted to 0.75, so over
            //     the white list the effective colour
            //     was ~0.75 * 0.5 of the line colour
            //     with half-faded white text on top.
            // Now the tint is the line colour at full
            // strength, fixed; the slider moves only
            // the glass plate's own alpha, in a high
            // floor range (0.68 at 0% … 1.0 at 100%)
            // so the colour depth and the opaque text
            // stay readable at 0/50/100 — only the
            // see-through feel changes.
            // C75 (user 2026-12-25 地图标识玻璃太透、
            // 颜色变浅）: the MAP scope's floor rises to
            // 0.85 (0.85 at 0% … 1.0 at 100%, matching
            // realMapBadgePlateAlpha) — opacity only,
            // tint strength/hue unchanged, slider still
            // moves the plate. 查询/主页 scopes keep
            // the shipped 0.68 floor.
            let value = glass.badgeTransparency(scope: scope)
            // 26D04 (user 2026-12-28 前台标识颜色有问题，
            // 标识都有问题）: foreground .regular glass
            // darkened/desaturated every badge against
            // its solid snapshot colour (22 pink sampled
            // ~#B0909B foreground vs ~#F0C3D2 in the
            // app-switcher preview). Badge plates now
            // use .clear glass (below) and a 0.90 alpha
            // floor in every scope, so the official
            // line colour reads in the foreground; the
            // slider still moves opacity only
            // (0.90 at 0% … 1.0 at 100%), tint/text
            // unchanged.
            let plateAlpha = 0.90 + 0.10 * Double(value)
            let shape = RoundedRectangle(
                cornerRadius: radius, style: .continuous)
            // 26D05 (user 2026-12-29 前台颜色更错 +
            // 就用玻璃染色 + 标识确实应该用官方颜色）:
            // D04's full-strength .clear tint rendered
            // far more saturated than the official
            // plate (22 sampled ~#D72E4B foreground vs
            // ~#ECC4CD official/preview; 14 ~#9C5448
            // vs ~#CEA9A3). Keep native glass tinted
            // with the official line colour, but at
            // low strength over the official-colour
            // plate, so the foreground reads as the
            // official light plate with glass sheen —
            // neither oversaturated nor washed out.
            // Switch OFF (else branch) = solid official
            // plate, no glass/tint. Slider moves only
            // plateAlpha; tint strength/text fixed.
            // 26D07 (user 2026-12-30 玻璃效果消失 + 是):
            // D06's flat sheen was too faint. Restore a
            // clear glass feel WITHOUT native glassEffect
            // (its specular outer ring + lightening were
            // the earlier faults): full-strength official
            // plate, stronger clipped inner top light,
            // diagonal sheen and bottom refraction, plus
            // an inset (inside-the-shape) edge gradient.
            // Nothing is drawn outside the shape, so no
            // outer ring; overlays are translucent light
            // only, official colour is not washed out.
            // Slider still moves only plateAlpha.
            content.background {
                if #available(iOS 27.0, *), GlassSettings.supportsNativeBadgeGlassTest && nativeBadgeGlassTest {
                    MuseNativeBadgeTestPlate(shape: shape, color: bg)
                        .opacity(plateAlpha)
                } else {
                    ZStack {
                        shape.fill(bg)
                        shape.fill(LinearGradient(
                            colors: [Color.white.opacity(0.18),
                                     Color.white.opacity(0.05),
                                     Color.white.opacity(0)],
                            startPoint: .top,
                            endPoint: .center))
                            .padding(1)
                        shape.fill(LinearGradient(
                            colors: [Color.white.opacity(0),
                                     Color.white.opacity(0.08),
                                     Color.white.opacity(0)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing))
                            .padding(1)
                        shape.fill(LinearGradient(
                            colors: [Color.black.opacity(0),
                                     Color.black.opacity(0.07)],
                            startPoint: .center,
                            endPoint: .bottom))
                            .padding(1)
                        shape.strokeBorder(LinearGradient(
                            colors: [Color.white.opacity(0.28),
                                     Color.white.opacity(0.04),
                                     Color.black.opacity(0.09)],
                            startPoint: .top,
                            endPoint: .bottom), lineWidth: 1)
                            .padding(0.5)
                    }
                    .opacity(plateAlpha)
                }
            }
        } else {
            content
                .background(bg, in: RoundedRectangle(
                    cornerRadius: radius, style: .continuous))
                .clipShape(RoundedRectangle(
                    cornerRadius: radius, style: .continuous))
        }
    }
}

/// Badge-only buttons keep the official plate shape: without an
/// explicit border shape the system button can morph/clip its
/// label to the default capsule on newer iOS, which made some
/// candidate-list badges render pill-shaped while others stayed
/// square (2026-12-11 user screenshot). iOS 16 has no
/// buttonBorderShape; the badge's own clipShape covers it there.
struct LineBadgeButtonShape: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.buttonBorderShape(.roundedRectangle(radius: 2))
        } else {
            content
        }
    }
}

/// Badge rows for the fields card / suggestion list, packed
/// into explicit rows by estimated badge width (2026-12-07,
/// user: 「就不能把竖项的做大一点吗」 — taller card, badges
/// fully expanded over two rows, no sideways scrolling).
/// MapBadgeFlowLayout cannot be used here: inside these
/// HStacks its sizeThatFits proposal width kept disagreeing
/// with its placement bounds.width, so it measured one row
/// and placed two, drawing the second row below the card
/// over the search button (four device reports; maxWidth,
/// height-lock, width-pinning and single-row scrolling all
/// superseded). Here the row split is computed from the
/// measured column width and each badge's estimated width
/// (mirroring LineBadgeView's fonts/padding), rendered as a
/// plain VStack of HStacks, so the reported height always
/// contains every badge. Height follows the actual packed
/// row count (minRows is only a floor): the fields card
/// stays at its original height with no station / one badge
/// row and expands (animated) only when badges need a
/// second row (2026-12-07 user 「卡片恢复原高，徽章不
/// 溢出就行」/「能不能改展开卡片」, superseding the
/// always-reserve-two-rows tall card).
// iOS 26 layout-isolation test: one set of actual badge subviews,
// cached intrinsic measurements, one deterministic row-packing rule.
// No GeometryReader -> @State -> new rows -> new card height cycle.
private struct TransferStableBadgeLayout: Layout {
    var spacing: CGFloat
    var minRows: Int
    private let rowHeight: CGFloat = 36
    private let rowSpacing: CGFloat = 6

    init(spacing: CGFloat, minRows: Int) {
        self.spacing = spacing
        self.minRows = minRows
    }

    struct Cache {
        var sizes: [CGSize]
    }

    func makeCache(subviews: Subviews) -> Cache {
        Cache(sizes: subviews.map { $0.sizeThatFits(.unspecified) })
    }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        cache = makeCache(subviews: subviews)
    }

    private struct Plan {
        var origins: [CGPoint]
        var width: CGFloat
        var height: CGFloat
    }

    private func plan(sizes: [CGSize], proposedWidth: CGFloat?) -> Plan {
        guard !sizes.isEmpty else {
            return Plan(origins: [], width: 0, height: 0)
        }
        let naturalWidth = sizes.reduce(CGFloat.zero) { $0 + $1.width }
            + CGFloat(max(0, sizes.count - 1)) * spacing
        // Never advertise a width smaller than one intrinsic badge.
        // This gives the enclosing row a useful minimum-width proposal.
        let widest = sizes.map { $0.width }.max() ?? 0
        let width = proposedWidth.flatMap { $0.isFinite ? max($0, widest) : nil }
            ?? naturalWidth
        var origins: [CGPoint] = []
        var x: CGFloat = 0
        var row = 0
        for size in sizes {
            if x > 0, x + size.width > width + 0.01 {
                row += 1
                x = 0
            }
            let y = CGFloat(row) * (rowHeight + rowSpacing)
                + (rowHeight - size.height) / 2
            origins.append(CGPoint(x: x, y: y))
            x += size.width + spacing
        }
        let count = max(minRows, row + 1)
        return Plan(origins: origins, width: width,
                    height: CGFloat(count) * rowHeight
                        + CGFloat(count - 1) * rowSpacing)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews,
                      cache: inout Cache) -> CGSize {
        if cache.sizes.count != subviews.count {
            updateCache(&cache, subviews: subviews)
        }
        let packed = plan(sizes: cache.sizes, proposedWidth: proposal.width)
        return CGSize(width: packed.width, height: packed.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize,
                       subviews: Subviews, cache: inout Cache) {
        if cache.sizes.count != subviews.count {
            updateCache(&cache, subviews: subviews)
        }
        let packed = plan(sizes: cache.sizes, proposedWidth: bounds.width)
        for (index, subview) in subviews.enumerated() {
            let point = packed.origins[index]
            subview.place(at: CGPoint(x: bounds.minX + point.x,
                                      y: bounds.minY + point.y),
                          anchor: .topLeading,
                          proposal: ProposedViewSize(cache.sizes[index]))
        }
    }
}

struct TransferBadgeRows: View {
    struct Item: Identifiable {
        let key: String
        let parts: BadgeParts
        let colorHex: String
        let textHex: String
        let locked: Bool
        var id: String { key }
    }

    let items: [Item]
    var minRows: Int = 1
    /// Both call sites are on the ride home (fields-card
    /// badges + suggestion badges), so 主页透明度 drives
    /// them (C44).
    var scope: LineBadgeScope = .home
    /// Fields-card badges are display-only (2026-12-31
    /// user: 去掉点击线路标识）; suggestion badges keep
    /// tap-to-pick-line.
    var tappable: Bool = true
    // Only the departure/arrival card uses the deterministic
    // one-row candidates. Suggestions keep their previous flow.
    var preferSingleRow: Bool = false
    let onTap: (String) -> Void
    @State private var columnWidth: CGFloat =
        max(160, DuoLayout.windowWidth - 150)

    private static func textWidth(_ s: String, size: CGFloat,
                                  weight: UIFont.Weight) -> CGFloat {
        (s as NSString).size(withAttributes: [
            .font: UIFont.systemFont(ofSize: size, weight: weight)
        ]).width
    }

    // Estimated LineBadgeView width: padding per side plus
    // the text block, +2pt safety so a row never packs
    // tighter than it renders. Shared with the suggestion
    // list and route detail, which stack their secondary
    // text under a wide badge (e.g. 大兴机场线-京雄快线）
    // instead of letting the row overflow both screen edges
    // (user 2026-12-13 screenshot).
    static func estimatedWidth(_ p: BadgeParts,
                               large: Bool = false) -> CGFloat {
        let numSize: CGFloat = large ? 25 : 22
        let gap: CGFloat = large ? 5 : 4
        let content: CGFloat
        if p.named && p.top.isEmpty {
            content = max(textWidth(p.left, size: large ? 18 : 16, weight: .bold),
                          textWidth(p.bottom, size: large ? 9.5 : 8.5, weight: .semibold))
        } else if p.top.isEmpty {
            content = textWidth(p.left, size: numSize, weight: .bold)
                + (p.bottom.isEmpty ? 0
                   : gap + textWidth(p.bottom, size: large ? 7 : 6, weight: .semibold))
        } else if p.named {
            content = textWidth(p.left, size: numSize, weight: .bold) + gap
                + textWidth(p.top, size: numSize, weight: .bold)
        } else {
            content = textWidth(p.left, size: numSize, weight: .bold) + gap
                + max(textWidth(p.top, size: large ? 11 : 9, weight: .bold),
                      textWidth(p.bottom, size: large ? 7 : 6, weight: .semibold))
        }
        // +4pt safety over the 7+7 (8+8 large) padding:
        // SwiftUI text can measure a hair wider than
        // UIFont, and a row packed even 1pt over the
        // column overflowed/clipped the first badge's
        // left edge (C45 人民大学 4号线-大兴线）.
        return content + (large ? 20 : 18)
    }

    private func badgeWidth(_ p: BadgeParts) -> CGFloat {
        Self.estimatedWidth(p)
    }

    private var rows: [[Item]] {
        let avail = max(columnWidth, 80)
        var result: [[Item]] = []
        var row: [Item] = []
        var used: CGFloat = 0
        for item in items {
            let w = badgeWidth(item.parts)
            if !row.isEmpty && used + 6 + w > avail {
                result.append(row)
                row = []
                used = 0
            }
            used += (row.isEmpty ? 0 : 6) + w
            row.append(item)
        }
        if !row.isEmpty { result.append(row) }
        return result
    }

    private var canCompactNumberedRow: Bool {
        (2...3).contains(items.count) && items.allSatisfy {
            !$0.parts.named && !$0.parts.left.isEmpty
                && $0.parts.left.allSatisfy { $0.isNumber }
                && !$0.parts.top.isEmpty
        }
    }

    @ViewBuilder
    private func badgeButton(_ item: Item, compact: Bool = false) -> some View {
        if tappable {
            Button {
                onTap(item.key)
            } label: {
                LineBadgeView(parts: item.parts,
                              colorHex: item.colorHex,
                              textHex: item.textHex,
                              locked: item.locked,
                              scope: scope,
                              compact: compact)
            }
            .buttonStyle(.plain)
            .modifier(LineBadgeButtonShape())
        } else {
            // D14: endpoint badges display-only.
            LineBadgeView(parts: item.parts,
                          colorHex: item.colorHex,
                          textHex: item.textHex,
                          locked: item.locked,
                          scope: scope,
                          compact: compact)
                .allowsHitTesting(false)
        }
    }

    private func singleRow(compact: Bool) -> some View {
        HStack(spacing: 4) {
            ForEach(items) { item in
                badgeButton(item, compact: compact)
            }
        }
        // ViewThatFits must compare the real, uncompressed
        // intrinsic badge widths, not a geometry/state estimate.
        .fixedSize(horizontal: true, vertical: false)
        .frame(height: 36)
        .transition(.identity)
    }

    var body: some View {
        if GlassSettings.isIOS26 {
            // D14/D15 isolation: one layout subtree per badge, no
            // ViewThatFits alternatives or measured-width state writes.
            // Three ordinary numbered plates use the already shipped
            // compact sizing on a phone; wider windows keep the full size.
            let compact = preferSingleRow && canCompactNumberedRow
                && items.count == 3 && DuoLayout.windowWidth < 440
            TransferStableBadgeLayout(spacing: preferSingleRow ? 4 : 6,
                                      minRows: minRows) {
                ForEach(items) { item in
                    badgeButton(item, compact: compact)
                        .transition(.identity)
                }
            }
            .clipShape(Rectangle().inset(by: -4))
        } else if preferSingleRow && !items.isEmpty {
            if canCompactNumberedRow {
                ViewThatFits(in: .horizontal) {
                    singleRow(compact: false)
                    singleRow(compact: true)
                    packedRows
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                // Wide named lines or genuinely narrow screens still
                // expand the card. No clipping or sideways scrolling.
                ViewThatFits(in: .horizontal) {
                    singleRow(compact: false)
                    packedRows
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            packedRows
        }
    }

    private var packedRows: some View {
        let packed = rows
        // No badges (no station picked yet) reserves no
        // height at all — the fields card stays compact
        // (2026-12-08 user red-circled the tall empty card);
        // minRows only floors a non-empty badge area, and
        // two packed rows still expand the card.
        let rowCount = packed.isEmpty ? 0 : max(minRows, packed.count)
        let totalHeight = rowCount == 0 ? 0
            : CGFloat(rowCount) * 36 + CGFloat(rowCount - 1) * 6
        return VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(packed.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 6) {
                    ForEach(row) { item in
                        badgeButton(item)
                    }
                }
                // Pin every row to the full column width,
                // leading-aligned (C45: 出发/到达 badge
                // rows must share one left edge, level
                // with the station name above — a row
                // narrower than the column was centred
                // by the VStack when its packed width
                // disagreed with the measured column,
                // indenting the 出发 row past 到达）.
                .frame(maxWidth: .infinity,
                       alignment: .leading)
                .frame(height: 36)
                // No fade on insert/remove (2026-12-18
                // user screenshot: tapping 取消 left the
                // 2/3/4/12 badges semi-transparent over
                // the fields card and the Search/Cancel
                // row): the default opacity removal
                // transition kept the cleared badges
                // painted at their old positions while
                // the card and buttons had already moved
                // up. Identity transition removes them
                // in the same frame as the clear.
                .transition(.identity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: totalHeight, alignment: .topLeading)
        // Clip to the (animating) badge area so badges
        // can never paint below it over Search/Cancel
        // while the card height settles — but expand
        // the clip 4pt on every side (C45): the plain
        // .clipped() cropped the first badge's glass
        // edge and its locked （选中） ring at the
        // column's left edge （人民大学 4号线 badge
        // left border missing / cut). 4pt of paint
        // room keeps the whole plate + ring visible
        // without letting a collapsing row paint a
        // full badge over Search/Cancel.
        .clipShape(Rectangle().inset(by: -4))
        // Animate expansion only: collapsing to no
        // badges (取消 / clear / typing the station
        // away) is instant, matching the Cancel
        // button's no-animation transaction — an
        // animated shrink is what left the residual
        // badges behind. 2 rows -> 1 still animates;
        // the removed row itself is identity above.
        .animation(rowCount == 0 ? nil
                   : .easeInOut(duration: 0.25),
                   value: rowCount)
        .background(GeometryReader { g in
            Color.clear
                .onAppear {
                    if abs(g.size.width - columnWidth) > 0.5 {
                        columnWidth = g.size.width
                    }
                }
                .onChange(of: g.size.width) { w in
                    if abs(w - columnWidth) > 0.5 { columnWidth = w }
                }
        })
    }
}

/// Solid card (26H08 user: glass only on the swap button, the
/// sort segmented control, the action row, and the detail
/// back/walk/一卡通 buttons — every card goes solid).
/// Two-level system colours like iOS Settings (user
/// 2026-12-13 「按设置这两个层级颜色做」): page =
/// systemGroupedBackground (light grey), card =
/// secondarySystemGroupedBackground (white in light, dark
/// grey in dark) — semantic colours, no hard-coded white,
/// dark mode keeps its dark card layer automatically.
/// Covers every card on the transfer page family: fields
/// card, suggestion panel, nearby/smart/history cards,
/// route cards, detail summary/timeline cards.
/// Search-history card (B97, user 2026-12-18): system
/// native single-layer Liquid Glass, no backing fill;
/// glass off / below iOS 26 = the solid card colour.
struct HistoryGlassCard: ViewModifier {
    var cornerRadius: CGFloat = 16
    func body(content: Content) -> some View {
        // 2026-12-19 (user): 乘车页仅按钮保留玻璃 — search
        // history card is a white solid card now.
        content.background(
            Color.metroWhiteCard,
            in: RoundedRectangle(cornerRadius: cornerRadius,
                                 style: .continuous))
    }
}

struct TransferSolidCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Color(uiColor: .secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// From/to fields card + suggestion panel: system .regular
/// glassEffect only, no backing fill under it (2026-12-17
/// 全 App 玻璃审计，用户「都是双层玻璃？」). Glass switched
/// off (or below iOS 26) = the solid card colour, unchanged.
/// English station name under a station-card/detail title,
/// only when the data carries one (see
/// TransferEngine.stationEnglishName) and it differs from
/// the title already shown.
struct StationEnglishSubtitle: View {
    let engine: TransferEngine
    let station: String
    var font: Font = .subheadline
    /// Station detail (nav-bar Chinese title, centred) passes
    /// .center so the English name sits centred directly
    /// under the Chinese title (user 2026-12-17); inline
    /// title rows keep the default leading alignment.
    var alignment: Alignment = .leading

    var body: some View {
        if let en = engine.stationEnglishName(station),
           en != engine.stNameStr(station) {
            Text(en)
                .font(font)
                .foregroundColor(.secondary)
                .multilineTextAlignment(alignment == .center ? .center : .leading)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: alignment)
        }
    }
}

struct TransferFieldsGlassCard: ViewModifier {
    var cornerRadius: CGFloat = 16
    /// B87 (user 2026-12-18 圈图「改成液态玻璃」): the
    /// from/to fields card and the four-entry actions card
    /// opt in; 26D18 the suggestion panel opts in too
    /// (user 「这也换成原生玻璃」). Every other big card
    /// stays solid.
    var liquidGlass: Bool = false
    @ObservedObject private var glass = GlassTintModel.shared

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if liquidGlass {
            // C45 (user 2026-12-21 11:19-11:20): 主页
            // 透明度 drives ONLY these home cards
            // （出发/到达+四入口融合卡，26D18 起含搜索
            // 建议卡） — C44 wired the
            // slider to the home badges alone, so at
            // 0% the cards stayed solid white. Search/
            // Cancel do NOT follow (user confirmed).
            // Slider reading matches the Liquid Glass
            // page footnote: 0% = most transparent,
            // 100% = opaque. The glass tint is the
            // card colour at the slider's alpha (fixed
            // hue, only see-through changes); content
            // (station names, icons, dividers, badges)
            // sits on top of the glass and stays fully
            // opaque. At 100% the card is the solid
            // white card again; glass switched off is
            // solid white at every value (2026-12-19
            // 关玻璃白卡 ruling unchanged). Single
            // system glass layer, no backing fill.
            let value = glass.badgeHomeTransparency
            if !glass.enabled || !glass.homeEnabled || glass.isSnapshotInactive || value >= 0.999 {
                content.background(Color.metroWhiteCard, in: shape)
            } else if #available(iOS 27.0, *) {
                content.glassEffect(
                    .regular.tint(
                        Color.metroWhiteCard.opacity(Double(value))),
                    in: shape)
            } else {
                // Pre-26: translucent card colour over
                // the grouped page background, floored
                // so the card edge never vanishes.
                content.background(
                    Color.metroWhiteCard.opacity(
                        0.3 + 0.7 * Double(value)),
                    in: shape)
            }
        } else {
            // 2026-12-18：大卡去玻璃改实色，按钮/分钟圈保留。
            content.background(Color(uiColor: .secondarySystemGroupedBackground),
                               in: shape)
        }
    }
}

/// 26D18 merged home card: a section inside the fused
/// fields+actions card carries NO surface of its own
/// (the merged card's single glass layer is the only
/// one — never glass on glass); standalone sections
/// keep the liquid-glass card surface as before.
struct MergedCardSectionSurface: ViewModifier {
    let embedded: Bool
    func body(content: Content) -> some View {
        if embedded {
            content
        } else {
            content.modifier(TransferFieldsGlassCard(
                cornerRadius: 26, liquidGlass: true))
        }
    }
}

/// Route-card keyboard focus (B10): .focusable() is iOS 17+;
/// on iOS 16 the card keeps its VoiceOver button semantics and
/// accessibility action, only keyboard focus is unavailable.
private struct RouteCardFocusable: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.focusable()
        } else {
            content
        }
    }
}

/// Native system button (glass on iOS 26+, bordered below) — the
/// 26F131 action-row / depart-button treatment. Kept ONLY on
/// the user-listed glass elements.
// Round button border: .buttonBorderShape(.circle) is iOS 17+; on iOS 16 the
// label already has an equal width/height frame, so clipping to a circle keeps
// the same round look.
private struct CircleButtonShape: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.buttonBorderShape(.circle)
        } else {
            content.clipShape(Circle())
        }
    }
}

/// Tinted-glass primary-action colour by city logo
/// (user 2026-12-13 "这个染色玻璃搜索的颜色应该根据城市
/// 的logo决定"): dominant saturated colour sampled from
/// each city's bundled logo image (web/<city>/logo.b64,
/// Beijing web/beijing-logo.b64), then darkened in 0.92
/// steps until white-label contrast reached >= 7:1, so
/// bright logos (Taiyuan orange, Shenyang gold, Macau
/// teal) stay readable as tinted glass in both
/// appearances. Hue is the logo's; only depth changes.
/// 2026-12-15 user "稍微浅一点" (Shenyang gold too deep):
/// every city scaled back up to ~6:1 white-label contrast
/// — one step lighter, hue unchanged, white label still
/// clearly readable in both appearances.
/// Unknown city falls back to the previous deep blue.
enum CityLogoTint {
    static func color(for city: String) -> Color {
        table[city] ?? TransferActionButtonStyle.deepBlue
    }
    private static let table: [String: Color] = [
        "bj": Color(red: 0 / 255, green: 96 / 255, blue: 203 / 255),
        "sy": Color(red: 134 / 255, green: 91 / 255, blue: 0 / 255),
        "sh": Color(red: 202 / 255, green: 0 / 255, blue: 8 / 255),
        "hb": Color(red: 196 / 255, green: 28 / 255, blue: 25 / 255),
        "dl": Color(red: 12 / 255, green: 101 / 255, blue: 179 / 255),
        "jh": Color(red: 197 / 255, green: 26 / 255, blue: 28 / 255),
        "cz": Color(red: 197 / 255, green: 26 / 255, blue: 19 / 255),
        "cq": Color(red: 22 / 255, green: 115 / 255, blue: 60 / 255),
        "cc": Color(red: 194 / 255, green: 33 / 255, blue: 30 / 255),
        "sz": Color(red: 26 / 255, green: 115 / 255, blue: 56 / 255),
        "cd": Color(red: 13 / 255, green: 97 / 255, blue: 194 / 255),
        "qd": Color(red: 12 / 255, green: 115 / 255, blue: 65 / 255),
        "sjz": Color(red: 27 / 255, green: 114 / 255, blue: 49 / 255),
        "tj": Color(red: 198 / 255, green: 22 / 255, blue: 21 / 255),
        "wx": Color(red: 198 / 255, green: 21 / 255, blue: 24 / 255),
        "ly": Color(red: 197 / 255, green: 27 / 255, blue: 26 / 255),
        "dg": Color(red: 27 / 255, green: 114 / 255, blue: 54 / 255),
        "ty": Color(red: 142 / 255, green: 87 / 255, blue: 9 / 255),
        "nt": Color(red: 194 / 255, green: 34 / 255, blue: 23 / 255),
        "lz": Color(red: 6 / 255, green: 97 / 255, blue: 197 / 255),
        "hhht": Color(red: 12 / 255, green: 94 / 255, blue: 207 / 255),
        "tz": Color(red: 199 / 255, green: 21 / 255, blue: 20 / 255),
        "gz": Color(red: 200 / 255, green: 17 / 255, blue: 23 / 255),
        "nj": Color(red: 196 / 255, green: 29 / 255, blue: 28 / 255),
        "wh": Color(red: 36 / 255, green: 98 / 255, blue: 186 / 255),
        "hz": Color(red: 198 / 255, green: 25 / 255, blue: 23 / 255),
        "zz": Color(red: 124 / 255, green: 94 / 255, blue: 48 / 255),
        "xa": Color(red: 198 / 255, green: 22 / 255, blue: 21 / 255),
        "su": Color(red: 21 / 255, green: 101 / 255, blue: 175 / 255),
        "hf": Color(red: 198 / 255, green: 20 / 255, blue: 19 / 255),
        "jn": Color(red: 27 / 255, green: 102 / 255, blue: 170 / 255),
        "cs": Color(red: 15 / 255, green: 101 / 255, blue: 181 / 255),
        "fz": Color(red: 29 / 255, green: 115 / 255, blue: 52 / 255),
        "km": Color(red: 21 / 255, green: 103 / 255, blue: 170 / 255),
        "nc": Color(red: 197 / 255, green: 26 / 255, blue: 25 / 255),
        "hk": Color(red: 189 / 255, green: 45 / 255, blue: 26 / 255),
        "xz": Color(red: 193 / 255, green: 37 / 255, blue: 28 / 255),
        "xm": Color(red: 197 / 255, green: 25 / 255, blue: 32 / 255),
        "wuhu": Color(red: 21 / 255, green: 99 / 255, blue: 183 / 255),
        "wz": Color(red: 194 / 255, green: 33 / 255, blue: 31 / 255),
        "wlmq": Color(red: 27 / 255, green: 100 / 255, blue: 176 / 255),
        "sx": Color(red: 189 / 255, green: 42 / 255, blue: 29 / 255),
        "nb": Color(red: 22 / 255, green: 100 / 255, blue: 177 / 255),
        "nn": Color(red: 23 / 255, green: 105 / 255, blue: 156 / 255),
        "gy": Color(red: 51 / 255, green: 100 / 255, blue: 170 / 255),
        "fs": Color(red: 197 / 255, green: 23 / 255, blue: 30 / 255),
        "chuzhou": Color(red: 0 / 255, green: 104 / 255, blue: 168 / 255),
        "mo": Color(red: 9 / 255, green: 111 / 255, blue: 113 / 255),
    ]
}

/// Exact-geometry native glass capsule for the search row:
/// glassEffect drawn on the fixed-size label (deep-blue
/// tinted for Search, plain for Cancel), so the capsule
/// bounds are the frame bounds. Below iOS 26, material /
/// deep-blue fill in the same capsule.
private struct SearchRowGlassCapsule: ViewModifier {
    var prominentBlue: Bool
    var tint: Color = TransferActionButtonStyle.deepBlue
    @ObservedObject private var glass = GlassTintModel.shared
    func body(content: Content) -> some View {
        if #available(iOS 27.0, *), glass.enabled, !glass.isSnapshotInactive {
            if prominentBlue {
                // No .interactive(): its press morph made
                // Search/Cancel jump/misalign on tap
                // (user 2026-12-19); fixed geometry only.
                content.glassEffect(
                    .regular.tint(tint), in: Capsule())
            } else {
                content.glassEffect(.regular, in: Capsule())
            }
        } else if prominentBlue {
            content.background(tint, in: Capsule())
        } else {
            content.background(Color.metroWhiteCard, in: Capsule())
        }
    }
}

/// Glass container for the Search/Cancel pair (2026-12-18
/// 取消跳没）: Apple expects sibling glassEffects that move
/// together to live in one GlassEffectContainer so their
/// shapes are tracked as a group across layout changes.
/// Merge spacing 4pt is below the row's 12pt gap, so the
/// two capsules stay separate. Below iOS 26 the row renders
/// as-is (material / tint fill from SearchRowGlassCapsule).
private struct SearchRowGlassContainer<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        if #available(iOS 27.0, *) {
            GlassEffectContainer(spacing: 4) { content() }
        } else {
            content()
        }
    }
}

/// Move the Search/Cancel row as ONE geometry group
/// (C45, user 2026-12-21 11:56: 搜索之后点取消时跳，
/// 取消钮静态下沉与搜索钮不对齐）. Root cause chain:
/// tapping 取消 after a search clears both stations,
/// the badge rows collapse and the fields card shrinks
/// in the button's no-animation transaction, so the
/// row's layout position jumps up instantly — but the
/// two sibling glassEffects (tinted Search, plain
/// Cancel, no GlassEffectContainer since the 26C29
/// iOS 26.5 crash defence removed it, no glass IDs)
/// were tracked/animated by the system independently,
/// so the plain Cancel capsule lagged/sank below the
/// Search capsule instead of moving with it.
/// geometryGroup() makes the row's children share one
/// geometry pass: both capsules keep the same height,
/// baseline and position through the collapse, with
/// no per-shape morph. Below iOS 17 the row is as-is
/// (material/solid capsules never had the lag).
private struct SearchRowGeometryGroup: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.geometryGroup()
        } else {
            content
        }
    }
}

/// Stable glass identity for one Search/Cancel capsule, so
/// the system keeps tracking the same glass shape when the
/// row shifts up instantly on 取消 (badge rows collapse in
/// the button's no-animation transaction) instead of
/// dropping the plain-glass Cancel shape.
private struct SearchRowGlassID: ViewModifier {
    let id: String
    let namespace: Namespace.ID
    func body(content: Content) -> some View {
        if #available(iOS 27.0, *) {
            content.glassEffectID(id, in: namespace)
        } else {
            content
        }
    }
}

/// Blue-tinted system Liquid Glass thumb for the wide
/// route-sort sliding control (user 2026-12-17
/// 「原生玻璃滑动」+「缩小」): iOS 26+
/// `.regular.tint(.blue).interactive()`, single layer,
/// no backing plate/track under it; follows the one-tap
/// glass switch — off / below iOS 26 = solid blue,
/// white label unchanged. Same pattern as the timetable
/// day-type thumb.
private struct SortThumbGlass: ViewModifier {
    @ObservedObject private var glass = GlassTintModel.shared
    func body(content: Content) -> some View {
        if #available(iOS 27.0, *), glass.enabled, !glass.isSnapshotInactive {
            content.glassEffect(.regular.tint(.blue).interactive(),
                                in: Capsule())
        } else {
            content.background(Color.blue, in: Capsule())
        }
    }
}

/// The departure/arrival dot shares the snapshot fallback without
/// rebuilding the home page or its station picker.
private struct TransferEndpointDot: View {
    let isFrom: Bool
    @ObservedObject private var glass = GlassTintModel.shared

    var body: some View {
        let color = isFrom
            ? Color(red: 0x22 / 255, green: 0xA0 / 255, blue: 0x6B / 255)
            : Color(red: 0xE5 / 255, green: 0x48 / 255, blue: 0x4D / 255)
        if #available(iOS 27.0, *), glass.enabled, !glass.isSnapshotInactive {
            Circle().fill(Color.clear)
                .glassEffect(.regular.tint(color.opacity(0.55)), in: Circle())
        } else {
            Circle().fill(color)
        }
    }
}

struct TransferActionButtonStyle: ViewModifier {
    // 2026-12-13 用户定案「都改原生」: every button using
    // this style — 乘车页四钮、交换钮、步行钮、路线详情
    // 五钮、行程按钮（确认上车/结束行程）— is the system
    // .glass button style on iOS 26+ (capsule border, or
    // .circle for nativeCircle round buttons; same as
    // NativeGlassCapsule/CircleButtonStyle). System glass
    // does not follow the App's Liquid Glass slider tint.
    // nativeGlass is kept for call-site compatibility; all
    // call sites are native now. Older systems fall back to
    // .bordered.
    var nativeGlass: Bool = true
    var nativeCircle: Bool = false
    // Blue tinted native glass (user 2026-12-13
    // "能不能做蓝色原生染色玻璃？"): primary actions
    // （搜索 / 找集结点） use the system's .glassProminent
    // style tinted blue — real tinted Liquid Glass with a
    // white label, not the plain .glass + accent tint that
    // rendered as a deep-blue solid capsule. Below iOS 26
    // the counterpart is .borderedProminent (blue fill,
    // white label).
    // Deep blue tint (user 2026-12-13 "染色按钮能做成深蓝
    // 色吗？"): system .blue rendered bright sky-blue on
    // device; #0B3D91 keeps the tinted-glass look deep
    // with a white label in both appearances.
    static let deepBlue = Color(red: 0x0B / 255,
                                green: 0x3D / 255,
                                blue: 0x91 / 255)
    var prominentBlue: Bool = false
    var tint: Color = TransferActionButtonStyle.deepBlue
    @ObservedObject private var glass = GlassTintModel.shared

    func body(content: Content) -> some View {
        // C75: the tinted .glassProminent primary button
        // falls back to solid .borderedProminent (below)
        // in the app-switcher snapshot so its colour
        // survives; plain untinted .glass buttons keep
        // system glass.
        if #available(iOS 27.0, *), glass.enabled,
           !(prominentBlue && glass.isSnapshotInactive) {
            if prominentBlue {
                content
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.capsule)
                    .tint(tint)
            } else if nativeCircle {
                content
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
            } else {
                content
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
            }
        } else if prominentBlue {
            content
                .buttonStyle(.borderedProminent)
                .tint(tint)
        } else {
            content.buttonStyle(.bordered)
        }
    }
}

/// Header pill glass (user 2026-12-08 "上面如果改成液态玻璃"
/// → "加"; 2026-12-13 定案换系统原生玻璃): city pill uses
/// the system's own .glass button style with a capsule border
/// on iOS 26+ (same as NativeGlassCapsuleButtonStyle; system
/// glass does not follow the App's Liquid Glass slider tint).
/// Older systems fall back to the bordered capsule style.
private struct TransferHeaderGlassCapsule: ViewModifier {
    @ObservedObject private var glass = GlassTintModel.shared
    func body(content: Content) -> some View {
        if #available(iOS 27.0, *), glass.enabled {
            content
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
        } else if #available(iOS 17.0, *) {
            content
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
        } else {
            content
                .buttonStyle(.bordered)
                .clipShape(Capsule())
        }
    }
}

/// Solid system button (bordered on every OS) — the non-glass
/// counterpart for buttons outside the user's glass list.
struct TransferSolidButtonStyle: ViewModifier {
    func body(content: Content) -> some View {
        content.buttonStyle(.bordered)
    }
}

/// scrollBounceBehavior(.basedOnSize): no bounce while
/// content fits. The wrapper is the iOS 16.0 deployment
/// target's availability shim for the 16.4+ API (C82
/// 方案 1a — inlining it would not compile below 16.4);
/// applied to home / history / results / detail.
private struct NoBounceWhenFits: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 16.4, *) {
            content.scrollBounceBehavior(.basedOnSize)
        } else {
            content
        }
    }
}

/// C82 input card as its own subview (葳蕤方案 1d): typing
/// re-renders this card + the suggestion panel, not the
/// whole home column. Layout switches and focus arrive as
/// parameters/Binding; it never reads home @State.
struct TransferInputCardView: View {
    @EnvironmentObject var store: TransferStore
    @EnvironmentObject var settings: SettingsStore
    @FocusState.Binding var focused: TransferField?
    let foldChrome: Bool
    let duoTiledSecondary: Bool
    /// 26D18 (user 2027-01-01 「这个东西和上面融为
    /// 一体」): the four-entry row joins this card —
    /// homeColumn wraps fields + actions in ONE glass
    /// card, so the fields section drops its own card
    /// surface/clip and the merged card owns both.
    var embeddedInMergedCard: Bool = false

    var body: some View {
        #if DEBUG
        let _ = Self._printChanges()
        #endif
        return fieldsCard
    }

    // From/to fields card (web .tr-fields).
    private var fieldsCard: some View {
        ZStack(alignment: .trailing) {
            VStack(spacing: 0) {
                fieldRow(.from)
                Divider().padding(.leading, 66)
                fieldRow(.to)
            }
            .padding(.vertical, 8)
            .modifier(MergedCardSectionSurface(
                embedded: embeddedInMergedCard))
            // Nothing inside the card may paint outside
            // its rounded rect (2026-12-18 取消 badge
            // residue over Search/Cancel). The swap
            // button is a ZStack sibling, unaffected.
            // Embedded (26D18): the merged card clips
            // the whole fields+actions stack instead.
            .clipShape(RoundedRectangle(
                cornerRadius: embeddedInMergedCard ? 0 : 26,
                style: .continuous))
            Button {
                store.swapStations()
            } label: {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.footnote.weight(.semibold))
                    .frame(width: 22, height: 22)
            }
            .modifier(TransferActionButtonStyle(nativeGlass: true, nativeCircle: true))
            .modifier(CircleButtonShape())
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
            .padding(.trailing, 12)
            .accessibilityLabel(store.t("tr.swap"))
        }
    }

    private func fieldRow(_ which: TransferField) -> some View {
        let isFrom = which == .from
        let station = isFrom ? store.fromStation : store.toStation
        let pinned = isFrom ? store.fromLineKey : store.toLineKey
        let badgeItems: [TransferBadgeRows.Item] = {
            // B09: folded landscape results state drops the
            // badge rows (pinning stays available in portrait
            // / before searching); the endpoints stay editable.
            // Duo tiled layout does the same in the left
            // column (2026-12-18 mockup: station names only,
            // tight card); badge pinning remains available
            // whenever the secondary pane is closed.
            if foldChrome || duoTiledSecondary { return [] }
            guard let st = station, let e = store.engine else { return [] }
            return e.searchStationLines(st.n).map { ln in
                TransferBadgeRows.Item(key: ln.key, parts: e.badgeParts(ln),
                                       colorHex: ln.color, textHex: ln.text,
                                       locked: pinned == ln.key)
            }
        }()
        return HStack(alignment: .top, spacing: 10) {
            // 出发/到达点改玻璃 (user 2026-12-23): single-layer
            // native glass tinted green/red; solid fallback
            // pre-26 / glass off.
            TransferEndpointDot(isFrom: isFrom)
                .frame(width: 16, height: 16)
                // Dot centre on the 18pt text centre: the label
                // and the field share the same top (no top
                // padding on either), so their baselines match
                // (user 2026-12-15: 选择出发站/选择到达站与
                // 出发/到达不在一条线上 — the label's old 3pt
                // top padding pushed it 3pt below the field).
                .padding(.top, 4)
            Button {
                store.bridge?.transferOpenPick(isFrom ? "from" : "to")
            } label: {
                // Label at the SAME 18pt size as the input text
                // beside it (user 2026-12-02 "让他俩字体一样大");
                // semibold keeps the label role distinct. Column
                // sized to fit (From/To in English).
                // 26B03 (user 2026-12-15 "大小不一"): 出发 rendered
                // at ~2/3 size while 到达 was full 18pt — the
                // label was being compressed to its
                // minimumScaleFactor floor. No scale factor now,
                // the column is wide enough for the longest
                // label (Abfahrt/Ankunft), and fixedSize +
                // layoutPriority keep the HStack from squeezing
                // either row's label, so both stay 18pt.
                Text(store.t(isFrom ? "tr.depart" : "tr.arrive"))
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .frame(width: settings.effectiveLanguage.usesLatinNames ? 80 : 48, alignment: .leading)
            }
            .buttonStyle(.plain)
            .layoutPriority(1)
            VStack(alignment: .leading,
                   spacing: badgeItems.isEmpty ? 0 : 4) {
                HStack(spacing: 6) {
                    // C70 (user 2026-12-24): no x buttons;
                    // tapping a chosen station re-opens the
                    // picker to switch it. Typing still works
                    // when no station is chosen / editing.
                    if station != nil && focused != which {
                        Button {
                            focused = nil
                            store.suggestFor = nil
                            store.bridge?.transferOpenPick(
                                isFrom ? "from" : "to")
                        } label: {
                            Text(isFrom ? store.fromQuery
                                        : store.toQuery)
                                .font(.system(size: 18))
                                .foregroundColor(.primary)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity,
                                       alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .layoutPriority(1)
                    } else {
                        TextField(store.t(isFrom ? "tr.phFrom" : "tr.phTo"),
                                  text: Binding(
                                    get: { isFrom ? store.fromQuery : store.toQuery },
                                    set: { v in
                                        if isFrom { store.fromQuery = v } else { store.toQuery = v }
                                        store.onQueryInput(which)
                                    }))
                            .focused($focused, equals: which)
                            .font(.system(size: 18))
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .onSubmit { store.doSearch() }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .layoutPriority(1)
                    }
                }
                // Badge rows: card at original height by
                // default, expanding only when badges need a
                // second row (2026-12-07 user 「卡片恢复原高，
                // 徽章不溢出就行」/「能不能改展开卡片」;
                // supersedes the always-tall two-row card).
                // TransferBadgeRows packs rows itself and its
                // height follows the packed row count, so
                // 东直门's 首都机场线 expands the card and
                // sits inside it, never over the search button.
                TransferBadgeRows(items: badgeItems, minRows: 1,
                                  tappable: false,
                                  preferSingleRow: true) { _ in }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .layoutPriority(1)
            // Actual overlay exclusion: swap 44pt + trailing 12pt
            // + 4pt safety = 60pt. Row trailing padding (18pt)
            // and HStack spacing (10pt) already consume 28pt.
            // Reserve only the remaining 32pt, not another 44pt.
            Color.clear.frame(width: 32, height: 1)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, foldChrome ? 6 : 14)
    }
}

/// C82 suggestion panel as its own subview (1d): renders
/// the small store's published results; focus is a
/// Binding so picks resign through the home's FocusState.
struct TransferSuggestionPanelView: View {
    @EnvironmentObject var store: TransferStore
    @FocusState.Binding var focused: TransferField?
    let list: [TransferEngine.Suggestion]

    var body: some View {
        #if DEBUG
        let _ = Self._printChanges()
        #endif
        return suggestionPanel(list)
    }

    private func suggestionName(_ sug: TransferEngine.Suggestion,
                                width: CGFloat) -> some View {
        HStack(spacing: 5) {
            Text(store.engine?.stName(sug.st) ?? sug.st.n)
                .font(.body)
                .foregroundColor(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(width: width, alignment: .leading)
    }

    private func suggestionSubtitle(_ sug: TransferEngine.Suggestion) -> some View {
        Text(store.engine?.stSub(sug.st) ?? "")
            .font(.caption)
            .foregroundColor(.secondary)
            .lineLimit(1)
            .truncationMode(.tail)
            .minimumScaleFactor(0.7)
            .multilineTextAlignment(.trailing)
    }

    @ViewBuilder
    private func suggestionBadges(_ sug: TransferEngine.Suggestion) -> some View {
        if let e = store.engine {
            // Same self-packed badge rows as the fields card
            // (2026-12-07): wraps to a second row inside the
            // suggestion row instead of drawing outside it;
            // height follows the packed row count.
            TransferBadgeRows(
                items: sug.lines.map { ln in
                    TransferBadgeRows.Item(
                        key: ln.key,
                        parts: e.badgeParts(ln),
                        colorHex: ln.color,
                        textHex: ln.text,
                        locked: store.sugLineLocked(sug, lineKey: ln.key))
                },
                minRows: 1
            ) { key in
                store.pickSuggest(sug, lineKey: key)
                focused = nil
            }
        }
    }

    // One suggestion row. A wide badge group (merged
    // 大兴机场线-京雄快线 ≈196pt) cannot share the row with
    // the station name and English subtitle — the old single
    // HStack overflowed both screen edges, clipping the name
    // on the left and the subtitle on the right (user
    // 2026-12-13 screenshot). Wide rows stack: name +
    // subtitle on line 1, badges full-width on line 2.
    // Ordinary rows keep the one-line layout, with the
    // subtitle capped so it truncates instead of pushing
    // the badges out.
    private func suggestionRow(_ sug: TransferEngine.Suggestion,
                               nameColWidth: CGFloat) -> some View {
        let widths = store.engine.map { e in
            sug.lines.map { TransferBadgeRows.estimatedWidth(e.badgeParts($0)) }
        } ?? []
        let widest = widths.max() ?? 0
        let total = widths.reduce(0, +)
            + CGFloat(max(0, widths.count - 1)) * 6
        // Run #21 选站竖屏徽章竖排: a two-badge group
        // (~186pt estimated, e.g. 西单 1+4号线） stayed
        // in the one-line row, where the badge column
        // was squeezed to one badge wide and packed
        // vertically. Groups over 170pt stack (badges
        // full-width on line 2, horizontal); narrower
        // groups get their estimated width pinned so
        // the column can never squeeze below one row.
        let stacked = widest > 150 || total > 170
        return Group {
            if stacked {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        suggestionName(sug, width: nameColWidth)
                        Spacer(minLength: 4)
                        suggestionSubtitle(sug)
                            .frame(maxWidth: 240,
                                   alignment: .trailing)
                    }
                    suggestionBadges(sug)
                }
            } else {
                HStack(spacing: 8) {
                    suggestionName(sug, width: nameColWidth)
                    suggestionBadges(sug)
                        .frame(width: total + 8,
                               alignment: .leading)
                    Spacer(minLength: 4)
                    // English subtitle: was capped at
                    // 120pt (run #21 英文截断, e.g.
                    // Zhongguo Meishuguan (Na...); the
                    // widened panel + pinned badge width
                    // leave it up to 240pt, truncating
                    // only when the row truly runs out.
                    suggestionSubtitle(sug)
                        .frame(maxWidth: 240, alignment: .trailing)
                        .layoutPriority(1)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .contentShape(Rectangle())
        .onTapGesture {
            store.pickSuggest(sug, lineKey: nil)
            focused = nil
        }
    }

    // In-flow card: the page scroller owns its viewport, rather
    // than positioning another scroll view outside the fields card.
    private func suggestionPanel(_ list: [TransferEngine.Suggestion]) -> some View {
        // Fixed station-name column (user 2026-12-04: 徽章不齐 —
        // badges followed each row's name length): the column
        // takes the widest displayed name in this list (capped),
        // so every row's badge group starts at the same x. Long
        // names shrink via minimumScaleFactor instead of
        // truncating; the English subtitle stays right-aligned.
        let nameFont = UIFont.preferredFont(forTextStyle: .body)
        let nameColWidth = min(148, list.map {
            ((store.engine?.stName($0.st) ?? $0.st.n) as NSString)
                .size(withAttributes: [.font: nameFont]).width
        }.max() ?? 0) + 2
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(list, id: \.st.n) { sug in
                // Row taps choose the station; badge taps pin a line.
                suggestionRow(sug, nameColWidth: nameColWidth)
                if sug.st.n != list.last?.st.n {
                    Divider().padding(.leading, 14)
                }
            }
        }
        .frame(maxWidth: .infinity)
        // 26D18 (user 2027-01-01 「这也换成原生玻璃」):
        // suggestion panel joins the fields/actions
        // cards as single-layer native glass, same
        // gating (glass/home switch off, snapshot,
        // iOS 26 compat = solid card colour). Rows,
        // badges, dividers and taps unchanged; the
        // old drop shadow goes — native glass carries
        // its own edge/shadow, a second one reads as
        // a backing plate.
        .modifier(TransferFieldsGlassCard(
            cornerRadius: 26, liquidGlass: true))
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}

// MARK: - Transfer home

struct TransferHomeView: View {
    // Stable glass identities for the Search/Cancel capsules
    // (2026-12-18 user screenshot: tapping 取消 made the
    // Cancel capsule jump and vanish, Search left at half
    // width). The two plain/tinted glassEffects had no
    // container and no IDs, so when clearing the endpoints
    // collapsed the badge rows and the row moved up in a
    // no-animation transaction, the plain-glass Cancel shape
    // was not repainted at its new position.
    @Namespace private var searchRowGlassNS
    @EnvironmentObject var store: TransferStore
    @EnvironmentObject var settings: SettingsStore
    @EnvironmentObject var suggestStore: TransferSuggestStore
    @FocusState private var focused: TransferField?
    @State private var hideSuggestToken = 0
    // Measured home top-block height (fields card +
    // search row + actions row) for the Duo vertical
    // centring drop in homeColumn.
    // Seeded near the settled block height so the
    // first frame already drops close to centre
    // instead of jumping down after measuring.
    @State private var homeTopBlockHeight: CGFloat = 300
    // B09: measured page size drives the compact layout.
    // compactHeight = landscape phone (390pt tall): with
    // results up, the header and the auxiliary action row
    // fold away and the fields card drops its badge rows, so
    // the results scroller keeps room for at least one full
    // route card instead of the ~36pt sliver the fixed top
    // block used to leave. tightHeight = short portrait
    // (e.g. 320x568): only spacing tightens, nothing folds.
    @State private var pageHeight: CGFloat = 0
    // Seeded with the screen width so the iPad column below
    // is right on the first frame; the background measure
    // in body then keeps it at the real page width (split
    // view / rotation).
    @State private var pageWidth: CGFloat = DuoLayout.windowWidth
    // Search history lives in the header button's sheet
    // (user 2026-12-19: 搜索记录改到按钮里面，下方卡去掉).
    @State private var historyOpen = false
    private var compactHeight: Bool { pageHeight > 0 && pageHeight < 500 }
    // Cap the home form on unfolded landscape, but leave unfolded
    // portrait, folded phones and the tiled secondary panes alone.
    private var wideDuoHome: Bool {
        DuoLayout.isUnfolded(contentWidth: pageWidth)
            && DuoLayout.windowSize.width > DuoLayout.windowSize.height
    }

    private var padColumnWidth: CGFloat {
        if DuoLayout.isUnfolded(contentWidth: pageWidth) {
            let usableWidth = max(320, pageWidth
                - (DuoLayout.hasRightReserveColumn
                   ? 0 : DuoLayout.reserveColumnWidth))
            return wideDuoHome
                ? min(usableWidth, max(560, usableWidth * 0.65))
                : usableWidth
        }
        guard DuoLayout.isWideColumnLayout(contentWidth: pageWidth)
        else { return .infinity }
        return pageWidth * 0.65
    }

    private var homeColumnAlignment: Alignment {
        DuoLayout.isUnfolded(contentWidth: pageWidth) && !wideDuoHome
            ? .leading : .center
    }

    private var suggestionField: TransferField? {
        guard let which = store.suggestFor, store.suggestVisible(for: which)
        else { return nil }
        return which
    }

    private var suggestionQuery: String {
        guard let which = suggestionField else { return "" }
        return which == .from ? store.fromQuery : store.toQuery
    }

    private var tightHeight: Bool { pageHeight > 0 && pageHeight < 650 }
    private var foldChrome: Bool {
        // Results moved to their own page (2026-12-17), so
        // the home chrome never folds for them any more;
        // kept as a constant so the layout branches below
        // stay as they were.
        false
    }

    // B30 tiled layout (user 2026-12-17 「主页面和次页面
    // 平铺」, iPad included): on unfolded Duo / iPad the
    // secondary page (route results / route detail /
    // meeting point / city picker) tiles beside the home
    // page instead of pushing over it. The home page
    // keeps its layout in the left column; the secondary
    // page gets its own NavigationStack in the right
    // pane, so tertiary pushes (results -> detail,
    // meeting -> result/history) stay inside the pane.
    // iPhone / narrow iPad windows keep the push layout.
    private var tiledLayout: Bool {
        DuoLayout.isTiled(contentWidth: pageWidth)
    }
    private var secondaryOpen: Bool {
        store.resultsOpen || store.detailOpen
            || store.cityPickerOpen || store.meetingOpen
    }
    /// Duo tiled secondary layout (user 2026-12-18 mockup):
    /// the left home column keeps the same UI/content, but
    /// its from/to card shows station names only — the line
    /// badge rows are dropped there so the card stays tight
    /// beside the right-hand route detail. iPad tiling and
    /// the non-tiled home page keep their badge rows.
    private var duoTiledSecondary: Bool {
        DuoLayout.isUnfolded(contentWidth: pageWidth)
            && secondaryOpen
    }
    /// Active vertical hinge division (half-folded Duo,
    /// run #20 half-landscape route-options/detail:
    /// 分栏不贴铰链 — the fixed 40% left column put the
    /// divider ~95pt left of the crease and the right
    /// pane's cards straddled it). Only an ACTIVE
    /// division counts: flat (full landscape) the region
    /// is inactive and the 40% column stays; iPad /
    /// pre-27.1 report no region and are unchanged.
    private var hingeDivision: CGRect? {
        DuoLayout.reservedFrames(kind: .division)
            .first { $0.isActive
                && $0.frame.height > $0.frame.width
                && $0.frame.minX > 300
                && $0.frame.minX < pageWidth - 300 }?
            .frame
    }
    /// Tiled left-column width: ends at the hinge's
    /// leading edge when half-folded (the crease strip
    /// itself is left blank in body, so neither pane
    /// straddles it), otherwise the 40% column.
    private var tiledLeftWidth: CGFloat {
        hingeDivision?.minX
            ?? max(340, min(460, pageWidth * 0.40))
    }
    private var hingeGapWidth: CGFloat {
        hingeDivision?.width ?? 0
    }
    /// Push destination gate: in tiled layout the flag
    /// drives the right pane instead of a stack push.
    private func gated(
        _ keyPath: ReferenceWritableKeyPath<TransferStore, Bool>
    ) -> Binding<Bool> {
        Binding(
            get: { self.store[keyPath: keyPath] && !self.tiledLayout },
            // Layout flip to tiled also drives this false;
            // only a real back-pop in push layout clears.
            set: { if !$0 && !self.tiledLayout {
                self.store[keyPath: keyPath] = false
            } })
    }
    private func closeSecondary() {
        // B49: detail sits over results in the pane (see
        // secondaryPane), so back closes detail first and
        // the results page returns underneath it.
        if store.detailOpen {
            var txn = Transaction(animation: nil)
            txn.disablesAnimations = true
            withTransaction(txn) { store.detailOpen = false }
        } else if store.resultsOpen {
            var txn = Transaction(animation: nil)
            txn.disablesAnimations = true
            withTransaction(txn) { store.resultsOpen = false }
        } else if store.meetingOpen {
            withAnimation(.easeInOut(duration: 0.25)) {
                store.meetingOpen = false
            }
        } else if store.cityPickerOpen {
            withAnimation(.easeInOut(duration: 0.25)) {
                store.cityPickerOpen = false
            }
        }
    }
    private var secondaryPane: some View {
        NavigationStack {
            Group {
                // B49 (user 2026-12-17: 路线详情并行 — same
                // rule as search): in the tiled pane the
                // detail replaces the results page outright
                // instead of pushing over it, so the previous
                // page disappears immediately; back
                // (closeSecondary) returns to the results.
                if store.detailOpen {
                    RouteDetailView()
                } else if store.resultsOpen {
                    RouteResultsView(tiled: true)
                } else if store.meetingOpen {
                    MeetingPointView()
                } else {
                    TransferCityPickerView()
                }
            }
            .toolbar {
                // Native back button (user 2026-12-18
                // design): system glass round button at
                // the top-right, below the Duo time /
                // status strip in the 84pt right reserve
                // column, not overlapping it.
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .cancel) {
                        closeSecondary()
                    } label: {
                        Label(store.t("search.cancel"),
                              systemImage: "chevron.left")
                            .labelStyle(.iconOnly)
                            .font(.body.weight(.semibold))
                    }
                }
            }
        }
    }

    /// C82: feed the small store a snapshot; it debounces
    /// 80 ms and publishes. Compute reads the big store at
    /// publish time (generation-guarded, so the query is
    /// still the snapshot's).
    private func scheduleSuggestions() {
        let field = suggestionField
        let query = suggestionQuery
        suggestStore.schedule(field: field, query: query) {
            field.map { store.suggestions(for: $0) } ?? []
        }
    }

    var body: some View {
        #if DEBUG
        let _ = Self._printChanges()
        #endif
        return Group {
            if tiledLayout && store.resultsOpen
                && !store.detailOpen
                && !store.meetingOpen
                && !store.cityPickerOpen {
                // C38 iPad (user 2026-12-20
                // 「点击搜索之后，左边的页面应该
                // 消失」): after searching, the
                // home column goes away and the
                // route results take the full
                // width. Tapping a route brings
                // the two-pane layout back
                // (left = results, right =
                // detail, next branch); closing
                // the results (xmark) returns to
                // the home column. Meeting point
                // / city picker keep the home
                // column beside them.
                secondaryPane
                    .frame(maxWidth: .infinity)
                    .environment(\.tiledPane, true)
            } else if tiledLayout && secondaryOpen {
                HStack(spacing: 0) {
                    // B89/B91 adjacent-level navigation
                    // (user 2026-12-18, iPad then Duo
                    // unfolded same rule): after
                    // searching a route the left pane
                    // shows the current page and the
                    // right pane the next level; entering
                    // the detail shifts left=results,
                    // right=detail, so the two panes are
                    // always neighbouring levels.
                    if store.detailOpen && store.resultsOpen {
                        NavigationStack {
                            RouteResultsView(tiled: true)
                                .toolbar(.hidden,
                                         for: .navigationBar)
                        }
                        .frame(width: tiledLeftWidth)
                    } else {
                    homeColumn
                        // Duo tiled left safe area (user
                        // 2026-12-18 「左侧没留安全区」 on
                        // the tiled mockup): the left home
                        // column sat flush against the inner
                        // screen's left edge (only its own
                        // 16pt card padding), while the right
                        // pane yields to the floating sidebar.
                        // Design calibration (user
                        // 2026-12-18): left safe distance
                        // 20pt total — homeColumn cards
                        // already pad 16pt, so add 4pt;
                        // right reserve is 84pt (AppDelegate
                        // duoExcessRightInset).
                        // UI/content unchanged, iPad tiling
                        // keeps its existing margins. The
                        // +4 itself lives in homeColumn
                        // (Duo, tiled or not — user
                        // 2026-12-19 button-placement spec:
                        // left safe distance 20pt total),
                        // so it is not added again here.
                        .frame(width: tiledLeftWidth)
                    }
                    // Half-folded: leave the crease strip
                    // itself blank so the right pane starts
                    // clear of the hinge (see hingeDivision).
                    if hingeGapWidth > 0 {
                        Color.clear
                            .frame(width: hingeGapWidth)
                    }
                    Divider()
                    secondaryPane
                        .frame(maxWidth: .infinity)
                        // B48 切换城市动画 (user 2026-12-17):
                        // the right pane slides in/out for the
                        // city picker / meeting paths, which
                        // opt in with withAnimation at their
                        // call sites. B49: search results and
                        // route detail replace the previous
                        // page immediately (no animation), so
                        // there is no container-wide
                        // .animation on secondaryOpen anymore.
                        .transition(.move(edge: .trailing)
                            .combined(with: .opacity))
                }
                .environment(\.tiledPane, true)
            } else {
                homeColumn
                    .frame(maxWidth: padColumnWidth)
                    .frame(maxWidth: .infinity,
                           alignment: homeColumnAlignment)
            }
        }
        // Fold/unfold flip rebuilds the page (state lives
        // in the store): without this the results page's
        // sort segmented control stayed painted over the
        // home page after folding (user 2026-12-17 Duo
        // screenshot, 推荐/耗时最短 bar covering 搜索/取消).
        .id(tiledLayout)
        // Reserve the floating bottom bar once at the page root;
        // the in-flow suggestions share this same viewport.
        .duoBottomBarViewport()
        .duoScreenCentered()
        .background(GeometryReader { g in
            Color.clear
                .onAppear { pageHeight = g.size.height; pageWidth = g.size.width }
                .onChange(of: g.size.height) {
                    if abs($0 - pageHeight) > 0.5 { pageHeight = $0 }
                }
                .onChange(of: g.size.width) {
                    if abs($0 - pageWidth) > 0.5 { pageWidth = $0 }
                }
        })
        .background(transferPageBackground)
        .overlay(alignment: .top) { duoHomeSideStack }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .navigationBar)
        // Detail pushes from whichever page is on top:
        // home when results are closed, the results page
        // when they are open (see RouteResultsView).
        // Pushing from the covered home root while the
        // results page is up is a SwiftUI navigation
        // instability (pop/blank/crash on route search,
        // user 2026-12-17 金台路->通州北关). In tiled
        // layout the detail shows in the right pane
        // instead (gated off here).
        .navigationDestination(isPresented: Binding(
            get: { store.detailOpen && !store.resultsOpen && !tiledLayout },
            set: { if !$0 && !tiledLayout { store.detailOpen = false } })) {
            RouteDetailView()
        }
        .alert(item: Binding(get: { store.fastNote },
                             set: { if $0 == nil { store.fastNoteDismissed() } })) { item in
            Alert(
                title: Text("\(item.station) · \(store.t("tr.fastTag"))"),
                message: Text(store.engine?.fastNoteText(item.entry) ?? ""),
                dismissButton: .default(Text(store.t("tr.fastOk")))
            )
        }
        .sheet(isPresented: $historyOpen) {
            historySheet
        }
        .onChange(of: suggestionField) { _ in
            scheduleSuggestions()
        }
        .onChange(of: suggestionQuery) { _ in
            scheduleSuggestions()
        }
        .onChange(of: store.dataVersion) { _ in
            scheduleSuggestions()
        }
        .onAppear { scheduleSuggestions() }
        .onChange(of: store.invalidToken) { _ in
            // B11: put the cursor back in the failing field
            // (the search button resigns focus first).
            if let bad = store.invalidField {
                focused = bad
                store.suggestFor = bad
            }
        }
        .onChange(of: focused) { f in
            if let f = f {
                hideSuggestToken += 1
                store.suggestFor = f
            } else {
                // Web hideSuggest: 200 ms grace for suggestion taps.
                hideSuggestToken += 1
                let token = hideSuggestToken
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    if hideSuggestToken == token {
                        // No-animation: this delayed hide escapes
                        // the buttons' own transactions and must
                        // not inherit the keyboard-dismissal
                        // animation (user 2026-12-05 "取消跳").
                        withTransaction(Transaction(animation: nil)) { store.suggestFor = nil }
                    }
                }
            }
        }
    }

    /// Duo ride-home vertical drop (user 2026-12-20
    /// 「整体下移动」 folded portrait + full-landscape
    /// inner; full-matrix tab-ride 下半空白 in all
    /// four unfolded postures): the top block sat at
    /// the window top with the whole lower half blank.
    /// Centre the measured top block in the page
    /// height instead — folded portrait (466x678,
    /// OCC stack 174pt in the right column) lands the
    /// card top at the side stack's top (186pt),
    /// clear of the status/punch-hole column, and the
    /// right-column buttons do not move. Only with no
    /// secondary pane open (tiled left column keeps
    /// its settled top alignment beside the pane);
    /// iPhone/iPad unchanged. The scroll area below
    /// shrinks by the drop and still scrolls.
    private var homeTopDrop: CGFloat {
        guard DuoLayout.isDuoWindow, !secondaryOpen,
              homeTopBlockHeight > 0
        else { return 0 }
        // C74 (user 2026-12-25 screenshot, suggestions
        // open): the time-aligned drop below applies
        // while typing too — the focused/suggestion
        // exclusion only guards the folded-portrait
        // and centring branches (keyboard space).
        // 2026-12-21 主页外内屏按图: outer folded
        // portrait and inner landscape sat in the
        // upper half with the lower half blank —
        // pageHeight measured the collapsed column
        // (empty results ScrollView), so the >=550
        // guard never fired there. Key the drop off
        // the real window height (minus the measured
        // portrait bottom-bar clearance) instead.
        // C47: folded left-landscape (678x466) was the
        // last posture excluded by that guard and the
        // only one still top-anchored with the lower
        // half blank (C41 tab-ride 六形态下空） — centre
        // there too; the drop formula itself keeps the
        // block inside the window, and a block that
        // nearly fills the height drops ~0.
        // 2026-12-22 folded portrait: move up so the
        // card top aligns with the time in the right
        // status column (~84pt from window top; the
        // column already pads 12pt).
        if DuoLayout.windowSize.height > DuoLayout.windowSize.width,
           !DuoLayout.isUnfolded(contentWidth: pageWidth) {
            return focused == nil && suggestionField == nil ? 72 : 0
        }
        // C65 (user 2026-12-23 Duo screenshot BCCBE1D6
        // 「主页卡片和时间对齐」): unfolded landscape
        // centred the block, leaving the card top far
        // below the right-column time. Top-align
        // instead: drop 16 + the column's own 12pt top
        // padding puts the fields-card top at ~28pt,
        // level with the time at the top of the right
        // status column (the card itself stops short
        // of that column, so nothing overlaps it).
        // Other postures keep their settled placement
        // (folded portrait above already aligns with
        // its time; unfolded portrait / folded
        // landscape keep centring).
        if DuoLayout.hasRightReserveColumn {
            // C74 (user 2026-12-25 「卡片高度和右边
            // 时间对齐」, supersedes C68 signal-circle
            // alignment): drop 24 + 12pt column
            // padding puts the card top at ~36pt,
            // level with the time glyphs' top in the
            // right status column.
            return 24
        }
        guard focused == nil, suggestionField == nil
        else { return 0 }
        let fullHeight = max(pageHeight,
            DuoLayout.windowSize.height
                - DuoLayout.bottomTabBarClearance)
        guard fullHeight >= 440 else { return 0 }
        return max(0, (fullHeight - homeTopBlockHeight) / 2)
    }

    /// C74 Duo贴边③ (user 2026-12-24 外屏乘车页
    /// 截图「出发卡片右边缘与时间11:15对齐」): on
    /// the folded Duo (right time / sidebar column)
    /// the top block — 出发/到达卡 + 搜索/取消 +
    /// 功能卡, one VStack — kept the usual 16pt
    /// trailing padding INSIDE the hosting's 84pt
    /// reserve, so its right edge sat 100pt from the
    /// window edge, short of the time column. Drop
    /// that trailing padding there so the cards'
    /// right edge lands flush on the reserve
    /// column's leading edge (84pt from the edge,
    /// ~14pt clear of the time glyphs / side
    /// buttons — aligned with the time column, not
    /// touching it). Unfolded / inner-portrait /
    /// left-landscape Duo and iPhone/iPad keep 16.
    private var homeTopTrailingPadding: CGFloat {
        // C74 (user 2026-12-25 「主页卡片右边缘和
        // 右边北京按钮对齐」): supersedes the
        // reserve-leading-edge flush above — the
        // card's right edge now aligns with the
        // Beijing side button's right edge
        // (sideToolEdgeInset from the window edge),
        // extending into the 84pt reserve by
        // 84 - inset. The card row sits above the
        // side stack, so nothing overlaps.
        DuoLayout.homeSideStack == .trailing
            && !DuoLayout.isUnfolded(contentWidth: pageWidth)
            ? -(DuoLayout.reserveColumnWidth
                - DuoLayout.sideToolEdgeInset(for: .trailing))
            : 16
    }

    private var homeColumn: some View {
        // C82: results come from the debounced small store,
        // never computed synchronously in body. Stale-field
        // results are dropped; while a query is pending the
        // search/actions rows stay down (no 80 ms flicker)
        // and 无车站 waits for the settled publish.
        let suggestions = (suggestionField != nil
            && suggestStore.field == suggestionField)
            ? suggestStore.results : []
        let suggestSettled = suggestStore.settled
            && suggestStore.field == suggestionField
            && suggestStore.query == suggestionQuery
        let suggestPending = suggestionField != nil
            && !suggestSettled
        return VStack(spacing: 0) {
            // Keep the text fields outside the scroller so typing and
            // keyboard changes do not rebuild or scroll them away.
            VStack(alignment: .leading, spacing: tightHeight ? 8 : 16) {
                if DuoLayout.homeSideStack == nil,
                   !foldChrome || store.cityPickerOpen {
                    header
                }
                // 26D18 (user 2027-01-01): 四入口与出发/
                // 到达融为一张卡，搜索/取消移到卡下方
                // （「搜索和取消都放到四入口下面」).
                // One merged glass card: fields section +
                // divider + four-entry row, single glass
                // layer; sections carry no own surface.
                // Visibility conditions unchanged: actions
                // hide while suggestions/pending show and
                // in foldChrome (unless meeting is open);
                // search row hides the same way. When
                // actions hide, the card is fields-only.
                VStack(spacing: 0) {
                    TransferInputCardView(
                        focused: $focused,
                        foldChrome: foldChrome,
                        duoTiledSecondary: duoTiledSecondary,
                        embeddedInMergedCard: true)
                        .navigationDestination(isPresented: gated(\.cityPickerOpen)) {
                            TransferCityPickerView()
                        }
                    if suggestions.isEmpty, !suggestPending,
                       !foldChrome || store.meetingOpen {
                        Divider().padding(.horizontal, 18)
                        actionsRow(embedded: true)
                    }
                }
                .modifier(TransferFieldsGlassCard(
                    cornerRadius: 26, liquidGlass: true))
                .clipShape(RoundedRectangle(cornerRadius: 26,
                                            style: .continuous))
                if suggestions.isEmpty, !suggestPending {
                    if suggestSettled, !suggestionQuery.isEmpty {
                        Text(store.t("tr.noStation"))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .modifier(NativeGlassCapsuleSurface())
                            .frame(maxWidth: .infinity)
                    }
                    searchButton
                }
            }
            .padding(.leading, 16)
            .padding(.trailing, homeTopTrailingPadding)
            .padding(.top, tightHeight ? 4 : 12)
            .padding(.bottom, suggestions.isEmpty && !tightHeight ? 12 : 8)
            .background {
                if !GlassSettings.isIOS26 || DuoLayout.isDuoWindow {
                    GeometryReader { g in
                        Color.clear
                            .onAppear { homeTopBlockHeight = g.size.height }
                            .onChange(of: g.size.height) {
                                if abs($0 - homeTopBlockHeight) > 0.5 {
                                    homeTopBlockHeight = $0
                                }
                            }
                    }
                }
            }
            .padding(.top, homeTopDrop)

            ScrollViewReader { proxy in
                ScrollView {
                    Group {
                        if !suggestions.isEmpty {
                            TransferSuggestionPanelView(
                                focused: $focused,
                                list: suggestions)
                        } else if suggestPending {
                            Color.clear.frame(height: 1)
                        } else {
                            scrollContent
                        }
                    }
                    .padding(.horizontal, 16)
                    // C82 keyboard compensation: with
                    // ignoresSafeArea(.keyboard) below the
                    // viewport no longer shrinks, so the
                    // suggestion list gets a scroll tail
                    // that lets its last rows rise above
                    // the keyboard.
                    .padding(.bottom, !suggestions.isEmpty
                             ? 340
                             : (compactHeight ? 12 : 24))
                    .id("transferTop")
                }
                // The root already reserves the actual floating bar.
                // Clip here so neither rows nor their shadows can
                // paint outside the available viewport.
                .clipped()
                .modifier(NoBounceWhenFits())
                // The keyboard can submit even in the suggestion state.
                .navigationDestination(isPresented: gated(\.resultsOpen)) {
                    RouteResultsView()
                }
                .onChange(of: suggestionField) { _ in
                    proxy.scrollTo("transferTop", anchor: .top)
                }
                .onChange(of: suggestionQuery) { _ in
                    proxy.scrollTo("transferTop", anchor: .top)
                }
                .onChange(of: store.detailOpen) { open in
                    if !open {
                        withAnimation { proxy.scrollTo("transferTop", anchor: .top) }
                    }
                }
            }
        }
        // Duo left safe distance (user 2026-12-19
        // button-placement spec): content cards pad
        // 16pt, so Duo adds 4pt leading for a 20pt
        // total from the window's left edge — tiled
        // left column and full-page home alike, so
        // opening a secondary pane does not shift
        // the column. Right side stays 16pt inside
        // the hosting's 84pt reserve. Non-Duo
        // (iPhone / iPad) unchanged.
        .padding(.leading, DuoLayout.homeSideStack != nil ? 4 : 0)
        // Fill the page height so the measured
        // pageHeight is the real viewport (empty
        // results area included), not the collapsed
        // top block — see homeTopDrop.
        .frame(maxWidth: .infinity,
               maxHeight: .infinity,
               alignment: .top)
        // C82 (葳蕤方案 1c): keyboard no longer compresses
        // the home column — pageHeight / compact / drop
        // stay put while typing. Scoped to homeColumn so
        // the tiled secondary pane keeps its avoidance.
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }

    private var transferPageBackground: Color {
        // iOS Settings two-level colours (user 2026-12-13):
        // grouped page background under white
        // secondarySystemGroupedBackground cards.
        Color(uiColor: .systemGroupedBackground)
    }

    // Duo side-column city + depart-time buttons
    // (user 2026-12-18 「不是下移动」「放侧栏上面」):
    // vertical native-glass round buttons in the
    // 84pt reserve column, below the status stack
    // and above the floating sidebar capsule — the
    // same column as back / exit buttons. Folded
    // left-landscape mirrors to the left column;
    // inner portrait puts them top-right below the
    // top status bar. Hidden while a secondary
    // pane is open (its exit button owns that spot).
    @ViewBuilder
    private var duoHomeSideStack: some View {
        if let side = DuoLayout.homeSideStack,
           !secondaryOpen {
            // Run #21: inner portrait used a horizontal
            // row at the top-right, which collided with
            // the widened home column (content now
            // stops at the right 84pt reserve). Every
            // posture stacks the round buttons
            // vertically in its reserve column (left 20
            // / right 84 spec, 44pt button centred in
            // the column axis). Order
            // city / walk / history keeps the walk
            // (query-time) button in its pre-history
            // second slot in every posture.
            VStack(spacing: 12) {
                duoCityButton
                duoWalkButton
                historyButton(labelSize: 30)
                if let dt = store.departLabel {
                    Text(dt)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(width: 72)
                }
            }
            // C66: lock stack to button width; 72pt depart
            // label must not shift buttons off sidebar axis.
            .frame(width: 44)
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

    private func openCityPickerFromSideStack() {
        if tiledLayout {
            withAnimation(.easeInOut(duration: 0.25)) {
                store.openCityPicker()
            }
        } else {
            store.openCityPicker()
        }
    }

    private var duoCityButton: some View {
        // Wide logos (e.g. Chengdu's letterboxed mark)
        // must not be circle-clipped to a half-disc:
        // square logos keep the 30pt circular cut-out
        // (Beijing included); wide ones use the
        // unclipped adaptive cut-out at the same 30pt
        // slot (26pt image, matching the walk glyph).
        // A missing logo asset falls through to
        // CityLogoImage's first-character circle badge
        // either way (label = current city name).
        // Same 44pt round glass button / same column
        // as the walk button below it.
        let logoName = SettingsData.cities
            .first(where: { $0.key == store.city })?
            .logoImageName ?? "BeijingLogo"
        let wideLogo = UIImage(named: logoName).map {
            $0.size.width > $0.size.height * 1.2
        } ?? false
        return Button {
            openCityPickerFromSideStack()
        } label: {
            CityLogoImage(imageName: logoName, size: 30, label: settings.t("city." + store.city), circularAdaptive: !wideLogo, adaptiveCutout: wideLogo)
                .frame(width: 30, height: 30)
        }
        .modifier(TransferActionButtonStyle(nativeGlass: true, nativeCircle: true))
        .modifier(CircleButtonShape())
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
        .accessibilityLabel(settings.t("city." + store.city))
        // Long-press detail (user 2026-12-19): system
        // context menu previewing the full city name
        // + switch hint; only tapping the menu item
        // opens the city picker — the long press
        // itself never switches, and a plain tap
        // still opens it directly as before.
        .contextMenu {
            Button {
                openCityPickerFromSideStack()
            } label: {
                Label(settings.t("more.switchCity"),
                      systemImage: "arrow.left.arrow.right")
            }
        } preview: {
            VStack(alignment: .leading, spacing: 4) {
                Text(settings.t("city." + store.city))
                    .font(.headline)
                Text(settings.t("more.switchCity"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .padding(16)
            .frame(minWidth: 180, alignment: .leading)
        }
    }

    private var duoWalkButton: some View {
        Button {
            store.bridge?.transferPresentSearchConditions(current: store.departTime, date: store.searchDate)
        } label: {
            // Label 30pt like the city logo button above
            // it, so the glass disc is the same 44pt
            // (user spec: side buttons one size); the
            // header walk button keeps its 26/40 sizing.
            Image(systemName: "figure.walk")
                .font(.body.weight(.semibold))
                .frame(width: 30, height: 30)
        }
        .modifier(TransferActionButtonStyle(nativeGlass: true, nativeCircle: true))
        .modifier(CircleButtonShape())
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
        .accessibilityLabel(store.t("tr.departNow"))
        // Long-press detail (user 2026-12-19): system
        // context menu previewing the current
        // departure condition (departLabel, or
        // depart-now when none is set) + change-time
        // hint; only tapping the menu item opens the
        // time picker, plain tap unchanged.
        .contextMenu {
            Button {
                store.bridge?.transferPresentSearchConditions(current: store.departTime, date: store.searchDate)
            } label: {
                Label(store.t("tr.op.changeTime"),
                      systemImage: "clock")
            }
        } preview: {
            VStack(alignment: .leading, spacing: 4) {
                Text(store.departLabel ?? store.t("tr.departNow"))
                    .font(.headline)
                Text(store.t("tr.op.changeTime"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .padding(16)
            .frame(minWidth: 180, alignment: .leading)
        }
    }

    // Header: city selector + depart button (web .tr-head).
    private var header: some View {
        HStack(spacing: 10) {
            Button {
                // Animate only in tiled layout, where the
                // right pane slides in; in push layout
                // the navigation push has its own
                // animation and wrapping the flag in
                // withAnimation also animated the home
                // layout behind it (2026-12-18 优化动画）.
                if tiledLayout {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        store.openCityPicker()
                    }
                } else {
                    store.openCityPicker()
                }
            } label: {
                HStack(spacing: 6) {
                    CityLogoImage(imageName: SettingsData.cities.first(where: { $0.key == store.city })?.logoImageName ?? "BeijingLogo", size: 28, label: settings.t("city." + store.city), circularAdaptive: true)
                    Text(settings.t("city." + store.city))
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        // C82 screenshot: 北京 truncated to …
                        // inside the pill — the header HStack
                        // squeezed the label; never compress
                        // the city name.
                        .fixedSize(horizontal: true,
                                   vertical: false)
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.secondary)
                }
                // B48 切换城市动画，2026-12-18 优化：
                // no .id swap / crossfade — that kept the
                // old logo+name painted over the new one
                // while the capsule resized (same residue
                // family as the 取消 badge bug). Logo and
                // name swap in place; only the capsule
                // width animates with the name length.
                .animation(.easeInOut(duration: 0.25),
                           value: store.city)
                // Native .glass style brings its own insets;
                // label padding trimmed so the capsule keeps
                // roughly its previous size.
                .padding(.horizontal, 4)
                .contentShape(Capsule())
            }
            .modifier(TransferHeaderGlassCapsule())
            Spacer()
            if let dt = store.departLabel {
                Text(dt)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            historyButton()
            // Walk button sized to match the back button (user
            // 2026-11-30 "改成和返回按钮一样大"): the sub-view
            // back button is a 40pt glass circle with a 17pt
            // (.body) symbol. The .glass style hugs the label
            // with ~7pt insets per side, so a 26pt icon frame
            // yields a 40pt disc; the outer 44pt frame keeps
            // the tap target at the 44pt minimum.
            Button {
                store.bridge?.transferPresentSearchConditions(current: store.departTime, date: store.searchDate)
            } label: {
                Image(systemName: "figure.walk")
                    .font(.body.weight(.semibold))
                    .frame(width: 26, height: 26)
            }
            .modifier(TransferActionButtonStyle(nativeGlass: true, nativeCircle: true))
            .modifier(CircleButtonShape())
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
            .accessibilityLabel(store.t("tr.departNow"))
        }
    }

    // Search + Cancel row (user 2026-12-05; system native
    // glass 2026-12-13): left = Search (blue tinted glass),
    // right = Cancel (plain glass; clears
    // both endpoints and the picked route results). When the picked
    // route has no service at the chosen departure time the Search
    // button is disabled (grey) and a 不在运营时间 note shows below.
    private var searchButton: some View {
        // B09: 40pt row in compact landscape, 48pt otherwise.
        let rowH: CGFloat = compactHeight ? 40 : 56
        return VStack(spacing: 6) {
            // Equal size, same row (user 2026-12-13 26A78
            // bug screenshot: Search sat top-left, Cancel
            // bottom-right, hint capsule hidden behind
            // Search): the old maxWidth/maxHeight .infinity
            // frames let .glassProminent and plain .glass
            // centre their different intrinsic heights
            // inside the row, staggering the capsules and
            // overflowing over the hint above. Measured
            // fixed width/height per button — the same
            // treatment as actionsRow below, which renders
            // level — pins both capsules to one row.
            // Fixed-geometry glass (2026-12-13, 26A79 still
            // staggered): .glassProminent / .glass button
            // STYLES size their capsule to content and ignore
            // the outer frame, so when the hint capsule
            // inserts above, the two system capsules morph /
            // settle at different offsets (Search over the
            // hint, Cancel below). Drawing the native glass
            // on the label itself with an exact frame pins
            // both capsule bounds to the row geometry; the
            // button style is plain so nothing re-sizes it.
            // 2026-12-18 取消跳没 fix: no GeometryReader
            // measured fixed widths. Both buttons are equally
            // flexible (maxWidth .infinity), so the row always
            // splits the available width in half and Cancel
            // can never be measured/pushed off the row when
            // the fields card collapses above it. (The
            // GlassEffectContainer + glassEffectIDs that
            // tracked both shapes across the shift were
            // removed in 26C29 as an iOS 26.5 crash defence;
            // C45 replaces that tracking with
            // SearchRowGeometryGroup below.)
            Group { // 26C29 iOS26.5崩溃防御：撤GlassEffectContainer
            // C45: explicit centre alignment + the
            // geometry-group modifier below — both
            // capsules are pinned to the same rowH,
            // same baseline, and move as one unit when
            // 取消 collapses the card above (see
            // SearchRowGeometryGroup).
            HStack(alignment: .center, spacing: 12) {
                Button {
                    withTransaction(Transaction(animation: nil)) {
                        focused = nil
                        store.doSearch()
                    }
                } label: {
                    // Text only, no icon (user 2026-12-17).
                    // C71 pink window (Beijing only): the
                    // Search capsule takes the in-app
                    // 22号线 colour F4C1CA; that pale pink
                    // carries dark text (same luminance
                    // rule as the 22 badge), white outside
                    // the window / in other cities.
                    Text(store.t("tr.search"))
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundColor(
                            store.city == "bj"
                                && Dec26PinkTheme.active
                                ? .black : .white)
                        .frame(maxWidth: .infinity)
                        .frame(height: rowH)
                        .modifier(SearchRowGlassCapsule(
                            prominentBlue: true,
                            tint: store.city == "bj"
                                && Dec26PinkTheme.active
                                ? Color(hex: Dec26PinkTheme.line22Hex)
                                : CityLogoTint.color(for: store.city)))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(store.noServiceBlocked)
                .opacity(store.noServiceBlocked ? 0.45 : 1)
                .frame(maxWidth: .infinity)
                .frame(height: rowH)
                .layoutPriority(1)
                .transition(.identity)
                Button {
                    withTransaction(Transaction(animation: nil)) {
                        focused = nil
                        store.clearInputsAndResults()
                    }
                } label: {
                    // Text only, no icon (user 2026-12-17).
                    Text(store.t("search.cancel"))
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: rowH)
                        .modifier(SearchRowGlassCapsule(prominentBlue: false))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
                .frame(height: rowH)
                .layoutPriority(1)
                .transition(.identity)
            }
            .frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)
            // C45: one geometry group for the pair, so
            // the plain Cancel capsule can no longer
            // lag/sink independently when 取消 (after
            // 搜索） collapses the badge rows above.
            .modifier(SearchRowGeometryGroup())
            }
            .frame(maxWidth: .infinity)
            .frame(height: rowH, alignment: .center)
            if store.noServiceBlocked {
                Text(store.t("tr.op.noService"))
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                // B10: not a dead end — first-train search /
                // change departure time. Skipped when the
                // results area already shows the same entries
                // (noOperable), so they never appear twice.
                if !store.noOperable {
                    noServiceActions
                }
            }
        }
        // No implicit animation anywhere in this block (note
        // show/hide, colour swaps): the keyboard-dismissal
        // animation otherwise leaks into these layout changes
        // and the buttons slide (user 2026-12-05 "取消跳").
        .transaction { $0.animation = nil }
    }

    // 一卡通 / 附近车站 / Apple Pay / 集结点 row (web
    // .tr-actions; user 2026-12-08 "把集结点放到Apple Pay
    // 旁边"): four equal glass capsules in one row, the old
    // full-width 集结点 row below is gone. Labels use
    // .subheadline + minimumScaleFactor so four buttons fit
    // without overflow (long transit-app names / "Meeting
    // Point" shrink instead of truncating).
    private func actionsRow(embedded: Bool = false) -> some View {
        // B27 (user reference layout): the four entries sit
        // in ONE rounded glass card, icon above label, thin
        // vertical dividers between columns. Icon artwork /
        // symbols unchanged (transit-app icon, mappin,
        // person.2). B32 (user 2026-12-17): Apple Pay drops
        // the apple.logo glyph for the card icon the user
        // supplied (creditcard.fill), sized to match the
        // other entry icons. Same actions as before.
        HStack(spacing: 0) {
            Button {
                store.bridge?.transferOpenTransitApp()
            } label: {
                VStack(spacing: 6) {
                    TransitAppIcon(city: store.city, size: 26)
                        .frame(height: 28)
                    Text(settings.t("transit." + store.city))
                        .font(.subheadline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .allowsTightening(true)
                        .multilineTextAlignment(.center)
                }
                .foregroundColor(.primary)
                .frame(maxWidth: .infinity, minHeight: 84, maxHeight: 84)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, minHeight: 84, maxHeight: 84)
            Divider().frame(height: 48)
            Button {
                store.requestNearby()
            } label: {
                VStack(spacing: 6) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.system(size: 22))
                        .frame(height: 28)
                        .overlay(alignment: .topTrailing) {
                            // B91: locating state is a
                            // spinner overlay on the icon,
                            // never extra text beside the
                            // label — the old 定位中 text
                            // widened the label row and
                            // shoved 附近车站 sideways on
                            // every tap (user 2026-12-18
                            // 点附近车站文字还是跑）.
                            if store.nearbyLoading {
                                ProgressView()
                                    .controlSize(.mini)
                                    .offset(x: 14, y: -4)
                            }
                        }
                    Text(store.t("tr.nearby"))
                        .font(.subheadline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .allowsTightening(true)
                        .multilineTextAlignment(.center)
                }
                .foregroundColor(.primary)
                .frame(maxWidth: .infinity, minHeight: 84, maxHeight: 84)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, minHeight: 84, maxHeight: 84)
            Divider().frame(height: 48)
            Button {
                store.bridge?.transferOpenExternal(url: "wallet://", fallback: nil)
            } label: {
                VStack(spacing: 6) {
                    // Card icon (user-supplied glyph), fitted
                    // into the same 28pt icon slot as the
                    // other three entries so all four icons
                    // read at one size.
                    Image(systemName: "creditcard.fill")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 28, height: 28)
                    Text(store.t("tr.applepay"))
                        .font(.subheadline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .allowsTightening(true)
                        .multilineTextAlignment(.center)
                }
                .foregroundColor(.primary)
                .frame(maxWidth: .infinity, minHeight: 84, maxHeight: 84)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, minHeight: 84, maxHeight: 84)
            Divider().frame(height: 48)
            // 集结点 entry (user 2026-12-06), now beside
            // Apple Pay. Meeting destination stays on this
            // button's own view (same one-per-source-view
            // rule as the city picker above).
            Button {
                withAnimation(.easeInOut(duration: 0.25)) {
                    store.openMeeting()
                }
            } label: {
                VStack(spacing: 6) {
                    Image(systemName: "person.2.fill")
                        .font(.system(size: 20))
                        .frame(height: 28)
                    Text(store.t("meet.title"))
                        .font(.subheadline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .allowsTightening(true)
                        .multilineTextAlignment(.center)
                }
                .foregroundColor(.primary)
                .frame(maxWidth: .infinity, minHeight: 84, maxHeight: 84)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, minHeight: 84, maxHeight: 84)
            .navigationDestination(isPresented: gated(\.meetingOpen)) {
                MeetingPointView()
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 84)
        // 26D18: embedded in the merged fields+actions
        // card — no surface of its own (single glass
        // layer on the merged card).
        .modifier(MergedCardSectionSurface(embedded: embedded))
        .transaction { $0.animation = nil }
    }

    // Scroll content (web .tr-scroll).
    private var scrollContent: some View {
        VStack(alignment: .leading, spacing: compactHeight ? 8 : 12) {
            if settings.nearbySmart, (store.userLat != nil || !store.nearbyList.isEmpty || !store.nearbyMsg.isEmpty) {
                smartCard
            }
            if !store.nearbyList.isEmpty {
                VStack(spacing: 0) {
                    ForEach(store.nearbyList, id: \.st.n) { item in
                        nearbyRow(item)
                    }
                }
                .modifier(TransferSolidCard())
            }
            if !store.nearbyMsg.isEmpty, !settings.nearbySmart {
                Text(store.nearbyMsg)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            if !store.nearbyNote.isEmpty {
                Text(store.nearbyNote)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            if !store.routeError.isEmpty {
                Text(store.routeError)
                    .font(.subheadline)
                    .foregroundColor(.red)
            }
            if store.noOperable {
                Text(store.t("tr.op.noService"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                // B10: first-train / change-time entries.
                noServiceActions
            } else if store.routeError == store.t("tr.op.noService") {
                // Via-chain search failed on operating hours:
                // routeError already shows the note above.
                noServiceActions
            }
            // Route sort tabs + cards live on the pushed
            // results page now (user 2026-12-17 "点击搜索
            // 进入新界面"), not under the home fields.
            // Search history moved into the header button's
            // sheet (user 2026-12-19); no card on the home.
            if !store.dataReady, store.engine == nil {
                HStack {
                    Spacer()
                    ProgressView()
                    Spacer()
                }
                .padding(.top, 24)
            }
        }
    }

    // B10: entries shown when every route is out of service —
    // re-search by the first train, or open the departure-time
    // conditions to pick another time.
    private var noServiceActions: some View {
        HStack(spacing: 10) {
            Button(store.t("tr.op.firstSearch")) {
                focused = nil
                store.searchByFirstTrain()
            }
            .buttonStyle(.bordered)
            Button(store.t("tr.op.changeTime")) {
                store.bridge?.transferPresentSearchConditions(current: store.departTime, date: store.searchDate)
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private var smartCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                // User-supplied interlaced-star artwork (app/smart-icon.b64
                // -> SmartIcon@3x.png), cut to an alpha template: tinted
                // .primary so it follows the app appearance (dark glyph in
                // light mode, light glyph in dark mode) like the title text.
                // Falls back to the SF symbol if the artwork is missing.
                if let img = UIImage(named: "SmartIcon") {
                    Image(uiImage: img)
                        .renderingMode(.template)
                        .resizable().scaledToFit()
                        .frame(width: 17, height: 17)
                        .foregroundColor(.primary)
                } else {
                    Image(systemName: "sparkles")
                        .foregroundColor(.accentColor)
                }
                Text(store.t("tr.smart.title"))
                    .font(.subheadline.weight(.semibold))
            }
            if store.userLat != nil, !store.smartList.isEmpty {
                ForEach(store.smartList, id: \.st.n) { item in
                    nearbyRow(item)
                }
            } else if store.userLat != nil {
                Text(store.t("tr.smart.none"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            if store.userLat != nil, store.smartList.isEmpty, let first = store.nearbyList.first {
                Text(store.t("tr.smart.far", ["n": store.engine?.stNameStr(first.st.n) ?? first.st.n, "d": first.distText]))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            if store.userLat == nil {
                Text(store.t("tr.smart.noloc"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            if !store.nearbyMsg.isEmpty {
                Text(store.nearbyMsg)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .modifier(TransferSolidCard())
    }

    private func nearbyRow(_ item: TransferEngine.NearbyItem) -> some View {
        Button {
            store.pickNearby(item)
        } label: {
            HStack {
                Text(store.engine?.stNameStr(item.st.n) ?? item.st.n)
                    .foregroundColor(.primary)
                Spacer()
                Text(item.distText)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func historyTimeText(_ ts: Double) -> String? {
        guard ts > 0 else { return nil }
        let date = Date(timeIntervalSince1970: ts / 1000)
        let cal = Calendar.current
        let f = DateFormatter()
        if cal.isDateInToday(date) {
            f.dateFormat = "HH:mm"
            return store.t("tr.history.today") + " " + f.string(from: date)
        }
        if cal.isDateInYesterday(date) {
            f.dateFormat = "HH:mm"
            return store.t("tr.history.yesterday") + " " + f.string(from: date)
        }
        f.dateFormat = cal.isDate(date, equalTo: Date(), toGranularity: .year)
            ? "M月d日" : "yyyy年M月d日"
        return f.string(from: date)
    }

    // Search-history button beside the walk button
    // (user 2026-12-19): same 44pt native-glass circle.
    // labelSize 30 in the Duo side stack (44pt disc,
    // same as city/walk); 26 in the non-Duo header row
    // (40pt disc matching its walk button).
    private func historyButton(labelSize: CGFloat = 26) -> some View {
        Button {
            historyOpen = true
        } label: {
            Image(systemName: "clock.arrow.circlepath")
                .font(.body.weight(.semibold))
                .frame(width: labelSize, height: labelSize)
        }
        .modifier(TransferActionButtonStyle(nativeGlass: true, nativeCircle: true))
        .modifier(CircleButtonShape())
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
        .accessibilityLabel(store.t("tr.history"))
    }

    private var historySheet: some View {
        NavigationStack {
            ScrollView {
                if store.historyForCity.isEmpty {
                    Text(store.t("tr.history.empty"))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 40)
                } else {
                    historyCard
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                }
            }
            .modifier(NoBounceWhenFits())
            .background(transferPageBackground)
            .navigationTitle(store.t("tr.history"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(store.t("search.cancel")) {
                        historyOpen = false
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var historyCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(store.t("tr.history"))
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Button(store.t("tr.history.clear")) {
                    store.clearSearchHistory()
                }
                .font(.subheadline)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            // Divider lines between search-history rows
            // (user 2026-12-17 「搜索记录分隔线」): under the
            // header and between entries, inset to the text.
            // B35: single root view per row and offset ids —
            // duplicate history entries (same from/to/time)
            // must not collide as ForEach identities, and a
            // two-root iteration (Divider + row) gives
            // SwiftUI ambiguous identity on the home page.
            ForEach(Array(store.historyForCity.enumerated()),
                    id: \.offset) { _, h in
                VStack(spacing: 0) {
                Divider().padding(.leading, 14)
                HStack(spacing: 12) {
                    // Whole row re-runs the search (user
                    // 2026-12-18 「点击任意位置都可以搜索」):
                    // route text, blank middle, time label
                    // and the row padding are all inside
                    // this button; only the delete X at
                    // the trailing edge stays separate.
                    Button {
                        historyOpen = false
                        store.runHistory(h)
                    } label: {
                        HStack(spacing: 12) {
                            Text("\(store.engine?.stNameStr(h.from) ?? h.from) → \(store.engine?.stNameStr(h.to) ?? h.to)")
                                .foregroundColor(.primary)
                            Spacer()
                            // Search time (user 2026-12-14):
                            // small right-side label, today
                            // HH:mm / yesterday / date.
                            // ts was already stored.
                            if let t = historyTimeText(h.ts) {
                                Text(t)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(.leading, 14)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity,
                               alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Button {
                        store.deleteHistoryItem(h)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.secondary)
                            .padding(.trailing, 14)
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                }
            }
        }
        .modifier(HistoryGlassCard())
    }
}

// MARK: - Route results page (user 2026-12-17 "点击搜索
// 进入新界面")
//
// Pushed by a successful search (TransferStore.resultsOpen).
// Holds what used to list under the home fields: the
// from → to summary, the sort tabs and the route cards.
// Tapping a card pushes RouteDetailView on top (detailOpen
// destination stays on the home root); back returns home
// with endpoints/results kept, and Search re-opens this
// page. Failed searches never push it — the error stays on
// the home page where the fields are.

struct RouteResultsView: View {
    @EnvironmentObject var store: TransferStore
    /// B30: shown in the tiled right pane beside the
    /// home page — wide cards follow the pane width and
    /// no Duo sidebar clearance is reserved inside it.
    var tiled: Bool = false
    /// Sliding-thumb namespace for the wide sort control.
    @Namespace private var sortThumb

    var body: some View {
        GeometryReader { geo in
            let duo = DuoLayout.isUnfolded(contentWidth: geo.size.width)
            // B27 (user 2026-12-17 Duo route-results mockup,
            // then "iPad也按这个UI"): unfolded Duo and iPad
            // (regular width) share the wide card layout;
            // iPhone and narrow iPad windows keep the
            // existing layout untouched. System grouped
            // colours throughout, original line badges.
            let wide = tiled ? geo.size.width >= 540
                : duo || DuoLayout.isWideColumnLayout(
                    contentWidth: geo.size.width)
            Group {
                if wide {
                    ScrollView {
                        resultsContent(wide: true)
                            // Cards a bit longer (user
                            // 2026-12-17 「路线方案框拉长
                            // 一点」): wider cap, tighter
                            // side margins; Duo trailing
                            // still clears the floating
                            // sidebar capsule.
                            .frame(maxWidth: 1240)
                            .padding(.leading, 20)
                            // Tiled: 16pt trailing inside
                            // the 84pt reserve so the exit
                            // button's measured-axis shift
                            // (tiledExitTrailingShift) lands it
                            // on the sidebar axis (user
                            // 2026-12-19 spec; was 20, which
                            // left it 4pt off-axis). Non-
                            // tiled wide keeps 20; full-page
                            // Duo keeps its 88 sidebar
                            // clearance.
                            // C68: tiled wide keeps the
                            // 16pt trailing the exit
                            // button axis math assumes
                            // (duo 88 left the xmark
                            // ~72pt left of the sidebar
                            // axis — 「按钮位置不对」);
                            // full-page Duo keeps 88.
                            .padding(.trailing, tiled ? 16
                                     : duo ? 88 : 20)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                    .modifier(NoBounceWhenFits())
                } else {
                    ScrollView {
                        resultsContent(wide: false)
                    }
                    .modifier(NoBounceWhenFits())
                    .padContentColumn(background: nil)
                }
            }
            .background(Color(uiColor: .systemGroupedBackground))
            // C68: reserve-column exit xmark out of
            // flow (title raised to the time, button
            // stays below the status stack, axis
            // centred in the reserve column).
            .overlay(alignment: .topTrailing) {
                if tiled, !store.detailOpen,
                   DuoLayout.hasRightReserveColumn {
                    Button {
                        var txn = Transaction(animation: nil)
                        txn.disablesAnimations = true
                        withTransaction(txn) {
                            store.resultsOpen = false
                        }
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
                    .padding(.top, 10
                             + DuoLayout.tiledHeaderTopInset)
                    .padding(.trailing, 16)
                    .accessibilityLabel(store.t("search.cancel"))
                }
            }
            // B49: tiled layout swaps the pane to the detail
            // outright (secondaryPane priority); only the
            // push layout pushes it over the results.
            .navigationDestination(isPresented: Binding(
                get: { store.detailOpen && store.resultsOpen && !tiled },
                set: { if !$0 && !tiled { store.detailOpen = false } })) {
                RouteDetailView()
            }
            .navigationTitle(store.t("tr.resultsTitle"))
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    @ViewBuilder
    private func resultsContent(wide: Bool) -> some View {
        VStack(alignment: .leading, spacing: wide ? 16 : 12) {
            if tiled {
                // Exit button (user 2026-12-18 「补齐所有
                // 的退出按钮」): the tiled right pane has
                // no visible navigation bar (B48), so the
                // secondary pane's toolbar chevron never
                // shows and this page had no way out.
                // In-content native-glass xmark at the
                // top-right, clear of the status strip /
                // right sidebar (pane content is already
                // inset by the safe area), same pattern
                // as the station-detail tiled header.
                // Push layout keeps the system back
                // button and shows no extra row.
                HStack {
                    Text(store.t("tr.resultsTitle"))
                        .font(.headline)
                        .lineLimit(1)
                    Spacer()
                    // Run #21 route-detail 双× (全展竖 /
                    // 半展竖): with the detail open this
                    // results list is the LEFT pane and
                    // the detail pane carries its own ×;
                    // two × on one screen (landscape hid
                    // this one past the pane edge via the
                    // reserve-column shift). Keep only the
                    // detail's ×, which returns here.
                    if !store.detailOpen,
                       !DuoLayout.hasRightReserveColumn {
                    Button {
                        var txn = Transaction(animation: nil)
                        txn.disablesAnimations = true
                        withTransaction(txn) {
                            store.resultsOpen = false
                        }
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
                    .accessibilityLabel(store.t("search.cancel"))
                    }
                }
            }
            if wide { wideSummaryHeader } else { summaryHeader }
            if store.noOperable {
                Text(store.t("tr.op.noService"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            } else if !store.routeList.isEmpty {
                if wide { wideRouteTabs } else { routeTabs }
                ForEach(Array(store.sortedRoutes.enumerated()), id: \.offset) { idx, r in
                    RouteCardView(route: r, number: idx + 1,
                                  selected: store.routeResult == r,
                                  wide: wide)
                }
            } else if !store.routeError.isEmpty {
                Text(store.routeError)
                    .font(.subheadline)
                    .foregroundColor(.red)
            }
        }
        // Tiled non-wide (narrow right pane): left
        // 20 / right 16 inside the reserve, same
        // exit-button axis math as the wide branch
        // and the detail / city-picker headers
        // (was 12/12, exit 4pt off-axis, title and
        // cards 12pt from the pane edge). Phone
        // push layout keeps 12/12.
        .padding(.leading, wide ? 0 : tiled ? 20 : 12)
        .padding(.trailing, wide ? 0 : tiled ? 16 : 12)
        // C68 (user 2026-12-24 「路线方案和时间
        // 对齐」): tiled unfolded-landscape results
        // title top-aligns with the right-column
        // time (~28pt, same as C65 route detail)
        // instead of dropping 104pt under the
        // status stack; the exit xmark stays below
        // the stack via the overlay in body.
        .padding(.top, tiled
            && DuoLayout.hasRightReserveColumn
            ? 28
            : (wide ? 14 : 8)
            + (tiled ? DuoLayout.tiledHeaderTopInset : 0))
        // Normal scroll tail; bottom-bar clearance
        // is the root viewport's (duoBottomBarViewport).
        .padding(.bottom, 24)
    }

    private var wideSummaryHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                TrainIcon(color: .primary)
                    .frame(width: 26, height: 26)
                Text(summaryText)
                    .font(.title2.weight(.bold))
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let dt = store.departLabel {
                Text(dt)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .padding(.leading, 36)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // Wide sort tabs: native glass sliding (user
    // 2026-12-17 「原生玻璃滑动呢」), shrunk (「缩小」:
    // 52pt bar / body text -> 34pt capsules / subheadline).
    // Four separate single-layer native-glass capsules,
    // the selected one blue-tinted glass sliding between
    // them (matched geometry), no shared track and no
    // hand-built backing/border/shadow — same pattern as
    // the timetable day-type control. Glass off or below
    // iOS 26: unselected fall back to material, selected
    // to solid blue, sliding unchanged. Same four sorts /
    // labels as the narrow segmented control — "fewest"
    // sorts by stops, so its label stays 站数最少， not
    // the mockup's 换乘最少. Dragging across the capsules
    // selects the one under the finger; taps and the
    // vertical page scroll keep working.
    // B89 (user 2026-12-18 screenshot): route-sort
    // filter is the system native segmented control
    // with its own sliding thumb animation, replacing
    // the four separate glass capsules. Same four
    // sorts / labels; narrow layout already used the
    // segmented picker, so both widths now match.
    private var wideRouteTabs: some View {
        Picker("", selection: $store.routeTab) {
            Text(store.t("tr.tab.rec")).tag("rec")
            Text(store.t("tr.tab.early")).tag("early")
            Text(store.t("tr.tab.fewest")).tag("fewest")
            Text(store.t("tr.tab.cheap")).tag("cheap")
        }
        .pickerStyle(.segmented)
        .animation(.spring(response: 0.35,
                           dampingFraction: 0.85),
                   value: store.routeTab)
    }

    private var summaryHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(summaryText)
                .font(.title3.weight(.semibold))
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
            if let dt = store.departLabel {
                Text(dt)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var summaryText: String {
        let from = store.fromStation.map { store.engine?.stName($0) ?? $0.n } ?? store.fromQuery
        let to = store.toStation.map { store.engine?.stName($0) ?? $0.n } ?? store.toQuery
        return "\(from) → \(to)"
    }

    // Route-sort tabs (web .tr-tabs; native segmented control).
    private var routeTabs: some View {
        Picker("", selection: $store.routeTab) {
            Text(store.t("tr.tab.rec")).tag("rec")
            Text(store.t("tr.tab.early")).tag("early")
            Text(store.t("tr.tab.fewest")).tag("fewest")
            Text(store.t("tr.tab.cheap")).tag("cheap")
        }
        .pickerStyle(.segmented)
    }
}

// MARK: - City picker (second-level page, user 2026-12-02
// "改成点击出现二级界面切换" — replaces the old popover menu)
//
// Pushed from the header city pill inside the transfer
// NavigationStack (system back button + swipe-back come free).
// Rows mirror Settings → Switch City (CityView): city logo +
// localised name, checkmark on the current city, map size and
// the same per-city download button (user 2026-12-06
// "这里点进去的二级页面也可以下载"). Tapping the download
// button only downloads — it never switches city; tapping the
// row switches via the existing pickCity chain and pops
// straight back to the transfer page. Nothing downloads on
// switch or on open (first-launch zero-download rule intact:
// every download here is a tap).

/// C74 Duo切换城市高度 (user 2026-12-25 screenshot):
/// in the tiled pane the navigation bar is hidden, so
/// the .navigationBarDrawer searchable field rendered
/// as a tall blank strip between the title row and
/// the first city row (search field itself invisible).
/// Tiled uses an in-content search field instead (see
/// header below); push layout keeps the drawer.
private struct CitySearchableModifier: ViewModifier {
    let enabled: Bool
    @Binding var query: String
    let prompt: String
    func body(content: Content) -> some View {
        if enabled {
            content.searchable(
                text: $query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: prompt)
        } else {
            content
        }
    }
}

struct TransferCityPickerView: View {
    @EnvironmentObject var store: TransferStore
    @EnvironmentObject var settings: SettingsStore
    @Environment(\.tiledPane) private var tiledPane
    @State private var cityQuery = ""
    @State private var pollTimer: Timer? = nil
    // Beijing 建设图 row collapsed by default, same rule as
    // Settings → Switch City (user 2026-12-17: 点北京展开/
    // 折叠才显示建设图行）.
    @State private var bjPlanExpanded = false

    var body: some View {
        VStack(spacing: 0) {
            if tiledPane {
                // Exit button (user 2026-12-18 「补齐所有
                // 的退出按钮」): the tiled right pane has
                // no visible navigation bar (B48), so
                // this page had no way out without
                // picking another city. In-content
                // native-glass xmark at the top-right,
                // clear of the status strip / right
                // sidebar. Push layout keeps the system
                // back button and shows no extra row.
                ZStack {
                    Text(settings.t("more.switchCity"))
                        .font(.headline)
                        .lineLimit(1)
                        .padding(.horizontal, 56)
                    HStack {
                        Spacer()
                        Button {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                store.cityPickerOpen = false
                            }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.body.weight(.semibold))
                                .frame(width: 30, height: 30)
                        }
                        .modifier(NativeGlassCircleButtonStyle())
                        .foregroundColor(.primary)
                        .frame(width: DuoLayout.toolButtonSize,
                               height: DuoLayout.toolButtonSize)
                        // C74 height fix (user 2026-12-25
                        // Duo screenshot): title row no
                        // longer drops 104pt with the
                        // exit button — title/search/list
                        // start at the pane top like the
                        // left column; only the exit
                        // button offsets down into the
                        // reserve column below the
                        // time / Wi-Fi stack.
                        .offset(x: DuoLayout.tiledExitTrailingShift,
                                y: DuoLayout.tiledHeaderTopInset)
                        .accessibilityLabel(settings.t("search.cancel"))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 6)
                .background(Color(uiColor: .systemGroupedBackground))
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField(settings.t("city.searchPh"),
                              text: $cityQuery)
                        .textFieldStyle(.plain)
                        .autocorrectionDisabled()
                    if !cityQuery.isEmpty {
                        Button {
                            cityQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color(uiColor: .tertiarySystemFill),
                            in: RoundedRectangle(cornerRadius: 10))
                .padding(.horizontal, 16)
                .padding(.bottom, 6)
                .background(Color(uiColor: .systemGroupedBackground))
            }
        List {
            if CitySearch.filtered(cityQuery).isEmpty {
                Text(settings.t("city.noResult")).foregroundColor(.secondary)
            }
            ForEach(CitySearch.filtered(cityQuery), id: \.key) { city in
                HStack(spacing: 12) {
                    Button(action: {
                        // Re-tapping Beijing while it is already
                        // current with 建设图检索 on expands /
                        // collapses the 建设图 row instead of
                        // re-picking (user 2026-12-17, same as
                        // Settings → Switch City).
                        if city.key == "bj" && settings.planSearch
                            && store.city == "bj" {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                bjPlanExpanded.toggle()
                            }
                            return
                        }
                        let wasCurrent = store.city == city.key
                        // B48 切换城市动画: checkmark move,
                        // home pill swap and pane close all
                        // animate in one transaction.
                        withAnimation(.easeInOut(duration: 0.3)) {
                        store.bridge?.transferPickCity(city.key)
                        // Belt-and-braces (user 2026-12-07 "在这里
                        // 切换城市不成功"): if the shell already
                        // thought it was on this city (native/web
                        // drift), pickCity's changed check skipped
                        // the store update and the pill stayed on
                        // the old city. cityDidChange no-ops when
                        // the store is already there.
                        store.cityDidChange(city.key)
                        // Re-tapping the current city stays on
                        // this sub-page (tab bar stays hidden)
                        // instead of popping back and flashing
                        // the bar — same rule as Settings →
                        // Switch City. A drifted store (wasCurrent
                        // false) still closes as before.
                        if !wasCurrent { store.cityPickerOpen = false }
                        }
                    }) {
                        HStack(spacing: 12) {
                            CityLogoImage(imageName: city.logoImageName, size: 26, label: settings.effectiveLanguage.usesLatinNames ? city.nameEn : (settings.effectiveLanguage == .zhHant ? city.nameHant : city.nameHans), adaptiveCutout: true)
                            Text(settings.effectiveLanguage.usesLatinNames ? city.nameEn :
                                 (settings.effectiveLanguage == .zhHant ? city.nameHant : city.nameHans))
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
                    // borderless download button beside it keep
                    // separate tap areas in the List row.
                    .buttonStyle(.plain)
                    // Map file size (download cost / stored size
                    // once ready), from the bundled manifest —
                    // same as Settings → Switch City.
                    let size = settings.mapSizeText(for: city.key)
                    if !size.isEmpty {
                        Text(size).font(.footnote).foregroundColor(.secondary)
                    }
                    downloadButton(for: city.key)
                    // Expand/collapse affordance for the 建设图
                    // row below (Beijing only, 建设图检索 on).
                    if city.key == "bj" && settings.planSearch {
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
                        .accessibilityLabel(settings.t("more.planmap"))
                    }
                }
                // Beijing 建设图 download row, same as Settings
                // → Switch City: only while 建设图检索 is on
                // and the Beijing row is expanded (collapsed
                // by default, user 2026-12-17).
                if city.key == "bj" && settings.planSearch && bjPlanExpanded {
                    HStack(spacing: 12) {
                        Text((settings.effectiveLanguage.usesLatinNames ? city.nameEn :
                              (settings.effectiveLanguage == .zhHant ? city.nameHant : city.nameHans))
                             + " · " + settings.t("more.planmap"))
                            .foregroundColor(.primary)
                        Spacer()
                        planDownloadButton()
                    }
                    .padding(.leading, 38)
                }
            }
        }
        .navigationTitle(settings.t("more.switchCity"))
        .navigationBarTitleDisplayMode(.inline)
        // Always-visible search (user 2026-12-13 "搜索城市呢"):
        // this capsule path never had the field Settings got in
        // 26A60; .always keeps the drawer open under the inline
        // title instead of hiding until pull-down.
        .modifier(CitySearchableModifier(
            enabled: !tiledPane, query: $cityQuery,
            prompt: settings.t("city.searchPh")))
        .onChange(of: store.city) { _ in cityQuery = "" }
        .onAppear {
            settings.fetchMapState()
            // Keep download states fresh while this page is up
            // (same 2s poll as Settings → Switch City).
            pollTimer?.invalidate()
            pollTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
                settings.fetchMapState()
            }
        }
        .onDisappear {
            pollTimer?.invalidate(); pollTimer = nil
            bjPlanExpanded = false
        }
        }
        // No bottom safeAreaInset spacer: the root
        // viewport already ends at the pill top in
        // unfolded portrait (duoBottomBarViewport);
        // a spacer here double-counted into a blank
        // strip below the last city row.
        // 切换城市也铺满 (2026-12-18): full width on
        // Duo and iPad, sidebar/top bar floats over.
        .padContentColumn(fullBleed: true)
    }

    /// Per-city map button, identical to Settings → Switch City
    /// (web .more-city-dl states): ready -> 删除， loading ->
    /// 下载中， error -> 重试， else 下载. B20: Beijing's line map
    /// is bundled, so no download/delete button for it. Tapping
    /// downloads/deletes only — the row's switch action is a
    /// separate button and does not fire.
    @ViewBuilder
    private func downloadButton(for key: String) -> some View {
        let state = settings.mapState[key] ?? ""
        if key != "bj" {
            if state == "ready" {
                Button(settings.t("map.delete")) { settings.deleteCityMap(key) }
                    .font(.subheadline).foregroundColor(.red)
                    .buttonStyle(.borderless)
            } else if state == "loading" {
                Text(settings.t("map.downloadingShort") + ((settings.mapBytesProgress[key]?.text.isEmpty == false) ? " " + (settings.mapBytesProgress[key]?.text ?? "") : "")).font(.subheadline).foregroundColor(.secondary)
            } else {
                Button(state == "error" ? settings.t("map.retry") : settings.t("map.download")) {
                    settings.downloadCityMap(key)
                }
                .font(.subheadline)
                .buttonStyle(.borderless)
            }
        }
    }

    /// Beijing 建设图 button (planSearch on only, row gated
    /// above); downloads/deletes only, never switches city —
    /// so tapping it cannot pop the tab bar over this page.
    @ViewBuilder
    private func planDownloadButton() -> some View {
        let state = settings.planMapState
        if state == "ready" {
            Button(settings.t("map.delete")) { settings.deletePlanMap() }
                .font(.subheadline).foregroundColor(.red)
                .buttonStyle(.borderless)
        } else if state == "loading" {
            Text(settings.t("map.downloadingShort") + ((settings.mapBytesProgress["bjplan"]?.text.isEmpty == false) ? " " + (settings.mapBytesProgress["bjplan"]?.text ?? "") : "")).font(.subheadline).foregroundColor(.secondary)
        } else {
            Button(state == "error" ? settings.t("map.retry") : settings.t("map.download")) {
                settings.downloadPlanMap()
            }
            .font(.subheadline)
            .buttonStyle(.borderless)
        }
    }
}

// MARK: - Route card (web .ropt)

struct RouteCardView: View {
    @EnvironmentObject var store: TransferStore
    let route: RouteOption
    let number: Int
    let selected: Bool
    /// B27 wide layout (unfolded Duo / iPad, mockup
    /// 2026-12-17); false keeps the phone card as-is.
    var wide: Bool = false

    var body: some View {
        if wide { wideBody } else { phoneBody }
    }

    private var phoneBody: some View {
        // Tap gesture (not a Button) so the chain's transfer-name
        // and fast-tag buttons keep their own taps (web
        // @click.stop). B10: the card still carries button
        // semantics for VoiceOver / keyboard — contained
        // children keep their own actions, the card itself is
        // focusable and activates on the accessibility action.
        HStack(alignment: .top, spacing: 10) {
                Text("\(number)")
                    .font(.headline)
                    .foregroundColor(.secondary)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(timeText)
                            .font(.headline)
                            .foregroundColor(.primary)
                        Text(durationText)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    if let e = store.engine {
                        let breakdown = e.routeTimingBreakdownText(route)
                        if !breakdown.isEmpty {
                            Text(breakdown)
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    Text(metaText)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    // C38 iPad (user 2026-12-20
                    // 「把预估耗时放到左边」): with
                    // the detail open in the right
                    // pane, the estimated-duration
                    // range lives on the selected
                    // route's card in the left
                    // results pane (the detail
                    // summary drops its copy in
                    // that layout). Same range /
                    // wording as the detail card.
                    if selected, store.detailOpen,
                       let e = store.engine,
                       let range = e.routeDurationRange(route) {
                        Text(e.li(["预估耗时", "預估耗時",
                                   "Estimated time"])
                             + " \(range.0)–\(range.1) "
                             + e.li(["分钟", "分鐘", "min"])
                             + " · "
                             + e.li(["刚好赶上–刚错过一班，含停站",
                                     "剛好趕上–剛錯過一班，含停站",
                                     "Just catch it – just miss it, incl. stops"]))
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                            .fixedSize(horizontal: false,
                                       vertical: true)
                            .frame(maxWidth: .infinity,
                                   alignment: .leading)
                    }
                    if let e = store.engine {
                        let warn = e.routeOpWarning(route)
                        if !warn.isEmpty {
                            Text("⚠ \(warn)")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(.orange)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        let demote = e.routeDemoteText(route)
                        if !demote.isEmpty {
                            Text("⚠ \(demote)")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(.red)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        let tradeoff = e.walkTradeoffText(route, in: store.routeList)
                        if !tradeoff.isEmpty {
                            Text(tradeoff)
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        let indoor = e.indoorTradeoffText(route, in: store.routeList)
                        if !indoor.isEmpty {
                            Text(indoor)
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        RouteChainView(route: route)
                        if let following = followingText {
                            Text(following)
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                Spacer()
                VStack(spacing: 5) {
                    if route.isEarly { badgeCircle(store.t("tr.badge.early"), bg: Color(red: 0xFD / 255, green: 0xE8 / 255, blue: 0xE8 / 255), fg: Color(red: 0xDD / 255, green: 0x33 / 255, blue: 0x33 / 255)) }
                    if route.isShortest { badgeCircle(store.t("tr.badge.few"), bg: Color(red: 0xE3 / 255, green: 0xF2 / 255, blue: 0xFD / 255), fg: Color(red: 0x19 / 255, green: 0x76 / 255, blue: 0xD2 / 255)) }
                    if route.isCheap { badgeCircle(store.t("tr.badge.cheap"), bg: Color(red: 0xFF / 255, green: 0xF3 / 255, blue: 0xCD / 255), fg: Color(red: 0x8A / 255, green: 0x6D / 255, blue: 0x00 / 255)) }
                    if route.isFirstTrain { badgeCircle(store.t("tr.badge.first"), bg: Color(red: 0xE6 / 255, green: 0xF4 / 255, blue: 0xEA / 255), fg: Color(red: 0x13 / 255, green: 0x73 / 255, blue: 0x33 / 255)) }
                    if route.isLastTrain { badgeCircle(store.t("tr.badge.last"), bg: Color(red: 0xF3 / 255, green: 0xE8 / 255, blue: 0xFD / 255), fg: Color(red: 0x7B / 255, green: 0x1F / 255, blue: 0xA2 / 255)) }
                }
            }
            .padding(14)
            .contentShape(Rectangle())
            .onTapGesture { store.pickSortedRoute(route) }
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
            .accessibilityLabel("\(timeText), \(metaText)"
                + (followingText.map { ", " + $0 } ?? ""))
            .accessibilityAction { store.pickSortedRoute(route) }
            .modifier(RouteCardFocusable())
        .modifier(TransferSolidCard())
        // 「避开出站换乘」 demoted routes stay visible but grey.
        .opacity(store.avoidOut && route.hasVirtual ? 0.55 : 1)
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(selected ? Color.accentColor.opacity(0.6) : Color.clear, lineWidth: 1.5)
        )
    }

    // MARK: Wide card (B27 mockup)
    //
    // Number chip + 推荐路线 / 最优选择 on the first
    // recommended route, oversized minutes with
    // depart · arrive under it, fare + transfer count
    // on the right, then the original badge chain and
    // a km · walking footer between hairlines. Card and
    // page colours are the system grouped set (no
    // mockup tint); LineBadgeView is untouched.
    private var isRecommendedFirst: Bool {
        number == 1 && store.routeTab == "rec"
    }

    private var wideBody: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text("\(number)")
                    .font(.headline.weight(.bold))
                    .foregroundColor(isRecommendedFirst
                                     ? .accentColor : .secondary)
                    .frame(width: 34, height: 34)
                    .background(isRecommendedFirst
                                ? Color.accentColor.opacity(0.14)
                                : Color(uiColor: .tertiarySystemFill),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                if isRecommendedFirst {
                    Text(store.t("tr.recommendedRoute"))
                        .font(.headline)
                        .foregroundColor(.primary)
                }
                Spacer()
                if isRecommendedFirst {
                    widePill(store.t("tr.bestChoice"))
                } else {
                    HStack(spacing: 5) {
                        if route.isEarly { badgeCircle(store.t("tr.badge.early"), bg: Color(red: 0xFD / 255, green: 0xE8 / 255, blue: 0xE8 / 255), fg: Color(red: 0xDD / 255, green: 0x33 / 255, blue: 0x33 / 255)) }
                        if route.isShortest { badgeCircle(store.t("tr.badge.few"), bg: Color(red: 0xE3 / 255, green: 0xF2 / 255, blue: 0xFD / 255), fg: Color(red: 0x19 / 255, green: 0x76 / 255, blue: 0xD2 / 255)) }
                        if route.isCheap { badgeCircle(store.t("tr.badge.cheap"), bg: Color(red: 0xFF / 255, green: 0xF3 / 255, blue: 0xCD / 255), fg: Color(red: 0x8A / 255, green: 0x6D / 255, blue: 0x00 / 255)) }
                        if route.isFirstTrain { badgeCircle(store.t("tr.badge.first"), bg: Color(red: 0xE6 / 255, green: 0xF4 / 255, blue: 0xEA / 255), fg: Color(red: 0x13 / 255, green: 0x73 / 255, blue: 0x33 / 255)) }
                        if route.isLastTrain { badgeCircle(store.t("tr.badge.last"), bg: Color(red: 0xF3 / 255, green: 0xE8 / 255, blue: 0xFD / 255), fg: Color(red: 0x7B / 255, green: 0x1F / 255, blue: 0xA2 / 255)) }
                    }
                }
            }
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        if timing.rank > 1 {
                            Text(store.t("tr.approxMark"))
                                .font(.title3.weight(.semibold))
                                .foregroundColor(.secondary)
                        }
                        Text("\(displayMinutes)")
                            .font(.system(size: 44, weight: .bold,
                                          design: .rounded))
                            .foregroundColor(.primary)
                        Text(store.t("tr.minutesUnit"))
                            .font(.headline)
                            .foregroundColor(.primary)
                    }
                    Text(wideTimeText)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    if let e = store.engine {
                        let breakdown = e.routeTimingBreakdownText(route)
                        if !breakdown.isEmpty {
                            Text(breakdown)
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    if let f = route.fare, let e = store.engine {
                        Text(store.displayFareText(route) ?? e.fareRangeText(f))
                            .font(.title3.weight(.bold))
                            .foregroundColor(.primary)
                    }
                    Text(store.t("tr.transfersCount",
                                 ["n": String(route.transfers)]))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            if store.engine != nil {
                Divider()
                RouteChainView(route: route, wide: true)
                if let following = followingText {
                    Text(following)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Divider()
                HStack(spacing: 12) {
                    Text(wideFooterText)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    if walkIsLeast { widePill(store.t("tr.walkLess")) }
                }
                wideWarnings
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .contentShape(Rectangle())
        .onTapGesture { store.pickSortedRoute(route) }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityLabel("\(timeText), \(metaText)"
                + (followingText.map { ", " + $0 } ?? ""))
        .accessibilityAction { store.pickSortedRoute(route) }
        .modifier(RouteCardFocusable())
        .background(Color(uiColor: .secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .opacity(store.avoidOut && route.hasVirtual ? 0.55 : 1)
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(selected || isRecommendedFirst
                        ? Color.accentColor.opacity(0.75)
                        : Color(uiColor: .separator).opacity(0.35),
                        lineWidth: selected || isRecommendedFirst ? 1.5 : 1)
        )
    }

    @ViewBuilder
    private var wideWarnings: some View {
        if let e = store.engine {
            let warn = e.routeOpWarning(route)
            if !warn.isEmpty {
                Text("⚠ \(warn)")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            let demote = e.routeDemoteText(route)
            if !demote.isEmpty {
                Text("⚠ \(demote)")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            let tradeoff = e.walkTradeoffText(route, in: store.routeList)
            if !tradeoff.isEmpty {
                Text(tradeoff)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            let indoor = e.indoorTradeoffText(route, in: store.routeList)
            if !indoor.isEmpty {
                Text(indoor)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func widePill(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.weight(.semibold))
            .foregroundColor(Color(red: 0x13 / 255, green: 0x73 / 255,
                                   blue: 0x33 / 255))
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(Color(red: 0xE6 / 255, green: 0xF4 / 255,
                              blue: 0xEA / 255), in: Capsule())
    }

    private var wideTimeText: String {
        if timing.rank <= 1, let e = store.engine {
            return "\(e.fmtSvcMin(timing.baseSvc)) \(store.t("tr.depart"))"
                + " · \(e.fmtSvcMin(timing.arriveSvc)) \(store.t("tr.arrive"))"
        }
        return timeText
    }

    private var wideFooterText: String {
        var parts: [String] = []
        if let km = route.km {
            parts.append(store.t("tr.km",
                                 ["n": TransferEngine.kmText(km)]))
        }
        if let e = store.engine {
            let walk = e.walkTotalText(route)
            if !walk.isEmpty { parts.append(walk) }
            let outs = e.outStations(route)
            if !outs.isEmpty {
                parts.append(store.t("tr.outAt",
                    ["st": outs.map { e.stNameStr($0) }
                        .joined(separator: "、")]))
            }
        }
        parts.append(store.t("tr.stops", ["n": String(route.stops)]))
        return parts.joined(separator: " · ")
    }

    /// 步行较少 pill only when this route really walks
    /// the least of the listed routes (and not all walk
    /// the same) — measured from the same walk totals
    /// the footer prints, never poster copy.
    private var walkIsLeast: Bool {
        guard let e = store.engine,
              let mine = e.walkTotalMeters(route)?.metres
        else { return false }
        var least = mine
        var most = mine
        for other in store.routeList {
            if let m = e.walkTotalMeters(other)?.metres {
                least = min(least, m)
                most = max(most, m)
            }
        }
        return mine == least && most > least
    }

    /// Canonical timing (B04/N01): search base → base +
    /// total (in-transit + first-train waiting), so the
    /// printed span, the printed minutes and every sort
    /// key are the same number. Unknown / after-last show
    /// 时刻待确认， never a fabricated definite arrival
    /// (B03). Per-train anchored times live in the detail
    /// timeline.
    private var timing: TransferEngine.RouteTiming {
        store.engine?.routeTiming(route)
            ?? TransferEngine.RouteTiming(rideMin: route.minutes,
                                          totalMin: route.minutes)
    }

    private var timeText: String {
        if timing.rank <= 1, let e = store.engine {
            return "\(e.fmtSvcMin(timing.baseSvc)) → \(e.fmtSvcMin(timing.arriveSvc))"
        }
        return store.engine?.unknownTimeText() ?? "时刻待确认"
    }

    private var displayMinutes: Int {
        timing.rank <= 1 ? timing.totalMin : route.minutes
    }

    /// Pure-22 totals display to the second (74'29") when
    /// no timetable wait is folded in; mixed routes keep
    /// minute precision (no second-level source).
    private var durationText: String {
        if let e = store.engine, let s = e.routeTotalSeconds(route),
           timing.rank > 1 || timing.waitMin == 0 {
            return (timing.rank > 1 ? "约" : "") + e.fmtRideSeconds(s)
        }
        return timing.rank <= 1
            ? store.t("tr.minutes", ["n": String(displayMinutes)])
            : (store.engine?.approxMinutesText(displayMinutes)
               ?? store.t("tr.minutes", ["n": String(displayMinutes)]))
    }

    private var metaText: String {
        var s = ""
        if let f = route.fare, let e = store.engine {
            s += (store.displayFareText(route) ?? e.fareRangeText(f)) + " · "
        }
        s += store.t("tr.transfers", ["n": String(route.transfers)])
        if let km = route.km {
            s += " · " + store.t("tr.km", ["n": TransferEngine.kmText(km)])
        }
        if let e = store.engine {
            // Total walking metres (2026-12-06 步行距离） and
            // out-of-station transfer station names.
            let walk = e.walkTotalText(route)
            if !walk.isEmpty { s += " · " + walk }
            let outs = e.outStations(route)
            if !outs.isEmpty {
                s += " · " + store.t("tr.outAt", ["st": outs.map { e.stNameStr($0) }.joined(separator: "、")])
            }
        }
        return s
    }

    /// 前往方向 + 后续车次 (user 2026-12-22 route-card
    /// screenshot 「后续车次前往也加上」): the first ride
    /// segment's bound-for terminus and the next usable
    /// departures at its boarding station after the
    /// anchored train. The terminus is the anchored
    /// train's own when known (short workings name
    /// theirs, never the full-route end); loop directions
    /// and short trains with no known terminus read
    /// {next}方向 instead of claiming a terminus. Following
    /// trains are the next three departures whose terminus
    /// covers the alighting station — unreachable short
    /// workings are skipped, grid (estimated) times keep
    /// the 预估 label. No anchored train (missed / after
    /// last / no timetable data) shows no line at all:
    /// the card's existing warnings cover those states
    /// and no times are invented.
    private var followingText: String? {
        guard let e = store.engine,
              let i = route.segments.firstIndex(where: { !$0.virtual }),
              let leg = store.anchoredLegsFor(route)
                  .first(where: { $0.segIndex == i }),
              let train = leg.train else { return nil }
        let seg = route.segments[i]
        var parts: [String] = []
        // Boarding after an opening walk: name the station
        // the direction / times belong to.
        if seg.from != route.stations.first {
            parts.append(e.stNameStr(seg.from))
        }
        if train.direction == "内环" || train.direction == "外环"
            || (train.isShort
                && (train.terminus?.isEmpty ?? true)) {
            parts.append(store.t("trd.toward",
                ["st": e.dirStationStr(train.direction,
                                       lineKey: seg.line,
                                       station: seg.from)]))
        } else if !train.direction.isEmpty {
            parts.append(store.t("tr.toStation",
                ["st": e.dirStationStr(train.direction,
                                       lineKey: seg.line,
                                       station: seg.from)]))
        }
        // Short working: name this train's own terminus
        // separately (same wording as the detail timeline)
        // so the following times are not read as all
        // ending there.
        if let term = train.terminus, !term.isEmpty,
           term != train.direction, term != "始发空车" {
            parts.append(train.isShort
                ? store.t("tt.shortRouteTerminus",
                          ["s": e.dirStationStr(term)])
                : store.t("trd.trainTerminus",
                          ["st": e.dirStationStr(term)]))
        } else if train.isShort,
                  train.direction != "内环",
                  train.direction != "外环" {
            parts.append(store.t("trd.shortTrain"))
        }
        var stIdx = 0
        for k in 0..<i {
            stIdx += route.segments[k].virtual
                ? 1 : route.segments[k].stops
        }
        let nextStation = stIdx + 1 < route.stations.count
            ? route.stations[stIdx + 1] : nil
        if let got = e.anchoredDeps(seg, nextStation: nextStation,
                                    now: e.departBase()) {
            let following = got.deps
                .filter { $0.min > train.departMin
                    && e.trainCovers(seg, terminus: $0.terminus) }
                .prefix(3)
            if !following.isEmpty {
                var s = store.t("tr.followingTrains",
                    ["times": following
                        .map { e.fmtSvcMin($0.min) }
                        .joined(separator: "、")])
                if train.estimated
                    || following.contains(where: { $0.estimated }) {
                    s += " · " + store.t("trd.estimated")
                }
                parts.append(s)
            }
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func badgeCircle(_ text: String, bg: Color, fg: Color) -> some View {
        // Single-char Chinese badges stay a 24pt circle; longer
        // English words (Fast/Short/Cheap) grow into a capsule
        // instead of truncating to "F…".
        Text(text)
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(fg)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 5)
            .frame(minWidth: 24, minHeight: 24)
            .background(bg, in: Capsule())
    }
}

/// The badge chain shared by route cards and the detail summary
/// (web .ropt-chain): line badges, transfer station names (tap →
/// detail focused at that transfer) and the virtual/nc/fast/tidal/
/// walk tags.
struct RouteChainView: View {
    @EnvironmentObject var store: TransferStore
    let route: RouteOption
    /// B27 wide card: → separators and larger transfer
    /// names; badges themselves unchanged.
    var wide: Bool = false

    var body: some View {
        if let e = store.engine {
            // Segments that miss their last usable train are
            // marked red on the chain (2026-12-06 末班逐段）.
            let missed = Set(e.routeMissedSegs(route, anchor: .depart(e.departBase())))
            MapBadgeFlowLayout(spacing: wide ? 10 : 5) {
                // Same-station out-of-gate walk: show the two
                // lines it connects around the walk tag.
                ForEach(Array(e.sameStationBadges(route).enumerated()),
                        id: \.offset) { bi, ln in
                    if bi > 0 {
                        Text(wide ? "→" : "▸").font(wide ? .headline : .caption).foregroundColor(.secondary)
                    }
                    LineBadgeView(parts: e.badgeParts(ln),
                                  colorHex: ln.color, textHex: ln.text,
                                  large: true)
                }
                ForEach(Array(route.segments.enumerated()), id: \.offset) { si, seg in
                    if seg.virtual {
                        HStack(spacing: 3) {
                            Image(systemName: "figure.walk")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            if si == 0 {
                                tag(store.t("tr.virtualTag"), kind: .virtual)
                            }
                        }
                    } else {
                        LineBadgeView(parts: e.segBadgeParts(seg),
                                      colorHex: seg.color, textHex: seg.text, large: true)
                            .overlay(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .stroke(missed.contains(si) ? Color.red : Color.clear,
                                            lineWidth: 2)
                            )
                    }
                    if si < route.segments.count - 1 {
                        let nextSeg = route.segments[si + 1]
                        HStack(spacing: 3) {
                            Text(wide ? "→" : "▸")
                                .font(wide ? .headline : .caption)
                                .foregroundColor(.secondary)
                            Button {
                                store.showTransferAt(route, segIndex: si)
                            } label: {
                                Text(e.stNameStr(seg.to))
                                    .font(wide ? .headline : .subheadline.weight(.semibold))
                                    .foregroundColor(missed.contains(si + 1) ? .red : .primary)
                            }
                            .buttonStyle(.plain)
                            if nextSeg.through {
                                // Cross-line through running:
                                // no transfer at this station.
                                tag(store.t("tr.throughTag"), kind: .fast)
                            } else {
                                if e.isVirtualAt(route, si + 1) {
                                    tag(store.t("tr.virtualTag"), kind: .virtual)
                                }
                                if e.isNcAt(route, si + 1) {
                                    tag(store.t("tr.ncTag"), kind: .virtual)
                                }
                                if e.fastTransferAt(route, si + 1) {
                                    Button {
                                        store.showFastTransfer(route, si + 1)
                                    } label: {
                                        tag(store.t("tr.fastTag"), kind: .fast)
                                    }
                                    .buttonStyle(.plain)
                                }
                                if e.tidalBlockedAtRoute(route, si + 1) {
                                    tag(store.t("tr.tidalBan"), kind: .tidal)
                                }
                                walkTag(e, si + 1)
                            }
                        }
                    }
                }
            }
            // Finite width proposal so the flow layout measures the
            // same wrapped rows it places (2026-12-06 overflow fix).
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func walkTag(_ e: TransferEngine, _ i: Int) -> some View {
        let vd = e.virtualDistFor(route, i)
        if !vd.isEmpty {
            HStack(spacing: 2) {
                Image(systemName: "figure.walk").font(.caption2)
                Text(store.t("tr.transferWalk", ["dist": vd]))
            }
            .font(.caption)
            .foregroundColor(.secondary)
        } else if let est = e.transferEstFor(route, i), est.out {
            HStack(spacing: 2) {
                Image(systemName: "figure.walk").font(.caption2)
                Text(store.t("tr.transferOut", estVars(est)))
            }
            .font(.caption)
            .foregroundColor(.secondary)
        } else if let est = e.transferEstFor(route, i), est.nc {
            HStack(spacing: 2) {
                Image(systemName: "figure.walk").font(.caption2)
                Text(store.t("tr.transferNcWalk", estVars(est)))
            }
            .font(.caption)
            .foregroundColor(.secondary)
        }
    }

    private func estVars(_ est: TransferEst) -> [String: String] {
        var v: [String: String] = [:]
        if let d = est.dist { v["dist"] = String(d) }
        if let m = est.min { v["min"] = String(m) }
        return v
    }

    enum TagKind { case virtual, fast, tidal }

    private func tag(_ text: String, kind: TagKind) -> some View {
        let colors: (Color, Color)
        switch kind {
        case .virtual:
            colors = (Color(red: 0xB2 / 255, green: 0x6A / 255, blue: 0x00 / 255),
                      Color(red: 0xB2 / 255, green: 0x6A / 255, blue: 0x00 / 255).opacity(0.14))
        case .fast:
            colors = (Color(red: 0x17 / 255, green: 0x72 / 255, blue: 0x45 / 255),
                      Color(red: 0x17 / 255, green: 0x72 / 255, blue: 0x45 / 255).opacity(0.13))
        case .tidal:
            colors = (.white, Color(red: 1, green: 0x3B / 255, blue: 0x30 / 255))
        }
        return Text(text)
            .font(.system(size: 11, weight: .bold))
            .foregroundColor(colors.0)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(colors.1, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
    }
}

// MARK: - Route detail (web .trd-page)

struct RouteDetailView: View {
    @EnvironmentObject var store: TransferStore
    @EnvironmentObject var settings: SettingsStore
    @Environment(\.tiledPane) private var tiledPane
    @State private var feedbackShown = false
    @State private var feedbackText = ""

    /// C65: unfolded-Duo-landscape tiled detail —
    /// title/card top-align with the right-column
    /// time, exit button stays below the status
    /// stack (see body).
    private var detailTopAlignsWithTime: Bool {
        tiledPane && DuoLayout.hasRightReserveColumn
    }

    private var detailExitButton: some View {
        Button {
            var txn = Transaction(animation: nil)
            txn.disablesAnimations = true
            withTransaction(txn) {
                store.detailOpen = false
            }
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
        .accessibilityLabel(store.t("search.cancel"))
    }

    var body: some View {
        VStack(spacing: 0) {
            if tiledPane {
                // Exit button (user 2026-12-18 「补齐所有
                // 的退出按钮」): the tiled right pane has
                // no visible navigation bar (B48), so
                // neither the system back button nor the
                // secondary pane's toolbar chevron shows
                // here. In-content native-glass xmark at
                // the top-right, clear of the status
                // strip / right sidebar; closing returns
                // to the results page underneath, or
                // closes the pane when detail was opened
                // straight from home. Push layout keeps
                // the system back button, no extra row.
                // C65 (user 2026-12-23 Duo screenshot
                // 43ED2251 「路线详情顶部和时间对齐」):
                // unfolded landscape pushed the whole
                // header 104pt down under the right
                // status column, so the title and the
                // summary card started far below the
                // time. The title (centred in the pane,
                // clear of that column) now top-aligns
                // with the time (~28pt) and the card
                // follows it up; the exit xmark stays
                // in the reserve column below the
                // time / Wi-Fi stack at its settled
                // spot (overlay on the page VStack
                // below, out of the header flow so it
                // does not hold the card down). Other
                // tiled postures (iPad / unfolded
                // portrait, no reserve column) keep
                // the in-flow header unchanged.
                ZStack {
                    Text(store.t("trd.title"))
                        .font(.headline)
                        .lineLimit(1)
                        .padding(.horizontal, 56)
                    if !detailTopAlignsWithTime {
                        HStack {
                            Spacer()
                            detailExitButton
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, detailTopAlignsWithTime
                         ? 28
                         : 10 + DuoLayout.tiledHeaderTopInset)
                .padding(.bottom, 2)
            }
        ScrollView {
            if let r = store.routeResult, let e = store.engine {
                VStack(alignment: .leading, spacing: 14) {
                    summary(r, e)
                    tripBar(r, e)
                    detailHead(r, e)
                    timeline(r, e)
                    Text(store.t("tr.hint"))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.top, 4)
                }
                // Content buttons (summary actions,
                // trip bar, timeline entries) stay in
                // the content area: right 16 inside
                // the hosting's 84pt reserve, left 20
                // on Duo / tiled pane (user
                // 2026-12-19 spec), 16 on phone.
                .padding(.leading, tiledPane
                         || DuoLayout.homeSideStack != nil
                         ? 20 : 16)
                .padding(.trailing, 16)
                .padding(.top, 10)
                // Normal scroll tail; bottom-bar
                // clearance is the root viewport's.
                .padding(.bottom, 28)
            }
        }
        .modifier(NoBounceWhenFits())
        }
        // C65: reserve-column exit button, out of flow
        // (see the header note above) — same settled
        // position as before (below the time / Wi-Fi
        // stack, on the measured sidebar axis via
        // tiledExitTrailingShift), beside the raised
        // summary card instead of above it. The card
        // stops at the reserve's leading edge, so the
        // button never covers card content.
        .overlay(alignment: .topTrailing) {
            if detailTopAlignsWithTime {
                detailExitButton
                    .padding(.top, 10 + DuoLayout.tiledHeaderTopInset)
                    .padding(.trailing, 16)
            }
        }
        .padContentColumn(background: nil)
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle(store.t("trd.title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Depart-conditions button (user: detail walk button
            // keeps glass — the iOS 26 nav bar renders toolbar
            // items in glass capsules by itself, same plain-Button
            // pattern as the Settings flow refresh item). Replaces
            // the UIKit departButton that used to float over the
            // native detail at the web slot rect.
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    store.bridge?.transferPresentSearchConditions(current: store.departTime, date: store.searchDate)
                } label: {
                    Label(store.t("tr.departNow"),
                          systemImage: "figure.walk")
                        .labelStyle(.iconOnly)
                        .font(.body.weight(.semibold))
                }
            }
        }
        .onDisappear {
            // Back navigation already flipped detailOpen to false
            // (navigationDestination binding) — run the ephemeral
            // resets of closeRouteDetail (pageTrip survives — the
            // trip bar returns on reopen). When detailOpen is still
            // true the hosting is being torn down for a tab switch:
            // keep the detail open so map-jump return restores it.
            if !store.detailOpen {
                store.showAirMenu = false
                store.editAltFor = -1
            }
        }
        .alert(store.t("trd.inaccurate"), isPresented: $feedbackShown) {
            Button(store.t("trd.feedbackCopy")) {
                UIPasteboard.general.string = feedbackText
            }
            Button(store.t("search.cancel"), role: .cancel) {}
        } message: {
            Text(store.t("trd.feedbackNote") + "\n\n" + feedbackText)
        }
    }

    // Summary card (web .trd-summary).
    private func summary(_ r: RouteOption, _ e: TransferEngine) -> some View {
        return VStack(alignment: .leading, spacing: 6) {
                // 2026-12-22 供图新版：预估耗时大字区间在上，
                // 本班次/等候/票价/直达/距离在下。
                if !(tiledPane && store.resultsOpen),
                   let range = e.routeDurationRange(r) {
                    Text(e.li(["预估耗时", "預估耗時", "Estimated time"]))
                        .font(.subheadline.weight(.semibold))
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(range.0)–\(range.1)")
                            .font(.system(size: 44, weight: .bold, design: .rounded))
                            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
                        Text(e.li(["分钟", "分鐘", "min"])).font(.headline).foregroundColor(.secondary).lineLimit(1).fixedSize(horizontal: true, vertical: false)
                    }
                    Text(e.li(["刚好赶上–刚错过一班，含停站",
                               "剛好趕上–剛錯過一班，含停站",
                               "Just catch it – just miss it, incl. stops"]))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                    Divider()
                }
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(e.li(["本班次", "本班次", "This train"]))
                        .font(.headline)
                    Text(summaryTimeText(r, e))
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                    Spacer()
                }
                if !store.latestBoarding.isEmpty {
                    Text(store.latestBoarding)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.accentColor)
                }
                Text(summaryMetaLine(r, e))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                let warn = e.routeOpWarning(r)
                if !warn.isEmpty {
                    Text("⚠ \(warn)")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.orange)
                }
                // Route badges on their own row: sharing the
                // row with the action buttons left too little
                // width once 中国铁路 + 航空公司 both showed —
                // five intrinsic-width capsules overflowed the
                // card and SwiftUI squeezed the labels into
                // vertical text with uneven oval buttons
                // (user 2026-12-13 screenshot, "把按钮都修复成
                // 大小一样的").
                if r.isEarly || r.isShortest || r.isCheap || r.isFirstTrain || r.isLastTrain {
                    HStack(spacing: 8) {
                        if r.isEarly { badgePill(store.t("tr.badge.early"), bg: Color(red: 0xFD / 255, green: 0xE8 / 255, blue: 0xE8 / 255), fg: Color(red: 0xDD / 255, green: 0x33 / 255, blue: 0x33 / 255)) }
                        if r.isShortest { badgePill(store.t("tr.badge.few"), bg: Color(red: 0xE3 / 255, green: 0xF2 / 255, blue: 0xFD / 255), fg: Color(red: 0x19 / 255, green: 0x76 / 255, blue: 0xD2 / 255)) }
                        if r.isCheap { badgePill(store.t("tr.badge.cheap"), bg: Color(red: 0xFF / 255, green: 0xF3 / 255, blue: 0xCD / 255), fg: Color(red: 0x8A / 255, green: 0x6D / 255, blue: 0x00 / 255)) }
                        if r.isFirstTrain { badgePill(store.t("tr.badge.first"), bg: Color(red: 0xE6 / 255, green: 0xF4 / 255, blue: 0xEA / 255), fg: Color(red: 0x13 / 255, green: 0x73 / 255, blue: 0x33 / 255)) }
                        if r.isLastTrain { badgePill(store.t("tr.badge.last"), bg: Color(red: 0xF3 / 255, green: 0xE8 / 255, blue: 0xFD / 255), fg: Color(red: 0x7B / 255, green: 0x1F / 255, blue: 0xA2 / 255)) }
                        Spacer()
                    }
                }
                // Action buttons: 地图/线路图/一卡通 on the
                // first row, 中国铁路/航空公司 on a second row
                // below when the route involves a railway /
                // airport station (user 2026-12-13 「有的话
                // 看看能不能放在下面」). Each row's buttons
                // share the row width equally and every button
                // is 50pt tall, icon over a single-line label.
                // Same measured-width enforcement as the home
                // actionsRow.
                GeometryReader { geo in
                    let extCount = (e.destIsRailway(r) ? 1 : 0) + (e.destIsAirport(r) ? 1 : 0)
                    let buttonWidth = max(0, (geo.size.width - 12) / 3)
                    let extWidth = extCount > 0
                        ? max(0, (geo.size.width - CGFloat(extCount - 1) * 6) / CGFloat(extCount))
                        : 0
                    VStack(spacing: 6) {
                    HStack(spacing: 6) {
                        // 地图 (user 2026-12-04): jump to the map
                        // tab in 地图 (MapKit) mode with the whole
                        // planned route traced on the real map.
                        Button {
                            store.bridge?.transferGoRouteOnRealMap()
                        } label: {
                            detailActionLabel(store.t("trd.viewMap")) {
                                // User-supplied navigation arrow
                                // (web/navarrow-icon.b64), template
                                // rendering so it follows the label
                                // colour; 18pt slot like neighbours.
                                if let img = UIImage(named: "NavArrowIcon") {
                                    Image(uiImage: img)
                                        .renderingMode(.template)
                                        .resizable().scaledToFit()
                                        .frame(width: 18, height: 18)
                                } else {
                                    Image(systemName: "location.fill")
                                        .font(.system(size: 16))
                                        .frame(height: 18)
                                }
                            }
                        }
                        .modifier(TransferActionButtonStyle(nativeGlass: true))
                        .frame(width: buttonWidth, height: 50)
                        // 线路图 (user 2026-12-04): jump to the
                        // line map with the whole planned route
                        // traced. Icon = user-supplied grey
                        // diamond / white turn arrow, cut out
                        // locally (web/viewroute-icon.b64,
                        // replaced 2026-12-13); transparent
                        // corners, so no rounded-rect clip.
                        Button {
                            if let first = r.stations.first {
                                store.bridge?.transferGoRouteOnLineMap(first)
                            }
                        } label: {
                            detailActionLabel(store.t("trd.viewRoute")) {
                                if let img = UIImage(named: "ViewRouteIcon") {
                                    Image(uiImage: img)
                                        .resizable().scaledToFit()
                                        .frame(width: 18, height: 18)
                                } else {
                                    Image(systemName: "map")
                                        .font(.system(size: 16))
                                        .frame(height: 18)
                                }
                            }
                        }
                        .modifier(TransferActionButtonStyle(nativeGlass: true))
                        .frame(width: buttonWidth, height: 50)
                        Button {
                            store.bridge?.transferOpenTransitApp()
                        } label: {
                            detailActionLabel(settings.t("transit." + store.city)) {
                                TransitAppIcon(city: store.city, size: 18)
                            }
                        }
                        .modifier(TransferActionButtonStyle(nativeGlass: true))
                        .frame(width: buttonWidth, height: 50)
                    }
                    .frame(height: 50)
                    if extCount > 0 {
                    HStack(spacing: 6) {
                        if e.destIsRailway(r) {
                            Button {
                                store.bridge?.transferOpenExternal(url: "cn.12306://",
                                                                    fallback: "https://apps.apple.com/cn/app/id564818797")
                            } label: {
                                detailActionLabel(store.t("tr.railway")) {
                                    // User-supplied 中国铁路 icon
                                    // (2026-12-17, cut out locally,
                                    // web/chinarail-icon.b64 decoded
                                    // by build.sh to ChinaRailIcon.png);
                                    // 18pt slot like 一卡通 neighbours.
                                    if let img = UIImage(named: "ChinaRailIcon") {
                                        Image(uiImage: img)
                                            .resizable().scaledToFit()
                                            .frame(width: 18, height: 18)
                                            .clipShape(RoundedRectangle(cornerRadius: 18 * 0.23, style: .continuous))
                                    } else {
                                        TrainIcon(color: .primary)
                                            .frame(width: 18, height: 18)
                                    }
                                }
                            }
                            .modifier(TransferActionButtonStyle(nativeGlass: true))
                            .frame(width: extWidth, height: 50)
                        }
                        if e.destIsAirport(r) {
                            Menu {
                                ForEach(Array(TransferTables.airlineApps.enumerated()), id: \.offset) { _, a in
                                    Button(a.name) {
                                        store.bridge?.transferOpenExternal(url: a.url, fallback: nil)
                                    }
                                }
                            } label: {
                                // SF Symbol only: airline entries
                                // stay name-text only. Same glass
                                // style as its neighbours (was the
                                // lone solid/bordered button, which
                                // also made it a different height).
                                detailActionLabel(store.t("tr.airlines")) {
                                    Image(systemName: "airplane")
                                        .font(.system(size: 16))
                                        .frame(height: 18)
                                }
                            }
                            .modifier(TransferActionButtonStyle(nativeGlass: true))
                            .frame(width: extWidth, height: 50)
                        }
                    }
                    .frame(height: 50)
                    }
                    }
                }
                .frame(height: (e.destIsRailway(r) || e.destIsAirport(r)) ? 106 : 50)
                if e.destIsRailway(r) || e.destIsAirport(r) {
                    HStack(spacing: 6) {
                        TravelerDestIcon()
                        VStack(alignment: .leading, spacing: 2) {
                            if e.destIsRailway(r) {
                                Text(e.railDestLabel(r))
                            }
                            if e.destIsAirport(r) {
                                Text(e.airportDestLabel(r))
                            }
                        }
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(TransferSolidCard())
    }


    private func summaryMetaLine(_ r: RouteOption, _ e: TransferEngine) -> String {
        var parts: [String] = []
        let tm = summaryTiming(r, e)
        if tm.waitMin > 0, tm.rank <= 1 {
            parts.append(e.li(["约等{w}分钟", "約等{w}分鐘", "~{w} min wait"])
                .replacingOccurrences(of: "{w}", with: String(tm.waitMin)))
        }
        if let f = r.fare { parts.append(store.displayFareText(r) ?? e.fareRangeText(f)) }
        parts.append(r.transfers == 0
            ? e.li(["直达", "直達", "Direct"])
            : store.t("tr.transfers", ["n": String(r.transfers)]))
        if let km = r.km { parts.append(store.t("tr.km", ["n": TransferEngine.kmText(km)])) }
        return parts.joined(separator: " · ")
    }

    private func metaText(_ r: RouteOption, _ e: TransferEngine) -> String {
        var s = ""
        if let f = r.fare { s += (store.displayFareText(r) ?? e.fareRangeText(f)) + " · " }
        s += store.t("tr.transfers", ["n": String(r.transfers)])
        if let km = r.km { s += " · " + store.t("tr.km", ["n": TransferEngine.kmText(km)]) }
        return s
    }

    /// Summary timing (B04/N01): canonical total — search
    /// base → base + (in-transit + first-train waiting) —
    /// identical to the list card and sort keys, with the
    /// 等候+在途 breakdown under it. A hand-picked train
    /// （灵活班次） re-anchors the total to that train's
    /// arrival instead. Unknown / after-last: 时刻待确认
    /// and 约N分钟， never a definite arrival (B03).
    private func summaryTiming(_ r: RouteOption,
                               _ e: TransferEngine) -> TransferEngine.RouteTiming {
        var tm = e.routeTiming(r)
        if !store.pickedTrains.isEmpty, tm.rank <= 1 {
            let legs = store.anchoredLegsFor(r)
            if !legs.isEmpty, legs.allSatisfy({ $0.train != nil }),
               let l = legs.last?.train {
                tm.totalMin = max(tm.rideMin, l.arriveMin - tm.baseSvc)
                tm.waitMin = max(0, tm.totalMin - tm.rideMin)
            }
        }
        return tm
    }

    private func summaryTimeText(_ r: RouteOption, _ e: TransferEngine) -> String {
        let tm = summaryTiming(r, e)
        if tm.rank <= 1 {
            return "\(e.fmtSvcMin(tm.baseSvc)) → \(e.fmtSvcMin(tm.arriveSvc))"
        }
        return e.unknownTimeText()
    }

    private func summaryMinutes(_ r: RouteOption, _ e: TransferEngine) -> Int {
        let tm = summaryTiming(r, e)
        return tm.rank <= 1 ? tm.totalMin : r.minutes
    }

    /// 等候/在途 breakdown from the same picked-aware
    /// timing as the summary clock, so adjusting a train
    /// in the 其他班次 timetable moves all three numbers
    /// together （出行时间同步）.
    private func summaryBreakdownText(_ r: RouteOption,
                                      _ e: TransferEngine) -> String {
        let tm = summaryTiming(r, e)
        guard tm.waitMin > 0, tm.rank <= 1 else { return "" }
        return e.li(["等候{w}分钟 · 在途{n}分钟",
                     "等候{w}分鐘 · 在途{n}分鐘",
                     "Wait {w} min · ride {n} min"])
            .replacingOccurrences(of: "{w}", with: String(tm.waitMin))
            .replacingOccurrences(of: "{n}", with: String(tm.rideMin))
    }

    private func summaryMinutesText(_ r: RouteOption, _ e: TransferEngine) -> String {
        let tm = summaryTiming(r, e)
        // Pure-22 total is second-precise when no timetable
        // wait is folded in (approx total, or zero wait);
        // with a wait the clock total stays minute-precise
        // and the breakdown shows 在途 to the second.
        if let s = e.routeTotalSeconds(r), tm.rank > 1 || tm.waitMin == 0 {
            return (tm.rank > 1 ? "约" : "") + e.fmtRideSeconds(s)
        }
        if tm.rank <= 1 {
            return store.t("tr.minutes", ["n": String(summaryMinutes(r, e))])
        }
        return e.approxMinutesText(summaryMinutes(r, e))
    }

    private func badgePill(_ text: String, bg: Color, fg: Color) -> some View {
        // Capsule with a 24pt minimum (same as badgeCircle):
        // the B08 badge reads 少/Few, and longer words in
        // other languages must grow instead of clipping.
        Text(text)
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(fg)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 5)
            .frame(minWidth: 24, minHeight: 24)
            .background(bg, in: Capsule())
    }

    // Route-detail action button label: icon over a single-line
    // caption, fixed height so every button in the row matches.
    // Long names (other languages) shrink, never wrap vertical.
    private func detailActionLabel<Icon: View>(_ title: String,
                                               @ViewBuilder icon: () -> Icon) -> some View {
        VStack(spacing: 3) {
            icon()
            Text(title)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 36)
    }

    // Trip start / trip bar (web .trd-trip-start / .trd-tripbar).
    @ViewBuilder
    private func tripBar(_ r: RouteOption, _ e: TransferEngine) -> some View {
        // Walk-only same-station transfer: nothing to ride,
        // no 开始行程.
        if !r.segments.contains(where: { !$0.virtual }) {
            EmptyView()
        } else if store.pageTripIdx == nil || (store.tripActive && !store.isActiveTripRoute(r)) {
            VStack(spacing: 6) {
                // C83 (user screenshot 2026-12-26): 开始行程
                // is single-layer native Liquid Glass —
                // system .glassProminent capsule tinted
                // accent (gray when the route cannot
                // start), no hand-built backing/border/
                // shadow under it. Glass off / below
                // iOS 26 falls back to .borderedProminent
                // via TransferActionButtonStyle.
                Button {
                    store.startPageTrip()
                } label: {
                    Text(store.t("trip.start"))
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                }
                .modifier(TransferActionButtonStyle(
                    prominentBlue: true,
                    tint: e.routeServiceRank(r) <= 2
                        ? Color.accentColor : Color.gray))
                .disabled(e.routeServiceRank(r) > 2)
                // B03: before-first / unknown routes explain
                // themselves before the tap — starting enters
                // the awaiting state, it does not count down.
                if e.routeServiceRank(r) == 1 || e.routeServiceRank(r) == 2 {
                    Text(e.routeOpWarning(r))
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.orange)
                }
                // Next train at the departure station (estimated,
                // same grid as the timetable page).
                if let seg = r.segments.first(where: { !$0.virtual }),
                   let from = r.stations.first {
                    nextTrainLine(station: from, seg: seg,
                                  next: r.stations.dropFirst().first, e: e)
                }
            }
        } else if let info = store.currentTripInfo, !store.tripActive || store.isActiveTripRoute(r) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    if info.arrived {
                        Text(store.t("trip.arrived"))
                            .font(.headline)
                    } else if info.awaitingBoarding {
                        // Awaiting pause: transfer (user
                        // 2026-12-09) or a not-yet-started /
                        // unknown pending leg (B03). Nothing
                        // auto-advances and no ETA countdown
                        // is shown for before-first / unknown
                        // legs — only the first-train time (or
                        // 时刻待确认）, 查看首班 and 确认已上车.
                        let pending = store.tripPendingLeg(r, segIndex: info.segIndex)
                        if pending?.state == .beforeFirst {
                            Text("\(e.li(["未到首班", "未到首班", "Before first train"])) · \(info.nextLineName)")
                                .font(.headline)
                            if let next = pending?.nextMin {
                                Text(e.li(["首班 {t}", "首班 {t}", "First train {t}"])
                                    .replacingOccurrences(of: "{t}", with: e.fmtSvcMin(next)))
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                        } else if pending?.state == .unknown {
                            Text("\(e.unknownTimeText()) · \(info.nextLineName)")
                                .font(.headline)
                            Text(e.li(["确认已上车后开始计时", "確認已上車後開始計時",
                                       "Timing starts once you confirm boarding"]))
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        } else {
                            Text("\(store.t("trip.transfer")) \(info.nextLineName)")
                                .font(.headline)
                            Text("\(store.t("trip.remain", ["n": String(info.remainStops)])) · \(store.t("trip.eta", ["n": String(info.remainMin)]))")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        if pending?.state == .beforeFirst,
                           info.segIndex >= 0, info.segIndex < r.segments.count {
                            Button(e.li(["查看首班", "查看首班", "View first train"])) {
                                store.bridge?.transferOpenStationDetail(
                                    r.segments[info.segIndex].from)
                            }
                            .font(.subheadline.weight(.semibold))
                            .buttonStyle(.plain)
                            .foregroundColor(.accentColor)
                        }
                        if info.segIndex >= 0, info.segIndex < r.segments.count {
                            let seg = r.segments[info.segIndex]
                            let startIdx = e.tripSegStartIndex(r, info.segIndex)
                            nextTrainLine(station: seg.from, seg: seg,
                                          next: startIdx + 1 < r.stations.count
                                              ? r.stations[startIdx + 1] : nil,
                                          e: e,
                                          at: e.conditionMoment().map {
                                              $0.addingTimeInterval(Double(max(0, r.minutes - info.remainMin)) * 60)
                                          })
                        }
                    } else {
                        // Riding: next station / remaining switch
                        // automatically by the timetable estimate
                        // (no 到站 button any more).
                        Text("\(store.t("trip.next")) \(e.stNameStr(info.next ?? ""))")
                            .font(.headline)
                        Text("\(store.t("trip.remain", ["n": String(info.remainStops)])) · \(store.t("trip.eta", ["n": String(info.remainMin)]))")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        // Next-train line only before the first
                        // departure (at the origin); once riding
                        // it would describe the train behind.
                        if (store.pageTripIdx ?? 0) == 0,
                           let seg = e.tripRiddenSeg(r, 0) {
                            nextTrainLine(station: info.current, seg: seg,
                                          next: info.next, e: e,
                                          at: e.conditionMoment().map {
                                              $0.addingTimeInterval(Double(max(0, r.minutes - info.remainMin)) * 60)
                                          })
                        }
                    }
                }
                Spacer()
                if info.awaitingBoarding {
                    let pendingState = store.tripPendingLeg(r, segIndex: info.segIndex)?.state
                    Button(pendingState == .beforeFirst || pendingState == .unknown
                           ? e.li(["确认已上车", "確認已上車", "I have boarded"])
                           : store.t("trip.confirmBoarding")) {
                        store.confirmBoarding()
                    }
                    .modifier(TransferActionButtonStyle())
                }
                Button(store.t("trip.exit")) {
                    store.exitPageTrip()
                }
                .modifier(TransferActionButtonStyle())
            }
            .padding(14)
            .modifier(TransferSolidCard())
        }
    }

    // One secondary line with the next-train estimate, refreshed
    // every 30 s so the minute count keeps up; renders nothing
    // when the station/line has no timetable data. The estimate
    // is answered at the search-condition departure time when
    // one is set (the whole detail page is planned around it —
    // user 2026-11-30: picked tomorrow 07:04 but the line said
    // 末班车已过 from the current 23:05), otherwise at now.
    // `at` overrides the reference (the in-trip line passes the
    // condition time plus the elapsed ride minutes).
    private func nextTrainLine(station: String, seg: RouteSegment,
                               next: String?, e: TransferEngine,
                               at: Date? = nil) -> some View {
        TimelineView(.periodic(from: .now, by: 30)) { _ in
            let ref = at ?? e.conditionMoment() ?? Date()
            let txt = e.nextTrainText(station: station, seg: seg, nextStation: next, now: ref)
            if !txt.isEmpty {
                Text(txt)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
    }

    // Detail head (web .trd-head): chips, sum, opwarn, fare note.
    private func detailHead(_ r: RouteOption, _ e: TransferEngine) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            MapBadgeFlowLayout(spacing: 6) {
                ForEach(Array(e.sameStationBadges(r).enumerated()),
                        id: \.offset) { bi, ln in
                    if bi > 0 {
                        Text("▸").font(.caption).foregroundColor(.secondary)
                    }
                    LineBadgeView(parts: e.badgeParts(ln),
                                  colorHex: ln.color, textHex: ln.text,
                                  large: true)
                }
                ForEach(Array(r.segments.enumerated()), id: \.offset) { si, seg in
                    if si > 0, !seg.virtual, !r.segments[si - 1].virtual {
                        Text("▸")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    if !seg.virtual {
                        LineBadgeView(parts: e.segBadgeParts(seg),
                                      colorHex: seg.color, textHex: seg.text, large: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(sumText(r, e))
                .font(.subheadline.weight(.semibold))
            let warn = e.routeOpWarning(r)
            if !warn.isEmpty {
                Text("⚠ \(warn)")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.orange)
            }
            HStack(spacing: 6) {
                FareNoteIcon()
                Text(e.fareText(
                    r,
                    displayNum: store.offPeakHalf(r)
                        ? r.fare.map {
                            e.fareRangeNum(Double($0) / 2)
                          }
                        : nil,
                    offPeakNote: store.offPeakHalf(r)))
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundColor(e.fareWarn(r)
                             ? Color(red: 0xB2 / 255, green: 0x6A / 255, blue: 0x00 / 255)
                             : .secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(TransferSolidCard())
    }

    private func sumText(_ r: RouteOption, _ e: TransferEngine) -> String {
        var s = summaryMinutesText(r, e)
        // Total walking metres across every boundary
        // (2026-12-06); falls back to the old virtual-only
        // total when no boundary has data.
        let walk = e.walkTotalText(r)
        if !walk.isEmpty {
            s += " · " + walk
        } else {
            let old = e.walkDistTotal(r)
            if !old.isEmpty { s += " · " + store.t("trd.walk", ["dist": old]) }
        }
        if let f = r.fare { s += " · " + (store.displayFareText(r) ?? e.fareRangeText(f)) }
        s += " · " + store.t("tr.stops", ["n": String(r.stops)])
        return s
    }

    // Timeline (web .trd-body).
    private func timeline(_ r: RouteOption, _ e: TransferEngine) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let first = r.segments.first {
                stationNode(name: first.from, kind: .origin(color: first.virtual ? nil : first.color), e: e)
            }
            ForEach(Array(r.segments.enumerated()), id: \.offset) { i, seg in
                // Through-running segments board without a
                // transfer — no transfer node between them.
                if i > 0, !seg.virtual, !r.segments[i - 1].virtual, !seg.through {
                    transferNode(r, e, i: i)
                }
                if seg.virtual {
                    walkNode(r, e, i: i)
                } else {
                    segRow(r, e, i: i)
                }
            }
            if let last = r.segments.last {
                stationNode(name: last.to, kind: .dest(color: last.virtual ? nil : last.color), e: e)
                if !last.virtual {
                    let rest = e.restroomDoorText(station: last.to, seg: last)
                    if !rest.isEmpty {
                        Text(rest)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .padding(.leading, 26)
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(TransferSolidCard())
    }

    enum NodeKind {
        case origin(color: String?)
        case dest(color: String?)
    }

    private func stationNode(name: String, kind: NodeKind, e: TransferEngine) -> some View {
        let colorHex: String?
        switch kind {
        case .origin(let c): colorHex = c
        case .dest(let c): colorHex = c
        }
        return Button {
            store.bridge?.transferGoStationOnMap(name)
        } label: {
            HStack(spacing: 12) {
                Circle()
                    .stroke(colorHex.map { transferColor(fromHex: $0) } ?? Color.secondary, lineWidth: 3)
                    .frame(width: 14, height: 14)
                Text(e.stNameStr(name))
                    .font(.headline)
                    .foregroundColor(.primary)
                Spacer()
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func segRow(_ r: RouteOption, _ e: TransferEngine, i: Int) -> some View {
        let seg = r.segments[i]
        // B07: trip progress highlights only the trip route,
        // never a browsed second route's detail.
        let onTripRoute = !store.tripActive || store.isActiveTripRoute(r)
        let isNow = onTripRoute && store.pageTripIdx != nil && e.tripSegIndex(route: r, pageTripIdx: store.pageTripIdx!) == i
        let isDone = onTripRoute && store.pageTripIdx != nil && e.tripSegIndex(route: r, pageTripIdx: store.pageTripIdx!) > i
        let leg = store.anchoredLegsFor(r).first(where: { $0.segIndex == i })
        let dir = e.segDirection(seg)
        // Wide merged badge （大兴机场线-京雄快线）: direction
        // and ride text move to their own line instead of
        // being squeezed beside the badge (2026-12-13).
        let wideBadge = TransferBadgeRows.estimatedWidth(
            e.segBadgeParts(seg), large: true) > 170
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(transferColor(fromHex: seg.color))
                    .frame(width: 4, height: 30)
                LineBadgeView(parts: e.segBadgeParts(seg),
                              colorHex: seg.color, textHex: seg.text, large: true)
                if seg.through {
                    Text(store.t("tr.throughTag"))
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(Color(red: 0x17 / 255, green: 0x72 / 255, blue: 0x45 / 255))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Color(red: 0x17 / 255, green: 0x72 / 255, blue: 0x45 / 255).opacity(0.13),
                                    in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                }
                if !wideBadge {
                    if !dir.isEmpty {
                        Text(store.t("trd.toward", ["st": e.dirStationStr(dir, lineKey: seg.line, station: seg.from)]))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 4)
                    Text(e.segRideSeconds(seg).map { "\(seg.stops)站 · \(e.fmtRideSeconds($0))" } ?? store.t("trd.ride", ["n": String(seg.stops), "min": String(e.segRideMinutes(seg))]))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
            if wideBadge {
                HStack(spacing: 8) {
                    if !dir.isEmpty {
                        Text(store.t("trd.toward", ["st": e.dirStationStr(dir, lineKey: seg.line, station: seg.from)]))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    Spacer(minLength: 4)
                    Text(e.segRideSeconds(seg).map { "\(seg.stops)站 · \(e.fmtRideSeconds($0))" } ?? store.t("trd.ride", ["n": String(seg.stops), "min": String(e.segRideMinutes(seg))]))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                .padding(.leading, 14)
            }
            anchoredTrainBlock(r, e, i: i, leg: leg)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .background(isNow ? Color.accentColor.opacity(0.10) : Color.clear,
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .opacity(isDone ? 0.4 : 1)
    }

    /// The anchored train for one segment （确定的班次）:
    /// 发车 → 到达 · 开往方向（当前） · 本车终点， with the
    /// expandable 其他班次 list （灵活班次 picks) and the
    /// 更多班次 full-day entry. Grid (non-Beijing) trains are
    /// labelled 预估； unreachable short trains are greyed
    /// with their terminus; trains earlier than the reachable
    /// time are marked 早于可到达时间.
    @ViewBuilder
    private func anchoredTrainBlock(_ r: RouteOption, _ e: TransferEngine,
                                    i: Int, leg: AnchoredLeg?) -> some View {
        if let leg = leg, !leg.hasData {
            // Unknown segment: say so per segment (B03/B05),
            // no train times invented for it.
            Text(e.legReasonText(leg, seg: r.segments[i], isFirst: i == 0))
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.orange)
                .padding(.leading, 14)
        } else if let leg = leg, leg.hasData {
            if let tr = leg.train {
                VStack(alignment: .leading, spacing: 4) {
                    if leg.state == .beforeFirst {
                        Text(e.legReasonText(leg, seg: r.segments[i], isFirst: i == 0))
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.orange)
                    }
                    HStack(spacing: 6) {
                        Text(trainLineText(tr, seg: r.segments[i], e: e, current: true))
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(tr.through ? Color(red: 0x17 / 255, green: 0x72 / 255, blue: 0x45 / 255) : .primary)
                        Spacer()
                        otherTrainsEntry(r, e, i: i, tr: tr)
                    }
                    if store.expandedTrains == i {
                        ForEach(Array(leg.alternatives.enumerated()), id: \.offset) { _, alt in
                            trainAltRow(r, e, i: i, leg: leg, alt: alt, current: tr)
                        }
                        Button(store.t("trd.moreTrains")) {
                            store.fullTrainsFor = store.fullTrainsFor == i ? -1 : i
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.accentColor)
                        if store.fullTrainsFor == i {
                            fullTrainsList(r, e, i: i, leg: leg)
                        }
                    }
                }
                .padding(.leading, 14)
            } else if leg.state != .rideable {
                // 未到首班 / 已过末班 per segment, with the
                // next train named (B05) — not a blanket
                // 已过末班 for a pre-first segment.
                Text(e.legReasonText(leg, seg: r.segments[i], isFirst: i == 0))
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(leg.state == .afterLast ? .red : .orange)
                    .padding(.leading, 14)
            }
        }
    }

    /// 「其他班次」 entry (user 2026-12-17 「也做成新版
    /// 时刻表」): when this segment's boarding station /
    /// line / direction has a harvested full-day table,
    /// push the same new timetable page as station detail
    /// （概要卡 / 工作日·节假日·切换方向 / 下一班 /
    /// 分钟网格区间圈图例）, opened at that station, line
    /// and direction, where tapping a minute re-times
    /// the trip to that train (user 2026-12-17
    /// 「调整时间」+「出行时间同步」). Segments without
    /// a full-day table
    /// keep the original expandable 其他班次 list below
    /// (alternatives + 更多班次， estimates labelled).
    @ViewBuilder
    private func otherTrainsEntry(_ r: RouteOption,
                                  _ e: TransferEngine,
                                  i: Int,
                                  tr: AnchoredTrain) -> some View {
        let seg = r.segments[i]
        if e.timetableHiddenReason(station: seg.from,
                                   lineKey: seg.line) != nil {
            EmptyView()
        } else if e.fullDayTable(station: seg.from, line: seg.line,
                          dir: tr.direction, weekend: false) != nil
            || e.fullDayTable(station: seg.from, line: seg.line,
                              dir: tr.direction, weekend: true) != nil {
            // Pick-a-train context: usable minutes are the
            // ones whose train reaches the alighting
            // station; transfer legs also need the train
            // to be catchable after the previous arrival
            // + walk. The first ride leg has no ready
            // floor — picking any train moves the whole
            // departure condition to it.
            let base = e.departBase()
            // B63 AP-1: pass the segment line so AP picks
            // its 周五 / 周一至周四·双休日 bucket, not the
            // generic weekday/weekend one.
            let ctx = e.svcContext(for: base, line: seg.line)
            let bucket = ctx.weekend
            let table = e.fullDayTable(station: seg.from,
                                       line: seg.line,
                                       dir: tr.direction,
                                       weekend: bucket,
                                       holiday: ctx.holiday)
            let usable: Set<Int>? = table.map { table in
                var s: Set<Int> = []
                for row in table.byHour {
                    for m in row.minutes {
                        let clock = row.hour * 60 + m
                        if e.trainCovers(seg,
                                         terminus: table.terminus[clock]) {
                            s.insert(clock < 240 ? clock + 1440 : clock)
                        }
                    }
                }
                return s
            }
            let legs = store.anchoredLegsFor(r)
            let leg = legs.first(where: { $0.segIndex == i })
            let prev = legs.last(where: { $0.segIndex < i })
            let ready: Int? = prev?.train.map {
                $0.arriveMin + (leg?.walkMin ?? 0)
            }
            NavigationLink {
                StationsFullDayTimetableView(
                    translate: { store.t($0, $1) },
                    engine: e,
                    station: seg.from,
                    lineKey: seg.line,
                    dirName: tr.direction,
                    now: base,
                    pickCurrentSvcMin: tr.departMin,
                    pickWeekend: bucket,
                    pickHoliday: ctx.holiday,
                    pickReadySvcMin: ready,
                    pickUsableSvcMins: usable,
                    onPickSvcMin: { departMin in
                        store.pickTrainFromTimetable(
                            route: r, segIndex: i,
                            departMin: departMin)
                    })
            } label: {
                Text(store.t("trd.otherTrains"))
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.accentColor)
            }
            .buttonStyle(.plain)
        } else {
            Button(store.t("trd.otherTrains")) {
                store.expandedTrains = store.expandedTrains == i ? -1 : i
            }
            .font(.caption.weight(.semibold))
            .foregroundColor(.accentColor)
        }
    }

    private func trainLineText(_ tr: AnchoredTrain, seg: RouteSegment,
                               e: TransferEngine, current: Bool) -> String {
        var s = "\(e.fmtSvcMin(tr.departMin)) → \(e.fmtSvcMin(tr.arriveMin))"
        s += " · " + store.t("trd.toward", ["st": e.dirStationStr(tr.direction, lineKey: seg.line, station: seg.from)])
        if current { s += store.t("trd.currentTrain") }
        if let term = tr.terminus, term != tr.direction, term != "始发空车" {
            // 区间车标明区间终点：区间车·终点X (not just 区间车).
            s += " · " + (tr.isShort
                ? store.t("tt.shortRouteTerminus", ["s": e.dirStationStr(term)])
                : store.t("trd.trainTerminus", ["st": e.dirStationStr(term)]))
        } else if tr.isShort {
            s += " · " + store.t("trd.shortTrain")
        }
        if tr.through { s += " · " + store.t("tr.throughTag") }
        if tr.estimated { s += " · " + store.t("trd.estimated") }
        return s
    }

    private func trainAltRow(_ r: RouteOption, _ e: TransferEngine, i: Int,
                             leg: AnchoredLeg, alt: AnchoredTrain,
                             current: AnchoredTrain) -> some View {
        let seg = r.segments[i]
        let isCurrent = alt.departMin == current.departMin
        // Reachable time for this leg = current train's
        // departure minus any wait is unknowable here; the
        // anchored leg's ready time is departMin - wait, so
        // approximate with: earlier than the current train
        // AND not pickable because the previous leg arrives
        // later. The engine re-anchors on pick anyway; the
        // label uses the previous leg's arrival + walk.
        let legs = store.anchoredLegsFor(r)
        var ready = Int(e.svcContext(for: e.departBase()).svcMin)
        if let prev = legs.last(where: { $0.segIndex < i }), let pt = prev.train {
            ready = pt.arriveMin + leg.walkMin
        }
        let tooEarly = !isCurrent && alt.departMin < ready
        let unusable = !alt.reachable || tooEarly
        return Button {
            if !unusable && !isCurrent {
                store.pickTrain(segIndex: i, departMin: alt.departMin)
            }
        } label: {
            HStack(spacing: 6) {
                Text(trainLineText(alt, seg: seg, e: e, current: isCurrent))
                    .font(.subheadline)
                    .foregroundColor(unusable ? .secondary : .primary)
                if !alt.reachable, let term = alt.terminus {
                    Text(store.t("trd.notReach", ["st": e.stNameStr(term), "to": e.stNameStr(seg.to)]))
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else if tooEarly {
                    Text(store.t("trd.tooEarly"))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                if isCurrent {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundColor(.accentColor)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(unusable ? 0.55 : 1)
    }

    /// 更多班次： the whole day's departures for this segment
    /// (Beijing real table; grid cities show the estimate
    /// grid, labelled). Tapping a usable one picks it.
    @ViewBuilder
    private func fullTrainsList(_ r: RouteOption, _ e: TransferEngine,
                                i: Int, leg: AnchoredLeg) -> some View {
        let seg = r.segments[i]
        let legs = store.anchoredLegsFor(r)
        let ready: Int = {
            if let prev = legs.last(where: { $0.segIndex < i }), let pt = prev.train {
                return pt.arriveMin + leg.walkMin
            }
            return Int(e.svcContext(for: e.departBase()).svcMin)
        }()
        if let got = e.anchoredDeps(seg, nextStation: nextStationOf(r, segIndex: i),
                                     now: e.departBase()) {
            let byHour = Dictionary(grouping: got.deps, by: { ($0.min % 1440) / 60 })
            VStack(alignment: .leading, spacing: 3) {
                ForEach(byHour.keys.sorted(), id: \.self) { h in
                    HStack(alignment: .top, spacing: 6) {
                        Text(String(format: "%02d", h))
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .frame(width: 22, alignment: .leading)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 52), spacing: 4)],
                                  alignment: .leading, spacing: 4) {
                            ForEach(Array((byHour[h] ?? []).enumerated()), id: \.offset) { _, c in
                                let covers = e.trainCovers(seg, terminus: c.terminus)
                                let usable = covers && c.min >= ready
                                Button {
                                    if usable { store.pickTrain(segIndex: i, departMin: c.min) }
                                } label: {
                                    Text(e.fmtSvcMin(c.min).suffix(2))
                                        .font(.caption.monospacedDigit())
                                        .foregroundColor(usable ? .primary : .secondary)
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 2)
                                        .background(
                                            leg.train?.departMin == c.min
                                                ? Color.accentColor.opacity(0.18) : Color.clear,
                                            in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .opacity(usable ? 1 : 0.5)
                            }
                        }
                    }
                }
                if got.deps.first?.estimated == true {
                    Text(store.t("trd.estimated"))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.top, 2)
        }
    }

    private func nextStationOf(_ r: RouteOption, segIndex i: Int) -> String? {
        var stIdx = 0
        for (k, seg) in r.segments.enumerated() {
            if k == i {
                return stIdx + 1 < r.stations.count ? r.stations[stIdx + 1] : nil
            }
            stIdx += seg.virtual ? 1 : seg.stops
        }
        return nil
    }

    @ViewBuilder
    private func transferNode(_ r: RouteOption, _ e: TransferEngine, i: Int) -> some View {
        if i > 0, i < r.segments.count {
        let seg = r.segments[i]
        let prev = r.segments[i - 1]
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                splitDot(top: prev.color, bottom: seg.color)
                VStack(alignment: .leading, spacing: 3) {
                    Button {
                        store.bridge?.transferGoStationOnMap(seg.from)
                    } label: {
                        Text(e.stNameStr(seg.from))
                            .font(.headline)
                            .foregroundColor(.primary)
                    }
                    .buttonStyle(.plain)
                    HStack(spacing: 5) {
                        Text(nodeLabel(r, e, i: i))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        if e.fastTransferAt(r, i) {
                            Button {
                                store.showFastTransfer(r, i)
                            } label: {
                                Text(store.t("tr.fastTag"))
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(Color(red: 0x17 / 255, green: 0x72 / 255, blue: 0x45 / 255))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(Color(red: 0x17 / 255, green: 0x72 / 255, blue: 0x45 / 255).opacity(0.13),
                                                in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                        if e.tidalBlockedAtRoute(r, i) {
                            Text(store.t("tr.tidalBan"))
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Color(red: 1, green: 0x3B / 255, blue: 0x30 / 255),
                                            in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                        }
                    }
                    guideLines(e.carriageLines(r, i))
                    guideLines(e.doorLines(r, i))
                    guideLines(e.tipLines(r, i))
                    // Restroom nearest door for the alighting
                    // leg (high-confidence data only).
                    let rest = e.restroomDoorText(station: seg.from, seg: prev)
                    if !rest.isEmpty { guideLines([rest]) }
                }
                Spacer()
                Image(systemName: store.transferFocus == i ? "chevron.up" : "chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.secondary)
            }
            .contentShape(Rectangle())
            .onTapGesture { store.toggleTd(i) }
            if store.transferFocus == i {
                transferDetail(r, e, i: i)
                    .padding(.leading, 26)
            }
        }
        .padding(.vertical, 6)
        }
    }

    private func nodeLabel(_ r: RouteOption, _ e: TransferEngine, i: Int) -> String {
        let vi = e.virtualInfoFor(r, i)
        if !vi.isEmpty { return vi }
        if e.isVirtualAt(r, i) { return store.t("tr.virtualTag") }
        return e.transferNodeText(r, i)
    }

    @ViewBuilder
    private func walkNode(_ r: RouteOption, _ e: TransferEngine, i: Int) -> some View {
        if i >= 0, i < r.segments.count {
        let seg = r.segments[i]
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                Circle()
                    .fill(Color.secondary.opacity(0.5))
                    .frame(width: 14, height: 14)
                VStack(alignment: .leading, spacing: 3) {
                    Button {
                        store.bridge?.transferGoStationOnMap(seg.from)
                    } label: {
                        Text(seg.from == seg.to
                             ? e.stNameStr(seg.from)
                             : "\(e.stNameStr(seg.from)) → \(e.stNameStr(seg.to))")
                            .font(.headline)
                            .foregroundColor(.primary)
                    }
                    .buttonStyle(.plain)
                    HStack(spacing: 4) {
                        Image(systemName: "figure.walk")
                            .font(.caption)
                        Text(e.virtualInfoFor(r, i))
                        Text("· \(store.t("trd.walkMin", ["n": String(e.walkMinutesAt(r, i))]))")
                    }
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    guideLines(e.carriageLines(r, i))
                    guideLines(e.doorLines(r, i))
                    guideLines(e.tipLines(r, i))
                }
                Spacer()
                Image(systemName: store.transferFocus == i ? "chevron.up" : "chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.secondary)
            }
            .contentShape(Rectangle())
            .onTapGesture { store.toggleTd(i) }
            if store.transferFocus == i {
                transferDetail(r, e, i: i)
                    .padding(.leading, 26)
            }
        }
        .padding(.vertical, 6)
        }
    }

    private func guideLines(_ lines: [String]) -> some View {
        ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
            Text(line)
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }

    private func splitDot(top: String, bottom: String) -> some View {
        // Web .dot-split: conic-gradient(from 90deg, seg 0-180,
        // prev 180-360) — seg colour on the bottom half, prev on top.
        ZStack {
            Circle().fill(transferColor(fromHex: top))
            BottomHalfCircle().fill(transferColor(fromHex: bottom))
            Circle().fill(Color(uiColor: .systemBackground)).frame(width: 5, height: 5)
        }
        .frame(width: 14, height: 14)
    }

    // Expanded transfer detail (web .tr-transfer-detail).
    @ViewBuilder
    private func transferDetail(_ r: RouteOption, _ e: TransferEngine, i: Int) -> some View {
        if i >= 0, i < r.segments.count {
        let seg = r.segments[i]
        VStack(alignment: .leading, spacing: 6) {
            Text(store.t("tr.transferAt", ["st": e.stNameStr(seg.from)]))
                .font(.subheadline.weight(.semibold))
            if !seg.virtual, i > 0, !r.segments[i - 1].virtual {
                MapBadgeFlowLayout(spacing: 6) {
                    let prev = r.segments[i - 1]
                    LineBadgeView(parts: e.segBadgeParts(prev),
                                  colorHex: prev.color, textHex: prev.text, large: true)
                    Text("→").foregroundColor(.secondary)
                    LineBadgeView(parts: e.segBadgeParts(seg),
                                  colorHex: seg.color, textHex: seg.text, large: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Text(detailWalkText(r, e, i: i))
                .font(.subheadline)
                .foregroundColor(.secondary)
            if e.fastTransferAt(r, i), let entry = e.fastTransferEntry(r, i) {
                HStack(spacing: 5) {
                    Text(store.t("tr.fastTag"))
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(Color(red: 0x17 / 255, green: 0x72 / 255, blue: 0x45 / 255))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Color(red: 0x17 / 255, green: 0x72 / 255, blue: 0x45 / 255).opacity(0.13),
                                    in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    Text(store.t(entry.noteKey))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            if e.tidalBlockedAtRoute(r, i) {
                HStack(spacing: 5) {
                    Text(store.t("tr.tidalBan"))
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Color(red: 1, green: 0x3B / 255, blue: 0x30 / 255),
                                    in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    Text(store.t("tr.tidalHours"))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            let exits = e.vtExitText(r, i)
            if !exits.isEmpty {
                Text(exits)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            // Transfer explanation （换乘说明）: tidal windows,
            // hub routing, virtual-transfer route / billing.
            let note = e.transferNoteText(r, i)
            if !note.isEmpty {
                Text(note)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            // 「不准确？」 (2026-12-06 车门提示 batch): local
            // feedback text the user can copy and send through
            // the app's own channels — no network reporting.
            Button(store.t("trd.inaccurate")) {
                let a = i > 0 ? r.segments[i - 1] : seg
                feedbackText = store.t("trd.feedbackText", [
                    "st": e.stNameStr(seg.from),
                    "a": e.lineNameByKey(a.line),
                    "b": e.lineNameByKey(seg.line),
                ])
                feedbackShown = true
            }
            .font(.caption)
            .foregroundColor(.secondary)
            if !seg.virtual {
                Button(store.t("tr.editTransfer")) {
                    store.toggleEditTransfer(i)
                }
                .modifier(TransferSolidButtonStyle())
                if store.editAltFor == i {
                    let alts = e.transferAlternatives(r, i)
                    if alts.isEmpty {
                        Text(store.t("tr.editNone"))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    } else {
                        MapBadgeFlowLayout(spacing: 6) {
                            ForEach(alts, id: \.self) { alt in
                                Button(e.stNameStr(alt)) {
                                    store.applyTransferEdit(at: i, alt: alt)
                                }
                                .modifier(TransferSolidButtonStyle())
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if !store.editMsg.isEmpty {
                        Text(store.editMsg)
                            .font(.subheadline)
                            .foregroundColor(.red)
                    }
                }
            }
        }
        .padding(.vertical, 4)
        }
    }

    private func detailWalkText(_ r: RouteOption, _ e: TransferEngine, i: Int) -> String {
        let td = e.tdWalkDist(r, i)
        if !td.isEmpty { return store.t("tr.transferWalk", ["dist": td]) }
        let est = e.transferEstFor(r, i)
        if let est = est, est.nc {
            if let d = e.transferDistFor(r, i) {
                return store.t("tr.transferNcDist", ["dist": String(d)])
            }
            return store.t("tr.transferNc", estVars(est))
        }
        if let d = e.transferDistFor(r, i) {
            if let ft = e.transferFormDistText(r, i, dist: d) { return ft }
            return store.t("tr.transferDist", ["dist": String(d)])
        }
        if let ft = e.transferFormDistText(r, i) { return ft }
        if let est = est, est.out {
            return store.t("tr.transferOut", estVars(est))
        }
        if let est = est {
            return store.t("tr.transferEst", estVars(est))
        }
        let vi = e.virtualInfoFor(r, i)
        if !vi.isEmpty { return vi }
        return store.t("tr.inStation")
    }

    private func estVars(_ est: TransferEst) -> [String: String] {
        var v: [String: String] = [:]
        if let d = est.dist { v["dist"] = String(d) }
        if let m = est.min { v["min"] = String(m) }
        return v
    }
}

/// Bottom semicircle (web .dot-split lower half).
struct BottomHalfCircle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        // SwiftUI angles grow clockwise (y down): 0° = right,
        // 90° = down — the bottom half is 0°...180°.
        p.addArc(center: center, radius: radius,
                 startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
        p.closeSubpath()
        return p
    }
}
