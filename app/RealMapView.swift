import UIKit
import SwiftUI
import MapKit
import Combine

// MARK: - Native real map page (车站地图 tab -> SwiftUI MapKit)
//
// The 车站地图 tab shows the current city's network on a real
// MapKit map: one polyline per line in the line's own colour,
// a dot per station (bigger for interchanges), the user's blue
// dot when location is already authorised. Data is the same
// bundled set the native Transfer/Search pages use — station
// lat/lng merged in TransferDataLoader (latlng/latlng-<city>.json),
// line order/colours from routes.json — loaded through
// NativeCityDataCache, no new parsing.
//
// Tapping a station opens a bottom card (station name + line
// badges + first/last summary per direction) with 设为出发站 /
// 设为到达站 buttons. The buttons run the same endpoint chain as
// the line-map station card: the web endpoint is set, then the
// transfer tab opens and the native Transfer store pulls it back
// (presentNativeTransfer webInitiated pull) — see RealMapHosting.
//
// iOS 17+ uses the SwiftUI Map content API; iOS 16 falls back to
// an MKMapView representable (deployment target stays 16.0).

// MARK: - Coordinate conversion for display (WGS-84 -> GCJ-02)
//
// The bundled station lat/lng are WGS-84 (Wikidata/OSM sourced;
// e.g. 东四十条 39.932287,116.428007 matches Wikidata P625),
// while Apple Maps tiles in mainland China are GCJ-02 shifted.
// Plotting WGS-84 directly puts every station ~500 m southwest
// of its real spot on the basemap, so display coordinates are
// converted here — display only: data files and every other
// page's coordinates stay untouched. The user blue dot comes
// from the system (already aligned with the basemap) and is
// NOT converted. Standard WGS-84 -> GCJ-02 algorithm; coords
// outside China pass through unchanged.

func realMapDisplayCoord(lat: Double, lng: Double) -> CLLocationCoordinate2D {
    func outOfChina(_ lat: Double, _ lng: Double) -> Bool {
        !(lng >= 72.004 && lng <= 137.8347 && lat >= 0.8293 && lat <= 55.8271)
    }
    func transformLat(_ x: Double, _ y: Double) -> Double {
        var ret = -100.0 + 2.0 * x + 3.0 * y + 0.2 * y * y + 0.1 * x * y + 0.2 * sqrt(abs(x))
        ret += (20.0 * sin(6.0 * x * .pi) + 20.0 * sin(2.0 * x * .pi)) * 2.0 / 3.0
        ret += (20.0 * sin(y * .pi) + 40.0 * sin(y / 3.0 * .pi)) * 2.0 / 3.0
        ret += (160.0 * sin(y / 12.0 * .pi) + 320.0 * sin(y * .pi / 30.0)) * 2.0 / 3.0
        return ret
    }
    func transformLng(_ x: Double, _ y: Double) -> Double {
        var ret = 300.0 + x + 2.0 * y + 0.1 * x * x + 0.1 * x * y + 0.1 * sqrt(abs(x))
        ret += (20.0 * sin(6.0 * x * .pi) + 20.0 * sin(2.0 * x * .pi)) * 2.0 / 3.0
        ret += (20.0 * sin(x * .pi) + 40.0 * sin(x / 3.0 * .pi)) * 2.0 / 3.0
        ret += (150.0 * sin(x / 12.0 * .pi) + 300.0 * sin(x / 30.0 * .pi)) * 2.0 / 3.0
        return ret
    }
    if outOfChina(lat, lng) {
        return CLLocationCoordinate2D(latitude: lat, longitude: lng)
    }
    let a = 6378245.0
    let ee = 0.00669342162296594323
    var dLat = transformLat(lng - 105.0, lat - 35.0)
    var dLng = transformLng(lng - 105.0, lat - 35.0)
    let radLat = lat / 180.0 * .pi
    var magic = sin(radLat)
    magic = 1 - ee * magic * magic
    let sqrtMagic = sqrt(magic)
    dLat = (dLat * 180.0) / ((a * (1 - ee)) / (magic * sqrtMagic) * .pi)
    dLng = (dLng * 180.0) / (a / sqrtMagic * cos(radLat) * .pi)
    return CLLocationCoordinate2D(latitude: lat + dLat, longitude: lng + dLng)
}

