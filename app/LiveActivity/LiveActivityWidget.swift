import SwiftUI
import WidgetKit
import ActivityKit
import UIKit

// Live Activity widget (build 65): renders the active trip on the Lock
// Screen and in the Dynamic Island. Duo has no Dynamic Island (user
// 2026-12-18): there the lock-screen view below is the trip surface
// and the dynamicIsland closure has no hardware to render on — keep
// both, iPhone still uses the island. All labels and station names arrive
// pre-localized from the app (in TripAttributes / ContentState), so this
// view does no localization itself.

// One @main bundle for the whole extension: the Live Activity
// (16.1+) plus the first/last-train home-screen widget. The
// entity-based AppIntent-configured variant and the temporary
// diagnostic widget were removed 2026-12-01 — on device the
// system never delivered the dynamic widget's timeline
// (eternal grey placeholder, confirmed with a fresh widget
// kind), while the static widget renders fine. Later that
// day the user asked for the station to be editable in the
// long-press「编辑小组件」panel, merged into the static
// widget ("在静态小组件加可编辑") as an AppIntentConfiguration
// form (single String parameter) on iOS 17+. On device
// (2026-12-02, build #240) that form was ALSO grey — the same
// configuration-intent reconstruction stall, timeline never
// delivered. So the widget is back to PURE
// StaticConfiguration on every OS version (2026-12-02):
// kind "FirstLastStaticWidget" unchanged, display name
// 首末班车. Station picking is the in-widget 上一站/下一站
// buttons only (iOS 17+); iOS 16 stays read-only.
//
// 2026-12-02 (user "你试试"): a SECOND first/last-train
// widget tries the legacy INIntent route instead —
// IntentConfiguration + SelectWidgetStation INIntent
// (FirstLastConfigurableWidget.swift, kind
// "FirstLastConfigurableWidget", display name
// 首末班车·可编辑）, whose long-press「编辑小组件」options are
// served by the separate WidgetIntents.appex INExtension
// handler. The INIntent mechanism predates AppIntents and
// does not share the reconstruction stall that greyed the
// AppIntentConfiguration form. IntentConfiguration is
// iOS 14+, so no availability branch is needed here (and
// none is allowed in the builder — see below).
//
// No `if #available` inside the bundle's builder closure:
// WidgetBundleBuilder implements neither buildEither nor
// buildLimitedAvailability, so control flow inside `body`
// fails to compile (CI #233). With a single static form
// there is no OS choice left to make here anyway.
// 2026-12-02 (user 「把第一组去掉，第二组不动」): the
// static widget duplicates the configurable one in the
// gallery, so its kind is unregistered — only the Live
// Activity and the INIntent configurable widget remain.
// FirstLastTrainWidget.swift stays compiled in (shared
// FirstLastTrainView / StaticWidgetStationStore /
// StaticStationStepIntent, still used by the configurable
// widget and the in-app 「设为小组件车站」 picker); only
// the bundle registration is gone. Already-added static
// widgets on the home screen will stop updating (expected).
@main
struct SubwayWidgets: WidgetBundle {
    var body: some Widget {
        LiveActivityWidget()
        FirstLastConfigurableWidget()
        NextTrainWidget()
        TransitCodeWidget()
    }
}

