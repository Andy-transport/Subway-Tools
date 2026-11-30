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
// second extension. StaticConfiguration: the station is picked
// with the 上一站/下一站 buttons on the widget itself
// (StaticStationStepIntent, iOS 17+); on iOS 16 the widget is
// read-only. All data comes from WidgetData (the timetable JSON
// copies build.sh puts in the appex bundle); a station without
// data shows a placeholder — times are never invented.
//
// The AppIntent-configured variant (FirstLastTrainWidget /
// FirstLastTrainWidgetV2) and the temporary diagnostic widget
// were removed 2026-12-01: on device the system never delivered
// the dynamic widget's timeline (eternal grey placeholder,
// confirmed with a fresh widget kind).
//
// Later the same day the user asked for a widget editable via
// the system's long-press「编辑小组件」panel ("可以在小组件编辑
// 车站" → 第一种）. The new FirstLastEditableWidget below is a
// deliberately different attempt: its configuration intent
// carries ONE plain String parameter (station name) — no
// AppEntity / EntityQuery anywhere — so intent reconstruction
// never goes through entity resolution, the path the old
// dynamic widget stalled in. The static widget above stays
// untouched as the fallback.

// MARK: - Timeline

struct FirstLastEntry: TimelineEntry {
    let date: Date
    let configured: Bool
    let stationName: String
    let cityName: String
    let lines: [WidgetData.LineTimes]
    /// Static-widget station switcher (2026-11-30, user request
    /// "静态小组件添加自己切换车站"): true for entries from
    /// FirstLastStaticProvider — the view then shows the
    /// 上一站/下一站 buttons (iOS 17+ Button(intent:)).
    var stationSwitcher: Bool = false
    /// Editable-widget lookup failure (2026-12-01): the typed
    /// station name matched no station in the bundled data —
    /// the view shows「未找到该车站」instead of the no-data
    /// placeholder. Never set by the static provider.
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

    /// Editable widget only: the name typed in「编辑小组件」
    /// matched no bundled station. Shows the typed name back
    /// so the user can see what to fix; no times invented.
    private var notFoundView: some View {
        VStack(alignment: .leading, spacing: 6) {
            stationHeader
            Text(WidgetData.t("widget.notFound", lang: lang))
                .font(.subheadline)
                .foregroundColor(.secondary)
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

    /// Static-widget station stepper (2026-11-30): 上一站 /
    /// 下一站 buttons cycling along the CURRENT line's
    /// station order (routes.json sequence via the index's
    /// lineStations; the persisted line key keeps an
    /// interchange station stepping on the same line — there
    /// is no line-switching UI, per the user's "不包括线路").
    /// Interactive widgets need iOS 17+ (Button(intent:));
    /// below that the row is omitted and the static widget
    /// keeps showing its stored station. Only rendered when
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
    /// directions, computed from entry.date (the static
    /// provider now emits 30-minute entries so the countdown
    /// stays fresh). Medium only — small has no room. Grid
    /// estimates are labelled 预估; the first/last trains are
    /// real times.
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

// MARK: - Static widget
//
// StaticConfiguration + real WidgetData. Promoted from the
// 2026-11-29 comparison widget to the formal first/last-train
// widget on 2026-11-30; the AppIntent-configured variant and
// the diagnostic widget were removed 2026-12-01 (see header).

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
        // Refresh at every upcoming first/last moment today
        // plus midnight, .atEnd.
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
        // UserDefaults); fall back to the default station when
        // the store has nothing usable.
        let name = StaticWidgetStationStore.currentStation() ?? stationName
        return FirstLastEntry(date: date,
                              configured: true,
                              stationName: name,
                              cityName: WidgetData.cityName(cityKey),
                              lines: WidgetData.lines(city: cityKey, station: name),
                              stationSwitcher: true)
    }

    /// "05:35" -> today's Date at 05:35, or nil when already
    /// past. Times before 04:00 count as after-midnight
    /// (tomorrow).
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
    /// Shown when nothing is stored yet.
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

// MARK: - Editable widget (2026-12-01)
//
// User request: pick the station from the system's
// long-press「编辑小组件」panel ("小组件改一下，可以在小组件
// 编辑车站" → 第一种）. This is the second attempt at an
// AppIntent-configured widget after the entity-based one
// (FirstLastTrainWidget/V2, removed the same day) never got
// its timeline delivered on device — the probe proved the
// stall was in configuration-intent reconstruction, which
// for that widget meant resolving a WidgetStationEntity
// through an EntityQuery. This attempt removes that whole
// path: the configuration intent carries a single plain
// String (the station name as typed), so reconstruction is
// pure string decoding. The provider then looks the name up
// in the bundled timetable data (all cities, cityOrder
// order — 北京 wins same-name ties); an unknown name shows
// the「未找到该车站」view instead of crashing or inventing
// times. AppIntentConfiguration needs iOS 17+, so the
// widget is gated and simply not registered on iOS 16.
// The static widget above is untouched and remains the
// fallback. Intent + provider live in this file, so build.sh
// step 2c harvests them with the rest of the appex sources.

@available(iOS 17.0, *)
struct SelectStationNameIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "首末班车·可编辑"
    static var description = IntentDescription("选择小组件显示的车站")

    @Parameter(title: "车站", default: "安贞门")
    var stationName: String

    static var parameterSummary: some ParameterSummary {
        Summary("车站 \(\.$stationName)")
    }
}

@available(iOS 17.0, *)
struct FirstLastEditableProvider: AppIntentTimelineProvider {
    typealias Entry = FirstLastEntry
    typealias Intent = SelectStationNameIntent

