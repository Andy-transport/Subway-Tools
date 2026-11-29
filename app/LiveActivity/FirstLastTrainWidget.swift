import AppIntents
import SwiftUI
import WidgetKit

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
    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(WidgetData.cityName(cityKey))")
    }
}

struct WidgetStationQuery: EntityStringQuery {
    func entities(for ids: [String]) async throws -> [WidgetStationEntity] {
        ids.compactMap { id in
            let parts = id.split(separator: "|", maxSplits: 1).map(String.init)
            guard parts.count == 2, WidgetData.stationExists(city: parts[0], station: parts[1]) else { return nil }
            return WidgetStationEntity(id: id, name: parts[1], cityKey: parts[0])
        }
    }

    func entities(matching s: String) async throws -> [WidgetStationEntity] {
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
        Array(WidgetData.allStations().prefix(100)).map { entity($0) }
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

    @Parameter(title: "车站")
    var station: WidgetStationEntity?

    var parameterSummary: some ParameterSummary {
        Summary("车站 \(\.$station)")
    }

    init() {}
    init(station: WidgetStationEntity?) { self.station = station }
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
        FirstLastEntry(date: Date(), configured: false, stationName: "", cityName: "", lines: [])
    }

    func snapshot(for configuration: SelectStationIntent, in context: Context) async -> FirstLastEntry {
        entry(for: configuration, at: Date())
    }

    func timeline(for configuration: SelectStationIntent, in context: Context) async -> Timeline<FirstLastEntry> {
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
        let entries = Array(Set(dates)).sorted().map { entry(for: configuration, at: $0) }
        return Timeline(entries: entries, policy: .atEnd)
    }

    private func entry(for configuration: SelectStationIntent, at date: Date) -> FirstLastEntry {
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
        }
        .padding(10)
    }

    private var noDataView: some View {
        VStack(alignment: .leading, spacing: 6) {
            stationHeader
            Text(WidgetData.t("widget.noData", lang: lang))
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .padding(12)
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
        return HStack(spacing: 4) {
            Text(WidgetData.t("widget.toward", lang: lang) + d.dir)
                .font(compact ? .caption : .subheadline)
                .lineLimit(1)
            Spacer()
            Text(WidgetData.t("widget.first", lang: lang) + " " + (d.first ?? "—"))
                .font(compact ? .caption : .subheadline)
                .fontWeight(next == "first" ? .bold : .regular)
                .foregroundColor(next == "first" ? accent : .primary)
                .monospacedDigit()
            Text(WidgetData.t("widget.last", lang: lang) + " " + (d.last ?? "—"))
                .font(compact ? .caption : .subheadline)
                .fontWeight(next == "last" ? .bold : .regular)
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
