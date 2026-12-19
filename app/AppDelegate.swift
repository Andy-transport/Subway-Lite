import UIKit
import SwiftUI
import WebKit
import CoreLocation
import Network // 26E127 fix 7: NWPathMonitor for the cellular-download gate
import ActivityKit
import UserNotifications
import StoreKit

// 26F128 B: a UISwitch whose touches never scroll the web page
// underneath. The switch floats over the WKWebView; a drag starting
// on it could be claimed by the web view's scroll-view pan gesture,
// so the page slid while the user toggled (user report 2026-11-25).
// Freezing the scroll view for the duration of the touch makes the
// switch own the gesture end-to-end; the enlarged hit area keeps
// the first touch on the switch instead of beside it.
final class NoScrollSwitch: UISwitch {
    weak var scrollViewToFreeze: UIScrollView?
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        return bounds.insetBy(dx: -14, dy: -10).contains(point)
    }
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        scrollViewToFreeze?.isScrollEnabled = false
        super.touchesBegan(touches, with: event)
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesEnded(touches, with: event)
        scrollViewToFreeze?.isScrollEnabled = true
    }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesCancelled(touches, with: event)
        scrollViewToFreeze?.isScrollEnabled = true
    }
}

// Welcome-page hero (user 2026-12-17): the user's own Beijing
// track-layout diagram pair — light artwork on white, dark
// artwork on black — filling the top of the page and fading
// into the matching background above the title and button.
// Decorative only; the update-notes page keeps its sheet layout.
final class WhatsNewHeroImageView: UIView {
    private let imageView = UIImageView()
    private let fade = CAGradientLayer()

    init(dark: Bool, fadeColor: UIColor) {
        super.init(frame: .zero)
        clipsToBounds = true
        isUserInteractionEnabled = false
        backgroundColor = fadeColor
        // Loose .jpg in the bundle (decoded from app/welcome-diagram*.b64
        // by build.sh): UIImage(named:) can miss a bare .jpg, so load
        // by explicit path first, like the splash posters.
        let name = dark ? "WelcomeDiagramDark" : "WelcomeDiagram"
        var image: UIImage?
        if let path = Bundle.main.path(forResource: name, ofType: "jpg") {
            image = UIImage(contentsOfFile: path)
        }
        if image == nil { image = UIImage(named: name) }
        if image == nil, name != "WelcomeDiagram",
           let path = Bundle.main.path(forResource: "WelcomeDiagram", ofType: "jpg") {
            image = UIImage(contentsOfFile: path)
        }
        imageView.image = image
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        addSubview(imageView)
        // Full-screen artwork (user 2026-12-17 reference):
        // clear over the diagram, dissolving into the page
        // background through the lower third so the title,
        // subtitle and button sit on solid ground.
        fade.colors = [fadeColor.withAlphaComponent(0).cgColor,
                       fadeColor.withAlphaComponent(0).cgColor,
                       fadeColor.withAlphaComponent(0.88).cgColor,
                       fadeColor.cgColor]
        fade.locations = [0, 0.42, 0.68, 1]
        layer.addSublayer(fade)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        imageView.frame = bounds
        fade.frame = bounds
    }
}

// 北京市轨道交通线路配置图 (SierraQin/metro, CC0 1.0)
// Shell: a full-screen WKWebView loading the bundled offline page,
// plus a native UITabBar at the bottom and two native Liquid Glass
// pills at the top (city picker + station search). The web page's own
// tab bar and top pills are hidden; the native controls drive the web
// UI via JavaScript, and the web page reports its current tab back so
// the two stay in sync. Built with iOS SDK 26.5 (Xcode 26.6).
@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    // No window here anymore (build 41): the window is created by
    // SceneDelegate below. The old AppDelegate-owned window is what
    // crashed on launch with SDK 27.x — iOS 27 expects the Scene
    // lifecycle, so the window must be created in
    // scene(_:willConnectTo:options:).
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // 26H08: refresh Siri's App Shortcut parameter vocabulary
        // from StationQuery.suggestedEntities() on every launch —
        // parameterized phrases ("从$from到$to") are matched
        // against those titles, and without this call the system
        // keeps whatever list it cached at install time.
        SubwayToolsShortcuts.updateAppShortcutParameters()
        // China-mainland storefront: Siri disabled outright —
        // refresh the cached flag AppIntents gate on, then index
        // stations only when Siri is allowed.
        Task {
            let chn = await Storefront.current?.countryCode == "CHN"
            UserDefaults.standard.set(chn, forKey: "metro-storefront-chn")
            if chn { SubwaySpotlightIndex.clear() }
            else { SubwaySpotlightIndex.indexCurrentCityStations() }
        }
        return true
    }

    // Explicitly hand the system the scene configuration (build 42):
    // relying on the Info.plist lookup alone left the app on a black
    // screen, because the Swift class name the runtime registers is
    // module-qualified and the plist's bare "SceneDelegate" did not
    // resolve to it.
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
        config.delegateClass = SceneDelegate.self
        return config
    }
}

// Scene lifecycle (build 41): owns the UIWindow. iOS 13+ (and
// required in practice on iOS 27 / SDK 27) connects the scene here;
// the AppDelegate no longer creates or manages the window.
// @objc(SceneDelegate) (build 42): pins the Objective-C runtime name
// to exactly "SceneDelegate" so the Info.plist lookup finds it even
// though Swift registers the class module-qualified.
@objc(SceneDelegate)
class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let win = UIWindow(windowScene: windowScene)
        // Launch appearance, resolved BEFORE the first frame (26E109,
        // user: light mode cold-starts occasionally flash the DARK
        // splash for one frame). The old first-frame pick read the
        // persisted "metro-dark" — the PREVIOUS session's effective
        // appearance, written by its last themeState post. With the
        // theme following the system, a scheduled appearance flip
        // between sessions (dark at night, light next morning) left
        // that flag stale, so the launch poster opened dark and the
        // web's splashState/themeState correction a moment later
        // flipped it — one visible dark frame. Resolve here instead,
        // from the same source the in-app theme uses: the persisted
        // mode (metro-theme); manual light/dark wins outright, and
        // "system" reads the SCENE's trait at connection time (valid
        // here, unlike the view controller's traitCollection inside
        // viewDidLoad, which is not attached to the scene yet). The
        // resolved value refreshes metro-dark immediately, so every
        // launch reader (poster, injected _metroInitDark, root
        // background) agrees from the first frame, and it is handed
        // to the controller as launchResolvedDark, which outranks
        // the stored flag until the web's first report this session.
        let themeMode = UserDefaults.standard.string(forKey: "metro-theme") ?? "system"
        let sceneDark = windowScene.traitCollection.userInterfaceStyle == .dark
        // 26H06: custom schedule resolves from the stored times.
        func schedMins(_ s: String) -> Int {
            let p = s.split(separator: ":")
            return (Int(p.first ?? "0") ?? 0) * 60 + (Int(p.last ?? "0") ?? 0)
        }
        // 日落到日出： recompute today's solar times before the
        // schedule resolves, so the first frame is already right.
        if themeMode == "schedule", UserDefaults.standard.bool(forKey: "metro-theme-sunset") {
            let t = MapViewController.solarTimes(on: Date(), coordinate: CLLocationManager().location?.coordinate)
            UserDefaults.standard.set(t.sunrise, forKey: "metro-theme-light-at")
            UserDefaults.standard.set(t.sunset, forKey: "metro-theme-dark-at")
        }
        let schedNow = Calendar.current.dateComponents([.hour, .minute], from: Date())
        let schedN = (schedNow.hour ?? 0) * 60 + (schedNow.minute ?? 0)
        let schedL = schedMins(UserDefaults.standard.string(forKey: "metro-theme-light-at") ?? "07:00")
        let schedD = schedMins(UserDefaults.standard.string(forKey: "metro-theme-dark-at") ?? "19:00")
        let schedDark = schedL <= schedD ? (schedN >= schedD || schedN < schedL) : (schedN >= schedD && schedN < schedL)
        let resolvedDark = themeMode == "dark" || (themeMode == "system" && sceneDark) || (themeMode == "schedule" && schedDark)
        UserDefaults.standard.set(resolvedDark, forKey: "metro-dark")
        let rootVC = MapViewController()
        rootVC.launchResolvedDark = resolvedDark
        win.rootViewController = rootVC
        // The window's own backing matches the poster's edge colour,
        // so no dark (or light) gap can show before the poster paints.
        win.backgroundColor = resolvedDark ? .black : .white
        win.makeKeyAndVisible()
        window = win
        // Cold launch via a subwaymotion:// deep link (Siri / Shortcuts):
        // the page is not loaded yet, so MapViewController stashes it
        // and applies it once the page finishes loading.
        if let url = connectionOptions.urlContexts.first?.url {
            (win.rootViewController as? MapViewController)?.handleDeepLink(url)
        }
    }

    // Warm open via a subwaymotion:// deep link while the app is
    // already running (Siri / Shortcuts / another app).
    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        guard let url = URLContexts.first?.url else { return }
        (window?.rootViewController as? MapViewController)?.handleDeepLink(url)
    }
}


// System containers (26A18, user 2026-12-05 「全部换系统容器」,
// per Apple "Raise the bar with iPhone Duo"): the five tabs live
// in a real UITabBarController so the SYSTEM places the bar —
// bottom on iPhone, top on iPad, side on iPhone Duo. A hand-built
// standalone UITabBar is not recognised by that machinery, which
// is why the old custom Duo sidebar / iPad top bar existed; both
// are deleted. MapViewController stays the window root (splash,
// What's New, privacy gate, pickers and every web-bridge overlay
// keep living on its view, above the tab controller) and embeds
// this controller full-bleed underneath them.
final class RootTabBarController: UITabBarController {
    var containers: [TabPageContainerViewController] = []
}

// One tab's page host: a plain container the shell embeds the
// tab's real content into (a native hosting controller, or the
// WKWebView for the map tab). Wrapped in a UINavigationController
// per tab (bar hidden — pages carry their own chrome) so the tab
// participates in the system container hierarchy the Duo bar
// adaptation keys off.
final class TabPageContainerViewController: UIViewController {
    private(set) var embedded: UIViewController?
    func embed(_ vc: UIViewController) {
        if embedded === vc { return }
        if let old = embedded {
            old.willMove(toParent: nil)
            old.view.removeFromSuperview()
            old.removeFromParent()
        }
        embedded = vc
        vc.view.translatesAutoresizingMaskIntoConstraints = false
        addChild(vc)
        view.addSubview(vc.view)
        NSLayoutConstraint.activate([
            vc.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            vc.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            vc.view.topAnchor.constraint(equalTo: view.topAnchor),
            vc.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        vc.didMove(toParent: self)
    }
}

extension UIView {
    // 26B04 (user 2026-12-15 Duo screenshot): unfolded Duo
    // safe area reserves ~250pt on the right while the
    // floating sidebar capsule only needs ~90pt, leaving
    // content squeezed into the left ~350pt (English
    // labels truncated/wrapped). On wide windows with an
    // oversized right inset, reserve only the capsule
    // strip so content fills the width; otherwise follow
    // the safe area exactly (iPhone/iPad unchanged).
    var duoContentTrailingInset: CGFloat {
        // Floating sidebar (user 2026-12-17 「侧栏悬浮」
        // re-fix): the page BACKGROUND runs full-bleed
        // under the capsule (no white strip), but tappable
        // CONTENT keeps clear of it — reserve the 88pt
        // capsule strip (84pt per user 2026-12-18 design:
        // left safe 20pt / right reserve 84pt) whenever
        // the system reserves an
        // oversized right area for the Duo sidebar. No
        // width gate: folded Duo is only ~466pt wide and
        // the old >520 gate left it with the white strip.
        duoReservedRight > 60
            ? duoSidebarReserve : safeAreaInsets.right
    }
    /// Sidebar reserve from the system occlusion region
    /// (iOS 27.1 ReservedRegion: camera/status column at
    /// the right edge, 84pt wide unfolded landscape),
    /// capped at the 84pt design reserve so a wider
    /// portrait occlusion zone cannot squeeze content;
    /// 84pt fallback before 27.1 / no region reported.
    var duoSidebarReserve: CGFloat {
        if #available(iOS 27.1, *) {
            let winW = window?.bounds.width ?? bounds.width
            for region in reservedRegions(
                kind: .occlusion,
                options: [.includeInactive]) {
                let f = convert(region.frame, to: window)
                if f.maxX >= winW - 1, f.width > 0 {
                    return min(84, max(60,
                        winW - f.minX
                            + region.margins.left))
                }
            }
        }
        return 84
    }
    /// Active hinge division frame in window coords
    /// (iOS 27.1), nil flat / pre-27.1. Layout that must
    /// not straddle the crease keys off this instead of
    /// a fixed 40pt centre guess.
    var duoHingeFrame: CGRect? {
        guard #available(iOS 27.1, *) else { return nil }
        return reservedRegions(kind: .division)
            .first { $0.isActive }
            .map { convert($0.frame, to: window) }
    }
    /// Total right reservation the system makes for the
    /// Duo sidebar: host-frame gap to the window edge
    /// plus the right safe-area inset.
    var duoReservedRight: CGFloat {
        guard let win = window else { return safeAreaInsets.right }
        let frameInWindow = convert(bounds, to: win)
        return (win.bounds.width - frameInWindow.maxX)
            + safeAreaInsets.right
    }
    // 2026-12-16 (user Duo English screenshot: content still
    // ~60% wide, placeholders/buttons truncated — B04 inset
    // did not take effect). Root cause: the system tab
    // controller narrows the host view's FRAME itself for
    // the Duo sidebar, so bounds.width is already the
    // squeezed width and safeAreaInsets.right is small;
    // anchoring inside that frame can never widen content.
    // Compute against the WINDOW instead: on a wide window
    // where the total right reservation (frame gap to the
    // window edge + right safe area) exceeds the sidebar
    // capsule strip, place content's trailing edge 88pt
    // from the window edge — the constant may be positive
    // (extending past the narrowed host frame). Folded
    // phone (window <= 520) and iPad (no oversized right
    // reservation) keep the plain safe-area behaviour.
    var duoTrailingConstant: CGFloat {
        guard let win = window else {
            return -safeAreaInsets.right
        }
        let frameInWindow = convert(bounds, to: win)
        let gapRight = win.bounds.width - frameInWindow.maxX
        let reserved = gapRight + safeAreaInsets.right
        guard reserved > 60 else { return -safeAreaInsets.right }
        // Floating sidebar: extend the hosted page frame
        // to the window edge so its background fills under
        // the capsule (no white strip, folded included);
        // duoExcessRightInset keeps content 88pt clear.
        return gapRight
    }
    // Excess right safe area to cancel on child hosting
    // controllers (negative additionalSafeAreaInsets), or
    // SwiftUI would re-apply the oversized inset inside
    // the widened frame and stay squeezed.
    //
    // 2026-12-17 re-fix (user: Duo English still truncated):
    // this used duoContentTrailingInset, which gates on
    // bounds.width > 520 — but the tab controller narrows
    // the host frame itself to ~350pt, so the gate failed,
    // excess came out 0, and SwiftUI re-applied the full
    // sidebar safe-area inset inside the widened hosting
    // frame. Compute from the WINDOW, exactly like
    // duoTrailingConstant: total right reservation
    // (frame gap + safe area) minus the 88pt capsule strip
    // is the inset SwiftUI sees inside the widened frame
    // and must be cancelled. Folded phone / iPad (no
    // oversized reservation) keep 0.
    var duoExcessRightInset: CGFloat {
        let reserved = duoReservedRight
        guard reserved > 60 else { return 0 }
        // Floating sidebar: cancel all but the 88pt
        // capsule strip, so SwiftUI content yields to the
        // sidebar instead of running underneath it, while
        // the page background still fills to the edge.
        return max(0, reserved - duoSidebarReserve)
    }
    // 2026-12-17 (user Duo centering note): on an unfolded
    // Duo the right strip (sidebar / time / status) narrows
    // the page, so auto-centring lands left of the screen's
    // true centre axis. Centred popups / cards / titles add
    // this offset to their centerX constant to sit on the
    // screen axis; their trailing >= margin constraints
    // still keep them clear of the time/status strip.
    // Full-window overlays already centre on the screen
    // (offset ~0); folded phone / iPad return 0.
    var duoScreenCenterOffset: CGFloat {
        // B27 floating sidebar: pages run full width under
        // the capsule, so the page centre IS the screen
        // centre — no offset on any device.
        0
    }
}

// SDK 26+ Apple corners: UICornerConfiguration gives the system corner
// curve and is the supported way to round glass effect views on
// iOS 26+; older systems fall back to a continuous layer corner.
extension UIView {
    func applyAppleCorner(radius: CGFloat) {
        if #available(iOS 26.0, *) {
            cornerConfiguration = .corners(radius: .fixed(radius))
            // 26H08: cornerConfiguration alone does not clip
            // subviews (preview photo corners poked out of the
            // card). Mirror the radius on the layer so
            // clipsToBounds/masksToBounds cut with the same
            // curve; the system corner still wins for the
            // view's own rendering.
            layer.cornerRadius = radius
            layer.cornerCurve = .continuous
        } else {
            layer.cornerRadius = radius
            layer.cornerCurve = .continuous
        }
    }
}

class MapViewController: UIViewController, WKNavigationDelegate, UITabBarControllerDelegate, WKScriptMessageHandler, UITextFieldDelegate, CLLocationManagerDelegate {
    var webView: WKWebView!
    var backButton: UIButton!
    // Native sub-view back button (user 2026-11-18: all sub-view back
    // buttons must be native Apple UI SDK 27.2, not the web's CSS circle
    // with a "‹" glyph): a 34pt circular glass button with an SF Symbol
    // chevron.backward, shown only while a Settings sub-view or a
    // timetable line detail is open (web posts "subView" {open: Bool}).
    // Distinct from backButton above, which is the web-history
    // button driven by webView.canGoBack (also a native glass
    // circle at the same top-left spot since 26A17).
    var subViewBackButton: UIButton!
    // 26H04: 客流数据 page refresh button — a 40pt glass circle with
    // an arrow.clockwise symbol at the strip's trailing edge, shown
    // only while the flow page is open (web flags it via the
    // "subView" message's `flow` key; spinner state rides the
    // "flowRefreshState" bridge). Visibility/alpha/drag-offset ride
    // the same setSubChromeVisible / setSubDragOffset paths as the
    // back button.
    var flowRefreshButton: UIButton!
    var subFlowRefreshVisible = false
    // Left-edge swipe-back recognizer (26D104): lives on the root view,
    // enabled only while a sub-view is open (mirrors the back button's
    // visibility via setSubViewBackButtonVisible / setSubChromeVisible),
    // and performs the exact back-button action (subViewBackTapped).
    var subViewEdgePan: UIScreenEdgePanGestureRecognizer?
    var subBackLeadingConstraint: NSLayoutConstraint?
    var cityPillLeadingConstraint: NSLayoutConstraint?
    // Duo button-placement spec (user 2026-12-19): tool
    // buttons live in the right 84pt reserve column below
    // the status stack, 44pt round, centred in the column
    // (trailing 20pt from the window edge); content keeps
    // 20pt on the left. Non-Duo keeps every existing spot.
    // Constraint sets below toggle in syncDuoSubChromeLayout
    // (web sub-view chrome) and syncMapToolsLayout (map
    // stack: city / ellipsis / exit-or-trip-cancel).
    var duoChromeIsDuo: Bool? = nil
    var backButtonLeadingConstraint: NSLayoutConstraint?
    var backButtonDuoTrailingConstraint: NSLayoutConstraint?
    var backButtonWidthConstraint: NSLayoutConstraint?
    var backButtonHeightConstraint: NSLayoutConstraint?
    var subBackDuoTrailingConstraint: NSLayoutConstraint?
    var subBackWidthConstraint: NSLayoutConstraint?
    var subBackHeightConstraint: NSLayoutConstraint?
    var flowRefreshDuoTrailingConstraint: NSLayoutConstraint?
    var flowRefreshTopConstraint: NSLayoutConstraint?
    var flowRefreshDuoTopConstraint: NSLayoutConstraint?
    var flowRefreshWidthConstraint: NSLayoutConstraint?
    var flowRefreshHeightConstraint: NSLayoutConstraint?
    var subHeaderTrailingConstraint: NSLayoutConstraint?
    var subHeaderTitleCenterXConstraint: NSLayoutConstraint?
    var subHeaderTitleCenterYConstraint: NSLayoutConstraint?
    var subHeaderTitleDuoCenterYConstraint: NSLayoutConstraint?
    var subHeaderTitleLeadingConstraint: NSLayoutConstraint?
    var subHeaderTitleTrailingConstraint: NSLayoutConstraint?
    var cityPillDuoTrailingConstraint: NSLayoutConstraint?
    var cityPillHeightConstraint: NSLayoutConstraint?
    var cityPillWidthConstraint: NSLayoutConstraint?
    var cityPillLongPress: UILongPressGestureRecognizer?
    var cityNameHintView: UIView?
    var cityNameHintLabel: UILabel?
    var mapExitLeadingConstraint: NSLayoutConstraint?
    var mapExitDuoTrailingConstraint: NSLayoutConstraint?
    var mapExitWidthConstraint: NSLayoutConstraint?
    var mapExitHeightConstraint: NSLayoutConstraint?
    var tripCancelLeadingConstraint: NSLayoutConstraint?
    var tripCancelTopConstraint: NSLayoutConstraint?
    var tripCancelDuoCenterXConstraint: NSLayoutConstraint?
    var tripCancelDuoTopConstraint: NSLayoutConstraint?
    var tripCancelHeightConstraint: NSLayoutConstraint?
    var subBackTopConstraint: NSLayoutConstraint?
    var subHeaderGlass: UIVisualEffectView!
    var subDragSolid = false // 26G142: strip glass swapped to solid while a swipe-back drag translates it (see setSubDragOffset).
    var subHeaderSep: UIView!
    var subHeaderEffect: UIVisualEffect?
    var subHeaderTitle: UILabel!
    var subHeaderHeightConstraint: NSLayoutConstraint?
    // iPad only (2026-11-22 fix): an opaque cover over the top chrome
    // zone while a sub-view is open, spanning the view's top edge down
    // to the sub-header strip's bottom edge. On iPad the tab bar is a
    // narrow floating pill and the strip starts BELOW it, so the zone
    // beside/above the strip had no cover at all — sub-page content
    // scrolled (or opened, via the sheet's inherited scroll offset) up
    // into it and ghosted bare around the pill. The cover sits above
    // the web view but below the tab bar, the strip and the back
    // button, coloured with rootBackgroundColor() — the exact
    // background of the page underneath — so it reads as the page's
    // own top edge. Nil on iPhone (its strip spans the full width
    // from y=0, so no cover is needed and nothing changes there).
    var subTopCover: UIView?
    // Sub-view header state (user 2026-11-20, latest instruction
    // 22:53: "安全区的按钮参考第二张效果 上移一下" — the reference is
    // the iOS Settings Accessibility page): while ANY sub-view is open
    // the glass strip + centred title fill the safe-area header and
    // the 40pt back button docks inside it at the standard navigation
    // position, at rest AND scrolled alike. This replaces the earlier
    // same-day design (button floating alone at rest over the web's
    // big title, strip only after scrolling) — the timetable detail
    // keeps its title in the web's own .tt-title row, so its strip
    // carries no centred title, but its button docks the same way.
    var subScrolled = false
    // True while the sub-view chrome (glass strip + back button) is
    // fading out after a close; a re-open during the fade cancels it.
    var subChromeClosing = false
    // 26G140: generation counter for the chrome fade-out watchdog
    // (see setSubChromeVisible) — bumped on every show/hide call so
    // a stale watchdog can never cut a newer fade short.
    var subChromeHideGen = 0
    // 26H05: while a sub-page slide transition runs, native
    // switches stay hidden (their reported frames are layout
    // positions, so mid-slide they would float at the settled
    // spot over the still-moving page — user screenshots
    // 2026-11-29). Frame reports after this instant re-show them.
    var subTransitionUntil: Date = .distantPast
    // 26H05: Liquid Glass opacity settings (user 2026-11-29,
    // 外观 → Liquid Glass module, four sliders 总/底栏/通用/
    // 线路查询）. Values are OPACITY 0...1 per scope; 0 keeps
    // the system glass untouched. 线路查询 defaults to 0.4 so
    // the map tap card reads over the map (user: 过于透明）.
    // Persisted in UserDefaults; the web mirrors them in
    // localStorage and syncs over the "glassSettings" bridge.
    var glassTab: Double = UserDefaults.standard.object(forKey: "metro-glass-tab") as? Double ?? 0
    var glassGeneral: Double = UserDefaults.standard.object(forKey: "metro-glass-general") as? Double ?? 0
    var glassQuery: Double = UserDefaults.standard.object(forKey: "metro-glass-query") as? Double ?? 0.4
    var tabAppearance: UITabBarAppearance?
    // Registered glass effect views per scope, rebuilt with a
    // tinted effect whenever a slider moves (see
    // applyGlassSettings). All call sites are persistent UI.
    var generalGlassViews: [UIVisualEffectView] = []
    var queryGlassViews: [UIVisualEffectView] = []
    var subDockTitle: String?
    // True while a structurally static sub-view is open (About, 通用
    // and the web fallbacks for 外观/语言 — pages whose content fits
    // the screen and cannot scroll). On those pages the glass strip
    // stays fully hidden and the back button floats alone (26C102);
    // a real scroll post graduates the page back to the frosted
    // strip. Set from the web's subView open post ({static: true}).
    var subViewStatic = false
    var subTimetableMode = false
    var subFrameCenter: (x: CGFloat, y: CGFloat)?
    // Native Appearance picker (user 2026-11-19, 外观 → Apple UI SDK 27.2):
    // a full-screen native view (two Light/Dark preview cards + 自动 switch),
    // opened by the web's "openAppearance" post. Nil while closed.
    var appearanceView: AppearanceView?
    // Native Language picker (user 2026-11-19, 语言 → Apple UI SDK 27.2):
    // a full-screen native grouped list, opened by the web's
    // "openLanguage" post. Nil while closed.
    var languageView: LanguageView?
    // Native Settings page (26H08 sync): the 设置 tab is SwiftUI now
    // (SettingsHosting.swift). Nil while closed.
    var settingsStore: SettingsStore?
    var settingsHosting: SettingsHostingController?
    var settingsActive = false
    // One-shot Settings sub-page to open on the next present
    // (map-tab not-downloaded prompt's 去设置 button seeds .city
    // so the user lands on 切换城市， where the download buttons
    // live). Consumed + cleared by presentNativeSettings().
    var pendingSettingsRoute: SettingsRoute?
    // Native Transfer page (26H08 full Swift port): the 换乘 tab is
    // SwiftUI now (TransferHosting.swift). The store outlives the
    // hosting controller so the detail page + trip survive tab
    // switches (map-jump return). Nil while never presented.
    var transferStore: TransferStore?
    var transferHosting: TransferHostingController?
    var transferActive = false
    // Native Timetable page (时刻表 tab -> SwiftUI, TimetableHosting.swift).
    // Nil while never presented.
    var timetableStore: TimetableStore?
    var timetableHosting: TimetableHostingController?
    var timetableActive = false
    // Native Search page (搜索 tab -> SwiftUI, StationsSearchHosting.swift).
    // Nil while never presented.
    var stationsSearchStore: StationsSearchStore?
    var stationsSearchHosting: StationsSearchHostingController?
    var stationsSearchActive = false
    // 车站通长 diagram store: embedded in the Search page's
    // line-stations view since 2026-12-03 (no own tab or
    // hosting controller any more). Nil while the Search
    // page was never presented.
    var lineDiagramStore: LineDiagramStore?
    // Native Notes page （备忘录 tab -> SwiftUI saved trip
    // chains, NotesHosting.swift / NotesView.swift). Nil
    // while never presented.
    var notesStore: NotesStore?
    var notesHosting: NotesHostingController?
    var notesActive = false
    // Native real map page (SwiftUI MapKit, RealMapHosting.swift).
    // Since 2026-12-01 it is the 地图 view mode of the 线路图 tab
    // (picked from the map tab's top-left menu), not its own tab.
    // Nil while never presented.
    var realMapStore: RealMapStore?
    var realMapHosting: RealMapHostingController?
    var realMapActive = false
    // 地图 mode of the map tab, persisted across launches.
    var mapGeoMode = UserDefaults.standard.bool(forKey: "metro-map-geo")
    // 建设地图 sub-mode of 地图 (2026-12-12, user): MapKit
    // basemap + 22号线/京雄快线 overlay, Beijing only, entry
    // hidden while the 建设图检索 switch is off.
    var mapPlanGeoMode = UserDefaults.standard.bool(forKey: "metro-map-plangeo")
    var tabBar: UITabBar!
    // B27: long-press tab-name labels beside the floating
    // Duo sidebar (icons only at rest); nil while hidden.
    var tabNameLabelsView: UIVisualEffectView?
    // System containers (26A18): the embedded UITabBarController
    // and the map tab's container (holds the WKWebView + the
    // real-map overlay). `tabBar` above points at the SYSTEM bar
    // (rootTabBarController.tabBar) once setupRootTabBarController
    // runs in viewDidLoad.
    var rootTabBarController: RootTabBarController?
    var mapTabContainer: TabPageContainerViewController?
    // Bottom edge / maxY of the system bar (anchors that sat
    // below the old iPad top capsule follow the system bar's
    // geometry; on iPhone the bar is at the bottom and the
    // iPad-only callers never read these).
    var padBarBottomAnchor: NSLayoutYAxisAnchor { tabBar.bottomAnchor }
    var padBarMaxY: CGFloat {
        guard tabBar != nil, !tabBar.isHidden else { return view.safeAreaInsets.top }
        let f = tabBar.convert(tabBar.bounds, to: view)
        return f.minY < 100 ? f.maxY : view.safeAreaInsets.top
    }
    // Retired with the custom iPad top bar (26A18): the system
    // bar's strip arrives through the safe area now. Kept at 0
    // so the never-presented Timetable host still compiles.
    var padTopBarClearance: CGFloat { 0 }
    // Last bottom-clearance value reported to the web (26E115,
    // reportBarFrame): the distance from the screen's bottom edge
    // to the system tab bar's top edge, in points. -1 = nothing
    // reported yet. (The 26E113 hand-drawn iPhone bar is retired;
    // its class survives at the end of this file but is never
    // instantiated or shown.)
    var lastBarClearance: CGFloat = -1
    var cityPill: UIButton!
    // 26F132: exit button for the route-detail → map jump mode
    // (user 2026-11-27 "左上角加一个退出按钮 Apple UI SDK 27.2"):
    // shown only while the map was opened from a route-detail
    // segment tap; tapping it returns to the detail page.
    var mapExitButton: UIButton!
    var mapJumpMode = false
    /// Station-detail 「在地图上查看」 jump (rebuilt
    /// 2026-12-13): non-nil while the 线网地图 tab's 地图
    /// (MapKit/高德） mode is showing that station centred
    /// with pin + card, entered from the station detail.
    /// The top-left X shows for it (same button as the
    /// route-detail jump) and returns to the detail page;
    /// the tab bar hides while it is up.
    var stationMapJumpName: String?
    // 26A18: cancel-trip button (user 2026-12-05 "左上角加一个
    // 取消行程按钮…按钮大小和右边保持一致", title just 「取消」):
    // floating glass capsule under the city pill, shown only while
    // a trip runs on the line-map tab; ends the trip.
    var tripCancelButton: UIButton!
    // Map tools pill (top-right, build 74): a single Liquid Glass capsule
    // holding the my-location arrow + station search, matching the Apple
    // UI reference the user sent. The two icon buttons live inside it.
    var mapToolsPill: UIView!
    /// iOS 26 native glass container merging the three tool
    /// buttons into one toolbar-style capsule (user
    /// 2026-12-13 「改原生」); nil below iOS 26, where the
    /// solid capsule + dividers stay.
    var mapToolsGlassContainer: UIVisualEffectView?
    var mapToolsDividers: [UIView] = []
    // B85 (user 2026-12-18 「只有iPhone duo改」): vertical
    // side capsule ONLY on iPhone Duo; regular iPhone/iPad
    // keep the top-right horizontal capsule. Two constraint
    // sets, toggled by DuoLayout.isDuoWindow in layout.
    var mapToolsVerticalConstraints: [NSLayoutConstraint] = []
    var mapToolsHorizontalConstraints: [NSLayoutConstraint] = []
    var mapToolsIsVertical: Bool? = nil
    var locateButton: UIButton!
    var resetZoomButton: UIButton!
    var searchPill: UIButton!
    // Duo only (user 2026-12-18): the three map tools fold
    // into ONE ellipsis button below the right status bar,
    // opening a system menu (定位/复位/搜索); non-Duo keeps
    // the three-button capsule. Toggled in syncMapToolsLayout.
    var mapToolsMoreButton: UIButton!
    // B23 (user 2026-12-17 「去掉」): no download button in
    // the map tools capsule; saving a map as a PNG file
    // stays in Settings → 通用 → 规划图.
    // Native Liquid Glass route-sort tabs (build 33): a UISegmentedControl
    // (Liquid Glass on iOS 26+) overlaid on the web panel's tab row.
    var sortTabs: UISegmentedControl!
    let sortTabKeys = ["rec", "early", "fewest", "cheap"]
    // Native Apple UI Liquid Glass dark-mode picker (build 44, 3 glass
    // buttons since build 52): 3 separate glass buttons
    // (跟随系统/浅色/深色) overlaid on the settings panel's
    // .more-theme-seg row, same pattern as sortTabs.
    var themeButtons: [UIButton] = []
    let themeSegKeys = ["system", "light", "dark"]
    // Native UISwitch for the Siri page's 附近车站智能显示 row
    // (26C101, user: the toggle must be Apple UI, not the web CSS
    // switch): frame-positioned over the web's slot element from the
    // "switchFrame" reports, same overlay pattern as the theme
    // buttons. nearbySmartApplying guards the programmatic state sync
    // so it can never be mistaken for a user toggle.
    var nearbySmartSwitch: UISwitch!
    var cellularSwitch: UISwitch!
    var wifiSwitch: UISwitch!
    // 26F130 (fold-in 8): native UISearchTextFields overlaid on the
    // 搜索 / 时刻表 web search pills ("searchFieldFrame" reports,
    // same overlay pattern as the switches). Text edits go back to
    // the web through window.__nativeSearchText; the web keeps all
    // filtering state. 26F131 D (user 2026-11-26 "点进时刻表也不
    // 需要弹出键盘"): no focus requests anymore — the keyboard
    // appears only when the user taps the field itself, never on
    // tab entry.
    var stationsSearchField: UISearchTextField!
    var timetableSearchField: UISearchTextField!
    // 26F132: 车型检索 sub-page search field (same bridge as the tabs).
    var trainsSearchField: UISearchTextField!
    // 26H03: the transfer suggestion panel's search field (user
    // 2026-11-28: the hint box below the card -> native Apple UI).
    // Same searchFieldFrame bridge, id 'transferSuggest'; visible
    // exactly while the web panel is open (the web reports a zero
    // frame otherwise). Unlike the tab fields it DOES take focus
    // when the panel opens from a card-field tap (the typing
    // surface moves into the panel); edits go back through
    // __nativeSearchText -> setNativeQuery, the card fields' path.
    var suggestSearchField: UISearchTextField!
    // 26H06: the 预留检索 sub-page search field (same bridge,
    // id 'reserved'; user 2026-11-29 改成 Apple UI SDK 27.2).
    var reservedSearchField: UISearchTextField!
    // 2026-12-13 (user: 搜索框有时候不是液态玻璃): glass
    // backing under each overlay search field. The fields
    // themselves are transparent now; the capsule glass
    // (GlassBackgroundView, untinted system .regular) over
    // a tertiarySystemFill backing behind them is the
    // visible material — system search-field grey with a
    // glass rim, readable on solid page backgrounds.
    var searchFieldGlass: [UISearchTextField: GlassBackgroundView] = [:]
    // In-app notice (user 2026-12-19 运营信息更新这类通知):
    // centred single-layer liquid-glass card, not a top
    // capsule. iOS 26 UIGlassEffect .regular (one layer, no
    // backing/border/shadow); glass off / below 26 falls
    // back to system thick material. Fades out on its own.
    func showToast(_ text: String) {
        let card: UIVisualEffectView
        let label: UILabel
        if let existing = toastPill, let existingLabel = toastLabel {
            card = existing
            label = existingLabel
            card.effect = mapCardGlassEffect()
        } else {
            card = UIVisualEffectView(effect: mapCardGlassEffect())
            card.layer.cornerRadius = 20
            card.layer.cornerCurve = .continuous
            card.clipsToBounds = true
            card.isUserInteractionEnabled = false
            label = UILabel()
            label.font = .systemFont(ofSize: 15, weight: .semibold)
            label.textAlignment = .center
            label.numberOfLines = 0
            label.textColor = .label
            card.contentView.addSubview(label)
            view.addSubview(card)
            toastPill = card
            toastLabel = label
        }
        label.text = text
        let maxW = min(view.bounds.width - 64, 340)
        let fit = label.sizeThatFits(
            CGSize(width: maxW - 40, height: .greatestFiniteMagnitude))
        let w = min(maxW, fit.width + 40)
        let h = fit.height + 32
        card.frame = CGRect(x: (view.bounds.width - w) / 2,
                            y: (view.bounds.height - h) / 2,
                            width: w, height: h)
        label.frame = CGRect(x: 20, y: 16,
                             width: w - 40, height: fit.height)
        card.alpha = 0
        card.isHidden = false
        view.bringSubviewToFront(card)
        UIView.animate(withDuration: 0.22) { card.alpha = 1 }
        toastTimer?.invalidate()
        toastTimer = Timer.scheduledTimer(withTimeInterval: 2.2, repeats: false) { [weak self] _ in
            guard let self = self, let p = self.toastPill else { return }
            UIView.animate(withDuration: 0.3, animations: { p.alpha = 0 }, completion: { _ in p.isHidden = true })
        }
    }

