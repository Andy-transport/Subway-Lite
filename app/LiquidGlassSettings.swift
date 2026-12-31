import UIKit
import PhotosUI

// MARK: - 设置存储 (0 = 透明, 1 = 色调)

extension Notification.Name {
    static let glassTintChanged = Notification.Name("glassTintChanged")
    static let glassEnabledChanged = Notification.Name("glassEnabledChanged")
    /// Posted synchronously AFTER GlassSnapshotState.isInactive
    /// has changed, so UIKit tinted-glass surfaces can swap to
    /// their solid fallback before iOS captures the app-switcher
    /// snapshot (and back on return). Main thread only.
    static let glassSnapshotInactiveChanged =
        Notification.Name("glassSnapshotInactiveChanged")
}

/// UIKit-readable mirror of GlassTintModel.isSnapshotInactive
/// (C75): tinted system glass can lose its colour in the
/// app-switcher snapshot, so coloured surfaces render their
/// solid fallback while the app is resigning active /
/// backgrounded, without touching any glass setting.
/// GlassTintModel drives this from its lifecycle observers;
/// the bootstrap observers here cover UIKit-only screens
/// reached before any SwiftUI glass surface created the
/// model. setInactive dedupes, so both paths firing is a
/// no-op. Restore is deferred to the next runloop after
/// activation, mirroring GlassTintModel, so no layout
/// re-enters synchronously inside the activation
/// notification. Main-thread only (lifecycle notifications
/// and every reader are on the main thread).
enum GlassSnapshotState {
    private static var inactiveStorage = false
    private static var lifecycleTokens: [NSObjectProtocol] = []
    private static let lifecycleBootstrap: Void = {
        // D11 iOS 26.5 process-exit watchdog (0x8BADF00D):
        // do not trigger a synchronous tinted-effect tree swap as
        // the OS deactivates or terminates the app.
        guard GlassSettings.glassLifecycleRefreshAllowed else { return }
        let center = NotificationCenter.default
        for name in [UIApplication.willResignActiveNotification,
                     UIScene.willDeactivateNotification,
                     UIApplication.didEnterBackgroundNotification,
                     UIScene.didEnterBackgroundNotification] {
            GlassSnapshotState.lifecycleTokens.append(
                center.addObserver(
                    forName: name, object: nil, queue: nil) { _ in
                    GlassSnapshotState.setInactive(true)
                })
        }
        for name in [UIApplication.didBecomeActiveNotification,
                     UIScene.didActivateNotification] {
            GlassSnapshotState.lifecycleTokens.append(
                center.addObserver(
                    forName: name, object: nil, queue: nil) { _ in
                    DispatchQueue.main.async {
                        guard UIApplication.shared.applicationState
                                == .active
                            || UIApplication.shared.connectedScenes
                                .contains(where: {
                                    $0.activationState
                                        == .foregroundActive
                                }) else { return }
                        GlassSnapshotState.setInactive(false)
                    }
                })
        }
    }()

    static var isInactive: Bool {
        _ = lifecycleBootstrap
        return inactiveStorage
    }

    static func setInactive(_ inactive: Bool) {
        _ = lifecycleBootstrap
        guard GlassSettings.glassLifecycleRefreshAllowed,
              inactiveStorage != inactive else { return }
        inactiveStorage = inactive
        NotificationCenter.default.post(
            name: .glassSnapshotInactiveChanged, object: nil)
    }
}

/// Which Liquid Glass transparency slider drives a line
/// badge (user 2026-12-21, C44): .query = 线路标识透明度
/// （查询）, search / line-query lists (the default);
/// .home = 主页透明度， ride-home badges; .map =
/// 地图标识透明度， map / construction-map badges and
/// station labels (third scope presumed, see
/// GlassSettings.badgeMapTransparency).
enum LineBadgeScope {
    case query
    case home
    case map
}

enum GlassSettings {
    private static let key = "glassTint"

    static var tint: CGFloat {
        get {
            if let v = UserDefaults.standard.object(forKey: key) as? Double {
                return CGFloat(min(max(v, 0), 1))
            }
            // One-time migration from the old three-scope storage
            // (metro-glass-tab/-general/-query, AppDelegate defaults
            // 0 / 0 / 0.4): the old single slider showed their
            // average, so the migrated value matches what the user
            // last saw — no need to re-adjust.
            let tab = UserDefaults.standard.object(forKey: "metro-glass-tab") as? Double ?? 0
            let general = UserDefaults.standard.object(forKey: "metro-glass-general") as? Double ?? 0
            let query = UserDefaults.standard.object(forKey: "metro-glass-query") as? Double ?? 0.4
            let migrated = min(max((tab + general + query) / 3, 0), 1)
            UserDefaults.standard.set(migrated, forKey: key)
            return CGFloat(migrated)
        }
        set {
            let v = min(max(newValue, 0), 1)
            UserDefaults.standard.set(Double(v), forKey: key)
            // Mirror into the legacy three-scope keys so the web
            // bridge (__setGlass) and SettingsStore keep reading
            // the same value. The tab bar itself stays untinted
            // (AppDelegate.applyGlassSettings leaves its
            // backgroundColor nil — system glass, user ruling).
            UserDefaults.standard.set(Double(v), forKey: "metro-glass-tab")
            UserDefaults.standard.set(Double(v), forKey: "metro-glass-general")
            UserDefaults.standard.set(Double(v), forKey: "metro-glass-query")
            NotificationCenter.default.post(name: .glassTintChanged, object: nil)
        }
    }

