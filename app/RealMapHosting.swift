import UIKit
import SwiftUI
import Combine

// MARK: - Native real map hosting (地图 view mode -> SwiftUI, SDK 27.2)
//
// Same pattern as StationsSearchHosting: picking 地图 from the
// 线路图 tab's top-left menu presents this page natively over
// the web map (it was its own 车站地图 tab until 2026-12-01);
// the web has no such view, so the web's setTab is never called
// for it. The store outlives the hosting controller so the
// camera/selection survive mode and tab switches.

final class RealMapHostingController: UIViewController {
    let store: RealMapStore
    let settingsStore: SettingsStore
    private var hosting: UIHostingController<AnyView>?
    private var cancellables = Set<AnyCancellable>()
    private var trailingConstraint: NSLayoutConstraint?

    init(store: RealMapStore, settingsStore: SettingsStore) {
        self.store = store
        self.settingsStore = settingsStore
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = pageBackground
        let root = AnyView(
            RealMapHomeView()
                .environmentObject(store)
                .environmentObject(settingsStore)
        )
        let hc = UIHostingController(rootView: root)
        hc.view.translatesAutoresizingMaskIntoConstraints = false
        hc.view.backgroundColor = pageBackground
        addChild(hc)
        view.addSubview(hc.view)
        hc.didMove(toParent: self)
        hosting = hc
        installLayoutConstraints()
        applyThemeOverride()
        settingsStore.$theme
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.applyThemeOverride() }
            .store(in: &cancellables)
        settingsStore.$langPref
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.store.syncEngineLang() }
            .store(in: &cancellables)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // 26B04: constant-only Duo width update (no
        // constraint churn — see installLayoutConstraints).
        if let c = trailingConstraint {
            let inset = view.duoTrailingConstant
            if abs(c.constant - inset) > 0.5 { c.constant = inset }
            hosting?.additionalSafeAreaInsets = UIEdgeInsets(
                top: 0, left: 0, bottom: 0,
                right: -view.duoExcessRightInset)
        }
    }

    private var pageBackground: UIColor {
        UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? .black
                : .white
        }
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

    // Installed once. This used to deactivate + reactivate
    // the same four constraints on every layout pass and
    // trait change; each churn re-laid-out the SwiftUI map
    // view, and MapKit sometimes kept the tile grid it had
    // rendered for an intermediate frame — the left ~70%
    // of the screen stayed black placeholder grid while
    // the right side drew normally (user 2026-12-13).
    // Safe-area anchors track inset changes by themselves,
    // so nothing needs re-installing on layout.
    private func installLayoutConstraints() {
        guard let hc = hosting else { return }
        // System containers (26A18): the page lives inside a
        // UINavigationController in the system tab controller,
        // so the safe area already accounts for the system tab
        // bar (bottom iPhone / top iPad / side Duo) — no manual
        // capsule clearance any more. Full-bleed to the view
        // edges; leading/trailing follow the safe area.
        trailingConstraint = hc.view.trailingAnchor.constraint(
            equalTo: view.trailingAnchor,
            constant: view.duoTrailingConstant)
        NSLayoutConstraint.activate([
            hc.view.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            trailingConstraint!,
            hc.view.topAnchor.constraint(equalTo: view.topAnchor),
            hc.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        hc.additionalSafeAreaInsets = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: -view.duoExcessRightInset)
    }
}

// MARK: - MapViewController: RealMapBridge + present/dismiss

extension MapViewController: RealMapBridge {
    var realMapCurrentCity: String { currentCity }
    var realMapSettingsStore: SettingsStore? { settingsStore }

    /// Same route the line-map page marks (web trace
    /// priority trip > selected). The Notes merged route rides the web's
    /// selected channel, so it is the last fallback.
    var realMapRoute: RouteOption? {
        if let r = transferStore?.activeTripRoute { return r }
        if let r = transferStore?.mapSelectedRoute { return r }
        if let ns = notesStore, ns.city == currentCity { return ns.result?.merged }
        return nil
    }

    /// Same endpoint chain as the line-map station card: set the
    /// web endpoint, then open the transfer tab — the native
    /// Transfer store pulls the web endpoints back on present
    /// (presentNativeTransfer webInitiated). The other endpoint is
    /// left untouched in the web state.
    /// Cancel-button dedupe (user 2026-12-06: 「按钮重复了」):
    /// while the real map traces a route its own top-right
    /// 取消 button is up, so the shell's trip-cancel button
    /// hides on this page; when the trace clears (map 取消
    /// tapped / trip ended) the shell button comes back.
    func realMapRouteDidChange() {
        refreshTripCancelButton()
    }

    /// Station card sheet up -> hide the tab bar; closed ->
    /// restore (user 2026-12-17, same rule as the line-map
    /// card; updateSideBarLayout folds the flag in).
    func realMapStationCardDidChange(open: Bool) {
        setRealMapCardOpen(open)
    }

    /// Jumped here from the route detail's 地图 button
    /// (transferGoRouteOnRealMap sets mapJumpMode directly).
    /// A manual map-tab entry never sets it, so plain 地图
    /// keeps the old 取消 semantics (clear trace / end trip,
    /// stay on the map) and shows no X (2026-11-29 rule).
    var realMapJumpFromDetail: Bool { mapJumpMode && realMapActive }

    /// Top-right 取消 in jump mode = back to the route
    /// detail, same exit as the shell's top-left X (user
    /// 2026-12-13: 「点击地图点取消回不到原页面」).
    func realMapExitJumpToDetail() {
        exitRealMapJumpToDetail()
    }

    var realMapTripActive: Bool { transferStore?.tripActive == true }

