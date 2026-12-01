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
                    .offset(x: -17)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .zIndex(0)
                }
            }
            .frame(minHeight: 64)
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

/// Official interchange pictogram: black ring + white disc + two
/// curved arrows (geometry matched to the signage artwork in
/// ~/workspace/bj-line-diagrams: ring r46 stroke 7, arcs r23.9
/// with arrowheads, in a 100-unit box).
struct InterchangeIcon: View {
    var body: some View {
        ZStack {
            Circle().fill(Color.white)
            InterchangeGlyph()
                .stroke(Color.black, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
            Circle().stroke(Color.black, lineWidth: 2.2)
        }
    }
}

private struct InterchangeGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let s = rect.width / 100
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * s, y: rect.minY + y * s)
        }
        let c = p(50, 50)
        var path = Path()
        // Top arc (left point over the top to the right point),
        // arrowhead at the right end pointing up.
        path.addArc(center: c, radius: 23.9 * s,
                    startAngle: .degrees(199.7), endAngle: .degrees(340.3),
                    clockwise: true)
        path.move(to: p(72.5, 41.9)); path.addLine(to: p(60.0, 31.8))
        path.move(to: p(72.5, 41.9)); path.addLine(to: p(75.5, 26.1))
        // Bottom arc (right point under the bottom to the left
        // point), arrowhead at the left end pointing down.
        path.addArc(center: c, radius: 23.9 * s,
                    startAngle: .degrees(19.7), endAngle: .degrees(160.3),
                    clockwise: true)
        path.move(to: p(27.5, 58.1)); path.addLine(to: p(40.0, 68.2))
        path.move(to: p(27.5, 58.1)); path.addLine(to: p(24.5, 73.9))
        return path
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