    /// One-tap Liquid Glass on/off (user 2026-12-16, 设置 →
    /// 外观 switch, default ON). Off = every app glass control
    /// falls back to ordinary material / solid fills; the
    /// system tab bar is NOT touched (system decides, same
    /// ruling as the slider). Stored separately from the tint
    /// slider so turning it back on restores the exact prior
    /// glass look.
    static var enabled: Bool {
        get {
            (UserDefaults.standard.object(forKey: "metro-liquid-glass-enabled") as? Bool) ?? true
        }
        set {
            UserDefaults.standard.set(newValue, forKey: "metro-liquid-glass-enabled")
            NotificationCenter.default.post(name: .glassEnabledChanged, object: nil)
            // GlassBackgroundView / GlassTintModel already
            // observe the tint notification — reuse it so every
            // existing glass surface refreshes at once.
            NotificationCenter.default.post(name: .glassTintChanged, object: nil)
        }
    }

    // Per-scope glass switches (user 2026-12-22): each
    // scope has a switch; OFF = that scope cancels glass
    // mode entirely (solid, no glass), not fading.
    // C72 (user 2026-12-24): the 关闭标识比例 switch is
    // removed from Settings and the badge-ratio enhanced
    // item stays permanently in its original enhanced-on
    // state. Any value stored by older builds (the old
    // label read inverted, so a stored false was common)
    // is ignored and can no longer cascade into any
    // glass gate.
    static var masterEnabled: Bool {
        get { true }
        set { _ = newValue }
    }
    /// 标识玻璃 (line-badge glass plates only, C72):
    /// ON = badges use tinted system glass, OFF = solid
    /// official plates. It must never gate general
    /// buttons/cards — see generalGlassOn below.
    static var generalEnabled: Bool {
        get { (UserDefaults.standard.object(forKey: "metro-glass-general-enabled") as? Bool) ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "metro-glass-general-enabled")
              NotificationCenter.default.post(name: .glassEnabledChanged, object: nil)
              NotificationCenter.default.post(name: .glassTintChanged, object: nil) }
    }
    /// Effective 标识玻璃 (26C81 crash mitigation): forced OFF
    /// on exactly iOS 26, where the C65/C79 watchdog ips show
    /// the main thread stuck in SwiftUI Stack layout with the
    /// numerous tinted-glass badge plates in the search/list
    /// surfaces. The stored switch value is untouched, so
    /// iOS 27+ (and pre-26, which never had the glass) keep
    /// exactly the user's setting — only iOS 26 devices lose
    /// badge glass, falling back to solid official plates.
    static var badgeGlassEffective: Bool {
        generalEnabled && !isIOS26
    }
    /// The independent Muse experiment is opt-in, iOS 27+ only.
    /// A shared AppStorage key lets the TestFlight settings toggle
    /// update all badge views without restarting the application.
    static let nativeBadgeGlassTestKey = "metro-native-badge-glass-test"
    static var supportsNativeBadgeGlassTest: Bool {
        ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 27
    }

    static var queryEnabled: Bool {
        get { (UserDefaults.standard.object(forKey: "metro-glass-query-enabled") as? Bool) ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "metro-glass-query-enabled")
              NotificationCenter.default.post(name: .glassEnabledChanged, object: nil)
              NotificationCenter.default.post(name: .glassTintChanged, object: nil) }
    }
    static var homeEnabled: Bool {
        get { (UserDefaults.standard.object(forKey: "metro-glass-home-enabled") as? Bool) ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "metro-glass-home-enabled")
              NotificationCenter.default.post(name: .glassEnabledChanged, object: nil)
              NotificationCenter.default.post(name: .glassTintChanged, object: nil) }
    }
    /// General button/card glass (C72 decoupling, user
    /// 2026-12-24 搜索条件页按钮玻璃消失）: ONLY the
    /// one-tap Liquid Glass switch gates it (call sites
    /// add the iOS 26 check). The enhanced-item switches
    /// （标识比例/标识玻璃） used to be chained in here,
    /// so turning either off silently stripped glass
    /// from search-conditions buttons, the map exit X
    /// and every other general surface, contradicting
    /// the enhanced-mode copy （系统正常的玻璃保留不变）.
    static var generalGlassOn: Bool { enabled }
    /// Timetable-button glass scope: total switch + its
    /// own switch only (no badge-ratio chain, C72).
    static var queryGlassOn: Bool { enabled && queryEnabled }

    /// Exactly iOS 26 (user 2026-12-17: iOS 27 不卡、
    /// 26 以下不变）: only 26.x gets the partial-glass
    /// option below. 27+ and <26 never see it and the
    /// stored value is ignored there.
    static var isIOS26: Bool {
        ProcessInfo.processInfo.operatingSystemVersion.majorVersion == 26
    }

    /// iOS 26.5 D11 exit watchdog sampled SwiftUICore SDF rendering.
    /// On 26.x, keep the existing glass tree during lifecycle events;
    /// do not rebuild it for an app-switcher preview or on activation.
    /// Normal settings changes and iOS 27 rendering are unaffected.
    static var glassLifecycleRefreshAllowed: Bool { !isIOS26 }

    /// Partial Liquid Glass off (user 2026-12-17, iOS 26
    /// only): the welcome page is followed by a button
    /// offering to turn off PART of the glass for
    /// smoothness — the numerous small surfaces (timetable
    /// minute circles / legend dots, hundreds per page)
    /// fall back to plain tinted discs, while buttons,
    /// cards and the tab bar keep system glass. Default
    /// off (full glass, as before); reversible in
    /// Settings > Appearance > Liquid Glass (iOS 26 only).
    static var partialOff: Bool {
        get {
            (UserDefaults.standard.object(forKey: "metro-liquid-glass-partial-off") as? Bool) ?? false
        }
        set {
            UserDefaults.standard.set(newValue, forKey: "metro-liquid-glass-partial-off")
            NotificationCenter.default.post(name: .glassEnabledChanged, object: nil)
            NotificationCenter.default.post(name: .glassTintChanged, object: nil)
        }
    }

    /// Timetable minute-circle transparency (user
    /// 2026-12-20 slider, 0 = opaque … 1 = clear;
    /// 0.5 = the shipped tint alphas unchanged).
    static var timetableTransparency: CGFloat {
        get {
            if let v = UserDefaults.standard.object(
                forKey: "metro-glass-timetable-transparency") as? Double {
                return CGFloat(min(max(v, 0), 1))
            }
            return 0.5
        }
        set {
            UserDefaults.standard.set(
                Double(min(max(newValue, 0), 1)),
                forKey: "metro-glass-timetable-transparency")
            NotificationCenter.default.post(
                name: .glassTintChanged, object: nil)
        }
    }

    /// Line-badge transparency, split into three scopes
    /// (user 2026-12-21, C44): 查询 = search / line-query
    /// list badges, 主页 = ride-home badges AND the two
    /// home cards （出发/到达卡 + 四入口卡， C45 — search/
    /// cancel buttons do not follow), 地图 = map /
    /// construction-map badges and station labels (the
    /// third scope is the presumed reading of the user's
    /// 1/2/3 marks, implemented as such). Each scope
    /// persists under its own key; a scope with no stored
    /// value yet inherits the old single slider's value
    /// (metro-glass-construction-badge-transparency, or
    /// the 0.45 shipped default).
    /// Value reading (C45, matching the Liquid Glass
    /// page footnote 数值越大越不透明）: 0 = most
    /// transparent, 1 = opaque. C44 mapped it backwards
    /// (opacity 1 - 0.5 * value on the whole badge,
    /// tint diluted to 0.75), which washed the query
    /// badges out on device. The sliders change
    /// transparency ONLY — the line-colour tint
    /// strength is fixed at full colour and badge text
    /// never fades (user 2026-12-21 09:23/11:27
    /// 「改的是透明度，你不应该改染色」); see
    /// LineBadgeGlassPlate / TransferFieldsGlassCard.
    /// NOTE: the map-scope UIKit surfaces outside this
    /// file's scope (RealMapView capsule, AppDelegate
    /// station label) still apply the old
    /// 1 - 0.5 * value alpha — they need the same
    /// inversion (plate alpha 0.85 + 0.15 * value (C75))
    /// in their own batch.
    private static func badgeTransparency(
        forKey key: String
    ) -> CGFloat {
        if let v = UserDefaults.standard.object(
            forKey: key) as? Double {
            return CGFloat(min(max(v, 0), 1))
        }
        if let legacy = UserDefaults.standard.object(
            forKey: "metro-glass-construction-badge-transparency")
            as? Double {
            return CGFloat(min(max(legacy, 0), 1))
        }
        return 0.45
    }

    private static func setBadgeTransparency(
        _ value: CGFloat, forKey key: String
    ) {
        UserDefaults.standard.set(
            Double(min(max(value, 0), 1)), forKey: key)
        NotificationCenter.default.post(
            name: .glassTintChanged, object: nil)
    }

    /// 线路标识透明度（查询）: search / line-query badges.
    static var badgeQueryTransparency: CGFloat {
        get {
            badgeTransparency(
                forKey: "metro-glass-badge-query-transparency")
        }
        set {
            setBadgeTransparency(
                newValue,
                forKey: "metro-glass-badge-query-transparency")
        }
    }

    /// 主页透明度: ride-home line badges and the two
    /// home cards （出发/到达卡 + 四入口卡； search /
    /// cancel buttons do not follow). Default (C49,
    /// user 2026-12-21, superseding the C46 100%
    /// opaque / 实白 default): 0.45 = half-transparent
    /// glass when no value is stored — fresh installs
    /// and users who never moved the 主页 slider get
    /// 45%; a stored slider value is kept as-is. The
    /// legacy single-slider key does not seed this
    /// scope. Tint hue/strength unchanged — the value
    /// moves transparency only (see
    /// TransferFieldsGlassCard).
    static var badgeHomeTransparency: CGFloat {
        get {
            if let v = UserDefaults.standard.object(
                forKey: "metro-glass-badge-home-transparency")
                as? Double {
                return CGFloat(min(max(v, 0), 1))
            }
            return 0.45
        }
        set {
            setBadgeTransparency(
                newValue,
                forKey: "metro-glass-badge-home-transparency")
        }
    }

    /// 地图标识透明度: map / construction-map badges and
    /// station labels. Also mirrored into the legacy key
    /// below, which the map code outside this change
    /// (RealMapView / AppDelegate label + construction
    /// badges) still reads.
    static var badgeMapTransparency: CGFloat {
        get {
            badgeTransparency(
                forKey: "metro-glass-badge-map-transparency")
        }
        set {
            let v = min(max(newValue, 0), 1)
            UserDefaults.standard.set(
                Double(v),
                forKey: "metro-glass-badge-map-transparency")
            UserDefaults.standard.set(
                Double(v),
                forKey: "metro-glass-construction-badge-transparency")
            NotificationCenter.default.post(
                name: .glassTintChanged, object: nil)
        }
    }

    /// Legacy single-slider value, now an alias of the
    /// map scope: existing map call sites that read it
    /// (construction badges, station-label chip, station
    /// card tint) follow 地图标识透明度 unchanged.
    static var constructionBadgeTransparency: CGFloat {
        get { badgeMapTransparency }
        set { badgeMapTransparency = newValue }
    }

    /// 地图站卡透明度 (user 2026-12-22 平安里截图
    /// 「不要这么高透明度」+「能去App设置调整吗」):
    /// the station cards' own slider (geographic map
    /// + line map, same口径 since 2026-12-22),
    /// separate from 地图标识透明度 (badges/labels —
    /// that slider only moved the card plate in the
    /// narrow 0.68…1.0 range over a weak 0.35 tint,
    /// so the card stayed see-through). Same reading
    /// as the other sliders: 0 = most transparent,
    /// 1 = most solid. Default 0.60: the earlier
    /// 0.85 default over a 0.78 white tint washed
    /// the light-mode card out to solid white with
    /// no visible glass (user 2026-12-22 大学站
    /// screenshot 「卡片玻璃怎么又没了？」). A
    /// stored value is kept as-is. Transparency
    /// only: the neutral readability tint stays
    /// fixed, card text never fades (see
    /// NativeGlassCardBackground).
    static var mapStationCardTransparency: CGFloat {
        get {
            if let v = UserDefaults.standard.object(
                forKey: "metro-glass-map-station-card-transparency")
                as? Double {
                return CGFloat(min(max(v, 0), 1))
            }
            return 0.75
        }
        set {
            UserDefaults.standard.set(
                Double(min(max(newValue, 0), 1)),
                forKey: "metro-glass-map-station-card-transparency")
            NotificationCenter.default.post(
                name: .glassTintChanged, object: nil)
        }
    }

    /// Plate alpha shared by the geographic-map and
    /// line-map station cards: 0.40…0.90, default
    /// slider 0.60 → 0.70. Capped below 1 so even
    /// the slider maximum still reads as one layer
    /// of native glass, never a solid white card;
    /// the fixed neutral tint (white 0.42 / black
    /// 0.32 at the call sites) keeps text readable
    /// without washing the glass out.
    static var mapStationCardPlateAlpha: CGFloat {
        0.70 + 0.25 * mapStationCardTransparency
    }

    static func badgeTransparency(
        scope: LineBadgeScope
    ) -> CGFloat {
        switch scope {
        case .query: return badgeQueryTransparency
        case .home: return badgeHomeTransparency
        case .map: return badgeMapTransparency
        }
    }

    /// D14 iOS 26.5 process-exit watchdog sampled in SwiftUI
    /// GlassEntryView.body even after the lifecycle refresh guard.
    /// Force the existing minute-disc fallback on iOS 26.x for
    /// this compatibility build. Do not overwrite the saved user
    /// choice; iOS 27+ and earlier releases are unaffected.
    static var partialOffEffective: Bool { isIOS26 }

    /// 色调最大不透明度，可按效果调整
    /// 2026-12-04 26A11 真机反馈「改成磨砂的效果有点弱」：
    /// 上限 0.45 → 0.65 加强磨砂，基色仍中性灰/白不发黑，
    /// 0% 仍是最透（.clear + 零染色）。
    static let maxTintAlpha: CGFloat = 0.65

    /// 染色基色走中性磨砂方向（2026-12-04 用户真机反馈：
    /// 「为什么推动拉杆是深色 不应该是加透明度的模糊吗？」——
    /// 滑杆推高应更磨砂/更不透明，不是变深，与 2026-11-29
    /// 「应该是变模糊不是变深」一致）。深色模式用中性灰
    /// （不是黑），浅色模式用白；推满是磨砂材质感，不会
    /// 变近黑。
    static var tintBase: UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 0.5, alpha: 1) : .white }
    }
}

