import UIKit
import SwiftUI
import Combine

// MARK: - Native Notes hosting （备忘录 tab -> SwiftUI, SDK 27.2)
//
// Saved via-station trip chains (2026-12-03): the tab took
// over the old 车站通长 slot when the diagram merged into
// the Search tab. Content lives in NotesView.swift
// (NotesStore + NotesRootView); this file is the hosting
// shell (theme override, safe-area / tab-bar clearance,
// Duo sidebar inset) plus present/dismiss, mirroring the
// other native tabs.

final class NotesHostingController: UIViewController {
    let store: NotesStore
    let settingsStore: SettingsStore
    /// Fired when the editor opens/closes (true = editor or
    /// its result page is up). Set by MapViewController on
    /// present; the editor/result page hides the tab bar
    /// (user 2026-12-05), the gallery root keeps it.
    var onSubPageChanged: ((Bool) -> Void)?
    private var hosting: UIHostingController<AnyView>?
    private var activeConstraints: [NSLayoutConstraint] = []
    private var cancellables = Set<AnyCancellable>()

    init(store: NotesStore, settingsStore: SettingsStore) {
        self.store = store
        self.settingsStore = settingsStore
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = pageBackground
        let root = AnyView(
            NotesRootView()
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
        store.$editing
            .receive(on: DispatchQueue.main)
            .sink { [weak self] editing in
                self?.reportSubPage(editing: editing)
                self?.applyPageBackground(editing: editing)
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

    /// C49: while the multi-leg route page (editor +
    /// 合计 / 第n段 result cards) is up, the shell
    /// paints the Settings grouped background behind
    /// it — the strip the SwiftUI page cannot reach
    /// (Duo right reserve column / safe-area edges)
    /// then matches the page instead of framing the
    /// grey page in white, and the white solid cards
    /// sit above it. The history gallery/list keeps
    /// its white/black page background.
    private func applyPageBackground(editing: Bool) {
        let color: UIColor = editing
            ? .systemGroupedBackground : pageBackground
        view.backgroundColor = color
        hosting?.view.backgroundColor = color
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateLayoutConstraints()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateLayoutConstraints()
        // Rotation can move the editor between pushed page
        // and persistent column; re-report the bar state.
        reportSubPage(editing: store.editing)
    }

    /// The editor hides the tab bar only when it is a pushed
    /// secondary page (compact width, iPhone portrait). In
    /// the two-column layout (regular width: iPad, iPhone
    /// landscape) the editor is a persistent column, so the
    /// bar stays (user 2026-12-05 two-column Notes).
    private func reportSubPage(editing: Bool) {
        let compact = traitCollection.horizontalSizeClass == .compact
        onSubPageChanged?(editing && compact)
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

// MARK: - MapViewController: NotesBridge + present / dismiss

extension MapViewController: NotesBridge {
    var notesCurrentCity: String { currentCity }
    var notesSettingsStore: SettingsStore? { settingsStore }
    var notesDepartTime: String? { transferStore?.departTime }
    var notesSearchDate: String? { transferStore?.searchDate }
    func notesAccentColor() -> UIColor { accentColor() }

    /// 搜索行程 → 同步路线标记 (user flow 2026-12-04,
    /// revised same day: no auto-jump): hand the merged
    /// route to the web line map on the selected-route
    /// trace channel only — setSelectedRoute stores and
    /// redraws the trace without switching tabs, so the
    /// user stays on the Notes page with the segment
    /// result and sees the trace when they go to the
    /// line map / real map themselves.
    func notesSyncRouteToMap(_ route: RouteOption) {
        guard let json = notesRouteTraceJSON(route) else { return }
        webView.evaluateJavaScript("window.metroApp && window.metroApp.setSelectedRoute(\(json))", completionHandler: nil)
        // The real map traces the same route (2026-12-04).
        realMapStore?.syncRoute()
    }

    /// 合计 card tap (user 2026-12-06 「点合计卡片跳地图
    /// 看全程」): sync the merged route on the selected
    /// channel, then switch to the map tab. The web
    /// setTab('map') redraws the selected trace on
    /// 线路图/配线图 (track-contour marking included);
    /// with 地图 mode remembered, setWebTab raises the
    /// real map, whose route fallback is this same
    /// merged route. No jump mode — the trace keeps the
    /// selected channel's existing cancel/clear rules.
    func notesOpenRouteOnMap(_ route: RouteOption) {
        notesSyncRouteToMap(route)
        if let idx = tabKeys.firstIndex(of: "map") {
            syncTabSelection(idx)
            setWebTab(index: idx)
        }
    }

    /// A synced re-plan came back empty: drop the Notes
    /// route from the trace (same null the Transfer
    /// selected sync sends when it has no route). The
    /// real map re-reads its fallback chain, so a trip /
    /// transfer route still outranks the cleared Notes
    /// route there.
    func notesClearRouteOnMap() {
        webView.evaluateJavaScript("window.metroApp && window.metroApp.setSelectedRoute(null)", completionHandler: nil)
        realMapStore?.syncRoute()
    }

    /// Route → web trace JSON (station sequence + segments,
    /// same shape as the web routeResult; mirrors the
    /// Transfer hosting helper).
    private func notesRouteTraceJSON(_ r: RouteOption) -> String? {
        let segs: [[String: Any]] = r.segments.map {
            ["color": $0.color, "from": $0.from, "to": $0.to, "virtual": $0.virtual, "line": $0.line]
        }
        let payload: [String: Any] = ["stations": r.stations, "segments": segs]
        guard let data = try? JSONSerialization.data(withJSONObject: payload) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    func presentNativeNotes() {
        guard !splashShowing, !whatsNewShowing,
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
        if notesStore == nil {
            let s = NotesStore()
            s.bridge = self
            notesStore = s
        }
        guard let store = notesStore else { return }
        store.bridge = self
        store.syncFromShell()
        // Permanent embedding (26A18 system containers).
        if notesHosting == nil {
            let host = NotesHostingController(store: store, settingsStore: settings)
            host.onSubPageChanged = { [weak self] open in
                self?.setNotesSubPageOpen(open)
            }
            notesHosting = host
            embedNativeHost(host, tabKey: "notes")
        }
        notesActive = true
    }

    func dismissNativeNotes() {
        guard notesHosting != nil else { return }
        notesActive = false
        // Never leave the bar hidden by the editor flag. The
        // host itself stays embedded in its tab (26A18).
        setNotesSubPageOpen(false)
    }

    /// Launch reveal counterpart of presentNativeStationsSearchIfNeeded.
    func presentNativeNotesIfNeeded() {
        if currentTab == "notes" {
            presentNativeNotes()
        }
    }
}
