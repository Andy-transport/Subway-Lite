import UIKit
import SwiftUI
import Combine
import LinkPresentation

// MARK: - Notes （备忘录）: saved via-station trip chains
//
// User spec (2026-12-03): a station-chain editor —
// 起点 → 途径站（可多个）→ 终点 — plus a 搜索行程 button
// that plans leg by leg with the existing TransferEngine
// (the route must pass through every input station in
// order) and merges the result (total time / fare /
// per-leg detail, route-detail styling). Chains are saved
// locally (UserDefaults, never uploaded); the page lists
// the current city's saved chains — tap to re-search,
// delete to remove. City name sits top-left. Station
// picking reuses the Transfer page's suggestion semantics
// (engine.suggestList / filteredStations + badge rows).

protocol NotesBridge: AnyObject {
    var notesCurrentCity: String { get }
    var notesSettingsStore: SettingsStore? { get }
    /// Transfer page's chosen departure time/date (top-right
    /// "07:07 出发" picker): Notes planning starts at that
    /// moment, not the current clock (user 2026-12-09).
    var notesDepartTime: String? { get }
    var notesSearchDate: String? { get }
    func notesAccentColor() -> UIColor
    /// Sync the planned route to the line map / real map
    /// trace (selected-route channel only — no tab switch;
    /// the user stays on the Notes page and sees the trace
    /// when they go to the map themselves).
    func notesSyncRouteToMap(_ route: RouteOption)
    /// Tap on the 合计 card (user 2026-12-06 「点合计卡片跳
    /// 地图看全程」): sync the merged route to the map
    /// trace and switch to the map tab, so the whole
    /// planned route shows there （线路图/配线图 via the
    /// web selected trace, 地图 via the real-map route
    /// fallback — the same selected channel as
    /// notesSyncRouteToMap, no jump mode).
    func notesOpenRouteOnMap(_ route: RouteOption)
    /// Clear the Notes route from the map trace (a synced
    /// re-plan came back with no result).
    func notesClearRouteOnMap()
}

struct NoteChain: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var city: String
    var stations: [String]
    var createdAt: Date = Date()
}

struct NotePlanResult {
    var legs: [RouteOption]
    var merged: RouteOption
}

/// History presentation (user 2026-12-03, Apple Notes
/// style): two-column card gallery or time-grouped list.
enum NotesHistoryMode: String {
    case gallery
    case list
}

/// Single-layer native Liquid Glass for the tall
/// waterfall cards (C64): system .regular only, no
/// tint/backing/border/shadow, not tied to map sliders.
private struct NotesTallCardGlass: ViewModifier {
    var cornerRadius: CGFloat = 36
    @ObservedObject private var glass = GlassTintModel.shared
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(
            cornerRadius: cornerRadius, style: .continuous)
        Group {
            if #available(iOS 26.0, *), glass.enabled {
                content.glassEffect(.regular, in: shape)
            } else {
                content.background(Color.metroWhiteCard, in: shape)
            }
        }
    }
}

final class NotesStore: ObservableObject {
    weak var bridge: NotesBridge?

    private(set) var engine: TransferEngine?
    @Published var dataReady = false
    @Published var dataVersion = 0
    private var loadGeneration = 0
    /// Data variant the engine was built with
    /// (BjPlanData.dataVariant: 0 operating, 1 full
    /// construction, 2 December 22号线 only).
    private var dataVariant = 0

    @Published var city: String = "bj"
    @Published var accentColor: UIColor = .systemBlue
    /// All saved chains (every city); display filters by city.
    @Published var chains: [NoteChain] = []
    /// Editor slots: canonical station names, nil = unpicked.
    /// Always at least [start, end]; vias sit between.
    /// Kept in sync with the parsed editor text.
    @Published var slots: [String?] = [nil, nil]
    /// Document-style editor text (Apple Notes style): station
    /// names typed one after another, separated by → (or
    /// newline / 、/ ，). Parsed into the chain on search.
    @Published var editorText: String = ""
    /// Tokens in the editor text that are not stations of the
    /// current city (marked under the editor while typing).
    @Published var invalidTokens: [String] = []
    @Published var result: NotePlanResult?
    @Published var errorText: String = ""
    /// Editor screen vs history screen (gallery/list).
    @Published var editing = false
    /// Gallery / list history presentation; remembered.
    @Published var historyMode: NotesHistoryMode = .gallery {
        didSet { UserDefaults.standard.set(historyMode.rawValue, forKey: "metro-notes-history-mode") }
    }
    /// History filter text (floating search button).
    @Published var historyQuery: String = ""
    /// Multi-select mode (menu 选择）: batch delete.
    @Published var selecting = false
    @Published var selectedIDs: Set<UUID> = []
    /// Per-leg pinned boarding line (leg index → line key),
    /// Transfer-page lock semantics, set from the leg-card
    /// picker. Cleared whenever the chain changes. An
    /// empty-string value means the user explicitly
    /// unpinned a leg whose text carries a line prefix.
    @Published var legPins: [Int: String] = [:]
    /// Departure-line pins parsed from the editor text
    /// (leg index → line key): the number typed before a
    /// station pins that station's line, so it constrains
    /// the leg DEPARTING there as well as the leg arriving
    /// there (first station: departure only). Without the
    /// departure side a via pin was ignored on the next
    /// leg — 7九龙山 arrived on Line 7 but departed on
    /// Line 14 (user report 2026-12-08).
    @Published var textFromPins: [Int: String] = [:]
    /// Arrival-line pins parsed from the editor text
    /// (leg index → line key): the number typed before a
    /// station pins the leg that ends there (last station:
    /// arrival only). The leg-card picker (legPins)
    /// overrides the text pins.
    @Published var textToPins: [Int: String] = [:]
    /// Ring-direction pins parsed from the editor text
    /// (leg index → line key → 内环/外环）: same landing rule
    /// as the line pins (a via station pins the ring
    /// direction on both adjoining legs).
    @Published var textRingPins: [Int: [String: String]] = [:]

    /// Effective boarding-line pin for a leg: explicit
    /// picker choice first ("" = forced none), then the
    /// text's first-station number.
    func effectiveFromPin(leg: Int) -> String? {
        if let p = legPins[leg] { return p.isEmpty ? nil : p }
        return textFromPins[leg]
    }

    /// Effective arrival-line pin for a leg: the text
    /// number before the leg's destination station. A
    /// picker choice of another boarding line replaces
    /// the text pins; merely unpinning the boarding line
    /// ("") keeps the arrival pin.
    func effectiveToPin(leg: Int) -> String? {
        if let p = legPins[leg], !p.isEmpty { return nil }
        return textToPins[leg]
    }

    private static let chainsKey = "metro-note-chains"

    init() {
        if let raw = UserDefaults.standard.string(forKey: "metro-notes-history-mode"),
           let m = NotesHistoryMode(rawValue: raw) {
            historyMode = m
        }
        // C64: user rejected the staggered single-column
        // list cards; the tall two-column waterfall is
        // the settled presentation, so switch stored
        // list users to gallery once.
        if !UserDefaults.standard.bool(
            forKey: "metro-notes-gallery-c64") {
            UserDefaults.standard.set(
                true, forKey: "metro-notes-gallery-c64")
            historyMode = .gallery
        }
        loadChains()
    }

    func t(_ key: String, _ vars: [String: String] = [:]) -> String {
        if let e = engine { return e.t(key, vars) }
        let lang = bridge?.notesSettingsStore?.effectiveLanguage ?? .zhHans
        return SettingsStrings.t(key, lang: lang, vars: vars)
    }

    var cityName: String {
        let lang = engine?.lang ?? bridge?.notesSettingsStore?.effectiveLanguage ?? .zhHans
        return SettingsData.cityName(city, lang: lang)
    }

    var cityChains: [NoteChain] {
        // Display-only filter (user 2026-12-12), same rule as
        // the transfer search history: chains naming stations
        // absent from the current map's data set — e.g.
        // unopened 建设图 stations after switching to another
        // map — disappear, and reappear back on the 建设图.
        // Saved chains are never deleted by a map switch.
        guard let e = engine else { return [] }
        return chains.filter {
            $0.city == city
                && $0.stations.allSatisfy { e.data.stationByName[$0] != nil }
        }
    }

