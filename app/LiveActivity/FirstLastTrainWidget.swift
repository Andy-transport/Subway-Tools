import AppIntents
import SwiftUI
import WidgetKit
import os

// Diagnostic logger (2026-11-29 grey-placeholder investigation):
// the widget renders the redacted placeholder forever with no
// crash, so we need to know which provider/intent entry points
// the system actually reaches. Read via Console.app (filter
// subsystem com.andytransport.metro.LiveActivityWidget) or
// `log stream` on a Mac. Remove together with the diagnostic
// widget below once the fault is found.
let firstLastLog = Logger(subsystem: "com.andytransport.metro.LiveActivityWidget", category: "FirstLastWidget")

// Home-screen first/last-train widget (user 2026-11-29
// "加首末班车小组件"). Lives in the SAME LiveActivityWidget appex as
// the Live Activity (WidgetBundle in LiveActivityWidget.swift) — no
// second extension. Configured with AppIntentConfiguration: the
// user long-presses the widget and picks a station (entity id
// "city|station", same scheme as the app's StationEntity). All data
// comes from WidgetData (the timetable JSON copies build.sh puts in
// the appex bundle); a station without data shows a placeholder —
// times are never invented.
//
// AppIntentConfiguration / AppIntentTimelineProvider are iOS 17+,
// so the widget is gated @available(iOS 17.0, *) and added to the
// bundle conditionally; the Live Activity keeps working on 16.1+.

// MARK: - Station entity (widget-local; mirrors StationEntity)

struct WidgetStationEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "车站"
    static var defaultQuery = WidgetStationQuery()

    var id: String
    var name: String
    var cityKey: String
    /// Precomputed at construction (static table lookup, no
    /// lock, no IO) so displayRepresentation is pure field
    /// reads. The AppIntents runtime asks for display
    /// representations while reconstructing the configuration
    /// intent in a fresh appex process — the #217 probe
    /// (hardcoded timeline entry, still grey) proved the stall
    /// is in that reconstruction, before timeline(for:) is
    /// ever called (2026-11-30). Keep this path zero-IO,
    /// zero-lock.
    var cityName: String
    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(cityName)")
    }
}

struct WidgetStationQuery: EntityStringQuery {
    func entities(for ids: [String]) async throws -> [WidgetStationEntity] {
        firstLastLog.notice("entities(for:) ids=\(ids.joined(separator: ","), privacy: .public)")
        // Parse-only resolution: chronod/AppIntents call this to
        // rehydrate the configured station while building the
        // intent — it must never touch WidgetData (no index
        // load, no lock). A stale/unknown id still resolves to
        // an entity; the timeline then shows the no-data view
        // instead of dropping the configuration.
        //
        // NEVER drop an id (2026-11-29 grey-placeholder fix):
        // this used to compactMap away ids that don't parse as
        // "city|station", returning [] — and when the runtime
        // gets no entity back for a stored configuration value
        // it abandons intent reconstruction entirely, so
        // chronod never calls the timeline provider and the
        // widget sits on the redacted placeholder forever
        // (device evidence #210: placeholder rendered, no
        // timeline entry ever delivered, while the static and
        // diagnostic widgets in the same appex render fine).
        // Whatever form the stored id takes, hand back an
        // entity carrying that exact id; an unparseable one
        // gets an empty city key and the timeline shows the
        // no-data view instead of nothing.
        // Pure string construction (2026-11-30): split the id,
        // look the city name up in the STATIC table
        // (WidgetData.cityNameStatic — no lock, no file IO, no
        // index load). The #217 probe proved the stall is in
        // intent reconstruction, so this path must do nothing
        // but string work; entry/exit logs below bracket it so
        // one Console capture shows whether reconstruction
        // reaches here and gets back out.
        let result = ids.map { id -> WidgetStationEntity in
            let parts = id.split(separator: "|", maxSplits: 1).map(String.init)
            if parts.count == 2 {
                return WidgetStationEntity(id: id, name: parts[1], cityKey: parts[0],
                                           cityName: WidgetData.cityNameStatic(parts[0]))
            }
            firstLastLog.notice("entities(for:) unparseable id=\(id, privacy: .public) - fallback entity")
            return WidgetStationEntity(id: id, name: id, cityKey: "",
                                       cityName: WidgetData.cityNameStatic(""))
        }
        firstLastLog.notice("entities(for:) exit count=\(result.count) ids=\(result.map(\.id).joined(separator: ","), privacy: .public)")
        return result
    }

