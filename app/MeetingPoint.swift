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
    var routeA: RouteOption   // person 1: origin -> station
    var routeA2: RouteOption  // person 1: station -> destination
    var routeB: RouteOption   // person 2: origin -> station
    var routeB2: RouteOption  // person 2: station -> destination
    var detourA: Int          // extra minutes vs person 1 direct
    var detourB: Int
    var gap: Int              // |arrivalA - arrivalB| at station
}

enum MeetingFail {
    case unreachable          // no station all four legs can use
    case detour(Int)          // best possible worst detour, minutes
    case gap(Int)             // best possible arrival gap, minutes
}

struct MeetingOutcome {
    var result: MeetingResult?
    var fail: MeetingFail?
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

    // Thresholds (user 2026-12-13, adjustable): a meeting
    // station only counts when NEITHER person detours more
    // than max(15 min, 25% of their direct trip), capped at
    // 30 min, AND the two arrival times at the station differ
    // by at most 20 min. Beyond that the answer is
    // 无法匹配集结点 with the reason, never a forced station.
    static let meetMaxGap = 20
    static func meetDetourLimit(direct: Int) -> Int {
        min(30, max(15, direct / 4))
    }

    /// Meeting point for two trips aFrom->aTo and bFrom->bTo.
    /// Candidates: every station both can reach on the way to
    /// their own destinations. Detour = via-station minutes
    /// minus direct minutes (clamped at 0: leg sums can dip
    /// 5 min under direct when the meeting transfer is free).
    /// Ranking: smallest detourA + detourB + arrival gap,
    /// then smallest worst detour, then smallest gap, then
    /// fewest total transfers. Read-only — safe off-main.
    func meetingPoint(aFrom: String, aTo: String,
                      bFrom: String, bTo: String) -> MeetingOutcome {
        let ra = routesFrom(aFrom)
        let ra2 = routesFrom(aTo)   // minutes symmetric: dest->s == s->dest
        let rb = routesFrom(bFrom)
        let rb2 = routesFrom(bTo)
        guard let directA = ra[aTo]?.minutes,
              let directB = rb[bTo]?.minutes else {
            return MeetingOutcome(result: nil, fail: .unreachable)
        }
        let limitA = Self.meetDetourLimit(direct: directA)
        let limitB = Self.meetDetourLimit(direct: directB)
        func keyLess(_ x: (Int, Int, Int, Int), _ y: (Int, Int, Int, Int)) -> Bool {
            if x.0 != y.0 { return x.0 < y.0 }
            if x.1 != y.1 { return x.1 < y.1 }
            if x.2 != y.2 { return x.2 < y.2 }
            return x.3 < y.3
        }
        var best: (station: String, detourA: Int, detourB: Int, gap: Int)?
        var bestKey: (Int, Int, Int, Int)?
        // Least-violating infeasible candidate, for the reason.
        var nearMiss: (violation: Double, detour: Int, gap: Int)?
        for s in ra.keys.sorted() {
            guard let a1 = ra[s], let a2 = ra2[s],
                  let b1 = rb[s], let b2 = rb2[s] else { continue }
            let detourA = max(0, a1.minutes + a2.minutes - directA)
            let detourB = max(0, b1.minutes + b2.minutes - directB)
            let gap = abs(a1.minutes - b1.minutes)
            if detourA <= limitA && detourB <= limitB && gap <= Self.meetMaxGap {
                let key = (detourA + detourB + gap, max(detourA, detourB), gap,
                           a1.transfers + a2.transfers + b1.transfers + b2.transfers)
                if bestKey == nil || keyLess(key, bestKey!) {
                    bestKey = key
                    best = (s, detourA, detourB, gap)
                }
            } else {
                let v = max(Double(detourA) / Double(limitA),
                            Double(detourB) / Double(limitB),
                            Double(gap) / Double(Self.meetMaxGap))
                if nearMiss == nil || v < nearMiss!.violation {
                    nearMiss = (v, max(detourA, detourB), gap)
                }
            }
        }
        guard let b = best,
              let routeA = ra[b.station], let routeB = rb[b.station],
              let routeA2 = findRoute(fromName: b.station, toName: aTo),
              let routeB2 = findRoute(fromName: b.station, toName: bTo) else {
            if let nm = nearMiss {
                // Report whichever limit the closest candidate
                // breaks by more.
                if Double(nm.gap) / Double(Self.meetMaxGap)
                    > Double(nm.detour) / Double(max(limitA, limitB)) {
                    return MeetingOutcome(result: nil, fail: .gap(nm.gap))
                }
                return MeetingOutcome(result: nil, fail: .detour(nm.detour))
            }
            return MeetingOutcome(result: nil, fail: .unreachable)
        }
        return MeetingOutcome(
            result: MeetingResult(station: b.station, routeA: routeA,
                                  routeA2: routeA2, routeB: routeB,
                                  routeB2: routeB2, detourA: b.detourA,
                                  detourB: b.detourB, gap: b.gap),
            fail: nil)
    }
}

// MARK: - Meeting point page (pushed from the transfer tab)

