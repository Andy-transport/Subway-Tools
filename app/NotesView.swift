import UIKit
import SwiftUI
import Combine

// MARK: - Notes （备忘录）: saved via-station trip chains
//
// User spec (2026-12-03): a station-chain editor —
// 起点 → 途径站（可多个）→ 终点 — plus a 搜索行程 button
// that plans leg by leg with the existing TransferEngine
// (the route must pass through every input station in
// order) and merges the result (total time / fare /
// per-leg detail, route-detail styling). Chains are saved
// locally (UserDefaults, never uploaded); the page lists
// the current city's saved chains — tap to re-search,
// delete to remove. City name sits top-left. Station
// picking reuses the Transfer page's suggestion semantics
// (engine.suggestList / filteredStations + badge rows).

protocol NotesBridge: AnyObject {
    var notesCurrentCity: String { get }
    var notesSettingsStore: SettingsStore? { get }
    func notesAccentColor() -> UIColor
}

struct NoteChain: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var city: String
    var stations: [String]
    var createdAt: Date = Date()
}

struct NotePlanResult {
    var legs: [RouteOption]
    var merged: RouteOption
}

/// History presentation (user 2026-12-03, Apple Notes
/// style): two-column card gallery or time-grouped list.
enum NotesHistoryMode: String {
    case gallery
    case list
}

final class NotesStore: ObservableObject {
    weak var bridge: NotesBridge?

    private(set) var engine: TransferEngine?
    @Published var dataReady = false
    @Published var dataVersion = 0
    private var loadGeneration = 0

    @Published var city: String = "bj"
    @Published var accentColor: UIColor = .systemBlue
    /// All saved chains (every city); display filters by city.
    @Published var chains: [NoteChain] = []
    /// Editor slots: canonical station names, nil = unpicked.
    /// Always at least [start, end]; vias sit between.
    @Published var slots: [String?] = [nil, nil]
    @Published var result: NotePlanResult?
    @Published var errorText: String = ""
    /// Editor screen vs history screen (gallery/list).
    @Published var editing = false
    /// Gallery / list history presentation; remembered.
    @Published var historyMode: NotesHistoryMode = .gallery {
        didSet { UserDefaults.standard.set(historyMode.rawValue, forKey: "metro-notes-history-mode") }
    }
    /// History filter text (floating search button).
    @Published var historyQuery: String = ""
    /// Multi-select mode (menu 选择）: batch delete.
    @Published var selecting = false
    @Published var selectedIDs: Set<UUID> = []
    /// Per-leg pinned boarding line (leg index → line key),
    /// Transfer-page lock semantics. Cleared whenever the
    /// chain changes.
    @Published var legPins: [Int: String] = [:]

    private static let chainsKey = "metro-note-chains"

    init() {
        if let raw = UserDefaults.standard.string(forKey: "metro-notes-history-mode"),
           let m = NotesHistoryMode(rawValue: raw) {
            historyMode = m
        }
        loadChains()
    }

    func t(_ key: String, _ vars: [String: String] = [:]) -> String {
        if let e = engine { return e.t(key, vars) }
        let lang = bridge?.notesSettingsStore?.effectiveLanguage ?? .zhHans
        return SettingsStrings.t(key, lang: lang, vars: vars)
    }

    var cityName: String {
        let lang = engine?.lang ?? bridge?.notesSettingsStore?.effectiveLanguage ?? .zhHans
        return SettingsData.cityName(city, lang: lang)
    }

    var cityChains: [NoteChain] {
        chains.filter { $0.city == city }
    }

