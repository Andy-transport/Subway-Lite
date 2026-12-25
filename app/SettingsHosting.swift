import UIKit
import SwiftUI
import Combine

// MARK: - Native Settings hosting (Settings tab -> SwiftUI, SDK 27.2)
//
// How the Settings tab works after this change:
//  * The system UITabBar is untouched (same bar, same items, same
//    Liquid Glass). Tapping 设置 no longer calls the web's setTab('more')
//    — the web's #moreSheet is never shown. Instead the native
//    SettingsHostingController is added as a child view and the WKWebView
//    is hidden underneath (it stays loaded, so every evaluateJavaScript
//    bridge call still works; it simply paints nothing while hidden).
//  * The other four tabs are untouched: leaving 设置 removes the hosted
//    controller, unhides the web view, and setWebTab() proceeds to call
//    the web's setTab(newKey) exactly as before.
//  * Layout: the hosted view is FULL-BLEED (26H08 floating bar,
//    user 2026-11-29 "能不能做成悬浮"): it runs edge to edge under
//    the status bar and under the floating tab-bar capsule, so the
//    page background paints those strips (no solid white/black band
//    under the capsule, no white status-bar strip over the grouped
//    page colour) and list content scrolls beneath the glass. The
//    capsule clearance comes back as additionalSafeAreaInsets.bottom
//    (screen bottom -> tab bar top), so the last row can always
//    scroll clear of the capsule — the same contract the web pages
//    get from --bar-clear.
//      iPhone: top = view top, bottom = view bottom;
//      iPad:   top = tab bar (top capsule) bottom + 8, bottom = view bottom;
//      trailing = safe area trailing always: while the Duo sidebar
//      owns the right edge, the parent's additionalSafeAreaInsets
//      makes the safe area exclude the dock strip; a sub-page hides
//      the sidebar and releases the edge (user 2026-12-05).
//    Constraints are re-applied in viewDidLayoutSubviews, so a fold /
//    unfold / rotation re-lays the page instead of leaving it under a bar.
//  * Theme: the hosting controller's overrideUserInterfaceStyle follows
//    the store's theme (system -> .unspecified, light -> .light,
//    dark -> .dark), so the SwiftUI page follows the app's theme choice,
//    not only the system appearance. This is scoped to the Settings
//    page; other native chrome keeps its existing behaviour.
//  * The native Appearance/Language pickers (presentAppearance /
//    presentLanguage) are dismissed before the Settings page presents,
//    and the web-only overlays that belong to the web Settings page
//    (nearbySmart UISwitch, dormant theme buttons, struct chrome,
//    sub-view back button) are hidden while it is up.

/// Settings root (26H08): owns the NavigationStack path so the
/// hosting controller can report "a sub-page is pushed" (path
/// non-empty) to MapViewController, which hides the floating
/// tab bar on sub-pages and restores it on the Settings home
/// (user 2026-11-30 "进入设置二级菜单之后不再显示底栏").
/// Depth is reported through TWO signals (2026-12-01, user
/// re-reported the bar still showing on sub-pages): the
/// custom path binding below fires on every NavigationStack
/// write (push, pop, swipe-back), and onChange(of: path.count)
/// stays as a backup. Either one alone drives
/// setSettingsSubPageOpen, which early-returns on no-change,
/// so duplicate reports are free.
///
/// ROOT CAUSE of the bar still showing on 通用 (device report
/// 2026-12-02, build #240): destination-based NavigationLinks
/// (NavigationLink(destination:)) do NOT write to the stack's
/// path — only value-based links and programmatic appends do.
/// Every Settings row was destination-based, so path.count
/// stayed 0 through every push and neither signal ever fired.
/// All rows are now value-based (NavigationLink(value:)) with
/// one navigationDestination mapping below, so every push/pop
/// — home rows and nested rows alike — moves the path.
/// Programmatic Settings destinations (value-based pushes).
/// The map tab's not-downloaded prompt seeds .city; every
/// other case is pushed by its row's NavigationLink(value:).
enum SettingsRoute: Hashable {
    case city
    case general
    case appearance
    case location
    case privacy
    case agreement
    case sdkList
    case dataSources
    case copyright
    case whatsNew
    case whatsNewDetail(version: String)
    case upcoming
    case ranking
    case flow
    case briefing
    case trains
    case contact
    case team
    case about
    case language
    case siri
    case siriHelp
    case toolbox
    case tool(tool: ToolboxTool)
    case speedometer
    case cgoStudio
    case cgoDesigner(kind: CGoDesignerKind)
    case cgoDesignerDoc(id: String)
    case reserved
    case notice
    case fareTip
    case componentLibrary
    case lastTrainAlert
    case cardFace
    case mapDownload
    case stationArchive
    case trafficFunction
    case ai
    case construction
}

