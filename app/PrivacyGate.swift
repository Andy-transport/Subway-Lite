import UIKit
import SwiftUI
import ActivityKit
import CoreLocation
import UserNotifications
import Photos

// First-launch privacy gate (26H08, user: 开屏先取得隐私政策允许).
// Flow: splash -> privacy consent -> What's New (existing page) ->
// location permission -> notification permission -> main UI.
// 2026-12-27 (user, next batch): consent is a NATIVE SwiftUI
// sheet (UIHostingController + system sheet presentation),
// replacing the hand-built Liquid Glass card that mimicked an
// alert. Long legal copy with tappable links does not fit a
// native alert (plain text, no links), so sheet by content:
// fixed header (title, not scrollable), scrollable summary
// with blue 《用户协议》/《隐私政策》 links pushing the
// in-app on-device full texts (agreement.body / privacy.body,
// same as Settings), fixed bottom 不同意 / 同意并继续 row.
// The sheet cannot be dragged or swiped away (single large
// detent, no grabber, isModalInPresentation); 不同意 stays on
// the sheet and never enters the main UI. Copy unchanged.
// Consent is stored as the agreed policy version, so a future
// policy bump re-asks once.
final class PrivacyGate: NSObject {
    static let shared = PrivacyGate()
    static let policyVersion = "2026-12-08"
    private static let versionKey = "metro-privacyPolicyVersion"
    private static let browseKey = "metro-privacyBrowseOnlyVersion"

    private(set) var isShowing = false
    // True from the moment consent is agreed in this launch until the
    // permission step finishes; dismissWhatsNewPage checks it to route
    // into the permission page instead of revealing the app.
    private(set) var firstFlowActive = false

    private weak var host: MapViewController?
    private var page: UIView?
    private var statusTimer: Timer?
    private var locStatusLabel: UILabel?
    private var notifStatusLabel: UILabel?
    private var locEnableButton: UIButton?
    private var notifEnableButton: UIButton?
    private var liveStatusLabel: UILabel?
    private var liveEnableButton: UIButton?
    private var photoStatusLabel: UILabel?
    private var photoEnableButton: UIButton?
    private weak var consentVC: UIViewController?

    func needsConsent() -> Bool {
        if UserDefaults.standard.string(forKey: Self.versionKey) == Self.policyVersion {
            return false
        }
        // Browse-only choice for this policy version: do not
        // re-ask every launch; a policy bump re-asks once.
        return UserDefaults.standard.string(forKey: Self.browseKey) != Self.policyVersion
    }

    var browseOnly: Bool {
        UserDefaults.standard.string(forKey: Self.browseKey) == Self.policyVersion
            && UserDefaults.standard.string(forKey: Self.versionKey) != Self.policyVersion
    }

    private func t(_ key: String) -> String {
        SettingsStrings.t(key, lang: SettingsLanguage.systemLanguage())
    }

    // MARK: - Consent sheet (native SwiftUI sheet)

    func presentConsent(on vc: MapViewController) {
        guard !isShowing else { return }
        host = vc
        isShowing = true
        let view = PrivacyConsentSheetView(
            lang: SettingsLanguage.systemLanguage(),
            onAgree: { [weak self] in self?.agreeTapped() },
            onDisagree: { [weak self] in self?.disagreeTapped() })
        let sheet = UIHostingController(rootView: view)
        sheet.modalPresentationStyle = .pageSheet
        // 弹窗上面不滑动： no swipe-to-dismiss, no drag
        // between detents — one fixed large detent, no
        // grabber. Only the body text scrolls; the header
        // and bottom buttons are fixed in the SwiftUI view.
        sheet.isModalInPresentation = true
        if let presentation = sheet.sheetPresentationController {
            presentation.detents = [.large()]
            presentation.prefersGrabberVisible = false
            presentation.prefersScrollingExpandsWhenScrolledToEdge = false
        }
        sheet.overrideUserInterfaceStyle =
            vc.splashDarkResolved() ? .dark : .light
        consentVC = sheet
        vc.present(sheet, animated: true)
    }

