import Foundation

// MARK: - Shared data/logic for the native Timetable + Search tabs
//
// The 时刻表 (timetable) and 搜索 (stations) tabs are native SwiftUI
// now, on top of the same TransferEngine + bundled JSON the native
// Transfer page uses (transfer/<city>/*.json + timetable/<city>.json,
// bundled by build.sh). Everything here is a direct port of the web
// timetable/search logic in web/template.html — same data, same
// rules, estimates stay labelled 预估.

// MARK: City data cache (shared by the two tab stores)

final class NativeCityDataCache {
    static let shared = NativeCityDataCache()
    private var cache: [String: TransferCityData] = [:]
    private let queue = DispatchQueue(label: "metro.nativeCityData", qos: .userInitiated)

    /// Load (or reuse) the parsed city data off the main thread;
    /// completion runs on the main queue. Callers guard staleness
    /// with their own generation counter, like TransferStore.
    func load(_ city: String, completion: @escaping (TransferCityData?) -> Void) {
        if let hit = cache[city] {
            DispatchQueue.main.async { completion(hit) }
            return
        }
        queue.async { [weak self] in
            let data = TransferDataLoader.loadCity(city)
            DispatchQueue.main.async {
                if let data = data { self?.cache[city] = data }
                completion(data)
            }
        }
    }
}

// MARK: Service alerts (web visibleServiceAlerts feed)

struct ServiceAlertItem: Identifiable {
    var id: String { city + "|" + title + "|" + from }
    var city: String
    var type: String   // extension / adjustment / notice
    var title: String
    var body: String
    var from: String
    var to: String
    var upcoming: Bool

    /// Parse the JSON the web's visibleServiceAlerts() returns
    /// (already filtered to the current city and unexpired).
    static func parse(_ json: String) -> [ServiceAlertItem] {
        guard let root = TransferJSON.parse(Data(json.utf8)), let arr = root.arr else { return [] }
        return arr.compactMap { a in
            guard let city = a["city"]?.str, let title = a["title"]?.str,
                  let body = a["body"]?.str, let from = a["from"]?.str,
                  let to = a["to"]?.str else { return nil }
            return ServiceAlertItem(city: city, type: a["type"]?.str ?? "notice",
                                    title: title, body: body, from: from, to: to,
                                    upcoming: a["upcoming"]?.bool ?? false)
        }
    }
}

// MARK: Timetable ports (web template.html)

extension TransferEngine {

    // MARK: Line list (web ttLineList)

    struct TtLineInfo {
        var key: String
        var name: String
        var color: String
        var text: String
        var stations: [String]
        var loop: Bool
    }

    /// All lines for the current city, in routes order, plus the
    /// timetable-only Shanghai lines (Maglev + Airport Link, not in
    /// routes.json) with their station order.
    func ttLineList() -> [TtLineInfo] {
        var out: [TtLineInfo] = []
        for k in data.lineOrder {
            guard let l = data.lines[k] else { continue }
            out.append(TtLineInfo(key: k, name: l.name, color: l.color,
                                  text: lineTextColor(l.color, k),
                                  stations: l.stations, loop: l.loop))
        }
        if city == "sh" {
            out.append(TtLineInfo(key: "MAG", name: "磁浮线", color: "009944",
                                  text: "#ffffff", stations: ["龙阳路", "浦东1号2号航站楼"], loop: false))
            out.append(TtLineInfo(key: "AIR", name: "市域机场线", color: "0066CC",
                                  text: "#ffffff",
                                  stations: ["虹桥2号航站楼", "中春路", "景洪路", "三林南", "康桥东", "上海国际旅游度假区", "浦东1号2号航站楼"],
                                  loop: false))
        }
        return out
    }

