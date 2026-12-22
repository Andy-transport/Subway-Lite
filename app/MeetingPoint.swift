import SwiftUI

/// navigationDestination(item:) is iOS 17+; deployment
/// target is iOS 16.0. iOS 17+ uses the item form as-is.
/// iOS 16 falls back to ONE isPresented destination driven
/// by the same optional route (not two isPresented
/// modifiers — B47: SwiftUI honours only one of those on a
/// view, which is why result/history share one route).
/// `lastRoute` keeps the destination content alive while
/// popping, after the binding has already cleared.
private struct ItemNavigationDestinationCompat<Item: Hashable,
    Destination: View>: ViewModifier {
    @Binding var item: Item?
    @ViewBuilder let destination: (Item) -> Destination
    @State private var lastRoute: Item?

    func body(content: Content) -> some View {
        Group {
            if #available(iOS 17.0, *) {
                content.navigationDestination(item: $item) {
                    destination($0)
                }
            } else {
                content.navigationDestination(isPresented: Binding(
                    get: { item != nil },
                    set: { if !$0 { item = nil } })) {
                    if let route = item ?? lastRoute {
                        destination(route)
                    }
                }
            }
        }
        .onChange(of: item) { newValue in
            if let newValue { lastRoute = newValue }
        }
    }
}

private extension View {
    func navigationDestinationCompat<Item: Hashable,
        Destination: View>(
        item: Binding<Item?>,
        @ViewBuilder destination: @escaping (Item) -> Destination
    ) -> some View {
        modifier(ItemNavigationDestinationCompat(
            item: item, destination: destination))
    }
}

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


struct MeetingSide {
    var leg1: RouteOption   // origin -> meeting station
    var leg2: RouteOption   // meeting station -> destination
    var detour: Int         // extra minutes vs direct trip
}

struct MeetingResult {
    var station: String
    var sides: [MeetingSide]  // one per person (2 or 3)
    var gap: Int              // latest minus earliest arrival at station
}

