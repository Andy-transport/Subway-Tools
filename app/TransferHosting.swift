import UIKit
import SwiftUI
import Combine

// MARK: - Native Transfer hosting (Transfer tab -> SwiftUI, SDK 27.2)
//
// Mirrors SettingsHosting: tapping 换乘 no longer calls the web's
// setTab('transfer') — the web transfer panel is never shown. The
// native TransferHostingController is added as a child view and the
// WKWebView is hidden underneath (it stays loaded, so every
// evaluateJavaScript bridge call still works).
//
// Layout matches the Settings page: full-bleed under the status bar
// and the floating tab-bar capsule on iPhone (capsule clearance as
// additionalSafeAreaInsets.bottom), below the top capsule on iPad,
// clear of the Duo sidebar when unfolded. The page background
// follows rootBackgroundColor() for the transfer tab (white light /
// #000000 dark) so the strips under the status bar and capsule
// never show as a mismatched band. Theme follows the Settings
// store's theme choice via overrideUserInterfaceStyle.
//
// Web-initiated entries (map-card endpoint set, stations-tab pick,
// map-jump exit) arrive through the tabChanged handler and call
// presentNativeTransfer(webInitiated: true), which pulls the web
// endpoints into the store. Native endpoint changes are pushed
// back into the web state so web-side flows keep seeing them.

protocol TransferBridge: AnyObject {
    var transferCurrentCity: String { get }
    var transferSettingsStore: SettingsStore? { get }
    func transferAccentColor() -> UIColor
    func transferPresentCityMenu()
    func transferSetCityPickerOpen(_ open: Bool)
    func transferPickCity(_ key: String)
    func transferPresentSearchConditions(current: String?)
    func transferRequestNearbyLocation()
    func transferTripPost(_ dict: [String: Any])
    func transferSyncSelectedRoute()
    func transferOpenTransitApp()
    func transferOpenExternal(url: String, fallback: String?)
    func transferOpenStruct(_ name: String)
    func transferGoStationOnMap(_ name: String)
    func transferGoRouteOnRealMap()
    func transferOpenPick(_ which: String)
    func transferEvaluateJS(_ js: String, completion: ((Any?) -> Void)?)
    func transferStructIcon() -> UIImage?
    func transferSetDetailOpenNative(_ open: Bool)
    func transferPushEndpoints(fromName: String?, fromLineKey: String?,
                               toName: String?, toLineKey: String?)
}

final class TransferHostingController: UIViewController {
    let store: TransferStore
    let settingsStore: SettingsStore
    private var hosting: UIHostingController<AnyView>?
    private var activeConstraints: [NSLayoutConstraint] = []
    private var cancellables = Set<AnyCancellable>()

