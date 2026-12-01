import UIKit
import SwiftUI
import Combine

// MARK: - Native Search page (搜索 tab -> SwiftUI, SDK 27.2)
//
// Mirrors the web station panel (web/template.html #stationPanel):
// search field + 取消， pick banner (选择出发站/选择到达站） when the
// page was opened as an endpoint picker, count line, station rows
// (name + English/pinyin subtitle) ordered by line order, empty
// state. Matching reuses TransferEngine.filteredStations (name /
// Hant / pinyin / initials — the web 搜索 tab's exact semantics).
//
// Row taps and 取消 keep the web behaviour single-sourced: they call
// the web's goStation / closeStations over the bridge, so the
// endpoint-pick flow (set endpoint -> transfer tab), the map
// locate flow (setTab('map') + locateStation) and the no-coordinate
// error path all run exactly as before; the resulting tabChanged
// posts present/dismiss the native pages.
//
// Note: the OD search history （搜索历史， per-city cap 10) lives on
// the Transfer page in the web UI — the 搜索 tab itself has no
// history list — so none is added here either; the native Transfer
// page already owns it (TransferHistory).

protocol StationsSearchBridge: AnyObject {
    var stationsCurrentCity: String { get }
    var stationsSettingsStore: SettingsStore? { get }
    func stationsEvaluateJS(_ js: String, completion: ((Any?) -> Void)?)
    func stationsGoStation(_ name: String)
    func stationsClose()
}

final class StationsSearchStore: ObservableObject {
    weak var bridge: StationsSearchBridge?

    private(set) var engine: TransferEngine?
    @Published var dataReady = false
    @Published var dataVersion = 0
    private var loadGeneration = 0

    @Published var city: String = "bj"
    @Published var query: String = "" {
        didSet {
            // Same watcher as the timetable page: editing the
            // query while a station detail is open returns to
            // the results list (pickStation keeps it untouched).
            if query != oldValue, station != nil { station = nil }
        }
    }
    /// Web pickFor ('from' / 'to') when opened as an endpoint
    /// picker (web openPick); nil for a plain tab entry.
    @Published var pickFor: String?
    /// Line-first navigation (2026-11-30, user: 汇总为1～燕房线，
    /// 再打开是车站）: nil = line list (or cross-line results
    /// while querying); set = that line's station list.
    @Published var lineKey: String?
    /// Open station detail (timetable merged into Search).
    @Published var station: String?

    private var pendingQuery: String?
    private var pendingStationName: String?
    private var pendingLineName: String?

    func t(_ key: String, _ vars: [String: String] = [:]) -> String {
        if let e = engine { return e.t(key, vars) }
        let lang = bridge?.stationsSettingsStore?.effectiveLanguage ?? .zhHans
        return SettingsStrings.t(key, lang: lang, vars: vars)
    }

    // MARK: Shell sync

    func syncFromShell() {
        guard let bridge = bridge else { return }
        let c = bridge.stationsCurrentCity
        if c != city || engine == nil {
            cityDidChange(c)
        } else {
            syncEngineLang()
        }
        // Adopt the web pick mode (openPick sets pickFor before
        // setTab('stations')).
        bridge.stationsEvaluateJS("window.metroApp ? window.metroApp.pickFor : null") { [weak self] result in
            DispatchQueue.main.async { self?.pickFor = result as? String }
        }
    }

    func syncEngineLang() {
        guard let e = engine, let ss = bridge?.stationsSettingsStore else { return }
        let lang = ss.effectiveLanguage
        if e.lang != lang {
            e.lang = lang
            dataVersion += 1
        }
    }

    private func cityDidChange(_ c: String) {
        city = c
        query = ""
        lineKey = nil
        station = nil
        loadCity(c)
    }

