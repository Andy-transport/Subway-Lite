import UIKit
import SwiftUI
import Combine

// MARK: - Native Timetable page (时刻表 tab -> SwiftUI, SDK 27.2)
//
// Mirrors the web timetable panel (web/template.html #timetablePanel)
// state for state: line list (+ station matches under a query),
// station detail (per-line first/last, operating badge, next-train
// estimates, last-train countdown, reserved structures, notes) and
// line detail (stations in order with first/last). Data is the same
// bundled JSON the web inlines (transfer/<city>/*.json +
// timetable/<city>.json) via TransferEngine; estimates stay labelled
// 预估 exactly like the web. Service alerts come from the web's own
// visibleServiceAlerts() over the bridge so the feed logic (fetch +
// cache + expiry) stays single-sourced in the web page.

protocol TimetableBridge: AnyObject {
    var timetableCurrentCity: String { get }
    var timetableSettingsStore: SettingsStore? { get }
    func timetableEvaluateJS(_ js: String, completion: ((Any?) -> Void)?)
    func timetableClose()
    func timetableLinePicked(_ lineName: String)
}

final class TimetableStore: ObservableObject {
    weak var bridge: TimetableBridge?

    private(set) var engine: TransferEngine?
    @Published var dataReady = false
    @Published var dataVersion = 0
    private var loadGeneration = 0

    @Published var city: String = "bj"
    @Published var query: String = "" {
        didSet {
            // Web watcher: editing the query while a station
            // timetable is open returns to the results list
            // (pickTtStation keeps the query untouched).
            if query != oldValue, station != nil { station = nil }
        }
    }
    @Published var lineKey: String?
    @Published var station: String?
    @Published var alerts: [ServiceAlertItem] = []

    // Deep-link requests that arrive before the data is ready.
    private var pendingStationName: String?
    private var pendingQuery: String?

    func t(_ key: String, _ vars: [String: String] = [:]) -> String {
        if let e = engine { return e.t(key, vars) }
        let lang = bridge?.timetableSettingsStore?.effectiveLanguage ?? .zhHans
        return SettingsStrings.t(key, lang: lang, vars: vars)
    }

    // MARK: Shell sync

    func syncFromShell() {
        guard let bridge = bridge else { return }
        let c = bridge.timetableCurrentCity
        if c != city || engine == nil {
            cityDidChange(c)
        } else {
            syncEngineLang()
        }
        fetchAlerts()
    }

    func syncEngineLang() {
        guard let e = engine, let ss = bridge?.timetableSettingsStore else { return }
        let lang = ss.effectiveLanguage
        if e.lang != lang {
            e.lang = lang
            dataVersion += 1
        }
    }

    private func cityDidChange(_ c: String) {
        city = c
        query = ""
        lineKey = nil
        station = nil
        alerts = []
        loadCity(c)
    }

    private func loadCity(_ c: String) {
        dataReady = false
        loadGeneration += 1
        let gen = loadGeneration
        NativeCityDataCache.shared.load(c) { [weak self] data in
            guard let self = self, gen == self.loadGeneration else { return }
            if let data = data {
                let lang = self.bridge?.timetableSettingsStore?.effectiveLanguage ?? .zhHans
                self.engine = TransferEngine(data: data, lang: lang)
                self.dataReady = true
                self.dataVersion += 1
                self.applyPending()
            } else {
                self.dataReady = false
            }
        }
    }

    // MARK: Service alerts (web visibleServiceAlerts)

    func fetchAlerts() {
        bridge?.timetableEvaluateJS(
            "JSON.stringify(window.metroApp ? window.metroApp.visibleServiceAlerts() : [])"
        ) { [weak self] result in
            guard let s = result as? String else { return }
            let items = ServiceAlertItem.parse(s)
            DispatchQueue.main.async { self?.alerts = items }
        }
    }

    // MARK: Deep links

