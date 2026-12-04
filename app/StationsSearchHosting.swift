import UIKit
import SwiftUI
import Combine

// MARK: - Native Search hosting (搜索 tab -> SwiftUI, SDK 27.2)
//
// Same pattern as TransferHosting: tapping 搜索 no longer calls the
// web's setTab('stations') — the web station panel is never shown.
// Web-initiated entries still work: the web's openPick (endpoint
// picker from the native Transfer page via transferOpenPick) calls
// setTab('stations'), whose tabChanged post presents this page and
// the store adopts the web's pickFor. Row taps run the web's
// goStation over the bridge (pick -> transfer tab + endpoint pull;
// plain -> map tab + locate), so every existing jump behaviour is
// preserved single-sourced in the web.

final class StationsSearchHostingController: UIViewController {
    let store: StationsSearchStore
    let settingsStore: SettingsStore
    /// 车站通长 diagram store (embedded in the line-stations
    /// page since 2026-12-03); injected into the root view
    /// so LineDiagramContentView can read it.
    let lineDiagramStore: LineDiagramStore
    /// Fired when the search stack pushes/pops (true = a
    /// line-stations or station-detail page is open). Set by
    /// MapViewController on present; mirrors the Settings
    /// host's onSubPageChanged.
    var onSubPageChanged: ((Bool) -> Void)?
    private var hosting: UIHostingController<AnyView>?
    private var activeConstraints: [NSLayoutConstraint] = []
    private var cancellables = Set<AnyCancellable>()

    init(store: StationsSearchStore, settingsStore: SettingsStore, lineDiagramStore: LineDiagramStore) {
        self.store = store
        self.settingsStore = settingsStore
        self.lineDiagramStore = lineDiagramStore
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = pageBackground
        let root = AnyView(
            StationsSearchRootView { [weak self] open in
                self?.onSubPageChanged?(open)
            }
            .environmentObject(store)
            .environmentObject(settingsStore)
            .environmentObject(lineDiagramStore)
        )
        let hc = UIHostingController(rootView: root)
        hc.view.translatesAutoresizingMaskIntoConstraints = false
        hc.view.backgroundColor = pageBackground
        addChild(hc)
        view.addSubview(hc.view)
        hc.didMove(toParent: self)
        hosting = hc
        applyThemeOverride()
        settingsStore.$theme
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.applyThemeOverride() }
            .store(in: &cancellables)
        settingsStore.$langPref
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.store.syncEngineLang()
                self?.lineDiagramStore.syncEngineLang()
            }
            .store(in: &cancellables)
    }

    private var pageBackground: UIColor {
        UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? .black
                : .white
        }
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
        switch settingsStore.theme {
        case "light": overrideUserInterfaceStyle = .light
        case "dark": overrideUserInterfaceStyle = .dark
        case "schedule":
            func mins(_ s: String) -> Int {
                let p = s.split(separator: ":")
                return (Int(p.first ?? "0") ?? 0) * 60 + (Int(p.last ?? "0") ?? 0)
            }
            let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
            let n = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            let l = mins(settingsStore.themeLightAt), d = mins(settingsStore.themeDarkAt)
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
            // Below the custom top bar; on a sub-page the bar hides
            // (iPhone rule, user 2026-12-05) and the page reclaims
            // the strip up to the safe area.
            if parent.searchSubPageOpen {
                constraints.append(hc.view.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor))
            } else if let tabBar = parent.tabBar {
                constraints.append(hc.view.topAnchor.constraint(equalTo: parent.padBarBottomAnchor, constant: 8))
            } else {
                constraints.append(hc.view.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor))
            }
            constraints.append(hc.view.bottomAnchor.constraint(equalTo: view.bottomAnchor))
        } else {
            constraints.append(hc.view.topAnchor.constraint(equalTo: view.topAnchor))
            constraints.append(hc.view.bottomAnchor.constraint(equalTo: view.bottomAnchor))
        }
        var bottomClearance: CGFloat = 0
        if UIDevice.current.userInterfaceIdiom == .phone, !parent.sideBarActive,
           let tabBar = parent.tabBar, !tabBar.isHidden, tabBar.frame.height > 0 {
            bottomClearance = max(0, parent.view.bounds.height - tabBar.frame.minY)
        }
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

// MARK: - MapViewController: StationsSearchBridge + present/dismiss

extension MapViewController: StationsSearchBridge {
    var stationsCurrentCity: String { currentCity }
    var stationsSettingsStore: SettingsStore? { settingsStore }

    func stationsEvaluateJS(_ js: String, completion: ((Any?) -> Void)?) {
        webView.evaluateJavaScript(js) { result, _ in completion?(result) }
    }