    private func loadCity(_ c: String) {
        dataReady = false
        loadGeneration += 1
        let gen = loadGeneration
        NativeCityDataCache.shared.load(c) { [weak self] data in
            guard let self = self, gen == self.loadGeneration else { return }
            if let data = data {
                let lang = self.bridge?.stationsSettingsStore?.effectiveLanguage ?? .zhHans
                self.engine = TransferEngine(data: data, lang: lang)
                self.dataReady = true
                self.dataVersion += 1
                if let q = self.pendingQuery {
                    self.pendingQuery = nil
                    self.query = q
                }
                if let name = self.pendingStationName {
                    self.pendingStationName = nil
                    self.openStationDeepLink(name)
                }
                if let line = self.pendingLineName {
                    self.pendingLineName = nil
                    self.openLineDeepLink(line)
                }
            } else {
                self.dataReady = false
            }
        }
    }

    /// subwaymotion://diagram fallback: prefill the search with
    /// the unresolved name so the user can pick.
    func applyDeepLinkQuery(_ q: String) {
        if dataReady {
            station = nil
            lineKey = nil
            query = q
        } else {
            pendingQuery = q
        }
    }

    /// subwaymotion://first-train|last-train?station=X (formerly
    /// the timetable tab) — resolve like the web: found opens
    /// the station detail here; not found prefills the search
    /// so the user picks from the filtered list.
    func openStationDeepLink(_ name: String) {
        if dataReady, let e = engine {
            if let st = e.resolveStation(name) {
                station = st.n
                lineKey = nil
            } else {
                station = nil
                lineKey = nil
                query = name
            }
        } else {
            pendingStationName = name
        }
    }

    /// subwaymotion://timetable?line=X (formerly the timetable
    /// tab) — open that line's station list; unresolved names
    /// prefill the search instead.
    func openLineDeepLink(_ name: String) {
        if dataReady, let e = engine {
            let q = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let hit = e.ttLineList().first {
                $0.name.lowercased() == q || $0.key.lowercased() == q
                    || e.lineName($0.name, $0.key).lowercased() == q
            } ?? e.ttLineFiltered(query: name).first
            if let hit = hit {
                lineKey = hit.key
                station = nil
                query = ""
            } else {
                station = nil
                lineKey = nil
                query = name
            }
        } else {
            pendingLineName = name
        }
    }

    // MARK: Line-first picks

    func pickLine(_ key: String) {
        lineKey = key
        station = nil
        query = ""
    }

    func pickStation(_ st: TransferStation) {
        station = st.n
    }

    /// Detail back: return to the line's station list when the
    /// detail was opened from one, else to the list/results.
    func backFromStation() {
        station = nil
    }

    func backToLines() {
        station = nil
        lineKey = nil
        query = ""
    }
}

// MARK: - View

/// Push routes for the search stack. The stack path is derived
/// from the store (lineKey -> station), so every existing state
/// change (row taps, deep links, city switch) drives real
/// NavigationStack pushes/pops — and the system interactive
/// pop gesture (left-edge swipe back) works on the pushed
/// pages. Before this, the line/station levels were in-place
/// state switches at stack depth 1, so there was nothing to
/// pop and swipe-back did nothing.
enum SearchRoute: Hashable {
    case line(String)
    case station(String)
}

/// Owns the NavigationStack so the path binding re-evaluates
/// whenever the store's lineKey/station change.
struct StationsSearchRootView: View {
    @EnvironmentObject var store: StationsSearchStore

    var body: some View {
        NavigationStack(path: pathBinding) { StationsSearchHomeView() }
    }

    private var pathBinding: Binding<[SearchRoute]> {
        Binding(
            get: {
                var p: [SearchRoute] = []
                if let k = store.lineKey { p.append(.line(k)) }
                if let s = store.station { p.append(.station(s)) }
                return p
            },
            set: { newPath in
                // System pop (swipe back / back button) shrinks
                // the path — mirror it into the store.
                var newLine: String? = nil
                var newStation: String? = nil
                for r in newPath {
                    switch r {
                    case .line(let k): newLine = k
                    case .station(let s): newStation = s
                    }
                }
                if store.lineKey != newLine { store.lineKey = newLine }
                if store.station != newStation { store.station = newStation }
            })
    }
}

