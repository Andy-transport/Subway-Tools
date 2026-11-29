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

    /// Id prefix marking the reconstruction-fallback default
    /// entity (2026-11-30 grey-placeholder fix, round 2): the
    /// station parameter now carries a default entity so intent
    /// reconstruction always has a value — chronod must never
    /// abandon the timeline request over a missing parameter
    /// (device #214: placeholder delivered, timeline never).
    /// The default is a real station （安贞门， verified present
    /// in the appex timetable data) but its id carries this
    /// marker so the timeline can tell "never picked" apart
    /// from a user who genuinely picked 安贞门 (stored id
    /// "bj|安贞门", no marker) and keep showing the
    /// pick-a-station hint for an unconfigured widget.
    static let unpickedIDPrefix = "unpicked|"
    static var fallback: WidgetStationEntity {
        WidgetStationEntity(id: unpickedIDPrefix + "bj|安贞门", name: "安贞门", cityKey: "bj")
    }
    var isFallback: Bool { id.hasPrefix(Self.unpickedIDPrefix) }

    var id: String
    var name: String
    var cityKey: String
    var displayRepresentation: DisplayRepresentation {
        // cityNameFast never loads the index: the AppIntents
        // runtime asks for display representations while
        // constructing/resolving the configuration intent, and
        // that path must do zero file IO (2026-11-29 hang fix).
        DisplayRepresentation(title: "\(name)", subtitle: "\(WidgetData.cityNameFast(cityKey))")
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
        return ids.map { id in
            // The fallback default entity round-trips through
            // here too (its id carries the unpicked marker):
            // strip the marker for name/city parsing but KEEP
            // it in the returned id, so the timeline still
            // sees "never picked" and shows the hint.
            let raw = id.hasPrefix(WidgetStationEntity.unpickedIDPrefix)
                ? String(id.dropFirst(WidgetStationEntity.unpickedIDPrefix.count))
                : id
            let parts = raw.split(separator: "|", maxSplits: 1).map(String.init)
            if parts.count == 2 {
                return WidgetStationEntity(id: id, name: parts[1], cityKey: parts[0])
            }
            firstLastLog.notice("entities(for:) unparseable id=\(id, privacy: .public) - fallback entity")
            return WidgetStationEntity(id: id, name: raw, cityKey: "")
        }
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

    func suggestedEntities() async throws -> [WidgetStationEntity] {
        firstLastLog.notice("suggestedEntities")
        return Array(WidgetData.allStations().prefix(100)).map { entity($0) }
    }

    private func entity(_ item: (city: String, station: String)) -> WidgetStationEntity {
        WidgetStationEntity(id: "\(item.city)|\(item.station)", name: item.station, cityKey: item.city)
    }
}

// MARK: - Configuration intent

@available(iOS 17.0, *)
struct SelectStationIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "首末班车"
    static var description = IntentDescription("查看所选车站各线路、各方向的首班车和末班车时间")

    // Non-optional with a default entity (2026-11-30
    // grey-placeholder fix, round 2): with an optional
    // parameter and no stored value, intent reconstruction
    // could end up with no station at all and chronod never
    // asked for a timeline (placeholder delivered, timeline
    // never — device #214, and the entities(for:) never-drop
    // fix alone did not cure it). A default guarantees the
    // parameter always has a value at reconstruction; the
    // fallback entity's id carries the unpicked marker so
    // the timeline still shows the pick-a-station hint until
    // the user really chooses a station.
    @Parameter(title: "车站", default: WidgetStationEntity.fallback)
    var station: WidgetStationEntity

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
        firstLastLog.notice("snapshot preview=\(context.isPreview) station=\(configuration.station.name, privacy: .public) id=\(configuration.station.id, privacy: .public)")
        return entry(for: configuration, at: Date())
    }

    func timeline(for configuration: SelectStationIntent, in context: Context) async -> Timeline<FirstLastEntry> {
        firstLastLog.notice("timeline station=\(configuration.station.name, privacy: .public) id=\(configuration.station.id, privacy: .public)")
        let now = Date()
        let base = entry(for: configuration, at: now)
        // Refresh at every upcoming first/last moment today and at
        // midnight, so the "next train" highlight flips on time;
        // .atEnd then asks for a fresh timeline (next day's data).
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
        // Reuse the one computed entry's data for every date —
        // only the timestamp changes between entries. (Was:
        // entry(for:) per date, re-running WidgetData.lines()
        // each time; harmless with the cache but needless work
        // inside chronod's tight timeline budget.)
        let entries = Array(Set(dates)).sorted().map { date in
            FirstLastEntry(date: date,
                           configured: base.configured,
                           stationName: base.stationName,
                           cityName: base.cityName,
                           lines: base.lines)
        }
        return Timeline(entries: entries, policy: .atEnd)
    }

    private func entry(for configuration: SelectStationIntent, at date: Date) -> FirstLastEntry {
        let st = configuration.station
        // The fallback default entity means "never picked":
        // keep the unconfigured hint instead of showing
        // 安贞门 data for a widget the user hasn't set up.
        // A user-picked 安贞门 carries the plain "bj|安贞门"
        // id (no marker) and lands in the configured path.
        guard !st.isFallback else {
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

// MARK: - Views

struct FirstLastTrainView: View {
    let entry: FirstLastEntry
    @Environment(\.widgetFamily) private var family

    private var lang: WidgetData.WidgetLanguage { WidgetData.currentLanguage() }

    var body: some View {
        Group {
            if !entry.configured {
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
        }
        .padding(12)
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
        }
        .padding(12)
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
        AppIntentConfiguration(kind: "FirstLastTrainWidget", intent: SelectStationIntent.self, provider: FirstLastProvider()) { entry in
            FirstLastTrainView(entry: entry)
        }
        .configurationDisplayName("首末班车")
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
    // Hardcoded comparison station: bj|安贞门 (Beijing Line 10,
    // verified present in the appex timetable data).
    private let cityKey = "bj"
    private let stationName = "安贞门"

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
        let entries = Array(Set(dates)).sorted().map { date in
            FirstLastEntry(date: date,
                           configured: base.configured,
                           stationName: base.stationName,
                           cityName: base.cityName,
                           lines: base.lines)
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func entry(at date: Date) -> FirstLastEntry {
        FirstLastEntry(date: date,
                       configured: true,
                       stationName: stationName,
                       cityName: WidgetData.cityName(cityKey),
                       lines: WidgetData.lines(city: cityKey, station: stationName))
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
        .configurationDisplayName("首末班车·静态")
        .description("临时对照小组件：静态配置 + 安贞门真实首末班数据")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
