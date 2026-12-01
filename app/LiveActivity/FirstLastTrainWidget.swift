import AppIntents
import SwiftUI
import WidgetKit
import os

// Logger for the first/last-train widget's provider/intent
// entry points. Read via Console.app (filter subsystem
// com.andytransport.metro.LiveActivityWidget) or `log stream`
// on a Mac.
let firstLastLog = Logger(subsystem: "com.andytransport.metro.LiveActivityWidget", category: "FirstLastWidget")

// Home-screen first/last-train widget (user 2026-11-29
// "加首末班车小组件"). Lives in the SAME LiveActivityWidget appex as
// the Live Activity (WidgetBundle in LiveActivityWidget.swift) — no
// second extension. All data comes from WidgetData (the timetable
// JSON copies build.sh puts in the appex bundle); a station without
// data shows a placeholder — times are never invented.
//
// History: the entity-based AppIntent-configured variant
// (FirstLastTrainWidget / FirstLastTrainWidgetV2) and the temporary
// diagnostic widget were removed 2026-12-01: on device the system
// never delivered the dynamic widget's timeline (eternal grey
// placeholder, confirmed with a fresh widget kind) — the probe
// proved the stall was in configuration-intent reconstruction,
// i.e. resolving a WidgetStationEntity through an EntityQuery.
//
// Later the same day the user asked for a widget editable via
// the system's long-press「编辑小组件」panel ("可以在小组件编辑
// 车站" → 第一种）, then asked to merge that editing INTO the
// static widget ("在静态小组件加可编辑") — ONE widget only.
// So the single first/last-train widget (kind
// "FirstLastStaticWidget", unchanged) is now:
//   • iOS 17+: AppIntentConfiguration whose configuration intent
//     (SelectStationNameIntent) carries ONE plain String parameter
//     (station name as typed) — no AppEntity / EntityQuery
//     anywhere, so intent reconstruction never goes through the
//     entity-resolution path the old dynamic widget stalled in.
//   • iOS 16: StaticConfiguration (AppIntentConfiguration does
//     not exist there), same kind, read-only.
// Both configurations keep the 上一站/下一站 buttons
// (StaticStationStepIntent, rendered iOS 17+ only). The edit
// panel and the buttons share one selection through
// StaticWidgetStationStore with a fixed priority (see resolve()
// there): a CHANGED panel name wins and is written into the
// store; an unchanged panel name leaves the button-stepped
// station in charge. Existing home-screen instances keep the
// same kind, so the system migrates them to the new
// configuration type with a default intent; the store's
// baseline seeding keeps that default from overriding a
// station the user had already picked with the buttons.

// MARK: - Timeline

struct FirstLastEntry: TimelineEntry {
    let date: Date
    let configured: Bool
    let stationName: String
    let cityName: String
    /// City key for data lookups (full-day table); display
    /// uses cityName.
    var cityKey: String = "bj"
    let lines: [WidgetData.LineTimes]
    /// Station switcher (2026-11-30, user request
    /// "静态小组件添加自己切换车站"): true for entries from both
    /// providers — the view then shows the 上一站/下一站 buttons
    /// (iOS 17+ Button(intent:); the row itself is
    /// availability-gated, so iOS 16 stays read-only).
    var stationSwitcher: Bool = false
    /// Edit-panel lookup failure (2026-12-01): the station name
    /// typed in「编辑小组件」matched no station in the bundled
    /// data — the view shows「未找到该车站」instead of the
    /// no-data placeholder. Only set by the configurable
    /// provider; the button row stays available on that view
    /// as an escape hatch back to the stored station.
    var notFound: Bool = false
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
    case scheduled   // real departure from the full-day table (Beijing)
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
    /// 区间车 (full-table data only).
    var isShort: Bool = false
}