    // Pin overlay search fields + their glass backings to the
    // APP theme (same stale-trait issue as the hand-built
    // chrome in refreshSolidChrome) and re-resolve the
    // backing fill for the pinned appearance.
    func refreshSearchFieldGlassChrome() {
        let style: UIUserInterfaceStyle = effectiveDarkResolved() ? .dark : .light
        for (f, glass) in searchFieldGlass {
            f.overrideUserInterfaceStyle = style
            glass.overrideUserInterfaceStyle = style
            // tertiarySystemFill backing under the glass —
            // the system search field's own fill. The old
            // white (secondarySystemGroupedBackground)
            // backing was invisible on white pages, leaving
            // only an outline (2026-12-13 真机「没改」).
            // 系统原生一层（2026-12-17 玻璃审计）：玻璃下
            // 不再垫 tertiarySystemFill。
            glass.backgroundColor = .clear
        }
    }

    func makeSearchField() -> UISearchTextField {
        let f = UISearchTextField()
        // Transparent: the glass backing behind is the
        // material (see searchFieldGlass). Without this the
        // system grey fill covers the glass completely.
        f.backgroundColor = .clear
        f.borderStyle = .none
        f.delegate = self
        f.returnKeyType = .search
        f.autocorrectionType = .no
        f.autocapitalizationType = .none
        f.spellCheckingType = .no
        f.translatesAutoresizingMaskIntoConstraints = true
        f.isHidden = true
        f.addTarget(self, action: #selector(searchFieldChanged(_:)), for: .editingChanged)
        return f
    }

    func placeSearchField(frame dict: [String: Any]) {
        guard let id = dict["id"] as? String else { return }
        let field: UISearchTextField?
        switch id {
        case "stations": field = stationsSearchField
        case "trains": field = trainsSearchField
        case "transferSuggest": field = suggestSearchField
        case "reserved": field = reservedSearchField
        default: field = timetableSearchField
        }
        guard let f = field else { return }
        // Native Timetable / Search pages own their search fields
        // now: the web panels' native fields must never float over
        // them (the web can still post frames on web-initiated
        // setTab('stations'/'timetable') entries).
        if (id == "stations" && stationsSearchActive) || (id == "timetable" && timetableActive) {
            if f.isFirstResponder { f.resignFirstResponder() }
            f.isHidden = true
            searchFieldGlass[f]?.isHidden = true
            return
        }
        // 26F131 D: placement only — never becomeFirstResponder
        // here (no keyboard pop on tab entry; tapping the field
        // itself still focuses it natively). 26H03 exception:
        // 'transferSuggest' takes focus on its hidden->shown
        // transition when a card field already holds the keyboard
        // (see below) — the keyboard is already up, so nothing
        // pops; the typing surface just moves into the panel.
        let x = ((dict["x"] as? Double) ?? 0) + webOffset.x
        let y = ((dict["y"] as? Double) ?? 0) + webOffset.y
        let w = (dict["width"] as? Double) ?? 0
        let h = (dict["height"] as? Double) ?? 0
        if w > 0 && h > 0 && !splashShowing && !whatsNewShowing && !PrivacyGate.shared.isShowing {
            f.frame = CGRect(x: CGFloat(x), y: CGFloat(y), width: CGFloat(w), height: CGFloat(h))
            if let glass = searchFieldGlass[f] {
                glass.frame = f.frame
                glass.isHidden = false
                view.insertSubview(glass, belowSubview: f)
            }
            if let ph = dict["placeholder"] as? String, f.placeholder != ph { f.placeholder = ph }
            // Sync web-driven text changes (clear button, history
            // pick, city switch) without clobbering live typing.
            if let text = dict["text"] as? String, !f.isFirstResponder, f.text != text { f.text = text }
            // 26G142: front only on the hidden->shown transition
            // (per-frame hierarchy churn during drags — see
            // placeProfile).
            if f.isHidden {
                f.isHidden = false
                view.bringSubviewToFront(f)
                // 26H03: the suggestion panel just opened — if a
                // card field holds the keyboard (the user tapped
                // 出发/到达）, move the typing surface into the
                // panel's search field, exactly where the web
                // hint box used to sit. Never pops the keyboard
                // on its own: with no card field first responder
                // (panel opened programmatically) focus stays put.
                if id == "transferSuggest",
                   (fromField?.isFirstResponder == true) || (toField?.isFirstResponder == true) {
                    f.becomeFirstResponder()
                }
            }
        } else {
            if f.isFirstResponder { f.resignFirstResponder() }
            f.isHidden = true
            searchFieldGlass[f]?.isHidden = true
        }
    }

    @objc func searchFieldChanged(_ tf: UITextField) {
        let id: String
        if let sf = stationsSearchField, tf === sf { id = "stations" }
        else if let trf = trainsSearchField, tf === trf { id = "trains" }
        else if let ttf = timetableSearchField, tf === ttf { id = "timetable" }
        else if let sgf = suggestSearchField, tf === sgf { id = "transferSuggest" }
        else if let rvf = reservedSearchField, tf === rvf { id = "reserved" }
        else { return }
        let esc = (tf.text ?? "").replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "'", with: "\\'")
        webView?.evaluateJavaScript("window.__nativeSearchText && window.__nativeSearchText('\(id)', '\(esc)')", completionHandler: nil)
    }

    func setupCellularSwitch() {
        let sw = NoScrollSwitch()
        sw.scrollViewToFreeze = webView?.scrollView
        cellularSwitch = sw
        cellularSwitch.onTintColor = .systemGreen
        cellularSwitch.translatesAutoresizingMaskIntoConstraints = true
        cellularSwitch.isHidden = true
        cellularSwitch.addTarget(self, action: #selector(cellularSwitchChanged(_:)), for: .valueChanged)
        view.addSubview(cellularSwitch)
    }

    @objc func cellularSwitchChanged(_ sender: UISwitch) {
        guard !cellularApplying else { return }
        webView.evaluateJavaScript("window.__setAllowCellular && window.__setAllowCellular(\(sender.isOn))", completionHandler: nil)
    }

    func hideCellularSwitch() {
        cellularSwitch?.isHidden = true
        webView?.scrollView.isScrollEnabled = true // same unfreeze as hideNearbySmartSwitch.
    }

    func setupWifiSwitch() {
        let sw = NoScrollSwitch()
        sw.scrollViewToFreeze = webView?.scrollView
        wifiSwitch = sw
        wifiSwitch.onTintColor = .systemGreen
        wifiSwitch.translatesAutoresizingMaskIntoConstraints = true
        wifiSwitch.isHidden = true
        wifiSwitch.addTarget(self, action: #selector(wifiSwitchChanged(_:)), for: .valueChanged)
        view.addSubview(wifiSwitch)
    }

    @objc func wifiSwitchChanged(_ sender: UISwitch) {
        guard !wifiApplying else { return }
        webView.evaluateJavaScript("window.__setAllowWifi && window.__setAllowWifi(\(sender.isOn))", completionHandler: nil)
    }

    func hideWifiSwitch() {
        wifiSwitch?.isHidden = true
        webView?.scrollView.isScrollEnabled = true
    }

    // Place the switch over the web slot's reported frame: trailing
    // aligned inside the slot, vertically centred. A zero-size rect
    // (Siri page not visible) hides it. The posted value is applied
    // WITHOUT firing the change handler.
    func placeSwitch(frame dict: [String: Any]) {
        // 26F129 C: two switches share the bridge (智能显示 in
        // the location sub-page, 蜂窝数据 in 通用）.
        switch dict["id"] as? String {
        case "nearbySmart": placeOneSwitch(nearbySmartSwitch, frame: dict, applying: &nearbySmartApplying)
        case "cellular": placeOneSwitch(cellularSwitch, frame: dict, applying: &cellularApplying)
        case "wifi": placeOneSwitch(wifiSwitch, frame: dict, applying: &wifiApplying)
        default: break
        }
    }

    func placeOneSwitch(_ sw: UISwitch?, frame dict: [String: Any], applying: inout Bool) {
        guard let sw = sw else { return }
        let x = ((dict["x"] as? Double) ?? 0) + webOffset.x
        let y = ((dict["y"] as? Double) ?? 0) + webOffset.y
        let w = (dict["width"] as? Double) ?? 0
        let h = (dict["height"] as? Double) ?? 0
        // 26G137 (user 2026-11-28: a stray green switch floated
        // over the Language page): the native language/appearance
        // pickers are full-screen views above the web view; a
        // switchFrame post landing while one is up must never
        // re-show (and re-front) a switch over it — the web
        // sub-page that owns the switch is covered, so its slot
        // frame is meaningless until the picker dismisses.
        if w > 0 && h > 0 && currentTab == "more" && !splashShowing && !whatsNewShowing && !PrivacyGate.shared.isShowing && languageView == nil && appearanceView == nil && Date() >= subTransitionUntil {
            let size = sw.intrinsicContentSize
            var fx = CGFloat(x) + CGFloat(w) - size.width
            // 26E121 C (native backstop): a switch must never render
            // off the right edge. The web re-reports the slot once
            // the sub-view's slide-in transition settles (the stale
            // mid-transition rect is what pushed this switch ~12pt
            // too far right in the user's screenshot), but if any
            // stale rect still lands here, clamp the frame back
            // inside the view with an 8pt margin instead of letting
            // half the switch sit off-screen.
            // 26G134: skipped while the web reports a swipe-back
            // drag in progress (drag flag) — the switch rides with
            // the page and legitimately travels past the edge.
            let maxX = view.bounds.width - 8
            if (dict["drag"] as? Bool) != true && fx + size.width > maxX { fx = max(8, maxX - size.width) }
            sw.frame = CGRect(x: fx,
                              y: CGFloat(y) + (CGFloat(h) - size.height) / 2,
                              width: size.width, height: size.height)
            if let on = dict["on"] as? Bool, on != sw.isOn {
                applying = true
                sw.setOn(on, animated: false)
                applying = false
            }
            // 26G142: front only on the hidden->shown transition
            // (per-frame hierarchy churn during drags — see
            // placeProfile).
            if sw.isHidden { sw.isHidden = false; view.bringSubviewToFront(sw) }
        } else {
            sw.isHidden = true
            webView?.scrollView.isScrollEnabled = true // 26F128 B: same unfreeze as hideNearbySmartSwitch.
        }
    }


    // MARK: - Profile page native Liquid Glass (26E123 ⑤)

    // One native Liquid Glass row for the profile page: a
    // clear-glass plate (the same makeClearGlassEffectView as the
    // transfer card — real UIGlassEffect, no CSS imitation) with a
    // label and, for the redeem row, a trailing chevron mirroring
    // the web row; a clear tap button on top routes the tap back
    // into the web via window.__profileTap, where the exact method
    // the web row runs handles it — behaviour unchanged.
    func makeProfileGlassRow(chevron: Bool, action: Selector) -> (UIView, UILabel) {
        let row = UIView()
        row.layer.cornerRadius = 28
        row.clipsToBounds = true
        row.isHidden = true
        let glass = makeClearGlassEffectView()
        // 26F128: solid row (user "取消玻璃效果") — no glass effect;
        // the row's own background carries the solid colour.
        glass.effect = nil
        row.backgroundColor = profileCardColor() // 26F130 (fold-in 6): white in light mode
        glass.translatesAutoresizingMaskIntoConstraints = false
        glass.isUserInteractionEnabled = false
        row.addSubview(glass)
        let label = UILabel()
        label.font = .systemFont(ofSize: 16)
        label.textColor = .label
        label.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(label)
        var constraints: [NSLayoutConstraint] = [
            glass.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            glass.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            glass.topAnchor.constraint(equalTo: row.topAnchor),
            glass.bottomAnchor.constraint(equalTo: row.bottomAnchor),
            label.centerYAnchor.constraint(equalTo: row.centerYAnchor),
        ]
        if chevron {
            let chev = UIImageView(image: UIImage(systemName: "chevron.right"))
            chev.tintColor = UIColor(red: 199.0 / 255.0, green: 199.0 / 255.0, blue: 204.0 / 255.0, alpha: 1)
            chev.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(chev)
            constraints.append(label.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16))
            constraints.append(chev.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16))
            constraints.append(chev.centerYAnchor.constraint(equalTo: row.centerYAnchor))
            constraints.append(chev.widthAnchor.constraint(equalToConstant: 10))
            constraints.append(chev.heightAnchor.constraint(equalToConstant: 16))
        } else {
            constraints.append(label.centerXAnchor.constraint(equalTo: row.centerXAnchor))
        }
        let tap = UIButton(type: .custom)
        tap.translatesAutoresizingMaskIntoConstraints = false
        tap.addTarget(self, action: action, for: .touchUpInside)
        row.addSubview(tap)
        constraints.append(tap.leadingAnchor.constraint(equalTo: row.leadingAnchor))
        constraints.append(tap.trailingAnchor.constraint(equalTo: row.trailingAnchor))
        constraints.append(tap.topAnchor.constraint(equalTo: row.topAnchor))
        constraints.append(tap.bottomAnchor.constraint(equalTo: row.bottomAnchor))
        NSLayoutConstraint.activate(constraints)
        view.addSubview(row)
        return (row, label)
    }

