// SpeedometerView.swift — wired 2026-12-06 （确定的班次 batch).
// Entry: Settings → 通用 → 实时测速 (secondary page; the Settings
// home stays one screen and the toolbox entry was removed in
// 26A21). Icon: SetIconSpeedometer (user-supplied artwork,
// web/seticon-speedometer.b64).
//
// Native GPS speedometer （实时测速） for 城轨通， modelled on the RailGo
// speed page layout (big km/h number + coordinate/altitude card) but
// implemented with CoreLocation directly.
//
// Why native instead of the RailGo H5 version: uni-h5's getLocation
// returns altitude as speed (verified 2026-12-06: stationary device
// showed 182 km/h = 50.6 m altitude × 3.6). CLLocation.speed is the
// real Doppler/GPS speed in m/s, -1 when invalid.
//
// iOS public API limits (do not fabricate):
// - Satellite count is NOT available. The card shows horizontal
//   accuracy (metres) instead — real data, and more useful.
// - CLLocation.speedAccuracy exists on iOS 14+; used for the
//   accuracy badge when present.

import SwiftUI
import CoreLocation

// MARK: - Store

final class SpeedometerStore: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var speedKmh: Double = 0
    @Published var latitude: Double?
    @Published var longitude: Double?
    @Published var altitude: Double?
    @Published var course: Double?          // degrees, nil when invalid
    @Published var horizontalAccuracy: Double?
    @Published var status: CLAuthorizationStatus = .notDetermined
    @Published var hasFix = false

    private let manager = CLLocationManager()
    private var recentSpeeds: [Double] = []  // m/s, for light smoothing

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.distanceFilter = kCLDistanceFilterNone
        manager.activityType = .otherNavigation   // train/car use
        manager.pausesLocationUpdatesAutomatically = false
        status = manager.authorizationStatus
    }

    func start() {
        status = manager.authorizationStatus
        switch status {
        case .notDetermined:
            // Same one-shot prompt the app already spends at first
            // launch (requestFirstLaunchLocation); iOS only ever
            // shows it once per install, so this is a no-op after.
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.startUpdatingLocation()
        default:
            break   // denied/restricted: view shows the Settings hint
        }
    }

    func stop() {
        manager.stopUpdatingLocation()
        recentSpeeds.removeAll()
    }

    // MARK: CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        status = manager.authorizationStatus
        if status == .authorizedWhenInUse || status == .authorizedAlways {
            manager.startUpdatingLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        // Ignore stale/cached fixes.
        guard abs(loc.timestamp.timeIntervalSinceNow) < 5 else { return }
        hasFix = true
        latitude = loc.coordinate.latitude
        longitude = loc.coordinate.longitude
        altitude = loc.verticalAccuracy >= 0 ? loc.altitude : nil
        horizontalAccuracy = loc.horizontalAccuracy >= 0 ? loc.horizontalAccuracy : nil
        course = loc.course >= 0 ? loc.course : nil

        // Speed: CLLocation.speed is m/s, -1 when invalid.
        var ms = loc.speed
        if ms < 0 { ms = 0 }
        // Stationary snap: below ~1.8 km/h treat as stopped so the
        // number does not jitter at a platform.
        if ms < 0.5 { ms = 0 }
        // Light smoothing (median of last 3) to avoid single-fix spikes.
        recentSpeeds.append(ms)
        if recentSpeeds.count > 3 { recentSpeeds.removeFirst() }
        let sorted = recentSpeeds.sorted()
        let median = sorted[sorted.count / 2]
        speedKmh = median * 3.6
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Keep last values; the view shows "no fix yet" until hasFix.
    }

    /// Accuracy level like RailGo's 低/中/高， driven by real
    /// accuracy: 0 = high, 1 = medium, 2 = low.
    var accuracyLevel: Int? {
        guard let acc = horizontalAccuracy else { return nil }
        if acc <= 10 { return 0 }
        if acc <= 30 { return 1 }
        return 2
    }
}

// MARK: - View (strings via SettingsStrings speed.*)

struct SpeedometerView: View {
    @EnvironmentObject var store: SettingsStore
    @StateObject private var speed = SpeedometerStore()

    private var accuracyText: String? {
        switch speed.accuracyLevel {
        case 0: return store.t("speed.accHigh")
        case 1: return store.t("speed.accMid")
        case 2: return store.t("speed.accLow")
        default: return nil
        }
    }

    private var hemisphereText: String? {
        guard let lat = speed.latitude, let lng = speed.longitude else { return nil }
        let ns = store.t(lat >= 0 ? "speed.north" : "speed.south")
        let ew = store.t(lng >= 0 ? "speed.east" : "speed.west")
        return "\(ns) \(ew)"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Big speed card
                VStack(spacing: 4) {
                    HStack {
                        Spacer()
                        if let label = accuracyText {
                            Text(label)
                                .font(.caption.bold())
                                .padding(.horizontal, 8).padding(.vertical, 4)
                                .background(Circle().fill(Color.blue))
                                .foregroundColor(.white)
                        }
                    }
                    Text(String(format: "%.2f", speed.speedKmh))
                        .font(.system(size: 72, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text("km/h").foregroundColor(.secondary)
                    Text(store.t("speed.yours")).font(.footnote).foregroundColor(.secondary)
                }
                .padding()
                .background(RoundedRectangle(cornerRadius: 16).fill(Color(.secondarySystemBackground)))

                // Detail card. NOTE: no 卫星数 row — iOS cannot provide
                // it. 定位精度 (horizontalAccuracy) replaces it.
                VStack(spacing: 12) {
                    HStack {
                        cell(store.t("speed.lng"), speed.longitude.map { String(format: "%.6f", $0) })
                        cell(store.t("speed.lat"), speed.latitude.map { String(format: "%.6f", $0) })
                        cell(store.t("speed.alt"), speed.altitude.map { String(format: "%.1fm", $0) })
                    }
                    HStack {
                        cell(store.t("speed.hemisphere"), hemisphereText)
                        cell(store.t("speed.accuracy"), speed.horizontalAccuracy.map { String(format: "%.0fm", $0) })
                        cell(store.t("speed.method"), store.t("speed.methodValue"))
                    }
                }
                .padding()
                .background(RoundedRectangle(cornerRadius: 16).fill(Color(.secondarySystemBackground)))

                if speed.status == .denied || speed.status == .restricted {
                    Text(store.t("loc.perm"))   // existing string: go enable in Settings
                        .font(.footnote).foregroundColor(.secondary)
                } else if !speed.hasFix {
                    Text(store.t("speed.locating")).font(.footnote).foregroundColor(.secondary)
                }
            }
            .padding()
        }
        .navigationTitle(store.t("speed.title"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { speed.start() }
        .onDisappear { speed.stop() }   // stop on leave: battery
    }

    private func cell(_ title: String, _ value: String?) -> some View {
        VStack(spacing: 4) {
            Text(title).font(.subheadline.bold())
            Text(value ?? "—").font(.body).monospacedDigit()
        }
        .frame(maxWidth: .infinity)
    }
}
