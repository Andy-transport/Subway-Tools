import Foundation

// Minimal timetable-index reader for the WidgetIntents.appex
// INExtension handler (2026-12-02). The handler only needs
// city display names and station names for the widget edit
// panel's option lists, both of which live in
// timetable/index.json (build.sh copies that one file into
// this appex). Deliberately NOT WidgetData.swift: that file's
// fullNextEstimate returns NextTrainEstimate from
// FirstLastTrainWidget.swift, which would drag
// SwiftUI/WidgetKit/AppIntents into an intents-service
// process. This mirrors only the index fields
// WidgetData.loadIndex() reads (name + stations per city);
// keep the two in sync if the index format ever changes.

enum WidgetIntentData {
    // Same order as WidgetData.cityOrder /
    // SubwayTimetable.cityOrder.
    static let cityOrder = ["bj", "sy", "sh", "hb", "dl", "jh", "cz", "cq", "cc", "sz", "cd", "qd", "sjz", "tj", "wx", "gz", "nj", "wh", "hz", "zz", "xa", "su", "hf", "jn", "cs", "fz", "km", "nc", "ly", "dg", "ty", "nt", "lz", "hhht", "tz", "chuzhou", "fs", "gy", "nn", "nb", "sx", "wlmq", "wz", "wuhu", "xm", "xz", "hk", "mo", "tc", "tyu", "tp", "kh"]

    private static let lock = NSLock()
    private static var loaded = false
    private static var names: [String: String] = [:]
    private static var stations: [String: [String]] = [:]

    private static func load() {
        // Same double-checked pattern as WidgetData.loadIndex:
        // parse outside the lock so a concurrent options
        // request is never stuck behind file IO.
        lock.lock()
        let already = loaded
        lock.unlock()
        guard !already else { return }
        var n: [String: String] = [:]
        var s: [String: [String]] = [:]
        if let url = Bundle.main.url(forResource: "index", withExtension: "json", subdirectory: "timetable"),
           let data = try? Data(contentsOf: url),
           let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
            for (city, raw) in root {
                guard let entry = raw as? [String: Any] else { continue }
                n[city] = entry["name"] as? String ?? city
                s[city] = (entry["stations"] as? [String]) ?? []
            }
        }
        lock.lock()
        if !loaded {
            names = n
            stations = s
            loaded = true
        }
        lock.unlock()
    }

    /// City keys that actually have stations, in display
    /// order.
    static func cityKeys() -> [String] {
        load()
        return cityOrder.filter { !(stations[$0] ?? []).isEmpty }
    }

    static func cityName(_ key: String) -> String {
        load()
        return names[key] ?? key
    }

    /// Display name -> key (the intent carries names, since
    /// NSString options render their value verbatim in the
    /// edit panel).
    static func cityKey(forName name: String?) -> String? {
        guard let name = name, !name.isEmpty else { return nil }
        load()
        return cityOrder.first { names[$0] == name }
    }

    static func stationNames(city: String) -> [String] {
        load()
        return stations[city] ?? []
    }
}