    /// City chains narrowed by the history search field
    /// (canonical or display station name contains query).
    var filteredChains: [NoteChain] {
        let q = historyQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return cityChains }
        return cityChains.filter { chain in
            chain.stations.contains {
                $0.lowercased().contains(q)
                    || (engine?.stNameStr($0).lowercased().contains(q) ?? false)
            }
        }
    }

    /// Time groups for the list presentation (Apple Notes
    /// buckets): today / yesterday / previous 7 days /
    /// previous 30 days / earlier. Keys are string-table
    /// keys; empty groups are dropped.
    var groupedChains: [(String, [NoteChain])] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        var buckets: [(String, [NoteChain])] = [
            ("notes.today", []), ("notes.yesterday", []),
            ("notes.past7", []), ("notes.past30", []), ("notes.earlier", []),
        ]
        for chain in filteredChains {
            let day = cal.startOfDay(for: chain.createdAt)
            let diff = cal.dateComponents([.day], from: day, to: today).day ?? 0
            let idx = diff <= 0 ? 0 : diff == 1 ? 1 : diff <= 7 ? 2 : diff <= 30 ? 3 : 4
            buckets[idx].1.append(chain)
        }
        return buckets.filter { !$0.1.isEmpty }
    }

    func toggleHistoryMode() {
        historyMode = historyMode == .gallery ? .list : .gallery
    }

    /// Floating compose button: fresh editor.
    func newChain() {
        slots = [nil, nil]
        editorText = ""
        invalidTokens = []
        result = nil
        errorText = ""
        legPins = [:]
        editing = true
    }

    func closeEditor() {
        editing = false
    }

    // MARK: Multi-select (batch delete)

    func enterSelectMode() {
        selecting = true
        selectedIDs = []
    }

    func exitSelectMode() {
        selecting = false
        selectedIDs = []
    }

    func toggleSelect(_ chain: NoteChain) {
        if selectedIDs.contains(chain.id) {
            selectedIDs.remove(chain.id)
        } else {
            selectedIDs.insert(chain.id)
        }
    }

    func deleteSelected() {
        // Only visible chains can be deleted; hidden
        // unopened-station chains survive a map switch.
        let visible = Set(cityChains.map { $0.id })
        chains.removeAll { selectedIDs.contains($0.id) && visible.contains($0.id) }
        persistChains()
        exitSelectMode()
    }

    // MARK: Shell sync (same contract as LineDiagramStore)

    func syncFromShell() {
        guard let bridge = bridge else { return }
        accentColor = bridge.notesAccentColor()
        let c = bridge.notesCurrentCity
        if c != city || engine == nil {
            cityDidChange(c)
        } else if BjPlanData.dataVariant(city: c) != dataVariant {
            // Plan-mode toggle only: swap the engine data,
            // keep the editor text / chains untouched. Drop
            // the computed result: it may carry 22号线/京雄快线
            // segments that must not show with construction
            // search off (user 2026-12-13 badge leak); the
            // chain itself is kept and re-plans on 搜索行程.
            result = nil
            loadCity(c)
        } else {
            syncEngineLang()
        }
    }

    func syncEngineLang() {
        guard let e = engine, let ss = bridge?.notesSettingsStore else { return }
        let lang = ss.effectiveLanguage
        if e.lang != lang {
            e.lang = lang
            dataVersion += 1
        }
    }

    private func cityDidChange(_ c: String) {
        city = c
        // History search is per-city (user 2026-12-17
        // 搜索只搜当前城市）: never filter the new city's
        // chains with the old city's query.
        historyQuery = ""
        slots = [nil, nil]
        editorText = ""
        invalidTokens = []
        result = nil
        errorText = ""
        loadCity(c)
    }

    private func loadCity(_ c: String) {
        dataReady = false
        loadGeneration += 1
        let gen = loadGeneration
        NativeCityDataCache.shared.load(c) { [weak self] data in
            guard let self = self, gen == self.loadGeneration else { return }
            if let data = data {
                let lang = self.bridge?.notesSettingsStore?.effectiveLanguage ?? .zhHans
                self.dataVariant = BjPlanData.dataVariant(city: c)
                self.engine = TransferEngine(
                    data: self.dataVariant == 2
                        ? BjPlanData.augmented(
                            data, dec2026Only: true)
                        : (self.dataVariant == 1
                            ? BjPlanData.augmented(data) : data),
                    lang: lang)
                self.dataReady = true
                self.dataVersion += 1
            } else {
                self.dataReady = false
            }
        }
    }

    // MARK: Persistence (local only)

    private func loadChains() {
        guard let data = UserDefaults.standard.data(forKey: Self.chainsKey),
              let decoded = try? JSONDecoder().decode([NoteChain].self, from: data) else { return }
        chains = decoded
    }

    private func persistChains() {
        if let data = try? JSONEncoder().encode(chains) {
            UserDefaults.standard.set(data, forKey: Self.chainsKey)
        }
    }

    // MARK: Editor ops

    private func edited() {
        result = nil
        errorText = ""
        legPins = [:]
    }

    func setSlot(_ index: Int, station: String?) {
        guard slots.indices.contains(index) else { return }
        slots[index] = station
        edited()
    }

    func addVia() {
        slots.insert(nil, at: max(1, slots.count - 1))
        edited()
    }

    func removeSlot(at index: Int) {
        guard slots.count > 2, slots.indices.contains(index) else { return }
        slots.remove(at: index)
        edited()
    }

    func moveSlot(at index: Int, by delta: Int) {
        let target = index + delta
        guard slots.indices.contains(index), slots.indices.contains(target) else { return }
        slots.swapAt(index, target)
        edited()
    }

    // MARK: Editor text parsing (document-style input)
    //
    // User format (2026-12-04): segments separated by "-",
    // displayed as "→" since 2026-12-05 (a typed "-" is
    // converted in the editor; the parser keeps accepting
    // "-" so old saved text still works),
    // each segment = line number + station name, e.g.
    // "3石佛营--14大望路-1-国贸-10金台夕照-17永安里". The
    // line number before a station is the line you ARRIVE
    // at that station on (the first station's number is
    // the departure line), so it pins the leg ending at
    // that station. Consecutive separators ("--")
    // collapse; a segment that is only a line identifier
    // ("-1-") applies to the next station. Segments
    // without a line number auto-pick the nearest route.
    // → / newline / 、/ ，/ ； also separate.

    static let separators: Set<Character> = ["-", "—", "－", "→", ">", "、", "，", ",", "；", ";", "\n", "\r"]

    /// Split the editor text into raw segments on any
    /// separator; empty segments (consecutive separators)
    /// are dropped.
    static func tokens(in text: String) -> [String] {
        text.split(whereSeparator: { separators.contains($0) })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    struct ParsedEntry {
        var name: String
        var lineKey: String?
        /// Ring direction （内环/外环） typed after the line
        /// number (10内环/10外环， user-confirmed 2026-12-06;
        /// 10内/10外/10环内/10环外 kept as aliases).
        var ring: String? = nil
    }

    /// Resolve a typed line identifier ("3", "14号线", "S1",
    /// "亦庄T1", "Line 3") to a line key.
    func resolveLineKey(_ typed: String) -> String? {
        guard let e = engine else { return nil }
        var t = typed.trimmingCharacters(in: .whitespaces)
        if t.lowercased().hasPrefix("line ") { t = String(t.dropFirst(5)) }
        if t.hasSuffix("号线") { t = String(t.dropLast(2)) }
        else if t.hasSuffix("线") { t = String(t.dropLast()) }
        guard !t.isEmpty else { return nil }
        for key in e.data.lineOrder {
            guard let line = e.data.lines[key] else { continue }
            var n = line.name
            if n.hasSuffix("号线") { n = String(n.dropLast(2)) }
            else if n.hasSuffix("线") { n = String(n.dropLast()) }
            if n == t || line.name == typed || key == typed { return key }
        }
        // Letter codes for named lines (case-insensitive):
        // xj=西郊线 yz=亦庄线 yzt1=亦庄T1线 cp=昌平线
        // fs=房山线 dae=大兴机场线 cae=首都机场线 yf=燕房线.
        // dae/jx both resolve to the merged
        // 大兴机场线-京雄快线 in construction mode (user
        // 2026-12-12); normal mode keeps 大兴机场线 only.
        let codes: [String: [String]] = [
            "xj": ["西郊线"], "yz": ["亦庄线"], "yzt1": ["亦庄T1线"],
            "cp": ["昌平线"], "fs": ["房山线"],
            "dae": ["大兴机场线", "大兴机场线-京雄快线"],
            "cae": ["首都机场线"], "yf": ["燕房线"],
            "jx": ["京雄快线", "大兴机场线-京雄快线"],
            "jxb": ["京雄快线支线", "大兴机场线-京雄快线支线"],
        ]
        if let targets = codes[t.lowercased()] {
            for key in e.data.lineOrder {
                if targets.contains(e.data.lines[key]?.name ?? "") { return key }
            }
        }
        // Typed 京雄快线 / 大兴机场线 in construction mode
        // mean the merged line.
        if typed == "京雄快线" || typed == "大兴机场线" {
            for key in e.data.lineOrder {
                if e.data.lines[key]?.name == "大兴机场线-京雄快线" { return key }
            }
        }
        // Case-insensitive key match for lines not in the
        // code table ("s1" for S1).
        for key in e.data.lineOrder {
            if key.lowercased() == t.lowercased() { return key }
        }
        // Pure digits ("1", "4") mean the N号线 line even
        // when its display name is longer (1号线-八通线,
        // 4号线-大兴线): match the name's leading number.
        if t.allSatisfy({ $0.isNumber }) {
            for key in e.data.lineOrder {
                guard let line = e.data.lines[key] else { continue }
                let digits = line.name.prefix(while: { $0.isNumber })
                if !digits.isEmpty, String(digits) == t { return key }
            }
        }
        return nil
    }

    /// Ring-aware line resolution: a trailing 内环/外环 after
    /// the line identifier pins the ring direction —
    /// "10内环", "10外环" (user-confirmed syntax 2026-12-06;
    /// "10内"/"10外"/"10环内"/"10环外" kept as aliases so
    /// saved chains keep working). The ring is only accepted
    /// when the resolved line is a loop line; plain
    /// identifiers resolve exactly as before.
    func resolveLineKeyRing(_ typed: String) -> (key: String, ring: String?)? {
        if let k = resolveLineKey(typed) { return (k, nil) }
        guard let e = engine else { return nil }
        for (suffix, ring) in [("内环", "内环"), ("外环", "外环"), ("环内", "内环"), ("环外", "外环"), ("内", "内环"), ("外", "外环")] {
            guard typed.hasSuffix(suffix), typed.count > suffix.count else { continue }
            let base = String(typed.dropLast(suffix.count))
            if let k = resolveLineKey(base), e.data.lines[k]?.loop == true {
                return (k, ring)
            }
        }
        return nil
    }

    /// Short label typed before a station name ("3", "S1",
    /// "亦庄T1", "首都机场").
    func lineShortLabel(_ key: String) -> String {
        guard let e = engine else { return key }
        var n = e.lineNameByKey(key)
        if n.hasSuffix("号线") { n = String(n.dropLast(2)) }
        else if n.hasSuffix("线") { n = String(n.dropLast()) }
        return n
    }

    /// Parse raw segments into chain entries. A segment is
    /// a station, a line+station pair, or a lone line
    /// identifier carried to the next station. Segments
    /// that parse as none of these come back as invalid;
    /// the first station whose pinned line does not serve
    /// it comes back as lineMismatch.
    func parseTokens(_ toks: [String])
        -> (entries: [ParsedEntry], invalid: [String],
            lineMismatch: (station: String, lineKey: String)?) {
        var entries: [ParsedEntry] = []
        var invalid: [String] = []
        var pendingLine: String? = nil
        var pendingRing: String? = nil
        for tok in toks {
            if let st = resolveStation(tok) {
                entries.append(ParsedEntry(name: st, lineKey: pendingLine, ring: pendingRing))
                pendingLine = nil
                pendingRing = nil
                continue
            }
            var matched = false
            let chars = Array(tok)
            if chars.count > 1 {
                for i in 1..<chars.count {
                    let prefix = String(chars[0..<i])
                    let rest = String(chars[i...])
                    if let lr = resolveLineKeyRing(prefix), let st = resolveStation(rest) {
                        entries.append(ParsedEntry(name: st, lineKey: lr.key, ring: lr.ring))
                        pendingLine = nil
                        pendingRing = nil
                        matched = true
                        break
                    }
                }
            }
            if matched { continue }
            if let lr = resolveLineKeyRing(tok) {
                pendingLine = lr.key
                pendingRing = lr.ring
                continue
            }
            invalid.append(tok)
        }
        var mismatch: (station: String, lineKey: String)? = nil
        if let e = engine {
            for entry in entries {
                if let lk = entry.lineKey,
                   !e.stationLines(entry.name).contains(where: { $0.key == lk }) {
                    mismatch = (entry.name, lk)
                    break
                }
            }
        }
        return (entries, invalid, mismatch)
    }

    /// Resolve a typed token to the canonical station name:
    /// exact canonical, Traditional, display name (current
    /// language), English name, or pinyin.
    func resolveStation(_ token: String) -> String? {
        guard let e = engine else { return nil }
        if e.data.stationByName[token] != nil { return token }
        let low = token.lowercased()
        for st in e.data.stations {
            if transferToHant(st.n) == token
                || e.stName(st) == token
                || transferTitlePy(st.py) == token
                || (!st.en.isEmpty && st.en.lowercased() == low)
                || st.py.lowercased() == low
                || st.aliases.contains(where: {
                    $0.n == token || transferToHant($0.n) == token
                        || $0.en.lowercased() == low || $0.py.lowercased() == low
                }) {
                return st.n
            }
        }
        return nil
    }

    func parsedChain()
        -> (entries: [ParsedEntry], invalid: [String],
            lineMismatch: (station: String, lineKey: String)?) {
        parseTokens(Self.tokens(in: editorText))
    }

    /// The segment currently being typed (text after the
    /// last separator).
    var currentToken: String {
        if let idx = editorText.lastIndex(where: { Self.separators.contains($0) }) {
            return String(editorText[editorText.index(after: idx)...])
                .trimmingCharacters(in: .whitespaces)
        }
        return editorText.trimmingCharacters(in: .whitespaces)
    }

    /// Station part of the current segment (leading line
    /// identifier stripped), driving completion suggestions.
    var suggestionQuery: String {
        let tok = currentToken
        if resolveStation(tok) != nil { return tok }
        let chars = Array(tok)
        if chars.count > 1 {
            for i in 1..<chars.count {
                let prefix = String(chars[0..<i])
                if resolveLineKey(prefix) != nil {
                    return String(chars[i...])
                }
            }
        }
        if resolveLineKey(tok) != nil { return "" }
        return tok
    }

    /// Replace the segment being typed with line label +
    /// picked station and append the separator for the next
    /// one. A line identifier the user already typed is
    /// kept; otherwise the picked line (or the station's
    /// first line) supplies the prefix.
    func completeCurrentToken(with canonical: String, lineKey: String?) {
        let display = engine?.stNameStr(canonical) ?? canonical
        let tok = currentToken
        var prefix = ""
        let chars = Array(tok)
        if chars.count > 1 {
            for i in 1..<chars.count {
                let p = String(chars[0..<i])
                if resolveLineKey(p) != nil { prefix = p; break }
            }
        }
        if prefix.isEmpty, let lk = lineKey ?? engine?.stationLines(canonical).first?.key {
            prefix = lineShortLabel(lk)
        }
        let segment = prefix + display
        if let idx = editorText.lastIndex(where: { Self.separators.contains($0) }) {
            editorText = String(editorText[...idx]) + segment + "→"
        } else {
            editorText = segment + "→"
        }
        textDidChange()
    }

    /// The → chip: append a separator after the current segment.
    func appendSeparator() {
        let trimmed = editorText.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty,
              let last = trimmed.last, !Self.separators.contains(last) else { return }
        editorText = trimmed + "→"
        textDidChange()
    }

    /// Live bookkeeping while typing: clear the stale result
    /// and mark completed segments that do not parse (the
    /// trailing half-typed segment is not flagged).
    func textDidChange() {
        edited()
        var toks = Self.tokens(in: editorText)
        let trimmed = editorText.trimmingCharacters(in: .whitespaces)
        let endsWithSep = trimmed.last.map { Self.separators.contains($0) } ?? false
        if !endsWithSep, !toks.isEmpty { toks.removeLast() }
        let parsed = parseTokens(toks)
        var bad = parsed.invalid
        if let m = parsed.lineMismatch {
            bad.append(lineShortLabel(m.lineKey)
                       + (engine?.stNameStr(m.station) ?? m.station))
        }
        invalidTokens = bad
    }

    // MARK: Planning

    /// Validated station names parsed from the editor text,
    /// or nil with errorText set (unknown segments are named
    /// and also marked in invalidTokens; a station whose
    /// typed line does not serve it is named too). The
    /// text's line prefixes land in textFromPins /
    /// textToPins (leg index → line key): a via station's
    /// number pins the departure line of the leg starting
    /// there only — the leg ending there may arrive on
    /// another line and transfer at the via station
    /// (2026-12-26 user: 运河商务区→红庙→火器营 with
    /// 14红庙 must ride 22号线 direct to 红庙 and change
    /// to 14号线 there; pinning arrival to 14号线 too
    /// forced a detour via 管庄/大望路）. First station
    /// departure only, last station arrival only.
    private func validatedNames() -> [String]? {
        let parsed = parsedChain()
        invalidTokens = parsed.invalid
        if let m = parsed.lineMismatch, let e = engine {
            errorText = t("notes.errLineNotAtStation",
                          ["station": e.stNameStr(m.station),
                           "line": e.lineName(e.lineNameByKey(m.lineKey), m.lineKey)])
            return nil
        }
        if let bad = parsed.invalid.first {
            errorText = t("notes.errInvalidStation", ["name": bad])
            return nil
        }
        let names = parsed.entries.map { $0.name }
        guard names.count >= 2 else {
            errorText = t("notes.errIncomplete")
            return nil
        }
        for i in 1..<names.count where names[i] == names[i - 1] {
            errorText = t("notes.errSame")
            return nil
        }
        slots = names.map { Optional($0) }
        textFromPins = [:]
        textToPins = [:]
        textRingPins = [:]
        for (i, entry) in parsed.entries.enumerated() {
            guard let lk = entry.lineKey else { continue }
            // A via station's number is the line departed
            // on after transferring there; only the final
            // station's number pins the arrival line.
            if i == parsed.entries.count - 1 {
                textToPins[i - 1] = lk
            }
            if i < parsed.entries.count - 1 {
                textFromPins[i] = lk
            }
            if let ring = entry.ring {
                if i > 0 {
                    textRingPins[i - 1, default: [:]][lk] = ring
                }
                if i < parsed.entries.count - 1 {
                    textRingPins[i, default: [:]][lk] = ring
                }
            }
        }
        return names
    }

    /// Plan leg by leg in chain order (each leg departs when
    /// the previous arrives) and merge. Every leg takes the
    /// NEAREST route (fewest minutes, then fewest transfers,
    /// then shortest km) so the total is minimal; a leg with
    /// pinned lines (text arrival/departure numbers, or the
    /// leg-card picker like the Transfer page's locked line)
    /// takes the nearest route matching them — pins are
    /// never silently dropped: a leg with no route
    /// satisfying both pins fails instead of departing or
    /// arriving on another line. Only routes rideable at
    /// the leg's departure
    /// time count (routeOperableStrict — the Transfer page's
    /// operating-hours口径）; when none is running the plan
    /// fails with 不在运营时间 instead of showing times for
    /// trains that are not running.
    func searchTrip(syncToMap: Bool = false) {
        guard let e = engine, dataReady else { return }
        errorText = ""
        guard let names = validatedNames() else {
            result = nil
            if syncToMap { bridge?.notesClearRouteOnMap() }
            return
        }
        func nearer(_ a: RouteOption, _ b: RouteOption) -> Bool {
            if a.minutes != b.minutes { return a.minutes < b.minutes }
            if a.transfers != b.transfers { return a.transfers < b.transfers }
            return (a.km ?? .greatestFiniteMagnitude) < (b.km ?? .greatestFiniteMagnitude)
        }
        var legs: [RouteOption] = []
        // Start at the Transfer page's chosen departure
        // time (user 2026-12-09): with 07:07 出发 selected
        // there, Notes plans from 07:07 and the operating-
        // hours gate judges 07:07 — not the current clock
        // (23:08 read as 不在运营）. No selection = now.
        e.searchDate = bridge?.notesSearchDate
        var depart: String? = bridge?.notesDepartTime
        for i in 0..<(names.count - 1) {
            e.departTime = depart
            let fromPin = effectiveFromPin(leg: i)
            let toPin = effectiveToPin(leg: i)
            e.fromLineKey = fromPin
            e.toLineKey = toPin
            e.ringPin = textRingPins[i]
            var list = e.findRoutes(fromName: names[i], toName: names[i + 1])
            // Operating-hours gate (same strict口径 as the
            // Transfer page's pre-search gate): only routes
            // rideable at this leg's departure time may be
            // picked, so the plan never shows times for
            // trains that are not running.
            var picked: RouteOption?
            if fromPin != nil || toPin != nil {
                // findRoutes' candidate filter can drop every
                // pin-matching route (e.g. >2x the fastest
                // minutes); ask the engine directly so a
                // satisfiable pin pair never reads as no
                // route — and never fall back to another line.
                if !list.contains(where: { $0.pinMatch }),
                   var direct = e.findRoute(fromName: names[i],
                                            toName: names[i + 1],
                                            fromLine: fromPin,
                                            toLine: toPin,
                                            ringPin: textRingPins[i]) {
                    e.decorateRoute(&direct, fromName: names[i],
                                    toName: names[i + 1])
                    direct.pinMatch = true
                    list.append(direct)
                }
                picked = list.filter { $0.pinMatch && e.routeOperableStrict($0) }.min(by: nearer)
            } else {
                picked = list.filter { e.routeOperableStrict($0) }.min(by: nearer)
            }
            guard let leg = picked else {
                // Judge unknown vs known-not-running at
                // this leg's departure time, before the
                // engine condition is reset below (rank
                // reads departBase()): a route whose
                // timetable does not resolve is 时刻待确认，
                // not 不在运营时间 — daytime routes on
                // timetable-less segments used to fail
                // here with the operating-hours message
                // while the Transfer page showed them.
                let candidates = (fromPin != nil || toPin != nil)
                    ? list.filter { $0.pinMatch } : list
                let hasUnknown = candidates.contains {
                    e.routeServiceRank($0) == 2
                }
                let noneOperable = !candidates.isEmpty
                    && candidates.allSatisfy {
                        !e.routeOperableStrict($0)
                    }
                e.departTime = nil
                e.searchDate = nil
                e.fromLineKey = nil
                e.toLineKey = nil
                e.ringPin = nil
                // Routes exist but none is running at this
                // leg's departure time → 不在运营时间 (the
                // search page's message); no route at all
                // keeps the existing errors.
                if noneOperable {
                    errorText = hasUnknown ? e.unknownTimeText()
                                           : t("tr.op.noService")
                } else if let pin = toPin ?? fromPin {
                    errorText = t("notes.errPinNoRoute",
                                  ["line": e.lineName(e.lineNameByKey(pin), pin)])
                } else {
                    errorText = t("notes.errNoRoute",
                                  ["a": e.stNameStr(names[i]), "b": e.stNameStr(names[i + 1])])
                }
                result = nil
                if syncToMap { bridge?.notesClearRouteOnMap() }
                return
            }
            legs.append(leg)
            depart = leg.arrive
        }
        e.departTime = nil
        e.searchDate = nil
        e.fromLineKey = nil
        e.toLineKey = nil
        e.ringPin = nil
        let merged = Self.merge(legs, engine: e)
        result = NotePlanResult(legs: legs, merged: merged)
        // User flow (2026-12-04, revised same day): type the
        // chain, tap 搜索行程 — the segment result shows
        // here on the Notes page and NO tab jump happens;
        // the merged route is still synced to the line map /
        // real map trace (selected channel) so it is there
        // when the user switches over themselves.
        if syncToMap {
            bridge?.notesSyncRouteToMap(merged)
        }
    }

    private static func merge(_ legs: [RouteOption], engine: TransferEngine) -> RouteOption {
        var m = RouteOption()
        m.segments = legs.flatMap { $0.segments }
        m.minutes = legs.reduce(0) { $0 + $1.minutes }
        m.stops = legs.reduce(0) { $0 + $1.stops }
        var transfers = legs.reduce(0) { $0 + $1.transfers }
        for i in 1..<legs.count {
            // A via where the line changes counts as a transfer.
            if let a = legs[i - 1].segments.last, let b = legs[i].segments.first,
               a.line != b.line {
                transfers += 1
            }
        }
        m.transfers = transfers
        // 合计票价按起始站到终点站整程计价 (user 2026-12-06):
        // run the Transfer page's whole-route fare function over
        // the merged segments — ordinary km merge into one leg,
        // special-fare segments (airport flat fares, tram lines,
        // out-of-gate virtual splits) keep the engine's existing
        // rules. Summing per-leg fares overcharged (each leg
        // re-billed the base band).
        m.fare = engine.routeFare(m)
        if legs.allSatisfy({ $0.km != nil }) {
            m.km = legs.reduce(0.0) { $0 + ($1.km ?? 0) }
        }
        m.depart = legs.first?.depart ?? ""
        m.arrive = legs.last?.arrive ?? ""
        var stations: [String] = []
        for leg in legs {
            for s in leg.stations where stations.last != s {
                stations.append(s)
            }
        }
        m.stations = stations
        m.hasVirtual = legs.contains { $0.hasVirtual }
        return m
    }

    // MARK: Saved chains

    func saveCurrentChain() {
        errorText = ""
        guard let names = validatedNames() else { return }
        if chains.contains(where: { $0.city == city && $0.stations == names }) { return }
        chains.insert(NoteChain(city: city, stations: names), at: 0)
        persistChains()
    }

    func deleteChain(_ chain: NoteChain) {
        chains.removeAll { $0.id == chain.id }
        selectedIDs.remove(chain.id)
        persistChains()
    }

    func loadChain(_ chain: NoteChain) {
        slots = chain.stations.map { Optional($0) }
        editorText = chain.stations
            .map { engine?.stNameStr($0) ?? $0 }
            .joined(separator: "→")
        invalidTokens = []
        result = nil
        errorText = ""
        legPins = [:]
        editing = true
        searchTrip()
    }

    /// Pin/unpin a leg's boarding line (Transfer-page lock
    /// semantics) and re-plan the whole chain. Unpinning a
    /// leg whose text carries a line prefix stores the ""
    /// sentinel so the text pin stays overridden.
    func toggleLegPin(leg: Int, lineKey: String) {
        if effectiveFromPin(leg: leg) == lineKey {
            legPins[leg] = ""
        } else {
            legPins[leg] = lineKey
        }
        // Re-plan synced: the map trace follows the leg's
        // newly picked line (user 2026-12-06: after
        // jumping to the map from the 合计 card, changing
        // a leg's line updates the trace).
        searchTrip(syncToMap: true)
    }

    /// 合计 card tap (user 2026-12-06): show the whole
    /// planned route on the map pages. No result → no
    /// jump.
    func openResultOnMap() {
        guard let r = result else { return }
        bridge?.notesOpenRouteOnMap(r.merged)
    }
}

