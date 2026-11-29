import UIKit

// Native Appearance picker (user 2026-11-19, 外观 → Apple UI SDK 27.2):
// two preview cards (Light / Dark) side by side with radio circles below,
// plus an 自动 (Automatic) row with a UISwitch. The preview cards show
// the universal launch splash poster (26C105: one 'Subway Tools' pair
// for the whole app — the light card the light poster, the dark card
// the dark poster), loaded from the same bundle images the launch
// splash uses.
// The view's own background follows the current appearance
// (.systemBackground); the two preview cards are FIXED light/dark so
// they show what each mode looks like.
final class AppearanceView: UIView {

    var onThemeChange: ((String) -> Void)?
    // 26H05: Liquid Glass opacity sliders (user 2026-11-29).
    // scope is "tab" | "general" | "query"; value is opacity 0...1.
    // The 总 (master) slider drives all three scope sliders.
    var onGlassChange: ((String, Double) -> Void)?

    private var autoMode: Bool = true
    private var selectedKey: String = "dark"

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
    // 26H05: Liquid Glass card
    private let glassCardView = UIView()
    private let glassTitleLabel = UILabel()
    private var glassRows: [(scope: String, label: UILabel, slider: UISlider, value: UILabel)] = []
    private var glassMasterSlider: UISlider?
    private var glassMasterValue: UILabel?

