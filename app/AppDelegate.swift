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
        // 26C74: widget timetable dedup — the appex no longer
        // bundles timetable/*.json; sync the app's copy into
        // the App Group container for WidgetData to read
        // (background, no-op when the group is absent).
        WidgetTimetableSync.syncOnLaunch()
        Self.applyDec26AlternateIconIfNeeded(application)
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

    /// Pink Line-22 window ends 2026-12-27 00:00
    /// Asia/Shanghai (user 2026-12-26: 明天起全恢复蓝，
    /// 粉色明天00:00自动去掉，不用新编). The pink
    /// artwork stays the PRIMARY AppIcon so today's
    /// TestFlight list / home screen are pink; the blue
    /// artwork rides as the BlueIcon alternate
    /// (make_iconset.py / build.sh --alternate-app-icon).
    /// From the window end, switch the home-screen icon
    /// to BlueIcon automatically — no new build needed.
    /// Before the end, clear any BlueIcon / stale C81
    /// Dec26Icon alternate so the pink primary shows.
    /// Runs on launch and on every didBecomeActive, so
    /// crossing midnight in the background restores on
    /// return; a foreground crossing restores on the
    /// next activation. Note: the TestFlight list always
    /// shows the primary (pink) icon for this build —
    /// only a later build with a blue primary changes
    /// that surface.
    static func applyDec26AlternateIconIfNeeded(
        _ application: UIApplication
    ) {
        guard application.supportsAlternateIcons else { return }
        if Dec26PinkTheme.ended {
            guard application.alternateIconName != "BlueIcon",
                  let icons = Bundle.main.infoDictionary?[
                      "CFBundleIcons"] as? [String: Any],
                  let alternates = icons[
                      "CFBundleAlternateIcons"] as? [String: Any],
                  alternates["BlueIcon"] != nil
            else { return }
            application.setAlternateIconName("BlueIcon") { _ in }
        } else if application.alternateIconName == "BlueIcon"
            || application.alternateIconName == "Dec26Icon" {
            application.setAlternateIconName(nil) { _ in }
        }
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
    /// C50 Duo P1: centre-X offset so a centred dialog card
    /// sits wholly on the wider side of an active vertical
    /// hinge instead of straddling the crease. 0 flat/pre-27.1.
    var duoDialogCenterXOffset: CGFloat {
        guard let hinge = duoHingeFrame, let win = window,
              hinge.height > hinge.width else { return 0 }
        let leftW = hinge.minX, rightW = win.bounds.width - hinge.maxX
        let centre = leftW >= rightW ? leftW / 2 : hinge.maxX + rightW / 2
        return centre - win.bounds.width / 2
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
    var cityPillTrailingConstraint: NSLayoutConstraint? // 26C29 Duo right side
    var cityPillHeightConstraint: NSLayoutConstraint?
    var cityPillWidthConstraint: NSLayoutConstraint? // Duo 44pt round tool button
    var cityPillCenterXConstraint: NSLayoutConstraint? // C44 Duo right-column axis
    // C74 Duo贴边①: trip-cancel capsule anchors. Non-Duo
    // keeps leading-under-city-pill; Duo centres it on
    // the right-column axis below the tools pill (see
    // syncMapToolsLayout) — leading-aligning the wider
    // capsule to the 44pt city button hung its trailing
    // half off the window edge over the ellipsis button
    // (配线图页截图 2026-12-24).
    var tripCancelLeadingConstraint: NSLayoutConstraint?
    var tripCancelCenterXConstraint: NSLayoutConstraint?
    var tripCancelTopConstraint: NSLayoutConstraint?
    var tripCancelDuoTopConstraint: NSLayoutConstraint?
    var mapExitSizeConstraints: [NSLayoutConstraint] = []
    // C74: jump-mode exit leading anchor, re-pointed at
    // the measured leading side-tool axis on Duo in
    // syncMapToolsLayout (was fixed safe-area + 20,
    // which double-counted the left reserve in folded
    // left-landscape). Non-Duo keeps safe-area + 12.
    var mapExitLeadingConstraint: NSLayoutConstraint?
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
    // 2026年12月线网图 (2026-12-20 user): operating network +
    // only the newly added Beijing 22号线; all other
    // construction lines live on 建设地图 only.
    var mapDec2026Mode = UserDefaults.standard.bool(forKey: "metro-map-dec2026")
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
    // 26H03: transient toast pill (note bridge).
    var toastPill: UIVisualEffectView?
    var toastLabel: UILabel?
    var toastTimer: Timer?
    var cellularApplying = false
    var wifiApplying = false
    var nearbySmartApplying = false
    // 26E122: the last Home City picker payload, kept so the
    // location-unavailable alert can hand the user straight back
    // to the manual list (re-presenting the same action sheet).
    var lastCommonCityPick: [String: Any]?
    // Web view's origin in the main view: the web view is full-screen
    // on every device (build 63 removed the iPad top strip), so the
    // origin is (0, 0) and web getBoundingClientRect coordinates map
    // 1:1 to main-view space. Kept as a property so the frame
    // placement code (placeTransfer / placeSortTabs /
    // placeThemeButtons) does not need to know the layout.
    var webOffset: CGPoint { webView.frame.origin }
    // Native Liquid Glass transfer input area (build 37): a glass card
    // holding the two station text fields + swap button, and a glass
    // 搜索 button, overlaid on the web panel's .tr-fields / .tr-search
    // rows (frame-positioned from the web, like sortTabs). The web
    // suggestion dropdown stays web and appears below the card.
    var transferCard: UIView!
    var transferEffectView: UIVisualEffectView!
    var transferSwapButton: UIButton!
    var transferSearchButton: UIButton!
    // 26E123 ⑥: full-row tap layers for the transfer card — each
    // covers its row band at full card width UNDER the row contents,
    // so tapping any blank part of a row focuses that row's field.
    // The swap button and the badge / clear buttons are added above
    // them and keep their own taps.
    var fromRowTap: UIButton!
    var toRowTap: UIButton!
    // Profile page native Liquid Glass pieces. 26E123 ⑤ shipped
    // a clear-glass BACKPLATE for the info card plus three glass
    // rows (Save / Redeem / Sign Out); on device the backplate
    // blurred the web rows under it into mush. 26E124: the info
    // card is rendered ENTIRELY natively (profileInfoCard: glass
    // card + native nickname field + native labels, rebuilt from
    // the profileFrame payload's rows) — the web card is only a
    // layout anchor now. The three glass rows are unchanged. The
    // identity badges are NOT glass (user exception) and stay web
    // plain-solid chips.
    var profileInfoCard: UIView!
    var profileInfoStack: UIStackView!
    var profileNameField: UITextField?
    var profileRowsSignature: String = ""
    // 26E124: the map station card — rendered ENTIRELY natively
    // (Liquid Glass card, native badges at 60% of the web badge
    // size, native buttons) from the web's mapCardFrame posts.
    // 26H08: the card content is SwiftUI (MapStationCard.swift);
    // mapCardView stays as the glass container it rides in.
    var mapCardView: UIView!
    var mapCardHost: MapStationCardHost!
    // Selected-station name label on the line/track map
    // (user 2026-12-17 「选中站名标签改原生液态玻璃」):
    // a native UIGlassEffect chip (mapLabelGlassEffect,
    // tinted more solid 2026-12-17) whose frame/text the
    // web reports via mapLabelFrame as the map pans/zooms;
    // zh over en, no hand backing plate.
    var mapLabelGlass: UIVisualEffectView?
    var mapLabelZh: UILabel?
    var mapLabelEn: UILabel?
    // 1.1.1 (26A01): semi-opaque plate under the map card's clear
    // glass (iOS 26+ only) so the map stops showing through the
    // card text in dark mode. Nil on the pre-26 solid path.
    var mapCardBaseView: UIView?
    var mapCardGlassView: UIVisualEffectView?
    var profileSaveRow: UIView!
    var profileSaveLabel: UILabel!
    var profileRedeemRow: UIView!
    var profileRedeemLabel: UILabel!
    var profileLogoutRow: UIView!
    var profileLogoutLabel: UILabel!
    var fromField: UITextField!
    var toField: UITextField!
    // Label buttons beside the native transfer fields (出发/到达), stored
    // so applyLanguage() can retitle them on a language change.
    var fromLabelBtn: UIButton?
    var toLabelBtn: UIButton?
    // Line badges per field (26E110 P): a horizontal stack of pills,
    // one per line serving the picked station (interchange stations
    // show ALL their lines side by side). Buttons are pooled per
    // field and re-titled/re-coloured by applyBadges.
    var fromBadgeStack: UIStackView!
    var toBadgeStack: UIStackView!
    var fromBadges: [UIButton] = []
    var toBadges: [UIButton] = []
    // 26E121 G: the line key each end is pinned to (nil = by station).
    var fromPinnedKey: String?
    var toPinnedKey: String?
    var fromClear: UIButton!
    var toClear: UIButton!
    // Line info currently shown in each field's badge, as
    // {name, color, text} (hex strings from the web); nil = no badge.
    var fromLineInfo: [String: Any]?
    var toLineInfo: [String: Any]?
    // Native Liquid Glass quick-action row (transfer page): the
    // three pills under the search button — transit app / 附近车站
    // / Apple Pay — overlaid on the web's .tr-actions row
    // (frame-positioned from the web, like the transfer card).
    // The web keeps the row as an invisible spacer and reports its
    // frame plus the current transit label / nearby loading state
    // in the same transferFrame posts; the icon images (the SAME
    // App Store artwork the web row shows, inlined into the page
    // from web/*-icon.b64) ride along only when they change and
    // are decoded + cached here.
    var transitAppButton: UIButton!
    var nearbyStationsButton: UIButton!
    var applePayButton: UIButton!
    var actionTransitLabel = ""
    var actionNearbyLoading = false
    var actionTransitIconURL = ""
    var actionTransitIcon: UIImage?
    var actionPinIconURL = ""
    var actionPinIcon: UIImage?
    // Web tab keys, in the same order as the native tab bar items.
    var tabKeys: [String] {
        // 2026-12-01 (user): back to four tabs （换乘 / 线路图 /
        // 搜索 / 设置）. The real MapKit map （车站地图， added
        // 2026-11-30 as its own tab) is no longer a tab — it is
        // the 地图 view mode of the 线路图 tab, picked from the
        // map tab's top-left menu （线路图 / 配线图 / 地图）.
        // 2026-12-01 (user, later the same day): five tabs again —
        // the old 车站地图 slot (4th) is now 车站通长， the native
        // vertical line diagram (LineDiagramView.swift).
        // 2026-12-03 (user): 车站通长融入搜索 — the diagram is
        // embedded in the Search tab's line-stations page
        // （列表 / 通长 toggle); its old 4th slot becomes
        // 备忘录 (Notes, blank placeholder for now).
        ["transfer", "map", "stations", "notes", "more"]
    }
    // Titles / images aligned with tabKeys.
    func tabTitles() -> [String] {
        [L("tab.transfer"), L("tab.map"), L("tab.stations"), L("tab.notes"), L("tab.more")]
    }
    func tabImages() -> [UIImage?] {
        // Solid-filled glyphs (26E110, user: the 26E109 bar still
        // read as thin outline icons; match the reference app's
        // filled set). SF Symbols with a true .fill variant use it
        // (map.fill / gearshape.fill — all verified in the SF
        // Symbols catalog). magnifyingglass has NO fill variant
        // in the catalog (verified) — it reads solid through the
        // BOLD symbol configuration applied where the images are
        // rendered (tabBarItemImage for the tab bars,
        // sideBarButtonConfig for the Duo sidebar). The timetable
        // stays the bundled PNG, regenerated solid in 26E110 (see
        // tabBarItemImage).
        // 2026-12-03 (user): the first tab （乘车， renamed from
        // 换乘） uses the user's metro-train artwork and the 4th
        // tab （备忘录） the user's note artwork — both extracted
        // to alpha-mask template PNGs (web/ride-icon*.b64 /
        // web/notes-icon*.b64, decoded by build.sh) so they tint
        // with the bar's normal/selected states like the symbols.
        [
            UIImage(named: "RideIcon")?.withRenderingMode(.alwaysTemplate),
            // 2026-12-12 (user): 线网地图 tab uses the user's
            // stacked-lines artwork, extracted to an alpha-mask
            // template PNG (web/map-tab-icon*.b64) like Ride/Notes.
            UIImage(named: "MapTabIcon")?.withRenderingMode(.alwaysTemplate) ?? UIImage(systemName: "map.fill"),
            UIImage(systemName: "magnifyingglass"),
            UIImage(named: "NotesIcon")?.withRenderingMode(.alwaysTemplate),
            UIImage(systemName: "gearshape.fill"),
        ]
    }
    // Tab-bar glyph sizing (test/structure, user 2026-11-22): the
    // glyph size is a parameter of tabBarItemImage — 24pt for the
    // UITabBar items (the iPad top capsule and, since 26E115, the
    // iPhone bottom bar again). This is applied only where the bar
    // items are created; tabImages() itself is shared with the Duo
    // sidebar, which keeps its own sizing and is NOT touched here.
    // The only non-symbol tab icon is the timetable PNG, and it has
    // transparent margins. The asset was REGENERATED SOLID in
    // 26E110 (heavy calendar: solid header band with binder holes,
    // thick frame, dot grid, big solid clock badge with knocked-out
    // hands — the reference app's glyph; drawn by
    // gate-26e110/draw_tt_icon.py). SF's calendar.badge.clock was
    // NOT used: its calendar body is an empty outline frame with
    // binder rings and no dot grid, so at any weight it still reads
    // as an outline icon next to the filled set. Measured on the
    // asset build.sh actually bundles — web/timetable-icon@3x.b64
    // decoded, 75x75px: the glyph's alpha bbox (thresholded past
    // the resampling fringe) is (5,13)–(70,66), i.e. x 0.067–0.933
    // / y 0.173–0.880 of the canvas. (History: the 26E108 crop
    // fractions were measured on a stray web/timetable-icon PNG
    // whose glyph box differs, and they cut the glyph's right and
    // bottom edges; 26E109 re-measured on the then-bundled line-art
    // asset, bbox (4,10)–(70,65).) Scaling the whole canvas to the
    // symbol size leaves the visible glyph short next to the
    // symbols (user 2026-11-22: 时刻表图标偏小), so the PNG is
    // rendered by its GLYPH box instead: the image is drawn
    // shifted/scaled so the padded glyph box fills a 26pt-tall
    // canvas, aligning the glyph's height with the symbols.
    // Render-time only — the source asset is untouched.
    // (26E118: that alignment assumption was wrong — the raw
    // symbols' glyphs are ~29pt at pointSize 24, not 24. The
    // symbols are normalized by their glyph boxes too now; see
    // the 26E118 note inside tabBarItemImage.)
    // 26E118 (user, on the 26E116 device shot): the four symbols
    // still read BIGGER than the timetable — "四大一小". Measured
    // on the user's own screenshot of the running bar (glyph alpha
    // heights, fringe-thresholded, @3x px): transfer 89, map 86,
    // search 88, settings 90 vs timetable 66. The symbols were
    // handed to the bar as raw pointSize-24-bold symbol images,
    // whose glyphs fill ~0.94 of a ~31pt-tall canvas (~29pt glyph);
    // the PNG is placed by its padded glyph box on a 24pt canvas,
    // so its TRUE glyph is only 24 x 0.9178 = 22.0pt (the @3x asset
    // measures x 5-69 / y 13-65 on 75x75 = fractions 0.8667 x
    // 0.7067; the padded box below is 0.92 x 0.77, so the true
    // glyph occupies 0.8667/0.92 = 0.9420 of the canvas width and
    // 0.7067/0.77 = 0.9178 of the canvas height — and 66px on the
    // device shot is 22.0pt, confirming the model end to end).
    // Fix: the symbols now go through the SAME glyph-box
    // normalization as the PNG. Each symbol's alpha bbox is
    // measured at render time (symbolGlyphFractions), padded by
    // the timetable's own ratios (glyph = 0.9420 of the padded
    // width, 0.9178 of the padded height, centred), and the padded
    // box is mapped onto a canvas of height `size` — so all five
    // tabs end with a true glyph 22.0pt tall occupying identical
    // fractions of their canvases. Render-time only, exactly like
    // the PNG path; no artwork is redrawn, the symbol is only
    // scaled/translated into its canvas. One image per tab is
    // enough: the bar tints the same image for the normal and
    // selected states (no separate selected set exists).
    func tabBarItemImage(_ image: UIImage?, size: CGFloat = 24) -> UIImage? {
        guard let image = image else { return nil }
        if image.isSymbolImage {
            // Bold since 26E110 (regular until 26E109): the two
            // stroke-based glyphs (transfer arrows, magnifier) have
            // no .fill variant and only read as solid at bold
            // weight; the .fill variants stay filled at any weight.
            let configured = image.withConfiguration(UIImage.SymbolConfiguration(pointSize: size, weight: .bold))
            return glyphNormalizedSymbolImage(configured, size: size) ?? configured
        }
        guard image.size.width > 0, image.size.height > 0 else { return image }
        // Raster tab icons (the 乘车 train and 备忘录 note
        // template PNGs, 2026-12-03; formerly only the timetable
        // PNG): measure the glyph box and normalize exactly like
        // the symbols (glyphNormalizedSymbolImage is generic —
        // rasterise, measure alpha bbox, pad by the timetable
        // shares, map onto a `size`-tall canvas) so the true
        // glyph lands at the same 22pt height as every other
        // tab. The old hard-coded timetable box below stays as
        // the fallback when measurement fails.
        if let normalized = glyphNormalizedSymbolImage(image, size: size) {
            return normalized
        }
        // Glyph box as fractions of the image size (measured alpha
        // bbox x 0.067-0.933 / y 0.173-0.880 on the bundled @3x
        // asset decoded from web/timetable-icon@3x.b64 — the solid
        // 26E110 redraw — padded ~0.02-0.03 a side).
        let glyph = CGRect(x: 0.04, y: 0.14, width: 0.92, height: 0.77)
        let targetHeight: CGFloat = size
        let canvas = CGSize(width: targetHeight * (glyph.width / glyph.height) * (image.size.width / image.size.height),
                            height: targetHeight)
        let scale = targetHeight / (image.size.height * glyph.height)
        let drawRect = CGRect(x: -glyph.minX * image.size.width * scale,
                              y: -glyph.minY * image.size.height * scale,
                              width: image.size.width * scale,
                              height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        let renderer = UIGraphicsImageRenderer(size: canvas, format: format)
        return renderer.image { _ in image.draw(in: drawRect) }.withRenderingMode(.alwaysTemplate)
    }
    // 26E118: the timetable glyph's share of its finished canvas
    // (measured on the bundled @3x asset vs the padded box the PNG
    // branch renders by — see tabBarItemImage). The symbol
    // normalization pads each symbol's measured glyph box by these
    // same ratios, so every tab's glyph lands at the same size and
    // the same canvas fractions as the timetable's.
    static let tabGlyphWidthShare: CGFloat = 0.9420  // 0.8667 / 0.92
    static let tabGlyphHeightShare: CGFloat = 0.9178 // 0.7067 / 0.77
    // Alpha bbox of a rendered image as fractions of its pixel
    // size, in top-left (UIKit) coordinates. Same fringe threshold
    // as the offline timetable measurement (alpha > 32 past the
    // resampling fringe). Nil when the image has no drawable
    // CGImage or no pixel passes the threshold.
    func symbolGlyphFractions(_ image: UIImage) -> CGRect? {
        guard let cg = image.cgImage else { return nil }
        let w = cg.width, h = cg.height
        guard w > 0, h > 0 else { return nil }
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue),
              let data = ctx.data else { return nil }
        ctx.clear(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        let px = data.bindMemory(to: UInt8.self, capacity: w * h * 4)
        var minX = w, maxX = -1, minRow = h, maxRow = -1
        for row in 0..<h {
            for x in 0..<w where px[(row * w + x) * 4 + 3] > 32 {
                if x < minX { minX = x }
                if x > maxX { maxX = x }
                if row < minRow { minRow = row }
                if row > maxRow { maxRow = row }
            }
        }
        guard maxX >= minX, maxRow >= minRow else { return nil }
        // Bitmap-context memory rows run bottom-up (Quartz space);
        // convert the row extent to top-left fractions. The x extent
        // is unaffected.
        let topRow = h - 1 - maxRow
        return CGRect(x: CGFloat(minX) / CGFloat(w),
                      y: CGFloat(topRow) / CGFloat(h),
                      width: CGFloat(maxX - minX + 1) / CGFloat(w),
                      height: CGFloat(maxRow - minRow + 1) / CGFloat(h))
    }
    // 26E118: render a configured symbol the way the PNG branch
    // renders the timetable — by its glyph box. The measured glyph
    // box is padded around its centre by the timetable's shares
    // (above), then the padded box is mapped onto a canvas of
    // height `size`, so the finished glyph is `size` x 0.9178 tall
    // (= 22.0pt at the default 24), the timetable's exact size.
    // Falls back to nil (caller uses the raw configured symbol) if
    // the glyph cannot be measured.
    // 26E120 F (user, on the 26E119 device crop): the four symbols
    // STILL rendered bigger than the timetable. Measured on the
    // crop (native @3x, icon band separated from the title band):
    // timetable glyph 65px; transfer 93, map 89, search 91,
    // settings 94 — the symbols sit at ~29-31pt, their RAW
    // pointSize-24-bold glyph size, while the timetable is at its
    // modelled 22.0pt. Root cause: the measurement above read the
    // symbol image's cgImage, but an SF Symbol image has no
    // directly measurable CGImage bitmap — symbolGlyphFractions
    // returned nil on device, this function bailed, and the
    // caller fell back to the raw configured symbol. (The 26E118
    // gate verified the algebra, which is exact, but never
    // executed the measurement.) Fix: rasterise the configured
    // symbol into a plain bitmap FIRST (a renderer draw always
    // works), measure THAT bitmap's alpha bbox, then run the
    // unchanged normalization, drawing the symbol itself into the
    // padded canvas so the vector stays crisp. The target is
    // unchanged — glyph = size x 0.9178 = 22.03pt, the
    // timetable's own height, about x0.74 of the size the symbols
    // render at today — and each symbol is measured individually,
    // so the four land mutually equal by construction.
    func glyphNormalizedSymbolImage(_ image: UIImage, size: CGFloat) -> UIImage? {
        guard let bitmap = symbolBitmap(image),
              let glyph = symbolGlyphFractions(bitmap),
              image.size.width > 0, image.size.height > 0 else { return nil }
        let padW = glyph.width / Self.tabGlyphWidthShare
        let padH = glyph.height / Self.tabGlyphHeightShare
        let padded = CGRect(x: glyph.midX - padW / 2, y: glyph.midY - padH / 2, width: padW, height: padH)
        let canvas = CGSize(width: size * (padded.width / padded.height) * (image.size.width / image.size.height),
                            height: size)
        let scale = size / (image.size.height * padded.height)
        let drawRect = CGRect(x: -padded.minX * image.size.width * scale,
                              y: -padded.minY * image.size.height * scale,
                              width: image.size.width * scale,
                              height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        let renderer = UIGraphicsImageRenderer(size: canvas, format: format)
        let rendered = renderer.image { _ in image.draw(in: drawRect) }
        // Keep the symbol's template behaviour in the bar (the raw
        // symbol was a template image; the rendered copy must tint
        // the same way for the normal and selected states).
        return rendered.withRenderingMode(.alwaysTemplate)
    }
    // 26E120 F: rasterise a (symbol) image into a plain bitmap at
    // scale 3 so its alpha bbox can be measured — a symbol image
    // itself exposes no CGImage to measure (see the note above).
    func symbolBitmap(_ image: UIImage) -> UIImage? {
        guard image.size.width > 0, image.size.height > 0 else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        return renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: image.size)) }
    }
    // Siri / deep-link routing (user 2026-11-18, Siri Shortcuts): a
    // subwaymotion:// link that arrives before the offline page has
    // finished loading is stashed here and applied from
    // webView(_:didFinish:) once window.metroApp exists.
    var pendingDeepLinkURL: URL?
    var webPageReady = false
    // C75 （后台跳启动图）: the WKWebView's WebContent process
    // can be killed by the system under memory pressure while
    // the app sits in the background. The page then re-mounts
    // on the next evaluateJavaScript (e.g. switching to the
    // 线路图 tab) and flashed the web splash poster for 2s.
    // webContentTerminated is set by
    // webViewWebContentProcessDidTerminate and consumed by a
    // proactive reload (on didBecomeActive, or before a tab
    // switch) that re-injects FRESH shell state with
    // _metroSkipSplash so no poster shows. While that reload
    // mounts, webReloadSuppressMountPosts swallows the
    // mount-time posts that must not replay mid-session
    // (tabChanged / whatsNew / glassSettings — see the
    // handlers); didFinish clears it and re-asserts the map
    // tab if the user landed there during the reload.
    var webContentTerminated = false
    var webReloadSuppressMountPosts = false
    // Beijing Subway blue (Beijing theme, unchanged); Shenyang gold,
    // sampled from the user's gold image: #D4B686 (champagne gold);
    // Shanghai brand red #E60012 (user has not chosen a Shanghai color
    // yet - red is Shanghai Metro's brand color, matching the red logo).
    let subwayBlue = UIColor(red: 0, green: 51.0 / 255.0, blue: 128.0 / 255.0, alpha: 1)
    let shenyangGold = UIColor(red: 212.0 / 255.0, green: 182.0 / 255.0, blue: 134.0 / 255.0, alpha: 1)
    let shenyangGoldDark = UIColor(red: 138.0 / 255.0, green: 109.0 / 255.0, blue: 43.0 / 255.0, alpha: 1)
    // Shenyang search button red (user asked for red, not gold, on the
    // 搜索 button; logo red 199,33,45). Only the search button uses it.
    let shenyangRed = UIColor(red: 199.0 / 255.0, green: 33.0 / 255.0, blue: 45.0 / 255.0, alpha: 1)
    let shanghaiRed = UIColor(red: 230.0 / 255.0, green: 0, blue: 18.0 / 255.0, alpha: 1)
    let shanghaiRedDark = UIColor(red: 168.0 / 255.0, green: 0, blue: 12.0 / 255.0, alpha: 1)
    // Shanghai search button gold (user asked for gold on the 上海 搜索
    // button). Same champagne gold #D4B686 as the Shenyang theme gold.
    let shanghaiGold = UIColor(red: 212.0 / 255.0, green: 182.0 / 255.0, blue: 134.0 / 255.0, alpha: 1)
    // Harbin brand red #C00030 (sampled from the Harbin metro logo /
    // Line 1 on the user's 2026.08 map; user: 主题色也是红色).
    let harbinRed = UIColor(red: 192.0 / 255.0, green: 0, blue: 48.0 / 255.0, alpha: 1)
    let harbinRedDark = UIColor(red: 138.0 / 255.0, green: 0, blue: 32.0 / 255.0, alpha: 1)
    // Dalian Metro brand blue #0D579A (sampled from the official Dalian
    // Metro logo); darker #0a4273 for text/borders.
    let dalianBlue = UIColor(red: 13.0 / 255.0, green: 87.0 / 255.0, blue: 154.0 / 255.0, alpha: 1)
    let dalianBlueDark = UIColor(red: 10.0 / 255.0, green: 66.0 / 255.0, blue: 115.0 / 255.0, alpha: 1)
    // Jinhua brand dark red #D8273D (Wikipedia Template:金华轨道交通颜色,
    // code JYD; 标志色：深红色). Darker #A81E30 for selected states/text.
    let jinhuaRed = UIColor(red: 216.0 / 255.0, green: 39.0 / 255.0, blue: 61.0 / 255.0, alpha: 1)
    let jinhuaRedDark = UIColor(red: 168.0 / 255.0, green: 30.0 / 255.0, blue: 48.0 / 255.0, alpha: 1)
    // Changzhou brand red #CD5C5C (Wikipedia Template:常州地铁颜色, code 1).
    // Darker #A04848 for selected states/text.
    let changzhouRed = UIColor(red: 205.0 / 255.0, green: 92.0 / 255.0, blue: 92.0 / 255.0, alpha: 1)
    let changzhouRedDark = UIColor(red: 160.0 / 255.0, green: 72.0 / 255.0, blue: 72.0 / 255.0, alpha: 1)
    // Chongqing CRT green #0A814B (logo green; median #0F7F4C).
    // Darker #076138 for selected states/text.
    let chongqingGreen = UIColor(red: 10.0 / 255.0, green: 129.0 / 255.0, blue: 75.0 / 255.0, alpha: 1)
    let chongqingGreenDark = UIColor(red: 7.0 / 255.0, green: 97.0 / 255.0, blue: 56.0 / 255.0, alpha: 1)
    // Changchun Line 1 red #E50011 (Wikipedia Template: 长春轨道交通颜色,
    // code 1; no separate system brand colour is published - see NOTES.md).
    // Darker #B3000D for selected states/text.
    let changchunRed = UIColor(red: 229.0 / 255.0, green: 0.0 / 255.0, blue: 17.0 / 255.0, alpha: 1)
    let changchunRedDark = UIColor(red: 179.0 / 255.0, green: 0.0 / 255.0, blue: 13.0 / 255.0, alpha: 1)
    // Chengdu Line 1 #0F0F96 (official line colour, Chengdu DB510100/T
    // 083-2012 wayfinding standard; no single official system brand colour
    // is published). Darker #0A0A6E is derived (Line 1 darkened ~30%), not
    // an official published value.
    let chengduBlue = UIColor(red: 15.0 / 255.0, green: 15.0 / 255.0, blue: 150.0 / 255.0, alpha: 1)
    let chengduBlueDark = UIColor(red: 10.0 / 255.0, green: 10.0 / 255.0, blue: 110.0 / 255.0, alpha: 1)
    // Shenzhen Metro system colour #00A051 (Shenzhen Metro brand
    // green). Darker #007039 is derived (darkened ~30%), not an
    // official published value.
    let shenzhenGreen = UIColor(red: 0, green: 160.0 / 255.0, blue: 81.0 / 255.0, alpha: 1)
    let shenzhenGreenDark = UIColor(red: 0, green: 112.0 / 255.0, blue: 57.0 / 255.0, alpha: 1)
    // Qingdao Metro brand green #317C5B (sampled from the official
    // app icon). Darker #276349 is derived (darkened ~20%), not an
    // official published value.
    let qingdaoGreen = UIColor(red: 49.0 / 255.0, green: 124.0 / 255.0, blue: 91.0 / 255.0, alpha: 1)
    let qingdaoGreenDark = UIColor(red: 39.0 / 255.0, green: 99.0 / 255.0, blue: 73.0 / 255.0, alpha: 1)
    // Shijiazhuang Metro Line 1 red #E53E30 (official line colour,
    // RMP palette). Darker #B53126 is derived (x0.79), not an
    // official published value.
    let shijiazhuangRed = UIColor(red: 229.0 / 255.0, green: 62.0 / 255.0, blue: 48.0 / 255.0, alpha: 1)
    let shijiazhuangRedDark = UIColor(red: 181.0 / 255.0, green: 49.0 / 255.0, blue: 38.0 / 255.0, alpha: 1)
    // Tianjin Metro Line 1 red #CB333B (official line colour, sampled
    // from the official 2026-07-21 network map; also the city theme).
    // Darker #A0282F is derived (x0.79), not an official published value.
    let tianjinRed = UIColor(red: 203.0 / 255.0, green: 51.0 / 255.0, blue: 59.0 / 255.0, alpha: 1)
    let tianjinRedDark = UIColor(red: 160.0 / 255.0, green: 40.0 / 255.0, blue: 47.0 / 255.0, alpha: 1)
    // Wuxi Metro Line 1 red #EE2737 (official line colour, Wikipedia
    // rail colour / RMP palette agree). Darker #BC1F2B is derived
    // (x0.79), not an official published value.
    let wuxiRed = UIColor(red: 238.0 / 255.0, green: 39.0 / 255.0, blue: 55.0 / 255.0, alpha: 1)
    let wuxiRedDark = UIColor(red: 188.0 / 255.0, green: 31.0 / 255.0, blue: 43.0 / 255.0, alpha: 1)
    let luoyangPink = UIColor(red: 196.0 / 255.0, green: 96.0 / 255.0, blue: 140.0 / 255.0, alpha: 1)
    let luoyangPinkDark = UIColor(red: 154.0 / 255.0, green: 75.0 / 255.0, blue: 110.0 / 255.0, alpha: 1)
    // Dongguan Line 1 #034EA2 (official line colour, RMP palette /
    // Wikipedia rcr agree; also the city theme). Darker variant
    // is derived (x0.79), not an official published value.
    let dongguanBlue = UIColor(red: 3.0 / 255.0, green: 78.0 / 255.0, blue: 162.0 / 255.0, alpha: 1)
    let dongguanBlueDark = UIColor(red: 2.0 / 255.0, green: 61.0 / 255.0, blue: 127.0 / 255.0, alpha: 1)
    // Taiyuan Line 1 #1B5EAB (official line colour, RMP palette /
    // Wikipedia rcr agree; also the city theme). Darker variant
    // is derived (x0.79), not an official published value.
    let taiyuanBlue = UIColor(red: 27.0 / 255.0, green: 94.0 / 255.0, blue: 171.0 / 255.0, alpha: 1)
    let taiyuanBlueDark = UIColor(red: 21.0 / 255.0, green: 74.0 / 255.0, blue: 135.0 / 255.0, alpha: 1)
    // Nantong Line 1 #E60012 (official line colour, RMP palette /
    // Wikipedia rcr agree; also the city theme). Darker variant
    // is derived (x0.79), not an official published value.
    let nantongRed = UIColor(red: 230.0 / 255.0, green: 0.0 / 255.0, blue: 18.0 / 255.0, alpha: 1)
    let nantongRedDark = UIColor(red: 181.0 / 255.0, green: 0.0 / 255.0, blue: 14.0 / 255.0, alpha: 1)
    // Lanzhou Line 1 #0080BC (official line colour, RMP palette /
    // Wikipedia rcr agree; also the city theme). Darker variant
    // is derived (x0.79), not an official published value.
    let lanzhouBlue = UIColor(red: 0.0 / 255.0, green: 128.0 / 255.0, blue: 188.0 / 255.0, alpha: 1)
    let lanzhouBlueDark = UIColor(red: 0.0 / 255.0, green: 101.0 / 255.0, blue: 148.0 / 255.0, alpha: 1)
    // Hohhot Line 1 #E82311 (official line colour, RMP palette /
    // Wikipedia rcr agree; also the city theme). Darker variant
    // is derived (x0.79), not an official published value.
    let hohhotRed = UIColor(red: 232.0 / 255.0, green: 35.0 / 255.0, blue: 17.0 / 255.0, alpha: 1)
    let hohhotRedDark = UIColor(red: 183.0 / 255.0, green: 27.0 / 255.0, blue: 13.0 / 255.0, alpha: 1)
    // Taizhou Line 1 #6363F2 (official line colour, RMP palette /
    // Wikipedia rcr agree; also the city theme). Darker variant
    // is derived (x0.79), not an official published value.
    let taizhouPurple = UIColor(red: 99.0 / 255.0, green: 99.0 / 255.0, blue: 242.0 / 255.0, alpha: 1)
    let taizhouPurpleDark = UIColor(red: 78.0 / 255.0, green: 78.0 / 255.0, blue: 191.0 / 255.0, alpha: 1)
    // Hong Kong Line 1 #0071CE (official line colour; also the city
    // theme). Darker variant is derived (x0.79), not official.
    let HongKongAccent = UIColor(red: 0.0 / 255.0, green: 113.0 / 255.0, blue: 206.0 / 255.0, alpha: 1)
    let HongKongAccentDark = UIColor(red: 0.0 / 255.0, green: 89.0 / 255.0, blue: 163.0 / 255.0, alpha: 1)
    // Xuzhou Line 1 #A23337 (official line colour; also the city
    // theme). Darker variant is derived (x0.79), not official.
    let XuzhouAccent = UIColor(red: 162.0 / 255.0, green: 51.0 / 255.0, blue: 55.0 / 255.0, alpha: 1)
    let XuzhouAccentDark = UIColor(red: 128.0 / 255.0, green: 40.0 / 255.0, blue: 43.0 / 255.0, alpha: 1)
    // Xiamen Line 1 #E56849 (official line colour; also the city
    // theme). Darker variant is derived (x0.79), not official.
    let XiamenAccent = UIColor(red: 229.0 / 255.0, green: 104.0 / 255.0, blue: 73.0 / 255.0, alpha: 1)
    let XiamenAccentDark = UIColor(red: 181.0 / 255.0, green: 82.0 / 255.0, blue: 58.0 / 255.0, alpha: 1)
    // Wuhu Line 1 #CC0605 (official line colour; also the city
    // theme). Darker variant is derived (x0.79), not official.
    let WuhuAccent = UIColor(red: 204.0 / 255.0, green: 6.0 / 255.0, blue: 5.0 / 255.0, alpha: 1)
    let WuhuAccentDark = UIColor(red: 161.0 / 255.0, green: 5.0 / 255.0, blue: 4.0 / 255.0, alpha: 1)
    // Wenzhou Line 1 #0061AE (official line colour; also the city
    // theme). Darker variant is derived (x0.79), not official.
    let WenzhouAccent = UIColor(red: 0.0 / 255.0, green: 97.0 / 255.0, blue: 174.0 / 255.0, alpha: 1)
    let WenzhouAccentDark = UIColor(red: 0.0 / 255.0, green: 77.0 / 255.0, blue: 137.0 / 255.0, alpha: 1)
    // Urumqi Line 1 #10069F (official line colour; also the city
    // theme). Darker variant is derived (x0.79), not official.
    let UrumqiAccent = UIColor(red: 16.0 / 255.0, green: 6.0 / 255.0, blue: 159.0 / 255.0, alpha: 1)
    let UrumqiAccentDark = UIColor(red: 13.0 / 255.0, green: 5.0 / 255.0, blue: 126.0 / 255.0, alpha: 1)
    // Shaoxing Line 1 #C5003E (official line colour; also the city
    // theme). Darker variant is derived (x0.79), not official.
    let ShaoxingAccent = UIColor(red: 197.0 / 255.0, green: 0.0 / 255.0, blue: 62.0 / 255.0, alpha: 1)
    let ShaoxingAccentDark = UIColor(red: 156.0 / 255.0, green: 0.0 / 255.0, blue: 49.0 / 255.0, alpha: 1)
    // Ningbo Line 1 #138FC9 (official line colour; also the city
    // theme). Darker variant is derived (x0.79), not official.
    let NingboAccent = UIColor(red: 19.0 / 255.0, green: 143.0 / 255.0, blue: 201.0 / 255.0, alpha: 1)
    let NingboAccentDark = UIColor(red: 15.0 / 255.0, green: 113.0 / 255.0, blue: 159.0 / 255.0, alpha: 1)
    // Nanning Line 1 #62BD6B (official line colour; also the city
    // theme). Darker variant is derived (x0.79), not official.
    let NanningAccent = UIColor(red: 98.0 / 255.0, green: 189.0 / 255.0, blue: 107.0 / 255.0, alpha: 1)
    let NanningAccentDark = UIColor(red: 77.0 / 255.0, green: 149.0 / 255.0, blue: 85.0 / 255.0, alpha: 1)
    // Guiyang Line 1 #61B32E (official line colour; also the city
    // theme). Darker variant is derived (x0.79), not official.
    let GuiyangAccent = UIColor(red: 97.0 / 255.0, green: 179.0 / 255.0, blue: 46.0 / 255.0, alpha: 1)
    let GuiyangAccentDark = UIColor(red: 77.0 / 255.0, green: 141.0 / 255.0, blue: 36.0 / 255.0, alpha: 1)
    // Foshan Line 1 #BBD80A (official line colour; also the city
    // theme). Darker variant is derived (x0.79), not official.
    let FoshanAccent = UIColor(red: 187.0 / 255.0, green: 216.0 / 255.0, blue: 10.0 / 255.0, alpha: 1)
    let FoshanAccentDark = UIColor(red: 148.0 / 255.0, green: 171.0 / 255.0, blue: 8.0 / 255.0, alpha: 1)
    // Chuzhou Line 1 #FF631B (official line colour; also the city
    // theme). Darker variant is derived (x0.79), not official.
    let ChuzhouAccent = UIColor(red: 255.0 / 255.0, green: 99.0 / 255.0, blue: 27.0 / 255.0, alpha: 1)
    let ChuzhouAccentDark = UIColor(red: 201.0 / 255.0, green: 78.0 / 255.0, blue: 21.0 / 255.0, alpha: 1)
    // Macau Taipa Line #97CA3A (secondary-source colour, official
    // HEX unpublished — pending verification; also the city theme).
    // Darker variant is derived (x0.79), not official.
    let MacauAccent = UIColor(red: 151.0 / 255.0, green: 202.0 / 255.0, blue: 58.0 / 255.0, alpha: 1)
    let MacauAccentDark = UIColor(red: 119.0 / 255.0, green: 160.0 / 255.0, blue: 46.0 / 255.0, alpha: 1)
    let guangzhouYellow = UIColor(red: 237.0 / 255.0, green: 207.0 / 255.0, blue: 59.0 / 255.0, alpha: 1)
    let guangzhouYellowDark = UIColor(red: 187.0 / 255.0, green: 163.0 / 255.0, blue: 46.0 / 255.0, alpha: 1)
    let nanjingBlue = UIColor(red: 0.0 / 255.0, green: 154.0 / 255.0, blue: 206.0 / 255.0, alpha: 1)
    let nanjingBlueDark = UIColor(red: 0.0 / 255.0, green: 121.0 / 255.0, blue: 162.0 / 255.0, alpha: 1)
    let wuhanBlue = UIColor(red: 0.0 / 255.0, green: 103.0 / 255.0, blue: 164.0 / 255.0, alpha: 1)
    let wuhanBlueDark = UIColor(red: 0.0 / 255.0, green: 81.0 / 255.0, blue: 129.0 / 255.0, alpha: 1)
    let hangzhouRed = UIColor(red: 223.0 / 255.0, green: 70.0 / 255.0, blue: 97.0 / 255.0, alpha: 1)
    let hangzhouRedDark = UIColor(red: 176.0 / 255.0, green: 55.0 / 255.0, blue: 77.0 / 255.0, alpha: 1)
    let zhengzhouRed = UIColor(red: 230.0 / 255.0, green: 0.0 / 255.0, blue: 18.0 / 255.0, alpha: 1)
    let zhengzhouRedDark = UIColor(red: 181.0 / 255.0, green: 0.0 / 255.0, blue: 14.0 / 255.0, alpha: 1)
    // Xi'an Metro Line 1 #0077C8 (official line colour, fare data
    // package; also the city theme). Darker #005E9E is derived
    // (x0.79), not an official published value.
    let xianBlue = UIColor(red: 0.0 / 255.0, green: 119.0 / 255.0, blue: 200.0 / 255.0, alpha: 1)
    let xianBlueDark = UIColor(red: 0.0 / 255.0, green: 94.0 / 255.0, blue: 158.0 / 255.0, alpha: 1)
    // Suzhou Metro Line 1 #64B735 (official line colour, fare data
    // package; also the city theme). Darker #4F912A is derived
    // (x0.79), not an official published value.
    let suzhouGreen = UIColor(red: 100.0 / 255.0, green: 183.0 / 255.0, blue: 53.0 / 255.0, alpha: 1)
    let suzhouGreenDark = UIColor(red: 79.0 / 255.0, green: 145.0 / 255.0, blue: 42.0 / 255.0, alpha: 1)
    // Hefei Metro Line 1 #E71F24 (official line colour, fare data
    // package; also the city theme). Darker #B6181C is derived
    // (x0.79), not an official published value.
    let hefeiRed = UIColor(red: 231.0 / 255.0, green: 31.0 / 255.0, blue: 36.0 / 255.0, alpha: 1)
    let hefeiRedDark = UIColor(red: 182.0 / 255.0, green: 24.0 / 255.0, blue: 28.0 / 255.0, alpha: 1)
    // Jinan Metro Line 1 #0079C3 (official line colour, fare data
    // package; also the city theme). Darker #005F9A is derived
    // (x0.79), not an official published value.
    let jinanBlue = UIColor(red: 0.0 / 255.0, green: 121.0 / 255.0, blue: 195.0 / 255.0, alpha: 1)
    let jinanBlueDark = UIColor(red: 0.0 / 255.0, green: 95.0 / 255.0, blue: 154.0 / 255.0, alpha: 1)
    // Changsha Metro Line 1 #E60012 (official line colour, fare data
    // package; also the city theme). Darker #B6000E is derived
    // (x0.79), not an official published value.
    let changshaRed = UIColor(red: 230.0 / 255.0, green: 0.0 / 255.0, blue: 18.0 / 255.0, alpha: 1)
    let changshaRedDark = UIColor(red: 182.0 / 255.0, green: 0.0 / 255.0, blue: 14.0 / 255.0, alpha: 1)
    // Fuzhou Metro Line 1 #CB333B (official line colour, fare data
    // package; also the city theme). Darker #A0282F is derived
    // (x0.79), not an official published value.
    let fuzhouRed = UIColor(red: 203.0 / 255.0, green: 51.0 / 255.0, blue: 59.0 / 255.0, alpha: 1)
    let fuzhouRedDark = UIColor(red: 160.0 / 255.0, green: 40.0 / 255.0, blue: 47.0 / 255.0, alpha: 1)
    // Kunming Metro Line 1 #DA322A (official line colour, fare data
    // package; also the city theme). Darker #AC2821 is derived
    // (x0.79), not an official published value.
    let kunmingRed = UIColor(red: 218.0 / 255.0, green: 50.0 / 255.0, blue: 42.0 / 255.0, alpha: 1)
    let kunmingRedDark = UIColor(red: 172.0 / 255.0, green: 40.0 / 255.0, blue: 33.0 / 255.0, alpha: 1)
    // Nanchang Metro Line 1 #E60039 (official line colour, fare data
    // package; also the city theme). Darker #B5002D is derived
    // (x0.79), not an official published value.
    let nanchangRed = UIColor(red: 230.0 / 255.0, green: 0.0 / 255.0, blue: 57.0 / 255.0, alpha: 1)
    let nanchangRedDark = UIColor(red: 181.0 / 255.0, green: 0.0 / 255.0, blue: 45.0 / 255.0, alpha: 1)
    // Canonical city keys (48): every city the app can switch to.
    // All city-validity checks in this file must use this list.
    // Five hand-copied 36-city whitelists missed the 12 cities
    // added in 26A18 (hk/fs/nb/nn/gy/xm/wz/xz/sx/wuhu/chuzhou/
    // wlmq), so switching to one of them never stuck: the launch
    // restore, the splashState post and the cityChanged post all
    // rejected the key and the app fell back to Beijing
    // (user 2026-12-06 "切换哪个城市，进去就显示哪个城市").
    static let allCityKeys = ["bj", "sy", "sh", "hb", "dl", "jh", "cz", "cq", "cc", "sz", "cd", "qd", "sjz", "tj", "wx", "ly", "dg", "ty", "nt", "lz", "hhht", "tz", "gz", "nj", "wh", "hz", "zz", "xa", "su", "hf", "jn", "cs", "fz", "km", "nc", "chuzhou", "fs", "gy", "nn", "nb", "sx", "wlmq", "wz", "wuhu", "xm", "xz", "hk", "mo"]
    var currentCity = "bj"
    var currentTab = "transfer"
    // Splash gate (user 2026-11-15): the native tab bar + top pills sit
    // ABOVE the WKWebView, so they showed on top of the web splash
    // animation for 2s. Keep them hidden until the web says the splash
    // is done (or the fallback timer fires).
    var splashShowing = true
    // Launch appearance (26E109): the variant resolved by the scene
    // delegate at connection time, before the first frame. Until the
    // web's first themeState/splashState report THIS session, this
    // outranks the persisted metro-dark flag (which may be the
    // previous session's stale effective appearance).
    var launchResolvedDark: Bool? = nil
    var themeResolvedThisSession = false
    // Single dark-appearance resolver for every launch-time reader
    // (splash poster, injected _metroInitDark, root background):
    // this session's web report once it lands, else the scene-time
    // resolution, else the persisted flag, else the trait.
    func splashDarkResolved() -> Bool {
        if themeResolvedThisSession, let b = UserDefaults.standard.object(forKey: "metro-dark") as? Bool { return b }
        if let l = launchResolvedDark { return l }
        if let b = UserDefaults.standard.object(forKey: "metro-dark") as? Bool { return b }
        return traitCollection.userInterfaceStyle == .dark
    }
    // LIVE effective appearance (2026-12-13, user screenshot:
    // 外观 page dark but its back disc grey with a black
    // chevron and the centred title invisible): the picker is
    // a native UIKit overlay, not a NavigationStack push like
    // the other Settings sub-pages, so its back button/title
    // are the host's hand-built sub-view chrome, pinned by
    // refreshSolidChrome. That pin read splashDarkResolved(),
    // whose metro-dark flag is the web's LAST themeState
    // report — with 自动 + 跟随系统, a system flip while the
    // web sits hidden under the native Settings page may
    // never post, so the flag stayed light and pinned the
    // chrome light over the dark page (light glass disc,
    // black chevron, black title on black). Resolve live
    // instead, from the same inputs the theme itself uses:
    // persisted mode; manual wins, schedule reads the stored
    // times (sunset writes its solar times into the same
    // keys), system reads the current trait. Launch readers
    // keep splashDarkResolved (the trait is not attached to
    // the scene yet at viewDidLoad).
    func effectiveDarkResolved() -> Bool {
        switch UserDefaults.standard.string(forKey: "metro-theme") ?? "system" {
        case "dark": return true
        case "light": return false
        case "schedule":
            func mins(_ s: String) -> Int {
                let p = s.split(separator: ":")
                return (Int(p.first ?? "0") ?? 0) * 60 + (Int(p.last ?? "0") ?? 0)
            }
            let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
            let n = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            let l = mins(UserDefaults.standard.string(forKey: "metro-theme-light-at") ?? "07:00")
            let d = mins(UserDefaults.standard.string(forKey: "metro-theme-dark-at") ?? "19:00")
            return l <= d ? (n >= d || n < l) : (n >= d && n < l)
        default:
            return traitCollection.userInterfaceStyle == .dark
        }
    }
    // Native launch splash view (build 53): the bundled poster
    // image, shown from launch covering the white gap before
    // the web page loads. Hidden in splashFinished(). (The
    // 26B30 self-drawn NativeSplashView was removed in 26B36
    // at the user's request — back to the poster.)
    var splashImageView: UIImageView!
    // First-launch What's New, native full-screen page (26E125):
    // the 26E124 web overlay's confirm button sat under the native
    // tab bar, so users could not enter the app at all. The page is
    // native, shown after the splash, covering the webView and all
    // native chrome; the confirm button is pinned above the safe
    // area and never moves. pendingWhatsNew holds the web's payload
    // until the splash ends.
    var pendingWhatsNew: [String: Any]? = nil
    // Remaining first-update popup pages (user 2026-12-12: two
    // popups, introduction first, then update notes). The seen
    // build is only recorded after the last page is confirmed.
    var whatsNewQueue: [[String: Any]] = []
    var whatsNewShowing = false
    var whatsNewCurrentStyle: String? = nil
    var whatsNewView: UIView? = nil
    // Update-notes page is native SwiftUI (user 2026-12-17);
    // its hosting controller is a child while the page is up
    // and must be detached on confirm, not just unviewed.
    var whatsNewHosting: UIHostingController<UpdateNotesView>? = nil
    // New service-notice card (user 2026-12-12 "如果有新的消息，
    // 进入App推一个卡片" / 轨道交通运营消息 / 当前所在城市的）:
    // on entering the app (cold start past splash/privacy/What's
    // New, and every return to foreground) the service-alerts
    // feed is checked for unseen notices in the CURRENT city
    // only; any new ones pop one at a time as the centred
    // 实时通知 card (C35). Seen ids
    // persist in UserDefaults; the first successful check seeds
    // them silently so the existing backlog never pops.
    var noticeCardView: UIView? = nil
    // C35 实时通知卡: fresh notices queue one card at a time;
    // noticeCardCurrentID is the entry on screen. 知道了 writes
    // it to metro-notice-seen-ids (已读), 忽略 writes it to
    // metro-notice-ignored-ids instead — either way that entry
    // never pops again, but only 知道了 marks it read.
    var noticeCardQueue: [(item: NoticeAlertItem, id: String)] = []
    var noticeCardCurrentID: String? = nil
    // C74 Duo贴边②: confined-card anchors (leading +
    // width in window coords, recomputed on fold/unfold
    // in updateServiceNoticeCardLayout). Nil off-Duo,
    // where the card keeps its centred anchors.
    var noticeCardLeadingConstraint: NSLayoutConstraint?
    var noticeCardWidthConstraint: NSLayoutConstraint?
    var noticeCheckInFlight = false
    var noticeLastCheckAt: Date? = nil
    // Location (build 63): find the nearest station. The permission
    // prompt appears only when the user taps 附近车站, never at launch.
    var locationManager: CLLocationManager?
    var locationPending = false
    // C58 无法定位 hardening: one-shot fix timeout +
    // transient-error retries (see requestNearbyLocation).
    var locationTimeoutWork: DispatchWorkItem?
    var locationRetryCount = 0
    // Location permission row (Settings): true while waiting for the
    // user to answer the permission prompt triggered from the row.
    var locPermPending = false
    // Retired Duo sidebar state (26A18 system containers): the
    // system places the tab bar on a Duo itself, so no custom
    // sidebar exists any more. sideBarActive stays (always
    // false) for the never-presented Timetable host's layout
    // code; the sidebar views/buttons/latch are deleted.
    var sideBarActive = false
    // Web view trailing constraint: anchored to the safe area's
    // trailing edge, so the Duo sidebar's strip (and the landscape
    // Dynamic Island) never covers web content.
    var webViewTrailingToView: NSLayoutConstraint!
    // Shell chrome anchored to the webView's trailing edge (Duo
    // sidebar avoidance): the webView lives in the map tab's
    // container, which is outside this view's hierarchy until
    // the map tab is first selected — activating a constraint
    // across the two hierarchies throws NSException (26A18
    // launch crash). Each control therefore starts on a
    // safe-area fallback constraint; syncWebAnchoredChrome()
    // swaps in the webView anchor once the webView is in a
    // window, and back out when it leaves.
    var flowRefreshWebTrailing: NSLayoutConstraint?
    var flowRefreshFallbackTrailing: NSLayoutConstraint?
    var mapToolsWebTrailing: NSLayoutConstraint?
    var mapToolsFallbackTrailing: NSLayoutConstraint?
    var mapCardWebTrailing: NSLayoutConstraint?
    var mapCardFallbackTrailing: NSLayoutConstraint?
    // 26B13 (user 2026-12-17 「站卡下移底对齐原底栏」):
    // card bottom aligns with the floating tab bar's bottom
    // edge (~21pt above the screen bottom) once the bar hides
    // for the card; fallback keeps the old safe-area -84
    // where the bar is not a bottom bar (iPad top bar / Duo).
    var mapCardBottomAligned: NSLayoutConstraint?
    var mapCardBottomFallback: NSLayoutConstraint?
    var mapCardCenterWidth: NSLayoutConstraint?
    // iPad top anchors to the system tab bar's bottom edge
    // (padBarBottomAnchor): UITabBarController puts its tab bar
    // into the view hierarchy only during its first layout, so
    // at viewDidLoad the tab bar has no superview and activating
    // a constraint to it throws NSException (26A18 iPad launch
    // crash — the iPhone build never touches these anchors).
    // Each control starts on a safe-area fallback;
    // syncPadBarAnchoredChrome() swaps in the pad anchor once
    // the tab bar is a descendant of this view, and back out if
    // it ever leaves. On iPhone the pad constraints stay nil
    // and the fallbacks are the real anchors.
    var backButtonPadTop: NSLayoutConstraint?
    var backButtonFallbackTop: NSLayoutConstraint?
    var subBackTopFallbackConstraint: NSLayoutConstraint?
    var subHeaderPadTop: NSLayoutConstraint?
    var subHeaderFallbackTop: NSLayoutConstraint?
    var cityPillPadTop: NSLayoutConstraint?
    var cityPillFallbackTop: NSLayoutConstraint?
    var mapExitPadTop: NSLayoutConstraint?
    var mapExitFallbackTop: NSLayoutConstraint?
    var mapToolsPadTop: NSLayoutConstraint?
    var mapToolsFallbackTop: NSLayoutConstraint?
    private var lastSideBarLayoutSize: CGSize = .zero

    // ---- i18n (build 64) ----
    // Native string table: key -> [zh-Hans, zh-Hant, en]. zh-Hans is the
    // default and the fallback. Mirrors the web I18N table for native UI.
    static let LANG: [String: [String]] = [
        "tab.transfer": ["乘车", "乘車", "Ride"],
        "tab.map": ["线网地图", "線網地圖", "Network Map"],
        "tab.stations": ["搜索", "搜索", "Search"],
        "tab.notes": ["备忘录", "備忘錄", "Notes"],
        "tab.realmap": ["车站地图", "車站地圖", "Station Map"],
        "tab.linediagram": ["车站通长", "車站通長", "Line Diagram"],
        "map.type.line": ["线路图", "線路圖", "Line Map"],
        "map.type.track": ["配线图", "配線圖", "Track Layout"],
        "map.type.plan": ["建设图", "建設圖", "Construction Map"],
        "map.type.dec2026": ["2026年12月线网图", "2026年12月線網圖", "December 2026 Network Map"],
        "map.type.planmap": ["建设地图", "建設地圖", "Construction Map (Geo)"],
        "map.type.geo": ["地图", "地圖", "Map"],
        "map.tool.locate": ["定位", "定位", "Locate"],
        "map.tool.reset": ["复位", "復位", "Reset View"],
        "map.tool.search": ["搜索", "搜尋", "Search"],
        "map.tool.more": ["更多", "更多", "More"],
        "map.planLongTerm": ["远期规划2050+", "遠期規劃2050+", "Long-term plan 2050+"],
        "map.downloadFailed": ["线路图下载失败，请检查网络后重试", "線路圖下載失敗，請檢查網絡後重試", "Line map download failed — check the network and retry"],
        "tab.timetable": ["时刻表", "時刻表", "Timetable"],
        "tab.more": ["设置", "設定", "Settings"],
        "city.bj": ["北京", "北京", "Beijing"],
        "city.sy": ["沈阳", "瀋陽", "Shenyang"],
        "city.sh": ["上海", "上海", "Shanghai"],
        "city.hb": ["哈尔滨", "哈爾濱", "Harbin"],
        "city.dl": ["大连", "大連", "Dalian"],
        "city.jh": ["金华", "金華", "Jinhua"],
        "city.cz": ["常州", "常州", "Changzhou"],
        "city.cq": ["重庆", "重慶", "Chongqing"],
        "city.cc": ["长春", "長春", "Changchun"],
        "city.sz": ["深圳", "深圳", "Shenzhen"],
        "city.cd": ["成都", "成都", "Chengdu"],
        "city.qd": ["青岛", "青島", "Qingdao"],
        "city.sjz": ["石家庄", "石家莊", "Shijiazhuang"],
        "city.tj": ["天津", "天津", "Tianjin"],
        "city.wx": ["无锡", "無錫", "Wuxi"],
        "city.ly": ["洛阳", "洛陽", "Luoyang"],
        "city.dg": ["东莞", "東莞", "Dongguan"],
        "city.ty": ["太原", "太原", "Taiyuan"],
        "city.nt": ["南通", "南通", "Nantong"],
        "city.lz": ["兰州", "蘭州", "Lanzhou"],
        "city.hhht": ["呼和浩特", "呼和浩特", "Hohhot"],
        "city.tz": ["台州", "台州", "Taizhou"],
        "city.hk": ["香港", "香港", "Hong Kong"],
        "city.xz": ["徐州", "徐州", "Xuzhou"],
        "city.xm": ["厦门", "廈門", "Xiamen"],
        "city.wuhu": ["芜湖", "蕪湖", "Wuhu"],
        "city.wz": ["温州", "溫州", "Wenzhou"],
        "city.wlmq": ["乌鲁木齐", "烏魯木齊", "Urumqi"],
        "city.sx": ["绍兴", "紹興", "Shaoxing"],
        "city.nb": ["宁波", "寧波", "Ningbo"],
        "city.nn": ["南宁", "南寧", "Nanning"],
        "city.gy": ["贵阳", "貴陽", "Guiyang"],
        "city.fs": ["佛山", "佛山", "Foshan"],
        "city.chuzhou": ["滁州", "滁州", "Chuzhou"],
        "city.mo": ["澳门", "澳門", "Macao"],
        "city.gz": ["广州", "廣州", "Guangzhou"],
        "city.nj": ["南京", "南京", "Nanjing"],
        "city.wh": ["武汉", "武漢", "Wuhan"],
        "city.hz": ["杭州", "杭州", "Hangzhou"],
        "city.zz": ["郑州", "鄭州", "Zhengzhou"],
        "city.xa": ["西安", "西安", "Xi'an"],
        "city.su": ["苏州", "蘇州", "Suzhou"],
        "city.hf": ["合肥", "合肥", "Hefei"],
        "city.jn": ["济南", "濟南", "Jinan"],
        "city.cs": ["长沙", "長沙", "Changsha"],
        "city.fz": ["福州", "福州", "Fuzhou"],
        "city.km": ["昆明", "昆明", "Kunming"],
        "city.nc": ["南昌", "南昌", "Nanchang"],
        "native.cancel": ["取消", "取消", "Cancel"],
        "notice.newTitle": ["新的运营消息", "新的營運消息", "New service notice"],
        "notice.viewAll": ["查看全部", "查看全部", "View all"],
        "notice.realtimeTitle": ["实时通知", "即時通知", "Live notice"],
        "notice.ignore": ["忽略", "忽略", "Ignore"],
        "wn.confirm": ["知道了", "知道了", "Got It"],
        "glass.partial.title": ["iOS 26 流畅度", "iOS 26 流暢度", "Smoothness on iOS 26"],
        "glass.partial.desc": ["iOS 26 上液态玻璃较多时可能卡顿。关闭部分液态玻璃只会把时刻表分钟圈等数量较多的玻璃改成普通色盘，按钮、卡片和底栏的玻璃不变。之后可在设置「外观」→ Liquid Glass 里改回。", "iOS 26 上液態玻璃較多時可能卡頓。關閉部分液態玻璃只會把時刻表分鐘圈等數量較多的玻璃改成普通色盤，按鈕、卡片和底欄的玻璃不變。之後可在設定「外觀」→ Liquid Glass 裡改回。", "On iOS 26, lots of Liquid Glass can feel laggy. Turning off part of it only changes the numerous small surfaces, such as timetable minute circles, to plain tinted discs; buttons, cards and the tab bar keep their glass. You can change this later in Settings > Appearance > Liquid Glass."],
        "glass.partial.off": ["关闭部分液态玻璃", "關閉部分液態玻璃", "Turn Off Part of Liquid Glass"],
        "glass.partial.keep": ["保持开启", "保持開啟", "Keep It On"],
        "glass.enhanced.title": ["是否开启更高 Liquid 增强模式？", "是否開啟更高 Liquid 增強模式？", "Turn on enhanced Liquid mode?"],
        "glass.enhanced.desc": ["开启后，标识玻璃、时刻表按钮玻璃、主页玻璃等增强项默认开启，可在设置「外观」→ Liquid Glass 里逐项关闭。不开启则这些增强项默认关闭，系统正常的玻璃保留不变。", "開啟後，標識玻璃、時刻表按鈕玻璃、主頁玻璃等增強項預設開啟，可在設定「外觀」→ Liquid Glass 裡逐項關閉。不開啟則這些增強項預設關閉，系統正常的玻璃保留不變。", "When on, the enhanced items (badge glass, timetable button glass, home glass) default on and can be turned off individually in Settings > Appearance > Liquid Glass. When off, they default off and the system's normal glass stays unchanged."],
        "glass.enhanced.on": ["开启增强模式", "開啟增強模式", "Turn On Enhanced Mode"],
        "glass.enhanced.off": ["不开启", "不開啟", "Not Now"],
        "alerts.type.extension": ["延长运营", "延長運營", "Extended hours"],
        "alerts.type.adjustment": ["运营调整", "營運調整", "Service adjustment"],
        "alerts.type.notice": ["运营公告", "營運公告", "Service notice"],
        "alerts.type.guide": ["乘车须知", "乘車須知", "Travel guide"],
        "alerts.soon": ["预告", "預告", "Upcoming"],
        "alerts.source": ["来源：{s}", "來源：{s}", "Source: {s}"],
        "tr.tab.rec": ["推荐", "推薦", "Best"],
        "tr.tab.early": ["耗时最短", "耗時最短", "Fastest"],
        "tr.tab.fewest": ["站数最少", "站數最少", "Min stops"],
        "tr.tab.cheap": ["节省票价", "節省票價", "Cheapest"],
        "more.theme.system": ["跟随系统", "跟隨系統", "System"],
        "more.theme.light": ["浅色", "淺色", "Light"],
        "more.theme.dark": ["深色", "深色", "Dark"],
        "more.theme.auto": ["自动", "自動", "Automatic"],
        "more.appearance": ["外观", "外觀", "Appearance"],
        // 26A17: line-map / track-map station card 出入口 +
        // 服务设施 sections (same copy as the real-map card;
        // values mirror SettingsStrings / template I18N).
        "map.exits": ["出入口", "出入口", "Entrances & Exits"],
        "map.transfer": ["换乘站", "換乘站", "Transfer station"],
        "map.firstLast": ["首末班", "首末班", "First / Last"],
        // Station elevation tag （地上站/高架站， OSM-derived;
        // values mirror SettingsStrings / template I18N).
        "elev.elevated": ["地上站", "地上站", "Above-ground station"],
        "elev.underground": ["地下站", "地下站", "Underground station"],
        "elev.surface": ["地上站", "地上站", "Above-ground station"],
        "elev.elevatedPartial": ["部分地上", "部分地上", "Partly above ground"],
        "elev.surfacePartial": ["部分地上", "部分地上", "Partly above ground"],
        "elev.surfaceElevated": ["地上站", "地上站", "Above-ground station"],
        "elev.mixed": ["地上+地下", "地上+地下", "Above + underground"],
        "map.facilities": ["服务设施", "服務設施", "Facilities"],
        "tt.nodata": ["暂无数据", "暫無數據", "No data"],
        "more.theme.options": ["选项", "選項", "Options"],
        "more.theme.timed": ["定时切换外观", "定時切換外觀", "Appearance Schedule"],
        "more.theme.sunset": ["日落到日出", "日落到日出", "Sunset to Sunrise"],
        "more.theme.custom": ["自定义时段", "自定義時段", "Custom Schedule"],
        "more.theme.sunsetDesc": ["按日出日落时间，自动在浅色和深色之间切换。", "按日出日落時間，自動在淺色和深色之間切換。", "Switch between light and dark at sunrise and sunset."],
        "more.theme.schedule": ["自定义时间", "自定義時間", "Custom Schedule"],
        "more.theme.lightAt": ["浅色开始", "淺色開始", "Light Starts"],
        "more.theme.darkAt": ["深色开始", "深色開始", "Dark Starts"],
        "more.theme.autoDesc": ["按自定义时间，自动在浅色和深色之间切换。", "按自定義時間，自動在淺色和深色之間切換。", "Switch between light and dark at your chosen times."],
        "more.theme.systemDesc": ["自动跟随系统外观。", "自動跟隨系統外觀。", "Follow the system appearance automatically."],
        "tr.search": ["搜索", "搜尋", "Search"],
        "more.lang": ["语言", "語言", "Language"],
        "more.lang.system": ["跟随系统", "跟隨系統", "Follow System"],
        "more.lang.hans": ["简体中文", "簡體中文", "Simplified Chinese"],
        "more.lang.hant": ["繁體中文", "繁體中文", "Traditional Chinese"],
        "more.lang.en": ["English", "English", "English"],
        "more.lang.es": ["Español (México)", "Español (México)", "Español (México)"],
        "more.lang.ja": ["日本語", "日本語", "日本語"],
        "more.lang.de": ["Deutsch", "Deutsch", "Deutsch"],
        "more.lang.pt": ["Português (Brasil)", "Português (Brasil)", "Português (Brasil)"],
        "map.downloadAll": ["下载全部线路图", "下載全部線路圖", "Download all line maps"],
        "map.downloading": ["正在下载…", "正在下載…", "Downloading…"],
        "map.downloaded": ["已下载 {n}/35 张线路图", "已下載 {n}/35 張線路圖", "Downloaded {n}/35 line maps"],
        "map.downloadingCount": ["正在下载 {done}/{total}", "正在下載 {done}/{total}", "Downloading {done}/{total}"],
        "map.download": ["下载", "下載", "Download"],
        "map.exportDownloading": ["下载中 {n}%", "下載中 {n}%", "Downloading {n}%"],
        "map.downloadTitle": ["线路图下载", "線路圖下載", "Line maps"],
        "map.delete": ["删除", "刪除", "Delete"],
        "map.deleteAll": ["删除所有线路图", "刪除所有線路圖", "Delete all line maps"],
        "map.retry": ["重试", "重試", "Retry"],
        "map.downloadingShort": ["下载中", "下載中", "Downloading…"],
        "common.ok": ["知道了", "知道了", "OK"],
        "tr.nearby": ["附近车站", "附近車站", "Nearby Stations"],
        "tr.nearby.locating": ["定位中…", "定位中…", "Locating…"],
        "tr.applepay": ["Apple Pay", "Apple Pay", "Apple Pay"],
        "transit.bj": ["一卡通", "一卡通", "Yikatong"],
        "transit.sy": ["盛京通", "盛京通", "Shengjing Tong"],
        "transit.sh": ["Metro大都会", "Metro大都會", "Metro Daduhui"],
        "transit.hb": ["哈尔滨城市通", "哈爾濱城市通", "Harbin City Pass"],
        "transit.dl": ["大连交通e出行", "大連交通e出行", "Dalian e-Travel"],
        "transit.jh": ["任我行", "任我行", "Renwoxing"],
        "transit.cz": ["常州地铁", "常州地鐵", "Changzhou Metro"],
        "transit.cq": ["渝畅行", "渝暢行", "Yuchangxing"],
        "transit.cc": ["长春E出行", "長春E出行", "Changchun E-Travel"],
        "transit.sz": ["深圳地铁", "深圳地鐵", "Shenzhen Metro"],
        "transit.cd": ["成都地铁", "成都地鐵", "Chengdu Metro"],
        "transit.qd": ["青岛地铁", "青島地鐵", "Qingdao Metro"],
        "transit.sjz": ["石慧行", "石慧行", "Shihuihang"],
        "transit.tj": ["天津地铁", "天津地鐵", "Tianjin Metro"],
        "transit.wx": ["码上行", "碼上行", "Mashangxing"],
        "transit.ly": ["洛易行", "洛易行", "Luoyixing"],
        "transit.gz": ["广州地铁官方APP", "廣州地鐵官方APP", "Guangzhou Metro"],
        "transit.nj": ["与宁同行", "與寧同行", "Nanjing Metro"],
        "transit.wh": ["Metro新时代", "Metro新時代", "Wuhan Metro"],
        "transit.hz": ["杭州地铁-官方APP", "杭州地鐵-官方APP", "Hangzhou Metro"],
        "transit.zz": ["郑州地铁·商易行", "鄭州地鐵·商易行", "Zhengzhou Metro"],
        "transit.xa": ["西安地铁-官方App", "西安地鐵-官方App", "Xi'an Metro"],
        "transit.su": ["苏e行", "蘇e行", "Suzhou Metro"],
        "transit.hf": ["合肥轨道", "合肥軌道", "Hefei Metro"],
        "transit.jn": ["济南地铁APP", "濟南地鐵APP", "Jinan Metro"],
        "transit.cs": ["长沙地铁-官方APP", "長沙地鐵-官方APP", "Changsha Metro"],
        "transit.fz": ["码上行", "碼上行", "Mashangxing"],
        "transit.km": ["昆明地铁APP", "昆明地鐵APP", "Kunming Metro"],
        "transit.nc": ["鹭鹭行", "鷺鷺行", "Nanchang Metro"],
        "tr.departNow": ["现在出发", "現在出發", "Depart now"],
        "time.confirm": ["确定", "確定", "Done"],
        "time.done": ["完成", "完成", "Done"],
        "search.title": ["搜索条件", "搜索條件", "Search Conditions"],
        "search.first": ["首班车", "首班車", "First train"],
        "search.last": ["末班车", "末班車", "Last train"],
        "search.card": ["交通卡", "交通卡", "Transit card"],
        "search.cash": ["现金", "現金", "Cash"],
        "search.avoidOut": ["避开出站换乘", "避開出站換乘", "Avoid out-of-station transfers"],
        "search.mode": ["查询模式", "查詢模式", "Search mode"],
        "search.departSub": ["按出发时间规划", "按出發時間規劃", "Plan by departure time"],
        "search.arriveSub": ["按抵达时间规划", "按抵達時間規劃", "Plan by arrival time"],
        "search.departTime": ["出发时间", "出發時間", "Departure time"],
        "search.arriveTime": ["到达时间", "到達時間", "Arrival time"],
        "search.date": ["日期", "日期", "Date"],
        "search.special": ["特殊查询", "特殊查詢", "Special search"],
        "search.firstSub": ["查询首班车时间", "查詢首班車時間", "First train times"],
        "search.lastSub": ["查询末班车时间", "查詢末班車時間", "Last train times"],
        "search.payment": ["支付方式", "支付方式", "Payment"],
        "search.avoidOutSub": ["将排除需要出站再进站的方案", "將排除需要出站再進站的方案", "Routes needing exit and re-entry are demoted"],
        "search.nowSub": ["立即开始搜索", "立即開始搜索", "Search right away"],
        "search.applepay": ["Apple Pay", "Apple Pay", "Apple Pay"],
        "search.applepay.unavailable.title": ["无法打开钱包", "無法打開錢包", "Wallet unavailable"],
        "search.applepay.unavailable.message": ["无法打开 Apple Pay / 钱包，请确认钱包应用已安装。", "無法打開 Apple Pay / 錢包，請確認錢包應用已安裝。", "Apple Pay / Wallet could not be opened. Please make sure the Wallet app is installed."],
        "map.searchStation": ["搜车站", "搜車站", "Search Stations"],
        "native.switchCity": ["切换城市", "切換城市", "Switch City"],
        "tr.phFrom": ["选择出发站", "選擇出發站", "Choose departure station"],
        "tr.phTo": ["选择到达站", "選擇到達站", "Choose arrival station"],
        "tr.depart": ["出发", "出發", "Depart"],
        "tr.arrive": ["到达", "到達", "Arrive"],
        "loc.perm": ["需要定位权限才能查找附近车站，请在系统设置中开启。", "需要定位權限才能查找附近車站，請在系統設定中開啟。", "Location permission is needed to find nearby stations. Please enable it in Settings."],
        "loc.failed": ["无法获取定位。", "無法獲取定位。", "Couldn't get your location."],
        "loc.retry": ["定位失败，请稍后重试。", "定位失敗，請稍後再試。", "Location failed. Please try again."],
        "live.next": ["下一站", "下一站", "Next stop"],
        "live.stopsLeft": ["还剩 {n} 站", "還剩 {n} 站", "{n} stops left"],
        "live.trip": ["行程", "行程", "Trip"],
        "live.arrived": ["已到达", "已到達", "Arrived"],
        "live.from": ["起始站", "起始站", "Origin"],
        "live.to": ["终到站", "終到站", "Destination"],
        "live.remain": ["剩余", "剩餘", "Remaining"],
        "live.trainArrived": ["即将发车", "即將發車", "Departing"],
        "live.notifyBody": ["{from} → {to}，下一站 {next}", "{from} → {to}，下一站 {next}", "{from} → {to} — next stop {next}"],
    ]
    // System per-app language (iOS Settings > Subway Tools > Language).
    // Bundle.main.preferredLocalizations reflects the per-app choice when
    // the bundle has .lproj localizations; otherwise the device language.
    static func systemLang() -> String {
        // 26H06: read the true system preference order
        // (Locale.preferredLanguages), not the bundle's
        // preferredLocalizations, so 跟随系统 tracks the iOS
        // language exactly (incl. per-app language overrides).
        let pref = Locale.preferredLanguages.first ?? Bundle.main.preferredLocalizations.first ?? ""
        if pref.hasPrefix("zh-Hant") || pref.hasPrefix("zh-HK") || pref.hasPrefix("zh-TW") || pref.hasPrefix("zh-MO") { return "zh-Hant" }
        if pref.hasPrefix("en") { return "en" }
        if pref.hasPrefix("es") { return "es-MX" }
        if pref.hasPrefix("ja") { return "ja" }
        if pref.hasPrefix("de") { return "de" }
        if pref.hasPrefix("pt") { return "pt-BR" }
        return "zh-Hans"
    }
    // Effective language: the explicit in-app choice (UserDefaults
    // "metro-lang") if the user picked one in the app, else the iOS
    // per-app language from System Settings. "metro-lang-explicit" is
    // false until the user taps a language in the in-app picker, so a
    // fresh install follows the system language.
    var currentLang: String = {
        // An explicit in-app choice (metro-lang-explicit +
        // metro-lang, written by setLang) wins; otherwise the
        // app follows the system language. (26H06 removed the
        // picker and forced system-only; the picker returned
        // 2026-11-30 in native Settings, so the explicit choice
        // is honoured again.)
        if UserDefaults.standard.bool(forKey: "metro-lang-explicit"),
           let l = UserDefaults.standard.string(forKey: "metro-lang"),
           ["zh-Hans", "zh-Hant", "en", "es-MX", "ja", "de", "pt-BR"].contains(l) {
            return l
        }
        return MapViewController.systemLang()
    }()
    func L(_ key: String) -> String {
        let arr = Self.LANG[key] ?? [key, key, key]
        let idx: Int
        switch currentLang {
        case "zh-Hant": idx = 1
        case "en": idx = 2
        default: idx = 0
        }
        if let extra = ExtraStrings.table[currentLang]?[key] { return extra }
        return arr.indices.contains(idx) ? arr[idx] : arr[0]
    }
    // Called by the web langChanged post. Updates native UI only; the web
    // already switched, so do NOT call setLang on the web here (no loop).
    // lang == "system" means the user picked Follow System in-app: clear
    // the explicit override and follow the iOS per-app language.
    // explicit == false is the web's startup restore post, not a user
    // choice: never turn it into an explicit override.
    func setLang(_ lang: String, explicit: Bool = true) {
        if lang == "system" {
            UserDefaults.standard.set(false, forKey: "metro-lang-explicit")
            UserDefaults.standard.removeObject(forKey: "metro-lang")
            currentLang = Self.systemLang()
            applyLanguage()
            return
        }
        let l = ["zh-Hant", "en", "es-MX", "ja", "de", "pt-BR"].contains(lang) ? lang : "zh-Hans"
        guard explicit else {
            applyLanguage()
            return
        }
        currentLang = l
        UserDefaults.standard.set(true, forKey: "metro-lang-explicit")
        UserDefaults.standard.set(l, forKey: "metro-lang")
        applyLanguage()
    }
    // Re-apply all native strings for the current language.
    func applyLanguage() {
        let titles = tabTitles()
        if let items = tabBar?.items {
            for (i, item) in items.enumerated() where i < titles.count { item.title = titles[i] }
        }
        updateCityPill()
        if sortTabs != nil {
            sortTabs.setTitle(L("tr.tab.rec"), forSegmentAt: 0)
            sortTabs.setTitle(L("tr.tab.early"), forSegmentAt: 1)
            sortTabs.setTitle(L("tr.tab.fewest"), forSegmentAt: 2)
            sortTabs.setTitle(L("tr.tab.cheap"), forSegmentAt: 3)
        }
        let themeTitles = [L("more.theme.system"), L("more.theme.light"), L("more.theme.dark")]
        for (i, btn) in themeButtons.enumerated() where i < themeTitles.count {
            var cfg = btn.configuration ?? themeButtonConfig()
            cfg.title = themeTitles[i]
            btn.configuration = cfg
        }
        if transferSearchButton != nil { updateTransferSearchStyle() }
        refreshActionButtons()
        if fromField != nil { fromField.placeholder = L("tr.phFrom") }
        if toField != nil { toField.placeholder = L("tr.phTo") }
        fromLabelBtn?.setTitle(L("tr.depart"), for: .normal)
        toLabelBtn?.setTitle(L("tr.arrive"), for: .normal)
        updateSideBarSelection()
        if let lv = languageView {
            lv.relocalize(pageTitle: L("more.lang"), titles: languageTitles(), systemDetail: systemLangDisplayName())
        }
        // Native Settings page follows the persisted language at once.
        settingsStore?.reloadFromDefaults()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        // Restore the last-used city (build 37): relaunch opens on
        // the city the user last switched to (written by pickCity
        // and by the web's cityChanged post; default Beijing).
        // Must run before any accentColor()/pill setup below.
        if let saved = UserDefaults.standard.string(forKey: "metro-city"),
           Self.allCityKeys.contains(saved) {
            currentCity = saved
        }
        view.backgroundColor = rootBackgroundColor() // Tab- and theme-matched page background.
        // System containers (26A18): build the tab controller
        // first — the WKWebView below lands in the map tab's
        // container, and every overlay added later in this
        // method stays on the shell view above it.
        setupRootTabBarController()

        let config = WKWebViewConfiguration()
        // C75: ONE document-start state script, built by
        // webInitStateScript from the shell's CURRENT values
        // (build version for the What's New seen-marker,
        // welcome-seen, system language, iPad idiom, city,
        // theme + schedule times, language preference,
        // effective dark, cellular, map geo modes, current
        // tab, Beijing map type, 建设图检索 switch). It used
        // to be three scripts capturing viewDidLoad values
        // once — after a WebContent-process-death reload the
        // page re-mounted with the LAUNCH city/theme/language
        // even if the user had changed them since. The reload
        // path (reloadWebAfterTermination) swaps this script
        // for a freshly built one via removeAllUserScripts;
        // message handlers below are unaffected by that.
        // Cold launch: splash poster shows (skipSplash false)
        // and the dark flag is the launch resolution.
        config.userContentController.addUserScript(WKUserScript(
            source: webInitStateScript(skipSplash: false, dark: splashDarkResolved()),
            injectionTime: .atDocumentStart, forMainFrameOnly: true))
        config.userContentController.add(self, name: "tabChanged")
        config.userContentController.add(self, name: "mapJumpMode")
        config.userContentController.add(self, name: "tabsFrame")
        config.userContentController.add(self, name: "transferFrame")
        config.userContentController.add(self, name: "themeFrame")
        config.userContentController.add(self, name: "switchFrame")
        config.userContentController.add(self, name: "profileFrame")
        config.userContentController.add(self, name: "mapCardFrame")
        config.userContentController.add(self, name: "mapLabelFrame")
        config.userContentController.add(self, name: "stationPicked")
        config.userContentController.add(self, name: "fastNote")
        config.userContentController.add(self, name: "note")
        config.userContentController.add(self, name: "redeemCode")
        config.userContentController.add(self, name: "redeemNote")
        config.userContentController.add(self, name: "commonCityPick")
        config.userContentController.add(self, name: "recommendCity")
        config.userContentController.add(self, name: "commonCityNote")
        config.userContentController.add(self, name: "timePicker")
        config.userContentController.add(self, name: "openTransitApp")
        config.userContentController.add(self, name: "openRideCode")
        config.userContentController.add(self, name: "requestLocation")
        config.userContentController.add(self, name: "requestLocationPermission")
        config.userContentController.add(self, name: "openURL")
        config.userContentController.add(self, name: "cityChanged")
        config.userContentController.add(self, name: "langChanged")
        config.userContentController.add(self, name: "splashDone")
        config.userContentController.add(self, name: "splashState")
        config.userContentController.add(self, name: "whatsNew")
        config.userContentController.add(self, name: "themeState")
        config.userContentController.add(self, name: "liveActivity")
        config.userContentController.add(self, name: "clearCache")
        config.userContentController.add(self, name: "subView")
        config.userContentController.add(self, name: "subDrag") // 26G139: header strip rides the swipe-back drag
        config.userContentController.add(self, name: "topChrome")
        config.userContentController.add(self, name: "mapState")
        config.userContentController.add(self, name: "mapsDownloadFrame")
        config.userContentController.add(self, name: "cityDownloadFrame")
        config.userContentController.add(self, name: "departFrame") // 26E127 fix 11
        config.userContentController.add(self, name: "railBtnFrame") // 26H03 Item L
        config.userContentController.add(self, name: "flowRefreshState") // 26H04
        config.userContentController.add(self, name: "glassSettings") // 26H05
        config.userContentController.add(self, name: "mapStateFrame") // 26H04
        config.userContentController.add(self, name: "airportBtnFrame") // 26H03 Item M
        config.userContentController.add(self, name: "cityAppBtnFrame") // 26H06: city transit-app button
        config.userContentController.add(self, name: "addShortcut") // 26H06: Siri shortcut rows
        config.userContentController.add(self, name: "saveCardFace") // card-face download to Photos
        config.userContentController.add(self, name: "mapFileExport") // B18: map PNG file -> system share / Save to Files
        config.userContentController.add(self, name: "notifAuth") // 26H06: last-train notification permission
        config.userContentController.add(self, name: "searchFieldFrame") // 26F130 fold-in 8
        config.userContentController.add(self, name: "mapProgress")
        config.userContentController.add(self, name: "openAppearance")
        config.userContentController.add(self, name: "openLanguage")
        // The document-start state injection (iOS per-app
        // language + device idiom, persisted city/theme/dark —
        // UserDefaults is the single source of truth because
        // the web's file:// localStorage did not reliably
        // survive, 2026-11-20) is the webInitStateScript
        // registered above; see its builder for the full list.
        webView = WKWebView(frame: view.bounds, configuration: config)
        webView.navigationDelegate = self
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        // 26H08 (user 2026-11-29: status-bar strip pure white over
        // the light-grey page; solid strip under the floating
        // capsule): the web view's own backgrounds — shown during
        // load and in the rubber-band overscroll at both ends —
        // follow the page background (rootBackgroundColor, the same
        // per-tab/per-theme colour the root view already uses)
        // instead of WebKit's default white. Refreshed wherever
        // view.backgroundColor is (trait changes, tab switches).
        refreshWebBackground()
        // 26F133: WebKit's own back/forward edge-swipe is off —
        // the app implements swipe-back itself (native edge pan
        // + web finger-tracking), and WebKit's snapshot swipe
        // would compete for the same touches and can translate
        // the page outside JS's control. The web-history back
        // button (canGoBack) is unaffected.
        webView.allowsBackForwardNavigationGestures = false
        mapTabContainer?.view.addSubview(webView)

        // 26E127 fix 7: start the cellular path monitor before the page loads, so window._metroIsCellular is set before any download can ask the gate.
        startNetworkMonitor()

        // System containers (26A18, user 2026-12-05 「全部换系统
        // 容器」): the five tabs live in the UITabBarController
        // built above, so the system itself places the bar —
        // bottom on iPhone, top on iPad, side on iPhone Duo
        // (Apple: "Raise the bar with iPhone Duo"). The
        // hand-built standalone UITabBar, the Duo sidebar and
        // the iPad PadTopBarView are gone; `tabBar` points at
        // the system bar. The web page hides its own tab bar;
        // the system bar is the only one the user sees.
        // Web view fills the map tab's container (full-screen
        // in that tab on every device). Its trailing edge
        // anchors to the safe area: on a Duo the system side
        // bar contributes its strip to the safe area, so web
        // content never goes under the bar.
        webView.translatesAutoresizingMaskIntoConstraints = false
        if let mapTabContainer {
            webViewTrailingToView = webView.trailingAnchor.constraint(equalTo: mapTabContainer.view.trailingAnchor)
            NSLayoutConstraint.activate([
                webView.leadingAnchor.constraint(equalTo: mapTabContainer.view.leadingAnchor),
                webViewTrailingToView,
                webView.bottomAnchor.constraint(equalTo: mapTabContainer.view.bottomAnchor),
                webView.topAnchor.constraint(equalTo: mapTabContainer.view.topAnchor),
            ])
        }

        // Swipe left/right on the tab bar to switch tabs (keeps the web
        // tab bar's swipe feature, now on the native bar).
        let swipeLeft = UISwipeGestureRecognizer(target: self, action: #selector(handleTabSwipe(_:)))
        swipeLeft.direction = .left
        tabBar.addGestureRecognizer(swipeLeft)
        let swipeRight = UISwipeGestureRecognizer(target: self, action: #selector(handleTabSwipe(_:)))
        swipeRight.direction = .right
        tabBar.addGestureRecognizer(swipeRight)
        // B27 (user 2026-12-17 「长按显示名称」, expanded Duo
        // included): the floating sidebar shows icons only;
        // long-pressing it reveals the tab names in a glass
        // panel beside the capsule until the finger lifts.
        // cancelsTouchesInView (default) keeps the release
        // from also switching tabs.
        let tabLongPress = UILongPressGestureRecognizer(
            target: self, action: #selector(handleTabLongPress(_:)))
        tabLongPress.minimumPressDuration = 0.35
        tabBar.addGestureRecognizer(tabLongPress)

        // Left-edge swipe-back (26D104, restored): a screen-edge pan on
        // the root view. It is DISABLED by default and enabled only
        // while a sub-view is open (the same state that shows the
        // native back button), so it can never eat pans on the home /
        // map pages. UIScreenEdgePan begins only from the left edge,
        // so ordinary scrolls and the tab-bar swipes above are
        // unaffected while it is enabled.
        let edgePan = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(subViewEdgePanBegan(_:)))
        edgePan.edges = .left
        edgePan.isEnabled = false
        // 26F133: the web tracks the finger during the drag, so
        // the recognizer must not cancel the webView's touches;
        // it only observes and signals (see subViewEdgePanBegan).
        edgePan.cancelsTouchesInView = false
        view.addGestureRecognizer(edgePan)
        subViewEdgePan = edgePan

        // Web-history back button (shown while webView.canGoBack):
        // native side glass circle (26A17, user 2026-12-05
        // 「返回键适配的应用应该也是在侧面的」) — the same
        // floating glass circle as subViewBackButton below,
        // replacing the old bottom-left "‹ 返回" text pill with
        // its hand-drawn white fill and accent border. Same
        // top-left spot as the sub-view back button (the two
        // states don't overlap in practice: this one follows web
        // history, that one web sub-views).
        backButton = UIButton(type: .system)
        backButton.translatesAutoresizingMaskIntoConstraints = false
        backButton.tintColor = .label
        let backChevron = UIImage(systemName: "chevron.left")
        if #available(iOS 26.0, *) {
            var backConfig = metroGlassButtonConfiguration()
            backConfig.image = backChevron
            backConfig.cornerStyle = .capsule
            backConfig.baseForegroundColor = .label
            backButton.configuration = backConfig
        } else {
            backButton.backgroundColor = .clear
            backButton.layer.cornerRadius = 20
            backButton.clipsToBounds = true
            let backGlass = makeGlassEffectView()
            backGlass.translatesAutoresizingMaskIntoConstraints = false
            backGlass.layer.cornerRadius = 20
            backGlass.clipsToBounds = true
            backGlass.isUserInteractionEnabled = false
            backButton.insertSubview(backGlass, at: 0)
            NSLayoutConstraint.activate([
                backGlass.leadingAnchor.constraint(equalTo: backButton.leadingAnchor),
                backGlass.trailingAnchor.constraint(equalTo: backButton.trailingAnchor),
                backGlass.topAnchor.constraint(equalTo: backButton.topAnchor),
                backGlass.bottomAnchor.constraint(equalTo: backButton.bottomAnchor),
            ])
            backButton.setImage(backChevron, for: .normal)
        }
        backButton.addTarget(self, action: #selector(goBack), for: .touchUpInside)
        backButton.isHidden = true
        view.addSubview(backButton)
        // Top sits below the system bar on iPad (padBarBottomAnchor),
        // at the safe area on iPhone. The pad anchor is the tab
        // bar's bottom edge — but UITabBarController only puts its
        // tab bar into the view hierarchy during its first layout,
        // so at viewDidLoad the tab bar has no superview and
        // activating a constraint to it throws (26A18 iPad launch
        // crash). Start on the safe-area fallback;
        // syncPadBarAnchoredChrome() swaps in the pad anchor once
        // the tab bar is in this hierarchy.
        let backIsPad = DuoLayout.usesTopBarChrome(traitCollection)
        backButtonFallbackTop = backButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: backIsPad ? 10 : 8)
        if backIsPad {
            backButtonPadTop = backButton.topAnchor.constraint(equalTo: padBarBottomAnchor, constant: 10)
        }
        NSLayoutConstraint.activate([
            backButton.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 22),
            backButtonFallbackTop!,
            backButton.widthAnchor.constraint(equalToConstant: 40),
            backButton.heightAnchor.constraint(equalToConstant: 40),
        ])

        // Native sub-view back button (user 2026-11-19): a real Apple UI
        // LARGE 50pt circular glass button (SF Symbol chevron.backward)
        // at the top-left, shown only while a web sub-view is open. It
        // replaces the old 34pt overlay, which sat a few points off the
        // web's own .more-sub-back / .tt-back button so both circles
        // showed at once (the double circle in the user's screenshot).
        // The web buttons are now hidden in the native app (template.html:
        // html.native-app .more-sub-back / .tt-back { visibility: hidden }),
        // so this native button is the only one. On iOS 26+ it uses the
        // SDK 27.2 metroGlassButtonConfiguration() (real Liquid Glass);
        // below that it falls back to a makeGlassEffectView() subview
        // (UIGlassEffect .regular / .systemMaterial), same as the tab bar.
        // The chevron uses the adaptive label colour (.label: black in
        // light mode, white in dark mode).
        subViewBackButton = UIButton(type: .system)
        subViewBackButton.translatesAutoresizingMaskIntoConstraints = false
        subViewBackButton.tintColor = .label
        // 26H04 fix (user 2026-11-29): official SDK 27.2 back button —
        // the system chevron.left at its default symbol size/weight
        // (what UINavigationBar renders), not a custom bold glyph.
        let subViewBackChevron = UIImage(systemName: "chevron.left")
        if #available(iOS 26.0, *) {
            var subViewBackConfig = metroGlassButtonConfiguration()
            subViewBackConfig.image = subViewBackChevron
            subViewBackConfig.cornerStyle = .capsule
            subViewBackConfig.baseForegroundColor = .label
            subViewBackButton.configuration = subViewBackConfig
        } else {
            subViewBackButton.backgroundColor = .clear
            subViewBackButton.layer.cornerRadius = 20
            subViewBackButton.clipsToBounds = true
            let subViewBackGlass = makeGlassEffectView()
            subViewBackGlass.translatesAutoresizingMaskIntoConstraints = false
            subViewBackGlass.layer.cornerRadius = 20
            subViewBackGlass.clipsToBounds = true
            subViewBackGlass.isUserInteractionEnabled = false
            subViewBackButton.insertSubview(subViewBackGlass, at: 0)
            NSLayoutConstraint.activate([
                subViewBackGlass.leadingAnchor.constraint(equalTo: subViewBackButton.leadingAnchor),
                subViewBackGlass.trailingAnchor.constraint(equalTo: subViewBackButton.trailingAnchor),
                subViewBackGlass.topAnchor.constraint(equalTo: subViewBackButton.topAnchor),
                subViewBackGlass.bottomAnchor.constraint(equalTo: subViewBackButton.bottomAnchor),
            ])
            subViewBackButton.setImage(subViewBackChevron, for: .normal)
        }
        subViewBackButton.addTarget(self, action: #selector(subViewBackTapped), for: .touchUpInside)
        subViewBackButton.isHidden = true
        view.addSubview(subViewBackButton)
        // Top-left of the visible content area. On iPhone the top safe
        // area; on iPad the tab bar floats at the top, so sit below it
        // (same anchor as the native top pills) — otherwise the button
        // would land on top of the tab bar.
        // Same pad-anchor deferral as backButton above: on iPad
        // subBackTopConstraint is the tab-bar-anchored (real)
        // constraint the dock/position code mutates, but it only
        // activates once the tab bar joins this hierarchy
        // (syncPadBarAnchoredChrome); the safe-area fallback
        // holds the button until then. On iPhone subBackTopConstraint
        // is the safe-area constraint itself, active from the start.
        let subBackIsPad = DuoLayout.usesTopBarChrome(traitCollection)
        subBackLeadingConstraint = subViewBackButton.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 22)
        if subBackIsPad {
            subBackTopConstraint = subViewBackButton.topAnchor.constraint(equalTo: padBarBottomAnchor, constant: 10)
            subBackTopFallbackConstraint = subViewBackButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10)
        } else {
            subBackTopConstraint = subViewBackButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8)
        }
        NSLayoutConstraint.activate([
            subBackLeadingConstraint!,
            (subBackTopFallbackConstraint ?? subBackTopConstraint)!,
            subViewBackButton.widthAnchor.constraint(equalToConstant: 40),
            subViewBackButton.heightAnchor.constraint(equalToConstant: 40),
        ])

        // 26H04: 客流数据 refresh button — mirrors the back button's
        // glass circle at the strip's trailing edge (same top anchor
        // and 40pt size, trailing inset 22 like the back button's
        // leading). Shown only on the flow page (subFlowRefreshVisible,
        // set from the subView message's `flow` flag); tapping calls
        // the web's manualRefreshFlowDaily(), and the web reports the
        // fetch state back over "flowRefreshState" for the spinner.
        flowRefreshButton = UIButton(type: .system)
        flowRefreshButton.translatesAutoresizingMaskIntoConstraints = false
        flowRefreshButton.tintColor = .label
        let flowRefreshSymbol = UIImage(systemName: "arrow.clockwise")?.withConfiguration(UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold))
        if #available(iOS 26.0, *) {
            var flowRefreshConfig = metroGlassButtonConfiguration()
            flowRefreshConfig.image = flowRefreshSymbol
            flowRefreshConfig.cornerStyle = .capsule
            flowRefreshConfig.baseForegroundColor = .label
            flowRefreshButton.configuration = flowRefreshConfig
        } else {
            flowRefreshButton.backgroundColor = .clear
            flowRefreshButton.layer.cornerRadius = 20
            flowRefreshButton.clipsToBounds = true
            let flowRefreshGlass = makeGlassEffectView()
            flowRefreshGlass.translatesAutoresizingMaskIntoConstraints = false
            flowRefreshGlass.layer.cornerRadius = 20
            flowRefreshGlass.clipsToBounds = true
            flowRefreshGlass.isUserInteractionEnabled = false
            flowRefreshButton.insertSubview(flowRefreshGlass, at: 0)
            NSLayoutConstraint.activate([
                flowRefreshGlass.leadingAnchor.constraint(equalTo: flowRefreshButton.leadingAnchor),
                flowRefreshGlass.trailingAnchor.constraint(equalTo: flowRefreshButton.trailingAnchor),
                flowRefreshGlass.topAnchor.constraint(equalTo: flowRefreshButton.topAnchor),
                flowRefreshGlass.bottomAnchor.constraint(equalTo: flowRefreshButton.bottomAnchor),
            ])
            flowRefreshButton.setImage(flowRefreshSymbol, for: .normal)
        }
        flowRefreshButton.addTarget(self, action: #selector(flowRefreshTapped), for: .touchUpInside)
        flowRefreshButton.isHidden = true
        view.addSubview(flowRefreshButton)
        // Anchored to the webView's trailing edge (like the map
        // tools pill), not this view's safe area: on a Duo the
        // system side bar insets the tab container's safe area
        // (so the webView ends left of the bar), while this
        // shell view's own safe area does not include the bar —
        // the button would sit on top of it (user 2026-12-05:
        // Duo 时间/控制栏不要和按钮打架). The webView anchor
        // activates lazily (see syncWebAnchoredChrome); until
        // the map tab joins this hierarchy the safe-area
        // fallback holds the same inset.
        flowRefreshWebTrailing = flowRefreshButton.trailingAnchor.constraint(equalTo: webView.trailingAnchor, constant: -22)
        flowRefreshFallbackTrailing = flowRefreshButton.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -22)
        NSLayoutConstraint.activate([
            flowRefreshFallbackTrailing!,
            // top tracks the back button exactly (its top constant
            // changes when docked), so the two circles always align
            flowRefreshButton.topAnchor.constraint(equalTo: subViewBackButton.topAnchor),
            flowRefreshButton.widthAnchor.constraint(equalToConstant: 40),
            flowRefreshButton.heightAnchor.constraint(equalToConstant: 40),
        ])

        // Native Settings header (user 2026-11-19, iOS Settings style,
        // SDK 27.2 Liquid Glass): a frosted-glass strip across the top
        // safe area with a centred 17pt title and a hairline at its
        // bottom edge, shown while a Settings sub-view is open (the web
        // posts the sub-view's title with its "subView" message). The
        // web's own sub-view head is collapsed in the native app, the
        // content scrolls underneath the glass, and the back button
        // sits in the strip at the standard navigation position.
        // (User 2026-11-20 22:53: the strip now shows for the whole
        // time a sub-view is open — see applySubScrollState.)
        subHeaderGlass = makeGlassEffectView()
        subHeaderEffect = subHeaderGlass.effect // 26F128 H: kept so applySubScrollState can toggle the backdrop by scroll state.
        subHeaderGlass.translatesAutoresizingMaskIntoConstraints = false
        subHeaderGlass.isHidden = true
        view.addSubview(subHeaderGlass)
        subHeaderSep = UIView()
        subHeaderSep.backgroundColor = .separator
        subHeaderSep.translatesAutoresizingMaskIntoConstraints = false
        subHeaderGlass.contentView.addSubview(subHeaderSep)
        subHeaderTitle = UILabel()
        subHeaderTitle.font = .systemFont(ofSize: 17, weight: .semibold)
        subHeaderTitle.textColor = .label
        subHeaderTitle.textAlignment = .center
        subHeaderTitle.translatesAutoresizingMaskIntoConstraints = false
        subHeaderGlass.contentView.addSubview(subHeaderTitle)
        // Pad-anchor deferral as above: on iPad the strip's top
        // follows the tab bar's bottom edge, activated lazily by
        // syncPadBarAnchoredChrome; the safe-area fallback (view
        // top on iPhone, unchanged) holds it until then.
        let subHeaderIsPad = DuoLayout.usesTopBarChrome(traitCollection)
        subHeaderFallbackTop = subHeaderGlass.topAnchor.constraint(equalTo: subHeaderIsPad ? view.safeAreaLayoutGuide.topAnchor : view.topAnchor)
        if subHeaderIsPad {
            subHeaderPadTop = subHeaderGlass.topAnchor.constraint(equalTo: padBarBottomAnchor)
        }
        subHeaderHeightConstraint = subHeaderGlass.heightAnchor.constraint(equalToConstant: 44)
        NSLayoutConstraint.activate([
            subHeaderGlass.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            subHeaderGlass.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            subHeaderFallbackTop!,
            subHeaderHeightConstraint!,
            subHeaderSep.leadingAnchor.constraint(equalTo: subHeaderGlass.leadingAnchor),
            subHeaderSep.trailingAnchor.constraint(equalTo: subHeaderGlass.trailingAnchor),
            subHeaderSep.bottomAnchor.constraint(equalTo: subHeaderGlass.bottomAnchor),
            subHeaderSep.heightAnchor.constraint(equalToConstant: 0.5),
            subHeaderTitle.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            subHeaderTitle.centerYAnchor.constraint(equalTo: subViewBackButton.centerYAnchor),
            subHeaderTitle.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 76),
            subHeaderTitle.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -76),
        ])

        // iPad sub-view top cover (2026-11-22 fix, see the property
        // note): from the view's top edge down to the strip's bottom
        // edge — anchored to the strip's bottom anchor, so it follows
        // the strip's height automatically (44pt shown, 0 on static
        // pages, where it still covers the pill zone). Shown and faded
        // together with the rest of the sub-view chrome in
        // setSubChromeVisible; iPhone never creates it.
        if DuoLayout.usesTopBarChrome(traitCollection) {
            let cover = UIView()
            cover.translatesAutoresizingMaskIntoConstraints = false
            cover.isHidden = true
            cover.backgroundColor = rootBackgroundColor()
            view.addSubview(cover)
            NSLayoutConstraint.activate([
                cover.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                cover.trailingAnchor.constraint(equalTo: view.trailingAnchor),
                cover.topAnchor.constraint(equalTo: view.topAnchor),
                cover.bottomAnchor.constraint(equalTo: subHeaderGlass.bottomAnchor),
            ])
            subTopCover = cover
        }

        setupNativePills()
        // Liquid Glass slider now lives in GlassSettings.tint
        // (LiquidGlassSettingsViewController): sync the legacy
        // three-scope values from it once (the getter migrates
        // the old stored average on first read), then follow
        // live slider changes. The tab bar stays system glass
        // (applyGlassSettings leaves its backgroundColor nil).
        let glassTintNow = Double(GlassSettings.tint)
        glassTab = glassTintNow
        glassGeneral = glassTintNow
        glassQuery = glassTintNow
        NotificationCenter.default.addObserver(self, selector: #selector(glassTintDidChange), name: .glassTintChanged, object: nil)
        // C75: snapshot-inactive solid fallback for the
        // tinted general/query glass + station-label chip
        // (applyGlassSettings); the same notification on
        // return re-applies the glass, so the solid state
        // can never stick after activation.
        NotificationCenter.default.addObserver(self, selector: #selector(glassSnapshotInactiveDidChange), name: .glassSnapshotInactiveChanged, object: nil)
        // 26H05: apply persisted Liquid Glass opacities (tab bar
        // tint + registered glass surfaces) once everything exists.
        applyGlassSettings()
        // Splash hard cap 3s (user 2026-12-09: 开屏页缩短为3s): the
        // web timer only starts after the page mounts (flashSplash
        // 2000ms), so a slow load pushed the total past 3s. At 3s
        // force-hide the web overlay too, not just the native poster.
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
            guard let self, self.splashShowing else { return }
            if self.webView != nil {
                self.webView.evaluateJavaScript("if(window.metroApp){clearTimeout(window.metroApp._splashTimer);window.metroApp.showSplash=false;}var o=document.getElementById('splashOverlay');if(o)o.style.display='none';", completionHandler: nil)
            }
            self.splashFinished()
        }
        setupSortTabs()
        setupThemeButtons()
        setupNearbySmartSwitch()
        setupCellularSwitch()
        setupWifiSwitch()
        setupSearchFields()
        setupTransferControls()
        setupActionButtons()
        setupProfileControls()
        setupMapCard()
        // Native launch splash (build 53, user 2026-11-15 "点进去为什么
        // 第一时刻没有开屏动画是白屏"): the web splash only appears after
        // the 6.7 MB page loads, so the first moment was a white screen
        // (blank LaunchScreen + blank web view). The bundled poster
        // image covers that gap and is hidden when the web posts
        // splashDone. (26B36: the 26B30 self-drawn splash was
        // removed at the user's request — poster image again.)
        splashImageView = UIImageView()
        splashImageView.contentMode = .scaleAspectFill
        splashImageView.translatesAutoresizingMaskIntoConstraints = false
        splashImageView.clipsToBounds = true
        view.addSubview(splashImageView)
        // Pinned to the view's EDGES (not the safe area) so no strip
        // of root background can show above or below the poster.
        NSLayoutConstraint.activate([
            splashImageView.topAnchor.constraint(equalTo: view.topAnchor),
            splashImageView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            splashImageView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            splashImageView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        // refreshSplashImage owns the poster pick (dark/light,
        // iPad landscape) and the background colour.
        refreshSplashImage()
        webView.addObserver(self, forKeyPath: "canGoBack", options: .new, context: nil)
        // 26H05: App Intents in-process deep links (ported from
        // the formal line, 26C101): perform() posts this
        // notification and stashes the URL in UserDefaults; the
        // didBecomeActive consume covers a cold start.
        NotificationCenter.default.addObserver(self, selector: #selector(handleIntentDeepLink(_:)), name: SubwayDeepLink.notification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(consumePendingIntentDeepLink), name: UIApplication.didBecomeActiveNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(refreshSunsetScheduleIfNeeded), name: UIApplication.didBecomeActiveNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(checkNewServiceNoticesOnActive), name: UIApplication.didBecomeActiveNotification, object: nil)
        // Tinted glass vanishing after backgrounding (user
        // 2026-12-17 「后台染色玻璃消失修复」): iOS 26 glass
        // effects can come back from the background snapshot
        // with their tint dropped. Re-apply every glass
        // surface when returning from the background —
        // posting the tint notification rebuilds UIKit glass
        // effects (glassTintDidChange -> refreshGlassChrome),
        // GlassBackgroundViews and the SwiftUI glass model
        // (tinted capsules/circles) in one pass. B35 launch-
        // crash fix: B34 also fired this on the cold-launch
        // didBecomeActive, rebuilding every glass surface
        // (and publishing the SwiftUI glass model) in the
        // middle of scene activation / splash setup, and the
        // app crashed on open. Arm only on entering the
        // background, so the first activation never runs it.
        NotificationCenter.default.addObserver(self, selector: #selector(armGlassRefreshAfterBackground), name: UIApplication.didEnterBackgroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(refreshGlassAfterBackground), name: UIApplication.didBecomeActiveNotification, object: nil)
        // C75: if the WebContent process died in the
        // background, reload proactively on return instead of
        // letting the next tab switch discover a dead page
        // (and flash the splash). No-op on cold launch and
        // whenever the process survived.
        NotificationCenter.default.addObserver(self, selector: #selector(reloadWebIfTerminatedOnActive), name: UIApplication.didBecomeActiveNotification, object: nil)
        // Pink window end (2026-12-27 00:00 Shanghai): restore
        // the blue home-screen icon on return to foreground.
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            AppDelegate.applyDec26AlternateIconIfNeeded(UIApplication.shared)
        }
        loadMap()
        // iPhone Duo sidebar (build 63): pick sidebar vs bottom tab
        // bar for the launch width; viewDidLayoutSubviews re-picks it
        // when the phone folds/unfolds.
        updateSideBarLayout()
    }

    // Fold/unfold (and rotation) change the view size: re-evaluate
    // sidebar vs bottom tab bar. Only when the size actually moved,
    // so a constraint toggle does not re-trigger itself. Height
    // counts too (2026-12-05): a windowed→fullscreen resize on the
    // unfolded Duo can move only the height, and the sidebar's
    // >= 480pt check reads both dimensions — width-only tracking
    // left the bar state stale after such a resize.
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let s = view.bounds.size
        if abs(s.width - lastSideBarLayoutSize.width) > 0.5 || abs(s.height - lastSideBarLayoutSize.height) > 0.5 {
            lastSideBarLayoutSize = s
            updateSideBarLayout()
            // Duo fold/unfold: the system side bar kept its
            // capsule but stopped rendering the item glyphs
            // after unfolding, and folding back did not
            // restore them (run #16, 26B91 screenshots).
            // Force the items to redraw on every real size
            // change; see refreshTabBarItemImages.
            refreshTabBarItemImages()
            // Width class changed (fold/unfold, rotation) while the
            // splash is up: re-evaluate fill vs fit (26C101).
            refreshSplashImage()
        }
        // Every layout pass (rotation included, where only the
        // height may move): keep the web's --bar-clear in sync with
        // the system bar's real frame (26E115). Self-guarded:
        // unchanged values are not re-posted.
        reportBarFrame()
        // 26B04: web content fills Duo width (see
        // duoContentTrailingInset); constant-only update.
        if let c = mapTabContainer?.view, webViewTrailingToView != nil {
            let inset = c.duoTrailingConstant
            if abs(webViewTrailingToView.constant - inset) > 0.5 {
                webViewTrailingToView.constant = inset
            }
        }
        // Swap the webView-anchored chrome trailing constraints
        // in/out as the map tab's container joins/leaves this
        // hierarchy (26A18 launch crash fix). Idempotent.
        syncWebAnchoredChrome()
        // Same for the iPad tab-bar-anchored tops, as the system
        // tab bar joins/leaves this hierarchy (26A18 iPad launch
        // crash fix). Idempotent.
        syncPadBarAnchoredChrome()
        syncMapToolsLayout()
    }

    // B85: Duo = vertical side capsule below the top row;
    // regular iPhone/iPad = horizontal capsule on the
    // city-pill row at top-right. Idempotent.
    func syncMapToolsLayout(force: Bool = false) {
        // C74 Duo贴边②: a notice card up during a
        // fold/unfold re-fits its confined rect here
        // (every layout pass; no-op off-Duo / no card).
        updateServiceNoticeCardLayout()
        guard mapToolsPill != nil,
              !mapToolsVerticalConstraints.isEmpty else { return }
        let vertical = DuoLayout.isDuoWindow
        // 26C04 (user 2026-12-19 北京按钮和功能按钮放
        // 状态栏下): on a Duo the top safe area is 0
        // (status lives in the side column), so the
        // safe-area + 10 fallback put the city pill level
        // with the time. Drop both pills below the status
        // stack (homeSideStackTop) whenever the top safe
        // area does not already clear it. iPad keeps the
        // pad-bar anchor; iPhone unchanged. Runs before
        // the early return so fold/unfold re-picks it.
        let pillTop: CGFloat = (vertical
            && view.safeAreaInsets.top < 20)
            ? DuoLayout.homeSideStackTop : 10
        cityPillFallbackTop?.constant = pillTop
        mapExitFallbackTop?.constant = pillTop
        mapToolsFallbackTop?.constant = vertical ? pillTop : 10
        // Run #21 group B: the Duo ellipsis button is a 44pt
        // round tool button IN the right 84pt reserve column,
        // below the status stack (pillTop above), trailing
        // edge 20pt from the WINDOW edge — centred in the
        // column, aligned with the sidebar axis. The old
        // anchors (webView trailing - 12 / safe-area trailing
        // - 12) double-counted the reserve: the host frame is
        // already narrowed by the column and/or the safe area
        // already insets by it, so the button sat ~96pt from
        // the edge inside the content (folded portrait /
        // unfolded landscape screenshots), and which anchor
        // was active raced the web hierarchy (half-landscape
        // landed in the column, full-landscape did not).
        // Anchor to the window instead: the fallback
        // constraint hangs off the safe-area trailing edge,
        // so its constant must cancel the safe-area right
        // inset plus any host-frame gap to the window edge,
        // then land 20pt short of the edge. Runs every
        // layout pass (fold/unfold moves both terms) and
        // owns the trailing pair on Duo — syncWebAnchoredChrome
        // skips it there so the two never toggle against
        // each other. Non-Duo keeps the settled -12.
        // Uniform side-button size (44pt) on Duo; the
        // city capsule keeps its 36pt height elsewhere
        // and its intrinsic width (name + chevron).
        cityPillHeightConstraint?.constant = vertical ? 44 : 36
        cityPillWidthConstraint?.isActive = vertical
        // Jump-mode exit round button: 44 on Duo like
        // every other tool button, 36 elsewhere.
        for c in mapExitSizeConstraints {
            c.constant = vertical ? 44 : 36
        }
        if vertical {
            let gapRight = view.window.map {
                $0.bounds.width
                    - view.convert(view.bounds, to: $0).maxX
            } ?? 0
            if mapToolsWebTrailing?.isActive == true {
                mapToolsWebTrailing?.isActive = false
            }
            if mapToolsFallbackTrailing?.isActive == false {
                mapToolsFallbackTrailing?.isActive = true
            }
            // C68/C74 (「按钮没对齐」配线图页): land the
            // city / ellipsis buttons on the MEASURED
            // system sidebar axis (same finder the C73
            // side stacks use), not a fixed trailing-20:
            // unfolded landscape axis sits ~4-5pt left
            // of trailing-20 (screenshot 9FA17233:
            // buttons 8px right of the capsule centre).
            mapToolsFallbackTrailing?.constant =
                view.safeAreaInsets.right + gapRight
                - DuoLayout.sideToolEdgeInset(for: .trailing)
            // C74 leading mirror: the jump-mode exit
            // button (44pt on Duo, top slot below the
            // status stack via pillTop) lands on the
            // measured LEADING axis — in folded
            // left-landscape that is the sidebar axis
            // itself; in the right-sidebar postures
            // the finder rejects the opposite-edge bar
            // and the fallback inset 20 reproduces the
            // old safe-area + 20 exactly. The constant
            // cancels the safe-area left inset plus
            // any host-frame gap to the window edge,
            // so no left reserve is double-counted.
            let gapLeft = view.window.map {
                view.convert(view.bounds, to: $0).minX
                    - $0.bounds.minX
            } ?? 0
            mapExitLeadingConstraint?.constant =
                DuoLayout.sideToolEdgeInset(for: .leading)
                - view.safeAreaInsets.left - gapLeft
            // 26C29: city button right side above 更多，
            // icon only, same axis; 更多 moves down one slot.
            cityPillLeadingConstraint?.isActive = false
            cityPillTrailingConstraint?.isActive = false
            cityPillCenterXConstraint?.isActive = true
            mapToolsFallbackTop?.constant = pillTop + 56
            // C74 Duo贴边①: cancel capsule centred on
            // the column axis below the tools pill —
            // fully inside the reserve column, clear
            // of the window edge and the ellipsis.
            tripCancelLeadingConstraint?.isActive = false
            tripCancelTopConstraint?.isActive = false
            tripCancelCenterXConstraint?.isActive = true
            tripCancelDuoTopConstraint?.isActive = true
        } else {
            mapToolsFallbackTrailing?.constant = -12
            mapExitLeadingConstraint?.constant = 12
            cityPillCenterXConstraint?.isActive = false
            cityPillTrailingConstraint?.isActive = false
            cityPillLeadingConstraint?.isActive = true
            tripCancelCenterXConstraint?.isActive = false
            tripCancelDuoTopConstraint?.isActive = false
            tripCancelLeadingConstraint?.isActive = true
            tripCancelTopConstraint?.isActive = true
        }
        // City pill home leading follows the same spec
        // (left 20 on Duo, 12 elsewhere); the back/exit
        // offsets inside updateCityPillLeading ride on it.
        updateCityPillLeading()
        if !force && mapToolsIsVertical == vertical { return }
        mapToolsIsVertical = vertical
        NSLayoutConstraint.deactivate(vertical ? mapToolsHorizontalConstraints : mapToolsVerticalConstraints)
        NSLayoutConstraint.activate(vertical ? mapToolsVerticalConstraints : mapToolsHorizontalConstraints)
        // Pad-top anchor only ever activates under a top tab
        // bar (non-Duo); on Duo it must never resurrect the
        // old +56 drop below the bar — the status-stack top
        // above is the Duo position.
        mapToolsPadTop?.constant = vertical ? pillTop : 10
        mapToolsGlassContainer?.layer.cornerRadius = vertical ? 22 : 18
        // Duo: single ellipsis menu button; else three tools.
        mapToolsMoreButton?.isHidden = !vertical
        locateButton?.isHidden = vertical
        resetZoomButton?.isHidden = vertical
        searchPill?.isHidden = vertical
        for d in mapToolsDividers { d.isHidden = vertical }
    }

    // Swap the shell chrome's trailing anchors between the
    // safe-area fallback and the webView anchor (Duo sidebar
    // avoidance). The webView sits in the map tab's container,
    // outside this view's hierarchy until the map tab is first
    // selected; a constraint across the two hierarchies throws
    // on activation (26A18 launch crash), so the webView anchor
    // only activates while the webView is in a window, and the
    // fallback takes over again when it leaves (tab switch).
    // Idempotent; called from every layout pass.
    func syncWebAnchoredChrome() {
        let webInHierarchy = webView != nil && webView.window != nil
        func sync(web: NSLayoutConstraint?, fallback: NSLayoutConstraint?) {
            if webInHierarchy {
                if web?.isActive == false {
                    fallback?.isActive = false
                    web?.isActive = true
                }
            } else {
                if web?.isActive == true { web?.isActive = false }
                if fallback?.isActive == false { fallback?.isActive = true }
            }
        }
        sync(web: flowRefreshWebTrailing, fallback: flowRefreshFallbackTrailing)
        // Duo: syncMapToolsLayout owns the map-tools trailing
        // pair (window-edge anchor, run #21 group B); swapping
        // it here too would toggle the constraints against
        // each other on every layout pass.
        if !DuoLayout.isDuoWindow {
            sync(web: mapToolsWebTrailing, fallback: mapToolsFallbackTrailing)
        }
        sync(web: mapCardWebTrailing, fallback: mapCardFallbackTrailing)
        // B89: iPad-only centred 560pt station card.
        let padCard = DuoLayout.usesTopBarChrome(traitCollection)
        if mapCardCenterWidth?.isActive != padCard {
            mapCardCenterWidth?.isActive = padCard
        }
    }

    // Swap the iPad chrome's top anchors between the safe-area
    // fallback and the tab bar's bottom edge (padBarBottomAnchor).
    // The tab bar joins this view's hierarchy only at the tab
    // bar controller's first layout; activating a constraint to
    // it before that throws (26A18 iPad launch crash). The pad
    // anchor therefore only activates while the tab bar is a
    // descendant of this view (the exact common-ancestor
    // condition), and the fallback takes over again if it
    // leaves. Idempotent; called from every layout pass.
    // Pairs with a nil pad or fallback (iPhone) are left alone.
    func syncPadBarAnchoredChrome() {
        // Activate pad anchors only while the system bar
        // actually sits at the top (geometry, not idiom):
        // bottom/side bars keep the safe-area fallbacks.
        let barFrame: CGRect = tabBar == nil ? .zero
            : tabBar.convert(tabBar.bounds, to: view)
        let padInHierarchy = tabBar != nil
            && tabBar.isDescendant(of: view)
            && barFrame.minY < 100
            && barFrame.width > barFrame.height
        func sync(pad: NSLayoutConstraint?, fallback: NSLayoutConstraint?) {
            guard pad != nil, fallback != nil else { return }
            if padInHierarchy {
                if pad?.isActive == false {
                    fallback?.isActive = false
                    pad?.isActive = true
                }
            } else {
                if pad?.isActive == true { pad?.isActive = false }
                if fallback?.isActive == false { fallback?.isActive = true }
            }
        }
        sync(pad: backButtonPadTop, fallback: backButtonFallbackTop)
        sync(pad: subBackTopConstraint, fallback: subBackTopFallbackConstraint)
        sync(pad: subHeaderPadTop, fallback: subHeaderFallbackTop)
        sync(pad: cityPillPadTop, fallback: cityPillFallbackTop)
        sync(pad: mapExitPadTop, fallback: mapExitFallbackTop)
        sync(pad: mapToolsPadTop, fallback: mapToolsFallbackTop)
    }

    // Fold/unfold (and rotation) transitions: re-pick the bar
    // when the transition completes. In the Duo's windowed mode
    // the window size can stay put across a fold, so the
    // size-change check in viewDidLayoutSubviews alone can
    // leave a stale bar state (user 2026-12-05: unfolded
    // showed no bar at all).
    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        coordinator.animate(alongsideTransition: nil) { [weak self] _ in
            self?.updateSideBarLayout()
        }
    }

    // 26H08: page-matched backgrounds for the web view itself
    // (load + rubber-band overscroll at both ends). See the call
    // in viewDidLoad. underPageBackgroundColor is iOS 15+; the
    // deployment target is 16.0, so no availability guard needed.
    func refreshWebBackground() {
        guard webView != nil else { return }
        let c = rootBackgroundColor()
        webView.backgroundColor = c
        webView.scrollView.backgroundColor = c
        webView.underPageBackgroundColor = c
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        view.backgroundColor = rootBackgroundColor()
        refreshWebBackground() // 26H08: overscroll/load backgrounds follow too.
        refreshSolidChrome() // 26F128: de-glassed pieces follow the theme.
        subTopCover?.backgroundColor = rootBackgroundColor() // iPad sub-view top cover follows the page background (2026-11-22).
        updateSideBarLayout()
        // Appearance changed while running (26C101): re-pick the
        // launch poster variant too — this hook previously refreshed
        // everything EXCEPT the splash, so a system appearance flip
        // with the splash still up kept the stale variant.
        if previousTraitCollection?.userInterfaceStyle != traitCollection.userInterfaceStyle {
            refreshSplashImage()
            // Map pill logo halo follows the appearance (cut-out).
            if cityPill != nil { updateCityPill() }
        }
    }

    func loadMap() {
        if let url = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "web") {
            // Read access to bundle root (web/ assets); card
            // faces are no longer bundled — the template
            // downloads them on demand (see CardFaceRemote).
            webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent().deletingLastPathComponent())
        }
    }

    // MARK: - C75 WebContent process death: fresh-state reload
    //
    // The document-start script below is the ONLY shell->web
    // state injection. It is built from CURRENT values every
    // time it is registered: once at cold launch
    // (viewDidLoad) and again, freshly, before a
    // process-death reload — the old scripts captured
    // viewDidLoad values, so a re-mounted page came back on
    // the launch city/theme/language/map mode even after the
    // user changed them. Every string is validated against
    // its known value set before interpolation (UserDefaults
    // contents must never break out of the JS string).

    // Welcome page only on first install (user 2026-12-17:
    // 开屏第一个页面仅在初次下载时弹，更新不弹). The flag
    // lives in UserDefaults (web localStorage does not
    // reliably survive); existing installs updating to a
    // build that introduces the flag have no flag yet, so any
    // earlier first-flow marker (privacy consent / browse
    // choice / location ask / saved city or theme) also
    // counts as "not a first install".
    func welcomeSeenResolved() -> Bool {
        UserDefaults.standard.bool(forKey: "metro-welcomeSeen")
            || UserDefaults.standard.object(forKey: "metro-privacyPolicyVersion") != nil
            || UserDefaults.standard.object(forKey: "metro-privacyBrowseOnlyVersion") != nil
            || UserDefaults.standard.object(forKey: "metro-locAsked") != nil
            || UserDefaults.standard.object(forKey: "metro-city") != nil
            || UserDefaults.standard.object(forKey: "metro-theme") != nil
    }

    func webInitStateScript(skipSplash: Bool, dark: Bool) -> String {
        let d = UserDefaults.standard
        // What's New seen-marker (user 2026-12-02 "每次更新都
        // 弹"): the REAL train build string (MetroTrainBuild,
        // e.g. "26A40"), so reportWhatsNew compares the stored
        // marker against the running build instead of a
        // hard-coded string (the '26H06' hard-code is why
        // 1.1.1 never popped).
        let buildVersion = Bundle.main.infoDictionary?["MetroTrainBuild"] as? String ?? SettingsData.fallbackBuild
        let buildEscaped = buildVersion.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "'", with: "\\'")
        let city = Self.allCityKeys.contains(currentCity) ? currentCity : "bj"
        let themeRaw = d.string(forKey: "metro-theme") ?? "system"
        let theme = ["light", "dark", "system", "schedule"].contains(themeRaw) ? themeRaw : "system"
        func clock(_ key: String, _ fallback: String) -> String {
            guard let v = d.string(forKey: key) else { return fallback }
            let p = v.split(separator: ":")
            guard p.count == 2, p[0].count <= 2, p[1].count == 2,
                  p.allSatisfy({ part in part.allSatisfy({ $0.isNumber }) })
            else { return fallback }
            return v
        }
        let langPrefRaw = d.bool(forKey: "metro-lang-explicit")
            ? (d.string(forKey: "metro-lang") ?? "system") : "system"
        let langPref = ["system", "zh-Hans", "zh-Hant", "en", "es-MX", "ja", "de", "pt-BR"]
            .contains(langPrefRaw) ? langPrefRaw : "system"
        let tab = tabKeys.contains(currentTab) ? currentTab : "transfer"
        let bjTypeRaw = settingsStore?.bjMapType
            ?? d.string(forKey: "metro-bj-maptype") ?? "track"
        // C83: legacy stored 'line' normalizes to 'plan' (the
        // current 线路图 face) so two devices with different
        // stored values cannot land on different artwork.
        let bjType = (bjTypeRaw == "line" || bjTypeRaw == "plan") ? "plan" : "track"
        return """
        window._metroBuildVersion = '\(buildEscaped)'; \
        window._metroWelcomeSeen = \(welcomeSeenResolved()); \
        window._metroSkipSplash = \(skipSplash); \
        window._metroSystemLang = '\(Self.systemLang())'; \
        window._metroIsPad = \(DuoLayout.usesTopBarChrome(traitCollection)); \
        window._metroInitCity = '\(city)'; \
        window._metroInitTheme = '\(theme)'; \
        window._metroInitLightAt = '\(clock("metro-theme-light-at", "07:00"))'; \
        window._metroInitDarkAt = '\(clock("metro-theme-dark-at", "19:00"))'; \
        window._metroInitLangPref = '\(langPref)'; \
        window._metroInitDark = \(dark); \
        window._metroIsCellular = \(lastKnownCellular); \
        window._metroMapGeoMode = \(mapGeoMode); \
        window._metroMapPlanGeoMode = \(mapPlanGeoMode); \
        window._metroInitTab = '\(tab)'; \
        window._metroInitBjMapType = '\(bjType)'; \
        window._metroInitPlanSearch = \(planSearchOn);
        """
    }

    // WebContent process terminated (memory pressure in the
    // background, or a foreground crash). Mark the page dead;
    // reload at once if the app is active, otherwise the
    // didBecomeActive observer / next tab switch reloads
    // before the user can tap into the dead page.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webContentTerminated = true
        webPageReady = false
        if UIApplication.shared.applicationState == .active {
            reloadWebAfterTermination()
        }
    }

    @objc func reloadWebIfTerminatedOnActive() {
        if webContentTerminated { reloadWebAfterTermination() }
    }

    // Proactive reload after process death. Swaps the
    // document-start script for a freshly built one carrying
    // the CURRENT city/theme/language/tab/map mode plus
    // _metroSkipSplash, so the re-mounted page neither
    // flashes the splash poster nor resurrects launch-time
    // state. removeAllUserScripts drops only user scripts —
    // the message handlers stay registered. While the
    // reload mounts, mount-time tabChanged/whatsNew/
    // glassSettings posts are suppressed (handlers check
    // webReloadSuppressMountPosts): the page re-posts its
    // mount defaults, which must not yank the native tab,
    // re-pop What's New, or clobber the native glass tint.
    // Exception: if the native splash is still up, this is
    // still effectively the launch — reload unsuppressed
    // with the poster, exactly like a cold start.
    func reloadWebAfterTermination() {
        guard webContentTerminated, webView != nil else { return }
        webContentTerminated = false
        webPageReady = false
        let suppress = !splashShowing
        webReloadSuppressMountPosts = suppress
        let controller = webView.configuration.userContentController
        controller.removeAllUserScripts()
        controller.addUserScript(WKUserScript(
            source: webInitStateScript(
                skipSplash: suppress,
                dark: suppress ? effectiveDarkResolved() : splashDarkResolved()),
            injectionTime: .atDocumentStart, forMainFrameOnly: true))
        loadMap()
    }

    @objc func goBack() {
        if webView.canGoBack { webView.goBack() }
    }

    // Native sub-view back button tap (user 2026-11-18): the web owns
    // sub-view state, so this only asks the web to go back. The guarded
    // form never throws if window.metroApp or goBack() is absent (e.g. an
    // older cached page); the result is ignored.
    @objc func subViewBackTapped() {
        // Native Appearance picker: the web has no sub-view open while
        // the native picker is showing (it posted "openAppearance"
        // instead), so goBack() alone would do nothing — dismiss the
        // native view too. goBack() is still evaluated: it is a safe
        // no-op when the web has nothing open, and it closes a web
        // sub-view if one somehow is open.
        if let av = appearanceView, av.handleBack() { return }
        if appearanceView != nil { dismissAppearance() }
        if languageView != nil { dismissLanguage() }
        webView.evaluateJavaScript("window.metroApp && window.metroApp.goBack()", completionHandler: nil)
    }

    // 26H04: 客流数据 refresh button tap — the web owns the fetch
    // (cache-busted flow-daily.json) and reports the loading state
    // back over "flowRefreshState"; guarded like subViewBackTapped.
    @objc func flowRefreshTapped() {
        webView.evaluateJavaScript("window.metroApp && window.metroApp.manualRefreshFlowDaily()", completionHandler: nil)
    }

    // Left-edge swipe-back (26D104): performs the identical action as
    // the native back button — dismisses a native picker if one is
    // showing and asks the web to goBack() (which closes an in-page
    // sub-view). The recognizer is only enabled while a sub-view is
    // open, so .began here always means "go back".
    // 26F131 C (user 2026-11-26: every Settings sub-page's
    // swipe-back left it offset): the edge pan used to fire
    // goBack at .began — ANY edge touch, even a 10pt drag the
    // user then cancelled, closed the page instantly. The
    // resulting rapid close→reopen sequences interrupted the
    // web slide transitions and left stale transform/overlay
    // state behind (cards overflowing the right edge, the
    // profile page's layers interleaved). Now the gesture only
    // completes when it ENDS with a real rightward travel
    // (>60pt, matching the web fallback's threshold): a
    // completed swipe returns cleanly, a partial/cancelled one
    // never leaves the resting layout at all.
    // 26F133 (user 2026-11-27: 「滑动页面不应该卡住」): the web
    // now tracks the finger during the drag, so the recognizer
    // no longer cancels the webView's touches (see
    // cancelsTouchesInView = false at creation). Instead it
    // signals the web: nativeEdgePan(true) on .began (the web
    // touchend then defers its non-tracked goBack to this
    // recognizer) and nativeEdgePanComplete() on a >60pt
    // .ended (the web finishes the tracked slide-off, or goes
    // back immediately for non-tracked sub-views). A
    // cancelled/failed recognizer clears the flag so the web
    // fallback owns the gesture again. The web's _edgeDone
    // guard makes the two paths fire goBack exactly once.
    @objc func subViewEdgePanBegan(_ recognizer: UIScreenEdgePanGestureRecognizer) {
        switch recognizer.state {
        case .began:
            webView.evaluateJavaScript("window.metroApp && window.metroApp.nativeEdgePan(true)", completionHandler: nil)
        case .changed:
            // 26G141 (user 2026-11-28: 「左上角的退出按钮」上
            // 起手的滑动不跟手): a swipe that starts ON the
            // back button never reaches the webView — the
            // UIButton consumes the whole touch sequence, so
            // the web edge-drag never arms and the page only
            // returns on release. Stream the translation so
            // the web can drive the same drag machinery from
            // these posts when it has no touch sequence of
            // its own (nativeEdgePanMove); a webView-started
            // swipe ignores them (its touchstart arms first).
            let t = recognizer.translation(in: view)
            webView.evaluateJavaScript("window.metroApp && window.metroApp.nativeEdgePanMove(\(String(format: "%.1f", t.x)))", completionHandler: nil)
        case .ended:
            let t = recognizer.translation(in: view)
            guard t.x > 60 else {
                // 26G141: a short release must still clear the
                // web's native-owns flag (and settle a
                // native-driven drag back) — when the gesture
                // started on the back button the web never saw
                // a touchend to clear it itself.
                webView.evaluateJavaScript("window.metroApp && window.metroApp.nativeEdgePan(false)", completionHandler: nil)
                return
            }
            if appearanceView != nil { dismissAppearance() }
            if languageView != nil { dismissLanguage() }
            webView.evaluateJavaScript("window.metroApp && window.metroApp.nativeEdgePanComplete()", completionHandler: nil)
        case .cancelled, .failed:
            webView.evaluateJavaScript("window.metroApp && window.metroApp.nativeEdgePan(false)", completionHandler: nil)
        default:
            break
        }
    }

    // Show/hide the native sub-view back button. Called from the "subView"
    // message handler. If the button was never created, there is nothing
    // to show — the web back button remains the fallback.
    func setSubViewBackButtonVisible(_ visible: Bool) {
        guard let button = subViewBackButton else { return }
        button.isHidden = !visible
        subViewEdgePan?.isEnabled = visible
        // 26H04: the flow refresh button follows the same show/hide,
        // gated by the flow-page flag (native pickers never show it)
        flowRefreshButton?.isHidden = !(visible && subFlowRefreshVisible)
        if visible { view.bringSubviewToFront(button) }
        if visible, let flowBtn = flowRefreshButton, !flowBtn.isHidden { view.bringSubviewToFront(flowBtn) }
        updateCityPillLeading()
        // 26G134: the jump-mode exit button's visibility depends
        // on this button (refreshMapTopChrome's backUp gate), and
        // the two signals race: mapJumpMode(true) arrives while
        // the detail page's back button is still up (the web's
        // subView(false) watcher post lands a tick later), so the
        // exit button computed "hidden" and nothing ever
        // re-evaluated it — the user was stuck on the map with no
        // ✕. Re-run the chrome pass whenever the back button
        // flips so the exit button settles correctly either way.
        refreshMapTopChrome()
    }

    // 26E124: on the map tab the docked sub-view back button and
    // the city pill share the top-left corner — the button (40pt
    // at leading 22) covered the pill's left half (only the last
    // character of the city name showed). Whenever both are up,
    // the pill moves right of the button with the standard 8pt
    // gap; otherwise it keeps its 12pt home. The map tools pill
    // (top-right) and map pan/zoom are untouched.
    func updateCityPillLeading() {
        guard let c = cityPillLeadingConstraint else { return }
        let backUp = subViewBackButton != nil && !subViewBackButton.isHidden
        // C83 (user screenshot 2026-12-26, 线网地图）: the
        // web-history back button (40pt at leading 22,
        // map tab only since C82) shares the corner too —
        // it sat over the city pill hiding 北京. It moves
        // the pill right exactly like the sub-view back.
        let webBackUp = backButton != nil && !backButton.isHidden
        let exitUp = mapExitButton != nil && !mapExitButton.isHidden
        let pillUp = cityPill != nil && !cityPill.isHidden
        // Duo button-placement spec (run #21 group B): the
        // pill's home leading is the 20pt left content
        // distance from the safe-area edge (which already
        // carries the folded-left reserve column), matching
        // the line-map fit rect's left edge in the web
        // template; non-Duo keeps the settled 12pt.
        let base: CGFloat = DuoLayout.isDuoWindow ? 20 : 12
        if backUp && pillUp {
            c.constant = (subBackLeadingConstraint?.constant ?? 22) + 40 + 8
        } else if webBackUp && pillUp {
            c.constant = 22 + 40 + 8
        } else if exitUp && pillUp {
            // 26F132: the jump-mode exit button (36pt at the
            // home leading) owns the corner; the pill sits
            // right of it.
            c.constant = base + 36 + 8
        } else {
            c.constant = base
        }
    }

    // Position the native back button exactly over the web back
    // button's centre (the web posts the centre with its "subView"
    // open message; the web button itself is visibility:hidden in the
    // native app, so the two can never show side by side or drift
    // apart — Settings sub-view heads and the timetable detail head
    // sit at different heights, which is why a fixed position was
    // wrong). The 40pt button is centred on the web button's centre.
    func positionSubViewBackButton(centerX: CGFloat, centerY: CGFloat) {
        guard let leading = subBackLeadingConstraint, let top = subBackTopConstraint else { return }
        let topBase: CGFloat = padBarMaxY
        leading.constant = (centerX - 20) - view.safeAreaInsets.left
        top.constant = (centerY - 20) - topBase
        // Keep the iPad safe-area fallback (active only until the
        // tab bar joins the hierarchy) producing the same frame.
        subBackTopFallbackConstraint?.constant = (centerY - 20) - view.safeAreaInsets.top
        updateCityPillLeading()
    }

    // Docked position: inside the 44pt safe-area header strip — the
    // 40pt button centred in it (2pt inset), standard nav leading.
    // The top constraint is anchored to the safe area on iPhone, so
    // constant 2 centres the button in the strip; on iPad it is
    // anchored to the tab bar's bottom edge, whose strip is exactly
    // 44pt, so the same constant applies.
    func dockSubViewBackButton() {
        // Leading 22 (26C101, user: 不要太贴近安全区边缘): the button
        // breathes a little and roughly aligns with the 20pt content
        // margin instead of hugging the safe-area edge at 16.
        subBackLeadingConstraint?.constant = 22
        subBackTopConstraint?.constant = 2
        // Fallback mirror (see positionSubViewBackButton): same
        // frame from the safe-area anchor while it is active.
        subBackTopFallbackConstraint?.constant = 2 + (padBarMaxY - view.safeAreaInsets.top)
        updateCityPillLeading()
    }

    func resetSubViewBackButtonPosition() {
        dockSubViewBackButton()
    }

    // Apply the header state (user 2026-11-20 22:53, superseding the
    // same-day "strip only after scrolling" design): while a sub-view
    // is open, the glass strip + centred title are always shown in the
    // safe-area header and the back button is always docked inside it
    // at the standard navigation position — the layout of the iOS
    // Settings sub-pages the user screenshotted (更新内容 / 无障碍).
    // Settings sub-views carry their title in the strip; the
    // timetable detail keeps its title in the web's .tt-title row, so
    // its strip shows no centred title but the button docks the same.
    // The strip is hidden only when no sub-view is open (handled by
    // setSubChromeVisible(false) in the subView message handler).
    func applySubScrollState(animated: Bool) {
        guard let glass = subHeaderGlass else { return }
        let chromeUp = subViewBackButton != nil && !subViewBackButton.isHidden
        // 26C102: on a static sub-view the strip never shows (see
        // subViewStatic) — the glass stays hidden at height 0 and the
        // back button floats alone over the page. Before this, the
        // glass was unhidden on every open while its height stayed at
        // the initial 44pt (the open-time refresh was skipped while
        // the button was still hidden), painting a tinted band with a
        // hard hairline edge across the status-bar zone of pages that
        // never scroll — the band the user boxed on the About page.
        let showStrip = chromeUp && !subViewStatic
        if chromeUp {
            // The title text refreshes on EVERY call while the chrome
            // is up, not only when the strip shows — together with the
            // reordered open branch this is the stale-title fix: the
            // previous page's title can no longer survive an open.
            subHeaderTitle.text = subDockTitle
            subHeaderHeightConstraint?.constant = subViewStatic ? 0 : (DuoLayout.usesTopBarChrome(traitCollection) ? 44 : view.safeAreaInsets.top + 44)
        }
        // Visibility and alpha are owned by setSubChromeVisible (the
        // open/close fade); here we only refresh the title, the strip
        // height and the docked button position.
        if showStrip {
            glass.isHidden = false
            // 26F128 H (user: "再打开的时候不要显示安全区，滑动的时候
            // 显示安全区"): the glass backdrop + hairline ARE the
            // safe-area band — off while the page sits at its scroll
            // top (content runs flush to the top), on once scrolled.
            // The title (inside the strip) and the back button stay
            // visible either way; only the material toggles.
            // 26F131 I (user: "把这个滑动也改成Apple UI"): the band
            // material crossfades in/out like the system
            // scroll-edge effect instead of hard-swapping. The
            // material is the system glass (iOS 26 UIGlassEffect /
            // systemMaterial below) — the scroll-edge family. The
            // scroll-edge INTERACTION API itself needs a native
            // UIScrollView that scrolls; this app's scrollers are
            // web containers (#moreSheet / #timetablePanel /
            // #trdScroll) and the WKWebView's own scrollView never
            // scrolls (document is viewport-sized), so neither
            // KVO on it nor UIScrollEdgeElementContainerInteraction
            // can observe the scrolling. The band is therefore
            // driven by the web containers' synchronous scroll
            // signal (posted on flip, no rAF lag) into this native
            // rendering — the documented fallback.
            // C75: while snapshot-inactive the strip is the
            // solid white card (applyGlassSettings), but
            // only once scrolled — at the scroll top the
            // active strip is transparent (title only), so
            // the snapshot must not gain a solid band there.
            // Glass-off keeps its existing solid band.
            if GlassSnapshotState.isInactive && GlassSettings.generalGlassOn {
                glass.backgroundColor = subScrolled ? metroWhiteCardColor : nil
            }
            let targetEffect: UIVisualEffect? = subScrolled ? subHeaderEffect : nil
            if animated && glass.effect !== targetEffect {
                UIView.transition(with: glass, duration: 0.25, options: [.transitionCrossDissolve, .allowUserInteraction], animations: {
                    glass.effect = targetEffect
                    self.subHeaderSep?.isHidden = !self.subScrolled
                }, completion: nil)
            } else {
                glass.effect = targetEffect
                subHeaderSep?.isHidden = !subScrolled
            }
            self.view.bringSubviewToFront(glass)
            if let button = self.subViewBackButton { self.view.bringSubviewToFront(button) }
            // 26H05: the flow refresh button must ride above the
            // glass too — without this the strip (brought front
            // above) swallowed its taps (user: 点不动).
            if let flowBtn = self.flowRefreshButton, !flowBtn.isHidden { self.view.bringSubviewToFront(flowBtn) }
            self.dockSubViewBackButton()
        } else if chromeUp {
            glass.isHidden = true
            if let button = self.subViewBackButton { self.view.bringSubviewToFront(button) }
            if let flowBtn = self.flowRefreshButton, !flowBtn.isHidden { self.view.bringSubviewToFront(flowBtn) }
            self.dockSubViewBackButton()
        }
        if animated {
            UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseOut]) {
                self.view.layoutIfNeeded()
            }
        } else {
            self.view.layoutIfNeeded()
        }
    }

    // iPad sub-view top cover (2026-11-22 fix): keep the cover's
    // colour equal to the page background underneath (rootBackground
    // is tab- and theme-aware: #f2f2f7 / #000 for Settings, #ffffff /
    // #000 for the timetable panel) and its z-order sandwiched as
    // webView < cover < tab bar < glass strip < back button, so the
    // pill keeps floating (and stays tappable) above the covered zone
    // while no web content can ever show through it. No-ops on iPhone
    // (subTopCover is nil there).
    func refreshSubTopCover() {
        guard let cover = subTopCover else { return }
        cover.backgroundColor = rootBackgroundColor()
        view.insertSubview(cover, aboveSubview: webView)
        bringTabBarToFront()
        if let glass = subHeaderGlass { view.bringSubviewToFront(glass) }
        if let button = subViewBackButton { view.bringSubviewToFront(button) }
        if let flowBtn = flowRefreshButton, !flowBtn.isHidden { view.bringSubviewToFront(flowBtn) }
    }

    func setSubScrolled(_ scrolled: Bool) {
        guard subScrolled != scrolled else { return }
        subScrolled = scrolled
        applySubScrollState(animated: true)
    }

    // 26G139: the header strip rides the swipe-back drag (user
    // 2026-11-28: 「不应该是整个屏幕加上顶部一起滑动吗」 — the page
    // slid under a fixed strip). The web posts the drag offset on
    // every drag frame report (and 0 from every finisher); the
    // strip views translate by it as one piece with the page.
    // A transform, not a constraint change: layout, the docked
    // position and the city-pill leading math are untouched, and
    // dx == 0 restores the exact resting layout.
    func setSubDragOffset(_ dx: CGFloat) {
        let t = CGAffineTransform(translationX: dx, y: 0)
        subHeaderGlass?.transform = t
        subViewBackButton?.transform = t
        flowRefreshButton?.transform = t // 26H04: rides the drag with the strip
        subTopCover?.transform = t
        // 26G142 (drag hitch): while the strip translates with
        // the drag, its glass backdrop re-blurs the moving page
        // every frame. Page and strip move by the same dx, so
        // swap the material for a solid fill for the duration
        // of the drag (visually steady while sliding) and
        // restore the scroll-state material at dx == 0 —
        // mirrors applySubScrollState's targetEffect without
        // its layout/front side effects. No-op when the strip
        // has no effect (page at scroll top) or is hidden.
        if dx != 0 {
            if !subDragSolid {
                subDragSolid = true
                if let glass = subHeaderGlass, glass.effect != nil {
                    glass.effect = nil
                    glass.backgroundColor = rootBackgroundColor()
                }
            }
        } else if subDragSolid {
            subDragSolid = false
            if let glass = subHeaderGlass {
                // C75: a drag ending while snapshot-inactive
                // restores the solid strip, not transparency
                // (subHeaderEffect is nil in that state).
                glass.backgroundColor = GlassSnapshotState.isInactive
                    && GlassSettings.generalGlassOn && subScrolled
                    ? metroWhiteCardColor : nil
                glass.effect = subScrolled ? subHeaderEffect : nil
            }
        }
    }

    // Leave sub-view mode entirely (sub-view closed): forget the
    // scroll state, dock title and frame centre. Visibility of the
    // strip and button is owned by setSubChromeVisible (the fade).
    func setSubViewHeader(title: String?) {
        if title == nil {
            subDockTitle = nil
            subTimetableMode = false
            subFrameCenter = nil
            subScrolled = false
            // 26C102: clear the label itself too — it previously kept
            // the last page's title text while hidden, and (with the
            // open-time refresh skipped) that stale text is what the
            // next page inherited.
            subHeaderTitle.text = nil
        }
    }

    // Animate the sub-view chrome (glass strip + title + back button)
    // in and out (user 2026-11-20 23:01: exiting a Settings sub-view
    // snapped shut with no animation). The web content's close slide
    // runs 0.45s ease-out (26D105: the .more-sub Vue transition's
    // leave), so the native chrome fades out over the same 0.45s.
    // Show: unhide at alpha 0, then fade to
    // 1. Hide: fade to 0, then hide for real and restore alpha 1 so
    // the next show starts clean. A re-open during the fade-out
    // cancels it (subChromeClosing flag + removing the animations).
    func setSubChromeVisible(_ visibleIn: Bool) {
        guard let glass = subHeaderGlass, let button = subViewBackButton else { return }
        // C82: sub-view chrome belongs to web pages (more /
        // map timetable). A late web post must never raise
        // its back chevron over a native tab page (the
        // transfer city-pill overlap screenshot).
        let visible = visibleIn
            && currentTab != "transfer"
            && currentTab != "stations"
            && currentTab != "notes"
        // 26E127 fix 12: track the real subview-open state here
        // (the subView handler's setTopChromeHidden(false) after a
        // close must not re-show a back button with no subview
        // open). 26F131 B removed the topChromeHidSubChrome latch
        // along with the scroll-hide of the strip itself.
        subChromeOpen = visible
        subViewEdgePan?.isEnabled = visible
        // 26H05: hide the native switches for the slide (see
        // subTransitionUntil) — the settle sweep re-reports
        // their frames once the page rests.
        subTransitionUntil = Date().addingTimeInterval(0.35)
        hideCellularSwitch(); hideWifiSwitch()
        // 26G140: every show/hide supersedes earlier fade work.
        subChromeHideGen += 1
        if visible {
            subChromeClosing = false
            glass.layer.removeAllAnimations()
            button.layer.removeAllAnimations()
            subTopCover?.layer.removeAllAnimations()
            let wasHidden = glass.isHidden && button.isHidden
            glass.isHidden = false
            button.isHidden = false
            // 26H04: the flow-page refresh button joins the chrome
            // only while the flow page is the open sub-view
            flowRefreshButton?.isHidden = !subFlowRefreshVisible
            // iPad top cover (2026-11-22 fix): show with the chrome,
            // recoloured and z-ordered under the pill/strip/button.
            if let cover = subTopCover {
                cover.isHidden = false
                refreshSubTopCover()
            }
            view.bringSubviewToFront(glass)
            view.bringSubviewToFront(button)
            if let flowBtn = flowRefreshButton { view.bringSubviewToFront(flowBtn) }
            if wasHidden {
                // 26G139: a fresh show always starts at the
                // resting offset (no drag can be in flight).
                setSubDragOffset(0)
                glass.alpha = 0
                button.alpha = 0
                flowRefreshButton?.alpha = 0
                subTopCover?.alpha = 0
                UIView.animate(withDuration: 0.28, delay: 0, options: [.curveEaseOut]) {
                    glass.alpha = 1
                    button.alpha = 1
                    self.flowRefreshButton?.alpha = 1
                    self.subTopCover?.alpha = 1
                }
            } else {
                glass.alpha = 1
                button.alpha = 1
                flowRefreshButton?.alpha = 1
                subTopCover?.alpha = 1
            }
            // 26F132: the button is up now — recompute the map
            // top chrome against the REAL visibility (the dock
            // call before this ran while the button was still
            // hidden, so it could only ever pick the 12pt home).
            refreshMapTopChrome()
        } else {
            // 26F132: both already hidden — still re-assert the
            // map top chrome (cheap, and closes the stuck-
            // offset path below for good). 26G140: also reset
            // alpha + drag offset here, so a state left mid-fade
            // by an interrupted animation can never resurrect at
            // partial alpha on the next show.
            guard !glass.isHidden || !button.isHidden else {
                glass.alpha = 1
                button.alpha = 1
                flowRefreshButton?.isHidden = true
                flowRefreshButton?.alpha = 1
                subTopCover?.alpha = 1
                setSubDragOffset(0)
                refreshMapTopChrome()
                return
            }
            subChromeClosing = true
            // 26H05: 0.25s to match the web leave (.25s since
            // 26H04) — the old 0.45s fade lagged the slide and
            // read as 卡顿返回 on device.
            UIView.animate(withDuration: 0.25, delay: 0, options: [.curveEaseOut], animations: {
                glass.alpha = 0
                button.alpha = 0
                self.flowRefreshButton?.alpha = 0
                self.subTopCover?.alpha = 0
            }) { [weak self] _ in
                // 26G140: hide iff the chrome should be CLOSED at
                // completion time (subChromeOpen is the desired
                // state, set at entry) — not merely iff this fade
                // was never superseded. The old subChromeClosing
                // guard could skip the hide entirely when a show
                // intervened and a later hide's completion was the
                // one that got dropped, leaving the back chevron
                // stuck at partial alpha over the transfer page
                // (user 2026-11-28 「退出残影」: faint chevron at
                // top-left after map jump exit + detail close).
                guard let self = self, !self.subChromeOpen else { return }
                self.subChromeClosing = false
                glass.isHidden = true
                button.isHidden = true
                glass.alpha = 1
                button.alpha = 1
                self.flowRefreshButton?.isHidden = true
                self.flowRefreshButton?.alpha = 1
                // 26G139: hidden chrome carries no drag offset
                // into its next show.
                self.setSubDragOffset(0)
                if let cover = self.subTopCover {
                    cover.isHidden = true
                    cover.alpha = 1
                }
                // 26F132 (user 2026-11-27: after jumping from route
                // detail to the map, the 北京 pill stayed shifted
                // right): the tab change showed the pill while this
                // button was still fading (isHidden == false), so
                // updateCityPillLeading picked the 70pt offset —
                // and nothing recomputed it once the button
                // actually hid. Do it here, at the moment the
                // visibility flips.
                self.refreshMapTopChrome()
            }
            // 26G140 watchdog: if the fade-out's completion is
            // ever lost (animation interrupted without a
            // completion, the stuck-at-~50%-alpha state behind
            // the 「退出残影」 report), force the closed state
            // deterministically just after the fade should have
            // ended. Generation-checked so a newer show/hide
            // always wins; mirrors the 26G137 web-side watchdog.
            let gen = subChromeHideGen
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                guard let self = self, self.subChromeHideGen == gen, !self.subChromeOpen else { return }
                self.subChromeClosing = false
                glass.layer.removeAllAnimations()
                button.layer.removeAllAnimations()
                self.flowRefreshButton?.layer.removeAllAnimations()
                self.subTopCover?.layer.removeAllAnimations()
                glass.isHidden = true
                button.isHidden = true
                glass.alpha = 1
                button.alpha = 1
                self.flowRefreshButton?.isHidden = true
                self.flowRefreshButton?.alpha = 1
                self.setSubDragOffset(0)
                if let cover = self.subTopCover {
                    cover.isHidden = true
                    cover.alpha = 1
                }
                self.refreshMapTopChrome()
            }
        }
    }

    // 26E126 R + 26E127 fix 5: top chrome hides on scroll-down, returns on
    // scroll-up (user 2026-11-24). The web posts topChrome {hide}
    // from the #moreSheet scroll listener. 26F131 B (user
    // 2026-11-26, ranking-page screenshot): the sub-view strip
    // (safe-area band + title + back button) must NEVER hide on
    // scroll — the 26E126 R scroll-hide removed the whole strip
    // while scrolling down, so on long sub-pages (mileage
    // ranking) the user stopped mid-scroll with no band and rows
    // running under the status bar, contradicting the 26F128 H
    // rule (band shows whenever scrolled). Now only the iPad
    // floating tab pill hides for reading room; the strip stays
    // up and its glass backdrop keeps following the scroll
    // state (applySubScrollState). The splash / whatsnew gate
    // owns visibility while either page is up, so posts are
    // ignored then. Force-shown again on sub-view open/close
    // and on every tab switch (setWebTab).
    var topChromeHidden = false
    var subChromeOpen = false // 26E127 fix 12: whether a native subview is actually open
    // 26H08: true when presentAppearance opened the strip
    // itself (native Settings flow — no web sub-view owns it
    // underneath), so dismissAppearance must close it again.
    // In the web flow the web sub-view owns the strip and its
    // own subView(false) post closes it.
    var appearanceOwnsChrome = false

    // 26F129 D: bottom edge of the native sub-header strip.
    // The city page's native download buttons must never cover
    // the strip (title + back button) at any scroll position —
    // when their web slot scrolls up into the strip's zone the
    // buttons hide instead of riding over it.
    var subHeaderBottomY: CGFloat {
        guard subChromeOpen, let g = subHeaderGlass else { return 0 }
        return g.frame.maxY
    }
    func setTopChromeHidden(_ hidden: Bool) {
        guard !splashShowing && !whatsNewShowing && !PrivacyGate.shared.isShowing else { return }
        if hidden == topChromeHidden { return }
        topChromeHidden = hidden
        // 26F131 B: only the iPad floating tab pill hides on
        // scroll-down. The sub-view strip (band + title + back
        // button + iPad cover) stays up at all times so the
        // safe-area band shows whenever the page is scrolled
        // (26F128 H) and the controls stay usable; its glass
        // backdrop is driven by applySubScrollState.
        guard DuoLayout.usesTopBarChrome(traitCollection) else {
            if !hidden && subChromeOpen { applySubScrollState(animated: false) }
            return
        }
        // The bar that scroll-hides on iPad is the system top
        // tab bar now (26A18 system containers); the flag folds
        // into updateSideBarLayout's visibility math.
        updateSideBarLayout()
    }

    // MARK: - Native Appearance picker (user 2026-11-19)

    // Present the native 外观 picker. Reads the current theme from the
    // web first so the picker shows the correct initial selection (which
    // card is checked, whether 自动 is ON); falls back to "system" if the
    // web is not ready. No-op if the picker is already showing.

    /// Build + wire the native 外观 picker (shared by the legacy
    /// web overlay in presentAppearance and, since 2026-12-13,
    /// the Settings NavigationStack push — user: 把这个按钮和
    /// 其他按钮改成一样的; the pushed page gets the system
    /// navigation bar back button/title like every other
    /// Settings sub-page instead of the hand-built sub-view
    /// chrome disc). Initial state comes from the persisted
    /// metro-theme values (the same source applyAppearance*
    /// writes); the overlay path re-configures from the web
    /// read afterwards, as before.
    func makeAppearanceView(embeddedInNavigationStack: Bool,
                            onPageChange: ((String) -> Void)?) -> AppearanceView {
        let picker = AppearanceView(
            lightTitle: L("more.theme.light"),
            darkTitle: L("more.theme.dark"),
            autoTitle: L("more.theme.auto"),
            appearanceTitle: L("more.appearance"),
            optionsTitle: L("more.theme.timed"),
            systemTitle: L("more.theme.system"),
            scheduleTitle: L("more.theme.schedule"),
            sunsetTitle: L("more.theme.sunset"),
            customTitle: L("more.theme.custom"),
            lightAtTitle: L("more.theme.lightAt"),
            darkAtTitle: L("more.theme.darkAt"),
            autoDesc: L("more.theme.autoDesc"),
            systemDesc: L("more.theme.systemDesc"),
            sunsetDesc: L("more.theme.sunsetDesc"),
            embeddedInNavigationStack: embeddedInNavigationStack
        )
        picker.onThemeChange = { [weak self] key in
            self?.applyAppearanceTheme(key)
        }
        picker.lightPreview.refreshPoster(city: currentCity)
        picker.darkPreview.refreshPoster(city: currentCity)
        picker.onScheduleChange = { [weak self] lightAt, darkAt in
            // Custom times take over from 日落到日出.
            UserDefaults.standard.set(false, forKey: "metro-theme-sunset")
            self?.applyAppearanceSchedule(lightAt: lightAt, darkAt: darkAt)
        }
        picker.onSunsetChange = { [weak self] in
            self?.applyAppearanceSunset()
        }
        picker.onPageChange = onPageChange
        let d = UserDefaults.standard
        let theme = d.string(forKey: "metro-theme").flatMap {
            ["system", "light", "dark", "schedule"].contains($0) ? $0 : nil
        } ?? "system"
        picker.configure(theme: theme,
                         effectiveDark: effectiveDarkResolved(),
                         lightAt: d.string(forKey: "metro-theme-light-at") ?? "07:00",
                         darkAt: d.string(forKey: "metro-theme-dark-at") ?? "19:00",
                         sunset: d.bool(forKey: "metro-theme-sunset"))
        return picker
    }

    func presentAppearance() {
        guard appearanceView == nil else { return }
        webView.evaluateJavaScript("window.metroApp ? (window.metroApp.theme + '|' + (window.metroApp.themeLightAt || '07:00') + '|' + (window.metroApp.themeDarkAt || '19:00')) : null") { [weak self] result, _ in
            guard let self = self else { return }
            DispatchQueue.main.async {
                guard self.appearanceView == nil else { return }
                let parts = ((result as? String) ?? "").split(separator: "|").map(String.init)
                let theme = (parts.first).flatMap { ["system", "light", "dark", "schedule"].contains($0) ? $0 : nil } ?? "system"
                let lightAt = parts.count > 1 ? parts[1] : "07:00"
                let darkAt = parts.count > 2 ? parts[2] : "19:00"
                let picker = self.makeAppearanceView(embeddedInNavigationStack: false) { [weak self] page in
                    guard let self = self else { return }
                    let title = page == "options" ? self.L("more.theme.timed") : self.L("more.appearance")
                    // 26H08: keep subDockTitle in sync —
                    // applySubScrollState re-asserts it into the
                    // label on every call (glass slider moves
                    // included), so writing only the label let
                    // the next re-assert clobber the picker's
                    // page title with a stale/nil dock title.
                    self.subDockTitle = title
                    self.subHeaderTitle.text = title
                }
                // Overlay path keeps its web-read initial state.
                picker.configure(theme: theme, effectiveDark: self.traitCollection.userInterfaceStyle == .dark, lightAt: lightAt, darkAt: darkAt, sunset: UserDefaults.standard.bool(forKey: "metro-theme-sunset"))
                picker.translatesAutoresizingMaskIntoConstraints = false
                // Entry animation (user 2026-11-19, 进入动画优化）:
                // slide in from the right + fade, like an iOS push.
                picker.alpha = 0
                picker.transform = CGAffineTransform(translationX: 24, y: 0)
                self.view.addSubview(picker)
                NSLayoutConstraint.activate([
                    picker.topAnchor.constraint(equalTo: self.view.topAnchor),
                    picker.leadingAnchor.constraint(equalTo: self.view.leadingAnchor),
                    picker.trailingAnchor.constraint(equalTo: self.view.trailingAnchor),
                    picker.bottomAnchor.constraint(equalTo: self.view.bottomAnchor),
                ])
                self.appearanceView = picker
                // 26G137: same stray-switch guard as the language
                // picker — hide both Settings switches while up.
                self.hideNearbySmartSwitch()
                self.hideCellularSwitch(); self.hideWifiSwitch()
                // The native back button must stay on top of the picker
                // (the picker covers the web view, tab bar and pills).
                // Reset its position first: a frame-synced position left
                // over from a web sub-view overlaps the picker's title
                // (user 2026-11-20 screenshot: button on top of 语言).
                self.resetSubViewBackButtonPosition()
                self.setSubViewBackButtonVisible(true)
                // 26H08 fix (user: 「外观两个字呢」— no title on
                // the picker): the strip (glass + centred title)
                // was never shown on this path — only the back
                // button was — and applySubScrollState kept
                // re-asserting subDockTitle (nil in the native
                // Settings flow) over onPageChange's writes.
                // Mirror the web subView-open path: dock the
                // title, unhide the chrome, then refresh the
                // header state. Ownership is captured first so
                // dismiss only closes a strip the picker opened.
                self.appearanceOwnsChrome = !self.subChromeOpen
                self.subDockTitle = self.L("more.appearance")
                self.subTimetableMode = false
                self.subViewStatic = false
                self.subScrolled = false
                self.setSubChromeVisible(true)
                self.applySubScrollState(animated: false)
                // Re-pin the chrome to the LIVE effective
                // appearance as the picker opens (2026-12-13:
                // grey disc / black chevron / invisible title
                // over the dark picker — the pin was only
                // refreshed on theme/trait changes, so a stale
                // pin from before a system flip survived into
                // this page).
                self.refreshSolidChrome()
                UIView.animate(withDuration: 0.25, delay: 0, options: [.curveEaseOut]) {
                    picker.alpha = 1
                    picker.transform = .identity
                }
            }
        }
    }

    func dismissAppearance() {
        guard let picker = appearanceView else { return }
        appearanceView = nil
        setSubViewBackButtonVisible(false)
        // Title-residue fix (native Settings, user screenshot
        // 2026-11-29: 「外观」 floating over the Settings home):
        // while the picker is up, applySubScrollState unhides the
        // strip glass and onPageChange writes 外观 into
        // subHeaderTitle. The web flow closes the strip via its
        // subView(false) post, but the native Settings flow never
        // posts one — so close it here the same way when the
        // picker opened the strip itself (appearanceOwnsChrome,
        // captured in presentAppearance). The old `!subChromeOpen`
        // test stopped working once presentAppearance started
        // showing the strip (subChromeOpen is then true for the
        // whole picker session); ownership is the real signal.
        if appearanceOwnsChrome {
            appearanceOwnsChrome = false
            setSubViewHeader(title: nil)
            setSubChromeVisible(false)
        }
        // 26H05: 0.25s, matching the shared back path.
        UIView.animate(withDuration: 0.25, delay: 0, options: [.curveEaseOut], animations: {
            picker.alpha = 0
            picker.transform = CGAffineTransform(translationX: 24, y: 0)
        }, completion: { _ in picker.removeFromSuperview() })
    }

    // Siri Shortcuts setup (Settings -> 通用 -> Siri快捷指令 ->
    // tap a row). App Intents cannot use the system Add-to-Siri
    // sheet (INUIAddVoiceShortcutViewController only accepts
    // INIntent/NSUserActivity); the AppShortcuts provider lists
    // them in the Shortcuts app automatically. A tap donates
    // the intent (feeds Siri suggestions) and opens the
    // Shortcuts app's editor, where the user adds the action.
    /// iCloud shortcut links supplied by the user (2026-12-12,
    /// 按链接加入): tapping a Siri shortcut row with a link
    /// opens that iCloud shortcut's add page directly, instead
    /// of the blank Shortcuts editor. Rows without a link yet
    /// keep the donate + editor flow below; add entries here
    /// as the user supplies more links.
    static let shortcutICloudLinks: [String: String] = [
        "openApp": "https://www.icloud.com/shortcuts/7e9d6ce45d5b4c92975d44d444ca64cc", // 打开轻地铁
        "firstTrain": "https://www.icloud.com/shortcuts/9579b387d8ea4654b58ebefec539269e", // 查询首班车
        "lastTrain": "https://www.icloud.com/shortcuts/fde5524207fa49999863e82da784005f", // 查询末班车
        "lastTrainAlert": "https://www.icloud.com/shortcuts/821492f6b2d948ac8049802166a2fc27", // 末班车通知
        "nextTrainArrival": "https://www.icloud.com/shortcuts/82e9e4e3e16443a1be4ab8e54c5ea11f", // 列车还有多久到站
        "planRoute": "https://www.icloud.com/shortcuts/aaaefcc73ba84988b5b95330112d654c", // 规划路线
        "nearestStation": "https://www.icloud.com/shortcuts/bf37e544fca44b08b5b0ceda42d16e88", // 最近的车站
        "lineMap": "https://www.icloud.com/shortcuts/3a2321c5920649f782cc2cf09cd7aa26", // 打开线路图
    ]

    func presentShortcutSetup(for id: String) {
        guard let shortcut = SubwayShortcutID(rawValue: id) else { return }
        Task { try? await shortcut.makeIntent().donate() }
        if let link = Self.shortcutICloudLinks[id], let url = URL(string: link) {
            UIApplication.shared.open(url, options: [:]) { [weak self] success in
                if !success { self?.openShortcutsAppForAdding() }
            }
            return
        }
        openShortcutsAppForAdding()
    }

    func openShortcutsAppForAdding() {
        guard let editorURL = URL(string: "shortcuts://create-shortcut") else { return }
        UIApplication.shared.open(editorURL, options: [:]) { success in
            if !success, let homeURL = URL(string: "shortcuts://") {
                UIApplication.shared.open(homeURL, options: [:], completionHandler: nil)
            }
        }
    }

    // MARK: - Native Language picker (user 2026-11-19)

    // The name of the system language, shown on the right of the
    // 跟随系统 row (mirrors the web's langDisplayName for the system
    // language).
    func systemLangDisplayName() -> String {
        switch Self.systemLang() {
        case "zh-Hant": return L("more.lang.hant")
        case "en": return L("more.lang.en")
        case "es-MX": return L("more.lang.es")
        case "ja": return L("more.lang.ja")
        case "de": return L("more.lang.de")
        case "pt-BR": return L("more.lang.pt")
        default: return L("more.lang.hans")
        }
    }

    func languageTitles() -> [String] {
        [L("more.lang.system"), L("more.lang.hans"), L("more.lang.hant"), L("more.lang.en"),
         L("more.lang.es"), L("more.lang.ja"), L("more.lang.de"), L("more.lang.pt")]
    }

    // Present the native 语言 picker. Reads the web's langPref first so
    // the checkmark starts on the current choice; falls back to
    // "system" if the web is not ready. No-op if already showing.
    func presentLanguage() {
        guard languageView == nil else { return }
        webView.evaluateJavaScript("window.metroApp ? window.metroApp.langPref : null") { [weak self] result, _ in
            guard let self = self else { return }
            DispatchQueue.main.async {
                guard self.languageView == nil else { return }
                let pref = (result as? String).flatMap { ["system", "zh-Hans", "zh-Hant", "en", "es-MX", "ja", "de", "pt-BR"].contains($0) ? $0 : nil } ?? "system"
                let picker = LanguageView(
                    pageTitle: self.L("more.lang"),
                    titles: self.languageTitles(),
                    systemDetail: self.systemLangDisplayName()
                )
                picker.onSelect = { [weak self] key in
                    self?.applyLanguageChoice(key)
                }
                picker.configure(selected: pref)
                picker.translatesAutoresizingMaskIntoConstraints = false
                // Entry animation: slide in from the right + fade,
                // like an iOS push (same as the Appearance picker).
                picker.alpha = 0
                picker.transform = CGAffineTransform(translationX: 24, y: 0)
                self.view.addSubview(picker)
                NSLayoutConstraint.activate([
                    picker.topAnchor.constraint(equalTo: self.view.topAnchor),
                    picker.leadingAnchor.constraint(equalTo: self.view.leadingAnchor),
                    picker.trailingAnchor.constraint(equalTo: self.view.trailingAnchor),
                    picker.bottomAnchor.constraint(equalTo: self.view.bottomAnchor),
                ])
                self.languageView = picker
                // 26G137: never leave a Settings switch floating
                // over the picker (placeOneSwitch also refuses to
                // re-show while a picker is up).
                self.hideNearbySmartSwitch()
                self.hideCellularSwitch(); self.hideWifiSwitch()
                self.resetSubViewBackButtonPosition()
                self.setSubViewBackButtonVisible(true)
                UIView.animate(withDuration: 0.25, delay: 0, options: [.curveEaseOut]) {
                    picker.alpha = 1
                    picker.transform = .identity
                }
            }
        }
    }

    func dismissLanguage() {
        guard let picker = languageView else { return }
        languageView = nil
        setSubViewBackButtonVisible(false)
        // Same strip-residue guard as dismissAppearance: the
        // language picker never writes the strip title, but close
        // the strip chrome here too when no web sub-view is open
        // so it can never leak over the native Settings pages.
        if !subChromeOpen {
            setSubViewHeader(title: nil)
            setSubChromeVisible(false)
        }
        // 26H05: 0.25s, matching the shared back path.
        UIView.animate(withDuration: 0.25, delay: 0, options: [.curveEaseOut], animations: {
            picker.alpha = 0
            picker.transform = CGAffineTransform(translationX: 24, y: 0)
        }, completion: { _ in picker.removeFromSuperview() })
    }

    // Apply a language picked in the native picker. The web owns the
    // language state: its setLang() switches the UI and posts
    // langChanged, which native setLang() then persists (metro-lang /
    // metro-lang-explicit) — so do NOT persist anything here.
    func applyLanguageChoice(_ key: String) {
        webView.evaluateJavaScript("window.metroApp && window.metroApp.setLang('\(key)')", completionHandler: nil)
    }

    // Apply a theme picked in the native picker. Reuses the web's
    // setTheme()/applyTheme() (guarded form, same as themeButtonTapped),
    // so web and native stay in sync. No local theme state is kept.
    func applyAppearanceTheme(_ key: String) {
        // 26C102: persist the choice natively too, not only via the
        // web's themeState post — the launch splash reads metro-theme
        // / metro-dark at viewDidLoad, and on device those posts
        // alone left the splash on the stale appearance.
        UserDefaults.standard.set(key, forKey: "metro-theme")
        let dark = key == "dark" || (key == "system" && traitCollection.userInterfaceStyle == .dark)
        UserDefaults.standard.set(dark, forKey: "metro-dark")
        themeResolvedThisSession = true
        // 2026-12-13: flip the native side NOW, not on the web's
        // themeState round-trip — the Settings page behind the
        // picker follows SettingsStore.theme, which otherwise
        // stayed on the old mode until re-entered.
        settingsStore?.reloadFromDefaults()
        refreshSolidChrome()
        webView.evaluateJavaScript("window.metroApp && window.metroApp.setTheme('\(key)')", completionHandler: nil)
    }

    // 26H06: custom light/dark schedule (user 2026-11-29).
    // Persists natively (launch splash reads metro-dark) and
    // hands the times to the web, which owns the minute tick.
    func applyAppearanceSchedule(lightAt: String, darkAt: String) {
        UserDefaults.standard.set("schedule", forKey: "metro-theme")
        UserDefaults.standard.set(lightAt, forKey: "metro-theme-light-at")
        UserDefaults.standard.set(darkAt, forKey: "metro-theme-dark-at")
        func mins(_ s: String) -> Int {
            let p = s.split(separator: ":")
            return (Int(p.first ?? "0") ?? 0) * 60 + (Int(p.last ?? "0") ?? 0)
        }
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        let n = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        let l = mins(lightAt), d = mins(darkAt)
        let dark = l <= d ? (n >= d || n < l) : (n >= d && n < l)
        UserDefaults.standard.set(dark, forKey: "metro-dark")
        themeResolvedThisSession = true
        settingsStore?.reloadFromDefaults()
        refreshSolidChrome()
        webView.evaluateJavaScript("window.metroApp && window.metroApp.setThemeSchedule('\(lightAt)', '\(darkAt)')", completionHandler: nil)
    }

    // 日落到日出 (2026-11-30): sunrise/sunset via the NOAA solar
    // calculation (zenith 90.833°), from the last known location
    // when available. Without a location fix it falls back to
    // Beijing coordinates as an approximation — solar times vary
    // by only a few minutes across nearby cities, and the stored
    // times are recomputed daily (launch + becoming active), so
    // the approximation never drifts beyond one day.
    static func solarTimes(on date: Date, coordinate: CLLocationCoordinate2D?) -> (sunrise: String, sunset: String) {
        let lat = coordinate?.latitude ?? 39.9042
        let lng = coordinate?.longitude ?? 116.4074
        let tzHours = Double(TimeZone.current.secondsFromGMT(for: date)) / 3600.0
        let cal = Calendar.current
        let dayOfYear = Double(cal.ordinality(of: .day, in: .year, for: date) ?? 1)
        let gamma = 2 * Double.pi / 365.0 * (dayOfYear - 1)
        let eqTime = 229.18 * (0.000075 + 0.001868 * cos(gamma) - 0.032077 * sin(gamma) - 0.014615 * cos(2 * gamma) - 0.040849 * sin(2 * gamma)) // minutes
        let decl = 0.006918 - 0.399912 * cos(gamma) + 0.070257 * sin(gamma) - 0.006758 * cos(2 * gamma) + 0.000907 * sin(2 * gamma) - 0.002697 * cos(3 * gamma) + 0.00148 * sin(3 * gamma) // radians
        let latRad = lat * Double.pi / 180
        let zenith = 90.833 * Double.pi / 180
        var cosHA = cos(zenith) / (cos(latRad) * cos(decl)) - tan(latRad) * tan(decl)
        cosHA = min(max(cosHA, -1), 1)
        let haDeg = acos(cosHA) * 180 / Double.pi
        let sunriseUTC = 720 - 4 * (lng + haDeg) - eqTime
        let sunsetUTC = 720 - 4 * (lng - haDeg) - eqTime
        func fmt(_ utcMinutes: Double) -> String {
            var m = Int((utcMinutes + tzHours * 60).rounded()) % 1440
            if m < 0 { m += 1440 }
            return String(format: "%02d:%02d", m / 60, m % 60)
        }
        return (fmt(sunriseUTC), fmt(sunsetUTC))
    }

    // Apply the 日落到日出 flavour: today's solar times become
    // the schedule times (the web's minute tick then flips the
    // appearance at sunrise/sunset), flagged so launch and
    // becoming-active recompute them daily.
    func applyAppearanceSunset() -> (String, String) {
        let coord = locationManager?.location?.coordinate ?? CLLocationManager().location?.coordinate
        let t = Self.solarTimes(on: Date(), coordinate: coord)
        applyAppearanceSchedule(lightAt: t.sunrise, darkAt: t.sunset)
        UserDefaults.standard.set(true, forKey: "metro-theme-sunset")
        return t
    }

    // Daily refresh of the 日落到日出 times (launch handles the
    // first frame in SceneDelegate; this covers an app left
    // running across midnight).
    @objc func refreshSunsetScheduleIfNeeded() {
        let d = UserDefaults.standard
        guard d.bool(forKey: "metro-theme-sunset"), d.string(forKey: "metro-theme") == "schedule" else { return }
        let coord = locationManager?.location?.coordinate ?? CLLocationManager().location?.coordinate
        let t = Self.solarTimes(on: Date(), coordinate: coord)
        if d.string(forKey: "metro-theme-light-at") != t.sunrise || d.string(forKey: "metro-theme-dark-at") != t.sunset {
            applyAppearanceSchedule(lightAt: t.sunrise, darkAt: t.sunset)
            d.set(true, forKey: "metro-theme-sunset")
        }
    }

    // MARK: - Native Liquid Glass top pills

    // The two top pills are native UIButtons with Apple's true Liquid
    // Glass (metroGlassButtonConfiguration(), iOS 26+; a frosted blur
    // fallback on older iOS). CSS backdrop-filter can only approximate
    // Liquid Glass, which is why the web pills kept being rejected.
    // Beijing keeps its blue theme; Shenyang uses gold.
    func setupNativePills() {
        cityPill = UIButton(type: .system)
        // Map tools pill (right side, B80 user 「三钮侧面」
        // 「避状态栏」): one vertical capsule down the right
        // edge with a my-location arrow, zoom reset and station
        // search. Its top anchors below the safe area and the
        // city-pill row, clear of the status bar.
        mapToolsPill = UIView()
        mapToolsPill.translatesAutoresizingMaskIntoConstraints = false
        locateButton = UIButton(type: .system)
        locateButton.translatesAutoresizingMaskIntoConstraints = false
        // 2026-12-04 (user): locate arrow is the user's navigation-
        // arrow artwork (web/navarrow-icon*.b64, decoded by build.sh)
        // as an alpha-mask template so it tints like the symbols.
        locateButton.setImage(UIImage(named: "NavArrowIcon")?.withRenderingMode(.alwaysTemplate) ?? UIImage(systemName: "location.fill"), for: .normal)
        locateButton.addTarget(self, action: #selector(centerOnMyLocation), for: .touchUpInside)
        searchPill = UIButton(type: .system)
        searchPill.translatesAutoresizingMaskIntoConstraints = false
        searchPill.setImage(UIImage(systemName: "magnifyingglass"), for: .normal)
        searchPill.addTarget(self, action: #selector(openStationSearch), for: .touchUpInside)
        resetZoomButton = UIButton(type: .system)
        resetZoomButton.translatesAutoresizingMaskIntoConstraints = false
        resetZoomButton.setImage(UIImage(systemName: "arrow.counterclockwise"), for: .normal)
        resetZoomButton.addTarget(self, action: #selector(resetMapZoom), for: .touchUpInside)
        mapToolsMoreButton = UIButton(type: .system)
        mapToolsMoreButton.translatesAutoresizingMaskIntoConstraints = false
        mapToolsMoreButton.setImage(UIImage(systemName: "ellipsis"), for: .normal)
        mapToolsMoreButton.accessibilityLabel = L("map.tool.more")
        mapToolsMoreButton.menu = mapToolsMoreMenu()
        mapToolsMoreButton.showsMenuAsPrimaryAction = true
        mapToolsMoreButton.isHidden = true
        let divider2 = UIView()
        divider2.translatesAutoresizingMaskIntoConstraints = false
        divider2.backgroundColor = .separator // 26F130 (fold-in 3): visible on the solid pill in both modes
        let divider = UIView()
        divider.translatesAutoresizingMaskIntoConstraints = false
        divider.backgroundColor = .separator // 26F130 (fold-in 3): visible on the solid pill in both modes
        mapToolsDividers = [divider, divider2]
        // Native toolbar glass (user 2026-12-13 「改原生」):
        // ONE capsule of system UIGlassEffect holding the
        // three plain icon buttons + dividers. The earlier
        // UIGlassContainerEffect + three glass buttons
        // merged into a wavy three-circle blob on device
        // (spacing too wide, each button its own circle);
        // a single glass capsule reads as one toolbar.
        // Below iOS 26 the solid capsule stays.
        var toolsHost = mapToolsPill!
        if #available(iOS 26.0, *) {
            let container = UIVisualEffectView(
                effect: UIGlassEffect(style: .regular))
            container.layer.cornerRadius = 22
            container.layer.cornerCurve = .continuous
            container.clipsToBounds = true
            container.translatesAutoresizingMaskIntoConstraints = false
            mapToolsPill.addSubview(container)
            NSLayoutConstraint.activate([
                container.leadingAnchor.constraint(equalTo: mapToolsPill.leadingAnchor),
                container.trailingAnchor.constraint(equalTo: mapToolsPill.trailingAnchor),
                container.topAnchor.constraint(equalTo: mapToolsPill.topAnchor),
                container.bottomAnchor.constraint(equalTo: mapToolsPill.bottomAnchor),
            ])
            mapToolsGlassContainer = container
            toolsHost = container.contentView
        }
        toolsHost.addSubview(locateButton)
        toolsHost.addSubview(divider)
        toolsHost.addSubview(resetZoomButton)
        toolsHost.addSubview(divider2)
        toolsHost.addSubview(searchPill)
        toolsHost.addSubview(mapToolsMoreButton)
        NSLayoutConstraint.activate([
            mapToolsMoreButton.leadingAnchor.constraint(equalTo: mapToolsPill.leadingAnchor),
            mapToolsMoreButton.trailingAnchor.constraint(equalTo: mapToolsPill.trailingAnchor),
            mapToolsMoreButton.topAnchor.constraint(equalTo: mapToolsPill.topAnchor),
            mapToolsMoreButton.bottomAnchor.constraint(equalTo: mapToolsPill.bottomAnchor),
        ])
        cityPill.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cityPill)
        view.addSubview(mapToolsPill)
        // 26F132: jump-mode exit button (top-left corner; hidden
        // unless the web reports the detail→map jump mode).
        mapExitButton = UIButton(type: .system)
        mapExitButton.translatesAutoresizingMaskIntoConstraints = false
        mapExitButton.isHidden = true
        mapExitButton.addTarget(self, action: #selector(mapExitTapped), for: .touchUpInside)
        view.addSubview(mapExitButton)
        // 26A18: cancel-trip button (hidden unless a trip runs).
        tripCancelButton = UIButton(type: .system)
        tripCancelButton.translatesAutoresizingMaskIntoConstraints = false
        tripCancelButton.isHidden = true
        tripCancelButton.addTarget(self, action: #selector(tripCancelTapped), for: .touchUpInside)
        view.addSubview(tripCancelButton)
        // (The temporary map-tab diagnostic readout that lived
        // here was removed in 26G137 once the user confirmed
        // the exit button renders on device.)
        // Pills sit at the top safe area on iPhone. On iPad the tab bar
        // floats at the top (build 74), so the pills sit below it.
        cityPillLeadingConstraint = cityPill.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: DuoLayout.isDuoWindow ? 20 : 12)
        cityPillTrailingConstraint = cityPill.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -20)
        // Trailing follows the webView (Duo sidebar avoidance);
        // activates lazily via syncWebAnchoredChrome — the
        // safe-area fallback holds the same inset until the map
        // tab joins this hierarchy (26A18 launch crash fix).
        mapToolsWebTrailing = mapToolsPill.trailingAnchor.constraint(equalTo: webView.trailingAnchor, constant: -12)
        mapToolsFallbackTrailing = mapToolsPill.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -12)
        // Pad-anchor deferral (see backButton in viewDidLoad):
        // the pills' tops follow the tab bar's bottom edge on
        // iPad, but that anchor only activates once the tab bar
        // is in this hierarchy; safe-area fallbacks hold them
        // until syncPadBarAnchoredChrome swaps.
        let pillsIsPad = DuoLayout.usesTopBarChrome(traitCollection)
        cityPillFallbackTop = cityPill.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10)
        mapExitFallbackTop = mapExitButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10)
        mapToolsFallbackTop = mapToolsPill.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 56)
        // City pill height: 36 capsule on iPhone/iPad;
        // on Duo it is a right-column round tool button
        // and matches the 44pt ellipsis button below it
        // (user spec: side buttons one size, one axis).
        // syncMapToolsLayout flips both constants and
        // the Duo-only 44 width on fold/unfold.
        cityPillHeightConstraint = cityPill.heightAnchor.constraint(equalToConstant: 36)
        cityPillWidthConstraint = cityPill.widthAnchor.constraint(equalToConstant: 44)
        // C44 (Duo 配线图页右列按钮偏了): pin the city
        // button's centre to the tools pill's centre on Duo
        // so both 44pt buttons share one axis regardless of
        // safe-area/reserve arithmetic; trailing anchor is
        // dropped while this is active (syncMapToolsLayout).
        cityPillCenterXConstraint = cityPill.centerXAnchor.constraint(equalTo: mapToolsPill.centerXAnchor)
        // C74 Duo贴边①: cancel capsule Duo anchors —
        // centred on the same right-column axis as the
        // city / ellipsis buttons and dropped below the
        // tools pill, so the whole capsule sits inside
        // the reserve column instead of hanging off the
        // window edge over the ellipsis button.
        // syncMapToolsLayout swaps these in/out with
        // the leading/top pair below.
        tripCancelLeadingConstraint = tripCancelButton.leadingAnchor.constraint(equalTo: cityPill.leadingAnchor)
        tripCancelCenterXConstraint = tripCancelButton.centerXAnchor.constraint(equalTo: mapToolsPill.centerXAnchor)
        tripCancelTopConstraint = tripCancelButton.topAnchor.constraint(equalTo: cityPill.bottomAnchor, constant: 8)
        tripCancelDuoTopConstraint = tripCancelButton.topAnchor.constraint(equalTo: mapToolsPill.bottomAnchor, constant: 8)
        cityPillHeightConstraint?.isActive = true
        mapExitSizeConstraints = [
            mapExitButton.widthAnchor.constraint(equalToConstant: 36),
            mapExitButton.heightAnchor.constraint(equalToConstant: 36),
        ]
        NSLayoutConstraint.activate(mapExitSizeConstraints)
        if pillsIsPad {
            cityPillPadTop = cityPill.topAnchor.constraint(equalTo: padBarBottomAnchor, constant: 10)
            mapExitPadTop = mapExitButton.topAnchor.constraint(equalTo: padBarBottomAnchor, constant: 10)
            mapToolsPadTop = mapToolsPill.topAnchor.constraint(equalTo: padBarBottomAnchor, constant: 56)
        }
        mapExitLeadingConstraint = mapExitButton.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: DuoLayout.isDuoWindow ? 20 : 12)
        NSLayoutConstraint.activate([
            cityPillLeadingConstraint!,
            cityPillFallbackTop!,
            mapExitLeadingConstraint!,
            mapExitFallbackTop!,
            // 26A18: cancel-trip capsule sits under the city pill in
            // the same column (leading follows the pill, incl. its
            // jump-mode shift right), 36pt tall like the tools pill
            // on the right. C74: on Duo syncMapToolsLayout swaps
            // this pair for the centred-below-tools pair above
            // (the city pill is a 44pt round button in the right
            // reserve column there, narrower than this capsule).
            tripCancelLeadingConstraint!,
            tripCancelTopConstraint!,
            tripCancelButton.heightAnchor.constraint(equalToConstant: 36),
            mapToolsFallbackTrailing!, // The content's right edge: with the Duo sidebar active this sits just left of the sidebar; otherwise it is the screen edge (the safe area inset left it floating mid-screen on the Duo).
            mapToolsFallbackTop!,
        ])
        // B85: vertical (Duo only) vs horizontal (iPhone/iPad)
        // constraint sets for the same three buttons.
        mapToolsVerticalConstraints = [
            mapToolsPill.widthAnchor.constraint(equalToConstant: 44),
            mapToolsPill.heightAnchor.constraint(equalToConstant: 44),
            locateButton.topAnchor.constraint(equalTo: mapToolsPill.topAnchor, constant: 4),
            locateButton.leadingAnchor.constraint(equalTo: mapToolsPill.leadingAnchor),
            locateButton.trailingAnchor.constraint(equalTo: mapToolsPill.trailingAnchor),
            locateButton.heightAnchor.constraint(equalToConstant: 44),
            divider.topAnchor.constraint(equalTo: locateButton.bottomAnchor),
            divider.centerXAnchor.constraint(equalTo: mapToolsPill.centerXAnchor),
            divider.widthAnchor.constraint(equalToConstant: 20),
            divider.heightAnchor.constraint(equalToConstant: 1),
            resetZoomButton.topAnchor.constraint(equalTo: divider.bottomAnchor),
            resetZoomButton.leadingAnchor.constraint(equalTo: mapToolsPill.leadingAnchor),
            resetZoomButton.trailingAnchor.constraint(equalTo: mapToolsPill.trailingAnchor),
            resetZoomButton.heightAnchor.constraint(equalToConstant: 44),
            divider2.topAnchor.constraint(equalTo: resetZoomButton.bottomAnchor),
            divider2.centerXAnchor.constraint(equalTo: mapToolsPill.centerXAnchor),
            divider2.widthAnchor.constraint(equalToConstant: 20),
            divider2.heightAnchor.constraint(equalToConstant: 1),
            searchPill.topAnchor.constraint(equalTo: divider2.bottomAnchor),
            searchPill.leadingAnchor.constraint(equalTo: mapToolsPill.leadingAnchor),
            searchPill.trailingAnchor.constraint(equalTo: mapToolsPill.trailingAnchor),
            searchPill.heightAnchor.constraint(equalToConstant: 44),
        ]
        mapToolsHorizontalConstraints = [
            mapToolsPill.widthAnchor.constraint(equalToConstant: 142),
            mapToolsPill.heightAnchor.constraint(equalToConstant: 36),
            locateButton.leadingAnchor.constraint(equalTo: mapToolsPill.leadingAnchor, constant: 4),
            locateButton.topAnchor.constraint(equalTo: mapToolsPill.topAnchor),
            locateButton.bottomAnchor.constraint(equalTo: mapToolsPill.bottomAnchor),
            locateButton.widthAnchor.constraint(equalToConstant: 44),
            divider.leadingAnchor.constraint(equalTo: locateButton.trailingAnchor),
            divider.centerYAnchor.constraint(equalTo: mapToolsPill.centerYAnchor),
            divider.widthAnchor.constraint(equalToConstant: 1),
            divider.heightAnchor.constraint(equalToConstant: 20),
            resetZoomButton.leadingAnchor.constraint(equalTo: divider.trailingAnchor),
            resetZoomButton.topAnchor.constraint(equalTo: mapToolsPill.topAnchor),
            resetZoomButton.bottomAnchor.constraint(equalTo: mapToolsPill.bottomAnchor),
            resetZoomButton.widthAnchor.constraint(equalToConstant: 44),
            divider2.leadingAnchor.constraint(equalTo: resetZoomButton.trailingAnchor),
            divider2.centerYAnchor.constraint(equalTo: mapToolsPill.centerYAnchor),
            divider2.widthAnchor.constraint(equalToConstant: 1),
            divider2.heightAnchor.constraint(equalToConstant: 20),
            searchPill.leadingAnchor.constraint(equalTo: divider2.trailingAnchor),
            searchPill.topAnchor.constraint(equalTo: mapToolsPill.topAnchor),
            searchPill.bottomAnchor.constraint(equalTo: mapToolsPill.bottomAnchor),
            searchPill.widthAnchor.constraint(equalToConstant: 44),
        ]
        syncMapToolsLayout(force: true)
        updateCityPill()
        updateSearchPill()
        // 26G136: style the exit button too — this call was
        // missing since 26F132, so the button stayed a bare
        // content-less system button and rendered invisibly
        // even when unhidden (the device readout of
        // 2026-11-28 showed show=true / btnHid=false with
        // nothing on screen).
        updateMapExitButton()
        updateTripCancelButton()
        updatePillVisibility()
    }

    func accentColor() -> UIColor {
        if currentCity == "sy" { return shenyangGold }
        if currentCity == "sh" { return shanghaiRed }
        if currentCity == "hb" { return harbinRed }
        if currentCity == "dl" { return dalianBlue }
        if currentCity == "jh" { return jinhuaRed }
        if currentCity == "cz" { return changzhouRed }
        if currentCity == "cq" { return chongqingGreen }
        if currentCity == "cc" { return changchunRed }
        if currentCity == "sz" { return shenzhenGreen }
        if currentCity == "cd" { return chengduBlue }
        if currentCity == "qd" { return qingdaoGreen }
        if currentCity == "sjz" { return shijiazhuangRed }
        if currentCity == "tj" { return tianjinRed }
        if currentCity == "wx" { return wuxiRed }
        if currentCity == "ly" { return luoyangPink }
        if currentCity == "dg" { return dongguanBlue }
        if currentCity == "ty" { return taiyuanBlue }
        if currentCity == "nt" { return nantongRed }
        if currentCity == "lz" { return lanzhouBlue }
        if currentCity == "hhht" { return hohhotRed }
        if currentCity == "tz" { return taizhouPurple }
        if currentCity == "hk" { return HongKongAccent }
        if currentCity == "xz" { return XuzhouAccent }
        if currentCity == "xm" { return XiamenAccent }
        if currentCity == "wuhu" { return WuhuAccent }
        if currentCity == "wz" { return WenzhouAccent }
        if currentCity == "wlmq" { return UrumqiAccent }
        if currentCity == "sx" { return ShaoxingAccent }
        if currentCity == "nb" { return NingboAccent }
        if currentCity == "nn" { return NanningAccent }
        if currentCity == "gy" { return GuiyangAccent }
        if currentCity == "fs" { return FoshanAccent }
        if currentCity == "chuzhou" { return ChuzhouAccent }
        if currentCity == "mo" { return MacauAccent }
        if currentCity == "gz" { return guangzhouYellow }
        if currentCity == "nj" { return nanjingBlue }
        if currentCity == "wh" { return wuhanBlue }
        if currentCity == "hz" { return hangzhouRed }
        if currentCity == "zz" { return zhengzhouRed }
        if currentCity == "xa" { return xianBlue }
        if currentCity == "su" { return suzhouGreen }
        if currentCity == "hf" { return hefeiRed }
        if currentCity == "jn" { return jinanBlue }
        if currentCity == "cs" { return changshaRed }
        if currentCity == "fz" { return fuzhouRed }
        if currentCity == "km" { return kunmingRed }
        if currentCity == "nc" { return nanchangRed }
        return subwayBlue
    }

    // Darker accent for text/borders on light backgrounds (legibility):
    // subway blue in Beijing, deep gold #8a6d2b in Shenyang.
    func accentDark() -> UIColor {
        if currentCity == "sy" { return shenyangGoldDark }
        if currentCity == "sh" { return shanghaiRedDark }
        if currentCity == "hb" { return harbinRedDark }
        if currentCity == "dl" { return dalianBlueDark }
        if currentCity == "jh" { return jinhuaRedDark }
        if currentCity == "cz" { return changzhouRedDark }
        if currentCity == "cq" { return chongqingGreenDark }
        if currentCity == "cc" { return changchunRedDark }
        if currentCity == "sz" { return shenzhenGreenDark }
        if currentCity == "cd" { return chengduBlueDark }
        if currentCity == "qd" { return qingdaoGreenDark }
        if currentCity == "sjz" { return shijiazhuangRedDark }
        if currentCity == "tj" { return tianjinRedDark }
        if currentCity == "wx" { return wuxiRedDark }
        if currentCity == "ly" { return luoyangPinkDark }
        if currentCity == "dg" { return dongguanBlueDark }
        if currentCity == "ty" { return taiyuanBlueDark }
        if currentCity == "nt" { return nantongRedDark }
        if currentCity == "lz" { return lanzhouBlueDark }
        if currentCity == "hhht" { return hohhotRedDark }
        if currentCity == "tz" { return taizhouPurpleDark }
        if currentCity == "hk" { return HongKongAccentDark }
        if currentCity == "xz" { return XuzhouAccentDark }
        if currentCity == "xm" { return XiamenAccentDark }
        if currentCity == "wuhu" { return WuhuAccentDark }
        if currentCity == "wz" { return WenzhouAccentDark }
        if currentCity == "wlmq" { return UrumqiAccentDark }
        if currentCity == "sx" { return ShaoxingAccentDark }
        if currentCity == "nb" { return NingboAccentDark }
        if currentCity == "nn" { return NanningAccentDark }
        if currentCity == "gy" { return GuiyangAccentDark }
        if currentCity == "fs" { return FoshanAccentDark }
        if currentCity == "chuzhou" { return ChuzhouAccentDark }
        if currentCity == "mo" { return MacauAccentDark }
        if currentCity == "gz" { return guangzhouYellowDark }
        if currentCity == "nj" { return nanjingBlueDark }
        if currentCity == "wh" { return wuhanBlueDark }
        if currentCity == "hz" { return hangzhouRedDark }
        if currentCity == "zz" { return zhengzhouRedDark }
        if currentCity == "xa" { return xianBlueDark }
        if currentCity == "su" { return suzhouGreenDark }
        if currentCity == "hf" { return hefeiRedDark }
        if currentCity == "jn" { return jinanBlueDark }
        if currentCity == "cs" { return changshaRedDark }
        if currentCity == "fz" { return fuzhouRedDark }
        if currentCity == "km" { return kunmingRedDark }
        if currentCity == "nc" { return nanchangRedDark }
        return subwayBlue
    }

    // Search button colour (user 2026-11-15 ~20:12: "沈阳金 上海红"):
    // the button now matches the city theme — gold in Shenyang, red in
    // Shanghai. This reverses the 18:11 instruction (Shenyang red /
    // Shanghai gold); the user said the red/gold button looked reversed
    // against the gold/red theme.
    func searchButtonColor() -> UIColor {
        if currentCity == "sy" { return shenyangGold }
        if currentCity == "sh" { return shanghaiRed }
        if currentCity == "hb" { return harbinRed }
        if currentCity == "dl" { return dalianBlue }
        if currentCity == "jh" { return jinhuaRed }
        if currentCity == "cz" { return changzhouRed }
        if currentCity == "cq" { return chongqingGreen }
        if currentCity == "cc" { return changchunRed }
        if currentCity == "sz" { return shenzhenGreen }
        if currentCity == "cd" { return chengduBlue }
        if currentCity == "qd" { return qingdaoGreen }
        if currentCity == "sjz" { return shijiazhuangRed }
        if currentCity == "tj" { return tianjinRed }
        if currentCity == "wx" { return wuxiRed }
        if currentCity == "ly" { return luoyangPink }
        if currentCity == "dg" { return dongguanBlue }
        if currentCity == "ty" { return taiyuanBlue }
        if currentCity == "nt" { return nantongRed }
        if currentCity == "lz" { return lanzhouBlue }
        if currentCity == "hhht" { return hohhotRed }
        if currentCity == "tz" { return taizhouPurple }
        if currentCity == "hk" { return HongKongAccent }
        if currentCity == "xz" { return XuzhouAccent }
        if currentCity == "xm" { return XiamenAccent }
        if currentCity == "wuhu" { return WuhuAccent }
        if currentCity == "wz" { return WenzhouAccent }
        if currentCity == "wlmq" { return UrumqiAccent }
        if currentCity == "sx" { return ShaoxingAccent }
        if currentCity == "nb" { return NingboAccent }
        if currentCity == "nn" { return NanningAccent }
        if currentCity == "gy" { return GuiyangAccent }
        if currentCity == "fs" { return FoshanAccent }
        if currentCity == "chuzhou" { return ChuzhouAccent }
        if currentCity == "mo" { return MacauAccent }
        if currentCity == "gz" { return guangzhouYellowDark }
        if currentCity == "nj" { return nanjingBlue }
        if currentCity == "wh" { return wuhanBlue }
        if currentCity == "hz" { return hangzhouRed }
        if currentCity == "zz" { return zhengzhouRed }
        if currentCity == "xa" { return xianBlue }
        if currentCity == "su" { return suzhouGreen }
        if currentCity == "hf" { return hefeiRed }
        if currentCity == "jn" { return jinanBlue }
        if currentCity == "cs" { return changshaRed }
        if currentCity == "fz" { return fuzhouRed }
        if currentCity == "km" { return kunmingRed }
        if currentCity == "nc" { return nanchangRed }
        return accentColor()
    }

    func cityLogoImage() -> UIImage? {
        return cityLogoImage(for: currentCity)
    }

    // Map-page city pill logo (user 2026-12-12: 深浅模式抠一下图):
    // cut-out rendering — no white backing plate, the transparent
    // logo sits directly on the glass capsule, with a soft halo
    // in the opposite tone so white logo parts stay readable in
    // light mode and dark parts in dark mode.
    func cityPillLogoImage() -> UIImage? {
        return cityLogoImage(for: currentCity, cutout: true)
    }

    // City logo for a given city, used only by the second-level
    // city-selection popover and the map-page city pill (user
    // 2026-12-12: pill carries the city logo). CityLogoPolicy.useOriginalTextBadges swaps this for an
    // original text badge in one place.
    func cityLogoImage(for city: String, cutout: Bool = false) -> UIImage? {
        let name: String
        switch city {
        case "sy": name = "ShenyangLogo"
        case "sh": name = "ShanghaiLogo"
        case "hb": name = "HarbinLogo"
        case "dl": name = "DalianLogo"
        case "jh": name = "JinhuaLogo"
        case "cz": name = "ChangzhouLogo"
        case "cq": name = "ChongqingLogo"
        case "cc": name = "ChangchunLogo"
        case "sz": name = "ShenzhenLogo"
        case "cd": name = "ChengduLogo"
        case "qd": name = "QingdaoLogo"
        case "sjz": name = "ShijiazhuangLogo"
        case "tj": name = "TianjinLogo"
        case "wx": name = "WuxiLogo"
        case "ly": name = "LuoyangLogo"
        case "dg": name = "DongguanLogo"
        case "ty": name = "TaiyuanLogo"
        case "nt": name = "NantongLogo"
        case "lz": name = "LanzhouLogo"
        case "hhht": name = "HohhotLogo"
        case "tz": name = "TaizhouLogo"
        case "hk": name = "HongkongLogo"
        case "xz": name = "XuzhouLogo"
        case "xm": name = "XiamenLogo"
        case "wuhu": name = "WuhuLogo"
        case "wz": name = "WenzhouLogo"
        case "wlmq": name = "UrumqiLogo"
        case "sx": name = "ShaoxingLogo"
        case "nb": name = "NingboLogo"
        case "nn": name = "NanningLogo"
        case "gy": name = "GuiyangLogo"
        case "fs": name = "FoshanLogo"
        case "chuzhou": name = "ChuzhouLogo"
        case "mo": name = "MacauLogo"
        case "gz": name = "GuangzhouLogo"
        case "nj": name = "NanjingLogo"
        case "wh": name = "WuhanLogo"
        case "hz": name = "HangzhouLogo"
        case "zz": name = "ZhengzhouLogo"
        case "xa": name = "XianLogo"
        case "su": name = "SuzhouLogo"
        case "hf": name = "HefeiLogo"
        case "jn": name = "JinanLogo"
        case "cs": name = "ChangshaLogo"
        case "fz": name = "FuzhouLogo"
        case "km": name = "KunmingLogo"
        case "nc": name = "NanchangLogo"
        default: name = "BeijingLogo"
        }
        // C71 pink window: Beijing's Temple-of-Heaven
        // mark is the supplied pink artwork; every other
        // city (and Beijing outside the window) unchanged.
        let resolvedName = (city == "bj" && Dec26PinkTheme.active
            && UIImage(named: "BeijingLogoDec26Pink") != nil)
            ? "BeijingLogoDec26Pink" : name
        let size = CGSize(width: 26, height: 26)
        if CityLogoPolicy.useOriginalTextBadges {
            let renderer = UIGraphicsImageRenderer(size: size)
            return renderer.image { _ in
                UIColor.secondarySystemFill.setFill()
                UIBezierPath(ovalIn: CGRect(origin: .zero, size: size)).fill()
                let text = String(L("city." + city).prefix(1)) as NSString
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 12, weight: .semibold),
                    .foregroundColor: UIColor.label,
                ]
                let textSize = text.size(withAttributes: attrs)
                text.draw(at: CGPoint(x: (size.width - textSize.width) / 2,
                                      y: (size.height - textSize.height) / 2),
                          withAttributes: attrs)
            }
        }
        guard let img = UIImage(named: resolvedName) else { return nil }
        let dark = splashDarkResolved()
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            // No circular clip: logos are transparent and aspect-fit
            // with padding (wide logos letterboxed); a circle cut
            // them to a half-disc over a black block.
            if cutout {
                // Cut-out (map pill): no backing plate — the logo
                // floats on the glass. A soft opposite-tone halo
                // (shadow of the logo's own alpha shape) keeps
                // white parts readable on light glass and dark
                // parts on dark glass. Inset leaves room so the
                // halo is not clipped at the image edge.
                let inset: CGFloat = 2
                let avail = CGSize(width: size.width - inset * 2,
                                   height: size.height - inset * 2)
                let scale = min(avail.width / img.size.width, avail.height / img.size.height)
                let w = img.size.width * scale, h = img.size.height * scale
                let drawRect = CGRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h)
                let halo = dark
                    ? UIColor(white: 1, alpha: 0.55)
                    : UIColor(white: 0, alpha: 0.35)
                ctx.cgContext.setShadow(offset: .zero, blur: 1.5, color: halo.cgColor)
                img.draw(in: drawRect)
                ctx.cgContext.setShadow(offset: .zero, blur: 0, color: nil)
                img.draw(in: drawRect)
            } else {
                // White rounded backing matches CityLogoImage and
                // keeps dark/white logo parts readable in both
                // schemes (city-selection popover).
                let rect = CGRect(origin: .zero, size: size)
                UIColor.white.setFill()
                UIBezierPath(roundedRect: rect, cornerRadius: size.width * 0.22).fill()
                let scale = min(size.width / img.size.width, size.height / img.size.height)
                let w = img.size.width * scale, h = img.size.height * scale
                let drawRect = CGRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h)
                img.draw(in: drawRect)
            }
        }
    }

    func updateCityPill() {
        let name: String
        name = L("city." + currentCity)
        if #available(iOS 26.0, *) {
            var config = UIButton.Configuration.glass()
            config.title = DuoLayout.isDuoWindow ? nil : name + "  ▾" // 26C29 Duo只留图
            config.image = cityPillLogoImage()?.withRenderingMode(.alwaysOriginal)
            config.imagePlacement = .leading
            config.imagePadding = 6
            config.baseForegroundColor = accentColor()
            config.cornerStyle = .capsule
            // Duo icon-only: symmetric insets so the logo
            // centres in the 44pt disc on the column axis;
            // elsewhere the capsule keeps its text insets.
            config.contentInsets = DuoLayout.isDuoWindow
                ? NSDirectionalEdgeInsets(top: 6, leading: 6, bottom: 6, trailing: 6)
                : NSDirectionalEdgeInsets(top: 6, leading: 6, bottom: 6, trailing: 12)
            cityPill.configuration = config
        } else {
            cityPill.setTitle(name + "  ▾", for: .normal)
            cityPill.setImage(cityPillLogoImage()?.withRenderingMode(.alwaysOriginal), for: .normal)
            cityPill.imageEdgeInsets = UIEdgeInsets(top: 0, left: -6, bottom: 0, right: 6)
            cityPill.titleEdgeInsets = UIEdgeInsets(top: 0, left: 6, bottom: 0, right: -6)
            cityPill.setTitleColor(accentColor(), for: .normal)
            cityPill.backgroundColor = solidCardColor() // 26C29 非液态玻璃改老样式：实色卡+阴影
            cityPill.layer.shadowColor = UIColor.black.cgColor
            cityPill.layer.shadowOpacity = 0.12
            cityPill.layer.shadowRadius = 8
            cityPill.layer.shadowOffset = CGSize(width: 0, height: 2)
            cityPill.applyAppleCorner(radius: 18)
            cityPill.contentEdgeInsets = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 12)
        }
        // The app theme is independent of the system appearance
        // (every native colour resolves via splashDarkResolved),
        // but a system UIMenu follows the source view's trait —
        // app-light + system-dark showed a dark menu over the
        // white map (user 2026-12-12). Pin the pill to the app
        // theme so its glass and the menu match the page.
        // updateCityPill runs on every theme refresh
        // (refreshSolidChrome / trait change), so this stays live.
        cityPill.overrideUserInterfaceStyle = effectiveDarkResolved() ? .dark : .light
        // UIMenu anchored to this pill (top-left): tapping the pill pops
        // the city menu up right under it, not in the middle of the screen.
        cityPill.menu = cityMenu()
        cityPill.showsMenuAsPrimaryAction = true
    }

    // Duo map-tools menu: same three actions/handlers as
    // the capsule buttons, nothing else changes.
    func mapToolsMoreMenu() -> UIMenu {
        UIMenu(children: [
            UIAction(title: L("map.tool.locate"),
                     image: UIImage(systemName: "location.fill")) { [weak self] _ in
                self?.centerOnMyLocation()
            },
            UIAction(title: L("map.tool.reset"),
                     image: UIImage(systemName: "arrow.counterclockwise")) { [weak self] _ in
                self?.resetMapZoom()
            },
            UIAction(title: L("map.tool.search"),
                     image: UIImage(systemName: "magnifyingglass")) { [weak self] _ in
                self?.openStationSearch()
            },
        ])
    }

    func updateSearchPill() {
        // Native toolbar glass (user 2026-12-13 「改原生」):
        // one system UIGlassEffect capsule (setupNativePills)
        // with three plain icon buttons + dividers inside.
        // Three separate glass buttons in a container effect
        // rendered as a wavy three-circle blob on device, so
        // the buttons themselves carry no glass. Below iOS 26
        // the solid capsule + dividers stay. Idempotent —
        // this runs on every theme refresh.
        let locateImg = UIImage(named: "NavArrowIcon")?.withRenderingMode(.alwaysTemplate)
            ?? UIImage(systemName: "location.fill")
        let resetImg = UIImage(systemName: "arrow.counterclockwise")
        let searchImg = UIImage(systemName: "magnifyingglass")
        // Pin to the app theme like the city pill / exit X,
        // so the glass variant matches the page when app and
        // system appearances differ.
        mapToolsPill.overrideUserInterfaceStyle =
            effectiveDarkResolved() ? .dark : .light
        mapToolsMoreButton?.configuration = nil
        mapToolsMoreButton?.setImage(UIImage(systemName: "ellipsis"), for: .normal)
        mapToolsMoreButton?.tintColor = accentColor()
        mapToolsMoreButton?.accessibilityLabel = L("map.tool.more")
        mapToolsMoreButton?.menu = mapToolsMoreMenu()
        if #available(iOS 26.0, *) {
            mapToolsPill.backgroundColor = .clear
            mapToolsPill.clipsToBounds = false
            // C71 (user 2026-12-24 三按钮玻璃没了，恢复
            // 玻璃）: re-apply the single-layer native
            // glass on every refresh. The container's
            // effect was only set in setupNativePills /
            // refreshGlassChrome, and refreshGlassChrome
            // routed it through metroGlassEffect()
            // (generalGlassOn), so a theme/glass refresh
            // could leave it as ordinary material / solid
            // white while the city pill stayed glass.
            // Glass-off still wins: solid white, no effect.
            if GlassSettings.enabled {
                let glass = UIGlassEffect(style: .regular)
                glass.isInteractive = true
                mapToolsGlassContainer?.backgroundColor = nil
                mapToolsGlassContainer?.effect = glass
            } else {
                mapToolsGlassContainer?.effect = nil
                mapToolsGlassContainer?.backgroundColor =
                    metroWhiteCardColor
            }
            for d in mapToolsDividers { d.isHidden = mapToolsIsVertical == true }
            for (btn, img) in [(locateButton, locateImg),
                               (resetZoomButton, resetImg),
                               (searchPill, searchImg)] {
                guard let btn = btn else { continue }
                btn.configuration = nil
                btn.setImage(img, for: .normal)
                btn.tintColor = accentColor()
            }
        } else {
            mapToolsPill.backgroundColor = solidCardColor() // 26C29 非液态玻璃老样式
            mapToolsPill.layer.shadowColor = UIColor.black.cgColor
            mapToolsPill.layer.shadowOpacity = 0.12
            mapToolsPill.layer.shadowRadius = 8
            mapToolsPill.layer.shadowOffset = CGSize(width: 0, height: 2)
            mapToolsPill.applyAppleCorner(radius: mapToolsIsVertical == true ? 22 : 18)
            mapToolsPill.clipsToBounds = true
            for d in mapToolsDividers { d.isHidden = mapToolsIsVertical == true }
            for (btn, img) in [(locateButton, locateImg),
                               (resetZoomButton, resetImg),
                               (searchPill, searchImg)] {
                guard let btn = btn else { continue }
                btn.configuration = nil
                btn.setImage(img, for: .normal)
                btn.tintColor = accentColor()
            }
        }
    }

    // 26E126 J: maps on demand. The city pill menu lists all 16
    // cities; a downloaded city switches at once, an undownloaded
    // one shows a "↓" affordance and downloads first, then
    // switches (never a dead end). Beijing's default (track) map
    // comes from its own loadProd path, so 'bj' is always ready.
    // The set is fed by the web's mapState posts and is rebuilt
    // whenever it changes.
    var downloadedMapCities: Set<String> = ["bj"]
    // Line maps actually downloaded (bj counts only when its LINE
    // map is ready) — same number the web status line shows.
    var downloadedLineMapCount: Int = 0
    // 2026-12-01 (user): the map tab's top-left pill menu no
    // longer switches city — it switches the map TYPE: 线路图
    // (schematic line map) / 配线图 (track layout, Beijing
    // only — hidden for every other city) / 地图 (the real
    // MapKit map, a view mode of this same tab since the
    // 车站地图 tab was folded in). City switching stays in
    // Settings → Switch City (and the transfer page's city
    // popover).
    // Beijing's type is the web's bjMapType ('track' default);
    // every other city only has the line map, so its effective
    // type is always 'line' — switching away from Beijing
    // while the track layout shows lands on that city's line
    // map by construction (web switchCity installs it).
    /// 建设图检索 switch （通用， default off, BETA — user
    /// 2026-12-13). Off also hides
    /// the 建设图 entry in this map-type menu (user
    /// 2026-12-10: menu entry follows the Settings switch).
    var planSearchOn: Bool {
        // UserDefaults is the source of truth (setPlanSearch
        // writes it before anything else): a stale
        // settingsStore instance must never hide the
        // 建设图/建设地图 menu entries after the user
        // turned the switch on (2026-12-22 user report).
        if let v = UserDefaults.standard.object(forKey: "metro-plan-search") as? Bool {
            return v
        }
        return settingsStore?.planSearch ?? false
    }

    func currentMapType() -> String {
        if mapGeoMode {
            // 48城建设地图 (2026-12-20, user): the geographic
            // construction map exists for every city while
            // the 建设图检索 switch is on, not Beijing only.
            // C76: from 2026-12-26 the December face is
            // Beijing's 地图 and the old map is cancelled,
            // so every Beijing geo state that is not a
            // live 建设地图 selection reads as "geo" (the
            // 22-only overlay migrates in RealMapStore).
            if currentCity == "bj" && Dec2026MapSwitch.active {
                return (planSearchOn && mapPlanGeoMode
                        && !mapDec2026Mode) ? "planmap" : "geo"
            }
            if mapDec2026Mode && currentCity == "bj" && planSearchOn {
                return "dec2026"
            }
            return (mapPlanGeoMode && planSearchOn)
                ? "planmap" : "geo"
        }
        if currentCity != "bj" { return "line" }
        if let t = settingsStore?.bjMapType {
            // C82 (user 2026-12-26 「把原建设图换成线路图，
            // 原线路图内容去掉」): Beijing's 线路图 IS the
            // former 建设图 artwork ('plan'); the old line
            // map is gone, a stored 'line' reads as 'plan',
            // and the artwork no longer hides with the
            // 建设图检索 switch (that switch still gates
            // construction search/data only).
            return (t == "line" || t == "plan") ? "plan" : "track"
        }
        let t = UserDefaults.standard.string(forKey: "metro-bj-maptype")
        return (t == "line" || t == "plan") ? "plan" : "track"
    }

    // Keep the web's auto-download gate in sync: remembered
    // 地图 (MapKit) mode must not download the line map behind
    // it; switching back to 线路图/配线图 may auto-download.
    func syncMapGeoModeToWeb() {
        guard webView != nil else { return }
        webView.evaluateJavaScript("window.__setMapGeoMode ? window.__setMapGeoMode(\(mapGeoMode), \(mapPlanGeoMode)) : (window._metroMapGeoMode = \(mapGeoMode), window._metroMapPlanGeoMode = \(mapPlanGeoMode));", completionHandler: nil)
    }

    func pickMapType(_ type: String) {
        if type == "geo" || type == "planmap" || type == "dec2026" {
            // 地图 = the native MapKit map as a view mode of
            // this tab (station card + set from/to unchanged).
            // 建设地图 = same basemap with the operating
            // lines plus this city's construction entries
            // (48城, 2026-12-20 user); switch on only, a
            // stale menu action falls back to plain 地图.
            mapGeoMode = true
            mapDec2026Mode = currentCity == "bj"
                && ((type == "dec2026" && planSearchOn)
                    || (type == "geo" && Dec2026MapSwitch.active))
            mapPlanGeoMode = (type == "planmap" && planSearchOn)
                || mapDec2026Mode
            UserDefaults.standard.set(true, forKey: "metro-map-geo")
            UserDefaults.standard.set(mapPlanGeoMode, forKey: "metro-map-plangeo")
            UserDefaults.standard.set(mapDec2026Mode, forKey: "metro-map-dec2026")
            syncMapGeoModeToWeb()
            if realMapActive {
                realMapStore?.syncFromShell()
            } else {
                presentNativeRealMap()
            }
            // C69 (user 2026-12-24 「搜索要出现当切换到
            // 建设地图的时候」): switching map face reloads
            // Search/通长 at once, so construction lines
            // appear (or leave) without waiting for the
            // Search tab's next appearance sync.
            stationsSearchStore?.syncFromShell()
            lineDiagramStore?.syncFromShell()
            cityPill.menu = cityMenu()
            // Leaving 配线图 for a geo face: the web-history
            // back button's track gate lifts at once.
            refreshWebBackButtonVisibility()
            return
        }
        // 线路图 / 配线图: back to the web map.
        if mapGeoMode {
            mapGeoMode = false
            mapPlanGeoMode = false
            mapDec2026Mode = false
            UserDefaults.standard.set(false, forKey: "metro-map-geo")
            UserDefaults.standard.set(false, forKey: "metro-map-plangeo")
            UserDefaults.standard.set(false, forKey: "metro-map-dec2026")
            syncMapGeoModeToWeb()
            dismissNativeRealMap()
        }
        // 线路图 / 配线图 only differ on Beijing in the web map;
        // elsewhere the line map is already showing.
        if currentCity != "bj" {
            // Actively switching back to the line map: download
            // this city's map if missing, then show it in place.
            webView.evaluateJavaScript(
                "window.metroApp && window.metroApp.autoDownloadCurrentMap && window.metroApp.autoDownloadCurrentMap()",
                completionHandler: nil)
        }
        if currentCity == "bj" {
            // C82: 线路图 ('plan', former 建设图) always
            // reachable; a stale 'line' pick lands there too.
            let t = (type == "line" || type == "plan")
                ? "plan" : "track"
            if let store = settingsStore {
                store.setBjMapType(t)
            } else {
                UserDefaults.standard.set(t, forKey: "metro-bj-maptype")
                webView.evaluateJavaScript(
                    "try{window.localStorage.setItem('metro-bj-maptype','\(t)')}catch(e){};" +
                    "window.metroApp && window.metroApp.pickBjMapType && window.metroApp.pickBjMapType('\(t)')",
                    completionHandler: nil)
            }
        }
        cityPill.menu = cityMenu()
        // Entering 配线图 hides the web-history back
        // button (and returns the city pill home);
        // entering 线路图 re-evaluates it.
        refreshWebBackButtonVisibility()
    }

    func cityMenu() -> UIMenu {
        // Deferred so the menu rebuilds on every presentation:
        // toggling 建设图检索 in Settings shows/hides the
        // 建设图 entry at once, with no stale menu.
        return UIMenu(title: "", children: [
            UIDeferredMenuElement.uncached { [weak self] completion in
                completion(self?.cityMenuActions() ?? [])
            }
        ])
    }

    func cityMenuActions() -> [UIAction] {
        let type = currentMapType()
        var actions: [UIAction] = []
        // C82: Beijing 线路图 = former 建设图 ('plan');
        // other cities keep their own 线路图 ('line').
        let line = UIAction(title: L("map.type.line"),
                            image: UIImage(systemName: "map.fill"),
                            state: (currentCity == "bj"
                                    ? type == "plan"
                                    : type == "line") ? .on : .off) { [weak self] _ in
            guard let self else { return }
            self.pickMapType(self.currentCity == "bj"
                             ? "plan" : "line")
        }
        actions.append(line)
        // 配线图 Beijing only (2026-12-21 user: cancel the
        // other 47 cities, keep Beijing original SierraQin
        // diagram in the web map). No entry elsewhere.
        if currentCity == "bj" {
            let track = UIAction(title: L("map.type.track"),
                                 image: UIImage(named: "TrackIcon")?.withRenderingMode(.alwaysTemplate) ?? UIImage(systemName: "tram.fill"),
                                 state: type == "track" ? .on : .off) { [weak self] _ in
                self?.pickMapType("track")
            }
            actions.append(track)
        }
        // Menu order (user 2026-12-21 14:08 「排序顺序
        // 优先把地图放第三个」): 线路图 / 配线图 / 地图 /
        // 建设图 / 2026年12月线网图 / 建设地图.
        let geo = UIAction(title: L("map.type.geo"),
                           image: UIImage(named: "NavArrowIcon")?.withRenderingMode(.alwaysTemplate) ?? UIImage(systemName: "location.fill"),
                           state: type == "geo" ? .on : .off) { [weak self] _ in
            self?.pickMapType("geo")
        }
        actions.append(geo)
        // C82: no separate 建设图 entry — it became the
        // 线路图 entry above; 建设地图/12月线网图 unchanged.
        // 建设地图 (2026-12-12 Beijing; 48城 2026-12-20,
        // user): MapKit basemap, operating lines from the
        // bundled OSM track geometry, this city's
        // construction entries listed over it; lines draw
        // only where real coordinates exist (Beijing
        // 22号线), the rest are 坐标待核 list-only. Same
        // 建设图检索 switch gate for every city: off = no
        // entry at all.
        if planSearchOn && currentCity == "bj" && !Dec2026MapSwitch.active {
            let dec2026 = UIAction(title: L("map.type.dec2026"),
                                   image: UIImage(systemName: "calendar"),
                                   state: type == "dec2026" ? .on : .off) { [weak self] _ in
                self?.pickMapType("dec2026")
            }
            actions.append(dec2026)
        }
        if planSearchOn {
            let planmap = UIAction(title: L("map.type.planmap"),
                                   image: UIImage(named: "PlanGeoIcon")?.withRenderingMode(.alwaysTemplate) ?? UIImage(systemName: "map.fill"),
                                   state: type == "planmap" ? .on : .off) { [weak self] _ in
                self?.pickMapType("planmap")
            }
            actions.append(planmap)
        }
        return actions
    }

    // Download one city's line map via the web (which switches to
    // it when the download lands); the web's cityChanged post then
    // mirrors the switch natively, so no local sync is needed here.
    func downloadCityMap(_ city: String) {
        webView.evaluateJavaScript("window.metroApp && window.metroApp.downloadCityMap('\(city)')", completionHandler: nil)
    }

    /// Ask the web to render the map to PNG;
    /// the result returns on the mapFileExport message.
    func exportMapFile(city: String, type: String, filename: String) {
        let js = "window.metroApp && window.metroApp.exportMapFile && window.metroApp.exportMapFile('\(city)', '\(type)', \(jsStringLiteral(filename)))"
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    /// mapFileExport result: write the PNG to a temp file
    /// and present the system share sheet with the FILE
    /// URL (so 存储到文件 appears and the filename is
    /// kept; sharing a UIImage would offer Save Image to
    /// Photos instead, which the user ruled out).
    func handleMapFileExport(_ dict: [String: Any]) {
        // 下载按钮百分比: progress checkpoints from the web
        // (fetch bytes / rasterize / PNG encode) only move
        // the button label; the file payload follows.
        if let pct = (dict["progress"] as? NSNumber)?.intValue {
            settingsStore?.mapFileExportProgress(pct)
            return
        }
        if dict["error"] as? Bool == true {
            settingsStore?.mapFileExportFinished(failed: settingsActive)
            if !settingsActive { showToast(L("map.downloadFailed")) }
            return
        }
        guard let b64 = dict["pngBase64"] as? String,
              let data = Data(base64Encoded: b64, options: .ignoreUnknownCharacters),
              !data.isEmpty else {
            settingsStore?.mapFileExportFinished(failed: settingsActive)
            if !settingsActive { showToast(L("map.downloadFailed")) }
            return
        }
        let rawName = (dict["filename"] as? String) ?? "map.png"
        let safe = rawName.components(separatedBy: CharacterSet(charactersIn: "/\\:"))
            .joined(separator: "-")
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(safe.isEmpty ? "map.png" : safe)
        do {
            try data.write(to: url, options: .atomic)
        } catch {
            settingsStore?.mapFileExportFinished(failed: settingsActive)
            if !settingsActive { showToast(L("map.downloadFailed")) }
            return
        }
        settingsStore?.mapFileExportFinished(failed: false)
        var top: UIViewController = self
        while let presented = top.presentedViewController { top = presented }
        let avc = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        avc.setValue(url.lastPathComponent, forKey: "subject")
        if let pop = avc.popoverPresentationController {
            pop.sourceView = top.view
            pop.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.midY, width: 0, height: 0)
            pop.permittedArrowDirections = []
        }
        top.present(avc, animated: true)
    }

    // Native "download all line maps" control, positioned over the
    // web's #mapsDownloadSlot in the city sub-page (same frame
    // pattern as placeSwitch: dict + webOffset, hidden unless the
    // Settings tab is up and no splash/update page is showing).
    var mapsDownloadContainer: UIView?
    var mapsDownloadButton: UIButton?
    var mapsDownloadProgress: UIProgressView?
    var mapsDownloadLabel: UILabel?
    func placeMapsDownload(frame dict: [String: Any]) {
        let x = ((dict["x"] as? Double) ?? 0) + webOffset.x
        let y = ((dict["y"] as? Double) ?? 0) + webOffset.y
        let w = (dict["width"] as? Double) ?? 0
        let h = (dict["height"] as? Double) ?? 0
        // 26F129 D+: also hide once the slot has scrolled fully below
        // the screen — a stale frame must never render off-row.
        guard w > 0 && h > 0 && CGFloat(y) >= subHeaderBottomY && CGFloat(y) < view.bounds.height && currentTab == "more" && !splashShowing && !whatsNewShowing && !PrivacyGate.shared.isShowing else {
            mapsDownloadContainer?.isHidden = true
            return
        }
        if mapsDownloadContainer == nil {
            let c = UIView()
            c.backgroundColor = .clear
            let btn = UIButton(type: .system)
            btn.setTitle(L("map.downloadAll"), for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
            btn.backgroundColor = .systemBlue
            btn.setTitleColor(.white, for: .normal)
            btn.layer.cornerRadius = 10
            btn.addTarget(self, action: #selector(mapsDownloadTapped), for: .touchUpInside)
            let prog = UIProgressView(progressViewStyle: .default)
            prog.isHidden = true
            let lbl = UILabel()
            lbl.font = .systemFont(ofSize: 13)
            lbl.textColor = .secondaryLabel
            lbl.textAlignment = .center
            lbl.text = L("map.downloaded").replacingOccurrences(of: "{n}", with: "\(downloadedLineMapCount)")
            c.addSubview(btn); c.addSubview(prog); c.addSubview(lbl)
            btn.translatesAutoresizingMaskIntoConstraints = false
            prog.translatesAutoresizingMaskIntoConstraints = false
            lbl.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                btn.topAnchor.constraint(equalTo: c.topAnchor), btn.leadingAnchor.constraint(equalTo: c.leadingAnchor), btn.trailingAnchor.constraint(equalTo: c.trailingAnchor), btn.heightAnchor.constraint(equalToConstant: 44),
                prog.topAnchor.constraint(equalTo: btn.bottomAnchor, constant: 8), prog.leadingAnchor.constraint(equalTo: c.leadingAnchor), prog.trailingAnchor.constraint(equalTo: c.trailingAnchor),
                lbl.topAnchor.constraint(equalTo: prog.bottomAnchor, constant: 6), lbl.leadingAnchor.constraint(equalTo: c.leadingAnchor), lbl.trailingAnchor.constraint(equalTo: c.trailingAnchor), lbl.bottomAnchor.constraint(equalTo: c.bottomAnchor)
            ])
            view.addSubview(c)
            mapsDownloadContainer = c; mapsDownloadButton = btn; mapsDownloadProgress = prog; mapsDownloadLabel = lbl
        }
        let rect = CGRect(x: CGFloat(x), y: CGFloat(y), width: CGFloat(w), height: CGFloat(h))
        mapsDownloadContainer?.frame = rect
        mapsDownloadContainer?.isHidden = false
        // 26G135 (item 1): only churn the hierarchy when the
        // container is not already frontmost (this runs per
        // frame post during scroll/drag).
        if view.subviews.last !== mapsDownloadContainer { view.bringSubviewToFront(mapsDownloadContainer!) }
    }

    @objc func mapsDownloadTapped() {
        webView.evaluateJavaScript("window.metroApp && window.metroApp.downloadAllMaps()", completionHandler: nil)
    }

    func updateMapsDownloadUI(done: Int, total: Int, percent: Int? = nil, progress: String = "") {
        guard let prog = mapsDownloadProgress, let lbl = mapsDownloadLabel, let btn = mapsDownloadButton else { return }
        if total > 0 && done < total {
            prog.isHidden = false
            let pct = percent ?? (total > 0 ? done * 100 / total : 0)
            prog.progress = Float(pct) / 100
            lbl.text = L("map.downloadingCount").replacingOccurrences(of: "{done}", with: "\(done)").replacingOccurrences(of: "{total}", with: "\(total)") + " · \(pct)%" + (progress.isEmpty ? "" : " · " + progress)
            btn.setTitle(L("map.downloading") + " \(pct)%", for: .normal)
            btn.isEnabled = false
        } else {
            // Finished (done == total) or nothing to do (total == 0):
            // back to the idle state with the fresh count.
            prog.isHidden = true
            lbl.text = L("map.downloaded").replacingOccurrences(of: "{n}", with: "\(downloadedLineMapCount)")
            btn.setTitle(L("map.downloadAll"), for: .normal)
            btn.isEnabled = true
        }
    }

    // MARK: - Per-city native download buttons (26E127 fix 4)

    // One small Liquid Glass button per un-downloaded city row in the
    // city sub-page (web .more-city-dl-slot), placed over the slot rect
    // the web reports via "cityDownloadFrame" (same frame pattern as
    // placeMapsDownload: dict + webOffset, zero rect hides). Tapping a
    // button runs the same download-then-switch flow as tapping the row
    // (window.metroApp.onCityRowTap); the web keeps its text span as
    // the pure-browser fallback.
    var cityDownloadButtons: [String: UIButton] = [:]
    // 26F132: last reported state per city button, so the tap handler
    // knows whether the pill currently means 下载 or 删除.
    var cityButtonStates: [String: String] = [:]
    func makeCityDownloadButton(key: String) -> UIButton {
        let btn = UIButton(type: .system)
        btn.translatesAutoresizingMaskIntoConstraints = true
        btn.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        btn.accessibilityIdentifier = key
        // 26G135 (user 2026-11-27 "去掉按钮的玻璃效果"): solid
        // capsule — layered colour distinct from the card
        // (solidCardColor, theme-aware light/dark) — replacing
        // the 26E127 Liquid Glass. Foregrounds stay systemBlue
        // (download) / systemRed (delete), set per state in
        // placeCityDownloadButtons. Scope: these pills only;
        // the depart button, action row and map card/pill keep
        // their glass (separate helpers).
        if #available(iOS 26.0, *) {
            var cfg = UIButton.Configuration.filled()
            cfg.cornerStyle = .capsule
            cfg.baseBackgroundColor = solidCardColor()
            cfg.baseForegroundColor = .systemBlue
            cfg.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)
            cfg.title = L("map.download")
            btn.configuration = cfg
        } else {
            btn.tintColor = .systemBlue
            btn.backgroundColor = solidCardColor()
            btn.layer.masksToBounds = true
        }
        btn.setTitle(L("map.download"), for: .normal)
        btn.addTarget(self, action: #selector(cityDownloadTapped(_:)), for: .touchUpInside)
        btn.isHidden = true
        view.addSubview(btn)
        cityDownloadButtons[key] = btn
        return btn
    }

    // MARK: - Cellular path monitor (26E127 fix 7, 26F128 switch)

    // NWPathMonitor watches the network path so the web's cellularGate()
    // knows whether a download would use cellular data. The flag is
    // injected at document start (false = Wi-Fi, the safe default) and
    // re-asserted on every path change. 26F128: the once-per-session
    // prompt is gone — the web's Settings > General switch
    // (metro-allow-cellular, default on) is the control now.
    var networkMonitor: NWPathMonitor?
    // C75: last path verdict, so a process-death reload
    // re-injects the real cellular state instead of the old
    // hard-coded false (which silently opened the download
    // gate on cellular until the next path change).
    var lastKnownCellular = false
    func startNetworkMonitor() {
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            let cellular = path.usesInterfaceType(.cellular)
            DispatchQueue.main.async {
                self?.lastKnownCellular = cellular
                self?.webView?.evaluateJavaScript("window._metroIsCellular = \(cellular ? "true" : "false");", completionHandler: nil)
            }
        }
        monitor.start(queue: DispatchQueue(label: "metro.networkMonitor"))
        networkMonitor = monitor
    }

    // MARK: - Native depart-time button (26E127 fix 11, 26F128 round)

    // The web reports the .tr-time-slot rect + the current title +
    // the theme-correct walking-person icon (only when it changes).
    // 26F128 (user 2026-11-25 "改成圆形按钮 就保留图标"): the button
    // is a CIRCLE carrying only the walking-person glyph — no
    // title, no ▾ (the posted title becomes the accessibility
    // label). The web slot is square (40x40), so the circle is
    // the slot frame. Tap opens the same departure-time picker
    // as the web control (web showTimePicker → native timePicker).
    // 26F131 A1 (user 2026-11-26 "把这个按钮改成液态玻璃"): the
    // circle is now a Liquid Glass system button (iOS 26+
    // Configuration.glass, capsule corner = circle on the square
    // slot); below iOS 26 it keeps the 26F128 solid circle.
    var departButton: UIButton?
    var departButtonIcon: UIImage?
    var departButtonIconURL = ""
    var departButtonUsesGlass = false
    func departButtonConfig() -> UIButton.Configuration? {
        if #available(iOS 26.0, *) {
            var cfg = metroGlassButtonConfiguration()
            cfg.cornerStyle = .capsule
            cfg.image = departButtonIcon
            cfg.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0)
            return cfg
        }
        return nil
    }
    var railButton: UIButton? // 26H03 Item L: 中国铁路 button on the route detail
    var airportButton: UIButton? // 26H03 Item M: 航空公司 menu button on the route detail
    var cityAppButton: UIButton? // 26H06: city transit-app button on the route detail
    var cityAppIconSig: String = ""
    // 26H04: map-tab not-downloaded prompt （确认/取消 glass
    // buttons over the web slots) + loading spinner/label,
    // driven by the "mapStateFrame" bridge.
    var mapConfirmButton: UIButton?
    var mapCancelButton: UIButton?
    var mapSpinner: UIActivityIndicatorView?
    var mapLoadingLabel: UILabel?
    var airportMenuSig = "" // 26H03 Item M: skip UIMenu rebuild when items unchanged
    func placeDepartButton(frame dict: [String: Any]) {
        let x = ((dict["x"] as? Double) ?? 0) + webOffset.x
        let y = ((dict["y"] as? Double) ?? 0) + webOffset.y
        let w = (dict["width"] as? Double) ?? 0
        let h = (dict["height"] as? Double) ?? 0
        let title = (dict["title"] as? String) ?? ""
        // 26F130 (fold-in 1): decode the icon BEFORE the visibility
        // guard. The web posts the icon only once, and the first
        // post lands during the splash — the old guard dropped it
        // and the circle rendered blank forever.
        if let icon = dict["icon"] as? String, !icon.isEmpty, icon != departButtonIconURL {
            departButtonIconURL = icon
            departButtonIcon = decodeDepartIcon(icon)
        }
        // 26H08: the native Transfer page carries its own walk
        // button (home header + detail toolbar) — the web keeps
        // posting the slot rect (its routeDetailOpen never flips
        // in native mode), and without this guard the UIKit
        // circle resurrects over the native page, offset from
        // the SwiftUI one (the double-circle screenshot).
        guard w > 0 && h > 0 && currentTab == "transfer" && !transferActive && !splashShowing && !whatsNewShowing && !PrivacyGate.shared.isShowing else {
            departButton?.isHidden = true
            return
        }
        let btn = departButton ?? makeDepartButton()
        btn.accessibilityLabel = title
        if departButtonUsesGlass {
            // 26F131 A1: glass path — the glyph rides the
            // configuration; the material adapts to light/dark by
            // itself, so no backgroundColor / cornerRadius here.
            if btn.configuration?.image !== departButtonIcon {
                btn.configuration?.image = departButtonIcon
            }
        } else {
            btn.setImage(departButtonIcon, for: .normal)
            btn.backgroundColor = solidCardColor()
        }
        btn.frame = CGRect(x: CGFloat(x), y: CGFloat(y), width: CGFloat(w), height: CGFloat(h))
        if !departButtonUsesGlass {
            btn.layer.cornerRadius = min(btn.frame.width, btn.frame.height) / 2
        }
        btn.isHidden = false
        view.bringSubviewToFront(btn)
    }
    func makeDepartButton() -> UIButton {
        let btn: UIButton
        if let cfg = departButtonConfig() {
            departButtonUsesGlass = true
            btn = UIButton(configuration: cfg)
        } else {
            departButtonUsesGlass = false
            btn = UIButton(type: .custom)
            btn.clipsToBounds = true
            btn.backgroundColor = solidCardColor()
        }
        btn.translatesAutoresizingMaskIntoConstraints = true
        btn.accessibilityIdentifier = "departButton"
        btn.addTarget(self, action: #selector(departButtonTapped), for: .touchUpInside)
        btn.isHidden = true
        view.addSubview(btn)
        departButton = btn
        return btn
    }
    // 26H04: map-tab state overlay — the web posts one of
    // {mode:'prompt', confirm:{...}, cancel:{...}} (current
    // city's map deleted / not downloaded: native Liquid
    // Glass 是/否 buttons over the web slots under the
    // 「该线路图暂未下载，是否立即下载」 text),
    // {mode:'loading', x, y, label} (map downloading/loading:
    // native spinner + 加载中 label centred in the map area),
    // or {mode:'none'}. 否 hands back to the web
    // (dismissMapPrompt; the web owns the per-visit dismissal);
    // 是 downloads the current city's map in place through
    // the web's ensureMap path (downloadPromptMap;
    // cellular/Wi-Fi gates included) — 2026-12-04 user.
    func makeMapPromptButton(id: String, action: Selector) -> UIButton {
        let btn = UIButton(configuration: extButtonConfig())
        btn.translatesAutoresizingMaskIntoConstraints = true
        btn.accessibilityIdentifier = id
        btn.addTarget(self, action: action, for: .touchUpInside)
        btn.isHidden = true
        view.addSubview(btn)
        return btn
    }
    @objc func mapConfirmTapped() {
        // 是 (2026-12-04): download the current city's map in
        // place — the web owns the download (ensureMap,
        // cellular/Wi-Fi gates included) and fills the pane
        // when it lands; the loading overlay takes over from
        // here. Hide the prompt buttons at once so a second
        // tap can't double-fire.
        hideMapStateOverlay()
        webView.evaluateJavaScript("window.metroApp && window.metroApp.downloadPromptMap()", completionHandler: nil)
    }
    @objc func mapCancelTapped() {
        webView.evaluateJavaScript("window.metroApp && window.metroApp.dismissMapPrompt()", completionHandler: nil)
    }
    func hideMapStateOverlay() {
        mapConfirmButton?.isHidden = true
        mapCancelButton?.isHidden = true
        mapSpinner?.stopAnimating()
        mapSpinner?.isHidden = true
        mapLoadingLabel?.isHidden = true
    }
    func placeMapState(frame dict: [String: Any]) {
        guard currentTab == "map" && !splashShowing && !whatsNewShowing && !PrivacyGate.shared.isShowing else {
            hideMapStateOverlay()
            return
        }
        let mode = (dict["mode"] as? String) ?? "none"
        if mode == "prompt",
           let cf = dict["confirm"] as? [String: Any],
           let xf = dict["cancel"] as? [String: Any] {
            mapSpinner?.stopAnimating()
            mapSpinner?.isHidden = true
            mapLoadingLabel?.isHidden = true
            let confirm = mapConfirmButton ?? makeMapPromptButton(id: "mapConfirmButton", action: #selector(mapConfirmTapped))
            mapConfirmButton = confirm
            let cancel = mapCancelButton ?? makeMapPromptButton(id: "mapCancelButton", action: #selector(mapCancelTapped))
            mapCancelButton = cancel
            for (btn, f) in [(confirm, cf), (cancel, xf)] {
                if let t = f["title"] as? String, !t.isEmpty, btn.configuration?.title != t {
                    btn.configuration?.title = t
                }
                btn.frame = CGRect(x: CGFloat(((f["x"] as? Double) ?? 0) + webOffset.x),
                                   y: CGFloat(((f["y"] as? Double) ?? 0) + webOffset.y),
                                   width: CGFloat((f["width"] as? Double) ?? 0),
                                   height: CGFloat((f["height"] as? Double) ?? 0))
                if btn.isHidden { btn.isHidden = false; view.bringSubviewToFront(btn) }
            }
        } else if mode == "loading" {
            mapConfirmButton?.isHidden = true
            mapCancelButton?.isHidden = true
            let spinner = mapSpinner ?? {
                let s = UIActivityIndicatorView(style: .large)
                s.color = .label
                s.translatesAutoresizingMaskIntoConstraints = true
                s.isHidden = true
                view.addSubview(s)
                mapSpinner = s
                return s
            }()
            let cx = CGFloat(((dict["x"] as? Double) ?? 0) + webOffset.x)
            let cy = CGFloat(((dict["y"] as? Double) ?? 0) + webOffset.y)
            spinner.center = CGPoint(x: cx, y: cy)
            if spinner.isHidden { spinner.isHidden = false; view.bringSubviewToFront(spinner) }
            if !spinner.isAnimating { spinner.startAnimating() }
            let label = mapLoadingLabel ?? {
                let l = UILabel()
                l.font = .systemFont(ofSize: 13)
                l.textColor = .secondaryLabel
                l.textAlignment = .center
                l.translatesAutoresizingMaskIntoConstraints = true
                l.isHidden = true
                view.addSubview(l)
                mapLoadingLabel = l
                return l
            }()
            if let t = dict["label"] as? String, label.text != t { label.text = t }
            label.sizeToFit()
            label.center = CGPoint(x: cx, y: cy + 34)
            if label.isHidden { label.isHidden = false; view.bringSubviewToFront(label) }
        } else {
            hideMapStateOverlay()
        }
    }
    // 26H04 (user 2026-11-29 "改成Apple UI SDK27.2 液态玻璃效果"):
    // shared Liquid Glass config for the two route-detail
    // external buttons （中国铁路 + 航空公司） — the same SDK 27.2
    // treatment as the 26F131 depart circle / quick-action row
    // (Configuration.glass() capsule on iOS 26+, filled solid
    // capsule below; the .glass() call must sit inside the
    // #available check or it will not compile against the
    // iOS 16 target). Font/insets keep the 26H03 footprint
    // (13pt semibold, 4/10/4/10); only the rail slot grew wider
    // on the web side to fit the icon.
    func extButtonConfig() -> UIButton.Configuration {
        var cfg: UIButton.Configuration
        if #available(iOS 26.0, *) {
            cfg = metroGlassButtonConfiguration()
        } else {
            cfg = UIButton.Configuration.filled()
            cfg.baseBackgroundColor = solidCardColor()
        }
        cfg.baseForegroundColor = .label
        cfg.cornerStyle = .capsule
        cfg.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 10, bottom: 4, trailing: 10)
        cfg.imagePadding = 6
        cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var a = attrs
            a.font = .systemFont(ofSize: 13, weight: .semibold)
            return a
        }
        return cfg
    }
    // 26H03 Item L: 中国铁路 button — native system UIButton
    // over the #railBtnSlot box at the right end of the
    // route-detail badges row. Liquid Glass capsule
    // (extButtonConfig) with an SF Symbol left of the
    // title. Shown only when the web reports a non-zero frame
    // (destination is a railway station); tap hands back to
    // the web's openRailApp (scheme-first 12306 jump).
    func makeRailButton() -> UIButton {
        var cfg = extButtonConfig()
        // User-supplied 中国铁路 icon (2026-12-17, cut out
        // locally, web/chinarail-icon.b64 decoded by build.sh
        // to ChinaRailIcon.png), 18pt like the city-app icon;
        // code-drawn train as fallback.
        if let raw = UIImage(named: "ChinaRailIcon") {
            let sz = CGSize(width: 18, height: 18)
            let r = UIGraphicsImageRenderer(size: sz)
            cfg.image = r.image { _ in raw.draw(in: CGRect(origin: .zero, size: sz)) }.withRenderingMode(.alwaysOriginal)
        } else {
            cfg.image = TrainIconView.templateImage(size: 22)
        }
        let btn = UIButton(configuration: cfg)
        btn.translatesAutoresizingMaskIntoConstraints = true
        btn.accessibilityIdentifier = "railButton"
        btn.addTarget(self, action: #selector(railButtonTapped), for: .touchUpInside)
        btn.isHidden = true
        view.addSubview(btn)
        railButton = btn
        return btn
    }
    @objc func railButtonTapped() {
        webView.evaluateJavaScript("window.metroApp && window.metroApp.openRailApp()", completionHandler: nil)
    }
    func placeRailBtn(frame dict: [String: Any]) {
        let x = ((dict["x"] as? Double) ?? 0) + webOffset.x
        let y = ((dict["y"] as? Double) ?? 0) + webOffset.y
        let w = (dict["width"] as? Double) ?? 0
        let h = (dict["height"] as? Double) ?? 0
        guard w > 0 && h > 0 && currentTab == "transfer" && !splashShowing && !whatsNewShowing && !PrivacyGate.shared.isShowing else {
            railButton?.isHidden = true
            return
        }
        let btn = railButton ?? makeRailButton()
        // 26G142 cheap path: write the title only on change.
        if let t = dict["title"] as? String, !t.isEmpty, btn.configuration?.title != t {
            btn.configuration?.title = t
        }
        btn.frame = CGRect(x: CGFloat(x), y: CGFloat(y), width: CGFloat(w), height: CGFloat(h))
        if btn.isHidden { btn.isHidden = false; view.bringSubviewToFront(btn) }
    }
    // 26H03 Item M: 航空公司 button — native system UIButton
    // whose tap opens a UIMenu of airline apps. 26H04: same
    // Liquid Glass capsule as the 中国铁路 button
    // (extButtonConfig, no icon). The web sends the menu
    // entries with every frame post; the menu is rebuilt only
    // when the entry list changes (drag frames post often).
    // A menu tap hands the entry index back to the web's
    // openAirlineApp, which owns the App Store jump.
    func makeAirportButton() -> UIButton {
        let btn = UIButton(configuration: extButtonConfig())
        btn.translatesAutoresizingMaskIntoConstraints = true
        btn.accessibilityIdentifier = "airportButton"
        btn.showsMenuAsPrimaryAction = true
        btn.isHidden = true
        view.addSubview(btn)
        airportButton = btn
        return btn
    }
    func placeAirportBtn(frame dict: [String: Any]) {
        let x = ((dict["x"] as? Double) ?? 0) + webOffset.x
        let y = ((dict["y"] as? Double) ?? 0) + webOffset.y
        let w = (dict["width"] as? Double) ?? 0
        let h = (dict["height"] as? Double) ?? 0
        guard w > 0 && h > 0 && currentTab == "transfer" && !splashShowing && !whatsNewShowing && !PrivacyGate.shared.isShowing else {
            airportButton?.isHidden = true
            return
        }
        let btn = airportButton ?? makeAirportButton()
        if let t = dict["title"] as? String, !t.isEmpty, btn.configuration?.title != t {
            btn.configuration?.title = t
        }
        if let items = dict["items"] as? [[String: Any]], !items.isEmpty {
            let sig = items.compactMap { $0["name"] as? String }.joined(separator: "|")
            if sig != airportMenuSig {
                airportMenuSig = sig
                var actions: [UIAction] = []
                for (i, item) in items.enumerated() {
                    let name = (item["name"] as? String) ?? ""
                    if name.isEmpty { continue }
                    let idx = i
                    // SF Symbol only: airline entries keep their
                    // name text, no airline artwork in the bundle.
                    let img = UIImage(systemName: "airplane")
                    actions.append(UIAction(title: name, image: img) { [weak self] _ in
                        self?.webView.evaluateJavaScript("window.metroApp && window.metroApp.openAirlineApp(\(idx))", completionHandler: nil)
                    })
                }
                btn.menu = UIMenu(children: actions)
            }
        }
        btn.frame = CGRect(x: CGFloat(x), y: CGFloat(y), width: CGFloat(w), height: CGFloat(h))
        if btn.isHidden { btn.isHidden = false; view.bringSubviewToFront(btn) }
    }
    // 26H06: city transit-app button — same Liquid Glass
    // capsule as 中国铁路; icon = the city's transit app
    // icon (web sends its data URI; decoded once per change).
    func makeCityAppButton() -> UIButton {
        let btn = UIButton(configuration: extButtonConfig())
        btn.translatesAutoresizingMaskIntoConstraints = true
        btn.accessibilityIdentifier = "cityAppButton"
        btn.addTarget(self, action: #selector(cityAppButtonTapped), for: .touchUpInside)
        btn.isHidden = true
        view.addSubview(btn)
        cityAppButton = btn
        return btn
    }
    @objc func cityAppButtonTapped() {
        webView.evaluateJavaScript("window.metroApp && window.metroApp.openTransitApp()", completionHandler: nil)
    }
    func placeCityAppBtn(frame dict: [String: Any]) {
        let x = ((dict["x"] as? Double) ?? 0) + webOffset.x
        let y = ((dict["y"] as? Double) ?? 0) + webOffset.y
        let w = (dict["width"] as? Double) ?? 0
        let h = (dict["height"] as? Double) ?? 0
        guard w > 0 && h > 0 && currentTab == "transfer" && !splashShowing && !whatsNewShowing && !PrivacyGate.shared.isShowing else {
            cityAppButton?.isHidden = true
            return
        }
        let btn = cityAppButton ?? makeCityAppButton()
        if let t = dict["title"] as? String, !t.isEmpty, btn.configuration?.title != t {
            btn.configuration?.title = t
        }
        if let icon = dict["icon"] as? String, !icon.isEmpty, icon != cityAppIconSig {
            cityAppIconSig = icon
            var b64 = icon
            if let r = b64.range(of: "base64,") { b64 = String(b64[r.upperBound...]) }
            if let data = Data(base64Encoded: b64), let raw = UIImage(data: data) {
                let sz = CGSize(width: 18, height: 18)
                let r = UIGraphicsImageRenderer(size: sz)
                btn.configuration?.image = r.image { _ in raw.draw(in: CGRect(origin: .zero, size: sz)) }.withRenderingMode(.alwaysOriginal)
            }
        }
        btn.frame = CGRect(x: CGFloat(x), y: CGFloat(y), width: CGFloat(w), height: CGFloat(h))
        if btn.isHidden { btn.isHidden = false; view.bringSubviewToFront(btn) }
    }
    @objc func departButtonTapped() {
        // Same entry as the web control's tap: ask the web to open the departure-time picker (native SearchConditions sheet via the timePicker handler).
        webView?.evaluateJavaScript("window.metroApp && window.metroApp.showTimePicker()", completionHandler: nil)
    }
    // Crop an image to the bounding box of its non-transparent
    // pixels (alpha > 10). Returns nil when the image has no
    // CGImage or is fully transparent.
    func alphaCropped(_ img: UIImage) -> UIImage? {
        guard let cg = img.cgImage else { return nil }
        let w = cg.width, h = cg.height
        guard w > 0 && h > 0 else { return nil }
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var minX = w, minY = h, maxX = -1, maxY = -1
        for y in 0..<h {
            for x in 0..<w {
                if pixels[(y * w + x) * 4 + 3] > 10 {
                    if x < minX { minX = x }
                    if x > maxX { maxX = x }
                    if y < minY { minY = y }
                    if y > maxY { maxY = y }
                }
            }
        }
        guard maxX >= minX && maxY >= minY else { return nil }
        // CGImage coordinates are top-left origin here (the bitmap
        // was drawn unflipped), matching cropping(to:).
        let rect = CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
        guard let cropped = cg.cropping(to: rect) else { return nil }
        return UIImage(cgImage: cropped, scale: img.scale, orientation: img.imageOrientation)
    }
    func decodeDepartIcon(_ dataURL: String) -> UIImage? {
        // The web posts the themed walking-person template
        // (luminance→alpha: dark figure in light mode, light figure
        // in dark mode). Decode it as-is (alwaysOriginal — the web
        // already themed it to the app appearance, not the system
        // one) and scale it to the button height; fall back to nil
        // (title only) if the data URL is malformed.
        guard let comma = dataURL.firstIndex(of: ",") else { return nil }
        let b64 = String(dataURL[dataURL.index(after: comma)...])
        guard let data = Data(base64Encoded: b64, options: .ignoreUnknownCharacters),
              let img = UIImage(data: data) else { return nil }
        // 26F130 (fold-in 1): crop to the glyph's alpha bounding box
        // first. The source canvas is 64x64 with the figure only
        // ~20x32 in the middle, so scaling the whole canvas to 24pt
        // left a ~7.5pt glyph that read as a blank grey circle.
        let glyph = alphaCropped(img) ?? img
        let targetH: CGFloat = 24 // ~60% of the 40pt circle's diameter.
        let scale = targetH / max(glyph.size.height, 1)
        let target = CGSize(width: max(glyph.size.width * scale, 1), height: targetH)
        let scaled = UIGraphicsImageRenderer(size: target).image { _ in
            glyph.draw(in: CGRect(origin: .zero, size: target))
        }
        return scaled.withRenderingMode(.alwaysOriginal)
    }
    @objc func cityDownloadTapped(_ sender: UIButton) {
        guard let key = sender.accessibilityIdentifier, !key.isEmpty else { return }
        // 26F132: the same pill deletes the cached line map when the
        // web reports state "delete" (city already downloaded).
        if (cityButtonStates[key] ?? "").hasPrefix("delete") {
            webView.evaluateJavaScript("window.metroApp && window.metroApp.deleteCityMap('\(key)')", completionHandler: nil)
        } else {
            webView.evaluateJavaScript("window.metroApp && window.metroApp.onCityRowTap('\(key)')", completionHandler: nil)
        }
    }
    func placeCityDownloadButtons(frames: [[String: Any]]) {
        let keys = Set(frames.compactMap { $0["key"] as? String })
        for (k, b) in cityDownloadButtons where !keys.contains(k) { b.isHidden = true }
        guard currentTab == "more" && !splashShowing && !whatsNewShowing && !PrivacyGate.shared.isShowing else {
            for b in cityDownloadButtons.values { b.isHidden = true }
            return
        }
        for f in frames {
            guard let key = f["key"] as? String else { continue }
            let x = ((f["x"] as? Double) ?? 0) + webOffset.x
            let y = ((f["y"] as? Double) ?? 0) + webOffset.y
            let w = (f["width"] as? Double) ?? 0
            let h = (f["height"] as? Double) ?? 0
            let state = (f["state"] as? String) ?? "download"
            let progressText = (f["progress"] as? String) ?? "" 
            let btn = cityDownloadButtons[key] ?? makeCityDownloadButton(key: key)
            // 26G135 (item 1, drag remnant): this runs on EVERY
            // frame post — during a swipe-back drag that is once
            // per display frame. Writing configuration.title /
            // baseForegroundColor forces a button relayout, and
            // bringSubviewToFront churns the hierarchy; done for
            // every pill on every post, the native buttons
            // trailed the compositor-driven page and step-jumped
            // (the "残留" ghost at the pre-drag position). Now:
            // title/enabled/foreground are written only when the
            // pill's state actually changed, the solid background
            // only when the theme colour differs, and the pill is
            // brought to front only when it is not already there.
            // The frame itself (the cheap part) is still applied
            // on every post, so scroll-sync and drag-follow are
            // unchanged.
            if cityButtonStates[key] != state + "|" + progressText {
                cityButtonStates[key] = state + "|" + progressText
                let title: String
                switch state {
                case "loading":
                    title = L("map.downloadingShort") + (progressText.isEmpty ? "" : " " + progressText)
                    btn.isEnabled = false
                case "error":
                    title = L("map.retry")
                    btn.isEnabled = true
                case "delete":
                    // 26F132: downloaded city — the pill deletes
                    // the cached line map (destructive red on
                    // the same capsule).
                    title = L("map.delete")
                    btn.isEnabled = true
                default:
                    title = L("map.download")
                    btn.isEnabled = true
                }
                if #available(iOS 26.0, *) {
                    btn.configuration?.baseForegroundColor = (state == "delete") ? .systemRed : .systemBlue
                }
                btn.tintColor = (state == "delete") ? .systemRed : .systemBlue
                btn.configuration?.title = title
                btn.setTitle(title, for: .normal)
            }
            // 26G135 (item 3): the solid background follows the
            // theme — refresh only on an actual colour change
            // (solidCardColor is resolved per appearance).
            let bg = solidCardColor()
            if #available(iOS 26.0, *) {
                if btn.configuration?.baseBackgroundColor != bg {
                    btn.configuration?.baseBackgroundColor = bg
                }
            } else if btn.backgroundColor != bg {
                btn.backgroundColor = bg
            }
            // 26F129 D+: hide below-screen slots too (stale-frame safety).
            if w > 0 && h > 0 && CGFloat(y) >= subHeaderBottomY && CGFloat(y) < view.bounds.height {
                btn.frame = CGRect(x: CGFloat(x), y: CGFloat(y), width: CGFloat(w), height: CGFloat(h))
                if #unavailable(iOS 26.0) {
                    btn.layer.cornerRadius = CGFloat(h) / 2
                }
                btn.isHidden = false
                if view.subviews.last !== btn { view.bringSubviewToFront(btn) }
            } else {
                btn.isHidden = true
            }
        }
    }

    // Shared city-UI refresh (build 37): back-button
    // color, pills and transfer controls for the current city. Used
    // by pickCity() (native-initiated) and the cityChanged handler
    // (web-initiated, incl. the startup restore). (The tab-bar tint
    // is NOT refreshed here any more: 26E112 pins it to system blue,
    // independent of the city.)
    func refreshCityUI() {
        // (The back button no longer takes city-accent colours:
        // since 26A17 it is a native glass circle with the
        // adaptive label tint.)
        updateCityPill()
        updateSearchPill()
        updateMapExitButton() // 26G136: keep the exit button's tint on the city accent
        updateTripCancelButton() // 26A18: same for the cancel-trip button
        updateSideBarSelection()
        clearTransferFields()
        updateTransferTint()
        // 26E110 ghost fix: do NOT refresh the action pills here —
        // the cached transit label is still the OLD city's at this
        // point, so refreshing painted a stale configuration first
        // and the real one a beat later (see refreshActionButtons).
        // Hide the pills instead; the next transferFrame post from
        // the web carries the new city's settled label + icons and
        // placeTransfer refreshes the contents and unhides them in
        // the same pass. Briefly hidden beats doubled.
        hideActionButtons()
    }

    func pickCity(_ city: String) {
        // Always sync the web, even when native already thinks it is on
        // this city (build 74 fix for "切到沈阳还是北京图"): native and
        // web can drift — e.g. a switch tapped before the web finished
        // loading is skipped by the `window.metroApp &&` guard while
        // native still saves the city — and the old early return then
        // made the stuck state unfixable by re-tapping the same city.
        // The web's own guard no-ops when it is already on that city.
        let changed = city != currentCity
        currentCity = city
        UserDefaults.standard.set(city, forKey: "metro-city")
        if changed { refreshCityUI() }
        webView.evaluateJavaScript("window.metroApp && window.metroApp.switchCity('\(city)')", completionHandler: nil)
        // Native Transfer page follows the city (web switchCity
        // state reset + engine reload). Always call it, not only
        // on `changed` (user 2026-12-07 "在这里切换城市不成功"):
        // currentCity can already equal the tapped city while the
        // transfer store still shows the old one (a web-initiated
        // switch updated currentCity via cityChanged without
        // touching the store), and gating on `changed` then made
        // the picker tap a no-op. cityDidChange itself no-ops
        // when the store is already on that city.
        transferStore?.cityDidChange(city)
    }

    @objc func openStationSearch() {
        webView.evaluateJavaScript("window.metroApp && window.metroApp.openStations()", completionHandler: nil)
    }

    // Top-right pill location arrow: find nearby stations from the
    // user's current location (same as the Settings nearby feature).
    @objc func resetMapZoom() {
        if mapGeoMode && realMapActive {
            realMapStore?.requestFitCity()
            return
        }
        webView.evaluateJavaScript("if (window.resetView) { window.resetView(); }", completionHandler: nil)
    }

    /// Geo-mode locate pending: centre the real map on the fix
    /// instead of the web nearby-stations list.
    var geoLocatePending = false

    @objc func centerOnMyLocation() {
        if mapGeoMode && realMapActive {
            geoLocatePending = true
        }
        requestNearbyLocation()
    }

    // MARK: - Native Liquid Glass route-sort tabs

    // The four route-sort tabs (推荐/耗时最短/站数最少/节省票价) are a
    // native UISegmentedControl, which renders with Apple's Liquid Glass
    // on iOS 26+. The web page hides its own tab row in the native app
    // (visibility:hidden, space kept) and reports the row's frame, so
    // this control sits exactly where the web tabs were. Position is
    // frame-based (not Auto Layout) because the web panel moves it.
    func setupSortTabs() {
        sortTabs = UISegmentedControl(items: [L("tr.tab.rec"), L("tr.tab.early"), L("tr.tab.fewest"), L("tr.tab.cheap")])
        sortTabs.selectedSegmentIndex = 0
        sortTabs.translatesAutoresizingMaskIntoConstraints = true
        sortTabs.isHidden = true
        // 26F128: solid segmented colours (user "取消玻璃效果") —
        // classic track/pill pair instead of the glass rendering.
        sortTabs.backgroundColor = solidTrackColor()
        sortTabs.selectedSegmentTintColor = solidPillColor()
        sortTabs.clipsToBounds = true
        sortTabs.addTarget(self, action: #selector(sortTabChanged(_:)), for: .valueChanged)
        let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 15, weight: .semibold)]
        sortTabs.setTitleTextAttributes(attrs, for: .normal)
        sortTabs.setTitleTextAttributes(attrs, for: .selected)
        view.addSubview(sortTabs)
    }

    @objc func sortTabChanged(_ sender: UISegmentedControl) {
        let idx = sender.selectedSegmentIndex
        guard idx >= 0 && idx < sortTabKeys.count else { return }
        let key = sortTabKeys[idx]
        webView.evaluateJavaScript("window.metroApp && window.metroApp.setRouteTab('\(key)')", completionHandler: nil)
    }

    // Place the native sort tabs over the web tab row's reported frame.
    // The web rect is in CSS pixels; the full-screen web view maps them
    // 1:1 to points. A zero-size rect (no routes, or the transfer panel
    // is hidden) hides the control.
    func placeSortTabs(frame dict: [String: Any]) {
        // Native Apple UI sort tabs (user 2026-11-15: "这个要Apple UI
        // SDK27.2"): the UISegmentedControl (Liquid Glass on iOS 26+)
        // overlays the web tab row's frame; the web hides its own row
        // in the native app. A zero-size rect (no routes, or the panel
        // is hidden) hides the control.
        let x = (dict["x"] as? Double) ?? 0
        let y = (dict["y"] as? Double) ?? 0
        let w = (dict["width"] as? Double) ?? 0
        let h = (dict["height"] as? Double) ?? 0
        let tab = dict["tab"] as? String ?? ""
        // 26E126: the route-detail page covers the transfer panel —
        // its native chrome must hide while the detail is open, or
        // it floats over the detail page (user screenshot, 26E125:
        // the search card covered the detail). The web re-posts
        // detailOpen with every frame report, so the state
        // re-asserts itself after tab switches.
        setRouteDetailOpenNative(dict["detailOpen"] as? Bool == true) // 26F131 E: also drives the tab bar.
        if dict["detailOpen"] as? Bool == true {
            sortTabs.isHidden = true
            return
        }
        if w > 0 && h > 0 && currentTab == "transfer" {
            sortTabs.frame = CGRect(x: x + webOffset.x, y: y + webOffset.y, width: w, height: h)
            sortTabs.layer.cornerRadius = CGFloat(h) / 2 // 26F128: round the solid track to the control's capsule.
            sortTabs.isHidden = false
            if let idx = sortTabKeys.firstIndex(of: tab) {
                sortTabs.selectedSegmentIndex = idx
            }
        } else {
            sortTabs.isHidden = true
        }
    }

    // MARK: - Native Apple UI dark-mode picker (build 44, 3 glass buttons since build 52)

    // The 深色模式 picker (跟随系统/浅色/深色) is 3 separate native
    // Liquid Glass buttons (user 2026-11-15 "改成3个液态玻璃按钮
    // 不要滑动效果了") — NOT a UISegmentedControl, so there is no
    // sliding selection pill; each button is independent and the
    // selected one shows a static accent tint. They overlay the
    // settings panel's .more-theme-seg row (same pattern as sortTabs);
    // the web hides its own row in the native app and reports the frame.
    // Glass button config for the theme picker: Liquid Glass on iOS 26+,
    // a filled capsule below (same pattern as the top pills). The
    // .glass() call must sit inside the #available check — calling it
    // unconditionally does not compile against the iOS 16 target
    // (that is what failed build 52).
    func themeButtonConfig() -> UIButton.Configuration {
        var cfg: UIButton.Configuration
        if #available(iOS 26.0, *) {
            cfg = metroGlassButtonConfiguration()
        } else {
            cfg = UIButton.Configuration.filled()
        }
        cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var a = attrs
            a.font = UIFont.systemFont(ofSize: 14, weight: .semibold)
            return a
        }
        return cfg
    }

    func setupThemeButtons() {
        let titles = [L("more.theme.system"), L("more.theme.light"), L("more.theme.dark")]
        for (i, title) in titles.enumerated() {
            let btn = UIButton(type: .system)
            var cfg = themeButtonConfig()
            cfg.title = title
            btn.configuration = cfg
            btn.tag = i
            btn.translatesAutoresizingMaskIntoConstraints = true
            btn.isHidden = true
            btn.addTarget(self, action: #selector(themeButtonTapped(_:)), for: .touchUpInside)
            view.addSubview(btn)
            themeButtons.append(btn)
        }
        updateThemeButtons(selected: 0)
    }

    @objc func themeButtonTapped(_ sender: UIButton) {
        let idx = sender.tag
        guard idx >= 0 && idx < themeSegKeys.count else { return }
        let key = themeSegKeys[idx]
        webView.evaluateJavaScript("window.metroApp && window.metroApp.setTheme('\(key)')", completionHandler: nil)
        updateThemeButtons(selected: idx)
    }

    // Static highlight for the selected glass button (no sliding):
    // selected = accent-tinted glass with an accent title; unselected =
    // plain glass with the default label colour.
    func updateThemeButtons(selected idx: Int) {
        for (i, btn) in themeButtons.enumerated() {
            var cfg = btn.configuration ?? themeButtonConfig()
            if i == idx {
                cfg.baseForegroundColor = accentColor()
                // 系统原生一层：选中不再往玻璃上叠 accent 底色。
                cfg.baseBackgroundColor = nil
            } else {
                cfg.baseForegroundColor = .label
                cfg.baseBackgroundColor = nil
            }
            btn.configuration = cfg
        }
    }

    // Place the 3 native glass buttons over the web row's reported
    // frame (each 1/3 of the width, 8pt gaps). A zero-size rect
    // (settings panel not shown) hides them.
    func placeThemeButtons(frame dict: [String: Any]) {
        let x = ((dict["x"] as? Double) ?? 0) + webOffset.x
        let y = ((dict["y"] as? Double) ?? 0) + webOffset.y
        let w = (dict["width"] as? Double) ?? 0
        let h = (dict["height"] as? Double) ?? 0
        let theme = dict["theme"] as? String ?? ""
        if w > 0 && h > 0 && currentTab == "more" {
            let gap: CGFloat = 8
            let bw = (CGFloat(w) - gap * 2) / 3
            for (i, btn) in themeButtons.enumerated() {
                btn.frame = CGRect(x: CGFloat(x) + CGFloat(i) * (bw + gap), y: CGFloat(y), width: bw, height: CGFloat(h))
                btn.isHidden = false
            }
            if let idx = themeSegKeys.firstIndex(of: theme) {
                updateThemeButtons(selected: idx)
            }
        } else {
            for btn in themeButtons { btn.isHidden = true }
        }
    }

    // MARK: - Native UISwitch for the Siri page (26C101)

    // The 附近车站智能显示 toggle is a real UISwitch (user: "把这个
    // 改成 Apple UI SDK 27.2"), overlaid on the web Siri page's slot
    // element — same frame-report pattern as the theme buttons. The
    // web keeps the state (Vue + localStorage 'metro-nearby-smart');
    // the switch only renders it and reports user toggles back
    // through window.__setNearbySmart.
    func setupNearbySmartSwitch() {
        let sw = NoScrollSwitch()
        sw.scrollViewToFreeze = webView?.scrollView
        nearbySmartSwitch = sw
        nearbySmartSwitch.onTintColor = .systemGreen
        nearbySmartSwitch.translatesAutoresizingMaskIntoConstraints = true
        nearbySmartSwitch.isHidden = true
        nearbySmartSwitch.addTarget(self, action: #selector(nearbySmartSwitchChanged(_:)), for: .valueChanged)
        view.addSubview(nearbySmartSwitch)
    }

    @objc func nearbySmartSwitchChanged(_ sender: UISwitch) {
        // Programmatic syncs are guarded out: only a genuine user
        // toggle reaches the web.
        guard !nearbySmartApplying else { return }
        webView.evaluateJavaScript("window.__setNearbySmart && window.__setNearbySmart(\(sender.isOn))", completionHandler: nil)
    }

    func hideNearbySmartSwitch() {
        nearbySmartSwitch?.isHidden = true
        webView?.scrollView.isScrollEnabled = true // 26F128 B: never leave the page frozen if the switch hid mid-touch.
    }

    // 26F129 C: the 通用 sub-page's 允许使用蜂窝数据下载 switch
    // gets the same native NoScrollSwitch overlay as 智能显示
    // (web keeps the state in localStorage 'metro-allow-cellular'
    // and reports toggles back through window.__setAllowCellular).
    // MARK: - Native search fields (26F130 fold-in 8)

    // The 搜索 / 时刻表 search boxes are real UISearchTextFields
    // (SDK 27.2 system appearance, no glass) overlaid on the web
    // .sp-search pills — same frame-report pattern as the switches.
    // The web pill keeps only its layout box; the 取消 button stays
    // web. Every edit goes back through window.__nativeSearchText
    // so the existing web filtering runs unchanged.
    func setupSearchFields() {
        stationsSearchField = makeSearchField()
        timetableSearchField = makeSearchField()
        trainsSearchField = makeSearchField()
        suggestSearchField = makeSearchField()
        reservedSearchField = makeSearchField()
        for f in [stationsSearchField, timetableSearchField, trainsSearchField,
                  suggestSearchField, reservedSearchField] {
            guard let f = f else { continue }
            let glass = GlassBackgroundView(interactive: true, followsSlider: false)
            glass.isUserInteractionEnabled = false
            glass.isHidden = true
            glass.translatesAutoresizingMaskIntoConstraints = true
            // No hairline, no shadow: system search fields
            // have neither (2026-12-13 真机「没改」— the
            // white backing + outline read as unchanged).
            searchFieldGlass[f] = glass
            view.addSubview(glass)
            view.addSubview(f)
        }
        refreshSearchFieldGlassChrome()
    }

    // In-app notice (user 2026-12-19): centred single-layer
    // liquid-glass card, not a top capsule. iOS 26 glass
    // .regular, one layer, no backing/border/shadow.
    func showToast(_ text: String) {
        let card: UIVisualEffectView
        let label: UILabel
        if let existing = toastPill, let existingLabel = toastLabel {
            card = existing; label = existingLabel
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
            toastPill = card; toastLabel = label
        }
        label.text = text
        let maxW = min(view.bounds.width - 64, 340)
        let fit = label.sizeThatFits(CGSize(width: maxW - 40, height: .greatestFiniteMagnitude))
        let w = min(maxW, fit.width + 40)
        let h = fit.height + 32
        card.frame = CGRect(x: (view.bounds.width - w) / 2, y: (view.bounds.height - h) / 2, width: w, height: h)
        label.frame = CGRect(x: 20, y: 16, width: w - 40, height: fit.height)
        card.alpha = 0; card.isHidden = false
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
        // C82 screenshot bug: a full-width search field sat
        // over the status bar on the native transfer page.
        // These overlay fields belong to WEB panels; native
        // tab switches skip the web setTab, so the web's
        // show* flags go stale and it keeps posting live
        // frames for a panel that is no longer on screen.
        // Gate every id on the native tab state: the field
        // shows only while its own web panel is the visible
        // page and no native page owns that surface.
        let panelVisible: Bool
        switch id {
        case "stations":
            panelVisible = currentTab == "stations"
                && !stationsSearchActive
        case "timetable":
            panelVisible = currentTab == "more"
                && !timetableActive && !settingsActive
        case "trains", "reserved":
            panelVisible = currentTab == "more"
                && !settingsActive
        case "transferSuggest":
            panelVisible = currentTab == "transfer"
                && !transferActive
        default:
            panelVisible = false
        }
        if !panelVisible {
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
        // Never over the status bar (C82): a frame starting
        // inside the top safe area is a stale web layout.
        if w > 0 && h > 0 && CGFloat(y) >= view.safeAreaInsets.top - 2
            && !splashShowing && !whatsNewShowing && !PrivacyGate.shared.isShowing {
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
            // Plate-only alpha from the 地图站卡透明度
            // slider (content host above stays opaque).
            glass.alpha = 1 // C64 plain native glass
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
    /// Plate alpha for the line-map station card, same
    /// reading as the geographic-map card (item 33):
    /// the 地图站卡透明度 slider (default 60%) moves
    /// only the glass plate, 0.40…0.90 (capped below
    /// solid so the glass stays visible); card content
    /// above it never fades.
    func mapCardGlassPlateAlpha() -> CGFloat {
        GlassSettings.mapStationCardPlateAlpha
    }

    /// Re-apply the line-map station card's glass +
    /// plate alpha (slider moves, glass on/off, theme
    /// refresh). Glass off = solid white card at full
    /// alpha, never a translucent plate.
    func refreshMapCardGlass() {
        guard let glass = mapCardGlassView else { return }
        if #available(iOS 26.0, *), GlassSettings.enabled {
            glass.effect = mapCardGlassEffect()
            glass.backgroundColor = nil
            glass.alpha = 1 // C64 plain native glass
        } else if #available(iOS 26.0, *) {
            glass.effect = nil
            glass.backgroundColor = metroWhiteCardColor
            glass.alpha = 1
        }
    }

    func mapCardGlassEffect() -> UIVisualEffect {
        if #available(iOS 26.0, *), GlassSettings.enabled {
            // 2026-12-22 天坛东门截图「这对劲吗」: the
            // 26C38 enhanced-transparency ruling (.clear
            // glass + 0.15/0.10 tint) is overturned —
            // the card was near-fully transparent with
            // the line map showing through the text.
            // Same口径 as the geographic-map station
            // card (item 33): ONE .regular native glass
            // layer, fixed neutral readability tint
            // (white 0.42 / black 0.32 — the earlier
            // 0.78 white tint washed the light card
            // out to solid white, user 2026-12-22
            // 「卡片玻璃怎么又没了？」), plate alpha
            // from the 地图站卡透明度 slider. Tint
            // fixed; the slider moves transparency only.
            // C64: plain native glass, no tint.
            return UIGlassEffect(style: .regular)
        }
        return UIBlurEffect(style: .systemThickMaterial)
    }

    func mapLabelGlassEffect() -> UIVisualEffect {
        // C75: snapshot-inactive never returns tinted
        // glass (its colour washes out of the app-switcher
        // preview) — thick material here, and the
        // registered chip itself is solidified by
        // applyGlassSettings / placeMapLabel. Same
        // fallback as metroLabelGlassEffect.
        if #available(iOS 26.0, *), GlassSettings.enabled,
           !GlassSnapshotState.isInactive {
            // B97: single-layer system glass, light tint only —
            // the old 0.55 black tint read as a solid black plate.
            // C44: tint fixed at the shipped 0.22/0.30;
            // the 地图标识透明度 slider changes only the
            // chip's overall alpha (placeMapLabel), never
            // the tint strength.
            let darkA: CGFloat = 0.22
            let lightA: CGFloat = 0.30
            let glass = UIGlassEffect(style: .regular)
            glass.tintColor = UIColor {
                $0.userInterfaceStyle == .dark
                    ? UIColor(white: 0, alpha: darkA)
                    : UIColor(white: 1, alpha: lightA)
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
        // C75: a frame landing while snapshot-inactive
        // (resign transition, or a chip first created
        // then) keeps the solid fallback + full alpha;
        // the restore notification re-applies the glass.
        if GlassSnapshotState.isInactive {
            glass.effect = nil
            glass.backgroundColor = metroWhiteCardColor
        }
        // 地图标识透明度: slider value up = more opaque
        // (0% most transparent); tint fixed, only the
        // chip alpha moves. C75 floor raised to match
        // the map badges (realMapBadgePlateAlpha):
        // 0.85 at 0% … 1.0 at 100%.
        glass.alpha = GlassSnapshotState.isInactive
            ? 1
            : 0.85 + 0.15 * GlassSettings.badgeMapTransparency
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
        // C75: snapshot-inactive returns opaque thick
        // material, never tinted glass — the neutral
        // tint washes out of the app-switcher preview.
        // Registered general/query views are solidified
        // outright by applyGlassSettings; this covers
        // any unregistered caller. Restore re-applies
        // through .glassSnapshotInactiveChanged.
        if GlassSnapshotState.isInactive {
            return UIBlurEffect(style: .systemThickMaterial)
        }
        // 2026-12-20 user re-added the sliders: tint the
        // single system glass layer itself (no backing
        // overlay). opacity 0 = untinted native glass.
        if #available(iOS 26.0, *), GlassSettings.enabled {
            let glass = UIGlassEffect(
                style: clear ? .clear : .regular)
            let a = GlassSettings.maxTintAlpha
                * CGFloat(min(max(opacity, 0), 1))
            if a > 0.001 {
                glass.tintColor = GlassSettings.tintBase
                    .withAlphaComponent(a)
            }
            return glass
        }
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
        // C75: snapshot-inactive takes the same solid
        // fallback for the tinted general/query surfaces
        // (neutral tint washes out of the app-switcher
        // preview); the restore notification re-runs this
        // with isInactive false, re-applying the glass so
        // the solid state never sticks. The station card
        // is untinted plain glass (C64, no colour to
        // lose) and stays owned by refreshMapCardGlass.
        let snapshotInactive = GlassSnapshotState.isInactive
        for v in generalGlassViews {
            if v === mapCardGlassView { continue }
            if GlassSettings.generalGlassOn && !snapshotInactive {
                v.backgroundColor = nil
            } else {
                v.effect = nil
                v.backgroundColor = metroWhiteCardColor
            }
        }
        for v in queryGlassViews {
            if GlassSettings.queryGlassOn && !snapshotInactive {
                v.backgroundColor = nil
            } else {
                v.effect = nil
                v.backgroundColor = metroWhiteCardColor
            }
        }
        if GlassSettings.generalGlassOn && !snapshotInactive {
            for v in generalGlassViews {
                // Selected-station label keeps its more-solid
                // tinted glass (mapLabelGlassEffect), not plain.
                v.effect = v === mapLabelGlass
                    ? mapLabelGlassEffect()
                    : v === mapCardGlassView
                        ? mapCardGlassEffect()
                        : tintedGlassEffect(clear: false, opacity: glassGeneral)
            }
        }
        if GlassSettings.queryGlassOn && !snapshotInactive {
            for v in queryGlassViews { v.effect = tintedGlassEffect(clear: true, opacity: glassQuery) }
        }
        // C75: station-label chip alpha — full while
        // snapshot-inactive (solid fallback above), the
        // 地图标识透明度 plate alpha (0.85 + 0.15 * value,
        // matching placeMapLabel) once restored. Synced
        // here because the web reports no label frames
        // while inactive to re-place it.
        if let label = mapLabelGlass {
            label.alpha = snapshotInactive
                ? 1
                : 0.85 + 0.15 * GlassSettings.badgeMapTransparency
        }
        // Line-map station card: plate alpha follows the
        // 地图站卡透明度 slider (and resets to solid
        // when glass is off) — the loops above set its
        // effect/background but not its alpha.
        refreshMapCardGlass()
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

    /// C75: snapshot-inactive flipped — swap the tinted
    /// general/query glass + station-label chip to the
    /// solid fallback before the app-switcher capture,
    /// and re-apply the glass on return (the restore
    /// post is already deferred past activation by
    /// GlassSnapshotState, so this never re-enters
    /// layout inside the activation notification).
    @objc private func glassSnapshotInactiveDidChange() {
        guard isViewLoaded else { return }
        applyGlassSettings()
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
        // C71: updateSearchPill owns the tools capsule's
        // glass (single-layer UIGlassEffect when enabled,
        // solid white when off) — do not downgrade it to
        // metroGlassEffect()'s material here afterwards.
        if mapToolsPill != nil { updateSearchPill() }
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
        // C75: created while snapshot-inactive = solid
        // from the first frame; restore re-applies glass
        // to every registered view (applyGlassSettings).
        if GlassSnapshotState.isInactive {
            v.effect = nil
            v.backgroundColor = metroWhiteCardColor
        }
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
        // C75: created while snapshot-inactive = solid
        // from the first frame; restore re-applies glass
        // to every registered view (applyGlassSettings).
        if GlassSnapshotState.isInactive {
            v.effect = nil
            v.backgroundColor = metroWhiteCardColor
        }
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

    // Decode an icon the web posted and render it at the web
    // row's icon size: 22x22pt with the 5pt corner radius of
    // .tr-action-btn img. A straight resize of the same artwork
    // (never redrawn). Since 26C81 the web icons are external
    // files, so the posted string is normally an "img/<hash>.png"
    // path relative to the bundled web/ folder; the older
    // "data:image/png;base64,..." form is still accepted. An
    // empty or invalid string — cities whose icon the web itself
    // renders label-only — yields nil, so the pill shows just
    // its title, like the web row.
    func decodeActionIcon(_ dataURL: String) -> UIImage? {
        let src: UIImage?
        if dataURL.hasPrefix("img/"), !dataURL.contains("..") {
            let name = String(dataURL.dropFirst(4))
            src = Bundle.main.url(forResource: name, withExtension: nil,
                                  subdirectory: "web/img")
                .flatMap { UIImage(contentsOfFile: $0.path) }
        } else if let comma = dataURL.firstIndex(of: ",") {
            let b64 = String(dataURL[dataURL.index(after: comma)...])
            src = Data(base64Encoded: b64).flatMap { UIImage(data: $0) }
        } else {
            src = nil
        }
        guard let src else { return nil }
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
            // C72 (user 2026-12-24 配线图截图）: native
            // Liquid Glass like the city pill / tools
            // capsule beside it. metroGlassButtonConfiguration
            // now follows ONLY the total Liquid Glass
            // switch, so the 标识比例/标识玻璃 switches
            // can no longer leave this X solid white
            // while its neighbours stay glass.
            var config = metroGlassButtonConfiguration()
            config.image = img
            config.baseForegroundColor = accentColor()
            config.cornerStyle = .capsule
            btn.configuration = config
        } else {
            btn.setImage(img, for: .normal)
            btn.tintColor = accentColor()
            btn.backgroundColor = solidCardColor()
            btn.applyAppleCorner(radius: 18)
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
            btn.applyAppleCorner(radius: 18)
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
        // Pink Line-22 posters replace every geometry
        // variant inside the pink window only (user
        // 2026-12-26: 粉色明天00:00自动去掉，启动图日期
        // 门控自动恢复蓝，不用新编). The blue poster
        // pairs ship again alongside the pink pair
        // (build.sh), picked by geometry outside the
        // window exactly as before C82.
        let pink = Dec26PinkTheme.active
        let blueBase = duoInner && portrait
            ? "SplashDuoInnerPortrait"
            : duoOuter ? "SplashDuoOuter"
            : pad && portrait ? "SplashIPadPortrait"
            : pad || duoInner ? "SplashIPad"
            : "SplashST"
        let name = pink
            ? (dark ? "SplashDec26PinkDark" : "SplashDec26Pink")
            : blueBase + (dark ? "Dark" : "")
        // Loose .jpg in the bundle: UIImage(named:) can miss a
        // bare .jpg, so load by explicit path first.
        var image: UIImage?
        if let path = Bundle.main.path(forResource: name, ofType: "jpg") {
            image = UIImage(contentsOfFile: path)
        }
        if image == nil { image = UIImage(named: name) }
        iv.image = image
        if pink {
            // Supplied poster is a portrait phone image:
            // fill in portrait, fit (never crop the
            // artwork) on wide windows, letterboxed on
            // the poster's own sampled ground colour.
            iv.contentMode = portrait
                ? .scaleAspectFill : .scaleAspectFit
            iv.backgroundColor = dark
                ? UIColor(red: 66/255, green: 18/255,
                          blue: 30/255, alpha: 1)
                : UIColor(red: 225/255, green: 112/255,
                          blue: 140/255, alpha: 1)
        } else {
            iv.contentMode = .scaleAspectFill
            iv.backgroundColor = dark
                ? UIColor(red: 10/255, green: 28/255, blue: 66/255, alpha: 1)
                : UIColor(red: 48/255, green: 111/255, blue: 224/255, alpha: 1)
        }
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
        presentNativeSettingsIfNeeded()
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
        // Update notes: native SwiftUI black UPDATES page
        // (26C35 redesign; UpdateNotesView.swift). The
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
        // the update-notes page is the black UPDATES page below.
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
            language: currentLang,
            onConfirm: { [weak self] in self?.dismissWhatsNewPage() }
        )
        let hosting = UIHostingController(rootView: root)
        hosting.view.translatesAutoresizingMaskIntoConstraints = false
        // 26C35 update-notes redesign: pure black page in
        // both colour schemes (UpdateNotesView.swift).
        hosting.view.backgroundColor = .black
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
        // Enhanced Liquid mode offer (user 2026-12-22):
        // first install only, iOS 26+ (iOS 18 and below
        // never see it). On = enhanced switches default
        // on; off = default off; system glass untouched.
        if wasWelcome,
           ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 26,
           !UserDefaults.standard.bool(forKey: "metro-glass-enhanced-asked") {
            UserDefaults.standard.set(true, forKey: "metro-glass-enhanced-asked")
            removeWhatsNewPageView()
            showEnhancedGlassPage()
            return
        }
        if wasWelcome, GlassSettings.isIOS26,
           !UserDefaults.standard.bool(forKey: "metro-glass-partial-asked") {
            UserDefaults.standard.set(true, forKey: "metro-glass-partial-asked")
            removeWhatsNewPageView()
            showPartialGlassPage()
            return
        }
        continueWhatsNewFlow()
    }


    func showEnhancedGlassPage() {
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
        title.text = L("glass.enhanced.title")
        title.font = .boldSystemFont(ofSize: 32)
        title.textColor = fg
        title.numberOfLines = 0
        let desc = UILabel()
        desc.translatesAutoresizingMaskIntoConstraints = false
        desc.text = L("glass.enhanced.desc")
        desc.font = .systemFont(ofSize: 17)
        desc.textColor = secondary
        desc.numberOfLines = 0
        let onButton = UIButton(type: .system)
        onButton.translatesAutoresizingMaskIntoConstraints = false
        onButton.setTitle(L("glass.enhanced.on"), for: .normal)
        onButton.titleLabel?.font = .systemFont(ofSize: 18, weight: .semibold)
        onButton.setTitleColor(.white, for: .normal)
        onButton.backgroundColor = UIColor(red: 0.05, green: 0.55, blue: 1.0, alpha: 1)
        onButton.layer.cornerRadius = 29
        onButton.addTarget(self, action: #selector(enhancedGlassOnTapped), for: .touchUpInside)
        let offButton = UIButton(type: .system)
        offButton.translatesAutoresizingMaskIntoConstraints = false
        offButton.setTitle(L("glass.enhanced.off"), for: .normal)
        offButton.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
        offButton.setTitleColor(UIColor(red: 0.05, green: 0.55, blue: 1.0, alpha: 1), for: .normal)
        offButton.addTarget(self, action: #selector(enhancedGlassOffTapped), for: .touchUpInside)
        page.addSubview(title); page.addSubview(desc)
        page.addSubview(onButton); page.addSubview(offButton)
        view.addSubview(page); view.bringSubviewToFront(page)
        let columnWidth = title.widthAnchor.constraint(equalTo: page.widthAnchor, constant: -56)
        columnWidth.priority = .defaultHigh; columnWidth.isActive = true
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
            desc.bottomAnchor.constraint(equalTo: onButton.topAnchor, constant: -28),
            onButton.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            onButton.trailingAnchor.constraint(equalTo: title.trailingAnchor),
            onButton.bottomAnchor.constraint(equalTo: offButton.topAnchor, constant: -8),
            onButton.heightAnchor.constraint(equalToConstant: 58),
            offButton.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            offButton.trailingAnchor.constraint(equalTo: title.trailingAnchor),
            offButton.bottomAnchor.constraint(equalTo: page.safeAreaLayoutGuide.bottomAnchor, constant: -20),
            offButton.heightAnchor.constraint(equalToConstant: 50)
        ])
        whatsNewView = page
    }

    private func applyEnhancedGlassChoice(_ on: Bool) {
        // Enhanced items only; system normal glass
        // (GlassSettings.enabled) is never touched.
        // C72: 标识比例 has no switch any more and stays
        // enhanced-on regardless of this choice.
        GlassSettings.generalEnabled = on
        GlassSettings.queryEnabled = on
        GlassSettings.homeEnabled = on
        removeWhatsNewPageView()
        if GlassSettings.isIOS26,
           !UserDefaults.standard.bool(forKey: "metro-glass-partial-asked") {
            UserDefaults.standard.set(true, forKey: "metro-glass-partial-asked")
            showPartialGlassPage()
            return
        }
        continueWhatsNewFlow()
    }

    @objc func enhancedGlassOnTapped() { applyEnhancedGlassChoice(true) }
    @objc func enhancedGlassOffTapped() { applyEnhancedGlassChoice(false) }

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
        presentNativeSettingsIfNeeded()
        // 26E127 fix 8: the What's New page was in front of the splash — the first-launch location ask goes here, after it is dismissed.
        requestFirstLaunchLocation()
        checkNewServiceNotices()
    }

    // MARK: - New service-notice card (2026-12-12, user)

    @objc func checkNewServiceNoticesOnActive() {
        checkNewServiceNotices()
    }

    /// Entering the app: fetch the service-alerts feed (the same
    /// file 信息通知 reads) and, if the current city (北京 in
    /// practice — the feed's entries are Beijing's) has notices
    /// neither read (知道了) nor ignored (忽略), pop them one
    /// at a time as the centred 实时通知 card. No fresh notice,
    /// no card. Other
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
                let ignored = Set(defaults.stringArray(forKey: "metro-notice-ignored-ids") ?? [])
                let today = NoticeView.todayString()
                let fresh = alerts
                    .filter { $0.city == city && ($0.to == nil || $0.to! >= today)
                              && !seen.contains(seenID($0)) && !ignored.contains(seenID($0)) }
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

    /// C35 实时通知卡 (user reference 2026-12-20, top banner
    /// dropped, 知道了 blue not the reference's red): grey
    /// scrim, one centred large-radius card — single-layer
    /// system Liquid Glass, solid card when glass is off /
    /// below iOS 26, no hand-built backing/border/shadow.
    /// Every field comes from the real service-alerts entry:
    /// type (alerts.type.*), time (published, else the
    /// from/to validity dates), title, body, source (hidden
    /// when the entry has none). Nothing is hard-coded.
    func showServiceNoticeCard(_ items: [NoticeAlertItem], ids: [String]) {
        noticeCardQueue = Array(zip(items, ids)).map { (item: $0.0, id: $0.1) }
        presentNextServiceNoticeCard()
    }

    /// C74 Duo贴边② (user 2026-12-24 定案「缩小放
    /// 安全区左侧」): confined card rect in WINDOW
    /// coords on Duo, nil = keep the centred card
    /// (iPhone / iPad / unfolded-portrait Duo, where
    /// no side sidebar exists). Folded portrait /
    /// unfolded landscape: left safe 20pt, width up
    /// to the 84pt right reserve column's leading
    /// edge (cap 560), so the card never presses the
    /// time / sidebar column — the old full-width
    /// centred card (overlay - 48) ran under it, and
    /// duoDialogCenterXOffset is 0 there because no
    /// hinge is active when folded flat. Half-folded
    /// (active vertical hinge): the card shrinks into
    /// the wider hinge segment, centred in it — the
    /// same side duoDialogCenterXOffset picks, so the
    /// two never disagree. Folded left-landscape
    /// mirrors to the right of the left column.
    func serviceNoticeConfinedRect()
        -> (leading: CGFloat, width: CGFloat)? {
        guard DuoLayout.isDuoWindow,
              let win = view.window else { return nil }
        let winW = win.bounds.width
        if let hinge = view.duoHingeFrame,
           hinge.height > hinge.width {
            let leftW = hinge.minX
            let rightW = winW - hinge.maxX
            let segMin: CGFloat = leftW >= rightW
                ? 0 : hinge.maxX
            let segW = max(leftW, rightW)
            let w = min(560, segW - 48)
            guard w > 200 else { return nil }
            return (segMin + (segW - w) / 2, w)
        }
        switch DuoLayout.homeSideStack {
        case .trailing:
            let w = min(560, winW
                - DuoLayout.reserveColumnWidth - 20)
            guard w > 200 else { return nil }
            return (20, w)
        case .leading:
            let w = min(560, winW
                - DuoLayout.reserveColumnWidth - 20)
            guard w > 200 else { return nil }
            return (winW - 20 - w, w)
        case .topTrailing, nil:
            return nil
        }
    }

    /// Re-fit a showing confined notice card after a
    /// fold/unfold (called every layout pass from
    /// syncMapToolsLayout). A posture with no side
    /// column falls back to the normal centred rect
    /// through the same two anchors.
    func updateServiceNoticeCardLayout() {
        guard let overlay = noticeCardView,
              overlay.bounds.width > 0,
              let leading = noticeCardLeadingConstraint,
              let width = noticeCardWidthConstraint,
              let win = overlay.window
        else { return }
        let rect = serviceNoticeConfinedRect() ?? {
            let w = min(560, win.bounds.width - 48)
            return (leading: (win.bounds.width - w) / 2,
                    width: w)
        }()
        let overlayMinX = overlay.convert(
            overlay.bounds, to: win).minX
        let newLeading = rect.leading - overlayMinX
        if abs(leading.constant - newLeading) > 0.5 {
            leading.constant = newLeading
        }
        if abs(width.constant - rect.width) > 0.5 {
            width.constant = rect.width
        }
    }

    func presentNextServiceNoticeCard() {
        guard noticeCardView == nil, !noticeCardQueue.isEmpty else { return }
        let (a, id) = noticeCardQueue.removeFirst()
        noticeCardCurrentID = id
        let dark = splashDarkResolved()
        let fg: UIColor = dark ? .white : .black
        let overlay = UIView()
        overlay.translatesAutoresizingMaskIntoConstraints = false
        overlay.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        overlay.overrideUserInterfaceStyle = dark ? .dark : .light
        overlay.alpha = 0
        var cardEffect: UIVisualEffect?
        if #available(iOS 26.0, *), GlassSettings.enabled {
            cardEffect = metroGlassEffect()
        }
        let card = UIVisualEffectView(effect: cardEffect)
        card.backgroundColor = cardEffect == nil ? metroWhiteCardColor : .clear
        card.translatesAutoresizingMaskIntoConstraints = false
        card.layer.cornerRadius = 32
        card.clipsToBounds = true
        if #available(iOS 26.0, *) {
            card.cornerConfiguration = .corners(radius: .fixed(32))
        }
        card.alpha = 0
        card.transform = CGAffineTransform(scaleX: 0.96, y: 0.96)
        let content = card.contentView
        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = L("notice.realtimeTitle")
        titleLabel.font = .boldSystemFont(ofSize: 24)
        titleLabel.textColor = fg
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0
        let typeLabel = UILabel()
        typeLabel.translatesAutoresizingMaskIntoConstraints = false
        let typeKey = "alerts.type." + a.type
        typeLabel.text = Self.LANG[typeKey] != nil ? L(typeKey) : a.type
        typeLabel.font = .systemFont(ofSize: 15)
        typeLabel.textColor = .systemBlue
        typeLabel.numberOfLines = 1
        typeLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        let timeLabel = UILabel()
        timeLabel.translatesAutoresizingMaskIntoConstraints = false
        timeLabel.text = a.published ?? (a.to == nil ? a.from : a.from + " – " + a.to!)
        timeLabel.font = .systemFont(ofSize: 15)
        timeLabel.textColor = .secondaryLabel
        timeLabel.textAlignment = .right
        timeLabel.numberOfLines = 1
        let itemTitle = UILabel()
        itemTitle.translatesAutoresizingMaskIntoConstraints = false
        itemTitle.text = a.title
        itemTitle.font = .boldSystemFont(ofSize: 20)
        itemTitle.textColor = fg
        itemTitle.numberOfLines = 0
        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        let stack = UIStackView()
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 10
        let itemBody = UILabel()
        itemBody.numberOfLines = 0
        let bodyStyle = NSMutableParagraphStyle()
        bodyStyle.lineSpacing = 4
        itemBody.attributedText = NSAttributedString(
            string: a.body,
            attributes: [.font: UIFont.systemFont(ofSize: 16),
                         .foregroundColor: UIColor.secondaryLabel,
                         .paragraphStyle: bodyStyle])
        stack.addArrangedSubview(itemBody)
        if let source = a.source, !source.isEmpty {
            let sourceLabel = UILabel()
            sourceLabel.numberOfLines = 0
            sourceLabel.text = L("alerts.source").replacingOccurrences(of: "{s}", with: source)
            sourceLabel.font = .systemFont(ofSize: 13)
            sourceLabel.textColor = .secondaryLabel
            stack.addArrangedSubview(sourceLabel)
        }
        scroll.addSubview(stack)
        // Bottom row: horizontal hairline over the row, vertical
        // hairline between 忽略 (grey, left) and 知道了 (blue,
        // right) — plain text buttons on the glass card.
        let topDivider = UIView()
        topDivider.translatesAutoresizingMaskIntoConstraints = false
        topDivider.backgroundColor = UIColor.separator
        let midDivider = UIView()
        midDivider.translatesAutoresizingMaskIntoConstraints = false
        midDivider.backgroundColor = UIColor.separator
        let ignoreButton = UIButton(type: .system)
        ignoreButton.translatesAutoresizingMaskIntoConstraints = false
        ignoreButton.setTitle(L("notice.ignore"), for: .normal)
        ignoreButton.titleLabel?.font = .systemFont(ofSize: 17)
        ignoreButton.setTitleColor(.secondaryLabel, for: .normal)
        ignoreButton.addTarget(self, action: #selector(serviceNoticeIgnoreTapped), for: .touchUpInside)
        let confirmButton = UIButton(type: .system)
        confirmButton.translatesAutoresizingMaskIntoConstraints = false
        confirmButton.setTitle(L("wn.confirm"), for: .normal)
        confirmButton.titleLabel?.font = .boldSystemFont(ofSize: 17)
        confirmButton.setTitleColor(.systemBlue, for: .normal)
        confirmButton.addTarget(self, action: #selector(serviceNoticeConfirmTapped), for: .touchUpInside)
        content.addSubview(titleLabel)
        content.addSubview(typeLabel)
        content.addSubview(timeLabel)
        content.addSubview(itemTitle)
        content.addSubview(scroll)
        content.addSubview(topDivider)
        content.addSubview(ignoreButton)
        content.addSubview(confirmButton)
        content.addSubview(midDivider)
        overlay.addSubview(card)
        view.addSubview(overlay)
        view.bringSubviewToFront(overlay)
        // Hug the body when short, cap and scroll when long.
        let scrollHug = scroll.heightAnchor.constraint(equalTo: stack.heightAnchor)
        scrollHug.priority = UILayoutPriority(999)
        // C74 Duo贴边②: confined rect (above) replaces
        // the centred anchors on Duo; off-Duo every
        // anchor below is exactly as before. The
        // overlay is pinned to this view's edges, so
        // its window-space minX is the view's.
        let confined = serviceNoticeConfinedRect()
        let overlayMinX = view.window.map {
            view.convert(view.bounds, to: $0).minX
        } ?? 0
        if let confined = confined {
            noticeCardLeadingConstraint = card.leadingAnchor
                .constraint(equalTo: overlay.leadingAnchor,
                            constant: confined.leading
                                - overlayMinX)
            noticeCardWidthConstraint = card.widthAnchor
                .constraint(equalToConstant: confined.width)
        }
        NSLayoutConstraint.activate([
            overlay.topAnchor.constraint(equalTo: view.topAnchor),
            overlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            overlay.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            overlay.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            confined == nil
                ? card.centerXAnchor.constraint(equalTo: overlay.centerXAnchor, constant: overlay.duoDialogCenterXOffset)
                : noticeCardLeadingConstraint!,
            card.centerYAnchor.constraint(equalTo: overlay.centerYAnchor),
            card.leadingAnchor.constraint(greaterThanOrEqualTo: overlay.leadingAnchor, constant: confined == nil ? 24 : 0),
            card.trailingAnchor.constraint(lessThanOrEqualTo: overlay.trailingAnchor, constant: confined == nil ? -24 : 0),
            card.topAnchor.constraint(greaterThanOrEqualTo: overlay.safeAreaLayoutGuide.topAnchor, constant: 20),
            card.bottomAnchor.constraint(lessThanOrEqualTo: overlay.safeAreaLayoutGuide.bottomAnchor, constant: -20),
            confined == nil
                ? card.widthAnchor.constraint(lessThanOrEqualToConstant: 560)
                : noticeCardWidthConstraint!,
            titleLabel.topAnchor.constraint(equalTo: content.topAnchor, constant: 28),
            titleLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 24),
            titleLabel.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -24),
            typeLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 20),
            typeLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 24),
            timeLabel.centerYAnchor.constraint(equalTo: typeLabel.centerYAnchor),
            timeLabel.leadingAnchor.constraint(greaterThanOrEqualTo: typeLabel.trailingAnchor, constant: 12),
            timeLabel.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -24),
            itemTitle.topAnchor.constraint(equalTo: typeLabel.bottomAnchor, constant: 8),
            itemTitle.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 24),
            itemTitle.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -24),
            scroll.topAnchor.constraint(equalTo: itemTitle.bottomAnchor, constant: 10),
            scroll.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 24),
            scroll.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -24),
            scroll.heightAnchor.constraint(lessThanOrEqualToConstant: 420),
            scrollHug,
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            stack.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
            topDivider.topAnchor.constraint(equalTo: scroll.bottomAnchor, constant: 20),
            topDivider.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            topDivider.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            topDivider.heightAnchor.constraint(equalToConstant: 0.5),
            ignoreButton.topAnchor.constraint(equalTo: topDivider.bottomAnchor),
            ignoreButton.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            ignoreButton.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            ignoreButton.heightAnchor.constraint(equalToConstant: 56),
            confirmButton.topAnchor.constraint(equalTo: topDivider.bottomAnchor),
            confirmButton.leadingAnchor.constraint(equalTo: ignoreButton.trailingAnchor),
            confirmButton.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            confirmButton.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            confirmButton.heightAnchor.constraint(equalToConstant: 56),
            confirmButton.widthAnchor.constraint(equalTo: ignoreButton.widthAnchor),
            midDivider.topAnchor.constraint(equalTo: topDivider.bottomAnchor),
            midDivider.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            midDivider.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            midDivider.widthAnchor.constraint(equalToConstant: 0.5)
        ])
        // Phone: full width minus margins; wide screens cap at
        // 560 above and centre. Duo confined: the fixed
        // confined width above already sizes the card.
        if confined == nil {
            let cardWidth = card.widthAnchor.constraint(equalTo: overlay.widthAnchor, constant: -48)
            cardWidth.priority = UILayoutPriority(999)
            cardWidth.isActive = true
        }
        noticeCardView = overlay
        UIView.animate(withDuration: 0.3, delay: 0, options: [.curveEaseOut]) {
            overlay.alpha = 1
            card.alpha = 1
            card.transform = .identity
        }
    }

    /// 忽略: close this card and never pop this entry again,
    /// without marking it read (separate ignored-ids store).
    @objc func serviceNoticeIgnoreTapped() {
        dismissServiceNoticeCard(markRead: false)
    }

    /// 知道了: close and mark the entry read in the existing
    /// metro-notice-seen-ids store.
    @objc func serviceNoticeConfirmTapped() {
        dismissServiceNoticeCard(markRead: true)
    }

    /// Either button records the shown entry (seen or ignored)
    /// so it never pops again, then the next fresh entry, if
    /// any, takes its place. Killing the app with the card up
    /// records nothing, so it pops again on the next entry.
    func dismissServiceNoticeCard(markRead: Bool) {
        guard let overlay = noticeCardView else { return }
        noticeCardView = nil
        noticeCardLeadingConstraint = nil
        noticeCardWidthConstraint = nil
        if let id = noticeCardCurrentID {
            let key = markRead ? "metro-notice-seen-ids" : "metro-notice-ignored-ids"
            let defaults = UserDefaults.standard
            var stored = defaults.stringArray(forKey: key) ?? []
            if !stored.contains(id) { stored.append(id) }
            defaults.set(stored, forKey: key)
        }
        noticeCardCurrentID = nil
        UIView.animate(withDuration: 0.25, animations: { overlay.alpha = 0 }) { _ in
            overlay.removeFromSuperview()
        }
        presentNextServiceNoticeCard()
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
    // C58 （无法定位）: the one-shot request had no
    // timeout and treated the transient
    // CLError.locationUnknown as a final failure, so
    // indoors / weak-signal taps either spun on 定位中
    // forever (locationPending never cleared, every
    // later tap queued behind it) or failed outright;
    // geoLocatePending also survived failure paths, so
    // the next unrelated fix could centre the map
    // unasked. Now: a 12 s timeout fails the request
    // cleanly, locationUnknown retries the one-shot
    // twice, location services switched off system-wide
    // reports the permission hint instead of hanging,
    // and every terminal path clears both pending flags.
    func beginLocationFix(_ lm: CLLocationManager) {
        locationPending = true
        locationRetryCount = 0
        armLocationTimeout()
        lm.requestLocation()
    }

    func armLocationTimeout() {
        locationTimeoutWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.locationPending else {
                return
            }
            self.locationPending = false
            self.geoLocatePending = false
            self.locationManager?.stopUpdatingLocation()
            self.notifyLocationError(L("loc.retry"))
        }
        locationTimeoutWork = work
        DispatchQueue.main.asyncAfter(
            deadline: .now() + 12, execute: work)
    }

    func finishLocationRequest() {
        locationPending = false
        locationTimeoutWork?.cancel()
        locationTimeoutWork = nil
    }

    func requestNearbyLocation() {
        if locationManager == nil {
            let lm = CLLocationManager()
            lm.delegate = self
            lm.desiredAccuracy = kCLLocationAccuracyHundredMeters
            locationManager = lm
        }
        guard let lm = locationManager else { return }
        if !CLLocationManager.locationServicesEnabled() {
            geoLocatePending = false
            notifyLocationError(L("loc.perm"))
            return
        }
        let status = lm.authorizationStatus
        switch status {
        case .notDetermined:
            // No timeout while the system prompt is up —
            // the user may take longer than the fix
            // budget to answer; beginLocationFix arms it
            // once authorization lands.
            locationPending = true
            lm.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            beginLocationFix(lm)
        case .denied, .restricted:
            geoLocatePending = false
            notifyLocationError(L("loc.perm"))
        @unknown default:
            geoLocatePending = false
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
            beginLocationFix(manager)
        case .denied, .restricted:
            finishLocationRequest()
            geoLocatePending = false
            notifyLocationError(L("loc.perm"))
        default:
            break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard locationPending, let loc = locations.last else { return }
        finishLocationRequest()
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
        // locationUnknown is transient (no fix yet, keep
        // trying) — retry the one-shot instead of
        // failing the tap; the 12 s timeout still bounds
        // the whole request.
        if let clError = error as? CLError,
           clError.code == .locationUnknown,
           locationRetryCount < 2 {
            locationRetryCount += 1
            manager.requestLocation()
            return
        }
        finishLocationRequest()
        geoLocatePending = false
        if let clError = error as? CLError,
           clError.code == .denied {
            notifyLocationError(L("loc.perm"))
        } else {
            notifyLocationError(L("loc.retry"))
        }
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
        // C75: page died in the background and the reload has
        // not run yet (termination callback can land after
        // didBecomeActive) — reload BEFORE the setTab
        // evaluate below, which would otherwise be the call
        // that re-mounts the dead page and flashes the
        // splash. The evaluate itself is lost on the loading
        // page; didFinish re-asserts the map tab, and the
        // native tabs present their own pages regardless.
        if webContentTerminated { reloadWebAfterTermination() }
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
        refreshWebBackButtonVisibility()
        // C82: overlay web search fields belong to the
        // previous tab's web panel; hide them all on switch
        // (placeSearchField re-shows only its own panel's).
        for f in [stationsSearchField, timetableSearchField,
                  trainsSearchField, suggestSearchField,
                  reservedSearchField] {
            if let f = f {
                if f.isFirstResponder { f.resignFirstResponder() }
                f.isHidden = true
                searchFieldGlass[f]?.isHidden = true
            }
        }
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
            refreshMapCardGlass()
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
    // C65: activityStateUpdates observer task for the
    // running trip activity (type-erased like
    // tripActivity; cast to Task<Void, Never> to
    // cancel). Records active/stale/ended/dismissed
    // transitions to laLastResult so a vanished island
    // can be told apart: still-active = system-hidden
    // (swipe-away), dismissed/ended = really over.
    var tripActivityStateTask: Any?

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

    // C65 diagnostics: stable name for an activity
    // state (ActivityState is iOS 16.1+; callers are
    // already inside 16.2 guards).
    @available(iOS 16.2, *)
    func laStateName(_ state: ActivityState) -> String {
        switch state {
        case .active: return "active"
        case .stale: return "stale"
        case .ended: return "ended"
        case .dismissed: return "dismissed"
        @unknown default: return "unknown"
        }
    }

    // C65: watch the running activity's state and
    // record every transition to laLastResult
    // ("state:active" / "state:dismissed" / …). A
    // swipe-hidden island stays .active (the update
    // path re-presents it); .dismissed/.ended mean
    // the user/system really ended it. Replaces any
    // previous observer (new trip / adopted orphan).
    @available(iOS 16.2, *)
    func observeTripActivityState(_ activity: Activity<TripAttributes>) {
        (tripActivityStateTask as? Task<Void, Never>)?.cancel()
        tripActivityStateTask = Task { [weak self] in
            for await state in activity.activityStateUpdates {
                guard let self else { return }
                self.recordLAResult("state:" + self.laStateName(state))
            }
        }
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
        // C65: stop watching the outgoing activity so
        // its ended transition cannot overwrite this
        // start's diagnostic result.
        (tripActivityStateTask as? Task<Void, Never>)?.cancel()
        tripActivityStateTask = nil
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
            nextLabelOverride: dict["nextLabel"] as? String,
            awaitingBoarding: awaiting,
            compactText: dict["compactText"] as? String
        )
        if !ActivityAuthorizationInfo().areActivitiesEnabled {
            // Live Activities off for this app (system Settings):
            // record it instead of letting request() throw silently.
            recordLAResult("disabled")
            tripActivity = nil
        } else {
            do {
                // C65: relevanceScore 100 from the start
                // (iOS 17+; older systems keep the plain
                // content) so the trip wins island
                // presentation and re-presents on the
                // meaningful-change alert updates.
                let content: ActivityContent<TripAttributes.ContentState>
                if #available(iOS 17.0, *) {
                    content = .init(state: state, staleDate: arrival,
                                    relevanceScore: 100)
                } else {
                    content = .init(state: state, staleDate: arrival)
                }
                let activity = try Activity<TripAttributes>.request(
                    attributes: attrs,
                    content: content,
                    pushType: nil
                )
                tripActivity = activity
                recordLAResult("ok:" + String(activity.id.prefix(8))
                               + ":" + laStateName(activity.activityState))
                observeTripActivityState(activity)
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
        // C65: adopt a still-running orphan when the
        // stored reference is gone (relaunch) instead
        // of silently dropping the update — the
        // foreground force-post recovery depends on
        // reaching the activity that is actually up.
        // A dismissed/ended activity is not adopted
        // (respect the user's dismissal); that case
        // is recorded so the diagnostic shows why no
        // island came back.
        var activity = tripActivity as? Activity<TripAttributes>
        if activity == nil || activity?.activityState == .ended
            || activity?.activityState == .dismissed {
            activity = Activity<TripAttributes>.activities.first {
                $0.activityState == .active || $0.activityState == .stale
            }
            if let adopted = activity {
                tripActivity = adopted
                observeTripActivityState(adopted)
            }
        }
        guard let activity,
              let next = dict["nextStation"] as? String,
              let remaining = dict["remainingStops"] as? Int,
              let arrivalMs = dict["arrivalMs"] as? Double else {
            recordLAResult("update:no-activity")
            return
        }
        recordLAResult("update:" + laStateName(activity.activityState)
                       + (dict["alert"] as? Bool == true ? ":alert" : ""))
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
            nextLabelOverride: dict["nextLabel"] as? String,
            awaitingBoarding: awaiting,
            compactText: dict["compactText"] as? String
        )
        // C65: meaningful state changes (entering a
        // transfer, next station advancing, boarding
        // confirmed — flagged "alert" by the store)
        // update with relevanceScore 100 + an alert
        // configuration, which re-presents an island
        // the system temporarily hid (swipe-away while
        // the lock-screen card stays). Silent re-posts
        // (foreground return, unchanged state) update
        // plainly. AlertConfiguration / relevanceScore
        // are iOS 17+; older systems get the plain
        // update, as before.
        let alert = dict["alert"] as? Bool ?? false
        if alert, #available(iOS 17.0, *) {
            let label = dict["nextLabel"] as? String ?? ""
            let alertConfig = AlertConfiguration(
                title: LocalizedStringResource(stringLiteral: label),
                body: LocalizedStringResource(stringLiteral: next),
                sound: .default)
            Task {
                await activity.update(
                    .init(state: state, staleDate: arrival,
                          relevanceScore: 100),
                    alertConfiguration: alertConfig)
            }
        } else if #available(iOS 17.0, *) {
            Task {
                await activity.update(
                    .init(state: state, staleDate: arrival,
                          relevanceScore: 100))
            }
        } else {
            Task { await activity.update(.init(state: state, staleDate: arrival)) }
        }
    }

    func endTripActivity() {
        // Cancel the arrival alert so it never fires after the trip ends.
        // Before the availability guard (B24): cancelling the trip
        // must clear the reminder on every OS, not just 16.2+.
        cancelTripArrivalNotification()
        tripActivity = nil
        (tripActivityStateTask as? Task<Void, Never>)?.cancel()
        tripActivityStateTask = nil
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
        // C75: during a process-death reload the re-mounting
        // page posts its mount-time defaults. A tabChanged
        // that disagrees with the shell's current tab is that
        // mount post (e.g. 'transfer' while the user sits on
        // the native 备忘录 tab, which the web cannot
        // represent) — swallow it instead of switching the
        // user away. A post matching currentTab is harmless
        // and runs normally. Genuine user tab switches go
        // through setWebTab, which sets currentTab first.
        if webReloadSuppressMountPosts, message.name == "tabChanged",
           let tab = message.body as? String, tab != currentTab {
            return
        }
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
        } else if message.name == "splashDone" {
            splashFinished()
        } else if message.name == "whatsNew" {
            // 26E125: the web posts this build's What's New entry
            // from mounted() when the stored build differs. Hold it
            // until the splash ends; if the splash is already done
            // (late post), show it at once.
            // C75: a process-death reload re-mounts and re-posts
            // this if the web store lost the seen marker — never
            // re-pop What's New mid-session. (If it was genuinely
            // still pending/showing, that native state is
            // untouched; a never-shown entry re-posts on the
            // next cold launch, whose seen marker is unwritten.)
            if webReloadSuppressMountPosts {
                return
            }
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
            // Native ride-page store too (2026-12-26: 地图
            // 选完车站后乘车页不显示车站）: this mirror only
            // wrote the old shell fields; with one end set
            // the user stays on the map and a manual 乘车
            // tap never pulls the web endpoints back.
            adoptPickedEndpoint(isFrom: which == "from",
                                name: name,
                                lineKey: line?["key"] as? String)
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
            // C75: mounted() re-posts the web store's glass
            // values on a process-death reload; if that store
            // is stale/lost it would clobber the native tint.
            // Swallow the mount post — didFinish pushes the
            // native values back into the fresh page instead.
            if webReloadSuppressMountPosts { return }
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
            let names = ["bj22v2": "CardFaceBJ22V2", "bjxiong": "CardFaceBJXiong",
                         "sy": "CardFaceSY", "km": "CardFaceKM", "nc": "CardFaceNC", "hk": "CardFaceHK", "xz": "CardFaceXZ", "xm": "CardFaceXM", "wuhu": "CardFaceWUHU", "wz": "CardFaceWZ", "wlmq": "CardFaceWLMQ", "sx": "CardFaceSX", "nb": "CardFaceNB", "mo": "CardFaceMO",
                         "hb": "CardFaceHB", "dl": "CardFaceDL", "jh": "CardFaceJH", "cz": "CardFaceCZ", "cq": "CardFaceCQ", "sz": "CardFaceSZ", "cc": "CardFaceCC", "cd": "CardFaceCD", "qd": "CardFaceQD", "sjz": "CardFaceSJZ", "tj": "CardFaceTJ", "wx": "CardFaceWX", "ly": "CardFaceLY", "dg": "CardFaceDG", "ty": "CardFaceTY", "nt": "CardFaceNT", "lz": "CardFaceLZ", "hhht": "CardFaceHHHT", "tz": "CardFaceTZ", "gz": "CardFaceGZ", "gz13": "CardFaceGZ13", "bjcity": "CardFaceBJCITY", "sh": "CardFaceSH", "sh-red": "CardFaceSHRED"]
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
        // Flow-daily + remote-data caches too (2026-12-20: they were
        // missed, so 清除缓存 never cleared stale 客流 data).
        webView.evaluateJavaScript("try{localStorage.removeItem('metro-briefing');localStorage.removeItem('metro-flow-daily');Object.keys(localStorage).forEach(function(k){if(k.indexOf('metro-remote:')===0)localStorage.removeItem(k);});}catch(e){}", completionHandler: nil)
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
        // C75: a process-death reload just mounted. End the
        // mount-post suppression, push the native glass values
        // into the fresh page (its mount post was swallowed),
        // and re-assert the map tab if that is where the user
        // is — their tab switch during the reload evaluated
        // setTab on a page with no metroApp yet, and the
        // mount landed on the tab captured at reload start.
        // Endpoint/route re-sync mirrors setWebTab's map entry.
        if webReloadSuppressMountPosts {
            webReloadSuppressMountPosts = false
            webView.evaluateJavaScript("window.__setGlass && window.__setGlass(\(glassTab), \(glassGeneral), \(glassQuery))", completionHandler: nil)
            webView.evaluateJavaScript("window.__setGlassEnabled && window.__setGlassEnabled(\(GlassSettings.enabled))", completionHandler: nil)
            if currentTab == "map" {
                webView.evaluateJavaScript("window.metroApp && window.metroApp.setTab('map')", completionHandler: nil)
                if transferStore?.fromStation != nil || transferStore?.toStation != nil {
                    transferStore?.pushEndpointsToWeb(clearMissing: false)
                }
                if transferStore?.mapSelectedRoute != nil {
                    transferSyncSelectedRoute()
                }
                if mapGeoMode && !mapJumpMode { presentNativeRealMap() }
            }
        }
        flushPendingDeepLink()
    }

    // C75: a failed (re)load must not leave mount-post
    // suppression latched — tabChanged/whatsNew/glass posts
    // would be swallowed for the rest of the session. The
    // next didBecomeActive/tab switch retries only if the
    // process actually terminated again (flag re-armed by
    // webViewWebContentProcessDidTerminate).
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        webReloadSuppressMountPosts = false
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        webReloadSuppressMountPosts = false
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
                mapDec2026Mode = false
                UserDefaults.standard.set(false, forKey: "metro-map-geo")
                UserDefaults.standard.set(false, forKey: "metro-map-plangeo")
                UserDefaults.standard.set(false, forKey: "metro-map-dec2026")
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

    /// Web-history back button visibility (C82 screenshot
    /// bug: the chevron sat over the transfer page's city
    /// pill, hiding 北京). canGoBack alone showed it on
    /// every tab, including the native pages that cover
    /// the web view. It belongs to the web map page only;
    /// native tabs (transfer/stations/notes/more) and the
    /// launch gates never show it, and it never doubles
    /// the sub-view back button in the same corner.
    /// 配线图 face never shows it (user 2026-12-26
    /// 「不应该出现」on the Track Layout page): the
    /// diagram is a top-level map face, not a page to
    /// go back from, so web history must not raise the
    /// chevron there (the city pill returns home via
    /// updateCityPillLeading below).
    func refreshWebBackButtonVisibility() {
        guard backButton != nil else { return }
        let subUp = subViewBackButton != nil
            && !subViewBackButton.isHidden
        backButton.isHidden = !(webView.canGoBack
            && currentTab == "map"
            && currentMapType() != "track"
            && !splashShowing && !whatsNewShowing
            && !PrivacyGate.shared.isShowing
            && !subUp)
        if !backButton.isHidden {
            view.bringSubviewToFront(backButton)
        }
        // C83: pill shifts right of the back button (and
        // back home when it hides) — see
        // updateCityPillLeading.
        updateCityPillLeading()
    }

    override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
        if keyPath == "canGoBack" {
            refreshWebBackButtonVisibility()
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


