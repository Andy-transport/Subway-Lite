import UIKit
import SwiftUI
import Combine

// MARK: - Native Search hosting (搜索 tab -> SwiftUI, SDK 27.2)
//
// Same pattern as TransferHosting: tapping 搜索 no longer calls the
// web's setTab('stations') — the web station panel is never shown.
// Web-initiated entries still work: the web's openPick (endpoint
// picker from the native Transfer page via transferOpenPick) calls
// setTab('stations'), whose tabChanged post presents this page and
// the store adopts the web's pickFor. Row taps run the web's
// goStation over the bridge (pick -> transfer tab + endpoint pull;
// plain -> map tab + locate), so every existing jump behaviour is
// preserved single-sourced in the web.

final class StationsSearchHostingController: UIViewController {
    let store: StationsSearchStore
    let settingsStore: SettingsStore
    /// 车站通长 diagram store (embedded in the line-stations
    /// page since 2026-12-03); injected into the root view
    /// so LineDiagramContentView can read it.
    let lineDiagramStore: LineDiagramStore
    /// Fired when the search stack pushes/pops (true = a
    /// line-stations or station-detail page is open). Set by
    /// MapViewController on present; mirrors the Settings
    /// host's onSubPageChanged.
    var onSubPageChanged: ((Bool) -> Void)?
    private var hosting: UIHostingController<AnyView>?
    private var activeConstraints: [NSLayoutConstraint] = []
    private var cancellables = Set<AnyCancellable>()