    func entities(matching s: String) async throws -> [WidgetStationEntity] {
        firstLastLog.notice("entities(matching:) q=\(s, privacy: .public)")
        let q = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return [] }
        let all = WidgetData.allStations()
        // Exact name first (alone, like the Siri query), then
        // prefix, then substring — capped, never the whole table.
        let exact = all.filter { $0.station == q }
        if !exact.isEmpty { return exact.map { entity($0) } }
        let prefix = all.filter { $0.station.hasPrefix(q) }
        if !prefix.isEmpty { return Array(prefix.prefix(20)).map { entity($0) } }
        return Array(all.filter { $0.station.contains(q) }.prefix(20)).map { entity($0) }
    }

    /// Hardcoded fallback suggestions (Beijing hubs) for when
    /// the station index has not been loaded in this process
    /// yet. Pure string construction — no WidgetData load.
    private static let defaultStations: [(city: String, station: String)] = [
        ("bj", "安贞门"), ("bj", "北京西站"), ("bj", "西直门"),
        ("bj", "东直门"), ("bj", "国贸"), ("bj", "西单"),
    ]

    func defaultResult() async -> WidgetStationEntity? {
        firstLastLog.notice("defaultResult")
        return entity(("bj", "安贞门"))
    }

    func suggestedEntities() async throws -> [WidgetStationEntity] {
        firstLastLog.notice("suggestedEntities")
        // Light path (2026-11-30 grey-placeholder hunt): never
        // trigger the full-index load from here — chronod may
        // call this while reconstructing the configuration
        // intent. Use the flattened list only if an earlier
        // call in this process already built it; otherwise
        // return the hardcoded defaults. Full coverage stays
        // available through entities(matching:) search.
        if let cached = WidgetData.cachedStations() {
            firstLastLog.notice("suggestedEntities cached count=\(cached.count)")
            return Array(cached.prefix(100)).map { entity($0) }
        }
        firstLastLog.notice("suggestedEntities defaults (index not loaded)")
        return Self.defaultStations.map { entity($0) }
    }

    private func entity(_ item: (city: String, station: String)) -> WidgetStationEntity {
        WidgetStationEntity(id: "\(item.city)|\(item.station)", name: item.station, cityKey: item.city,
                            cityName: WidgetData.cityNameStatic(item.city))
    }
}

// MARK: - Configuration intent

@available(iOS 17.0, *)
struct SelectStationIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "首末班车"
    static var description = IntentDescription("查看所选车站各线路、各方向的首班车和末班车时间")

    // Optional again (2026-11-30): entity parameters cannot
    // carry a default value — @Parameter(default:) only
    // accepts literals (#215 compile failure) and a property
    // initializer fails too ("extra argument 'wrappedValue'",
    // #216). nil = unconfigured; the timeline probe below
    // decides whether intent reconstruction or data loading
    // is at fault.
    @Parameter(title: "车站")
    var station: WidgetStationEntity?

    var parameterSummary: some ParameterSummary {
        Summary { \.$station }
    }

    init() { firstLastLog.notice("SelectStationIntent init()") }
    init(station: WidgetStationEntity) { self.station = station }
}

// MARK: - Timeline

struct FirstLastEntry: TimelineEntry {
    let date: Date
    let configured: Bool
    let stationName: String
    let cityName: String
    let lines: [WidgetData.LineTimes]
    /// TEMPORARY timeline-delivery probe (2026-11-30): when
    /// non-nil the view shows 「时间线已送达」+ this value
    /// (the configured station id, or 「未选站」) instead of
    /// real data. Only FirstLastProvider.timeline sets it;
    /// snapshot/static entries leave it nil. Remove once the
    /// grey-placeholder fault layer is identified.
    var probeStationID: String? = nil
    /// Static-widget station switcher (2026-11-30, user request
    /// "静态小组件添加自己切换车站"): true only for entries
    /// from FirstLastStaticProvider — the view then shows the
    /// 上一站/下一站 buttons (iOS 17+ Button(intent:)). The
    /// AppIntent-configured widget never sets it.
    var stationSwitcher: Bool = false
}

@available(iOS 17.0, *)
struct FirstLastProvider: AppIntentTimelineProvider {
    typealias Intent = SelectStationIntent
    typealias Entry = FirstLastEntry

    func placeholder(in context: Context) -> FirstLastEntry {
        firstLastLog.notice("placeholder preview=\(context.isPreview)")
        return FirstLastEntry(date: Date(), configured: false, stationName: "", cityName: "", lines: [])
    }

    func snapshot(for configuration: SelectStationIntent, in context: Context) async -> FirstLastEntry {
        firstLastLog.notice("snapshot preview=\(context.isPreview) station=\(configuration.station?.name ?? "nil", privacy: .public) id=\(configuration.station?.id ?? "nil", privacy: .public)")
        return entry(for: configuration, at: Date())
    }

    func timeline(for configuration: SelectStationIntent, in context: Context) async -> Timeline<FirstLastEntry> {
        firstLastLog.notice("timeline station=\(configuration.station?.name ?? "nil", privacy: .public) id=\(configuration.station?.id ?? "nil", privacy: .public)")
        // TEMPORARY decisive experiment (2026-11-30): return one
        // hardcoded entry immediately, touching NO data files
        // (no WidgetData, no JSON). If the widget shows
        // 「时间线已送达」+ station id on device, timeline
        // delivery works and the fault is in data loading; if
        // it stays on the grey placeholder, the fault is in
        // intent reconstruction (entities/suggestedEntities).
        // Restore the real timeline (refresh at every first/last
        // moment + midnight, .atEnd) once diagnosed.
        let probe = FirstLastEntry(date: Date(),
                                   configured: true,
                                   stationName: "",
                                   cityName: "",
                                   lines: [],
                                   probeStationID: configuration.station?.id ?? "未选站")
        return Timeline(entries: [probe], policy: .never)
    }

