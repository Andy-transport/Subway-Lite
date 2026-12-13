import UIKit
import PhotosUI

// Native Appearance picker (user 2026-11-19, 外观 → Apple UI SDK 27.2;
// restructured 2026-11-29 per the user's iOS-Settings-style mockups):
// main page = section header + card (Light/Dark preview cards with
// radios — user posters since 2026-12-12 — 自动 switch row, 选项 row) + caption +
// Liquid Glass entry card + caption. 选项 opens an inner page where
// the automatic flavour is chosen （日落到日出 / 自定义时段 with
// 浅色/深色 wheel time pickers; redesigned 2026-11-30 after iOS
// Settings 定时切换外观）. Liquid Glass opens an inner page
// with a live preview (train photo + glass search pill/circle) over
// the four opacity sliders （总/底栏/通用/线路查询）.
// The view's own background follows the current appearance
// (.systemBackground); the two preview cards are FIXED light/dark so
// they show what each mode looks like.
final class AppearanceView: UIView {

    var onThemeChange: ((String) -> Void)?
    // Liquid Glass page is now LiquidGlassSettingsViewController
    // (user file 2026-12-04), embedded in the glass inner page;
    // the slider value lives in GlassSettings.tint.
    // 26H06: custom schedule (user 2026-11-29) — "HH:mm" strings.
    var onScheduleChange: ((String, String) -> Void)?
    // 26H08: 日落到日出 flavour — the host computes today's
    // sunrise/sunset (solar calc + last known location),
    // persists them as the schedule times, and returns them
    // so the times card shows the real solar times.
    var onSunsetChange: (() -> (String, String)?)?
    // 26H06: inner-page changes ("main" | "options" | "glass") so
    // the host can retitle the native strip.
    var onPageChange: ((String) -> Void)?

    private var autoMode: Bool = true
    private var autoFlavor: String = "system" // "system" | "sunset" | "schedule"
    private var selectedKey: String = "dark"
    private var lightAt: String = "07:00"
    private var darkAt: String = "19:00"
    private var currentPage: String = "main"

    private let scrollView = UIScrollView()
    private let contentView = UIView()
    private let titleLabel = UILabel()
    private let cardView = UIView()
    private let lightColumn = UIView()
    private let darkColumn = UIView()
    let lightPreview = PreviewCardView(dark: false)
    let darkPreview = PreviewCardView(dark: true)
    private let lightNameLabel = UILabel()
    private let darkNameLabel = UILabel()
    private let lightRadio = UIButton(type: .system)
    private let darkRadio = UIButton(type: .system)
    private let divider = UIView()
    private let autoRow = UIView()
    private let autoLabel = UILabel()
    private let autoSwitch = UISwitch()
    // 26H06: 选项 row + captions + Liquid Glass entry
    private let divider2 = UIView()
    private let optionsRow = UIView()
    private let optionsLabel = UILabel()
    private let optionsValueLabel = UILabel()
    private let optionsChevron = UILabel()
    private let autoCaptionLabel = UILabel()
    private let glassEntryCard = UIView()
    private let glassEntryLabel = UILabel()
    private let glassEntryChevron = UILabel()
    private let glassCaptionLabel = UILabel()
    private var autoDescText: String = ""
    private var systemDescText: String = ""
    // 26H06: inner pages. Options page redesigned 2026-11-30
    // to match iOS Settings 定时切换外观: flavour card
    // （日落到日出 / 自定义时段） + times card （浅色 / 深色 with
    // inline wheel pickers).
    private let optionsPage = UIView()
    private let optionsCard = UIView()
    private let sunsetRow = UIView()
    private let sunsetRowLabel = UILabel()
    private let sunsetCheck = UIImageView()
    private let customRow = UIView()
    private let customRowLabel = UILabel()
    private let customCheck = UIImageView()
    private let timesCard = UIView()
    private let lightTimeRow = UIView()
    private let lightTimeLabel = UILabel()
    private let lightTimeValue = UILabel()
    private let lightWheel = UIDatePicker()
    private let darkTimeRow = UIView()
    private let darkTimeLabel = UILabel()
    private let darkTimeValue = UILabel()
    private let darkWheel = UIDatePicker()
    private var lightWheelHeight: NSLayoutConstraint?
    private var darkWheelHeight: NSLayoutConstraint?
    private var expandedWheel: String? // "light" | "dark" | nil
    private var systemTitleText: String = ""
    private var sunsetTitleText: String = ""
    private var sunsetDescText: String = ""
    private let glassPage = UIView()
    // Liquid Glass inner page hosts the user-supplied
    // LiquidGlassSettingsViewController as a child VC,
    // embedded on first open (embedGlassSettingsIfNeeded).
    private var glassSettingsVC: LiquidGlassSettingsViewController?
    private var glassTitleText: String = ""
    private var glassHintText: String = ""
    private var searchTitleText: String = ""
    private var glassHistoryTitleText: String = ""
    private var glassHistoryDefaultText: String = ""

    // 26H08 fix (user screenshots 2026-11-29): the host's docked
    // back button sits in the 44pt header strip below the safe
    // area (safeTop+2 .. safeTop+42), but the fixed 64pt top
    // inset put the cards inside that strip — the glass disc
    // straddled the card corners and refracted the card edge
    // (the "distorted" texture). The three page-top constraints
    // are kept so safeAreaInsetsDidChange can push the content
    // below the strip on every device.
    private var titleTopConstraint: NSLayoutConstraint?
    private var optionsCardTopConstraint: NSLayoutConstraint?
    private var baseTopInset: CGFloat = 64
    // 2026-12-13 (user: 把这个按钮和其他按钮改成一样的): when
    // pushed inside the Settings NavigationStack the system
    // navigation bar owns the back button + title (same as
    // every other Settings sub-page), and this view already
    // sits inside the safe area below that bar — so the
    // overlay-era top inset (clearing the host's hand-built
    // 44pt strip) collapses to a normal section spacing.
    private let embeddedInNavigationStack: Bool