    init(lightTitle: String, darkTitle: String, autoTitle: String, appearanceTitle: String, glassTitle: String, glassMasterTitle: String, glassTabTitle: String, glassGeneralTitle: String, glassQueryTitle: String) {
        super.init(frame: .zero)
        backgroundColor = .systemBackground

        titleLabel.text = appearanceTitle
        titleLabel.font = UIFont.systemFont(ofSize: 22, weight: .semibold)
        titleLabel.textColor = .label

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

        autoLabel.text = autoTitle
        autoLabel.font = UIFont.systemFont(ofSize: 17, weight: .regular)
        autoLabel.textColor = .label
        autoSwitch.onTintColor = .systemGreen
        autoSwitch.addTarget(self, action: #selector(autoSwitchChanged), for: .valueChanged)

        lightColumn.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(lightColumnTapped)))
        darkColumn.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(darkColumnTapped)))

        for v in [titleLabel, cardView] { v.translatesAutoresizingMaskIntoConstraints = false } // added to contentView below (26H05 scroll view)
        for v in [lightColumn, darkColumn, divider, autoRow] { v.translatesAutoresizingMaskIntoConstraints = false; cardView.addSubview(v) }
        for v in [lightPreview, lightNameLabel, lightRadio] { v.translatesAutoresizingMaskIntoConstraints = false; lightColumn.addSubview(v) }
        for v in [darkPreview, darkNameLabel, darkRadio] { v.translatesAutoresizingMaskIntoConstraints = false; darkColumn.addSubview(v) }
        for v in [autoLabel, autoSwitch] { v.translatesAutoresizingMaskIntoConstraints = false; autoRow.addSubview(v) }

        // 26H05: scroll-view hierarchy first, so the constraint
        // block below installs against a real ancestor chain.
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        contentView.translatesAutoresizingMaskIntoConstraints = false
        glassCardView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scrollView)
        scrollView.addSubview(contentView)
        contentView.addSubview(titleLabel)
        contentView.addSubview(cardView)
        contentView.addSubview(glassCardView)

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: UIDevice.current.userInterfaceIdiom == .pad ? 132 : 64), // iPad: the top tab bar + native header strip occupy ~106pt, so the title starts below them (user 2026-11-21).
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 28),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -28),

            cardView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 20),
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
            autoRow.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -12),

            autoLabel.leadingAnchor.constraint(equalTo: autoRow.leadingAnchor),
            autoLabel.centerYAnchor.constraint(equalTo: autoRow.centerYAnchor),
            autoSwitch.trailingAnchor.constraint(equalTo: autoRow.trailingAnchor),
            autoSwitch.centerYAnchor.constraint(equalTo: autoRow.centerYAnchor),
        ])

        // 26H05: Liquid Glass card — four opacity sliders
        // (总 master + 底栏/通用/线路查询 scopes).
        glassCardView.backgroundColor = .secondarySystemBackground
        glassCardView.applyAppleCorner(radius: 28)
        glassCardView.clipsToBounds = true
        glassTitleLabel.text = glassTitle
        glassTitleLabel.font = UIFont.systemFont(ofSize: 17, weight: .semibold)
        glassTitleLabel.textColor = .label
        glassCardView.addSubview(glassTitleLabel)
        glassTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        let scopes: [(String, String)] = [("master", glassMasterTitle), ("tab", glassTabTitle), ("general", glassGeneralTitle), ("query", glassQueryTitle)]
        var prevRow: UIView = glassTitleLabel
        for (scope, title) in scopes {
            let row = UIView()
            let lab = UILabel()
            lab.text = title
            lab.font = UIFont.systemFont(ofSize: 15)
            lab.textColor = .label
            let slider = UISlider()
            slider.minimumValue = 0
            slider.maximumValue = 100
            slider.tag = scopes.firstIndex(where: { $0.0 == scope }) ?? 0
            slider.addTarget(self, action: #selector(glassSliderChanged(_:)), for: .valueChanged)
            let val = UILabel()
            val.font = UIFont.systemFont(ofSize: 13)
            val.textColor = .secondaryLabel
            val.textAlignment = .right
            val.text = "0%"
            for v in [lab, slider, val] { v.translatesAutoresizingMaskIntoConstraints = false; row.addSubview(v) }
            row.translatesAutoresizingMaskIntoConstraints = false
            glassCardView.addSubview(row)
            NSLayoutConstraint.activate([
                lab.leadingAnchor.constraint(equalTo: row.leadingAnchor),
                lab.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                lab.widthAnchor.constraint(equalToConstant: 72),
                slider.leadingAnchor.constraint(equalTo: lab.trailingAnchor, constant: 8),
                slider.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                val.leadingAnchor.constraint(equalTo: slider.trailingAnchor, constant: 8),
                val.trailingAnchor.constraint(equalTo: row.trailingAnchor),
                val.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                val.widthAnchor.constraint(equalToConstant: 44),
                row.leadingAnchor.constraint(equalTo: glassCardView.leadingAnchor, constant: 24),
                row.trailingAnchor.constraint(equalTo: glassCardView.trailingAnchor, constant: -24),
                row.heightAnchor.constraint(equalToConstant: 44),
                row.topAnchor.constraint(equalTo: prevRow.bottomAnchor, constant: scope == "master" ? 10 : 2),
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
            glassCardView.topAnchor.constraint(equalTo: cardView.bottomAnchor, constant: 16),
            glassCardView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            glassCardView.leadingAnchor.constraint(greaterThanOrEqualTo: contentView.leadingAnchor, constant: 16),
            glassCardView.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -16),
            glassCardView.widthAnchor.constraint(lessThanOrEqualToConstant: 600),
            glassCardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -24),
        ])

        updateRadios()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // Initial state from the web's theme ("system" | "light" | "dark").
    // When the theme is "system", the checked card is the effective
    // (system) appearance, passed in as effectiveDark.
    func configure(theme: String, effectiveDark: Bool) {
        if theme == "light" || theme == "dark" {
            autoMode = false
            selectedKey = theme
        } else {
            autoMode = true
            selectedKey = effectiveDark ? "dark" : "light"
        }
        updateRadios()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        // System appearance changed while 自动 is ON: the checked card
        // follows the new effective appearance.
        if autoMode, previousTraitCollection?.userInterfaceStyle != traitCollection.userInterfaceStyle {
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
            onThemeChange?("system")
            selectedKey = effectiveKey()
        } else {
            // Turning 自动 off keeps the current look as the explicit
            // choice, so the appearance does not jump.
            let key = effectiveKey()
            selectedKey = key
            onThemeChange?(key)
        }
        updateRadios()
    }

    // 26H05: seed the Liquid Glass sliders from the stored
    // opacities (0...1). The master shows their average.
    func configureGlass(tab: Double, general: Double, query: Double) {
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
            // Master drives all three scopes together.
            for row in glassRows where row.scope != "master" {
                row.slider.value = sender.value
                row.value.text = "\(Int(sender.value.rounded()))%"
                onGlassChange?(row.scope, v)
            }
        } else {
            onGlassChange?(scope, v)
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