    private func entry(for configuration: SelectStationIntent, at date: Date) -> FirstLastEntry {
        // nil station = never picked: keep the unconfigured
        // hint instead of inventing data.
        guard let st = configuration.station else {
            return FirstLastEntry(date: date, configured: false, stationName: "", cityName: "", lines: [])
        }
        return FirstLastEntry(date: date,
                              configured: true,
                              stationName: st.name,
                              cityName: WidgetData.cityName(st.cityKey),
                              lines: WidgetData.lines(city: st.cityKey, station: st.name))
    }

    /// "05:35" -> today's Date at 05:35, or nil when already past.
    /// Times before 04:00 count as after-midnight (tomorrow), the
    /// same convention as SubwayTimetable.nextLastTrain.
    private func dateToday(for time: String?, after now: Date, calendar: Calendar) -> Date? {
        guard let mins = minutes(of: time) else { return nil }
        let dayStart = calendar.startOfDay(for: now)
        var date = dayStart.addingTimeInterval(TimeInterval(mins * 60))
        if mins < 4 * 60 { date = date.addingTimeInterval(24 * 3600) }
        return date > now ? date : nil
    }
}

/// "05:35" -> 335. Nil for missing/malformed times.
func minutes(of time: String?) -> Int? {
    guard let time = time else { return nil }
    let parts = time.split(separator: ":").compactMap { Int($0) }
    guard parts.count == 2 else { return nil }
    return parts[0] * 60 + parts[1]
}

/// Which of first/last is the next departure at `date`:
/// "first" before the first train, "last" between first and last,
/// nil after the last train has gone.
func nextKind(first: String?, last: String?, at date: Date) -> String? {
    let cal = Calendar.current
    var now = cal.component(.hour, from: date) * 60 + cal.component(.minute, from: date)
    if now < 4 * 60 { now += 24 * 60 } // after-midnight belongs to yesterday's service day
    func adj(_ m: Int?) -> Int? {
        guard let m = m else { return nil }
        return m < 4 * 60 ? m + 24 * 60 : m
    }
    if let f = adj(minutes(of: first)), now < f { return "first" }
    if let l = adj(minutes(of: last)), now < l { return "last" }
    return nil
}

// MARK: - Next-train estimate (2026-12-01, user request
// "小组件里加下一班列车还有多久到站")
//
// The bundled timetable only carries first/last per direction,
// so mid-service departures are estimated on the same
// first-train + 6-minute grid the web timetable page uses
// (template.html nextTrains, HEADWAY = 6) and labelled 预估.
// The first train itself and the last train are real times.

enum NextTrainKind {
    case beforeFirst // next departure is the real first train
    case estimated   // grid estimate between first and last
    case lastTrain   // next departure is the real last train
    case passed      // last train already gone
}

struct NextTrainEstimate {
    let kind: NextTrainKind
    /// "HH:MM" of the relevant departure (first / next / last).
    let timeText: String
    /// Minutes until that departure (0 when passed).
    let waitMinutes: Int
    /// Service-day minute of the departure, for picking the
    /// soonest across directions.
    let serviceMinute: Double
}

/// Mirror of the web nextTrains() single-next logic: last
/// before first means cross-midnight (+1440); after midnight
/// still counts as yesterday's service day while within it.
func nextTrainEstimate(first: String?, last: String?, at date: Date) -> NextTrainEstimate? {
    guard let f0 = minutes(of: first), let l0 = minutes(of: last) else { return nil }
    let f = Double(f0)
    let L = Double(l0 < f0 ? l0 + 1440 : l0)
    let cal = Calendar.current
    let nowM = Double(cal.component(.hour, from: date) * 60 + cal.component(.minute, from: date))
        + Double(cal.component(.second, from: date)) / 60
    var svc = nowM
    if svc < f && svc + 1440 <= L { svc += 1440 }
    func fmt(_ m: Double) -> String {
        let t = ((Int(m.rounded()) % 1440) + 1440) % 1440
        return String(format: "%02d:%02d", t / 60, t % 60)
    }
    if svc < f {
        return NextTrainEstimate(kind: .beforeFirst, timeText: fmt(f),
                                 waitMinutes: Int(ceil(f - svc)), serviceMinute: f)
    }
    if svc > L {
        return NextTrainEstimate(kind: .passed, timeText: fmt(L),
                                 waitMinutes: 0, serviceMinute: L)
    }
    let headway = 6.0
    let t = f + ceil((svc - f) / headway) * headway
    if t <= L {
        return NextTrainEstimate(kind: t == L ? .lastTrain : .estimated, timeText: fmt(t),
                                 waitMinutes: max(0, Int(ceil(t - svc))), serviceMinute: t)
    }
    // Grid ran past the last train: the real last train is next.
    return NextTrainEstimate(kind: .lastTrain, timeText: fmt(L),
                             waitMinutes: max(0, Int(ceil(L - svc))), serviceMinute: L)
}