    init(lightTitle: String, darkTitle: String, autoTitle: String, appearanceTitle: String, glassTitle: String, glassMasterTitle: String, glassTabTitle: String, glassGeneralTitle: String, glassQueryTitle: String, optionsTitle: String, systemTitle: String, scheduleTitle: String, sunsetTitle: String, customTitle: String, lightAtTitle: String, darkAtTitle: String, autoDesc: String, systemDesc: String, sunsetDesc: String, glassDesc: String, glassHint: String, searchTitle: String, glassPickPhotoTitle: String, glassRestorePhotoTitle: String, glassHistoryTitle: String, glassHistoryDefaultTitle: String, embeddedInNavigationStack: Bool = false) {
        self.embeddedInNavigationStack = embeddedInNavigationStack
        super.init(frame: .zero)
        backgroundColor = .systemBackground
        autoDescText = autoDesc
        systemDescText = systemDesc
        systemTitleText = systemTitle
        sunsetTitleText = sunsetTitle
        sunsetDescText = sunsetDesc
        glassTitleText = glassTitle
        glassHintText = glassHint
        searchTitleText = searchTitle
        glassHistoryTitleText = glassHistoryTitle
        glassHistoryDefaultText = glassHistoryDefaultTitle

        // 26H06: the old 22pt in-view title becomes the small
        // section header above the card (the strip carries the
        // page title).
        titleLabel.text = appearanceTitle
        titleLabel.font = UIFont.systemFont(ofSize: 13, weight: .regular)
        titleLabel.textColor = .secondaryLabel

        cardView.backgroundColor = .secondarySystemBackground
        cardView.applyAppleCorner(radius: 28)
        cardView.clipsToBounds = true

        lightNameLabel.text = lightTitle
        darkNameLabel.text = darkTitle
        for nameLabel in [lightNameLabel, darkNameLabel] {
            nameLabel.font = UIFont.systemFont(ofSize: 17, weight: .regular)
            nameLabel.textColor = .label
            nameLabel.textAlignment = .center
        }

        for radio in [lightRadio, darkRadio] {
            radio.layer.cornerRadius = 14
            radio.layer.masksToBounds = true
            radio.layer.borderWidth = 2
            radio.addTarget(self, action: #selector(radioTapped(_:)), for: .touchUpInside)
        }
        lightRadio.tag = 0
        darkRadio.tag = 1

        divider.backgroundColor = .separator
        divider2.backgroundColor = .separator

        autoLabel.text = autoTitle
        autoLabel.font = UIFont.systemFont(ofSize: 17, weight: .regular)
        autoLabel.textColor = .label
        autoSwitch.onTintColor = .systemGreen
        autoSwitch.addTarget(self, action: #selector(autoSwitchChanged), for: .valueChanged)

        optionsLabel.text = optionsTitle
        optionsLabel.font = UIFont.systemFont(ofSize: 17, weight: .regular)
        optionsLabel.textColor = .label
        optionsValueLabel.font = UIFont.systemFont(ofSize: 15, weight: .regular)
        optionsValueLabel.textColor = .secondaryLabel
        optionsValueLabel.textAlignment = .right
        optionsChevron.text = "›"
        optionsChevron.font = UIFont.systemFont(ofSize: 20, weight: .regular)
        optionsChevron.textColor = .tertiaryLabel
        optionsRow.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(optionsRowTapped)))

        autoCaptionLabel.font = UIFont.systemFont(ofSize: 13, weight: .regular)
        autoCaptionLabel.textColor = .secondaryLabel
        autoCaptionLabel.numberOfLines = 0

        glassEntryCard.backgroundColor = .secondarySystemBackground
        glassEntryCard.applyAppleCorner(radius: 28)
        glassEntryCard.clipsToBounds = true
        glassEntryLabel.text = glassTitle
        glassEntryLabel.font = UIFont.systemFont(ofSize: 17, weight: .regular)
        glassEntryLabel.textColor = .label
        glassEntryChevron.text = "›"
        glassEntryChevron.font = UIFont.systemFont(ofSize: 20, weight: .regular)
        glassEntryChevron.textColor = .tertiaryLabel
        glassEntryCard.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(glassEntryTapped)))

        glassCaptionLabel.text = glassDesc
        glassCaptionLabel.font = UIFont.systemFont(ofSize: 13, weight: .regular)
        glassCaptionLabel.textColor = .secondaryLabel
        glassCaptionLabel.numberOfLines = 0

        lightColumn.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(lightColumnTapped)))
        darkColumn.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(darkColumnTapped)))

        for v in [titleLabel, cardView] { v.translatesAutoresizingMaskIntoConstraints = false } // added to contentView below (26H05 scroll view)
        for v in [lightColumn, darkColumn, divider, autoRow, divider2, optionsRow] { v.translatesAutoresizingMaskIntoConstraints = false; cardView.addSubview(v) }
        for v in [lightPreview, lightNameLabel, lightRadio] { v.translatesAutoresizingMaskIntoConstraints = false; lightColumn.addSubview(v) }
        for v in [darkPreview, darkNameLabel, darkRadio] { v.translatesAutoresizingMaskIntoConstraints = false; darkColumn.addSubview(v) }
        for v in [autoLabel, autoSwitch] { v.translatesAutoresizingMaskIntoConstraints = false; autoRow.addSubview(v) }
        for v in [optionsLabel, optionsValueLabel, optionsChevron] { v.translatesAutoresizingMaskIntoConstraints = false; optionsRow.addSubview(v) }
        for v in [autoCaptionLabel, glassEntryCard, glassCaptionLabel] { v.translatesAutoresizingMaskIntoConstraints = false }
        for v in [glassEntryLabel, glassEntryChevron] { v.translatesAutoresizingMaskIntoConstraints = false; glassEntryCard.addSubview(v) }

        // 26H05: scroll-view hierarchy first, so the constraint
        // block below installs against a real ancestor chain.
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        contentView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scrollView)
        scrollView.addSubview(contentView)
        contentView.addSubview(titleLabel)
        contentView.addSubview(cardView)
        contentView.addSubview(autoCaptionLabel)
        contentView.addSubview(glassEntryCard)
        contentView.addSubview(glassCaptionLabel)

        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        let topInset: CGFloat = embeddedInNavigationStack ? 16 : (isPad ? 132 : 64) // Embedded: safe area already clears the system nav bar. Overlay iPad: the top tab bar + native header strip occupy ~106pt, so the title starts below them (user 2026-11-21).
        // iPad width cap (user 2026-12-04: the preview cards
        // filled the screen): the whole content column is
        // capped at iPhone-Pro-Max width and centered, so the
        // 1.9-aspect previews stay phone-sized instead of
        // scaling with the screen width. iPhone widths never
        // reach either cap, so the phone layout is unchanged.
        let contentCap: CGFloat = isPad ? 430 : 600
        baseTopInset = topInset
        let titleTop = titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: topInset)
        titleTopConstraint = titleTop
        NSLayoutConstraint.activate([
            titleTop,
            // iPad: the section header aligns with the centered
            // card column (card margin 16 + 12 = the phone's 28).
            isPad ? titleLabel.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 12)
                  : titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 28),
            isPad ? titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: cardView.trailingAnchor, constant: -12)
                  : titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -28),

            cardView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 10),
            cardView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            cardView.leadingAnchor.constraint(greaterThanOrEqualTo: contentView.leadingAnchor, constant: 16),
            cardView.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -16),
            cardView.widthAnchor.constraint(lessThanOrEqualToConstant: contentCap), // Wide screens (iPad / Duo): cap the card so the 1.9-aspect previews stay phone-sized and fit the screen height; iPhone widths are under the cap and unchanged (user 2026-11-21; iPad cap tightened 2026-12-04).

            lightColumn.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 24),
            lightColumn.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 24),
            lightColumn.trailingAnchor.constraint(equalTo: darkColumn.leadingAnchor, constant: -16),
            lightColumn.widthAnchor.constraint(equalTo: darkColumn.widthAnchor),

            darkColumn.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 24),
            darkColumn.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -24),

            lightPreview.topAnchor.constraint(equalTo: lightColumn.topAnchor),
            lightPreview.leadingAnchor.constraint(equalTo: lightColumn.leadingAnchor),
            lightPreview.trailingAnchor.constraint(equalTo: lightColumn.trailingAnchor),
            lightPreview.heightAnchor.constraint(equalTo: lightPreview.widthAnchor, multiplier: 1.9),

            darkPreview.topAnchor.constraint(equalTo: darkColumn.topAnchor),
            darkPreview.leadingAnchor.constraint(equalTo: darkColumn.leadingAnchor),
            darkPreview.trailingAnchor.constraint(equalTo: darkColumn.trailingAnchor),
            darkPreview.heightAnchor.constraint(equalTo: darkPreview.widthAnchor, multiplier: 1.9),

            lightNameLabel.topAnchor.constraint(equalTo: lightPreview.bottomAnchor, constant: 12),
            lightNameLabel.leadingAnchor.constraint(equalTo: lightColumn.leadingAnchor),
            lightNameLabel.trailingAnchor.constraint(equalTo: lightColumn.trailingAnchor),

            darkNameLabel.topAnchor.constraint(equalTo: darkPreview.bottomAnchor, constant: 12),
            darkNameLabel.leadingAnchor.constraint(equalTo: darkColumn.leadingAnchor),
            darkNameLabel.trailingAnchor.constraint(equalTo: darkColumn.trailingAnchor),

            lightRadio.topAnchor.constraint(equalTo: lightNameLabel.bottomAnchor, constant: 10),
            lightRadio.centerXAnchor.constraint(equalTo: lightColumn.centerXAnchor),
            lightRadio.widthAnchor.constraint(equalToConstant: 28),
            lightRadio.heightAnchor.constraint(equalToConstant: 28),
            lightRadio.bottomAnchor.constraint(equalTo: lightColumn.bottomAnchor),

            darkRadio.topAnchor.constraint(equalTo: darkNameLabel.bottomAnchor, constant: 10),
            darkRadio.centerXAnchor.constraint(equalTo: darkColumn.centerXAnchor),
            darkRadio.widthAnchor.constraint(equalToConstant: 28),
            darkRadio.heightAnchor.constraint(equalToConstant: 28),
            darkRadio.bottomAnchor.constraint(equalTo: darkColumn.bottomAnchor),

            divider.topAnchor.constraint(equalTo: lightColumn.bottomAnchor, constant: 24),
            divider.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 24),
            divider.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -24),
            divider.heightAnchor.constraint(equalToConstant: 0.5),

            autoRow.topAnchor.constraint(equalTo: divider.bottomAnchor, constant: 8),
            autoRow.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 24),
            autoRow.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -24),
            autoRow.heightAnchor.constraint(equalToConstant: 56),

            autoLabel.leadingAnchor.constraint(equalTo: autoRow.leadingAnchor),
            autoLabel.centerYAnchor.constraint(equalTo: autoRow.centerYAnchor),
            autoSwitch.trailingAnchor.constraint(equalTo: autoRow.trailingAnchor),
            autoSwitch.centerYAnchor.constraint(equalTo: autoRow.centerYAnchor),

            divider2.topAnchor.constraint(equalTo: autoRow.bottomAnchor, constant: 8),
            divider2.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 24),
            divider2.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -24),
            divider2.heightAnchor.constraint(equalToConstant: 0.5),

            optionsRow.topAnchor.constraint(equalTo: divider2.bottomAnchor, constant: 8),
            optionsRow.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 24),
            optionsRow.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -24),
            optionsRow.heightAnchor.constraint(equalToConstant: 56),
            optionsRow.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -12),

            optionsLabel.leadingAnchor.constraint(equalTo: optionsRow.leadingAnchor),
            optionsLabel.centerYAnchor.constraint(equalTo: optionsRow.centerYAnchor),
            optionsChevron.trailingAnchor.constraint(equalTo: optionsRow.trailingAnchor),
            optionsChevron.centerYAnchor.constraint(equalTo: optionsRow.centerYAnchor),
            optionsValueLabel.trailingAnchor.constraint(equalTo: optionsChevron.leadingAnchor, constant: -6),
            optionsValueLabel.centerYAnchor.constraint(equalTo: optionsRow.centerYAnchor),

            autoCaptionLabel.topAnchor.constraint(equalTo: cardView.bottomAnchor, constant: 8),
            isPad ? autoCaptionLabel.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 12)
                  : autoCaptionLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 28),
            isPad ? autoCaptionLabel.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -12)
                  : autoCaptionLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -28),

            glassEntryCard.topAnchor.constraint(equalTo: autoCaptionLabel.bottomAnchor, constant: 20),
            glassEntryCard.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            glassEntryCard.leadingAnchor.constraint(greaterThanOrEqualTo: contentView.leadingAnchor, constant: 16),
            glassEntryCard.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -16),
            glassEntryCard.widthAnchor.constraint(lessThanOrEqualToConstant: contentCap),
            glassEntryCard.heightAnchor.constraint(equalToConstant: 56),

            glassEntryLabel.leadingAnchor.constraint(equalTo: glassEntryCard.leadingAnchor, constant: 24),
            glassEntryLabel.centerYAnchor.constraint(equalTo: glassEntryCard.centerYAnchor),
            glassEntryChevron.trailingAnchor.constraint(equalTo: glassEntryCard.trailingAnchor, constant: -24),
            glassEntryChevron.centerYAnchor.constraint(equalTo: glassEntryCard.centerYAnchor),

            glassCaptionLabel.topAnchor.constraint(equalTo: glassEntryCard.bottomAnchor, constant: 8),
            isPad ? glassCaptionLabel.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 12)
                  : glassCaptionLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 28),
            isPad ? glassCaptionLabel.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -12)
                  : glassCaptionLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -28),
        ])

        // 26H06: options inner page — 定时切换外观 (redesigned
        // 2026-11-30 after the user's iOS Settings mockup):
        // flavour card （日落到日出 / 自定义时段， blue check on
        // the right) over a times card （浅色 / 深色， time on the
        // right; tapping a time expands a native wheel picker
        // inline). All colours are system colours, so the page
        // follows light/dark automatically.
        optionsPage.backgroundColor = .systemBackground
        optionsPage.isHidden = true
        for card in [optionsCard, timesCard] {
            card.backgroundColor = .secondarySystemBackground
            card.applyAppleCorner(radius: 28)
            card.clipsToBounds = true
        }
        sunsetRowLabel.text = sunsetTitle
        customRowLabel.text = customTitle
        lightTimeLabel.text = lightTitle
        darkTimeLabel.text = darkTitle
        for lab in [sunsetRowLabel, customRowLabel, lightTimeLabel, darkTimeLabel] {
            lab.font = UIFont.systemFont(ofSize: 17, weight: .regular)
            lab.textColor = .label
            lab.setContentCompressionResistancePriority(.required, for: .horizontal)
        }
        for val in [lightTimeValue, darkTimeValue] {
            val.font = UIFont.systemFont(ofSize: 17, weight: .regular)
            val.textColor = .secondaryLabel
            val.textAlignment = .right
        }
        for check in [sunsetCheck, customCheck] {
            check.image = UIImage(systemName: "checkmark")?.withConfiguration(UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold))
            check.tintColor = .systemBlue
            check.contentMode = .scaleAspectFit
        }
        for wheel in [lightWheel, darkWheel] {
            wheel.datePickerMode = .time
            wheel.preferredDatePickerStyle = .wheels
            wheel.minuteInterval = 5
            wheel.addTarget(self, action: #selector(schedulePickerChanged), for: .valueChanged)
            wheel.isHidden = true
        }
        sunsetRow.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(sunsetRowTapped)))
        customRow.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(customRowTapped)))
        lightTimeRow.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(lightTimeRowTapped)))
        darkTimeRow.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(darkTimeRowTapped)))
        let optDivider1 = UIView(); optDivider1.backgroundColor = .separator
        let optDivider2 = UIView(); optDivider2.backgroundColor = .separator
        for v in [optionsPage, optionsCard, timesCard, sunsetRow, customRow, lightTimeRow, darkTimeRow, lightWheel, darkWheel, optDivider1, optDivider2] { v.translatesAutoresizingMaskIntoConstraints = false }
        for v in [sunsetRowLabel, sunsetCheck] { v.translatesAutoresizingMaskIntoConstraints = false; sunsetRow.addSubview(v) }
        for v in [customRowLabel, customCheck] { v.translatesAutoresizingMaskIntoConstraints = false; customRow.addSubview(v) }
        for v in [lightTimeLabel, lightTimeValue] { v.translatesAutoresizingMaskIntoConstraints = false; lightTimeRow.addSubview(v) }
        for v in [darkTimeLabel, darkTimeValue] { v.translatesAutoresizingMaskIntoConstraints = false; darkTimeRow.addSubview(v) }
        for v in [sunsetRow, optDivider1, customRow] { optionsCard.addSubview(v) }
        for v in [lightTimeRow, lightWheel, optDivider2, darkTimeRow, darkWheel] { timesCard.addSubview(v) }
        optionsPage.addSubview(optionsCard)
        optionsPage.addSubview(timesCard)
        addSubview(optionsPage)
        let optionsCardTop = optionsCard.topAnchor.constraint(equalTo: optionsPage.topAnchor, constant: topInset)
        optionsCardTopConstraint = optionsCardTop
        // Card width (2026-11-30 fix): centerX + >= / <= margins
        // + a width cap alone leave the width ambiguous and the
        // solver collapsed the card to the narrowest content
        // chain (the narrow-capsule bug). Pin width to the page
        // width minus margins at priority 750: iPhone fills the
        // width, iPad keeps the required width cap, centered.
        let optionsCardWidth = optionsCard.widthAnchor.constraint(equalTo: optionsPage.widthAnchor, constant: -32)
        optionsCardWidth.priority = UILayoutPriority(750)
        let timesCardWidth = timesCard.widthAnchor.constraint(equalTo: optionsPage.widthAnchor, constant: -32)
        timesCardWidth.priority = UILayoutPriority(750)
        let lightWheelH = lightWheel.heightAnchor.constraint(equalToConstant: 0)
        lightWheelHeight = lightWheelH
        let darkWheelH = darkWheel.heightAnchor.constraint(equalToConstant: 0)
        darkWheelHeight = darkWheelH
        NSLayoutConstraint.activate([
            optionsPage.topAnchor.constraint(equalTo: topAnchor),
            optionsPage.leadingAnchor.constraint(equalTo: leadingAnchor),
            optionsPage.trailingAnchor.constraint(equalTo: trailingAnchor),
            optionsPage.bottomAnchor.constraint(equalTo: bottomAnchor),
            optionsCardTop,
            optionsCardWidth,
            optionsCard.centerXAnchor.constraint(equalTo: optionsPage.centerXAnchor),
            optionsCard.leadingAnchor.constraint(greaterThanOrEqualTo: optionsPage.leadingAnchor, constant: 16),
            optionsCard.trailingAnchor.constraint(lessThanOrEqualTo: optionsPage.trailingAnchor, constant: -16),
            optionsCard.widthAnchor.constraint(lessThanOrEqualToConstant: contentCap),
            sunsetRow.topAnchor.constraint(equalTo: optionsCard.topAnchor, constant: 8),
            sunsetRow.leadingAnchor.constraint(equalTo: optionsCard.leadingAnchor, constant: 24),
            sunsetRow.trailingAnchor.constraint(equalTo: optionsCard.trailingAnchor, constant: -24),
            sunsetRow.heightAnchor.constraint(equalToConstant: 56),
            sunsetRowLabel.leadingAnchor.constraint(equalTo: sunsetRow.leadingAnchor),
            sunsetRowLabel.centerYAnchor.constraint(equalTo: sunsetRow.centerYAnchor),
            sunsetRowLabel.trailingAnchor.constraint(lessThanOrEqualTo: sunsetCheck.leadingAnchor, constant: -8),
            sunsetCheck.trailingAnchor.constraint(equalTo: sunsetRow.trailingAnchor),
            sunsetCheck.centerYAnchor.constraint(equalTo: sunsetRow.centerYAnchor),
            sunsetCheck.widthAnchor.constraint(equalToConstant: 20),
            sunsetCheck.heightAnchor.constraint(equalToConstant: 20),
            optDivider1.topAnchor.constraint(equalTo: sunsetRow.bottomAnchor),
            optDivider1.leadingAnchor.constraint(equalTo: optionsCard.leadingAnchor, constant: 24),
            optDivider1.trailingAnchor.constraint(equalTo: optionsCard.trailingAnchor, constant: -24),
            optDivider1.heightAnchor.constraint(equalToConstant: 0.5),
            customRow.topAnchor.constraint(equalTo: optDivider1.bottomAnchor),
            customRow.leadingAnchor.constraint(equalTo: optionsCard.leadingAnchor, constant: 24),
            customRow.trailingAnchor.constraint(equalTo: optionsCard.trailingAnchor, constant: -24),
            customRow.heightAnchor.constraint(equalToConstant: 56),
            customRow.bottomAnchor.constraint(equalTo: optionsCard.bottomAnchor, constant: -8),
            customRowLabel.leadingAnchor.constraint(equalTo: customRow.leadingAnchor),
            customRowLabel.centerYAnchor.constraint(equalTo: customRow.centerYAnchor),
            customRowLabel.trailingAnchor.constraint(lessThanOrEqualTo: customCheck.leadingAnchor, constant: -8),
            customCheck.trailingAnchor.constraint(equalTo: customRow.trailingAnchor),
            customCheck.centerYAnchor.constraint(equalTo: customRow.centerYAnchor),
            customCheck.widthAnchor.constraint(equalToConstant: 20),
            customCheck.heightAnchor.constraint(equalToConstant: 20),
            timesCard.topAnchor.constraint(equalTo: optionsCard.bottomAnchor, constant: 20),
            timesCardWidth,
            timesCard.centerXAnchor.constraint(equalTo: optionsPage.centerXAnchor),
            timesCard.leadingAnchor.constraint(greaterThanOrEqualTo: optionsPage.leadingAnchor, constant: 16),
            timesCard.trailingAnchor.constraint(lessThanOrEqualTo: optionsPage.trailingAnchor, constant: -16),
            timesCard.widthAnchor.constraint(lessThanOrEqualToConstant: contentCap),
            lightTimeRow.topAnchor.constraint(equalTo: timesCard.topAnchor, constant: 8),
            lightTimeRow.leadingAnchor.constraint(equalTo: timesCard.leadingAnchor, constant: 24),
            lightTimeRow.trailingAnchor.constraint(equalTo: timesCard.trailingAnchor, constant: -24),
            lightTimeRow.heightAnchor.constraint(equalToConstant: 56),
            lightTimeLabel.leadingAnchor.constraint(equalTo: lightTimeRow.leadingAnchor),
            lightTimeLabel.centerYAnchor.constraint(equalTo: lightTimeRow.centerYAnchor),
            lightTimeLabel.trailingAnchor.constraint(lessThanOrEqualTo: lightTimeValue.leadingAnchor, constant: -8),
            lightTimeValue.trailingAnchor.constraint(equalTo: lightTimeRow.trailingAnchor),
            lightTimeValue.centerYAnchor.constraint(equalTo: lightTimeRow.centerYAnchor),
            lightWheel.topAnchor.constraint(equalTo: lightTimeRow.bottomAnchor),
            lightWheel.leadingAnchor.constraint(equalTo: timesCard.leadingAnchor, constant: 24),
            lightWheel.trailingAnchor.constraint(equalTo: timesCard.trailingAnchor, constant: -24),
            lightWheelH,
            optDivider2.topAnchor.constraint(equalTo: lightWheel.bottomAnchor),
            optDivider2.leadingAnchor.constraint(equalTo: timesCard.leadingAnchor, constant: 24),
            optDivider2.trailingAnchor.constraint(equalTo: timesCard.trailingAnchor, constant: -24),
            optDivider2.heightAnchor.constraint(equalToConstant: 0.5),
            darkTimeRow.topAnchor.constraint(equalTo: optDivider2.bottomAnchor),
            darkTimeRow.leadingAnchor.constraint(equalTo: timesCard.leadingAnchor, constant: 24),
            darkTimeRow.trailingAnchor.constraint(equalTo: timesCard.trailingAnchor, constant: -24),
            darkTimeRow.heightAnchor.constraint(equalToConstant: 56),
            darkTimeLabel.leadingAnchor.constraint(equalTo: darkTimeRow.leadingAnchor),
            darkTimeLabel.centerYAnchor.constraint(equalTo: darkTimeRow.centerYAnchor),
            darkTimeLabel.trailingAnchor.constraint(lessThanOrEqualTo: darkTimeValue.leadingAnchor, constant: -8),
            darkTimeValue.trailingAnchor.constraint(equalTo: darkTimeRow.trailingAnchor),
            darkTimeValue.centerYAnchor.constraint(equalTo: darkTimeRow.centerYAnchor),
            darkWheel.topAnchor.constraint(equalTo: darkTimeRow.bottomAnchor),
            darkWheel.leadingAnchor.constraint(equalTo: timesCard.leadingAnchor, constant: 24),
            darkWheel.trailingAnchor.constraint(equalTo: timesCard.trailingAnchor, constant: -24),
            darkWheelH,
            darkWheel.bottomAnchor.constraint(equalTo: timesCard.bottomAnchor, constant: -8),
        ])

        // Liquid Glass inner page: container only — the
        // LiquidGlassSettingsViewController is embedded as a
        // child VC on first open (embedGlassSettingsIfNeeded).
        glassPage.backgroundColor = .systemBackground
        glassPage.isHidden = true
        glassPage.translatesAutoresizingMaskIntoConstraints = false
        addSubview(glassPage)
        NSLayoutConstraint.activate([
            glassPage.topAnchor.constraint(equalTo: topAnchor),
            glassPage.leadingAnchor.constraint(equalTo: leadingAnchor),
            glassPage.trailingAnchor.constraint(equalTo: trailingAnchor),
            glassPage.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        // 26H05: scroll-view constraints (hierarchy set up above).
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),
            contentView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
            glassCaptionLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -24),
        ])

        updateRadios()
        updateOptionsUI()
    }

    // 26H08 fix: keep the page content below the host's 44pt
    // header strip (the docked back button occupies
    // safeTop+2 .. safeTop+42). The designed inset is the
    // floor; on tall-safe-area phones (Dynamic Island) the
    // strip bottom + 12pt breathing room wins, so the glass
    // back disc no longer straddles the card corners.
    override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        // Embedded in the nav stack there is no host strip to
        // clear; the safe area already starts below the bar.
        let inset = embeddedInNavigationStack ? baseTopInset : max(baseTopInset, safeAreaInsets.top + 56)
        titleTopConstraint?.constant = inset
        optionsCardTopConstraint?.constant = inset
        updateGlassSettingsInsets()
    }

    // MARK: - Liquid Glass page (LiquidGlassSettingsViewController)

    /// Embed the user-supplied Liquid Glass settings VC as a
    /// child of the host view controller, filling the glass
    /// inner page. Back button / title strip / bottom-bar
    /// behaviour stay with the host (same as the old page).
    private func embedGlassSettingsIfNeeded() {
        guard glassSettingsVC == nil, let parent = nearestViewController() else { return }
        let vc = LiquidGlassSettingsViewController()
        vc.localizedTitle = glassTitleText
        vc.searchPlaceholder = searchTitleText
        vc.footnoteText = glassHintText
        vc.historyTitle = glassHistoryTitleText
        vc.historyDefaultTitle = glassHistoryDefaultText
        vc.bundledPreviewImage = bundledGlassPreviewImage()
        vc.previewImage = currentGlassPreviewImage() ?? vc.bundledPreviewImage
        parent.addChild(vc)
        vc.view.translatesAutoresizingMaskIntoConstraints = false
        glassPage.addSubview(vc.view)
        NSLayoutConstraint.activate([
            vc.view.topAnchor.constraint(equalTo: glassPage.topAnchor),
            vc.view.leadingAnchor.constraint(equalTo: glassPage.leadingAnchor),
            vc.view.trailingAnchor.constraint(equalTo: glassPage.trailingAnchor),
            vc.view.bottomAnchor.constraint(equalTo: glassPage.bottomAnchor),
        ])
        vc.didMove(toParent: parent)
        glassSettingsVC = vc
        updateGlassSettingsInsets()
    }

    /// The host's 44pt header strip (docked back button) sits
    /// below the safe area; push the embedded VC's safe area
    /// down so its preview clears the strip — same inset math
    /// as the old glass page (max(baseTopInset, safeTop+56),
    /// minus the VC's own 12pt top padding).
    private func updateGlassSettingsInsets() {
        guard let vc = glassSettingsVC else { return }
        let inset = embeddedInNavigationStack ? baseTopInset : max(baseTopInset, safeAreaInsets.top + 56)
        vc.additionalSafeAreaInsets = UIEdgeInsets(
            top: max(0, inset - safeAreaInsets.top - 12),
            left: 0, bottom: 0, right: 0)
    }

    override func willMove(toSuperview newSuperview: UIView?) {
        super.willMove(toSuperview: newSuperview)
        if newSuperview == nil, let vc = glassSettingsVC {
            vc.willMove(toParent: nil)
            vc.view.removeFromSuperview()
            vc.removeFromParent()
            glassSettingsVC = nil
        }
    }

    private func bundledGlassPreviewImage() -> UIImage? {
        if let img = UIImage(named: "GlassPreview") { return img }
        if let path = Bundle.main.path(forResource: "GlassPreview", ofType: "jpg") {
            return UIImage(contentsOfFile: path)
        }
        return nil
    }

    private func currentGlassPreviewImage() -> UIImage? {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let url = dir.appendingPathComponent("glass-preview-custom.jpg")
        return UIImage(contentsOfFile: url.path)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Inner pages (26H06)

    private func showPage(_ page: String) {
        guard page != currentPage else { return }
        if page == "glass" { embedGlassSettingsIfNeeded() }
        let incoming: UIView = page == "options" ? optionsPage : (page == "glass" ? glassPage : scrollView)
        let outgoing: UIView = currentPage == "options" ? optionsPage : (currentPage == "glass" ? glassPage : scrollView)
        currentPage = page
        incoming.isHidden = false
        incoming.alpha = 0
        incoming.transform = CGAffineTransform(translationX: page == "main" ? -24 : 24, y: 0)
        UIView.animate(withDuration: 0.25, delay: 0, options: [.curveEaseOut], animations: {
            incoming.alpha = 1
            incoming.transform = .identity
            outgoing.alpha = 0
        }, completion: { _ in
            outgoing.isHidden = true
            outgoing.alpha = 1
        })
        onPageChange?(page)
    }

    // Host back-button interception: true when an inner page was
    // open and has been closed back to the main page.
    func handleBack() -> Bool {
        guard currentPage != "main" else { return false }
        showPage("main")
        return true
    }

    @objc private func optionsRowTapped() { showPage("options") }
    @objc private func glassEntryTapped() { showPage("glass") }

    @objc private func sunsetRowTapped() {
        autoFlavor = "sunset"
        autoMode = true
        // The host computes today's sunrise/sunset and persists
        // them as the schedule times; adopt them locally so the
        // times card shows the real solar times.
        if let t = onSunsetChange?() {
            lightAt = t.0
            darkAt = t.1
            lightWheel.date = Self.date(fromTimeString: lightAt)
            darkWheel.date = Self.date(fromTimeString: darkAt)
        }
        selectedKey = scheduleIsDark() ? "dark" : "light"
        updateRadios()
        updateOptionsUI()
    }

    @objc private func customRowTapped() {
        autoFlavor = "schedule"
        autoMode = true
        selectedKey = scheduleIsDark() ? "dark" : "light"
        onScheduleChange?(lightAt, darkAt)
        updateRadios()
        updateOptionsUI()
    }

    @objc private func lightTimeRowTapped() { toggleWheel("light") }
    @objc private func darkTimeRowTapped() { toggleWheel("dark") }

    // Inline wheel expansion, like iOS Settings: tapping a time
    // row opens its wheel under the row (and closes the other).
    private func toggleWheel(_ which: String) {
        guard autoFlavor == "schedule" else { return }
        expandedWheel = expandedWheel == which ? nil : which
        let lh: CGFloat = expandedWheel == "light" ? 216 : 0
        let dh: CGFloat = expandedWheel == "dark" ? 216 : 0
        lightWheel.isHidden = lh == 0
        darkWheel.isHidden = dh == 0
        lightWheelHeight?.constant = lh
        darkWheelHeight?.constant = dh
        UIView.animate(withDuration: 0.3) { self.layoutIfNeeded() }
    }

    @objc private func schedulePickerChanged() {
        lightAt = Self.timeString(lightWheel.date)
        darkAt = Self.timeString(darkWheel.date)
        if autoFlavor == "schedule" {
            selectedKey = scheduleIsDark() ? "dark" : "light"
            onScheduleChange?(lightAt, darkAt)
            updateRadios()
        }
        updateOptionsUI()
    }

    private static func timeString(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }

    private static func date(fromTimeString s: String) -> Date {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm"
        return f.date(from: s) ?? Date()
    }

    private func scheduleIsDark() -> Bool {
        func mins(_ s: String) -> Int {
            let p = s.split(separator: ":")
            return (Int(p.first ?? "0") ?? 0) * 60 + (Int(p.last ?? "0") ?? 0)
        }
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        let n = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        let l = mins(lightAt), d = mins(darkAt)
        if l <= d { return n >= d || n < l }
        return n >= d && n < l
    }

    private func updateOptionsUI() {
        let sunset = autoFlavor == "sunset"
        let sched = autoFlavor == "schedule"
        sunsetCheck.isHidden = !sunset
        customCheck.isHidden = !sched
        // Times are editable only in 自定义时段； in 日落到日出
        // they show today's computed sunrise/sunset, greyed.
        timesCard.alpha = sched ? 1 : 0.4
        lightTimeValue.text = lightAt
        darkTimeValue.text = darkAt
        if !sched && expandedWheel != nil {
            expandedWheel = nil
            lightWheel.isHidden = true
            darkWheel.isHidden = true
            lightWheelHeight?.constant = 0
            darkWheelHeight?.constant = 0
        }
        optionsValueLabel.text = sunset ? sunsetTitleText : (sched ? "\(lightAt)–\(darkAt)" : systemTitleText)
        autoCaptionLabel.text = sunset ? sunsetDescText : (sched ? autoDescText : systemDescText)
    }

    private func nearestViewController() -> UIViewController? {
        var responder: UIResponder? = self
        while let r = responder {
            if let vc = r as? UIViewController { return vc }
            responder = r.next
        }
        return nil
    }

    // Initial state from the web's theme ("system" | "light" |
    // "dark" | "schedule"). When the theme is "system", the
    // checked card is the effective (system) appearance, passed
    // in as effectiveDark.
    func configure(theme: String, effectiveDark: Bool, lightAt: String, darkAt: String, sunset: Bool) {
        self.lightAt = lightAt.isEmpty ? "07:00" : lightAt
        self.darkAt = darkAt.isEmpty ? "19:00" : darkAt
        lightWheel.date = Self.date(fromTimeString: self.lightAt)
        darkWheel.date = Self.date(fromTimeString: self.darkAt)
        if theme == "light" || theme == "dark" {
            autoMode = false
            selectedKey = theme
        } else if theme == "schedule" {
            autoMode = true
            autoFlavor = sunset ? "sunset" : "schedule"
            selectedKey = scheduleIsDark() ? "dark" : "light"
        } else {
            autoMode = true
            autoFlavor = "system"
            selectedKey = effectiveDark ? "dark" : "light"
        }
        updateRadios()
        updateOptionsUI()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        // System appearance changed while 自动 is ON (system
        // flavour): the checked card follows the new appearance.
        if autoMode && autoFlavor == "system", previousTraitCollection?.userInterfaceStyle != traitCollection.userInterfaceStyle {
            selectedKey = effectiveKey()
            updateRadios()
        }
    }

    private func effectiveKey() -> String {
        return traitCollection.userInterfaceStyle == .dark ? "dark" : "light"
    }

    private func selectCard(_ key: String) {
        autoMode = false
        selectedKey = key
        updateRadios()
        onThemeChange?(key)
    }

    @objc private func radioTapped(_ sender: UIButton) {
        selectCard(sender.tag == 0 ? "light" : "dark")
    }

    @objc private func lightColumnTapped() { selectCard("light") }
    @objc private func darkColumnTapped() { selectCard("dark") }

    @objc private func autoSwitchChanged() {
        autoMode = autoSwitch.isOn
        if autoMode {
            if autoFlavor == "schedule" {
                selectedKey = scheduleIsDark() ? "dark" : "light"
                onScheduleChange?(lightAt, darkAt)
            } else if autoFlavor == "sunset" {
                if let t = onSunsetChange?() {
                    lightAt = t.0
                    darkAt = t.1
                    lightWheel.date = Self.date(fromTimeString: lightAt)
                    darkWheel.date = Self.date(fromTimeString: darkAt)
                }
                selectedKey = scheduleIsDark() ? "dark" : "light"
            } else {
                onThemeChange?("system")
                selectedKey = effectiveKey()
            }
        } else {
            // Turning 自动 off keeps the current look as the explicit
            // choice, so the appearance does not jump.
            let key = autoFlavor == "system" ? effectiveKey() : (scheduleIsDark() ? "dark" : "light")
            selectedKey = key
            onThemeChange?(key)
        }
        updateRadios()
    }

    private func updateRadios() {
        styleRadio(lightRadio, selected: selectedKey == "light")
        styleRadio(darkRadio, selected: selectedKey == "dark")
        autoSwitch.isOn = autoMode
        // 2026-12-13 fix (user: 点深色不能立即切换为深色模式):
        // this picker is a native overlay whose colours are all
        // system colours, but nothing pinned its trait to the
        // APP theme — tapping 深色 flipped the web behind it
        // while this page stayed on the SYSTEM appearance, so
        // it looked like nothing switched. Pin the override to
        // the effective choice (selectedKey is the effective
        // appearance in manual/schedule/sunset modes); 自动 +
        // 跟随系统 stays unspecified so the page follows the
        // system live (traitCollectionDidChange keeps the
        // checked card in sync there).
        if autoMode && autoFlavor == "system" {
            overrideUserInterfaceStyle = .unspecified
        } else {
            overrideUserInterfaceStyle = selectedKey == "dark" ? .dark : .light
        }
    }

    private func styleRadio(_ radio: UIButton, selected: Bool) {
        if selected {
            radio.backgroundColor = .systemBlue
            radio.layer.borderWidth = 0
            radio.layer.borderColor = nil
            let check = UIImage(systemName: "checkmark")?.withConfiguration(UIImage.SymbolConfiguration(pointSize: 14, weight: .bold))
            radio.setImage(check, for: .normal)
            radio.tintColor = .white
        } else {
            radio.backgroundColor = .clear
            radio.layer.borderWidth = 2
            radio.layer.borderColor = UIColor.systemGray3.cgColor
            radio.setImage(nil, for: .normal)
        }
    }
}