// Zoom gates for the station dots / name labels (latitude span,
// degrees). At the full-city framing the padded span runs
// ~0.32–1.39° across the 29 cities (洛阳 0.14° and 石家庄 0.22°
// are the small-network exceptions), and hundreds of dots merge
// into one blob — so the city view shows lines only. Dots appear
// once the user zooms to district level (span < 0.3°, ≈33 km
// tall); name labels need the tighter zoom they already had
// (span < 0.16°). The selected station's dot always shows, so
// the user can still find the station whose card is open.
let realMapPinSpanThreshold: CLLocationDegrees = 0.3
let realMapLabelSpanThreshold: CLLocationDegrees = 0.16

protocol RealMapBridge: AnyObject {
    var realMapCurrentCity: String { get }
    var realMapSettingsStore: SettingsStore? { get }
    /// Set one transfer endpoint (web state, like the map card)
    /// and switch to the transfer tab.
    func realMapSetEndpoint(isFrom: Bool, stationName: String)
}

final class RealMapStore: ObservableObject {
    weak var bridge: RealMapBridge?

    private(set) var engine: TransferEngine?
    @Published var dataReady = false
    @Published var dataVersion = 0
    private var loadGeneration = 0

    @Published var city: String = "bj"
    /// Tapped station (card open); nil = no card.
    @Published var selected: String?

    func t(_ key: String, _ vars: [String: String] = [:]) -> String {
        if let e = engine { return e.t(key, vars) }
        let lang = bridge?.realMapSettingsStore?.effectiveLanguage ?? .zhHans
        return SettingsStrings.t(key, lang: lang, vars: vars)
    }

    // MARK: Shell sync

    func syncFromShell() {
        guard let bridge = bridge else { return }
        let c = bridge.realMapCurrentCity
        if c != city || engine == nil {
            city = c
            selected = nil
            loadCity(c)
        } else {
            syncEngineLang()
        }
    }

    func syncEngineLang() {
        guard let e = engine, let ss = bridge?.realMapSettingsStore else { return }
        let lang = ss.effectiveLanguage
        if e.lang != lang {
            e.lang = lang
            dataVersion += 1
        }
    }

    private func loadCity(_ c: String) {
        dataReady = false
        loadGeneration += 1
        let gen = loadGeneration
        NativeCityDataCache.shared.load(c) { [weak self] data in
            guard let self = self, gen == self.loadGeneration else { return }
            if let data = data {
                let lang = self.bridge?.realMapSettingsStore?.effectiveLanguage ?? .zhHans
                self.engine = TransferEngine(data: data, lang: lang)
                self.dataReady = true
                self.dataVersion += 1
            } else {
                self.dataReady = false
            }
        }
    }

    // MARK: Map model

    struct LinePath: Identifiable {
        var id: String
        var colorHex: String
        var coords: [CLLocationCoordinate2D]
    }

    struct StationPin: Identifiable {
        var id: String { name }
        var name: String
        var coord: CLLocationCoordinate2D
        var interchange: Bool
        var colorHex: String
    }

    /// One polyline per line, stations in line order (loop lines
    /// close back to the first station). Stations without lat/lng
    /// are skipped (the segment just bridges them).
    func linePaths() -> [LinePath] {
        guard let e = engine else { return [] }
        var out: [LinePath] = []
        for k in e.data.lineOrder {
            guard let l = e.data.lines[k] else { continue }
            var coords: [CLLocationCoordinate2D] = []
            for name in l.stations {
                if let st = e.data.stationByName[name], let la = st.lat, let lo = st.lng {
                    coords.append(realMapDisplayCoord(lat: la, lng: lo))
                }
            }
            if l.loop, let first = coords.first, coords.count > 2 {
                coords.append(first)
            }
            if coords.count >= 2 {
                out.append(LinePath(id: k, colorHex: l.color, coords: coords))
            }
        }
        return out
    }

    func stationPins() -> [StationPin] {
        guard let e = engine else { return [] }
        return e.data.stations.compactMap { st in
            guard let la = st.lat, let lo = st.lng else { return nil }
            let lines = e.stationLines(st.n)
            return StationPin(name: st.n,
                              coord: realMapDisplayCoord(lat: la, lng: lo),
                              interchange: lines.count > 1,
                              colorHex: lines.first?.color ?? "8e8e93")
        }
    }

    // MARK: Exits / facilities
    //
    // The card's two sections read station-info/<city>.json
    // shaped { "<station>": { "exits": [...], "facilities": [...] } }
    // through the same bundle path resolver. Beijing's file is
    // bundled since 2026-12-01 (web/station-info/bj.json, from
    // the bjsubway.com harvest); cities without the file stay
    // empty and the card shows 暂无数据 — no content invented.

    private var stationInfoCache: [String: TransferJSON] = [:]