struct SettingsRootView: View {
    var onSubPageChanged: (Bool) -> Void
    @EnvironmentObject var store: SettingsStore
    @State private var path: [SettingsRoute]
    @State private var pageWidth: CGFloat = DuoLayout.windowWidth
    /// Bumped by the tiled detail page's exit button to
    /// rebuild the split view back to its placeholder
    /// detail (see SettingsTiledExitModifier).
    @State private var detailResetToken = 0
    /// B90 tiled detail selection + nested stack: the
    /// sidebar row sets selectedRoute (right pane
    /// root), value links inside the detail page
    /// （通用 rows etc.) push onto detailPath through
    /// the destination registered in the detail
    /// NavigationStack. Before, the detail column had
    /// no stack/destination, so nested rows were dead.
    @State private var selectedRoute: SettingsRoute? = nil
    /// C31 iPad: detail list scroll offset drives
    /// the header card collapse so the whole right
    /// pane scrolls up together (user 2026-12-19
    /// 右边整体可向上滑动）.
    @State private var detailScrollY: CGFloat = 0
    @State private var detailPath: [SettingsRoute] = []
    private let seededRoute: Bool

    init(onSubPageChanged: @escaping (Bool) -> Void, initialRoute: SettingsRoute? = nil) {
        self.onSubPageChanged = onSubPageChanged
        _path = State(initialValue: initialRoute.map { [$0] } ?? [])
        seededRoute = initialRoute != nil
        _selectedRoute = State(initialValue: initialRoute)
    }

    // B30 tiled layout (user 2026-12-17 「主页面和次页面
    // 平铺」, iPad included): unfolded Duo / iPad use a
    // system NavigationSplitView — settings home in the
    // sidebar, the secondary page in the detail column
    // beside it, tab bar stays up. iPhone / narrow iPad
    // windows keep the NavigationStack push layout and
    // its sub-page bar hiding.
    private var tiledLayout: Bool {
        DuoLayout.isTiled(contentWidth: pageWidth)
    }

    private var pathBinding: Binding<[SettingsRoute]> {
        Binding(
            get: { path },
            set: { newPath in
                path = newPath
                if !tiledLayout {
                    onSubPageChanged(newPath.count > 0)
                }
            }
        )
    }

    /// Tiled sidebar (settings home); shared by the
    /// system split view and the unfolded-portrait
    /// HStack tiling in body.
    private var settingsSidebar: some View {
        SettingsHomeView(onSelect: { route in
            selectedRoute = route
            detailPath = []
            // Drop any stale push path so folding back
            // to single-column cannot resurrect the
            // page the sidebar selection replaced
            // (continuity sync in body).
            path = []
        }, selectedRoute: selectedRoute ?? .general)
    }

    /// Tiled detail column; shared by both tilings.
    private var settingsDetail: some View {
        // B90: detail column is its own stack
        // rooted at the selected route
        // (default 通用 on iPad, user
        // 2026-12-18 切到设置自动进入通用）;
        // nested value links push here.
        NavigationStack(path: $detailPath) {
            // C38 iPad (user 2026-12-20
            // 「iPad 完全无法滑动」): the detail
            // list is the stack root itself, no
            // VStack wrapper — a List inside a
            // VStack in the split-view detail
            // column can take its full content
            // height and clip below the pane
            // instead of scrolling (通用 cut at
            // 特色卡面, no drag). C31 header card
            // stays removed.
            routeView(selectedRoute ?? .general)
                .background(Color(uiColor: .systemGroupedBackground))
                .navigationDestination(for: SettingsRoute.self) { route in
                    routeView(route)
                }
        }
        .id(selectedRoute)
        .onChange(of: selectedRoute) { _ in
            detailScrollY = 0
        }
    }