    init(store: StationsSearchStore, settingsStore: SettingsStore, lineDiagramStore: LineDiagramStore) {
        self.store = store
        self.settingsStore = settingsStore
        self.lineDiagramStore = lineDiagramStore
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = pageBackground
        let root = AnyView(
            StationsSearchRootView { [weak self] open in
                self?.onSubPageChanged?(open)
            }
            .environmentObject(store)
            .environmentObject(settingsStore)
            .environmentObject(lineDiagramStore)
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
        settingsStore.$langPref
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.store.syncEngineLang()
                self?.lineDiagramStore.syncEngineLang()
            }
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

// MARK: - MapViewController: StationsSearchBridge + present/dismiss

extension MapViewController: StationsSearchBridge {
    var stationsCurrentCity: String { currentCity }
    var stationsSettingsStore: SettingsStore? { settingsStore }

    func stationsEvaluateJS(_ js: String, completion: ((Any?) -> Void)?) {
        webView.evaluateJavaScript(js) { result, _ in completion?(result) }
    }

    /// Station-detail action button. Pick mode (set-from /
    /// set-to) keeps the web goStation endpoint chain.
    /// Plain mode is 「在地图上查看」, rebuilt 2026-12-13
    /// (user 「重新做」; 积水潭 could not be located): enter
    /// the 线网地图 tab's 地图 (MapKit/高德） mode centred on
    /// the station with pin + card and an X back to this
    /// detail — enterStationMapJump. Construction-only
    /// stations keep the web 建设图 locate (they are not on
    /// the plain real map; in 建设地图 mode they focus
    /// there like operating stations).
    func stationsGoStation(_ name: String, pickFor: String?) {
        let constructionOnly = currentCity == "bj"
            && BjPlanData.planOnlyStationNames.contains(name)
            && !mapPlanGeoMode
        if pickFor == nil && !constructionOnly {
            enterStationMapJump(name)
            return
        }
        // goStationByName also resolves construction-map
        // stations （芙蓉西路 etc.) and never fails silently.
        let js = "window.metroApp && window.metroApp.goStationByName(\(jsString(name)))"
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    /// Line station list 出发/到达 button (user 2026-12-16):
    /// arm the web pick mode for that end, then run the
    /// exact goStation chain the pick-mode detail button
    /// uses — it sets the endpoint (construction-map
    /// stations resolve too), clears pickFor and switches
    /// to the transfer tab, whose present pulls the web
    /// endpoints into the native store. The other end is
    /// left untouched; no line is pinned (same as a plain
    /// pick — pinning stays the transfer page's badge tap).
    func stationsSetEndpoint(_ name: String, which: String) {
        guard which == "from" || which == "to" else { return }
        let js = "(function(){var a=window.metroApp;if(!a)return;"
            + "a.pickFor='\(which)';a.goStationByName(\(jsString(name)));})()"
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    /// Web closeStations: pick mode returns to the transfer tab,
    /// plain mode goes to the map tab.
    func stationsClose() {
        webView.evaluateJavaScript("window.metroApp && window.metroApp.closeStations()", completionHandler: nil)
    }

    // MARK: Present / dismiss the native Search page

    func presentNativeStationsSearch() {
        guard !splashShowing, !whatsNewShowing,
              !PrivacyGate.shared.isShowing else { return }
        if appearanceView != nil { dismissAppearance() }
        if languageView != nil { dismissLanguage() }
        // The web station panel's native search field must never
        // float over the native page (placeSearchField is gated
        // too — this is the immediate hide).
        stationsSearchField?.isHidden = true
        if stationsSearchField?.isFirstResponder == true {
            stationsSearchField?.resignFirstResponder()
        }
        if settingsStore == nil {
            let s = SettingsStore()
            s.bridge = self
            settingsStore = s
        }
        guard let settings = settingsStore else { return }
        settings.bridge = self
        if stationsSearchStore == nil {
            let s = StationsSearchStore()
            s.bridge = self
            stationsSearchStore = s
        }
        guard let store = stationsSearchStore else { return }
        store.bridge = self
        store.syncFromShell()
        // 车站通长 diagram store (embedded in the line-stations
        // page since 2026-12-03): same city/language sync as
        // the search store; station taps open the detail in
        // this stack.
        if lineDiagramStore == nil {
            let s = LineDiagramStore()
            s.bridge = self
            lineDiagramStore = s
        }
        guard let diagramStore = lineDiagramStore else { return }
        diagramStore.bridge = self
        diagramStore.syncFromShell()
        diagramStore.onOpenStation = { [weak store] name in
            store?.openStationDetail(name)
        }
        // Permanent embedding (26A18 system containers).
        // Sub-page pushes hide the tab bar (the search root
        // keeps it) — see setSearchSubPageOpen.
        if stationsSearchHosting == nil {
            let host = StationsSearchHostingController(store: store, settingsStore: settings, lineDiagramStore: diagramStore)
            host.onSubPageChanged = { [weak self] open in
                self?.setSearchSubPageOpen(open)
            }
            stationsSearchHosting = host
            embedNativeHost(host, tabKey: "stations")
        }
        stationsSearchActive = true
    }

    func dismissNativeStationsSearch() {
        guard stationsSearchHosting != nil else { return }
        stationsSearchActive = false
        // A goStation jump can dismiss the search page from a
        // pushed sub-page — never leave the bar hidden. The
        // host itself stays embedded in its tab (26A18).
        setSearchSubPageOpen(false)
    }

    /// Launch reveal counterpart of presentNativeTransferIfNeeded.
    func presentNativeStationsSearchIfNeeded() {
        if currentTab == "stations" {
            presentNativeStationsSearch()
        }
    }

    /// subwaymotion://first-train|last-train?station=X — the
    /// timetable merged into Search (2026-11-30): resolve the
    /// station natively and open its detail on this page
    /// (unresolved names prefill the search instead).
    func stationsDeepLinkStation(_ name: String) {
        if stationsSearchStore == nil {
            let s = StationsSearchStore()
            s.bridge = self
            stationsSearchStore = s
        }
        stationsSearchStore?.openStationDeepLink(name)
    }

    /// subwaymotion://timetable?line=X — open that line's
    /// station list on this page.
    func stationsDeepLinkLine(_ name: String) {
        if stationsSearchStore == nil {
            let s = StationsSearchStore()
            s.bridge = self
            stationsSearchStore = s
        }
        stationsSearchStore?.openLineDeepLink(name)
    }
}
