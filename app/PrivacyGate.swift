import UIKit
import ActivityKit
import CoreLocation
import UserNotifications
import Photos

// First-launch privacy gate (26H08, user: 开屏先取得隐私政策允许).
// Flow: splash -> privacy consent -> What's New (existing page) ->
// location permission -> notification permission -> main UI.
// 2026-12-16/17 (user): consent is a large-radius Liquid Glass
// card （隐私权政策提示） over a dimmed backdrop, laid out
// strictly like the Starbucks reference the user supplied —
// grey summary text with green tappable 《隐私政策》 links
// opening the full text in the card, two checkbox rows that
// must both be ticked before 同意并继续 enables, and
// 不同意，仅浏览 entering browse mode (no consent stored, no
// location/notification ask; the full policy stays in Settings).
// The old full-screen consent page is deleted — this card is the
// only first-launch privacy UI. Consent is stored as the agreed
// policy version, so a future policy bump re-asks once.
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
    private var consentChecks = [false, false]
    private var consentShowingFull = false
    private weak var consentAgreeButton: UIButton?
    private var consentCheckButtons: [UIButton] = []
    private weak var consentBodyView: UITextView?
    private var consentDark = false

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

    // MARK: - Consent page

    func presentConsent(on vc: MapViewController) {
        guard !isShowing else { return }
        host = vc
        isShowing = true
        consentChecks = [false, false]
        consentShowingFull = false
        let dark = vc.splashDarkResolved()
        consentDark = dark
        let fg: UIColor = dark ? .white : .black
        // Starbucks-style prompt (2026-12-17 user, strict
        // layout): grey body/checkbox text, dark-green policy
        // links, two checkbox rows, full-width capsule agree
        // button (grey while disabled) and a plain
        // 不同意，仅浏览 line under it — content stays
        // 轻地铁's actual policy (no third-party sharing
        // list, because there is none), and the card itself
        // is single-layer system Liquid Glass, no backing.
        let secondary: UIColor = dark ? UIColor(white: 1, alpha: 0.72)
                                      : UIColor(white: 0, alpha: 0.55)
        let linkColor = Self.consentLinkColor(dark: dark)

        let page = UIView()
        page.translatesAutoresizingMaskIntoConstraints = false
        page.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        page.overrideUserInterfaceStyle = dark ? .dark : .light

        let card = UIVisualEffectView(effect: nil)
        card.backgroundColor = .secondarySystemGroupedBackground
        card.translatesAutoresizingMaskIntoConstraints = false
        card.layer.cornerRadius = 32
        card.clipsToBounds = true
        if #available(iOS 26.0, *) {
            card.cornerConfiguration = .corners(radius: .fixed(32))
        }
        let content = card.contentView

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = t("privacy.consent.title")
        titleLabel.font = .boldSystemFont(ofSize: 26)
        titleLabel.textColor = fg
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0

        let body = UITextView()
        body.translatesAutoresizingMaskIntoConstraints = false
        body.isEditable = false
        body.isScrollEnabled = true
        body.backgroundColor = .clear
        body.textColor = secondary
        body.delegate = self
        body.linkTextAttributes = [.foregroundColor: linkColor,
                                   .underlineStyle: 0]
        body.attributedText = summaryText(fg: secondary, linkColor: linkColor)
        body.textContainerInset = .zero
        body.textContainer.lineFragmentPadding = 0
        consentBodyView = body

        // Two checkbox rows like the reference: empty rounded
        // square outline on the left, grey text (policy link
        // in green) wrapping beside it; tapping the box or
        // the text toggles that row. Both must be ticked
        // before 同意并继续 enables.
        func makeCheckRow(index: Int, key: String) -> (UIButton, UILabel) {
            let box = UIButton(type: .custom)
            box.translatesAutoresizingMaskIntoConstraints = false
            box.tag = index
            box.layer.cornerRadius = 6
            box.layer.borderWidth = 1.5
            box.layer.borderColor = secondary.withAlphaComponent(0.55).cgColor
            box.backgroundColor = .clear
            box.tintColor = .white
            box.setImage(UIImage(systemName: "checkmark",
                                 withConfiguration: UIImage.SymbolConfiguration(
                                    pointSize: 14, weight: .bold)),
                         for: .normal)
            box.imageView?.alpha = 0
            box.addTarget(self, action: #selector(consentCheckTapped(_:)),
                          for: .touchUpInside)
            box.accessibilityLabel = t(key)

            let label = UILabel()
            label.translatesAutoresizingMaskIntoConstraints = false
            label.tag = index
            label.attributedText = checkboxText(key: key, base: secondary,
                                                linkColor: linkColor)
            label.numberOfLines = 0
            label.isUserInteractionEnabled = true
            label.addGestureRecognizer(
                UITapGestureRecognizer(target: self,
                                       action: #selector(consentCheckLabelTapped(_:))))
            return (box, label)
        }
        let (checkBox1, checkLabel1) = makeCheckRow(index: 0, key: "privacy.consent.check")
        let (checkBox2, checkLabel2) = makeCheckRow(index: 1, key: "privacy.consent.check2")
        consentCheckButtons = [checkBox1, checkBox2]

        let agreeButton = UIButton(type: .system)
        agreeButton.translatesAutoresizingMaskIntoConstraints = false
        agreeButton.configuration = Self.primaryButtonConfig(
            title: t("privacy.consent.agree"), enabled: false, dark: dark)
        agreeButton.isEnabled = false
        agreeButton.addTarget(self, action: #selector(agreeTapped), for: .touchUpInside)
        consentAgreeButton = agreeButton

        let browseButton = UIButton(type: .system)
        browseButton.translatesAutoresizingMaskIntoConstraints = false
        browseButton.configuration = Self.plainButtonConfig(title: t("privacy.consent.browse"),
                                                           color: secondary)
        browseButton.addTarget(self, action: #selector(browseTapped), for: .touchUpInside)

        content.addSubview(titleLabel)
        content.addSubview(body)
        content.addSubview(checkBox1)
        content.addSubview(checkLabel1)
        content.addSubview(checkBox2)
        content.addSubview(checkLabel2)
        content.addSubview(agreeButton)
        content.addSubview(browseButton)
        page.addSubview(card)
        vc.view.addSubview(page)
        vc.view.bringSubviewToFront(page)
        // Reference proportions: card inset ~28pt from the
        // screen edges, ~32pt inner padding, generous
        // vertical rhythm (title 36 / body / checks / agree).
        NSLayoutConstraint.activate([
            page.topAnchor.constraint(equalTo: vc.view.topAnchor),
            page.leadingAnchor.constraint(equalTo: vc.view.leadingAnchor),
            page.trailingAnchor.constraint(equalTo: vc.view.trailingAnchor),
            page.bottomAnchor.constraint(equalTo: vc.view.bottomAnchor),
            card.centerXAnchor.constraint(equalTo: page.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: page.centerYAnchor),
            card.leadingAnchor.constraint(greaterThanOrEqualTo: page.leadingAnchor, constant: 28),
            card.trailingAnchor.constraint(lessThanOrEqualTo: page.trailingAnchor, constant: -28),
            card.topAnchor.constraint(greaterThanOrEqualTo: page.safeAreaLayoutGuide.topAnchor, constant: 20),
            card.bottomAnchor.constraint(lessThanOrEqualTo: page.safeAreaLayoutGuide.bottomAnchor, constant: -20),
            titleLabel.topAnchor.constraint(equalTo: content.topAnchor, constant: 36),
            titleLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 32),
            titleLabel.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -32),
            body.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 24),
            body.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 32),
            body.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -32),
            body.heightAnchor.constraint(lessThanOrEqualToConstant: 360),
            checkBox1.topAnchor.constraint(equalTo: body.bottomAnchor, constant: 30),
            checkBox1.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 32),
            checkBox1.widthAnchor.constraint(equalToConstant: 26),
            checkBox1.heightAnchor.constraint(equalToConstant: 26),
            checkLabel1.topAnchor.constraint(equalTo: checkBox1.topAnchor, constant: 1),
            checkLabel1.leadingAnchor.constraint(equalTo: checkBox1.trailingAnchor, constant: 14),
            checkLabel1.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -32),
            checkBox2.topAnchor.constraint(equalTo: checkLabel1.bottomAnchor, constant: 28),
            checkBox2.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 32),
            checkBox2.widthAnchor.constraint(equalToConstant: 26),
            checkBox2.heightAnchor.constraint(equalToConstant: 26),
            checkLabel2.topAnchor.constraint(equalTo: checkBox2.topAnchor, constant: 1),
            checkLabel2.leadingAnchor.constraint(equalTo: checkBox2.trailingAnchor, constant: 14),
            checkLabel2.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -32),
            agreeButton.topAnchor.constraint(equalTo: checkLabel2.bottomAnchor, constant: 36),
            agreeButton.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 32),
            agreeButton.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -32),
            agreeButton.heightAnchor.constraint(equalToConstant: 60),
            browseButton.topAnchor.constraint(equalTo: agreeButton.bottomAnchor, constant: 14),
            browseButton.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            browseButton.heightAnchor.constraint(equalToConstant: 44),
            browseButton.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -24)
        ])
        // Prefer the reference width; the 28pt edge insets
        // above win on narrow screens.
        let cardWidth = card.widthAnchor.constraint(equalToConstant: 520)
        cardWidth.priority = .defaultHigh
        cardWidth.isActive = true
        self.page = page
    }

    // System Liquid Glass on iOS 26+, native material below
    // (same pattern as the What's New card / tab bar glass).
    private static func glassEffect() -> UIVisualEffect {
        metroGlassEffect()
    }

    // Reference agree button: full-width capsule, light
    // grey with white bold text while disabled, deep green
    // once both boxes are ticked. Glass configuration on
    // iOS 26+ (tinted by the same colours), filled below.
    private static func primaryButtonConfig(title: String, enabled: Bool,
                                            dark: Bool) -> UIButton.Configuration {
        let green = UIColor(red: 0, green: 112.0 / 255.0, blue: 74.0 / 255.0, alpha: 1)
        let grey = dark ? UIColor(white: 1, alpha: 0.28)
                        : UIColor(white: 0.88, alpha: 1)
        var cfg: UIButton.Configuration
        if #available(iOS 26.0, *) {
            cfg = metroGlassButtonConfiguration()
        } else {
            cfg = UIButton.Configuration.filled()
        }
        cfg.baseBackgroundColor = enabled ? green : grey
        cfg.baseForegroundColor = .white
        cfg.title = title
        cfg.cornerStyle = .capsule
        cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var a = attrs
            a.font = .boldSystemFont(ofSize: 18)
            return a
        }
        return cfg
    }

    private static func consentLinkColor(dark: Bool) -> UIColor {
        dark ? UIColor(red: 0.35, green: 0.85, blue: 0.6, alpha: 1)
             : UIColor(red: 0, green: 98.0 / 255.0, blue: 65.0 / 255.0, alpha: 1)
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

    // Summary with a tappable 《隐私政策》 link (the link
    // text comes from the string table, marked with {link}).
    private func summaryText(fg: UIColor, linkColor: UIColor) -> NSAttributedString {
        let raw = t("privacy.consent.summary")
        let linkText = t("privacy.consent.link")
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 7
        let base: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 17),
            .foregroundColor: fg,
            .paragraphStyle: style
        ]
        let out = NSMutableAttributedString()
        let parts = raw.components(separatedBy: "{link}")
        for (i, part) in parts.enumerated() {
            if i > 0 {
                var attrs = base
                attrs[.foregroundColor] = linkColor
                attrs[.link] = URL(string: "metro-privacy://full")!
                out.append(NSAttributedString(string: linkText, attributes: attrs))
            }
            out.append(NSAttributedString(string: part, attributes: base))
        }
        return out
    }

    // Checkbox row text: grey, with the 《隐私政策》 part
    // in the same green as the body links (reference look).
    private func checkboxText(key: String, base: UIColor,
                              linkColor: UIColor) -> NSAttributedString {
        let raw = t(key)
        let linkText = t("privacy.consent.link")
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 5
        let baseAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 16),
            .foregroundColor: base,
            .paragraphStyle: style
        ]
        let out = NSMutableAttributedString()
        let parts = raw.components(separatedBy: linkText)
        for (i, part) in parts.enumerated() {
            if i > 0 {
                var attrs = baseAttrs
                attrs[.foregroundColor] = linkColor
                out.append(NSAttributedString(string: linkText, attributes: attrs))
            }
            out.append(NSAttributedString(string: part, attributes: baseAttrs))
        }
        return out
    }

    // Full policy text for the consent card: **bold** markup
    // honoured, same body as Settings (LegalDocView).
    private static func formattedDoc(_ raw: String, fg: UIColor) -> NSAttributedString {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 4
        style.paragraphSpacing = 10
        let out = NSMutableAttributedString()
        var bold = false
        for part in raw.components(separatedBy: "**") {
            if !part.isEmpty {
                out.append(NSAttributedString(string: part, attributes: [
                    .font: bold ? UIFont.boldSystemFont(ofSize: 15)
                                : UIFont.systemFont(ofSize: 15),
                    .foregroundColor: fg,
                    .paragraphStyle: style
                ]))
            }
            bold.toggle()
        }
        return out
    }

    @objc private func consentCheckTapped(_ sender: UIButton) {
        toggleConsentCheck(sender.tag)
    }

    @objc private func consentCheckLabelTapped(_ sender: UITapGestureRecognizer) {
        toggleConsentCheck(sender.view?.tag ?? 0)
    }

    private func toggleConsentCheck(_ index: Int) {
        guard consentChecks.indices.contains(index) else { return }
        consentChecks[index].toggle()
        refreshConsentState()
    }

    private func refreshConsentState() {
        let green = UIColor(red: 0, green: 112.0 / 255.0, blue: 74.0 / 255.0, alpha: 1)
        for (i, box) in consentCheckButtons.enumerated() {
            let on = consentChecks.indices.contains(i) && consentChecks[i]
            box.backgroundColor = on ? green : .clear
            box.layer.borderColor = (on ? green
                : UIColor(white: consentDark ? 1 : 0, alpha: 0.3)).cgColor
            box.imageView?.alpha = on ? 1 : 0
        }
        let allChecked = consentChecks.allSatisfy { $0 }
        consentAgreeButton?.isEnabled = allChecked
        consentAgreeButton?.configuration = Self.primaryButtonConfig(
            title: t("privacy.consent.agree"), enabled: allChecked, dark: consentDark)
    }

    @objc private func agreeTapped() {
        guard consentChecks.allSatisfy({ $0 }) else { return }
        UserDefaults.standard.set(Self.policyVersion, forKey: Self.versionKey)
        UserDefaults.standard.removeObject(forKey: Self.browseKey)
        firstFlowActive = true
        dismissPage()
        guard let host = host else { return }
        // Update notes next (existing native page), then permissions.
        if host.pendingWhatsNew != nil {
            host.showWhatsNewPage()
        } else {
            presentPermissions(on: host)
        }
    }

    // 不同意，仅浏览： no consent stored, no location /
    // notification ask — straight into the app in browse
    // mode. Permission-gated features keep their existing
    // on-use prompts/logic.
    @objc private func browseTapped() {
        UserDefaults.standard.set(Self.policyVersion, forKey: Self.browseKey)
        firstFlowActive = false
        UserDefaults.standard.set(true, forKey: "metro-locAsked")
        dismissPage()
        guard let host = host else { return }
        host.updateSideBarLayout()
        host.updatePillVisibility()
        host.presentNativeTransferIfNeeded()
        host.checkNewServiceNotices()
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
        doneCfg.baseBackgroundColor = .systemBlue
        doneCfg.baseForegroundColor = .white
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
        liveEnableButton?.isHidden = Self.liveActivityStatusKey() != "privacy.perm.liveOff"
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
        consentAgreeButton = nil
        consentCheckButtons = []
        consentBodyView = nil
    }
}

// 《隐私政策》 link in the consent summary: swap the card
// body to the full policy text (same text as Settings).
extension PrivacyGate: UITextViewDelegate {
    func textView(_ textView: UITextView,
                  shouldInteractWith URL: URL,
                  in characterRange: NSRange,
                  interaction: UITextItemInteraction) -> Bool {
        guard URL.scheme == "metro-privacy" else { return true }
        if consentShowingFull {
            consentShowingFull = false
            textView.attributedText = summaryText(
                fg: consentDark ? UIColor(white: 1, alpha: 0.72) : UIColor(white: 0, alpha: 0.55),
                linkColor: Self.consentLinkColor(dark: consentDark))
        } else {
            consentShowingFull = true
            textView.attributedText = Self.formattedDoc(
                t("privacy.body"), fg: consentDark ? .white : .black)
        }
        textView.setContentOffset(.zero, animated: false)
        return false
    }
}