enum MeetingFail {
    case unreachable
    case detour(Int)
    case gap(Int)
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
                               minutes: segs.reduce(0) { $0 + segRideMinutes($1) } + nTransfers * 5 + cur.extra,
                               stations: cur.path.map { $0.0 })
        }
        var out: [String: RouteOption] = [:]
        var queue: [State] = [State(cost: 0, stops: 0, transfers: 0, st: fromName, ln: nil,
                                    path: [(fromName, nil)], extra: 0)]
        var best: [String: Int] = [:]
        var pops = 0
        while !queue.isEmpty {
            pops += 1
            if pops > 200_000 { break }  // data-anomaly guard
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
                // Enqueue pruning: a state no better than the
                // settled cost for its (station, line) can never
                // win — dropping it here bounds the queue even
                // if the data gains a zero-cost cycle.
                if let settled = best[nb.0 + "|" + nb.1], settled <= nCost {
                    continue
                }
                queue.append(State(cost: nCost, stops: nStops, transfers: nTransfers,
                                   st: nb.0, ln: nb.1, path: cur.path + [(nb.0, nb.1)],
                                   extra: nExtra))
            }
        }
        return out
    }

    // Thresholds (user 2026-12-13): nobody detours more than
    // max(15 min, 25% of direct), capped 30, and arrivals at
    // the station span at most 20 min. Beyond that: no match,
    // with the reason — never a forced station.
    static let meetMaxGap = 20
    static func meetDetourLimit(direct: Int) -> Int {
        min(30, max(15, direct / 4))
    }

    /// Meeting point for 2–3 trips (user 2026-12-16: third
    /// person really computed). Candidates: every station all
    /// can reach on the way to their own destinations.
    /// Ranking: total detour + arrival span, then worst
    /// detour, then span, then fewest total transfers.
    func meetingPoint(trips: [(from: String, to: String)]) -> MeetingOutcome {
        guard (2...3).contains(trips.count),
              trips.allSatisfy({ !$0.from.isEmpty && !$0.to.isEmpty
                                 && $0.from != $0.to })
        else { return MeetingOutcome(result: nil, fail: .unreachable) }
        let fromMaps = trips.map { routesFrom($0.from) }
        let toMaps = trips.map { routesFrom($0.to) }
        var directs: [Int] = []
        for i in trips.indices {
            guard let d = fromMaps[i][trips[i].to]?.minutes else {
                return MeetingOutcome(result: nil, fail: .unreachable)
            }
            directs.append(d)
        }
        let limits = directs.map { Self.meetDetourLimit(direct: $0) }
        func keyLess(_ x: (Int, Int, Int, Int), _ y: (Int, Int, Int, Int)) -> Bool {
            if x.0 != y.0 { return x.0 < y.0 }
            if x.1 != y.1 { return x.1 < y.1 }
            if x.2 != y.2 { return x.2 < y.2 }
            return x.3 < y.3
        }
        var best: (station: String, detours: [Int], gap: Int)?
        var bestKey: (Int, Int, Int, Int)?
        var nearMiss: (violation: Double, detour: Int, gap: Int)?
        for s in fromMaps[0].keys.sorted() {
            var detours: [Int] = []
            var arrivals: [Int] = []
            var transfers = 0
            var ok = true
            for i in trips.indices {
                guard let l1 = fromMaps[i][s], let l2 = toMaps[i][s] else {
                    ok = false; break
                }
                detours.append(max(0, l1.minutes + l2.minutes - directs[i]))
                arrivals.append(l1.minutes)
                transfers += l1.transfers + l2.transfers
            }
            guard ok else { continue }
            let gap = (arrivals.max() ?? 0) - (arrivals.min() ?? 0)
            let feasible = zip(detours, limits).allSatisfy { $0 <= $1 }
                && gap <= Self.meetMaxGap
            if feasible {
                let key = (detours.reduce(0, +) + gap, detours.max() ?? 0,
                           gap, transfers)
                if bestKey == nil || keyLess(key, bestKey!) {
                    bestKey = key
                    best = (s, detours, gap)
                }
            } else {
                var v = Double(gap) / Double(Self.meetMaxGap)
                for i in trips.indices {
                    v = max(v, Double(detours[i]) / Double(limits[i]))
                }
                if nearMiss == nil || v < nearMiss!.violation {
                    nearMiss = (v, detours.max() ?? 0, gap)
                }
            }
        }
        guard let b = best else {
            if let nm = nearMiss {
                if Double(nm.gap) / Double(Self.meetMaxGap)
                    > Double(nm.detour) / Double(limits.max() ?? 1) {
                    return MeetingOutcome(result: nil, fail: .gap(nm.gap))
                }
                return MeetingOutcome(result: nil, fail: .detour(nm.detour))
            }
            return MeetingOutcome(result: nil, fail: .unreachable)
        }
        var sides: [MeetingSide] = []
        for i in trips.indices {
            guard let leg1 = fromMaps[i][b.station] else {
                return MeetingOutcome(result: nil, fail: .unreachable)
            }
            // Meeting at this person's destination: leg2 is the
            // empty route. findRoute(same, same) returns
            // transfers -1 / minutes -5 (segs.count - 1 on an
            // empty segment list) — negative minutes then fed
            // the result bars/progress and crashed rendering
            // (user 2026-12-17: search still crashes).
            let leg2: RouteOption
            if b.station == trips[i].to {
                leg2 = RouteOption(stops: 0, transfers: 0, segments: [],
                                   minutes: 0, stations: [b.station])
            } else if let r = findRoute(fromName: b.station,
                                         toName: trips[i].to) {
                leg2 = r
            } else {
                return MeetingOutcome(result: nil, fail: .unreachable)
            }
            sides.append(MeetingSide(leg1: leg1, leg2: leg2,
                                     detour: b.detours[i]))
        }
        return MeetingOutcome(
            result: MeetingResult(station: b.station, sides: sides, gap: b.gap),
            fail: nil)
    }
}

// MARK: - Meeting-point search history (user 2026-12-17)
//
// Local-only, mirroring the Ride page's search history rules:
// newest first, identical ordered trips dedupe to the top, at
// most 10 entries per city, search time shown on the record
// card. The recommended meeting station is filled in when the
// computation finishes; a no-match search stays recorded with
// no station. Nothing leaves the device.
struct MeetingSearchHistoryEntry: Codable, Equatable, Hashable,
                                  Identifiable {
    var id: String
    var city: String
    var trips: [[String]]       // [[from, to], ...], 2 or 3 people
    var meetingStation: String?
    var completed: Bool?
    var ts: Double              // milliseconds, like Ride history
}

enum MeetingSearchHistory {
    static let defaultsKey = "metro-meeting-search-history"
    static let perCityLimit = 10

