import UIKit
import SwiftUI
import Combine

// MARK: - Native real map hosting (地图 view mode -> SwiftUI, SDK 27.2)
//
// Same pattern as StationsSearchHosting: picking 地图 from the
// 线路图 tab's top-left menu presents this page natively over
// the web map (it was its own 车站地图 tab until 2026-12-01);
// the web has no such view, so the web's setTab is never called
// for it. The store outlives the hosting controller so the
// camera/selection survive mode and tab switches.

final class RealMapHostingController: UIViewController {
    let store: RealMapStore
    let settingsStore: SettingsStore
    private var hosting: UIHostingController<AnyView>?
    private var activeConstraints: [NSLayoutConstraint] = []
    private var cancellables = Set<AnyCancellable>()

    init(store: RealMapStore, settingsStore: SettingsStore) {
        self.store = store
        self.settingsStore = settingsStore
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = pageBackground
        let root = AnyView(
            RealMapHomeView()
                .environmentObject(store)
                .environmentObject(settingsStore)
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
            .sink { [weak self] _ in self?.store.syncEngineLang() }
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
            if let tabBar = parent.tabBar {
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

// MARK: - MapViewController: RealMapBridge + present/dismiss

extension MapViewController: RealMapBridge {
    var realMapCurrentCity: String { currentCity }
    var realMapSettingsStore: SettingsStore? { settingsStore }

    /// Same route the line-map page marks (web trace
    /// priority trip > selected; jump mode never shows the
    /// real map). The Notes merged route rides the web's
    /// selected channel, so it is the last fallback.
    var realMapRoute: RouteOption? {
        if let r = transferStore?.activeTripRoute { return r }
        if let r = transferStore?.mapSelectedRoute { return r }
        if let ns = notesStore, ns.city == currentCity { return ns.result?.merged }
        return nil
    }

    /// Same endpoint chain as the line-map station card: set the
    /// web endpoint, then open the transfer tab — the native
    /// Transfer store pulls the web endpoints back on present
    /// (presentNativeTransfer webInitiated). The other endpoint is
    /// left untouched in the web state.
    func realMapSetEndpoint(isFrom: Bool, stationName: String) {
        let which = isFrom ? "from" : "to"
        let js = "(function(){var a=window.metroApp;if(!a)return;"
            + "a.\(which)Station=a.resolveStation(\(jsString(stationName)));"
            + "a.\(which)Query=a.\(which)Station?a.stName(a.\(which)Station):'';"
            + "a.\(which)Line=null;})()"
        webView.evaluateJavaScript(js, completionHandler: nil)
        if let idx = tabKeys.firstIndex(of: "transfer") {
            syncTabSelection(idx)
            setWebTab(index: idx)
        }
    }

    // MARK: Present / dismiss the native real map page

    func presentNativeRealMap() {
        guard realMapHosting == nil, !splashShowing, !whatsNewShowing,
              !PrivacyGate.shared.isShowing else { return }
        if appearanceView != nil { dismissAppearance() }
        if languageView != nil { dismissLanguage() }
        if settingsStore == nil {
            let s = SettingsStore()
            s.bridge = self
            settingsStore = s
        }
        guard let settings = settingsStore else { return }
        settings.bridge = self
        if realMapStore == nil {
            let s = RealMapStore()
            s.bridge = self
            realMapStore = s
        }
        guard let store = realMapStore else { return }
        store.bridge = self
        store.syncFromShell()
        let host = RealMapHostingController(store: store, settingsStore: settings)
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
        realMapHosting = host
        realMapActive = true
        webView.isHidden = true
        bringTabBarToFront()
        // 2026-12-01: the map tab's city pill carries the
        // map-type menu （线路图 / 配线图 / 地图） — it must stay
        // reachable above the MapKit view so the user can
        // switch back; the web-map tools pill hides instead.
        if cityPill != nil { view.bringSubviewToFront(cityPill) }
        updatePillVisibility()
    }

    func dismissNativeRealMap() {
        guard let host = realMapHosting else { return }
        realMapHosting = nil
        realMapActive = false
        host.willMove(toParent: nil)
        host.view.removeFromSuperview()
        host.removeFromParent()
        webView.isHidden = false
        updatePillVisibility()
    }

    /// Launch reveal counterpart of presentNativeStationsSearchIfNeeded.
    func presentNativeRealMapIfNeeded() {
        if currentTab == "map" && mapGeoMode {
            presentNativeRealMap()
        }
    }
}
