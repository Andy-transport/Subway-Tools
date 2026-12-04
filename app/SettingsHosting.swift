import UIKit
import SwiftUI
import Combine

// MARK: - Native Settings hosting (Settings tab -> SwiftUI, SDK 27.2)
//
// How the Settings tab works after this change:
//  * The system UITabBar is untouched (same bar, same items, same
//    Liquid Glass). Tapping 设置 no longer calls the web's setTab('more')
//    — the web's #moreSheet is never shown. Instead the native
//    SettingsHostingController is added as a child view and the WKWebView
//    is hidden underneath (it stays loaded, so every evaluateJavaScript
//    bridge call still works; it simply paints nothing while hidden).
//  * The other four tabs are untouched: leaving 设置 removes the hosted
//    controller, unhides the web view, and setWebTab() proceeds to call
//    the web's setTab(newKey) exactly as before.
//  * Layout: the hosted view is FULL-BLEED (26H08 floating bar,
//    user 2026-11-29 "能不能做成悬浮"): it runs edge to edge under
//    the status bar and under the floating tab-bar capsule, so the
//    page background paints those strips (no solid white/black band
//    under the capsule, no white status-bar strip over the grouped
//    page colour) and list content scrolls beneath the glass. The
//    capsule clearance comes back as additionalSafeAreaInsets.bottom
//    (screen bottom -> tab bar top), so the last row can always
//    scroll clear of the capsule — the same contract the web pages
//    get from --bar-clear.
//      iPhone: top = view top, bottom = view bottom;
//      iPad:   top = tab bar (top capsule) bottom + 8, bottom = view bottom;
//      trailing = safe area trailing always: while the Duo sidebar
//      owns the right edge, the parent's additionalSafeAreaInsets
//      makes the safe area exclude the dock strip; a sub-page hides
//      the sidebar and releases the edge (user 2026-12-05).
//    Constraints are re-applied in viewDidLayoutSubviews, so a fold /
//    unfold / rotation re-lays the page instead of leaving it under a bar.
//  * Theme: the hosting controller's overrideUserInterfaceStyle follows
//    the store's theme (system -> .unspecified, light -> .light,
//    dark -> .dark), so the SwiftUI page follows the app's theme choice,
//    not only the system appearance. This is scoped to the Settings
//    page; other native chrome keeps its existing behaviour.
//  * The native Appearance/Language pickers (presentAppearance /
//    presentLanguage) are dismissed before the Settings page presents,
//    and the web-only overlays that belong to the web Settings page
//    (nearbySmart UISwitch, dormant theme buttons, struct chrome,
//    sub-view back button) are hidden while it is up.

/// Settings root (26H08): owns the NavigationStack path so the
/// hosting controller can report "a sub-page is pushed" (path
/// non-empty) to MapViewController, which hides the floating
/// tab bar on sub-pages and restores it on the Settings home
/// (user 2026-11-30 "进入设置二级菜单之后不再显示底栏").
/// Depth is reported through TWO signals (2026-12-01, user
/// re-reported the bar still showing on sub-pages): the
/// custom path binding below fires on every NavigationStack
/// write (push, pop, swipe-back), and onChange(of: path.count)
/// stays as a backup. Either one alone drives
/// setSettingsSubPageOpen, which early-returns on no-change,
/// so duplicate reports are free.
///
/// ROOT CAUSE of the bar still showing on 通用 (device report
/// 2026-12-02, build #240): destination-based NavigationLinks
/// (NavigationLink(destination:)) do NOT write to the stack's
/// path — only value-based links and programmatic appends do.
/// Every Settings row was destination-based, so path.count
/// stayed 0 through every push and neither signal ever fired.
/// All rows are now value-based (NavigationLink(value:)) with
/// one navigationDestination mapping below, so every push/pop
/// — home rows and nested rows alike — moves the path.
/// Programmatic Settings destinations (value-based pushes).
/// The map tab's not-downloaded prompt seeds .city; every
/// other case is pushed by its row's NavigationLink(value:).
enum SettingsRoute: Hashable {
    case profile
    case city
    case general
    case location
    case privacy
    case agreement
    case sdkList
    case dataSources
    case copyright
    case whatsNew
    case whatsNewDetail(version: String)
    case upcoming
    case ranking
    case flow
    case briefing
    case trains
    case about
    case language
    case siri
    case siriHelp
    case toolbox
    case tool(tool: ToolboxTool)
    case cgoStudio
    case cgoDesigner(kind: CGoDesignerKind)
    case cgoDesignerDoc(id: String)
    case reserved
    case commonCity
}