struct MeetingPointView: View {
    @EnvironmentObject var store: TransferStore
    @EnvironmentObject var settings: SettingsStore
    @FocusState private var focused: Int?
    // Four inputs: [person1 from, person1 to, person2 from, person2 to]
    @State private var queries = ["", "", "", ""]
    @State private var stations: [TransferStation?] = [nil, nil, nil, nil]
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

    /// Prefill person 1's trip from the transfer page's
    /// endpoints (once per push); person 2 starts blank.
    private func prefill() {
        guard !prefilled else { return }
        // Do not latch before the engine exists: onAppear can
        // fire while the transfer data is still loading, and
        // a latched empty prefill left the origin unbound
        // (no badge row) for the whole push.
        guard let e = store.engine else { return }
        prefilled = true
        // Typed-but-unpicked endpoints on the transfer page
        // (query text filled, station nil — the screenshot bug:
        // origin rows showed the name with no badge row) resolve
        // here too, same as doSearch's resolveStation fallback.
        if let fs = store.fromStation ?? e.resolveStation(store.fromQuery) {
            stations[0] = fs; queries[0] = e.stName(fs)
        }
        if let ts = store.toStation ?? e.resolveStation(store.toQuery) {
            stations[1] = ts; queries[1] = e.stName(ts)
        }
    }

    // MARK: Fields

    private var fieldsCard: some View {
        VStack(spacing: 0) {
            personHeader(person: 1)
            fieldRow(index: 0, labelKey: "meet.from")
            Divider().padding(.leading, 58)
            fieldRow(index: 1, labelKey: "meet.to")
            Divider()
            personHeader(person: 2)
            fieldRow(index: 2, labelKey: "meet.from")
            Divider().padding(.leading, 58)
            fieldRow(index: 3, labelKey: "meet.to")
        }
        .padding(.vertical, 6)
        .modifier(TransferSolidCard())
    }

    private func personHeader(person: Int) -> some View {
        HStack(spacing: 10) {
            Circle()
                .fill(person == 1 ? Color.blue : Color.orange)
                .frame(width: 14, height: 14)
            Text(store.t(person == 1 ? "meet.person1" : "meet.person2"))
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.primary)
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
    }

