import UIKit
import SwiftUI
import Combine

// MARK: - Native Transfer hosting (Transfer tab -> SwiftUI, SDK 27.2)
//
// Mirrors SettingsHosting: tapping 换乘 no longer calls the web's
// setTab('transfer') — the web transfer panel is never shown. The
// native TransferHostingController is added as a child view and the
// WKWebView is hidden underneath (it stays loaded, so every
// evaluateJavaScript bridge call still works).
//
// Layout matches the Settings page: full-bleed under the status bar
// and the floating tab-bar capsule on iPhone (capsule clearance as
// additionalSafeAreaInsets.bottom), below the top capsule on iPad,
// clear of the Duo sidebar when unfolded. The page background
// follows rootBackgroundColor() for the transfer tab (white light /
// #000000 dark) so the strips under the status bar and capsule
// never show as a mismatched band. Theme follows the Settings
// store's theme choice via overrideUserInterfaceStyle.
//
// Web-initiated entries (map-card endpoint set, stations-tab pick,
// map-jump exit) arrive through the tabChanged handler and call
// presentNativeTransfer(webInitiated: true), which pulls the web
// endpoints into the store. Native endpoint changes are pushed
// back into the web state so web-side flows keep seeing them.

protocol TransferBridge: AnyObject {
    var transferCurrentCity: String { get }
    var transferSettingsStore: SettingsStore? { get }
    func transferAccentColor() -> UIColor
    func transferSetCityPickerOpen(_ open: Bool)
    func transferSetMeetingOpen(_ open: Bool)
    func transferSetResultsOpen(_ open: Bool)
    func transferOpenStationDetail(_ name: String)
    func transferPickCity(_ key: String)
    func transferPresentSearchConditions(current: String?, date: String?)
    func transferRequestNearbyLocation()
    func transferTripPost(_ dict: [String: Any])
    func transferSyncSelectedRoute()
    func transferOpenTransitApp()
    func transferOpenExternal(url: String, fallback: String?)
    func transferGoStationOnMap(_ name: String)
    func transferGoRouteOnLineMap(_ name: String)
    func transferGoRouteOnRealMap()
    func transferOpenPick(_ which: String)
    func transferEvaluateJS(_ js: String, completion: ((Any?) -> Void)?)
    func transferSetDetailOpenNative(_ open: Bool)
    func transferPushEndpoints(fromName: String?, fromLineKey: String?,
                               toName: String?, toLineKey: String?,
                               clearMissing: Bool)
}

final class TransferHostingController: UIViewController {
    let store: TransferStore
    let settingsStore: SettingsStore
    private var hosting: UIHostingController<AnyView>?
    private var activeConstraints: [NSLayoutConstraint] = []
    private var cancellables = Set<AnyCancellable>()

