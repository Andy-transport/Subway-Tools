import SwiftUI

// MARK: - 集结点 (meeting point, user 2026-12-06)
//
// Two people start from their own stations. Among the stations
// BOTH can reach, the meeting point is picked by the user's
// criteria (revised 2026-12-06 — 「折中站」: the two sides should
// travel about the same time, not one 4 min and the other 55):
//   1. smallest minutes gap between the two sides (|t1 − t2|),
//   2. smallest max(t1, t2) (the longer side as short as
//      possible),
//   3. fewest total transfers (both sides summed),
//   4. stations lying on both persons' routes toward each other
//      first (tiebreak only).
// Each side's route/minutes are the engine's .time route — the
// same minutes the transfer page shows. The two origin stations
// are valid candidates (adjacent starts meet at one of them);
// identical starts are rejected by the UI with a prompt.

struct MeetingResult {
    var station: String
    var routeA: RouteOption   // person 1: a -> station
    var routeB: RouteOption   // person 2: b -> station
    var onBothRoutes: Bool
}

extension TransferEngine {

    /// Multi-target twin of findRoute(.time): one Dijkstra pass
    /// from `fromName` recording, for every reachable station,
    /// the same RouteOption findRoute(.time) would return for
    /// that target (the first state popped for a station is its
    /// min-cost one — exactly findRoute's return point). The
    /// meeting-point search needs every station's route from
    /// both origins: 2 passes instead of 2 × station-count
    /// findRoute calls. Read-only on `data`, so it is safe to
    /// run off the main thread. The origin itself maps to an
    /// empty 0-minute route.
    func routesFrom(_ fromName: String) -> [String: RouteOption] {
        var adj: [String: [(String, String)]] = [:]
        for e in data.edges {
            adj[e.0, default: []].append((e.1, e.2))
            adj[e.1, default: []].append((e.0, e.2))
        }
        let walkKeys = walkStepKeys()
        for l in virtualLinks() {
            for bl in l.bLines { adj[l.a, default: []].append((l.b, bl)) }
            for al in l.aLines { adj[l.b, default: []].append((l.a, al)) }
        }
        struct State {
            var cost: Int; var stops: Int; var transfers: Int
            var st: String; var ln: String?
            var path: [(String, String?)]
            var extra: Int
        }
        func buildOption(_ cur: State) -> RouteOption {
            var segs: [RouteSegment] = []
            for i in 1..<cur.path.count {
                let s = cur.path[i].0
                let l = cur.path[i].1 ?? ""
                if walkKeys.contains(cur.path[i - 1].0 + "|" + s + "|" + l) {
                    segs.append(RouteSegment(line: "VT", name: "", color: "8a8a8a",
                                             text: "#ffffff", from: cur.path[i - 1].0,
                                             to: s, stops: 0, virtual: true))
                } else if !segs.isEmpty, segs[segs.count - 1].line == l {
                    segs[segs.count - 1].to = s
                    segs[segs.count - 1].stops += 1
                } else {
                    let hex = data.lines[l]?.color ?? ""
                    segs.append(RouteSegment(line: l, name: data.lines[l]?.name ?? "",
                                             color: hex, text: lineTextColor(hex, l),
                                             from: cur.path[i - 1].0, to: s, stops: 1,
                                             virtual: false))
                }
            }
            var nTransfers = segs.count - 1
            for wi in 0..<segs.count where segs[wi].virtual && wi > 0 && wi < segs.count - 1 {
                nTransfers -= 1
            }
            if segs.count == 1, segs[0].virtual { nTransfers = 1 }
            if segs.isEmpty { nTransfers = 0 }   // the origin itself
            return RouteOption(stops: cur.stops, transfers: nTransfers, segments: segs,
                               minutes: cur.stops * 2 + nTransfers * 5 + cur.extra,
                               stations: cur.path.map { $0.0 })
        }
        var out: [String: RouteOption] = [:]
        var queue: [State] = [State(cost: 0, stops: 0, transfers: 0, st: fromName, ln: nil,
                                    path: [(fromName, nil)], extra: 0)]
        var best: [String: Int] = [:]
        while !queue.isEmpty {
            // Same first-minimum linear scan as findRoute.
            var mi = 0
            for i in 1..<queue.count where queue[i].cost < queue[mi].cost { mi = i }
            let cur = queue.remove(at: mi)
            let key = cur.st + "|" + (cur.ln ?? "null")
            if let b = best[key], b <= cur.cost { continue }
            best[key] = cur.cost
            if out[cur.st] == nil { out[cur.st] = buildOption(cur) }
            for nb in adj[cur.st] ?? [] {
                let isWalk = walkKeys.contains(cur.st + "|" + nb.0 + "|" + nb.1)
                let isTransfer = isWalk || (cur.ln != nil && nb.1 != cur.ln)
                let nStops = cur.stops + (isWalk ? 0 : 1)
                let nTransfers = cur.transfers + (isTransfer ? 1 : 0)
                let wm = isWalk ? walkMinutesFor(cur.st, nb.0) : 0
                let nExtra = cur.extra + (wm > 5 ? wm - 5 : 0)
                let nCost = nStops * 2 + nTransfers * 5 + nExtra
                queue.append(State(cost: nCost, stops: nStops, transfers: nTransfers,
                                   st: nb.0, ln: nb.1, path: cur.path + [(nb.0, nb.1)],
                                   extra: nExtra))
            }
        }
        return out
    }

