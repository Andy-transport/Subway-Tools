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
    @Published var query: String = ""
    /// Web pickFor ('from' / 'to') when opened as an endpoint
    /// picker (web openPick); nil for a plain tab entry.
    @Published var pickFor: String?

    private var pendingQuery: String?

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
            } else {
                self.dataReady = false
            }
        }
    }

    /// subwaymotion://diagram fallback: prefill the search with
    /// the unresolved name so the user can pick.
    func applyDeepLinkQuery(_ q: String) {
        if dataReady {
            query = q
        } else {
            pendingQuery = q
        }
    }
}

// MARK: - View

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
            .background(Color(uiColor: .secondarySystemBackground),
                        in: RoundedRectangle(cornerRadius: 10))
            Button(store.t("search.cancel")) {
                store.bridge?.stationsClose()
            }
            .buttonStyle(.plain)
            .foregroundColor(.accentColor)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    private func content(engine e: TransferEngine) -> some View {
        let list = e.filteredStations(query: store.query)
        return VStack(spacing: 0) {
            if let pick = store.pickFor {
                Text(pick == "from" ? store.t("search.pickFrom") : store.t("search.pickTo"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.accentColor)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
            }
            Text(store.query.isEmpty
                 ? store.t("search.total", ["n": String(e.data.stations.count)])
                 : store.t("search.found", ["n": String(list.count)]))
                .font(.footnote)
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(list, id: \.n) { st in
                        Button {
                            store.bridge?.stationsGoStation(st.n)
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
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Divider().padding(.leading, 16)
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
}