    init(store: TransferStore, settingsStore: SettingsStore) {
        self.store = store
        self.settingsStore = settingsStore
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = pageBackground
        // Store injected on the NavigationStack itself (same
        // 26H08 tap-crash lesson as Settings): pushed destinations
        // inherit the environment from the stack.
        let root = AnyView(
            NavigationStack { TransferHomeView() }
                .environmentObject(store)
                .environmentObject(store.suggestStore)
                .environmentObject(settingsStore)
        )
        let hc = UIHostingController(rootView: root)
        hc.view.translatesAutoresizingMaskIntoConstraints = false
        hc.view.backgroundColor = pageBackground
        addChild(hc)
        view.addSubview(hc.view)
        hc.didMove(toParent: self)
        hosting = hc
        applyThemeOverride()
        settingsStore.$theme
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.applyThemeOverride() }
            .store(in: &cancellables)
        // Language changes re-localise the engine strings.
        settingsStore.$langPref
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.store.syncEngineLang() }
            .store(in: &cancellables)
    }

    private var pageBackground: UIColor {
        UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? .black
                : .white
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateLayoutConstraints()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateLayoutConstraints()
    }

    private func applyThemeOverride() {
        switch settingsStore.theme {
        case "light": overrideUserInterfaceStyle = .light
        case "dark": overrideUserInterfaceStyle = .dark
        case "schedule":
            func mins(_ s: String) -> Int {
                let p = s.split(separator: ":")
                return (Int(p.first ?? "0") ?? 0) * 60 + (Int(p.last ?? "0") ?? 0)
            }
            let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
            let n = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            let l = mins(settingsStore.themeLightAt), d = mins(settingsStore.themeDarkAt)
            let dark = l <= d ? (n >= d || n < l) : (n >= d && n < l)
            overrideUserInterfaceStyle = dark ? .dark : .light
        default: overrideUserInterfaceStyle = .unspecified
        }
    }

    private func updateLayoutConstraints() {
        guard let hc = hosting else { return }
        NSLayoutConstraint.deactivate(activeConstraints)
        // System containers (26A18): the page lives inside a
        // UINavigationController in the system tab controller,
        // so the safe area already accounts for the system tab
        // bar (bottom iPhone / top iPad / side Duo) — no manual
        // capsule clearance any more. Full-bleed to the view
        // edges; leading/trailing follow the safe area.
        let constraints: [NSLayoutConstraint] = [
            hc.view.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            hc.view.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: view.duoTrailingConstant),
            hc.view.topAnchor.constraint(equalTo: view.topAnchor),
            hc.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ]
        hc.additionalSafeAreaInsets = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: -view.duoExcessRightInset)
        activeConstraints = constraints
        NSLayoutConstraint.activate(constraints)
    }
}

// MARK: - MapViewController: TransferBridge + present/dismiss

extension MapViewController: TransferBridge {
    var transferCurrentCity: String { currentCity }
    var transferSettingsStore: SettingsStore? { settingsStore }

    func transferAccentColor() -> UIColor { accentColor() }

    func transferSetCityPickerOpen(_ open: Bool) { setTransferCityPickerOpen(open) }

    func transferSetMeetingOpen(_ open: Bool) { setTransferMeetingOpen(open) }

    func transferSetResultsOpen(_ open: Bool) { setTransferResultsOpen(open) }

    /// Meeting-station tap: switch to the Search tab and open
    /// the station's detail page there (the same deep-link
    /// path as subwaymotion://first-train). The meeting page
    /// stays pushed on this tab's stack for the return.
    func transferOpenStationDetail(_ name: String) {
        if let idx = tabKeys.firstIndex(of: "stations") { setWebTab(index: idx) }
        stationsDeepLinkStation(name)
    }

    func transferPickCity(_ key: String) { pickCity(key) }

    func transferPresentSearchConditions(current: String?, date: String?) {
        presentSearchConditions(current: current, date: date)
    }

    func transferRequestNearbyLocation() { requestNearbyLocation() }

    func transferTripPost(_ dict: [String: Any]) {
        handleLiveActivity(dict)
        syncTripRouteToWeb(dict)
    }

    /// Keep the web line map's route trace in step with the
    /// native trip (user 2026-12-02: trip started, but the
    /// line-map page showed no route marking — the trace
    /// only existed in detail→map jump mode). On trip start
    /// the ridden route rides to the web (same JSON shape as
    /// the jump trace); on end it clears. Route changes and
    /// city switches already end the trip natively, so they
    /// clear through here too.
    private func syncTripRouteToWeb(_ dict: [String: Any]) {
        guard let action = dict["action"] as? String else { return }
        if action == "end" {
            webView.evaluateJavaScript("window.metroApp && window.metroApp.setTripRoute(null)", completionHandler: nil)
        } else if action == "start", let r = transferStore?.activeTripRoute,
                  let json = routeTraceJSON(r) {
            webView.evaluateJavaScript("window.metroApp && window.metroApp.setTripRoute(\(json))", completionHandler: nil)
        }
        // The real map traces the same route (2026-12-04).
        realMapStore?.syncRoute()
        // 26A18: the top-left cancel-trip button follows the
        // trip start/end posts (shown while a trip runs).
        refreshTripCancelButton()
    }