// MARK: - Glass on/off helpers (UIKit)

/// Glass button configuration, or the solid fallback when
/// Liquid Glass is switched off (ordinary filled capsule,
/// semantic colours so light/dark both read correctly).
/// Call sites keep setting image/title/cornerStyle after.
func metroGlassButtonConfiguration() -> UIButton.Configuration {
    if #available(iOS 26.0, *), GlassSettings.generalGlassOn {
        return UIButton.Configuration.glass()
    }
    var cfg = UIButton.Configuration.filled()
    cfg.baseBackgroundColor = metroWhiteCardColor
    cfg.baseForegroundColor = .label
    return cfg
}

/// Glass visual effect, or ordinary material when Liquid
/// Glass is switched off.
/// Station label chip glass: single-layer system glass
/// with a light tint (B97/B99 — untinted/heavy tint both
/// read as a solid plate over the dark map).
func metroLabelGlassEffect() -> UIVisualEffect {
    // C75: snapshot-inactive returns the same thick material
    // as glass-off, so the station-name chip keeps its light
    // tint colour in the app-switcher preview instead of
    // washing out. Callers re-apply on
    // .glassSnapshotInactiveChanged.
    if #available(iOS 26.0, *), GlassSettings.enabled,
       !GlassSnapshotState.isInactive {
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

/// Glass-off white card colour (user 2026-12-19): white
/// in light, system dark card in dark.
var metroWhiteCardColor: UIColor {
    UIColor {
        $0.userInterfaceStyle == .dark
            ? .secondarySystemGroupedBackground : .white
    }
}

/// 建设地图 line-badge glass (user 2026-12-20
/// 「液态玻璃不特别透明浅色染色不浅」): single-layer
/// system glass tinted with the line colour at 0.55
/// alpha — light tint, not pale, not particularly
/// transparent. Glass off / pre-26: thick material
/// (the caller adds the tint as the label background
/// only in that fallback).
func metroConstructionBadgeGlassEffect(
    tint: UIColor
) -> UIVisualEffect {
    // Badge glass follows the 标识玻璃 switch (C72),
    // like LineBadgeGlassPlate; general buttons do not.
    if #available(iOS 26.0, *), GlassSettings.enabled,
       GlassSettings.badgeGlassEffective,
       !GlassSnapshotState.isInactive {
        let glass = UIGlassEffect(style: .regular)
        // Tint strength FIXED at the shipped 0.55 (user
        // 2026-12-21 09:23 「改的是透明度，你不应该改
        // 染色」): 地图标识透明度 must move the badge
        // view's overall alpha, not this tint. The alpha
        // side lives with the caller (RealMapView chip),
        // outside the C45 file scope — it still applies
        // the old inverted 1 - 0.5 * badgeMapTransparency;
        // C45 reading is 0% = most transparent, so the
        // caller applies the plate alpha to the chip
        // plate only (text opaque), matching
        // LineBadgeGlassPlate's map scope (C75:
        // 0.85 + 0.15 * value).
        glass.tintColor = tint.withAlphaComponent(0.18) // 26D05 low-strength official tint over official plate (caller sets plate bg)
        return glass
    }
    return UIBlurEffect(style: .systemThickMaterial)
}

func metroGlassEffect(clear: Bool = false) -> UIVisualEffect {
    if #available(iOS 26.0, *), GlassSettings.generalGlassOn {
        return UIGlassEffect(style: clear ? .clear : .regular)
    }
    return UIBlurEffect(style: clear ? .systemThinMaterial : .systemMaterial)
}

// MARK: - 可复用的玻璃背景（全 App 通用，自动跟随滑块）

final class GlassBackgroundView: UIVisualEffectView {

    private let interactive: Bool
    // 2026-12-13 用户「都改原生」: only the Liquid Glass
    // settings preview follows the slider (it IS the slider
    // preview). Real UI surfaces (overlay search fields)
    // pass followsSlider: false and get the system's own
    // untinted .regular glass, fixed.
    private let followsSlider: Bool

    init(interactive: Bool = false, followsSlider: Bool = true) {
        self.interactive = interactive
        self.followsSlider = followsSlider
        super.init(effect: nil)
        if #available(iOS 26.0, *) {
            cornerConfiguration = .capsule()
        } else {
            clipsToBounds = true
        }
        apply(animated: false)
        // Always observe: the on/off switch posts the same
        // notification, and even fixed native-glass surfaces
        // (followsSlider: false) must fall back when it is off.
        NotificationCenter.default.addObserver(
            self, selector: #selector(refresh),
            name: .glassTintChanged, object: nil)
        // C75: tinted preview glass swaps to the solid
        // white card for the app-switcher snapshot.
        NotificationCenter.default.addObserver(
            self, selector: #selector(snapshotChanged),
            name: .glassSnapshotInactiveChanged, object: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit { NotificationCenter.default.removeObserver(self) }

    override func layoutSubviews() {
        super.layoutSubviews()
        if #unavailable(iOS 26.0) { layer.cornerRadius = bounds.height / 2 }
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        apply(animated: false)
    }

    @objc private func refresh() { apply(animated: window != nil) }

    // Non-animated: the swap must land before iOS captures
    // the background preview.
    @objc private func snapshotChanged() { apply(animated: false) }

    private func apply(animated: Bool) {
        if !GlassSettings.generalGlassOn
            || GlassSnapshotState.isInactive {
            // Glass off: white card (user 2026-12-19),
            // no grey material.
            effect = nil
            backgroundColor = metroWhiteCardColor
            contentView.backgroundColor = nil
            return
        }
        backgroundColor = nil
        if !followsSlider {
            // System native glass, untinted, fixed — the
            // slider does not touch real UI any more
            // (2026-12-13 「都改原生」).
            if #available(iOS 26.0, *) {
                let glass = UIGlassEffect(style: .regular)
                glass.isInteractive = interactive
                effect = glass
            } else {
                effect = UIBlurEffect(style: .systemUltraThinMaterial)
                contentView.backgroundColor = nil
            }
            return
        }
        let t = GlassSettings.tint
        let color = GlassSettings.tintBase.withAlphaComponent(GlassSettings.maxTintAlpha * t)

        if #available(iOS 26.0, *) {
            // 0% 时 .clear 全透明（只有模糊）；推高切 .regular，
            // 用材质本身的磨砂/不透明度 + 中性染色呈现「更磨砂」，
            // 不靠黑染色变深（与 AppDelegate.tintedGlassEffect
            // 通用面的映射一致）。
            let glass = UIGlassEffect(style: t <= 0.001 ? .clear : .regular)
            glass.isInteractive = interactive
            glass.tintColor = color
            if animated {
                UIView.animate(withDuration: 0.2) { self.effect = glass }
            } else {
                effect = glass
            }
        } else {
            // 单层材质，不再叠染色底（2026-12-17 玻璃审计）。
            effect = UIBlurEffect(style: .systemUltraThinMaterial)
            contentView.backgroundColor = nil
        }
    }
}