// Press-bounce feedback for the round glass buttons, matching the
// editor back button: scale 0.88 + opacity 0.72 while pressed,
// springy release (user 2026-12-04).
private struct PressBounceModifier: ViewModifier {
    @State private var pressed = false
    func body(content: Content) -> some View {
        content
            .scaleEffect(pressed ? 0.88 : 1.0)
            .opacity(pressed ? 0.72 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.62), value: pressed)
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in pressed = true }
                    .onEnded { _ in pressed = false }
            )
    }
}

// MARK: - Share sheet (save result as image)

// Payload for the result-page share button. Identifiable so
// SwiftUI's .sheet(item:) drives presentation from inside
// the Notes hierarchy itself — the old path rendered to a
// temp file and presented via a UIKit root-view-controller
// walk (CGoExport.presentShare), which could fail silently
// at several points (render nil, file write, key-window /
// presented-chain lookup) leaving the button looking dead
// (user 2026-12-05 「无法保存」).
private struct NotesSharePayload: Identifiable {
    let id = UUID()
    let items: [Any]
    let subject: String
}

/// Wraps the rendered result image as an activity item
/// source so the share-sheet header previews the image
/// itself — a bare UIImage item showed the generic grid
/// placeholder (user 2026-12-06 「图标显示错误」). The
/// item stays a UIImage for every activity type, so with
/// NSPhotoLibraryAddUsageDescription declared in
/// Info.plist the sheet offers 保存图像 (Save Image)
/// directly (it was missing before: no photo-library
/// add usage description, so the system hid the
/// activity).
private final class NotesImageItemSource: NSObject, UIActivityItemSource {
    private let image: UIImage
    private let title: String

