import UIKit
import SwiftUI
import Combine

// MARK: - Native Timetable hosting (时刻表 tab -> SwiftUI, SDK 27.2)
//
// Same pattern as TransferHosting: tapping 时刻表 no longer calls
// the web's setTab('timetable') — the web timetable panel is never
// shown. The native hosting controller is added as a child view and
// the WKWebView is hidden underneath (it stays loaded, so the
// service-alert feed + closeTimetable bridge calls still work).
//
// Layout matches the Transfer/Settings pages: full-bleed under the
// status bar and the floating tab-bar capsule on iPhone (capsule
// clearance as additionalSafeAreaInsets.bottom), below the top
// capsule on iPad, clear of the Duo sidebar when unfolded. Page
// background follows rootBackgroundColor() (white light / #000000
// dark). Theme follows the Settings store's theme choice via
// overrideUserInterfaceStyle.

final class TimetableHostingController: UIViewController {
    let store: TimetableStore
    let settingsStore: SettingsStore
    private var hosting: UIHostingController<AnyView>?
    private var activeConstraints: [NSLayoutConstraint] = []
    private var cancellables = Set<AnyCancellable>()

    init(store: TimetableStore, settingsStore: SettingsStore) {
        self.store = store
        self.settingsStore = settingsStore
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = pageBackground
        let root = AnyView(
            NavigationStack { TimetableHomeView() }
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
        guard let hc = hosting,
              let parent = parent as? MapViewController else { return }
        NSLayoutConstraint.deactivate(activeConstraints)
        var constraints: [NSLayoutConstraint] = [
            hc.view.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
        ]
        if DuoLayout.usesTopBarChrome(traitCollection) {
            // Floating top bar (26A18, user 2026-12-05
            // 「不应该是悬浮吗」): the page is full-bleed to the
            // view top and the capsule floats over it; the
            // capsule clearance rides in as the top safe-area
            // inset below, so content rests clear of the bar
            // but scrolls under it.
            constraints.append(hc.view.topAnchor.constraint(equalTo: view.topAnchor))
            constraints.append(hc.view.bottomAnchor.constraint(equalTo: view.bottomAnchor))
        } else {
            constraints.append(hc.view.topAnchor.constraint(equalTo: view.topAnchor))
            constraints.append(hc.view.bottomAnchor.constraint(equalTo: view.bottomAnchor))
        }
        var bottomClearance: CGFloat = 0
        if !parent.sideBarActive,
           let tabBar = parent.tabBar, !tabBar.isHidden, tabBar.frame.height > 0,
           tabBar.frame.minY > parent.view.bounds.height / 2 {
            bottomClearance = max(0, parent.view.bounds.height - tabBar.frame.minY)
        }
        // Floating top-bar clearance (26A18): on iPad the
        // capsule's strip rides in as the top safe-area inset
        // (0 while a sub-page hides the bar).
        let topClearance: CGFloat = DuoLayout.usesTopBarChrome(traitCollection) ? parent.padTopBarClearance : 0
        hc.additionalSafeAreaInsets = UIEdgeInsets(top: topClearance, left: 0, bottom: bottomClearance, right: -view.duoExcessRightInset)
        // Trailing = safe area (user 2026-12-05 "按Apple UI原生的
        // 将那一侧设为安全区"): while the Duo sidebar owns the
        // right edge, the parent's additionalSafeAreaInsets makes
        // the safe area exclude the dock strip; a sub-page hides
        // the bar, releases the edge, and content reclaims it.
        constraints.append(hc.view.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: view.duoTrailingConstant))
        activeConstraints = constraints
        NSLayoutConstraint.activate(constraints)
    }
}

// MARK: - MapViewController: TimetableBridge + present/dismiss

extension MapViewController: TimetableBridge {
    var timetableCurrentCity: String { currentCity }
    var timetableSettingsStore: SettingsStore? { settingsStore }

    func timetableEvaluateJS(_ js: String, completion: ((Any?) -> Void)?) {
        webView.evaluateJavaScript(js) { result, _ in completion?(result) }
    }