    static func load() -> [MeetingSearchHistoryEntry] {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey),
              let list = try? JSONDecoder().decode(
                [MeetingSearchHistoryEntry].self, from: data)
        else { return [] }
        return list.filter { entry in
            !entry.id.isEmpty && !entry.city.isEmpty
                && (2...3).contains(entry.trips.count)
                && entry.trips.allSatisfy {
                    $0.count == 2 && !$0[0].isEmpty && !$0[1].isEmpty
                        && $0[0] != $0[1]
                }
        }
    }

    static func save(_ list: [MeetingSearchHistoryEntry]) {
        if let data = try? JSONEncoder().encode(list) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }

    /// Record a validated search before computing, so leaving
    /// the page mid-computation still keeps the record. The
    /// result station is patched in by updateResult.
    static func record(city: String,
                       trips: [(from: String, to: String)])
        -> (entry: MeetingSearchHistoryEntry,
            list: [MeetingSearchHistoryEntry]) {
        let tripNames = trips.map { [$0.from, $0.to] }
        let entry = MeetingSearchHistoryEntry(
            id: UUID().uuidString, city: city, trips: tripNames,
            meetingStation: nil, completed: false,
            ts: Date().timeIntervalSince1970 * 1000)
        var list = load()
        list.removeAll { $0.city == city && $0.trips == tripNames }
        list.insert(entry, at: 0)
        var counts: [String: Int] = [:]
        list = list.filter { item in
            counts[item.city, default: 0] += 1
            return counts[item.city]! <= perCityLimit
        }
        save(list)
        return (entry, list)
    }

    /// Patch the outcome into the stored record. Reloads first,
    /// so a record deleted/cleared while computing is not
    /// resurrected.
    static func updateResult(id: String, station: String?)
        -> [MeetingSearchHistoryEntry] {
        var list = load()
        if let i = list.firstIndex(where: { $0.id == id }) {
            list[i].meetingStation = station
            list[i].completed = true
            save(list)
        }
        return list
    }
}

// MARK: - Meeting point page (user redesign 2026-12-16)

/// Duo button-placement spec (user 2026-12-19): the
/// tiled header's trailing tool button （历史 / 清空）
/// is a 44pt round glass button centred in the right
/// 84pt reserve column, below the status stack (the
/// header already drops by tiledHeaderTopInset) and
/// above the sidebar group; tiledHeader shifts it
/// +80 so its trailing edge sits 20pt from the
/// window edge. Non-Duo tiled (iPad) keeps the plain
/// 36pt in-content button unchanged.
private struct MeetingDuoToolButtonStyle: ViewModifier {
    func body(content: Content) -> some View {
        if DuoLayout.isDuoWindow {
            content
                .modifier(NativeGlassCircleButtonStyle())
                .foregroundColor(.primary)
                .frame(width: DuoLayout.toolButtonSize,
                       height: DuoLayout.toolButtonSize)
        } else {
            content
        }
    }
}

struct MeetingPointView: View {
    @EnvironmentObject var store: TransferStore
    @EnvironmentObject var settings: SettingsStore
    // B48 (user 2026-12-17 iPad screenshot 「退不出来」):
    // in the tiled layout this page sits in the right pane's
    // own NavigationStack, but no navigation bar renders
    // there (screenshot: no title, no close chevron, no
    // history button — same for the city picker / results
    // panes), so the toolbar close button in
    // TransferView.secondaryPane is unreachable and the
    // meeting page cannot be exited. Tiled pages therefore
    // carry an in-content header row (back chevron + title
    // + the toolbar's trailing action); push layout keeps
    // the system bar and shows no extra row.
    @Environment(\.tiledPane) private var tiledPane
    @FocusState private var focused: Int?
    // Up to 3 people × [from, to]; personCount 2 or 3.
    @State private var personCount = 2
    @State private var queries = Array(repeating: "", count: 6)
    @State private var stations: [TransferStation?] =
        Array(repeating: nil, count: 6)
    @State private var computing = false
    @State private var result: MeetingResult?
    @State private var errorText = ""
    @State private var prefilled = false
    // B47 (user 2026-12-17 iPad screenshot 「推不出来」,
    // A 东四十条→永安里 / B 东直门→南楼梓庄): the engine
    // finds 东四十条 for that pair (0 + 2 min, no detour),
    // but the result page never appeared. This view carried
    // TWO navigationDestination(isPresented:) modifiers
    // (result + history) on the same view; SwiftUI honours
    // only one of them, so flipping the result flag pushed
    // nothing. One item-based destination for both pages.
    private enum MeetRoute: Hashable { case result, history }
    @State private var navRoute: MeetRoute?
    @State private var history: [MeetingSearchHistoryEntry] =
        MeetingSearchHistory.load()
    // C58 Duo P2: history-grid container width for
    // even-column hinge avoidance (evenGridItems).
    @State private var historyGridWidth: CGFloat = 0

    private static let personColors: [Color] = [.blue, .orange, .purple]
    private static let personLetters = ["A", "B", "C"]

    private var missingCount: Int {
        (0..<(personCount * 2)).filter { stations[$0] == nil }.count
    }

