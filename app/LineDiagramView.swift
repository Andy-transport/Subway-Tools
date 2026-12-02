import UIKit
import SwiftUI
import Combine

// MARK: - Native Line Diagram page （车站通长 tab -> SwiftUI, SDK 27.2)
//
// Vertical line diagram in the style of the in-train signage the
// user supplied (2026-12-01): navy banner with the line badge +
// 开往X → / To X, a vertical line in the official line colour,
// station names (Chinese + English), plain white dots for normal
// stations and a transfer marker + coloured arrow + 换乘X号线 for
// interchanges. Loop lines are drawn as a ring instead (user
// 2026-12-02): stations equally spaced on an official-colour
// circle, names radial outside, direction arrowheads on the
// ring. Rendered natively from the same TransferEngine data as
// the Search tab (routes order, station English names, official
// colours) — no images. Tapping a station opens its detail on
// the Search tab (bridge -> setWebTab + deep link).

protocol LineDiagramBridge: AnyObject {
    var lineDiagramCurrentCity: String { get }
    var lineDiagramSettingsStore: SettingsStore? { get }
    func lineDiagramOpenStation(_ name: String)
}

final class LineDiagramStore: ObservableObject {
    weak var bridge: LineDiagramBridge?

    private(set) var engine: TransferEngine?
    @Published var dataReady = false
    @Published var dataVersion = 0
    private var loadGeneration = 0

    @Published var city: String = "bj"
    /// Selected line (ttLineList key); nil = line list (root),
    /// non-nil = that line's diagram page is pushed.
    @Published var lineKey: String?
    /// false = travel towards the last station in data order
    /// (loop lines: 内环， +1 order per TransferLabels.loopRing);
    /// true = the other direction （外环 / towards the first).
    @Published var reversed: Bool = false

    func t(_ key: String, _ vars: [String: String] = [:]) -> String {
        if let e = engine { return e.t(key, vars) }
        let lang = bridge?.lineDiagramSettingsStore?.effectiveLanguage ?? .zhHans
        return SettingsStrings.t(key, lang: lang, vars: vars)
    }

    // MARK: Shell sync

    func syncFromShell() {
        guard let bridge = bridge else { return }
        let c = bridge.lineDiagramCurrentCity
        if c != city || engine == nil {
            cityDidChange(c)
        } else {
            syncEngineLang()
        }
    }

    func syncEngineLang() {
        guard let e = engine, let ss = bridge?.lineDiagramSettingsStore else { return }
        let lang = ss.effectiveLanguage
        if e.lang != lang {
            e.lang = lang
            dataVersion += 1
        }
    }

    private func cityDidChange(_ c: String) {
        city = c
        lineKey = nil
        reversed = false
        loadCity(c)
    }

    private func loadCity(_ c: String) {
        dataReady = false
        loadGeneration += 1
        let gen = loadGeneration
        NativeCityDataCache.shared.load(c) { [weak self] data in
            guard let self = self, gen == self.loadGeneration else { return }
            if let data = data {
                let lang = self.bridge?.lineDiagramSettingsStore?.effectiveLanguage ?? .zhHans
                self.engine = TransferEngine(data: data, lang: lang)
                self.dataReady = true
                self.dataVersion += 1
            } else {
                self.dataReady = false
            }
        }
    }

    // MARK: Derived line data

    var lines: [TransferEngine.TtLineInfo] {
        engine?.ttLineList() ?? []
    }

    var currentLine: TransferEngine.TtLineInfo? {
        guard let k = lineKey else { return lines.first }
        return lines.first { $0.key == k } ?? lines.first
    }

    /// Stations in travel order for the selected direction.
    func travelStations(_ line: TransferEngine.TtLineInfo) -> [String] {
        reversed ? Array(line.stations.reversed()) : line.stations
    }

    /// Destination terminus for the banner / direction picker
    /// (non-loop lines only).
    func destination(_ line: TransferEngine.TtLineInfo) -> String {
        reversed ? (line.stations.first ?? "") : (line.stations.last ?? "")
    }

    func station(_ name: String) -> TransferStation? {
        engine?.data.stationByName[name]
    }

    /// Other lines serving a station (transfer arrows).
    func transferLines(_ name: String, excluding key: String) -> [LineBadgeInfo] {
        guard let e = engine else { return [] }
        return e.stationLines(name).filter { $0.key != key }
    }

    /// Primary/secondary station labels for the current language:
    /// signage always shows Chinese + English; English UI swaps
    /// the order, Traditional converts the Chinese.
    func stationLabels(_ name: String) -> (primary: String, secondary: String) {
        let st = station(name)
        let cn = st?.n ?? name
        let en = st?.en ?? ""
        switch engine?.lang ?? .zhHans {
        case .english:
            return (en.isEmpty ? cn : en, cn)
        case .zhHant:
            return (transferToHant(cn), en)
        default:
            return (cn, en)
        }
    }