    var body: some View {
        Group {
            if tiledLayout && DuoLayout.isUnfoldedPortrait {
                // Run #20 右半灰遮罩 root cause: at
                // 669pt portrait width the system
                // split view overlays the 380pt
                // sidebar over a full-width detail
                // column and dims the exposed right
                // half with its scrim, .balanced +
                // .doubleColumn notwithstanding.
                // Tile with a plain HStack instead
                // (same tiling Transfer / Stations
                // use in this posture): sidebar at
                // its 320pt minimum, detail takes
                // the remaining ~348pt, no scrim;
                // the detail exit xmark (toolbar)
                // then sits at the window's top
                // right, clear of the status bar.
                HStack(spacing: 0) {
                    // Own stack so the sidebar keeps
                    // its 轻地铁 navigation title row
                    // (the split view supplied it);
                    // rows are onSelect buttons, they
                    // never push inside this stack.
                    NavigationStack {
                        settingsSidebar
                    }
                    .frame(width: 320)
                    Divider()
                    settingsDetail
                        .frame(maxWidth: .infinity)
                }
                .environment(\.tiledPane, true)
                .id(detailResetToken)
            } else if tiledLayout {
                NavigationSplitView(
                    columnVisibility: .constant(.doubleColumn)
                ) {
                    settingsSidebar
                        .navigationSplitViewColumnWidth(
                            min: 320, ideal: 380, max: 460)
                } detail: {
                    settingsDetail
                }
                .navigationSplitViewStyle(.balanced)
                // C38 iPad: C33's ignoresSafeArea
                // (.container, .top) on both columns
                // and the split view moved titles up
                // beside the top tab capsule, but it
                // also pulled each column's safe-area
                // insets with it — the 车型检索 search
                // bar (safeAreaInset) landed on top of
                // the capsule (user 2026-12-20
                // screenshot) and the detail list
                // would not scroll. The lift now
                // happens once, at the hosting
                // controller (negative
                // additionalSafeAreaInsets.top in
                // updateLayoutConstraints), so the
                // columns keep consistent insets:
                // title beside the capsule, search
                // bar below the title row, lists
                // scroll.
                .environment(\.tiledPane, true)
                .id(detailResetToken)
            } else {
                NavigationStack(path: pathBinding) {
                    SettingsHomeView()
                        // Folded left-landscape (run #21
                        // tab-settings 顶部大空白): the
                        // large title reserves an empty
                        // inline bar row above it, wasting
                        // ~90pt of the 466pt-tall window
                        // before the first card. Inline
                        // title in that posture only
                        // (sidebar/status column on the
                        // left); folded portrait keeps
                        // the settled large title.
                        .navigationBarTitleDisplayMode(
                            DuoLayout.homeSideStack == .leading
                                ? .inline : .large)
                        .navigationDestination(for: SettingsRoute.self) { route in
                            routeView(route)
                        }
                }
            }
        }
        // Duo unfolded portrait bottom bar (full-matrix
        // audit: tab-settings 底栏压行): the floating
        // bottom tab bar overlays the tiled columns and
        // a bottom safe-area inset only adds end-of-list
        // clearance — mid-list rows still scroll under
        // the pill. Shrink the page viewport itself by
        // the bar clearance so no row ever sits under
        // it; the hosting grouped background fills the
        // strip below. Other postures: clearance 0.
        .duoBottomBarViewport()
        .background(GeometryReader { g in
            Color.clear
                .onAppear { pageWidth = g.size.width }
                .onChange(of: g.size.width) { if abs($0 - pageWidth) > 0.5 { pageWidth = $0 } }
        })
        .onChange(of: path.count) { count in
            if !tiledLayout {
                onSubPageChanged(count > 0)
            }
        }
        .onChange(of: pageWidth) { _ in
            onSubPageChanged(!tiledLayout && path.count > 0)
        }
        // Fold/unfold continuity (KKA Duo guide §6
        // 保持连续性): the push layout (path) and the
        // tiled layout (selectedRoute + detailPath)
        // keep separate state, so flipping posture
        // mid-sub-page used to land on 通用 / home
        // instead of the page on screen. Carry the
        // visible page across: push -> tiled adopts
        // path as selection + detail stack; tiled ->
        // push restores a deep detail stack as a push
        // path (a lone selection keeps the settled
        // fold-to-home behaviour, and an untouched
        // path still restores itself on fold-back).
        .onChange(of: tiledLayout) { tiled in
            if tiled {
                if let first = path.first {
                    selectedRoute = first
                    detailPath = Array(path.dropFirst())
                }
            } else if !detailPath.isEmpty,
                      let selected = selectedRoute {
                path = [selected] + detailPath
            }
        }
        // A seeded initial route never passes through the binding
        // setter / onChange — report the starting depth once so
        // the floating bar starts hidden on a seeded sub-page
        // (push layout only; tiled keeps the bar).
        .onAppear {
            onSubPageChanged(!tiledLayout && path.count > 0)
            // B90: entering Settings on iPad lands on
            // 通用 in the right pane (seeded routes,
            // e.g. the city prompt, keep theirs).
            if tiledLayout && !seededRoute {
                selectedRoute = .general
                detailPath = []
            }
        }
    }