// MARK: - Views

struct FirstLastTrainView: View {
    let entry: FirstLastEntry
    @Environment(\.widgetFamily) private var family

    private var lang: WidgetData.WidgetLanguage { WidgetData.currentLanguage() }

    var body: some View {
        Group {
            if let probeID = entry.probeStationID {
                probeView(probeID)
            } else if !entry.configured {
                unconfiguredView
            } else if entry.lines.isEmpty {
                noDataView
            } else if family == .systemSmall {
                smallView
            } else {
                mediumView
            }
        }
        .widgetURL(deepLink)
        .modifier(WidgetBackground())
    }

    private var deepLink: URL? {
        guard entry.configured, !entry.stationName.isEmpty else { return nil }
        var comps = URLComponents()
        comps.scheme = "subwaymotion"
        comps.host = "first-train"
        comps.queryItems = [URLQueryItem(name: "station", value: entry.stationName)]
        return comps.url
    }

    /// TEMPORARY probe view (2026-11-30): rendered only for
    /// entries from FirstLastProvider.timeline's hardcoded
    /// probe. Seeing this text on device proves the timeline
    /// was delivered. Remove with the probe.
    private func probeView(_ stationID: String) -> some View {
        VStack(spacing: 6) {
            Text("时间线已送达")
                .font(.headline)
            Text(stationID)
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(10)
    }

    private var unconfiguredView: some View {
        VStack(spacing: 6) {
            Image(systemName: "tram.fill")
                .font(.title2)
                .foregroundColor(.secondary)
            Text(WidgetData.t("widget.title", lang: lang))
                .font(.headline)
            Text(WidgetData.t("widget.pickHint", lang: lang))
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            stageTag("未配置")
        }
        .padding(10)
    }

    private var noDataView: some View {
        VStack(alignment: .leading, spacing: 6) {
            stationHeader
            Text(WidgetData.t("widget.noData", lang: lang))
                .font(.subheadline)
                .foregroundColor(.secondary)
            stageTag("无数据")
            stationSwitcherRow
        }
        .padding(12)
    }

    /// Static-widget station stepper (2026-11-30): 上一站 /
    /// 下一站 buttons cycling along the CURRENT line's
    /// station order (routes.json sequence via the index's
    /// lineStations; the persisted line key keeps an
    /// interchange station stepping on the same line — there
    /// is no line-switching UI, per the user's "不包括线路").
    /// Interactive widgets need iOS 17+ (Button(intent:));
    /// below that the row is omitted and the static widget
    /// keeps showing its stored station. Only rendered when
    /// entry.stationSwitcher (static provider entries); the
    /// AppIntent widget never sets it.
    @ViewBuilder
    private var stationSwitcherRow: some View {
        if entry.stationSwitcher {
            if #available(iOS 17.0, *) {
                HStack(spacing: 4) {
                    Button(intent: StaticStationStepIntent(delta: -1)) {
                        Text("‹ 上一站")
                    }
                    Spacer()
                    Button(intent: StaticStationStepIntent(delta: 1)) {
                        Text("下一站 ›")
                    }
                }
                .font(.caption2)
                .foregroundColor(.secondary)
                .buttonStyle(.plain)
            }
        }
    }

    /// TEMPORARY stage marker (2026-11-29 grey-placeholder hunt):
    /// one screenshot tells us how far rendering got — no marker
    /// at all = the view was never rendered (fault before the
    /// view: intent/timeline delivery); 「未配置」= unconfigured
    /// entry rendered; 「无数据」= configured but lines() empty;
    /// 「数据已载 · N条线路」= data path fine, fault (if any) is
    /// in the line rows. Remove with the diagnostic widget.
    private func stageTag(_ text: String) -> some View {
        Text(text)
            .font(.caption2)
            .foregroundColor(.secondary)
    }