    init(store: TransferStore, settingsStore: SettingsStore) {
        self.store = store
        self.settingsStore = settingsStore
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = pageBackground
        // Store injected on the NavigationStack itself (same
        // 26H08 tap-crash lesson as Settings): pushed destinations
        // inherit the environment from the stack.
        let root = AnyView(
            NavigationStack { TransferHomeView() }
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
        // Language changes re-localise the engine strings.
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
            // Below the custom top bar; with the city picker open
            // the bar hides (iPhone rule, user 2026-12-05) and the
            // page reclaims the strip up to the safe area.
            if parent.transferCityPickerOpen {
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

// MARK: - MapViewController: TransferBridge + present/dismiss

extension MapViewController: TransferBridge {
    var transferCurrentCity: String { currentCity }
    var transferSettingsStore: SettingsStore? { settingsStore }

    func transferAccentColor() -> UIColor { accentColor() }

    func transferPresentCityMenu() { presentCityMenuPopover() }

    func transferSetCityPickerOpen(_ open: Bool) { setTransferCityPickerOpen(open) }

    func transferPickCity(_ key: String) { pickCity(key) }

    func transferPresentSearchConditions(current: String?) {
        presentSearchConditions(current: current)
    }

    func transferRequestNearbyLocation() { requestNearbyLocation() }

    func transferTripPost(_ dict: [String: Any]) {
        handleLiveActivity(dict)
        syncTripRouteToWeb(dict)
    }

    /// Keep the web line map's route trace in step with the
    /// native trip (user 2026-12-02: trip started, but the
    /// line-map page showed no route marking — the trace
    /// only existed in detail→map jump mode). On trip start
    /// the ridden route rides to the web (same JSON shape as
    /// the jump trace); on end it clears. Route changes and
    /// city switches already end the trip natively, so they
    /// clear through here too.
    private func syncTripRouteToWeb(_ dict: [String: Any]) {
        guard let action = dict["action"] as? String else { return }
        if action == "end" {
            webView.evaluateJavaScript("window.metroApp && window.metroApp.setTripRoute(null)", completionHandler: nil)
        } else if action == "start", let r = transferStore?.activeTripRoute,
                  let json = routeTraceJSON(r) {
            webView.evaluateJavaScript("window.metroApp && window.metroApp.setTripRoute(\(json))", completionHandler: nil)
        }
        // The real map traces the same route (2026-12-04).
        realMapStore?.syncRoute()
    }

    /// Selected-route trace sync (user 2026-12-03: a picked
    /// route is marked on the line map without having to
    /// start a trip). The store decides the effective route
    /// (detail open or trip running → routeResult, else nil);
    /// the web draws it below the jump and trip traces.
    func transferSyncSelectedRoute() {
        if let r = transferStore?.mapSelectedRoute, let json = routeTraceJSON(r) {
            webView.evaluateJavaScript("window.metroApp && window.metroApp.setSelectedRoute(\(json))", completionHandler: nil)
        } else {
            webView.evaluateJavaScript("window.metroApp && window.metroApp.setSelectedRoute(null)", completionHandler: nil)
        }
        // The real map traces the same route (2026-12-04).
        realMapStore?.syncRoute()
    }

    /// Route → web trace JSON (station sequence + segments,
    /// same shape as the web routeResult).
    private func routeTraceJSON(_ r: RouteOption) -> String? {
        let segs: [[String: Any]] = r.segments.map {
            ["color": $0.color, "from": $0.from, "to": $0.to, "virtual": $0.virtual]
        }
        let payload: [String: Any] = ["stations": r.stations, "segments": segs]
        guard let data = try? JSONSerialization.data(withJSONObject: payload) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    func transferOpenTransitApp() { openTransitApp() }

    func transferOpenExternal(url: String, fallback: String?) {
        var dict: [String: Any] = ["url": url]
        if let fallback = fallback { dict["fallback"] = fallback }
        openExternalURL(dict: dict)
    }

    /// 查看结构图 from the native detail: raise the web view (the
    /// structure panel is a web overlay) above the hosting, open
    /// the panel, and drop the web view back underneath when the
    /// panel closes (structFrame panel:false in placeStructChrome).
    func transferOpenStruct(_ name: String) {
        structOverNative = true
        webView.isHidden = false
        view.bringSubviewToFront(webView)
        if let seg = structSeg { view.bringSubviewToFront(seg) }
        if let btn = structSearchButton { view.bringSubviewToFront(btn) }
        if let btn = structExitButton { view.bringSubviewToFront(btn) }
        bringTabBarToFront()
        openStructFromRoute(name)
    }

    func transferGoStationOnMap(_ name: String) {
        // The web method switches to the map tab (tabChanged
        // dismisses this hosting), enters jump mode and locates
        // the station; the native exit button returns here.
        // The current route rides along (station sequence +
        // segments, same shape as the web routeResult) so the
        // web can trace it on the line map while in jump mode.
        let esc = name.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "'", with: "\\'")
        var routeArg = ""
        if let r = transferStore?.routeResult, let json = routeTraceJSON(r) {
            routeArg = ", \(json)"
        }
        webView.evaluateJavaScript("window.metroApp && window.metroApp.goStationOnMap('\(esc)'\(routeArg))", completionHandler: nil)
    }

    /// 地图 button on the route detail (user 2026-12-04):
    /// switch to the map tab in 地图 (MapKit) mode — the real
    /// map traces the same selected route (realMapRoute falls
    /// back to mapSelectedRoute while the detail is open, and
    /// presentNativeRealMap re-syncs it on entry). The detail
    /// state persists in the store across the tab switch, so
    /// tapping 乘车 returns to this detail.
    func transferGoRouteOnRealMap() {
        mapGeoMode = true
        UserDefaults.standard.set(true, forKey: "metro-map-geo")
        if let idx = tabKeys.firstIndex(of: "map") {
            syncTabSelection(idx)
            setWebTab(index: idx)
        }
        cityPill.menu = cityMenu()
    }

    func transferOpenPick(_ which: String) {
        webView.evaluateJavaScript("window.metroApp && window.metroApp.openPick('\(which)')", completionHandler: nil)
    }

    func transferEvaluateJS(_ js: String, completion: ((Any?) -> Void)?) {
        webView.evaluateJavaScript(js) { result, _ in completion?(result) }
    }

    func transferStructIcon() -> UIImage? { structRouteIcon }

    func transferSetDetailOpenNative(_ open: Bool) {
        setRouteDetailOpenNative(open)
    }

    func transferPushEndpoints(fromName: String?, fromLineKey: String?,
                               toName: String?, toLineKey: String?) {
        func endpointJS(_ which: String, _ name: String?, _ lineKey: String?) -> String {
            guard let name = name else {
                return "a.\(which)Station=null;a.\(which)Query='';a.\(which)Line=null;"
            }
            var js = "a.\(which)Station=a.resolveStation(\(jsString(name)));a.\(which)Query=a.\(which)Station?a.stName(a.\(which)Station):'';"
            if let key = lineKey {
                js += "a.\(which)Line=(a.stationLines(\(jsString(name))).filter(function(l){return l.key===\(jsString(key))})[0]||null);"
            } else {
                js += "a.\(which)Line=null;"
            }
            return js
        }
        let js = "(function(){var a=window.metroApp;if(!a)return;"
            + endpointJS("from", fromName, fromLineKey)
            + endpointJS("to", toName, toLineKey)
            + "})()"
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    /// Read the web endpoints back (web-initiated entries: map-card
    /// endpoint set, stations-tab pick) and adopt them natively.
    func pullWebEndpointsToTransferStore() {
        // The store may not exist yet (map tab reached before the
        // transfer tab was ever presented) — create it so a
        // single-endpoint map-card set is not lost.
        if transferStore == nil {
            let s = TransferStore()
            s.bridge = self
            transferStore = s
            s.syncFromShell()
        }
        guard let store = transferStore else { return }
        let js = "(function(){var a=window.metroApp;if(!a)return null;return {fromN:a.fromStation?a.fromStation.n:null,fromLine:a.fromLine?a.fromLine.key:null,toN:a.toStation?a.toStation.n:null,toLine:a.toLine?a.toLine.key:null};})()"
        webView.evaluateJavaScript(js) { [weak self] result, _ in
            guard let self = self, let dict = result as? [String: Any] else { return }
            store.adoptWebEndpoints(
                fromName: dict["fromN"] as? String,
                fromLineKey: dict["fromLine"] as? String,
                toName: dict["toN"] as? String,
                toLineKey: dict["toLine"] as? String)
            _ = self
        }
    }

    // MARK: Present / dismiss the native Transfer page

    func presentNativeTransfer(webInitiated: Bool) {
        guard transferHosting == nil, !splashShowing, !whatsNewShowing,
              !PrivacyGate.shared.isShowing else { return }
        if appearanceView != nil { dismissAppearance() }
        if languageView != nil { dismissLanguage() }
        // Park every piece of web transfer chrome: the native page
        // replaces it all (card / search / actions / depart circle /
        // sort tabs / detail buttons).
        transferCard.isHidden = true
        transferSearchButton.isHidden = true
        hideActionButtons()
        departButton?.isHidden = true
        sortTabs.isHidden = true
        structRouteButton?.isHidden = true
        railButton?.isHidden = true
        airportButton?.isHidden = true
        cityAppButton?.isHidden = true
        if settingsStore == nil {
            let s = SettingsStore()
            s.bridge = self
            settingsStore = s
        }
        guard let settings = settingsStore else { return }
        settings.bridge = self
        if transferStore == nil {
            let s = TransferStore()
            s.bridge = self
            transferStore = s
        }
        guard let store = transferStore else { return }
        store.bridge = self
        store.syncFromShell()
        if webInitiated {
            pullWebEndpointsToTransferStore()
        }
        // 26H08: returning from the detail→map jump — the mirror
        // (routeDetailOpenNative) says the detail is still open,
        // but the SwiftUI teardown during dismissNativeTransfer
        // may have written detailOpen=false back through the
        // navigationDestination binding. Restore it so the exit
        // button lands back on the detail page, not the list.
        if routeDetailOpenNative, !store.detailOpen, store.routeResult != nil {
            store.detailOpen = true
        }
        let host = TransferHostingController(store: store, settingsStore: settings)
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
        transferHosting = host
        transferActive = true
        webView.isHidden = true
        bringTabBarToFront()
    }

    func dismissNativeTransfer() {
        guard let host = transferHosting else { return }
        // The city picker may be up when the hosting goes away
        // (deep link / web-initiated tab change) — restore the
        // floating bar the same way the search host does.
        setTransferCityPickerOpen(false)
        transferHosting = nil
        transferActive = false
        structOverNative = false
        host.willMove(toParent: nil)
        host.view.removeFromSuperview()
        host.removeFromParent()
        webView.isHidden = false
    }

    /// Launch reveal: the transfer tab is the default tab, so the
    /// native page comes up as soon as the main UI is revealed.
    func presentNativeTransferIfNeeded() {
        if currentTab == "transfer" {
            presentNativeTransfer(webInitiated: false)
        }
    }
}