    private func detailHeaderCard(
        _ route: SettingsRoute
    ) -> some View {
        let title: String
        let icon: String
        switch route {
        case .city:
            title = SettingsData.cityName(
                store.city, lang: store.effectiveLanguage)
            icon = "SetIconGeneral"
        case .general:
            title = store.t("more.general"); icon = "SetIconGeneral"
        case .location:
            title = store.t("more.loc"); icon = "SetIconLocation"
        case .privacy:
            title = store.t("more.privacy"); icon = "SetIconPrivacy"
        case .whatsNew:
            title = store.t("more.whatsnew.title"); icon = "SetIconFeatures"
        case .upcoming:
            title = store.t("more.upcoming"); icon = "SetIconUpcoming"
        case .ranking:
            title = store.t("more.ranking"); icon = "SetIconMileage"
        case .flow:
            title = store.t("more.flow"); icon = "SetIconFlow"
        case .notice:
            title = store.t("more.notice"); icon = "SetIconNotice"
        case .trains:
            title = store.t("more.trains"); icon = "SetIconTrains"
        case .contact:
            title = store.t("more.contact"); icon = "SetIconContact"
        case .team:
            title = store.t("more.team"); icon = "SetIconTeam"
        case .about:
            title = store.t("more.about"); icon = "SetIconAbout"
        default:
            title = store.t("app.name"); icon = "SetIconGeneral"
        }
        return HStack(spacing: 16) {
            SetIcon(name: icon, size: 56)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.title2.weight(.bold))
                    .foregroundColor(.primary)
                Text(store.t("app.name") + " · "
                     + store.shortVersion)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .background(Color(uiColor: .secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(.horizontal, 20)
        .padding(.top, 28)
        .padding(.bottom, 4)
    }

    private func routeView(_ route: SettingsRoute) -> some View {
        Group {
            switch route {
            case .city: CityView()
            case .general: GeneralView()
            case .appearance: AppearancePageView()
            case .location: LocView()
            case .privacy: LegalDocView(bodyKey: "privacy.body", titleKey: "more.privacy")
            case .agreement: LegalDocView(bodyKey: "agreement.body", titleKey: "more.agreement")
            case .sdkList: LegalDocView(bodyKey: "sdk.body", titleKey: "more.sdkList")
            case .dataSources: LegalDocView(bodyKey: "datasources.body", titleKey: "more.dataSources")
            case .copyright: LegalDocView(bodyKey: "copyright.body", titleKey: "more.copyright")
            case .whatsNew: WhatsNewView()
            case .whatsNewDetail(let version):
                WhatsNewDetailView(release: SettingsData.releaseNotes.first(where: { $0.version == version }) ?? SettingsData.releaseNotes[0])
            case .upcoming: UpcomingView()
            case .ranking: RankingView()
            case .flow: FlowView()
            case .briefing: BriefingView()
            case .trains: TrainsView()
            case .contact: ContactView()
            case .team: TeamView()
            case .about: AboutView()
            case .language: LanguagePickerView()
            case .siri: SiriView()
            case .siriHelp: SiriHelpView()
            case .toolbox: ToolboxView()
            case .tool(let tool): ToolPageView(tool: tool)
            case .speedometer: SpeedometerView()
            case .cgoStudio: CGoStudioHomeView()
            case .cgoDesigner(let kind): CGoDesignerView(kind: kind)
            case .cgoDesignerDoc(let id):
                if let doc = CGoDesignStore.shared.document(id: id), let kind = doc.kind {
                    CGoDesignerView(kind: kind, documentID: id)
                } else {
                    CGoStudioHomeView()
                }
            case .reserved: ReservedView()
            case .construction: ConstructionProgressView()
            case .notice: NoticeView()
            case .fareTip: FareTipView()
            case .componentLibrary:
                ComponentLibraryView()
            case .lastTrainAlert: LastTrainAlertPickerView(engine: nil)
            case .cardFace: CardFaceView()
            case .mapDownload: MapDownloadView()
            case .stationArchive: StationArchiveListView()
            case .trafficFunction: TrafficFunctionView()
            case .ai: AISettingsView()

            }
        }
        .modifier(SettingsTiledExitModifier(
            label: store.t("search.cancel"),
            close: {
                path = []
                detailPath = []
                selectedRoute = .general
                detailResetToken += 1
            }))
    }
}

/// Reports the detail list's scroll offset
/// (iOS 18+; older systems keep the header fixed).
private struct DetailScrollOffsetModifier: ViewModifier {
    @Binding var offset: CGFloat
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onScrollGeometryChange(
                for: CGFloat.self
            ) { geo in
                geo.contentOffset.y
                    + geo.contentInsets.top
            } action: { _, newValue in
                offset = newValue
            }
        } else {
            content
        }
    }
}