    private var stationHeader: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(entry.stationName)
                .font(.headline)
                .lineLimit(1)
            Text(entry.cityName)
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
    }

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 6) {
            stationHeader
            stageTag("数据已载 · \(entry.lines.count)条线路")
            if let line = entry.lines.first {
                lineBlock(line, compact: true)
            }
            if entry.lines.count > 1 {
                Text(WidgetData.t("widget.moreLines", lang: lang, vars: ["n": "\(entry.lines.count - 1)"]))
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            stationSwitcherRow
        }
        .padding(12)
    }

    private var mediumView: some View {
        VStack(alignment: .leading, spacing: 8) {
            stationHeader
            stageTag("数据已载 · \(entry.lines.count)条线路")
            ForEach(Array(entry.lines.prefix(2).enumerated()), id: \.offset) { _, line in
                lineBlock(line, compact: false)
            }
            if entry.lines.count > 2 {
                Text(WidgetData.t("widget.moreLines", lang: lang, vars: ["n": "\(entry.lines.count - 2)"]))
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            nextTrainRow
            stationSwitcherRow
        }
        .padding(12)
    }

    /// Next-train estimate line (2026-12-01): the soonest
    /// upcoming departure across ALL of the station's lines /
    /// directions, computed from entry.date (the static
    /// provider now emits 30-minute entries so the countdown
    /// stays fresh). Medium only — small has no room. Grid
    /// estimates are labelled 预估; the first/last trains are
    /// real times. Rendered by the shared view, so both the
    /// static widget and the AppIntent widget's real view get
    /// it; the probe view is untouched.
    @ViewBuilder
    private var nextTrainRow: some View {
        if let pick = soonestNextTrain() {
            let est = pick.estimate
            let toward = WidgetData.t("widget.toward", lang: lang) + pick.dir
            let wait = est.waitMinutes == 0
                ? WidgetData.t("widget.soon", lang: lang)
                : WidgetData.t("widget.aboutMins", lang: lang, vars: ["n": "\(est.waitMinutes)"])
            let text: String = {
                switch est.kind {
                case .beforeFirst:
                    return "\(WidgetData.t("widget.first", lang: lang)) \(pick.lineName) \(toward) \(est.timeText) · \(WidgetData.t("widget.inMins", lang: lang, vars: ["n": "\(est.waitMinutes)"]))"
                case .estimated:
                    return "\(WidgetData.t("widget.next", lang: lang)) \(pick.lineName) \(toward) \(est.timeText) · \(wait)（\(WidgetData.t("widget.est", lang: lang))）"
                case .lastTrain:
                    return "\(WidgetData.t("widget.next", lang: lang)) \(pick.lineName) \(toward) \(est.timeText) · \(wait)（\(WidgetData.t("widget.lastTrain", lang: lang))）"
                case .passed:
                    return "\(WidgetData.t("widget.passed", lang: lang)) · \(WidgetData.t("widget.last", lang: lang)) \(est.timeText)"
                }
            }()
            Text(text)
                .font(.caption)
                .foregroundColor(.secondary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    /// Soonest next departure across every line/direction of
    /// the entry; when every direction's last train has gone,
    /// the latest last train (for the 末班车已过 line).
    private func soonestNextTrain() -> (lineName: String, dir: String, estimate: NextTrainEstimate)? {
        var upcoming: (lineName: String, dir: String, estimate: NextTrainEstimate)? = nil
        var latestPassed: (lineName: String, dir: String, estimate: NextTrainEstimate)? = nil
        for line in entry.lines {
            for d in line.dirs {
                guard let est = nextTrainEstimate(first: d.first, last: d.last, at: entry.date) else { continue }
                if est.kind == .passed {
                    if latestPassed == nil || est.serviceMinute > latestPassed!.estimate.serviceMinute {
                        latestPassed = (line.name, d.dir, est)
                    }
                } else if upcoming == nil || est.serviceMinute < upcoming!.estimate.serviceMinute {
                    upcoming = (line.name, d.dir, est)
                }
            }
        }
        return upcoming ?? latestPassed
    }

    private func lineBlock(_ line: WidgetData.LineTimes, compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(line.name)
                .font(.caption2).fontWeight(.bold)
                .foregroundColor(.white)
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(line.colorHex.isEmpty ? Color.secondary : colorFromHex(line.colorHex))
                .clipShape(Capsule())
            ForEach(Array(line.dirs.enumerated()), id: \.offset) { _, d in
                dirRow(d, colorHex: line.colorHex, compact: compact)
            }
        }
    }

    private func dirRow(_ d: WidgetData.DirEntry, colorHex: String, compact: Bool) -> some View {
        let next = nextKind(first: d.first, last: d.last, at: entry.date)
        let accent = colorHex.isEmpty ? Color.primary : colorFromHex(colorHex)
        // One font size + weight for every segment in the row —
        // the "next train" highlight changes COLOR only. The old
        // bold-vs-regular split (with the HStack's default center
        // alignment) put the regular segment's baseline visibly
        // lower than the bold one's on device (2026-11-29
        // screenshot: 「首」sitting below 「末 00:00」).
        return HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(WidgetData.t("widget.toward", lang: lang) + d.dir)
                .font(compact ? .caption : .subheadline)
                .lineLimit(1)
            Spacer()
            Text(WidgetData.t("widget.first", lang: lang) + " " + (d.first ?? "—"))
                .font(compact ? .caption : .subheadline)
                .foregroundColor(next == "first" ? accent : .primary)
                .monospacedDigit()
            Text(WidgetData.t("widget.last", lang: lang) + " " + (d.last ?? "—"))
                .font(compact ? .caption : .subheadline)
                .foregroundColor(next == "last" ? accent : .primary)
                .monospacedDigit()
        }
    }
}

/// iOS 17 widgets take their background from containerBackground;
/// on 16.1 fall back to a plain background. Both follow the system
/// appearance, so dark/light mode adapt automatically.
struct WidgetBackground: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.containerBackground(.fill.tertiary, for: .widget)
        } else {
            content.background(Color(uiColor: .systemBackground))
        }
    }
}

