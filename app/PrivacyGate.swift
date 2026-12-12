import UIKit
import CoreLocation
import UserNotifications

// First-launch privacy gate (26H08, user: 开屏先取得隐私政策允许).
// Flow: splash -> privacy consent -> What's New (existing page) ->
// location permission -> notification permission -> main UI.
// Native full-screen pages in the WhatsNew style (26E125): the body
// scrolls, the buttons stay pinned above the safe area, and the page
// covers the webView and every native control. Consent is stored as
// the agreed policy version, so a future policy bump re-asks once.
final class PrivacyGate {
    static let shared = PrivacyGate()
    static let policyVersion = "2026-12-08"
    private static let versionKey = "metro-privacyPolicyVersion"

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

    func needsConsent() -> Bool {
        UserDefaults.standard.string(forKey: Self.versionKey) != Self.policyVersion
    }

    private func t(_ key: String) -> String {
        SettingsStrings.t(key, lang: SettingsLanguage.systemLanguage())
    }

    // MARK: - Consent page

    func presentConsent(on vc: MapViewController) {
        guard !isShowing else { return }
        host = vc
        isShowing = true
        let dark = vc.splashDarkResolved()
        let page = makePage(dark: dark)
        let fg: UIColor = dark ? .white : .black

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = t("more.privacy")
        titleLabel.font = .boldSystemFont(ofSize: 22)
        titleLabel.textColor = fg
        titleLabel.numberOfLines = 0

        let body = UITextView()
        body.translatesAutoresizingMaskIntoConstraints = false
        body.isEditable = false
        body.isScrollEnabled = true
        body.backgroundColor = .clear
        body.textColor = fg
        body.attributedText = Self.formattedDoc(t("privacy.body"), fg: fg)
        body.textContainerInset = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 0)
        body.textContainer.lineFragmentPadding = 0

        let agreeButton = UIButton(type: .system)
        agreeButton.translatesAutoresizingMaskIntoConstraints = false
        agreeButton.setTitle(t("privacy.consent.agree"), for: .normal)
        agreeButton.titleLabel?.font = .boldSystemFont(ofSize: 17)
        agreeButton.setTitleColor(.white, for: .normal)
        agreeButton.backgroundColor = .systemBlue
        agreeButton.layer.cornerRadius = 14
        agreeButton.addTarget(self, action: #selector(agreeTapped), for: .touchUpInside)

        let disagreeButton = UIButton(type: .system)
        disagreeButton.translatesAutoresizingMaskIntoConstraints = false
        disagreeButton.setTitle(t("privacy.consent.disagree"), for: .normal)
        disagreeButton.titleLabel?.font = .systemFont(ofSize: 16)
        disagreeButton.addTarget(self, action: #selector(disagreeTapped), for: .touchUpInside)

        page.addSubview(titleLabel)
        page.addSubview(body)
        page.addSubview(agreeButton)
        page.addSubview(disagreeButton)
        vc.view.addSubview(page)
        vc.view.bringSubviewToFront(page)
        NSLayoutConstraint.activate([
            page.topAnchor.constraint(equalTo: vc.view.topAnchor),
            page.leadingAnchor.constraint(equalTo: vc.view.leadingAnchor),
            page.trailingAnchor.constraint(equalTo: vc.view.trailingAnchor),
            page.bottomAnchor.constraint(equalTo: vc.view.bottomAnchor),
            titleLabel.topAnchor.constraint(equalTo: page.safeAreaLayoutGuide.topAnchor, constant: 24),
            titleLabel.leadingAnchor.constraint(equalTo: page.leadingAnchor, constant: 24),
            titleLabel.trailingAnchor.constraint(equalTo: page.trailingAnchor, constant: -24),
            body.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 16),
            body.leadingAnchor.constraint(equalTo: page.leadingAnchor, constant: 24),
            body.trailingAnchor.constraint(equalTo: page.trailingAnchor, constant: -24),
            body.bottomAnchor.constraint(equalTo: agreeButton.topAnchor, constant: -16),
            agreeButton.leadingAnchor.constraint(equalTo: page.leadingAnchor, constant: 24),
            agreeButton.trailingAnchor.constraint(equalTo: page.trailingAnchor, constant: -24),
            agreeButton.bottomAnchor.constraint(equalTo: disagreeButton.topAnchor, constant: -8),
            agreeButton.heightAnchor.constraint(equalToConstant: 52),
            disagreeButton.centerXAnchor.constraint(equalTo: page.centerXAnchor),
            disagreeButton.bottomAnchor.constraint(equalTo: page.safeAreaLayoutGuide.bottomAnchor, constant: -12),
            disagreeButton.heightAnchor.constraint(equalToConstant: 44)
        ])
        self.page = page
    }