    private static func plainButtonConfig(title: String, color: UIColor) -> UIButton.Configuration {
        var cfg = UIButton.Configuration.plain()
        cfg.title = title
        cfg.baseForegroundColor = color
        cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var a = attrs
            a.font = .systemFont(ofSize: 17)
            return a
        }
        return cfg
    }

    private func agreeTapped() {
        UserDefaults.standard.set(Self.policyVersion, forKey: Self.versionKey)
        UserDefaults.standard.removeObject(forKey: Self.browseKey)
        firstFlowActive = true
        let proceed = { [weak self] in
            guard let self = self, let host = self.host else { return }
            // Update notes next (existing native page), then permissions.
            if host.pendingWhatsNew != nil {
                host.showWhatsNewPage()
            } else {
                self.presentPermissions(on: host)
            }
        }
        if let sheet = consentVC {
            consentVC = nil
            isShowing = false
            sheet.dismiss(animated: true, completion: proceed)
        } else {
            dismissPage()
            proceed()
        }
    }

    // 不同意： stay on the consent sheet — no consent stored
    // and the main UI is not entered. The user can read the
    // full agreement / policy via the links, or agree.
    private func disagreeTapped() {
    }

    // MARK: - Permission page (location, then notifications)

    func presentPermissions(on vc: MapViewController) {
        host = vc
        // Skip entirely when both are already decided — never re-prompt.
        let locDecided = CLLocationManager.authorizationStatus() != .notDetermined
        let photoDecided = PHPhotoLibrary.authorizationStatus(for: .addOnly) != .notDetermined
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                guard let self = self else { return }
                let notifDecided = settings.authorizationStatus != .notDetermined
                if locDecided && notifDecided && photoDecided {
                    self.finishFirstFlow()
                } else {
                    self.showPermissionPage(on: vc)
                }
            }
        }
    }

    private func showPermissionPage(on vc: MapViewController) {
        guard !isShowing else { return }
        isShowing = true
        let dark = vc.splashDarkResolved()
        let page = makePage(dark: dark)
        page.overrideUserInterfaceStyle = dark ? .dark : .light
        let fg: UIColor = dark ? .white : .black
        let secondary: UIColor = dark ? UIColor(white: 1, alpha: 0.66)
                                      : UIColor(white: 0, alpha: 0.58)

        // Scrollable, centred column (max 680pt on iPad/Duo)
        // so long descriptions, large text and small screens
        // never push the buttons off-screen.
        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.alwaysBounceVertical = true
        let content = UIView()
        content.translatesAutoresizingMaskIntoConstraints = false
        let column = UIView()
        column.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(content)
        content.addSubview(column)
        page.addSubview(scroll)

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = t("privacy.perm.title")
        titleLabel.font = UIFontMetrics(forTextStyle: .largeTitle)
            .scaledFont(for: .boldSystemFont(ofSize: 32))
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = fg
        titleLabel.numberOfLines = 0

        let subtitleLabel = UILabel()
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        // Duo has no Dynamic Island (user 2026-12-18): the
        // permission copy must not promise one there — the
        // trip surface is the lock-screen Live Activity plus
        // the in-app route-detail trip bar.
        let duoNoIsland = DuoLayout.isDuoWindow
        subtitleLabel.text = t(duoNoIsland
            ? "privacy.perm.subtitle.duo"
            : "privacy.perm.subtitle")
        subtitleLabel.font = .preferredFont(forTextStyle: .body)
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.textColor = secondary
        subtitleLabel.numberOfLines = 0

        // One native single-layer Liquid Glass card per
        // permission (no backing/tint layer under the glass;
        // ordinary material when glass is off / pre-iOS 26).
        func makeRow(icon: String, color: UIColor, titleKey: String,
                     descKey: String, action: Selector)
            -> (UIView, UILabel, UIButton) {
            let card = UIVisualEffectView(effect: nil)
        card.backgroundColor = .secondarySystemGroupedBackground
            card.translatesAutoresizingMaskIntoConstraints = false
            card.layer.cornerRadius = 24
            card.clipsToBounds = true
            if #available(iOS 26.0, *) {
                card.cornerConfiguration = .corners(radius: .fixed(24))
            }
            let inner = card.contentView

            let iconView = UIImageView(image: UIImage(
                systemName: icon,
                withConfiguration: UIImage.SymbolConfiguration(
                    pointSize: 21, weight: .semibold)))
            iconView.translatesAutoresizingMaskIntoConstraints = false
            iconView.tintColor = color
            iconView.contentMode = .center
            iconView.backgroundColor = color.withAlphaComponent(0.16)
            iconView.layer.cornerRadius = 22
            iconView.clipsToBounds = true

            let name = UILabel()
            name.translatesAutoresizingMaskIntoConstraints = false
            name.text = t(titleKey)
            name.font = UIFontMetrics(forTextStyle: .headline)
                .scaledFont(for: .boldSystemFont(ofSize: 18))
            name.adjustsFontForContentSizeCategory = true
            name.textColor = fg
            name.numberOfLines = 0

            let desc = UILabel()
            desc.translatesAutoresizingMaskIntoConstraints = false
            desc.text = t(descKey)
            desc.font = .preferredFont(forTextStyle: .subheadline)
            desc.adjustsFontForContentSizeCategory = true
            desc.textColor = secondary
            desc.numberOfLines = 0

            let status = UILabel()
            status.translatesAutoresizingMaskIntoConstraints = false
            status.font = UIFontMetrics(forTextStyle: .subheadline)
                .scaledFont(for: .systemFont(ofSize: 14, weight: .semibold))
            status.adjustsFontForContentSizeCategory = true
            status.textColor = secondary
            status.numberOfLines = 0

            let enable = UIButton(type: .system)
            enable.translatesAutoresizingMaskIntoConstraints = false
            var cfg = metroGlassButtonConfiguration()
            cfg.title = t("privacy.perm.enable")
            cfg.cornerStyle = .capsule
            cfg.baseForegroundColor = .systemBlue
            cfg.contentInsets = NSDirectionalEdgeInsets(
                top: 8, leading: 18, bottom: 8, trailing: 18)
            cfg.titleTextAttributesTransformer =
                UIConfigurationTextAttributesTransformer { attrs in
                    var a = attrs
                    a.font = .boldSystemFont(ofSize: 15)
                    return a
                }
            enable.configuration = cfg
            enable.accessibilityLabel =
                t(titleKey) + " " + t("privacy.perm.enable")
            enable.addTarget(self, action: action, for: .touchUpInside)

            inner.addSubview(iconView)
            inner.addSubview(name)
            inner.addSubview(desc)
            inner.addSubview(status)
            inner.addSubview(enable)
            NSLayoutConstraint.activate([
                iconView.topAnchor.constraint(equalTo: inner.topAnchor, constant: 18),
                iconView.leadingAnchor.constraint(equalTo: inner.leadingAnchor, constant: 18),
                iconView.widthAnchor.constraint(equalToConstant: 44),
                iconView.heightAnchor.constraint(equalToConstant: 44),
                name.topAnchor.constraint(equalTo: inner.topAnchor, constant: 20),
                name.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 14),
                name.trailingAnchor.constraint(equalTo: inner.trailingAnchor, constant: -18),
                desc.topAnchor.constraint(equalTo: name.bottomAnchor, constant: 6),
                desc.leadingAnchor.constraint(equalTo: name.leadingAnchor),
                desc.trailingAnchor.constraint(equalTo: inner.trailingAnchor, constant: -18),
                status.topAnchor.constraint(equalTo: desc.bottomAnchor, constant: 12),
                status.leadingAnchor.constraint(equalTo: name.leadingAnchor),
                status.trailingAnchor.constraint(
                    lessThanOrEqualTo: enable.leadingAnchor, constant: -12),
                status.heightAnchor.constraint(greaterThanOrEqualToConstant: 38),
                enable.trailingAnchor.constraint(equalTo: inner.trailingAnchor, constant: -18),
                enable.centerYAnchor.constraint(equalTo: status.centerYAnchor),
                enable.heightAnchor.constraint(greaterThanOrEqualToConstant: 38),
                status.bottomAnchor.constraint(equalTo: inner.bottomAnchor, constant: -18)
            ])
            return (card, status, enable)
        }

        let (locRow, locStatus, locEnable) = makeRow(
            icon: "location.fill", color: .systemBlue,
            titleKey: "more.loc", descKey: "privacy.perm.locDesc",
            action: #selector(enableLocationTapped))
        let (notifRow, notifStatus, notifEnable) = makeRow(
            icon: "bell.badge.fill", color: .systemOrange,
            titleKey: "privacy.perm.notif", descKey: "privacy.perm.notifDesc",
            action: #selector(enableNotifTapped))
        // Live Activity: no system prompt exists — the row
        // reads ActivityAuthorizationInfo live and its button
        // opens this app's system Settings page (where the
        // 实时活动 toggle lives). Duo has no Dynamic Island
        // (user 2026-12-18), so its title/desc name only the
        // lock-screen trip surface, never the island.
        let (liveRow, liveStatus, liveEnable) = makeRow(
            icon: "dot.radiowaves.left.and.right", color: .systemPurple,
            titleKey: duoNoIsland
                ? "privacy.perm.live.duo" : "privacy.perm.live",
            descKey: duoNoIsland
                ? "privacy.perm.liveDesc.duo" : "privacy.perm.liveDesc",
            action: #selector(enableLiveTapped))
        let (photoRow, photoStatus, photoEnable) = makeRow(
            icon: "photo.on.rectangle.angled", color: .systemPink,
            titleKey: "privacy.perm.photo", descKey: "privacy.perm.photoDesc",
            action: #selector(enablePhotoTapped))
        photoStatusLabel = photoStatus
        photoEnableButton = photoEnable
        locStatusLabel = locStatus
        notifStatusLabel = notifStatus
        locEnableButton = locEnable
        notifEnableButton = notifEnable
        liveStatusLabel = liveStatus
        liveEnableButton = liveEnable

        let doneButton = UIButton(type: .system)
        doneButton.translatesAutoresizingMaskIntoConstraints = false
        var doneCfg = metroGlassButtonConfiguration()
        doneCfg.title = t("privacy.perm.done")
        doneCfg.cornerStyle = .capsule
        // Glass ignores baseBackgroundColor, so white
        // text vanished on light glass (2026-12-22):
        // blue text reads on the glass in both modes.
        doneCfg.baseForegroundColor = .systemBlue
        doneCfg.titleTextAttributesTransformer =
            UIConfigurationTextAttributesTransformer { attrs in
                var a = attrs
                a.font = .boldSystemFont(ofSize: 18)
                return a
            }
        doneButton.configuration = doneCfg
        doneButton.addTarget(self, action: #selector(finishTapped),
                             for: .touchUpInside)

        let laterButton = UIButton(type: .system)
        laterButton.translatesAutoresizingMaskIntoConstraints = false
        laterButton.configuration = Self.plainButtonConfig(
            title: t("privacy.perm.later"), color: secondary)
        laterButton.addTarget(self, action: #selector(finishTapped),
                              for: .touchUpInside)

        column.addSubview(titleLabel)
        column.addSubview(subtitleLabel)
        column.addSubview(locRow)
        column.addSubview(notifRow)
        column.addSubview(liveRow)
        column.addSubview(photoRow)
        column.addSubview(doneButton)
        column.addSubview(laterButton)
        vc.view.addSubview(page)
        vc.view.bringSubviewToFront(page)
        NSLayoutConstraint.activate([
            page.topAnchor.constraint(equalTo: vc.view.topAnchor),
            page.leadingAnchor.constraint(equalTo: vc.view.leadingAnchor),
            page.trailingAnchor.constraint(equalTo: vc.view.trailingAnchor),
            page.bottomAnchor.constraint(equalTo: vc.view.bottomAnchor),
            scroll.topAnchor.constraint(equalTo: page.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: page.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: page.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: page.bottomAnchor),
            content.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            content.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            content.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            content.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
            column.topAnchor.constraint(equalTo: content.topAnchor),
            column.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            column.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            column.leadingAnchor.constraint(
                greaterThanOrEqualTo: content.leadingAnchor, constant: 20),
            column.trailingAnchor.constraint(
                lessThanOrEqualTo: content.trailingAnchor, constant: -20),
            column.widthAnchor.constraint(lessThanOrEqualToConstant: 680),
            titleLabel.topAnchor.constraint(
                equalTo: column.safeAreaLayoutGuide.topAnchor, constant: 28),
            titleLabel.leadingAnchor.constraint(equalTo: column.leadingAnchor),
            titleLabel.trailingAnchor.constraint(equalTo: column.trailingAnchor),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 8),
            subtitleLabel.leadingAnchor.constraint(equalTo: column.leadingAnchor),
            subtitleLabel.trailingAnchor.constraint(equalTo: column.trailingAnchor),
            locRow.topAnchor.constraint(equalTo: subtitleLabel.bottomAnchor, constant: 24),
            locRow.leadingAnchor.constraint(equalTo: column.leadingAnchor),
            locRow.trailingAnchor.constraint(equalTo: column.trailingAnchor),
            notifRow.topAnchor.constraint(equalTo: locRow.bottomAnchor, constant: 16),
            notifRow.leadingAnchor.constraint(equalTo: column.leadingAnchor),
            notifRow.trailingAnchor.constraint(equalTo: column.trailingAnchor),
            liveRow.topAnchor.constraint(equalTo: notifRow.bottomAnchor, constant: 16),
            liveRow.leadingAnchor.constraint(equalTo: column.leadingAnchor),
            liveRow.trailingAnchor.constraint(equalTo: column.trailingAnchor),
            photoRow.topAnchor.constraint(equalTo: liveRow.bottomAnchor, constant: 16),
            photoRow.leadingAnchor.constraint(equalTo: column.leadingAnchor),
            photoRow.trailingAnchor.constraint(equalTo: column.trailingAnchor),
            doneButton.topAnchor.constraint(equalTo: photoRow.bottomAnchor, constant: 28),
            doneButton.leadingAnchor.constraint(equalTo: column.leadingAnchor),
            doneButton.trailingAnchor.constraint(equalTo: column.trailingAnchor),
            doneButton.heightAnchor.constraint(equalToConstant: 58),
            laterButton.topAnchor.constraint(equalTo: doneButton.bottomAnchor, constant: 8),
            laterButton.centerXAnchor.constraint(equalTo: column.centerXAnchor),
            laterButton.heightAnchor.constraint(equalToConstant: 44),
            laterButton.bottomAnchor.constraint(
                equalTo: column.safeAreaLayoutGuide.bottomAnchor, constant: -16)
        ])
        // Prefer full column width; the 680pt cap above wins
        // on iPad/Duo.
        let columnWidth = column.widthAnchor.constraint(
            equalTo: content.widthAnchor, constant: -40)
        columnWidth.priority = .defaultHigh
        columnWidth.isActive = true
        self.page = page
        refreshStatuses()
        // The location prompt has no completion callback reachable from
        // here (the delegate is the host), so poll the live system
        // status while this page is up — the same source the Settings
        // rows read, so the two never disagree.
        statusTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.refreshStatuses()
        }
    }

    @objc private func enableLocationTapped() {
        host?.requestLocationPermission()
    }

    @objc private func enableNotifTapped() {
        host?.requestTripNotificationPermission()
    }

    @objc private func enablePhotoTapped() {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { [weak self] _ in
            DispatchQueue.main.async { self?.refreshStatuses() }
        }
    }

    @objc private func enableLiveTapped() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    // Real system state, never guessed: iOS 16.1+ reads
    // ActivityAuthorizationInfo; below that Live Activities
    // do not exist. Devices without Dynamic Island still
    // show the activity on the lock screen — the desc text
    // says so; there is no public API to detect the island.
    static func liveActivityStatusKey() -> String {
        if #available(iOS 16.1, *) {
            return ActivityAuthorizationInfo().areActivitiesEnabled
                ? "privacy.perm.liveOn" : "privacy.perm.liveOff"
        }
        return "privacy.perm.liveUnsupported"
    }

    private func refreshStatuses() {
        liveStatusLabel?.text = t(Self.liveActivityStatusKey())
        liveStatusLabel?.textColor =
            Self.liveActivityStatusKey() == "privacy.perm.liveOn"
            ? .systemGreen : .secondaryLabel
        // Always show the button aligned with other rows
        // (2026-12-22): it opens system Settings either way.
        liveEnableButton?.isHidden = false
        switch PHPhotoLibrary.authorizationStatus(for: .addOnly) {
        case .authorized, .limited:
            photoStatusLabel?.text = t("more.loc.granted")
            photoStatusLabel?.textColor = .systemGreen
            photoEnableButton?.isHidden = true
        case .denied:
            photoStatusLabel?.text = t("more.loc.denied")
            photoStatusLabel?.textColor = .systemRed
            photoEnableButton?.isHidden = true
        case .restricted:
            photoStatusLabel?.text = t("more.loc.restricted")
            photoStatusLabel?.textColor = .systemRed
            photoEnableButton?.isHidden = true
        default:
            photoStatusLabel?.text = t("more.loc.unknown")
            photoStatusLabel?.textColor = .secondaryLabel
            photoEnableButton?.isHidden = false
        }
        switch CLLocationManager.authorizationStatus() {
        case .authorizedWhenInUse, .authorizedAlways:
            locStatusLabel?.text = t("more.loc.granted")
            locStatusLabel?.textColor = .systemGreen
            locEnableButton?.isHidden = true
        case .denied:
            locStatusLabel?.text = t("more.loc.denied")
            locStatusLabel?.textColor = .systemRed
            locEnableButton?.isHidden = true
        case .restricted:
            locStatusLabel?.text = t("more.loc.restricted")
            locStatusLabel?.textColor = .systemRed
            locEnableButton?.isHidden = true
        default:
            locStatusLabel?.text = t("more.loc.unknown")
            locStatusLabel?.textColor = .secondaryLabel
            locEnableButton?.isHidden = false
        }
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                guard let self = self else { return }
                switch settings.authorizationStatus {
                case .authorized, .provisional, .ephemeral:
                    self.notifStatusLabel?.text = self.t("more.loc.granted")
                    self.notifStatusLabel?.textColor = .systemGreen
                    self.notifEnableButton?.isHidden = true
                case .denied:
                    self.notifStatusLabel?.text = self.t("more.loc.denied")
                    self.notifStatusLabel?.textColor = .systemRed
                    self.notifEnableButton?.isHidden = true
                default:
                    self.notifStatusLabel?.text = self.t("more.loc.unknown")
                    self.notifStatusLabel?.textColor = .secondaryLabel
                    self.notifEnableButton?.isHidden = false
                }
            }
        }
    }

    @objc private func finishTapped() {
        finishFirstFlow()
    }

    // Permission step done (or skipped): spend the one first-launch
    // location ask so requestFirstLaunchLocation does not prompt again
    // right after a skip, then reveal the app.
    private func finishFirstFlow() {
        firstFlowActive = false
        UserDefaults.standard.set(true, forKey: "metro-locAsked")
        dismissPage()
        guard let host = host else { return }
        host.updateSideBarLayout()
        host.updatePillVisibility()
        host.presentNativeTransferIfNeeded()
        host.presentNativeStationsSearchIfNeeded()
        host.presentNativeNotesIfNeeded()
        host.presentNativeRealMapIfNeeded()
        host.presentNativeSettingsIfNeeded()
        host.checkNewServiceNotices()
    }

    // MARK: - Shared

    private func makePage(dark: Bool) -> UIView {
        let page = UIView()
        page.translatesAutoresizingMaskIntoConstraints = false
        page.backgroundColor = dark ? .black : UIColor(red: 242.0 / 255.0, green: 242.0 / 255.0, blue: 247.0 / 255.0, alpha: 1)
        return page
    }

    private func dismissPage() {
        statusTimer?.invalidate()
        statusTimer = nil
        page?.removeFromSuperview()
        page = nil
        isShowing = false
        locStatusLabel = nil
        notifStatusLabel = nil
        locEnableButton = nil
        notifEnableButton = nil
        liveStatusLabel = nil
        liveEnableButton = nil
        photoStatusLabel = nil
        photoEnableButton = nil
    }
}