    /// In-content header for the tiled pane (see tiledPane
    /// note above): back chevron, centred title, optional
    /// trailing action replicating the toolbar item that
    /// the missing navigation bar would have shown.
    private func tiledHeader(
        _ title: String, back: @escaping () -> Void,
        trailing: AnyView? = nil
    ) -> some View {
        ZStack {
            Text(title)
                .font(.headline)
                .lineLimit(1)
            HStack {
                Button(action: back) {
                    Image(systemName: "chevron.left")
                        .font(.body.weight(.semibold))
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(store.t("search.cancel"))
                Spacer()
                if let trailing {
                    // Duo: into the right 84pt reserve
                    // column (see MeetingDuoToolButtonStyle);
                    // shift is 0 on iPad tiling.
                    trailing
                        .modifier(MeetingDuoToolButtonStyle())
                        .offset(x: DuoLayout.tiledExitTrailingShift)
                } else {
                    Color.clear.frame(width: 36, height: 36)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10 + DuoLayout.tiledHeaderTopInset)
    }

    var body: some View {
        VStack(spacing: 0) {
            if tiledPane {
                tiledHeader(store.t("meet.title"), back: {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        store.meetingOpen = false
                    }
                }, trailing: AnyView(
                    Button {
                        history = MeetingSearchHistory.load()
                        navRoute = .history
                    } label: {
                        Image(systemName: "clock.arrow.circlepath")
                            .frame(width: 30, height: 30)
                            .contentShape(Rectangle())
                    }
                    .disabled(computing)
                    .accessibilityLabel(store.t("tr.history"))))
            }
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(store.t("meet.intro"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                ForEach(0..<personCount, id: \.self) { p in
                    personCard(p)
                    if let f = focused, f / 2 == p {
                        suggestionList(for: f)
                    }
                }
                if personCount < 3 {
                    addThirdButton
                }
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
                bottomCard
                tipSection
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 20)
        }
        .scrollDismissesKeyboard(.interactively)
        .padContentColumn(background: nil)
        .background(pageBackground)
        .navigationDestinationCompat(item: $navRoute) { route in
            switch route {
            case .result: resultPage
            case .history: historyPage
            }
        }
        .navigationTitle(store.t("meet.title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    history = MeetingSearchHistory.load()
                    navRoute = .history
                } label: {
                    Label(store.t("tr.history"),
                          systemImage: "clock.arrow.circlepath")
                        .labelStyle(.iconOnly)
                        .frame(width: 36, height: 36)
                }
                .disabled(computing)
            }
        }
        .onAppear {
            history = MeetingSearchHistory.load()
            prefill()
        }
        // City switch resets every field/result (user
        // 2026-12-17 搜索只搜当前城市）: station picks and
        // queries from the old city must not resolve against
        // same-name stations in the new one. History itself
        // is stored per city and only shown for this city.
        }
        .background(pageBackground)
        .onChange(of: store.city) { _ in
            queries = Array(repeating: "", count: 6)
            stations = Array(repeating: nil, count: 6)
            result = nil
            errorText = ""
            prefilled = false
            navRoute = nil
            focused = nil
            history = MeetingSearchHistory.load()
        }
    }

    private var pageBackground: Color {
        Color(uiColor: UIColor { trait in
            trait.userInterfaceStyle == .dark ? .black
                : .systemGroupedBackground
        })
    }

    private var resultPage: some View {
        VStack(spacing: 0) {
            if tiledPane {
                tiledHeader(store.t("meet.title"), back: {
                    navRoute = nil
                })
            }
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let r = result, let e = store.engine {
                    resultSection(r, e)
                } else if !errorText.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "mappin.slash")
                            .font(.system(size: 36))
                            .foregroundColor(.secondary)
                        Text(errorText)
                            .font(.body)
                            .foregroundColor(.primary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                    .padding(.horizontal, 16)
                    .modifier(MeetCard())
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 20)
        }
        .padContentColumn(background: nil)
        .background(pageBackground)
        .navigationTitle(store.t("meet.title"))
        .navigationBarTitleDisplayMode(.inline)
        }
        .background(pageBackground)
    }

    private func prefill() {
        guard !prefilled, let e = store.engine else { return }
        prefilled = true
        if let fs = store.fromStation ?? e.resolveStation(store.fromQuery) {
            stations[0] = fs; queries[0] = e.stName(fs)
        }
        if let ts = store.toStation ?? e.resolveStation(store.toQuery) {
            stations[1] = ts; queries[1] = e.stName(ts)
        }
    }

    // MARK: Search history page (grid cards, uniform buttons)

    private var historyForCity: [MeetingSearchHistoryEntry] {
        // Same display rule as Ride history: entries naming
        // stations absent from the current map data (e.g.
        // construction-map stations in normal mode) hide until
        // they exist again; stored records are never deleted
        // by a map switch.
        guard let e = store.engine else { return [] }
        return history.filter { entry in
            entry.city == store.city
                && entry.trips.allSatisfy {
                    e.data.stationByName[$0[0]] != nil
                        && e.data.stationByName[$0[1]] != nil
                }
        }
    }

    private var historyPage: some View {
        VStack(spacing: 0) {
            if tiledPane {
                tiledHeader(store.t("tr.history"), back: {
                    navRoute = nil
                }, trailing: historyForCity.isEmpty ? nil : AnyView(
                    Button {
                        clearHistory()
                    } label: {
                        Image(systemName: "trash")
                            .frame(width: 30, height: 30)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(store.t("tr.history.clear"))))
            }
        ScrollView {
            if historyForCity.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 40))
                        .foregroundColor(.secondary)
                    Text(store.t("tr.history"))
                        .font(.headline)
                        .foregroundColor(.primary)
                    Text(store.t("more.about.laDiag.none"))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 72)
                .padding(.horizontal, 16)
            } else {
                LazyVGrid(
                    columns: DuoLayout.evenGridItems(
                        minimum: 150, maximum: 230,
                        width: max(0, historyGridWidth - 32),
                        spacing: 12),
                    spacing: 12) {
                    ForEach(historyForCity) { entry in
                        historyCard(entry)
                    }
                }
                .padding(16)
                .measureGridWidth($historyGridWidth)
            }
        }
        .padContentColumn(background: nil)
        .background(pageBackground)
        .navigationTitle(store.t("tr.history"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !historyForCity.isEmpty {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        clearHistory()
                    } label: {
                        Label(store.t("tr.history.clear"),
                              systemImage: "trash")
                            .labelStyle(.iconOnly)
                            .frame(width: 36, height: 36)
                    }
                }
            }
        }
        }
        .background(pageBackground)
    }

    private func historyCard(_ entry: MeetingSearchHistoryEntry)
        -> some View {
        ZStack(alignment: .topTrailing) {
            Button {
                restoreHistory(entry)
            } label: {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 5) {
                        Image(systemName: "clock")
                            .font(.caption)
                        Text(historyTimeText(entry.ts) ?? "")
                            .font(.caption)
                            .lineLimit(1)
                    }
                    .foregroundColor(.secondary)
                    .frame(height: 28)
                    .padding(.trailing, 40)
                    ForEach(Array(entry.trips.enumerated()),
                            id: \.offset) { i, trip in
                        HStack(alignment: .top, spacing: 7) {
                            Text(Self.personLetters[
                                min(i, Self.personLetters.count - 1)])
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 22, height: 22)
                                .background(Circle().fill(
                                    Self.personColors[
                                        min(i, Self.personColors.count - 1)]))
                            Text("\(stationName(trip[0])) → \(stationName(trip[1]))")
                                .font(.footnote.weight(.semibold))
                                .foregroundColor(.primary)
                                .lineLimit(2)
                                .minimumScaleFactor(0.75)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .frame(minHeight: 22, alignment: .top)
                    }
                    Spacer(minLength: 0)
                    HStack(spacing: 5) {
                        Image(systemName: "mappin.circle.fill")
                            .foregroundColor(.blue)
                        Text(historyResultText(entry))
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Spacer(minLength: 0)
                    }
                    .frame(height: 22)
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                        Text(store.t("meet.find"))
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
                    .background(Capsule().fill(Color.blue))
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 240)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(computing)
            .modifier(HistoryGlassCard(cornerRadius: 24))
            Button {
                deleteHistory(entry)
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.secondary)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(
                        Color(uiColor: .tertiarySystemFill)))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .padding(8)
            .accessibilityLabel(store.t("tr.history.clear"))
        }
    }

    private func stationName(_ name: String) -> String {
        store.engine?.stNameStr(name) ?? name
    }

    private func historyResultText(
        _ entry: MeetingSearchHistoryEntry) -> String {
        if let station = entry.meetingStation,
           store.engine?.data.stationByName[station] != nil {
            return store.t("meet.station") + "：" + stationName(station)
        }
        if entry.completed == true {
            return store.t("meet.none")
        }
        return store.t("meet.computing")
    }

    private func historyTimeText(_ ts: Double) -> String? {
        guard ts > 0 else { return nil }
        let date = Date(timeIntervalSince1970: ts / 1000)
        let cal = Calendar.current
        let f = DateFormatter()
        if cal.isDateInToday(date) {
            f.dateFormat = "HH:mm"
            return store.t("tr.history.today") + " " + f.string(from: date)
        }
        if cal.isDateInYesterday(date) {
            f.dateFormat = "HH:mm"
            return store.t("tr.history.yesterday") + " "
                + f.string(from: date)
        }
        f.dateFormat = cal.isDate(date, equalTo: Date(),
                                  toGranularity: .year)
            ? "M月d日" : "yyyy年M月d日"
        return f.string(from: date)
    }

    /// Tap a record card: refill every person and re-run the
    /// search, like Ride history's one-tap re-search.
    private func restoreHistory(_ entry: MeetingSearchHistoryEntry) {
        guard !computing, let e = store.engine else { return }
        var restored: [TransferStation] = []
        for trip in entry.trips {
            guard let from = e.data.stationByName[trip[0]],
                  let to = e.data.stationByName[trip[1]]
            else { return }
            restored.append(from)
            restored.append(to)
        }
        personCount = entry.trips.count
        queries = Array(repeating: "", count: 6)
        stations = Array(repeating: nil, count: 6)
        for (i, st) in restored.enumerated() {
            stations[i] = st
            queries[i] = e.stName(st)
        }
        focused = nil
        result = nil
        errorText = ""
        navRoute = nil
        // Let the pop finish before compute pushes the result
        // page, so the two navigation transitions don't clash.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            compute()
        }
    }

    private func deleteHistory(_ entry: MeetingSearchHistoryEntry) {
        history.removeAll { $0.id == entry.id }
        MeetingSearchHistory.save(history)
    }

    private func clearHistory() {
        // Clear only the records visible for the current city /
        // map, matching Ride history's clear rule.
        let visible = Set(historyForCity.map { $0.id })
        history.removeAll { visible.contains($0.id) }
        MeetingSearchHistory.save(history)
    }

    // MARK: Input cards

    private func personCard(_ p: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Text(Self.personLetters[min(p, Self.personLetters.count - 1)])
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Self.personColors[min(p, Self.personColors.count - 1)]))
                Text(store.t("meet.person\(p + 1)"))
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundColor(.primary)
                Spacer()
                if p == 2 {
                    Button {
                        personCount = 2
                        queries[4] = ""; queries[5] = ""
                        stations[4] = nil; stations[5] = nil
                        result = nil; errorText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.bottom, 6)
            HStack(alignment: .top, spacing: 12) {
                // Departure dot — dashed connector — arrival ring,
                // in the person's colour (user mockup).
                VStack(spacing: 0) {
                    Circle().fill(Self.personColors[min(p, Self.personColors.count - 1)])
                        .frame(width: 12, height: 12)
                        .padding(.top, 14)
                    DashedVLine(color: Self.personColors[min(p, Self.personColors.count - 1)].opacity(0.6))
                        .frame(width: 2, height: 44)
                    Circle()
                        .strokeBorder(Self.personColors[min(p, Self.personColors.count - 1)], lineWidth: 3)
                        .frame(width: 12, height: 12)
                        .padding(.bottom, 14)
                }
                VStack(spacing: 0) {
                    fieldRow(index: p * 2, labelKey: "meet.from")
                    Divider()
                    fieldRow(index: p * 2 + 1, labelKey: "meet.to")
                }
                Button {
                    swapFields(p)
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(
                            Color(uiColor: .tertiarySystemFill)))
                }
                .buttonStyle(.plain)
                .padding(.top, 30)
            }
        }
        .padding(16)
        .modifier(MeetCard())
    }

    private func swapFields(_ p: Int) {
        queries.swapAt(p * 2, p * 2 + 1)
        stations.swapAt(p * 2, p * 2 + 1)
        result = nil
        errorText = ""
    }

    private func fieldRow(index: Int, labelKey: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(store.t(labelKey))
                    .font(.system(size: 16))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .layoutPriority(1)
                TextField(store.t(index % 2 == 0 ? "tr.phFrom" : "tr.phTo"),
                          text: Binding(
                            get: { queries[index] },
                            set: { v in
                                queries[index] = v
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
                        result = nil; errorText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            if let st = stations[index], let e = store.engine {
                MapBadgeFlowLayout(spacing: 6) {
                    ForEach(e.stationLines(st.n), id: \.key) { ln in
                        LineBadgeView(parts: e.badgeParts(ln),
                                      colorHex: ln.color, textHex: ln.text)
                    }
                }
            }
        }
        .padding(.vertical, 10)
    }

    private var addThirdButton: some View {
        Button {
            personCount = 3
            result = nil; errorText = ""
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(Color.blue))
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.t("meet.addThird"))
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(.primary)
                    Text(store.t("meet.addThirdSub"))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.secondary)
            }
            .padding(16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .modifier(MeetCard())
    }

    private var bottomCard: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "mappin.circle.fill")
                    .foregroundColor(.blue)
                Text(missingCount > 0
                     ? store.t("meet.remaining",
                               ["n": String(missingCount)])
                     : store.t("meet.ready"))
                    .font(.system(size: 17, weight: .medium))
                    .foregroundColor(.primary)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            Button {
                compute()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                    Text(store.t("meet.find"))
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .frame(height: 38)
            }
            .modifier(TransferActionButtonStyle(
                nativeGlass: true, prominentBlue: true,
                tint: CityLogoTint.color(for: store.city)))
            .frame(height: 56)
            .opacity(missingCount > 0 ? 0.55 : 1)
            .disabled(computing)
        }
        .padding(16)
        .modifier(MeetCard())
    }

    private var tipSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider()
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "lightbulb")
                    .foregroundColor(.secondary)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.t("meet.tipTitle"))
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.primary)
                    Text(store.t("meet.tipBody"))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(.top, 4)
    }

    @ViewBuilder
    private func suggestionList(for index: Int) -> some View {
        if let e = store.engine {
            let list = e.suggestList(query: queries[index])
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
                                    LineBadgeView(parts: e.badgeParts(ln),
                                                  colorHex: ln.color,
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
                        .onTapGesture { pick(sug.st, index: index) }
                        if sug.st.n != list.last?.st.n {
                            Divider().padding(.leading, 14)
                        }
                    }
                }
                .modifier(MeetCard())
            }
        }
    }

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

    // MARK: Compute

    private func compute() {
        guard !computing, let e = store.engine else { return }
        let n = personCount * 2
        for i in 0..<n where stations[i] == nil {
            if let st = e.resolveStation(queries[i]) {
                stations[i] = st
                queries[i] = e.stName(st)
            }
        }
        let missing = (0..<n).filter { stations[$0] == nil }
        guard missing.isEmpty else {
            let latin = settings.effectiveLanguage.usesLatinNames
            let fields = missing.map { i in
                store.t("meet.person\(i / 2 + 1)")
                    + (latin ? " " : "")
                    + store.t(i % 2 == 0 ? "meet.from" : "meet.to")
            }.joined(separator: latin ? ", " : "、")
            errorText = store.t("meet.missing", ["fields": fields])
            focused = missing.first
            result = nil
            return
        }
        for p in 0..<personCount
        where stations[p * 2]!.n == stations[p * 2 + 1]!.n {
            errorText = store.t("meet.sameTrip")
            result = nil
            return
        }
        focused = nil
        computing = true
        errorText = ""
        result = nil
        let trips = (0..<personCount).map {
            (from: stations[$0 * 2]!.n, to: stations[$0 * 2 + 1]!.n)
        }
        let recorded = MeetingSearchHistory.record(city: store.city,
                                                   trips: trips)
        history = recorded.list
        let historyID = recorded.entry.id
        // Background work runs on a cloned engine: the shared
        // store engine has mutable caches (odFareCache,
        // lineRankCache) and transfer-page line pins, and the
        // main thread keeps rendering badges/suggestions with
        // it while we compute — concurrent mutation of those
        // caches is a data race. The clone shares the
        // read-only city data, carries no line pins (meeting
        // legs must not inherit the transfer page's pins).
        let bg = TransferEngine(data: e.data, lang: e.lang)
        bg.departTime = e.departTime
        bg.searchDate = e.searchDate
        DispatchQueue.global(qos: .userInitiated).async {
            var outcome = bg.meetingPoint(trips: trips)
            if var r = outcome.result {
                for i in r.sides.indices where i < trips.count {
                    bg.decorateRoute(&r.sides[i].leg1,
                                     fromName: trips[i].from,
                                     toName: r.station)
                    bg.decorateRoute(&r.sides[i].leg2,
                                     fromName: r.station,
                                     toName: trips[i].to)
                }
                outcome.result = r
            }
            DispatchQueue.main.async {
                computing = false
                history = MeetingSearchHistory.updateResult(
                    id: historyID, station: outcome.result?.station)
                if let r = outcome.result {
                    result = r
                    navRoute = .result
                } else {
                    switch outcome.fail {
                    case .detour(let m):
                        errorText = store.t("meet.noMatchDetour",
                                            ["n": String(m)])
                    case .gap(let m):
                        errorText = store.t("meet.noMatchGap",
                                            ["n": String(m)])
                    default:
                        errorText = store.t("meet.noMatch")
                    }
                    navRoute = .result
                }
            }
        }
    }

    // MARK: Result

    @ViewBuilder
    private func resultSection(_ r: MeetingResult,
                               _ e: TransferEngine) -> some View {
        Button {
            store.bridge?.transferOpenStationDetail(r.station)
        } label: {
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(store.t("meet.station"))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Text(e.stNameStr(r.station))
                        .font(.system(size: 30, weight: .bold))
                        .foregroundColor(.primary)
                    MapBadgeFlowLayout(spacing: 6) {
                        ForEach(e.stationLines(r.station), id: \.key) { ln in
                            LineBadgeView(parts: e.badgeParts(ln),
                                          colorHex: ln.color,
                                          textHex: ln.text, large: true)
                        }
                    }
                    Text(store.t("meet.tapDetail") + "  ›")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer(minLength: 0)
                // Real-data bars: each person's minutes to the
                // meeting station, person-coloured.
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(Array(r.sides.enumerated()), id: \.offset) { i, s in
                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(Self.personColors[min(i, Self.personColors.count - 1)].opacity(0.75))
                                .frame(width: 22,
                                       height: barHeight(s.leg1.minutes,
                                                         r: r))
                            Text(store.t("tr.minutes",
                                         ["n": String(s.leg1.minutes)]))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                                .fixedSize()
                        }
                    }
                }
            }
            .padding(16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .modifier(MeetCard())
        if r.gap > 0 {
            Text(store.t("meet.gap", ["n": String(r.gap)]))
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        ForEach(Array(r.sides.enumerated()), id: \.offset) { i, s in
            sideCard(person: i, side: s, meet: r.station, e: e)
        }
        Text(store.t("meet.punctNote"))
            .font(.caption)
            .foregroundColor(.secondary)
    }

    private func barHeight(_ minutes: Int, r: MeetingResult) -> CGFloat {
        let maxM = max(1, r.sides.map { $0.leg1.minutes }.max() ?? 1)
        return 18 + 54 * CGFloat(max(0, minutes)) / CGFloat(maxM)
    }

    /// Rough punctuality ESTIMATE (user 2026-12-16: estimate
    /// from transfers / walking / peak hour, labelled as an
    /// estimate — not measured data).
    private func punctualityEstimate(_ s: MeetingSide) -> Int {
        var score = 97.0
        let transfers = s.leg1.transfers + s.leg2.transfers
        score -= Double(transfers) * 4
        let walks = (s.leg1.segments + s.leg2.segments)
            .filter { $0.virtual }.count
        score -= Double(walks) * 5
        score -= Double(s.detour) * 0.4
        score -= Double(s.leg1.minutes + s.leg2.minutes) / 12
        let hour = Calendar.current.component(.hour, from: Date())
        if (7..<9).contains(hour) || (17..<19).contains(hour) {
            score -= 6
        }
        return min(98, max(50, Int(score.rounded())))
    }

    private func sideCard(person: Int, side: MeetingSide,
                          meet: String, e: TransferEngine) -> some View {
        let fromName = side.leg1.stations.first ?? ""
        let toName = side.leg2.stations.last ?? ""
        let total = side.leg1.minutes + side.leg2.minutes
        let color = Self.personColors[min(person, Self.personColors.count - 1)]
        let pct = punctualityEstimate(side)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle().fill(color).frame(width: 12, height: 12)
                Text("\(store.t("meet.person\(person + 1)")) · \(e.stNameStr(fromName)) → \(e.stNameStr(meet)) → \(e.stNameStr(toName))")
                    .font(.headline)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(store.t("tr.minutes", ["n": String(total)]))
                    .font(.title3.weight(.bold))
                    .foregroundColor(.primary)
                Text(side.detour > 0
                     ? store.t("meet.detour", ["n": String(side.detour)])
                     : store.t("meet.noDetour"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            HStack(alignment: .center, spacing: 12) {
                VStack(spacing: 5) {
                    // Progress: share of the trip spent reaching
                    // the meeting station, bubble = those minutes.
                    GeometryReader { geo in
                        let frac = total > 0
                            ? min(1, max(0, CGFloat(side.leg1.minutes)
                                         / CGFloat(total))) : 0
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color(uiColor: .tertiarySystemFill))
                            Capsule().fill(color)
                                .frame(width: max(10, geo.size.width * frac))
                            Text(store.t("tr.minutes",
                                         ["n": String(side.leg1.minutes)]))
                                .font(.caption2.weight(.semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(color))
                                .offset(x: min(max(0, geo.size.width * frac - 22),
                                               geo.size.width - 52),
                                        y: -20)
                        }
                    }
                    .frame(height: 10)
                    .padding(.top, 18)
                    HStack {
                        Text(store.t("tr.minutes",
                                     ["n": String(side.leg1.minutes)]))
                        Spacer()
                        Text(store.t("tr.minutes", ["n": String(total)]))
                    }
                    .font(.caption)
                    .foregroundColor(.secondary)
                }
                VStack(spacing: 2) {
                    HStack(spacing: 3) {
                        Text("\(pct)%")
                            .font(.title3.weight(.bold))
                            .foregroundColor(.primary)
                        Image(systemName: pct >= 80
                              ? "chart.line.uptrend.xyaxis"
                              : "chart.line.downtrend.xyaxis")
                            .font(.caption)
                            .foregroundColor(pct >= 80 ? .green : .orange)
                    }
                    Text(store.t("meet.punctEst"))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 12,
                                             style: .continuous)
                    .fill(Color(uiColor: .tertiarySystemFill).opacity(0.6)))
            }
            legRow(route: side.leg1, e: e)
            legRow(route: side.leg2, e: e)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(MeetCard())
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

/// Rounded card matching the mockup (20pt radius, grouped
/// secondary fill — legible in light and dark).
struct MeetCard: ViewModifier {
    func body(content: Content) -> some View {
        content.adjustableGlass(
            in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

struct DashedVLine: View {
    var color: Color
    var body: some View {
        GeometryReader { geo in
            Path { p in
                p.move(to: CGPoint(x: geo.size.width / 2, y: 0))
                p.addLine(to: CGPoint(x: geo.size.width / 2,
                                      y: geo.size.height))
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2,
                                              dash: [3, 4]))
        }
    }
}

/// Badge chain for a meeting side route (display only).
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
                                  colorHex: seg.color, textHex: seg.text,
                                  large: true)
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