struct LiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TripAttributes.self) { context in
            TripLockScreenView(context: context)
        } dynamicIsland: { context in
            DynamicIsland {
                // Mockup layout (26H08, user sketch): origin badge
                // + name + 「起始站」 on the left, destination
                // badge + name + 「终到站」 on the right, next
                // stop along the bottom.
                // No centre region — leading/trailing hug the two
                // sides of the camera cutout, which is where the
                // sketch puts them.
                DynamicIslandExpandedRegion(.leading) {
                    TripIslandOrigin(context: context)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    TripIslandDestination(context: context)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    TripIslandBottom(context: context)
                }
            } compactLeading: {
                // Mockup compact: current segment's line badge.
                // Snug fixedSize so the pill hugs the badge instead
                // of taking a wide proposed width (26H08 lesson).
                if context.state.lineName.isEmpty {
                    Image(systemName: "tram.fill")
                        .font(.caption2)
                        .fixedSize()
                } else {
                    // B97 (user 2026-12-18): compact badge is
                    // a circle in the line colour, white text,
                    // first character only — the number for
                    // numbered lines (2号线 -> 2, 10号线 -> 10),
                    // the first character for named lines
                    // (昌平线 -> 昌). Same in every city.
                    TripCompactCircleBadge(
                        name: context.state.lineName,
                        hex: context.state.themeHex)
                        .fixedSize()
                }
            } compactTrailing: {
                // Mockup compact (riding): next station name. The
                // payload has no waiting/riding split and no
                // train-arrival countdown, so the riding form is
                // used throughout — never fabricate a countdown.
                // Single line, scales down instead of widening the
                // pill (same root cause as the old timer fix).
                if context.state.status == "arrived" {
                    Text(context.attributes.arrivedLabel)
                        .font(.caption2).fontWeight(.semibold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .allowsTightening(true)
                        .truncationMode(.tail)
                } else {
                    // C65: compact shows compactText —
                    // while awaiting a transfer that is
                    // the short 换乘 label, not the full
                    // pending line name nextStation
                    // carries for the lock screen /
                    // expanded island (it truncated to
                    // 「1号…」 in this narrow slot). Old
                    // states without compactText fall
                    // back to the label override while
                    // awaiting, else nextStation.
                    Text(context.state.compactText
                         ?? (context.state.awaitingBoarding == true
                             ? context.state.nextLabelOverride
                             : nil)
                         ?? context.state.nextStation)
                        .font(.caption2).fontWeight(.semibold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .allowsTightening(true)
                        .truncationMode(.tail)
                }
            } minimal: {
                if context.state.lineName.isEmpty {
                    Image(systemName: "tram.fill")
                } else {
                    TripCompactCircleBadge(
                        name: context.state.lineName,
                        hex: context.state.themeHex)
                }
            }
        }
    }
}

// MARK: - Helpers

func colorFromHex(_ hex: String) -> Color {
    var h = hex.trimmingCharacters(in: .whitespacesAndNewlines)
    if h.hasPrefix("#") { h.removeFirst() }
    guard h.count == 6, let v = Int(h, radix: 16) else { return Color.blue }
    let r = Double((v >> 16) & 0xFF) / 255
    let g = Double((v >> 8) & 0xFF) / 255
    let b = Double(v & 0xFF) / 255
    return Color(red: r, green: g, blue: b)
}

func stopsText(_ format: String, _ n: Int) -> String {
    return format.replacingOccurrences(of: "{n}", with: "\(n)")
}

/// Typographic width of `text` in the bold system font for
/// `style`, scaled by `factor` (plus a hair of slack for
/// font-metric drift between UIKit measuring and SwiftUI
/// rendering). Used as a layout floor: at exactly this width
/// the text renders in full at `factor` scale — it can shrink
/// to the floor but never below it, so it never truncates to
/// an ellipsis.
func textFloorWidth(_ text: String, style: UIFont.TextStyle, factor: CGFloat) -> CGFloat {
    let base = UIFont.preferredFont(forTextStyle: style)
    let font = base.fontDescriptor.withSymbolicTraits(.traitBold)
        .map { UIFont(descriptor: $0, size: 0) } ?? base
    let w = (text as NSString).size(withAttributes: [.font: font]).width
    return ceil(w * factor) + 2
}


/// Circular compact/minimal island badge (B97): line-colour
/// disc, white bold text, only the leading number for
/// numbered lines or the first character for named lines.
struct TripCompactCircleBadge: View {
    let name: String
    let hex: String

    private var shortText: String {
        let digits = name.prefix { $0.isNumber }
        if !digits.isEmpty { return String(digits) }
        return String(name.prefix(1))
    }