struct SettingsRootView: View {
    var onSubPageChanged: (Bool) -> Void
    @State private var path: NavigationPath

    init(onSubPageChanged: @escaping (Bool) -> Void, initialRoute: SettingsRoute? = nil) {
        self.onSubPageChanged = onSubPageChanged
        var p = NavigationPath()
        if let r = initialRoute { p.append(r) }
        _path = State(initialValue: p)
    }

    private var pathBinding: Binding<NavigationPath> {
        Binding(
            get: { path },
            set: { newPath in
                path = newPath
                onSubPageChanged(newPath.count > 0)
            }
        )
    }

    var body: some View {
        NavigationStack(path: pathBinding) {
            SettingsHomeView()
                .navigationDestination(for: SettingsRoute.self) { route in
                    switch route {
                    case .profile: ProfileView()
                    case .city: CityView()
                    case .general: GeneralView()
                    case .location: LocView()
                    case .privacy: LegalDocView(bodyKey: "privacy.body", titleKey: "more.privacy")
                    case .agreement: LegalDocView(bodyKey: "agreement.body", titleKey: "more.agreement")
                    case .sdkList: LegalDocView(bodyKey: "sdk.body", titleKey: "more.sdkList")
                    case .dataSources: LegalDocView(bodyKey: "datasources.body", titleKey: "more.dataSources")
                    case .copyright: LegalDocView(bodyKey: "copyright.body", titleKey: "more.copyright")
                    case .whatsNew: WhatsNewView()
                    case .whatsNewDetail(let version):
                        WhatsNewDetailView(release: SettingsData.releaseNotes.first(where: { $0.version == version }) ?? SettingsData.releaseNotes[0])
                    case .upcoming: UpcomingView()
                    case .ranking: RankingView()
                    case .flow: FlowView()
                    case .briefing: BriefingView()
                    case .trains: TrainsView()
                    case .about: AboutView()
                    case .language: LanguagePickerView()
                    case .siri: SiriView()
                    case .siriHelp: SiriHelpView()
                    case .toolbox: ToolboxView()
                    case .tool(let tool): ToolPageView(tool: tool)
                    case .cgoStudio: CGoStudioHomeView()
                    case .cgoDesigner(let kind): CGoDesignerView(kind: kind)
                    case .cgoDesignerDoc(let id):
                        if let doc = CGoDesignStore.shared.document(id: id), let kind = doc.kind {
                            CGoDesignerView(kind: kind, documentID: id)
                        } else {
                            CGoStudioHomeView()
                        }
                    case .reserved: ReservedView()
                    case .commonCity: CommonCityView()
                    }
                }
        }
        .onChange(of: path.count) { count in
            onSubPageChanged(count > 0)
        }
        // A seeded initial route never passes through the binding
        // setter / onChange — report the starting depth once so
        // the floating bar starts hidden on a seeded sub-page.
        .onAppear { onSubPageChanged(path.count > 0) }
    }
}

final class SettingsHostingController: UIViewController {
    let store: SettingsStore
    /// Sub-page to open on first show (map-tab prompt's 去设置
    /// seeds .city); nil = Settings home.
    let initialRoute: SettingsRoute?
    /// Fired when the Settings stack pushes/pops (true = a
    /// sub-page is open). Set by MapViewController on present.
    var onSubPageChanged: ((Bool) -> Void)?
    private var hosting: UIHostingController<AnyView>?
    private var activeConstraints: [NSLayoutConstraint] = []
    private var cancellables = Set<AnyCancellable>()