// MARK: - 设置页

final class LiquidGlassSettingsViewController: UIViewController {

    /// 预览背景图，传入你自己的图片；为空则用渐变
    var previewImage: UIImage?
    /// 长按预览图恢复的默认图片（内置图）；为空则长按无动作
    var bundledPreviewImage: UIImage?
    /// 本地化文案（宿主从现有 i18n 传入：more.glass / tr.search /
    /// more.glass.hint2），默认值与原文件一致。
    var localizedTitle: String = "Liquid Glass"
    var searchPlaceholder: String = "搜索"
    var footnoteText: String = "“透明”更通透，“色调”可增加不透明度，提升内容和控制项的对比度。"
    /// 预览图历史（点 ≡ 菜单按钮打开）：标题与默认图一行文案，
    /// 宿主从 i18n 传入（more.glass.history /
    /// more.glass.history.default）。
    var historyTitle: String = "预览图历史"
    var historyDefaultTitle: String = "默认图片"

    private let slider = UISlider()
    private var duoCenterConstraint: NSLayoutConstraint?
    private let previewImageView = UIImageView()

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let offset = view.duoScreenCenterOffset
        if duoCenterConstraint?.constant != offset {
            duoCenterConstraint?.constant = offset
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        title = localizedTitle
        buildUI()
        slider.value = Float(GlassSettings.tint)
    }