/// Exit button for a Settings secondary page in the
/// tiled (unfolded Duo / iPad) split view (user
/// 2026-12-18 「补齐所有的退出按钮」): the detail
/// column's root page gets no system back button, and
/// sidebar taps are system-managed (no selection
/// binding), so the page had no way out short of
/// picking another row. A native toolbar xmark (the
/// system renders it as a glass circle in the detail
/// nav bar, clear of the status strip / right
/// sidebar) clears the seeded path and rebuilds the
/// split view, which returns the detail column to
/// its placeholder. Narrow push layout is untouched:
/// tiledPane is false there and the system back
/// button already shows, so no duplicate is added.
/// Nested destination pushes inside the detail column
/// keep their own system back button (this toolbar
/// item belongs to the root page only).
private struct SettingsTiledExitModifier: ViewModifier {
    @Environment(\.tiledPane) private var tiledPane
    let label: String
    let close: () -> Void

    func body(content: Content) -> some View {
        if tiledPane && DuoLayout.isUnfoldedPortrait {
            // Unfolded portrait (run #21 half-portrait
            // tab-settings ×未落右列): the toolbar
            // xmark shares the top status row, so the
            // system parks it left of the time / Wi-Fi
            // (~119pt from the window edge), outside
            // the right column. Drop it below the
            // status row instead, like the station
            // detail tiled header: reserve a 52pt band
            // above the detail list and put the round
            // exit button in it on the top-trailing
            // side-tool axis (C74: sideToolEdgeInset,
            // fallback 27 in this posture — was fixed
            // trailing 20, 7pt right of the home /
            // search side stacks), under the Wi-Fi.
            // Landscape / iPad keep the toolbar item,
            // which already lands in the right 84pt
            // reserve column there.
            content
                .padding(.top, 52)
                .overlay(alignment: .topTrailing) {
                    Button(role: .cancel, action: close) {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                            .frame(width: 30, height: 30)
                    }
                    .modifier(NativeGlassCircleButtonStyle())
                    .frame(width: DuoLayout.toolButtonSize,
                           height: DuoLayout.toolButtonSize)
                    .foregroundColor(.primary)
                    .padding(.trailing, DuoLayout
                        .sideToolEdgeInset(for: .trailing))
                    .accessibilityLabel(label)
                }
        } else if tiledPane {
            content.toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(role: .cancel, action: close) {
                        Label(label, systemImage: "xmark")
                            .labelStyle(.iconOnly)
                            .font(.body.weight(.semibold))
                    }
                }
            }
        } else {
            content
        }
    }
}