    /// City chains narrowed by the history search field
    /// (canonical or display station name contains query).
    var filteredChains: [NoteChain] {
        let q = historyQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return cityChains }
        return cityChains.filter { chain in
            chain.stations.contains {
                $0.lowercased().contains(q)
                    || (engine?.stNameStr($0).lowercased().contains(q) ?? false)
            }
        }
    }

    /// Time groups for the list presentation (Apple Notes
    /// buckets): today / yesterday / previous 7 days /
    /// previous 30 days / earlier. Keys are string-table
    /// keys; empty groups are dropped.
    var groupedChains: [(String, [NoteChain])] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        var buckets: [(String, [NoteChain])] = [
            ("notes.today", []), ("notes.yesterday", []),
            ("notes.past7", []), ("notes.past30", []), ("notes.earlier", []),
        ]
        for chain in filteredChains {
            let day = cal.startOfDay(for: chain.createdAt)
            let diff = cal.dateComponents([.day], from: day, to: today).day ?? 0
            let idx = diff <= 0 ? 0 : diff == 1 ? 1 : diff <= 7 ? 2 : diff <= 30 ? 3 : 4
            buckets[idx].1.append(chain)
        }
        return buckets.filter { !$0.1.isEmpty }
    }

    func toggleHistoryMode() {
        historyMode = historyMode == .gallery ? .list : .gallery
    }

    /// Floating compose button: fresh editor.
    func newChain() {
        slots = [nil, nil]
        result = nil
        errorText = ""
        legPins = [:]
        editing = true
    }

    func closeEditor() {
        editing = false
    }

    // MARK: Multi-select (batch delete)

    func enterSelectMode() {
        selecting = true
        selectedIDs = []
    }

    func exitSelectMode() {
        selecting = false
        selectedIDs = []
    }

    func toggleSelect(_ chain: NoteChain) {
        if selectedIDs.contains(chain.id) {
            selectedIDs.remove(chain.id)
        } else {
            selectedIDs.insert(chain.id)
        }
    }

    func deleteSelected() {
        chains.removeAll { selectedIDs.contains($0.id) }
        persistChains()
        exitSelectMode()
    }

    // MARK: Shell sync (same contract as LineDiagramStore)

    func syncFromShell() {
        guard let bridge = bridge else { return }
        accentColor = bridge.notesAccentColor()
        let c = bridge.notesCurrentCity
        if c != city || engine == nil {
            cityDidChange(c)
        } else {
            syncEngineLang()
        }
    }

    func syncEngineLang() {
        guard let e = engine, let ss = bridge?.notesSettingsStore else { return }
        let lang = ss.effectiveLanguage
        if e.lang != lang {
            e.lang = lang
            dataVersion += 1
        }
    }

    private func cityDidChange(_ c: String) {
        city = c
        slots = [nil, nil]
        result = nil
        errorText = ""
        loadCity(c)
    }

    private func loadCity(_ c: String) {
        dataReady = false
        loadGeneration += 1
        let gen = loadGeneration
        NativeCityDataCache.shared.load(c) { [weak self] data in
            guard let self = self, gen == self.loadGeneration else { return }
            if let data = data {
                let lang = self.bridge?.notesSettingsStore?.effectiveLanguage ?? .zhHans
                self.engine = TransferEngine(data: data, lang: lang)
                self.dataReady = true
                self.dataVersion += 1
            } else {
                self.dataReady = false
            }
        }
    }

    // MARK: Persistence (local only)

    private func loadChains() {
        guard let data = UserDefaults.standard.data(forKey: Self.chainsKey),
              let decoded = try? JSONDecoder().decode([NoteChain].self, from: data) else { return }
        chains = decoded
    }

    private func persistChains() {
        if let data = try? JSONEncoder().encode(chains) {
            UserDefaults.standard.set(data, forKey: Self.chainsKey)
        }
    }

    // MARK: Editor ops

    private func edited() {
        result = nil
        errorText = ""
        legPins = [:]
    }

    func setSlot(_ index: Int, station: String?) {
        guard slots.indices.contains(index) else { return }
        slots[index] = station
        edited()
    }

    func addVia() {
        slots.insert(nil, at: max(1, slots.count - 1))
        edited()
    }

    func removeSlot(at index: Int) {
        guard slots.count > 2, slots.indices.contains(index) else { return }
        slots.remove(at: index)
        edited()
    }

    func moveSlot(at index: Int, by delta: Int) {
        let target = index + delta
        guard slots.indices.contains(index), slots.indices.contains(target) else { return }
        slots.swapAt(index, target)
        edited()
    }

    // MARK: Planning

    /// Validated station names, or nil with errorText set.
    private func validatedNames() -> [String]? {
        let names = slots.compactMap { $0 }
        guard names.count == slots.count, names.count >= 2 else {
            errorText = t("notes.errIncomplete")
            return nil
        }
        for i in 1..<names.count where names[i] == names[i - 1] {
            errorText = t("notes.errSame")
            return nil
        }
        return names
    }

    /// Plan leg by leg in chain order (each leg departs when
    /// the previous arrives) and merge. Every leg takes the
    /// NEAREST route (fewest minutes, then fewest transfers,
    /// then shortest km) so the total is minimal; a leg with
    /// a pinned boarding line (legPins, like the Transfer
    /// page's locked line) takes the nearest route that
    /// boards on that line.
    func searchTrip() {
        guard let e = engine, dataReady else { return }
        errorText = ""
        guard let names = validatedNames() else {
            result = nil
            return
        }
        func nearer(_ a: RouteOption, _ b: RouteOption) -> Bool {
            if a.minutes != b.minutes { return a.minutes < b.minutes }
            if a.transfers != b.transfers { return a.transfers < b.transfers }
            return (a.km ?? .greatestFiniteMagnitude) < (b.km ?? .greatestFiniteMagnitude)
        }
        var legs: [RouteOption] = []
        var depart: String? = nil
        for i in 0..<(names.count - 1) {
            e.departTime = depart
            let pin = legPins[i]
            e.fromLineKey = pin
            e.toLineKey = nil
            let list = e.findRoutes(fromName: names[i], toName: names[i + 1])
            let picked: RouteOption?
            if pin != nil {
                picked = list.filter { $0.pinMatch }.min(by: nearer)
            } else {
                picked = list.min(by: nearer)
            }
            guard let leg = picked else {
                e.departTime = nil
                e.fromLineKey = nil
                if let pin = pin {
                    errorText = t("notes.errPinNoRoute",
                                  ["line": e.lineName(e.lineNameByKey(pin), pin)])
                } else {
                    errorText = t("notes.errNoRoute",
                                  ["a": e.stNameStr(names[i]), "b": e.stNameStr(names[i + 1])])
                }
                result = nil
                return
            }
            legs.append(leg)
            depart = leg.arrive
        }
        e.departTime = nil
        e.fromLineKey = nil
        result = NotePlanResult(legs: legs, merged: Self.merge(legs))
    }

    private static func merge(_ legs: [RouteOption]) -> RouteOption {
        var m = RouteOption()
        m.segments = legs.flatMap { $0.segments }
        m.minutes = legs.reduce(0) { $0 + $1.minutes }
        m.stops = legs.reduce(0) { $0 + $1.stops }
        var transfers = legs.reduce(0) { $0 + $1.transfers }
        for i in 1..<legs.count {
            // A via where the line changes counts as a transfer.
            if let a = legs[i - 1].segments.last, let b = legs[i].segments.first,
               a.line != b.line {
                transfers += 1
            }
        }
        m.transfers = transfers
        if legs.allSatisfy({ $0.fare != nil }) {
            m.fare = legs.reduce(0) { $0 + ($1.fare ?? 0) }
        }
        if legs.allSatisfy({ $0.km != nil }) {
            m.km = legs.reduce(0.0) { $0 + ($1.km ?? 0) }
        }
        m.depart = legs.first?.depart ?? ""
        m.arrive = legs.last?.arrive ?? ""
        var stations: [String] = []
        for leg in legs {
            for s in leg.stations where stations.last != s {
                stations.append(s)
            }
        }
        m.stations = stations
        m.hasVirtual = legs.contains { $0.hasVirtual }
        return m
    }

    // MARK: Saved chains

    func saveCurrentChain() {
        errorText = ""
        guard let names = validatedNames() else { return }
        if chains.contains(where: { $0.city == city && $0.stations == names }) { return }
        chains.insert(NoteChain(city: city, stations: names), at: 0)
        persistChains()
    }

    func deleteChain(_ chain: NoteChain) {
        chains.removeAll { $0.id == chain.id }
        selectedIDs.remove(chain.id)
        persistChains()
    }

    func loadChain(_ chain: NoteChain) {
        slots = chain.stations.map { Optional($0) }
        result = nil
        errorText = ""
        legPins = [:]
        editing = true
        searchTrip()
    }

    /// Pin/unpin a leg's boarding line (Transfer-page lock
    /// semantics) and re-plan the whole chain.
    func toggleLegPin(leg: Int, lineKey: String) {
        if legPins[leg] == lineKey {
            legPins.removeValue(forKey: leg)
        } else {
            legPins[leg] = lineKey
        }
        searchTrip()
    }
}