    private func stationInfo(_ name: String) -> TransferJSON? {
        if stationInfoCache.isEmpty {
            if let url = TransferDataLoader.urlForPath("station-info/\(city).json"),
               let data = try? Data(contentsOf: url),
               let root = TransferJSON.parse(data), let pairs = root.obj {
                for (k, v) in pairs { stationInfoCache[k] = v }
            }
        }
        return stationInfoCache[name]
    }

    func stationExits(_ name: String) -> [String] {
        (stationInfo(name)?["exits"]?.arr ?? []).compactMap { $0.str }
    }

    func stationFacilities(_ name: String) -> [String] {
        (stationInfo(name)?["facilities"]?.arr ?? []).compactMap { $0.str }
    }

    /// Bounding region over all located stations, padded ~12%.
    func cityRegion() -> MKCoordinateRegion? {
        guard let e = engine else { return nil }
        var minLat = Double.greatestFiniteMagnitude, maxLat = -Double.greatestFiniteMagnitude
        var minLng = Double.greatestFiniteMagnitude, maxLng = -Double.greatestFiniteMagnitude
        var found = false
        for st in e.data.stations {
            guard let la = st.lat, let lo = st.lng else { continue }
            // Bounds in display (GCJ-02) coords, matching the pins.
            let c = realMapDisplayCoord(lat: la, lng: lo)
            found = true
            minLat = min(minLat, c.latitude); maxLat = max(maxLat, c.latitude)
            minLng = min(minLng, c.longitude); maxLng = max(maxLng, c.longitude)
        }
        guard found else { return nil }
        let center = CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2,
                                            longitude: (minLng + maxLng) / 2)
        let span = MKCoordinateSpan(latitudeDelta: max(0.02, (maxLat - minLat) * 1.24),
                                    longitudeDelta: max(0.02, (maxLng - minLng) * 1.24))
        return MKCoordinateRegion(center: center, span: span)
    }
}

// MARK: - View

struct RealMapHomeView: View {
    @EnvironmentObject var store: RealMapStore
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack(alignment: .bottom) {
            if store.dataReady {
                if #available(iOS 17.0, *) {
                    RealMap17View()
                } else {
                    RealMap16View()
                }
            } else {
                Color(uiColor: .systemBackground)
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            if let name = store.selected, let e = store.engine {
                RealMapStationCard(engine: e, name: name) { isFrom in
                    store.bridge?.realMapSetEndpoint(isFrom: isFrom, stationName: name)
                    store.selected = nil
                } onClose: {
                    store.selected = nil
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.22), value: store.selected)
    }
}

// MARK: iOS 17+ SwiftUI Map

@available(iOS 17.0, *)
struct RealMap17View: View {
    @EnvironmentObject var store: RealMapStore
    @State private var position: MapCameraPosition = .automatic
    /// Station dots only when zoomed in past the pin threshold —
    /// the full-city view shows lines only (dots would pile up).
    /// The selected station's dot always shows.
    @State private var showPins = false
    /// Station-name labels only when zoomed in enough that they
    /// don't pile up (city-wide view shows dots only).
    @State private var showLabels = false

    var body: some View {
        Map(position: $position, interactionModes: .all) {
            ForEach(store.linePaths()) { path in
                MapPolyline(coordinates: path.coords)
                    .stroke(transferColor(fromHex: path.colorHex), lineWidth: 3)
            }
            ForEach(store.stationPins().filter { showPins || store.selected == $0.name }) { pin in
                Annotation(pin.name, coordinate: pin.coord, anchor: .center) {
                    RealMapPinView(pin: pin, selected: store.selected == pin.name,
                                   showLabel: showLabels || store.selected == pin.name)
                        .onTapGesture { store.selected = pin.name }
                }
            }
            UserAnnotation()
        }
        .mapStyle(.standard)
        .onAppear { fitCity() }
        .onChange(of: store.dataVersion) { _, _ in fitCity() }
        .onMapCameraChange(frequency: .continuous) { context in
            let span = context.region.span.latitudeDelta
            let pins = span < realMapPinSpanThreshold
            if pins != showPins { showPins = pins }
            let show = span < realMapLabelSpanThreshold
            if show != showLabels { showLabels = show }
        }
    }

    private func fitCity() {
        if let r = store.cityRegion() {
            position = .region(r)
        }
    }
}

// MARK: iOS 16 MKMapView fallback

struct RealMap16View: UIViewRepresentable {
    @EnvironmentObject var store: RealMapStore

    func makeCoordinator() -> Coordinator { Coordinator(store: store) }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.showsUserLocation = true
        context.coordinator.reload(map, force: true)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        context.coordinator.reload(map, force: false)
        // Selection changes arrive here (reload skips when the
        // data version is unchanged), so re-apply dot/label
        // visibility against the current selection too.
        context.coordinator.applyPinVisibility(map)
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        let store: RealMapStore
        private var loadedVersion = -1