    /// Web closeTimetable: resets the web timetable state and
    /// switches to the map tab (tabChanged dismisses this page).
    /// Beijing only: tapping a line in the timetable pops the
    /// centred realtime card for current official notices on
    /// that line in the event / severe-weather / speed-
    /// reduction / extra-trains categories.
    func timetableLinePicked(_ lineName: String) {
        guard currentCity == "bj", noticeCardView == nil else { return }
        Task { [weak self] in
            let alerts = await fetchBranchJSON([NoticeAlertItem].self,
                                               path: "web/service-alerts.json",
                                               forceRefresh: true)
            DispatchQueue.main.async {
                guard let self = self, let alerts = alerts,
                      self.currentCity == "bj", self.noticeCardView == nil else { return }
                let keywords = ["活动", "演唱会", "赛事", "马拉松", "展会", "天气", "雨雪", "暴雨", "大风", "冰冻", "降雪", "降雨", "降速", "限速", "减速", "加车", "增开", "加开", "增派"]
                let today = NoticeView.todayString()
                let hits = alerts.filter { a in
                    a.city == "bj" && a.from <= today && (a.to == nil || a.to! >= today)
                        && (a.lines ?? []).contains(lineName)
                        && keywords.contains { (a.title + a.body).contains($0) }
                }.sorted { ($0.published ?? $0.from) > ($1.published ?? $1.from) }
                guard !hits.isEmpty else { return }
                self.showServiceNoticeCard(hits, ids: hits.map { $0.city + "|" + $0.title + "|" + $0.from + "|" + $0.body })
            }
        }
    }

    func timetableClose() {
        webView.evaluateJavaScript("window.metroApp && window.metroApp.closeTimetable()", completionHandler: nil)
    }

    // MARK: Present / dismiss the native Timetable page

    func presentNativeTimetable() {
        guard timetableHosting == nil, !splashShowing, !whatsNewShowing,
              !PrivacyGate.shared.isShowing else { return }
        if appearanceView != nil { dismissAppearance() }
        if languageView != nil { dismissLanguage() }
        // The web timetable search pill's native field must never
        // float over the native page (placeSearchField is gated
        // too — this is the immediate hide).
        timetableSearchField?.isHidden = true
        if timetableSearchField?.isFirstResponder == true {
            timetableSearchField?.resignFirstResponder()
        }
        // Sub-view chrome belongs to web sub-pages; the native
        // page has its own back buttons.
        setSubChromeVisible(false)
        if settingsStore == nil {
            let s = SettingsStore()
            s.bridge = self
            settingsStore = s
        }
        guard let settings = settingsStore else { return }
        settings.bridge = self
        if timetableStore == nil {
            let s = TimetableStore()
            s.bridge = self
            timetableStore = s
        }
        guard let store = timetableStore else { return }
        store.bridge = self
        store.syncFromShell()
        let host = TimetableHostingController(store: store, settingsStore: settings)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        addChild(host)
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        host.didMove(toParent: self)
        timetableHosting = host
        timetableActive = true
        webView.isHidden = true
        bringTabBarToFront()
    }

    func dismissNativeTimetable() {
        guard let host = timetableHosting else { return }
        timetableHosting = nil
        timetableActive = false
        host.willMove(toParent: nil)
        host.view.removeFromSuperview()
        host.removeFromParent()
        webView.isHidden = false
    }

    /// Launch reveal counterpart of presentNativeTransferIfNeeded:
    /// a cold-start deep link may have selected the timetable tab
    /// while the splash was still up (present was gated).
    func presentNativeTimetableIfNeeded() {
        if currentTab == "timetable" {
            presentNativeTimetable()
        }
    }

    /// Deep-link station request that can arrive before the page
    /// was ever presented (cold start): create the store so the
    /// request is stashed and applied once its data loads.
    func timetableDeepLinkStation(_ name: String) {
        if timetableStore == nil {
            let s = TimetableStore()
            s.bridge = self
            timetableStore = s
        }
        timetableStore?.openStationDeepLink(name)
    }

    func timetableDeepLinkQuery(_ q: String) {
        if timetableStore == nil {
            let s = TimetableStore()
            s.bridge = self
            timetableStore = s
        }
        timetableStore?.applyDeepLinkQuery(q)
    }
}