    /// Display name of a terminus in the current language.
    func terminusLabel(_ name: String) -> String {
        stationLabels(name).primary
    }
}

// MARK: - View

/// Push route for the diagram stack: the path is derived from
/// the store's lineKey (nil = line list root, non-nil = that
/// line's diagram page), the same contract as the Search
/// stack (StationsSearchRootView / SearchRoute). The page
/// used to open straight into the first line's diagram with
/// a horizontal badge strip on top; the user asked for the
/// Search tab's line list as the opening page instead
/// (2026-12-02), so line picking happens in the list and
/// the diagram is a pushed page.
enum LineDiagramRoute: Hashable {
    case line(String)
}

struct LineDiagramView: View {
    @EnvironmentObject var store: LineDiagramStore
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        NavigationStack(path: pathBinding) {
            lineList
                .navigationDestination(for: LineDiagramRoute.self) { route in
                    switch route {
                    case .line(let key):
                        diagramPage(key)
                    }
                }
        }
    }

    private var pathBinding: Binding<[LineDiagramRoute]> {
        Binding(
            get: {
                if let k = store.lineKey { return [.line(k)] }
                return []
            },
            set: { newPath in
                // System pop (swipe back / back button) shrinks
                // the path — mirror it into the store.
                var newKey: String? = nil
                for r in newPath {
                    switch r {
                    case .line(let k): newKey = k
                    }
                }
                if store.lineKey != newKey { store.lineKey = newKey }
            })
    }

    // MARK: Line list (root; same style as the Search tab)

    private var lineList: some View {
        Group {
            if store.dataReady {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        Text(store.t("tt.totalLines", ["n": String(store.lines.count)]))
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                        ForEach(store.lines, id: \.key) { ln in
                            Button {
                                store.lineKey = ln.key
                                store.reversed = false
                            } label: {
                                HStack(spacing: 10) {
                                    LineBadgeView(
                                        parts: store.engine?.badgeParts(lineKey: ln.key, lineName: ln.name)
                                            ?? BadgeParts(left: "", top: ln.name, bottom: "", named: true),
                                        colorHex: ln.color,
                                        textHex: ln.text
                                    )
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(store.engine?.lineName(ln.name, ln.key) ?? ln.name)
                                            .font(.body)
                                            .foregroundColor(.primary)
                                            .lineLimit(1)
                                        Text(store.t("tt.stations", ["n": String(ln.stations.count)]))
                                            .font(.footnote)
                                            .foregroundColor(.secondary)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.footnote.weight(.semibold))
                                        .foregroundColor(.secondary)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            Divider().padding(.leading, 16)
                        }
                    }
                    .padding(.bottom, 24)
                }
            } else {
                VStack {
                    Spacer()
                    ProgressView()
                    Spacer()
                }
            }
        }
        .background(colorScheme == .dark ? Color.black : Color.white)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: Diagram page (pushed; direction picker + banner + diagram)

    private func diagramPage(_ key: String) -> some View {
        let line = store.lines.first(where: { $0.key == key })
        return Group {
            if let line = line, store.dataReady {
                VStack(spacing: 0) {
                    directionPicker(line)
                    banner(line)
                    diagram(line)
                }
            } else {
                VStack {
                    Spacer()
                    ProgressView()
                    Spacer()
                }
            }
        }
        .background(colorScheme == .dark ? Color.black : Color.white)
        .navigationTitle(line.map { store.engine?.lineName($0.name, $0.key) ?? $0.name } ?? "")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Direction picker

    private func directionPicker(_ line: TransferEngine.TtLineInfo) -> some View {
        Picker("", selection: $store.reversed) {
            if line.loop {
                Text(store.t("ld.inner")).tag(false)
                Text(store.t("ld.outer")).tag(true)
            } else {
                Text(store.t("ld.to", ["name": store.terminusLabel(line.stations.last ?? "")])).tag(false)
                Text(store.t("ld.to", ["name": store.terminusLabel(line.stations.first ?? "")])).tag(true)
            }
        }
        .pickerStyle(.segmented)
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 10)
    }

    // MARK: Banner （开往X → / To X on navy)

    private func banner(_ line: TransferEngine.TtLineInfo) -> some View {
        let dest = store.destination(line)
        let destLabels = store.stationLabels(dest)
        return HStack(spacing: 14) {
            LineBadgeView(
                parts: store.engine?.badgeParts(lineKey: line.key, lineName: line.name)
                    ?? BadgeParts(left: "", top: line.name, bottom: "", named: true),
                colorHex: line.color,
                textHex: line.text,
                large: true
            )
            VStack(alignment: .leading, spacing: 2) {
                if line.loop {
                    Text(store.t(store.reversed ? "ld.outer" : "ld.inner"))
                        .font(.title2.weight(.bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                } else {
                    HStack(spacing: 8) {
                        Text(store.t("ld.to", ["name": destLabels.primary]))
                            .font(.title2.weight(.bold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Image(systemName: "arrow.right")
                            .font(.title3.weight(.bold))
                            .foregroundColor(.white)
                    }
                    if !destLabels.secondary.isEmpty {
                        Text("To \(destLabels.secondary)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white.opacity(0.85))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                }
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(red: 0.106, green: 0.165, blue: 0.357)) // signage navy #1B2A5B
    }

    // MARK: Diagram dispatch

    @ViewBuilder
    private func diagram(_ line: TransferEngine.TtLineInfo) -> some View {
        if line.loop {
            ringDiagram(line)
        } else {
            verticalDiagram(line)
        }
    }

    // MARK: Vertical diagram (destination at top, origin at bottom)

    private func verticalDiagram(_ line: TransferEngine.TtLineInfo) -> some View {
        // Display order is the reverse of travel: the destination
        // sits at the top under the arrowhead, the origin at the
        // bottom (the supplied signage photo). Start scrolled to
        // the origin so the user follows the direction of travel.
        let display = Array(store.travelStations(line).reversed())
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(display.enumerated()), id: \.offset) { idx, name in
                        stationRow(line: line, name: name,
                                   isDestination: idx == 0,
                                   isOrigin: idx == display.count - 1)
                            .id(name)
                    }
                }
                .padding(.vertical, 8)
            }
            .onAppear {
                if let origin = display.last {
                    proxy.scrollTo(origin, anchor: .bottom)
                }
            }
            .onChange(of: store.lineKey) { _ in
                if let origin = display.last {
                    proxy.scrollTo(origin, anchor: .bottom)
                }
            }
            .onChange(of: store.reversed) { _ in
                if let origin = display.last {
                    proxy.scrollTo(origin, anchor: .bottom)
                }
            }
        }
    }

    // MARK: Ring diagram (loop lines, user 2026-12-02)

    /// Orientation of the station polygon in data order, from
    /// the schematic x/y in stations.json (y grows downward):
    /// +1 = data order runs clockwise on screen, -1 =
    /// counterclockwise. Beijing Line 2's data order is
    /// counterclockwise, Line 10's clockwise — placing stations
    /// in data order with this sign keeps the ring un-mirrored
    /// against the map for every loop line.
    private func ringOrientation(_ stations: [String]) -> Double {
        let pts = stations.compactMap { store.station($0) }
        guard pts.count == stations.count, pts.count > 2 else { return 1 }
        var area = 0.0
        for i in pts.indices {
            let a = pts[i], b = pts[(i + 1) % pts.count]
            area += a.x * b.y - b.x * a.y
        }
        return area >= 0 ? 1 : -1
    }

    /// Capsule ("running track") ring geometry (user
    /// 2026-12-03, from the Line 10 loop-diagram photo):
    /// two vertical straights joined by semicircular
    /// ends. `sample` returns point, outward normal and
    /// clockwise tangent at an arc length measured
    /// clockwise from the top-centre (screen coordinates,
    /// y down), so stations placed by equal arc length
    /// stay evenly spaced around the ends.
    private struct RingCapsule {
        let center: CGPoint
        let width: CGFloat   // diameter of the semicircular ends
        let height: CGFloat  // total height, ends included

        var radius: CGFloat { width / 2 }
        var straight: CGFloat { max(height - width, 0) }  // one vertical straight
        var perimeter: CGFloat { 2 * straight + 2 * .pi * radius }

        func sample(_ sRaw: CGFloat) -> (point: CGPoint, normal: CGPoint, tangent: CGPoint) {
            let P = perimeter
            var s = sRaw.truncatingRemainder(dividingBy: P)
            if s < 0 { s += P }
            let r = radius, L = straight
            let cx = center.x, cy = center.y
            let hh = height / 2
            let topCtr = CGPoint(x: cx, y: cy - hh + r)
            let botCtr = CGPoint(x: cx, y: cy + hh - r)
            let quarter = CGFloat.pi * r / 2
            func arcSample(_ ctr: CGPoint, _ a0: CGFloat, _ t: CGFloat)
                -> (point: CGPoint, normal: CGPoint, tangent: CGPoint) {
                let a = a0 + t / r
                let n = CGPoint(x: cos(a), y: sin(a))
                return (CGPoint(x: ctr.x + r * n.x, y: ctr.y + r * n.y), n,
                        CGPoint(x: -n.y, y: n.x))
            }
            // Clockwise from top-centre: top semicircle
            // (right half), right straight, bottom
            // semicircle, left straight, top semicircle
            // (left half).
            if s < quarter {
                return arcSample(topCtr, -.pi / 2, s)
            }
            s -= quarter
            if s < L {
                return (CGPoint(x: cx + r, y: topCtr.y + s), CGPoint(x: 1, y: 0), CGPoint(x: 0, y: 1))
            }
            s -= L
            if s < 2 * quarter {
                return arcSample(botCtr, 0, s)
            }
            s -= 2 * quarter
            if s < L {
                return (CGPoint(x: cx - r, y: botCtr.y - s), CGPoint(x: -1, y: 0), CGPoint(x: 0, y: -1))
            }
            s -= L
            return arcSample(topCtr, .pi, s)
        }
    }

    /// Which side of the ring a station label sits on,
    /// decided by the dominant component of the outward
    /// normal at the station.
    private enum RingSide { case left, right, top, bottom }

    /// Station-gap indices for the 4 direction arrowheads,
    /// evenly spaced around the ring; with the half-gap
    /// station phase each arrow at arc k × P / n sits at a
    /// gap midpoint (k = 0 is the top centre).
    private func ringArrowIndices(_ n: Int) -> [Int] {
        guard n > 0 else { return [] }
        var out: [Int] = []
        for k in [0, n / 4, n / 2, 3 * n / 4] where k < n && !out.contains(k) {
            out.append(k)
        }
        return out
    }

    /// Stagger row (0/1) for top/bottom ring labels,
    /// alternating by order along the ring; left/right
    /// stations keep 0. Kept out of the GeometryReader
    /// builder closure — a for loop there is a control-
    /// flow statement the ViewBuilder rejects.
    private func ringStaggers(sides: [RingSide]) -> [Int] {
        var staggers = [Int](repeating: 0, count: sides.count)
        var sideCount: [RingSide: Int] = [:]
        for i in sides.indices where sides[i] == .top || sides[i] == .bottom {
            staggers[i] = (sideCount[sides[i]] ?? 0) % 2
            sideCount[sides[i]] = (sideCount[sides[i]] ?? 0) + 1
        }
        return staggers
    }

    /// Transfer bar length; shorter on the top/bottom edges
    /// where vertical room is reserved for two label rows.
    private func ringBarLength(_ count: Int, side: RingSide) -> CGFloat {
        let base = 16 + 8 * CGFloat(count)
        return (side == .top || side == .bottom) ? min(base, 24) : min(base, 40)
    }

    /// Ring layout: stations equally spaced by arc length on
    /// an official-colour capsule (two vertical straights
    /// with semicircular ends, user 2026-12-03), station
    /// gaps straddling the top/bottom centres, names
    /// horizontal outside the ring — left
    /// column right-aligned, right column left-aligned,
    /// top/bottom centred above/below the dot (staggered in
    /// two rows so 45-station names never collide; primary
    /// name only). Interchanges keep the official pictogram
    /// with the banded arrow bar pointing outward under it;
    /// the name starts beyond the bar. Arrowheads on the
    /// ring show the travel direction: 内环 follows data
    /// order (loopRing +1), 外环 reverses it, so they flip
    /// with the picker.
    private func ringDiagram(_ line: TransferEngine.TtLineInfo) -> some View {
        let stations = line.stations
        let n = stations.count
        let lineColor = transferColor(fromHex: line.color)
        let dir = ringOrientation(stations)
        let english = store.engine?.lang == .english
        let fontSize: CGFloat = (n <= 24 ? 13 : n <= 36 ? 12 : 11) - (english ? 1.5 : 0)
        // Ring labels carry the same three lines as the
        // vertical diagram (user 2026-12-02): station name,
        // secondary name (English, or Chinese in English UI),
        // and the transfer line names at interchanges. The
        // secondary/transfer sizes are scaled-down versions
        // of the vertical caption styles so a 45-station ring
        // (Line 10) still fits without the blocks colliding.
        let subSize = max(fontSize * 0.62, 6)
        let trSize = max(fontSize * 0.75, 7)
        let maxBlockH = (fontSize + subSize + trSize) * 1.3
        let staggerStep = max(14, maxBlockH * 0.55)
        let dotSize: CGFloat = n <= 24 ? 15 : n <= 36 ? 13 : 11
        // Interchange pictogram at the dot size, same rule as
        // the vertical diagram (user 2026-12-02).
        let iconSize: CGFloat = dotSize
        // Tangent sign for travel: 内环 = data order, 外环 = reverse.
        let travel: Double = (store.reversed ? -1 : 1) * dir
        return GeometryReader { geo in
            let c = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let capsuleW = geo.size.width * 0.46
            // Reserve above/below for top/bottom labels:
            // transfer bar + gap + one stagger step + the
            // full three-line label block, plus a band at
            // the very top/bottom for the 内环/外环 labels.
            let reserve = 28 + staggerStep + maxBlockH + 4 + 24
            let capsuleH = max(geo.size.height - reserve * 2, capsuleW + 40)
            let ring = RingCapsule(center: c, width: capsuleW, height: capsuleH)
            let P = ring.perimeter
            // Half-gap phase: stations straddle the
            // top/bottom centres like the reference photo,
            // leaving both centres free for the direction
            // arrowheads and the 内环/外环 labels.
            let samples = (0..<n).map {
                ring.sample(CGFloat(dir) * (CGFloat($0) + 0.5) * P / CGFloat(n))
            }
            let sides: [RingSide] = samples.map { sm in
                if abs(sm.normal.x) >= abs(sm.normal.y) {
                    return sm.normal.x >= 0 ? .right : .left
                }
                return sm.normal.y < 0 ? .top : .bottom
            }
            // Stagger row for top/bottom labels (alternate by
            // order along the ring) and label widths from the
            // horizontal gap to same-side, same-row neighbours.
            let staggers = ringStaggers(sides: sides)
            let topWidths: [CGFloat] = (0..<n).map { i in
                guard sides[i] == .top || sides[i] == .bottom else { return 0 }
                var gap = CGFloat.greatestFiniteMagnitude
                for j in 0..<n where j != i && sides[j] == sides[i] && staggers[j] == staggers[i] {
                    gap = min(gap, abs(samples[j].point.x - samples[i].point.x))
                }
                return gap.isFinite ? min(max(gap * 1.84, 36), 170) : 170
            }
            ZStack {
                Capsule()
                    .stroke(lineColor, lineWidth: 7)
                    .frame(width: capsuleW, height: capsuleH)
                    .position(c)
                // Direction arrowheads on the ring, at the
                // station-gap midpoints (top/bottom centres
                // included); they flip with the picker.
                Path { p in
                    for k in ringArrowIndices(n) {
                        let sm = ring.sample(CGFloat(dir) * CGFloat(k) * P / CGFloat(n))
                        let t = CGPoint(x: sm.tangent.x * CGFloat(travel),
                                        y: sm.tangent.y * CGFloat(travel))
                        let u = sm.normal
                        let ctr = sm.point
                        p.move(to: CGPoint(x: ctr.x + t.x * 8, y: ctr.y + t.y * 8))
                        p.addLine(to: CGPoint(x: ctr.x - t.x * 5 + u.x * 6, y: ctr.y - t.y * 5 + u.y * 6))
                        p.addLine(to: CGPoint(x: ctr.x - t.x * 5 - u.x * 6, y: ctr.y - t.y * 5 - u.y * 6))
                        p.closeSubpath()
                    }
                }
                .fill(lineColor)
                .frame(width: geo.size.width, height: geo.size.height)
                // Loop-direction labels (reference photo):
                // 内环 above the top-centre arrowhead, 外环
                // below the bottom-centre one. The labels
                // stay fixed; the arrowheads flip with the
                // picker.
                Text(store.t("ld.inner"))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.primary)
                    .position(CGPoint(x: c.x, y: 12))
                Text(store.t("ld.outer"))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.primary)
                    .position(CGPoint(x: c.x, y: geo.size.height - 12))
                // Transfer bars (under the interchange icons),
                // pointing outward from the dot centre.
                ForEach(Array(stations.enumerated()), id: \.offset) { i, name in
                    let others = store.transferLines(name, excluding: line.key)
                    if !others.isEmpty {
                        let sm = samples[i]
                        let barLen = ringBarLength(others.count, side: sides[i])
                        SegmentedArrowBar(colors: others.map { transferColor(fromHex: $0.color) })
                            .frame(width: barLen, height: 14)
                            .rotationEffect(.radians(atan2(Double(sm.normal.y), Double(sm.normal.x))))
                            .position(CGPoint(x: sm.point.x + sm.normal.x * barLen / 2,
                                              y: sm.point.y + sm.normal.y * barLen / 2))
                    }
                }
                // Dots + horizontal name labels.
                ForEach(Array(stations.enumerated()), id: \.offset) { i, name in
                    ringStation(line: line, name: name, sample: samples[i],
                                side: sides[i], stagger: staggers[i],
                                topWidth: topWidths[i], canvas: geo.size,
                                fontSize: fontSize, subSize: subSize, trSize: trSize,
                                staggerStep: staggerStep,
                                dotSize: dotSize, iconSize: iconSize)
                }
            }
        }
    }

    private func ringStation(line: TransferEngine.TtLineInfo, name: String,
                             sample sm: (point: CGPoint, normal: CGPoint, tangent: CGPoint),
                             side: RingSide, stagger: Int, topWidth: CGFloat,
                             canvas: CGSize,
                             fontSize: CGFloat, subSize: CGFloat, trSize: CGFloat,
                             staggerStep: CGFloat,
                             dotSize: CGFloat, iconSize: CGFloat) -> some View {
        let others = store.transferLines(name, excluding: line.key)
        let isInterchange = !others.isEmpty
        let barLen: CGFloat = isInterchange ? ringBarLength(others.count, side: side) : 0
        // Same label content as the vertical diagram: primary
        // name, secondary name (English / Chinese swapped in
        // English UI), and the merged transfer line names
        // (user 2026-12-02 — the ring used to show only the
        // Chinese name and the coloured bar).
        let labels = store.stationLabels(name)
        let transferText: String? = isInterchange
            ? store.t("ld.transferTo", ["name": mergedLineNames(others)]) : nil
        var blockH = fontSize * 1.3
        if !labels.secondary.isEmpty { blockH += subSize * 1.3 }
        if transferText != nil { blockH += trSize * 1.3 }
        // Label box: outside the dot (or beyond the transfer
        // bar), horizontal on every side.
        let label: (center: CGPoint, width: CGFloat, alignment: Alignment)
        let stackAlignment: HorizontalAlignment
        switch side {
        case .right:
            let x0 = sm.point.x + (isInterchange ? barLen * sm.normal.x + 4 : 10)
            let w = max(canvas.width - x0 - 4, 24)
            label = (CGPoint(x: x0 + w / 2, y: sm.point.y), w, .leading)
            stackAlignment = .leading
        case .left:
            let x1 = sm.point.x - (isInterchange ? barLen * abs(sm.normal.x) + 4 : 10)
            let w = max(x1 - 4, 24)
            label = (CGPoint(x: x1 - w / 2, y: sm.point.y), w, .trailing)
            stackAlignment = .trailing
        case .top:
            let y1 = sm.point.y - (isInterchange ? barLen * abs(sm.normal.y) + 4 : 10)
                - CGFloat(stagger) * staggerStep
            label = (CGPoint(x: sm.point.x, y: y1 - blockH / 2), topWidth, .center)
            stackAlignment = .center
        case .bottom:
            let y0 = sm.point.y + (isInterchange ? barLen * abs(sm.normal.y) + 4 : 10)
                + CGFloat(stagger) * staggerStep
            label = (CGPoint(x: sm.point.x, y: y0 + blockH / 2), topWidth, .center)
            stackAlignment = .center
        }
        return ZStack {
            Button {
                store.bridge?.lineDiagramOpenStation(name)
            } label: {
                // Semibold name, grey secondary, semibold
                // transfer line — the vertical diagram's font
                // set, scaled to ring sizes (font rule kept,
                // user 2026-12-02).
                VStack(alignment: stackAlignment, spacing: 0) {
                    Text(labels.primary)
                        .font(.system(size: fontSize, weight: .semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                    if !labels.secondary.isEmpty {
                        Text(labels.secondary)
                            .font(.system(size: subSize))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                    }
                    if let transferText {
                        Text(transferText)
                            .font(.system(size: trSize, weight: .semibold))
                            .foregroundColor(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                    }
                }
                .frame(width: label.width, height: blockH, alignment: label.alignment)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .position(label.center)
            Button {
                store.bridge?.lineDiagramOpenStation(name)
            } label: {
                Group {
                    if isInterchange {
                        InterchangeIcon()
                            .frame(width: iconSize, height: iconSize)
                    } else {
                        Circle()
                            .fill(colorScheme == .dark ? Color.black : Color.white)
                            .overlay(Circle().stroke(colorScheme == .dark ? Color.white : Color.black, lineWidth: 2))
                            .frame(width: dotSize, height: dotSize)
                    }
                }
                .frame(width: 30, height: 30)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .position(sm.point)
        }
    }

    private func stationRow(line: TransferEngine.TtLineInfo, name: String,
                            isDestination: Bool, isOrigin: Bool) -> some View {
        let labels = store.stationLabels(name)
        let others = store.transferLines(name, excluding: line.key)
        let lineColor = transferColor(fromHex: line.color)
        return Button {
            store.bridge?.lineDiagramOpenStation(name)
        } label: {
            HStack(alignment: .center, spacing: 10) {
                // Station names (left, right-aligned like signage).
                // Semibold name, grey English below (font revert,
                // user 2026-12-02: do not change the fonts).
                VStack(alignment: .trailing, spacing: 1) {
                    Text(labels.primary)
                        .font(.body.weight(.semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if !labels.secondary.isEmpty {
                        Text(labels.secondary)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                }
                .frame(width: 128, alignment: .trailing)

                // Vertical line + dot. The dot column renders
                // ABOVE the transfer bars (user 2026-12-01: the
                // coloured arrow goes under the interchange icon,
                // the icon circle covers it). Segments are drawn
                // explicitly: the line runs only between the two
                // terminus dots — the destination row adds a
                // short segment above its dot ending in the
                // arrowhead (official signage), the origin row
                // stops at its dot. The previous VStack +
                // ∞-height Rectangle column drew a full-height
                // line in every row (stubs past both termini)
                // and put the arrowhead at the origin end on
                // device (user 2026-12-02).
                ZStack {
                    GeometryReader { geo in
                        let cx = geo.size.width / 2
                        let cy = geo.size.height / 2
                        let dotR: CGFloat = !others.isEmpty ? 9
                            : (isDestination || isOrigin ? 11 : 9)
                        let tipY = max(1, cy - dotR - 20)
                        let baseY = tipY + 12
                        ZStack {
                            Path { p in
                                let top = isDestination ? baseY : 0
                                let bottom = isOrigin ? cy : geo.size.height
                                p.move(to: CGPoint(x: cx, y: top))
                                p.addLine(to: CGPoint(x: cx, y: bottom))
                            }
                            .stroke(lineColor, lineWidth: 10)
                            if isDestination {
                                Triangle()
                                    .fill(lineColor)
                                    .frame(width: 16, height: 12)
                                    .position(x: cx, y: tipY + 6)
                            }
                        }
                    }
                    stationDot(isTerminus: isDestination || isOrigin,
                               isInterchange: !others.isEmpty)
                }
                .frame(width: 34)
                .frame(maxHeight: .infinity)
                .zIndex(1)

                // Transfer arrow bar + label (right). One bar
                // only: for multi-line interchanges the bar is
                // split into horizontal colour bands, one per
                // line (user 2026-12-01), and the label merges
                // the lines into one line. The bar starts at the
                // dot's centre (offset back) so it emerges from
                // behind the interchange circle.
                if !others.isEmpty {
                    HStack(spacing: 6) {
                        // Bar height = icon diameter (18) so it
                        // never peeks above/below the pictogram;
                        // proportions match the official sample
                        // (bar ≈ dot diameter tall, ~2.7× long).
                        SegmentedArrowBar(colors: others.map { transferColor(fromHex: $0.color) })
                            .frame(width: CGFloat(36 * others.count + 12), height: 18)
                        // Semibold Chinese, grey English below
                        // (font revert, user 2026-12-02).
                        VStack(alignment: .leading, spacing: 0) {
                            Text(store.t("ld.transferTo", ["name": mergedLineNames(others)]))
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Text("Transfer to \(mergedLineNamesEn(others))")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                    }
                    // Layout x of this section is dotColumn(34) +
                    // spacing(10) right of the dot column's left
                    // edge; shifting back 27 (= 34/2 + 10) puts the
                    // bar's left edge exactly on the dot centre,
                    // under the interchange icon (user rule).
                    .offset(x: -27)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .zIndex(0)
                }
            }
            // Every row must span the full width: without this,
            // normal-station rows (name + dot only, 172pt) get
            // centred by the LazyVStack while interchange rows
            // (transfer bar, maxWidth .infinity) stretch full
            // width, so the vertical line sat at two different
            // x positions and looked broken (user 2026-12-02).
            // Full-width rows keep the fixed 128pt name column
            // and 34pt dot column at the same x on every row.
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
    }

    /// Merged transfer label names: 「10号线/5号线」 in Chinese,
    /// "Line 10 / Line 5" in English (user 2026-12-01).
    private func mergedLineNames(_ others: [LineBadgeInfo]) -> String {
        let names = others.map { store.engine?.lineName($0.name, $0.key) ?? $0.name }
        let sep = (store.engine?.lang == .english) ? " / " : "/"
        return names.joined(separator: sep)
    }

    /// English merged names for the secondary "Transfer to …"
    /// line, which stays English in every UI language (official
    /// signage). BadgeParts.bottom is the badge's English
    /// subtitle ("Line 10", "Fangshan Line", "Capital Airport
    /// Express") — the localized mergedLineNames above leaked
    /// Chinese names into this line (user 2026-12-02).
    private func mergedLineNamesEn(_ others: [LineBadgeInfo]) -> String {
        others.map { store.engine?.badgeParts($0).bottom ?? $0.name }
            .joined(separator: " / ")
    }

    @ViewBuilder
    private func stationDot(isTerminus: Bool, isInterchange: Bool) -> some View {
        if isInterchange {
            // Official interchange pictogram (user-supplied
            // artwork, 2026-12-01): thick black ring, white disc,
            // two curved arrows — drawn natively to match. Same
            // diameter as a normal station dot (user 2026-12-02:
            // 换乘站图标和文字和其他站保持一致）, terminus
            // interchanges included.
            InterchangeIcon()
                .frame(width: 18, height: 18)
        } else {
            let size: CGFloat = isTerminus ? 22 : 18
            Circle()
                .fill(colorScheme == .dark ? Color.black : Color.white)
                .overlay(Circle().stroke(colorScheme == .dark ? Color.white : Color.black, lineWidth: 2))
                .frame(width: size, height: size)
        }
    }
}

/// Official interchange pictogram, transcribed 1:1 from the
/// vector extracted from the user's official-icon photo
/// (~/workspace/bj-line-diagrams/transfer-icon.svg, viewBox
/// 0 0 100 100): white disc r50, black annulus r50/r42.32
/// (even-odd fill, as in the SVG), and two FILLED curved
/// arrows. The previous version stroked thin arcs and did not
/// look like the official icon (user 2026-12-02); every part
/// here is a filled shape with the SVG's own geometry.
struct InterchangeIcon: View {
    var body: some View {
        ZStack {
            Circle().fill(Color.white)
            InterchangeRing()
                .fill(Color.black, style: FillStyle(eoFill: true))
            InterchangeArrows()
                .fill(Color.black)
        }
    }
}

/// Black annulus (SVG path 1): outer circle r50 minus inner
/// circle r42.32, centre (50,50), filled even-odd.
private struct InterchangeRing: Shape {
    func path(in rect: CGRect) -> Path {
        let s = rect.width / 100
        var p = Path()
        p.addEllipse(in: rect)
        let inset = (50 - 42.32) * s
        p.addEllipse(in: rect.insetBy(dx: inset, dy: inset))
        return p
    }
}

/// The two curved arrows (SVG paths 2 and 3, filled black).
/// `arrow1` holds SVG path 2's polygon vertices verbatim in
/// the 100-unit box; path 3 is path 2 rotated 180° about the
/// centre (verified exact against the SVG), so it is generated
/// by rotating the same vertices.
private struct InterchangeArrows: Shape {
    private static let arrow1: [(CGFloat, CGFloat)] = [
        (46.78, 22.90), (50.74, 22.88), (52.95, 23.41), (53.57, 23.80),
        (53.91, 24.28), (54.06, 24.99), (53.96, 25.72), (53.57, 26.34),
        (52.95, 26.77), (49.11, 28.07), (46.98, 29.25), (44.49, 31.24),
        (42.33, 33.59), (40.38, 36.67), (38.39, 41.61), (37.61, 45.92),
        (37.52, 49.26), (37.68, 50.87), (37.92, 51.17), (38.33, 51.28),
        (42.97, 50.01), (44.91, 49.93), (45.54, 50.31), (46.08, 51.01),
        (46.19, 51.74), (46.03, 52.46), (45.73, 52.97), (41.75, 57.14),
        (36.55, 62.23), (32.77, 66.19), (31.64, 66.91), (30.30, 66.89),
        (28.51, 65.53), (16.55, 53.37), (16.13, 52.76), (15.90, 52.05),
        (16.00, 50.88), (16.69, 50.15), (18.16, 49.90), (19.05, 50.02),
        (23.12, 51.22), (23.86, 51.26), (24.24, 51.08), (24.50, 50.58),
        (24.66, 45.42), (24.90, 43.16), (25.67, 39.91), (27.78, 35.19),
        (29.61, 32.41), (33.04, 28.74), (37.00, 25.93), (40.26, 24.31),
        (42.88, 23.56),
    ]

    func path(in rect: CGRect) -> Path {
        let s = rect.width / 100
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * s, y: rect.minY + y * s)
        }
        var p = Path()
        for rotated in [false, true] {
            let pts = Self.arrow1.map { rotated ? (100 - $0.0, 100 - $0.1) : $0 }
            guard let first = pts.first else { continue }
            p.move(to: pt(first.0, first.1))
            for q in pts.dropFirst() { p.addLine(to: pt(q.0, q.1)) }
            p.closeSubpath()
        }
        return p
    }
}

/// Right-pointing arrow bar split into horizontal colour bands,
/// one per connecting line (the signage transfer arrow:
/// rectangle + triangular tip; multi-line interchanges join the
/// bands into a single bar, user 2026-12-01).
private struct SegmentedArrowBar: View {
    let colors: [Color]

    var body: some View {
        GeometryReader { geo in
            let tip: CGFloat = 12
            let bandW = (geo.size.width - tip) / CGFloat(max(colors.count, 1))
            ZStack(alignment: .leading) {
                ForEach(Array(colors.enumerated()), id: \.offset) { i, color in
                    if i == colors.count - 1 {
                        // Last band carries the arrow tip.
                        Path { p in
                            let x0 = bandW * CGFloat(i)
                            p.move(to: CGPoint(x: x0, y: 0))
                            p.addLine(to: CGPoint(x: geo.size.width - tip, y: 0))
                            p.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height / 2))
                            p.addLine(to: CGPoint(x: geo.size.width - tip, y: geo.size.height))
                            p.addLine(to: CGPoint(x: x0, y: geo.size.height))
                            p.closeSubpath()
                        }
                        .fill(color)
                    } else {
                        Rectangle()
                            .fill(color)
                            .frame(width: bandW, height: geo.size.height)
                            .offset(x: bandW * CGFloat(i))
                    }
                }
            }
        }
    }
}

/// Up-pointing arrowhead for the destination end of the line.
private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}