    init(image: UIImage, title: String) {
        self.image = image
        self.title = title
        super.init()
    }

    func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any {
        image
    }

    func activityViewController(_ activityViewController: UIActivityViewController, itemForActivityType activityType: UIActivity.ActivityType?) -> Any? {
        image
    }

    func activityViewControllerLinkMetadata(_ activityViewController: UIActivityViewController) -> LPLinkMetadata? {
        let metadata = LPLinkMetadata()
        metadata.title = title
        metadata.imageProvider = NSItemProvider(object: image)
        return metadata
    }
}

/// System share sheet as SwiftUI content. Items are the
/// rendered UIImage itself (not a file URL) so the sheet
/// offers 保存图像 (Save Image) to Photos.
private struct NotesActivityView: UIViewControllerRepresentable {
    let items: [Any]
    let subject: String

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
        vc.setValue(subject, forKey: "subject")
        return vc
    }

    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {
        // iPad / Duo popover anchor (ignored when the sheet
        // presents as a sheet, e.g. iPhone portrait).
        if let pop = vc.popoverPresentationController, pop.sourceView == nil {
            pop.sourceView = vc.view
            pop.sourceRect = CGRect(x: vc.view.bounds.midX, y: vc.view.bounds.midY, width: 0, height: 0)
            pop.permittedArrowDirections = []
        }
    }
}

/// Left-edge swipe-back for the editor (user 2026-12-06:
/// 「这个页面无法右滑返回」). The editor is not pushed on
/// a navigation stack — it is internal state inside the
/// split view / single-column switch — so the system
/// interactive pop gesture has nothing to pop. Mirror the
/// SearchConditions pattern: a UIScreenEdgePan on the
/// window that fires the same action as the back button.
/// Installed only while the editor spans (nearly) the full
/// window width (iPhone portrait compact push, iPhone
/// landscape full-width); in the iPad two-column layout
/// the editor is a persistent column, so no recognizer.
private struct NotesEdgeSwipeBack: UIViewRepresentable {
    var onSwipeBack: () -> Void

    func makeUIView(context: Context) -> NotesEdgeSwipeHostView {
        let v = NotesEdgeSwipeHostView()
        v.onSwipeBack = onSwipeBack
        v.isUserInteractionEnabled = false
        return v
    }

    func updateUIView(_ uiView: NotesEdgeSwipeHostView, context: Context) {
        uiView.onSwipeBack = onSwipeBack
    }

    static func dismantleUIView(_ uiView: NotesEdgeSwipeHostView, coordinator: ()) {
        uiView.detach()
    }
}

private final class NotesEdgeSwipeHostView: UIView {
    var onSwipeBack: (() -> Void)?
    private var recognizer: UIScreenEdgePanGestureRecognizer?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { detach() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Attach only when the editor covers the window
        // width (pushed-page forms); detach in the iPad
        // two-column form where the editor is a column.
        guard let window else { return }
        if bounds.width >= window.bounds.width * 0.9 {
            attach(to: window)
        } else {
            detach()
        }
    }

    private func attach(to window: UIWindow) {
        guard recognizer == nil else { return }
        let r = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(handleEdgePan(_:)))
        r.edges = .left
        window.addGestureRecognizer(r)
        recognizer = r
    }

    func detach() {
        if let r = recognizer { r.view?.removeGestureRecognizer(r) }
        recognizer = nil
    }

    @objc private func handleEdgePan(_ r: UIScreenEdgePanGestureRecognizer) {
        if r.state == .began { onSwipeBack?() }
    }
}

// MARK: - Root view

struct NotesRootView: View {
    @EnvironmentObject var store: NotesStore
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var searchActive = false
    @State private var aiPageOpen = false
    @State private var backPressed = false
    @FocusState private var editorFocused: Bool
    @FocusState private var historySearchFocused: Bool
    /// Measured gallery column width (drives the tall-card minimum height).
    @State private var galleryColumnWidth: CGFloat = 172
    /// Gallery column count, adaptive to the measured width
    /// (2 in the sidebar / portrait, more in iPhone landscape).
    @State private var galleryColumnCount: Int = 2

    /// iPhone landscape (vertical size class is compact only
    /// there; iPad is always regular): the gallery goes
    /// full-width multi-column waterfall like Apple Notes
    /// (user 2026-12-05) instead of the split view.
    private var isPhoneLandscape: Bool {
        verticalSizeClass == .compact
    }
    /// Duo unfolded landscape (951x669, user
    /// 2026-12-19 button-placement spec): the editor's
    /// tool buttons （完成 ✓ / 保存为图片 / … 菜单） leave
    /// the in-content header row and stack vertically
    /// in the right 84pt reserve column, below the
    /// status stack and above the sidebar group
    /// (duoEditorToolStack). The double column itself
    /// stays iPad-style: sidebar tools （网格/列表菜单、
    /// 搜索/新建浮钮） stay in the left column, content
    /// keeps its 16pt in-page padding inside the
    /// hosting 84pt reserve. Folded / inner-portrait
    /// Duo, iPad and iPhone keep the header row as is.
    private var duoLandscapeReserve: Bool {
        DuoLayout.isDuoWindow
            && DuoLayout.windowSize.width >= 900
            && DuoLayout.windowSize.width
                > DuoLayout.windowSize.height
    }
    /// Sidebar leading padding: unfolded landscape
    /// sidebar sits flush with the window's left
    /// edge, so the city title （北京） / search bar /
    /// gallery cards take the spec's left 20pt there
    /// (run #21 full-landscape notes/memo 北京贴左缘
    /// at the old 16pt). Other postures keep 16pt.
    private var sidebarLeadingPadding: CGFloat {
        duoLandscapeReserve
            ? DuoLayout.contentLeadingDistance : 16
    }
    /// Result-page share sheet payload (保存为图片）; non-nil
    /// presents the system share sheet via .sheet(item:).
    @State private var sharePayload: NotesSharePayload?

    private var pageBackground: Color {
        colorScheme == .dark ? .black : .white
    }

    /// Multi-leg route page background (C49): the
    /// Settings page colour (systemGroupedBackground,
    /// SettingsHosting) instead of the history page's
    /// white. The 合计 / 第n段 cards already carry
    /// TransferSolidCard (secondarySystemGrouped-
    /// Background = white in light, dark grey in
    /// dark), so on the old white page they were
    /// white-on-white and the station/segment rows
    /// read as flat content with no card at all.
    /// On the grouped background the same solid
    /// single-layer cards sit visibly above the page
    /// (Settings two-level colours, same as the
    /// transfer route-detail page) — no added
    /// border/shadow/second layer, and the segment
    /// rows stay inside their leg card rather than
    /// nesting a card per row.
    private var routePageBackground: Color {
        Color(uiColor: .systemGroupedBackground)
    }

    /// Compact-width (iPhone portrait) column shown by the
    /// split view: false = history sidebar, true = editor
    /// detail. Mirrors store.editing in both directions (the
    /// split view's own back / swipe-back in compact width
    /// flips it back, which closes the editor). A Bool rather
    /// than NavigationSplitViewColumn so the iOS 16 fallback
    /// below still compiles (preferredCompactColumn is iOS 17+).
    @State private var showDetailInCompact = false

