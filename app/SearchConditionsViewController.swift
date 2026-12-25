import UIKit

// Search Conditions screen. Layout per user reference image
// (2026-12-17): sectioned cards — 查询模式 (出发/到达 large cards),
// 出发时间 card (old-style always-visible wheel DatePicker),
// 特殊查询 (首班车/末班车 cards), 支付方式 pill, 避开出站换乘
// switch row, bottom 现在出发 + 完成.
// Colours: system background, city accent for selection/primary.
// EVERY button is single-layer system Liquid Glass (2026-12-17
// user: 按钮都是液态玻璃效果）: mode/special cards untinted,
// selected card accent-tinted glass (not solid fill),
// payment capsules glass (selected accent-tinted), 现在出发
// untinted glass, 完成 accent-tinted glass. No backing under
// any glass. Glass off / below iOS 26: ordinary material, and
// selected/primary fall back to solid accent. Light mode: the
// accent tint is deepened and on-accent text flips by luminance
// so tinted glass over a white page stays readable.
// Behaviour unchanged: 完成 passes {mode,date,time,payment,avoidOut};
// 现在出发 same plus now:true; back dismisses without applying.
// Payment never changes fares (no verified card/cash discount).
final class SearchConditionsViewController: UIViewController {

    var labels: [String: String] = [:]
    var accent: UIColor = .systemBlue
    var initialMode: String = "depart"
    var initialDate: Date = Date()
    var initialPayment: String = "cash"
    var initialAvoidOut: Bool = false
    var localeIdentifier: String = "zh_CN"
    var onDone: (([String: Any]) -> Void)?

    private var mode: String = "depart"
    private var payment: String = "cash"
    private var avoidOut: Bool = false
    private var picker: UIDatePicker!
    private var pickerWrap: UIView!
    private var scrollView: UIScrollView!
    private var pickerHeightConstraint: NSLayoutConstraint!
    private var timeTitleLabel: UILabel!
    private var avoidOutSwitch: UISwitch!
    private var modeCards: [String: CardButton] = [:]
    private var duoCenterConstraints: [NSLayoutConstraint] = []
    private var padColumnCapConstraints: [NSLayoutConstraint] = []
    private var payButtons: [String: UIButton] = [:]
    private var nowButton: UIButton!
    private var doneButton: UIButton!
    /// C72 top-clipping fix: initial scroll offset is
    /// pinned once after first layout (see viewDidLayoutSubviews).
    private var didPinInitialScrollOffset = false

    private func L(_ key: String) -> String { labels[key] ?? key }