// MARK: - Root view

struct NotesRootView: View {
    @EnvironmentObject var store: NotesStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var pickingSlot: Int?
    @State private var searchActive = false

    private var pageBackground: Color {
        colorScheme == .dark ? .black : .white
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            if store.editing {
                editorScreen
            } else {
                historyScreen
            }
            if !store.editing {
                floatingButtons
            }
        }
        .background(pageBackground)
        .sheet(isPresented: pickerPresented) {
            NotesStationPickerView { name in
                if let i = pickingSlot {
                    store.setSlot(i, station: name)
                }
                pickingSlot = nil
            }
            .environmentObject(store)
        }
    }

    private var pickerPresented: Binding<Bool> {
        Binding(
            get: { pickingSlot != nil },
            set: { if !$0 { pickingSlot = nil } })
    }

    // MARK: Editor screen

    private var editorScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                editorHeader
                if store.dataReady, store.engine != nil {
                    editorCard
                    actionButtons
                    if !store.errorText.isEmpty {
                        Text(store.errorText)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.red)
                    }
                    if let result = store.result, let e = store.engine {
                        resultSection(result, e)
                    }
                } else {
                    HStack {
                        Spacer()
                        ProgressView()
                        Spacer()
                    }
                    .padding(.vertical, 40)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
    }

    private var editorHeader: some View {
        HStack(spacing: 10) {
            Button {
                store.closeEditor()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.body.weight(.semibold))
            }
            .modifier(NativeGlassCircleButtonStyle())
            .foregroundColor(.accentColor)
            .accessibilityLabel(store.t("more.back"))
            Text(store.cityName)
                .font(.title2.weight(.bold))
                .foregroundColor(.primary)
            Spacer()
        }
    }

    // MARK: History screen (gallery / list)

    private var historyScreen: some View {
        VStack(spacing: 0) {
            historyHeader
            if searchActive {
                historySearchField
            }
            if store.filteredChains.isEmpty {
                emptyHistoryText
                Spacer()
            } else if store.historyMode == .gallery {
                galleryView
            } else {
                historyList
            }
        }
    }

    // City name top-left (user spec). Top-right circular button opens a
    // menu (Apple Notes style): 网格/列表 with checkmark + 选择
    // (multi-select batch delete). In select mode the header shows the
    // selection count and a 完成 button instead.
    private var historyHeader: some View {
        HStack(spacing: 10) {
            if store.selecting {
                Text(store.t("notes.selectedCount", ["n": String(store.selectedIDs.count)]))
                    .font(.headline)
                    .foregroundColor(.primary)
                Spacer()
                Button(store.t("native.finish")) {
                    store.exitSelectMode()
                }
                .modifier(NativeGlassCapsuleButtonStyle())
                .foregroundColor(.accentColor)
            } else {
                Text(store.cityName)
                    .font(.title2.weight(.bold))
                    .foregroundColor(.primary)
                Spacer()
                Menu {
                    Picker("", selection: $store.historyMode) {
                        Label(store.t("notes.grid"), systemImage: "square.grid.2x2")
                            .tag(NotesHistoryMode.gallery)
                        Label(store.t("notes.list"), systemImage: "list.bullet")
                            .tag(NotesHistoryMode.list)
                    }
                    Divider()
                    Button {
                        store.enterSelectMode()
                    } label: {
                        Label(store.t("notes.select"), systemImage: "checkmark.circle")
                    }
                } label: {
                    Image(systemName: "line.3.horizontal.decrease")
                        .font(.body.weight(.semibold))
                        .frame(width: 28, height: 28)
                }
                .modifier(NativeGlassCircleButtonStyle())
                .foregroundColor(.primary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    private var historySearchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.secondary)
            TextField(store.t("notes.searchPh"), text: $store.historyQuery)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
            if !store.historyQuery.isEmpty {
                Button {
                    store.historyQuery = ""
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
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private var emptyHistoryText: some View {
        Text(store.cityChains.isEmpty ? store.t("notes.emptySaved") : store.t("notes.noMatch"))
            .font(.subheadline)
            .foregroundColor(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.top, 40)
    }

    // Floating buttons (Apple Notes style): search bottom-left,
    // compose bottom-right. In select mode they collapse into a single
    // centered 删除 (N) capsule.
    private var floatingButtons: some View {
        Group {
            if store.selecting {
                HStack {
                    Spacer()
                    Button(role: .destructive) {
                        store.deleteSelected()
                    } label: {
                        Text("\(store.t("notes.delete")) (\(store.selectedIDs.count))")
                            .font(.headline)
                            .foregroundColor(.red)
                            .padding(.horizontal, 22)
                            .frame(height: 48)
                    }
                    .modifier(NativeGlassCapsuleButtonStyle())
                    .disabled(store.selectedIDs.isEmpty)
                    Spacer()
                }
            } else {
                HStack {
                    Button {
                        searchActive.toggle()
                        if !searchActive { store.historyQuery = "" }
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .font(.title3.weight(.semibold))
                            .frame(width: 30, height: 30)
                    }
                    .modifier(NativeGlassCircleButtonStyle())
                    .foregroundColor(.primary)
                    Spacer()
                    Button {
                        store.newChain()
                    } label: {
                        Image(systemName: "square.and.pencil")
                            .font(.title3.weight(.semibold))
                            .frame(width: 30, height: 30)
                    }
                    .modifier(NativeGlassCircleButtonStyle())
                    .foregroundColor(.primary)
                    .accessibilityLabel(store.t("notes.new"))
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
    }

    private func selectionCircle(_ selected: Bool) -> some View {
        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
            .font(.title3)
            .foregroundColor(selected ? .accentColor : .secondary)
    }

    // MARK: Gallery (two-column waterfall cards)

    private var galleryView: some View {
        ScrollView {
            HStack(alignment: .top, spacing: 12) {
                ForEach(Array(waterfallColumns.enumerated()), id: \.offset) { _, column in
                    LazyVStack(spacing: 12) {
                        ForEach(column) { chain in
                            galleryCard(chain)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 96)
        }
    }

    private var waterfallColumns: [[NoteChain]] {
        var cols: [[NoteChain]] = [[], []]
        var heights: [CGFloat] = [0, 0]
        for chain in store.filteredChains {
            let h = estimatedCardHeight(chain)
            let idx = heights[0] <= heights[1] ? 0 : 1
            cols[idx].append(chain)
            heights[idx] += h
        }
        return cols
    }

    private func estimatedCardHeight(_ chain: NoteChain) -> CGFloat {
        let titleLines = max(1, (cardTitle(chain).count + 9) / 10)
        let previewLines = min(5, max(1, (chainText(chain).count + 11) / 12))
        return 30 + CGFloat(titleLines) * 22 + CGFloat(previewLines) * 20 + 28
    }

    @ViewBuilder
    private func galleryCard(_ chain: NoteChain) -> some View {
        let card = Button {
            if store.selecting {
                store.toggleSelect(chain)
            } else {
                store.loadChain(chain)
            }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(dateText(chain.createdAt))
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text(cardTitle(chain))
                    .font(.headline)
                    .foregroundColor(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text(chainText(chain))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(5)
                    .multilineTextAlignment(.leading)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(uiColor: .secondarySystemBackground),
                        in: RoundedRectangle(cornerRadius: 20))
            .overlay(alignment: .topTrailing) {
                if store.selecting {
                    selectionCircle(store.selectedIDs.contains(chain.id))
                        .padding(10)
                }
            }
        }
        .buttonStyle(.plain)
        if store.selecting {
            card
        } else {
            card.contextMenu {
                Button(role: .destructive) {
                    store.deleteChain(chain)
                } label: {
                    Label(store.t("notes.delete"), systemImage: "trash")
                }
            }
        }
    }

    // MARK: List (time-grouped rows)

    private var historyList: some View {
        List {
            ForEach(store.groupedChains, id: \.0) { group in
                Section(header: Text(store.t(group.0))) {
                    ForEach(group.1) { chain in
                        historyRow(chain)
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    @ViewBuilder
    private func historyRow(_ chain: NoteChain) -> some View {
        let row = Button {
            if store.selecting {
                store.toggleSelect(chain)
            } else {
                store.loadChain(chain)
            }
        } label: {
            HStack(spacing: 10) {
                if store.selecting {
                    selectionCircle(store.selectedIDs.contains(chain.id))
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(cardTitle(chain))
                        .font(.body.weight(.semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    Text(chainText(chain))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                    Text(dateText(chain.createdAt))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        if store.selecting {
            row
        } else {
            row
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) {
                        store.deleteChain(chain)
                    } label: {
                        Label(store.t("notes.delete"), systemImage: "trash")
                    }
                }
                .contextMenu {
                    Button(role: .destructive) {
                        store.deleteChain(chain)
                    } label: {
                        Label(store.t("notes.delete"), systemImage: "trash")
                    }
                }
        }
    }

    private func cardTitle(_ chain: NoteChain) -> String {
        guard let first = chain.stations.first, let last = chain.stations.last else { return "" }
        let a = store.engine?.stNameStr(first) ?? first
        let b = store.engine?.stNameStr(last) ?? last
        return "\(a) → \(b)"
    }

    private func dateText(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy/M/d"
        return f.string(from: date)
    }

    // MARK: Chain editor

    private func roleLabel(_ index: Int) -> String {
        if index == 0 { return store.t("notes.from") }
        if index == store.slots.count - 1 { return store.t("notes.to") }
        return store.t("notes.via")
    }

    private var editorCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(store.slots.enumerated()), id: \.offset) { i, slot in
                slotRow(index: i, slot: slot)
                if i < store.slots.count - 1 {
                    Divider().padding(.leading, 62)
                }
            }
            Button {
                store.addVia()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus.circle.fill")
                    Text(store.t("notes.addVia"))
                }
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.accentColor)
                .padding(.top, 12)
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(TransferSolidCard())
    }

    private func slotRow(index i: Int, slot: String?) -> some View {
        let isVia = i > 0 && i < store.slots.count - 1
        return HStack(spacing: 10) {
            Text(roleLabel(i))
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.secondary)
                .frame(width: 52, alignment: .leading)
            Button {
                pickingSlot = i
            } label: {
                HStack(spacing: 6) {
                    Text(slot.map { store.engine?.stNameStr($0) ?? $0 } ?? store.t("notes.pickStation"))
                        .font(.body)
                        .foregroundColor(slot == nil ? .secondary : .primary)
                        .lineLimit(1)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if isVia {
                Button {
                    store.moveSlot(at: i, by: -1)
                } label: {
                    Image(systemName: "chevron.up")
                        .font(.footnote.weight(.semibold))
                }
                .buttonStyle(.plain)
                .foregroundColor(.secondary)
                Button {
                    store.moveSlot(at: i, by: 1)
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.semibold))
                }
                .buttonStyle(.plain)
                .foregroundColor(.secondary)
                Button {
                    store.removeSlot(at: i)
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .font(.body)
                }
                .buttonStyle(.plain)
                .foregroundColor(.red)
            }
        }
        .padding(.vertical, 10)
    }

    // MARK: Actions

    private var actionButtons: some View {
        HStack(spacing: 10) {
            Button {
                store.searchTrip()
            } label: {
                Text(store.t("notes.searchTrip"))
                    .font(.headline)
                    .foregroundColor(searchButtonTextColor)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(Color(uiColor: store.accentColor), in: Capsule())
            }
            .buttonStyle(.plain)
            Button {
                store.saveCurrentChain()
            } label: {
                Text(store.t("notes.save"))
                    .font(.headline)
                    .frame(height: 48)
                    .padding(.horizontal, 20)
            }
            .modifier(TransferSolidButtonStyle())
        }
    }

    private var searchButtonTextColor: Color {
        // Same luminance rule as the Transfer search button.
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard store.accentColor.getRed(&r, green: &g, blue: &b, alpha: &a) else { return .white }
        func lin(_ c: CGFloat) -> CGFloat {
            c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        let lum = 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
        return lum > 0.35 ? .black : .white
    }

    // MARK: Result

    private func metaText(_ r: RouteOption, _ e: TransferEngine) -> String {
        var s = ""
        if let f = r.fare { s += e.fareRangeText(f) + " · " }
        s += store.t("tr.transfers", ["n": String(r.transfers)])
        s += " · " + store.t("tr.stops", ["n": String(r.stops)])
        if let km = r.km { s += " · " + store.t("tr.km", ["n": TransferEngine.jsNum(km)]) }
        return s
    }

    @ViewBuilder
    private func resultSection(_ result: NotePlanResult, _ e: TransferEngine) -> some View {
        let m = result.merged
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(store.t("notes.total"))
                    .font(.headline)
                Spacer()
                Text("\(m.depart) → \(m.arrive)")
                    .font(.headline)
                Text(store.t("tr.minutes", ["n": String(m.minutes)]))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            Text(metaText(m, e))
                .font(.subheadline)
                .foregroundColor(.secondary)
            chainRow(m, e)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(TransferSolidCard())

        ForEach(Array(result.legs.enumerated()), id: \.offset) { i, leg in
            legCard(index: i, leg: leg,
                    prevLeg: i > 0 ? result.legs[i - 1] : nil, e: e)
        }
    }

    private func legCard(index i: Int, leg: RouteOption, prevLeg: RouteOption?,
                         e: TransferEngine) -> some View {
        let startName = leg.segments.first?.from ?? ""
        let startLines = e.stationLines(startName)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(store.t("notes.leg", ["n": String(i + 1)]))
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.secondary)
                Text("\(e.stNameStr(leg.segments.first?.from ?? "")) → \(e.stNameStr(leg.segments.last?.to ?? ""))")
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer()
            }
            Text("\(leg.depart) → \(leg.arrive) · \(metaText(leg, e))")
                .font(.subheadline)
                .foregroundColor(.secondary)
            // Boarding-line picker (Transfer-page lock): tap a
            // badge to pin this leg's first line, tap again to
            // unpin; the chain re-plans immediately.
            if startLines.count > 1 {
                HStack(spacing: 6) {
                    Text(store.t("notes.pickLine"))
                        .font(.caption)
                        .foregroundColor(.secondary)
                    MapBadgeFlowLayout(spacing: 6) {
                        ForEach(startLines, id: \.key) { ln in
                            Button {
                                store.toggleLegPin(leg: i, lineKey: ln.key)
                            } label: {
                                LineBadgeView(parts: e.badgeParts(ln), colorHex: ln.color,
                                              textHex: ln.text, locked: store.legPins[i] == ln.key)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            chainRow(leg, e)
            // A via where the line changes is a transfer
            // station: mark it at the top of this leg.
            if let prev = prevLeg, let first = leg.segments.first, !first.virtual,
               let prevLast = prev.segments.last, prevLast.line != first.line {
                transferMarker(first, e)
            }
            ForEach(Array(leg.segments.enumerated()), id: \.offset) { si, seg in
                if si > 0, !seg.virtual {
                    transferMarker(seg, e)
                }
                segmentRow(seg, e)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(TransferSolidCard())
    }

    /// Explicit transfer-station marker: station name +
    /// 换乘{next line} + the next line's badge.
    private func transferMarker(_ seg: RouteSegment, _ e: TransferEngine) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "arrow.triangle.swap")
                .font(.caption.weight(.semibold))
                .foregroundColor(.secondary)
            Text(e.stNameStr(seg.from))
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.primary)
            Text(store.t("ld.transferTo",
                         ["name": e.lineName(e.lineNameByKey(seg.line), seg.line)]))
                .font(.subheadline)
                .foregroundColor(.secondary)
            LineBadgeView(parts: e.segBadgeParts(seg),
                          colorHex: seg.color, textHex: seg.text)
        }
    }

    /// Badge chain in the route-detail style (badges joined by
    /// ▸ + transfer station names), without the transfer
    /// page's interactive tags.
    private func chainRow(_ r: RouteOption, _ e: TransferEngine) -> some View {
        MapBadgeFlowLayout(spacing: 5) {
            ForEach(Array(r.segments.enumerated()), id: \.offset) { si, seg in
                if seg.virtual {
                    HStack(spacing: 3) {
                        Image(systemName: "figure.walk")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(store.t("tr.virtualTag"))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                } else {
                    LineBadgeView(parts: e.segBadgeParts(seg),
                                  colorHex: seg.color, textHex: seg.text, large: true)
                }
                if si < r.segments.count - 1 {
                    HStack(spacing: 3) {
                        Text("▸")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(e.stNameStr(seg.to))
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                    }
                }
            }
        }
    }

    private func segmentRow(_ seg: RouteSegment, _ e: TransferEngine) -> some View {
        HStack(spacing: 8) {
            if seg.virtual {
                Image(systemName: "figure.walk")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text("\(e.stNameStr(seg.from)) → \(e.stNameStr(seg.to))")
                    .font(.subheadline)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer()
                Text(store.t("tr.virtualTag"))
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else {
                LineBadgeView(parts: e.segBadgeParts(seg),
                              colorHex: seg.color, textHex: seg.text)
                Text("\(e.stNameStr(seg.from)) → \(e.stNameStr(seg.to))")
                    .font(.subheadline)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer()
                Text(store.t("tr.stops", ["n": String(seg.stops)]))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    private func chainText(_ chain: NoteChain) -> String {
        chain.stations.map { store.engine?.stNameStr($0) ?? $0 }.joined(separator: " → ")
    }
}

// MARK: - Station picker sheet
//
// Same semantics as the Transfer page's suggestion panel:
// type to filter (name / Hant / pinyin / initials via
// engine.suggestList); empty query lists every station in
// line order (engine.filteredStations). Rows carry the
// station's line badges like the transfer suggestions.

struct NotesStationPickerView: View {
    @EnvironmentObject var store: NotesStore
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    var onPick: (String) -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(store.t("notes.pickStation"))
                    .font(.headline)
                Spacer()
                Button(store.t("search.cancel")) {
                    dismiss()
                }
                .modifier(NativeGlassCapsuleButtonStyle())
                .foregroundColor(.accentColor)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 8)
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField(store.t("search.ph"), text: $query)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .submitLabel(.search)
                if !query.isEmpty {
                    Button {
                        query = ""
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
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            stationList
        }
    }

    @ViewBuilder
    private var stationList: some View {
        if let e = store.engine {
            let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if trimmed.isEmpty {
                        ForEach(e.filteredStations(query: ""), id: \.n) { st in
                            pickerRow(name: e.stName(st), sub: e.stSub(st),
                                      lines: e.stationLines(st.n), canonical: st.n, e: e)
                        }
                    } else {
                        let list = e.suggestList(query: query)
                        ForEach(list, id: \.st.n) { sug in
                            pickerRow(name: e.stName(sug.st), sub: e.stSub(sug.st),
                                      lines: sug.lines, canonical: sug.st.n, e: e)
                        }
                        if list.isEmpty {
                            Text(store.t("tr.noStation"))
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 24)
                        }
                    }
                }
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
        } else {
            Spacer()
            ProgressView()
            Spacer()
        }
    }

    private func pickerRow(name: String, sub: String, lines: [LineBadgeInfo],
                           canonical: String, e: TransferEngine) -> some View {
        Button {
            onPick(canonical)
            dismiss()
        } label: {
            HStack(spacing: 8) {
                Text(name)
                    .font(.body)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                Spacer()
                MapBadgeFlowLayout(spacing: 5) {
                    ForEach(lines, id: \.key) { ln in
                        LineBadgeView(parts: e.badgeParts(ln), colorHex: ln.color, textHex: ln.text)
                    }
                }
                if !sub.isEmpty {
                    Text(sub)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