    /// Web ttLineFiltered: name / Hant name / display name / key.
    func ttLineFiltered(query: String) -> [TtLineInfo] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let list = ttLineList()
        if q.isEmpty { return list }
        return list.filter { ln in
            ln.name.lowercased().contains(q)
                || transferToHant(ln.name).lowercased().contains(q)
                || lineName(ln.name, ln.key).lowercased().contains(q)
                || ln.key.lowercased().contains(q)
        }
    }

    /// Web ttStationFiltered (timetable tab): station-level search
    /// while no line/station is open — name / Hant / pinyin /
    /// initials, slice 200, line-order sorted.
    func ttStationFiltered(query: String) -> [TransferStation] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return [] }
        let list = Array(data.stations.filter {
            $0.n.contains(q) || transferToHant($0.n).contains(q)
                || $0.py.contains(q) || $0.ini.contains(q)
        }.prefix(200))
        return sortByLineOrder(list)
    }

    // MARK: Operating status (web opStatus/opLabel/opClass)

    struct OpStatus {
        var running: Bool?   // nil = unknown (no data)
        var last: Bool = false
        var label: String = ""
    }

    func opStatus(_ d: TimetableDir, now: Date = Date()) -> OpStatus {
        guard let f = toMin(d.first), let l = toMin(d.last) else {
            return OpStatus(running: nil, label: "")
        }
        let cal = Calendar.current
        let nowMin = cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now)
        let running: Bool
        if l < f { running = nowMin >= f || nowMin <= l }
        else { running = nowMin >= f && nowMin <= l }
        if running {
            let untilLast = (l < f) ? (nowMin <= l ? l - nowMin : (l + 1440) - nowMin) : (l - nowMin)
            if untilLast <= 30 { return OpStatus(running: true, last: true, label: t("tr.op.last")) }
            return OpStatus(running: true, label: t("tr.op.running"))
        }
        if l < f { return OpStatus(running: false, label: t("tr.op.notyet", ["t": d.first ?? ""])) }
        if nowMin < f { return OpStatus(running: false, label: t("tr.op.notyet", ["t": d.first ?? ""])) }
        return OpStatus(running: false, label: t("tr.op.over"))
    }

    // MARK: Next trains (web nextTrains — up to 3 departures)

    struct NextTrainsResult {
        enum Kind { case before, over, run }
        struct Item {
            var time: String
            var mins: Int
            var est: Bool
            var last: Bool
        }
        var kind: Kind
        var first: String = ""
        var last: String = ""
        var mins: Int = 0
        var items: [Item] = []
    }

    /// Direct port of template.html nextTrains(d): the bundled
    /// timetable only carries first/last times, so in-service
    /// departures sit on a grid anchored at the first train with an
    /// assumed 6-minute headway (labelled 预估); the real last
    /// train is appended when the grid would pass it. Service-day
    /// rule matches the web: after midnight the previous day's
    /// service still counts until the last train.
    func nextTrains(_ d: TimetableDir, now: Date = Date()) -> NextTrainsResult? {
        guard let f = toMin(d.first), let l = toMin(d.last) else { return nil }
        let headway = 6.0   // assumed minutes between trains (no data)
        let cal = Calendar.current
        let nowM = Double(cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now))
            + Double(cal.component(.second, from: now)) / 60
        let last = l < f ? l + 1440 : l
        var svc = nowM
        if svc < Double(f), svc + 1440 <= Double(last) { svc += 1440 }
        func fmt(_ m: Double) -> String {
            let v = ((Int(m.rounded()) % 1440) + 1440) % 1440
            return String(format: "%02d:%02d", v / 60, v % 60)
        }
        if svc < Double(f) {
            return NextTrainsResult(kind: .before, first: fmt(Double(f)),
                                    mins: Int((Double(f) - svc).rounded(.up)))
        }
        if svc > Double(last) {
            return NextTrainsResult(kind: .over, last: fmt(Double(last)))
        }
        var items: [NextTrainsResult.Item] = []
        let k = ((svc - Double(f)) / headway).rounded(.up)
        for i in 0..<3 {
            let t = Double(f) + (k + Double(i)) * headway
            if t > Double(last) { break }
            items.append(NextTrainsResult.Item(
                time: fmt(t), mins: max(0, Int((t - svc).rounded(.up))),
                est: t != Double(last), last: t == Double(last)))
        }
        if (items.isEmpty || !items[items.count - 1].last), items.count < 3 {
            items.append(NextTrainsResult.Item(
                time: fmt(Double(last)), mins: max(0, Int((Double(last) - svc).rounded(.up))),
                est: false, last: true))
        }
        return NextTrainsResult(kind: .run, items: items)
    }

    // MARK: Last-train countdown (web ttNextLast)

    struct NextLastInfo {
        var dir: String
        var text: String   // "H:MM:SS" or "MM:SS"
        var seconds: Int   // seconds until that last train
    }

    /// The soonest upcoming last train across the station's lines
    /// (times before 04:00 belong to tomorrow, web rule).
    func nextLast(station: String, now: Date = Date()) -> NextLastInfo? {
        let cal = Calendar.current
        var best: (dir: String, diff: Int)?
        for ln in stationLines(station) {
            for d in data.timetable[station]?[ln.key] ?? [] {
                guard let last = d.last, let mins = toMin(last) else { continue }
                var comps = cal.dateComponents([.year, .month, .day], from: now)
                comps.hour = mins / 60
                comps.minute = mins % 60
                comps.second = 0
                guard var date = cal.date(from: comps) else { continue }
                if mins / 60 < 4 { date = cal.date(byAdding: .day, value: 1, to: date) ?? date }
                let diff = Int(date.timeIntervalSince(now))
                if diff <= 0 { continue }
                if best == nil || diff < best!.diff { best = (d.dir, diff) }
            }
        }
        guard let b = best else { return nil }
        let hh = b.diff / 3600, mm = (b.diff % 3600) / 60, ss = b.diff % 60
        func pad(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
        let text = (hh > 0 ? "\(hh):\(pad(mm))" : "\(mm)") + ":" + pad(ss)
        return NextLastInfo(dir: b.dir, text: text, seconds: b.diff)
    }

    // MARK: Reserved-structure chips (web reservedOpenedChips)

    /// Opened-line chips for a reserved entry, colours from the
    /// routes table (web flowLineChip); unknown lines fall back to
    /// the web's grey chip. 八通线 borrows Line 1's chip.
    func reservedChips(for entry: ReservedEntry) -> [LineBadgeInfo] {
        let parts = (entry.lines ?? "")
            .split(whereSeparator: { $0 == "/" || $0 == "-" })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return parts.map { raw in
            var nm = raw
            if !nm.isEmpty, nm.allSatisfy({ $0.isNumber }) { nm += "号线" }
            if nm == "八通线" {
                var c = flowLineChip("1号线")
                c.name = "八通线"
                return c
            }
            return flowLineChip(nm)
        }
    }

    func flowLineChip(_ name: String) -> LineBadgeInfo {
        var hit: TransferLine?
        var hitKey = ""
        for k in data.lineOrder {
            if let l = data.lines[k], l.name == name { hit = l; hitKey = k; break }
        }
        if hit == nil, name.contains("-") {
            let parts = name.split(separator: "-").map(String.init)
            if parts.count >= 2 {
                let cand = [parts[0] + "号线", parts[1]]
                outer: for c in cand {
                    for k in data.lineOrder {
                        if let l = data.lines[k], l.name == c { hit = l; hitKey = k; break outer }
                    }
                }
            }
        }
        guard let l = hit else {
            return LineBadgeInfo(key: "", name: name, color: "8e8e93", text: "#ffffff")
        }
        return LineBadgeInfo(key: hitKey, name: name, color: l.color,
                             text: lineTextColor(l.color, hitKey))
    }
}