    /// Real-map 取消 during a trip = 退出行程: same path as
    /// the route-detail exit button, ends the Live Activity.
    func realMapEndTrip() {
        transferStore?.exitPageTrip()
        // B24: same direct backstop as the shell cancel button —
        // cancelling the trip always closes the Dynamic Island /
        // Live Activity, even if the store/bridge chain breaks.
        endTripActivity()
    }

    /// 在地图上查看 focus failed (station has no lat/lng):
    /// leave 地图 mode and fall back to the web line-map
    /// locate, which centres the station on the schematic
    /// map or posts the no-coordinate message — never a
    /// silent unfocused real map.
    func realMapFocusFailed(stationName: String) {
        stationMapJumpName = nil
        if mapGeoMode {
            mapGeoMode = false
            mapPlanGeoMode = false
            mapDec2026Mode = false
            UserDefaults.standard.set(false, forKey: "metro-map-geo")
            UserDefaults.standard.set(false, forKey: "metro-map-plangeo")
            UserDefaults.standard.set(false, forKey: "metro-map-dec2026")
            syncMapGeoModeToWeb()
        }
        dismissNativeRealMap()
        cityPill.menu = cityMenu()
        let js = "window.metroApp && window.metroApp.goStationByName(\(jsString(stationName)))"
        webView.evaluateJavaScript(js, completionHandler: nil)
        refreshMapTopChrome()
        refreshTripCancelButton()
        updateSideBarLayout()
    }

    var realMapEndpoints: (from: String?, to: String?)? {
        guard let t = transferStore else { return nil }
        return (t.fromStation?.n, t.toStation?.n)
    }

    func realMapSetEndpoint(isFrom: Bool, stationName: String) {
        // Marker state first, so returning to the map shows
        // the blue circle / green square on this station.
        if isFrom { realMapStore?.fromStationName = stationName }
        else { realMapStore?.toStationName = stationName }
        let which = isFrom ? "from" : "to"
        let js = "(function(){var a=window.metroApp;if(!a)return;"
            + "a.\(which)Station=a.resolveStation(\(jsString(stationName)));"
            + "a.\(which)Query=a.\(which)Station?a.stName(a.\(which)Station):'';"
            + "a.\(which)Line=null;})()"
        webView.evaluateJavaScript(js, completionHandler: nil)
        // Native store too, not just web state: one end set
        // stays on the map, and a manual 乘车 tap presents
        // webInitiated=false (no pull), so the pick would
        // not show on the ride page (2026-12-26).
        adoptPickedEndpoint(isFrom: isFrom, name: stationName,
                            lineKey: nil)
        // Stay on the map after setting one end (user
        // 2026-12-17: 设为出发站不立即跳转，留在地图
        // 继续选到达站）; jump to the transfer tab only
        // once BOTH ends are set. Effective ends count
        // the native transfer store too, in case it holds
        // an end the map store has not mirrored yet.
        let fromName = isFrom ? stationName
            : (realMapStore?.fromStationName
               ?? transferStore?.fromStation?.n)
        let toName = isFrom
            ? (realMapStore?.toStationName
               ?? transferStore?.toStation?.n)
            : stationName
        if fromName != nil, toName != nil,
           let idx = tabKeys.firstIndex(of: "transfer") {
            syncTabSelection(idx)
            setWebTab(index: idx)
        }
    }

    // MARK: Present / dismiss the native real map page

    func presentNativeRealMap() {
        guard realMapHosting == nil, !splashShowing, !whatsNewShowing,
              !PrivacyGate.shared.isShowing else { return }
        if appearanceView != nil { dismissAppearance() }
        if languageView != nil { dismissLanguage() }
        if settingsStore == nil {
            let s = SettingsStore()
            s.bridge = self
            settingsStore = s
        }
        guard let settings = settingsStore else { return }
        settings.bridge = self
        if realMapStore == nil {
            let s = RealMapStore()
            s.bridge = self
            realMapStore = s
        }
        guard let store = realMapStore else { return }
        store.bridge = self
        store.syncFromShell()
        // System containers (26A18): the real map overlays the
        // web map inside the map tab's container (the web view
        // stays loaded underneath; the shell's city pill above
        // the tab controller stays reachable).
        guard let container = mapTabContainer else { return }
        let host = RealMapHostingController(store: store, settingsStore: settings)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        container.addChild(host)
        container.view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: container.view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: container.view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: container.view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: container.view.bottomAnchor),
        ])
        host.didMove(toParent: container)
        realMapHosting = host
        realMapActive = true
        // 2026-12-01: the map tab's city pill carries the
        // map-type menu （线路图 / 配线图 / 地图） — it must stay
        // reachable above the MapKit view so the user can
        // switch back; the web-map tools pill hides instead.
        if cityPill != nil { view.bringSubviewToFront(cityPill) }
        updatePillVisibility()
    }

    func dismissNativeRealMap() {
        guard let host = realMapHosting else { return }
        realMapHosting = nil
        realMapActive = false
        // 26A23 (user 2026-12-06: station card must not outlive
        // the map tab): the store outlives the hosting view, so
        // a kept `selected` would re-open the card on the next
        // map-tab entry. Close-on-leave, same as the web card.
        realMapStore?.selected = nil
        setRealMapCardOpen(false)
        realMapStore?.clearPendingFocus()
        host.willMove(toParent: nil)
        host.view.removeFromSuperview()
        host.removeFromParent()
        updatePillVisibility()
    }

    /// Launch reveal counterpart of presentNativeStationsSearchIfNeeded.
    func presentNativeRealMapIfNeeded() {
        if currentTab == "map" && mapGeoMode {
            presentNativeRealMap()
        }
    }
}