    var body: some View {
        Group {
            if isPhoneLandscape {
                // iPhone landscape: single full-width column —
                // the gallery spreads into a multi-column
                // waterfall, tapping a card swaps in the
                // editor full-screen (back button returns).
                legacyBody
            } else if #available(iOS 17.0, *) {
                splitViewBody
            } else {
                legacyBody
            }
        }
        // B30 tiled layout: notes already tile main +
        // secondary (split view), so they span the full
        // Duo / iPad width instead of the 65% column.
        .background(pageBackground)
        .sheet(item: $sharePayload) { payload in
            NotesActivityView(items: payload.items, subject: payload.subject)
        }
        .sheet(isPresented: $aiPageOpen) {
            NotesAIPage(editorText: $store.editorText,
                        cityName: store.cityName,
                        onParsed: { store.searchTrip(syncToMap: true) })
        }
    }

    // Two-column layout (user 2026-12-05, Apple Notes iPad
    // screenshot): left = saved-chain gallery/list, right =
    // editor + result. iPad is always double-column; iPhone
    // follows the system split-view behaviour (landscape
    // regular width shows both columns, portrait compact
    // pushes the editor over the history).
    @available(iOS 17.0, *)
    private var splitViewBody: some View {
        Group {
            if DuoLayout.isUnfoldedPortrait {
                // Run #20 右半灰遮罩 root cause: at
                // 669pt portrait width the system
                // split view overlays the 320pt
                // sidebar over a full-width detail
                // column and dims the exposed right
                // half with its scrim, .balanced +
                // .doubleColumn notwithstanding.
                // Tile with a plain HStack instead
                // (same tiling Transfer / Stations
                // use in this posture): sidebar at
                // its 320pt ideal, detail takes the
                // remaining ~348pt, no scrim.
                // Landscape / iPad / iPhone keep the
                // system split view below unchanged.
                HStack(spacing: 0) {
                    sidebarColumn
                        .frame(width: 320)
                    Divider()
                    detailColumn
                        .frame(maxWidth: .infinity)
                }
            } else {
                NavigationSplitView(
                    columnVisibility: .constant(.doubleColumn),
                    preferredCompactColumn: Binding(
                        get: { showDetailInCompact ? .detail : .sidebar },
                        set: { showDetailInCompact = ($0 == .detail) }
                    )
                ) {
                    sidebarColumn
                } detail: {
                    detailColumn
                }
                .navigationSplitViewStyle(.balanced)
            }
        }
        .onAppear {
            // Coming back from iPhone landscape (single
            // column) while the editor is open: show the
            // detail column, not the sidebar.
            showDetailInCompact = store.editing
        }
        .onChange(of: store.editing) { editing in
            showDetailInCompact = editing
        }
        .onChange(of: showDetailInCompact) { shown in
            if !shown, store.editing {
                store.closeEditor()
            }
        }
    }

    private var sidebarColumn: some View {
        ZStack(alignment: .bottom) {
            historyScreen
            if !searchActive {
                floatingButtons
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .background(pageBackground)
        .toolbar(.hidden, for: .navigationBar)
        .navigationSplitViewColumnWidth(min: 280, ideal: 320, max: 420)
    }

    private var detailColumn: some View {
        Group {
            if store.editing {
                editorScreen
            } else {
                detailPlaceholder
            }
        }
        .background(pageBackground)
        .toolbar(.hidden, for: .navigationBar)
    }

    private var detailPlaceholder: some View {
        VStack(spacing: 12) {
            Image(systemName: "note.text")
                .font(.system(size: 44))
                .foregroundColor(.secondary)
            Text(store.t("notes.pickChain"))
                .font(.headline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // iOS 16 fallback: the previous single-column switch
    // (preferredCompactColumn needs iOS 17).
    private var legacyBody: some View {
        ZStack(alignment: .bottom) {
            if store.editing {
                editorScreen
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .trailing).combined(with: .opacity)))
            } else {
                historyScreen
                    .transition(.asymmetric(
                        insertion: .move(edge: .leading).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)))
            }
            if !store.editing && !searchActive {
                floatingButtons
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .animation(.spring(response: 0.38, dampingFraction: 0.86), value: store.editing)
    }

    // MARK: Editor screen

    private var editorScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                editorHeader
                if store.dataReady, store.engine != nil {
                    documentEditor
                    invalidRow
                    if !store.errorText.isEmpty {
                        Text(store.errorText)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.red)
                    }
                    if let result = store.result, let e = store.engine {
                        resultSection(result, e,
                                      onTotalTap: { store.openResultOnMap() })
                    }
                } else {
                    HStack {
                        Spacer()
                        ProgressView()
                        Spacer()
                    }
                    .padding(.vertical, 40)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .safeAreaInset(edge: .bottom) {
            editorBottomBar
        }
        // Duo unfolded landscape: editor tool buttons
        // in the right reserve column (see
        // duoLandscapeReserve); the keyboard bottom bar
        // stays in the content area, clear of the
        // column, and rides above the keyboard via the
        // safeAreaInset above.
        .overlay(alignment: .topTrailing) {
            if duoLandscapeReserve {
                duoEditorToolStack
            }
        }
        // C49: grouped (Settings) page background under
        // the 合计 / leg cards, full-bleed through the
        // safe areas so no white strip frames the page;
        // the hosting shell paints the same colour
        // behind the Duo reserve column while editing
        // (NotesHostingController.applyPageBackground).
        .background(routePageBackground.ignoresSafeArea())
        // Edge swipe-back = the back button's action
        // (user 2026-12-06); see NotesEdgeSwipeBack.
        .background(
            NotesEdgeSwipeBack {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
                    store.closeEditor()
                }
            }
        )
        .onAppear {
            if store.editorText.isEmpty { editorFocused = true }
        }
    }

    // Apple Notes editor chrome (user screenshots
    // 2026-12-04): back circle + city name top-left.
    // Top-right while typing: yellow ✓ = finish (dismiss
    // keyboard + 搜索行程， same as the return key).
    // Otherwise: a glass capsule holding 保存为图片 (share
    // icon; renders the result cards to an image and opens
    // the system share sheet) and a … menu （搜索行程 / 保存）.
    private var editorHeader: some View {
        HStack(spacing: 10) {
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
                    store.closeEditor()
                }
            } label: {
                // Same size as the route-detail back button
                // (user 2026-12-05): 40pt glass circle with a
                // body-size chevron, like the struct button.
                Image(systemName: "chevron.left")
                    .font(.body.weight(.semibold))
                    .frame(width: 30, height: 30)
            }
            .modifier(NativeGlassCircleButtonStyle())
            .frame(width: 40, height: 40)
            .foregroundColor(.accentColor)
            .scaleEffect(backPressed ? 0.88 : 1.0)
            .opacity(backPressed ? 0.72 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.62), value: backPressed)
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in backPressed = true }
                    .onEnded { _ in backPressed = false }
            )
            .accessibilityLabel(store.t("more.back"))
            Text(store.cityName)
                .font(.title2.weight(.bold))
                .foregroundColor(.primary)
                // Narrow detail column (Duo unfolded
                // portrait / iPad split): the city
                // name truncates instead of pushing
                // the right-hand buttons together
                // or off the trailing edge.
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 8)
            // C35: AI button and the yellow finish ✓
            // (or the share/… capsule) form one
            // trailing group with a fixed 16pt gap
            // between the two circles, so their
            // frames — and hit areas — never touch
            // or overlap (user screenshot 2026-12-20:
            // the two circles sat ~10pt apart and
            // read as overlapping). Both buttons
            // keep fixed sizes and the group wins
            // layout priority over the city name, so
            // narrow widths shrink the title/spacer
            // first, never the gap. Duo landscape
            // keeps the ✓ in the right reserve
            // column (duoEditorToolStack overlay),
            // leaving the AI button alone here.
            HStack(alignment: .center, spacing: 16) {
                if !MetroAIProvider.chinaStorefrontDisabled {
                    NotesAIButton(active: false) {
                        aiPageOpen = true
                    }
                    .frame(width: 48, height: 48)
                    .fixedSize()
                }
                if !duoLandscapeReserve {
                    if editorFocused {
                        Button {
                            editorFocused = false
                            store.searchTrip(syncToMap: true)
                        } label: {
                            Image(systemName: "checkmark")
                                .font(.title2.weight(.bold))
                                .foregroundColor(.white)
                                .frame(width: 48, height: 48)
                                .background(Color.yellow, in: Circle())
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .frame(width: 48, height: 48)
                        .fixedSize()
                        .accessibilityLabel(store.t("native.finish"))
                    } else {
                        HStack(spacing: 2) {
                            Button {
                                shareResultAsImage()
                            } label: {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.title3.weight(.semibold))
                                    .frame(width: 48, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(store.t("notes.save"))
                            Menu {
                                Button {
                                    store.searchTrip(syncToMap: true)
                                } label: {
                                    Label(store.t("notes.searchTrip"), systemImage: "magnifyingglass")
                                }
                                Button {
                                    store.saveCurrentChain()
                                } label: {
                                    Label(store.t("notes.save"), systemImage: "square.and.arrow.down")
                                }
                            } label: {
                                Image(systemName: "ellipsis")
                                    .font(.title3.weight(.bold))
                                    .frame(width: 48, height: 44)
                            }
                        }
                        .padding(.horizontal, 6)
                        .modifier(NativeGlassCardBackground(cornerRadius: 24))
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: true, vertical: false)
                    }
                }
            }
            .layoutPriority(1)
        }
    }

    /// Duo unfolded-landscape editor tools (user
    /// 2026-12-19 spec): 44pt round buttons on the
    /// measured sidebar axis in the right reserve
    /// column (C74: sideToolEdgeInset, was fixed
    /// trailing 20), stacked below the
    /// status stack at the same top offset as the
    /// ride-home side stack, above the sidebar group.
    /// While typing the single yellow ✓ （完成） takes
    /// the top slot; otherwise 保存为图片 over the …
    /// menu （搜索行程 / 保存）, same actions as the
    /// in-content header capsule they replace here.
    private var duoEditorToolStack: some View {
        VStack(spacing: 12) {
            if editorFocused {
                Button {
                    editorFocused = false
                    store.searchTrip(syncToMap: true)
                } label: {
                    Image(systemName: "checkmark")
                        .font(.title2.weight(.bold))
                        .foregroundColor(.white)
                        .frame(width: DuoLayout.toolButtonSize,
                               height: DuoLayout.toolButtonSize)
                        .background(Color.yellow, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(store.t("native.finish"))
            } else {
                Button {
                    shareResultAsImage()
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.body.weight(.semibold))
                        .frame(width: 30, height: 30)
                }
                .modifier(NativeGlassCircleButtonStyle())
                .frame(width: DuoLayout.toolButtonSize,
                       height: DuoLayout.toolButtonSize)
                .foregroundColor(.primary)
                .accessibilityLabel(store.t("notes.save"))
                Menu {
                    Button {
                        store.searchTrip(syncToMap: true)
                    } label: {
                        Label(store.t("notes.searchTrip"), systemImage: "magnifyingglass")
                    }
                    Button {
                        store.saveCurrentChain()
                    } label: {
                        Label(store.t("notes.save"), systemImage: "square.and.arrow.down")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.body.weight(.bold))
                        .frame(width: 30, height: 30)
                }
                .modifier(NativeGlassCircleButtonStyle())
                .frame(width: DuoLayout.toolButtonSize,
                       height: DuoLayout.toolButtonSize)
                .foregroundColor(.primary)
            }
        }
        .padding(.top, DuoLayout.homeSideStackTop)
        // C74: measured sidebar axis, not fixed 20 —
        // same inset the transfer / search side stacks
        // use; ignoresSafeArea below means no reserve
        // is stacked under this padding.
        .padding(.trailing,
                 DuoLayout.sideToolEdgeInset(for: .trailing))
        .frame(maxWidth: .infinity, maxHeight: .infinity,
               alignment: .topTrailing)
        // The detail column stops at the reserve's
        // leading edge (hosting safe area); ignoring
        // the trailing safe area lets the stack sit
        // inside the 84pt column itself.
        .ignoresSafeArea(.container, edges: [.top, .trailing])
    }

    /// 保存为图片 (user 2026-12-05): render the result cards
    /// （合计 + 各段） to an image at their full intrinsic
    /// height and open the system share sheet (save to
    /// Photos / send). Appearance and text size follow the
    /// current on-screen environment. With no result yet
    /// there is nothing to render, so the button keeps its
    /// previous behaviour (save the chain; also in the …
    /// menu).
    ///
    /// Fix (user 2026-12-05 「无法保存」): the old path had
    /// five silent exits (probe render nil, render nil, PNG
    /// encode nil, temp-file write throw, and the UIKit
    /// key-window / presented-chain walk in
    /// CGoExport.presentShare) — any one firing left the tap
    /// with no visible response. Now: the result renders as
    /// one long image at its full content height
    /// (renderLongResultImage — measured offscreen, sliced +
    /// stitched when tall, scale dropped only if the bitmap
    /// would exceed the size limit), the store is injected
    /// into the render
    /// environment, the UIImage is shared directly (no temp
    /// file), and presentation is SwiftUI .sheet(item:)
    /// from this hierarchy. If rendering still fails, the
    /// chain text is shared instead so the button never
    /// looks dead.
    @MainActor
    private func shareResultAsImage() {
        guard let result = store.result, let e = store.engine else {
            store.saveCurrentChain()
            return
        }
        let exportView = VStack(alignment: .leading, spacing: 14) {
            resultSection(result, e)
        }
        .padding(16)
        .frame(width: 390)
        // C49: same grouped background as the on-screen
        // route page, so the exported 合计 / leg cards
        // keep their card faces in the saved image too
        // (white cards on the old white export vanished).
        .background(routePageBackground)
        .environmentObject(store)
        .environment(\.colorScheme, colorScheme)
        .environment(\.dynamicTypeSize, dynamicTypeSize)
        let from = result.merged.segments.first?.from ?? ""
        let to = result.merged.segments.last?.to ?? ""
        let rawName = (from.isEmpty || to.isEmpty) ? "MetroRoute" : "\(from)-\(to)"
        let safeName = rawName
            .components(separatedBy: CharacterSet(charactersIn: "/\\:"))
            .joined(separator: "-")
        let image = renderLongResultImage(exportView, width: 390)
        if let image {
            sharePayload = NotesSharePayload(items: [NotesImageItemSource(image: image, title: safeName)], subject: safeName + ".png")
        } else {
            sharePayload = NotesSharePayload(items: [store.editorText], subject: safeName)
        }
    }

    /// Render the export view as ONE long image at its full
    /// content height （合计 + all leg cards, never clipped to
    /// the visible screenful — user 2026-12-06 「能截长图」).
    ///
    /// The old single-pass ImageRenderer render of a multi-leg
    /// result (several screens tall) came back nil on device,
    /// so the share silently fell back to plain text (no
    /// 保存图像， no preview). Now the full height is measured
    /// offscreen with a hosting controller first; short
    /// results render in one pass at the measured height,
    /// tall ones render in horizontal slices (each well
    /// inside bitmap limits) and are stitched into a single
    /// tall image. The scale still drops when the bitmap
    /// would pass the pixel caps below, so the whole
    /// result always fits in one image.
    ///
    /// Sharpness (user 2026-12-06 「保存图片怎么这么糊」):
    /// the render scale used to cap at 2 (780px wide on the
    /// 390pt export width) and dropped further on tall
    /// results, so text looked soft on 3x screens. The
    /// desired scale is now 3 (1170px wide); the caps only
    /// pull it down for very tall chains: pixel height
    /// ≤ 16000px and total pixels ≤ 16MP (≈64MB RGBA for
    /// the stitched canvas, slices of similar total size
    /// held alongside — kept well inside foreground memory
    /// limits so rendering can't fail from memory pressure).
    @MainActor
    private func renderLongResultImage(_ exportView: some View, width: CGFloat) -> UIImage? {
        let host = UIHostingController(rootView: exportView)
        let fitting = host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
        let totalHeight = ceil(fitting.height)
        guard totalHeight > 0, totalHeight.isFinite else {
            // Measurement failed: old single-pass behaviour,
            // sharpest first (3, then 2 as the safe retry).
            let r = ImageRenderer(content: exportView)
            r.proposedSize = ProposedViewSize(width: width, height: nil)
            r.scale = 3
            if let img = r.uiImage { return img }
            let r1 = ImageRenderer(content: exportView)
            r1.proposedSize = ProposedViewSize(width: width, height: nil)
            r1.scale = 2
            return r1.uiImage
        }
        // Desired scale 3, pulled down only by the pixel caps
        // (height ≤ 16000px, total ≤ 16MP — see doc comment),
        // floor 0.25 so an extreme chain still renders.
        let byHeight = 16000.0 / totalHeight
        let byPixels = (16_000_000.0 / (width * totalHeight)).squareRoot()
        let renderScale = max(min(3.0, byHeight, byPixels), 0.25)
        // Short result: single pass at the measured height.
        if totalHeight <= 1200 {
            let r = ImageRenderer(content: exportView)
            r.proposedSize = ProposedViewSize(width: width, height: totalHeight)
            r.scale = renderScale
            if let img = r.uiImage { return img }
        }
        // Tall result (or single pass failed): slice + stitch.
        let sliceHeight: CGFloat = 1000
        var slices: [(y: CGFloat, image: UIImage)] = []
        var y: CGFloat = 0
        while y < totalHeight {
            let h = min(sliceHeight, totalHeight - y)
            let sliceView = exportView
                .frame(width: width, height: totalHeight, alignment: .top)
                .offset(y: -y)
                .frame(width: width, height: h, alignment: .top)
                .clipped()
            let r = ImageRenderer(content: sliceView)
            r.proposedSize = ProposedViewSize(width: width, height: h)
            r.scale = renderScale
            guard let img = r.uiImage else { return nil }
            slices.append((y, img))
            y += h
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = renderScale
        format.opaque = true
        let canvas = UIGraphicsImageRenderer(
            size: CGSize(width: width, height: totalHeight), format: format)
        return canvas.image { _ in
            for s in slices {
                s.image.draw(at: CGPoint(x: 0, y: s.y))
            }
        }
    }

    // MARK: History screen (gallery / list)

    private var historyScreen: some View {
        VStack(spacing: 0) {
            if searchActive {
                historySearchBar
                    .transition(.opacity.combined(with: .move(edge: .top)))
            } else {
                historyHeader
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
            if store.filteredChains.isEmpty {
                emptyHistoryText
                Spacer()
            } else if store.historyMode == .gallery {
                galleryView
            } else {
                historyList
            }
        }
        .background(Color(uiColor: .systemGroupedBackground))
    }

    // City name top-left (user spec). Top-right circular button opens a
    // menu (Apple Notes style): 网格/列表 with checkmark + 选择
    // (multi-select batch delete). In select mode the header shows the
    // selection count and a 完成 button instead.
    private var historyHeader: some View {
        HStack(spacing: 10) {
            if store.selecting {
                Text(store.t("notes.selectedCount", ["n": String(store.selectedIDs.count)]))
                    .font(.headline)
                    .foregroundColor(.primary)
                Spacer()
                Button(store.t("native.finish")) {
                    store.exitSelectMode()
                }
                .modifier(NativeGlassCapsuleButtonStyle())
                .foregroundColor(.accentColor)
            } else {
                Text(store.cityName)
                    .font(.title2.weight(.bold))
                    .foregroundColor(.primary)
                Spacer()
                Menu {
                    Picker("", selection: $store.historyMode) {
                        Label(store.t("notes.grid"), systemImage: "square.grid.2x2")
                            .tag(NotesHistoryMode.gallery)
                        Label(store.t("notes.list"), systemImage: "list.bullet")
                            .tag(NotesHistoryMode.list)
                    }
                    Divider()
                    Button {
                        store.enterSelectMode()
                    } label: {
                        Label(store.t("notes.select"), systemImage: "checkmark.circle")
                    }
                } label: {
                    Image(systemName: "line.3.horizontal.decrease")
                        .font(.title3.weight(.semibold))
                        .frame(width: 32, height: 32)
                }
                .modifier(NativeGlassCircleButtonStyle())
                .controlSize(.large)
                .foregroundColor(.primary)
            }
        }
        .padding(.leading, sidebarLeadingPadding)
        .padding(.trailing, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    // Apple Notes-style search (user 2026-12-05 「把弹出方式
    // 改成第二张图那样的」): tapping the floating search
    // button replaces the header with a top search capsule
    // and pops the keyboard; typing filters the gallery live
    // by station-chain text (store.filteredChains); the ✕
    // circle at top-right closes back to the plain gallery.
    private var historySearchBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField(store.t("notes.searchPh"), text: $store.historyQuery)
                    .focused($historySearchFocused)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .submitLabel(.search)
                    .onSubmit { historySearchFocused = false }
                if !store.historyQuery.isEmpty {
                    Button {
                        store.historyQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 44)
            .modifier(NativeGlassSearchFieldBackground())
            Button {
                closeHistorySearch()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .frame(width: 30, height: 30)
            }
            .modifier(NativeGlassCircleButtonStyle())
            .frame(width: 44, height: 44)
            .foregroundColor(.primary)
            .accessibilityLabel(store.t("native.cancel"))
        }
        .padding(.leading, sidebarLeadingPadding)
        .padding(.trailing, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .onAppear {
            DispatchQueue.main.async { historySearchFocused = true }
        }
    }

    private func closeHistorySearch() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
            searchActive = false
            store.historyQuery = ""
            historySearchFocused = false
        }
    }

    private var emptyHistoryText: some View {
        Text(store.cityChains.isEmpty ? store.t("notes.emptySaved") : store.t("notes.noMatch"))
            .font(.subheadline)
            .foregroundColor(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.top, 40)
    }

    // Floating buttons (Apple Notes style): search bottom-left,
    // compose bottom-right. In select mode they collapse into a single
    // centered 删除 (N) capsule.
    private var floatingButtons: some View {
        Group {
            if store.selecting {
                HStack {
                    Spacer()
                    Button(role: .destructive) {
                        store.deleteSelected()
                    } label: {
                        Text("\(store.t("notes.delete")) (\(store.selectedIDs.count))")
                            .font(.headline)
                            .foregroundColor(.red)
                            .padding(.horizontal, 22)
                            .frame(height: 48)
                    }
                    .modifier(NativeGlassCapsuleButtonStyle())
                    .disabled(store.selectedIDs.isEmpty)
                    Spacer()
                }
            } else {
                HStack {
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
                            searchActive = true
                        }
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .font(.title2.weight(.semibold))
                            .frame(width: 34, height: 34)
                    }
                    .modifier(NativeGlassCircleButtonStyle())
                    .controlSize(.large)
                    .foregroundColor(.primary)
                    .modifier(PressBounceModifier())
                    Spacer()
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
                            store.newChain()
                        }
                    } label: {
                        Image(systemName: "square.and.pencil")
                            .font(.title2.weight(.semibold))
                            .frame(width: 34, height: 34)
                    }
                    .modifier(NativeGlassCircleButtonStyle())
                    .controlSize(.large)
                    .foregroundColor(.primary)
                    .modifier(PressBounceModifier())
                    .accessibilityLabel(store.t("notes.new"))
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
    }

    private func selectionCircle(_ selected: Bool) -> some View {
        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
            .font(.title3)
            .foregroundColor(selected ? .accentColor : .secondary)
    }

    // MARK: Gallery (waterfall cards; 2 columns in the
    // sidebar / portrait, adaptive multi-column in
    // iPhone landscape)

    private var galleryView: some View {
        ScrollView {
            HStack(alignment: .top, spacing: 14) {
                ForEach(Array(waterfallColumns.enumerated()), id: \.offset) { _, column in
                    LazyVStack(spacing: 14) {
                        ForEach(column) { chain in
                            galleryCard(chain)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.leading, sidebarLeadingPadding)
            .padding(.trailing, 16)
            .padding(.top, 4)
            .padding(.bottom, 96)
            .background(
                GeometryReader { geo in
                    Color.clear
                        .onAppear { updateGalleryColumnWidth(geo.size.width) }
                        .onChange(of: geo.size.width) { updateGalleryColumnWidth($0) }
                }
            )
        }
    }

    /// Gallery column count + width from the measured row
    /// width (16pt side padding + 14pt column spacing).
    /// Target column ≈180pt: the sidebar / portrait stays
    /// at 2 columns, iPhone landscape full width gets 3–4.
    private func updateGalleryColumnWidth(_ totalWidth: CGFloat) {
        // Duo rule 05: grids default to an even column
        // count so a half-open hinge splits between
        // columns instead of through one (2 / 4 / 6).
        let raw = min(6, max(2, Int((totalWidth - 32 + 14) / 194)))
        let count = raw % 2 == 0 ? raw : raw - 1
        let w = (totalWidth - 32 - 14 * CGFloat(count - 1)) / CGFloat(count)
        if w > 80 {
            if count != galleryColumnCount {
                galleryColumnCount = count
            }
            if abs(w - galleryColumnWidth) > 0.5 {
                galleryColumnWidth = w
            }
        }
    }

    private var waterfallColumns: [[NoteChain]] {
        var cols: [[NoteChain]] = Array(repeating: [], count: galleryColumnCount)
        var heights: [CGFloat] = Array(repeating: 0, count: galleryColumnCount)
        for chain in store.filteredChains {
            let h = estimatedCardHeight(chain)
            let idx = heights.indices.min(by: { heights[$0] < heights[$1] }) ?? 0
            cols[idx].append(chain)
            heights[idx] += h
        }
        return cols
    }

    /// Card minimum height: the two-column gallery keeps
    /// the tall vertical cards (column width × 1.35); the
    /// multi-column landscape waterfall lets cards size to
    /// their content with only a small floor, like Apple
    /// Notes in landscape (user 2026-12-05).
    private var cardMinHeight: CGFloat {
        galleryColumnCount > 2 ? 120 : galleryColumnWidth * 1.52
    }

    // Apple Notes masonry with tall vertical cards: every card is at least
    // column width × 1.35 high (content top-aligned, empty space below like
    // Apple Notes), and longer previews grow the card past that minimum, so
    // the columns still stagger instead of aligning in rows.
    // This estimate only balances the columns; the card sizes itself.
    private func estimatedCardHeight(_ chain: NoteChain) -> CGFloat {
        let titleLines = min(2, max(1, (cardTitle(chain).count + 4) / 5))
        let previewLines = min(8, max(1, (chainText(chain).count + 7) / 8))
        let content = 40 + 22 + 8 + CGFloat(titleLines) * 34 + 8
            + CGFloat(previewLines) * 23
        return max(cardMinHeight, content) + 14
    }

    @ViewBuilder
    private func galleryCard(_ chain: NoteChain) -> some View {
        let card = Button {
            if store.selecting {
                store.toggleSelect(chain)
            } else {
                store.loadChain(chain)
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                Text(dateText(chain.createdAt))
                    .font(.body.weight(.semibold))
                    .foregroundColor(.secondary)
                Text(cardTitle(chain))
                    .font(.title.weight(.bold))
                    .foregroundColor(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text(chainText(chain))
                    .font(.body)
                    .foregroundColor(.secondary)
                    .lineLimit(8)
                    .multilineTextAlignment(.leading)
            }
            .padding(20)
            .frame(maxWidth: .infinity, minHeight: cardMinHeight, alignment: .topLeading)
            .modifier(NotesTallCardGlass(cornerRadius: 36))
            .contentShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
            .overlay(alignment: .topTrailing) {
                if store.selecting {
                    selectionCircle(store.selectedIDs.contains(chain.id))
                        .padding(10)
                }
            }
        }
        .buttonStyle(.plain)
        if store.selecting {
            card
        } else {
            card.contextMenu {
                Button(role: .destructive) {
                    store.deleteChain(chain)
                } label: {
                    Label(store.t("notes.delete"), systemImage: "trash")
                }
            }
        }
    }

    // MARK: List (time-grouped rows)

    private var historyList: some View {
        List {
            ForEach(store.groupedChains, id: \.0) { group in
                Section(header: Text(store.t(group.0))) {
                    ForEach(Array(group.1.enumerated()),
                            id: \.element.id) { idx, chain in
                        historyRow(chain, staggered: idx % 2 == 1)
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets(
                                top: 6, leading: 16,
                                bottom: 6, trailing: 16))
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        // Align list rows with the city title's
        // left 20pt in unfolded landscape (see
        // sidebarLeadingPadding); 0 elsewhere.
        .padding(.leading, sidebarLeadingPadding - 16)
    }

    @ViewBuilder
    private func historyRow(_ chain: NoteChain, staggered: Bool = false) -> some View {
        let row = Button {
            if store.selecting {
                store.toggleSelect(chain)
            } else {
                store.loadChain(chain)
            }
        } label: {
            HStack(spacing: 10) {
                if store.selecting {
                    selectionCircle(store.selectedIDs.contains(chain.id))
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(cardTitle(chain))
                        .font(.body.weight(.semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    Text(chainText(chain))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                    Text(dateText(chain.createdAt))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .modifier(NativeGlassCardBackground(cornerRadius: 24, liquidGlass: true))
            .padding(.leading, staggered ? 36 : 0)
            .padding(.trailing, staggered ? 0 : 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        if store.selecting {
            row
        } else {
            row
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) {
                        store.deleteChain(chain)
                    } label: {
                        Label(store.t("notes.delete"), systemImage: "trash")
                    }
                }
                .contextMenu {
                    Button(role: .destructive) {
                        store.deleteChain(chain)
                    } label: {
                        Label(store.t("notes.delete"), systemImage: "trash")
                    }
                }
        }
    }

    private func cardTitle(_ chain: NoteChain) -> String {
        guard let first = chain.stations.first, let last = chain.stations.last else { return "" }
        let a = store.engine?.stNameStr(first) ?? first
        let b = store.engine?.stNameStr(last) ?? last
        return "\(a) → \(b)"
    }

    private func dateText(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy/M/d"
        return f.string(from: date)
    }

    // MARK: Chain editor (document-style, Apple Notes look)
    //
    // A clean page: station names typed one after another,
    // separated by → (newline / 、/ ， also accepted). While
    // typing, completion chips (name + line badges, same
    // semantics as the Transfer suggestions) offer stations;
    // tapping one inserts it and appends the separator.
    // Completed tokens that are not stations of this city
    // are marked in red under the editor.

    private var documentEditor: some View {
        ZStack(alignment: .topLeading) {
            // No placeholder text when empty (user
            // 2026-12-04): the editor area stays blank.
            TextEditor(text: $store.editorText)
                .font(.body)
                .frame(minHeight: 170)
                .scrollContentBackground(.hidden)
                .focused($editorFocused)
                .submitLabel(.search)
                .onChange(of: store.editorText) { newValue in
                    // A typed "-" (or its fullwidth / em-dash
                    // variants) becomes "→" on the spot (user
                    // 2026-12-05). Same character count, so
                    // the cursor stays put; the parser still
                    // accepts "-" for old saved text. Setting
                    // the text re-runs this handler with the
                    // converted value, which then falls
                    // through to the checks below.
                    let converted = newValue
                        .replacingOccurrences(of: "-", with: "→")
                        .replacingOccurrences(of: "－", with: "→")
                        .replacingOccurrences(of: "—", with: "→")
                    if converted != newValue {
                        store.editorText = converted
                        return
                    }
                    // Return key = 搜索行程 (same as the ✓
                    // button): a trailing newline from the keyboard runs
                    // the search instead of adding a separator.
                    // The newline stays in the text (parsing
                    // treats it as a separator and drops the
                    // empty tail segment).
                    if newValue.hasSuffix("\n") || newValue.hasSuffix("\r") {
                        editorFocused = false
                        store.searchTrip(syncToMap: true)
                    } else {
                        store.textDidChange()
                    }
                }
        }
    }

    // Completion chips (name + line badges, same semantics
    // as the Transfer suggestions): name tap inserts with
    // the station's first line as prefix; tapping a badge
    // inserts with that line. Shown in the editor bottom
    // bar (and above the keyboard while typing).
    @ViewBuilder
    private func suggestionChips(_ e: TransferEngine) -> some View {
        let list = store.suggestionQuery.isEmpty
            ? [] : e.suggestList(query: store.suggestionQuery)
        HStack(spacing: 8) {
            ForEach(list, id: \.st.n) { sug in
                HStack(spacing: 5) {
                    Button {
                        store.completeCurrentToken(with: sug.st.n, lineKey: nil)
                    } label: {
                        HStack(spacing: 5) {
                            Text(e.stName(sug.st))
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                    ForEach(sug.lines, id: \.key) { ln in
                        Button {
                            store.completeCurrentToken(with: sug.st.n, lineKey: ln.key)
                        } label: {
                            LineBadgeView(parts: e.badgeParts(ln),
                                          colorHex: ln.color, textHex: ln.text)
                        }
                        .buttonStyle(.plain)
                        .modifier(LineBadgeButtonShape())
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .modifier(NativeGlassCapsuleButtonStyle())
                .foregroundColor(.primary)
                .modifier(PressBounceModifier())
                .transition(.scale(scale: 0.8).combined(with: .opacity))
            }
        }
        .padding(.vertical, 2)
        // Chips glide in/out as the suggestion list changes
        // while typing instead of jump-cutting.
        .animation(.spring(response: 0.32, dampingFraction: 0.82),
                   value: list.map { $0.st.n })
    }

    // Editor bottom bar (Apple Notes style, user
    // screenshots 2026-12-04): glass toolbar capsule with
    // the → separator button and the completion chips.
    // While the keyboard is up the bar rides above it
    // (safeAreaInset) at full width and gains a 搜索行程
    // button; otherwise a compose circle sits bottom-right
    // (fresh chain), like the history screen. Once route
    // results are shown the compose circle is gone — the
    // result screen carries no bottom-right button (user
    // screenshot 2026-12-05).
    @ViewBuilder
    private var editorBottomBar: some View {
        // On the result screen (results shown, keyboard
        // down) the bar is gone entirely — the capsule
        // would hold just the → separator button, which
        // the user asked to hide on this screen only
        // (2026-12-06). It comes back as soon as the
        // editor is focused again.
        // @ViewBuilder so the if-without-else is legal —
        // without it the false path returns nothing and
        // `some View` fails type-checking (build #271).
        if editorFocused || store.result == nil {
        HStack(alignment: .center, spacing: 10) {
            // One capsule identity in both states so its width
            // change (full width while typing) animates instead
            // of crossfading between two branch instances.
            toolbarCapsule
                .frame(maxWidth: editorFocused ? .infinity : nil)
            if !editorFocused, store.result == nil {
                Spacer(minLength: 0)
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
                        store.newChain()
                    }
                } label: {
                    Image(systemName: "square.and.pencil")
                        .font(.title2.weight(.semibold))
                        .frame(width: 34, height: 34)
                }
                .modifier(NativeGlassCircleButtonStyle())
                .controlSize(.large)
                .foregroundColor(.primary)
                .modifier(PressBounceModifier())
                .accessibilityLabel(store.t("notes.new"))
                .transition(.asymmetric(
                    insertion: .move(edge: .bottom).combined(with: .opacity),
                    removal: .move(edge: .bottom).combined(with: .opacity)))
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
        // Editing ↔ results: the compose circle slides/fades in
        // and the capsule resizes with a spring instead of the
        // bar jump-cutting (user 2026-12-04). The circle also
        // slides out when results land (user 2026-12-05).
        .animation(.spring(response: 0.38, dampingFraction: 0.86), value: editorFocused)
        .animation(.spring(response: 0.38, dampingFraction: 0.86), value: store.result != nil)
        .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    private var toolbarCapsule: some View {
        HStack(spacing: 8) {
            Button {
                store.appendSeparator()
            } label: {
                Text("→")
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 30, height: 30)
            }
            .buttonStyle(.plain)
            .foregroundColor(.primary)
            // Completion chips only while typing (keyboard
            // up). In the non-editing state (keyboard down,
            // results shown) the capsule keeps just the →
            // button — chips floating over the result cards
            // were a bug (user screenshot 2026-12-04).
            if editorFocused, let e = store.engine, !store.editorText.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    suggestionChips(e)
                }
                .frame(maxWidth: .infinity)
                .transition(.asymmetric(
                    insertion: .move(edge: .bottom).combined(with: .opacity),
                    removal: .move(edge: .bottom).combined(with: .opacity)))
            }
            if editorFocused {
                Spacer(minLength: 8)
                Button {
                    editorFocused = false
                    store.searchTrip(syncToMap: true)
                } label: {
                    Text(store.t("notes.searchTrip"))
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                }
                .buttonStyle(.plain)
                .foregroundColor(.accentColor)
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .modifier(NativeGlassCardBackground(cornerRadius: 24))
        // Capsule layout (chips / search button appearing) springs
        // with the keyboard instead of snapping.
        .animation(.spring(response: 0.38, dampingFraction: 0.86), value: editorFocused)
        .animation(.spring(response: 0.38, dampingFraction: 0.86), value: store.editorText.isEmpty)
    }

    @ViewBuilder
    private var invalidRow: some View {
        if !store.invalidTokens.isEmpty {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.subheadline)
                    .foregroundColor(.red)
                Text(store.invalidTokens.joined(separator: "、"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.red)
            }
        }
    }

    // MARK: Result

    private func metaText(_ r: RouteOption, _ e: TransferEngine) -> String {
        var s = ""
        if let f = r.fare { s += e.fareRangeText(f) + " · " }
        s += store.t("tr.transfers", ["n": String(r.transfers)])
        s += " · " + store.t("tr.stops", ["n": String(r.stops)])
        if let km = r.km { s += " · " + store.t("tr.km", ["n": TransferEngine.kmText(km)]) }
        return s
    }

    /// onTotalTap: tap on the 合计 card → map pages with
    /// the whole route traced (user 2026-12-06). Nil in
    /// the offscreen image export, where the card is
    /// render-only.
    @ViewBuilder
    private func resultSection(_ result: NotePlanResult, _ e: TransferEngine,
                               onTotalTap: (() -> Void)? = nil) -> some View {
        let m = result.merged
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(store.t("notes.total"))
                    .font(.headline)
                Spacer()
                Text("\(m.depart) → \(m.arrive)")
                    .font(.headline)
                Text(store.t("tr.minutes", ["n": String(m.minutes)]))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            Text(metaText(m, e))
                .font(.subheadline)
                .foregroundColor(.secondary)
            chainRow(m, e)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(TransferSolidCard())
        .contentShape(Rectangle())
        .onTapGesture { onTotalTap?() }

        ForEach(Array(result.legs.enumerated()), id: \.offset) { i, leg in
            legCard(index: i, leg: leg,
                    prevLeg: i > 0 ? result.legs[i - 1] : nil, e: e)
        }
    }

    private func legCard(index i: Int, leg: RouteOption, prevLeg: RouteOption?,
                         e: TransferEngine) -> some View {
        let startName = leg.segments.first?.from ?? ""
        let startLines = e.stationLines(startName)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(store.t("notes.leg", ["n": String(i + 1)]))
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.secondary)
                Text("\(e.stNameStr(leg.segments.first?.from ?? "")) → \(e.stNameStr(leg.segments.last?.to ?? ""))")
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer()
            }
            Text("\(leg.depart) → \(leg.arrive) · \(metaText(leg, e))")
                .font(.subheadline)
                .foregroundColor(.secondary)
            // Boarding-line picker (Transfer-page lock): tap a
            // badge to pin this leg's first line, tap again to
            // unpin; the chain re-plans immediately.
            if startLines.count > 1 {
                HStack(spacing: 6) {
                    Text(store.t("notes.pickLine"))
                        .font(.caption)
                        .foregroundColor(.secondary)
                    MapBadgeFlowLayout(spacing: 6) {
                        ForEach(startLines, id: \.key) { ln in
                            Button {
                                store.toggleLegPin(leg: i, lineKey: ln.key)
                            } label: {
                                LineBadgeView(parts: e.badgeParts(ln), colorHex: ln.color,
                                              textHex: ln.text, locked: store.effectiveFromPin(leg: i) == ln.key)
                            }
                            .buttonStyle(.plain)
                            .modifier(LineBadgeButtonShape())
                        }
                    }
                }
            }
            chainRow(leg, e)
            // A via where the line changes is a transfer
            // station: mark it at the top of this leg.
            if let prev = prevLeg, let first = leg.segments.first, !first.virtual,
               let prevLast = prev.segments.last, prevLast.line != first.line {
                transferMarker(first, e)
            }
            ForEach(Array(leg.segments.enumerated()), id: \.offset) { si, seg in
                if si > 0, !seg.virtual {
                    transferMarker(seg, e)
                }
                segmentRow(seg, e)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(TransferSolidCard())
    }

    /// Explicit transfer-station marker: station name +
    /// 换乘{next line} + the next line's badge.
    private func transferMarker(_ seg: RouteSegment, _ e: TransferEngine) -> some View {
        HStack(spacing: 6) {
            // Small grey rounded tile like the route-detail
            // fare-note icon (user 2026-12-06 「类似于这种的小灰块」):
            // same 18pt slot and same grey (#8E8D92, sampled from
            // the FareIcon artwork) as FareNoteIcon, with the
            // white circular-arrows glyph (extracted from the
            // user-supplied transfer artwork; web/transfer-glyph.b64)
            // inside — readable on the grey in both modes.
            ZStack {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Color(red: 142 / 255, green: 141 / 255, blue: 146 / 255))
                    .frame(width: 18, height: 18)
                if let img = UIImage(named: "TransferGlyph") {
                    Image(uiImage: img)
                        .resizable().scaledToFit()
                        .frame(width: 12, height: 12)
                } else {
                    Image(systemName: "arrow.triangle.swap")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.white)
                }
            }
            Text(e.stNameStr(seg.from))
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.primary)
            Text(store.t("ld.transferTo",
                         ["name": e.lineName(e.lineNameByKey(seg.line), seg.line)]))
                .font(.subheadline)
                .foregroundColor(.secondary)
            LineBadgeView(parts: e.segBadgeParts(seg),
                          colorHex: seg.color, textHex: seg.text)
        }
    }

    /// Badge chain in the route-detail style (badges joined by
    /// ▸ + transfer station names), without the transfer
    /// page's interactive tags.
    private func chainRow(_ r: RouteOption, _ e: TransferEngine) -> some View {
        MapBadgeFlowLayout(spacing: 5) {
            ForEach(Array(r.segments.enumerated()), id: \.offset) { si, seg in
                if seg.virtual {
                    HStack(spacing: 3) {
                        Image(systemName: "figure.walk")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(store.t("tr.virtualTag"))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                } else {
                    LineBadgeView(parts: e.segBadgeParts(seg),
                                  colorHex: seg.color, textHex: seg.text, large: true)
                }
                if si < r.segments.count - 1 {
                    HStack(spacing: 3) {
                        Text("▸")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(e.stNameStr(seg.to))
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                    }
                }
            }
        }
    }

    private func segmentRow(_ seg: RouteSegment, _ e: TransferEngine) -> some View {
        HStack(spacing: 8) {
            if seg.virtual {
                Image(systemName: "figure.walk")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text("\(e.stNameStr(seg.from)) → \(e.stNameStr(seg.to))")
                    .font(.subheadline)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer()
                Text(store.t("tr.virtualTag"))
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else {
                LineBadgeView(parts: e.segBadgeParts(seg),
                              colorHex: seg.color, textHex: seg.text)
                Text("\(e.stNameStr(seg.from)) → \(e.stNameStr(seg.to))")
                    .font(.subheadline)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer()
                Text(store.t("tr.stops", ["n": String(seg.stops)]))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    private func chainText(_ chain: NoteChain) -> String {
        chain.stations.map { store.engine?.stNameStr($0) ?? $0 }.joined(separator: " → ")
    }
}