struct StationsSearchHomeView: View {
    @EnvironmentObject var store: StationsSearchStore
    @Environment(\.colorScheme) private var colorScheme

    private var pageBackground: Color {
        colorScheme == .dark ? .black : .white
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if store.dataReady, let e = store.engine {
                content(engine: e)
            } else {
                Spacer()
                ProgressView()
                Spacer()
            }
        }
        .background(pageBackground)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: SearchRoute.self) { route in
            if let e = store.engine {
                switch route {
                case .line(let key):
                    lineStations(engine: e, lineKey: key)
                case .station(let name):
                    StationsStationDetailView(engine: e, station: name)
                }
            } else {
                ProgressView()
            }
        }
    }

    // Web .sp-head: search pill + 取消.
    private var header: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField(store.t("search.ph"), text: $store.query)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .submitLabel(.search)
                if !store.query.isEmpty {
                    Button {
                        store.query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .modifier(NativeGlassSearchFieldBackground())
            Button(store.t("search.cancel")) {
                store.bridge?.stationsClose()
            }
            .modifier(NativeGlassCapsuleButtonStyle())
            .foregroundColor(.accentColor)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private func content(engine e: TransferEngine) -> some View {
        VStack(spacing: 0) {
            if let pick = store.pickFor {
                Text(pick == "from" ? store.t("search.pickFrom") : store.t("search.pickTo"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.accentColor)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
            }
            // Root level only: the line-stations and station
            // detail levels are NavigationStack pushes now
            // (SearchRoute), so swipe-back works there.
            if !store.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                searchResults(engine: e)
            } else {
                lineList(engine: e)
            }
        }
    }

    // MARK: Line list (default state, 1号线～燕房线 order)

    private func lineList(engine e: TransferEngine) -> some View {
        let lines = e.ttLineList()
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                Text(store.t("tt.totalLines", ["n": String(lines.count)]))
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                ForEach(lines, id: \.key) { ln in
                    Button {
                        store.pickLine(ln.key)
                    } label: {
                        HStack(spacing: 10) {
                            LineBadgeView(parts: e.badgeParts(lineKey: ln.key, lineName: ln.name),
                                          colorHex: ln.color, textHex: ln.text)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(e.lineName(ln.name, ln.key))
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
    }

    // MARK: One line's stations (station order + first/last summary)

    private func lineStations(engine e: TransferEngine, lineKey: String) -> some View {
        let info = e.ttLineList().first(where: { $0.key == lineKey })
        let stations = (info?.stations ?? []).compactMap { e.data.stationByName[$0] }
        return VStack(spacing: 0) {
            HStack(spacing: 8) {
                // System back button + swipe-back (pushed page);
                // no custom chevron — hiding the system back
                // button would kill the interactive pop gesture.
                if let info = info {
                    LineBadgeView(parts: e.badgeParts(lineKey: info.key, lineName: info.name),
                                  colorHex: info.color, textHex: info.text)
                }
                Text(store.t("tt.stations", ["n": String(stations.count)]))
                    .font(.footnote)
                    .foregroundColor(.secondary)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(stations, id: \.n) { st in
                        stationRow(engine: e, st: st, lineKey: lineKey)
                    }
                }
                .padding(.bottom, 24)
            }
        }
        .background(pageBackground)
        .navigationTitle(info.map { e.lineName($0.name, $0.key) } ?? "")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Cross-line station search (query non-empty)

    private func searchResults(engine e: TransferEngine) -> some View {
        let list = e.filteredStations(query: store.query)
        return VStack(spacing: 0) {
            Text(store.t("search.found", ["n": String(list.count)]))
                .font(.footnote)
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(list, id: \.n) { st in
                        stationRow(engine: e, st: st, lineKey: nil)
                    }
                    if list.isEmpty {
                        Text(store.t("search.empty"))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 24)
                    }
                }
                .padding(.bottom, 24)
            }
        }
    }

    @ViewBuilder
    private func stationRow(engine e: TransferEngine, st: TransferStation, lineKey: String?) -> some View {
        Button {
            store.pickStation(st)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(e.stName(st))
                    .font(.body)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                let sub = e.stSub(st)
                if !sub.isEmpty {
                    Text(sub)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                if let lineKey = lineKey {
                    let summary = firstLastSummary(engine: e, station: st.n, lineKey: lineKey)
                    if !summary.isEmpty {
                        Text(summary)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        Divider().padding(.leading, 16)
    }

    /// Compact "往X 首05:35 末23:25 · 往Y 首.. 末.." for one line
    /// at one station (bundled timetable, same data as detail).
    private func firstLastSummary(engine e: TransferEngine, station: String, lineKey: String) -> String {
        let dirs = e.data.timetable[station]?[lineKey] ?? []
        let parts = dirs.compactMap { d -> String? in
            guard d.first != nil || d.last != nil else { return nil }
            return "\(store.t("tt.to", ["d": e.stNameStr(d.dir)])) \(store.t("tt.first")) \(d.first ?? "—") \(store.t("tt.last")) \(d.last ?? "—")"
        }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Station detail (timetable merged into Search)
//
// Same content as the former timetable tab's station detail
// (per-line first/last, operating badge, next-train estimates,
// last-train countdown, reserved structures, notes), driven by
// the NativeTabData engine helpers; the original goStation
// behaviour stays as the action button at the top (pick mode:
// set the endpoint; plain mode: locate on the map).

struct StationsStationDetailView: View {
    @EnvironmentObject var store: StationsSearchStore
    @Environment(\.colorScheme) private var colorScheme
    let engine: TransferEngine
    let station: String

    var body: some View {
        // 1-second tick: last-train countdown + next-train minutes.
        TimelineView(.periodic(from: Date(), by: 1)) { context in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    actionButton
                    // Countdown only in the last 20 minutes before
                    // the soonest last train (user 2026-12-01).
                    if let cd = engine.nextLast(station: station, now: context.date), cd.seconds <= 1200 {
                        Text("\(store.t("tt.countdown")) · \(store.t("tt.countdownTo", ["d": engine.stNameStr(cd.dir), "t": cd.text]))")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.orange)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 10)
                    }
                    ForEach(engine.stationLines(station), id: \.key) { ln in
                        stationLineBlock(line: ln, now: context.date)
                    }
                    reservedSection
                    noteText
                }
                .padding(.bottom, 24)
            }
        }
        // System back button + swipe-back (pushed page); the
        // station name moves into the nav bar title — hiding
        // the system back button would kill the pop gesture.
        .background(colorScheme == .dark ? Color.black : Color.white)
        .navigationTitle(engine.stNameStr(station))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The original row-tap behaviour, kept as an explicit
    /// action: pick mode sets the transfer endpoint, plain
    /// mode locates the station on the map (web goStation).
    private var actionButton: some View {
        Button {
            store.bridge?.stationsGoStation(station)
        } label: {
            Text(store.pickFor == "from" ? store.t("map.setFrom")
                 : store.pickFor == "to" ? store.t("map.setTo")
                 : store.t("search.viewOnMap"))
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 12)
    }

    private func stationLineBlock(line ln: LineBadgeInfo, now: Date) -> some View {
        let dirs = engine.data.timetable[station]?[ln.key] ?? []
        return VStack(alignment: .leading, spacing: 6) {
            LineBadgeView(parts: engine.badgeParts(ln), colorHex: ln.color, textHex: ln.text)
            if dirs.isEmpty {
                Text(store.t("tt.nodata"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            } else {
                ForEach(dirs, id: \.dir) { d in
                    StationsDirRow(engine: engine, station: station,
                                   lineKey: ln.key, dir: d, now: now)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    // Beijing reserved structures at this station (same as the
    // former timetable detail).
    @ViewBuilder
    private var reservedSection: some View {
        if store.city == "bj" {
            let entries = ReservedStore.seedEntries.filter { $0.station == station }
            if !entries.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text(store.t("rsv.section"))
                        .font(.headline)
                    ForEach(entries, id: \.self) { e in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 4) {
                                ForEach(engine.reservedChips(for: e), id: \.name) { chip in
                                    LineBadgeView(parts: engine.badgeParts(chip),
                                                  colorHex: chip.color, textHex: chip.text)
                                }
                                if let r = e.reserved, !r.isEmpty {
                                    Text(r)
                                        .font(.caption.weight(.semibold))
                                        .foregroundColor(.secondary)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 3)
                                        .background(Color(uiColor: .systemGray5),
                                                    in: RoundedRectangle(cornerRadius: 6))
                                }
                            }
                            if let loc = e.location, !loc.isEmpty {
                                Text("\(store.t("rsv.location"))：\(loc)")
                                    .font(.footnote)
                                    .foregroundColor(.secondary)
                            }
                            if let st = e.status, !st.isEmpty {
                                Text("\(store.t("rsv.status"))：\(st)")
                                    .font(.footnote)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
        }
    }

    private var noteText: some View {
        var s = store.t("tt.note")
        let cityNotes = ["sy", "hb", "dl", "cq", "cc", "cd", "qd", "sjz", "wx"]
        if cityNotes.contains(store.city) {
            s += store.t("tt.note." + store.city)
        }
        // Beijing stations with the harvested full-day table
        // show real next-train times, not the grid estimate.
        if store.city == "bj", engine.hasFullTimetable(station: station) {
            s += store.t("tt.nextNote.bjFull")
        } else {
            s += store.t("tt.nextNote")
        }
        s += store.t("tt.nextNote.event")
        return Text(s)
            .font(.footnote)
            .foregroundColor(.secondary)
            .padding(.horizontal, 16)
            .padding(.top, 12)
    }
}

// MARK: Direction row (first/last + operating badge + next trains)

struct StationsDirRow: View {
    @EnvironmentObject var store: StationsSearchStore
    @Environment(\.colorScheme) private var colorScheme
    let engine: TransferEngine
    let station: String
    let lineKey: String
    let dir: TimetableDir
    let now: Date
    /// Full-day table day-type picker (Beijing full table only);
    /// nil = follow today's service-day type.
    @State private var fullWeekend: Bool?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Text(store.t("tt.to", ["d": engine.stNameStr(dir.dir)]))
                    .font(.subheadline.weight(.semibold))
                if dir.first != nil || dir.last != nil {
                    Text("\(store.t("tt.first")) \(dir.first ?? "—")  \(store.t("tt.last")) \(dir.last ?? "—")")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    opBadge
                } else {
                    Text(store.t("tt.terminus"))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }
            if let nt = engine.nextTrains(station: station, line: lineKey,
                                          dir: dir, now: now) {
                Text(nextText(nt))
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
            fullDaySection
        }
    }

    /// Full-day departures (Beijing harvested table): collapsed
    /// by default, 工作日/双休日 switchable, 区间车 minutes
    /// marked with *. Only directions with a full table show it.
    @ViewBuilder
    private var fullDaySection: some View {
        let weekend = fullWeekend ?? engine.fullIsWeekend(now: now)
        if let table = engine.fullDayTable(station: station, line: lineKey,
                                           dir: dir.dir, weekend: weekend) {
            DisclosureGroup {
                VStack(alignment: .leading, spacing: 6) {
                    Picker("", selection: Binding(
                        get: { weekend },
                        set: { fullWeekend = $0 })) {
                        Text(store.t("tt.weekday")).tag(false)
                        Text(store.t("tt.weekend")).tag(true)
                    }
                    .pickerStyle(.segmented)
                    ForEach(table.byHour, id: \.hour) { row in
                        Text(fullHourLine(row: row, short: table.short))
                            .font(.caption.monospacedDigit())
                            .foregroundColor(.secondary)
                    }
                    Text(store.t("tt.shortNote"))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                .padding(.top, 4)
            } label: {
                Text(store.t("tt.fullTable"))
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(.accentColor)
            }
        }
    }

    private func fullHourLine(row: (hour: Int, minutes: [Int]),
                              short: Set<Int>) -> String {
        let mins = row.minutes.map { m -> String in
            let s = String(format: "%02d", m)
            return short.contains(row.hour * 60 + m) ? s + "*" : s
        }
        return String(format: "%02d", row.hour) + "  " + mins.joined(separator: " ")
    }

    @ViewBuilder
    private var opBadge: some View {
        let s = engine.opStatus(dir, now: now)
        if !s.label.isEmpty {
            Text(s.label)
                .font(.caption2.weight(.semibold))
                .foregroundColor(opColors(s).fg)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(opColors(s).bg, in: RoundedRectangle(cornerRadius: 6))
        }
    }

    // Same operating-badge colours as the former timetable page.
    private func opColors(_ s: TransferEngine.OpStatus) -> (bg: Color, fg: Color) {
        let dark = colorScheme == .dark
        if s.last {
            return dark
                ? (Color(red: 1.0, green: 159.0 / 255.0, blue: 10.0 / 255.0).opacity(0.28),
                   Color(red: 1.0, green: 179.0 / 255.0, blue: 64.0 / 255.0))
                : (Color(red: 1.0, green: 241.0 / 255.0, blue: 222.0 / 255.0),
                   Color(red: 178.0 / 255.0, green: 94.0 / 255.0, blue: 0.0))
        }
        if s.running == true {
            return dark
                ? (Color(red: 46.0 / 255.0, green: 160.0 / 255.0, blue: 67.0 / 255.0).opacity(0.25),
                   Color(red: 126.0 / 255.0, green: 226.0 / 255.0, blue: 160.0 / 255.0))
                : (Color(red: 230.0 / 255.0, green: 244.0 / 255.0, blue: 234.0 / 255.0),
                   Color(red: 26.0 / 255.0, green: 127.0 / 255.0, blue: 55.0 / 255.0))
        }
        return dark
            ? (Color(red: 220.0 / 255.0, green: 60.0 / 255.0, blue: 60.0 / 255.0).opacity(0.25),
               Color(red: 1.0, green: 138.0 / 255.0, blue: 149.0 / 255.0))
            : (Color(red: 253.0 / 255.0, green: 236.0 / 255.0, blue: 234.0 / 255.0),
               Color(red: 204.0 / 255.0, green: 0.0, blue: 0.0))
    }

    private func nextText(_ nt: TransferEngine.NextTrainsResult) -> String {
        switch nt.kind {
        case .before:
            return "\(store.t("tt.first")) \(nt.first) · \(store.t("tt.nextInFirst", ["n": String(nt.mins)]))"
        case .over:
            return "\(store.t("tr.op.over")) · \(store.t("tt.last")) \(nt.last)"
        case .run:
            let parts = nt.items.map { it -> String in
                var s = it.time
                if it.est { s += "（\(store.t("tt.est"))）" }
                if it.short { s += "（\(store.t("tt.shortRoute"))）" }
                if it.last { s += "（\(store.t("tr.op.last"))）" }
                s += " · " + (it.mins == 0 ? store.t("tt.soon") : store.t("tt.nextIn", ["n": String(it.mins)]))
                return s
            }
            return store.t("tt.next") + " " + parts.joined(separator: "，")
        }
    }
}