    func placeholder(in context: Context) -> FirstLastEntry {
        firstLastLog.notice("editable placeholder")
        return FirstLastEntry(date: Date(), configured: true,
                              stationName: "安贞门",
                              cityName: WidgetData.cityName("bj"),
                              lines: [])
    }

    func snapshot(for configuration: SelectStationNameIntent, in context: Context) async -> FirstLastEntry {
        firstLastLog.notice("editable snapshot preview=\(context.isPreview)")
        return entry(at: Date(), stationName: configuration.stationName)
    }

    func timeline(for configuration: SelectStationNameIntent, in context: Context) async -> Timeline<FirstLastEntry> {
        firstLastLog.notice("editable timeline station=\(configuration.stationName, privacy: .public)")
        let now = Date()
        let base = entry(at: now, stationName: configuration.stationName)
        // Same refresh cadence as the static provider: every
        // upcoming first/last moment today, midnight, plus a
        // 30-minute cadence for 12 hours so the next-train
        // estimate line stays fresh; .atEnd reloads after.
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
                           stationSwitcher: false,
                           notFound: base.notFound)
        }
        return Timeline(entries: entries, policy: .atEnd)
    }

    /// Resolve the typed station name against the bundled
    /// data. Exact match after trimming whitespace; the
    /// first hit in WidgetData.cityOrder wins (so a name
    /// shared by several cities resolves to 北京 first).
    /// No hit → notFound entry (the view shows the typed
    /// name +「未找到该车站」); never a crash, never
    /// invented times.
    private func entry(at date: Date, stationName raw: String) -> FirstLastEntry {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let hit = WidgetData.allStations().first(where: { $0.station == name }) {
            return FirstLastEntry(date: date,
                                  configured: true,
                                  stationName: hit.station,
                                  cityName: WidgetData.cityName(hit.city),
                                  lines: WidgetData.lines(city: hit.city, station: hit.station))
        }
        firstLastLog.notice("editable station not found name=\(name, privacy: .public)")
        return FirstLastEntry(date: date,
                              configured: true,
                              stationName: name,
                              cityName: "",
                              lines: [],
                              notFound: true)
    }

    /// "05:35" -> today's Date at 05:35, or nil when already
    /// past. Times before 04:00 count as after-midnight
    /// (tomorrow). Mirrors the static provider's helper.
    private func dateToday(for time: String?, after now: Date, calendar: Calendar) -> Date? {
        guard let mins = minutes(of: time) else { return nil }
        let dayStart = calendar.startOfDay(for: now)
        var date = dayStart.addingTimeInterval(TimeInterval(mins * 60))
        if mins < 4 * 60 { date = date.addingTimeInterval(24 * 3600) }
        return date > now ? date : nil
    }
}

@available(iOS 17.0, *)
struct FirstLastEditableWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "FirstLastEditableWidget",
                               intent: SelectStationNameIntent.self,
                               provider: FirstLastEditableProvider()) { entry in
            FirstLastTrainView(entry: entry)
        }
        .configurationDisplayName("首末班车·可编辑")
        .description("长按小组件，在「编辑小组件」里输入车站名，显示该站各线路、各方向的首班车和末班车时间")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