    var body: some View {
        Text(shortText)
            .font(.system(size: shortText.count > 1 ? 10 : 12,
                          weight: .bold, design: .rounded))
            .foregroundColor(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(width: 22, height: 22)
            .background(Circle().fill(colorFromHex(hex)))
    }
}

// Line badge in the official rectangular plate style (user
// 2026-12-01): the line's own colour, small corner radius
// (white border removed user 2026-12-02 「都不要」). The name arrives pre-localized ("2号线",
// "昌平线", "Capital Airport Express"…), so the whole string
// goes on the plate — no number splitting (island space).
// Text colour follows the plate luminance like the official
// plates (dark text on light line colours). Single line +
// fixedSize: the badge never wraps or squeezes its
// neighbours; long names are the caller's problem to scale.
struct TripLineBadge: View {
    let name: String
    let hex: String
    var font: Font = .caption
    // In tight rows (expanded island) the badge and the
    // station name next to it must BOTH stay fully readable:
    // whichever is longer scales down, neither may end in an
    // ellipsis. With squeezable on, the badge text scales
    // down to 0.45 but keeps a floor width — the measured
    // text width at 0.45 scale (see textFloorWidth) — so it
    // always renders in full, and the station name does the
    // yielding instead. History: fixedSize badge crushed
    // 「西单」 to one glyph (2026-12-02); then name-priority
    // crushed 「6号线」 to 「6…」 (2026-12-02, #245). The
    // floor is the middle ground. C65: 0.55 -> 0.45 with
    // the expanded-island tightening (Duo vertical island
    // is narrower; the old floor + headline name could
    // exceed the region and the system collapsed it).
    // Assumes the default .caption font (the only
    // squeezable call sites).
    var squeezable: Bool = false
    var body: some View {
        let plate = colorFromHex(hex)
        Text(name)
            .font(font).fontWeight(.bold)
            .foregroundColor(badgeTextColor(forPlateHex: hex))
            .lineLimit(1)
            .minimumScaleFactor(squeezable ? 0.45 : 1)
            .allowsTightening(squeezable)
            .truncationMode(.tail)
            .frame(minWidth: squeezable ? textFloorWidth(name, style: .caption1, factor: 0.45) : nil)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(plate)
            .clipShape(RoundedRectangle(cornerRadius: 2))
            .fixedSize(horizontal: !squeezable, vertical: true)
    }
}

/// Black text on light plates, white on dark (official plates
/// do the same, e.g. black on Line 13 yellow). Threshold on
/// relative luminance; unparseable hex falls back to white.
func badgeTextColor(forPlateHex hex: String) -> Color {
    var h = hex.trimmingCharacters(in: .whitespaces)
    if h.hasPrefix("#") { h = String(h.dropFirst()) }
    guard h.count == 6, let v = UInt32(h, radix: 16) else { return .white }
    let r = Double((v >> 16) & 0xff) / 255.0
    let g = Double((v >> 8) & 0xff) / 255.0
    let b = Double(v & 0xff) / 255.0
    let lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
    // Dark text = the official plates' dark navy (#0C2C54,
    // sampled from the user's reference image 2026-11-29).
    return lum > 0.6 ? Color(red: 12.0 / 255.0, green: 44.0 / 255.0, blue: 84.0 / 255.0) : .white
}

// MARK: - Lock Screen (banner)

struct TripLockScreenView: View {
    let context: ActivityViewContext<TripAttributes>
    var body: some View {
        // Same information structure as the expanded island
        // (26H08 mockup): origin badge + name + 「起始站」 on
        // the left, destination badge + name + 「终到站」 on
        // the right; next stop bottom-left, remaining stops
        // bottom-right. Badges: origin/destination from the
        // static attributes (first/last segment).
        let theme = colorFromHex(context.state.themeHex)
        let state = context.state
        let attrs = context.attributes
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 6) {
                if !attrs.originLineName.isEmpty {
                    TripLineBadge(name: attrs.originLineName, hex: attrs.originThemeHex, font: .caption2)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(attrs.fromName)
                        .font(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .allowsTightening(true)
                        .truncationMode(.tail)
                    Text(attrs.fromLabel)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text(attrs.toName)
                        .font(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .allowsTightening(true)
                        .truncationMode(.tail)
                    Text(attrs.toLabel)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                if !attrs.destLineName.isEmpty {
                    TripLineBadge(name: attrs.destLineName, hex: attrs.destThemeHex, font: .caption2)
                }
            }
            if state.status == "arrived" {
                Text(attrs.arrivedLabel)
                    .font(.subheadline).fontWeight(.semibold)
                    .foregroundColor(theme)
                    .lineLimit(1)
            } else {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(state.nextLabelOverride ?? attrs.nextLabel)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                        Text(state.nextStation)
                            .font(.subheadline).fontWeight(.semibold)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .allowsTightening(true)
                            .truncationMode(.tail)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 1) {
                        // Waiting countdown (trip start only): while
                        // the next train hasn't reached the origin
                        // station yet, count down to its estimated
                        // arrival; once it passes the slot reads
                        // 列车到站 (user 2026-12-16) until the next
                        // trip update clears it (boarded/advanced).
                        if let trainArrival = state.trainArrivalDate {
                            if Date() < trainArrival {
                                HStack(spacing: 4) {
                                    Text(attrs.remainLabel)
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                    Text(trainArrival, style: .timer)
                                        .font(.subheadline).fontWeight(.semibold)
                                        .monospacedDigit()
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.7)
                                }
                            } else {
                                Text(attrs.trainArrivedLabel ?? "即将发车")
                                    .font(.subheadline).fontWeight(.semibold)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                        }
                        Text(stopsText(attrs.stopsFormat, state.remainingStops))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
            }
        }
        .padding(12)
    }
}

// MARK: - Dynamic Island

// Expanded island, leading region (26H08 mockup): origin line
// badge + origin station name, 「起始站」 caption underneath.
// The badge is the FIRST segment's line (static attributes), so
// it stays put after a transfer. The name scales down on one
// line instead of overflowing the region (the old title's
// first-glyph clipping lesson: anchor leading, truncate tail).
struct TripIslandOrigin: View {
    let context: ActivityViewContext<TripAttributes>
    var body: some View {
        let attrs = context.attributes
        // C65 expanded tightening: subheadline name,
        // 4pt spacing, capped region height — the old
        // headline + badge floor could exceed the Duo
        // vertical island's expanded size and the
        // system collapsed the presentation.
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                if !attrs.originLineName.isEmpty {
                    TripLineBadge(name: attrs.originLineName, hex: attrs.originThemeHex,
                                  squeezable: true)
                }
                Text(attrs.fromName)
                    .font(.subheadline).fontWeight(.bold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .allowsTightening(true)
                    .truncationMode(.tail)
                    // No layoutPriority: the badge's floor
                    // width is guaranteed inside TripLineBadge
                    // (minWidth at 0.45 scale), so the name
                    // scales down into what remains instead of
                    // crushing the badge to an ellipsis (the
                    // old priority did exactly that to 「6号线」
                    // on the trailing side, #245).
            }
            Text(attrs.fromLabel)
                .font(.caption2)
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: 44,
               alignment: .topLeading)
        // Keep clear of the island's rounded left edge
        // (6/4 after the C65 tightening; 4/2 nicked the
        // badge corner on device, 8/6 was the old size).
        .padding(.leading, 6)
        .padding(.top, 4)
    }
}

// Expanded island, trailing region (26H08 mockup): destination
// station name + destination line badge, 「终到站」 caption
// underneath, right-aligned. The badge is the LAST segment's
// line (static attributes).
struct TripIslandDestination: View {
    let context: ActivityViewContext<TripAttributes>
    var body: some View {
        let attrs = context.attributes
        VStack(alignment: .trailing, spacing: 1) {
            HStack(spacing: 4) {
                Text(attrs.toName)
                    .font(.subheadline).fontWeight(.bold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .allowsTightening(true)
                    .truncationMode(.tail)
                    // Same as the origin side: no priority —
                    // the badge floor is guaranteed inside
                    // TripLineBadge, the name scales into the
                    // remaining width.
                if !attrs.destLineName.isEmpty {
                    TripLineBadge(name: attrs.destLineName, hex: attrs.destThemeHex,
                                  squeezable: true)
                }
            }
            Text(attrs.toLabel)
                .font(.caption2)
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: 44,
               alignment: .topTrailing)
        // Keep clear of the island's rounded right edge
        // (mirrors the leading region's 6/4 inset).
        .padding(.trailing, 6)
        .padding(.top, 4)
    }
}

struct TripIslandBottom: View {
    let context: ActivityViewContext<TripAttributes>
    var body: some View {
        let state = context.state
        let theme = colorFromHex(state.themeHex)
        // Progress from real data only: total stops (attributes)
        // minus remaining stops (state). If the total is missing
        // the bar is omitted rather than fabricated.
        let total = context.attributes.totalStops
        let fraction: Double? = total > 0
            ? min(1, max(0, Double(total - state.remainingStops) / Double(total)))
            : nil
        // Mockup bottom region (26H08): next stop bottom-left,
        // then the progress bar and stops row UNCHANGED below
        // (user: keep the existing bar, not the sketch's). The
        // remaining-time countdown was removed at the user's
        // request (2026-11-30); what came back is only the
        // waiting countdown — at trip start, while the next
        // train hasn't reached the origin station, the bottom
        // right counts down to its estimated arrival, then
        // reads 列车到站 once that time passes (2026-12-16),
        // until the next trip update clears it (boarded).
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(state.nextLabelOverride ?? context.attributes.nextLabel)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                    if state.status == "arrived" {
                        Text(context.attributes.arrivedLabel)
                            .font(.headline).fontWeight(.bold)
                            .foregroundColor(theme)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .allowsTightening(true)
                            .truncationMode(.tail)
                    } else {
                        Text(state.nextStation)
                            .font(.headline).fontWeight(.bold)
                            .lineLimit(1)
                            .minimumScaleFactor(0.55)
                            .allowsTightening(true)
                            .truncationMode(.tail)
                    }
                }
                Spacer()
                if state.status != "arrived",
                   let trainArrival = state.trainArrivalDate {
                    VStack(alignment: .trailing, spacing: 1) {
                        if Date() < trainArrival {
                            Text(context.attributes.remainLabel)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                            // Fixed 56pt trailing width (the old timer
                            // fix): the timer's ideal width otherwise
                            // squeezes the next-station name.
                            Text(trainArrival, style: .timer)
                                .font(.headline).fontWeight(.bold)
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                                .frame(width: 56, alignment: .trailing)
                        } else {
                            // Arrival minute: 列车到站 in the
                            // countdown slot (user 2026-12-16),
                            // until the next trip update clears it.
                            Text(context.attributes.trainArrivedLabel ?? "即将发车")
                                .font(.headline).fontWeight(.bold)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                                .allowsTightening(true)
                                .truncationMode(.tail)
                                .frame(width: 56, alignment: .trailing)
                        }
                    }
                }
            }
            if let fraction = fraction {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.25))
                        Capsule()
                            .fill(theme)
                            .frame(width: max(0, geo.size.width * CGFloat(fraction)))
                    }
                }
                .frame(height: 5)
            }
            HStack {
                Text(stopsText(context.attributes.stopsFormat, state.remainingStops))
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                Spacer()
                Text(context.attributes.tripLabel)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        // 26H08: device showed this last row hugging the island's
        // bottom rounded corner with a slight clipped look — give
        // it breathing room above the bottom edge. 6 was still too
        // tight on device (#207 screenshot), raised to 12, then
        // 14 for the large-card pass. C65 tightening (smaller
        // type above): back to 8 so the expanded island fits
        // the Duo vertical size without collapsing.
        .padding(.bottom, 8)
    }
}