    init(store: SettingsStore, initialRoute: SettingsRoute? = nil) {
        self.store = store
        self.initialRoute = initialRoute
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        // Grouped background (26H08): matches the SwiftUI pages' own
        // grouped colour (#f2f2f7 light / black dark) so the strips
        // under the status bar and the floating capsule — and any
        // overscroll gap — never show as a mismatched solid band
        // (user 2026-11-29: pure-white status-bar strip over the
        // light-grey page, solid strip under the capsule).
        view.backgroundColor = .systemGroupedBackground
        // The store must be injected on the NavigationStack itself, not on
        // SettingsHomeView inside it: pushed destinations inherit their
        // environment from the stack, so an injection scoped to the home
        // view leaves every sub-page without the object (26H08 tap-crash:
        // EnvironmentObject.error() in ProfileView.avatarView).
        let root = AnyView(SettingsRootView(onSubPageChanged: { [weak self] open in
            self?.onSubPageChanged?(open)
        }, initialRoute: initialRoute).environmentObject(store))
        let hc = UIHostingController(rootView: root)
        hc.view.translatesAutoresizingMaskIntoConstraints = false
        hc.view.backgroundColor = .systemGroupedBackground
        addChild(hc)
        view.addSubview(hc.view)
        hc.didMove(toParent: self)
        hosting = hc
        applyThemeOverride()
        // Follow theme changes made inside the Settings page itself.
        store.$theme
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.applyThemeOverride() }
            .store(in: &cancellables)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateLayoutConstraints()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateLayoutConstraints()
    }

    private func applyThemeOverride() {
        switch store.theme {
        case "light": overrideUserInterfaceStyle = .light
        case "dark": overrideUserInterfaceStyle = .dark
        case "schedule":
            // Timed theme (26H06): resolve light/dark from the two
            // times, same rule as the web's scheduleDarkNow().
            func mins(_ s: String) -> Int {
                let p = s.split(separator: ":")
                return (Int(p.first ?? "0") ?? 0) * 60 + (Int(p.last ?? "0") ?? 0)
            }
            let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
            let n = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            let l = mins(store.themeLightAt), d = mins(store.themeDarkAt)
            let dark = l <= d ? (n >= d || n < l) : (n >= d && n < l)
            overrideUserInterfaceStyle = dark ? .dark : .light
        default: overrideUserInterfaceStyle = .unspecified
        }
    }

    private func updateLayoutConstraints() {
        guard let hc = hosting,
              let parent = parent as? MapViewController else { return }
        NSLayoutConstraint.deactivate(activeConstraints)
        var constraints: [NSLayoutConstraint] = [
            hc.view.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
        ]
        if UIDevice.current.userInterfaceIdiom == .pad {
            // iPad custom top bar: page starts below it; on a
            // sub-page the bar hides (iPhone rule, user 2026-12-05)
            // and the page reclaims the strip up to the safe area.
            if parent.settingsSubPageOpen {
                constraints.append(hc.view.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor))
            } else if let tabBar = parent.tabBar {
                constraints.append(hc.view.topAnchor.constraint(equalTo: parent.padBarBottomAnchor, constant: 8))
            } else {
                constraints.append(hc.view.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor))
            }
            constraints.append(hc.view.bottomAnchor.constraint(equalTo: view.bottomAnchor))
        } else {
            // 26H08 floating bar: full-bleed under the status bar and
            // the capsule (see the header note). The SwiftUI safe
            // area keeps content clear of the status bar; the capsule
            // clearance rides in as additionalSafeAreaInsets below.
            constraints.append(hc.view.topAnchor.constraint(equalTo: view.topAnchor))
            constraints.append(hc.view.bottomAnchor.constraint(equalTo: view.bottomAnchor))
        }
        // Capsule clearance (26H08): screen bottom -> tab bar top,
        // the same value reportBarFrame posts to the web as
        // --bar-clear. Zero on iPad (bar at the top), on the Duo
        // sidebar layout, and whenever the bar is hidden.
        var bottomClearance: CGFloat = 0
        if UIDevice.current.userInterfaceIdiom == .phone, !parent.sideBarActive,
           let tabBar = parent.tabBar, !tabBar.isHidden, tabBar.frame.height > 0 {
            bottomClearance = max(0, parent.view.bounds.height - tabBar.frame.minY)
        }
        // Set on the hosting controller itself so the SwiftUI root
        // definitely receives it (its lists then scroll under the
        // capsule and rest clear of it).
        hc.additionalSafeAreaInsets = UIEdgeInsets(top: 0, left: 0, bottom: bottomClearance, right: 0)
        // Trailing = safe area (user 2026-12-05 "按Apple UI原生的
        // 将那一侧设为安全区"): while the Duo sidebar owns the
        // right edge, the parent's additionalSafeAreaInsets makes
        // the safe area exclude the dock strip; a sub-page hides
        // the bar, releases the edge, and content reclaims it.
        constraints.append(hc.view.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor))
        activeConstraints = constraints
        NSLayoutConstraint.activate(constraints)
    }
}

