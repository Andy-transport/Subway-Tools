import UIKit
import SwiftUI
import Combine

// MARK: - Native Line Diagram hosting （车站通长 tab -> SwiftUI, SDK 27.2)
//
// Same pattern as StationsSearchHosting: tapping 车站通长 does
// not call the web's setTab (there is no web panel for it) — the
// native page is presented over the hidden web view and taken
// down on any other tab entry. Station taps jump to the Search
// tab's station detail through the existing deep-link path
// (setWebTab('stations') + stationsDeepLinkStation).

final class LineDiagramHostingController: UIViewController {
    let store: LineDiagramStore
    let settingsStore: SettingsStore
    private var hosting: UIHostingController<AnyView>?
    private var activeConstraints: [NSLayoutConstraint] = []
    private var cancellables = Set<AnyCancellable>()

    init(store: LineDiagramStore, settingsStore: SettingsStore) {
        self.store = store
        self.settingsStore = settingsStore
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = pageBackground
        let root = AnyView(
            LineDiagramView()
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

// MARK: - MapViewController: LineDiagramBridge + present/dismiss

extension MapViewController: LineDiagramBridge {
    var lineDiagramCurrentCity: String { currentCity }
    var lineDiagramSettingsStore: SettingsStore? { settingsStore }

    /// Station tap on the diagram: switch to the Search tab and
    /// open the station detail there (same path as the
    /// subwaymotion://first-train deep link).
    func lineDiagramOpenStation(_ name: String) {
        if let idx = tabKeys.firstIndex(of: "stations") {
            setWebTab(index: idx)
        }
        stationsDeepLinkStation(name)
    }

    // MARK: Present / dismiss the native Line Diagram page

    func presentNativeLineDiagram() {
        guard lineDiagramHosting == nil, !splashShowing, !whatsNewShowing,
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
        if lineDiagramStore == nil {
            let s = LineDiagramStore()
            s.bridge = self
            lineDiagramStore = s
        }
        guard let store = lineDiagramStore else { return }
        store.bridge = self
        store.syncFromShell()
        let host = LineDiagramHostingController(store: store, settingsStore: settings)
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
        lineDiagramHosting = host
        lineDiagramActive = true
        webView.isHidden = true
        view.bringSubviewToFront(tabBar)
    }

    func dismissNativeLineDiagram() {
        guard let host = lineDiagramHosting else { return }
        lineDiagramHosting = nil
        lineDiagramActive = false
        host.willMove(toParent: nil)
        host.view.removeFromSuperview()
        host.removeFromParent()
        webView.isHidden = false
    }

    /// Launch reveal counterpart of presentNativeStationsSearchIfNeeded.
    func presentNativeLineDiagramIfNeeded() {
        if currentTab == "linediagram" {
            presentNativeLineDiagram()
        }
    }
}