    private func buildUI() {
        // 整页可滚动：iPad 上预览区限宽后内容仍可能高于一屏，
        // 滑杆卡片要能滑到（2026-12-05 iPad 真机反馈：预览图
        // 铺满全屏、滑杆够不到、页面不能滑动）。iPhone 内容
        // 一屏放得下，布局与改前一致。
        let scrollView = UIScrollView()
        scrollView.alwaysBounceVertical = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)
        let contentView = UIView()
        contentView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentView)

        // 预览区
        let preview = UIView()
        preview.layer.cornerRadius = 32
        preview.clipsToBounds = true
        preview.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(preview)

        if let img = previewImage {
            previewImageView.image = img
            previewImageView.contentMode = .scaleAspectFill
            previewImageView.translatesAutoresizingMaskIntoConstraints = false
            preview.addSubview(previewImageView)
            pin(previewImageView, to: preview)
            // 点预览图换自选照片、长按恢复默认（沿用旧液态玻璃页
            // 2026-12-03/04 的行为，照片存 Application Support）。
            let tap = UITapGestureRecognizer(target: self, action: #selector(previewTapped))
            let longPress = UILongPressGestureRecognizer(target: self, action: #selector(previewLongPressed(_:)))
            tap.require(toFail: longPress)
            preview.addGestureRecognizer(tap)
            preview.addGestureRecognizer(longPress)
        } else {
            let g = GradientView()
            g.translatesAutoresizingMaskIntoConstraints = false
            preview.addSubview(g)
            pin(g, to: preview)
        }

        // 菜单按钮（圆形玻璃）
        let menuGlass = GlassBackgroundView(interactive: true)
        menuGlass.translatesAutoresizingMaskIntoConstraints = false
        let menuIcon = UIImageView(image: UIImage(systemName: "line.3.horizontal"))
        menuIcon.tintColor = .white
        menuIcon.translatesAutoresizingMaskIntoConstraints = false
        menuGlass.contentView.addSubview(menuIcon)

        // 搜索栏（胶囊玻璃）
        let searchGlass = GlassBackgroundView(interactive: true)
        searchGlass.translatesAutoresizingMaskIntoConstraints = false
        let searchIcon = UIImageView(image: UIImage(systemName: "magnifyingglass"))
        searchIcon.tintColor = .white.withAlphaComponent(0.7)
        let searchLabel = UILabel()
        searchLabel.text = searchPlaceholder
        searchLabel.font = .systemFont(ofSize: 17)
        searchLabel.textColor = .white.withAlphaComponent(0.7)
        let searchStack = UIStackView(arrangedSubviews: [searchIcon, searchLabel])
        searchStack.spacing = 8
        searchStack.alignment = .center
        searchStack.translatesAutoresizingMaskIntoConstraints = false
        searchGlass.contentView.addSubview(searchStack)

        preview.addSubview(menuGlass)
        preview.addSubview(searchGlass)
        // 点 ≡ 打开预览图历史（之前换过的照片可重新选用）。
        menuGlass.isUserInteractionEnabled = true
        menuGlass.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(menuTapped)))

        // 控制卡片（2026-12-04 按系统液态玻璃设置改紧凑：无卡内
        // 标题、无百分比，细长胶囊一行，两端图标在胶囊内）。
        let card = UIView()
        card.backgroundColor = .secondarySystemBackground
        card.layer.cornerRadius = 28
        card.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(card)

        let leftIcon = UIImageView(image: UIImage(systemName: "square.on.square"))
        let rightIcon = UIImageView(image: UIImage(systemName: "square.on.square.fill"))
        [leftIcon, rightIcon].forEach {
            $0.tintColor = .secondaryLabel
            $0.setContentHuggingPriority(.required, for: .horizontal)
        }

        slider.minimumValue = 0
        slider.maximumValue = 1
        slider.addTarget(self, action: #selector(sliderChanged), for: .valueChanged)

        let row = UIStackView(arrangedSubviews: [leftIcon, slider, rightIcon])
        row.spacing = 10
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(row)

        let footnote = UILabel()
        footnote.text = footnoteText
        footnote.font = .systemFont(ofSize: 16)
        footnote.textColor = .secondaryLabel
        footnote.numberOfLines = 0
        footnote.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(footnote)

        let g = view.safeAreaLayoutGuide
        // iPad 预览区限宽居中（2026-12-05 真机反馈：预览照片
        // 铺满全屏）；iPhone 不加上限，布局不变。宽度约束降
        // 一级优先级，让 iPad 的上限（必选）能压过它。
        let previewWidth = preview.widthAnchor.constraint(equalTo: contentView.widthAnchor, constant: -32)
        previewWidth.priority = .defaultHigh
        var constraints: [NSLayoutConstraint] = [
            scrollView.topAnchor.constraint(equalTo: g.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: g.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: g.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: g.trailingAnchor),
            contentView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),

            preview.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            preview.leadingAnchor.constraint(greaterThanOrEqualTo: contentView.leadingAnchor, constant: 16),
            preview.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -16),
            previewWidth,
            preview.heightAnchor.constraint(equalTo: preview.widthAnchor, multiplier: 0.8),

            // 演示控件按系统液态玻璃设置页比例（2026-12-04 用户「也不要这么大」：56→44）。
            menuGlass.leadingAnchor.constraint(equalTo: preview.leadingAnchor, constant: 16),
            menuGlass.bottomAnchor.constraint(equalTo: preview.bottomAnchor, constant: -16),
            menuGlass.widthAnchor.constraint(equalToConstant: 44),
            menuGlass.heightAnchor.constraint(equalToConstant: 44),
            menuIcon.centerXAnchor.constraint(equalTo: menuGlass.contentView.centerXAnchor),
            menuIcon.centerYAnchor.constraint(equalTo: menuGlass.contentView.centerYAnchor),

            searchGlass.leadingAnchor.constraint(equalTo: menuGlass.trailingAnchor, constant: 8),
            searchGlass.trailingAnchor.constraint(equalTo: preview.trailingAnchor, constant: -16),
            searchGlass.bottomAnchor.constraint(equalTo: menuGlass.bottomAnchor),
            searchGlass.heightAnchor.constraint(equalToConstant: 44),
            searchStack.leadingAnchor.constraint(equalTo: searchGlass.contentView.leadingAnchor, constant: 16),
            searchStack.centerYAnchor.constraint(equalTo: searchGlass.contentView.centerYAnchor),

            card.topAnchor.constraint(equalTo: preview.bottomAnchor, constant: 16),
            card.leadingAnchor.constraint(equalTo: preview.leadingAnchor),
            card.trailingAnchor.constraint(equalTo: preview.trailingAnchor),

            row.topAnchor.constraint(equalTo: card.topAnchor, constant: 10),
            row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -10),
            row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),

            footnote.topAnchor.constraint(equalTo: card.bottomAnchor, constant: 12),
            footnote.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 8),
            footnote.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -8),
            footnote.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -16),
        ]
        if DuoLayout.usesTopBarChrome(traitCollection) {
            constraints.append(preview.widthAnchor.constraint(lessThanOrEqualToConstant: 560))
        }
        NSLayoutConstraint.activate(constraints)
        // Duo unfolded: preview/card centre on the screen axis.
        duoCenterConstraint = preview.centerXAnchor.constraint(equalTo: contentView.centerXAnchor)
        duoCenterConstraint?.isActive = true
    }

    private func pin(_ v: UIView, to parent: UIView) {
        NSLayoutConstraint.activate([
            v.topAnchor.constraint(equalTo: parent.topAnchor),
            v.bottomAnchor.constraint(equalTo: parent.bottomAnchor),
            v.leadingAnchor.constraint(equalTo: parent.leadingAnchor),
            v.trailingAnchor.constraint(equalTo: parent.trailingAnchor),
        ])
    }

    @objc private func sliderChanged() {
        GlassSettings.tint = CGFloat(slider.value)   // 会通知所有 GlassBackgroundView
    }

    // MARK: - 自选预览照片（与旧液态玻璃页同一存储）

    private func customPreviewURL() -> URL? {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        return dir.appendingPathComponent("glass-preview-custom.jpg")
    }

    @objc private func previewTapped() {
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.filter = .images
        config.selectionLimit = 1
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = self
        present(picker, animated: true)
    }

    @objc private func previewLongPressed(_ sender: UILongPressGestureRecognizer) {
        guard sender.state == .began else { return }
        applyBundledSelection()
    }

    /// 长按 / 历史里选默认图片：删自选图，回到内置默认图片。
    private func applyBundledSelection() {
        if let url = customPreviewURL() {
            try? FileManager.default.removeItem(at: url)
        }
        UserDefaults.standard.removeObject(forKey: "glass-preview-current")
        if let bundled = bundledPreviewImage {
            previewImage = bundled
            previewImageView.image = bundled
        }
    }

    private func saveCustomPreview(_ image: UIImage) {
        // Downscale to <=1600px, JPEG 0.85 — same as the old page.
        let maxSide: CGFloat = 1600
        let scale = min(1.0, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: max(1, image.size.width * scale), height: max(1, image.size.height * scale))
        let renderer = UIGraphicsImageRenderer(size: size)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        guard let data = resized.jpegData(compressionQuality: 0.85), let url = customPreviewURL() else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard (try? data.write(to: url, options: .atomic)) != nil else { return }
        // 同时存进历史（文件名即时间戳，列表按时间倒序）。
        if let dir = historyDirURL() {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let name = "\(Int(Date().timeIntervalSince1970)).jpg"
            if (try? data.write(to: dir.appendingPathComponent(name), options: .atomic)) != nil {
                UserDefaults.standard.set(name, forKey: "glass-preview-current")
                pruneHistory()
            }
        }
        DispatchQueue.main.async { [weak self] in
            self?.previewImage = resized
            self?.previewImageView.image = resized
        }
    }

    // MARK: - 预览图历史（点 ≡ 打开）

    private func historyDirURL() -> URL? {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        return dir.appendingPathComponent("glass-preview-history", isDirectory: true)
    }

    /// 历史文件（新→旧）：文件名是选图时的时间戳。
    private func historyFiles() -> [(url: URL, date: Date)] {
        guard let dir = historyDirURL(),
              let names = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else { return [] }
        return names
            .filter { $0.hasSuffix(".jpg") }
            .sorted(by: >)
            .map { name in
                let ts = TimeInterval(name.dropLast(4)) ?? 0
                return (dir.appendingPathComponent(name), Date(timeIntervalSince1970: ts))
            }
    }

    /// 历史最多留 20 张，超出的删最旧（当前选用的不删）。
    private func pruneHistory() {
        let files = historyFiles()
        guard files.count > 20 else { return }
        let current = UserDefaults.standard.string(forKey: "glass-preview-current")
        for f in files.dropFirst(20) where f.url.lastPathComponent != current {
            try? FileManager.default.removeItem(at: f.url)
        }
    }

    private func applyHistoryFile(_ url: URL) {
        guard let data = try? Data(contentsOf: url),
              let img = UIImage(data: data),
              let custom = customPreviewURL() else { return }
        try? FileManager.default.createDirectory(at: custom.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard (try? data.write(to: custom, options: .atomic)) != nil else { return }
        UserDefaults.standard.set(url.lastPathComponent, forKey: "glass-preview-current")
        previewImage = img
        previewImageView.image = img
    }

    @objc private func menuTapped() {
        let vc = GlassPreviewHistoryViewController(style: .insetGrouped)
        vc.title = historyTitle
        vc.bundledImage = bundledPreviewImage
        vc.files = historyFiles()
        vc.currentName = UserDefaults.standard.string(forKey: "glass-preview-current")
        vc.defaultTitle = historyDefaultTitle
        vc.onSelectBundled = { [weak self] in self?.applyBundledSelection() }
        vc.onSelectFile = { [weak self] url in self?.applyHistoryFile(url) }
        let nav = UINavigationController(rootViewController: vc)
        nav.modalPresentationStyle = .pageSheet
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }
}

