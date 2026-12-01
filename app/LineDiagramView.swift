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
// interchanges. Rendered natively from the same TransferEngine
// data as the Search tab (routes order, station English names,
// official colours) — no images. Tapping a station opens its
// detail on the Search tab (bridge -> setWebTab + deep link).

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
    /// Selected line (ttLineList key); nil until data loads.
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
                if self.lineKey == nil {
                    self.lineKey = self.engine?.ttLineList().first?.key
                }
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

struct LineDiagramView: View {
    @EnvironmentObject var store: LineDiagramStore
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            linePicker
            directionPicker
            if let line = store.currentLine, store.dataReady {
                banner(line)
                diagram(line)
            } else {
                Spacer()
                ProgressView()
                Spacer()
            }
        }
        .background(colorScheme == .dark ? Color.black : Color.white)
    }

    // MARK: Line picker (horizontal badge chips)

    private var linePicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(store.lines, id: \.key) { ln in
                    Button {
                        store.lineKey = ln.key
                        store.reversed = false
                    } label: {
                        LineBadgeView(
                            parts: store.engine?.badgeParts(lineKey: ln.key, lineName: ln.name)
                                ?? BadgeParts(left: "", top: ln.name, bottom: "", named: true),
                            colorHex: ln.color,
                            textHex: ln.text,
                            locked: store.currentLine?.key == ln.key
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    // MARK: Direction picker

    @ViewBuilder
    private var directionPicker: some View {
        if let line = store.currentLine {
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
            .padding(.bottom, 10)
        }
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

    // MARK: Diagram (destination at top, origin at bottom)

    private func diagram(_ line: TransferEngine.TtLineInfo) -> some View {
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

    private func stationRow(line: TransferEngine.TtLineInfo, name: String,
                            isDestination: Bool, isOrigin: Bool) -> some View {
        let labels = store.stationLabels(name)
        let others = store.transferLines(name, excluding: line.key)
        let lineColor = transferColor(fromHex: line.color)
        return Button {
            store.bridge?.lineDiagramOpenStation(name)
        } label: {
            HStack(alignment: .center, spacing: 10) {
                // Station names (left, right-aligned like signage)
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
                // the icon circle covers it).
                ZStack {
                    VStack(spacing: 0) {
                        if isDestination {
                            Triangle()
                                .fill(lineColor)
                                .frame(width: 16, height: 12)
                        }
                        Rectangle()
                            .fill(lineColor)
                            .frame(width: 10)
                            .frame(maxHeight: .infinity)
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
                        SegmentedArrowBar(colors: others.map { transferColor(fromHex: $0.color) })
                            .frame(width: CGFloat(36 * others.count + 12), height: 20)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(store.t("ld.transferTo", ["name": mergedLineNames(others)]))
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Text("Transfer to \(mergedLineNames(others))")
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

    @ViewBuilder
    private func stationDot(isTerminus: Bool, isInterchange: Bool) -> some View {
        if isInterchange {
            // Official interchange pictogram (user-supplied
            // artwork, 2026-12-01): thick black ring, white disc,
            // two curved arrows — drawn natively to match.
            InterchangeIcon()
                .frame(width: 30, height: 30)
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