    /// Selected-route trace sync (user 2026-12-03: a picked
    /// route is marked on the line map without having to
    /// start a trip). The store decides the effective route
    /// (trip route while running, else the selected planned
    /// route — B46, no longer gated on the detail page);
    /// the web draws it below the jump and trip traces.
    func transferSyncSelectedRoute() {
        if let r = transferStore?.mapSelectedRoute, let json = routeTraceJSON(r) {
            webView.evaluateJavaScript("window.metroApp && window.metroApp.setSelectedRoute(\(json))", completionHandler: nil)
        } else {
            webView.evaluateJavaScript("window.metroApp && window.metroApp.setSelectedRoute(null)", completionHandler: nil)
        }
        // The real map traces the same route (2026-12-04).
        realMapStore?.syncRoute()
    }

    /// Route → web trace JSON (station sequence + segments,
    /// same shape as the web routeResult).
    private func routeTraceJSON(_ r: RouteOption) -> String? {
        let segs: [[String: Any]] = r.segments.map {
            ["color": $0.color, "from": $0.from, "to": $0.to, "virtual": $0.virtual, "line": $0.line]
        }
        let payload: [String: Any] = ["stations": r.stations, "segments": segs]
        guard let data = try? JSONSerialization.data(withJSONObject: payload) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    func transferOpenTransitApp() { openTransitApp() }

    func transferOpenExternal(url: String, fallback: String?) {
        var dict: [String: Any] = ["url": url]
        if let fallback = fallback { dict["fallback"] = fallback }
        openExternalURL(dict: dict)
    }

    func transferGoStationOnMap(_ name: String) {
        goStationOnMap(name, forceLineMap: false)
    }

    /// 线路图 button on the route detail (user 2026-12-13:
    /// "线路图应该进线路图，不应该进配线图"): force the line
    /// map even when Beijing's remembered type is 配线图 (or the
    /// geo 地图 is up). 建设图 / 建设地图 routes keep their
    /// construction map — their stations are not on the line
    /// map at all. The type flip itself is lightweight in the
    /// web (goStationOnMap forceLineMap): pickBjMapType would
    /// run switchCity and clear the route/detail state.
    func transferGoRouteOnLineMap(_ name: String) {
        let type = currentMapType()
        if type != "plan" && type != "planmap" {
            if mapGeoMode {
                mapGeoMode = false
                mapPlanGeoMode = false
                UserDefaults.standard.set(false, forKey: "metro-map-geo")
                syncMapGeoModeToWeb()
                dismissNativeRealMap()
            }
            if currentCity == "bj" {
                // C82: Beijing 线路图 face is 'plan' artwork.
                settingsStore?.bjMapType = "plan"
                UserDefaults.standard.set("plan", forKey: "metro-bj-maptype")
            }
            cityPill.menu = cityMenu()
        }
        goStationOnMap(name, forceLineMap: true)
    }

    private func goStationOnMap(_ name: String, forceLineMap: Bool) {
        // The web method switches to the map tab (tabChanged
        // dismisses this hosting), enters jump mode and locates
        // the station; the native exit button returns here.
        // The current route rides along (station sequence +
        // segments, same shape as the web routeResult) so the
        // web can trace it on the line map while in jump mode.
        let esc = name.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "'", with: "\\'")
        var routeArg = "null"
        if let r = transferStore?.routeResult, let json = routeTraceJSON(r) {
            routeArg = json
        }
        webView.evaluateJavaScript("window.metroApp && window.metroApp.goStationOnMap('\(esc)', \(routeArg), \(forceLineMap))", completionHandler: nil)
    }