    /// Web goStation(st): pick mode sets the endpoint and switches
    /// to the transfer tab; plain mode switches to the map tab and
    /// locates the station (or posts the no-coordinate error). The
    /// resulting tabChanged presents/dismisses the native pages.
    func stationsGoStation(_ name: String) {
        let js = "(function(){var a=window.metroApp;if(!a)return;var st=null;"
            + "for(var i=0;i<a.stations.length;i++){if(a.stations[i].n===\(jsString(name))){st=a.stations[i];break;}}"
            + "if(st)a.goStation(st);})()"
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    /// Web closeStations: pick mode returns to the transfer tab,
    /// plain mode goes to the map tab.
    func stationsClose() {
        webView.evaluateJavaScript("window.metroApp && window.metroApp.closeStations()", completionHandler: nil)
    }

    // MARK: Present / dismiss the native Search page

    func presentNativeStationsSearch() {
        guard stationsSearchHosting == nil, !splashShowing, !whatsNewShowing,
              !PrivacyGate.shared.isShowing else { return }
        if appearanceView != nil { dismissAppearance() }
        if languageView != nil { dismissLanguage() }
        // The web station panel's native search field must never
        // float over the native page (placeSearchField is gated
        // too — this is the immediate hide).
        stationsSearchField?.isHidden = true
        if stationsSearchField?.isFirstResponder == true {
            stationsSearchField?.resignFirstResponder()
        }
        if settingsStore == nil {
            let s = SettingsStore()
            s.bridge = self
            settingsStore = s
        }
        guard let settings = settingsStore else { return }
        settings.bridge = self
        if stationsSearchStore == nil {
            let s = StationsSearchStore()
            s.bridge = self
            stationsSearchStore = s
        }
        guard let store = stationsSearchStore else { return }
        store.bridge = self
        store.syncFromShell()
        // 车站通长 diagram store (embedded in the line-stations
        // page since 2026-12-03): same city/language sync as
        // the search store; station taps open the detail in
        // this stack.
        if lineDiagramStore == nil {
            let s = LineDiagramStore()
            s.bridge = self
            lineDiagramStore = s
        }
        guard let diagramStore = lineDiagramStore else { return }
        diagramStore.bridge = self
        diagramStore.syncFromShell()
        diagramStore.onOpenStation = { [weak store] name in
            store?.openStationDetail(name)
        }
        let host = StationsSearchHostingController(store: store, settingsStore: settings, lineDiagramStore: diagramStore)
        // Sub-page pushes hide the floating tab bar (the search
        // root keeps it) — see setSearchSubPageOpen.
        host.onSubPageChanged = { [weak self] open in
            self?.setSearchSubPageOpen(open)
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
        stationsSearchHosting = host
        stationsSearchActive = true
        webView.isHidden = true
        bringTabBarToFront()
    }

    func dismissNativeStationsSearch() {
        guard let host = stationsSearchHosting else { return }
        stationsSearchHosting = nil
        stationsSearchActive = false
        // A goStation jump can dismiss the search page from a
        // pushed sub-page — never leave the bar hidden.
        setSearchSubPageOpen(false)
        host.willMove(toParent: nil)
        host.view.removeFromSuperview()
        host.removeFromParent()
        webView.isHidden = false
    }

    /// Launch reveal counterpart of presentNativeTransferIfNeeded.
    func presentNativeStationsSearchIfNeeded() {
        if currentTab == "stations" {
            presentNativeStationsSearch()
        }
    }

    /// Deep-link query prefill that can arrive before the page was
    /// ever presented (cold start): create the store so the
    /// request is stashed and applied once its data loads.
    func stationsDeepLinkQuery(_ q: String) {
        if stationsSearchStore == nil {
            let s = StationsSearchStore()
            s.bridge = self
            stationsSearchStore = s
        }
        stationsSearchStore?.applyDeepLinkQuery(q)
    }

    /// subwaymotion://first-train|last-train?station=X — the
    /// timetable merged into Search (2026-11-30): resolve the
    /// station natively and open its detail on this page
    /// (unresolved names prefill the search instead).
    func stationsDeepLinkStation(_ name: String) {
        if stationsSearchStore == nil {
            let s = StationsSearchStore()
            s.bridge = self
            stationsSearchStore = s
        }
        stationsSearchStore?.openStationDeepLink(name)
    }

    /// subwaymotion://timetable?line=X — open that line's
    /// station list on this page.
    func stationsDeepLinkLine(_ name: String) {
        if stationsSearchStore == nil {
            let s = StationsSearchStore()
            s.bridge = self
            stationsSearchStore = s
        }
        stationsSearchStore?.openLineDeepLink(name)
    }
}