    /// The meeting point for starts `a` and `b` (see file header
    /// for the ranking). nil when no station is reachable by
    /// both. Read-only on engine state — safe off-main.
    func meetingPoint(from a: String, to b: String) -> MeetingResult? {
        let ra = routesFrom(a)
        let rb = routesFrom(b)
        // Stations on both persons' .time routes toward each
        // other (A->B and B->A).
        var onRoute = Set<String>()
        if let r = findRoute(fromName: a, toName: b) { onRoute.formUnion(r.stations) }
        if let r = findRoute(fromName: b, toName: a) { onRoute.formUnion(r.stations) }
        func keyLess(_ x: (Int, Int, Int, Int, Int), _ y: (Int, Int, Int, Int, Int)) -> Bool {
            if x.0 != y.0 { return x.0 < y.0 }
            if x.1 != y.1 { return x.1 < y.1 }
            if x.2 != y.2 { return x.2 < y.2 }
            if x.3 != y.3 { return x.3 < y.3 }
            return x.4 < y.4
        }
        var best: MeetingResult?
        var bestKey: (Int, Int, Int, Int, Int)?
        // Sorted iteration + strict < keeps exact ties
        // deterministic.
        for s in ra.keys.sorted() {
            guard let routeA = ra[s], let routeB = rb[s] else { continue }
            // 折中站 ranking (user 2026-12-06): gap first, then
            // the longer side, then total transfers; on-both-
            // routes only breaks exact ties.
            let key = (abs(routeA.minutes - routeB.minutes),
                       max(routeA.minutes, routeB.minutes),
                       routeA.transfers + routeB.transfers,
                       onRoute.contains(s) ? 0 : 1,
                       routeA.minutes + routeB.minutes)
            if bestKey == nil || keyLess(key, bestKey!) {
                bestKey = key
                best = MeetingResult(station: s, routeA: routeA, routeB: routeB,
                                     onBothRoutes: onRoute.contains(s))
            }
        }
        return best
    }
}

// MARK: - Meeting point page (pushed from the transfer tab)