        init(store: RealMapStore) { self.store = store }

        func reload(_ map: MKMapView, force: Bool) {
            guard force || loadedVersion != store.dataVersion else { return }
            loadedVersion = store.dataVersion
            map.removeOverlays(map.overlays)
            map.removeAnnotations(map.annotations.filter { !($0 is MKUserLocation) })
            for path in store.linePaths() {
                let line = RealMapPolyline(coordinates: path.coords, count: path.coords.count)
                line.colorHex = path.colorHex
                map.addOverlay(line)
            }
            for pin in store.stationPins() {
                let ann = RealMapAnnotation(pin: pin)
                map.addAnnotation(ann)
            }
            if let r = store.cityRegion() {
                map.setRegion(r, animated: false)
            }
        }

        /// Station dots only when zoomed in past the pin
        /// threshold (full-city view = lines only); the selected
        /// station's dot always shows. Name labels keep their
        /// tighter gate, and the selected station's label shows
        /// too (same rule as the iOS 17 path).
        func applyPinVisibility(_ map: MKMapView) {
            let span = map.region.span.latitudeDelta
            let showPins = span < realMapPinSpanThreshold
            let showLabels = span < realMapLabelSpanThreshold
            for ann in map.annotations {
                guard let a = ann as? RealMapAnnotation,
                      let v = map.view(for: a) else { continue }
                let selected = store.selected == a.pin.name
                v.isHidden = !(showPins || selected)
                if let label = v.subviews.first(where: { $0.tag == 77 }) {
                    label.isHidden = !(showLabels || selected)
                }
            }
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let line = overlay as? RealMapPolyline {
                let r = MKPolylineRenderer(polyline: line)
                r.strokeColor = UIColor(transferColor(fromHex: line.colorHex))
                r.lineWidth = 3
                return r
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard let ann = annotation as? RealMapAnnotation else { return nil }
            let id = "station"
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: id)
                ?? MKAnnotationView(annotation: ann, reuseIdentifier: id)
            view.annotation = ann
            view.canShowCallout = false
            let d: CGFloat = ann.pin.interchange ? 13 : 8
            view.frame = CGRect(x: 0, y: 0, width: d, height: d)
            view.layer.cornerRadius = d / 2
            view.layer.borderWidth = ann.pin.interchange ? 2 : 1.5
            view.layer.borderColor = UIColor(transferColor(fromHex: ann.pin.colorHex)).cgColor
            // Dot fill follows the appearance (app theme via the
            // hosting controller's overrideUserInterfaceStyle):
            // white in light mode, black at night; the border
            // stays the line colour. Dynamic colour re-resolves
            // on trait changes, so reused views track theme
            // switches without a reload.
            view.backgroundColor = UIColor { trait in
                trait.userInterfaceStyle == .dark ? .black : .white
            }
            // Station-name label under the dot, shown only when
            // zoomed in (regionDidChange toggles it).
            let label = (view.subviews.first { $0.tag == 77 } as? UILabel) ?? {
                let l = UILabel()
                l.tag = 77
                l.font = .systemFont(ofSize: 10, weight: .medium)
                l.textAlignment = .center
                view.addSubview(l)
                return l
            }()
            label.text = ann.pin.name
            label.sizeToFit()
            label.frame.origin = CGPoint(x: (d - label.frame.width) / 2, y: d + 1)
            // Dot/label zoom gates (selected station always
            // shows its dot and label).
            let span = mapView.region.span.latitudeDelta
            let selected = store.selected == ann.pin.name
            view.isHidden = !(span < realMapPinSpanThreshold || selected)
            label.isHidden = !(span < realMapLabelSpanThreshold || selected)
            return view
        }

        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            applyPinVisibility(mapView)
        }

        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            if let ann = view.annotation as? RealMapAnnotation {
                store.selected = ann.pin.name
            }
        }
    }
}

final class RealMapPolyline: MKPolyline {
    var colorHex: String = ""
}

final class RealMapAnnotation: NSObject, MKAnnotation {
    let pin: RealMapStore.StationPin
    init(pin: RealMapStore.StationPin) { self.pin = pin }
    var coordinate: CLLocationCoordinate2D { pin.coord }
    var title: String? { pin.name }
}

// MARK: Station pin (iOS 17)

struct RealMapPinView: View {
    @Environment(\.colorScheme) private var colorScheme
    let pin: RealMapStore.StationPin
    let selected: Bool
    var showLabel: Bool = false