    func setupProfileControls() {
        // 26E124: the info card is a whole native component — a
        // clear-glass card (same makeClearGlassEffectView as the
        // rows below) with a stack of native rows inside, rebuilt
        // from the profileFrame payload whenever the rows change.
        profileInfoCard = UIView()
        profileInfoCard.layer.cornerRadius = 28
        profileInfoCard.clipsToBounds = true
        profileInfoCard.isHidden = true
        let cardGlass = makeClearGlassEffectView()
        // 26F128: solid card (user "取消玻璃效果") — no glass
        // effect; the card's own background carries the colour.
        cardGlass.effect = nil
        profileInfoCard.backgroundColor = profileCardColor() // 26F130 (fold-in 6): white in light mode
        cardGlass.translatesAutoresizingMaskIntoConstraints = false
        cardGlass.isUserInteractionEnabled = false
        profileInfoCard.addSubview(cardGlass)
        profileInfoStack = UIStackView()
        profileInfoStack.axis = .vertical
        profileInfoStack.alignment = .fill
        profileInfoStack.distribution = .fillEqually
        profileInfoStack.translatesAutoresizingMaskIntoConstraints = false
        profileInfoCard.addSubview(profileInfoStack)
        NSLayoutConstraint.activate([
            cardGlass.leadingAnchor.constraint(equalTo: profileInfoCard.leadingAnchor),
            cardGlass.trailingAnchor.constraint(equalTo: profileInfoCard.trailingAnchor),
            cardGlass.topAnchor.constraint(equalTo: profileInfoCard.topAnchor),
            cardGlass.bottomAnchor.constraint(equalTo: profileInfoCard.bottomAnchor),
            profileInfoStack.leadingAnchor.constraint(equalTo: profileInfoCard.leadingAnchor, constant: 16),
            profileInfoStack.trailingAnchor.constraint(equalTo: profileInfoCard.trailingAnchor, constant: -16),
            profileInfoStack.topAnchor.constraint(equalTo: profileInfoCard.topAnchor, constant: 4),
            profileInfoStack.bottomAnchor.constraint(equalTo: profileInfoCard.bottomAnchor, constant: -4),
        ])
        view.addSubview(profileInfoCard)
        let save = makeProfileGlassRow(chevron: false, action: #selector(profileSaveTapped))
        profileSaveRow = save.0
        profileSaveLabel = save.1
        profileSaveLabel.textColor = .systemBlue
        profileSaveLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        let redeem = makeProfileGlassRow(chevron: true, action: #selector(profileRedeemTapped))
        profileRedeemRow = redeem.0
        profileRedeemLabel = redeem.1
        let logout = makeProfileGlassRow(chevron: false, action: #selector(profileLogoutTapped))
        profileLogoutRow = logout.0
        profileLogoutLabel = logout.1
        profileLogoutLabel.textColor = .systemRed
    }

    @objc func profileSaveTapped() {
        // Commit the nickname field first (same order as the old
        // web input: its value lands in profileNameDraft before
        // saveProfile reads it).
        if let tf = profileNameField, tf.isFirstResponder {
            tf.resignFirstResponder()
        }
        if let tf = profileNameField {
            pushProfileName(tf.text ?? "")
        }
        webView.evaluateJavaScript("window.__profileTap && window.__profileTap('save')", completionHandler: nil)
    }

    @objc func profileCityTapped() {
        webView.evaluateJavaScript("window.__profileTap && window.__profileTap('commonCity')", completionHandler: nil)
    }

    func pushProfileName(_ text: String) {
        webView.evaluateJavaScript("window.__profileName && window.__profileName(\(jsStringLiteral(text)))", completionHandler: nil)
    }

    @objc func profileRedeemTapped() {
        webView.evaluateJavaScript("window.__profileTap && window.__profileTap('redeem')", completionHandler: nil)
    }

    @objc func profileLogoutTapped() {
        webView.evaluateJavaScript("window.__profileTap && window.__profileTap('logout')", completionHandler: nil)
    }

    // Place the profile glass pieces over the web's reported rects
    // (profileFrame posts; same webOffset math as placeSwitch).
    // Zero rects — profile page closed, or no signed-in profile for
    // the redeem / sign-out cards — hide the matching piece.
    func placeProfile(frame dict: [String: Any]) {
        func rectOf(_ key: String) -> CGRect? {
            guard let r = dict[key] as? [String: Any],
                  let w = r["width"] as? Double, let h = r["height"] as? Double, w > 0, h > 0 else { return nil }
            // 26F129 F (native backstop, same idea as placeSwitch's
            // 8pt clamp): a stale mid-transition rect must never
            // push the card/rows off the right edge.
            // 26G134: skipped while the web reports a swipe-back
            // drag (drag flag) — the card/rows ride with the page.
            var fx = ((r["x"] as? Double) ?? 0) + webOffset.x
            let maxX = view.bounds.width - 8
            if (dict["drag"] as? Bool) != true && fx + CGFloat(w) > maxX { fx = max(8, maxX - CGFloat(w)) }
            return CGRect(x: fx,
                          y: ((r["y"] as? Double) ?? 0) + webOffset.y,
                          width: w, height: h)
        }
        let show = currentTab == "more" && !splashShowing && !whatsNewShowing && !PrivacyGate.shared.isShowing
        // 26G142 (drag hitch): this runs on EVERY profileFrame
        // post — during a swipe-back drag, once per display
        // frame. bringSubviewToFront churns the hierarchy
        // (remove + reinsert + layer-tree commit) and was done
        // 5x per post; the z-order only needs establishing
        // when a piece (re)appears — nothing else inserts above
        // the profile pieces while the page is up (the other
        // per-frame handlers only hide their own pieces or set
        // transforms). Front each piece only on its
        // hidden->shown transition, same cheap-path idea as
        // placeCityDownloadButtons (26G135).
        var fronted = false
        if show, let f = rectOf("card") {
            profileInfoCard.frame = f
            if profileInfoCard.isHidden { profileInfoCard.isHidden = false; view.bringSubviewToFront(profileInfoCard); fronted = true }
            if let rows = dict["rows"] as? [[String: Any]] {
                rebuildProfileInfoRows(rows)
            }
        } else {
            profileInfoCard.isHidden = true
        }
        if show, let f = rectOf("save") {
            profileSaveRow.frame = f
            if profileSaveRow.isHidden { profileSaveRow.isHidden = false; view.bringSubviewToFront(profileSaveRow); fronted = true }
            if let t = dict["saveLabel"] as? String, t != profileSaveLabel.text { profileSaveLabel.text = t }
        } else {
            profileSaveRow.isHidden = true
        }
        if show, let f = rectOf("redeem") {
            profileRedeemRow.frame = f
            if profileRedeemRow.isHidden { profileRedeemRow.isHidden = false; view.bringSubviewToFront(profileRedeemRow); fronted = true }
            if let t = dict["redeemLabel"] as? String, t != profileRedeemLabel.text { profileRedeemLabel.text = t }
        } else {
            profileRedeemRow.isHidden = true
        }
        if show, let f = rectOf("logout") {
            profileLogoutRow.frame = f
            if profileLogoutRow.isHidden { profileLogoutRow.isHidden = false; view.bringSubviewToFront(profileLogoutRow); fronted = true }
            if let t = dict["logoutLabel"] as? String, t != profileLogoutLabel.text { profileLogoutLabel.text = t }
        } else {
            profileLogoutRow.isHidden = true
        }
        // 26G135 (iPad report): the placements above bring the
        // card/rows to front on EVERY profileFrame post, which
        // buried the sub-view back button when the card's top
        // edge reached into its box (only the button's top arc
        // peeked out from behind the card — the "stray circle"
        // at the 昵称 card's corner). The back button must
        // stay on top of the profile pieces, like the pickers
        // already guarantee. 26G142: re-front it only when a
        // piece was actually fronted above (the only way it
        // could have been buried).
        if fronted, let b = subViewBackButton, !b.isHidden { view.bringSubviewToFront(b) }
    }

    // 26E124: rebuild the native info card's rows from the
    // profileFrame payload. Row types: "name" (label + native
    // text field), "value" (label + value), "city" (label +
    // value + chevron, tappable). Rebuilds only when the payload
    // signature changes; the field's text is never overwritten
    // while it is being edited.
    func rebuildProfileInfoRows(_ rows: [[String: Any]]) {
        let sig = rows.map { ($0["type"] as? String ?? "") + ":" + ($0["label"] as? String ?? "") + ":" + ($0["value"] as? String ?? "") + ":" + ($0["ph"] as? String ?? "") }.joined(separator: "|")
        if sig == profileRowsSignature { return }
        profileRowsSignature = sig
        for v in profileInfoStack.arrangedSubviews {
            profileInfoStack.removeArrangedSubview(v)
            v.removeFromSuperview()
        }
        profileNameField = nil
        for (idx, row) in rows.enumerated() {
            let type = row["type"] as? String ?? "value"
            let container = UIView()
            let label = UILabel()
            label.font = .systemFont(ofSize: 17)
            label.textColor = .label
            label.text = row["label"] as? String ?? ""
            label.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(label)
            var constraints: [NSLayoutConstraint] = [
                label.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                label.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            ]
            if type == "name" {
                let tf = UITextField()
                tf.font = .systemFont(ofSize: 17)
                tf.textColor = .label
                tf.textAlignment = .right
                tf.text = row["value"] as? String ?? ""
                tf.placeholder = row["ph"] as? String ?? ""
                tf.autocorrectionType = .no
                tf.autocapitalizationType = .none
                tf.spellCheckingType = .no
                tf.returnKeyType = .done
                tf.delegate = self
                tf.translatesAutoresizingMaskIntoConstraints = false
                container.addSubview(tf)
                constraints.append(tf.leadingAnchor.constraint(equalTo: label.trailingAnchor, constant: 12))
                constraints.append(tf.trailingAnchor.constraint(equalTo: container.trailingAnchor))
                constraints.append(tf.centerYAnchor.constraint(equalTo: container.centerYAnchor))
                profileNameField = tf
            } else {
                let value = UILabel()
                value.font = .systemFont(ofSize: 17)
                value.textColor = .label
                value.textAlignment = .right
                value.text = row["value"] as? String ?? ""
                value.translatesAutoresizingMaskIntoConstraints = false
                container.addSubview(value)
                constraints.append(value.leadingAnchor.constraint(greaterThanOrEqualTo: label.trailingAnchor, constant: 12))
                if type == "city" {
                    let chev = UIImageView(image: UIImage(systemName: "chevron.right"))
                    chev.tintColor = UIColor(red: 199.0 / 255.0, green: 199.0 / 255.0, blue: 204.0 / 255.0, alpha: 1)
                    chev.translatesAutoresizingMaskIntoConstraints = false
                    container.addSubview(chev)
                    constraints.append(value.trailingAnchor.constraint(equalTo: chev.leadingAnchor, constant: -6))
                    constraints.append(chev.trailingAnchor.constraint(equalTo: container.trailingAnchor))
                    constraints.append(chev.centerYAnchor.constraint(equalTo: container.centerYAnchor))
                    constraints.append(chev.widthAnchor.constraint(equalToConstant: 10))
                    constraints.append(chev.heightAnchor.constraint(equalToConstant: 16))
                    let tap = UIButton(type: .custom)
                    tap.translatesAutoresizingMaskIntoConstraints = false
                    tap.addTarget(self, action: #selector(profileCityTapped), for: .touchUpInside)
                    container.addSubview(tap)
                    constraints.append(tap.leadingAnchor.constraint(equalTo: container.leadingAnchor))
                    constraints.append(tap.trailingAnchor.constraint(equalTo: container.trailingAnchor))
                    constraints.append(tap.topAnchor.constraint(equalTo: container.topAnchor))
                    constraints.append(tap.bottomAnchor.constraint(equalTo: container.bottomAnchor))
                } else {
                    constraints.append(value.trailingAnchor.constraint(equalTo: container.trailingAnchor))
                }
                constraints.append(value.centerYAnchor.constraint(equalTo: container.centerYAnchor))
            }
            if idx < rows.count - 1 {
                let hair = UIView()
                hair.backgroundColor = .separator
                hair.translatesAutoresizingMaskIntoConstraints = false
                container.addSubview(hair)
                constraints.append(hair.leadingAnchor.constraint(equalTo: container.leadingAnchor))
                constraints.append(hair.trailingAnchor.constraint(equalTo: container.trailingAnchor))
                constraints.append(hair.bottomAnchor.constraint(equalTo: container.bottomAnchor))
                constraints.append(hair.heightAnchor.constraint(equalToConstant: 0.5))
            }
            NSLayoutConstraint.activate(constraints)
            profileInfoStack.addArrangedSubview(container)
        }
    }

    func hideProfileControls() {
        profileInfoCard?.isHidden = true
        profileSaveRow?.isHidden = true
        profileRedeemRow?.isHidden = true
        profileLogoutRow?.isHidden = true
    }

    // MARK: - Map station card (26E124)

    func setupMapCard() {
        mapCardView = UIView()
        mapCardView.layer.cornerRadius = 20
        mapCardView.clipsToBounds = true
        mapCardView.isHidden = true
        // Native glass card (26A17, user 2026-12-05 「车站卡片
        // 也用原生液态玻璃优化」): on iOS 26+ the backplate is
        // the system's own untinted UIGlassEffect (.regular).
        // 26A22 (user 2026-12-06 「卡片背景太透，底下线路图透
        // 出来、文字看不清」): the semi-opaque readability
        // plate 26A17 dropped is back under the glass —
        // mapCardBaseColor()'s 0.85 floor (raised 2026-12-01
        // for this same complaint on the old clear glass).
        // The glass frosts the plate, so the style is still
        // native glass, just no longer see-through over the
        // busy line map. Plate first, glass above it, content
        // (added below) above both; the card's own corner
        // radius + clipsToBounds shape them. The appearance
        // refresh still recolours mapCardBaseView. Below
        // iOS 26 it keeps solidCardColor().
        if #available(iOS 26.0, *) {
            // B87 (user 2026-12-18 前门截图站卡全透明看不清，
            // 更正定案：站卡也要系统原生单层液态玻璃，不要
            // 那么透明): ONE system .regular UIGlassEffect,
            // tinted toward white/black so the line map only
            // faintly shows through and text stays readable.
            // No backing plate under the glass. The previous
            // nil-effect view over a 0.72-alpha plate was the
            // transparency bug.
            let glass = UIVisualEffectView(effect: mapCardGlassEffect())
            glass.translatesAutoresizingMaskIntoConstraints = false
            mapCardView.addSubview(glass)
            mapCardGlassView = glass
            generalGlassViews.append(glass)
            NSLayoutConstraint.activate([
                glass.leadingAnchor.constraint(equalTo: mapCardView.leadingAnchor),
                glass.trailingAnchor.constraint(equalTo: mapCardView.trailingAnchor),
                glass.topAnchor.constraint(equalTo: mapCardView.topAnchor),
                glass.bottomAnchor.constraint(equalTo: mapCardView.bottomAnchor),
            ])
            mapCardView.backgroundColor = .clear
        } else {
            mapCardView.backgroundColor = solidCardColor()
        }
        // 26H08: card content is SwiftUI (MapStationCard.swift),
        // hosted inside this same glass container; taps return
        // through the unchanged __mapCardTap bridge.
        mapCardHost = MapStationCardHost()
        mapCardHost.model.onFrom = { [weak self] in
            guard let self = self else { return }
            self.webView.evaluateJavaScript("window.__mapCardTap && window.__mapCardTap('from', null)", completionHandler: nil)
            // Native Transfer page: adopt the endpoint the web just
            // set (when both ends are set the web switches tab and
            // the tabChanged pull covers it; a single end stays on
            // the map, so pull it now).
            self.pullWebEndpointsToTransferStore()
        }
        mapCardHost.model.onTo = { [weak self] in
            guard let self = self else { return }
            self.webView.evaluateJavaScript("window.__mapCardTap && window.__mapCardTap('to', null)", completionHandler: nil)
            self.pullWebEndpointsToTransferStore()
        }
        mapCardHost.model.onPin = { [weak self] key in
            guard let self = self else { return }
            self.webView.evaluateJavaScript("window.__mapCardTap && window.__mapCardTap('pin', \(self.jsStringLiteral(key)))", completionHandler: nil)
        }
        mapCardHost.model.onClose = { [weak self] in
            guard let self = self else { return }
            self.webView.evaluateJavaScript("window.__mapCardTap && window.__mapCardTap('close', null)", completionHandler: nil)
        }
        let hostVC = mapCardHost.viewController
        hostVC.view.translatesAutoresizingMaskIntoConstraints = false
        addChild(hostVC)
        mapCardView.addSubview(hostVC.view)
        hostVC.didMove(toParent: self)
        mapCardView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(mapCardView)
        // Trailing follows the webView (container safe area), so
        // on a Duo the card stops left of the system side bar
        // instead of covering its lower end (user 2026-12-05:
        // Duo 时间/控制栏不要和按钮打架). Activates lazily via
        // syncWebAnchoredChrome; safe-area fallback until then.
        mapCardBottomAligned = mapCardView.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -21)
        mapCardBottomFallback = mapCardView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -84)
        // Side insets match the top chrome capsules (city pill /
        // map tools, 12pt — user 2026-12-17 时光街截图「没对齐」:
        // the card sat 16pt in, 4pt inside the capsules' edges,
        // and its leading anchor ignored the safe area while the
        // trailing one followed it, so landscape/Duo shifted it).
        // B89 (user 2026-12-18 iPad screenshot): on iPad
        // the station card was full-width along the
        // bottom; centre it capped at ~560pt as a
        // floating card, height following content
        // (host intrinsic size, unchanged). iPhone keeps
        // the full-width card: the 560 width constraint
        // only activates in regular/regular (iPad)
        // traits via syncWebAnchoredChrome, and the
        // lower-priority full-width constraint below
        // drives every other layout. Leading/trailing
        // become inequalities so centring can win.
        mapCardWebTrailing = mapCardView.trailingAnchor.constraint(lessThanOrEqualTo: webView.trailingAnchor, constant: -12)
        mapCardFallbackTrailing = mapCardView.trailingAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -12)
        mapCardCenterWidth = mapCardView.widthAnchor.constraint(equalToConstant: 560)
        mapCardCenterWidth?.priority = UILayoutPriority(760)
        let mapCardFullWidth = mapCardView.widthAnchor.constraint(equalTo: view.safeAreaLayoutGuide.widthAnchor, constant: -24)
        mapCardFullWidth.priority = UILayoutPriority(740)
        NSLayoutConstraint.activate([
            hostVC.view.leadingAnchor.constraint(equalTo: mapCardView.leadingAnchor),
            hostVC.view.trailingAnchor.constraint(equalTo: mapCardView.trailingAnchor),
            hostVC.view.topAnchor.constraint(equalTo: mapCardView.topAnchor),
            hostVC.view.bottomAnchor.constraint(equalTo: mapCardView.bottomAnchor),
            mapCardView.leadingAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 12),
            mapCardView.centerXAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerXAnchor),
            mapCardFullWidth,
            mapCardFallbackTrailing!,
            mapCardBottomFallback!,
        ])
        // 26A22 (user 2026-12-06 前门截图：服务设施展开后
        // 卡片顶出屏幕、站名挤到状态栏）: hard ceiling so
        // the card can never reach the status bar however
        // tall the expanded sections get. The SwiftUI side
        // caps + scrolls its middle first (CardScrollArea);
        // this 999-priority backstop compresses the hosting
        // view (its ScrollView shrinks) instead of breaking
        // if the content ever outgrows the screen — small
        // landscape heights, huge Dynamic Type.
        let mapCardTop = mapCardView.topAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.topAnchor, constant: 8)
        mapCardTop.priority = UILayoutPriority(999)
        mapCardTop.isActive = true
    }

    // 26H08: the badge drawing moved to MapStationCard.swift
    // (MapStationBadgeView, same 26F129 metrics); this side only
    // forwards the web's card state into the SwiftUI model.
    func placeMapCard(_ dict: [String: Any]) {
        guard (dict["show"] as? Bool) == true,
              let name = dict["name"] as? String,
              let lines = dict["lines"] as? [[String: Any]],
              currentTab == "map", !splashShowing, !whatsNewShowing && !PrivacyGate.shared.isShowing else {
            hideMapCard()
            return
        }
        mapCardHost.update(name: name,
                           englishName: dict["englishName"] as? String ?? "",
                           city: currentCity,
                           rawLines: lines,
                           fromLabel: dict["fromLabel"] as? String ?? "",
                           toLabel: dict["toLabel"] as? String ?? "",
                           elevationLabel: StationElevationStore.entry(city: currentCity, station: name)?.labelKey.map { L($0) } ?? "",
                           elevationUnderground: StationElevationStore.entry(city: currentCity, station: name)?.type == "underground",
                           firstLast: dict["firstLast"] as? [String] ?? [],
                           transferLabel: L("map.transfer"),
                           firstLastTitle: L("map.firstLast"),
                           exitsTitle: L("map.exits"),
                           facilitiesTitle: L("map.facilities"),
                           noDataText: L("tt.nodata"))
        mapCardView.isHidden = false
        view.bringSubviewToFront(mapCardView)
        setLineMapCardOpen(true)
    }

    func hideMapCard() {
        mapCardView?.isHidden = true
        mapLabelGlass?.isHidden = true
        setLineMapCardOpen(false)
    }

    // Selected-station label glass (user 2026-12-17
    // 「削弱一下鼓楼大街的玻璃透明度」): still ONE native
    // glass surface, no backing plate — the glass itself is
    // tinted toward the page colour (white in light, black
    // in dark) so it reads more solid over dense line maps
    // and the station name stays clear. Glass off / below
    // iOS 26 falls back to the thicker system material.
    // Station-card glass (B87): system .regular glass with
    // a readability tint — background lines only faintly
    // visible. Glass off / below iOS 26 = thick material.
    func mapCardGlassEffect() -> UIVisualEffect {
        if #available(iOS 26.0, *), GlassSettings.enabled {
            let glass = UIGlassEffect(style: .regular)
            // B99: light tint only — 0.55/0.62 read as a
            // solid plate with no glass visible (same fix
            // as the real-map card).
            glass.tintColor = UIColor {
                $0.userInterfaceStyle == .dark
                    ? UIColor(white: 0, alpha: 0.25)
                    : UIColor(white: 1, alpha: 0.35)
            }
            return glass
        }
        return UIBlurEffect(style: .systemThickMaterial)
    }

    func mapLabelGlassEffect() -> UIVisualEffect {
        if #available(iOS 26.0, *), GlassSettings.enabled {
            // B97: single-layer system glass, light tint only —
            // the old 0.55 black tint read as a solid black plate.
            let glass = UIGlassEffect(style: .regular)
            glass.tintColor = UIColor {
                $0.userInterfaceStyle == .dark
                    ? UIColor(white: 0, alpha: 0.22)
                    : UIColor(white: 1, alpha: 0.30)
            }
            return glass
        }
        return UIBlurEffect(style: .systemThickMaterial)
    }

    // Selected-station label chip (user 2026-12-17): the
    // web reports the label rect in screen coords on every
    // pan/zoom frame; native draws ONE system glass surface
    // (mapLabelGlassEffect above) with the zh/en names on
    // it. No backing plate, stroke or shadow. Registered
    // in generalGlassViews so the one-key glass switch
    // refreshes it with the rest (applyGlassSettings keeps
    // its tinted effect instead of the plain one).
    func placeMapLabel(_ dict: [String: Any]) {
        guard (dict["show"] as? Bool) == true,
              currentTab == "map", !splashShowing,
              !whatsNewShowing, !PrivacyGate.shared.isShowing,
              let x = (dict["x"] as? NSNumber)?.doubleValue,
              let y = (dict["y"] as? NSNumber)?.doubleValue,
              let w = (dict["width"] as? NSNumber)?.doubleValue,
              let h = (dict["height"] as? NSNumber)?.doubleValue,
              w > 4, h > 4 else {
            mapLabelGlass?.isHidden = true
            return
        }
        let glass: UIVisualEffectView
        let zhLabel: UILabel
        let enLabel: UILabel
        if let g = mapLabelGlass, let z = mapLabelZh, let e = mapLabelEn {
            glass = g; zhLabel = z; enLabel = e
        } else {
            glass = UIVisualEffectView(effect: mapLabelGlassEffect())
            glass.isUserInteractionEnabled = false
            glass.clipsToBounds = true
            zhLabel = UILabel()
            zhLabel.textAlignment = .center
            zhLabel.textColor = .label
            zhLabel.adjustsFontSizeToFitWidth = true
            zhLabel.minimumScaleFactor = 0.5
            enLabel = UILabel()
            enLabel.textAlignment = .center
            enLabel.textColor = UIColor.label.withAlphaComponent(0.78)
            enLabel.adjustsFontSizeToFitWidth = true
            enLabel.minimumScaleFactor = 0.5
            glass.contentView.addSubview(zhLabel)
            glass.contentView.addSubview(enLabel)
            view.addSubview(glass)
            generalGlassViews.append(glass)
            mapLabelGlass = glass
            mapLabelZh = zhLabel
            mapLabelEn = enLabel
        }
        // Above the web map, below the station card.
        if let card = mapCardView, card.superview === view {
            view.insertSubview(glass, belowSubview: card)
        } else {
            view.bringSubviewToFront(glass)
        }
        // B97 (user 2026-12-18 站名牌还是太大): cap the chip
        // at a readable screen size however deep the map is
        // zoomed — shrink around the bottom-centre anchor so
        // it stays above the station ring.
        let capScale = min(1, 168 / w, 52 / h)
        let cw = w * capScale, ch = h * capScale
        glass.frame = CGRect(x: x + (w - cw) / 2,
                             y: y + h - ch, width: cw, height: ch)
        glass.layer.cornerRadius = min(14, ch / 2)
        let en = dict["en"] as? String ?? ""
        zhLabel.text = dict["zh"] as? String ?? ""
        enLabel.text = en
        enLabel.isHidden = en.isEmpty
        let zhFs = (dict["zhFs"] as? NSNumber)?.doubleValue ?? 14
        let enFs = (dict["enFs"] as? NSNumber)?.doubleValue ?? 8.5
        zhLabel.font = .systemFont(
            ofSize: min(max(zhFs * capScale, 6), 17), weight: .semibold)
        enLabel.font = .systemFont(
            ofSize: min(max(enFs * capScale, 5), 11), weight: .medium)
        let zhH = en.isEmpty ? ch : ch * 0.56
        zhLabel.frame = CGRect(x: 0, y: 0, width: cw, height: zhH)
        enLabel.frame = CGRect(x: 0, y: zhH, width: cw, height: ch - zhH)
        glass.isHidden = false
    }

    // MARK: - Creator redemption (26E122)

    // The native half of the profile page's 兑换码 row: a
    // UIAlertController with a text field collects the code and the
    // entered text returns through window.__redeemEntered (null on
    // cancel). Code matching and both tables live in the web — this
    // side only collects text and presents result alerts
    // (redeemNote), so the strings stay single-sourced in the page.
    func presentRedeemInput(dict: [String: Any]) {
        guard presentedViewController == nil else { return }
        let alert = UIAlertController(title: dict["title"] as? String ?? "",
                                      message: nil, preferredStyle: .alert)
        alert.addTextField { tf in
            tf.placeholder = dict["ph"] as? String ?? ""
            tf.autocapitalizationType = .allCharacters
            tf.autocorrectionType = .no
            tf.spellCheckingType = .no
        }
        alert.addAction(UIAlertAction(title: dict["ok"] as? String ?? "OK", style: .default, handler: { _ in
            let text = alert.textFields?.first?.text ?? ""
            self.webView.evaluateJavaScript("window.__redeemEntered && window.__redeemEntered(\(self.jsStringLiteral(text)))", completionHandler: nil)
        }))
        alert.addAction(UIAlertAction(title: dict["cancel"] as? String ?? "Cancel", style: .cancel, handler: { _ in
            self.webView.evaluateJavaScript("window.__redeemEntered && window.__redeemEntered(null)", completionHandler: nil)
        }))
        present(alert, animated: true, completion: nil)
    }

    // 26E122: the Home City picker as a native action sheet — the
    // Use-My-Location row first (its tap routes back into the web's
    // one-shot location flow via __commonCityLoc), then one action
    // per adapted city, then Cancel. The pick returns through
    // window.__commonCityPicked (null on cancel).
    func presentCommonCitySheet(dict: [String: Any]) {
        lastCommonCityPick = dict
        guard presentedViewController == nil else { return }
        let alert = UIAlertController(title: dict["title"] as? String ?? "",
                                      message: nil, preferredStyle: .actionSheet)
        if let loc = dict["locLabel"] as? String, !loc.isEmpty {
            alert.addAction(UIAlertAction(title: loc, style: .default, handler: { _ in
                self.webView.evaluateJavaScript("window.__commonCityLoc && window.__commonCityLoc()", completionHandler: nil)
            }))
        }
        if let cities = dict["cities"] as? [[String: Any]] {
            for c in cities {
                guard let key = c["key"] as? String, let name = c["name"] as? String else { continue }
                alert.addAction(UIAlertAction(title: name, style: .default, handler: { _ in
                    self.webView.evaluateJavaScript("window.__commonCityPicked && window.__commonCityPicked(\(self.jsStringLiteral(key)))", completionHandler: nil)
                }))
            }
        }
        alert.addAction(UIAlertAction(title: dict["cancel"] as? String ?? "Cancel", style: .cancel, handler: { _ in
            self.webView.evaluateJavaScript("window.__commonCityPicked && window.__commonCityPicked(null)", completionHandler: nil)
        }))
        if let pop = alert.popoverPresentationController {
            pop.sourceView = webView
            pop.sourceRect = CGRect(x: webView.bounds.midX, y: webView.bounds.midY, width: 0, height: 0)
            pop.permittedArrowDirections = []
        }
        present(alert, animated: true, completion: nil)
    }

    // JSON string literal, safe to interpolate into evaluateJavaScript.
    func jsStringLiteral(_ s: String) -> String {
        if let d = try? JSONSerialization.data(withJSONObject: [s], options: []),
           let t = String(data: d, encoding: .utf8), t.hasPrefix("["), t.hasSuffix("]") {
            return String(t.dropFirst().dropLast())
        }
        return "\"\""
    }

    // MARK: - Native Liquid Glass transfer input area (build 37)

    // The from/to fields card and the 搜索 button are native Liquid
    // Glass controls overlaid on the web panel's .tr-fields / .tr-search
    // rows (the web hides its own rows in the native app and reports
    // their frames, like the sort tabs). The suggestion dropdown stays
    // web: it renders below the hidden fields card, i.e. directly
    // below this native card. The card is a UIVisualEffectView with
    // UIGlassEffect .clear on iOS 26+ (thinnest material below) — pure
    // transparent glass, no colour tint at all (user 2026-11-17
    // "不要渲染颜色 就要透明"): the background shows straight through.
    // The search button uses metroGlassButtonConfiguration() like the
    // top pills.
    func setupTransferControls() {
        // Card container (frame-positioned from the web .tr-fields rect).
        transferCard = UIView()
        transferCard.layer.cornerRadius = 20
        transferCard.clipsToBounds = true
        transferCard.isHidden = true
        view.addSubview(transferCard)

        transferEffectView = makeClearGlassEffectView()
        // 26F128: solid card (user "取消玻璃效果") — the effect view
        // stays as the content container but renders no glass; the
        // card's own background carries the solid colour.
        transferEffectView.effect = nil
        transferCard.backgroundColor = solidCardColor()
        transferEffectView.translatesAutoresizingMaskIntoConstraints = false
        transferCard.addSubview(transferEffectView)
        NSLayoutConstraint.activate([
            transferEffectView.leadingAnchor.constraint(equalTo: transferCard.leadingAnchor),
            transferEffectView.trailingAnchor.constraint(equalTo: transferCard.trailingAnchor),
            transferEffectView.topAnchor.constraint(equalTo: transferCard.topAnchor),
            transferEffectView.bottomAnchor.constraint(equalTo: transferCard.bottomAnchor),
        ])

        let content = transferEffectView.contentView

        // Two rows, each two lines since 26H02: line 1 = dot +
        // label + text field + clear; line 2 = the line badges
        // under the station name (26E110 P badge stack: an
        // interchange station shows one pill per line it serves).
        fromField = makeTransferField(tag: 0, placeholder: L("tr.phFrom"))
        toField = makeTransferField(tag: 1, placeholder: L("tr.phTo"))
        fromBadgeStack = makeBadgeStack()
        toBadgeStack = makeBadgeStack()
        // The station-name field stays the flexible element of
        // line 1 (26E110 P): it gives up width first (text clips,
        // never overflows) while dot/label/clear keep theirs.
        fromField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        toField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        fromClear = makeTransferClear(tag: 0)
        toClear = makeTransferClear(tag: 1)
        let fromRow = makeTransferRow(dotColor: UIColor(red: 34.0 / 255.0, green: 160.0 / 255.0, blue: 107.0 / 255.0, alpha: 1),
                                      labelTitle: L("tr.depart"), labelTag: 0,
                                      field: fromField, badgeStack: fromBadgeStack, clear: fromClear)
        let toRow = makeTransferRow(dotColor: UIColor(red: 229.0 / 255.0, green: 72.0 / 255.0, blue: 77.0 / 255.0, alpha: 1),
                                    labelTitle: L("tr.arrive"), labelTag: 1,
                                    field: toField, badgeStack: toBadgeStack, clear: toClear)
        // 26H02: the row is a vertical stack now — line 1 (its first
        // arranged subview) holds [dot, label, field, clear].
        fromLabelBtn = (fromRow.arrangedSubviews[0] as? UIStackView)?.arrangedSubviews[1] as? UIButton
        toLabelBtn = (toRow.arrangedSubviews[0] as? UIStackView)?.arrangedSubviews[1] as? UIButton
        for row in [fromRow, toRow] {
            row.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(row)
        }
        let divider = UIView()
        divider.backgroundColor = UIColor(white: 0, alpha: 0.06)
        divider.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(divider)
        // 26H02: the rows no longer share one height — each row is
        // one or two lines depending on whether its station has
        // badges, exactly like the web .tr-field rows whose rect
        // sizes this card. Rows hug their intrinsic height; the
        // bottom anchor is 999 so the few points of web/native
        // metric slack collect at the card bottom instead of
        // stretching a row (or breaking a required constraint).
        let toRowBottom = toRow.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -6)
        toRowBottom.priority = UILayoutPriority(rawValue: 999)
        NSLayoutConstraint.activate([
            fromRow.topAnchor.constraint(equalTo: content.topAnchor, constant: 6),
            fromRow.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            fromRow.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -56),
            fromRow.bottomAnchor.constraint(equalTo: divider.topAnchor),
            divider.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 6),
            divider.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -56),
            divider.heightAnchor.constraint(equalToConstant: 1),
            divider.bottomAnchor.constraint(equalTo: toRow.topAnchor),
            toRow.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            toRow.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -56),
            toRowBottom,
        ])

        // 26E123 ⑥: full-row tap layers. Each spans the FULL card
        // width and its row's full height band (the two bands meet
        // at the divider's centre), inserted at the BACK of the
        // card's content — under the rows, the divider and the swap
        // button — so blank-area taps focus the row's field while
        // the label button, line badges, clear button and swap
        // button (all above) keep their own taps untouched.
        fromRowTap = UIButton(type: .custom)
        fromRowTap.tag = 0
        fromRowTap.addTarget(self, action: #selector(transferRowTapTapped(_:)), for: .touchUpInside)
        fromRowTap.translatesAutoresizingMaskIntoConstraints = false
        content.insertSubview(fromRowTap, at: 0)
        toRowTap = UIButton(type: .custom)
        toRowTap.tag = 1
        toRowTap.addTarget(self, action: #selector(transferRowTapTapped(_:)), for: .touchUpInside)
        toRowTap.translatesAutoresizingMaskIntoConstraints = false
        content.insertSubview(toRowTap, at: 0)
        NSLayoutConstraint.activate([
            fromRowTap.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            fromRowTap.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            fromRowTap.topAnchor.constraint(equalTo: content.topAnchor),
            fromRowTap.bottomAnchor.constraint(equalTo: divider.centerYAnchor),
            toRowTap.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            toRowTap.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            toRowTap.topAnchor.constraint(equalTo: divider.centerYAnchor),
            toRowTap.bottomAnchor.constraint(equalTo: content.bottomAnchor),
        ])

        // Swap button: a frosted white circle at the right, vertically
        // centred (mirrors the web .tr-swap; it sits on the glass card).
        transferSwapButton = UIButton(type: .system)
        transferSwapButton.setImage(UIImage(systemName: "arrow.up.arrow.down"), for: .normal)
        transferSwapButton.tintColor = accentDark()
        transferSwapButton.backgroundColor = UIColor(white: 1, alpha: 0.85)
        transferSwapButton.layer.cornerRadius = 18
        transferSwapButton.layer.borderWidth = 1
        transferSwapButton.layer.borderColor = accentDark().cgColor
        transferSwapButton.addTarget(self, action: #selector(transferSwapTapped), for: .touchUpInside)
        transferSwapButton.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(transferSwapButton)
        NSLayoutConstraint.activate([
            transferSwapButton.widthAnchor.constraint(equalToConstant: 36),
            transferSwapButton.heightAnchor.constraint(equalToConstant: 36),
            transferSwapButton.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -12),
            transferSwapButton.centerYAnchor.constraint(equalTo: content.centerYAnchor),
        ])

        // 搜索 button (frame-positioned from the web .tr-search rect).
        transferSearchButton = UIButton(type: .system)
        transferSearchButton.isHidden = true
        transferSearchButton.addTarget(self, action: #selector(transferSearchTapped), for: .touchUpInside)
        view.addSubview(transferSearchButton)
        updateTransferSearchStyle()
    }

    // 26H05: a glass effect tinted toward frosted by `opacity`
    // (0 = most transparent). The tint follows the
    // interface style (white in light, black in dark) so the
    // slider reads as opacity in both modes. 26H08: the tint
    // alpha is capped at half the slider value — the slider
    // now controls frost strength, and even at 100% the
    // blurred background always shows through (frosted glass,
    // never opaque black/white). Storage stays 0-1.
    // 26H08 fix (user: 「拉杆要真能调节透明度」): at 0% every
    // surface is the .clear glass untinted — almost fully
    // transparent, blur only, no grey layer left (the
    // .regular style's built-in frost read as a grey film
    // that never went away at 0%). Above 0 the designed
    // style applies with the tint. Same mapping as the
    // AppearanceView preview and the web CSS vars.
    func tintedGlassEffect(clear: Bool, opacity: Double) -> UIVisualEffect {
        // 2026-12-13 用户「都改原生」: system glass, untinted.
        // The slider no longer tints UIKit glass surfaces
        // (back/sub-header/flow-refresh general surfaces stay
        // .regular; transfer-card query surfaces stay .clear,
        // the designed thinnest material). opacity is kept
        // for call-site compatibility and ignored.
        return metroGlassEffect(clear: clear)
    }

    // 26H05: apply the Liquid Glass slider values everywhere —
    // tab bar tint, every registered glass surface, and the
    // sub-header scroll-toggle sync. Called on slider moves
    // (native picker or web bridge) and once after setup.
    func applyGlassSettings() {
        if let ap = tabAppearance {
            // 26A05 (user 2026-12-03: 「底栏透明度感觉有点暗」):
            // do NOT set backgroundColor on the tab bar at all.
            // Any non-nil colour (the white/black slider tint, or
            // even .clear) replaces iOS 26's own Liquid Glass
            // material with a plain blur + colour layer, which
            // reads as a flat grey film in light mode. nil keeps
            // the stock system glass (the 2026-11-23 ruling:
            // bottom-bar glass stays untouched). The slider still
            // drives the other glass surfaces below.
            ap.backgroundColor = nil
            tabBar.standardAppearance = ap
            tabBar.scrollEdgeAppearance = ap
        }
        // Glass off = white card (user 2026-12-19): solid
        // white / dark card colour, no grey material.
        for v in generalGlassViews + queryGlassViews {
            if GlassSettings.enabled {
                v.backgroundColor = nil
            } else {
                v.effect = nil
                v.backgroundColor = metroWhiteCardColor
            }
        }
        if GlassSettings.enabled {
            for v in generalGlassViews {
                // Selected-station label keeps its more-solid
                // tinted glass (mapLabelGlassEffect), not plain.
                v.effect = v === mapLabelGlass
                    ? mapLabelGlassEffect()
                    : v === mapCardGlassView
                        ? mapCardGlassEffect()
                        : tintedGlassEffect(clear: false, opacity: glassGeneral)
            }
            for v in queryGlassViews { v.effect = tintedGlassEffect(clear: true, opacity: glassQuery) }
        }
        if let g = subHeaderGlass { subHeaderEffect = g.effect }
        applySubScrollState(animated: false)
    }

    // 26H05: persist + apply one scope's opacity, then mirror
    // to the web (CSS vars + localStorage) without a loop —
    // the web's __setGlass never posts back.
    func setGlassOpacity(tab: Double? = nil, general: Double? = nil, query: Double? = nil, notifyWeb: Bool = true) {
        if let v = tab { glassTab = min(max(v, 0), 1); UserDefaults.standard.set(glassTab, forKey: "metro-glass-tab") }
        if let v = general { glassGeneral = min(max(v, 0), 1); UserDefaults.standard.set(glassGeneral, forKey: "metro-glass-general") }
        if let v = query { glassQuery = min(max(v, 0), 1); UserDefaults.standard.set(glassQuery, forKey: "metro-glass-query") }
        applyGlassSettings()
        if notifyWeb {
            webView.evaluateJavaScript("window.__setGlass && window.__setGlass(\(glassTab), \(glassGeneral), \(glassQuery))", completionHandler: nil)
            webView.evaluateJavaScript("window.__setGlassEnabled && window.__setGlassEnabled(\(GlassSettings.enabled))", completionHandler: nil)
        }
    }

    // Liquid Glass slider (GlassSettings.tint) moved: drive the
    // legacy three-scope values (UIKit glass surfaces + web
    // __setGlass) from the single slider value. The tab bar
    // itself stays untinted system glass (see
    // applyGlassSettings).
    /// Set only when the app actually enters the
    /// background; the cold-launch didBecomeActive must
    /// not rebuild glass (B35 launch-crash fix, see the
    /// observer registration in viewDidLoad).
    private var glassRefreshArmed = false

    @objc private func armGlassRefreshAfterBackground() {
        glassRefreshArmed = true
    }

    @objc private func refreshGlassAfterBackground() {
        guard glassRefreshArmed else { return }
        glassRefreshArmed = false
        // Next runloop, not synchronously inside the
        // didBecomeActive notification: rebuilding every
        // glass surface re-enters UIKit/SwiftUI layout,
        // which must not run re-entrantly while the scene
        // is still activating.
        DispatchQueue.main.async {
            NotificationCenter.default.post(
                name: .glassTintChanged, object: nil)
        }
    }

    @objc private func glassTintDidChange() {
        let t = Double(GlassSettings.tint)
        setGlassOpacity(tab: t, general: t, query: t)
        refreshGlassChrome()
    }

    /// Liquid Glass on/off flipped (or tint moved): re-apply
    /// every UIKit glass surface from the helpers so off =
    /// ordinary material/solid everywhere at once, on =
    /// native glass restored. The system tab bar is never
    /// touched here (system decides).
    func refreshGlassChrome() {
        applyGlassSettings()
        if cityPill != nil { updateCityPill() }
        if mapToolsPill != nil { updateSearchPill() }
        if GlassSettings.enabled {
            mapToolsGlassContainer?.backgroundColor = nil
            mapToolsGlassContainer?.effect = metroGlassEffect()
        } else {
            mapToolsGlassContainer?.effect = nil
            mapToolsGlassContainer?.backgroundColor = metroWhiteCardColor
        }
        updateMapExitButton()
        updateTripCancelButton()
        // One-time-configured glass circles (back / sub-view
        // back / flow refresh): rebuild config, keep image.
        for btn in [backButton, subViewBackButton, flowRefreshButton] {
            guard let btn = btn, btn.configuration != nil else { continue }
            var cfg = metroGlassButtonConfiguration()
            cfg.image = btn.configuration?.image
            cfg.cornerStyle = .capsule
            cfg.baseForegroundColor = .label
            btn.configuration = cfg
        }
        // Config-factory buttons: re-apply preserving titles.
        for btn in themeButtons {
            var cfg = themeButtonConfig()
            cfg.title = btn.configuration?.title
            btn.configuration = cfg
        }
        if let btn = departButton { btn.configuration = departButtonConfig() }
        for btn in [transitAppButton, nearbyStationsButton, applePayButton] {
            guard let btn = btn else { continue }
            var cfg = actionButtonConfig()
            cfg.title = btn.configuration?.title
            cfg.image = btn.configuration?.image
            btn.configuration = cfg
        }
        for btn in [railButton, airportButton, cityAppButton] {
            guard let btn = btn, btn.configuration != nil else { continue }
            var cfg = extButtonConfig()
            cfg.title = btn.configuration?.title
            cfg.image = btn.configuration?.image
            btn.configuration = cfg
        }
        refreshSearchFieldGlassChrome()
        webView?.evaluateJavaScript(
            "window.__setGlassEnabled && window.__setGlassEnabled(\(GlassSettings.enabled))",
            completionHandler: nil)
    }

    func makeGlassEffectView() -> UIVisualEffectView {
        let v = UIVisualEffectView(effect: tintedGlassEffect(clear: false, opacity: glassGeneral))
        generalGlassViews.append(v)
        return v
    }

    // Clear glass for the transfer card (user 2026-11-17 "改为纯色透明玻璃"):
    // UIGlassEffect .clear is the most transparent glass — the background
    // shows through with blur and almost no built-in tint, so the card's
    // single solid colour comes only from the uniform accent tint overlay.
    // Fallback on older iOS is the thinnest material.
    func makeClearGlassEffectView() -> UIVisualEffectView {
        let v = UIVisualEffectView(effect: tintedGlassEffect(clear: true, opacity: glassQuery))
        queryGlassViews.append(v)
        return v
    }

    func makeTransferRow(dotColor: UIColor, labelTitle: String, labelTag: Int, field: UITextField, badgeStack: UIStackView, clear: UIButton) -> UIStackView {
        let dot = UIView()
        dot.backgroundColor = dotColor
        dot.layer.cornerRadius = 5
        dot.translatesAutoresizingMaskIntoConstraints = false
        dot.widthAnchor.constraint(equalToConstant: 10).isActive = true
        dot.heightAnchor.constraint(equalToConstant: 10).isActive = true
        // Tapping 出发/到达 opens the station picker for that side
        // (web openPick), exactly like the web label.
        let label = UIButton(type: .system)
        label.setTitle(labelTitle, for: .normal)
        label.titleLabel?.font = .systemFont(ofSize: 15)
        label.setTitleColor(.systemGray, for: .normal)
        label.tag = labelTag
        label.addTarget(self, action: #selector(transferLabelTapped(_:)), for: .touchUpInside)
        // 26G135 (iPad report): in the .fill stack the LABEL
        // was the element that stretched (UIButton and
        // UITextField share the default hugging priority, and
        // the field's compression resistance was lowered) —
        // at iPad card widths the 出发/到达 title floated
        // centred in a wide empty label and the station name
        // drifted mid-card. Pin the label to its intrinsic
        // width so the FIELD is the flexible element (its
        // text stays left-aligned after the label, pills and
        // clear stay right — the iPhone look at any width).
        label.setContentHuggingPriority(.required, for: .horizontal)
        label.setContentCompressionResistancePriority(.required, for: .horizontal)
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.textAlignment = .left
        // 26H02: the line badges move to a SECOND line under the
        // station name (user device report 2026-11-28: with several
        // line pills in the row the name field was squeezed to
        // ".."). Line 1 keeps dot + label + field + clear (the name
        // now always gets the full line width); line 2 holds the
        // badge stack, indented to the field's leading edge (dot +
        // label widths + spacings). The web .tr-field mirrors this
        // layout (line 2 = .tr-field-lines), and the card frame
        // still comes from the web rect, so the heights track:
        // web row padding 13/13 = the layout margins below, web
        // badge line ≈31px vs native pills 26pt (slack collects
        // at the card bottom via the 999-priority bottom anchor).
        let line1 = UIStackView(arrangedSubviews: [dot, label, field, clear])
        line1.axis = .horizontal
        line1.spacing = 10
        line1.alignment = .center
        line1.distribution = .fill
        let dotSpacer = UIView()
        dotSpacer.translatesAutoresizingMaskIntoConstraints = false
        dotSpacer.widthAnchor.constraint(equalToConstant: 10).isActive = true
        let labelSpacer = UIView()
        labelSpacer.translatesAutoresizingMaskIntoConstraints = false
        // NOTE: the labelSpacer==label width constraint is activated
        // AFTER the row stack below is assembled — activating it here
        // throws NSException ("no common ancestor") because label is
        // inside line1 while labelSpacer is still standalone. This
        // was the 26H02 launch crash (fixed in the 26H02 reissue).
        let tailSpacer = UIView()
        tailSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let line2 = UIStackView(arrangedSubviews: [dotSpacer, labelSpacer, badgeStack, tailSpacer])
        line2.axis = .horizontal
        line2.spacing = 10
        line2.alignment = .center
        line2.distribution = .fill
        // No station picked yet -> no badge line (applyBadges
        // unhides it when lines arrive).
        line2.isHidden = true
        let row = UIStackView(arrangedSubviews: [line1, line2])
        row.axis = .vertical
        row.spacing = 6
        row.alignment = .fill
        row.distribution = .fill
        row.isLayoutMarginsRelativeArrangement = true
        row.layoutMargins = UIEdgeInsets(top: 13, left: 0, bottom: 13, right: 0)
        // Now that row contains both line1 (label) and line2
        // (labelSpacer), row is their common ancestor and the
        // width constraint can be activated safely.
        labelSpacer.widthAnchor.constraint(equalTo: label.widthAnchor).isActive = true
        return row
    }

    func makeTransferField(tag: Int, placeholder: String) -> UITextField {
        let f = UITextField()
        f.tag = tag
        f.delegate = self
        f.font = .systemFont(ofSize: 17, weight: .semibold)
        f.textColor = .label
        f.attributedPlaceholder = NSAttributedString(string: placeholder, attributes: [.foregroundColor: UIColor(red: 170.0 / 255.0, green: 170.0 / 255.0, blue: 170.0 / 255.0, alpha: 1), .font: UIFont.systemFont(ofSize: 17)])
        f.borderStyle = .none
        f.backgroundColor = .clear
        f.autocorrectionType = .no
        f.autocapitalizationType = .none
        f.spellCheckingType = .no
        f.returnKeyType = .search
        // 26E123 ⑦: NO inputAccessoryView. The app used to attach
        // makeKeyboardToolbar() here — a UIToolbar whose Done item
        // ("完成") is exactly the blue capsule the user circled
        // floating over the keyboard (26E121 misjudged it as a
        // system accessory; it was ours all along). Removed: the
        // keyboard now dismisses via the Search return key and by
        // tapping elsewhere, like the rest of the app.
        f.addTarget(self, action: #selector(transferFieldChanged(_:)), for: .editingChanged)
        return f
    }

    // Badge stack for a transfer field row (26E110 P): horizontal,
    // pills 4pt apart, vertically centred with the field; the stack
    // never compresses — the name field yields instead.
    func makeBadgeStack() -> UIStackView {
        let s = UIStackView()
        s.axis = .horizontal
        s.spacing = 4
        s.alignment = .center
        s.distribution = .fill
        s.setContentHuggingPriority(.required, for: .horizontal)
        s.setContentCompressionResistancePriority(.required, for: .horizontal)
        return s
    }

    func makeTransferBadge(tag: Int) -> UIButton {
        let b = UIButton(type: .system)
        b.tag = tag
        b.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        b.layer.cornerRadius = 6
        b.contentEdgeInsets = UIEdgeInsets(top: 0, left: 6, bottom: 0, right: 6)
        b.isHidden = true
        b.addTarget(self, action: #selector(transferBadgeTapped(_:)), for: .touchUpInside)
        b.heightAnchor.constraint(equalToConstant: 26).isActive = true
        return b
    }

    func makeTransferClear(tag: Int) -> UIButton {
        let b = UIButton(type: .system)
        b.tag = tag
        b.setTitle("✕", for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 12)
        b.setTitleColor(UIColor(white: 0.4, alpha: 1), for: .normal)
        b.backgroundColor = UIColor(white: 0, alpha: 0.08)
        b.layer.cornerRadius = 11
        b.isHidden = true
        b.addTarget(self, action: #selector(transferClearTapped(_:)), for: .touchUpInside)
        b.widthAnchor.constraint(equalToConstant: 22).isActive = true
        b.heightAnchor.constraint(equalToConstant: 22).isActive = true
        return b
    }

    // 26E123 ⑥: a tap on a transfer row's blank area (the full-row
    // tap layer under the row contents) focuses that row's field.
    @objc func transferRowTapTapped(_ sender: UIButton) {
        if sender.tag == 0 { fromField.becomeFirstResponder() } else { toField.becomeFirstResponder() }
    }

    // Place the native transfer card + search button over the web rows'
    // reported frames, and sync the native fields with the web state.
    // The web rects are in CSS pixels; the full-screen web view maps
    // them 1:1 to points. A zero-size rect (panel hidden, or not on
    // the transfer tab) hides the controls. Field text is only copied
    // from the web while the user is NOT typing in that field, so the
    // caret never jumps.
    // 26E127 fix 10: last good transfer frame, re-applied when the transfer tab is (re-)entered (setWebTab / tabChanged). The web's post can be lost or delayed when a city switch swaps #svg8 mid-update, leaving the native card hidden on a blank page; the cache is the device-side backstop.
    var lastTransferFrame: [String: Any]?
    // 26F131 E: native mirror of the web's routeDetailOpen, fed
    // by the same detailOpen frame reports that hide the
    // transfer chrome. updateSideBarLayout folds it into the
    // tab bar's visibility (since 26H08 only jump mode hides
    // the iPhone bottom bar; the detail page itself keeps it).
    var routeDetailOpenNative = false
    // 26H08: native Settings sub-page open (user 2026-11-30
    // "进入设置二级菜单之后不再显示底栏"): the Settings home
    // keeps the floating tab bar, any pushed sub-page hides
    // it, popping back to the home restores it. Fed by
    // SettingsHostingController from the NavigationStack path
    // depth (path non-empty = sub-page); updateSideBarLayout
    // folds it into the bar's visibility (iPhone floating bar
    // and the iPad custom top bar alike — user 2026-12-05).
    var settingsSubPageOpen = false
    func setSettingsSubPageOpen(_ open: Bool) {
        if open == settingsSubPageOpen { return }
        settingsSubPageOpen = open
        updateSideBarLayout()
        // The Settings host derives its capsule clearance from
        // tabBar.isHidden in its own layout pass — nudge it so
        // the clearance follows the bar immediately.
        settingsHosting?.view.setNeedsLayout()
    }
    // Search sub-page open (user 2026-12-01 "进入二级菜单后不
    // 再显示底栏"): the search root (line list / results) keeps
    // the floating tab bar, a pushed line-stations or
    // station-detail page hides it, popping back restores it.
    // Fed by StationsSearchHostingController from the search
    // NavigationStack depth (lineKey/station set = sub-page);
    // updateSideBarLayout folds it into the bar's visibility
    // (iPhone floating bar and iPad custom top bar alike).
    var searchSubPageOpen = false
    func setSearchSubPageOpen(_ open: Bool) {
        if open == searchSubPageOpen { return }
        searchSubPageOpen = open
        updateSideBarLayout()
        // Same clearance nudge as Settings: the search host
        // derives its capsule clearance from tabBar.isHidden.
        stationsSearchHosting?.view.setNeedsLayout()
    }
    // Transfer city-picker page open (user 2026-12-02 "改成
    // 点击出现二级界面切换"): the transfer root keeps the
    // floating tab bar, the pushed city picker hides it,
    // popping back restores it — same rule as the Settings/
    // Search sub-pages. Fed by the TransferStore's
    // cityPickerOpen didSet through the bridge;
    // updateSideBarLayout folds it into the bar's visibility
    // (iPhone floating bar and iPad custom top bar alike).
    var transferCityPickerOpen = false
    func setTransferCityPickerOpen(_ open: Bool) {
        if open == transferCityPickerOpen { return }
        transferCityPickerOpen = open
        updateSideBarLayout()
        // Same clearance nudge as Search: the transfer host
        // derives its capsule clearance from tabBar.isHidden.
        transferHosting?.view.setNeedsLayout()
    }
    // Meeting-point page open (user 2026-12-06): pushed from
    // the transfer home, hides the bar like the city picker.
    // Fed by the TransferStore's meetingOpen didSet through
    // the bridge.
    var transferMeetingOpen = false
    func setTransferMeetingOpen(_ open: Bool) {
        if open == transferMeetingOpen { return }
        transferMeetingOpen = open
        updateSideBarLayout()
        transferHosting?.view.setNeedsLayout()
    }
    // Route-results page open (user 2026-12-17 "点击搜索
    // 进入新界面"): pushed by a successful transfer search,
    // hides the bar like the other secondary pages — except
    // while the route detail is on top of it, which keeps
    // the bar (2026-12-05 rule; see updateSideBarLayout).
    // Fed by the TransferStore's resultsOpen didSet through
    // the bridge.
    var transferResultsOpen = false
    func setTransferResultsOpen(_ open: Bool) {
        if open == transferResultsOpen { return }
        transferResultsOpen = open
        updateSideBarLayout()
        transferHosting?.view.setNeedsLayout()
    }
    // Notes editor/result page open (user 2026-12-05: 二级页
    // 不要底栏 — the 备忘录 editor and its result page hide
    // the bar; the gallery root keeps it). Fed by
    // NotesHostingController from NotesStore.editing;
    // updateSideBarLayout folds it into the bar's visibility.
    var notesSubPageOpen = false
    func setNotesSubPageOpen(_ open: Bool) {
        if open == notesSubPageOpen { return }
        notesSubPageOpen = open
        updateSideBarLayout()
    }
    // Station card open (user 2026-12-17: 站卡弹出时底栏
    // 自动隐藏，关卡恢复): either station card — the line-map
    // card (placeMapCard/hideMapCard) or the real-map sheet
    // (RealMapStore.selected via the bridge) — hides the tab
    // bar while it is up on the map tab; closing restores it.
    // Separate flags so one card closing cannot restore the
    // bar under the other.
    var lineMapCardOpen = false
    var realMapCardOpen = false
    func setLineMapCardOpen(_ open: Bool) {
        if open == lineMapCardOpen { return }
        lineMapCardOpen = open
        updateSideBarLayout()
    }
    func setRealMapCardOpen(_ open: Bool) {
        if open == realMapCardOpen { return }
        realMapCardOpen = open
        updateSideBarLayout()
    }
    func setRouteDetailOpenNative(_ open: Bool) {
        // 26H08 (native transfer): jump mode only exists because
        // the detail page jumped to the map, so the detail is
        // open by definition while it lasts. The web's frame
        // posts keep reporting ITS routeDetailOpen (always false
        // in native mode — the web detail never opens) and land
        // on the map tab after dismissNativeTransfer, which used
        // to flip this mirror false a beat after the jump: the
        // bar came back and the exit button vanished (user
        // 2026-11-29). Ignore `false` while mapJumpMode is on;
        // the legitimate closes (closeRouteDetail / city switch
        // / tab switch) all clear jump mode first.
        if !open && mapJumpMode { return }
        if open == routeDetailOpenNative { return }
        routeDetailOpenNative = open
        updateSideBarLayout()
        // 26G135 (item 4): the map exit button derives from
        // this flag — re-evaluate the map chrome the moment
        // it flips, not only on tab/jump signals.
        refreshMapTopChrome()
    }
    func placeTransfer(frame dict: [String: Any]) {
        lastTransferFrame = dict
        // Native Transfer page (26H08): the detail-open flag now
        // comes from the native store (the web detail never opens),
        // and no web transfer chrome is ever placed while the
        // native page is up — the web's frame posts must not
        // resurrect the card / search / action pills over it.
        if transferActive {
            setRouteDetailOpenNative(transferStore?.detailOpen ?? false)
            transferCard.isHidden = true
            transferSearchButton.isHidden = true
            hideActionButtons()
            departButton?.isHidden = true
            sortTabs.isHidden = true
            railButton?.isHidden = true
            airportButton?.isHidden = true
            cityAppButton?.isHidden = true
            return
        }
        setRouteDetailOpenNative(dict["detailOpen"] as? Bool == true)
        // 26E126: the route-detail page covers the transfer panel —
        // the native card / search button / action pills must hide
        // while the detail is open (user screenshot, 26E125: the
        // search card covered the detail page). The web re-posts
        // detailOpen with every frame report, so the state
        // re-asserts itself after tab switches.
        if dict["detailOpen"] as? Bool == true {
            transferCard.isHidden = true
            transferSearchButton.isHidden = true
            hideActionButtons()
            departButton?.isHidden = true // 26F128: the depart circle must not float over the detail page (it was missing from this list — the clipped-button screenshot).
            return
        }
        guard let f = dict["fields"] as? [String: Any],
              let s = dict["search"] as? [String: Any] else {
            transferCard.isHidden = true
            transferSearchButton.isHidden = true
            hideActionButtons()
            return
        }
        let fx = (f["x"] as? Double) ?? 0
        let fy = (f["y"] as? Double) ?? 0
        let fw = (f["width"] as? Double) ?? 0
        let fh = (f["height"] as? Double) ?? 0
        let sx = (s["x"] as? Double) ?? 0
        let sy = (s["y"] as? Double) ?? 0
        let sw = (s["width"] as? Double) ?? 0
        let sh = (s["height"] as? Double) ?? 0
        if fw > 0 && fh > 0 && currentTab == "transfer" {
            transferCard.frame = CGRect(x: fx + webOffset.x, y: fy + webOffset.y, width: fw, height: fh)
            transferCard.isHidden = false
            if let q = dict["fromQuery"] as? String, !fromField.isFirstResponder, fromField.text != q {
                fromField.text = q
            }
            if let q = dict["toQuery"] as? String, !toField.isFirstResponder, toField.text != q {
                toField.text = q
            }
            // 26E110 P: prefer the all-lines arrays (every line of
            // the picked station); fall back to the single line.
            // 26E121 G: the frame also carries the pinned line's key
            // (fromLine/toLine) so the pinned pill shows its check.
            if let lines = dict["fromLines"] as? [[String: Any]] {
                applyBadges(which: "from", lines: lines, pinnedKey: (dict["fromLine"] as? [String: Any])?["key"] as? String)
            } else {
                applyBadge(which: "from", line: dict["fromLine"] as? [String: Any])
            }
            if let lines = dict["toLines"] as? [[String: Any]] {
                applyBadges(which: "to", lines: lines, pinnedKey: (dict["toLine"] as? [String: Any])?["key"] as? String)
            } else {
                applyBadge(which: "to", line: dict["toLine"] as? [String: Any])
            }
            updateClearButtons()
            // 26H04: field text + clear visibility just synced and
            // the card frame is set — re-place the badge stacks
            // (line 1 vs line 2) against the current widths.
            layoutTransferBadges(which: "from")
            layoutTransferBadges(which: "to")
        } else {
            transferCard.isHidden = true
        }
        if sw > 0 && sh > 0 && currentTab == "transfer" {
            transferSearchButton.frame = CGRect(x: sx + webOffset.x, y: sy + webOffset.y, width: sw, height: sh)
            transferSearchButton.isHidden = false
            // Refresh the button colour here too (build 43): the colour
            // is set from currentCity, and placeTransfer runs every time
            // the web reports the frame (city switch, scroll, layout),
            // so the red/gold is always re-applied when the button shows.
            // The capsule radius is (re-)applied inside
            // updateTransferSearchStyle, after configuration = nil
            // (build 63 overflow fix) — do not set it here.
            updateTransferSearchStyle()
        } else {
            transferSearchButton.isHidden = true
        }
        // Quick-action row (same report): the transit label and
        // the nearby loading flag are cheap and ride every post;
        // the icon data URLs only arrive when the web posts a
        // changed one, so decode + cache only then, and only
        // re-apply the button contents when something changed.
        var actionsChanged = false
        if let label = dict["transitLabel"] as? String, label != actionTransitLabel {
            actionTransitLabel = label
            actionsChanged = true
        }
        if let loading = dict["nearbyLoading"] as? Bool, loading != actionNearbyLoading {
            actionNearbyLoading = loading
            actionsChanged = true
        }
        if let icon = dict["transitIcon"] as? String, icon != actionTransitIconURL {
            actionTransitIconURL = icon
            actionTransitIcon = decodeActionIcon(icon)
            actionsChanged = true
        }
        if let icon = dict["pinIcon"] as? String, icon != actionPinIconURL {
            actionPinIconURL = icon
            actionPinIcon = decodeActionIcon(icon)
            actionsChanged = true
        }
        if actionsChanged { refreshActionButtons() }
        if let a = dict["actions"] as? [String: Any] {
            let ax = (a["x"] as? Double) ?? 0
            let ay = (a["y"] as? Double) ?? 0
            let aw = (a["width"] as? Double) ?? 0
            let ah = (a["height"] as? Double) ?? 0
            if aw > 0 && ah > 0 && currentTab == "transfer" {
                // 26F132: the transit pill sizes to its content
                // (icon + full app name — "广州地铁官方APP" was
                // truncating to "广州地铁官…" in an equal third);
                // the other two split what remains. Clamped so a
                // very long name can never starve the row.
                let gap: CGFloat = 8
                let totalW = CGFloat(aw)
                var transitW = transitAppButton.sizeThatFits(CGSize(width: totalW, height: CGFloat(ah))).width
                transitW = min(max(transitW, 80), totalW * 0.55)
                let otherW = (totalW - transitW - gap * 2) / 2
                let widths: [CGFloat] = [transitW, otherW, otherW]
                let row: [UIButton] = [transitAppButton, nearbyStationsButton, applePayButton]
                var bx = CGFloat(ax) + webOffset.x
                for (i, btn) in row.enumerated() {
                    btn.frame = CGRect(x: bx, y: CGFloat(ay) + webOffset.y, width: widths[i], height: CGFloat(ah))
                    btn.isHidden = false
                    bx += widths[i] + gap
                }
            } else {
                hideActionButtons()
            }
        } else {
            hideActionButtons()
        }
    }

    func updateTransferVisibility() {
        // Native Transfer page (26H08): while it is up, every piece
        // of web transfer chrome stays hidden on every tab.
        if currentTab != "transfer" || transferActive {
            transferCard.isHidden = true
            transferSearchButton.isHidden = true
            hideActionButtons()
            departButton?.isHidden = true // 26E127 fix 11: the native depart button lives on the transfer tab only.
            view.endEditing(true)
        }
        // Dark-mode picker only lives on the settings tab.
        if currentTab != "more" {
            for btn in themeButtons { btn.isHidden = true }
            // 26E123 ⑤: the profile glass pieces live on the
            // settings tab too.
            hideProfileControls()
        }
    }

    // MARK: - Native Liquid Glass quick-action row (transfer page)

    // Glass button config for the quick-action pills: Liquid Glass
    // on iOS 26+, a filled capsule below (same pattern as the theme
    // picker's themeButtonConfig). The title font matches the web
    // row these pills replace (15px semibold) and imagePadding its
    // 6px icon gap; long app names truncate like the web row's
    // ellipsis.
    func actionButtonConfig() -> UIButton.Configuration {
        // 26F131 A2 (user 2026-11-26 "样式不像系统按钮" + "一卡通
        // 那几个要加玻璃"): genuine system buttons WITH the
        // Liquid Glass material. The 26F128 solid version was
        // already a UIButton, but a flat filled() capsule in a
        // custom solid colour (#e9e9ea / #1c1c1e) with no material
        // or depth cue read as a web pill, not a system button —
        // worst in dark mode, where #1c1c1e on a dark page is
        // nearly invisible as a control. iOS 26+ now uses
        // Configuration.glass() (system material + interactive
        // press feedback); below iOS 26 the filled solid capsule
        // stays. Scope: ONLY this row + the depart circle (A1) —
        // the search card, sort pills and profile page keep
        // their solid layered colours.
        var cfg: UIButton.Configuration
        if #available(iOS 26.0, *) {
            cfg = metroGlassButtonConfiguration()
        } else {
            cfg = UIButton.Configuration.filled()
            cfg.baseBackgroundColor = solidCardColor()
        }
        cfg.baseForegroundColor = .label
        cfg.cornerStyle = .capsule
        cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var a = attrs
            a.font = UIFont.systemFont(ofSize: 15, weight: .semibold)
            return a
        }
        cfg.imagePadding = 6
        cfg.titleLineBreakMode = .byTruncatingTail
        return cfg
    }

    func setupActionButtons() {
        transitAppButton = UIButton(type: .system)
        transitAppButton.configuration = actionButtonConfig()
        transitAppButton.translatesAutoresizingMaskIntoConstraints = true
        transitAppButton.isHidden = true
        transitAppButton.addTarget(self, action: #selector(transitAppButtonTapped), for: .touchUpInside)
        view.addSubview(transitAppButton)

        nearbyStationsButton = UIButton(type: .system)
        nearbyStationsButton.configuration = actionButtonConfig()
        nearbyStationsButton.translatesAutoresizingMaskIntoConstraints = true
        nearbyStationsButton.isHidden = true
        nearbyStationsButton.addTarget(self, action: #selector(nearbyStationsButtonTapped), for: .touchUpInside)
        view.addSubview(nearbyStationsButton)

        applePayButton = UIButton(type: .system)
        applePayButton.configuration = actionButtonConfig()
        applePayButton.translatesAutoresizingMaskIntoConstraints = true
        applePayButton.isHidden = true
        applePayButton.addTarget(self, action: #selector(applePayButtonTapped), for: .touchUpInside)
        view.addSubview(applePayButton)

        refreshActionButtons()
    }

    // The three taps run the EXACT code paths the web buttons used:
    // the transit tap calls the same native openTransitApp() the
    // web's openTransitApp post triggered; nearby calls
    // requestNearbyLocation(), the web's requestLocation post; Apple
    // Pay goes through openExternalURL with wallet://, the web's
    // openApplePay -> openExternal('wallet://') path.
    @objc func transitAppButtonTapped() {
        openTransitApp()
    }

    @objc func nearbyStationsButtonTapped() {
        requestNearbyLocation()
    }

    @objc func applePayButtonTapped() {
        openExternalURL(dict: ["url": "wallet://", "fallback": ""])
    }

    func hideActionButtons() {
        transitAppButton?.isHidden = true
        nearbyStationsButton?.isHidden = true
        applePayButton?.isHidden = true
    }

    // Re-apply the three pills' titles + icons from the cached
    // state. The transit label prefers the web's posted label (the
    // page's own transitLabel, in the page's language) and falls
    // back to the native LANG table keyed by currentCity; the
    // nearby pill gains the web row's 定位中… suffix while a
    // location fix is in flight.
    // 26E110 ghost fix (user screenshot, Dalian switch): the middle
    // pill showed a faint doubled 「附近」 after a city switch. Cause:
    // this ran on EVERY city switch (via refreshCityUI with the
    // STALE cached label, then again via placeTransfer with the new
    // one) and re-assigned a fresh configuration to all three pills
    // even when a pill's title + icon were byte-identical — a glass
    // UIButton treats each assignment as a content transition and
    // morphs the old/new content, which reads as a ghost on the
    // full-width middle title. Now: a pill is only re-configured
    // when its title or icon actually changed, and the swap is
    // applied without animation, so content lands in one frame.
    func refreshActionButtons() {
        guard transitAppButton != nil else { return }
        let tTitle = actionTransitLabel.isEmpty ? L("transit." + currentCity) : actionTransitLabel
        let nTitle = L("tr.nearby") + (actionNearbyLoading ? " " + L("tr.nearby.locating") : "")
        let aTitle = L("tr.applepay")
        UIView.performWithoutAnimation {
            if transitAppButton.configuration?.title != tTitle || transitAppButton.configuration?.image !== actionTransitIcon {
                var tcfg = transitAppButton.configuration ?? actionButtonConfig()
                tcfg.title = tTitle
                tcfg.image = actionTransitIcon
                transitAppButton.configuration = tcfg
            }
            if nearbyStationsButton.configuration?.title != nTitle || nearbyStationsButton.configuration?.image !== actionPinIcon {
                var ncfg = nearbyStationsButton.configuration ?? actionButtonConfig()
                ncfg.title = nTitle
                ncfg.image = actionPinIcon
                nearbyStationsButton.configuration = ncfg
            }
            if applePayButton.configuration?.title != aTitle {
                var acfg = applePayButton.configuration ?? actionButtonConfig()
                acfg.title = aTitle
                applePayButton.configuration = acfg
            }
        }
    }

    // Decode a "data:image/png;base64,..." icon the web posted and
    // render it at the web row's icon size: 22x22pt with the 5pt
    // corner radius of .tr-action-btn img. A straight resize of the
    // same artwork (never redrawn). An empty or invalid string —
    // cities whose icon the web itself renders label-only — yields
    // nil, so the pill shows just its title, like the web row.
    func decodeActionIcon(_ dataURL: String) -> UIImage? {
        guard let comma = dataURL.firstIndex(of: ",") else { return nil }
        let b64 = String(dataURL[dataURL.index(after: comma)...])
        guard let data = Data(base64Encoded: b64), let src = UIImage(data: data) else { return nil }
        let size = CGSize(width: 22, height: 22)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 5).addClip()
            src.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    func clearTransferFields() {
        fromField.text = ""
        toField.text = ""
        fromLineInfo = nil
        toLineInfo = nil
        applyBadge(which: "from", line: nil)
        applyBadge(which: "to", line: nil)
        updateClearButtons()
    }

    func updateTransferTint() {
        transferSwapButton.layer.borderColor = accentDark().cgColor
        transferSwapButton.tintColor = accentDark()
        updateTransferSearchStyle()
    }

    func updateTransferSearchStyle() {
        // Solid city colour (build 44, repainted build 55): the glass
        // configuration never showed the colour — UIButton.Configuration
        // .glass() ignored baseBackgroundColor (and tintColor) on
        // iOS 27.2, so the button stayed the default blue in
        // Shenyang/Shanghai through builds 42 and 43 ("按钮还是没改").
        // Build 44 used a filled() configuration, but its own capsule
        // background view can peek out past the button's rounded layer
        // (the white crescents the user still sees in build 51,
        // "还是溢出"). So paint the capsule with the button's own layer
        // instead: backgroundColor = city colour, cornerRadius = half
        // the height (set in placeTransfer), masksToBounds — the blue
        // itself IS the capsule, so nothing can overflow it.
        transferSearchButton.configuration = nil
        transferSearchButton.setTitle(L("tr.search"), for: .normal)
        transferSearchButton.setTitleColor(.white, for: .normal)
        transferSearchButton.titleLabel?.font = UIFont.systemFont(ofSize: 17, weight: .bold)
        transferSearchButton.backgroundColor = searchButtonColor()
        transferSearchButton.tintColor = .white
        // Capsule radius (build 63, user 2026-11-16 "颜色溢出"): the
        // radius MUST be set here, AFTER configuration = nil — clearing
        // the configuration resets the layer's corner radius, so the
        // solid background painted past the rounded ends even though
        // placeTransfer had set it (the build-55 fix was undone by
        // the ordering). bounds.height is the button's current height
        // (placeTransfer sets the frame before calling this); the
        // zero-height guard covers setup time, before any frame.
        if transferSearchButton.bounds.height > 0 {
            transferSearchButton.layer.cornerRadius = transferSearchButton.bounds.height / 2
        }
        transferSearchButton.clipsToBounds = true
        transferSearchButton.layer.masksToBounds = true
    }

    // Line badges: small pills with each line's colour + name (same
    // style as the web .tr-line-pick). lines is an array of
    // {name, color, text} with hex strings — ALL lines serving the
    // picked station, in the city's line order (26E110 P: an
    // interchange station shows every line, not just the one whose
    // suggestion row was tapped). An empty array hides all pills.
    // fromLineInfo/toLineInfo keep the FIRST line for the existing
    // single-line consumers (line-pick state).
    func applyBadges(which: String, lines: [[String: Any]], pinnedKey: String? = nil) {
        // 26E121 G: remember the pin per end; fromLineInfo follows
        // the pinned line when there is one (the swap path uses it),
        // else the first line as before.
        if which == "from" { fromPinnedKey = pinnedKey } else { toPinnedKey = pinnedKey }
        let pinnedLine = pinnedKey.flatMap { k in lines.first { ($0["key"] as? String) == k } }
        if which == "from" { fromLineInfo = pinnedLine ?? lines.first } else { toLineInfo = pinnedLine ?? lines.first }
        guard let stack = which == "from" ? fromBadgeStack : toBadgeStack else { return }
        // 26H02: the badge line (the stack's line-2 container in
        // makeTransferRow) collapses entirely when there are no
        // lines — no station picked, the row is single-line again,
        // mirroring the web .tr-field-lines v-if. 26H04: the
        // stack now lives on line 1 (after the field) whenever it
        // fits, so visibility is owned by layoutTransferBadges at
        // the end of this function — hiding stack.superview here
        // would hide line 1 itself once the stack has moved up.
        var pool = which == "from" ? fromBadges : toBadges
        while pool.count < lines.count {
            let b = makeTransferBadge(tag: which == "from" ? 0 : 1)
            pool.append(b)
            stack.addArrangedSubview(b)
        }
        if which == "from" { fromBadges = pool } else { toBadges = pool }
        for (i, b) in pool.enumerated() {
            guard i < lines.count,
                  let name = lines[i]["name"] as? String,
                  let colorHex = lines[i]["color"] as? String,
                  let bg = colorFromHex(colorHex) else {
                b.isHidden = true
                continue
            }
            let fg: UIColor
            if let textHex = lines[i]["text"] as? String, let c = colorFromHex(textHex) {
                fg = c
            } else {
                fg = .white
            }
            // 26E121 G: each pill remembers its line key (the tap
            // handler pins/unpins by key), and the PINNED line's
            // pill carries a ring in the pill's own text colour,
            // so the lock reads at a glance in the field,
            // mirroring the web badges' outline ring. (26H03:
            // the ✓ title prefix is gone — ring only, per user.)
            let key = lines[i]["key"] as? String
            b.accessibilityIdentifier = key
            let pinned = pinnedKey != nil && key != nil && key == pinnedKey
            // 26H03 (user 2026-11-29, 草桥 3 lines): with 3+ lines
            // the pills shrink (11pt, tighter insets) so ALL of
            // them fit the single badge row; 1-2 lines keep the
            // standard size. Set on every apply — the pool is
            // reused across stations. Mirrors the web
            // .tr-field-lines.many compact spec.
            let compact = lines.count >= 3
            b.titleLabel?.font = .systemFont(ofSize: compact ? 11 : 12, weight: .bold)
            b.contentEdgeInsets = UIEdgeInsets(top: 0, left: compact ? 4 : 6, bottom: 0, right: compact ? 4 : 6)
            b.setTitle(name, for: .normal)
            b.layer.borderWidth = pinned ? 2 : 0
            // 26H08: dark mode ring goes white (a dark text colour
            // vanished into the dark background; mirrors web).
            b.layer.borderColor = traitCollection.userInterfaceStyle == .dark ? UIColor.white.cgColor : fg.cgColor
            b.backgroundColor = bg
            b.setTitleColor(fg, for: .normal)
            b.isHidden = false
        }
        // 26H04: place the badge stack on the field's own line
        // when it fits, on line 2 when it does not.
        layoutTransferBadges(which: which)
    }

    // 26H04 (user 2026-11-29: 「还是把这个线路放到和文字统一
    // 水平面 当放不下的时候放到第二行」): the line badges sit on
    // the SAME row as the station name (line 1, right after the
    // field) and only drop to line 2 when dot + label + name text
    // + badges + clear would overflow the row — superseding the
    // 26H02 always-second-line rule (which existed because badges
    // squeezed the name field to ".."). The badge stack is
    // re-parented between line1 (index 3, before clear) and line2
    // (index 2) by measured widths; line2 hides whenever the
    // stack is up on line 1 or empty. Mirrors the web
    // .tr-field-col row-wrap so the web-reported card height
    // tracks. Called from applyBadges (badge set changed) and
    // placeTransfer (card frame / field text synced).
    func layoutTransferBadges(which: String) {
        guard let stack = which == "from" ? fromBadgeStack : toBadgeStack,
              let line = stack.superview as? UIStackView,
              let row = line.superview as? UIStackView,
              row.arrangedSubviews.count >= 2,
              let line1 = row.arrangedSubviews[0] as? UIStackView,
              let line2 = row.arrangedSubviews[1] as? UIStackView else { return }
        let field = which == "from" ? fromField : toField
        let clear = which == "from" ? fromClear : toClear
        let hasBadges = stack.arrangedSubviews.contains { !$0.isHidden }
        guard hasBadges else { line2.isHidden = true; return }
        // Row width: the card frame is set from the web rect just
        // before applyBadges runs, and bounds follow frame
        // synchronously; the row spans card - 16 (leading) - 56
        // (trailing, swap-button reserve). Fall back to the row's
        // own laid-out width when the card has no frame yet.
        let cardW = transferCard.bounds.width
        let rowW = cardW > 0 ? cardW - 72 : row.bounds.width
        guard rowW > 0 else { return }
        let labelW = line1.arrangedSubviews.count > 1 ? line1.arrangedSubviews[1].intrinsicContentSize.width : 30
        let font = field?.font ?? UIFont.systemFont(ofSize: 17, weight: .semibold)
        let textW = ((field?.text ?? "") as NSString).size(withAttributes: [.font: font]).width
        let badgesW = stack.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize).width
        let clearW: CGFloat = (clear?.isHidden == false) ? 22 + 10 : 0
        // dot 10 + spacing 10 + label + spacing 10 + name text +
        // spacing 10 + badges + clear (with its spacing).
        let needed = 10 + 10 + labelW + 10 + textW + 10 + badgesW + clearW
        if needed <= rowW {
            if stack.superview !== line1 {
                line1.insertArrangedSubview(stack, at: min(3, line1.arrangedSubviews.count))
            }
            line2.isHidden = true
        } else {
            if stack.superview !== line2 {
                line2.insertArrangedSubview(stack, at: min(2, line2.arrangedSubviews.count))
            }
            line2.isHidden = false
        }
    }

    // Single-line convenience (legacy posts / clears).
    func applyBadge(which: String, line: [String: Any]?) {
        applyBadges(which: which, lines: line.map { [$0] } ?? [], pinnedKey: line?["key"] as? String)
    }

    func updateClearButtons() {
        fromClear.isHidden = (fromField.text ?? "").isEmpty
        toClear.isHidden = (toField.text ?? "").isEmpty
    }

    func colorFromHex(_ hex: String) -> UIColor? {
        var h = hex.trimmingCharacters(in: .whitespaces)
        if h.hasPrefix("#") { h = String(h.dropFirst()) }
        if h.count == 3 {
            var out = ""
            for ch in h { out.append(ch); out.append(ch) }
            h = out
        }
        guard h.count == 6, let v = UInt32(h, radix: 16) else { return nil }
        return UIColor(red: CGFloat((v >> 16) & 0xff) / 255.0,
                       green: CGFloat((v >> 8) & 0xff) / 255.0,
                       blue: CGFloat(v & 0xff) / 255.0,
                       alpha: 1)
    }

    func jsString(_ s: String) -> String {
        var out = "'"
        for ch in s {
            switch ch {
            case "\\": out += "\\\\"
            case "'": out += "\\'"
            case "\"": out += "\\\""
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            default: out.append(ch)
            }
        }
        out += "'"
        return out
    }

    // MARK: - Transfer input actions + text field delegate

    @objc func transferFieldChanged(_ sender: UITextField) {
        let which = sender.tag == 0 ? "from" : "to"
        let text = sender.text ?? ""
        webView.evaluateJavaScript("window.metroApp && window.metroApp.setNativeQuery('\(which)', \(jsString(text)))", completionHandler: nil)
        updateClearButtons()
    }

    func textFieldDidBeginEditing(_ textField: UITextField) {
        // 26E124: the profile card's native nickname field.
        if let pf = profileNameField, textField === pf {
            webView.evaluateJavaScript("window.__profileNameFocus && window.__profileNameFocus(true)", completionHandler: nil)
            return
        }
        // 26H03: the suggestion panel's search field took focus
        // (from a card field, or by direct tap) — keep the panel
        // open on the same side; the card field's blur must not
        // hide it. (Identity check BEFORE the tag logic: this
        // field's tag is 0 and would otherwise read as 'from'.)
        if let sgf = suggestSearchField, textField === sgf {
            webView.evaluateJavaScript("window.metroApp && window.metroApp.suggestSearchFocus()", completionHandler: nil)
            return
        }
        let which = textField.tag == 0 ? "from" : "to"
        webView.evaluateJavaScript("window.metroApp && window.metroApp.setNativeFocus('\(which)')", completionHandler: nil)
    }

    func textFieldDidEndEditing(_ textField: UITextField) {
        // 26E124: the nickname field commits its text to the web
        // (profileNameDraft) and reports the focus release.
        if let pf = profileNameField, textField === pf {
            pushProfileName(textField.text ?? "")
            webView.evaluateJavaScript("window.__profileNameFocus && window.__profileNameFocus(false)", completionHandler: nil)
            return
        }
        webView.evaluateJavaScript("window.metroApp && window.metroApp.setNativeBlur()", completionHandler: nil)
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        // 26F130 (fold-in 8): Return on a native search field just
        // dismisses the keyboard — filtering is live on every edit.
        if let sf = stationsSearchField, textField === sf { textField.resignFirstResponder(); return true }
        if let tf = timetableSearchField, textField === tf { textField.resignFirstResponder(); return true }
        if let trf = trainsSearchField, textField === trf { textField.resignFirstResponder(); return true }
        if let rvf = reservedSearchField, textField === rvf { textField.resignFirstResponder(); return true }
        // 26E124: Done on the nickname field just resigns (the
        // transfer fields keep their search-on-return behaviour).
        if let pf = profileNameField, textField === pf {
            textField.resignFirstResponder()
            return true
        }
        textField.resignFirstResponder()
        transferSearchTapped()
        return true
    }

    @objc func transferLabelTapped(_ sender: UIButton) {
        let which = sender.tag == 0 ? "from" : "to"
        webView.evaluateJavaScript("window.metroApp && window.metroApp.openPick('\(which)')", completionHandler: nil)
    }

    @objc func transferSwapTapped() {
        let ft = fromField.text ?? ""
        fromField.text = toField.text
        toField.text = ft
        let fl = fromLineInfo
        fromLineInfo = toLineInfo
        toLineInfo = fl
        applyBadge(which: "from", line: fromLineInfo)
        applyBadge(which: "to", line: toLineInfo)
        updateClearButtons()
        webView.evaluateJavaScript("window.metroApp && window.metroApp.swapStations()", completionHandler: nil)
    }

    @objc func transferClearTapped(_ sender: UIButton) {
        let which = sender.tag == 0 ? "from" : "to"
        if which == "from" {
            fromField.text = ""
            applyBadge(which: "from", line: nil)
        } else {
            toField.text = ""
            applyBadge(which: "to", line: nil)
        }
        updateClearButtons()
        webView.evaluateJavaScript("window.metroApp && window.metroApp.clearStation('\(which)')", completionHandler: nil)
    }

    @objc func transferBadgeTapped(_ sender: UIButton) {
        let which = sender.tag == 0 ? "from" : "to"
        // 26E121 G: the pills are one per line now. Tapping the
        // PINNED pill unpins that end (back to by-station routing —
        // the pre-26E121 single-badge behaviour); tapping a
        // different pill moves the pin to that line. The web owns
        // the state: its clearLine / pinLine calls re-post the
        // frames, and the pills re-render with the check on the
        // right one. A pill without a key (legacy post) falls back
        // to the old clear.
        let key = sender.accessibilityIdentifier
        let pinned = which == "from" ? fromPinnedKey : toPinnedKey
        if let key = key, key != pinned {
            webView.evaluateJavaScript("window.metroApp && window.metroApp.pinLine('\(which)', \(jsString(key)))", completionHandler: nil)
        } else {
            webView.evaluateJavaScript("window.metroApp && window.metroApp.clearLine('\(which)')", completionHandler: nil)
        }
    }

    @objc func transferSearchTapped() {
        view.endEditing(true)
        webView.evaluateJavaScript("window.metroApp && window.metroApp.doSearch()", completionHandler: nil)
    }

    func updatePillVisibility() {
        let show = currentTab == "map" && !splashShowing && !whatsNewShowing && !PrivacyGate.shared.isShowing
        cityPill.isHidden = !show
        if !show { cityNameHintView?.isHidden = true }
        // Tools pill stays up in 地图 (MapKit) mode too
        // (user 2026-12-13: 切换为地图模式时快速定位失效 —
        // hiding the pill removed the locate button; locate /
        // reset now drive the real map in geo mode).
        mapToolsPill.isHidden = !show
        if show && mapGeoMode { view.bringSubviewToFront(mapToolsPill) }
        // 26A18: the cancel-trip button shares the pills'
        // chrome gates (its own trip-active term inside).
        refreshTripCancelButton()
        refreshMapTopChrome()
    }

    // 26F132: route-detail → map jump mode (the web posts
    // mapJumpMode when a detail segment tap jumps to the map).
    // The exit button shows only in this mode on the map tab,
    // and never while a sub-view back button owns the corner;
    // tapping it asks the web to return to the detail page.
    func setMapJumpMode(_ on: Bool) {
        mapJumpMode = on
        // 2026-12-01: a route-detail jump targets the WEB map
        // (route highlight) — the 地图 (MapKit) view mode
        // steps aside for it; the mode stays remembered.
        if on && realMapActive { dismissNativeRealMap() }
        // 26H08: entering jump mode implies the detail is open
        // underneath — re-assert the mirror in case a frame post
        // or a SwiftUI teardown write-back flipped it false in
        // the beat between the tabChanged dismissal and this
        // signal (the two posts are back-to-back, but the
        // hosting teardown runs inside the first handler).
        if on { setRouteDetailOpenNative(true) }
        refreshMapTopChrome()
        // 2026-12-09: trip-cancel 取消 hides while the X exit
        // shows — re-evaluate at jump-mode toggle time.
        refreshTripCancelButton()
        // 26G134: jump mode also owns the tab bar's hidden state
        // (detailHidesBar below) — settle it at toggle time
        // instead of leaving it to the next layout/trait pass.
        updateSideBarLayout()
    }
    func refreshMapTopChrome() {
        let backUp = subViewBackButton != nil && !subViewBackButton.isHidden
        // 26G135 (item 4, SECOND device failure of the exit
        // button — reworked, not tweaked): visibility now
        // derives ONLY from native-known state —
        // routeDetailOpenNative (fed by the web's detailOpen
        // frame reports; proven correct on device: the tab
        // bar hides from it via detailHidesBar) && currentTab
        // == "map". The old condition additionally required
        // the web's mapJumpMode signal AND !backUp. Why that
        // failed twice:
        //  - 26F132: mapJumpMode(true) arrives while the
        //    detail page's back button is still up (the web's
        //    subView(false) watcher post lands a tick later),
        //    so show computed false; the only later refresh on
        //    that path is the 0.45s fade completion in
        //    setSubChromeVisible(false), whose completion is
        //    guarded by subChromeClosing — if the fade is
        //    superseded, isHidden never flips, backUp stays
        //    true, and the button never shows.
        //  - 26G134: the added refresh lived in
        //    setSubViewBackButtonVisible, which is called ONLY
        //    by the appearance/language picker present/dismiss
        //    paths — never in the web subView close flow. Dead
        //    code for this symptom.
        // Dropping backUp is safe: on the map tab the sub-view
        // back button is never up (sub-views belong to the
        // more/timetable/transfer tabs; the chrome is
        // force-hidden on tab switch), and during the jump's
        // 0.45s fade the exit button is simply brought to
        // front over the fading button. mapJumpMode still
        // drives the tab bar (detailHidesBar) unchanged.
        // routeDetailOpenNative && currentTab == "map" can
        // only arise via the detail→map jump (the tab bar is
        // hidden while the detail is open, so the map tab
        // cannot be reached manually in that state).
        // 26H08 AMENDMENT: that last premise died when the
        // detail page got the floating capsule bar back — the
        // map tab CAN now be reached manually with the detail
        // open underneath, and that manual entry must not show
        // the exit button (user 2026-11-29: the plain map tab
        // stays untouched). mapJumpMode is back in the
        // condition; it is safe now because setMapJumpMode
        // re-runs this pass right after flipping the flag —
        // 26G135's killer was the stale backUp term, not the
        // jump signal itself.
        let show = ((routeDetailOpenNative && mapJumpMode)
            || stationMapJumpName != nil)
            && currentTab == "map" && !splashShowing && !whatsNewShowing && !PrivacyGate.shared.isShowing
        if let btn = mapExitButton {
            btn.isHidden = !show
            if show {
                // 26G136: re-apply the button's content at show
                // time. The 26F132–26G135 button never rendered
                // because updateMapExitButton() had no call
                // sites at all — a bare UIButton(type:.system)
                // with no image/configuration draws nothing.
                // Styling here makes the show path self-healing
                // even if some other path ever clears it.
                updateMapExitButton()
                view.bringSubviewToFront(btn)
            } else {
                // 26G140: deterministic hide — alpha and transform
                // reset alongside isHidden, so the button can
                // never linger as a faint glyph once jump mode
                // ends, on any tab (user 2026-11-28 「退出残影」).
                btn.alpha = 1
                btn.transform = .identity
            }
        }
        updateCityPillLeading()
    }

    @objc func mapExitTapped() {
        // Station-detail jump （在地图上查看）: X returns to
        // the station detail page it came from.
        if stationMapJumpName != nil {
            exitStationMapJump()
            return
        }
        // Geo 地图 jump (entered from the route detail's 地图
        // button, user 2026-12-13): the web never entered jump
        // mode, so exit natively — drop the real map, clear
        // the jump flag and land back on the 乘车 detail.
        if realMapActive {
            exitRealMapJumpToDetail()
            return
        }
        webView.evaluateJavaScript("window.metroApp && window.metroApp.exitMapJump()", completionHandler: nil)
    }

    // Shared exit for the geo 地图 jump: the shell's top-left
    // X and the real map's own top-right 取消 both land here
    // (user 2026-12-13: 「点击地图点取消回不到原页面」 —
    // 取消 only cleared the traced route and stayed on the
    // map). The detail state itself is untouched:
    // routeDetailOpenNative stayed true through the jump
    // (setRouteDetailOpenNative ignores `false` while
    // mapJumpMode is on) and presentNativeTransfer restores
    // store.detailOpen, so this returns to the route detail,
    // not the 乘车 home/list. Clearing mapJumpMode BEFORE
    // setWebTab keeps its jump-mode backstop from re-entering
    // setMapJumpMode(false) mid-switch.
    func exitRealMapJumpToDetail() {
        mapJumpMode = false
        dismissNativeRealMap()
        if let idx = tabKeys.firstIndex(of: "transfer") {
            syncTabSelection(idx)
            setWebTab(index: idx)
        }
        refreshMapTopChrome()
        refreshTripCancelButton()
        updateSideBarLayout()
    }

    // MARK: Station-detail → 地图 jump （在地图上查看， rebuilt
    // 2026-12-13, user 「重新做」)
    //
    // Full chain, no web line-map locate in between: switch
    // to the 线网地图 tab in 地图 (MapKit/高德 basemap) mode,
    // centre the station's coordinate, highlight its pin
    // (selected) and open the station card; the top-left X
    // returns to the station detail (its stack state is
    // untouched in StationsSearchStore). A station with no
    // coordinate falls back through realMapFocusFailed to
    // the web line-map locate / no-coordinate message.
    func enterStationMapJump(_ name: String) {
        stationMapJumpName = name
        mapGeoMode = true
        UserDefaults.standard.set(true, forKey: "metro-map-geo")
        syncMapGeoModeToWeb()
        if let idx = tabKeys.firstIndex(of: "map") {
            syncTabSelection(idx)
            setWebTab(index: idx)
        }
        // setWebTab presents the real map when geo mode is
        // remembered; make sure it is up and synced either
        // way before recording the focus.
        if realMapActive {
            realMapStore?.syncFromShell()
        } else {
            presentNativeRealMap()
        }
        cityPill.menu = cityMenu()
        updatePillVisibility()
        refreshMapTopChrome()
        refreshTripCancelButton()
        updateSideBarLayout()
        guard let store = realMapStore else {
            realMapFocusFailed(stationName: name)
            return
        }
        if !store.focusStation(name) {
            realMapFocusFailed(stationName: name)
        }
    }

    func exitStationMapJump() {
        stationMapJumpName = nil
        dismissNativeRealMap()
        if let idx = tabKeys.firstIndex(of: "stations") {
            syncTabSelection(idx)
            setWebTab(index: idx)
        }
        refreshMapTopChrome()
        refreshTripCancelButton()
        updateSideBarLayout()
    }
    // Styled like the neighbouring city pill (glass capsule on
    // iOS 26+, solid capsule below); refreshed with the rest of
    // the map chrome so the tint follows the city accent.
    func updateMapExitButton() {
        guard let btn = mapExitButton else { return }
        // Same app-theme pin as the city pill (see
        // refreshSolidChrome): this runs at show time, so the
        // glass variant is right even if no theme refresh has
        // landed since the last appearance flip. One button
        // serves both jumps (line map / real map), so the two
        // exits render identically by construction.
        btn.overrideUserInterfaceStyle = effectiveDarkResolved() ? .dark : .light
        let img = UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold))
        if #available(iOS 26.0, *) {
            var config = metroGlassButtonConfiguration()
            config.image = img
            config.baseForegroundColor = accentColor()
            config.cornerStyle = .capsule
            btn.configuration = config
        } else {
            btn.setImage(img, for: .normal)
            btn.tintColor = accentColor()
            btn.backgroundColor = solidCardColor()
            btn.applyAppleCorner(
                radius: DuoLayout.isDuoWindow ? 22 : 18)
        }
    }

    // 26A18: cancel-trip button styling — native glass capsule
    // (iOS 26+), solid capsule below; title is just 「取消」
    // (user 2026-12-05). Refreshed with the rest of the map
    // chrome so the tint follows the city accent and the
    // title follows the language.
    func updateTripCancelButton() {
        guard let btn = tripCancelButton else { return }
        let title = L("native.cancel")
        if #available(iOS 26.0, *) {
            var config = metroGlassButtonConfiguration()
            config.title = title
            config.baseForegroundColor = accentColor()
            config.cornerStyle = .capsule
            config.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 14, bottom: 6, trailing: 14)
            btn.configuration = config
        } else {
            btn.setTitle(title, for: .normal)
            btn.setTitleColor(accentColor(), for: .normal)
            btn.backgroundColor = solidCardColor()
            btn.applyAppleCorner(
                radius: DuoLayout.isDuoWindow ? 22 : 18)
            btn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 14, bottom: 6, right: 14)
        }
    }

    // 26A18: cancel-trip button visibility — only while a trip
    // runs and only on the line-map tab, under the same chrome
    // gates as the other top pills (splash / What's New /
    // privacy). Driven by the trip start/end posts
    // (syncTripRouteToWeb) and by updatePillVisibility.
    func refreshTripCancelButton() {
        guard let btn = tripCancelButton else { return }
        // Dedupe (user 2026-12-06: 「按钮重复了」): while the
        // real map page traces a route, its own top-right 取消
        // button is up — the shell's trip-cancel button hides
        // on that page only. With no route traced (or on the
        // web line map) it shows as before, so a running trip
        // can still be cancelled. Driven by the store's route
        // didSet via realMapRouteDidChange.
        let mapRouteShown = realMapActive && realMapStore?.route != nil
        // Dedupe (user 2026-12-09: 「按钮重复」): in map-jump
        // mode （配线图/线路图 from route detail) the X exit
        // button is already up at top-left — the 取消
        // trip-cancel capsule under the city pill duplicates
        // it, so it hides while the X shows (keep X only).
        let mapExitShown = (routeDetailOpenNative && mapJumpMode) || stationMapJumpName != nil
        let show = transferStore?.tripActive == true && currentTab == "map" && !mapRouteShown && !mapExitShown && !splashShowing && !whatsNewShowing && !PrivacyGate.shared.isShowing
        btn.isHidden = !show
        if show {
            // Self-healing show path, like the exit button
            // (26G136): re-apply content at show time.
            updateTripCancelButton()
            view.bringSubviewToFront(btn)
        } else {
            btn.alpha = 1
            btn.transform = .identity
        }
    }

    @objc func tripCancelTapped() {
        // B97: hide instantly, no press/layout bounce.
        if let btn = tripCancelButton {
            btn.layer.removeAllAnimations()
            UIView.performWithoutAnimation {
                btn.isHidden = true
                btn.alpha = 1
                btn.transform = .identity
            }
        }
        // Same semantics as the route-detail 退出行程 button
        // (TransferView trip.exit): ends the trip, which
        // clears the line-map route trace and ends the Live
        // Activity through the trip "end" post.
        transferStore?.exitPageTrip()
        // B24 backstop (user 2026-12-17: 取消行程的时候，关闭
        // 灵动岛和实时活动）: end the activity directly too, so
        // the island closes even if the store/bridge chain is
        // ever broken (store recreated, bridge nil). Idempotent
        // — ending with nothing running is a no-op.
        endTripActivity()
    }

    // Called when the web splash finishes (or the fallback timer fires):
    // reveal the native controls.
    // Pick the native splash poster for the current appearance:
    // the universal SplashST pair, the SplashIPad pair on iPad
    // landscape, the SplashIPadPortrait pair on iPad portrait
    // (user 2026-12-18), and the SplashDuoInnerPortrait pair on
    // unfolded Duo inner portrait (user 2026-12-18). The
    // launch-time pick reads the scene
    // resolution; the web's launch sequence reports themeState
    // from mounted() BEFORE it posts splashDone, so the handlers
    // call this while the splash is still up and the variant is
    // corrected in place.
    func refreshSplashImage() {
        guard splashShowing, let iv = splashImageView else { return }
        // Dark variant per splashDarkResolved() (26E109): this
        // session's web report once it lands; before that, the
        // scene-connection-time resolution (persisted mode + scene
        // trait) — NOT the raw persisted metro-dark flag, whose
        // staleness across appearance flips caused the one-frame
        // wrong-variant flash on cold start.
        let dark = splashDarkResolved()
        // Window size, not the (possibly sidebar-narrowed) view:
        // Duo outer (folded) is ~466x678pt — short side past any
        // regular iPhone (<=440pt) but under the unfolded inner
        // screen's 600pt+ short side, with a squarish aspect.
        // Unfolded Duo inner landscape uses the iPad poster pair
        // (user 2026-12-17: 内屏同iPad); inner portrait has its
        // own pair since 2026-12-18. Aspect-fill throughout.
        let winSize = view.window?.bounds.size ?? view.bounds.size
        let shortSide = min(winSize.width, winSize.height)
        let longSide = max(winSize.width, winSize.height)
        // Splash asset by window geometry + reserved
        // regions, not idiom: Duo inner short side
        // >= 600 with a hinge/vertical bar, outer
        // squarish 445-600, wide non-Duo is the iPad
        // poster pair.
        let duo = DuoLayout.isDuoWindow
        let duoInner = duo && shortSide >= 600
        let duoOuter = duo && shortSide > 445 && shortSide < 600
            && longSide > 0 && shortSide / longSide > 0.58
        let pad = !duo && shortSide >= 600
        let portrait = winSize.height >= winSize.width
        let name = (pad && portrait)
            ? (dark ? "SplashIPadPortraitDark" : "SplashIPadPortrait")
            : (duoInner && portrait)
                ? (dark ? "SplashDuoInnerPortraitDark"
                        : "SplashDuoInnerPortrait")
                : (pad || duoInner)
                    ? (dark ? "SplashIPadDark" : "SplashIPad")
                    : duoOuter
                        ? (dark ? "SplashDuoOuterDark" : "SplashDuoOuter")
                        : (dark ? "SplashSTDark" : "SplashST")
        // Loose .jpg in the bundle: UIImage(named:) can miss a
        // bare .jpg, so load by explicit path first.
        var image: UIImage?
        if let path = Bundle.main.path(forResource: name, ofType: "jpg") {
            image = UIImage(contentsOfFile: path)
        }
        if image == nil { image = UIImage(named: name) }
        iv.image = image
        iv.backgroundColor = dark
            ? UIColor(red: 10/255, green: 28/255, blue: 66/255, alpha: 1)
            : UIColor(red: 48/255, green: 111/255, blue: 224/255, alpha: 1)
    }

    func splashFinished() {
        guard splashShowing else { return }
        splashShowing = false
        hideNearbySmartSwitch()
        hideCellularSwitch(); hideWifiSwitch()
        // Fade the native splash out over 0.4s: the web overlay
        // underneath shows the same poster and fades in step,
        // so the poster crossfades straight into the main UI.
        if let splash = splashImageView {
            splashImageView = nil
            UIView.animate(withDuration: 0.4, animations: {
                splash.alpha = 0
            }, completion: { _ in
                splash.removeFromSuperview()
            })
        }
        // 26H08: first launch (or a policy bump) asks for privacy
        // consent before anything else — splash -> consent -> What's
        // New -> location/notification permissions -> main UI. The
        // chrome stays hidden through the same gate as the splash.
        if PrivacyGate.shared.needsConsent() {
            PrivacyGate.shared.presentConsent(on: self)
            return
        }
        // 26E125: if the web posted this build's What's New, show
        // the native page now — the chrome stays hidden until the
        // user confirms, exactly like the splash gate above.
        if pendingWhatsNew != nil {
            showWhatsNewPage()
            return
        }
        // Reveal the tab bar or the Duo sidebar, whichever the current
        // layout uses (build 63).
        updateSideBarLayout()
        updatePillVisibility()
        // Native Transfer page (26H08): the transfer tab is the
        // default tab — bring the native page up with the main UI.
        // The native Timetable / Search pages get the same reveal
        // (a cold-start deep link may have selected their tab).
        presentNativeTransferIfNeeded()
        presentNativeStationsSearchIfNeeded()
        presentNativeNotesIfNeeded()
        presentNativeRealMapIfNeeded()
        // 26E127 fix 8: first launch asks for location permission once, after the splash (and the What's New page, if any — that path returns above) and before the main interface is used.
        requestFirstLaunchLocation()
        checkNewServiceNotices()
    }

    // MARK: - First-launch What's New, native full-screen page (26E125)

    // Show the native What's New page: title + a scrollable body +
    // a confirm button pinned above the safe area. The body scrolls;
    // the button never moves, on any screen size — the 26E124 web
    // overlay's button sat at the bottom of its card, under the
    // native tab bar, and users could not enter the app. The page
    // covers the webView and every native control (added last, on
    // top); chrome stays hidden through the whatsNewShowing gate.
    // Liquid Glass for the What's New card (user 2026-12-02
    // "液态玻璃的更新内容卡片"): same parameters as the SwiftUI
    // NativeGlassCardBackground used by the map station card —
    // UIGlassEffect .regular on iOS 26+, ultra-thin material
    // below. This page is UIKit, so the effect view is the
    // counterpart of that modifier.
    func whatsNewGlassEffect() -> UIVisualEffect {
        metroGlassEffect()
    }

    func showWhatsNewPage() {
        guard let posted = pendingWhatsNew, !whatsNewShowing && !PrivacyGate.shared.isShowing else { return }
        whatsNewShowing = true
        pendingWhatsNew = nil
        var payload = posted
        if let pages = posted["pages"] as? [[String: Any]], let first = pages.first {
            payload = first
            whatsNewQueue = Array(pages.dropFirst())
        } else {
            whatsNewQueue = []
        }
        whatsNewCurrentStyle = payload["style"] as? String
        // Update notes: native SwiftUI Home-style sheet
        // (user 2026-12-17; UpdateNotesView.swift). The
        // welcome page below keeps its diagram hero.
        let dark = splashDarkResolved()
        let fg: UIColor = dark ? .white : .black
        let secondary: UIColor = dark
            ? UIColor(white: 1, alpha: 0.55)
            : UIColor(white: 0, alpha: 0.55)
        // Feature rows: structured items from the web payload,
        // falling back to the plain lines (bullet blocks split
        // into rows, icon picked by keyword) so an old payload
        // still renders in the new layout.
        func fallbackIcon(_ text: String) -> String {
            let pairs: [(String, String)] = [
                ("线路图", "map"), ("line map", "map"),
                ("换乘", "arrow.triangle.swap"), ("transfer", "arrow.triangle.swap"),
                ("票价", "ticket.fill"), ("fare", "ticket.fill"),
                ("首末", "clock"), ("first", "clock"),
                ("Siri", "waveform"),
                ("小组件", "square.grid.2x2"), ("widget", "square.grid.2x2"),
                ("灵动岛", "capsule"), ("Dynamic Island", "capsule"),
                ("资讯", "bell.badge"), ("news", "bell.badge"),
                ("车站", "mappin.and.ellipse"), ("station", "mappin.and.ellipse"),
                ("搜索", "magnifyingglass"), ("search", "magnifyingglass"),
            ]
            for (key, icon) in pairs where text.localizedCaseInsensitiveContains(key) { return icon }
            return "sparkles"
        }
        var items: [(icon: String, title: String, body: String)] = []
        if let raw = payload["items"] as? [[String: Any]], !raw.isEmpty {
            items = raw.map { (icon: ($0["icon"] as? String) ?? "sparkles",
                               title: ($0["title"] as? String) ?? "",
                               body: ($0["body"] as? String) ?? "") }
        } else {
            for line in (payload["lines"] as? [String]) ?? [] {
                for part in line.components(separatedBy: "\n") {
                    let text = part.trimmingCharacters(in: .whitespaces)
                    guard !text.isEmpty else { continue }
                    let clean = text.hasPrefix("•") || text.hasPrefix("·")
                        ? String(text.dropFirst()).trimmingCharacters(in: .whitespaces) : text
                    if clean.count <= 24 {
                        items.append((fallbackIcon(clean), clean, ""))
                    } else {
                        items.append((fallbackIcon(clean), "", clean))
                    }
                }
            }
        }
        // Welcome page (user 2026-12-17): user's track-layout
        // diagram hero + big title + blue capsule button.
        // Only the introduction page carries style "cardwall";
        // the update-notes page keeps the Home-style sheet below.
        if (payload["style"] as? String) == "cardwall" {
            // Pure white / black so the diagram artwork's own
            // background blends seamlessly into the page.
            let bg: UIColor = dark ? .black : .white
            let page = UIView()
            page.translatesAutoresizingMaskIntoConstraints = false
            page.backgroundColor = bg
            let wall = WhatsNewHeroImageView(dark: dark, fadeColor: bg)
            wall.translatesAutoresizingMaskIntoConstraints = false
            let heroTitle = UILabel()
            heroTitle.translatesAutoresizingMaskIntoConstraints = false
            heroTitle.text = (payload["heroTitle"] as? String)
                ?? (payload["title"] as? String) ?? ""
            heroTitle.font = .boldSystemFont(ofSize: 38)
            heroTitle.textColor = fg
            heroTitle.numberOfLines = 0
            let heroSubtitle = UILabel()
            heroSubtitle.translatesAutoresizingMaskIntoConstraints = false
            heroSubtitle.text = (payload["subtitle"] as? String) ?? ""
            heroSubtitle.font = .systemFont(ofSize: 17)
            heroSubtitle.textColor = secondary
            heroSubtitle.numberOfLines = 0
            heroSubtitle.isHidden = (heroSubtitle.text ?? "").isEmpty
            let heroFootnote = UILabel()
            heroFootnote.translatesAutoresizingMaskIntoConstraints = false
            heroFootnote.text = (payload["footnote"] as? String) ?? ""
            heroFootnote.font = .systemFont(ofSize: 13)
            heroFootnote.textColor = secondary
            heroFootnote.numberOfLines = 0
            heroFootnote.isHidden = (heroFootnote.text ?? "").isEmpty
            let heroButton = UIButton(type: .system)
            heroButton.translatesAutoresizingMaskIntoConstraints = false
            heroButton.setTitle((payload["confirm"] as? String) ?? "", for: .normal)
            heroButton.titleLabel?.font = .systemFont(ofSize: 18, weight: .semibold)
            heroButton.setTitleColor(.white, for: .normal)
            heroButton.backgroundColor = UIColor(red: 0.05, green: 0.55, blue: 1.0, alpha: 1)
            heroButton.layer.cornerRadius = 29
            heroButton.addTarget(self, action: #selector(dismissWhatsNewPage), for: .touchUpInside)
            page.addSubview(wall)
            page.addSubview(heroTitle)
            page.addSubview(heroSubtitle)
            page.addSubview(heroFootnote)
            page.addSubview(heroButton)
            view.addSubview(page)
            view.bringSubviewToFront(page)
            let columnWidth = heroTitle.widthAnchor.constraint(equalTo: page.widthAnchor, constant: -56)
            columnWidth.priority = .defaultHigh
            columnWidth.isActive = true
            // Reference layout (user 2026-12-17): diagram fills
            // the whole screen and fades out at the bottom;
            // title / subtitle / blue 开始 button anchor to
            // the bottom over the faded ground.
            NSLayoutConstraint.activate([
                page.topAnchor.constraint(equalTo: view.topAnchor),
                page.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                page.trailingAnchor.constraint(equalTo: view.trailingAnchor),
                page.bottomAnchor.constraint(equalTo: view.bottomAnchor),
                wall.topAnchor.constraint(equalTo: page.topAnchor),
                wall.leadingAnchor.constraint(equalTo: page.leadingAnchor),
                wall.trailingAnchor.constraint(equalTo: page.trailingAnchor),
                wall.bottomAnchor.constraint(equalTo: page.bottomAnchor),
                heroTitle.leadingAnchor.constraint(greaterThanOrEqualTo: page.leadingAnchor, constant: 28),
                heroTitle.trailingAnchor.constraint(lessThanOrEqualTo: page.trailingAnchor, constant: -28),
                heroTitle.centerXAnchor.constraint(equalTo: page.centerXAnchor),
                heroTitle.widthAnchor.constraint(lessThanOrEqualToConstant: 680),
                heroTitle.bottomAnchor.constraint(equalTo: heroSubtitle.topAnchor, constant: -14),
                heroSubtitle.leadingAnchor.constraint(equalTo: heroTitle.leadingAnchor),
                heroSubtitle.trailingAnchor.constraint(equalTo: heroTitle.trailingAnchor),
                heroSubtitle.bottomAnchor.constraint(equalTo: heroFootnote.isHidden
                    ? heroButton.topAnchor : heroFootnote.topAnchor, constant: -24),
                heroFootnote.leadingAnchor.constraint(equalTo: heroTitle.leadingAnchor),
                heroFootnote.trailingAnchor.constraint(equalTo: heroTitle.trailingAnchor),
                heroFootnote.bottomAnchor.constraint(equalTo: heroButton.topAnchor, constant: -14),
                heroButton.leadingAnchor.constraint(equalTo: heroTitle.leadingAnchor),
                heroButton.trailingAnchor.constraint(equalTo: heroTitle.trailingAnchor),
                heroButton.bottomAnchor.constraint(equalTo: page.safeAreaLayoutGuide.bottomAnchor, constant: -20),
                heroButton.heightAnchor.constraint(equalToConstant: 58)
            ])
            whatsNewView = page
            return
        }
        let root = UpdateNotesView(
            title: (payload["title"] as? String) ?? "",
            subtitle: (payload["subtitle"] as? String) ?? "",
            items: items.map {
                UpdateNotesItem(icon: $0.icon, title: $0.title, body: $0.body)
            },
            footnote: (payload["footnote"] as? String) ?? "",
            confirmTitle: (payload["confirm"] as? String) ?? "",
            dark: dark,
            onConfirm: { [weak self] in self?.dismissWhatsNewPage() }
        )
        let hosting = UIHostingController(rootView: root)
        hosting.view.translatesAutoresizingMaskIntoConstraints = false
        hosting.view.backgroundColor = dark ? .black : .systemGray5
        addChild(hosting)
        view.addSubview(hosting.view)
        hosting.didMove(toParent: self)
        view.bringSubviewToFront(hosting.view)
        NSLayoutConstraint.activate([
            hosting.view.topAnchor.constraint(equalTo: view.topAnchor),
            hosting.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hosting.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            hosting.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        whatsNewHosting = hosting
        whatsNewView = hosting.view
    }

    func removeWhatsNewPageView() {
        if let hosting = whatsNewHosting {
            hosting.willMove(toParent: nil)
            hosting.view.removeFromSuperview()
            hosting.removeFromParent()
            whatsNewHosting = nil
        } else {
            whatsNewView?.removeFromSuperview()
        }
        whatsNewView = nil
    }

    // Confirm: record the seen build in the web store (the same key
    // the 26E124 confirm wrote), then reveal the app.
    @objc func dismissWhatsNewPage() {
        guard whatsNewShowing else { return }
        // Welcome page completed: never show it again on update
        // (first install only, user 2026-12-17).
        let wasWelcome = whatsNewCurrentStyle == "cardwall"
        if wasWelcome {
            UserDefaults.standard.set(true, forKey: "metro-welcomeSeen")
        }
        whatsNewCurrentStyle = nil
        // B53 (user 2026-12-17): on exactly iOS 26, the page
        // after the welcome page offers a button to turn off
        // PART of the Liquid Glass (the numerous minute
        // circles) for smoothness. iOS 27 does not lag and
        // iOS below 26 has no such glass — both skip this
        // page entirely and are unchanged. Asked once; the
        // choice stays reversible in Settings > Appearance
        // > Liquid Glass (iOS 26 only).
        if wasWelcome, GlassSettings.isIOS26,
           !UserDefaults.standard.bool(forKey: "metro-glass-partial-asked") {
            UserDefaults.standard.set(true, forKey: "metro-glass-partial-asked")
            removeWhatsNewPageView()
            showPartialGlassPage()
            return
        }
        continueWhatsNewFlow()
    }

    /// iOS 26 partial-glass offer page (see dismissWhatsNewPage).
    /// whatsNewShowing stays true, so chrome stays hidden and
    /// the update-notes page / permissions step still follow.
    func showPartialGlassPage() {
        let dark = splashDarkResolved()
        let fg: UIColor = dark ? .white : .black
        let secondary: UIColor = dark
            ? UIColor(white: 1, alpha: 0.55)
            : UIColor(white: 0, alpha: 0.55)
        let page = UIView()
        page.translatesAutoresizingMaskIntoConstraints = false
        page.backgroundColor = dark ? .black : .white
        let title = UILabel()
        title.translatesAutoresizingMaskIntoConstraints = false
        title.text = L("glass.partial.title")
        title.font = .boldSystemFont(ofSize: 32)
        title.textColor = fg
        title.numberOfLines = 0
        let desc = UILabel()
        desc.translatesAutoresizingMaskIntoConstraints = false
        desc.text = L("glass.partial.desc")
        desc.font = .systemFont(ofSize: 17)
        desc.textColor = secondary
        desc.numberOfLines = 0
        let offButton = UIButton(type: .system)
        offButton.translatesAutoresizingMaskIntoConstraints = false
        offButton.setTitle(L("glass.partial.off"), for: .normal)
        offButton.titleLabel?.font = .systemFont(ofSize: 18, weight: .semibold)
        offButton.setTitleColor(.white, for: .normal)
        offButton.backgroundColor = UIColor(red: 0.05, green: 0.55, blue: 1.0, alpha: 1)
        offButton.layer.cornerRadius = 29
        offButton.addTarget(self, action: #selector(partialGlassOffTapped), for: .touchUpInside)
        let keepButton = UIButton(type: .system)
        keepButton.translatesAutoresizingMaskIntoConstraints = false
        keepButton.setTitle(L("glass.partial.keep"), for: .normal)
        keepButton.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
        keepButton.setTitleColor(UIColor(red: 0.05, green: 0.55, blue: 1.0, alpha: 1), for: .normal)
        keepButton.addTarget(self, action: #selector(partialGlassKeepTapped), for: .touchUpInside)
        page.addSubview(title)
        page.addSubview(desc)
        page.addSubview(offButton)
        page.addSubview(keepButton)
        view.addSubview(page)
        view.bringSubviewToFront(page)
        let columnWidth = title.widthAnchor.constraint(equalTo: page.widthAnchor, constant: -56)
        columnWidth.priority = .defaultHigh
        columnWidth.isActive = true
        NSLayoutConstraint.activate([
            page.topAnchor.constraint(equalTo: view.topAnchor),
            page.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            page.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            page.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            title.leadingAnchor.constraint(greaterThanOrEqualTo: page.leadingAnchor, constant: 28),
            title.trailingAnchor.constraint(lessThanOrEqualTo: page.trailingAnchor, constant: -28),
            title.centerXAnchor.constraint(equalTo: page.centerXAnchor),
            title.widthAnchor.constraint(lessThanOrEqualToConstant: 680),
            title.bottomAnchor.constraint(equalTo: desc.topAnchor, constant: -14),
            desc.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            desc.trailingAnchor.constraint(equalTo: title.trailingAnchor),
            desc.bottomAnchor.constraint(equalTo: offButton.topAnchor, constant: -28),
            offButton.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            offButton.trailingAnchor.constraint(equalTo: title.trailingAnchor),
            offButton.bottomAnchor.constraint(equalTo: keepButton.topAnchor, constant: -8),
            offButton.heightAnchor.constraint(equalToConstant: 58),
            keepButton.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            keepButton.trailingAnchor.constraint(equalTo: title.trailingAnchor),
            keepButton.bottomAnchor.constraint(equalTo: page.safeAreaLayoutGuide.bottomAnchor, constant: -20),
            keepButton.heightAnchor.constraint(equalToConstant: 50)
        ])
        whatsNewView = page
    }

    @objc func partialGlassOffTapped() {
        GlassSettings.partialOff = true
        removeWhatsNewPageView()
        continueWhatsNewFlow()
    }

    @objc func partialGlassKeepTapped() {
        removeWhatsNewPageView()
        continueWhatsNewFlow()
    }

    func continueWhatsNewFlow() {
        // Next popup page (introduction -> update notes): swap the
        // card without recording the seen build or revealing the
        // app; only the last page's confirm does that below.
        if !whatsNewQueue.isEmpty {
            let next = whatsNewQueue.removeFirst()
            removeWhatsNewPageView()
            whatsNewShowing = false
            pendingWhatsNew = next
            showWhatsNewPage()
            return
        }
        whatsNewShowing = false
        // Write the RUNNING train build (MetroTrainBuild), matching the
        // value injected as window._metroBuildVersion — a
        // hard-coded literal here is what silently killed the
        // popup after the last version bump.
        let buildVersion = Bundle.main.infoDictionary?["MetroTrainBuild"] as? String ?? SettingsData.fallbackBuild
        let buildEscaped = buildVersion.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "'", with: "\\'")
        UserDefaults.standard.set(true, forKey: "metro-welcomeSeen")
        webView.evaluateJavaScript("try{localStorage.setItem('metro-lastSeenVersion','\(buildEscaped)')}catch(e){}", completionHandler: nil)
        removeWhatsNewPageView()
        // 26H08: in the first-launch flow the permission step comes
        // after the update notes, before the main UI is revealed.
        if PrivacyGate.shared.firstFlowActive {
            PrivacyGate.shared.presentPermissions(on: self)
            return
        }
        updateSideBarLayout()
        updatePillVisibility()
        presentNativeTransferIfNeeded()
        presentNativeStationsSearchIfNeeded()
        presentNativeNotesIfNeeded()
        presentNativeRealMapIfNeeded()
        // 26E127 fix 8: the What's New page was in front of the splash — the first-launch location ask goes here, after it is dismissed.
        requestFirstLaunchLocation()
        checkNewServiceNotices()
    }

    // MARK: - New service-notice card (2026-12-12, user)

    @objc func checkNewServiceNoticesOnActive() {
        checkNewServiceNotices()
    }

    /// Entering the app: fetch the service-alerts feed (the same
    /// file 信息通知 reads) and, if the current city has notices
    /// never shown here, push them as a bottom card. Other
    /// cities' notices never pop and are not marked seen, so
    /// switching city and re-entering still surfaces that city's
    /// new ones. The first successful check only seeds the seen
    /// set — the existing backlog is not "new".
    func checkNewServiceNotices() {
        // 资讯自动刷新 off: no automatic notice fetch on entry
        // (the 信息通知 page's manual refresh still works).
        guard SettingsStore.infoRefreshEnabled else { return }
        guard !splashShowing, !whatsNewShowing, !PrivacyGate.shared.isShowing,
              noticeCardView == nil, !noticeCheckInFlight else { return }
        if let last = noticeLastCheckAt, Date().timeIntervalSince(last) < 60 { return }
        noticeLastCheckAt = Date()
        noticeCheckInFlight = true
        let city = currentCity
        Task { [weak self] in
            let alerts = await fetchBranchJSON([NoticeAlertItem].self,
                                               path: "web/service-alerts.json",
                                               forceRefresh: true)
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.noticeCheckInFlight = false
                guard let alerts = alerts else { return }
                func seenID(_ a: NoticeAlertItem) -> String {
                    a.city + "|" + a.title + "|" + a.from + "|" + a.body
                }
                let defaults = UserDefaults.standard
                guard let seenList = defaults.stringArray(forKey: "metro-notice-seen-ids") else {
                    defaults.set(alerts.map(seenID), forKey: "metro-notice-seen-ids")
                    return
                }
                let seen = Set(seenList)
                let today = NoticeView.todayString()
                let fresh = alerts
                    .filter { $0.city == city && ($0.to == nil || $0.to! >= today) && !seen.contains(seenID($0)) }
                    .sorted { ($0.published ?? $0.from) > ($1.published ?? $1.from) }
                guard !fresh.isEmpty else { return }
                // The fetch raced a gate (splash / What's New /
                // privacy came back, or the city changed): leave
                // them unseen for the next entry instead of
                // stacking over a gate or showing the wrong city.
                guard !self.splashShowing, !self.whatsNewShowing,
                      !PrivacyGate.shared.isShowing, self.noticeCardView == nil,
                      self.currentCity == city else { return }
                self.showServiceNoticeCard(fresh, ids: fresh.map(seenID))
            }
        }
    }

    func showServiceNoticeCard(_ items: [NoticeAlertItem], ids: [String]) {
        noticeCardPendingIDs = ids
        let dark = splashDarkResolved()
        let fg: UIColor = dark ? .white : .black
        let overlay = UIView()
        overlay.translatesAutoresizingMaskIntoConstraints = false
        overlay.backgroundColor = UIColor.black.withAlphaComponent(0.35)
        overlay.alpha = 0
        overlay.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(dismissServiceNoticeCard)))
        let card = UIVisualEffectView(effect: nil)
        card.backgroundColor = .secondarySystemGroupedBackground
        card.translatesAutoresizingMaskIntoConstraints = false
        card.layer.cornerRadius = 20
        card.clipsToBounds = true
        card.alpha = 0
        card.transform = CGAffineTransform(translationX: 0, y: 24)
        // Swallow taps so they do not fall through to the scrim.
        card.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(serviceNoticeCardTapped)))
        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = L("city." + currentCity) + " · " + L("notice.newTitle")
        titleLabel.font = .boldSystemFont(ofSize: 20)
        titleLabel.textColor = fg
        titleLabel.numberOfLines = 0
        let closeButton = UIButton(type: .system)
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        closeButton.tintColor = .secondaryLabel
        closeButton.addTarget(self, action: #selector(dismissServiceNoticeCard), for: .touchUpInside)
        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        let stack = UIStackView()
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 14
        let today = NoticeView.todayString()
        for (index, a) in items.enumerated() {
            if index > 0 {
                let divider = UIView()
                divider.translatesAutoresizingMaskIntoConstraints = false
                divider.backgroundColor = UIColor.separator
                divider.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
                stack.addArrangedSubview(divider)
            }
            let itemStack = UIStackView()
            itemStack.axis = .vertical
            itemStack.spacing = 4
            let meta = UILabel()
            meta.numberOfLines = 0
            var metaText = L("alerts.type." + a.type)
            if a.from > today { metaText += " · " + L("alerts.soon") }
            metaText += "  " + (a.to == nil ? a.from : a.from + " – " + a.to!)
            if let lines = a.lines, !lines.isEmpty {
                metaText += "  " + lines.joined(separator: " / ")
            }
            meta.text = metaText
            meta.font = .boldSystemFont(ofSize: 13)
            meta.textColor = accentColor()
            itemStack.addArrangedSubview(meta)
            let itemTitle = UILabel()
            itemTitle.numberOfLines = 0
            itemTitle.text = a.title
            itemTitle.font = .boldSystemFont(ofSize: 17)
            itemTitle.textColor = fg
            itemStack.addArrangedSubview(itemTitle)
            let itemBody = UILabel()
            itemBody.numberOfLines = 0
            itemBody.text = a.body
            itemBody.font = .systemFont(ofSize: 15)
            itemBody.textColor = .secondaryLabel
            itemStack.addArrangedSubview(itemBody)
            if let source = a.source {
                let sourceLabel = UILabel()
                sourceLabel.numberOfLines = 0
                sourceLabel.text = L("alerts.source").replacingOccurrences(of: "{s}", with: source)
                sourceLabel.font = .systemFont(ofSize: 13)
                sourceLabel.textColor = .secondaryLabel
                itemStack.addArrangedSubview(sourceLabel)
            }
            stack.addArrangedSubview(itemStack)
        }
        scroll.addSubview(stack)
        let viewAllButton = UIButton(type: .system)
        viewAllButton.translatesAutoresizingMaskIntoConstraints = false
        viewAllButton.setTitle(L("notice.viewAll"), for: .normal)
        viewAllButton.titleLabel?.font = .boldSystemFont(ofSize: 17)
        viewAllButton.backgroundColor = UIColor.systemBlue.withAlphaComponent(0.12)
        viewAllButton.layer.cornerRadius = 14
        viewAllButton.addTarget(self, action: #selector(serviceNoticeViewAllTapped), for: .touchUpInside)
        let confirmButton = UIButton(type: .system)
        confirmButton.translatesAutoresizingMaskIntoConstraints = false
        confirmButton.setTitle(L("wn.confirm"), for: .normal)
        confirmButton.titleLabel?.font = .boldSystemFont(ofSize: 17)
        confirmButton.setTitleColor(.white, for: .normal)
        confirmButton.backgroundColor = .systemBlue
        confirmButton.layer.cornerRadius = 14
        confirmButton.addTarget(self, action: #selector(dismissServiceNoticeCard), for: .touchUpInside)
        card.contentView.addSubview(titleLabel)
        card.contentView.addSubview(closeButton)
        card.contentView.addSubview(scroll)
        card.contentView.addSubview(viewAllButton)
        card.contentView.addSubview(confirmButton)
        overlay.addSubview(card)
        view.addSubview(overlay)
        view.bringSubviewToFront(overlay)
        NSLayoutConstraint.activate([
            overlay.topAnchor.constraint(equalTo: view.topAnchor),
            overlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            overlay.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            overlay.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            card.leadingAnchor.constraint(greaterThanOrEqualTo: overlay.leadingAnchor, constant: 16),
            card.trailingAnchor.constraint(lessThanOrEqualTo: overlay.trailingAnchor, constant: -16),
            card.bottomAnchor.constraint(equalTo: overlay.safeAreaLayoutGuide.bottomAnchor, constant: -16),
            card.topAnchor.constraint(greaterThanOrEqualTo: overlay.safeAreaLayoutGuide.topAnchor, constant: 16),
            card.widthAnchor.constraint(lessThanOrEqualToConstant: 560),
            card.centerXAnchor.constraint(equalTo: overlay.centerXAnchor),
            titleLabel.topAnchor.constraint(equalTo: card.contentView.topAnchor, constant: 20),
            titleLabel.leadingAnchor.constraint(equalTo: card.contentView.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(equalTo: closeButton.leadingAnchor, constant: -8),
            closeButton.topAnchor.constraint(equalTo: card.contentView.topAnchor, constant: 16),
            closeButton.trailingAnchor.constraint(equalTo: card.contentView.trailingAnchor, constant: -16),
            closeButton.widthAnchor.constraint(equalToConstant: 32),
            closeButton.heightAnchor.constraint(equalToConstant: 32),
            scroll.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 12),
            scroll.leadingAnchor.constraint(equalTo: card.contentView.leadingAnchor, constant: 20),
            scroll.trailingAnchor.constraint(equalTo: card.contentView.trailingAnchor, constant: -20),
            scroll.heightAnchor.constraint(lessThanOrEqualToConstant: 420),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            stack.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
            viewAllButton.topAnchor.constraint(equalTo: scroll.bottomAnchor, constant: 16),
            viewAllButton.leadingAnchor.constraint(equalTo: card.contentView.leadingAnchor, constant: 20),
            viewAllButton.bottomAnchor.constraint(equalTo: card.contentView.bottomAnchor, constant: -20),
            viewAllButton.heightAnchor.constraint(equalToConstant: 50),
            confirmButton.topAnchor.constraint(equalTo: viewAllButton.topAnchor),
            confirmButton.leadingAnchor.constraint(equalTo: viewAllButton.trailingAnchor, constant: 12),
            confirmButton.trailingAnchor.constraint(equalTo: card.contentView.trailingAnchor, constant: -20),
            confirmButton.bottomAnchor.constraint(equalTo: viewAllButton.bottomAnchor),
            confirmButton.heightAnchor.constraint(equalToConstant: 50),
            confirmButton.widthAnchor.constraint(equalTo: viewAllButton.widthAnchor)
        ])
        // Phone: full width minus margins; wide screens cap at
        // 560 above and centre.
        let cardWidth = card.widthAnchor.constraint(equalTo: overlay.widthAnchor, constant: -32)
        cardWidth.priority = UILayoutPriority(999)
        cardWidth.isActive = true
        noticeCardView = overlay
        UIView.animate(withDuration: 0.3, delay: 0, options: [.curveEaseOut]) {
            overlay.alpha = 1
            card.alpha = 1
            card.transform = .identity
        }
    }

    @objc func serviceNoticeCardTapped() {}

    /// Dismissing (知道了 / ✕ / scrim tap) marks the shown
    /// notices seen, so they never pop again; killing the app
    /// with the card up leaves them unseen for the next entry.
    @objc func dismissServiceNoticeCard() {
        guard let overlay = noticeCardView else { return }
        noticeCardView = nil
        let defaults = UserDefaults.standard
        var seen = defaults.stringArray(forKey: "metro-notice-seen-ids") ?? []
        for id in noticeCardPendingIDs where !seen.contains(id) { seen.append(id) }
        noticeCardPendingIDs = []
        defaults.set(seen, forKey: "metro-notice-seen-ids")
        UIView.animate(withDuration: 0.25, animations: { overlay.alpha = 0 }) { _ in
            overlay.removeFromSuperview()
        }
    }

    @objc func serviceNoticeViewAllTapped() {
        dismissServiceNoticeCard()
        pendingSettingsRoute = .notice
        if currentTab == "more" {
            presentNativeSettings()
        } else if let idx = tabKeys.firstIndex(of: "more") {
            setWebTab(index: idx)
        }
    }

    // MARK: - Search Conditions screen (build 65; wired in place
    // of the build-34 time picker, build 77)

    // The top-right 现在出发 label (web) asks the native shell for the
    // search-conditions screen: a full-screen native Apple UI page
    // (SearchConditionsViewController) with 出发 / 到达 / 首班车 /
    // 末班车, a date+time picker, a 交通卡 / 现金 row, and 现在出发 /
    // 完成. It replaces the old simple time-picker sheet (build 34),
    // whose code is removed entirely below — there is now only one
    // picker reachable.
    // The chosen mode/date/time/payment comes back through onDone.
    // NOTE: window.metroApp.applySearchConditions(...) exists on the
    // web side (build 77) and handles now/depart/arrive/first/last
    // plus payment and date. The old setDepartTime(t) fallback was
    // removed — it would have treated an arrive-by time as a
    // departure time. The payment choice never changes fares (no
    // verified card-vs-cash discount rule) and is remembered locally.
    func presentSearchConditions(current: String?, date: String? = nil) {
        let vc = SearchConditionsViewController()
        vc.labels = [
            "search.title": L("search.title"),
            "tr.depart": L("tr.depart"),
            "tr.arrive": L("tr.arrive"),
            "search.first": L("search.first"),
            "search.last": L("search.last"),
            "search.card": L("search.card"),
            "search.cash": L("search.cash"),
            "search.avoidOut": L("search.avoidOut"),
            "search.mode": L("search.mode"),
            "search.departSub": L("search.departSub"),
            "search.arriveSub": L("search.arriveSub"),
            "search.departTime": L("search.departTime"),
            "search.arriveTime": L("search.arriveTime"),
            "search.date": L("search.date"),
            "search.special": L("search.special"),
            "search.firstSub": L("search.firstSub"),
            "search.lastSub": L("search.lastSub"),
            "search.payment": L("search.payment"),
            "search.avoidOutSub": L("search.avoidOutSub"),
            "search.nowSub": L("search.nowSub"),
            "search.applepay": L("search.applepay"),
            "search.applepay.unavailable.title": L("search.applepay.unavailable.title"),
            "search.applepay.unavailable.message": L("search.applepay.unavailable.message"),
            "tr.departNow": L("tr.departNow"),
            "time.done": L("time.done"),
        ]
        vc.accent = accentColor()
        if let savedMode = UserDefaults.standard.string(forKey: "metro-search-mode"),
           ["depart", "arrive", "first", "last"].contains(savedMode) {
            vc.initialMode = savedMode
        }
        vc.initialDate = dateFromDepartTime(current, date: date) ?? Date()
        if let savedPay = UserDefaults.standard.string(forKey: "metro-payment"),
           ["card", "cash", "applepay"].contains(savedPay) {
            vc.initialPayment = savedPay
        }
        vc.initialAvoidOut = UserDefaults.standard.bool(forKey: "metro-avoid-out")
        vc.localeIdentifier = currentLang == "en" ? "en_US" : (currentLang == "zh-Hant" ? "zh_TW" : "zh_CN")
        vc.onDone = { [weak self] dict in
            guard let self = self else { return }
            if let mode = dict["mode"] as? String {
                UserDefaults.standard.set(mode, forKey: "metro-search-mode")
            }
            if let payment = dict["payment"] as? String {
                UserDefaults.standard.set(payment, forKey: "metro-payment")
            }
            if let avoidOut = dict["avoidOut"] as? Bool {
                UserDefaults.standard.set(avoidOut, forKey: "metro-avoid-out")
            }
            // Forward the full conditions (incl. payment) to the web
            // through applySearchConditions, guarded so this is a
            // no-op until the web receiver lands (same guard pattern
            // as applyDeepLink). The web stores c.payment; payment
            // never changes fares.
            if let mode = dict["mode"] as? String,
               let date = dict["date"] as? String,
               let time = dict["time"] as? String,
               let payment = dict["payment"] as? String {
                let now = dict["now"] as? Bool == true
                let avoid = dict["avoidOut"] as? Bool == true
                let js = "if(window.metroApp && window.metroApp.applySearchConditions){window.metroApp.applySearchConditions({mode:\(self.jsString(mode)),date:\(self.jsString(date)),time:\(self.jsString(time)),payment:\(self.jsString(payment)),now:\(now),avoidOut:\(avoid)})}"
                self.webView.evaluateJavaScript(js, completionHandler: nil)
            }
            // Native Transfer page applies the same conditions
            // natively (depart/arrive/first/last + re-search).
            // Always apply natively, even when the conditions
            // were opened from the web entry while the native
            // transfer page was not active — gating on
            // transferActive silently dropped the chosen time
            // (2026-12-17 设置时间失败）.
            self.transferStore?.applySearchConditions(dict)
        }
        // Presented inside a UINavigationController so the screen
        // gets a proper navigation bar with the standard back chevron
        // (user 2026-11-19: rebuild as Apple UI SDK 27.2 — no custom
        // dark-circle back button).
        let nav = UINavigationController(rootViewController: vc)
        nav.navigationBar.prefersLargeTitles = false
        nav.modalPresentationStyle = .fullScreen
        present(nav, animated: true)
    }

    // Parse the web's departTime ("HH:mm") into today's date at that
    // time, for the Search Conditions picker's initial date.
    private func dateFromDepartTime(_ t: String?, date: String? = nil) -> Date? {
        guard let t = t, !t.isEmpty else { return nil }
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "HH:mm"
        guard let time = fmt.date(from: t) else { return nil }
        let cal = Calendar.current
        let parts = cal.dateComponents([.hour, .minute], from: time)
        // Honour the chosen searchDate: reopening the picker
        // used to snap back to today because only HH:mm was
        // passed in, so a future date looked unapplied.
        var base = Date()
        if let date = date, !date.isEmpty {
            fmt.dateFormat = "yyyy-MM-dd"
            if let parsed = fmt.date(from: date) { base = parsed }
        }
        return cal.date(bySettingHour: parts.hour ?? 0, minute: parts.minute ?? 0, second: 0, of: base)
    }

    // MARK: - Transit app link

    // Direct-open the current city's transit app via its URL scheme;
    // only when no candidate scheme opens (app not installed) fall
    // back to its App Store page. App Store ids + bundle ids verified
    // via iTunes Lookup API 2026-12-10. Most of these apps register
    // their bundle id (or its last component) as a URL scheme; trying
    // a scheme that nobody handles simply fails and we move on, so no
    // guessed scheme can open the wrong app. Extra name schemes are
    // the apps' public pinyin/brand schemes where known.
    func openTransitApp() {
        // city: (appStoreId, bundleId, extraSchemes)
        let table: [String: (String, String, [String])] = [
            "bj": ("1071038870", "cn.com.bmac.iosapp", ["bmac", "yikatong"]),
            "sy": ("1441271928", "com.nsmetro.shengjingtong", ["shengjingtong"]),
            "sh": ("1202750238", "Metropoles.com", ["metropoles", "metroshanghai"]),
            "hb": ("1448467024", "com.bm.nfccitycard.app", []),
            "dl": ("1383655806", "com.dlmetro.app", ["dlmetro"]),
            "jh": ("6503238645", "com.bwton.msx.jinhuametro", []),
            "cz": ("1474201266", "com.bwton.msx.czb", []),
            "cq": ("1491110313", "com.bwton.msx.ycx", []),
            "cc": ("1481796811", "com.bwton.msx.ccb", []),
            "sz": ("848926994", "com.sz.metro", ["szmetro"]),
            "cd": ("1303414976", "com.cdmetro.passenger.app", ["cdmetro"]),
            "qd": ("1373547573", "com.sdjictec.qdmetro", ["qdmetro"]),
            "sjz": ("6444716093", "com.bwton.sjzmetro", ["sjzmetro"]),
            "tj": ("1445111714", "com.bwton.TJMetro", ["tjmetro"]),
            "wx": ("1213366120", "com.bwton.app", []),
            "fz": ("1213366120", "com.bwton.app", []),
            "ly": ("1533912596", "com.bwton.msx.lyb", []),
            "dg": ("6753886295", "com.dggdjt.dgdt", []),
            "ty": ("1502504199", "com.bwton.msx.tyb", []),
            "nt": ("6738079737", "com.ntmetro.ptapp", ["ntmetro"]),
            "lz": ("1464853298", "com.lzgdjt.LZSubway", []),
            "hhht": ("1492333048", "com.founder.hsdt", []),
            "tz": ("1660913793", "com.bwton.msx.tzgd", []),
            "gz": ("580097761", "com.gzmtr.iphoneclient", ["gzmtr"]),
            "nj": ("1600886078", "com.njmetro.njb", ["njmetro"]),
            "chuzhou": ("1600886078", "com.njmetro.njb", ["njmetro"]),
            "wh": ("1121139634", "com.fiberhome.subwayApp", []),
            "hz": ("1131121104", "com.dtdream.hzmetroapp", ["hzmetro"]),
            "zz": ("1451953437", "org.zzmetro.cn", ["zzmetro"]),
            "xa": ("1325483350", "com.i-xiao.Metro", []),
            "su": ("1444380764", "com.bwton.SZMetro", []),
            "hf": ("1305647279", "com.guidao.HFMetroCpn", []),
            "jn": ("1450891769", "HT.JNGDJTMetro", []),
            "cs": ("1437869733", "com.htcsdt.csmetro", ["csmetro"]),
            "km": ("1567723215", "com.bwton.msx.kmdt", []),
            "nc": ("1434799948", "com.bwton.msx.ncb", []),
            "fs": ("1566333852", "com.fmetro.fsb", ["fmetro"]),
            "gy": ("1503650045", "com.gy.GYMetro", []),
            "nn": ("1317494555", "com.nngdjt.app", []),
            "nb": ("1029370787", "com.ningbo.metro", []),
            "sx": ("1616810165", "com.sxmetro.sxb", ["sxmetro"]),
            "wlmq": ("1392820823", "com.goldsign.UrumuqiMetro", []),
            "wz": ("1446154869", "wzmtr", []),
            "wuhu": ("1569014620", "com.bwton.msx.whgj", []),
            "xm": ("1320551178", "com.luqiao.xmmetroStore", ["xmmetro"]),
            "xz": ("1478076915", "com.xzgdjt.metro", []),
            "hk": ("369295276", "com.mtr.mtrmobile", ["mtrmobile"]),
        ]
        let entry = table[currentCity] ?? table["bj"]!
        var schemes = [entry.1]
        if let last = entry.1.split(separator: ".").last { schemes.append(String(last)) }
        schemes.append(contentsOf: entry.2)
        var seen = Set<String>()
        schemes = schemes.filter { seen.insert($0.lowercased()).inserted }
        func tryNext(_ i: Int) {
            if i >= schemes.count {
                if let url = URL(string: "https://apps.apple.com/cn/app/id\(entry.0)") {
                    UIApplication.shared.open(url, options: [:], completionHandler: nil)
                }
                return
            }
            guard let url = URL(string: "\(schemes[i])://") else { tryNext(i + 1); return }
            UIApplication.shared.open(url, options: [:]) { ok in
                if !ok { DispatchQueue.main.async { tryNext(i + 1) } }
            }
        }
        tryNext(0)
    }

    // 乘车码 (build 63): jump to the WeChat 乘车码 mini-program. The
    // user-provided mini-program link is
    // #小程序://乘车码/cZxzR2rsEppAxSv — one mini-program covering
    // all cities, so the same link is used for every city. WeChat's
    // deep link is weixin://dl/business/?t= with the link
    // percent-encoded as the ticket; if WeChat cannot open it, fall
    // back to opening WeChat itself. `weixin` is declared in
    // LSApplicationQueriesSchemes so canOpenURL works. Whether WeChat
    // opens the mini-program directly from this ticket needs an
    // on-device check — the link form is WeChat's own share format.
    func openRideCode(link: String) {
        let encoded = link.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        if let url = URL(string: "weixin://dl/business/?t=\(encoded)"),
           UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            return
        }
        if let wx = URL(string: "weixin://"), UIApplication.shared.canOpenURL(wx) {
            UIApplication.shared.open(wx, options: [:], completionHandler: nil)
        }
    }

    // openURL (build 77): web posts {url, fallback} via
    // window.webkit.messageHandlers.openURL. WKWebView cannot open
    // window.open() or custom schemes on its own, so the native side
    // opens them. url == "app-settings" opens this app's iOS
    // Settings page (used when location permission is denied).
    func openExternalURL(dict: [String: Any]) {
        let urlStr = dict["url"] as? String ?? ""
        let fallbackStr = dict["fallback"] as? String
        if urlStr == "app-settings" {
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
            }
            return
        }
        if let url = URL(string: urlStr),
           url.scheme == "http" || url.scheme == "https" {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            return
        }
        if let url = URL(string: urlStr), UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            return
        }
        if let fb = fallbackStr, let url = URL(string: fb) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }

    // MARK: - Location: nearest station (build 63)

    // The user taps 附近车站 in the transfer panel. The permission
    // prompt appears ONLY here, never at launch. If already
    // authorized, fetch one location fix and hand it to the web,
    // which computes the nearest stations (haversine) from the
    // stations' lat/lng and lists them. If denied/restricted, tell
    // the web so it shows a message instead of crashing or hanging.
    // NOTE: station lat/lng is now wired in (Wikidata-verified tables
    // in web/latlng/, inlined by build_offline.py): 1524 of 1644
    // stations across 9 cities have coordinates; unmatched stations
    // are simply absent and are skipped by the nearest search.
    func requestNearbyLocation() {
        if locationManager == nil {
            let lm = CLLocationManager()
            lm.delegate = self
            lm.desiredAccuracy = kCLLocationAccuracyHundredMeters
            locationManager = lm
        }
        guard let lm = locationManager else { return }
        let status = lm.authorizationStatus
        switch status {
        case .notDetermined:
            locationPending = true
            lm.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            locationPending = true
            lm.requestLocation()
        case .denied, .restricted:
            geoLocatePending = false
            notifyLocationError(L("loc.perm"))
        @unknown default:
            notifyLocationError(L("loc.failed"))
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        // Called after the user answers the permission prompt.
        if locPermPending {
            locPermPending = false
            UserDefaults.standard.set(true, forKey: "metro-locAsked") // 26E127 fix 8: the first-launch ask is spent once the user answers.
            reportLocationPermission()
        }
        guard locationPending else { return }
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        case .denied, .restricted:
            locationPending = false
            notifyLocationError(L("loc.perm"))
        default:
            break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard locationPending, let loc = locations.last else { return }
        locationPending = false
        manager.stopUpdatingLocation()
        // CoreLocation returns GCJ-02 in mainland China; station
        // lat/lng are WGS-84. Convert the fix back to WGS-84 so
        // every downstream distance (web nearby, native smart
        // display, home-city recommendation) compares like with
        // like — unconverted, all distances were off by the local
        // GCJ shift (~300–600 m).
        if geoLocatePending {
            geoLocatePending = false
            realMapStore?.centerOnUser(lat: loc.coordinate.latitude, lng: loc.coordinate.longitude)
        }
        let fix = deviceCoordToWGS84(lat: loc.coordinate.latitude, lng: loc.coordinate.longitude)
        let lat = fix.lat
        let lng = fix.lng
        webView.evaluateJavaScript("window.metroApp && window.metroApp.showNearbyStations(\(lat), \(lng))", completionHandler: nil)
        // Native Transfer page computes its own nearby lists from
        // the same fix (additive — the web path is unchanged).
        transferStore?.didReceiveLocation(lat: lat, lng: lng)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard locationPending else { return }
        locationPending = false
        notifyLocationError(L("loc.retry"))
    }

    func notifyLocationError(_ message: String) {
        let escaped = message.replacingOccurrences(of: "'", with: "\\'")
        webView.evaluateJavaScript("window.metroApp && window.metroApp.nearbyError('\(escaped)')", completionHandler: nil)
        transferStore?.locationFailed(message)
    }

    // 26E127 fix 8: first launch asks for location permission once, after the splash (and the What's New page, if any) and before the main interface is used. The flag is set only once the authorization actually leaves .notDetermined (in locationManagerDidChangeAuthorization), so killing the app mid-prompt does not burn the one ask. iOS itself only shows the system prompt while .notDetermined, so it can only fire once per install; the Settings location row already reports the real state.
    func requestFirstLaunchLocation() {
        guard UserDefaults.standard.object(forKey: "metro-locAsked") == nil else { return }
        requestLocationPermission()
    }

    // Location permission (Settings row): report the current state to
    // the web, or trigger the system prompt if not yet determined.
    // Never prompts twice: when already denied/restricted the web
    // shows the iOS Settings hint instead. A query (from launch)
    // only reports the state and never prompts.
    func requestLocationPermission(queryOnly: Bool = false) {
        if locationManager == nil {
            let lm = CLLocationManager()
            lm.delegate = self
            lm.desiredAccuracy = kCLLocationAccuracyHundredMeters
            locationManager = lm
        }
        guard let lm = locationManager else { return }
        if lm.authorizationStatus == .notDetermined && !queryOnly {
            locPermPending = true
            lm.requestWhenInUseAuthorization()
        } else {
            reportLocationPermission()
        }
    }

    func reportLocationPermission() {
        let status: String
        if let lm = locationManager {
            switch lm.authorizationStatus {
            case .authorizedWhenInUse, .authorizedAlways: status = "granted"
            case .denied: status = "denied"
            case .restricted: status = "restricted"
            default: status = "unknown"
            }
        } else {
            status = "unknown"
        }
        webView.evaluateJavaScript("window.metroApp && window.metroApp.locPermStatus('\(status)')", completionHandler: nil)
    }

    // MARK: - System tab containers (26A18)

    // Build the UITabBarController (5 tabs, each a
    // UINavigationController with its bar hidden over a
    // TabPageContainerViewController) and embed it full-bleed
    // under the shell's overlays. Called once from viewDidLoad,
    // before the WKWebView is created. The system bar starts
    // hidden (splash gate); updateSideBarLayout owns its
    // visibility from then on.
    func setupRootTabBarController() {
        let tbc = RootTabBarController()
        let titles = tabTitles()
        let images = tabImages()
        // iPad shows TEXT ONLY tab items (user 2026-12-03
        // "iPad顶栏仅显示文字不显示图标"): the pad items carry
        // no image, so the system top bar renders titles alone.
        let padTextOnly = DuoLayout.usesTopBarChrome(traitCollection)
        var navs: [UINavigationController] = []
        var containers: [TabPageContainerViewController] = []
        for i in 0..<tabKeys.count {
            let container = TabPageContainerViewController()
            let nav = UINavigationController(rootViewController: container)
            nav.setNavigationBarHidden(true, animated: false)
            nav.tabBarItem = UITabBarItem(title: titles[i], image: padTextOnly ? nil : tabBarItemImage(images[i]), tag: i)
            containers.append(container)
            navs.append(nav)
        }
        tbc.viewControllers = navs
        tbc.selectedIndex = 0 // default tab is transfer (26E126, user 2026-11-24)
        tbc.delegate = self
        tbc.containers = containers
        addChild(tbc)
        tbc.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tbc.view)
        NSLayoutConstraint.activate([
            tbc.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tbc.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tbc.view.topAnchor.constraint(equalTo: view.topAnchor),
            tbc.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        tbc.didMove(toParent: self)
        rootTabBarController = tbc
        mapTabContainer = containers[tabKeys.firstIndex(of: "map") ?? 1]
        tabBar = tbc.tabBar
        // 2026-12-13 (user: 「而且底栏也是浅色」): the system
        // bar follows the SYSTEM trait by default, so App dark +
        // system light left a light bar under dark pages (and
        // vice versa). Pin the bar itself to the APP theme from
        // the first frame; refreshSolidChrome keeps it live on
        // every theme/trait change. This only picks the stock
        // glass's light/dark variant — no tint/backgroundColor
        // is set, so the 2026-11-23 「玻璃的不改了」 ruling
        // (untouched system glass material) still holds. Only
        // the bar is pinned, not the tab controller, so child
        // pages keep their own trait handling.
        tabBar.overrideUserInterfaceStyle = splashDarkResolved() ? .dark : .light
        tabBar.isHidden = true // splash gate
    }

    // Embed a native tab page (hosting controller) into its
    // tab's container. Pages stay embedded for the app's life
    // (26A18 system containers) — tab switches show/hide them
    // through the tab controller, not add/remove.
    func embedNativeHost(_ host: UIViewController, tabKey: String) {
        guard let idx = tabKeys.firstIndex(of: tabKey),
              let tbc = rootTabBarController, idx < tbc.containers.count else { return }
        tbc.containers[idx].embed(host)
    }

    // MARK: - Native tab bar -> web page

    func tabBarController(_ tabBarController: UITabBarController, didSelect viewController: UIViewController) {
        setWebTab(index: tabBarController.selectedIndex)
    }

    // Keep the system bar's selection in sync with programmatic
    // tab changes. (Setting selectedIndex does not fire the
    // delegate, so callers still run setWebTab themselves —
    // the same pattern the standalone bar used.)
    func syncTabSelection(_ idx: Int) {
        rootTabBarController?.selectedIndex = idx
    }

    // Retired with the standalone bar (26A18): native pages no
    // longer stack over the bar — they live inside the tab
    // controller, under it. Kept as a no-op for the many
    // existing call sites.
    func bringTabBarToFront() {
    }

    func setWebTab(index: Int) {
        guard index >= 0 && index < tabKeys.count else { return }
        rootTabBarController?.selectedIndex = index
        let key = tabKeys[index]
        // Leaving the Settings tab: take the native Settings page down
        // first so the web view is visible again before it switches.
        if key != "more" && settingsActive { dismissNativeSettings() }
        // Leaving the Transfer tab: same for the native Transfer page.
        if key != "transfer" && transferActive { dismissNativeTransfer() }
        // Leaving the Search tab: same for its native page.
        if key != "stations" && stationsSearchActive { dismissNativeStationsSearch() }
        // Leaving the Notes tab: same for its native page.
        if key != "notes" && notesActive { dismissNativeNotes() }
        // Leaving the map tab: the 地图 (MapKit) view mode goes
        // down with it (the mode itself stays remembered).
        if key != "map" && realMapActive { dismissNativeRealMap() }
        currentTab = key
        // Bar visibility folds in currentTab (sub-page flags
        // only hide their own tab's bar) — recompute on every
        // tab change or a sub-page flag cleared/set on the
        // previous tab leaves the bar wrong on this one.
        updateSideBarLayout()
        // 26H08: jump mode is a map-tab state — clear it on any
        // other tab entry (backstop for paths where the web's
        // setTab clear never runs: the native transfer/more tabs
        // skip the web call). Without this a stuck-true flag
        // would keep the bar hidden off the map.
        if key != "map" && mapJumpMode { setMapJumpMode(false) }
        if key != "map" { stationMapJumpName = nil }
        setTopChromeHidden(false) // 26E126 R: a tab switch always re-shows the top chrome.
        // 26F128 F: sub-view chrome (back button + strip) belongs to
        // the more/timetable tabs only. The re-show above can unhide
        // a latched back button before the web's subView post lands
        // (the stray "<" beside the city pill on the map tab) — force
        // it down on every other tab; the web re-asserts it when a
        // sub-view is genuinely open on return.
        if key != "more" { setSubChromeVisible(false) }
        view.backgroundColor = rootBackgroundColor() // Sidebar strip follows the tab's page background.
        refreshWebBackground() // 26H08: per-tab page colour for load/overscroll too.
        updatePillVisibility()
        updateTransferVisibility()
        // 26E127 fix 10: re-apply the last transfer frame when entering the transfer tab (see lastTransferFrame).
        if key == "transfer", let f = lastTransferFrame { placeTransfer(frame: f) }
        updateSideBarSelection()
        if key != "transfer" || transferActive { sortTabs.isHidden = true }
        // 26A21: the map-tab state overlay （是/否 prompt buttons +
        // loading spinner) belongs to the map tab only. The native
        // tabs skip the web's setTab, so the web never posts 'none'
        // on the way out — hide it here or the glass 是/否 buttons
        // leak onto the 乘车 page. The web re-posts the prompt on
        // the next map-tab entry (setTab('map') → updated()).
        // 26A23 (user 2026-12-06 screenshots: 南锣鼓巷 card opened
        // on 线路图 stayed floating over 搜索/设置/乘车）: the
        // station card is map-tab-only too. The web-initiated
        // tabChanged path already hid it, but this native-bar
        // path never did — and the native tabs skip the web's
        // setTab, whose `mapCard = null` is what normally closes
        // it. Hide the native card AND close it on the web side
        // (same __mapCardTap('close') as the card's ✕) so the
        // web state is gone too and the card does not re-post
        // itself on the next map-tab entry — close-on-leave,
        // matching the web's own setTab semantics.
        if key != "map" {
            hideMapCard()
            webView.evaluateJavaScript("window.__mapCardTap && window.__mapCardTap('close', null)", completionHandler: nil)
            hideMapStateOverlay()
        }
        // Native Settings tab (26H08 sync): the Settings page is
        // SwiftUI now — the web's #moreSheet is never shown, so the
        // web's setTab('more') is skipped (its tab stays on the
        // previous tab, which is harmless: leaving Settings always
        // calls setTab(newKey)). The other four tabs are untouched
        // and still go through the web.
        if key == "more" {
            presentNativeSettings()
        } else if key == "transfer" {
            // Native Transfer tab (26H08 full Swift port): the
            // transfer page is SwiftUI now — the web's transfer
            // panel is never shown, so the web's setTab('transfer')
            // is skipped (same pattern as Settings above).
            presentNativeTransfer(webInitiated: false)
        } else if key == "stations" {
            // Native Search tab: the station search page is
            // SwiftUI now — the web's station panel is never
            // shown, so the web's setTab('stations') is skipped.
            presentNativeStationsSearch()
        } else if key == "notes" {
            // Native Notes tab （备忘录）: SwiftUI blank
            // placeholder for now, no web panel exists — the
            // web's setTab is skipped.
            presentNativeNotes()
        } else {
            webView.evaluateJavaScript("window.metroApp && window.metroApp.setTab('\(key)')", completionHandler: nil)
            // B46 (user 2026-12-17 「为什么没有规划路线？」):
            // entering the map re-syncs the selected planned
            // route trace, so a web-side clear (Notes re-plan,
            // map remount) cannot leave the endpoints marked
            // with no route. Only when a transfer route exists
            // — with none, the web channel may be carrying a
            // Notes merged route, which must not be wiped.
            // B78 (user 2026-12-18 「没有终点绿框」): entering
            // the map also re-syncs the native endpoints into
            // the web state — endpoints set in native search
            // could be missing web-side (web not ready when
            // first pushed), so the destination green square
            // never drew. clearMissing false: a web-only
            // endpoint from the map card must survive.
            if key == "map",
               transferStore?.fromStation != nil || transferStore?.toStation != nil {
                transferStore?.pushEndpointsToWeb(clearMissing: false)
            }
            if key == "map", transferStore?.mapSelectedRoute != nil {
                transferSyncSelectedRoute()
            }
            // 地图 mode (2026-12-01): the real MapKit map is a
            // view mode of the 线路图 tab — entering the tab
            // with the mode remembered brings it back up over
            // the web map (route-detail jump mode keeps the
            // web map instead, see setMapJumpMode).
            if key == "map" && mapGeoMode && !mapJumpMode { presentNativeRealMap() }
        }
    }

    // B27: long-press on the (vertical, floating) Duo
    // sidebar shows the five tab names beside the capsule,
    // one row aligned with each icon; lifting the finger
    // hides them. Horizontal bars (iPhone bottom / iPad top)
    // already show names, so they ignore the gesture.
    @objc func handleTabLongPress(_ gesture: UILongPressGestureRecognizer) {
        switch gesture.state {
        case .began, .changed:
            showTabNameLabels()
        default:
            hideTabNameLabels()
        }
    }

    func showTabNameLabels() {
        guard tabBar != nil, !tabBar.isHidden,
              tabBar.bounds.height > tabBar.bounds.width
        else { return }
        let titles = tabTitles()
        let barFrame = tabBar.convert(tabBar.bounds, to: view)
        let rowH = barFrame.height / CGFloat(max(titles.count, 1))
        let font = UIFont.systemFont(ofSize: 15, weight: .semibold)
        let textW = titles.map {
            ($0 as NSString).size(withAttributes: [.font: font]).width
        }.max() ?? 60
        let panelW = max(76, textW + 28)
        hideTabNameLabels()
        let panel = makeGlassEffectView()
        panel.isUserInteractionEnabled = false
        panel.overrideUserInterfaceStyle = tabBar.overrideUserInterfaceStyle
        panel.layer.cornerRadius = 20
        panel.layer.cornerCurve = .continuous
        panel.clipsToBounds = true
        panel.frame = CGRect(x: barFrame.minX - panelW - 10,
                             y: barFrame.minY,
                             width: panelW,
                             height: barFrame.height)
        let selected = tabBar.selectedItem?.tag
            ?? tabKeys.firstIndex(of: currentTab) ?? 0
        for (i, title) in titles.enumerated() {
            let label = UILabel(frame: CGRect(
                x: 0, y: CGFloat(i) * rowH,
                width: panelW, height: rowH))
            label.text = title
            label.font = font
            label.textAlignment = .center
            label.textColor = i == selected ? .systemBlue : .label
            panel.contentView.addSubview(label)
        }
        view.addSubview(panel)
        view.bringSubviewToFront(panel)
        tabNameLabelsView = panel
    }

    func hideTabNameLabels() {
        tabNameLabelsView?.removeFromSuperview()
        tabNameLabelsView = nil
    }

    @objc func handleTabSwipe(_ gesture: UISwipeGestureRecognizer) {
        let current = tabKeys.firstIndex(of: currentTab) ?? tabBar.selectedItem?.tag ?? 1
        var next = current
        if gesture.direction == .left {
            next = min(current + 1, tabKeys.count - 1)
        } else {
            next = max(current - 1, 0)
        }
        if next != current {
            syncTabSelection(next)
            setWebTab(index: next)
        }
    }

    // Root background colour: matches the CURRENT TAB's web page
    // background exactly, per appearance, so the strip beside the Duo
    // sidebar (the web view stops at the sidebar's leading edge) has
    // no seam in either theme (user 2026-11-22: in light mode the
    // strip was bright white beside Settings' lavender page). Web
    // values (web/template.html): light — #moreSheet #f2f2f7, the map
    // body and the transfer/stations/timetable panels #ffffff; dark —
    // every page background #000000 (2026-11-30). Refreshed wherever
    // the theme refresh already
    // happens, plus on every tab change (setWebTab / tabChanged).
    func rootBackgroundColor() -> UIColor {
        let dark = splashDarkResolved()
        if dark {
            return .black // #000000 (2026-11-30: all dark page backgrounds pure black)
        }
        if currentTab == "more" {
            return UIColor(red: 242.0 / 255.0, green: 242.0 / 255.0, blue: 247.0 / 255.0, alpha: 1) // #f2f2f7
        }
        return .white // #ffffff
    }

    // 26F128: solid (non-glass) chrome colours for the transfer-page
    // header + profile page (user 2026-11-25 "取消玻璃效果", scope
    // confirmed "就这两页"). Card = the web cards' own colours:
    // white in light mode, #1c1c1e in dark. Track/pill are the
    // classic segmented-control pair for sortTabs.
    func solidCardColor() -> UIColor {
        // 26F129 A: light mode is light grey, not white — the
        // white card/buttons vanished against the white page
        // (user: 「不要液态玻璃效果 但是层级颜色要不一样」
        // 「改成浅灰色」). #e9e9ea layers on both the white
        // transfer page and the #f2f2f7 settings sheet.
        return splashDarkResolved()
            ? UIColor(red: 28.0 / 255.0, green: 28.0 / 255.0, blue: 30.0 / 255.0, alpha: 1) // #1c1c1e
            : UIColor(red: 233.0 / 255.0, green: 233.0 / 255.0, blue: 234.0 / 255.0, alpha: 1) // #e9e9ea
    }
    // 1.1.1 (26A01): the plate under the map station card's
    // clear glass (see setupMapCard). Dark mode needs the
    // stronger dim — the dark map is black with bright lines,
    // and white text over it was unreadable; light mode stays
    // lighter so the card doesn't read as a solid white slab
    // (the 26G134 complaint). The slider-driven glass tint
    // still adds on top of this floor. 2026-12-01 23:59 user
    // asked to weaken the transparency further (北太平庄 card
    // on #238: lines showed through, text unreadable) — floor
    // raised to 0.85 in both modes.
    func mapCardBaseColor() -> UIColor {
        return splashDarkResolved()
            ? UIColor(white: 0, alpha: 0.72)
            : UIColor(white: 1, alpha: 0.72)
    }
    // 26F130 (fold-in 6): the PROFILE page's cards/rows are white in
    // light mode (system-style), not the #e9e9ea the transfer
    // cluster keeps — the profile page sits on the #f2f2f7 sheet,
    // where white reads as the card layer. Dark keeps #1c1c1e.
    func profileCardColor() -> UIColor {
        return splashDarkResolved()
            ? UIColor(red: 28.0 / 255.0, green: 28.0 / 255.0, blue: 30.0 / 255.0, alpha: 1) // #1c1c1e
            : .white
    }
    func solidTrackColor() -> UIColor {
        return splashDarkResolved()
            ? UIColor(red: 44.0 / 255.0, green: 44.0 / 255.0, blue: 46.0 / 255.0, alpha: 1) // #2c2c2e
            : UIColor(red: 233.0 / 255.0, green: 233.0 / 255.0, blue: 234.0 / 255.0, alpha: 1) // #e9e9ea
    }
    func solidPillColor() -> UIColor {
        return splashDarkResolved()
            ? UIColor(red: 99.0 / 255.0, green: 99.0 / 255.0, blue: 102.0 / 255.0, alpha: 1) // #636366
            : .white // #ffffff
    }

    // Re-apply the solid colours after a theme change (the web's
    // themeState post and trait changes both land here). Only the
    // 26F128 de-glassed pieces; everything else keeps its glass.
    func refreshSolidChrome() {
        transferCard?.backgroundColor = solidCardColor()
        profileInfoCard?.backgroundColor = profileCardColor() // 26F130 (fold-in 6)
        profileSaveRow?.backgroundColor = profileCardColor()
        profileRedeemRow?.backgroundColor = profileCardColor()
        profileLogoutRow?.backgroundColor = profileCardColor()
        // 26F131 A1/A2: the depart circle + quick-action row are
        // Liquid Glass on iOS 26+ — the material adapts to the
        // appearance by itself; only the pre-26 solid fallbacks
        // need their fill refreshed here.
        if !departButtonUsesGlass {
            departButton?.backgroundColor = solidCardColor()
        }
        // 26F132: the tools pill + station card are Liquid Glass
        // on iOS 26+ (material self-adapts); only the pre-26 solid
        // fallbacks need their fill refreshed here — forcing a
        // solid fill on 26+ would flatten the glass.
        // 1.1.1 (26A01): the plate under the station card's
        // glass is a plain colour, so it does need the refresh.
        if #available(iOS 26.0, *) {
            mapCardGlassView?.effect = mapCardGlassEffect()
        } else {
            mapToolsPill?.backgroundColor = solidCardColor()
            mapCardView?.backgroundColor = solidCardColor()
        }
        if let st = sortTabs {
            st.backgroundColor = solidTrackColor()
            st.selectedSegmentTintColor = solidPillColor()
        }
        if #available(iOS 26.0, *) {
            // Glass row: nothing to refresh (material self-adapts).
        } else {
            for b in [transitAppButton, nearbyStationsButton, applePayButton] {
                guard let b = b, var cfg = b.configuration else { continue }
                cfg.baseBackgroundColor = solidCardColor()
                b.configuration = cfg
            }
        }
        // Map pill cut-out logo halo is baked per appearance, so
        // re-render it with every theme refresh.
        if cityPill != nil { updateCityPill() }
        // Native glass tools capsule: re-pin its trait to the
        // app theme with the same refresh.
        if mapToolsPill != nil { updateSearchPill() }
        // 2026-12-13: the sub-page chrome (back disc + header
        // glass/title) sits above the Appearance picker; like
        // the city pill it must follow the APP theme, not the
        // system trait, or tapping 深色 in the picker leaves a
        // light back button/title over the dark page.
        // Live resolver, not splashDarkResolved: its metro-dark
        // flag can be stale when the system flips under the
        // hidden web (see effectiveDarkResolved). Pin every
        // hand-built chrome button, not just the sub-view back
        // disc — the web-history back and flow-refresh circles
        // are the same glass configuration and had the same
        // stale-trait rendering. setNeedsUpdateConfiguration
        // forces the glass configuration's dynamic foreground
        // (.label) to re-resolve under the new trait.
        let chromeStyle: UIUserInterfaceStyle = effectiveDarkResolved() ? .dark : .light
        // 2026-12-13 (user: 「把第一张图的退出按钮改成和第二张图
        // 一样」— real-map jump vs line-map jump): the map exit X
        // is the same button in both jumps, but unlike the city
        // pill beside it (pinned in updateCityPill) its glass
        // still followed the SYSTEM trait, so app-dark +
        // system-light (or the reverse) rendered the X in the
        // opposite variant from the pill. Pin it with the rest
        // of the hand-built chrome.
        for b in [subViewBackButton, backButton, flowRefreshButton, mapExitButton] {
            guard let b = b else { continue }
            b.overrideUserInterfaceStyle = chromeStyle
            b.setNeedsUpdateConfiguration()
        }
        subHeaderGlass?.overrideUserInterfaceStyle = chromeStyle
        // 2026-12-13: same for the system tab bar (bottom on
        // iPhone, top on iPad, side on Duo) — pin its trait to
        // the APP theme so tapping 深色 flips the bar dark
        // immediately even while the system stays light, and
        // App light + system dark no longer leaves a dark bar.
        // Every entry point lands here: applyAppearanceTheme /
        // applyAppearanceSchedule (immediate), the web's
        // themeState report, and traitCollectionDidChange
        // (system-mode flips). Stock glass material untouched —
        // no tint, only the light/dark variant.
        if tabBar != nil { tabBar.overrideUserInterfaceStyle = chromeStyle }
        refreshSearchFieldGlassChrome()
    }

    // System tab bar visibility (26A18 system containers —
    // replaces the Duo sidebar / iPad top bar / standalone bar
    // switching this function used to do; the name stays for
    // the many existing call sites). The system places the
    // bar (bottom iPhone / top iPad / side Duo); this only
    // decides hidden vs shown:
    //  * splash / What's New gates hide it;
    //  * secondary pages hide it (user 2026-12-05: 点进二级
    //    页面都不要底栏) — Settings/Search sub-pages, the
    //    transfer city picker, the Notes editor/result page;
    //  * the route-detail page KEEPS it (user 2026-12-05:
    //    唯独路线详情页保留底栏) — only the detail→map jump
    //    mode hides it;
    //  * iPad scroll-down chrome hide (setTopChromeHidden).
    // A sub-page flag only hides the bar while its own tab is
    // current, so leaving the tab always restores the bar.
    //
    // Duo sidebar glyphs (run #16, 26B91): folded at launch the
    // five icons render; after unfolding the system side-bar
    // capsule stays but the glyphs do not render, and folding
    // back does not restore them. Nothing in the app clears the
    // item images — the system bar simply does not redraw them
    // across the posture change. Re-assigning fresh item images
    // (and the bar appearance) on every real window-size change
    // forces the redraw. Called only from the size-moved branch
    // of viewDidLayoutSubviews, never per layout pass. The iPad
    // top bar stays text-only (usesTopBarChrome -> nil image,
    // user 2026-12-03); a Duo window always gets glyphs because
    // usesTopBarChrome is false there.
    func refreshTabBarItemImages() {
        guard tabBar != nil, let tbc = rootTabBarController,
              let navs = tbc.viewControllers else { return }
        let padTextOnly = DuoLayout.usesTopBarChrome(traitCollection)
        let titles = tabTitles()
        let images = tabImages()
        // B98 (run #18): re-assigning .image alone did
        // not bring the glyphs back — the inner-landscape
        // side capsule stayed blank. Rebuild each item
        // wholesale (fresh UITabBarItem, image AND
        // selectedImage in sync) so the system bar
        // cannot keep a stale glyph-less item view.
        for (i, vc) in navs.enumerated() where i < images.count {
            let glyph = padTextOnly ? nil : tabBarItemImage(images[i])
            let item = UITabBarItem(title: i < titles.count ? titles[i] : nil,
                                    image: glyph, tag: i)
            item.selectedImage = glyph
            vc.tabBarItem = item
        }
        // tabAppearance was declared but never assigned,
        // so the old appearance re-assign was a no-op.
        // Hand the bar a fresh appearance instance
        // (backgroundColor nil keeps the stock Liquid
        // Glass material, 26A05) to force a full redraw.
        let ap = UITabBarAppearance()
        ap.backgroundColor = nil
        tabAppearance = ap
        tabBar.standardAppearance = ap
        tabBar.scrollEdgeAppearance = ap
        tabBar.setNeedsLayout()
        tabBar.layoutIfNeeded()
        // This runs inside viewDidLayoutSubviews, mid
        // posture transition; the system may discard
        // the redraw before the bar settles into its
        // new edge. Repeat once on the next runloop,
        // after the transition, if the size held.
        let settled = view.bounds.size
        DispatchQueue.main.async { [weak self] in
            guard let self, self.view.bounds.size == settled,
                  self.tabBar != nil else { return }
            self.tabBar.setNeedsLayout()
            self.tabBar.layoutIfNeeded()
        }
    }

    func updateSideBarLayout() {
        guard tabBar != nil else { return }
        // B30 tiled layout (unfolded Duo / iPad): main and
        // secondary pages tile side by side, so a secondary
        // page no longer hides the bar — the main page and
        // its navigation stay on screen.
        let tiledLayout = DuoLayout.isTiled(contentWidth: view.bounds.width)
        let detailHidesBar = (routeDetailOpenNative && mapJumpMode) || (stationMapJumpName != nil && currentTab == "map")
        let settingsHidesBar = !tiledLayout && settingsSubPageOpen && currentTab == "more"
        let searchHidesBar = !tiledLayout && searchSubPageOpen && currentTab == "stations"
        let transferPickerHidesBar = !tiledLayout && transferCityPickerOpen && currentTab == "transfer"
        let meetingHidesBar = !tiledLayout && transferMeetingOpen && currentTab == "transfer"
        // Results page hides the bar; the route detail pushed
        // on top of it keeps it (detail exception above).
        let resultsHidesBar = !tiledLayout && transferResultsOpen && currentTab == "transfer" && !routeDetailOpenNative
        let notesHidesBar = !tiledLayout && notesSubPageOpen && currentTab == "notes"
        // Station card up on the map tab hides the bar (user
        // 2026-12-17); closing the card restores it.
        let stationCardHidesBar = (lineMapCardOpen || realMapCardOpen) && currentTab == "map"
        let padChromeHidesBar = DuoLayout.usesTopBarChrome(traitCollection) && topChromeHidden
        tabBar.isHidden = splashShowing || whatsNewShowing || detailHidesBar || settingsHidesBar || searchHidesBar || transferPickerHidesBar || meetingHidesBar || resultsHidesBar || notesHidesBar || stationCardHidesBar || padChromeHidesBar
        if tabBar.isHidden { hideTabNameLabels() }
        reportBarFrame()
    }

    // Report the system tab bar's REAL frame to the web
    // (26E115): the page's bottom clearances are driven by a
    // --bar-clear CSS variable, so they must follow the bar
    // the system actually laid out. The reported value is the
    // distance from the screen's bottom edge to the bar's top
    // edge, and only for a horizontal bottom bar — 0 on iPad
    // (top bar), on a Duo (side bar), while hidden, and during
    // the splash. Called from viewDidLayoutSubviews,
    // updateSideBarLayout and didFinish; unchanged values are
    // not re-posted.
    func reportBarFrame() {
        guard tabBar != nil, webView != nil else { return }
        var clearance: CGFloat = 0
        if !tabBar.isHidden {
            let f = tabBar.convert(tabBar.bounds, to: view)
            if f.width > f.height && f.minY > view.bounds.height / 2 {
                clearance = max(0, view.bounds.height - f.minY)
            }
        }
        // 26B13: remember whether the bar is a bottom bar so
        // the station card's bottom can align with where the
        // bar sat after it hides for the card.
        if !tabBar.isHidden {
            let f = tabBar.convert(tabBar.bounds, to: view)
            let isBottomBar = f.width > f.height && f.minY > view.bounds.height / 2
            mapCardBottomAligned?.isActive = isBottomBar
            mapCardBottomFallback?.isActive = !isBottomBar
        }
        if abs(clearance - lastBarClearance) < 0.5 { return }
        lastBarClearance = clearance
        let v = String(format: "%.1f", clearance)
        webView.evaluateJavaScript("window._metroBarClearance = \(v); if (window.metroApp && window.metroApp.setBarClearance) { window.metroApp.setBarClearance(\(v)); }", completionHandler: nil)
    }

    // Retired with the Duo sidebar (26A18): the system bar
    // tracks selection itself. Kept as a no-op for existing
    // call sites.
    func updateSideBarSelection() {
    }

    // MARK: - Live Activity (build 65)

    // The running Live Activity for the current trip, if any. Stored
    // type-erased as Any: Activity<TripAttributes> is iOS 16.1+ only,
    // so it cannot be a stored-property type on this iOS 16.0 class.
    // Cast back inside `if #available(iOS 16.2, *)` wherever it is
    // used. ActivityKit is weak-linked in build.sh.
    var tripActivity: Any?

    // Handle the web's liveActivity posts:
    // {action: 'start'|'update'|'end', from, to, line, themeHex,
    //  destLine, destHex, totalStops, minutes, nextStation,
    //  remainingStops, arrivalMs}.
    // The web computes the route + progress; native owns the ActivityKit
    // activity. Never crashes and never starts a stale activity: a
    // payload missing from/to or the route data is ignored.
    func handleLiveActivity(_ dict: [String: Any]) {
        guard #available(iOS 16.1, *) else { recordLAResult("os<16.1"); return }
        let action = dict["action"] as? String ?? ""
        switch action {
        case "start":
            startTripActivity(dict)
        case "update":
            updateTripActivity(dict)
        case "end":
            endTripActivity()
        default:
            // 26H08: never leave a start attempt unrecorded — an
            // unknown/missing action used to vanish silently.
            recordLAResult("guard:action")
        }
    }

    // City theme colour as a 6-digit hex string (matches the app theme).
    func themeHex() -> String {
        switch currentCity {
        case "sy": return "D4B686"
        case "sh": return "E60012"
        case "hb": return "C00030"
        case "dl": return "0D579A"
        case "jh": return "D8273D"
        default: return "003380"
        }
    }

    // Live Activity diagnostics (26H08): every 'start' outcome is
    // written to UserDefaults so the native Settings About page can
    // show why the island did or did not appear (the request failure
    // used to be swallowed silently). Value: "MM-dd HH:mm:ss <result>"
    // where result is ok:<id prefix> / guard:<field> / disabled /
    // error:<domain>/<code>:<description> / os<16.2.
    func recordLAResult(_ s: String) {
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm:ss"
        UserDefaults.standard.set("\(f.string(from: Date())) \(s)", forKey: "laLastResult")
    }

    func startTripActivity(_ dict: [String: Any]) {
        // Duo has no Dynamic Island (user 2026-12-18) — do
        // NOT gate this request on DuoLayout.isDuoWindow.
        // The activity is still the lock-screen trip surface
        // there (TripLockScreenView; the dynamicIsland
        // closure simply has no hardware to render on), and
        // the in-app route-detail trip bar carries the same
        // next-station info while the app is open.
        guard #available(iOS 16.2, *) else { recordLAResult("os<16.2"); return }
        guard let from = dict["from"] as? String, !from.isEmpty else { recordLAResult("guard:from"); return }
        guard let to = dict["to"] as? String, !to.isEmpty else { recordLAResult("guard:to"); return }
        guard let next = dict["nextStation"] as? String else { recordLAResult("guard:nextStation"); return }
        guard let remaining = dict["remainingStops"] as? Int else { recordLAResult("guard:remainingStops"); return }
        guard let arrivalMs = dict["arrivalMs"] as? Double else { recordLAResult("guard:arrivalMs"); return }
        let line = dict["line"] as? String ?? ""
        let totalStops = dict["totalStops"] as? Int ?? 0
        let theme = dict["themeHex"] as? String ?? themeHex()
        // Destination badge (26H08): static for the trip. Older
        // payloads without destLine/destHex fall back to the
        // current segment's line/colour.
        let destLine = dict["destLine"] as? String ?? line
        let destTheme = dict["destHex"] as? String ?? theme
        let arrival = Date(timeIntervalSince1970: arrivalMs / 1000)
        // End EVERY running activity first (never two at
        // once, B06): the stored reference is nil after a
        // relaunch while the activity itself survives, so
        // ending only the stored one let a repeated start
        // stack a second island next to the orphan. Snapshot
        // synchronously so the activity requested below is
        // not caught by the Task (same pattern as
        // endTripActivity). The arrival reminder likewise
        // reuses one identifier, so it replaces, never stacks.
        let olds = Activity<TripAttributes>.activities
        if !olds.isEmpty {
            Task {
                for old in olds {
                    await old.end(nil, dismissalPolicy: .immediate)
                }
            }
        }
        tripActivity = nil
        let attrs = TripAttributes(
            fromName: from, toName: to,
            // Origin badge (26H08 island redesign): at trip start
            // the payload's line/themeHex are the FIRST segment's,
            // so they double as the static origin badge.
            originLineName: line, originThemeHex: theme,
            destLineName: destLine, destThemeHex: destTheme,
            totalStops: totalStops,
            nextLabel: L("live.next"),
            stopsFormat: L("live.stopsLeft"),
            tripLabel: L("live.trip"),
            arrivedLabel: L("live.arrived"),
            fromLabel: L("live.from"),
            toLabel: L("live.to"),
            remainLabel: L("live.remain"),
            trainArrivedLabel: L("live.trainArrived")
        )
        // lineName/themeHex live in the state (26H08) so an update
        // can switch the badge to the new line at a transfer.
        // trainArrivalMs (optional): estimated next-train arrival
        // at the origin station — the island counts down to it
        // while waiting to board. Payloads without it (web path,
        // no timetable data, last train gone) get nil = no
        // countdown.
        // B03: awaiting boarding （未到首班 / 时刻待确认 /
        // transfer pause) never counts down — no train
        // countdown and no arrival alert until 确认已上车
        // posts an update with awaitingBoarding false.
        let awaiting = dict["awaitingBoarding"] as? Bool ?? false
        let trainArrival = awaiting ? nil : (dict["trainArrivalMs"] as? Double)
            .map { Date(timeIntervalSince1970: $0 / 1000) }
        let state = TripAttributes.ContentState(
            nextStation: next, remainingStops: remaining,
            arrivalDate: arrival, status: "active",
            lineName: line, themeHex: theme,
            trainArrivalDate: trainArrival,
            nextLabelOverride: dict["nextLabel"] as? String
        )
        if !ActivityAuthorizationInfo().areActivitiesEnabled {
            // Live Activities off for this app (system Settings):
            // record it instead of letting request() throw silently.
            recordLAResult("disabled")
            tripActivity = nil
        } else {
            do {
                let activity = try Activity<TripAttributes>.request(
                    attributes: attrs,
                    content: .init(state: state, staleDate: arrival),
                    pushType: nil
                )
                tripActivity = activity
                recordLAResult("ok:" + String(activity.id.prefix(8)))
            } catch {
                // System refused the request: record domain/code so
                // the About page shows why (was silently swallowed).
                tripActivity = nil
                let e = error as NSError
                recordLAResult("error:\(e.domain)/\(e.code):\(error.localizedDescription)")
            }
        }
        // Arrival notification alongside the Live Activity
        // (LiveActivityWidget.appex is embedded in PlugIns):
        // ask once, then alert at arrival even when the
        // activity request just failed.
        requestTripNotificationPermission()
        if !awaiting {
            scheduleTripArrivalNotification(from: from, to: to, next: next, arrival: arrival)
        }
    }

    func updateTripActivity(_ dict: [String: Any]) {
        guard #available(iOS 16.2, *) else { return }
        // Keep the arrival alert in step with the trip, even when
        // there is no running Live Activity (tripActivity nil).
        let awaiting = dict["awaitingBoarding"] as? Bool ?? false
        if awaiting {
            // B03: paused awaiting boarding — cancel any
            // arrival alert rather than counting down to a
            // time the timetable cannot promise.
            cancelTripArrivalNotification()
        } else if let from = dict["from"] as? String, !from.isEmpty,
           let to = dict["to"] as? String, !to.isEmpty,
           let next = dict["nextStation"] as? String,
           let arrivalMs = dict["arrivalMs"] as? Double {
            let arrival = Date(timeIntervalSince1970: arrivalMs / 1000)
            scheduleTripArrivalNotification(from: from, to: to, next: next, arrival: arrival)
        }
        guard let activity = tripActivity as? Activity<TripAttributes>,
              let next = dict["nextStation"] as? String,
              let remaining = dict["remainingStops"] as? Int,
              let arrivalMs = dict["arrivalMs"] as? Double else { return }
        let arrival = Date(timeIntervalSince1970: arrivalMs / 1000)
        // Badge follows the current segment: the web sends the
        // current line + colour on every update; keep the running
        // state's values if a payload ever omits them.
        let line = dict["line"] as? String ?? activity.content.state.lineName
        let theme = dict["themeHex"] as? String ?? activity.content.state.themeHex
        // Waiting countdown: updates don't carry trainArrivalMs,
        // so keep the start state's estimate while it is still
        // ahead; once it passes the island slot has read
        // 列车到站 and this update clears it (boarded/advanced).
        var trainArrival = awaiting ? nil : (dict["trainArrivalMs"] as? Double)
            .map { Date(timeIntervalSince1970: $0 / 1000) }
            ?? activity.content.state.trainArrivalDate
        if let t = trainArrival, t <= Date() { trainArrival = nil }
        let state = TripAttributes.ContentState(
            nextStation: next, remainingStops: remaining,
            arrivalDate: arrival, status: "active",
            lineName: line, themeHex: theme,
            trainArrivalDate: trainArrival,
            nextLabelOverride: dict["nextLabel"] as? String
        )
        Task { await activity.update(.init(state: state, staleDate: arrival)) }
    }

    func endTripActivity() {
        // Cancel the arrival alert so it never fires after the trip ends.
        // Before the availability guard (B24): cancelling the trip
        // must clear the reminder on every OS, not just 16.2+.
        cancelTripArrivalNotification()
        tripActivity = nil
        guard #available(iOS 16.2, *) else { return }
        // End EVERY running trip activity, not just the stored one
        // (user 2026-12-07: 点击结束行程应该关闭灵动岛). The stored
        // reference is nil after an app relaunch (the activity itself
        // survives) or if another controller started it, and the old
        // guard then returned leaving the island up. Snapshot the
        // list synchronously so an activity requested right after
        // this call (end-then-start) is not caught by the Task.
        let activities = Activity<TripAttributes>.activities
        recordLAResult("ended:\(activities.count)")
        // B24: hold a background-task assertion until every end
        // lands — cancelling the trip and immediately locking the
        // phone / leaving the app must not suspend the process
        // mid-end and leave the island / lock-screen card up.
        final class BGTaskBox { var id: UIBackgroundTaskIdentifier = .invalid }
        let bgBox = BGTaskBox()
        bgBox.id = UIApplication.shared.beginBackgroundTask(withName: "endTripActivity") {
            if bgBox.id != .invalid {
                UIApplication.shared.endBackgroundTask(bgBox.id)
                bgBox.id = .invalid
            }
        }
        Task {
            for activity in activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
            if bgBox.id != .invalid {
                UIApplication.shared.endBackgroundTask(bgBox.id)
                bgBox.id = .invalid
            }
        }
    }

    // MARK: - Trip arrival notification (local only, 1.0.5)

    // Local notifications replace the Live Activity UI now that the
    // widget extension is removed (全能签 cannot sign an appex, user
    // 2026-11-19). Once the user grants permission, iOS adds a
    // "Notifications" entry in Settings > Subway Tools, and the user
    // can turn alerts off there; the system then suppresses the
    // scheduled alert automatically. No remote push, no entitlements
    // file, no new .swift file. The Live Activity code above is
    // untouched and still fails silently without the extension.
    private let tripNotificationID = "metro-trip-arrival"

    // Ask for notification permission once, at trip start. Only prompts
    // when the user has not decided yet; a prior allow/deny is respected
    // and never re-prompted.
    func requestTripNotificationPermission() {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .notDetermined else { return }
            center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        }
    }

    // Schedule (or reschedule) the arrival alert for this trip. Cancels
    // any previous arrival alert first, so only one is ever pending.
    // Skips when the arrival time is already past.
    func scheduleTripArrivalNotification(from: String, to: String, next: String, arrival: Date) {
        cancelTripArrivalNotification()
        let interval = arrival.timeIntervalSinceNow
        guard interval > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = L("live.arrived")
        content.body = L("live.notifyBody")
            .replacingOccurrences(of: "{from}", with: from)
            .replacingOccurrences(of: "{to}", with: to)
            .replacingOccurrences(of: "{next}", with: next)
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(identifier: tripNotificationID, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    // Remove the pending arrival alert (trip ended or superseded).
    func cancelTripArrivalNotification() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [tripNotificationID])
    }

    // MARK: - Web page -> native tab bar

    // The web page posts its current tab whenever setTab runs, so the
    // native bar stays selected on the tab the page is actually showing
    // (e.g. when the user opens station search from the search pill).
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == "tabChanged",
           let tab = message.body as? String,
           let idx = tabKeys.firstIndex(of: tab) {
            currentTab = tab
            updateSideBarLayout() // bar follows tab + sub-page flags (see setWebTab)
            // 26H08: same jump-mode backstop as setWebTab.
            if tab != "map" && mapJumpMode { setMapJumpMode(false) }
            if tab != "map" { stationMapJumpName = nil }
            // Native Transfer page (26H08): web-initiated switches
            // INTO transfer (map-card endpoint set, stations-tab
            // pick, map-jump exit) present the native page and pull
            // the web endpoints; switches away dismiss it. The
            // native Timetable / Search pages follow the same rule
            // (web openPick lands here as tab 'stations'). Dismiss
            // non-matching pages first so a present's webView hide
            // is never undone by a later dismiss.
            if tab != "transfer" && transferActive { dismissNativeTransfer() }
            if tab != "stations" && stationsSearchActive { dismissNativeStationsSearch() }
            if tab != "notes" && notesActive { dismissNativeNotes() }
            if tab != "map" && realMapActive { dismissNativeRealMap() }
            if tab == "transfer" {
                presentNativeTransfer(webInitiated: true)
            } else if tab == "stations" {
                presentNativeStationsSearch()
            } else if tab == "more" {
                // System containers (26A18): the selection sync
                // below now really switches pages, so a
                // web-initiated entry must embed the page too.
                presentNativeSettings()
            } else if tab == "notes" {
                presentNativeNotes()
            } else if tab == "map" && mapGeoMode && !mapJumpMode {
                // Web-initiated entry to the map tab (e.g.
                // closeStations) with 地图 mode remembered.
                presentNativeRealMap()
            }
            view.backgroundColor = rootBackgroundColor() // Sidebar strip follows the tab's page background.
            updatePillVisibility()
            updateTransferVisibility()
            // 26E127 fix 10: same re-apply as setWebTab — the web-driven tab change can also land on transfer with a lost frame post.
            if tab == "transfer", let f = lastTransferFrame { placeTransfer(frame: f) }
            syncTabSelection(idx)
            updateSideBarSelection()
            // The native Siri-page switch only exists on the
            // Settings tab (26C101).
            if tab != "more" { hideNearbySmartSwitch(); hideCellularSwitch(); hideWifiSwitch() }
            if tab != "map" { hideMapCard(); hideMapStateOverlay() }
        } else if message.name == "mapJumpMode" {
            // 26F132: detail→map jump mode on/off (exit button).
            if let dict = message.body as? [String: Any] {
                setMapJumpMode(dict["on"] as? Bool == true)
            }
        } else if message.name == "cityMenu" {
            presentCityMenuPopover()
        } else if message.name == "splashDone" {
            splashFinished()
        } else if message.name == "whatsNew" {
            // 26E125: the web posts this build's What's New entry
            // from mounted() when the stored build differs. Hold it
            // until the splash ends; if the splash is already done
            // (late post), show it at once.
            if let dict = message.body as? [String: Any] {
                pendingWhatsNew = dict
                if !splashShowing && !whatsNewShowing && !PrivacyGate.shared.isShowing { showWhatsNewPage() }
            }
        } else if message.name == "splashState" {
            // 26C102: the page posts its resolved city + dark state
            // from an inline script at parse time — long before Vue
            // mounts and its cityChanged / themeState posts fire — so
            // the launch poster's persisted state gets an early,
            // independent correction even if the mounted() posts are
            // delayed or lost on device. Same keys the other handlers
            // write; the poster re-picks immediately.
            if let dict = message.body as? [String: Any] {
                if let city = dict["city"] as? String,
                   Self.allCityKeys.contains(city) {
                    UserDefaults.standard.set(city, forKey: "metro-city")
                    // 26G137 (user 2026-11-28: map tools-pill icons
                    // beige on the Beijing map): this post resolves
                    // the web's Home City first, so it can differ
                    // from the natively saved city the pills were
                    // tinted with at setup. Assigning currentCity
                    // without refreshing left the accent chrome on
                    // the old city's colour — and the later
                    // cityChanged post for the same city then hit
                    // its != guard and skipped the refresh too, so
                    // the Shenyang-gold tint survived onto Beijing.
                    // Mirror cityChanged: refresh on a real change.
                    if city != currentCity {
                        currentCity = city
                        refreshCityUI()
                    }
                }
                if let dark = dict["dark"] as? Bool {
                    UserDefaults.standard.set(dark, forKey: "metro-dark")
                    themeResolvedThisSession = true // the web's own report now outranks the launch resolution (26E109)
                }
                refreshSplashImage()
            }
        } else if message.name == "themeState" {
            // The web reports its effective appearance on every
            // applyTheme (launch + every change). Persist it so the
            // NEXT launch's native splash can pick the matching
            // light/dark poster before the page loads.
            if let dict = message.body as? [String: Any],
               let dark = dict["dark"] as? Bool {
                UserDefaults.standard.set(dark, forKey: "metro-dark")
                themeResolvedThisSession = true // the web's own report now outranks the launch resolution (26E109)
                // Also persist the web's theme MODE (system/light/dark)
                // when the report carries it, so the launch injection
                // can hand the web its exact previous appearance state.
                if let mode = dict["theme"] as? String {
                    UserDefaults.standard.set(mode, forKey: "metro-theme")
                }
                // Correct the launch poster in place if the launch
                // pick used a stale appearance (2026-11-20 fix).
                refreshSplashImage()
                view.backgroundColor = rootBackgroundColor()
                subTopCover?.backgroundColor = rootBackgroundColor() // iPad sub-view top cover follows the page background (2026-11-22).
                refreshSolidChrome() // 26F128: de-glassed pieces follow the theme.
            }
        } else if message.name == "cityChanged",
                  let dict = message.body as? [String: Any],
                  let city = dict["city"] as? String,
                  Self.allCityKeys.contains(city) {
            // The web switched cities (user switch or the startup
            // restore). Mirror it natively; the web already switched,
            // so do NOT call switchCity here (that would loop).
            UserDefaults.standard.set(city, forKey: "metro-city")
            if city != currentCity {
                currentCity = city
                refreshCityUI()
                // Native Timetable / Search pages follow the city
                // (sync-on-present covers tab entries; this covers
                // a switch landing while a page is up).
                if timetableActive { timetableStore?.syncFromShell() }
                if stationsSearchActive { stationsSearchStore?.syncFromShell() }
                if realMapActive { realMapStore?.syncFromShell() }
                // The transfer store follows too, even when its
                // tab is already up (user 2026-12-07: a
                // web-initiated switch left the transfer pill on
                // the old city, and re-picking the new city in
                // the picker then no-opped). No-op when the
                // store is already on this city.
                transferStore?.cityDidChange(city)
            }
            // Correct the launch poster in place if the launch pick
            // used a stale city (2026-11-20 fix).
            refreshSplashImage()
        } else if message.name == "langChanged",
                  let dict = message.body as? [String: Any],
                  let lang = dict["lang"] as? String {
            // The web switched languages. explicit == true only when the
            // user tapped a language option (or Follow System) in the
            // in-app picker; the startup restore post has explicit false
            // and must not become an override. The web already switched,
            // so do NOT call setLang on the web here (that would loop).
            let explicit = (dict["explicit"] as? Bool) ?? false
            setLang(lang, explicit: explicit)
        } else if message.name == "tabsFrame",
                  let dict = message.body as? [String: Any] {
            placeSortTabs(frame: dict)
        } else if message.name == "transferFrame",
                  let dict = message.body as? [String: Any] {
            placeTransfer(frame: dict)
        } else if message.name == "themeFrame",
                  let dict = message.body as? [String: Any] {
            placeThemeButtons(frame: dict)
        } else if message.name == "switchFrame",
                  let dict = message.body as? [String: Any] {
            placeSwitch(frame: dict)
        } else if message.name == "searchFieldFrame",
                  let dict = message.body as? [String: Any] {
            // 26F130 (fold-in 8): native search-field placement /
            // focus requests for the 搜索 + 时刻表 tabs.
            placeSearchField(frame: dict)
        } else if message.name == "profileFrame",
                  let dict = message.body as? [String: Any] {
            // 26E123 ⑤: profile page glass placement (info-card
            // backplate + Save / Redeem / Sign Out glass rows).
            placeProfile(frame: dict)
        } else if message.name == "mapCardFrame",
                  let dict = message.body as? [String: Any] {
            // 26E124: the map station card's state — the whole
            // card is native (placeMapCard).
            placeMapCard(dict)
        } else if message.name == "mapLabelFrame",
                  let dict = message.body as? [String: Any] {
            // Selected-station glass label frame/text from
            // the web's pan/zoom reporter (placeMapLabel).
            placeMapLabel(dict)
        } else if message.name == "stationPicked",
                  let dict = message.body as? [String: Any] {
            // The user tapped a web suggestion row: mirror the picked
            // station + line into the native field and dismiss the
            // keyboard (the web already set its own state).
            let which = dict["which"] as? String ?? "from"
            let name = dict["name"] as? String ?? ""
            let line = dict["line"] as? [String: Any]
            if which == "from" {
                fromField.text = name
                realMapStore?.fromStationName = name.isEmpty ? nil : name
            } else {
                toField.text = name
                realMapStore?.toStationName = name.isEmpty ? nil : name
            }
            // 26E110 P: the post carries ALL lines of the station;
            // show one pill per line. Older posts fall back to the
            // single picked line.
            if let lines = dict["lines"] as? [[String: Any]], !lines.isEmpty {
                applyBadges(which: which, lines: lines, pinnedKey: line?["key"] as? String)
            } else {
                applyBadge(which: which, line: line)
            }
            updateClearButtons()
            view.endEditing(true)
        } else if message.name == "fastNote",
                  let dict = message.body as? [String: Any] {
            // 26E121 H: the fast-transfer note is presented as a
            // NATIVE UIAlertController — the system Liquid Glass
            // alert on iOS 26 / SDK 27.2 — instead of the web-drawn
            // card (user: 改成真·液态玻璃 Apple UI). The web sends
            // the already-localized pieces (station name, the
            // station's note text verbatim, the tag title, the OK
            // label); the title composes as "{station} · 快速换乘".
            // Appearance (light/dark) is the system's own.
            let station = dict["station"] as? String ?? ""
            let note = dict["note"] as? String ?? ""
            let tag = dict["tag"] as? String ?? ""
            let ok = dict["ok"] as? String ?? "OK"
            if !note.isEmpty && presentedViewController == nil {
                let title = tag.isEmpty ? station : station + " · " + tag
                let alert = UIAlertController(title: title, message: note, preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: ok, style: .default, handler: nil))
                present(alert, animated: true, completion: nil)
            }
        } else if message.name == "note",
                  let dict = message.body as? [String: Any] {
            // 26H03: transient toast prompt — a centred pill
            // that fades on its own, never modal. The web
            // fallback draws the same pill in the DOM.
            if let text = dict["text"] as? String, !text.isEmpty { showToast(text) }
        } else if message.name == "redeemCode",
                  let dict = message.body as? [String: Any] {
            // 26E122: creator redemption input — a native
            // UIAlertController with a text field collects the code;
            // the entered text returns via window.__redeemEntered.
            presentRedeemInput(dict: dict)
        } else if message.name == "redeemNote",
                  let dict = message.body as? [String: Any] {
            // 26E122: creator redemption result — a native alert
            // carrying the web-composed (already localized) title
            // and message （兑换成功 / 兑换码无效）.
            let title = dict["title"] as? String ?? ""
            let msg = dict["message"] as? String ?? ""
            let ok = dict["ok"] as? String ?? "OK"
            if presentedViewController == nil {
                let alert = UIAlertController(title: title, message: msg.isEmpty ? nil : msg, preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: ok, style: .default, handler: nil))
                present(alert, animated: true, completion: nil)
            }
        } else if message.name == "commonCityPick",
                  let dict = message.body as? [String: Any] {
            // 26E122: Home City picker — a native action sheet (the
            // Use-My-Location row first, then the adapted cities).
            presentCommonCitySheet(dict: dict)
        } else if message.name == "recommendCity",
                  let dict = message.body as? [String: Any] {
            // 26E122: Home City location recommendation — a native
            // confirm alert ("推荐设为 {城市名}（约 N 公里）"); only a
            // confirm writes the city (via __recommendCityConfirmed).
            if presentedViewController == nil {
                let alert = UIAlertController(title: dict["title"] as? String ?? "",
                                              message: dict["message"] as? String ?? "", preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: dict["ok"] as? String ?? "OK", style: .default, handler: { _ in
                    self.webView.evaluateJavaScript("window.__recommendCityConfirmed && window.__recommendCityConfirmed(true)", completionHandler: nil)
                }))
                alert.addAction(UIAlertAction(title: dict["cancel"] as? String ?? "Cancel", style: .cancel, handler: { _ in
                    self.webView.evaluateJavaScript("window.__recommendCityConfirmed && window.__recommendCityConfirmed(false)", completionHandler: nil)
                }))
                present(alert, animated: true, completion: nil)
            }
        } else if message.name == "commonCityNote",
                  let dict = message.body as? [String: Any] {
            // 26E122: location unavailable for the Home City
            // recommendation — never silent: this alert, and on OK
            // the picker sheet comes back (the manual list).
            if presentedViewController == nil {
                let msg = dict["message"] as? String ?? ""
                let alert = UIAlertController(title: dict["title"] as? String ?? "",
                                              message: msg.isEmpty ? nil : msg, preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: dict["ok"] as? String ?? "OK", style: .default, handler: { _ in
                    if let p = self.lastCommonCityPick { self.presentCommonCitySheet(dict: p) }
                }))
                present(alert, animated: true, completion: nil)
            }
        } else if message.name == "timePicker",
                  let dict = message.body as? [String: Any] {
            let current = dict["departTime"] as? String
            presentSearchConditions(current: current, date: dict["searchDate"] as? String)
        } else if message.name == "openTransitApp" {
            openTransitApp()
        } else if message.name == "openRideCode",
                  let dict = message.body as? [String: Any] {
            openRideCode(link: dict["link"] as? String ?? "#小程序://乘车码/cZxzR2rsEppAxSv")
        } else if message.name == "requestLocation" {
            requestNearbyLocation()
        } else if message.name == "requestLocationPermission" {
            if let dict = message.body as? [String: Any], dict["query"] as? Bool == true {
                requestLocationPermission(queryOnly: true)
            } else {
                requestLocationPermission()
            }
        } else if message.name == "openURL",
                  let dict = message.body as? [String: Any] {
            openExternalURL(dict: dict)
        } else if message.name == "liveActivity" {
            if let dict = message.body as? [String: Any] {
                handleLiveActivity(dict)
            } else {
                // 26H08: a malformed body used to drop the post
                // silently; record it so About always has an answer.
                recordLAResult("guard:body")
            }
        } else if message.name == "clearCache" {
            clearWebCache()
        } else if message.name == "subView" {
            // Native sub-view back button (user 2026-11-18): the web posts
            // {open: Bool} whenever sub-view open-state changes — open is
            // true while any Settings sub-view or a timetable line detail
            // is open, false otherwise. It also posts {scroll: Bool}
            // while a sub-view is open (kept only as a state record now;
            // user 2026-11-20 22:53: the header is always shown while a
            // sub-view is open, scrolled or not). Malformed bodies are
            // ignored.
            if let dict = message.body as? [String: Any] {
                if let scrolled = dict["scroll"] as? Bool {
                    // A static page that actually scrolls (small
                    // screens) graduates to the normal frosted strip.
                    if scrolled { subViewStatic = false }
                    if let button = subViewBackButton, !button.isHidden {
                        setSubScrolled(scrolled)
                    }
                } else if let open = dict["open"] as? Bool {
                    if open {
                        subScrolled = (dict["scrolled"] as? Bool) ?? false
                        if let title = dict["title"] as? String, !title.isEmpty {
                            subTimetableMode = false
                            subDockTitle = title
                            subFrameCenter = nil
                        } else {
                            subTimetableMode = true
                            // The timetable detail keeps its title in the
                            // web's .tt-title row, so the native strip
                            // shows no centred title for it.
                            subDockTitle = nil
                            if let cx = dict["cx"] as? NSNumber, let cy = dict["cy"] as? NSNumber {
                                subFrameCenter = (CGFloat(cx.doubleValue), CGFloat(cy.doubleValue))
                            }
                        }
                        subViewStatic = (dict["static"] as? Bool) ?? false
                        // 26H04: the web flags the 客流数据 page so its
                        // native refresh button joins the strip
                        subFlowRefreshVisible = (dict["flow"] as? Bool) ?? false
                        dockSubViewBackButton()
                        // 26C102 stale-title fix: unhide the chrome
                        // BEFORE refreshing the header state.
                        // applySubScrollState refreshes the title text
                        // and strip height only while the back button
                        // is not hidden; the old order (refresh, then
                        // unhide) made the open-time refresh a no-op,
                        // so the previous page's title survived until
                        // the next scroll post — and a page that never
                        // scrolls (What's New) kept it for good.
                        setSubChromeVisible(true)
                        setTopChromeHidden(false) // 26E126 R: opening a sub-view re-shows the top chrome.
                        applySubScrollState(animated: false)
                    } else {
                        subViewStatic = false
                        subFlowRefreshVisible = false
                        setSubViewHeader(title: nil)
                        setSubChromeVisible(false)
                        setTopChromeHidden(false) // 26E126 R: closing a sub-view re-shows the top chrome.
                        // No sub-view open: the Siri page (and its
                        // native switch) is gone too (26C101). Opening
                        // a DIFFERENT sub-view posts fresh zero frames
                        // from the web, which hide it the same way.
                        hideNearbySmartSwitch()
                        hideCellularSwitch(); hideWifiSwitch()
                    }
                }
            }
        } else if message.name == "glassSettings",
                  let dict = message.body as? [String: Any] {
            // 26H05: the web fallback 外观 page's Liquid Glass
            // sliders post opacities (0...1) per scope; apply
            // natively without echoing back to the web.
            setGlassOpacity(tab: (dict["tab"] as? NSNumber)?.doubleValue,
                            general: (dict["general"] as? NSNumber)?.doubleValue,
                            query: (dict["query"] as? NSNumber)?.doubleValue,
                            notifyWeb: false)
            // Keep the single-slider store (GlassSettings.tint)
            // in sync with the web fallback's per-scope values
            // (the notification re-applies the average natively
            // and mirrors it back to the web CSS vars).
            GlassSettings.tint = CGFloat((glassTab + glassGeneral + glassQuery) / 3)
        } else if message.name == "flowRefreshState" {
            // 26H04: the web reports the manual 客流 refresh fetch
            // state; mirror it as the button's activity indicator
            // and disable re-taps while a fetch is in flight. The
            // pre-iOS-26 fallback button has no configuration, so
            // the indicator simply doesn't show there.
            if let dict = message.body as? [String: Any], let loading = dict["loading"] as? Bool {
                if var cfg = flowRefreshButton?.configuration {
                    cfg.showsActivityIndicator = loading
                    flowRefreshButton?.configuration = cfg
                }
                flowRefreshButton?.isEnabled = !loading
            }
        } else if message.name == "subDrag" {
            // 26G139: swipe-back drag offset for the header strip
            // (see setSubDragOffset). Posted on every drag frame
            // report; the finishers post 0.
            if let dict = message.body as? [String: Any], let dx = dict["dx"] as? Double {
                setSubDragOffset(CGFloat(dx))
            }
        } else if message.name == "topChrome" {
            // 26E126 R: iPad scroll-hide for the top chrome.
            if let dict = message.body as? [String: Any], let hide = dict["hide"] as? Bool {
                setTopChromeHidden(hide)
            }
        } else if message.name == "mapState",
              let dict = message.body as? [String: Any],
              let downloaded = dict["downloaded"] as? [String] {
            // 26E126 J: the web reports which cities have a
            // downloaded line map. Rebuild the city pill menu so
            // its download affordances match, and refresh the
            // download button's count.
            downloadedMapCities = Set(downloaded)
            if let lm = dict["lineMaps"] as? Int { downloadedLineMapCount = lm }
            cityPill.menu = cityMenu()
            mapsDownloadLabel?.text = L("map.downloaded").replacingOccurrences(of: "{n}", with: "\(downloadedLineMapCount)")
        } else if message.name == "mapsDownloadFrame",
                  let dict = message.body as? [String: Any] {
            placeMapsDownload(frame: dict)
        } else if message.name == "cityDownloadFrame",
                  let dict = message.body as? [String: Any],
                  let cities = dict["cities"] as? [[String: Any]] {
            placeCityDownloadButtons(frames: cities)
        } else if message.name == "departFrame",
                  let dict = message.body as? [String: Any] {
            placeDepartButton(frame: dict)
        } else if message.name == "mapStateFrame",
                  let dict = message.body as? [String: Any] {
            placeMapState(frame: dict)
        } else if message.name == "railBtnFrame",
                  let dict = message.body as? [String: Any] {
            placeRailBtn(frame: dict)
        } else if message.name == "airportBtnFrame",
                  let dict = message.body as? [String: Any] {
            placeAirportBtn(frame: dict)
        } else if message.name == "cityAppBtnFrame",
                  let dict = message.body as? [String: Any] {
            placeCityAppBtn(frame: dict)
        } else if message.name == "addShortcut",
                  let dict = message.body as? [String: Any],
                  let sid = dict["id"] as? String,
                  SubwayShortcutID(rawValue: sid) != nil {
            // Siri Shortcuts (Settings -> 通用 -> Siri快捷指令):
            // the web posts {id} when the user taps a shortcut row.
            presentShortcutSetup(for: sid)
        } else if message.name == "saveCardFace",
                  let dict = message.body as? [String: Any],
                  let cid = dict["id"] as? String {
            // 特色卡面 web download button (top-right): save the
            // 1536x969 design to Photos (add-only). Artwork is
            // not bundled: CardFaceRemote serves the Caches/
            // CardFaces copy or downloads web/cardface-*.b64
            // (jsDelivr -> GitHub raw) first. Whitelisted ids
            // only; offline without cache saves nothing (the
            // web page shows the offline hint in the frame).
            let names = ["bj22": "CardFaceBJ22", "bjxiong": "CardFaceBJXiong",
                         "sy": "CardFaceSY", "km": "CardFaceKM", "nc": "CardFaceNC", "hk": "CardFaceHK", "xz": "CardFaceXZ", "xm": "CardFaceXM", "wuhu": "CardFaceWUHU", "wz": "CardFaceWZ", "wlmq": "CardFaceWLMQ", "sx": "CardFaceSX", "nb": "CardFaceNB", "mo": "CardFaceMO",
                         "hb": "CardFaceHB", "dl": "CardFaceDL", "jh": "CardFaceJH", "cz": "CardFaceCZ", "cq": "CardFaceCQ", "sz": "CardFaceSZ", "cc": "CardFaceCC", "cd": "CardFaceCD", "qd": "CardFaceQD", "sjz": "CardFaceSJZ", "tj": "CardFaceTJ", "wx": "CardFaceWX", "ly": "CardFaceLY", "dg": "CardFaceDG", "ty": "CardFaceTY", "nt": "CardFaceNT", "lz": "CardFaceLZ", "hhht": "CardFaceHHHT", "tz": "CardFaceTZ", "gz": "CardFaceGZ", "gz13": "CardFaceGZ13", "bjcity": "CardFaceBJCITY", "sh": "CardFaceSH"]
            if let name = names[cid] {
                if let img = CardFaceRemote.cachedImage(name) {
                    UIImageWriteToSavedPhotosAlbum(
                        img, self,
                        #selector(cardFaceSaved(_:didFinishSavingWithError:contextInfo:)), nil)
                } else {
                    Task { [weak self] in
                        guard let self,
                              let img = await CardFaceRemote.image(name)
                        else { return }
                        await MainActor.run {
                            UIImageWriteToSavedPhotosAlbum(
                                img, self,
                                #selector(cardFaceSaved(_:didFinishSavingWithError:contextInfo:)), nil)
                        }
                    }
                }
            }
        } else if message.name == "mapFileExport",
                  let dict = message.body as? [String: Any] {
            handleMapFileExport(dict)
        } else if message.name == "notifAuth" {
            // 26H06: Siri settings page asks for notification
            // permission (last-train alerts). Reuses the trip
            // permission ask: prompts only when undecided.
            requestTripNotificationPermission()
        } else if message.name == "mapProgress",
                  let dict = message.body as? [String: Any],
                  let done = dict["done"] as? Int,
                  let total = dict["total"] as? Int {
            updateMapsDownloadUI(done: done, total: total,
                                 percent: (dict["percent"] as? NSNumber)?.intValue,
                                 progress: (dict["progress"] as? String) ?? "")
        } else if message.name == "openLanguage" {
            // Native Language picker (user 2026-11-19): the web posts
            // here instead of opening its own 语言 sub-view (the template
            // falls back to the web sub-view if this handler is absent).
            // No body is needed.
            presentLanguage()
        } else if message.name == "openAppearance" {
            // Native Appearance picker (user 2026-11-19): the web posts
            // here instead of opening its own 外观 sub-view (the template
            // agent falls back to the web sub-view if this handler is
            // absent). No body is needed.
            presentAppearance()
        }
    }

    @objc func cardFaceSaved(_ image: UIImage,
                             didFinishSavingWithError error: Error?,
                             contextInfo: UnsafeRawPointer?) {
        // No web callback: permission prompt / Photos result
        // is system UI; nothing to report back.
    }

    // Clear cache (user 2026-11-18, Settings General -> Clear cache):
    // the web posts to the "clearCache" message handler. Clears the web
    // view's HTTP disk/memory cache and the cached briefing (localStorage
    // 'metro-briefing') only. It does NOT touch UserDefaults preferences
    // (city, language, theme, search mode/payment), the web localStorage
    // search history ('metro-search-history'), city/language mirrors, or
    // the bundled offline files. A full
    // WKWebsiteDataStore.allWebsiteDataTypes() wipe is deliberately NOT
    // used: it would also erase localStorage, including search history.
    // No web callback is wired: no cacheCleared receiver exists in
    // web/template.html (checked 2026-11-18), so the web shows its own
    // confirmation after posting. The briefing re-seeds from the inlined
    // BRIEFING_SEED and re-fetches on next load.
    func clearWebCache() {
        // HTTP disk + memory cache.
        WKWebsiteDataStore.default().removeData(
            ofTypes: [WKWebsiteDataTypeDiskCache, WKWebsiteDataTypeMemoryCache],
            modifiedSince: .distantPast,
            completionHandler: {})
        // Briefing cache only (localStorage 'metro-briefing'); leave
        // metro-city / metro-lang / metro-search-history untouched.
        webView.evaluateJavaScript("try{localStorage.removeItem('metro-briefing');}catch(e){}", completionHandler: nil)
    }

    // MARK: - subwaymotion:// deep links
    // URLs arrive here from SceneDelegate (warm open) or from the
    // cold-launch urlContexts (stashed until the page loads). (The
    // Siri Shortcuts intents that also used this path were removed
    // in 26F128 at the user's request.) Routing reuses the existing
    // native/web entry points only — no new navigation path.

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        webPageReady = true
        // Fresh page: force a bar-frame report even if the value
        // has not changed since the last page (26E115).
        lastBarClearance = -1
        reportBarFrame()
        flushPendingDeepLink()
    }

    // 26H05: App Intent deep link delivered in-process; clear
    // the stash so the didBecomeActive consume cannot re-apply.
    @objc func handleIntentDeepLink(_ note: Notification) {
        guard let url = note.userInfo?["url"] as? URL else { return }
        UserDefaults.standard.removeObject(forKey: SubwayDeepLink.pendingKey)
        handleDeepLink(url)
    }

    @objc func consumePendingIntentDeepLink() {
        guard let url = SubwayDeepLink.consumePending() else { return }
        handleDeepLink(url)
    }

    func handleDeepLink(_ url: URL) {
        guard url.scheme == "subwaymotion" else { return }
        guard webPageReady else { pendingDeepLinkURL = url; return }
        applyDeepLink(url)
    }

    // Apply a stashed deep link once the page is ready. The Vue app
    // mounts during page parse, so window.metroApp is normally present
    // at didFinish; retry briefly if it is not there yet.
    func flushPendingDeepLink(attempt: Int = 0) {
        guard let url = pendingDeepLinkURL else { return }
        webView.evaluateJavaScript("!!(window.metroApp && window.metroApp.setTab)") { [weak self] result, _ in
            guard let self = self else { return }
            if (result as? Bool) == true {
                self.pendingDeepLinkURL = nil
                self.applyDeepLink(url)
            } else if attempt < 10 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                    self?.flushPendingDeepLink(attempt: attempt + 1)
                }
            } else {
                // Give up silently; the app still opens normally.
                self.pendingDeepLinkURL = nil
            }
        }
    }

    func applyDeepLink(_ url: URL) {
        guard url.scheme == "subwaymotion", let host = url.host else { return }
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func q(_ name: String) -> String? { query.first(where: { $0.name == name })?.value }
        // 26H08 (user Siri spec): optional city parameter. Switch
        // city first, then let the web settle before any station
        // name is resolved against the new city's data.
        let validCities = Self.allCityKeys
        if let cityParam = q("city"), validCities.contains(cityParam), cityParam != currentCity {
            pickCity(cityParam)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                self?.applyDeepLinkBody(host: host, q: q)
            }
            return
        }
        applyDeepLinkBody(host: host, q: q)
    }

    private func applyDeepLinkBody(host: String, q: (String) -> String?) {
        switch host {
        case "open":
            setWebTab(index: 0)
        case "first-train", "last-train", "search":
            // The timetable merged into Search (2026-11-30):
            // land on the Search tab and resolve the station
            // natively (found opens its station detail there;
            // not found prefills the search so the user picks
            // from the filtered list — voice-recognised names
            // are often slightly off; never a silent no-op,
            // never a bare error). stationsDeepLinkStation
            // creates the store if needed and stashes the
            // request until its data is ready.
            setWebTab(index: 2)
            if let station = q("station"), !station.isEmpty {
                stationsDeepLinkStation(station)
            }
        case "route":
            setWebTab(index: 0)
            let from = q("from") ?? ""
            let to = q("to") ?? ""
            // 规划途径车站 (2026-12-06): optional via chain
            // (station names joined by →, the Notes chain
            // separator). Only the native store plans vias; the
            // web fallback below stays point-to-point.
            let vias = (q("via") ?? "").split(separator: "→")
                .map(String.init).filter { !$0.isEmpty }
            // Native Transfer page (26H08): drive the native store
            // (setNativeQuery semantics + resolve + search when
            // both ends resolve; unresolvable names stay in the
            // fields for the suggestion lists).
            if let store = transferStore {
                store.applyDeepLinkRoute(from: from, to: to, vias: vias)
                return
            }
            if !from.isEmpty {
                webView.evaluateJavaScript("window.metroApp && window.metroApp.setNativeQuery('from', \(jsString(from)))", completionHandler: nil)
            }
            if !to.isEmpty {
                webView.evaluateJavaScript("window.metroApp && window.metroApp.setNativeQuery('to', \(jsString(to)))", completionHandler: nil)
            }
            // doSearch() only when BOTH stations are given AND both
            // resolve. With a missing station it would run on empty
            // fields; with an unresolvable name the web shows its
            // own error. 26H08: when a name does not resolve, leave
            // the fields filled — the suggestion lists let the user
            // pick the right stations (no error, no silent no-op).
            if !from.isEmpty && !to.isEmpty {
                let checkJS = "(function(){var a=window.metroApp;if(!a)return false;return !!(a.resolveStation(\(jsString(from)))&&a.resolveStation(\(jsString(to))));})()"
                webView.evaluateJavaScript(checkJS) { [weak self] result, _ in
                    if (result as? Bool) == true {
                        self?.webView.evaluateJavaScript("window.metroApp && window.metroApp.doSearch()", completionHandler: nil)
                    }
                }
            }
        case "nearby", "nearest-station":
            // 26H05: nearest-station is the user's named link
            // （查询最近车站）; same flow as the older nearby host.
            setWebTab(index: 0)
            requestNearbyLocation()
        case "line-map":
            // 26H05: 打开线路图 (user's named link). 2026-12-01:
            // the link names the LINE map, so a remembered
            // 地图 (MapKit) view mode steps aside for it.
            if mapGeoMode {
                mapGeoMode = false
                mapPlanGeoMode = false
                UserDefaults.standard.set(false, forKey: "metro-map-geo")
                UserDefaults.standard.set(false, forKey: "metro-map-plangeo")
                syncMapGeoModeToWeb()
                if realMapActive { dismissNativeRealMap() }
                cityPill.menu = cityMenu()
            }
            setWebTab(index: 1)
        case "timetable":
            // Former timetable tab: open the named line's
            // station list on the Search page instead.
            setWebTab(index: 2)
            if let line = q("line"), !line.isEmpty {
                stationsDeepLinkLine(line)
            }
        case "transit-card":
            // Widget 一卡通 entry (2026-12-18): same jump as
            // the in-app 一卡通 button for the (possibly
            // just-switched) city.
            openTransitApp()
        case "ride-code":
            // Widget 乘车码 entry: WeChat ride-code
            // mini-program, same link as the in-app row.
            openRideCode(link: "#小程序://乘车码/cZxzR2rsEppAxSv")
        case "apple-pay":
            // Widget Apple Pay tile (2026-12-18): same
            // wallet:// jump as the Ride page entry.
            openExternalURL(dict: ["url": "wallet://", "fallback": ""])
        case "meeting":
            // Widget 集结点 tile (2026-12-18): land on the
            // Ride tab and open the meeting page. The store
            // is created by presentNativeTransfer on tab
            // entry; retry briefly until it exists (cold
            // launch through the widget).
            setWebTab(index: 0)
            func openMeetingWhenReady(_ attempt: Int) {
                if let store = transferStore {
                    store.openMeeting()
                } else if attempt < 10 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        openMeetingWhenReady(attempt + 1)
                    }
                }
            }
            openMeetingWhenReady(0)
        default:
            break
        }
    }

    override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
        if keyPath == "canGoBack" {
            backButton.isHidden = !webView.canGoBack
        }
    }

    deinit {
        webView.removeObserver(self, forKeyPath: "canGoBack")
        NotificationCenter.default.removeObserver(self)
    }

    // window.open() and target=_blank links have no target frame:
    // open them in this web view instead of dropping them.
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            if url.isFileURL {
                webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
            } else {
                webView.load(URLRequest(url: url))
            }
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }
}

