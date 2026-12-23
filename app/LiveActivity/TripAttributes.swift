import ActivityKit
import Foundation

// Shared Live Activity attributes (build 65). This file is compiled
// into BOTH the main app (so it can start/update the activity) and the
// widget extension (so it can render it). Keep it dependency-free apart
// from ActivityKit/Foundation so it builds in both targets.
// The app localizes all display labels and passes them in, so the
// widget never needs its own localization or App Groups.
struct TripAttributes: ActivityAttributes {
    // Fixed for the trip (set at start).
    var fromName: String
    var toName: String
    // Origin segment's line badge (26H08 island redesign): the
    // first ridden segment's line + colour, static for the trip —
    // the expanded island badges the origin station with it (the
    // current-segment badge lives in the state and moves at
    // transfers; the origin one must not).
    var originLineName: String
    var originThemeHex: String   // 6-digit hex, origin line colour
    // Destination segment's line badge (26H08): the destination
    // never changes mid-trip, so these are static attributes —
    // the lock-screen card badges the destination station with
    // the line that actually arrives there.
    var destLineName: String
    var destThemeHex: String   // 6-digit hex, destination line colour
    var totalStops: Int
    // Localized labels (the app fills these from its LANG table).
    var nextLabel: String      // e.g. "下一站" / "Next stop"
    var stopsFormat: String    // e.g. "还剩 {n} 站" / "{n} stops left"
    var tripLabel: String      // e.g. "行程" / "Trip"
    var arrivedLabel: String   // e.g. "已到达" / "Arrived"
    // Island redesign labels (26H08): small captions under the
    // origin/destination names and above the countdown.
    var fromLabel: String      // e.g. "起始站" / "Origin"
    var toLabel: String        // e.g. "终到站" / "Destination"
    var remainLabel: String    // e.g. "剩余" / "Remaining"
    // Shown in the waiting-countdown slot once the next train
    // reaches the origin station (user 2026-12-16: 列车到站,
    // not 0:00 / disappearing). Optional + default nil so an
    // activity started by an older build still decodes; the
    // widget falls back to 列车到站.
    var trainArrivedLabel: String? = nil

    struct ContentState: Codable, Hashable {
        var nextStation: String
        var remainingStops: Int
        var arrivalDate: Date
        var status: String   // "active" or "arrived"
        // Current segment's line badge (26H08): in the state, not the
        // attributes, so an update can switch it at a transfer.
        var lineName: String
        var themeHex: String   // 6-digit hex, current line colour
        // Estimated arrival of the next train at the ORIGIN
        // station, computed at trip start (real Beijing
        // full-table departure, else first-train + grid
        // estimate). The island/lock screen show a countdown
        // to it while the user is still waiting to board, then
        // 列车到站 in the countdown slot once it passes, until
        // the next trip update clears it (boarded/advanced).
        // Optional + default nil: states encoded before this
        // field existed decode as nil (no countdown).
        var trainArrivalDate: Date? = nil
        // Label override for the next-station slot: while the
        // trip pauses at a transfer awaiting 确认上车
        // (2026-12-09) the label reads 换乘 and nextStation
        // carries the pending line name; nil = attributes'
        // nextLabel （下一站）.
        var nextLabelOverride: String? = nil
        // C65: awaiting-boarding flag + short compact
        // island text. While awaiting, nextStation
        // carries the full pending line name (lock
        // screen / expanded island), which truncates
        // in the narrow compact pill (「1号…」);
        // compactText is the short label （换乘 etc.)
        // the compact trailing slot shows instead.
        // Optional + default nil so states encoded
        // before these fields existed still decode;
        // the widget then falls back to nextStation.
        var awaitingBoarding: Bool? = nil
        var compactText: String? = nil
    }
}