    var body: some View {
        let d: CGFloat = pin.interchange ? 13 : 8
        VStack(spacing: 1) {
            Circle()
                // Fill follows the appearance (app theme, via
                // the hosting controller's
                // overrideUserInterfaceStyle): white in light
                // mode, black at night; border stays the line
                // colour. The selected ring already uses
                // Color.primary, so it adapts on its own.
                .fill(colorScheme == .dark ? Color.black : Color.white)
                .frame(width: d, height: d)
                .overlay(Circle().stroke(transferColor(fromHex: pin.colorHex),
                                         lineWidth: pin.interchange ? 2.5 : 1.5))
                .overlay(Circle().stroke(Color.primary.opacity(selected ? 0.55 : 0),
                                         lineWidth: 2)
                            .frame(width: d + 7, height: d + 7))
            if showLabel {
                Text(pin.name)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .fixedSize()
                    .shadow(color: Color(uiColor: .systemBackground), radius: 2)
            }
        }
        .contentShape(Rectangle().inset(by: -10))
    }
}

// MARK: Station card

/// Liquid Glass card background for the station card: native
/// glassEffect on iOS 26+ (map shows through, blurred), older
/// systems fall back to ultraThinMaterial so the card still
/// reads as a floating surface in both colour schemes.
struct NativeGlassCardBackground: ViewModifier {
    var cornerRadius: CGFloat = 20

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular,
                                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        } else {
            content.background(.ultraThinMaterial,
                               in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
    }
}

struct RealMapStationCard: View {
    @EnvironmentObject var store: RealMapStore
    @Environment(\.colorScheme) private var colorScheme
    let engine: TransferEngine
    let name: String
    var onEndpoint: (Bool) -> Void
    var onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Text(engine.stNameStr(name))
                    .font(.title3.weight(.semibold))
                    .lineLimit(1)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 36, height: 36)
                }
                .modifier(NativeGlassCircleButtonStyle())
                .controlSize(.regular)
            }
            let lines = engine.stationLines(name)
            if !lines.isEmpty {
                MapBadgeFlowLayout(spacing: 6) {
                    ForEach(lines, id: \.key) { line in
                        LineBadgeView(parts: engine.badgeParts(line),
                                      colorHex: line.color, textHex: line.text)
                    }
                }
            }
            // First/last summary per line & direction.
            ForEach(lines, id: \.key) { line in
                ForEach(engine.data.timetable[name]?[line.key] ?? [], id: \.dir) { dir in
                    HStack(spacing: 8) {
                        Text(engine.lineName(line.name, line.key))
                            .font(.caption.weight(.semibold))
                            .foregroundColor(transferColor(fromHex: line.color))
                        Text(store.t("tt.to", ["d": engine.stNameStr(dir.dir)]))
                            .font(.subheadline.weight(.semibold))
                        if dir.first != nil || dir.last != nil {
                            Text("\(store.t("tt.first")) \(dir.first ?? "—")  \(store.t("tt.last")) \(dir.last ?? "—")")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        } else {
                            Text(store.t("tt.terminus"))
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                    }
                }
            }
            // 出入口 / 服务设施：版式已留，数据待补（见 RealMapStore
            // station-info 说明）；无数据时只显示暂无数据。
            infoSection(title: store.t("map.exits"), items: store.stationExits(name))
            infoSection(title: store.t("map.facilities"), items: store.stationFacilities(name))
            HStack(spacing: 10) {
                cardButton(title: store.t("map.setFrom"),
                           tint: Color(uiColor: .systemBlue)) { onEndpoint(true) }
                cardButton(title: store.t("map.setTo"),
                           tint: Color(red: 229.0 / 255.0, green: 72.0 / 255.0, blue: 77.0 / 255.0)) { onEndpoint(false) }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .modifier(NativeGlassCardBackground(cornerRadius: 20))
        .shadow(color: .black.opacity(0.18), radius: 12, y: 4)
    }

    @ViewBuilder
    private func infoSection(title: String, items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            if items.isEmpty {
                Text(store.t("tt.nodata"))
                    .font(.footnote)
                    .foregroundColor(.secondary)
            } else {
                ForEach(items, id: \.self) { item in
                    Text(item)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }
        }
    }

    // Same native glass capsule buttons as the search page
    // chrome (NativeGlassCapsuleButtonStyle: .glass on iOS 26+,
    // bordered capsule below); tint keeps blue/red text.
    private func cardButton(title: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .modifier(NativeGlassCapsuleButtonStyle())
            .tint(tint)
            .controlSize(.large)
            .frame(maxWidth: .infinity)
    }
}
