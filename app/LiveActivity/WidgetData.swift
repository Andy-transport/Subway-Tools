import Foundation

// Lightweight data layer for the home-screen first/last-train widget
// (user 2026-11-29 "加首末班车小组件"). Compiled ONLY into the widget
// extension — deliberately NOT AppIntents.swift: that file imports
// UIKit/CoreLocation/UserNotifications/ImageIO and carries the Siri
// intents + AppShortcutsProvider, none of which belong (or safely
// compile with -application-extension) in the appex. This file
// re-implements just the timetable reading SubwayTimetable does,
// against the SAME data files: build.sh copies web/timetable/*.json
// and the generated timetable/index.json into the appex bundle
// (step 3b), so Bundle.main here (the appex bundle) finds them under
// timetable/ exactly like the app finds its own copies.
//
// Language: the appex cannot read the app's UserDefaults (no App
// Group — sideload signing may not support one), so the metro-lang
// explicit choice is invisible here. Language therefore follows the
// SYSTEM language only, using the same prefix rules as
// SubwayTimetable.currentLanguage()'s system branch. Strings are a
// local trilingual table in the intentT style.

enum WidgetData {
    struct DirEntry {
        let dir: String
        let first: String?
        let last: String?
    }

    struct LineTimes {
        let key: String
        let name: String
        let colorHex: String
        let dirs: [DirEntry]
    }

    // Same order as SubwayTimetable.cityOrder (AppIntents.swift).
    static let cityOrder = ["bj", "sy", "sh", "hb", "dl", "jh", "cz", "cq", "cc", "sz", "cd", "qd", "sjz", "tj", "wx", "gz", "nj", "wh", "hz", "zz", "xa", "su", "hf", "jn", "cs", "fz", "km", "nc", "ly"]

    private static let lock = NSLock()
    private static var indexLoaded = false
    private static var cityNames: [String: String] = [:]
    private static var lineNames: [String: [String: String]] = [:]
    private static var lineColors: [String: [String: String]] = [:]
    private static var cityStations: [String: [String]] = [:]
    private static var timetableCache: [String: [String: [String: [DirEntry]]]] = [:]

    static func loadIndex() {
        lock.lock()
        defer { lock.unlock() }
        guard !indexLoaded else { return }
        indexLoaded = true
        guard let url = Bundle.main.url(forResource: "index", withExtension: "json", subdirectory: "timetable"),
              let data = try? Data(contentsOf: url),
              let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return }
        for (city, raw) in root {
            guard let entry = raw as? [String: Any] else { continue }
            cityNames[city] = entry["name"] as? String ?? city
            lineNames[city] = (entry["lines"] as? [String: String]) ?? [:]
            lineColors[city] = (entry["colors"] as? [String: String]) ?? [:]
            cityStations[city] = (entry["stations"] as? [String]) ?? []
        }
    }

    /// One city's timetable, loaded on demand (the widget only ever
    /// shows one station, so there is no reason to parse all 29
    /// files in the extension's tight memory budget).
    private static func timetable(city: String) -> [String: [String: [DirEntry]]] {
        lock.lock()
        defer { lock.unlock() }
        if let cached = timetableCache[city] { return cached }
        var stations: [String: [String: [DirEntry]]] = [:]
        if let url = Bundle.main.url(forResource: city, withExtension: "json", subdirectory: "timetable"),
           let data = try? Data(contentsOf: url),
           let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
            for (station, rawLines) in root {
                guard let lines = rawLines as? [String: Any] else { continue }
                var byLine: [String: [DirEntry]] = [:]
                for (lineKey, rawDirs) in lines {
                    guard let dirs = rawDirs as? [[String: Any]] else { continue }
                    byLine[lineKey] = dirs.map { d in
                        DirEntry(dir: (d["dir"] as? String) ?? "",
                                 first: d["first"] as? String,
                                 last: d["last"] as? String)
                    }
                }
                stations[station] = byLine
            }
        }
        timetableCache[city] = stations
        return stations
    }

    static func cityName(_ city: String) -> String {
        loadIndex()
        return cityNames[city] ?? city
    }

    static func lineName(city: String, key: String) -> String {
        loadIndex()
        return lineNames[city]?[key] ?? key
    }

    static func lineColor(city: String, key: String) -> String {
        loadIndex()
        return lineColors[city]?[key] ?? ""
    }

    static func allStations() -> [(city: String, station: String)] {
        loadIndex()
        var out: [(city: String, station: String)] = []
        for city in cityOrder {
            for st in cityStations[city] ?? [] { out.append((city, st)) }
        }
        return out
    }

    static func stationExists(city: String, station: String) -> Bool {
        loadIndex()
        return (cityStations[city] ?? []).contains(station)
    }

    /// Line keys in display order: numeric keys ascending first,
    /// then the rest alphabetically (same rule as SubwayTimetable).
    static func sortedLineKeys(_ keys: [String]) -> [String] {
        keys.sorted { a, b in
            switch (Int(a), Int(b)) {
            case let (x?, y?): return x < y
            case (_?, nil): return true
            case (nil, _?): return false
            default: return a < b
            }
        }
    }

    /// First/last trains for one station, grouped by line. Empty
    /// when the station has no timetable data — the widget then
    /// shows a placeholder instead of inventing times.
    static func lines(city: String, station: String) -> [LineTimes] {
        loadIndex()
        let byLine = timetable(city: city)[station] ?? [:]
        return sortedLineKeys(Array(byLine.keys)).map { key in
            LineTimes(key: key,
                      name: lineName(city: city, key: key),
                      colorHex: lineColor(city: city, key: key),
                      dirs: byLine[key] ?? [])
        }
    }

    // MARK: - Language (system-only; see file header)

    enum WidgetLanguage {
        case zhHans, zhHant, english
        var i18nIndex: Int {
            switch self {
            case .zhHans: return 0
            case .zhHant: return 1
            case .english: return 2
            }
        }
    }

    static func currentLanguage() -> WidgetLanguage {
        let sys = Locale.preferredLanguages.first ?? Bundle.main.preferredLocalizations.first ?? ""
        if sys.hasPrefix("zh-Hant") || sys.hasPrefix("zh-HK") || sys.hasPrefix("zh-TW") || sys.hasPrefix("zh-MO") { return .zhHant }
        if sys.hasPrefix("en") { return .english }
        return .zhHans
    }

    private static let widgetStrings: [String: [String]] = [
        "widget.title": ["首末班车", "首末班車", "First & Last Trains"],
        "widget.first": ["首", "首", "First"],
        "widget.last": ["末", "末", "Last"],
        "widget.toward": ["往", "往", "To "],
        "widget.noData": ["暂无时刻表数据", "暫無時刻表資料", "No timetable data yet"],
        "widget.pickHint": ["长按小组件选择车站", "長按小工具選擇車站", "Long-press to pick a station"],
        "widget.moreLines": ["还有 {n} 条线路", "還有 {n} 條線路", "{n} more lines"],
    ]

    static func t(_ key: String, lang: WidgetLanguage, vars: [String: String] = [:]) -> String {
        let arr = widgetStrings[key] ?? [key, key, key]
        var s = arr[lang.i18nIndex]
        for (k, v) in vars { s = s.replacingOccurrences(of: "{" + k + "}", with: v) }
        return s
    }
}