    /// 地图 button on the route detail (user 2026-12-04):
    /// switch to the map tab in 地图 (MapKit) mode — the real
    /// map traces the same selected route (realMapRoute falls
    /// back to mapSelectedRoute, and presentNativeRealMap
    /// re-syncs it on entry). The detail
    /// state persists in the store across the tab switch, so
    /// tapping 乘车 returns to this detail.
    func transferGoRouteOnRealMap() {
        mapGeoMode = true
        UserDefaults.standard.set(true, forKey: "metro-map-geo")
        syncMapGeoModeToWeb()
        if let idx = tabKeys.firstIndex(of: "map") {
            syncTabSelection(idx)
            setWebTab(index: idx)
        }
        cityPill.menu = cityMenu()
        // Exit button (user 2026-12-13: "地图没有退出按钮"):
        // entering 地图 from the route detail is a jump like
        // the line-map one, so raise the same top-left X (and
        // hide the tab bar) until it is tapped. Set the flag
        // directly — setMapJumpMode(true) dismisses the real
        // map, which is exactly what must stay up here. A
        // manual map-tab entry never sets this, so plain 地图
        // keeps no X (2026-11-29 rule).
        mapJumpMode = true
        setRouteDetailOpenNative(true)
        refreshMapTopChrome()
        refreshTripCancelButton()
        updateSideBarLayout()
    }

    func transferOpenPick(_ which: String) {
        webView.evaluateJavaScript("window.metroApp && window.metroApp.openPick('\(which)')", completionHandler: nil)
    }

    func transferEvaluateJS(_ js: String, completion: ((Any?) -> Void)?) {
        webView.evaluateJavaScript(js) { result, _ in completion?(result) }
    }


    func transferSetDetailOpenNative(_ open: Bool) {
        setRouteDetailOpenNative(open)
    }