// MARK: - Widget

@available(iOS 17.0, *)
struct FirstLastTrainWidget: Widget {
    var body: some WidgetConfiguration {
        // 2026-12-01: kind renamed FirstLastTrainWidget -> V2 so
        // the system treats this as a brand-new widget, ruling
        // out a corrupted saved configuration under the old kind.
        AppIntentConfiguration(kind: "FirstLastTrainWidgetV2", intent: SelectStationIntent.self, provider: FirstLastProvider()) { entry in
            FirstLastTrainView(entry: entry)
        }
        .configurationDisplayName("首末班车·动态")
        .description("查看所选车站各线路、各方向的首班车和末班车时间")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Diagnostic widget (TEMPORARY — remove after diagnosis)
//
// 2026-11-29: FirstLastTrainWidget stays on the redacted
// placeholder (grey blocks) forever on device, with no crash
// log. Static audit found nothing wrong (appex metadata,
// runtime types/conformances, Info.plist, locks, placeholder
// path all check out), so this widget isolates the fault
// layer: StaticConfiguration + the classic completion-handler
// TimelineProvider — NO AppIntents intent construction, NO
// async/await. If this renders real text while
// FirstLastTrainWidget stays grey, the fault is in the
// AppIntents/async layer (intent construction or async
// timeline delivery in the appex). If this is grey too, the
// fault is in the basic bundle -> provider -> view pipeline.
// Delete this widget (and its bundle line) once diagnosed.

struct FirstLastDiagnosticEntry: TimelineEntry {
    let date: Date
    // App Group diagnostics (2026-11-30): does the App Group
    // container resolve at all, and is there anything shared in
    // it? The widget's real data path reads the bundled
    // timetable/ and does NOT depend on an App Group — these
    // two lines are pure diagnostics. "AppGroup: nil" on
    // device would mean the group id below is not entitled.
    let appGroupContainer: Bool
    let sharedData: Bool
}

/// App Group id probed by the diagnostic widget. No group id
/// exists anywhere in the project (no entitlements file, no
/// containerURL/suiteName use), so this is the conventional
/// guess for the bundle id — if the diagnostic shows nil, the
/// guess (or the missing entitlement) is the finding.
private let diagnosticAppGroupID = "group.com.andytransport.metro"

private func appGroupDiagnostics() -> (container: Bool, sharedData: Bool) {
    guard let container = FileManager.default.containerURL(
        forSecurityApplicationGroupIdentifier: diagnosticAppGroupID) else {
        return (false, false)
    }
    var hasData = false
    if let contents = try? FileManager.default.contentsOfDirectory(atPath: container.path),
       !contents.isEmpty {
        hasData = true
    }
    if let shared = UserDefaults(suiteName: diagnosticAppGroupID),
       !shared.dictionaryRepresentation().isEmpty {
        hasData = true
    }
    return (true, hasData)
}

struct FirstLastDiagnosticProvider: TimelineProvider {
    func placeholder(in context: Context) -> FirstLastDiagnosticEntry {
        firstLastLog.notice("diag placeholder")
        return entry()
    }

    func getSnapshot(in context: Context, completion: @escaping (FirstLastDiagnosticEntry) -> Void) {
        firstLastLog.notice("diag snapshot preview=\(context.isPreview)")
        completion(entry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FirstLastDiagnosticEntry>) -> Void) {
        firstLastLog.notice("diag timeline")
        completion(Timeline(entries: [entry()], policy: .never))
    }

    private func entry() -> FirstLastDiagnosticEntry {
        let diag = appGroupDiagnostics()
        firstLastLog.notice("diag appGroup container=\(diag.container) sharedData=\(diag.sharedData)")
        return FirstLastDiagnosticEntry(date: Date(),
                                        appGroupContainer: diag.container,
                                        sharedData: diag.sharedData)
    }
}

struct FirstLastDiagnosticView: View {
    let entry: FirstLastDiagnosticEntry

    var body: some View {
        VStack(spacing: 4) {
            Text("诊断小组件")
                .font(.headline)
            Text(entry.date, style: .time)
                .font(.caption)
                .foregroundColor(.secondary)
            Text("AppGroup: \(entry.appGroupContainer ? "有" : "nil")")
                .font(.caption)
                .foregroundColor(.secondary)
            Text("共享数据: \(entry.sharedData ? "有" : "无")")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .modifier(WidgetBackground())
    }
}

struct FirstLastDiagnosticWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FirstLastDiagnosticWidget", provider: FirstLastDiagnosticProvider()) { entry in
            FirstLastDiagnosticView(entry: entry)
        }
        .configurationDisplayName("首末班车·诊断")
        .description("临时诊断小组件：验证静态配置路径是否正常渲染")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Static comparison widget (TEMPORARY — remove after diagnosis)
//
// 2026-11-29: on #209 the diagnostic widget went grey too once
// FirstLastTrainWidget was restored, so the AppIntents widget
// still poisons the extension when chronod spins it up — the
// zero-IO intent-construction fix was not enough. This widget
// is the middle rung of a three-way comparison on one home
// screen: diagnostic (StaticConfiguration, no data), static
// (StaticConfiguration + real WidgetData, hardcoded 安贞门),
// and the AppIntents widget (stage markers). If static shows
// real times while AppIntents stays grey, the fault is in the
// AppIntents intent construction/delivery layer alone; if
// static is grey too, the fault is in WidgetData/timeline
// work shared by both. Delete this widget (and its bundle
// line) once diagnosed.

struct FirstLastStaticProvider: TimelineProvider {
    // The widget's city stays Beijing (the static widget has
    // no configuration UI); the STATION within it is
    // user-steppable since 2026-11-30 (StaticWidgetStationStore
    // + StaticStationStepIntent below — steps along the
    // current line's station order; no line-switching UI,
    // per user clarification). 安贞门
    // remains the fallback station when nothing is stored yet.
    private let cityKey = StaticWidgetStationStore.cityKey
    private let stationName = StaticWidgetStationStore.defaultStationName

    func placeholder(in context: Context) -> FirstLastEntry {
        firstLastLog.notice("static placeholder")
        return FirstLastEntry(date: Date(), configured: true,
                              stationName: stationName,
                              cityName: WidgetData.cityName(cityKey),
                              lines: [])
    }

    func getSnapshot(in context: Context, completion: @escaping (FirstLastEntry) -> Void) {
        firstLastLog.notice("static snapshot preview=\(context.isPreview)")
        completion(entry(at: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FirstLastEntry>) -> Void) {
        firstLastLog.notice("static timeline")
        let now = Date()
        let base = entry(at: now)
        // Same refresh schedule as FirstLastProvider: every
        // upcoming first/last moment today plus midnight, .atEnd
        // — only the configuration source differs (hardcoded
        // here, AppIntents there).
        var dates: [Date] = [now]
        let cal = Calendar.current
        for line in base.lines {
            for d in line.dirs {
                for t in [d.first, d.last] {
                    if let date = dateToday(for: t, after: now, calendar: cal) {
                        dates.append(date)
                    }
                }
            }
        }
        if let midnight = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)) {
            dates.append(midnight)
        }
        // 2026-12-01: the next-train estimate line counts down
        // from entry.date, so first/last-only entries would go
        // stale for hours mid-service. Add a 30-minute cadence
        // for the next 12 hours (24 entries; .atEnd reloads
        // after the last one).
        var step = now
        while step < now.addingTimeInterval(12 * 3600) {
            step = step.addingTimeInterval(30 * 60)
            dates.append(step)
        }
        let entries = Array(Set(dates)).sorted().map { date in
            FirstLastEntry(date: date,
                           configured: base.configured,
                           stationName: base.stationName,
                           cityName: base.cityName,
                           lines: base.lines,
                           stationSwitcher: base.stationSwitcher)
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func entry(at date: Date) -> FirstLastEntry {
        // Station comes from the stepper store (extension's own
        // UserDefaults); fall back to the hardcoded comparison
        // station when the store has nothing usable.
        let name = StaticWidgetStationStore.currentStation() ?? stationName
        return FirstLastEntry(date: date,
                              configured: true,
                              stationName: name,
                              cityName: WidgetData.cityName(cityKey),
                              lines: WidgetData.lines(city: cityKey, station: name),
                              stationSwitcher: true)
    }

    /// Copy of FirstLastProvider.dateToday (that one is private
    /// to the iOS 17 AppIntent provider): "05:35" -> today's
    /// Date at 05:35, or nil when already past. Times before
    /// 04:00 count as after-midnight (tomorrow).
    private func dateToday(for time: String?, after now: Date, calendar: Calendar) -> Date? {
        guard let mins = minutes(of: time) else { return nil }
        let dayStart = calendar.startOfDay(for: now)
        var date = dayStart.addingTimeInterval(TimeInterval(mins * 60))
        if mins < 4 * 60 { date = date.addingTimeInterval(24 * 3600) }
        return date > now ? date : nil
    }
}

struct FirstLastStaticWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FirstLastStaticWidget", provider: FirstLastStaticProvider()) { entry in
            FirstLastTrainView(entry: entry)
        }
        .configurationDisplayName("首末班车")
        .description("查看车站各线路、各方向的首班车和末班车时间，可点按钮切换车站")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Static-widget station stepping (2026-11-30)
//
// User request: the static widget should let the user pick
// its station ("自己选择车站") directly on the widget.
// Two buttons step 上一站/下一站 along the CURRENT line's
// station order (routes.json sequence, carried into the
// appex in timetable/index.json's lineStations field);
// there is no line-switching UI (user clarification
// "不包括线路") — the line is whichever line the current
// station was reached on, persisted alongside the station
// so an interchange station keeps stepping on the same
// line. State lives in the EXTENSION's own
// UserDefaults.standard (no suiteName, no App Group — the
// appex has no App Group entitlement and its data path is
// the bundled timetable/ anyway). Interactive widget
// buttons need iOS 17+; the intent is gated, and
// FirstLastTrainView only renders the buttons inside an
// #available check, so 16.1 keeps the old read-only
// static widget.

enum StaticWidgetStationStore {
    /// The static widget's fixed city (it has no
    /// configuration UI).
    static let cityKey = "bj"
    /// Shown when nothing is stored yet — the original
    /// hardcoded comparison station.
    static let defaultStationName = "安贞门"

    private static let cityStoreKey = "staticWidget.city"
    /// Legacy (pre-line-order) selection: index into the
    /// city station list. Still written on every step so a
    /// rollback build keeps the same station; read only as
    /// a migration fallback when no station name is stored.
    private static let indexStoreKey = "staticWidget.stationIndex"
    private static let stationStoreKey = "staticWidget.stationName"
    private static let lineStoreKey = "staticWidget.lineKey"

    /// All stations of the widget's city, in the timetable
    /// index's order (stable across launches). Fallback
    /// sequence when no per-line order is available.
    static func stations() -> [String] {
        WidgetData.allStations().filter { $0.city == cityKey }.map { $0.station }
    }

    private struct Selection {
        let station: String
        let lineKey: String?
        /// The sequence stepping walks: the current line's
        /// stations in line order, or the whole city list
        /// when no line sequence is available.
        let sequence: [String]
    }

    /// Resolve the persisted selection. Station: stored
    /// name (validated against the city list), else the
    /// legacy stored index, else the default station. Line:
    /// the stored line key when its sequence still contains
    /// the station, else the station's first line in display
    /// order (WidgetData.lineKeys).
    private static func selection() -> Selection? {
        let cityStations = stations()
        guard !cityStations.isEmpty else { return nil }
        let defaults = UserDefaults.standard
        let storedCityMatches = defaults.string(forKey: cityStoreKey) == cityKey
        var station: String? = nil
        if storedCityMatches,
           let name = defaults.string(forKey: stationStoreKey),
           cityStations.contains(name) {
            station = name
        }
        if station == nil, storedCityMatches,
           let idx = defaults.object(forKey: indexStoreKey) as? Int,
           cityStations.indices.contains(idx) {
            station = cityStations[idx]
        }
        let name = station ?? (cityStations.contains(defaultStationName) ? defaultStationName : cityStations[0])
        var lineKey: String? = nil
        if storedCityMatches, let storedLine = defaults.string(forKey: lineStoreKey),
           WidgetData.lineStationSequence(city: cityKey, lineKey: storedLine).contains(name) {
            lineKey = storedLine
        }
        if lineKey == nil {
            lineKey = WidgetData.lineKeys(city: cityKey, station: name).first
        }
        let lineSequence = lineKey.map { WidgetData.lineStationSequence(city: cityKey, lineKey: $0) } ?? []
        return Selection(station: name,
                         lineKey: lineKey,
                         sequence: lineSequence.contains(name) ? lineSequence : cityStations)
    }

    static func currentStation() -> String? {
        selection()?.station
    }

    /// Move the selection by `delta` stations along the
    /// current line's order (wrapping around — for loop
    /// lines the wrap is the real adjacency; for others it
    /// jumps terminus to terminus), and persist station +
    /// line so the next timeline reload shows the same
    /// station on the same line.
    static func step(delta: Int) {
        guard let sel = selection(),
              let cur = sel.sequence.firstIndex(of: sel.station) else { return }
        let next = ((cur + delta) % sel.sequence.count + sel.sequence.count) % sel.sequence.count
        let name = sel.sequence[next]
        let defaults = UserDefaults.standard
        defaults.set(cityKey, forKey: cityStoreKey)
        defaults.set(name, forKey: stationStoreKey)
        if let lineKey = sel.lineKey {
            defaults.set(lineKey, forKey: lineStoreKey)
        } else {
            defaults.removeObject(forKey: lineStoreKey)
        }
        if let legacy = stations().firstIndex(of: name) {
            defaults.set(legacy, forKey: indexStoreKey)
        }
        firstLastLog.notice("static step delta=\(delta) station=\(name, privacy: .public) line=\(sel.lineKey ?? "none", privacy: .public) index=\(next)")
    }
}

/// Plain (non-configuration) AppIntent behind the static
/// widget's 上一站/下一站 buttons. Lives in the appex, so
/// build.sh step 2c harvests it into the appex's
/// Metadata.appintents with the rest of this file.
/// isDiscoverable=false keeps it out of Shortcuts/Siri —
/// it only exists for the widget buttons.
@available(iOS 17.0, *)
struct StaticStationStepIntent: AppIntent {
    static var title: LocalizedStringResource = "切换车站"
    static var description = IntentDescription("切换静态小组件显示的车站")
    static var isDiscoverable: Bool = false

    @Parameter(title: "步进")
    var delta: Int

    init() {}
    init(delta: Int) { self.delta = delta }

    func perform() async throws -> some IntentResult {
        StaticWidgetStationStore.step(delta: delta)
        WidgetCenter.shared.reloadTimelines(ofKind: "FirstLastStaticWidget")
        return .result()
    }
}
