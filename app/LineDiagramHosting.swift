import UIKit
import SwiftUI
import Combine

// MARK: - MapViewController: LineDiagramBridge
//
// 车站通长 merged into the Search tab (2026-12-03, user:
// 车站通长融入搜索）: the diagram is embedded in the Search
// page's line-stations view behind a 列表 / 通长 toggle
// (LineDiagramContentView), and station taps open the
// detail inside the Search stack via
// LineDiagramStore.onOpenStation (installed by
// presentNativeStationsSearch). The old standalone tab's
// hosting controller and present/dismiss are gone; the
// bridge remains as the store's city/language source and
// as a fallback station-tap path. The store itself is
// created and synced in presentNativeStationsSearch
// (StationsSearchHosting.swift).

extension MapViewController: LineDiagramBridge {
    var lineDiagramCurrentCity: String { currentCity }
    var lineDiagramSettingsStore: SettingsStore? { settingsStore }

    /// Fallback station tap (only when no Search-page
    /// handler is installed): switch to the Search tab and
    /// open the station detail there (same path as the
    /// subwaymotion://first-train deep link).
    func lineDiagramOpenStation(_ name: String) {
        if let idx = tabKeys.firstIndex(of: "stations") {
            setWebTab(index: idx)
        }
        stationsDeepLinkStation(name)
    }
}