/// Mirror of the web nextTrains() single-next logic: last
/// before first means cross-midnight (+1440); after midnight
/// still counts as yesterday's service day while within it.
func nextTrainEstimate(first: String?, last: String?, at date: Date,
                       headwayAt: ((Double) -> Double)? = nil) -> NextTrainEstimate? {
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
    // Walk from the first train by the headway in force at
    // each departure (Shanghai official periods via headwayAt;
    // constant 6 elsewhere -- identical to the old grid).
    var t = f
    var steps = 0
    while t < svc && steps < 4000 {
        t += max(0.5, headwayAt?(t) ?? 6.0); steps += 1
    }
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
            if !entry.configured {
                unconfiguredView
            } else if entry.notFound {
                notFoundView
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
        guard entry.configured, !entry.notFound, !entry.stationName.isEmpty else { return nil }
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

    /// The name typed in「编辑小组件」matched no bundled
    /// station. Shows the typed name back so the user can see
    /// what to fix; no times invented. The button row stays:
    /// stepping returns to the last stored (valid) station,
    /// so a typo never traps the widget on this view.
    private var notFoundView: some View {
        VStack(alignment: .leading, spacing: 6) {
            stationHeader
            Text(WidgetData.t("widget.notFound", lang: lang))
                .font(.subheadline)
                .foregroundColor(.secondary)
            stationSwitcherRow
        }
        .padding(12)
    }

    private var noDataView: some View {
        VStack(alignment: .leading, spacing: 6) {
            stationHeader
            Text(WidgetData.t("widget.noData", lang: lang))
                .font(.subheadline)
                .foregroundColor(.secondary)
            stationSwitcherRow
        }
        .padding(12)
    }

    /// Station stepper (2026-11-30): 上一站 / 下一站 buttons
    /// cycling along the CURRENT line's station order
    /// (routes.json sequence via the index's lineStations;
    /// the persisted line key keeps an interchange station
    /// stepping on the same line — there is no
    /// line-switching UI, per the user's "不包括线路").
    /// Interactive widgets need iOS 17+ (Button(intent:));
    /// below that the row is omitted and the widget keeps
    /// showing its stored station. Only rendered when
    /// entry.stationSwitcher is set.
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
            stationSwitcherRow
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
            nextTrainRow
            stationSwitcherRow
        }
        .padding(12)
    }

    /// Next-train estimate line (2026-12-01): the soonest
    /// upcoming departure across ALL of the station's lines /
    /// directions, computed from entry.date (both providers
    /// emit 30-minute entries so the countdown stays fresh).
    /// Medium only — small has no room. Grid estimates are
    /// labelled 预估; the first/last trains are real times.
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
                case .scheduled:
                    let short = est.isShort ? "（\(WidgetData.t("widget.short", lang: lang))）" : ""
                    return "\(WidgetData.t("widget.next", lang: lang)) \(pick.lineName) \(toward) \(est.timeText) · \(wait)\(short)"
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
                // Beijing directions with a full-day table use
                // real departures; the rest keep the grid.
                let est = WidgetData.fullNextEstimate(city: entry.cityKey,
                                                      station: entry.stationName,
                                                      line: line.key, dir: d.dir,
                                                      at: entry.date)
                    ?? nextTrainEstimate(first: d.first, last: d.last, at: entry.date,
                                         headwayAt: WidgetData.shHeadwayAt(
                                            city: entry.cityKey, line: line.key,
                                            station: entry.stationName, dir: d.dir,
                                            at: entry.date))
                guard let est = est else { continue }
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

// MARK: - Shared timeline cadence
//
// Both providers refresh at every upcoming first/last moment
// today plus midnight, .atEnd — and (2026-12-01, for the
// next-train estimate line, which counts down from
// entry.date) on a 30-minute cadence for the next 12 hours
// (24 entries; .atEnd reloads after the last one), so the
// countdown never goes stale for hours mid-service.

/// "05:35" -> today's Date at 05:35, or nil when already
/// past. Times before 04:00 count as after-midnight
/// (tomorrow).
func firstLastDateToday(for time: String?, after now: Date, calendar: Calendar) -> Date? {
    guard let mins = minutes(of: time) else { return nil }
    let dayStart = calendar.startOfDay(for: now)
    var date = dayStart.addingTimeInterval(TimeInterval(mins * 60))
    if mins < 4 * 60 { date = date.addingTimeInterval(24 * 3600) }
    return date > now ? date : nil
}