final class SettingsHostingController: UIViewController {
    let store: SettingsStore
    /// Sub-page to open on first show (map-tab prompt's 去设置
    /// seeds .city); nil = Settings home.
    let initialRoute: SettingsRoute?
    /// Fired when the Settings stack pushes/pops (true = a
    /// sub-page is open). Set by MapViewController on present.
    var onSubPageChanged: ((Bool) -> Void)?
    private var hosting: UIHostingController<AnyView>?
    private var activeConstraints: [NSLayoutConstraint] = []
    private var cancellables = Set<AnyCancellable>()

    init(store: SettingsStore, initialRoute: SettingsRoute? = nil) {
        self.store = store
        self.initialRoute = initialRoute
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        // Grouped background (26H08): matches the SwiftUI pages' own
        // grouped colour (#f2f2f7 light / black dark) so the strips
        // under the status bar and the floating capsule — and any
        // overscroll gap — never show as a mismatched solid band
        // (user 2026-11-29: pure-white status-bar strip over the
        // light-grey page, solid strip under the capsule).
        view.backgroundColor = .systemGroupedBackground
        // The store must be injected on the NavigationStack itself, not on
        // SettingsHomeView inside it: pushed destinations inherit their
        // environment from the stack, so an injection scoped to the home
        // view leaves every sub-page without the object (26H08 tap-crash:
        // EnvironmentObject.error() in a pushed sub-page).
        let root = AnyView(SettingsRootView(onSubPageChanged: { [weak self] open in
            self?.onSubPageChanged?(open)
        }, initialRoute: initialRoute).environmentObject(store))
        let hc = UIHostingController(rootView: root)
        hc.view.translatesAutoresizingMaskIntoConstraints = false
        hc.view.backgroundColor = .systemGroupedBackground
        addChild(hc)
        view.addSubview(hc.view)
        hc.didMove(toParent: self)
        hosting = hc
        applyThemeOverride()
        // Follow theme changes made inside the Settings page itself.
        store.$theme
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.applyThemeOverride() }
            .store(in: &cancellables)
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
        switch store.theme {
        case "light": overrideUserInterfaceStyle = .light
        case "dark": overrideUserInterfaceStyle = .dark
        case "schedule":
            // Timed theme (26H06): resolve light/dark from the two
            // times, same rule as the web's scheduleDarkNow().
            func mins(_ s: String) -> Int {
                let p = s.split(separator: ":")
                return (Int(p.first ?? "0") ?? 0) * 60 + (Int(p.last ?? "0") ?? 0)
            }
            let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
            let n = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            let l = mins(store.themeLightAt), d = mins(store.themeDarkAt)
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
        // Unfolded portrait bottom-bar clearance lives
        // in SettingsRootView's bottom padding (see
        // there); no bottom safe-area inset here.
        // C38 iPad title lift (replaces C33's
        // ignoresSafeArea on the split-view
        // columns, which broke detail scrolling
        // and pulled the 车型检索 search bar over
        // the top tab capsule): on the wide
        // (iPad) layout, cancel the top safe
        // area down to the status-bar height, so
        // both columns' navigation title rows
        // sit beside the capsule instead of
        // ~200pt down, while every column inset
        // (nav bar, safeAreaInset search bar,
        // list scroll insets) stays consistent.
        // Measured from the parent view's safe
        // area, so the negative inset cannot
        // feed back into itself. Phone / Duo /
        // narrow windows keep 0.
        let statusH = view.window?.windowScene?
            .statusBarManager?.statusBarFrame.height ?? 24
        let topLift = DuoLayout.isWideColumnLayout(
            contentWidth: view.bounds.width)
            ? -max(0, view.safeAreaInsets.top - statusH)
            : 0
        // Bottom: 0 — the root view's bottom padding
        // (DuoLayout.bottomTabBarClearance in
        // SettingsRootView) now shrinks the viewport
        // above the floating bar; keeping the old 88pt
        // safe-area inset as well would double the
        // end-of-list gap.
        hc.additionalSafeAreaInsets = UIEdgeInsets(
            top: topLift, left: 0,
            bottom: 0,
            right: -view.duoExcessRightInset)
        activeConstraints = constraints
        NSLayoutConstraint.activate(constraints)
    }
}