    // Reference layout: large centered title, updated/effective lines,
    // numbered bold headings, **bold labels** in the body.
    private static func formattedDoc(_ text: String, fg: UIColor) -> NSAttributedString {
        let out = NSMutableAttributedString()
        let blocks = text.components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        func appendRich(_ s: String, size: CGFloat, color: UIColor) {
            var bold = false
            for part in s.components(separatedBy: "**") {
                if !part.isEmpty {
                    out.append(NSAttributedString(string: part, attributes: [
                        .font: bold ? UIFont.boldSystemFont(ofSize: size) : UIFont.systemFont(ofSize: size),
                        .foregroundColor: color
                    ]))
                }
                bold.toggle()
            }
        }
        for (i, block) in blocks.enumerated() {
            if i == 0 {
                let style = NSMutableParagraphStyle()
                style.alignment = .center
                style.paragraphSpacing = 18
                out.append(NSAttributedString(string: block + "\n", attributes: [
                    .font: UIFont.boldSystemFont(ofSize: 24),
                    .foregroundColor: fg,
                    .paragraphStyle: style
                ]))
            } else if i == 1 {
                appendRich(block, size: 14, color: fg.withAlphaComponent(0.6))
                out.append(NSAttributedString(string: "\n\n"))
            } else {
                let lines = block.components(separatedBy: "\n")
                if let head = lines.first, head.first?.isNumber == true {
                    out.append(NSAttributedString(string: head + "\n", attributes: [
                        .font: UIFont.boldSystemFont(ofSize: 17),
                        .foregroundColor: fg
                    ]))
                    if lines.count > 1 {
                        appendRich(lines.dropFirst().joined(separator: "\n"), size: 16, color: fg)
                        out.append(NSAttributedString(string: "\n\n"))
                    }
                } else {
                    appendRich(block, size: 16, color: fg)
                    out.append(NSAttributedString(string: "\n\n"))
                }
            }
        }
        return out
    }

