import UIKit
import SwiftUI
import Combine

// MARK: - Native Notes hosting （备忘录 tab -> SwiftUI, SDK 27.2)
//
// Saved via-station trip chains (2026-12-03): the tab took
// over the old 车站通长 slot when the diagram merged into
// the Search tab. Content lives in NotesView.swift
// (NotesStore + NotesRootView); this file is the hosting
// shell (theme override, safe-area / tab-bar clearance,
// Duo sidebar inset) plus present/dismiss, mirroring the
// other native tabs.

final class NotesHostingController: UIViewController {
    let store: NotesStore
    let settingsStore: SettingsStore
    private var hosting: UIHostingController<AnyView>?
    private var activeConstraints: [NSLayoutConstraint] = []
    private var cancellables = Set<AnyCancellable>()

    init(store: NotesStore, settingsStore: SettingsStore) {
        self.store = store
        self.settingsStore = settingsStore
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = pageBackground
        let root = AnyView(
            NotesRootView()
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
                constraints.append(hc.view.topAnchor.constraint(equalTo: tabBar.bottomAnchor, constant: 8))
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
        if parent.sideBarActive, let sideBar = parent.sideBar {
            constraints.append(hc.view.trailingAnchor.constraint(equalTo: sideBar.leadingAnchor, constant: -8))
        } else {
            constraints.append(hc.view.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor))
        }
        activeConstraints = constraints
        NSLayoutConstraint.activate(constraints)
    }
}

// MARK: - MapViewController: NotesBridge + present / dismiss

extension MapViewController: NotesBridge {
    var notesCurrentCity: String { currentCity }
    var notesSettingsStore: SettingsStore? { settingsStore }
    func notesAccentColor() -> UIColor { accentColor() }

    /// 搜索行程 → 线路图规划 (user flow 2026-12-04): hand
    /// the merged route to the web line map on both trace
    /// channels (selected-route persists after jump mode;
    /// goStationOnMap switches to the map tab — tabChanged
    /// dismisses this hosting — enters jump mode, locates
    /// the origin station and traces the route).
    func notesShowRouteOnMap(_ route: RouteOption) {
        guard let json = notesRouteTraceJSON(route),
              let first = route.stations.first else { return }
        webView.evaluateJavaScript("window.metroApp && window.metroApp.setSelectedRoute(\(json))", completionHandler: nil)
        let esc = first.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "'", with: "\\'")
        webView.evaluateJavaScript("window.metroApp && window.metroApp.goStationOnMap('\(esc)', \(json))", completionHandler: nil)
    }

    /// Route → web trace JSON (station sequence + segments,
    /// same shape as the web routeResult; mirrors the
    /// Transfer hosting helper).
    private func notesRouteTraceJSON(_ r: RouteOption) -> String? {
        let segs: [[String: Any]] = r.segments.map {
            ["color": $0.color, "from": $0.from, "to": $0.to, "virtual": $0.virtual]
        }
        let payload: [String: Any] = ["stations": r.stations, "segments": segs]
        guard let data = try? JSONSerialization.data(withJSONObject: payload) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    func presentNativeNotes() {
        guard notesHosting == nil, !splashShowing, !whatsNewShowing,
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
        if notesStore == nil {
            let s = NotesStore()
            s.bridge = self
            notesStore = s
        }
        guard let store = notesStore else { return }
        store.bridge = self
        store.syncFromShell()
        let host = NotesHostingController(store: store, settingsStore: settings)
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
        notesHosting = host
        notesActive = true
        webView.isHidden = true
        view.bringSubviewToFront(tabBar)
    }

    func dismissNativeNotes() {
        guard let host = notesHosting else { return }
        notesHosting = nil
        notesActive = false
        host.willMove(toParent: nil)
        host.view.removeFromSuperview()
        host.removeFromParent()
        webView.isHidden = false
    }

    /// Launch reveal counterpart of presentNativeStationsSearchIfNeeded.
    func presentNativeNotesIfNeeded() {
        if currentTab == "notes" {
            presentNativeNotes()
        }
    }
}
