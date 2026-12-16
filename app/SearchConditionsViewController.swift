import UIKit

// Search Conditions screen. Layout per user reference image
// (2026-12-17): sectioned cards — 查询模式 (出发/到达 large cards),
// 出发时间 card (date row + time row, tap to expand wheels),
// 特殊查询 (首班车/末班车 cards), 支付方式 pill, 避开出站换乘
// switch row, bottom 现在出发 + 完成.
// Colours: system background, city accent for selection/primary.
// EVERY button is single-layer system Liquid Glass (2026-12-17
// user: 按钮都是液态玻璃效果）: mode/special cards untinted,
// selected card accent-tinted glass (not solid fill), date/time
// rows glass (their container is plain — no glass-in-glass),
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
    private var dateValueLabel: UILabel!
    private var timeValueLabel: UILabel!
    private var timeRow: UIView!
    private var timeTitleLabel: UILabel!
    private var avoidOutSwitch: UISwitch!
    private var modeCards: [String: CardButton] = [:]
    private var payButtons: [String: UIButton] = [:]
    private var nowButton: UIButton!
    private var doneButton: UIButton!
    private var rowGlassViews: [UIVisualEffectView] = []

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
    // the one-tap glass switch is on).
    static var glassActive: Bool {
        if #available(iOS 26.0, *) { return GlassSettings.enabled }
        return false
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
    // Text/icon colour on accent-tinted glass, per appearance:
    // light mode's washed-out tint needs dark text sooner.
    private func dynamicOnAccentColor() -> UIColor {
        UIColor { [accent] trait in
            let lum = Self.luminance(of: accent.resolvedColor(with: trait))
            let threshold: CGFloat = trait.userInterfaceStyle == .light ? 0.25 : 0.35
            return lum > threshold ? .black : .white
        }
    }
    // Single-layer interactive glass, optionally accent-tinted;
    // ordinary material when glass is off / below iOS 26.
    static func buttonGlassEffect(tint: UIColor?) -> UIVisualEffect {
        if #available(iOS 26.0, *), GlassSettings.enabled {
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
        let iconView = UIImageView()
        let titleLabel = UILabel()
        let subLabel = UILabel()
        let checkView = UIImageView(image: UIImage(systemName: "checkmark.circle.fill"))
        private let glass = UIVisualEffectView(effect: nil)
        var accent: UIColor = .systemBlue { didSet { applyStyle() } }
        var isChosen = false { didSet { applyStyle() } }

        init(icon: String, title: String, sub: String) {
            super.init(frame: .zero)
            layer.cornerRadius = 20
            layer.cornerCurve = .continuous
            clipsToBounds = true
            glass.isUserInteractionEnabled = false
            glass.translatesAutoresizingMaskIntoConstraints = false
            addSubview(glass)
            iconView.image = UIImage(systemName: icon)
            iconView.contentMode = .scaleAspectFit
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
                iconView.tintColor = fg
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
                iconView.tintColor = (!dark && lum > 0.35)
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

    // Plain container for the time section: the date/time ROWS
    // are the glass buttons, so the container itself carries
    // no glass (no glass-in-glass double layer).
    private func plainContainer() -> UIView {
        let card = UIView()
        card.backgroundColor = .clear
        return card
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
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            image: UIImage(systemName: "chevron.backward"),
            style: .plain, target: self, action: #selector(backTapped))

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        let column = UIStackView()
        column.axis = .vertical
        column.spacing = 14
        column.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(column)

        // 查询模式
        column.addArrangedSubview(sectionHeader(icon: "clock", title: L("search.mode")))
        let departCard = CardButton(icon: "tram.fill", title: L("tr.depart"), sub: L("search.departSub"))
        let arriveCard = CardButton(icon: "tram.fill", title: L("tr.arrive"), sub: L("search.arriveSub"))
        column.addArrangedSubview(cardRow(departCard, arriveCard))

        // 时间 card: date row + time row + expandable wheels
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

        func valueRow(icon: String) -> (UIView, UILabel) {
            let row = UIControl()
            row.layer.cornerRadius = 14
            row.layer.cornerCurve = .continuous
            row.clipsToBounds = true
            row.backgroundColor = .clear
            // The row itself is a glass button (single layer,
            // no fill under the glass).
            let rowGlass = UIVisualEffectView(
                effect: SearchConditionsViewController.buttonGlassEffect(tint: nil))
            rowGlass.isUserInteractionEnabled = false
            rowGlass.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(rowGlass)
            self.rowGlassViews.append(rowGlass)
            NSLayoutConstraint.activate([
                rowGlass.topAnchor.constraint(equalTo: row.topAnchor),
                rowGlass.bottomAnchor.constraint(equalTo: row.bottomAnchor),
                rowGlass.leadingAnchor.constraint(equalTo: row.leadingAnchor),
                rowGlass.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            ])
            let iv = UIImageView(image: UIImage(systemName: icon))
            iv.tintColor = self.adaptiveAccentTint()
            iv.contentMode = .scaleAspectFit
            iv.isUserInteractionEnabled = false
            iv.translatesAutoresizingMaskIntoConstraints = false
            let lb = UILabel()
            lb.font = UIFont.systemFont(ofSize: 19, weight: .medium)
            lb.textColor = .label
            lb.isUserInteractionEnabled = false
            lb.translatesAutoresizingMaskIntoConstraints = false
            let chev = UIImageView(image: UIImage(systemName: "chevron.right"))
            chev.tintColor = .tertiaryLabel
            chev.isUserInteractionEnabled = false
            chev.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(iv); row.addSubview(lb); row.addSubview(chev)
            NSLayoutConstraint.activate([
                row.heightAnchor.constraint(equalToConstant: 52),
                iv.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
                iv.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                iv.widthAnchor.constraint(equalToConstant: 26),
                iv.heightAnchor.constraint(equalToConstant: 26),
                lb.leadingAnchor.constraint(equalTo: iv.trailingAnchor, constant: 12),
                lb.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                chev.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
                chev.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            ])
            return (row, lb)
        }
        let (dateRow, dateLb) = valueRow(icon: "calendar")
        dateValueLabel = dateLb
        (dateRow as? UIControl)?.addTarget(self, action: #selector(togglePicker), for: .touchUpInside)
        timeStack.addArrangedSubview(dateRow)
        let (tRow, timeLb) = valueRow(icon: "clock")
        timeRow = tRow
        timeValueLabel = timeLb
        (tRow as? UIControl)?.addTarget(self, action: #selector(togglePicker), for: .touchUpInside)
        timeStack.addArrangedSubview(tRow)

        picker = UIDatePicker()
        picker.datePickerMode = (mode == "first" || mode == "last") ? .date : .dateAndTime
        if #available(iOS 13.4, *) { picker.preferredDatePickerStyle = .wheels }
        picker.locale = Locale(identifier: localeIdentifier)
        picker.date = initialDate
        picker.minimumDate = Calendar.current.startOfDay(for: Date())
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
        pickerWrap.isHidden = true
        timeStack.addArrangedSubview(pickerWrap)
        column.addArrangedSubview(timeCard)

        // 特殊查询
        column.addArrangedSubview(sectionHeader(icon: "star.fill", title: L("search.special")))
        let firstCard = CardButton(icon: "tram.fill", title: L("search.first"), sub: L("search.firstSub"))
        let lastCard = CardButton(icon: "tram.fill", title: L("search.last"), sub: L("search.lastSub"))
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
            var cfg = metroGlassButtonConfiguration()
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
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: g.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: bottomStack.topAnchor, constant: -12),
            column.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 16),
            column.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -16),
            column.centerXAnchor.constraint(equalTo: scroll.frameLayoutGuide.centerXAnchor),
            column.widthAnchor.constraint(lessThanOrEqualTo: scroll.frameLayoutGuide.widthAnchor, constant: -32),
            column.widthAnchor.constraint(lessThanOrEqualToConstant: 680),
            bottomStack.centerXAnchor.constraint(equalTo: g.centerXAnchor),
            bottomStack.widthAnchor.constraint(lessThanOrEqualTo: g.widthAnchor, constant: -32),
            bottomStack.widthAnchor.constraint(lessThanOrEqualToConstant: 680),
            bottomStack.bottomAnchor.constraint(equalTo: g.bottomAnchor, constant: -12),
        ])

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
    }

    @objc private func glassSettingChanged() {
        for v in rowGlassViews { v.effect = Self.buttonGlassEffect(tint: nil) }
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
        var nowCfg = metroGlassButtonConfiguration()
        nowCfg.image = UIImage(systemName: "bolt.fill")
        nowCfg.title = L("tr.departNow")
        nowCfg.subtitle = L("search.nowSub")
        nowCfg.imagePadding = 8
        nowCfg.cornerStyle = .large
        nowCfg.baseForegroundColor = .label
        nowCfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var a = attrs
            a.font = UIFont.systemFont(ofSize: 17, weight: .bold)
            return a
        }
        nowButton.configuration = nowCfg
        var doneCfg = metroGlassButtonConfiguration()
        doneCfg.title = L("time.done")
        doneCfg.baseBackgroundColor = tintAccentColor()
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
            var cfg = metroGlassButtonConfiguration()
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
                cfg.baseBackgroundColor = tintAccentColor()
                cfg.baseForegroundColor = dynamicOnAccentColor()
            } else {
                if Self.glassActive { cfg.baseBackgroundColor = nil }
                cfg.baseForegroundColor = .label
            }
            b.configuration = cfg
        }
        let firstLast = (mode == "first" || mode == "last")
        picker.datePickerMode = firstLast ? .date : .dateAndTime
        timeRow.isHidden = firstLast
        timeTitleLabel.text = mode == "arrive" ? L("search.arriveTime")
            : (firstLast ? L("search.date") : L("search.departTime"))
        updateValueLabels()
    }

    private func updateValueLabels() {
        let df = DateFormatter()
        df.locale = Locale(identifier: localeIdentifier)
        df.dateFormat = localeIdentifier.hasPrefix("en") ? "MMM d, EEE" : "M月d日 EEE"
        dateValueLabel.text = df.string(from: picker.date)
        df.dateFormat = "HH : mm"
        timeValueLabel.text = df.string(from: picker.date)
    }

    @objc private func togglePicker() {
        UIView.animate(withDuration: 0.25) {
            self.pickerWrap.isHidden.toggle()
            self.view.layoutIfNeeded()
        }
    }
    @objc private func pickerChanged() { updateValueLabels() }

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