// One Light/Dark preview card (user 2026-12-12: replace both
// with the supplied posters — first image light, second dark —
// auto-adapting to the screen size). The card's width follows
// the screen (equal columns inside the capped card, height
// 1.9x width); the poster fills it edge-to-edge with
// scaleAspectFill, so it scales/crops to any screen size
// (iPhone / iPad / Duo) with no letterbox bars. The source
// posters are 852x1846 / 851x1849, close to the card aspect,
// so the centre crop only trims a little sky/track.
final class PreviewCardView: UIView {
    init(dark: Bool) {
        super.init(frame: .zero)
        backgroundColor = dark ? .black : .white
        applyAppleCorner(radius: 20)
        clipsToBounds = true
        isUserInteractionEnabled = false
        // Same universal posters as the native splash (BUG04 dedup:
        // the former AppearanceLight/AppearanceDark bundle copies were
        // byte-identical duplicates of SplashST/SplashSTDark).
        let name = dark ? "SplashSTDark" : "SplashST"
        var image = UIImage(named: name)
        if image == nil, let path = Bundle.main.path(forResource: name, ofType: "jpg") {
            image = UIImage(contentsOfFile: path)
        }
        let imageView = UIImageView(image: image)
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(imageView)
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: topAnchor),
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    // Kept for the host's city-change call; the poster is
    // city-independent.
    func refreshPoster(city: String = "bj") {}

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