// MARK: - iPhone floating tab bar (26E113) — RETIRED in 26E115
//
// This class is NOT instantiated anywhere since 26E115: the user
// ruled the hand-drawn bar "not Apple UI Liquid Glass, cannot
// slide", and the iPhone bottom bar is the system UITabBar again
// (see the tab bar setup in viewDidLoad). Kept only as a record of
// the 26E113–26E114 implementation; do not resurrect it as the
// visible bar.
//
// Custom-drawn replacement for the iPhone bottom UITabBar, built to
// the user's measured reference (402pt-wide device screenshot):
// capsule ≈375pt wide (13pt side margins, set by the constraints in
// viewDidLoad), 66pt tall, corner radius = half the height, floating
// 10pt above the safe-area bottom, Liquid Glass body. Inside: 5
// equal cells, each a 30pt icon above an 11pt title — content
// ≈46pt, centred, ZERO clipping by construction: every frame is
// computed from the 66pt height in layoutSubviews (icon y 10 h 30;
// title y 42 h 14; content bottom edge 56, leaving 10pt below),
// never from a system bar's internal layout (the 26E112 UITabBar
// pinned to 62pt overflowed exactly that internal layout and cut
// the titles in half).
// Selected: system-blue icon + title over a light-grey pill inset
// 4pt on each side (translucent light grey in dark mode).
// Unselected: .label (black in light mode, white in dark mode).
// iPhone only — iPad keeps its top UITabBar capsule and the Duo
// keeps its right sidebar; both are untouched.
final class PhoneTabBarView: UIView {
    var onSelect: ((Int) -> Void)?
    private(set) var selectedIndex: Int = 1