    private static func luminance(of color: UIColor) -> CGFloat {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard color.getRed(&r, green: &g, blue: &b, alpha: &a) else { return 0 }
        func lin(_ c: CGFloat) -> CGFloat {
            c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
    }
    private func adaptiveAccentTint() -> UIColor {
        UIColor { [accent] trait in
            let base = accent.resolvedColor(with: trait)
            guard trait.userInterfaceStyle == .light,
                  Self.luminance(of: base) > 0.35 else { return base }
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            guard base.getRed(&r, green: &g, blue: &b, alpha: &a) else { return base }
            return UIColor(red: r * 0.55, green: g * 0.55, blue: b * 0.55, alpha: a)
        }
    }

    // True when real Liquid Glass is in effect (iOS 26+ and
    // the one-tap Liquid Glass switch is on). C72: ONLY
    // that total switch gates this page's buttons — the
    // 标识比例/标识玻璃 enhanced switches must not chain
    // in (they stripped this page's glass on 2026-12-24
    // while the total switch was on).
    static var glassActive: Bool {
        if #available(iOS 26.0, *) {
            // C75: snapshot-inactive renders the solid
            // fallbacks (selected card / payment / 完成
            // keep their accent colour in the preview).
            return GlassSettings.enabled
                && !GlassSnapshotState.isInactive
        }
        return false
    }
    // Button configuration honouring the snapshot fallback:
    // metroGlassButtonConfiguration() itself stays glass
    // (AppDelegate callers cannot re-apply on restore), so
    // this page swaps to a filled white-card configuration
    // while snapshot-inactive and re-applies on
    // .glassSnapshotInactiveChanged. Tinted callers then
    // overwrite baseBackgroundColor with the solid accent
    // (buttonTintColor returns it un-diluted when
    // glassActive is false).
    private func glassOrSnapshotSolidConfiguration()
        -> UIButton.Configuration {
        if GlassSnapshotState.isInactive {
            var cfg = UIButton.Configuration.filled()
            cfg.baseBackgroundColor = metroWhiteCardColor
            cfg.baseForegroundColor = .label
            return cfg
        }
        return metroGlassButtonConfiguration()
    }
    // C71 (user 2026-12-24 screenshot: 交通卡/现金/现在出发/
    // 完成 read as solid plates): a full-strength accent in
    // baseBackgroundColor turns the system glass capsule
    // into a solid fill. Tinted BUTTON glass therefore
    // carries the accent at partial alpha — one native
    // glass layer, no backing/border/shadow — so the page
    // shows through and it reads as Liquid Glass, while
    // dynamicOnAccentColor keeps the label readable.
    // Glass off / below iOS 26 keeps the solid accent.
    private func buttonTintColor() -> UIColor {
        let base = tintAccentColor()
        guard Self.glassActive else { return base }
        return UIColor { trait in
            base.resolvedColor(with: trait)
                .withAlphaComponent(
                    trait.userInterfaceStyle == .dark
                        ? 0.55 : 0.38)
        }
    }
    static func darkened(_ color: UIColor, _ factor: CGFloat) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard color.getRed(&r, green: &g, blue: &b, alpha: &a) else { return color }
        return UIColor(red: r * factor, green: g * factor, blue: b * factor, alpha: a)
    }
    // Accent used to tint glass: deepened in light mode, where
    // tinted glass over a white page washes out; full accent
    // in dark mode. Dynamic so it follows appearance changes.
    private func tintAccentColor() -> UIColor {
        UIColor { [accent] trait in
            let base = accent.resolvedColor(with: trait)
            return trait.userInterfaceStyle == .light
                ? Self.darkened(base, 0.82) : base
        }
    }
    // Text/icon colour on accent-tinted BUTTON glass. The
    // UIButton glass tint washes out over a light page
    // (2026-12-17 user screenshot: 现金/完成 white text on
    // near-white glass, unreadable), so in light mode with
    // glass on the text is the deepened accent itself — dark
    // on the pale tint, readable for every city accent.
    // Dark mode glass sits on a dark page: white, flipping
    // to black only for pale accents. Glass off / below
    // iOS 26 the button is solid accent, so flip by luminance.
    private func dynamicOnAccentColor() -> UIColor {
        let glass = Self.glassActive
        return UIColor { [accent] trait in
            let base = accent.resolvedColor(with: trait)
            let lum = Self.luminance(of: base)
            if glass && trait.userInterfaceStyle == .light {
                return Self.darkened(base, 0.5)
            }
            let threshold: CGFloat = trait.userInterfaceStyle == .light ? 0.25 : 0.35
            return lum > threshold ? .black : .white
        }
    }
    // Single-layer interactive glass, optionally accent-tinted;
    // ordinary material when glass is off / below iOS 26.
    static func buttonGlassEffect(tint: UIColor?) -> UIVisualEffect {
        if #available(iOS 26.0, *),
           GlassSettings.enabled,
           !GlassSnapshotState.isInactive {
            let glass = UIGlassEffect(style: .regular)
            glass.isInteractive = true
            glass.tintColor = tint
            return glass
        }
        return UIBlurEffect(style: .systemMaterial)
    }

    // Selectable card: single-layer glass, accent-tinted when
    // selected, check badge top-right.
    private final class CardButton: UIControl {
        let iconView = TrainIconView()
        let titleLabel = UILabel()
        let subLabel = UILabel()
        let checkView = UIImageView(image: UIImage(systemName: "checkmark.circle.fill"))
        private let glass = UIVisualEffectView(effect: nil)
        var accent: UIColor = .systemBlue { didSet { applyStyle() } }
        var isChosen = false { didSet { applyStyle() } }

        init(title: String, sub: String) {
            super.init(frame: .zero)
            layer.cornerRadius = 20
            layer.cornerCurve = .continuous
            clipsToBounds = true
            glass.isUserInteractionEnabled = false
            glass.translatesAutoresizingMaskIntoConstraints = false
            addSubview(glass)
            titleLabel.text = title
            titleLabel.font = UIFont.systemFont(ofSize: 20, weight: .bold)
            titleLabel.adjustsFontSizeToFitWidth = true
            titleLabel.minimumScaleFactor = 0.7
            subLabel.text = sub
            subLabel.font = UIFont.systemFont(ofSize: 13)
            subLabel.adjustsFontSizeToFitWidth = true
            subLabel.minimumScaleFactor = 0.7
            checkView.isHidden = true
            for v in [iconView, titleLabel, subLabel, checkView] {
                v.translatesAutoresizingMaskIntoConstraints = false
                v.isUserInteractionEnabled = false
                addSubview(v)
            }
            NSLayoutConstraint.activate([
                glass.topAnchor.constraint(equalTo: topAnchor),
                glass.bottomAnchor.constraint(equalTo: bottomAnchor),
                glass.leadingAnchor.constraint(equalTo: leadingAnchor),
                glass.trailingAnchor.constraint(equalTo: trailingAnchor),
                iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
                iconView.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
                iconView.widthAnchor.constraint(equalToConstant: 34),
                iconView.heightAnchor.constraint(equalToConstant: 34),
                titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 10),
                titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -12),
                titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 18),
                subLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
                subLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -12),
                subLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 6),
                subLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -16),
                checkView.topAnchor.constraint(equalTo: topAnchor, constant: 10),
                checkView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
                checkView.widthAnchor.constraint(equalToConstant: 24),
                checkView.heightAnchor.constraint(equalToConstant: 24),
            ])
            applyStyle()
            // Follow the one-tap glass switch while on screen.
            NotificationCenter.default.addObserver(
                self, selector: #selector(glassSettingChanged),
                name: .glassTintChanged, object: nil)
            NotificationCenter.default.addObserver(
                self, selector: #selector(glassSettingChanged),
                name: .glassSnapshotInactiveChanged, object: nil)
        }
        required init?(coder: NSCoder) { fatalError() }
        @objc private func glassSettingChanged() { applyStyle() }
        override func traitCollectionDidChange(_ previous: UITraitCollection?) {
            super.traitCollectionDidChange(previous)
            applyStyle()
        }
        func applyStyle() {
            let dark = traitCollection.userInterfaceStyle == .dark
            let base = accent.resolvedColor(with: traitCollection)
            let lum = SearchConditionsViewController.luminance(of: base)
            if isChosen {
                // Accent-tinted glass, not a solid fill. Only
                // when glass is off / unavailable does the
                // selected card fall back to solid accent.
                if SearchConditionsViewController.glassActive {
                    glass.isHidden = false
                    backgroundColor = .clear
                    glass.effect = SearchConditionsViewController.buttonGlassEffect(
                        tint: dark ? base
                                   : SearchConditionsViewController.darkened(base, 0.82))
                } else {
                    glass.isHidden = true
                    backgroundColor = accent
                }
                let fg: UIColor = lum > (dark ? 0.35 : 0.25) ? .black : .white
                iconView.iconColor = fg
                titleLabel.textColor = fg
                subLabel.textColor = fg.withAlphaComponent(0.85)
                checkView.tintColor = fg
                checkView.isHidden = false
            } else {
                glass.isHidden = false
                backgroundColor = .clear
                glass.effect = SearchConditionsViewController.buttonGlassEffect(tint: nil)
                // Accent icon, deepened in light mode when the
                // accent itself is pale (gold/yellow/pink cities)
                // so it stays visible on white glass.
                iconView.iconColor = (!dark && lum > 0.35)
                    ? SearchConditionsViewController.darkened(base, 0.55) : base
                titleLabel.textColor = .label
                subLabel.textColor = .secondaryLabel
                checkView.isHidden = true
            }
        }
    }

    private func sectionHeader(icon: String, title: String) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        let iv = UIImageView(image: UIImage(systemName: icon))
        iv.tintColor = adaptiveAccentTint()
        iv.contentMode = .scaleAspectFit
        iv.translatesAutoresizingMaskIntoConstraints = false
        iv.widthAnchor.constraint(equalToConstant: 24).isActive = true
        iv.heightAnchor.constraint(equalToConstant: 24).isActive = true
        row.addArrangedSubview(iv)
        let lb = UILabel()
        lb.text = title
        lb.font = UIFont.systemFont(ofSize: 17, weight: .semibold)
        lb.textColor = .label
        row.addArrangedSubview(lb)
        return row
    }

    private func cardRow(_ a: CardButton, _ b: CardButton) -> UIStackView {
        let row = UIStackView(arrangedSubviews: [a, b])
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.spacing = 12
        return row
    }

    // Plain container for the time section (wheel picker).
    private func plainContainer() -> UIView {
        let card = UIView()
        card.backgroundColor = .clear
        return card
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let offset = view.duoScreenCenterOffset
        for c in duoCenterConstraints where c.constant != offset {
            c.constant = offset
        }
        // ~65% centred column on iPad / unfolded Duo
        // (user 2026-12-17), layout unchanged; iPhone and
        // narrow windows keep the full-width column (the
        // 680pt cap never binds there).
        // 展开铺满 (2026-12-18): unfolded Duo fills
        // the page; only iPad keeps the 65% column.
        let wide = DuoLayout.isWideColumnLayout(
            contentWidth: view.bounds.width)
        let cap = wide ? view.bounds.width * 0.65 : 680
        for c in padColumnCapConstraints where c.constant != cap {
            c.constant = cap
        }
        // Short landscape (Duo run #21 folded left-landscape
        // 678x466, iPhone landscape): the wheel picker's
        // intrinsic ~216pt height pushed its selected row
        // under the pinned 现在出发 / 完成 buttons, and the
        // wheels capture the drag that would scroll the
        // page clear. Cap the picker height with the
        // window height there (the wheels just show fewer
        // rows); tall windows keep the full height. Extra
        // scroll bottom inset lets the last section scroll
        // clear of the bottom buttons in the same posture.
        if pickerHeightConstraint != nil {
            // Height CAP (<=), not a fixed height: tall
            // windows keep the picker's intrinsic height.
            // Floor raised C47 (C41 query-time 左横滚轮遮）:
            // the old 132pt / 32% cap (~149pt at 466pt
            // tall) compressed the wheels below their
            // row height — only two faded rows showed and
            // the selected row sat on the picker's bottom
            // edge under the buttons. ~186pt shows the
            // selected row plus neighbours; the page
            // scrolls (scroll bottom inset below) for
            // the sections under it.
            let h = view.bounds.height < 500
                ? max(186, view.bounds.height * 0.40) : 1000
            if pickerHeightConstraint.constant != h {
                pickerHeightConstraint.constant = h
            }
        }
        if scrollView != nil {
            let inset: CGFloat = view.bounds.height < 500 ? 32 : 0
            if scrollView.contentInset.bottom != inset {
                scrollView.contentInset.bottom = inset
                scrollView.verticalScrollIndicatorInsets.bottom = inset
            }
            // C72: pin the initial offset to the very top
            // once layout has settled, so entry never
            // starts part-scrolled with 查询模式 clipped
            // (see contentInsetAdjustmentBehavior above).
            // Once only — later layouts (rotation/Duo fold)
            // keep the user's scroll position.
            if !didPinInitialScrollOffset,
               scrollView.bounds.height > 0 {
                didPinInitialScrollOffset = true
                scrollView.contentOffset = CGPoint(
                    x: 0, y: -scrollView.contentInset.top)
            }
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        let edgePan = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(edgePanBack(_:)))
        edgePan.edges = .left
        view.addGestureRecognizer(edgePan)
        mode = ["depart", "arrive", "first", "last"].contains(initialMode) ? initialMode : "depart"
        payment = ["card", "cash"].contains(initialPayment) ? initialPayment : "cash"
        avoidOut = initialAvoidOut

        navigationItem.title = L("search.title")
        // Standard system back button (Duo run #21): the
        // navigation bar itself places it in the posture's
        // tool column — left 84pt column below the camera
        // in folded left-landscape, right 84pt column in
        // folded portrait, top-left elsewhere. No custom
        // overlay button; the run #21 overlap was the
        // CONTENT running under that column (fixed by the
        // safe-area anchoring below), not the button.
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            image: UIImage(systemName: "chevron.backward"),
            style: .plain, target: self, action: #selector(backTapped))

        let scroll = UIScrollView()
        scrollView = scroll
        // C72 (user 2026-12-24 screenshots, pre- and
        // post-C71 identical): 查询模式 title + the top
        // half of the 出发/到达 cards were clipped flat
        // at the scroll frame's top edge on entry. The
        // scroll frame already anchors to the safe area
        // (below the floating navigation bar), so the
        // system must not add its own content-inset
        // adjustment on top — that double-count shifted
        // the initial content up under the bar. .never +
        // zero top inset + the one-time offset pin in
        // viewDidLayoutSubviews keep the first section
        // fully below the bar; scrolling is unchanged.
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.contentInset.top = 0
        scroll.verticalScrollIndicatorInsets.top = 0
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        let column = UIStackView()
        column.axis = .vertical
        column.spacing = 14
        column.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(column)

        // 查询模式
        column.addArrangedSubview(sectionHeader(icon: "clock", title: L("search.mode")))
        let departCard = CardButton(title: L("tr.depart"), sub: L("search.departSub"))
        let arriveCard = CardButton(title: L("tr.arrive"), sub: L("search.arriveSub"))
        column.addArrangedSubview(cardRow(departCard, arriveCard))

        // 时间 card: old-style wheel picker, always visible
        let timeCard = plainContainer()
        let timeContent = timeCard
        let timeStack = UIStackView()
        timeStack.axis = .vertical
        timeStack.spacing = 10
        timeStack.translatesAutoresizingMaskIntoConstraints = false
        timeContent.addSubview(timeStack)
        NSLayoutConstraint.activate([
            timeStack.topAnchor.constraint(equalTo: timeContent.topAnchor, constant: 16),
            timeStack.bottomAnchor.constraint(equalTo: timeContent.bottomAnchor, constant: -16),
            timeStack.leadingAnchor.constraint(equalTo: timeContent.leadingAnchor, constant: 16),
            timeStack.trailingAnchor.constraint(equalTo: timeContent.trailingAnchor, constant: -16),
        ])
        timeTitleLabel = UILabel()
        timeTitleLabel.font = UIFont.systemFont(ofSize: 17, weight: .semibold)
        timeTitleLabel.textColor = .label
        let timeHeader = UIStackView()
        timeHeader.axis = .horizontal
        timeHeader.alignment = .center
        timeHeader.spacing = 8
        let calIcon = UIImageView(image: UIImage(systemName: "calendar"))
        calIcon.tintColor = adaptiveAccentTint()
        calIcon.translatesAutoresizingMaskIntoConstraints = false
        calIcon.widthAnchor.constraint(equalToConstant: 24).isActive = true
        calIcon.heightAnchor.constraint(equalToConstant: 24).isActive = true
        timeHeader.addArrangedSubview(calIcon)
        timeHeader.addArrangedSubview(timeTitleLabel)
        timeStack.addArrangedSubview(timeHeader)

        picker = UIDatePicker()
        picker.datePickerMode = (mode == "first" || mode == "last") ? .date : .dateAndTime
        if #available(iOS 13.4, *) { picker.preferredDatePickerStyle = .wheels }
        picker.locale = Locale(identifier: localeIdentifier)
        // Minimum first, then clamp: setting a past initialDate
        // before minimumDate left the wheels showing a date the
        // picker would silently snap back on Done (2026-12-17
        // 设置时间失败：选 12月19日 13:34 不生效）.
        picker.minimumDate = Calendar.current.startOfDay(for: Date())
        picker.date = max(initialDate, picker.minimumDate ?? initialDate)
        picker.addTarget(self, action: #selector(pickerChanged), for: .valueChanged)
        pickerWrap = UIView()
        picker.translatesAutoresizingMaskIntoConstraints = false
        pickerWrap.addSubview(picker)
        NSLayoutConstraint.activate([
            picker.topAnchor.constraint(equalTo: pickerWrap.topAnchor),
            picker.bottomAnchor.constraint(equalTo: pickerWrap.bottomAnchor),
            picker.leadingAnchor.constraint(equalTo: pickerWrap.leadingAnchor),
            picker.trailingAnchor.constraint(equalTo: pickerWrap.trailingAnchor),
        ])
        // Short-landscape height cap, constant set in
        // viewDidLayoutSubviews (see there).
        pickerHeightConstraint = pickerWrap.heightAnchor
            .constraint(lessThanOrEqualToConstant: 1000)
        pickerHeightConstraint.isActive = true
        timeStack.addArrangedSubview(pickerWrap)
        column.addArrangedSubview(timeCard)

        // 特殊查询
        column.addArrangedSubview(sectionHeader(icon: "star.fill", title: L("search.special")))
        let firstCard = CardButton(title: L("search.first"), sub: L("search.firstSub"))
        let lastCard = CardButton(title: L("search.last"), sub: L("search.lastSub"))
        column.addArrangedSubview(cardRow(firstCard, lastCard))
        modeCards = ["depart": departCard, "arrive": arriveCard, "first": firstCard, "last": lastCard]
        for (key, card) in modeCards {
            card.accent = accent
            card.tag = ["depart", "arrive", "first", "last"].firstIndex(of: key) ?? 0
            card.addTarget(self, action: #selector(modeCardTapped(_:)), for: .touchUpInside)
        }

        // 支付方式: two glass capsules, selected accent-tinted.
        // No container glass behind them (single layer each).
        column.addArrangedSubview(sectionHeader(icon: "creditcard", title: L("search.payment")))
        let payRow = UIStackView()
        payRow.axis = .horizontal
        payRow.distribution = .fillEqually
        payRow.spacing = 8
        for (key, title, icon) in [("card", L("search.card"), "creditcard.fill"),
                                   ("cash", L("search.cash"), "banknote")] {
            let b = UIButton(type: .system)
            var cfg = glassOrSnapshotSolidConfiguration()
            cfg.title = title
            cfg.image = UIImage(systemName: icon)
            cfg.imagePadding = 8
            cfg.cornerStyle = .capsule
            cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
                var a = attrs
                a.font = UIFont.systemFont(ofSize: 17, weight: .semibold)
                return a
            }
            b.configuration = cfg
            b.tag = key == "card" ? 0 : 1
            b.heightAnchor.constraint(equalToConstant: 52).isActive = true
            b.addTarget(self, action: #selector(payTapped(_:)), for: .touchUpInside)
            payButtons[key] = b
            payRow.addArrangedSubview(b)
        }
        column.addArrangedSubview(payRow)

        // 避开出站换乘
        let avoidRow = UIStackView()
        avoidRow.axis = .horizontal
        avoidRow.alignment = .center
        avoidRow.spacing = 12
        let avoidIcon = UIImageView(image: UIImage(systemName: "figure.walk"))
        avoidIcon.tintColor = adaptiveAccentTint()
        avoidIcon.contentMode = .scaleAspectFit
        avoidIcon.translatesAutoresizingMaskIntoConstraints = false
        avoidIcon.widthAnchor.constraint(equalToConstant: 28).isActive = true
        avoidIcon.heightAnchor.constraint(equalToConstant: 28).isActive = true
        avoidRow.addArrangedSubview(avoidIcon)
        let avoidTexts = UIStackView()
        avoidTexts.axis = .vertical
        avoidTexts.spacing = 2
        let avoidLabel = UILabel()
        avoidLabel.font = UIFont.systemFont(ofSize: 17, weight: .semibold)
        avoidLabel.textColor = .label
        avoidLabel.text = L("search.avoidOut")
        let avoidSub = UILabel()
        avoidSub.font = UIFont.systemFont(ofSize: 13)
        avoidSub.textColor = .secondaryLabel
        avoidSub.numberOfLines = 0
        avoidSub.text = L("search.avoidOutSub")
        avoidTexts.addArrangedSubview(avoidLabel)
        avoidTexts.addArrangedSubview(avoidSub)
        avoidRow.addArrangedSubview(avoidTexts)
        avoidOutSwitch = UISwitch()
        avoidOutSwitch.isOn = avoidOut
        avoidOutSwitch.onTintColor = tintAccentColor()
        avoidOutSwitch.addTarget(self, action: #selector(avoidOutChanged(_:)), for: .valueChanged)
        avoidRow.addArrangedSubview(avoidOutSwitch)
        column.addArrangedSubview(avoidRow)

        // Bottom: 现在出发 + 完成 (pinned below scroll)
        let bottomStack = UIStackView()
        bottomStack.axis = .horizontal
        bottomStack.distribution = .fillEqually
        bottomStack.spacing = 12
        bottomStack.translatesAutoresizingMaskIntoConstraints = false
        nowButton = UIButton(type: .system)
        nowButton.addTarget(self, action: #selector(nowTapped), for: .touchUpInside)
        nowButton.heightAnchor.constraint(equalToConstant: 64).isActive = true
        bottomStack.addArrangedSubview(nowButton)
        doneButton = UIButton(type: .system)
        doneButton.addTarget(self, action: #selector(doneTapped), for: .touchUpInside)
        doneButton.heightAnchor.constraint(equalToConstant: 64).isActive = true
        bottomStack.addArrangedSubview(doneButton)
        applyBottomStyles()
        view.addSubview(bottomStack)

        let g = view.safeAreaLayoutGuide
        // Content inside the SAFE AREA + 16pt (Duo run
        // #21): the scroll view used to span the full
        // view width, so the centred column started at
        // x=16 regardless of posture — under the left
        // 84pt tool column (back button over 查询模式）
        // in folded left-landscape, and invading the
        // right 84pt column （到达 card under the back /
        // star column) in folded portrait, while the
        // bottom buttons already followed the safe area.
        // Anchoring the scroll frame to the safe area
        // makes the column leading = safeArea.leading
        // + 16 and trailing = safeArea.trailing - 16 in
        // every posture (left column avoided in left
        // landscape, right column avoided elsewhere);
        // the iPad 65% cap still centres inside it. The
        // >= / <= guards state the same rule for the
        // capped-column case.
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: g.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: g.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: g.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: bottomStack.topAnchor, constant: -12),
            column.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 16),
            column.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -16),
            column.widthAnchor.constraint(lessThanOrEqualTo: scroll.frameLayoutGuide.widthAnchor, constant: -32),
            column.leadingAnchor.constraint(greaterThanOrEqualTo: scroll.frameLayoutGuide.leadingAnchor, constant: 16),
            column.trailingAnchor.constraint(lessThanOrEqualTo: scroll.frameLayoutGuide.trailingAnchor, constant: -16),
            bottomStack.widthAnchor.constraint(lessThanOrEqualTo: g.widthAnchor, constant: -32),
            bottomStack.leadingAnchor.constraint(greaterThanOrEqualTo: g.leadingAnchor, constant: 16),
            bottomStack.trailingAnchor.constraint(lessThanOrEqualTo: g.trailingAnchor, constant: -16),
            bottomStack.bottomAnchor.constraint(equalTo: g.bottomAnchor, constant: -12),
        ])

        // Duo unfolded: centre on the screen axis, not the
        // narrowed page axis (offset updated in layout).
        duoCenterConstraints = [
            column.centerXAnchor.constraint(equalTo: scroll.frameLayoutGuide.centerXAnchor),
            bottomStack.centerXAnchor.constraint(equalTo: g.centerXAnchor),
        ]
        NSLayoutConstraint.activate(duoCenterConstraints)
        padColumnCapConstraints = [
            column.widthAnchor.constraint(lessThanOrEqualToConstant: 680),
            bottomStack.widthAnchor.constraint(lessThanOrEqualToConstant: 680),
        ]
        NSLayoutConstraint.activate(padColumnCapConstraints)
        let colW = column.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -32)
        colW.priority = UILayoutPriority(999)
        colW.isActive = true
        let botW = bottomStack.widthAnchor.constraint(equalTo: g.widthAnchor, constant: -32)
        botW.priority = UILayoutPriority(999)
        botW.isActive = true

        refreshSelection()
        // Follow the one-tap glass switch while on screen.
        NotificationCenter.default.addObserver(
            self, selector: #selector(glassSettingChanged),
            name: .glassTintChanged, object: nil)
        // C75: re-apply solid/glass button styles around
        // the app-switcher snapshot.
        NotificationCenter.default.addObserver(
            self, selector: #selector(glassSettingChanged),
            name: .glassSnapshotInactiveChanged, object: nil)
    }

    @objc private func glassSettingChanged() {
        refreshSelection()
        applyBottomStyles()
    }

    // Bottom buttons, both glass: 现在出发 untinted with label
    // text (readable on white glass in light mode), 完成
    // accent-tinted glass with luminance-flipped text. Glass
    // off / below iOS 26: metroGlassButtonConfiguration's solid
    // fallback, 完成 still solid accent.
    private func applyBottomStyles() {
        guard nowButton != nil, doneButton != nil else { return }
        var nowCfg = glassOrSnapshotSolidConfiguration()
        nowCfg.image = UIImage(systemName: "bolt.fill")
        nowCfg.title = L("tr.departNow")
        nowCfg.subtitle = L("search.nowSub")
        nowCfg.imagePadding = 8
        nowCfg.cornerStyle = .large
        if Self.glassActive { nowCfg.baseBackgroundColor = nil }
        nowCfg.baseForegroundColor = .label
        nowCfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var a = attrs
            a.font = UIFont.systemFont(ofSize: 17, weight: .bold)
            return a
        }
        nowButton.configuration = nowCfg
        var doneCfg = glassOrSnapshotSolidConfiguration()
        doneCfg.title = L("time.done")
        doneCfg.baseBackgroundColor = buttonTintColor()
        doneCfg.baseForegroundColor = dynamicOnAccentColor()
        doneCfg.cornerStyle = .large
        doneCfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var a = attrs
            a.font = UIFont.systemFont(ofSize: 19, weight: .bold)
            return a
        }
        doneButton.configuration = doneCfg
    }

    private func refreshSelection() {
        for (key, card) in modeCards { card.isChosen = (key == mode) }
        for (key, b) in payButtons {
            // Rebuild from the glass configuration each time so
            // the glass switch / appearance is honoured; title
            // and image carry over. Selected = accent-tinted
            // glass, unselected = untinted glass, label text.
            var cfg = glassOrSnapshotSolidConfiguration()
            cfg.title = b.configuration?.title
            cfg.image = b.configuration?.image
            cfg.imagePadding = 8
            cfg.cornerStyle = .capsule
            cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
                var a = attrs
                a.font = UIFont.systemFont(ofSize: 17, weight: .semibold)
                return a
            }
            if key == payment {
                cfg.baseBackgroundColor = buttonTintColor()
                cfg.baseForegroundColor = dynamicOnAccentColor()
            } else {
                // Untinted native glass (nil tint); the
                // filled fallback keeps its white card.
                if Self.glassActive { cfg.baseBackgroundColor = nil }
                cfg.baseForegroundColor = .label
            }
            b.configuration = cfg
        }
        let firstLast = (mode == "first" || mode == "last")
        picker.datePickerMode = firstLast ? .date : .dateAndTime
        timeTitleLabel.text = mode == "arrive" ? L("search.arriveTime")
            : (firstLast ? L("search.date") : L("search.departTime"))
    }

    @objc private func pickerChanged() {}

    @objc private func modeCardTapped(_ sender: CardButton) {
        let keys = ["depart", "arrive", "first", "last"]
        guard sender.tag >= 0 && sender.tag < keys.count else { return }
        mode = keys[sender.tag]
        refreshSelection()
    }
    @objc private func payTapped(_ sender: UIButton) {
        payment = sender.tag == 0 ? "card" : "cash"
        refreshSelection()
    }
    @objc private func avoidOutChanged(_ sender: UISwitch) { avoidOut = sender.isOn }

    private func closeAndApply(_ dict: [String: Any]?) {
        let done = onDone
        (navigationController ?? self).dismiss(animated: true) {
            if let dict = dict { done?(dict) }
        }
    }
    @objc private func backTapped() { closeAndApply(nil) }
    @objc private func edgePanBack(_ recognizer: UIScreenEdgePanGestureRecognizer) {
        if recognizer.state == .began { backTapped() }
    }
    private func condDict(date: Date, time: Date, now: Bool = false) -> [String: Any] {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone.current
        df.dateFormat = "yyyy-MM-dd"
        let dateStr = df.string(from: date)
        df.dateFormat = "HH:mm"
        let timeStr = df.string(from: time)
        return ["mode": mode, "date": dateStr, "time": timeStr, "payment": payment, "now": now,
                "avoidOut": avoidOut]
    }
    @objc private func nowTapped() {
        let now = Date()
        mode = "depart"
        closeAndApply(condDict(date: now, time: now, now: true))
    }
    @objc private func doneTapped() {
        let d = picker.date
        closeAndApply(condDict(date: d, time: d))
    }
}