// 预览图历史列表：第一行是默认图片，其余是换过的照片
// （缩略图 + 时间，当前选用的带勾）。点一张即设为当前预览图。
final class GlassPreviewHistoryViewController: UITableViewController {

    var bundledImage: UIImage?
    var files: [(url: URL, date: Date)] = []
    var currentName: String?
    var defaultTitle: String = ""
    var onSelectBundled: (() -> Void)?
    var onSelectFile: ((URL) -> Void)?

    private let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            systemItem: .close, primaryAction: UIAction { [weak self] _ in
                self?.dismiss(animated: true)
            })
        tableView.rowHeight = 72
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        1 + files.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.selectionStyle = .default
        if indexPath.row == 0 {
            cell.imageView?.image = Self.thumbnail(bundledImage)
            cell.textLabel?.text = defaultTitle
            cell.detailTextLabel?.text = nil
            cell.accessoryType = currentName == nil ? .checkmark : .none
        } else {
            let f = files[indexPath.row - 1]
            cell.imageView?.image = Self.thumbnail(UIImage(contentsOfFile: f.url.path))
            cell.textLabel?.text = dateFormatter.string(from: f.date)
            cell.detailTextLabel?.text = nil
            cell.accessoryType = currentName == f.url.lastPathComponent ? .checkmark : .none
        }
        cell.imageView?.contentMode = .scaleAspectFill
        cell.imageView?.clipsToBounds = true
        cell.imageView?.layer.cornerRadius = 8
        return cell
    }

    /// 56pt 方形缩略图（中心裁切），避免整图塞进 cell。
    private static func thumbnail(_ image: UIImage?) -> UIImage? {
        guard let image = image else { return nil }
        let side: CGFloat = 56
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side))
        return renderer.image { _ in
            let scale = max(side / image.size.width, side / image.size.height)
            let w = image.size.width * scale
            let h = image.size.height * scale
            image.draw(in: CGRect(x: (side - w) / 2, y: (side - h) / 2, width: w, height: h))
        }
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.row == 0 {
            onSelectBundled?()
        } else {
            onSelectFile?(files[indexPath.row - 1].url)
        }
        dismiss(animated: true)
    }
}

// PHPicker (PhotosUI, no photo-library permission needed) for
// the custom Liquid Glass preview photo.
extension LiquidGlassSettingsViewController: PHPickerViewControllerDelegate {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard let provider = results.first?.itemProvider,
              provider.canLoadObject(ofClass: UIImage.self) else { return }
        provider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
            guard let image = object as? UIImage else { return }
            self?.saveCustomPreview(image)
        }
    }
}

// 没有预览图时的渐变占位
private final class GradientView: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }
    override init(frame: CGRect) {
        super.init(frame: frame)
        let l = layer as! CAGradientLayer
        l.colors = [UIColor.systemYellow.cgColor, UIColor.systemOrange.cgColor, UIColor.darkGray.cgColor]
        l.startPoint = CGPoint(x: 0, y: 0)
        l.endPoint = CGPoint(x: 1, y: 1)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}