struct MeetingPointView: View {
    @EnvironmentObject var store: TransferStore
    @EnvironmentObject var settings: SettingsStore
    @FocusState private var focused: Int?
    @State private var query1 = ""
    @State private var query2 = ""
    @State private var station1: TransferStation?
    @State private var station2: TransferStation?
    @State private var computing = false
    @State private var result: MeetingResult?
    @State private var errorText = ""
    @State private var prefilled = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                fieldsCard
                if let f = focused {
                    suggestionList(for: f)
                }
                findButton
                if computing {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text(store.t("meet.computing"))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 8)
                }
                if !errorText.isEmpty {
                    Text(errorText)
                        .font(.subheadline)
                        .foregroundColor(.red)
                }
                if let r = result, let e = store.engine {
                    resultSection(r, e)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(pageBackground)
        .navigationTitle(store.t("meet.title"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { prefill() }
    }

    private var pageBackground: Color {
        // Same as the transfer home page: white light / #000 dark.
        Color(uiColor: UIColor { trait in
            trait.userInterfaceStyle == .dark ? .black : .white
        })
    }

    /// Prefill the two starts from the transfer page's endpoints
    /// (once per push).
    private func prefill() {
        guard !prefilled else { return }
        prefilled = true
        guard let e = store.engine else { return }
        if let fs = store.fromStation { station1 = fs; query1 = e.stName(fs) }
        if let ts = store.toStation { station2 = ts; query2 = e.stName(ts) }
    }

    // MARK: Fields

    private var fieldsCard: some View {
        VStack(spacing: 0) {
            fieldRow(person: 1)
            Divider().padding(.leading, 58)
            fieldRow(person: 2)
        }
        .padding(.vertical, 6)
        .modifier(TransferSolidCard())
    }

    private func fieldRow(person: Int) -> some View {
        let isFirst = person == 1
        let station = isFirst ? station1 : station2
        return HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(isFirst ? Color.blue : Color.orange)
                .frame(width: 14, height: 14)
                .padding(.top, 7)
            Text(store.t(isFirst ? "meet.person1" : "meet.person2"))
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: settings.effectiveLanguage.usesLatinNames ? 76 : 56, alignment: .leading)
                .padding(.top, 3)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    // Binding setter (not onChange) so ONLY user
                    // typing clears the picked station — same
                    // semantics as the transfer home fields.
                    TextField(store.t("tr.phFrom"),
                              text: Binding(
                                get: { isFirst ? query1 : query2 },
                                set: { v in
                                    if isFirst {
                                        query1 = v
                                        if let s = station1, v != (store.engine?.stName(s) ?? s.n) { station1 = nil }
                                    } else {
                                        query2 = v
                                        if let s = station2, v != (store.engine?.stName(s) ?? s.n) { station2 = nil }
                                    }
                                    result = nil
                                    errorText = ""
                                }))
                        .focused($focused, equals: person)
                        .font(.system(size: 18))
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .onSubmit { compute() }
                    if !(isFirst ? query1 : query2).isEmpty {
                        Button {
                            if isFirst { query1 = ""; station1 = nil } else { query2 = ""; station2 = nil }
                            result = nil
                            errorText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                // Picked station's line badges (display only —
                // meeting search does not pin lines). Space
                // reserved like the home fields card.
                Group {
                    if let st = station, let e = store.engine {
                        MapBadgeFlowLayout(spacing: 6) {
                            ForEach(e.stationLines(st.n), id: \.key) { ln in
                                LineBadgeView(parts: e.badgeParts(ln), colorHex: ln.color,
                                              textHex: ln.text)
                            }
                        }
                    }
                }
                .frame(minHeight: 32, alignment: .topLeading)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private func suggestionList(for person: Int) -> some View {
        if let e = store.engine {
            let list = e.suggestList(query: person == 1 ? query1 : query2)
            if !list.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(list, id: \.st.n) { sug in
                        HStack(spacing: 8) {
                            Text(e.stName(sug.st))
                                .font(.body)
                                .foregroundColor(.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            MapBadgeFlowLayout(spacing: 5) {
                                ForEach(sug.lines, id: \.key) { ln in
                                    LineBadgeView(parts: e.badgeParts(ln), colorHex: ln.color,
                                                  textHex: ln.text)
                                }
                            }
                            Spacer()
                            Text(e.stSub(sug.st))
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .contentShape(Rectangle())
                        .onTapGesture { pick(sug.st, person: person) }
                        if sug.st.n != list.last?.st.n {
                            Divider().padding(.leading, 14)
                        }
                    }
                }
                .modifier(TransferSolidCard())
            }
        }
    }

    private func pick(_ st: TransferStation, person: Int) {
        guard let e = store.engine else { return }
        if person == 1 {
            station1 = st; query1 = e.stName(st)
        } else {
            station2 = st; query2 = e.stName(st)
        }
        focused = nil
        result = nil
        errorText = ""
    }

    // MARK: Find button + compute

    private var findButton: some View {
        Button {
            compute()
        } label: {
            Text(store.t("meet.find"))
                .font(.headline)
                .foregroundColor(computing ? Color.secondary : findButtonTextColor)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(computing ? Color.secondary.opacity(0.25)
                                      : Color(uiColor: store.accentColor),
                            in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(computing)
    }

    private var findButtonTextColor: Color {
        // Same luminance rule as the home search button.
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard store.accentColor.getRed(&r, green: &g, blue: &b, alpha: &a) else { return .white }
        func lin(_ c: CGFloat) -> CGFloat {
            c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        let lum = 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
        return lum > 0.35 ? .black : .white
    }

    private func compute() {
        guard let e = store.engine else { return }
        guard let s1 = station1, let s2 = station2 else {
            errorText = store.t("meet.pickBoth")
            result = nil
            return
        }
        if s1.n == s2.n {
            errorText = store.t("meet.same")
            result = nil
            return
        }
        focused = nil
        computing = true
        errorText = ""
        result = nil
        let a = s1.n, b = s2.n
        // routesFrom/meetingPoint only read engine data — run
        // off-main; decorate (fare/km) back on main like the
        // home search does.
        DispatchQueue.global(qos: .userInitiated).async {
            let res = e.meetingPoint(from: a, to: b)
            DispatchQueue.main.async {
                computing = false
                if var r = res {
                    e.decorateRoute(&r.routeA, fromName: a, toName: r.station)
                    e.decorateRoute(&r.routeB, fromName: b, toName: r.station)
                    result = r
                } else {
                    errorText = store.t("meet.none")
                }
            }
        }
    }

    // MARK: Result

    @ViewBuilder
    private func resultSection(_ r: MeetingResult, _ e: TransferEngine) -> some View {
        // Meeting station card — tap opens the station detail
        // (Search tab, via the bridge).
        Button {
            store.bridge?.transferOpenStationDetail(r.station)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(store.t("meet.station"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                Text(e.stNameStr(r.station))
                    .font(.title2.weight(.bold))
                    .foregroundColor(.primary)
                MapBadgeFlowLayout(spacing: 6) {
                    ForEach(e.stationLines(r.station), id: \.key) { ln in
                        LineBadgeView(parts: e.badgeParts(ln), colorHex: ln.color,
                                      textHex: ln.text)
                    }
                }
                Text(store.t("meet.tapDetail"))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .modifier(TransferSolidCard())
        sideCard(person: 1, route: r.routeA, meet: r.station, e: e)
        sideCard(person: 2, route: r.routeB, meet: r.station, e: e)
    }

    private func sideCard(person: Int, route: RouteOption, meet: String, e: TransferEngine) -> some View {
        let fromName = route.stations.first ?? ""
        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Circle()
                    .fill(person == 1 ? Color.blue : Color.orange)
                    .frame(width: 12, height: 12)
                Text("\(store.t(person == 1 ? "meet.person1" : "meet.person2")) · \(e.stNameStr(fromName)) → \(e.stNameStr(meet))")
                    .font(.headline)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            if route.segments.isEmpty {
                Text(store.t("meet.here"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(store.t("tr.minutes", ["n": String(route.minutes)]))
                        .font(.headline)
                        .foregroundColor(.primary)
                    Text(metaText(route, e))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                MeetingChainView(route: route, engine: e)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(TransferSolidCard())
    }

    private func metaText(_ route: RouteOption, _ e: TransferEngine) -> String {
        var s = ""
        if let f = route.fare {
            s += e.fareRangeText(f) + " · "
        }
        s += store.t("tr.transfers", ["n": String(route.transfers)])
        if let km = route.km {
            s += " · " + store.t("tr.km", ["n": TransferEngine.kmText(km)])
        }
        return s
    }
}

/// Badge chain for a meeting side route (display only — the
/// home RouteChainView's transfer-name taps drive the main
/// detail state, which must not be disturbed from here).
struct MeetingChainView: View {
    let route: RouteOption
    let engine: TransferEngine

    var body: some View {
        MapBadgeFlowLayout(spacing: 5) {
            ForEach(Array(route.segments.enumerated()), id: \.offset) { si, seg in
                if seg.virtual {
                    Image(systemName: "figure.walk")
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    LineBadgeView(parts: engine.segBadgeParts(seg),
                                  colorHex: seg.color, textHex: seg.text, large: true)
                }
                if si < route.segments.count - 1 {
                    HStack(spacing: 3) {
                        Text("▸")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(engine.stNameStr(seg.to))
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                    }
                }
            }
        }
    }
}
