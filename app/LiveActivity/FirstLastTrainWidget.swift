import AppIntents
import SwiftUI
import UIKit
import WidgetKit
import os

// Logger for the first/last-train widget's provider/intent
// entry points. Read via Console.app (filter subsystem
// com.SubwayLite.Au.LiveActivityWidget) or `log stream`
// on a Mac.
let firstLastLog = Logger(subsystem: "com.SubwayLite.Au.LiveActivityWidget", category: "FirstLastWidget")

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
// That merged form (AppIntentConfiguration with a single plain
// String parameter on iOS 17+, StaticConfiguration on iOS 16)
// shipped in build #234 and was still grey on device
// (2026-12-02, #240): even pure String decoding stalls in
// configuration-intent reconstruction on this setup, so the
// timeline is never delivered. The widget therefore reverted
// to PURE StaticConfiguration on every OS version
// (2026-12-02): kind "FirstLastStaticWidget" unchanged,
// display name 首末班车， station picking via the in-widget
// 上一站/下一站 buttons only (StaticStationStepIntent,
// rendered iOS 17+; iOS 16 read-only). The selection lives in
// StaticWidgetStationStore (extension UserDefaults); existing
// instances keep their stored station across the revert —
// the store keys never changed.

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
    /// "静态小组件添加自己切换车站"): the view shows the
    /// 上一站/下一站 buttons (iOS 17+ Button(intent:); the row
    /// itself is availability-gated, so iOS 16 stays
    /// read-only).
    var stationSwitcher: Bool = false
    /// Column layout (2026-12-06, user reference mockup):
    /// the configurable widget renders the medium view as
    /// aligned columns — 首班/末班 titles over the time
    /// columns, a fixed-width badge column, grey first-train
    /// times and primary last-train times. The static widget
    /// keeps the legacy inline layout.
    var columnLayout: Bool = false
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
    /// Badge font sizes for the column layout, scaled with
    /// Dynamic Type so the UIFont-measured badge column width
    /// stays exact (see badgeColumnWidth).
    @ScaledMetric(relativeTo: .caption) private var badgeFontSizeNormal: CGFloat = 12
    @ScaledMetric(relativeTo: .caption2) private var badgeFontSizeDense: CGFloat = 11

    private var lang: WidgetData.WidgetLanguage { WidgetData.currentLanguage() }

    var body: some View {
        Group {
            if !entry.configured {
                unconfiguredView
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
        guard entry.configured, !entry.stationName.isEmpty else { return nil }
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

    private var noDataView: some View {
        VStack(alignment: .leading, spacing: 6) {
            stationHeader()
            Text(WidgetData.t("widget.noData", lang: lang))
                .font(.subheadline)
                .foregroundColor(.secondary)
            Spacer(minLength: 0)
            stationSwitcherRow
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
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

    private func stationHeader(font: Font = .headline) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(entry.stationName)
                .font(font)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(entry.cityName)
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
    }

    private var smallView: some View {
        // Small is ~155pt tall. With a 3-direction first line
        // (Shanghai branch lines) the old spacing measured
        // ~167pt and clipped the same way medium did; tighter
        // spacing/padding brings the worst case to ~152pt.
        // The topLeading frame + Spacer pin the switcher row
        // to the bottom and make any residual overflow (large
        // Dynamic Type) clip at the bottom, never the header.
        // Spacing widened slightly 2026-12-03 (user: content
        // hugged the top, bottom half empty); padding trimmed
        // 10 -> 9 to keep the 3-direction worst case in budget.
        VStack(alignment: .leading, spacing: 5) {
            stationHeader()
            if let line = entry.lines.first {
                lineBlock(line, compact: true)
            }
            if entry.lines.count > 1 {
                Text(WidgetData.t("widget.moreLines", lang: lang, vars: ["n": "\(entry.lines.count - 1)"]))
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            Spacer(minLength: 0)
            stationSwitcherRow
        }
        .padding(9)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var mediumView: some View {
        // Medium is only ~155pt tall (170 on Pro Max). The old
        // layout — badge on its own row, .subheadline direction
        // rows, spacing 8, padding 12 — measured ~225pt for two
        // lines, and WidgetKit centers oversized content, so
        // the station name was clipped to a sliver at the top
        // and the switcher row fell off the bottom (user
        // screenshot 2026-12-02). Now the badge rides inline on
        // the first direction row, rows are .caption, and
        // stations whose shown lines carry 5-6 direction rows
        // (Shanghai branch lines have 3 dirs) switch to a dense
        // variant. Budget at default type size: normal (<=4
        // rows) ~146pt, dense 6-row ~140pt. The topLeading
        // frame makes any residual overflow (large Dynamic
        // Type) clip at the bottom only — the station name is
        // never cut.
        //
        // Up to THREE lines are shown (user 2026-12-03:
        // 平安里 4/6/19号线 must all appear, no truncation
        // note on 3-line stations); a line is only dropped
        // when it would push the direction-row total past 6,
        // and only then does the 「还有N条线路」 note appear
        // (4+-line stations, or 3-dir branch lines stacking
        // past the cap). 5-6 rows run dense so three lines
        // still fit without clipping the header.
        //
        // The configurable widget (entry.columnLayout,
        // 2026-12-06 user mockup) renders the same
        // shown/dense selection through columnMediumView
        // below; the legacy inline layout described above
        // remains the static widget's.
        var shown: [WidgetData.LineTimes] = []
        var rowBudget = 0
        for line in entry.lines.prefix(3) {
            if !shown.isEmpty && rowBudget + line.dirs.count > 6 { break }
            shown.append(line)
            rowBudget += line.dirs.count
        }
        let totalRows = shown.reduce(0) { $0 + $1.dirs.count }
        let dense = totalRows > 4
        if entry.columnLayout {
            return AnyView(columnMediumView(shown: shown, dense: dense))
        }
        return AnyView(legacyMediumView(shown: shown, dense: dense))
    }

    /// Legacy medium layout (static widget): badge inline on
    /// the first direction row, 首/末-prefixed times with the
    /// next-train accent highlight.
    private func legacyMediumView(shown: [WidgetData.LineTimes], dense: Bool) -> some View {
        VStack(alignment: .leading, spacing: dense ? 3 : 6) {
            stationHeader(font: dense ? .subheadline : .headline)
            ForEach(Array(shown.enumerated()), id: \.offset) { _, line in
                mediumLineBlock(line, dense: dense)
            }
            if entry.lines.count > shown.count {
                Text(WidgetData.t("widget.moreLines", lang: lang, vars: ["n": "\(entry.lines.count - shown.count)"]))
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            // Next-train row removed 2026-12-02 per user
            // request — the widget shows first/last only.
            // soonestNextTrain()/nextTrainEstimate kept.
            Spacer(minLength: 0)
            stationSwitcherRow
        }
        .padding(.horizontal, 12)
        .padding(.vertical, dense ? 4 : 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// Medium line block: the line badge sits inline at the
    /// head of the first direction row (medium is wide but
    /// short — a badge row of its own does not fit two lines).
    private func mediumLineBlock(_ line: WidgetData.LineTimes, dense: Bool) -> some View {
        VStack(alignment: .leading, spacing: dense ? 2 : 4) {
            ForEach(Array(line.dirs.enumerated()), id: \.offset) { idx, d in
                dirRow(d, lineKey: line.key, colorHex: line.colorHex, compact: true,
                       badge: idx == 0 ? line.name : nil, dense: dense)
            }
        }
    }

    // MARK: - Column layout (configurable widget, 2026-12-06
    // user reference mockup)
    //
    // The station header shares its row with the 首班/末班
    // column titles (grey, small), which sit over the two
    // time columns. Each line takes one row per direction:
    // a fixed-width badge column (badge on the first row,
    // the slot left empty below so both direction labels
    // align in one column), the 开往X label, then the
    // first-train time in grey and the last-train time in
    // primary at medium weight. Times carry no 首/末
    // prefix — the column titles carry the meaning — and
    // there is no next-train accent highlight (the mockup
    // is plain grey/black; dark mode follows via
    // .secondary/.primary). Same shown/dense selection and
    // height budget as the legacy layout: header ~22pt +
    // 6 dense rows ~96pt + spacings/padding ~24pt ≈ 142pt,
    // inside the ~155pt medium height.

    private func columnMediumView(shown: [WidgetData.LineTimes], dense: Bool) -> some View {
        let badgeFontSize = dense ? badgeFontSizeDense : badgeFontSizeNormal
        let badgeWidth = badgeColumnWidth(for: shown, fontSize: badgeFontSize)
        let timeWidth: CGFloat = dense ? 46 : 54
        let rowFont: Font = dense ? .caption : .subheadline
        let titleFont: Font = dense ? .caption2 : .caption
        let colSpacing: CGFloat = 10
        return VStack(alignment: .leading, spacing: dense ? 3 : 6) {
            HStack(alignment: .firstTextBaseline, spacing: colSpacing) {
                stationHeader(font: dense ? .subheadline : .headline)
                Spacer(minLength: 4)
                Text(WidgetData.t("widget.firstCol", lang: lang))
                    .font(titleFont)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .frame(width: timeWidth, alignment: .trailing)
                Text(WidgetData.t("widget.lastCol", lang: lang))
                    .font(titleFont)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .frame(width: timeWidth, alignment: .trailing)
            }
            ForEach(Array(shown.enumerated()), id: \.offset) { _, line in
                columnLineBlock(line, dense: dense, badgeWidth: badgeWidth,
                                timeWidth: timeWidth, rowFont: rowFont,
                                badgeFontSize: badgeFontSize, colSpacing: colSpacing)
            }
            if entry.lines.count > shown.count {
                Text(WidgetData.t("widget.moreLines", lang: lang, vars: ["n": "\(entry.lines.count - shown.count)"]))
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            Spacer(minLength: 0)
            stationSwitcherRow
        }
        .padding(.horizontal, 12)
        .padding(.vertical, dense ? 4 : 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func columnLineBlock(_ line: WidgetData.LineTimes, dense: Bool, badgeWidth: CGFloat,
                                 timeWidth: CGFloat, rowFont: Font, badgeFontSize: CGFloat,
                                 colSpacing: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: dense ? 2 : 4) {
            ForEach(Array(line.dirs.enumerated()), id: \.offset) { idx, d in
                columnDirRow(d, line: line, showBadge: idx == 0, dense: dense,
                             badgeWidth: badgeWidth, timeWidth: timeWidth,
                             rowFont: rowFont, badgeFontSize: badgeFontSize,
                             colSpacing: colSpacing)
            }
        }
    }

    private func columnDirRow(_ d: WidgetData.DirEntry, line: WidgetData.LineTimes, showBadge: Bool,
                              dense: Bool, badgeWidth: CGFloat, timeWidth: CGFloat,
                              rowFont: Font, badgeFontSize: CGFloat, colSpacing: CGFloat) -> some View {
        // Fri/Sat extended last where one applies (Shanghai
        // lastExt), judged at this entry's date.
        let effLast = WidgetData.effectiveLast(city: entry.cityKey, line: line.key,
                                               station: entry.stationName, dir: d.dir,
                                               standard: d.last, at: entry.date)
        let badgeFont = Font.system(size: badgeFontSize, weight: .bold)
        return HStack(alignment: .firstTextBaseline, spacing: colSpacing) {
            // Badge slot: the badge on the line's first row;
            // below it an invisible copy of the same text (same
            // metrics and baseline) keeps the slot's width and
            // the row's baseline, so the direction labels form
            // one column.
            Group {
                if showBadge {
                    Text(line.name)
                        .font(badgeFont)
                        .foregroundColor(.white)
                        .padding(.horizontal, 6).padding(.vertical, dense ? 0.5 : 1)
                        .background(line.colorHex.isEmpty ? Color.secondary : colorFromHex(line.colorHex))
                        .clipShape(RoundedRectangle(cornerRadius: 2))
                } else {
                    Text(line.name)
                        .font(badgeFont)
                        .padding(.horizontal, 6).padding(.vertical, dense ? 0.5 : 1)
                        .hidden()
                }
            }
            .lineLimit(1)
            .fixedSize()
            .frame(width: badgeWidth, alignment: .leading)
            Text(WidgetData.t("widget.toward", lang: lang) + WidgetData.directionLabel(city: entry.cityKey, dir: d.dir, lineKey: line.key, station: entry.stationName, lang: lang))
                .font(rowFont)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            Text(d.first ?? "—")
                .font(rowFont.weight(.medium))
                .foregroundColor(.primary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: timeWidth, alignment: .trailing)
            Text(effLast ?? "—")
                .font(rowFont.weight(.medium))
                .foregroundColor(.primary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: timeWidth, alignment: .trailing)
        }
    }

    /// Width of the badge column: the widest shown badge's
    /// text at the badge font plus its horizontal padding
    /// (6 + 6), so every line's badge slot is the same width.
    /// The badge font size comes from @ScaledMetric, so the
    /// measurement tracks Dynamic Type exactly.
    private func badgeColumnWidth(for lines: [WidgetData.LineTimes], fontSize: CGFloat) -> CGFloat {
        let font = UIFont.systemFont(ofSize: fontSize, weight: .bold)
        let widest = lines.map { ($0.name as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
        return ceil(widest) + 12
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
            let toward = WidgetData.t("widget.toward", lang: lang) + WidgetData.directionLabel(city: entry.cityKey, dir: pick.dir, lineKey: pick.lineKey, station: entry.stationName, lang: lang)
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
    private func soonestNextTrain() -> (lineName: String, lineKey: String, dir: String, estimate: NextTrainEstimate)? {
        var upcoming: (lineName: String, lineKey: String, dir: String, estimate: NextTrainEstimate)? = nil
        var latestPassed: (lineName: String, lineKey: String, dir: String, estimate: NextTrainEstimate)? = nil
        for line in entry.lines {
            for d in line.dirs {
                // Beijing directions with a full-day table use
                // real departures; the rest keep the grid.
                // Fri/Sat extended last where one applies
                // (Shanghai lastExt).
                let effLast = WidgetData.effectiveLast(city: entry.cityKey, line: line.key,
                                                       station: entry.stationName, dir: d.dir,
                                                       standard: d.last, at: entry.date)
                let est = WidgetData.fullNextEstimate(city: entry.cityKey,
                                                      station: entry.stationName,
                                                      line: line.key, dir: d.dir,
                                                      officialFirst: d.first,
                                                      officialLast: effLast,
                                                      at: entry.date)
                    ?? nextTrainEstimate(first: d.first, last: effLast, at: entry.date,
                                         headwayAt: WidgetData.shHeadwayAt(
                                            city: entry.cityKey, line: line.key,
                                            station: entry.stationName, dir: d.dir,
                                            at: entry.date))
                guard let est = est else { continue }
                if est.kind == .passed {
                    if latestPassed == nil || est.serviceMinute > latestPassed!.estimate.serviceMinute {
                        latestPassed = (line.name, line.key, d.dir, est)
                    }
                } else if upcoming == nil || est.serviceMinute < upcoming!.estimate.serviceMinute {
                    upcoming = (line.name, line.key, d.dir, est)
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
                .padding(.horizontal, 6).padding(.vertical, 1)
                .background(line.colorHex.isEmpty ? Color.secondary : colorFromHex(line.colorHex))
                .clipShape(RoundedRectangle(cornerRadius: 2))
            ForEach(Array(line.dirs.enumerated()), id: \.offset) { _, d in
                dirRow(d, lineKey: line.key, colorHex: line.colorHex, compact: compact)
            }
        }
    }

    private func dirRow(_ d: WidgetData.DirEntry, lineKey: String, colorHex: String, compact: Bool,
                        badge: String? = nil, dense: Bool = false) -> some View {
        // Fri/Sat extended last where one applies (Shanghai
        // lastExt), judged at this entry's date.
        let effLast = WidgetData.effectiveLast(city: entry.cityKey, line: lineKey,
                                               station: entry.stationName, dir: d.dir,
                                               standard: d.last, at: entry.date)
        let next = nextKind(first: d.first, last: effLast, at: entry.date)
        let accent = colorHex.isEmpty ? Color.primary : colorFromHex(colorHex)
        let rowFont: Font = dense ? .caption2 : (compact ? .caption : .subheadline)
        // One font size + weight for every segment in the row —
        // the "next train" highlight changes COLOR only. The old
        // bold-vs-regular split (with the HStack's default center
        // alignment) put the regular segment's baseline visibly
        // lower than the bold one's on device (2026-11-29
        // screenshot: 「首」sitting below 「末 00:00」).
        return HStack(alignment: .firstTextBaseline, spacing: 4) {
            if let badge = badge {
                Text(badge)
                    .font(.caption2).fontWeight(.bold)
                    .foregroundColor(.white)
                    .padding(.horizontal, 5).padding(.vertical, dense ? 0.5 : 1)
                    .background(colorHex.isEmpty ? Color.secondary : colorFromHex(colorHex))
                    .clipShape(RoundedRectangle(cornerRadius: 2))
                    .lineLimit(1)
                    .fixedSize()
            }
            Text(WidgetData.t("widget.toward", lang: lang) + WidgetData.directionLabel(city: entry.cityKey, dir: d.dir, lineKey: lineKey, station: entry.stationName, lang: lang))
                .font(rowFont)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            Text(WidgetData.t("widget.first", lang: lang) + " " + (d.first ?? "—"))
                .font(rowFont)
                .foregroundColor(next == "first" ? accent : .primary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(WidgetData.t("widget.last", lang: lang) + " " + (effLast ?? "—"))
                .font(rowFont)
                .foregroundColor(next == "last" ? accent : .primary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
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
// The provider refreshes at every upcoming first/last moment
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
                       columnLayout: base.columnLayout)
    }
}

// MARK: - Static widget (all OS versions)
//
// StaticConfiguration + real WidgetData. Promoted from the
// 2026-11-29 comparison widget to the formal first/last-train
// widget on 2026-11-30. After the AppIntentConfiguration
// edit-panel form also tested grey on device (2026-12-02),
// this static form is again the ONLY form, on every OS
// version: same kind, same store. The 上一站/下一站 button
// row is availability-gated in the view (iOS 17+), so iOS 16
// stays read-only. The station (and its city) come from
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

// MARK: - Widget station store (2026-11-30)
//
// The selection behind the 上一站/下一站 buttons on the
// widget itself (user request "自己选择车站", 2026-11-30) —
// step along the CURRENT line's station order (routes.json
// sequence, carried into the appex in timetable/index.json's
// lineStations field); no line-switching UI (user
// clarification "不包括线路") — the line is whichever line
// the current station was reached on, persisted alongside
// the station so an interchange station keeps stepping on
// the same line. The store is city-aware (the short-lived
// 2026-12-01 edit-panel merge resolved names across all
// bundled cities; the panel is gone since the 2026-12-02
// revert, but a city picked through it stays stored and
// valid — the buttons step within the stored city/line).
// State lives in the EXTENSION's own UserDefaults.standard;
// since 2026-12-02 the app can also pick the station
// in-app (station detail 「设为小组件车站」) and hands the
// choice over through the App Group suite
// group.com.SubwayLite.Au (declared in both
// entitlements files; build.sh ad-hoc-signs both binaries
// with them so the user's re-signing tool can keep the
// group). resolve() reads the group suite FIRST and uses
// it when it holds a valid station; when the suite is
// missing/empty (signing tool stripped the group) it falls
// back to the extension's own defaults — behaviour then
// identical to the pre-group widget. persist() writes
// BOTH stores so stepping stays in sync either way. The
// keys predate the merge (the widget was Beijing-only
// then); stored values stay valid — "bj" is just one of
// the cities the store can hold.
// Interactive widget buttons need iOS 17+; the step intent
// is gated, and FirstLastTrainView only renders the buttons
// inside an #available check, so 16.1 keeps the old
// read-only widget.

enum StaticWidgetStationStore {
    /// Fallback city when nothing (valid) is stored yet.
    static let defaultCityKey = "bj"
    /// Shown when nothing is stored yet.
    static let defaultStationName = "安贞门"

    /// App Group shared with the app (in-app station pick,
    /// 2026-12-02). The app writes the same three keys
    /// below into this suite; the widget prefers them.
    private static let appGroupID = "group.com.SubwayLite.Au"
    private static var groupDefaults: UserDefaults? {
        UserDefaults(suiteName: appGroupID)
    }

    private static let cityStoreKey = "staticWidget.city"
    /// Legacy (pre-line-order) selection: index into the
    /// stored city's station list. Still written on every
    /// step/adopt so a rollback build keeps the same
    /// station; read only as a migration fallback when no
    /// station name is stored.
    private static let indexStoreKey = "staticWidget.stationIndex"
    private static let stationStoreKey = "staticWidget.stationName"
    private static let lineStoreKey = "staticWidget.lineKey"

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

    /// Resolve the persisted selection. The App Group
    /// suite (written by the app's in-app station pick)
    /// wins when it holds a station that still exists in
    /// the bundled data; otherwise the extension's own
    /// defaults decide exactly as before the group existed
    /// (city: stored city validated against the bundled
    /// data, else the default city; station: stored name,
    /// else the legacy stored index, else the default
    /// station; line: the stored line key when its sequence
    /// still contains the station, else the station's first
    /// line in display order (WidgetData.lineKeys)).
    private static func selection() -> Selection? {
        if let g = groupDefaults,
           let gStation = g.string(forKey: stationStoreKey) {
            let gCity = g.string(forKey: cityStoreKey) ?? defaultCityKey
            let gStations = stations(city: gCity)
            if gStations.contains(gStation) {
                var gLineKey: String? = nil
                if let storedLine = g.string(forKey: lineStoreKey),
                   WidgetData.lineStationSequence(city: gCity, lineKey: storedLine).contains(gStation) {
                    gLineKey = storedLine
                }
                if gLineKey == nil {
                    gLineKey = WidgetData.lineKeys(city: gCity, station: gStation).first
                }
                let gSequence = gLineKey.map { WidgetData.lineStationSequence(city: gCity, lineKey: $0) } ?? []
                return Selection(city: gCity,
                                 station: gStation,
                                 lineKey: gLineKey,
                                 sequence: gSequence.contains(gStation) ? gSequence : gStations)
            }
        }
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
    /// same station on the same line. Writes BOTH the
    /// extension's own defaults and the App Group suite
    /// (when available), so a widget-side step stays the
    /// selection the app last picked — and vice versa.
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
        if let g = groupDefaults {
            g.set(city, forKey: cityStoreKey)
            g.set(station, forKey: stationStoreKey)
            if let lineKey = lineKey {
                g.set(lineKey, forKey: lineStoreKey)
            } else {
                g.removeObject(forKey: lineStoreKey)
            }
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
}

/// Plain (non-configuration) AppIntent behind the widget's
/// 上一站/下一站 buttons. Lives in the appex, so build.sh
/// step 2c harvests it into the appex's Metadata.appintents
/// with the rest of this file. isDiscoverable=false keeps
/// it out of Shortcuts/Siri — it only exists for the widget
/// buttons. The reload targets the single first/last-train
/// kind.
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