func firstLastTimelineEntries(base: FirstLastEntry, now: Date) -> [FirstLastEntry] {
    var dates: [Date] = [now]
    let cal = Calendar.current
    for line in base.lines {
        for d in line.dirs {
            for t in [d.first, d.last] {
                if let date = firstLastDateToday(for: t, after: now, calendar: cal) {
                    dates.append(date)
                }
            }
        }
    }
    if let midnight = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)) {
        dates.append(midnight)
    }
    var step = now
    while step < now.addingTimeInterval(12 * 3600) {
        step = step.addingTimeInterval(30 * 60)
        dates.append(step)
    }
    return Array(Set(dates)).sorted().map { date in
        FirstLastEntry(date: date,
                       configured: base.configured,
                       stationName: base.stationName,
                       cityName: base.cityName,
                       cityKey: base.cityKey,
                       lines: base.lines,
                       stationSwitcher: base.stationSwitcher,
                       notFound: base.notFound)
    }
}

// MARK: - Static widget (iOS 16 fallback)
//
// StaticConfiguration + real WidgetData. Promoted from the
// 2026-11-29 comparison widget to the formal first/last-train
// widget on 2026-11-30. Since the 2026-12-01 merge this is
// the iOS 16 form of the single first/last-train widget
// (AppIntentConfiguration needs iOS 17+): same kind, same
// store, read-only — the button row is availability-gated
// away in the view, and there is no edit panel on iOS 16.
// The station (and its city) come from
// StaticWidgetStationStore; 安贞门/北京 remain the fallback
// when nothing is stored yet.

struct FirstLastStaticProvider: TimelineProvider {
    func placeholder(in context: Context) -> FirstLastEntry {
        firstLastLog.notice("static placeholder")
        return FirstLastEntry(date: Date(), configured: true,
                              stationName: StaticWidgetStationStore.defaultStationName,
                              cityName: WidgetData.cityName(StaticWidgetStationStore.defaultCityKey),
                              lines: [])
    }