// MARK: - MapViewController: SettingsBridge + present/dismiss

extension MapViewController: SettingsBridge {
    var settingsCurrentCity: String { currentCity }

    func settingsPickCity(_ key: String) { pickCity(key) }
    func settingsCitySwitched() { dismissNativeSettings() }

    var settingsThemePref: String {
        UserDefaults.standard.string(forKey: "metro-theme") ?? "system"
    }

    func settingsApplyTheme(_ key: String) { applyAppearanceTheme(key) }

    func settingsApplySchedule(lightAt: String, darkAt: String) {
        applyAppearanceSchedule(lightAt: lightAt, darkAt: darkAt)
    }

    func settingsApplyGlass(scope: String, percent: Int) {
        if scope == "master" {
            webView.evaluateJavaScript("window.metroApp && window.metroApp.setGlassMaster(\(percent))", completionHandler: nil)
        } else {
            webView.evaluateJavaScript("window.metroApp && window.metroApp.setGlass('\(scope)', \(percent))", completionHandler: nil)
        }
    }

    func settingsPresentAppearance() { presentAppearance() }

    func settingsRequestNotif() { requestTripNotificationPermission() }

    var settingsLangPref: String {
        UserDefaults.standard.bool(forKey: "metro-lang-explicit")
            ? (UserDefaults.standard.string(forKey: "metro-lang") ?? "system")
            : "system"
    }

    func settingsApplyLanguage(_ key: String) { applyLanguageChoice(key) }

    func settingsEvaluateJS(_ js: String, completion: ((Any?) -> Void)?) {
        webView.evaluateJavaScript(js) { result, _ in completion?(result) }
    }

    func settingsPresentShortcut(_ id: String) { presentShortcutSetup(for: id) }

    func settingsRequestLocationPermission() { requestLocationPermission() }

    func settingsClearCache() { clearWebCache() }

    func settingsOpenExternal(_ url: URL, fallback: URL?) {
        if UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        } else if let fallback = fallback {
            UIApplication.shared.open(fallback, options: [:], completionHandler: nil)
        }
    }

    // MARK: Present / dismiss the native Settings page

    /// Show the native Settings page for the 设置 tab. The web view is
    /// hidden (not destroyed) and its Settings overlays are parked.
    func presentNativeSettings() {
        guard settingsHosting == nil, !splashShowing else { return }
        if appearanceView != nil { dismissAppearance() }
        if languageView != nil { dismissLanguage() }
        hideNearbySmartSwitch()
        hideCellularSwitch()
        hideWifiSwitch()
        for btn in themeButtons { btn.isHidden = true }
        for btn in cityDownloadButtons.values { btn.isHidden = true }
        flowRefreshButton?.isHidden = true
        hideStructChrome()
        setSubViewBackButtonVisible(false)
        if settingsStore == nil {
            let s = SettingsStore()
            s.bridge = self
            settingsStore = s
        }
        guard let store = settingsStore else { return }
        store.bridge = self
        store.reloadFromDefaults()
        store.refreshFromWeb()
        // One-shot seeded sub-page (map-tab prompt's 去设置）.
        let route = pendingSettingsRoute
        pendingSettingsRoute = nil
        let host = SettingsHostingController(store: store, initialRoute: route)
        // 26H08: sub-page pushes hide the floating tab bar
        // (Settings home keeps it) — see setSettingsSubPageOpen.
        host.onSubPageChanged = { [weak self] open in
            self?.setSettingsSubPageOpen(open)
        }
        host.view.translatesAutoresizingMaskIntoConstraints = false
        addChild(host)
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        host.didMove(toParent: self)
        settingsHosting = host
        settingsActive = true
        webView.isHidden = true
        // The tab bar must stay on top of the hosted page.
        bringTabBarToFront()
    }

    /// Remove the native Settings page and restore the web view.
    func dismissNativeSettings() {
        guard let host = settingsHosting else { return }
        settingsHosting = nil
        settingsActive = false
        // 26H08: a city switch can dismiss Settings from a
        // pushed sub-page — never leave the bar hidden.
        setSettingsSubPageOpen(false)
        host.willMove(toParent: nil)
        host.view.removeFromSuperview()
        host.removeFromParent()
        webView.isHidden = false
    }
}