    func transferPushEndpoints(fromName: String?, fromLineKey: String?,
                               toName: String?, toLineKey: String?,
                               clearMissing: Bool) {
        func endpointJS(_ which: String, _ name: String?, _ lineKey: String?) -> String {
            guard let name = name else {
                // B78: map-entry sync must not wipe a web-only
                // endpoint (set from the map card, not yet
                // adopted natively) with a native nil.
                return clearMissing
                    ? "a.\(which)Station=null;a.\(which)Query='';a.\(which)Line=null;"
                    : ""
            }
            var js = "a.\(which)Station=a.resolveStation(\(jsString(name)));a.\(which)Query=a.\(which)Station?a.stName(a.\(which)Station):'';"
            if let key = lineKey {
                js += "a.\(which)Line=(a.stationLines(\(jsString(name))).filter(function(l){return l.key===\(jsString(key))})[0]||null);"
            } else {
                js += "a.\(which)Line=null;"
            }
            return js
        }
        let js = "(function(){var a=window.metroApp;if(!a)return;"
            + endpointJS("from", fromName, fromLineKey)
            + endpointJS("to", toName, toLineKey)
            + "try{a.drawEndpointMarkers();a.drawSelectedStationMarker();}catch(e){}})()"
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    /// Read the web endpoints back (web-initiated entries: map-card
    /// endpoint set, stations-tab pick) and adopt them natively.
    func pullWebEndpointsToTransferStore() {
        // The store may not exist yet (map tab reached before the
        // transfer tab was ever presented) — create it so a
        // single-endpoint map-card set is not lost.
        if transferStore == nil {
            let s = TransferStore()
            s.bridge = self
            transferStore = s
            s.syncFromShell()
        }
        guard let store = transferStore else { return }
        let js = "(function(){var a=window.metroApp;if(!a)return null;return {fromN:a.fromStation?a.fromStation.n:null,fromLine:a.fromLine?a.fromLine.key:null,toN:a.toStation?a.toStation.n:null,toLine:a.toLine?a.toLine.key:null};})()"
        webView.evaluateJavaScript(js) { [weak self] result, _ in
            guard let self = self, let dict = result as? [String: Any] else { return }
            store.adoptWebEndpoints(
                fromName: dict["fromN"] as? String,
                fromLineKey: dict["fromLine"] as? String,
                toName: dict["toN"] as? String,
                toLineKey: dict["toLine"] as? String)
            _ = self
        }
    }

    /// Adopt one map-picked endpoint into the native store
    /// immediately (user 2026-12-26: 地图选完车站后乘车页
    /// 不显示车站）. The web state alone is not enough:
    /// setting one end stays on the map, and a manual tap
    /// on the 乘车 tab presents with webInitiated=false,
    /// which never pulls the web endpoints back — the
    /// picked station showed nowhere. Same store-creation
    /// backstop as pullWebEndpointsToTransferStore.
    func adoptPickedEndpoint(isFrom: Bool, name: String,
                             lineKey: String?) {
        guard !name.isEmpty else { return }
        if transferStore == nil {
            let s = TransferStore()
            s.bridge = self
            transferStore = s
        }
        guard let store = transferStore else { return }
        store.bridge = self
        store.syncFromShell()
        store.adoptWebEndpoints(
            fromName: isFrom ? name : nil,
            fromLineKey: isFrom ? lineKey : nil,
            toName: isFrom ? nil : name,
            toLineKey: isFrom ? nil : lineKey)
    }

    // MARK: Present / dismiss the native Transfer page

    func presentNativeTransfer(webInitiated: Bool) {
        guard !splashShowing, !whatsNewShowing,
              !PrivacyGate.shared.isShowing else { return }
        if appearanceView != nil { dismissAppearance() }
        if languageView != nil { dismissLanguage() }
        // Park every piece of web transfer chrome: the native page
        // replaces it all (card / search / actions / depart circle /
        // sort tabs / detail buttons).
        // C82: web chrome back buttons never ride over the
        // native transfer page (city-pill overlap).
        backButton?.isHidden = true
        if subChromeOpen { setSubChromeVisible(false) }
        transferCard.isHidden = true
        transferSearchButton.isHidden = true
        hideActionButtons()
        departButton?.isHidden = true
        sortTabs.isHidden = true
        railButton?.isHidden = true
        airportButton?.isHidden = true
        cityAppButton?.isHidden = true
        if settingsStore == nil {
            let s = SettingsStore()
            s.bridge = self
            settingsStore = s
        }
        guard let settings = settingsStore else { return }
        settings.bridge = self
        if transferStore == nil {
            let s = TransferStore()
            s.bridge = self
            transferStore = s
        }
        guard let store = transferStore else { return }
        store.bridge = self
        store.syncFromShell()
        // Re-report the meeting page (dismissNativeTransfer
        // cleared the shell flag; the page may still be pushed
        // when the user returns to this tab).
        setTransferMeetingOpen(store.meetingOpen)
        setTransferResultsOpen(store.resultsOpen)
        if webInitiated {
            pullWebEndpointsToTransferStore()
        }
        // 26H08: returning from the detail→map jump — the mirror
        // (routeDetailOpenNative) says the detail is still open,
        // but the SwiftUI teardown during dismissNativeTransfer
        // may have written detailOpen=false back through the
        // navigationDestination binding. Restore it so the exit
        // button lands back on the detail page, not the list.
        if routeDetailOpenNative, !store.detailOpen, store.routeResult != nil {
            store.detailOpen = true
        }
        // Permanent embedding (26A18 system containers): the
        // host lives in the transfer tab's container for the
        // app's life; re-entry only re-syncs the store above.
        if transferHosting == nil {
            let host = TransferHostingController(store: store, settingsStore: settings)
            transferHosting = host
            embedNativeHost(host, tabKey: "transfer")
        }
        transferActive = true
    }

    func dismissNativeTransfer() {
        guard transferHosting != nil else { return }
        // The city picker may be up when the tab changes (deep
        // link / web-initiated tab change) — restore the bar
        // the same way the search host does. The host itself
        // stays embedded in its tab (26A18).
        setTransferCityPickerOpen(false)
        setTransferMeetingOpen(false)
        setTransferResultsOpen(false)
        transferActive = false
    }

    /// Launch reveal: the transfer tab is the default tab, so the
    /// native page comes up as soon as the main UI is revealed.
    func presentNativeTransferIfNeeded() {
        if currentTab == "transfer" {
            presentNativeTransfer(webInitiated: false)
        }
    }
}