// MARK: - Native consent sheet (SwiftUI)

/// First-launch 用户协议和隐私条款 as a native sheet:
/// fixed title header (never scrolls), scrollable summary
/// whose 《用户协议》/《隐私政策》 links push the in-app
/// on-device full texts, fixed bottom button row.
struct PrivacyConsentSheetView: View {
    let lang: SettingsLanguage
    let onAgree: () -> Void
    let onDisagree: () -> Void
    @State private var doc: Doc?

    enum Doc: String, Identifiable {
        case agreement, privacy
        var id: String { rawValue }
        var bodyKey: String {
            self == .agreement ? "agreement.body" : "privacy.body"
        }
        var linkKey: String {
            self == .agreement
                ? "privacy.consent.agreementLink" : "privacy.consent.link"
        }
    }

    private func t(_ key: String) -> String {
        SettingsStrings.t(key, lang: lang)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Fixed header: outside the ScrollView, so
                // the top of the popup never slides.
                Text(t("privacy.consent.title"))
                    .font(.title2.weight(.bold))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 20)
                    .padding(.top, 24)
                    .padding(.bottom, 16)
                Divider()
                ScrollView {
                    Text(summaryText)
                        .font(.body)
                        .lineSpacing(6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 16)
                }
                Divider()
                HStack(spacing: 12) {
                    Button(t("privacy.consent.disagree")) { onDisagree() }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                        .frame(maxWidth: .infinity)
                    Button(t("privacy.consent.agree")) { onAgree() }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
            }
            .toolbar(.hidden, for: .navigationBar)
            // isPresented form: item: needs iOS 17, app
            // floor is iOS 16.
            .navigationDestination(isPresented: Binding(
                get: { doc != nil },
                set: { if !$0 { doc = nil } })) {
                PrivacyConsentDocView(
                    title: t((doc ?? .privacy).linkKey),
                    bodyText: t((doc ?? .privacy).bodyKey))
            }
        }
        .environment(\.openURL, OpenURLAction { url in
            switch url.host {
            case "agreement": doc = .agreement
            case "privacy": doc = .privacy
            default: return .discarded
            }
            return .handled
        })
        .interactiveDismissDisabled(true)
    }

    // Summary copy verbatim from the string table, with the
    // {agreement} / {privacy} markers turned into tappable
    // links that push the full on-device texts.
    private var summaryText: AttributedString {
        let links: [(marker: String, text: String, url: String)] = [
            ("{agreement}", t("privacy.consent.agreementLink"),
             "metro-privacy://agreement"),
            ("{privacy}", t("privacy.consent.link"),
             "metro-privacy://privacy")
        ]
        var out = AttributedString()
        var rest = t("privacy.consent.summary")[...]
        while !rest.isEmpty {
            var nearest: (range: Range<String.Index>, link: (marker: String, text: String, url: String))?
            for link in links {
                if let r = rest.range(of: link.marker),
                   nearest == nil || r.lowerBound < nearest!.range.lowerBound {
                    nearest = (r, link)
                }
            }
            guard let hit = nearest else {
                out += AttributedString(String(rest))
                break
            }
            if hit.range.lowerBound > rest.startIndex {
                out += AttributedString(
                    String(rest[..<hit.range.lowerBound]))
            }
            var linkText = AttributedString(hit.link.text)
            linkText.link = URL(string: hit.link.url)
            out += linkText
            rest = rest[hit.range.upperBound...]
        }
        return out
    }
}

/// Full agreement / privacy text page pushed inside the
/// consent sheet — the same on-device bodies as Settings
/// (agreement.body / privacy.body), **bold** markup honoured.
struct PrivacyConsentDocView: View {
    let title: String
    let bodyText: String

    private var blocks: [String] {
        bodyText.components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private func richText(_ s: String) -> Text {
        var result = Text("")
        var bold = false
        for part in s.components(separatedBy: "**") {
            if !part.isEmpty {
                result = result + Text(part)
                    .fontWeight(bold ? .bold : .regular)
            }
            bold.toggle()
        }
        return result
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(blocks.indices, id: \.self) { i in
                    richText(blocks[i])
                        .font(.body)
                        .lineSpacing(5)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