    @objc private func agreeTapped() {
        UserDefaults.standard.set(Self.policyVersion, forKey: Self.versionKey)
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

    @objc private func disagreeTapped() {
        guard let host = host else { return }
        let alert = UIAlertController(title: t("more.privacy"), message: t("privacy.consent.exitHint"), preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        host.present(alert, animated: true)
    }

    // MARK: - Permission page (location, then notifications)

    func presentPermissions(on vc: MapViewController) {
        host = vc
        // Skip entirely when both are already decided — never re-prompt.
        let locDecided = CLLocationManager.authorizationStatus() != .notDetermined
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                guard let self = self else { return }
                let notifDecided = settings.authorizationStatus != .notDetermined
                if locDecided && notifDecided {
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
        let fg: UIColor = dark ? .white : .black
        let secondary: UIColor = dark ? UIColor(white: 1, alpha: 0.6) : UIColor(white: 0, alpha: 0.55)

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = t("privacy.perm.title")
        titleLabel.font = .boldSystemFont(ofSize: 22)
        titleLabel.textColor = fg

        func makeRow(titleKey: String, descKey: String, action: Selector) -> (UIView, UILabel, UIButton) {
            let row = UIView()
            row.translatesAutoresizingMaskIntoConstraints = false
            let name = UILabel()
            name.translatesAutoresizingMaskIntoConstraints = false
            name.text = t(titleKey)
            name.font = .boldSystemFont(ofSize: 17)
            name.textColor = fg
            let desc = UILabel()
            desc.translatesAutoresizingMaskIntoConstraints = false
            desc.text = t(descKey)
            desc.font = .systemFont(ofSize: 14)
            desc.textColor = secondary
            desc.numberOfLines = 0
            let status = UILabel()
            status.translatesAutoresizingMaskIntoConstraints = false
            status.font = .systemFont(ofSize: 14)
            status.textColor = secondary
            let enable = UIButton(type: .system)
            enable.translatesAutoresizingMaskIntoConstraints = false
            enable.setTitle(t("privacy.perm.enable"), for: .normal)
            enable.titleLabel?.font = .boldSystemFont(ofSize: 15)
            enable.addTarget(self, action: action, for: .touchUpInside)
            row.addSubview(name)
            row.addSubview(desc)
            row.addSubview(status)
            row.addSubview(enable)
            NSLayoutConstraint.activate([
                name.topAnchor.constraint(equalTo: row.topAnchor),
                name.leadingAnchor.constraint(equalTo: row.leadingAnchor),
                name.trailingAnchor.constraint(equalTo: enable.leadingAnchor, constant: -12),
                enable.centerYAnchor.constraint(equalTo: name.centerYAnchor),
                enable.trailingAnchor.constraint(equalTo: row.trailingAnchor),
                desc.topAnchor.constraint(equalTo: name.bottomAnchor, constant: 4),
                desc.leadingAnchor.constraint(equalTo: row.leadingAnchor),
                desc.trailingAnchor.constraint(equalTo: row.trailingAnchor),
                status.topAnchor.constraint(equalTo: desc.bottomAnchor, constant: 4),
                status.leadingAnchor.constraint(equalTo: row.leadingAnchor),
                status.trailingAnchor.constraint(equalTo: row.trailingAnchor),
                status.bottomAnchor.constraint(equalTo: row.bottomAnchor)
            ])
            return (row, status, enable)
        }

        let (locRow, locStatus, locEnable) = makeRow(titleKey: "more.loc", descKey: "privacy.perm.locDesc", action: #selector(enableLocationTapped))
        let (notifRow, notifStatus, notifEnable) = makeRow(titleKey: "privacy.perm.notif", descKey: "privacy.perm.notifDesc", action: #selector(enableNotifTapped))
        locStatusLabel = locStatus
        notifStatusLabel = notifStatus
        locEnableButton = locEnable
        notifEnableButton = notifEnable

        let doneButton = UIButton(type: .system)
        doneButton.translatesAutoresizingMaskIntoConstraints = false
        doneButton.setTitle(t("privacy.perm.done"), for: .normal)
        doneButton.titleLabel?.font = .boldSystemFont(ofSize: 17)
        doneButton.setTitleColor(.white, for: .normal)
        doneButton.backgroundColor = .systemBlue
        doneButton.layer.cornerRadius = 14
        doneButton.addTarget(self, action: #selector(finishTapped), for: .touchUpInside)

        let laterButton = UIButton(type: .system)
        laterButton.translatesAutoresizingMaskIntoConstraints = false
        laterButton.setTitle(t("privacy.perm.later"), for: .normal)
        laterButton.titleLabel?.font = .systemFont(ofSize: 16)
        laterButton.addTarget(self, action: #selector(finishTapped), for: .touchUpInside)

        page.addSubview(titleLabel)
        page.addSubview(locRow)
        page.addSubview(notifRow)
        page.addSubview(doneButton)
        page.addSubview(laterButton)
        vc.view.addSubview(page)
        vc.view.bringSubviewToFront(page)
        NSLayoutConstraint.activate([
            page.topAnchor.constraint(equalTo: vc.view.topAnchor),
            page.leadingAnchor.constraint(equalTo: vc.view.leadingAnchor),
            page.trailingAnchor.constraint(equalTo: vc.view.trailingAnchor),
            page.bottomAnchor.constraint(equalTo: vc.view.bottomAnchor),
            titleLabel.topAnchor.constraint(equalTo: page.safeAreaLayoutGuide.topAnchor, constant: 24),
            titleLabel.leadingAnchor.constraint(equalTo: page.leadingAnchor, constant: 24),
            titleLabel.trailingAnchor.constraint(equalTo: page.trailingAnchor, constant: -24),
            locRow.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 24),
            locRow.leadingAnchor.constraint(equalTo: page.leadingAnchor, constant: 24),
            locRow.trailingAnchor.constraint(equalTo: page.trailingAnchor, constant: -24),
            notifRow.topAnchor.constraint(equalTo: locRow.bottomAnchor, constant: 28),
            notifRow.leadingAnchor.constraint(equalTo: page.leadingAnchor, constant: 24),
            notifRow.trailingAnchor.constraint(equalTo: page.trailingAnchor, constant: -24),
            doneButton.leadingAnchor.constraint(equalTo: page.leadingAnchor, constant: 24),
            doneButton.trailingAnchor.constraint(equalTo: page.trailingAnchor, constant: -24),
            doneButton.bottomAnchor.constraint(equalTo: laterButton.topAnchor, constant: -8),
            doneButton.heightAnchor.constraint(equalToConstant: 52),
            laterButton.centerXAnchor.constraint(equalTo: page.centerXAnchor),
            laterButton.bottomAnchor.constraint(equalTo: page.safeAreaLayoutGuide.bottomAnchor, constant: -12),
            laterButton.heightAnchor.constraint(equalToConstant: 44)
        ])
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

    private func refreshStatuses() {
        switch CLLocationManager.authorizationStatus() {
        case .authorizedWhenInUse, .authorizedAlways:
            locStatusLabel?.text = t("more.loc.granted")
            locEnableButton?.isHidden = true
        case .denied:
            locStatusLabel?.text = t("more.loc.denied")
            locEnableButton?.isHidden = true
        case .restricted:
            locStatusLabel?.text = t("more.loc.restricted")
            locEnableButton?.isHidden = true
        default:
            locStatusLabel?.text = t("more.loc.unknown")
            locEnableButton?.isHidden = false
        }
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                guard let self = self else { return }
                switch settings.authorizationStatus {
                case .authorized, .provisional, .ephemeral:
                    self.notifStatusLabel?.text = self.t("more.loc.granted")
                    self.notifEnableButton?.isHidden = true
                case .denied:
                    self.notifStatusLabel?.text = self.t("more.loc.denied")
                    self.notifEnableButton?.isHidden = true
                default:
                    self.notifStatusLabel?.text = self.t("more.loc.unknown")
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
    }
}