// MARK: - MapViewController: SettingsBridge + present/dismiss

extension MapViewController: SettingsBridge {
    var settingsCurrentCity: String { currentCity }

    func settingsPickCity(_ key: String) { pickCity(key) }

    func settingsPlanSearchChanged(_ on: Bool) {
        // C76: from 2026-12-26 Beijing's 地图 is the
        // December (22-only) face, so closing the
        // 建设图检索 switch there lands on that face,
        // never back on the cancelled old map. Every
        // other state clears the construction overlay
        // as before.
        let bjDecMap = !on && mapGeoMode
            && currentCity == "bj" && Dec2026MapSwitch.active
        if bjDecMap {
            mapPlanGeoMode = true
            mapDec2026Mode = true
            UserDefaults.standard.set(true, forKey: "metro-map-plangeo")
            UserDefaults.standard.set(true, forKey: "metro-map-dec2026")
            syncMapGeoModeToWeb()
        } else if !on && mapPlanGeoMode {
            mapPlanGeoMode = false
            mapDec2026Mode = false
            UserDefaults.standard.set(false, forKey: "metro-map-plangeo")
            UserDefaults.standard.set(false, forKey: "metro-map-dec2026")
            syncMapGeoModeToWeb()
        }
        // Rebuild every native page's data set at once, not
        // only on its next present: a page holding the
        // augmented construction data after the switch closed
        // leaked 22号线/京雄快线 badges into ordinary stations
        // （丽泽商务区， user 2026-12-13 「不显示」). Each
        // store's syncFromShell swaps the engine and sanitizes
        // endpoints/routes that no longer exist.
        transferStore?.syncFromShell()
        stationsSearchStore?.syncFromShell()
        lineDiagramStore?.syncFromShell()
        notesStore?.syncFromShell()
        realMapStore?.syncFromShell()
        if cityPill != nil { cityPill.menu = cityMenu() }
    }
    func settingsCitySwitched() { dismissNativeSettings() }

    var settingsThemePref: String {
        UserDefaults.standard.string(forKey: "metro-theme") ?? "system"
    }

    func settingsApplyTheme(_ key: String) { applyAppearanceTheme(key) }

    func settingsApplySchedule(lightAt: String, darkAt: String) {
        applyAppearanceSchedule(lightAt: lightAt, darkAt: darkAt)
    }

    func settingsApplyGlass(scope: String, percent: Int) {
        if scope == "master" {
            webView.evaluateJavaScript("window.metroApp && window.metroApp.setGlassMaster(\(percent))", completionHandler: nil)
        } else {
            webView.evaluateJavaScript("window.metroApp && window.metroApp.setGlass('\(scope)', \(percent))", completionHandler: nil)
        }
    }

    func settingsPresentAppearance() { presentAppearance() }

    func settingsMakeAppearanceView(onPageChange: @escaping (String) -> Void) -> AppearanceView {
        makeAppearanceView(embeddedInNavigationStack: true, onPageChange: onPageChange)
    }

    func settingsRequestNotif() { requestTripNotificationPermission() }

    var settingsLangPref: String {
        UserDefaults.standard.bool(forKey: "metro-lang-explicit")
            ? (UserDefaults.standard.string(forKey: "metro-lang") ?? "system")
            : "system"
    }

