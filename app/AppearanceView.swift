import UIKit
import PhotosUI

// Native Appearance picker (user 2026-11-19, 外观 → Apple UI SDK 27.2;
// restructured 2026-11-29 per the user's iOS-Settings-style mockups):
// main page = section header + card (Light/Dark preview cards with
// radios — images unchanged — 自动 switch row, 选项 row) + caption +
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
    // 26H05: Liquid Glass opacity sliders (user 2026-11-29).
    // scope is "tab" | "general" | "query"; value is opacity 0...1.
    // The 总 (master) slider drives all three scope sliders.
    var onGlassChange: ((String, Double) -> Void)?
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
    private let previewCard = UIView()
    private let previewImage = UIImageView()
    private let previewCircle = UIVisualEffectView()
    private let previewPill = UIVisualEffectView()
    private let glassHintLabel = UILabel()
    // 26A05: user-chosen Liquid Glass preview photo (user
    // 2026-12-03) — pick from the photo library, stored in
    // Application Support; restore returns to the bundled photo.
    private let photoButtonRow = UIStackView()
    private let pickPhotoButton = UIButton(type: .system)
    private let restorePhotoButton = UIButton(type: .system)
    private var queryOpacity: Double = 0.4
    // 26H05: Liquid Glass card
    private let glassCardView = UIView()
    private let glassTitleLabel = UILabel()
    private var glassRows: [(scope: String, label: UILabel, slider: UISlider, value: UILabel)] = []
    private var glassMasterSlider: UISlider?
    private var glassMasterValue: UILabel?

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
    private var previewCardTopConstraint: NSLayoutConstraint?
    private var baseTopInset: CGFloat = 64

    init(lightTitle: String, darkTitle: String, autoTitle: String, appearanceTitle: String, glassTitle: String, glassMasterTitle: String, glassTabTitle: String, glassGeneralTitle: String, glassQueryTitle: String, optionsTitle: String, systemTitle: String, scheduleTitle: String, sunsetTitle: String, customTitle: String, lightAtTitle: String, darkAtTitle: String, autoDesc: String, systemDesc: String, sunsetDesc: String, glassDesc: String, glassHint: String, searchTitle: String, glassPickPhotoTitle: String, glassRestorePhotoTitle: String) {
        super.init(frame: .zero)
        backgroundColor = .systemBackground
        autoDescText = autoDesc
        systemDescText = systemDesc
        systemTitleText = systemTitle
        sunsetTitleText = sunsetTitle
        sunsetDescText = sunsetDesc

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
        glassCardView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scrollView)
        scrollView.addSubview(contentView)
        contentView.addSubview(titleLabel)
        contentView.addSubview(cardView)
        contentView.addSubview(autoCaptionLabel)
        contentView.addSubview(glassEntryCard)
        contentView.addSubview(glassCaptionLabel)

        let topInset: CGFloat = UIDevice.current.userInterfaceIdiom == .pad ? 132 : 64 // iPad: the top tab bar + native header strip occupy ~106pt, so the title starts below them (user 2026-11-21).
        baseTopInset = topInset
        let titleTop = titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: topInset)
        titleTopConstraint = titleTop
        NSLayoutConstraint.activate([
            titleTop,
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 28),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -28),

            cardView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 10),
            cardView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            cardView.leadingAnchor.constraint(greaterThanOrEqualTo: contentView.leadingAnchor, constant: 16),
            cardView.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -16),
            cardView.widthAnchor.constraint(lessThanOrEqualToConstant: 600), // Wide screens (iPad / Duo): cap the card so the 1.9-aspect previews fit the screen height; iPhone widths are under the cap and unchanged (user 2026-11-21).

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
            autoCaptionLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 28),
            autoCaptionLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -28),

            glassEntryCard.topAnchor.constraint(equalTo: autoCaptionLabel.bottomAnchor, constant: 20),
            glassEntryCard.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            glassEntryCard.leadingAnchor.constraint(greaterThanOrEqualTo: contentView.leadingAnchor, constant: 16),
            glassEntryCard.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -16),
            glassEntryCard.widthAnchor.constraint(lessThanOrEqualToConstant: 600),
            glassEntryCard.heightAnchor.constraint(equalToConstant: 56),

            glassEntryLabel.leadingAnchor.constraint(equalTo: glassEntryCard.leadingAnchor, constant: 24),
            glassEntryLabel.centerYAnchor.constraint(equalTo: glassEntryCard.centerYAnchor),
            glassEntryChevron.trailingAnchor.constraint(equalTo: glassEntryCard.trailingAnchor, constant: -24),
            glassEntryChevron.centerYAnchor.constraint(equalTo: glassEntryCard.centerYAnchor),

            glassCaptionLabel.topAnchor.constraint(equalTo: glassEntryCard.bottomAnchor, constant: 8),
            glassCaptionLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 28),
            glassCaptionLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -28),
        ])

        // 26H05: Liquid Glass card — opacity sliders. 26H06:
        // lives on the glass inner page under the live preview.
        // 26H08 (user): a SINGLE slider drives every glass
        // surface (tab/general/query all follow it, storage
        // keys unchanged), and the row carries no left label —
        // just the slider and its percent value.
        glassCardView.backgroundColor = .secondarySystemBackground
        glassCardView.applyAppleCorner(radius: 28)
        glassCardView.clipsToBounds = true
        glassTitleLabel.text = glassTitle
        glassTitleLabel.font = UIFont.systemFont(ofSize: 17, weight: .semibold)
        glassTitleLabel.textColor = .label
        glassCardView.addSubview(glassTitleLabel)
        glassTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        // Single slider (scope "master"): no left label. The
        // per-scope title params stay in the init signature for
        // the call site; the label object is kept in glassRows
        // (never added to the hierarchy) so configureGlass /
        // glassSliderChanged keep their existing shape.
        let scopes: [(String, String)] = [("master", glassMasterTitle)]
        var prevRow: UIView = glassTitleLabel
        for (scope, title) in scopes {
            let row = UIView()
            let lab = UILabel()
            lab.text = title
            let slider = UISlider()
            slider.minimumValue = 0
            slider.maximumValue = 100
            slider.minimumTrackTintColor = .systemBlue
            slider.maximumTrackTintColor = .systemGray4
            // 26H08: user-supplied end glyphs (outline left, solid
            // right) as template images; the dynamic secondaryLabel
            // tint follows light/dark automatically.
            if let minImg = UIImage(named: "GlassSliderMin") {
                slider.minimumValueImage = minImg.withRenderingMode(.alwaysTemplate)
            }
            if let maxImg = UIImage(named: "GlassSliderMax") {
                slider.maximumValueImage = maxImg.withRenderingMode(.alwaysTemplate)
            }
            slider.tintColor = .secondaryLabel
            slider.tag = scopes.firstIndex(where: { $0.0 == scope }) ?? 0
            slider.addTarget(self, action: #selector(glassSliderChanged(_:)), for: .valueChanged)
            let val = UILabel()
            val.font = UIFont.systemFont(ofSize: 13)
            val.textColor = .secondaryLabel
            val.textAlignment = .right
            val.text = "0%"
            for v in [slider, val] { v.translatesAutoresizingMaskIntoConstraints = false; row.addSubview(v) }
            row.translatesAutoresizingMaskIntoConstraints = false
            glassCardView.addSubview(row)
            NSLayoutConstraint.activate([
                slider.leadingAnchor.constraint(equalTo: row.leadingAnchor),
                slider.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                val.leadingAnchor.constraint(equalTo: slider.trailingAnchor, constant: 8),
                val.trailingAnchor.constraint(equalTo: row.trailingAnchor),
                val.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                val.widthAnchor.constraint(equalToConstant: 44),
                row.leadingAnchor.constraint(equalTo: glassCardView.leadingAnchor, constant: 24),
                row.trailingAnchor.constraint(equalTo: glassCardView.trailingAnchor, constant: -24),
                row.heightAnchor.constraint(equalToConstant: 44),
                row.topAnchor.constraint(equalTo: prevRow.bottomAnchor, constant: 10),
            ])
            if scope == "master" { glassMasterSlider = slider; glassMasterValue = val }
            glassRows.append((scope, lab, slider, val))
            prevRow = row
        }
        NSLayoutConstraint.activate([
            glassTitleLabel.topAnchor.constraint(equalTo: glassCardView.topAnchor, constant: 20),
            glassTitleLabel.leadingAnchor.constraint(equalTo: glassCardView.leadingAnchor, constant: 24),
            glassTitleLabel.trailingAnchor.constraint(lessThanOrEqualTo: glassCardView.trailingAnchor, constant: -24),
            prevRow.bottomAnchor.constraint(equalTo: glassCardView.bottomAnchor, constant: -16),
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
        // + a <=600 cap alone leave the width ambiguous and the
        // solver collapsed the card to the narrowest content
        // chain (the narrow-capsule bug). Pin width to the page
        // width minus margins at priority 750: iPhone fills the
        // width, iPad keeps the required 600 cap, centered.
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
            optionsCard.widthAnchor.constraint(lessThanOrEqualToConstant: 600),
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
            timesCard.widthAnchor.constraint(lessThanOrEqualToConstant: 600),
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

        // 26H06: glass inner page — live preview + slider card.
        glassPage.backgroundColor = .systemBackground
        glassPage.isHidden = true
        previewCard.applyAppleCorner(radius: 28)
        previewCard.clipsToBounds = true
        previewCard.backgroundColor = .secondarySystemBackground
        previewImage.contentMode = .scaleAspectFill
        // 26H08: round the photo itself with the card's radius
        // so its square corners can never poke out, even if
        // container clipping lags (iOS 26 cornerConfiguration
        // does not clip subviews on its own).
        previewImage.applyAppleCorner(radius: 28)
        previewImage.clipsToBounds = true
        loadPreviewImage()
        // 26A05: photo buttons under the preview — choose a
        // library photo as the preview backdrop, or restore
        // the bundled one. Capsules matching the page's cards.
        for (button, title, symbol) in [(pickPhotoButton, glassPickPhotoTitle, "photo.on.rectangle"), (restorePhotoButton, glassRestorePhotoTitle, "arrow.counterclockwise")] {
            button.setTitle(title, for: .normal)
            button.setImage(UIImage(systemName: symbol)?.withConfiguration(UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)), for: .normal)
            button.tintColor = .label
            button.titleLabel?.font = UIFont.systemFont(ofSize: 15, weight: .regular)
            button.backgroundColor = .secondarySystemBackground
            button.applyAppleCorner(radius: 20)
            button.clipsToBounds = true
            button.contentEdgeInsets = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
            button.imageEdgeInsets = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 6)
        }
        pickPhotoButton.addTarget(self, action: #selector(pickPhotoTapped), for: .touchUpInside)
        restorePhotoButton.addTarget(self, action: #selector(restorePhotoTapped), for: .touchUpInside)
        photoButtonRow.axis = .horizontal
        photoButtonRow.spacing = 12
        photoButtonRow.alignment = .center
        photoButtonRow.addArrangedSubview(pickPhotoButton)
        photoButtonRow.addArrangedSubview(restorePhotoButton)
        updatePhotoButtons()
        previewCircle.applyAppleCorner(radius: 22)
        previewCircle.clipsToBounds = true
        previewPill.applyAppleCorner(radius: 22)
        previewPill.clipsToBounds = true
        let circleIcon = UIImageView(image: UIImage(systemName: "line.3.horizontal")?.withConfiguration(UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)))
        circleIcon.tintColor = .label
        circleIcon.contentMode = .scaleAspectFit
        let pillIcon = UIImageView(image: UIImage(systemName: "magnifyingglass")?.withConfiguration(UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)))
        pillIcon.tintColor = .secondaryLabel
        pillIcon.contentMode = .scaleAspectFit
        let pillLabel = UILabel()
        pillLabel.text = searchTitle
        pillLabel.font = UIFont.systemFont(ofSize: 16, weight: .regular)
        pillLabel.textColor = .secondaryLabel
        glassHintLabel.text = glassHint
        glassHintLabel.font = UIFont.systemFont(ofSize: 13, weight: .regular)
        glassHintLabel.textColor = .secondaryLabel
        glassHintLabel.numberOfLines = 0
        for v in [glassPage, previewCard, previewImage, previewCircle, previewPill, circleIcon, pillIcon, pillLabel, glassHintLabel, photoButtonRow, pickPhotoButton, restorePhotoButton] { v.translatesAutoresizingMaskIntoConstraints = false }
        previewCircle.contentView.addSubview(circleIcon)
        previewPill.contentView.addSubview(pillIcon)
        previewPill.contentView.addSubview(pillLabel)
        previewCard.addSubview(previewImage)
        previewCard.addSubview(previewCircle)
        previewCard.addSubview(previewPill)
        glassPage.addSubview(previewCard)
        glassPage.addSubview(photoButtonRow)
        glassPage.addSubview(glassCardView)
        glassPage.addSubview(glassHintLabel)
        addSubview(glassPage)
        let previewCardTop = previewCard.topAnchor.constraint(equalTo: glassPage.topAnchor, constant: topInset)
        previewCardTopConstraint = previewCardTop
        NSLayoutConstraint.activate([
            glassPage.topAnchor.constraint(equalTo: topAnchor),
            glassPage.leadingAnchor.constraint(equalTo: leadingAnchor),
            glassPage.trailingAnchor.constraint(equalTo: trailingAnchor),
            glassPage.bottomAnchor.constraint(equalTo: bottomAnchor),
            previewCardTop,
            previewCard.centerXAnchor.constraint(equalTo: glassPage.centerXAnchor),
            previewCard.leadingAnchor.constraint(greaterThanOrEqualTo: glassPage.leadingAnchor, constant: 16),
            previewCard.trailingAnchor.constraint(lessThanOrEqualTo: glassPage.trailingAnchor, constant: -16),
            previewCard.widthAnchor.constraint(lessThanOrEqualToConstant: 600),
            previewCard.heightAnchor.constraint(equalTo: previewCard.widthAnchor, multiplier: 0.8),
            previewImage.topAnchor.constraint(equalTo: previewCard.topAnchor),
            previewImage.leadingAnchor.constraint(equalTo: previewCard.leadingAnchor),
            previewImage.trailingAnchor.constraint(equalTo: previewCard.trailingAnchor),
            previewImage.bottomAnchor.constraint(equalTo: previewCard.bottomAnchor),
            previewCircle.leadingAnchor.constraint(equalTo: previewCard.leadingAnchor, constant: 16),
            previewCircle.bottomAnchor.constraint(equalTo: previewCard.bottomAnchor, constant: -16),
            previewCircle.widthAnchor.constraint(equalToConstant: 44),
            previewCircle.heightAnchor.constraint(equalToConstant: 44),
            circleIcon.centerXAnchor.constraint(equalTo: previewCircle.contentView.centerXAnchor),
            circleIcon.centerYAnchor.constraint(equalTo: previewCircle.contentView.centerYAnchor),
            previewPill.leadingAnchor.constraint(equalTo: previewCircle.trailingAnchor, constant: 10),
            previewPill.trailingAnchor.constraint(equalTo: previewCard.trailingAnchor, constant: -16),
            previewPill.bottomAnchor.constraint(equalTo: previewCard.bottomAnchor, constant: -16),
            previewPill.heightAnchor.constraint(equalToConstant: 44),
            pillIcon.leadingAnchor.constraint(equalTo: previewPill.contentView.leadingAnchor, constant: 14),
            pillIcon.centerYAnchor.constraint(equalTo: previewPill.contentView.centerYAnchor),
            pillIcon.widthAnchor.constraint(equalToConstant: 18),
            pillIcon.heightAnchor.constraint(equalToConstant: 18),
            pillLabel.leadingAnchor.constraint(equalTo: pillIcon.trailingAnchor, constant: 8),
            pillLabel.centerYAnchor.constraint(equalTo: previewPill.contentView.centerYAnchor),
            photoButtonRow.topAnchor.constraint(equalTo: previewCard.bottomAnchor, constant: 12),
            photoButtonRow.centerXAnchor.constraint(equalTo: glassPage.centerXAnchor),
            photoButtonRow.heightAnchor.constraint(equalToConstant: 40),
            pickPhotoButton.heightAnchor.constraint(equalToConstant: 40),
            restorePhotoButton.heightAnchor.constraint(equalToConstant: 40),
            glassCardView.topAnchor.constraint(equalTo: photoButtonRow.bottomAnchor, constant: 12),
            glassCardView.centerXAnchor.constraint(equalTo: glassPage.centerXAnchor),
            glassCardView.leadingAnchor.constraint(equalTo: glassPage.leadingAnchor, constant: 16),
            glassCardView.trailingAnchor.constraint(equalTo: glassPage.trailingAnchor, constant: -16),
            glassCardView.widthAnchor.constraint(lessThanOrEqualToConstant: 600),
            glassHintLabel.topAnchor.constraint(equalTo: glassCardView.bottomAnchor, constant: 8),
            glassHintLabel.leadingAnchor.constraint(equalTo: glassPage.leadingAnchor, constant: 28),
            glassHintLabel.trailingAnchor.constraint(equalTo: glassPage.trailingAnchor, constant: -28),
        ])
        updatePreviewGlass()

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
        let inset = max(baseTopInset, safeAreaInsets.top + 56)
        titleTopConstraint?.constant = inset
        optionsCardTopConstraint?.constant = inset
        previewCardTopConstraint?.constant = inset
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Inner pages (26H06)

    private func showPage(_ page: String) {
        guard page != currentPage else { return }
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

    // MARK: - Preview glass (26H06)

    private func previewGlassEffect(opacity: Double) -> UIVisualEffect {
        if #available(iOS 26.0, *) {
            // 26H08 fix (user: 「拉杆要真能调节透明度」): the
            // preview pill mimics the 线路查询 search pill,
            // whose real glass is .clear (makeClearGlassEffectView)
            // — the preview used .regular, whose built-in frost
            // left a grey layer even at 0%. .clear at 0% is
            // almost fully transparent (blur only), and the
            // tint alpha (same ×0.5 mapping as
            // AppDelegate.tintedGlassEffect) drives it to
            // noticeably occluding at 100%.
            let e = UIGlassEffect(style: .clear)
            if opacity > 0.001 {
                let a = CGFloat(min(max(opacity, 0), 1)) * 0.5
                e.tintColor = UIColor(dynamicProvider: { trait in
                    trait.userInterfaceStyle == .dark ? UIColor(white: 0, alpha: a) : UIColor(white: 1, alpha: a)
                })
            }
            return e
        }
        return UIBlurEffect(style: .systemUltraThinMaterial)
    }

    private func updatePreviewGlass() {
        // Separate effect instances per view (a shared
        // UIGlassEffect instance is not guaranteed to drive
        // two effect views identically).
        previewCircle.effect = previewGlassEffect(opacity: queryOpacity)
        previewPill.effect = previewGlassEffect(opacity: queryOpacity)
    }

    // MARK: - Custom preview photo (user 2026-12-03)

    // The picked photo lives in Application Support (local
    // only, never uploaded); when present it replaces the
    // bundled GlassPreview photo on every open.
    private func customPreviewURL() -> URL? {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        return dir.appendingPathComponent("glass-preview-custom.jpg")
    }

    private func loadPreviewImage() {
        if let url = customPreviewURL(), let img = UIImage(contentsOfFile: url.path) {
            previewImage.image = img
        } else if let img = UIImage(named: "GlassPreview") {
            previewImage.image = img
        } else if let path = Bundle.main.path(forResource: "GlassPreview", ofType: "jpg") {
            previewImage.image = UIImage(contentsOfFile: path)
        }
    }

    private func updatePhotoButtons() {
        let hasCustom = customPreviewURL().map { FileManager.default.fileExists(atPath: $0.path) } ?? false
        restorePhotoButton.isEnabled = hasCustom
        restorePhotoButton.alpha = hasCustom ? 1 : 0.4
    }

    private func saveCustomPreview(_ image: UIImage) {
        // Downscale to <=1600px (the card is at most 600pt
        // wide), JPEG 0.85 — same spirit as the avatar picker.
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
        DispatchQueue.main.async { [weak self] in
            self?.previewImage.image = resized
            self?.updatePhotoButtons()
        }
    }

    private func nearestViewController() -> UIViewController? {
        var responder: UIResponder? = self
        while let r = responder {
            if let vc = r as? UIViewController { return vc }
            responder = r.next
        }
        return nil
    }

    @objc private func pickPhotoTapped() {
        guard let vc = nearestViewController() else { return }
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.filter = .images
        config.selectionLimit = 1
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = self
        vc.present(picker, animated: true)
    }

    @objc private func restorePhotoTapped() {
        if let url = customPreviewURL() {
            try? FileManager.default.removeItem(at: url)
        }
        loadPreviewImage()
        updatePhotoButtons()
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

    // 26H05: seed the Liquid Glass sliders from the stored
    // opacities (0...1). The master shows their average.
    func configureGlass(tab: Double, general: Double, query: Double) {
        // Single slider shows the average; the preview follows
        // the slider, not the old per-scope query value.
        queryOpacity = (tab + general + query) / 3
        updatePreviewGlass()
        let vals: [String: Double] = ["tab": tab, "general": general, "query": query]
        for row in glassRows {
            if row.scope == "master" {
                let avg = (tab + general + query) / 3
                row.slider.value = Float(avg * 100)
                row.value.text = "\(Int((avg * 100).rounded()))%"
            } else if let v = vals[row.scope] {
                row.slider.value = Float(v * 100)
                row.value.text = "\(Int((v * 100).rounded()))%"
            }
        }
    }

    @objc private func glassSliderChanged(_ sender: UISlider) {
        let scopes = ["master", "tab", "general", "query"]
        guard sender.tag >= 0 && sender.tag < scopes.count else { return }
        let scope = scopes[sender.tag]
        let v = Double(sender.value) / 100
        for row in glassRows where row.scope == scope {
            row.value.text = "\(Int(sender.value.rounded()))%"
        }
        if scope == "master" {
            // The single slider drives all three scopes
            // together (storage keys + bridge unchanged).
            for s in ["tab", "general", "query"] {
                onGlassChange?(s, v)
            }
            queryOpacity = v
            updatePreviewGlass()
        } else {
            onGlassChange?(scope, v)
            if scope == "query" {
                queryOpacity = v
                updatePreviewGlass()
            }
        }
    }

    private func updateRadios() {
        styleRadio(lightRadio, selected: selectedKey == "light")
        styleRadio(darkRadio, selected: selectedKey == "dark")
        autoSwitch.isOn = autoMode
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

// PHPicker (PhotosUI, no photo-library permission needed) for
// the custom Liquid Glass preview photo.
extension AppearanceView: PHPickerViewControllerDelegate {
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

// One Light/Dark preview card: the universal splash poster for this
// mode, shown in full (aspect-fit, 26D105 — aspect-fill cropped the
// poster's bottom 'Subway Tools' text at the card's edge). The image
// is the same bundle asset the launch splash shows (SplashST /
// SplashSTDark since 26C105), so the card always matches what
// starting the app in that mode looks like. The card's own
// black/white background matches the poster's, so the fit
// letterbox is invisible.
final class PreviewCardView: UIView {
    private let dark: Bool
    private let posterView = UIImageView()

    init(dark: Bool) {
        self.dark = dark
        super.init(frame: .zero)
        backgroundColor = dark ? .black : .white
        applyAppleCorner(radius: 20)
        clipsToBounds = true

        posterView.contentMode = .scaleAspectFit
        posterView.clipsToBounds = true
        posterView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(posterView)
        NSLayoutConstraint.activate([
            posterView.topAnchor.constraint(equalTo: topAnchor),
            posterView.leadingAnchor.constraint(equalTo: leadingAnchor),
            posterView.trailingAnchor.constraint(equalTo: trailingAnchor),
            posterView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        refreshPoster()
    }

    // Load this card's poster, mirroring refreshSplashImage()'s
    // naming: since 26C105 the splash is ONE universal pair
    // (SplashST / SplashSTDark) for the whole app, so the city key
    // callers still pass no longer selects anything. Dark prefers
    // SplashSTDark and falls back to the light poster, then the
    // original Beijing poster.
    func refreshPoster(city: String = "bj") {
        let base = "SplashST"
        // Load chain (26D104, mirrors refreshSplashImage): named lookup
        // first (the bundle now also carries .png-named copies of the
        // ST pair, which named lookup resolves reliably here), then an
        // explicit-path load of the .jpg, and only then the original
        // Beijing 'Splash' poster. On 26D103 the .jpg-named pair was
        // missed by named lookup on device, so previews fell back to
        // the Beijing poster.
        if dark, let img = UIImage(named: base + "Dark") {
            posterView.image = img
        } else if dark, let path = Bundle.main.path(forResource: base + "Dark", ofType: "jpg"), let img = UIImage(contentsOfFile: path) {
            posterView.image = img
        } else if let img = UIImage(named: base) {
            posterView.image = img
        } else if let path = Bundle.main.path(forResource: base, ofType: "jpg"), let img = UIImage(contentsOfFile: path) {
            posterView.image = img
        } else {
            posterView.image = UIImage(named: "Splash")
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