    func getSnapshot(in context: Context, completion: @escaping (FirstLastEntry) -> Void) {
        firstLastLog.notice("static snapshot preview=\(context.isPreview)")
        completion(entry(at: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FirstLastEntry>) -> Void) {
        firstLastLog.notice("static timeline")
        let now = Date()
        completion(Timeline(entries: firstLastTimelineEntries(base: entry(at: now), now: now),
                            policy: .atEnd))
    }

    private func entry(at date: Date) -> FirstLastEntry {
        // City + station come from the stepper store
        // (extension's own UserDefaults); fall back to the
        // defaults when the store has nothing usable.
        let sel = StaticWidgetStationStore.currentSelection()
        let city = sel?.city ?? StaticWidgetStationStore.defaultCityKey
        let name = sel?.station ?? StaticWidgetStationStore.defaultStationName
        return FirstLastEntry(date: date,
                              configured: true,
                              stationName: name,
                              cityName: WidgetData.cityName(city),
                              cityKey: city,
                              lines: WidgetData.lines(city: city, station: name),
                              stationSwitcher: true)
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

// MARK: - Widget station store (2026-11-30, merged 2026-12-01)
//
// One selection shared by every way of picking the station:
//   • the 上一站/下一站 buttons on the widget itself (user
//     request "自己选择车站", 2026-11-30) — step along the
//     CURRENT line's station order (routes.json sequence,
//     carried into the appex in timetable/index.json's
//     lineStations field); no line-switching UI (user
//     clarification "不包括线路") — the line is whichever
//     line the current station was reached on, persisted
//     alongside the station so an interchange station keeps
//     stepping on the same line;
//   • the「编辑小组件」panel's 车站 name (iOS 17+, merged
//     into this widget 2026-12-01) — resolved across ALL
//     bundled cities in cityOrder order （北京 wins
//     same-name ties), so the store is city-aware now; the
//     buttons then step within the adopted city/line.
// State lives in the EXTENSION's own UserDefaults.standard
// (no suiteName, no App Group — the appex has no App Group
// entitlement and its data path is the bundled timetable/
// anyway). The keys predate the merge (the widget was
// Beijing-only then); stored values stay valid — "bj" is
// just one of the cities the store can now hold.
//
// Panel-vs-button priority (resolve below): the last panel
// value seen is persisted. A panel value DIFFERENT from it
// means the user just edited the panel → the panel wins and
// its station is written into the store. An UNCHANGED panel
// value leaves the store (i.e. the buttons) in charge. The
// very first sighting only seeds the baseline when a
// station is already stored, so the default intent the
// system synthesizes for a migrated static instance can
// never override a station picked with the buttons.
// Interactive widget buttons need iOS 17+; the step intent
// is gated, and FirstLastTrainView only renders the buttons
// inside an #available check, so 16.1 keeps the old
// read-only widget.

enum StaticWidgetStationStore {
    /// Fallback city when nothing (valid) is stored yet.
    static let defaultCityKey = "bj"
    /// Shown when nothing is stored yet.
    static let defaultStationName = "安贞门"

    private static let cityStoreKey = "staticWidget.city"
    /// Legacy (pre-line-order) selection: index into the
    /// stored city's station list. Still written on every
    /// step/adopt so a rollback build keeps the same
    /// station; read only as a migration fallback when no
    /// station name is stored.
    private static let indexStoreKey = "staticWidget.stationIndex"
    private static let stationStoreKey = "staticWidget.stationName"
    private static let lineStoreKey = "staticWidget.lineKey"
    /// Last「编辑小组件」panel value the configurable
    /// provider has seen (2026-12-01 merge). Compared
    /// against the incoming configuration on every timeline
    /// to tell "user just edited the panel" apart from
    /// "panel unchanged, buttons are in charge".
    private static let panelStoreKey = "staticWidget.panelStationName"

    /// All stations of one city, in the timetable index's
    /// order (stable across launches). Fallback sequence
    /// when no per-line order is available.
    static func stations(city: String) -> [String] {
        WidgetData.allStations().filter { $0.city == city }.map { $0.station }
    }

    /// The stored city when it still has stations in the
    /// bundled data, else the default city.
    private static func storedCity() -> String {
        if let city = UserDefaults.standard.string(forKey: cityStoreKey),
           !stations(city: city).isEmpty {
            return city
        }
        return defaultCityKey
    }

    private struct Selection {
        let city: String
        let station: String
        let lineKey: String?
        /// The sequence stepping walks: the current line's
        /// stations in line order, or the whole city list
        /// when no line sequence is available.
        let sequence: [String]
    }

    /// Resolve the persisted selection. City: the stored
    /// city (validated against the bundled data), else the
    /// default city. Station: stored name (validated
    /// against the city's list), else the legacy stored
    /// index, else the default station. Line: the stored
    /// line key when its sequence still contains the
    /// station, else the station's first line in display
    /// order (WidgetData.lineKeys).
    private static func selection() -> Selection? {
        let city = storedCity()
        let cityStations = stations(city: city)
        guard !cityStations.isEmpty else { return nil }
        let defaults = UserDefaults.standard
        var station: String? = nil
        if let name = defaults.string(forKey: stationStoreKey),
           cityStations.contains(name) {
            station = name
        }
        if station == nil,
           let idx = defaults.object(forKey: indexStoreKey) as? Int,
           cityStations.indices.contains(idx) {
            station = cityStations[idx]
        }
        let name = station ?? (cityStations.contains(defaultStationName) ? defaultStationName : cityStations[0])
        var lineKey: String? = nil
        if let storedLine = defaults.string(forKey: lineStoreKey),
           WidgetData.lineStationSequence(city: city, lineKey: storedLine).contains(name) {
            lineKey = storedLine
        }
        if lineKey == nil {
            lineKey = WidgetData.lineKeys(city: city, station: name).first
        }
        let lineSequence = lineKey.map { WidgetData.lineStationSequence(city: city, lineKey: $0) } ?? []
        return Selection(city: city,
                         station: name,
                         lineKey: lineKey,
                         sequence: lineSequence.contains(name) ? lineSequence : cityStations)
    }

    /// The station the widget should show right now (city +
    /// name), or nil when the bundled data has no stations
    /// at all.
    static func currentSelection() -> (city: String, station: String)? {
        guard let sel = selection() else { return nil }
        return (sel.city, sel.station)
    }

    /// Persist a selection (city + station + first line +
    /// legacy index) so the next timeline reload shows the
    /// same station on the same line.
    private static func persist(city: String, station: String, lineKey: String?) {
        let defaults = UserDefaults.standard
        defaults.set(city, forKey: cityStoreKey)
        defaults.set(station, forKey: stationStoreKey)
        if let lineKey = lineKey {
            defaults.set(lineKey, forKey: lineStoreKey)
        } else {
            defaults.removeObject(forKey: lineStoreKey)
        }
        if let legacy = stations(city: city).firstIndex(of: station) {
            defaults.set(legacy, forKey: indexStoreKey)
        }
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
        persist(city: sel.city, station: name, lineKey: sel.lineKey)
        firstLastLog.notice("static step delta=\(delta) station=\(name, privacy: .public) line=\(sel.lineKey ?? "none", privacy: .public) index=\(next)")
    }

    /// Apply the panel-vs-button priority for one
    /// configuration value and return what to display:
    ///   • panel value never seen before AND a station is
    ///     already stored → seed the baseline only, display
    ///     the stored station (migration protection: the
    ///     default intent synthesized for a migrated static
    ///     instance must not override a button-picked
    ///     station);
    ///   • panel value changed (or first sighting with an
    ///     empty store) → the panel wins: resolve the typed
    ///     name across all bundled cities (cityOrder order,
    ///     北京 wins same-name ties); a hit is persisted as
    ///     the new selection, a miss displays notFound and
    ///     leaves the stored station untouched;
    ///   • panel value unchanged → the store (buttons) wins.
    /// `mutate` is false for snapshots (gallery / edit-panel
    /// previews must not persist anything); the returned
    /// display value is computed the same way either way.
    static func resolve(panelName raw: String, mutate: Bool) -> (city: String, station: String, notFound: Bool) {
        let panel = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let defaults = UserDefaults.standard
        let lastPanel = defaults.string(forKey: panelStoreKey)
        let stored = currentSelection()

        func adoptPanel() -> (city: String, station: String, notFound: Bool) {
            if mutate { defaults.set(panel, forKey: panelStoreKey) }
            if let hit = WidgetData.allStations().first(where: { $0.station == panel }) {
                if mutate {
                    persist(city: hit.city, station: hit.station,
                            lineKey: WidgetData.lineKeys(city: hit.city, station: hit.station).first)
                }
                firstLastLog.notice("configurable adopt panel station=\(hit.station, privacy: .public) city=\(hit.city, privacy: .public)")
                return (hit.city, hit.station, false)
            }
            firstLastLog.notice("configurable panel station not found name=\(panel, privacy: .public)")
            return ("", panel, true)
        }

        guard let lastPanel = lastPanel else {
            // First sighting of any panel value.
            if let stored = stored {
                if mutate { defaults.set(panel, forKey: panelStoreKey) }
                firstLastLog.notice("configurable seed panel baseline=\(panel, privacy: .public) keep stored=\(stored.station, privacy: .public)")
                return (stored.city, stored.station, false)
            }
            return adoptPanel()
        }
        if panel != lastPanel {
            return adoptPanel()
        }
        if let stored = stored {
            return (stored.city, stored.station, false)
        }
        return adoptPanel()
    }
}

/// Plain (non-configuration) AppIntent behind the widget's
/// 上一站/下一站 buttons. Lives in the appex, so build.sh
/// step 2c harvests it into the appex's Metadata.appintents
/// with the rest of this file. isDiscoverable=false keeps
/// it out of Shortcuts/Siri — it only exists for the widget
/// buttons. The reload targets the single first/last-train
/// kind, shared by both configurations.
@available(iOS 17.0, *)
struct StaticStationStepIntent: AppIntent {
    static var title: LocalizedStringResource = "切换车站"
    static var description = IntentDescription("切换首末班车小组件显示的车站")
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

// MARK: - Configurable widget (iOS 17+, merged 2026-12-01)
//
// The iOS 17+ form of the single first/last-train widget:
// AppIntentConfiguration under the SAME kind as the static
// widget ("FirstLastStaticWidget"), so existing home-screen
// instances migrate in place instead of being orphaned.
// User request: pick the station from the system's
// long-press「编辑小组件」panel ("小组件改一下，可以在小组件
// 编辑车站" → 第一种）, merged into the static widget
// ("在静态小组件加可编辑") rather than a second widget.
//
// This is the second attempt at an AppIntent-configured
// widget after the entity-based one (FirstLastTrainWidget/
// V2, removed the same day) never got its timeline
// delivered on device — the probe proved the stall was in
// configuration-intent reconstruction, which for that
// widget meant resolving a WidgetStationEntity through an
// EntityQuery. This attempt removes that whole path: the
// configuration intent carries a single plain String (the
// station name as typed), so reconstruction is pure string
// decoding. The provider hands the name to
// StaticWidgetStationStore.resolve, which applies the
// panel-vs-button priority (panel changed → panel wins and
// is persisted; panel unchanged → the button-stepped
// station stands) and looks the name up across all bundled
// cities (cityOrder order — 北京 wins same-name ties); an
// unknown name shows the「未找到该车站」view instead of
// crashing or inventing times. Entries keep
// stationSwitcher=true, so the 上一站/下一站 buttons stay
// on this configuration too. AppIntentConfiguration needs
// iOS 17+; on iOS 16 the bundle registers the static form
// above under the same kind. Intent + provider live in
// this file, so build.sh step 2c harvests them with the
// rest of the appex sources.

@available(iOS 17.0, *)
struct SelectStationNameIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "首末班车"
    static var description = IntentDescription("选择小组件显示的车站")

    @Parameter(title: "车站", default: "安贞门")
    var stationName: String

    static var parameterSummary: some ParameterSummary {
        Summary("车站 \(\.$stationName)")
    }
}

@available(iOS 17.0, *)
struct FirstLastConfigurableProvider: AppIntentTimelineProvider {
    typealias Entry = FirstLastEntry
    typealias Intent = SelectStationNameIntent

    func placeholder(in context: Context) -> FirstLastEntry {
        firstLastLog.notice("configurable placeholder")
        return FirstLastEntry(date: Date(), configured: true,
                              stationName: StaticWidgetStationStore.defaultStationName,
                              cityName: WidgetData.cityName(StaticWidgetStationStore.defaultCityKey),
                              lines: [])
    }

    func snapshot(for configuration: SelectStationNameIntent, in context: Context) async -> FirstLastEntry {
        firstLastLog.notice("configurable snapshot preview=\(context.isPreview)")
        // Snapshots (gallery / edit-panel previews) must not
        // persist anything — resolve with mutate=false.
        return entry(at: Date(), panelName: configuration.stationName, mutate: false)
    }

    func timeline(for configuration: SelectStationNameIntent, in context: Context) async -> Timeline<FirstLastEntry> {
        firstLastLog.notice("configurable timeline station=\(configuration.stationName, privacy: .public)")
        let now = Date()
        let base = entry(at: now, panelName: configuration.stationName, mutate: true)
        return Timeline(entries: firstLastTimelineEntries(base: base, now: now),
                        policy: .atEnd)
    }

    /// One entry for a panel value, through the store's
    /// priority rule. A resolved station carries its
    /// first/last times; an unresolved typed name becomes
    /// the notFound entry (typed name +「未找到该车站」,
    /// buttons still shown) — never a crash, never
    /// invented times.
    private func entry(at date: Date, panelName: String, mutate: Bool) -> FirstLastEntry {
        let resolved = StaticWidgetStationStore.resolve(panelName: panelName, mutate: mutate)
        if resolved.notFound {
            return FirstLastEntry(date: date,
                                  configured: true,
                                  stationName: resolved.station,
                                  cityName: "",
                                  lines: [],
                                  stationSwitcher: true,
                                  notFound: true)
        }
        return FirstLastEntry(date: date,
                              configured: true,
                              stationName: resolved.station,
                              cityName: WidgetData.cityName(resolved.city),
                              cityKey: resolved.city,
                              lines: WidgetData.lines(city: resolved.city, station: resolved.station),
                              stationSwitcher: true)
    }
}

@available(iOS 17.0, *)
struct FirstLastConfigurableWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "FirstLastStaticWidget",
                               intent: SelectStationNameIntent.self,
                               provider: FirstLastConfigurableProvider()) { entry in
            FirstLastTrainView(entry: entry)
        }
        .configurationDisplayName("首末班车")
        .description("长按小组件，在「编辑小组件」里输入车站名，或点小组件上的按钮切换车站，显示该站各线路、各方向的首班车和末班车时间")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