    private func fieldRow(index: Int, labelKey: String) -> some View {
        let station = stations[index]
        return HStack(alignment: .top, spacing: 10) {
            // 26B03: same anti-compression guard as the transfer
            // home labels (出发 shrank to its scale floor there).
            Text(store.t(labelKey))
                .font(.system(size: 16))
                .foregroundColor(.secondary)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .frame(width: settings.effectiveLanguage.usesLatinNames ? 72 : 44,
                       alignment: .leading)
                .layoutPriority(1)
                // 16pt label beside the 18pt field: 2pt top
                // padding puts both on the same baseline
                // (ascender difference ≈2pt); 4pt sat low.
                .padding(.top, 2)
                .padding(.leading, 24)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    // Binding setter (not onChange) so ONLY user
                    // typing clears the picked station — same
                    // semantics as the transfer home fields.
                    TextField(store.t(index % 2 == 0 ? "tr.phFrom" : "tr.phTo"),
                              text: Binding(
                                get: { queries[index] },
                                set: { v in
                                    queries[index] = v
                                    // Typing the full exact station
                                    // name binds the station (badge
                                    // row appears) without needing
                                    // a suggestion tap; anything
                                    // else unbinds as before.
                                    if let exact = exactStation(v) {
                                        stations[index] = exact
                                    } else if let st = stations[index],
                                       v != (store.engine?.stName(st) ?? st.n) {
                                        stations[index] = nil
                                    }
                                    result = nil
                                    errorText = ""
                                }))
                        .focused($focused, equals: index)
                        .font(.system(size: 18))
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .onSubmit { compute() }
                    if !queries[index].isEmpty {
                        Button {
                            queries[index] = ""; stations[index] = nil
                            result = nil
                            errorText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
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
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private func suggestionList(for person: Int) -> some View {
        if let e = store.engine {
            let list = e.suggestList(query: queries[person])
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
                        .onTapGesture { pick(sug.st, index: person) }
                        if sug.st.n != list.last?.st.n {
                            Divider().padding(.leading, 14)
                        }
                    }
                }
                .modifier(TransferSolidCard())
            }
        }
    }

    /// Exact-name match only (full station name / display name /
    /// alias) — resolveStation's unique-partial match must not
    /// lock a field while the user is still typing.
    private func exactStation(_ q: String) -> TransferStation? {
        guard let e = store.engine else { return nil }
        let t = q.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, let st = e.resolveStation(t) else { return nil }
        if st.n == t || e.stName(st) == t
            || st.aliases.contains(where: { $0.n == t }) {
            return st
        }
        return nil
    }

    private func pick(_ st: TransferStation, index: Int) {
        guard let e = store.engine else { return }
        stations[index] = st; queries[index] = e.stName(st)
        focused = nil
        result = nil
        errorText = ""
    }

    // MARK: Find button + compute

    private var findButton: some View {
        // System native glass (user 2026-12-13), same
        // TransferActionButtonStyle as the transfer-page
        // buttons: .glass capsule on iOS 26+, bordered below;
        // blue tint keeps it the primary action.
        Button {
            compute()
        } label: {
            Text(store.t("meet.find"))
                .font(.headline)
                .frame(maxWidth: .infinity)
                .frame(height: 34)
        }
        // Blue tinted native glass (user 2026-12-13
        // "蓝色原生染色玻璃"): .glassProminent tinted
        // blue with a white label, same as the transfer
        // page's Search button; .borderedProminent below
        // iOS 26.
        .modifier(TransferActionButtonStyle(
            nativeGlass: true, prominentBlue: true,
            tint: CityLogoTint.color(for: store.city)))
        .frame(height: 48)
        .disabled(computing)
    }

    private func compute() {
        guard let e = store.engine else { return }
        // Resolve typed-but-unpicked fields first (exact or
        // unique match, same fallback as the transfer page's
        // doSearch) and commit them so badge rows appear —
        // four filled fields must never read as unpicked.
        for i in 0..<4 where stations[i] == nil {
            if let st = e.resolveStation(queries[i]) {
                stations[i] = st
                queries[i] = e.stName(st)
            }
        }
        guard let s0 = stations[0], let s1 = stations[1],
              let s2 = stations[2], let s3 = stations[3] else {
            // Name the missing field(s) instead of asking for
            // all four, and focus the first one.
            let names = ["meet.person1", "meet.person1",
                         "meet.person2", "meet.person2"]
            let roles = ["meet.from", "meet.to", "meet.from", "meet.to"]
            let missing = (0..<4).filter { stations[$0] == nil }
            let latin = settings.effectiveLanguage.usesLatinNames
            let fields = missing.map {
                store.t(names[$0]) + (latin ? " " : "") + store.t(roles[$0])
            }.joined(separator: latin ? ", " : "、")
            errorText = store.t("meet.missing", ["fields": fields])
            focused = missing.first
            result = nil
            return
        }
        if s0.n == s1.n || s2.n == s3.n {
            errorText = store.t("meet.sameTrip")
            result = nil
            return
        }
        focused = nil
        computing = true
        errorText = ""
        result = nil
        let aFrom = s0.n, aTo = s1.n, bFrom = s2.n, bTo = s3.n
        DispatchQueue.global(qos: .userInitiated).async {
            let outcome = e.meetingPoint(aFrom: aFrom, aTo: aTo,
                                         bFrom: bFrom, bTo: bTo)
            DispatchQueue.main.async {
                computing = false
                if var r = outcome.result {
                    e.decorateRoute(&r.routeA, fromName: aFrom, toName: r.station)
                    e.decorateRoute(&r.routeA2, fromName: r.station, toName: aTo)
                    e.decorateRoute(&r.routeB, fromName: bFrom, toName: r.station)
                    e.decorateRoute(&r.routeB2, fromName: r.station, toName: bTo)
                    result = r
                } else {
                    switch outcome.fail {
                    case .detour(let n):
                        errorText = store.t("meet.noMatchDetour", ["n": String(n)])
                    case .gap(let n):
                        errorText = store.t("meet.noMatchGap", ["n": String(n)])
                    default:
                        errorText = store.t("meet.noMatch")
                    }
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
        sideCard(person: 1, leg1: r.routeA, leg2: r.routeA2,
                 detour: r.detourA, meet: r.station, e: e)
        sideCard(person: 2, leg1: r.routeB, leg2: r.routeB2,
                 detour: r.detourB, meet: r.station, e: e)
    }

    private func sideCard(person: Int, leg1: RouteOption, leg2: RouteOption,
                          detour: Int, meet: String, e: TransferEngine) -> some View {
        let fromName = leg1.stations.first ?? ""
        let toName = leg2.stations.last ?? ""
        let total = leg1.minutes + leg2.minutes
        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Circle()
                    .fill(person == 1 ? Color.blue : Color.orange)
                    .frame(width: 12, height: 12)
                Text("\(store.t(person == 1 ? "meet.person1" : "meet.person2")) · \(e.stNameStr(fromName)) → \(e.stNameStr(meet)) → \(e.stNameStr(toName))")
                    .font(.headline)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(store.t("tr.minutes", ["n": String(total)]))
                    .font(.headline)
                    .foregroundColor(.primary)
                Text(detour > 0
                     ? store.t("meet.detour", ["n": String(detour)])
                     : store.t("meet.noDetour"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            legRow(route: leg1, e: e)
            legRow(route: leg2, e: e)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(TransferSolidCard())
    }

    @ViewBuilder
    private func legRow(route: RouteOption, e: TransferEngine) -> some View {
        if route.segments.isEmpty {
            Text(store.t("meet.here"))
                .font(.subheadline)
                .foregroundColor(.secondary)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(store.t("tr.minutes", ["n": String(route.minutes)]))
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                Text(metaText(route, e))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            MeetingChainView(route: route, engine: e)
        }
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