    private let iconSide: CGFloat = 30
    private let titleFont = UIFont.systemFont(ofSize: 11)
    private var titles: [String] = []
    private var images: [UIImage?] = []
    private let glassView: UIVisualEffectView
    private let pillView = UIView()
    private var buttons: [UIButton] = []
    private var iconViews: [UIImageView] = []
    private var titleLabels: [UILabel] = []

    override init(frame: CGRect) {
        // Bottom bar: system decides — the Liquid Glass
        // on/off switch must NOT touch it.
        if #available(iOS 26.0, *) {
            glassView = UIVisualEffectView(effect: UIGlassEffect(style: .regular))
        } else {
            glassView = UIVisualEffectView(effect: UIBlurEffect(style: .systemMaterial))
        }
        super.init(frame: frame)
        backgroundColor = .clear
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.18
        layer.shadowRadius = 16
        layer.shadowOffset = CGSize(width: 0, height: 6)
        glassView.layer.cornerRadius = 33
        glassView.clipsToBounds = true
        glassView.layer.borderWidth = 0.5
        glassView.layer.borderColor = UIColor.separator.withAlphaComponent(0.35).cgColor
        addSubview(glassView)
        pillView.layer.cornerRadius = 27
        pillView.backgroundColor = UIColor(dynamicProvider: { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(white: 1, alpha: 0.16)
                : UIColor.systemGray5
        })
        addSubview(pillView)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(titles: [String], images: [UIImage?], selected: Int) {
        self.titles = titles
        self.images = images
        selectedIndex = selected
        for b in buttons { b.removeFromSuperview() }
        buttons = []
        iconViews = []
        titleLabels = []
        for i in titles.indices {
            let btn = UIButton(type: .custom)
            btn.tag = i
            btn.addTarget(self, action: #selector(cellTapped(_:)), for: .touchUpInside)
            addSubview(btn)
            buttons.append(btn)
            let iv = UIImageView()
            iv.contentMode = .scaleAspectFit
            iv.isUserInteractionEnabled = false
            addSubview(iv)
            iconViews.append(iv)
            let lb = UILabel()
            lb.font = titleFont
            lb.textAlignment = .center
            lb.isUserInteractionEnabled = false
            addSubview(lb)
            titleLabels.append(lb)
        }
        applyContent()
        setNeedsLayout()
    }

    func reloadTitles(_ titles: [String]) {
        self.titles = titles
        applyContent()
    }

    func setSelected(_ idx: Int) {
        guard idx >= 0 && idx < titles.count else { return }
        let changed = idx != selectedIndex
        selectedIndex = idx
        applyContent()
        if changed && bounds.width > 0 {
            UIView.animate(withDuration: 0.22) { self.layoutPill() }
        } else {
            layoutPill()
        }
    }

    private func applyContent() {
        for i in titles.indices {
            let selected = i == selectedIndex
            let tint: UIColor = selected ? .systemBlue : .label
            iconViews[i].image = images[i]?.withRenderingMode(.alwaysTemplate)
            iconViews[i].tintColor = tint
            titleLabels[i].text = titles[i]
            titleLabels[i].textColor = tint
        }
    }

    @objc private func cellTapped(_ sender: UIButton) {
        onSelect?(sender.tag)
    }

    private func layoutPill() {
        guard !titles.isEmpty, bounds.width > 0 else { return }
        let cellW = bounds.width / CGFloat(titles.count)
        pillView.frame = CGRect(x: CGFloat(selectedIndex) * cellW + 4, y: 6, width: cellW - 8, height: bounds.height - 12)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        glassView.frame = bounds
        layoutPill()
        guard !titles.isEmpty else { return }
        let cellW = bounds.width / CGFloat(titles.count)
        // Content block: 10pt top pad + 30pt icon + 2pt gap + 14pt
        // title = 56pt of the 66pt capsule (10pt below) — computed
        // in code, so the title can never be clipped by the
        // capsule's bottom edge.
        for i in titles.indices {
            let cellX = CGFloat(i) * cellW
            buttons[i].frame = CGRect(x: cellX, y: 0, width: cellW, height: bounds.height)
            iconViews[i].frame = CGRect(x: cellX + (cellW - iconSide) / 2, y: 10, width: iconSide, height: iconSide)
            titleLabels[i].frame = CGRect(x: cellX, y: 42, width: cellW, height: 14)
        }
    }
}