    func settingsApplyLanguage(_ key: String) { applyLanguageChoice(key) }

    func settingsEvaluateJS(_ js: String, completion: ((Any?) -> Void)?) {
        webView.evaluateJavaScript(js) { result, _ in completion?(result) }
    }

    func settingsPresentShortcut(_ id: String) { presentShortcutSetup(for: id) }

    func settingsRequestLocationPermission() { requestLocationPermission() }

    func settingsClearCache() { clearWebCache() }

    func settingsExportMapFile(city: String, type: String, filename: String) {
        exportMapFile(city: city, type: type, filename: filename)
    }

    func settingsOpenExternal(_ url: URL, fallback: URL?) {
        if UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        } else if let fallback = fallback {
            UIApplication.shared.open(fallback, options: [:], completionHandler: nil)
        }
    }

    // MARK: Present / dismiss the native Settings page

    /// Show the native Settings page for the 设置 tab. The web view is
    /// hidden (not destroyed) and its Settings overlays are parked.
    func presentNativeSettings() {
        // Same gate as the other native tabs: a call
        // landing during splash / What's New / privacy
        // consent is dropped here and replayed by
        // presentNativeSettingsIfNeeded at the reveal
        // (full-matrix audit: tab-settings 整页空白 in
        // 4 postures — Settings was the only native tab
        // with no reveal replay, so a cold-launch tab
        // selection during the splash left its empty
        // container on screen, pure white, until the
        // user re-tapped the tab).
        guard !splashShowing, !whatsNewShowing,
              !PrivacyGate.shared.isShowing else { return }
        if appearanceView != nil { dismissAppearance() }
        if languageView != nil { dismissLanguage() }
        hideNearbySmartSwitch()
        hideCellularSwitch()
        hideWifiSwitch()
        for btn in themeButtons { btn.isHidden = true }
        for btn in cityDownloadButtons.values { btn.isHidden = true }
        flowRefreshButton?.isHidden = true
        setSubViewBackButtonVisible(false)
        if settingsStore == nil {
            let s = SettingsStore()
            s.bridge = self
            settingsStore = s
        }
        guard let store = settingsStore else { return }
        store.bridge = self
        store.reloadFromDefaults()
        store.refreshFromWeb()
        // One-shot seeded sub-page (map-tab prompt's 去设置）.
        let route = pendingSettingsRoute
        pendingSettingsRoute = nil
        // Permanent embedding (26A18 system containers): reuse
        // the host unless a seeded sub-page route asks for a
        // fresh stack. 26H08: sub-page pushes hide the tab bar
        // (Settings home keeps it) — see setSettingsSubPageOpen.
        if settingsHosting == nil || route != nil {
            let host = SettingsHostingController(store: store, initialRoute: route)
            host.onSubPageChanged = { [weak self] open in
                self?.setSettingsSubPageOpen(open)
            }
            settingsHosting = host
            embedNativeHost(host, tabKey: "more")
        }
        settingsActive = true
    }

    /// Launch reveal counterpart of
    /// presentNativeTransferIfNeeded: if a cold-launch
    /// deep link / web tab change selected Settings
    /// while the splash (or What's New / consent) was
    /// still up, presentNativeSettings was dropped by
    /// its gate — bring the page up now that the main
    /// UI is revealed.
    func presentNativeSettingsIfNeeded() {
        if currentTab == "more" {
            presentNativeSettings()
        }
    }

    /// Remove the native Settings page and restore the web view.
    func dismissNativeSettings() {
        guard settingsHosting != nil else { return }
        settingsActive = false
        // Do NOT clear the sub-page flag here: the host stays
        // embedded with its NavigationStack path intact, so
        // clearing it popped the tab bar over the still-open
        // sub-page (Switch City, user 2026-12-16 「再点已下载
        // 地图，底栏会跳出来」) and left the bar showing when
        // returning to that sub-page. Bar visibility is
        // settingsSubPageOpen && currentTab == "more"
        // (updateSideBarLayout), so leaving the tab restores
        // the bar on the destination root by itself; the flag
        // only changes when the stack actually pushes/pops.
        updateSideBarLayout()
    }
}