    /// subwaymotion://first-train|last-train?station=X — resolve
    /// like the web: found opens the station timetable; not found
    /// prefills the search so the user picks from the list.
    func openStationDeepLink(_ name: String) {
        if dataReady, let e = engine {
            if let st = e.resolveStation(name) {
                station = st.n
                lineKey = nil
            } else {
                station = nil
                lineKey = nil
                query = name
            }
        } else {
            pendingStationName = name
        }
    }

    /// subwaymotion://timetable?line=X — filter the line list.
    func applyDeepLinkQuery(_ q: String) {
        if dataReady {
            station = nil
            lineKey = nil
            query = q
        } else {
            pendingQuery = q
        }
    }

    private func applyPending() {
        if let q = pendingQuery {
            pendingQuery = nil
            applyDeepLinkQuery(q)
        }
        if let name = pendingStationName {
            pendingStationName = nil
            openStationDeepLink(name)
        }
    }

    // MARK: Picks (web pickTtLine / pickTtStation)

    func pickLine(_ key: String, name: String = "") {
        lineKey = key
        if !name.isEmpty { bridge?.timetableLinePicked(name) }
        station = nil
        query = ""
    }

    func pickStation(_ st: TransferStation) {
        station = st.n
    }

    func backToList(clearQuery: Bool) {
        station = nil
        lineKey = nil
        if clearQuery { query = "" }
    }
}

// MARK: - Native glass chrome (shared with StationsSearchView)
//
// SDK 27.2 Liquid Glass on iOS 26+; older systems keep the
// pre-existing solid/bordered treatments so the iOS 16 target
// still builds and renders.

struct NativeGlassSearchFieldBackground: ViewModifier {
    @ObservedObject private var glass = GlassTintModel.shared
    func body(content: Content) -> some View {
        // 2026-12-13 用户「都改原生」: system .regular
        // glassEffect, untinted — no slider tint.
        // 2026-12-13 真机「没改」: the backing plate was
        // secondarySystemGroupedBackground, which is pure
        // white in light mode, so on the white page the
        // glass sat on white and only the hairline showed
        // — indistinguishable from before. The plate is
        // now tertiarySystemFill, the exact fill the
        // system search field (.searchable) uses: a light
        // grey capsule in light mode, translucent grey in
        // dark, visible on solid pages with nothing to
        // refract. No hairline, no shadow — system search
        // fields have neither; the glass rim provides the
        // edge highlight.
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        // 系统原生一层（2026-12-17 玻璃审计）：去掉玻璃下
        // tertiarySystemFill 衬底。
        Group {
            if #available(iOS 27.0, *), glass.enabled {
                content.glassEffect(.regular, in: shape)
            } else {
                content.background(Color.metroWhiteCard, in: shape)
            }
        }
    }
}

/// Native glass capsule surface (hint bubble): system
/// .regular glassEffect untinted on iOS 26+, ultraThinMaterial
/// below, with the same tertiarySystemFill backing as
/// NativeGlassSearchFieldBackground for solid-page visibility
/// (2026-12-13: white grouped plate read as 「没改」 on white).
/// 2026-12-13 用户「都改原生」— replaces AdjustableGlass.
struct NativeGlassCapsuleSurface: ViewModifier {
    @ObservedObject private var glass = GlassTintModel.shared
    func body(content: Content) -> some View {
        // 系统原生一层（2026-12-17 玻璃审计）：无衬底。
        Group {
            if #available(iOS 27.0, *), glass.enabled {
                content.glassEffect(.regular, in: Capsule())
            } else {
                content.background(Color.metroWhiteCard, in: Capsule())
            }
        }
    }
}

struct NativeGlassCapsuleButtonStyle: ViewModifier {
    @ObservedObject private var glass = GlassTintModel.shared
    func body(content: Content) -> some View {
        if #available(iOS 27.0, *), glass.enabled {
            // Native glass (26A17, user 2026-12-05 「走原生的
            // 液态玻璃」): the system's own .glass button style
            // with a capsule border — no slider tint, no
            // hand-padded adjustable glass.
            content
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
        } else if #available(iOS 17.0, *) {
            content
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
        } else {
            content
                .buttonStyle(.bordered)
                .clipShape(Capsule())
        }
    }
}

struct NativeGlassCircleButtonStyle: ViewModifier {
    @ObservedObject private var glass = GlassTintModel.shared
    func body(content: Content) -> some View {
        if #available(iOS 27.0, *), glass.enabled {
            // Native glass (26A17, user 2026-12-05 「返回键
            // 适配的应用应该也是在侧面的」+「走原生的液态
            // 玻璃」): the system's own .glass button style in
            // a circle — the iOS 26 floating back-button look,
            // no slider tint, no hand-padded adjustable glass.
            content
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
        } else if #available(iOS 17.0, *) {
            content
                .buttonStyle(.bordered)
                .buttonBorderShape(.circle)
        } else {
            content
                .buttonStyle(.bordered)
                .clipShape(Circle())
        }
    }
}

// MARK: - Views

struct TimetableHomeView: View {
    @EnvironmentObject var store: TimetableStore
    @Environment(\.colorScheme) private var colorScheme

    private var pageBackground: Color {
        colorScheme == .dark ? .black : .white
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if store.dataReady, let e = store.engine {
                content(engine: e)
            } else {
                Spacer()
                ProgressView()
                Spacer()
            }
        }
        .padContentColumn(background: nil)
        .background(pageBackground)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .navigationBar)
    }

    // Web .sp-head: search pill + 取消.
    private var header: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "clock")
                    .foregroundColor(.secondary)
                TextField(store.lineKey != nil ? store.t("tt.phStation") : store.t("tt.phLine"),
                          text: $store.query)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .submitLabel(.search)
                if !store.query.isEmpty {
                    Button {
                        store.query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .modifier(NativeGlassSearchFieldBackground())
            Button(store.t("search.cancel")) {
                store.bridge?.timetableClose()
            }
            .modifier(NativeGlassCapsuleButtonStyle())
            .foregroundColor(.accentColor)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private func content(engine e: TransferEngine) -> some View {
        if let station = store.station {
            TimetableStationView(engine: e, station: station)
        } else if let key = store.lineKey {
            TimetableLineView(engine: e, lineKey: key)
        } else {
            listView(engine: e)
        }
    }

    // MARK: List state (web .tt-list-wrap)

    private func listView(engine e: TransferEngine) -> some View {
        let lines = e.ttLineFiltered(query: store.query)
        let stations = e.ttStationFiltered(query: store.query)
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                alertsSection
                Text(store.query.isEmpty
                     ? store.t("tt.totalLines", ["n": String(e.ttLineList().count)])
                     : store.t("tt.foundLines", ["n": String(lines.count)]))
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                ForEach(lines, id: \.key) { ln in
                    Button {
                        store.pickLine(ln.key, name: ln.name)
                    } label: {
                        HStack(spacing: 10) {
                            LineBadgeView(parts: e.badgeParts(lineKey: ln.key, lineName: ln.name),
                                          colorHex: ln.color, textHex: ln.text)
                            Text(ln.loop ? store.t("tt.loop")
                                 : (e.stNameStr(ln.stations.first ?? "") + " — " + e.stNameStr(ln.stations.last ?? "")))
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Divider().padding(.leading, 16)
                }
                if lines.isEmpty && stations.isEmpty {
                    Text(store.t("tt.noLines"))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                }
                if !stations.isEmpty {
                    Text(store.t("tt.stationSection"))
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                    ForEach(stations, id: \.n) { st in
                        Button {
                            store.pickStation(st)
                        } label: {
                            HStack(spacing: 10) {
                                Text(e.stName(st))
                                    .font(.body)
                                    .foregroundColor(.primary)
                                    .lineLimit(1)
                                Spacer()
                                HStack(spacing: 4) {
                                    ForEach(e.stationLines(st.n), id: \.key) { ln in
                                        LineBadgeView(parts: e.badgeParts(ln),
                                                      colorHex: ln.color, textHex: ln.text)
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Divider().padding(.leading, 16)
                    }
                }
            }
            .padding(.bottom, 24)
        }
    }

    // Web .sa-wrap service-alert cards.
    @ViewBuilder
    private var alertsSection: some View {
        if !store.alerts.isEmpty {
            VStack(spacing: 10) {
                ForEach(store.alerts) { a in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(store.t("alerts.type." + a.type))
                                .font(.caption2.weight(.bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(alertTypeColor(a.type), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            if a.upcoming {
                                Text(store.t("alerts.soon"))
                                    .font(.caption2.weight(.semibold))
                                    .foregroundColor(.orange)
                            }
                            Text(a.title)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(2)
                        }
                        Text(a.body)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                        Text("\(a.from) – \(a.to)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(Color(uiColor: UIColor { trait in
                        trait.userInterfaceStyle == .dark
                            ? UIColor(red: 58.0 / 255.0, green: 47.0 / 255.0, blue: 22.0 / 255.0, alpha: 1)
                            : UIColor(red: 1.0, green: 247.0 / 255.0, blue: 232.0 / 255.0, alpha: 1)
                    }), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color(uiColor: UIColor { trait in
                            trait.userInterfaceStyle == .dark
                                ? UIColor(red: 138.0 / 255.0, green: 109.0 / 255.0, blue: 47.0 / 255.0, alpha: 1)
                                : UIColor(red: 240.0 / 255.0, green: 195.0 / 255.0, blue: 109.0 / 255.0, alpha: 1)
                        }), lineWidth: 1))
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
        }
    }

    private func alertTypeColor(_ type: String) -> Color {
        switch type {
        case "adjustment": return Color(uiColor: UIColor(red: 1.0, green: 59.0 / 255.0, blue: 48.0 / 255.0, alpha: 1))
        case "notice": return Color(uiColor: UIColor(red: 0.0, green: 122.0 / 255.0, blue: 1.0, alpha: 1))
        default: return Color(uiColor: UIColor(red: 1.0, green: 149.0 / 255.0, blue: 0.0, alpha: 1))
        }
    }
}

// MARK: Station detail (web .tt-view station branch)

struct TimetableStationView: View {
    @EnvironmentObject var store: TimetableStore
    let engine: TransferEngine
    let station: String

    var body: some View {
        // B52: whole page ticks every 30s; the countdown
        // below has its own 1s TimelineView (see station
        // detail). 1s whole-page rebuilds hitched iOS 26.
        TimelineView(.periodic(from: Date(), by: 30)) { context in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    titleRow
                    // Countdown only in the last 20 minutes before
                    // the soonest last train (user 2026-12-01).
                    TimelineView(.periodic(from: Date(), by: 1)) { cdContext in
                        if let cd = engine.nextLast(station: station, now: cdContext.date), cd.seconds <= 1200 {
                            Text("\(store.t("tt.countdown")) · \(store.t("tt.countdownTo", ["d": engine.dirStationStr(cd.dir, lineKey: cd.lineKey, station: station), "t": cd.text]))")
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(.orange)
                                .padding(.horizontal, 16)
                                .padding(.bottom, 10)
                        }
                    }
                    // Unopened / no-data lines at this station
                    // (e.g. 龙泽西 13号线) are not shown at all.
                    ForEach(engine.stationLines(station).filter { ln in
                        engine.timetableHiddenReason(
                            station: station, lineKey: ln.key) != nil
                            || engine.dirsFor(station: station, line: ln.key)
                                .contains { $0.first != nil || $0.last != nil }
                    }, id: \.key) { ln in
                        stationLineBlock(line: ln, now: context.date)
                    }
                    reservedSection
                    noteText(includeNextNote: true)
                }
                .padding(.bottom, 24)
            }
        }
        .padContentColumn(background: Color(uiColor: .systemBackground))
    }

    private var titleRow: some View {
        HStack(spacing: 8) {
            Button {
                store.backToList(clearQuery: false)
            } label: {
                Image(systemName: "chevron.backward")
                    .font(.body.weight(.semibold))
                    .frame(width: 26, height: 26)
            }
            .modifier(NativeGlassCircleButtonStyle())
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
            VStack(alignment: .leading, spacing: 2) {
                Text(engine.stNameStr(station))
                    .font(.title3.weight(.bold))
                StationEnglishSubtitle(engine: engine, station: station)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func stationLineBlock(line ln: LineBadgeInfo, now: Date) -> some View {
        let dirs = engine.dirsFor(station: station, line: ln.key)
        return VStack(alignment: .leading, spacing: 6) {
            LineBadgeView(parts: engine.badgeParts(ln), colorHex: ln.color, textHex: ln.text)
            if let hidden = engine.timetableHiddenReason(
                station: station, lineKey: ln.key) {
                Text(store.t(hidden.labelKey))
                    .font(.subheadline)
                    .foregroundColor(.red)
            } else if dirs.isEmpty {
                Text(store.t("tt.nodata"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            } else {
                ForEach(dirs, id: \.dir) { d in
                    TimetableDirRow(engine: engine, station: station, lineKey: ln.key,
                                    dir: d, now: now, showNext: true)
                }
                // Shanghai short-turn direction columns
                // (sh-headway.json shortDirs), same row style.
                ForEach(engine.shShortDirRows(line: ln.key, station: station),
                        id: \.terminus) { row in
                    StationsShortDirRow(engine: engine, row: row)
                }
                // 26C35 Shenyang Line 1 大小交路 note.
                if let syNote = engine.syLine1RoutingNote(
                    line: ln.key, station: station) {
                    Text(syNote)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // Shanghai official headway table, verbatim.
                ShHeadwaySection(engine: engine, station: station,
                                 lineKey: ln.key, now: now)
                // Beijing peak-hour headways (approx.,
                // display only; 18/T1 blank, 12 gated).
                BjPeakHeadwaySection(engine: engine,
                                     lineKey: ln.key)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    // Web .rsv-sec (Beijing reserved structures at this station).
    @ViewBuilder
    private var reservedSection: some View {
        if store.city == "bj" || store.city == "sh" || store.city == "sy" || store.city == "sz" {
            let entries = ReservedStore.seedEntries.filter { ($0.city ?? "bj") == store.city && $0.station == station }
            if !entries.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text(store.t("rsv.section"))
                        .font(.headline)
                    ForEach(entries, id: \.self) { e in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 4) {
                                ForEach(engine.reservedChips(for: e), id: \.name) { chip in
                                    LineBadgeView(parts: engine.badgeParts(chip),
                                                  colorHex: chip.color, textHex: chip.text)
                                }
                                if let r = e.reserved, !r.isEmpty {
                                    Text(r)
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundColor(.white)
                                        .lineLimit(1)
                                        .padding(.horizontal, 10)
                                        .frame(height: 32)
                                        .background(Color(hex: "8e8e93"),
                                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                }
                            }
                            if let loc = e.location, !loc.isEmpty {
                                Text("\(store.t("rsv.location"))：\(loc)")
                                    .font(.footnote)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            if let st = e.status, !st.isEmpty {
                                Text("\(store.t("rsv.status"))：\(st)")
                                    .font(.footnote)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
        }
    }

    private func noteText(includeNextNote: Bool) -> some View {
        var s = store.t("tt.note")
        let cityNotes = ["sy", "hb", "dl", "cq", "cc", "cd", "qd", "sjz", "wx"]
        if cityNotes.contains(store.city) {
            s += store.t("tt.note." + store.city)
        }
        if includeNextNote {
            s += store.t("tt.nextNote") + store.t("tt.nextNote.event")
        }
        return Text(s)
            .font(.footnote)
            .foregroundColor(.secondary)
            .multilineTextAlignment(.leading)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.top, 12)
    }
}

// MARK: Line detail (web .tt-view line branch)

struct TimetableLineView: View {
    @EnvironmentObject var store: TimetableStore
    let engine: TransferEngine
    let lineKey: String

    var body: some View {
        let info = engine.ttLineList().first(where: { $0.key == lineKey })
        let stations = filteredStations(info: info)
        return VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button {
                    store.backToList(clearQuery: true)
                } label: {
                    Image(systemName: "chevron.backward")
                        .font(.body.weight(.semibold))
                        .frame(width: 26, height: 26)
                }
                .modifier(NativeGlassCircleButtonStyle())
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
                if let info = info {
                    LineBadgeView(parts: engine.badgeParts(lineKey: info.key, lineName: info.name),
                                  colorHex: info.color, textHex: info.text)
                }
                Text(store.t("tt.stations", ["n": String(stations.count)]))
                    .font(.footnote)
                    .foregroundColor(.secondary)
                // Whole-line operating status, same pill as
                // the Search line page (user 2026-12-17).
                if let info = info {
                    LineOperatingBadge(engine: engine, lineKey: lineKey,
                                       stations: info.stations,
                                       normalText: store.t("tt.normalRunning"),
                                       endedText: store.t("tt.serviceEnded"),
                                       statusText: store.t("tt.opStatus"))
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            if let syNote = engine.syLine1LineNote(line: lineKey) {
                // 26C35 Shenyang Line 1 大小交路 annotation.
                Text(syNote)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
            }
            TimelineView(.periodic(from: Date(), by: 30)) { context in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(stations, id: \.n) { st in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(engine.stNameStr(st.n))
                                    .font(.body.weight(.semibold))
                                let dirs = engine.data.timetable[st.n]?[lineKey] ?? []
                                if let hidden = engine.timetableHiddenReason(
                                    station: st.n, lineKey: lineKey) {
                                    Text(store.t(hidden.labelKey))
                                        .font(.subheadline)
                                        .foregroundColor(.red)
                                } else if dirs.isEmpty {
                                    Text(store.t("tt.nodata"))
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                } else {
                                    ForEach(dirs, id: \.dir) { d in
                                        TimetableDirRow(engine: engine, station: st.n,
                                                        lineKey: lineKey, dir: d,
                                                        now: context.date, showNext: false)
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            Divider().padding(.leading, 16)
                        }
                        noteText
                    }
                    .padding(.bottom, 24)
                }
            }
        }
        .padContentColumn(background: Color(uiColor: .systemBackground))
    }

    // Web ttLineStationFiltered: display name / raw name / Hant.
    private func filteredStations(info: TransferEngine.TtLineInfo?) -> [TransferStation] {
        guard let info = info else { return [] }
        let all = info.stations.compactMap { engine.data.stationByName[$0] }
        let q = store.query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return all }
        return all.filter {
            engine.stNameStr($0.n).lowercased().contains(q)
                || $0.n.contains(q)
                || transferToHant($0.n).contains(q)
                || $0.matchesAlias(q)
        }
    }

    private var noteText: some View {
        var s = store.t("tt.note")
        let cityNotes = ["sy", "hb", "dl", "cq", "cc", "cd", "qd", "sjz", "wx"]
        if cityNotes.contains(store.city) {
            s += store.t("tt.note." + store.city)
        }
        return Text(s)
            .font(.footnote)
            .foregroundColor(.secondary)
            .multilineTextAlignment(.leading)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.top, 12)
    }
}

// MARK: Direction row (web .tt-dir)

struct TimetableDirRow: View {
    @EnvironmentObject var store: TimetableStore
    @Environment(\.colorScheme) private var colorScheme
    let engine: TransferEngine
    let station: String
    let lineKey: String
    let dir: TimetableDir
    let now: Date
    let showNext: Bool

    /// The direction with the Fri/Sat extended last applied
    /// where one exists (Shanghai lastExt).
    private var effDir: TimetableDir {
        engine.effectiveDir(dir, line: lineKey, station: station, now: now)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Text(store.t("tt.to", ["d": engine.dirStationStr(dir.dir, lineKey: lineKey, station: station)]))
                    .font(.subheadline.weight(.semibold))
                if let hidden = engine.timetableHiddenReason(
                    station: station, lineKey: lineKey) {
                    Text(store.t(hidden.labelKey))
                        .font(.subheadline)
                        .foregroundColor(.red)
                } else if effDir.first != nil || effDir.last != nil {
                    Text("\(effDir.firstText { store.t($0) })  \(store.t("tt.last")) \(effDir.last ?? "—")\(effDir.shortLast.map { "（\(store.t("tt.shortRouteTerminus", ["s": engine.dirStationStr(effDir.shortDir ?? "")])) \($0)）" } ?? "")\(effDir.estimated ? "（\(store.t("tt.est"))）" : "")")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    opBadge
                } else {
                    Text(store.t("tt.terminus"))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }
            if showNext, let nt = engine.nextTrains(station: station, line: lineKey,
                                                    dir: effDir, now: now) {
                Text(nextText(nt))
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
        }
    }

    @ViewBuilder
    private var opBadge: some View {
        let s = engine.opStatus(station: station, line: lineKey, dir: effDir, now: now)
        if !s.label.isEmpty {
            Text(s.label)
                .font(.caption2.weight(.semibold))
                .foregroundColor(opColors(s).fg)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(opColors(s).bg, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
    }

    // Web .tt-op colours (light/dark pairs).
    private func opColors(_ s: TransferEngine.OpStatus) -> (bg: Color, fg: Color) {
        let dark = colorScheme == .dark
        if s.last {
            return dark
                ? (Color(red: 1.0, green: 159.0 / 255.0, blue: 10.0 / 255.0).opacity(0.28),
                   Color(red: 1.0, green: 179.0 / 255.0, blue: 64.0 / 255.0))
                : (Color(red: 1.0, green: 241.0 / 255.0, blue: 222.0 / 255.0),
                   Color(red: 178.0 / 255.0, green: 94.0 / 255.0, blue: 0.0))
        }
        if s.running == true {
            return dark
                ? (Color(red: 46.0 / 255.0, green: 160.0 / 255.0, blue: 67.0 / 255.0).opacity(0.25),
                   Color(red: 126.0 / 255.0, green: 226.0 / 255.0, blue: 160.0 / 255.0))
                : (Color(red: 230.0 / 255.0, green: 244.0 / 255.0, blue: 234.0 / 255.0),
                   Color(red: 26.0 / 255.0, green: 127.0 / 255.0, blue: 55.0 / 255.0))
        }
        return dark
            ? (Color(red: 220.0 / 255.0, green: 60.0 / 255.0, blue: 60.0 / 255.0).opacity(0.25),
               Color(red: 1.0, green: 138.0 / 255.0, blue: 149.0 / 255.0))
            : (Color(red: 253.0 / 255.0, green: 236.0 / 255.0, blue: 234.0 / 255.0),
               Color(red: 204.0 / 255.0, green: 0.0, blue: 0.0))
    }

    // Web .tt-next line (station detail only).
    private func nextText(_ nt: TransferEngine.NextTrainsResult) -> String {
        switch nt.kind {
        case .before:
            return "\(store.t("tt.first")) \(nt.first) · \(store.t("tt.nextInFirst", ["n": String(nt.mins)]))"
        case .over:
            return "\(store.t("tr.op.over")) · \(store.t("tt.last")) \(nt.last)"
        case .run:
            let parts = nt.items.map { it -> String in
                var s = it.time
                if it.est { s += "（\(store.t("tt.est"))）" }
                if it.express { s += "（\(store.t("tt.express"))）" }
                if it.short {
                    if let term = it.terminus {
                        if term == "始发空车" {
                            s += "（\(store.t("tt.emptyOriginShort"))）"
                        } else {
                            s += "（\(store.t("tt.shortRouteTerminus", ["s": engine.dirStationStr(term)]))）"
                        }
                    } else {
                        s += "（\(store.t("tt.shortRoute"))）"
                    }
                }
                if it.last { s += "（\(store.t("tr.op.last"))）" }
                s += " · " + (it.mins == 0 ? store.t("tt.soon") : store.t("tt.nextIn", ["n": String(it.mins)]))
                return s
            }
            return store.t("tt.next") + " " + parts.joined(separator: "，")
        }
    }
}
