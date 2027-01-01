import Foundation

// MARK: - TransferData (native Transfer page, 26H08)
//
// Data layer for the native SwiftUI transfer page. Loads the SAME
// files the web transfer page uses, bundled by build.sh section 3c:
//   transfer/<city>/routes.json      (lines + edges)
//   transfer/<city>/stations.json    (n/py/ini/x/y/en)
//   transfer/<city>/transfers.json   (virtual-transfer pairs)
//   transfer/bj/transfer-dist.json   (per-pair metres)
//   transfer/bj/transfer-carriage.json
//   transfer/bj/transfer-doors.json
//   transfer/bj/vt-exits.json
//   timetable/<city>.json            (already bundled, section 3b)
//   latlng/latlng-<city>.json        (already bundled, section 3b)
//
// Line iteration order matters (stationLines / sortByLineOrder walk
// the lines in JSON insertion order, exactly like the web's
// `for (var k in R.lines)`), and JSONSerialization does not preserve
// it — hence the small order-preserving parser below.

// MARK: Ordered JSON value

enum TransferJSON {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([TransferJSON])
    case object([(String, TransferJSON)])

    subscript(key: String) -> TransferJSON? {
        guard case .object(let pairs) = self else { return nil }
        var found: TransferJSON?
        for (k, v) in pairs where k == key { found = v }
        return found
    }
    var str: String? { if case .string(let s) = self { return s }; return nil }
    var num: Double? { if case .number(let n) = self { return n }; return nil }
    var int: Int? { if case .number(let n) = self { return Int(n) }; return nil }
    var bool: Bool? { if case .bool(let b) = self { return b }; return nil }
    var arr: [TransferJSON]? { if case .array(let a) = self { return a }; return nil }
    var obj: [(String, TransferJSON)]? { if case .object(let o) = self { return o }; return nil }
    var isNull: Bool { if case .null = self { return true }; return false }

    /// JS truthiness for the shapes used in the data files.
    var truthy: Bool {
        switch self {
        case .null: return false
        case .bool(let b): return b
        case .number(let n): return n != 0
        case .string(let s): return !s.isEmpty
        case .array, .object: return true
        }
    }

    static func parse(_ data: Data) -> TransferJSON? {
        var p = Parser(bytes: [UInt8](data))
        p.skipWS()
        guard let v = p.value() else { return nil }
        p.skipWS()
        return p.atEnd ? v : nil
    }

    private struct Parser {
        let bytes: [UInt8]
        var i = 0
        var atEnd: Bool { i >= bytes.count }
        mutating func skipWS() {
            while i < bytes.count, bytes[i] == 0x20 || bytes[i] == 0x09 || bytes[i] == 0x0A || bytes[i] == 0x0D { i += 1 }
        }
        mutating func value() -> TransferJSON? {
            guard i < bytes.count else { return nil }
            switch bytes[i] {
            case 0x7B: return object()
            case 0x5B: return array()
            case 0x22: return string().map { TransferJSON.string($0) }
            case 0x74: return literal("true", .bool(true))
            case 0x66: return literal("false", .bool(false))
            case 0x6E: return literal("null", .null)
            default: return number()
            }
        }
        mutating func literal(_ s: String, _ v: TransferJSON) -> TransferJSON? {
            let sb = [UInt8](s.utf8)
            guard i + sb.count <= bytes.count, Array(bytes[i..<(i + sb.count)]) == sb else { return nil }
            i += sb.count
            return v
        }
        mutating func object() -> TransferJSON? {
            i += 1 // {
            var pairs: [(String, TransferJSON)] = []
            skipWS()
            if i < bytes.count, bytes[i] == 0x7D { i += 1; return .object(pairs) }
            while true {
                skipWS()
                guard let k = string() else { return nil }
                skipWS()
                guard i < bytes.count, bytes[i] == 0x3A else { return nil }
                i += 1
                skipWS()
                guard let v = value() else { return nil }
                pairs.append((k, v))
                skipWS()
                guard i < bytes.count else { return nil }
                if bytes[i] == 0x2C { i += 1; continue }
                if bytes[i] == 0x7D { i += 1; return .object(pairs) }
                return nil
            }
        }
        mutating func array() -> TransferJSON? {
            i += 1 // [
            var items: [TransferJSON] = []
            skipWS()
            if i < bytes.count, bytes[i] == 0x5D { i += 1; return .array(items) }
            while true {
                skipWS()
                guard let v = value() else { return nil }
                items.append(v)
                skipWS()
                guard i < bytes.count else { return nil }
                if bytes[i] == 0x2C { i += 1; continue }
                if bytes[i] == 0x5D { i += 1; return .array(items) }
                return nil
            }
        }
        mutating func string() -> String? {
            guard i < bytes.count, bytes[i] == 0x22 else { return nil }
            i += 1
            var out = ""
            while i < bytes.count {
                let c = bytes[i]
                if c == 0x22 { i += 1; return out }
                if c == 0x5C {
                    i += 1
                    guard i < bytes.count else { return nil }
                    switch bytes[i] {
                    case 0x22: out.append("\"")
                    case 0x5C: out.append("\\")
                    case 0x2F: out.append("/")
                    case 0x62: out.append("\u{08}")
                    case 0x66: out.append("\u{0C}")
                    case 0x6E: out.append("\n")
                    case 0x72: out.append("\r")
                    case 0x74: out.append("\t")
                    case 0x75:
                        guard let scalar = unicodeEscape() else { return nil }
                        out.unicodeScalars.append(scalar)
                        continue
                    default: return nil
                    }
                    i += 1
                    continue
                }
                // Copy one UTF-8 sequence verbatim.
                let len: Int
                if c < 0x80 { len = 1 } else if c < 0xE0 { len = 2 } else if c < 0xF0 { len = 3 } else { len = 4 }
                guard i + len <= bytes.count else { return nil }
                out += String(decoding: bytes[i..<(i + len)], as: UTF8.self)
                i += len
            }
            return nil
        }
        mutating func unicodeEscape() -> Unicode.Scalar? {
            // bytes[i] == 'u'
            guard let hi = hex4(at: i + 1) else { return nil }
            i += 5
            if hi >= 0xD800, hi <= 0xDBFF {
                // Surrogate pair: expect \uXXXX low.
                guard i + 1 < bytes.count, bytes[i] == 0x5C, bytes[i + 1] == 0x75,
                      let lo = hex4(at: i + 2), lo >= 0xDC00, lo <= 0xDFFF else { return nil }
                i += 6
                let v = 0x10000 + ((hi - 0xD800) << 10) + (lo - 0xDC00)
                return Unicode.Scalar(v)
            }
            return Unicode.Scalar(hi)
        }
        func hex4(at start: Int) -> UInt32? {
            guard start + 4 <= bytes.count else { return nil }
            var v: UInt32 = 0
            for k in 0..<4 {
                let c = bytes[start + k]
                v <<= 4
                switch c {
                case 0x30...0x39: v |= UInt32(c - 0x30)
                case 0x41...0x46: v |= UInt32(c - 0x41 + 10)
                case 0x61...0x66: v |= UInt32(c - 0x61 + 10)
                default: return nil
                }
            }
            return v
        }
        mutating func number() -> TransferJSON? {
            let start = i
            while i < bytes.count {
                let c = bytes[i]
                if (c >= 0x30 && c <= 0x39) || c == 0x2D || c == 0x2B || c == 0x2E || c == 0x65 || c == 0x45 { i += 1 } else { break }
            }
            guard i > start, let n = Double(String(decoding: bytes[start..<i], as: UTF8.self)) else { return nil }
            return .number(n)
        }
    }
}

// MARK: Models

struct TransferStationAlias: Equatable {
    var n: String
    var py: String
    var ini: String
    var en: String
}

struct TransferStation: Equatable {
    var n: String
    var py: String
    var ini: String
    var x: Double
    var y: Double
    var en: String
    var lat: Double?
    var lng: Double?
    /// Underlying search-only names (e.g. 通州北关 also answers to
    /// 运河商务区 / Canal Business District); `n` stays the
    /// displayed station name everywhere.
    var aliases: [TransferStationAlias] = []

    func matchesAlias(_ q: String) -> Bool {
        aliases.contains {
            $0.n.contains(q) || transferToHant($0.n).contains(q)
                || $0.py.contains(q) || $0.ini.contains(q)
                || $0.en.lowercased().contains(q)
        }
    }
}

struct TransferLine {
    var key: String
    var name: String
    var color: String
    var stations: [String]
    var loop: Bool
    /// 试乘中 (trial rides, not formally opened — Xiamen Lines 4/6,
    /// user 2026-12-05): display-only tag appended by lineName.
    var trial: Bool = false
}

/// transfers.json entry (virtual / out-of-gate transfer registry).
struct TransferInfo {
    var lines: [String] = []
    var other: String?
    var otherLines: [String] = []
    var dist: String?
    var note: String?
    var routable: Bool = true
    var walkMin: Int?
    var pairs: [[String]]?
    var corridor: Bool = false
}

/// Per-pair transfer estimate shape {min, dist, nc?, out?}.
/// Retained for the user-supplied 复兴门 tidal override; no
/// bundled per-pair estimate table is loaded (2026-12-10).
struct TransferEst {
    var min: Int?
    var dist: Int?
    var nc: Bool = false
    var out: Bool = false
}

struct TimetableDir {
    var dir: String
    var first: String?
    var last: String?
    /// Dual first-train sets where the operator publishes
    /// separate weekday / weekend-holiday firsts with one
    /// shared last (石家庄1号线 from 2026-12-26, C73).
    /// `first` carries today's resolved set; both raw sets
    /// stay for the labelled display. Nil elsewhere.
    var firstWeekday: String? = nil
    var firstWeekendHoliday: String? = nil

    /// First-train display text: both labelled sets when
    /// they differ, the single resolved first otherwise.
    func firstText(_ t: (String) -> String) -> String {
        if let wd = firstWeekday, let wh = firstWeekendHoliday,
           wd != wh {
            return "\(t("tt.firstWeekday")) \(wd) · "
                + "\(t("tt.firstWeekendHoliday")) \(wh)"
        }
        return "\(t("tt.first")) \(first ?? "—")"
    }
    /// Short-turn (区间车) terminus + its last departure, where
    /// published (e.g. Line 18 eastbound to 霍营东). Display +
    /// operating-hours only; the full-train last stays `last`.
    var shortDir: String? = nil
    var shortLast: String? = nil
    /// Synthesised for a construction-map inserted station
    /// （红庙 on 14号线） by averaging its two operating
    /// neighbours — display must label it 预估.
    var estimated: Bool = false
}

/// One direction's full-day departures (Beijing only,
/// timetable/bj-full.json, harvested 2026-12-01 from the
/// official bjsubway.com timetable images). Minutes since
/// 00:00 (0..1439; after-midnight trains keep their small
/// minute — service-day logic rolls them past 1440). The
/// short* sets are the subset flagged 区间车 in the source.
/// First/last DISPLAY still comes from TimetableDir above;
/// this only feeds next-train / full-day displays.
struct FullDirTimes {
    var weekday: [Int] = []
    var weekend: [Int] = []
    /// 26D19: statutory-holiday table (bj-full "h"), only
    /// Beijing 22号线 publishes one (京投官网节日表
    /// 2027-01-01). Empty elsewhere — holiday judgement
    /// falls back to the weekday/weekend rule.
    var holiday: [Int] = []
    var shortWeekday: Set<Int> = []
    var shortWeekend: Set<Int> = []
    var shortHoliday: Set<Int> = []
    /// Short-route terminus per departure minute (from the
    /// source images' colour legend); only where read
    /// confidently, otherwise the minute is absent.
    var terminusWeekday: [Int: String] = [:]
    var terminusWeekend: [Int: String] = [:]
    var terminusHoliday: [Int: String] = [:]
    /// Colour legend for display: (hex "#RRGGBB", terminus).
    var legend: [(color: String, terminus: String)] = []
    /// B62: per-day legends (bj-full lgw/lge). nil = field
    /// absent (fall back to legend); [] = that day truly has
    /// no legend. Line 7 swaps colours between weekday and
    /// weekend posters, so one shared legend cannot be right.
    var legendWeekday: [(color: String, terminus: String)]? = nil
    var legendWeekend: [(color: String, terminus: String)]? = nil
    var legendHoliday: [(color: String, terminus: String)]? = nil
    /// Express （快车/通过不停车） pattern text per departure
    /// minute (bj-full xw/xe; Beijing 6号线 hollow rings,
    /// 2026-12-17). Empty where the source has no express.
    var expressWeekday: [Int: String] = [:]
    var expressWeekend: [Int: String] = [:]
    /// Express colour legend (hex, pattern text), bj-full xl.
    var expressLegend: [(color: String, terminus: String)] = []
    /// Origin marks per departure minute (bj-full ow/oe):
    /// official legend text verbatim, e.g. 四惠站始发空车 /
    /// 列车始发站为珠市口站 / 始发站：霍营站，终点站：西直门站.
    var originWeekday: [Int: String] = [:]
    var originWeekend: [Int: String] = [:]
    /// Origin colour legend (hex, official text), bj-full ol.
    var originLegend: [(color: String, terminus: String)] = []
    /// B62: per-day origin legends (bj-full olw/ole), same
    /// nil-vs-empty rule as legendWeekday/legendWeekend.
    var originLegendWeekday: [(color: String, terminus: String)]? = nil
    var originLegendWeekend: [(color: String, terminus: String)]? = nil
    /// Temporary-dwell marks per departure minute (bj-full
    /// dw/de; 6号线), official text verbatim. B96: shown as
    /// square Liquid Glass, not the poster's dashed box.
    var dwellWeekday: [Int: String] = [:]
    var dwellWeekend: [Int: String] = [:]
    /// Dwell colour legend (hex, official text), bj-full dl.
    var dwellLegend: [(color: String, terminus: String)] = []
    /// Derived minute grid, not operator-published
    /// (bj-full "est": 1 — 22号线推算版 2026-12-23).
    /// Every display of these minutes labels 预估.
    var estimated: Bool = false
}

/// One official headway period for Shanghai (timetable/
/// sh-headway.json, transcribed 2026-12-01 from the official
/// shmetro.com timetable pages). Times are service-day
/// minutes (04:00 = 240 ... 28:00 = 1680); `hw` is minutes
/// between trains, `hwDir` overrides per app direction name
/// where the page publishes directional headways.
struct ShHeadwayPeriod {
    var from: Int
    var to: Int
    var hw: Double
    var hwDir: [String: Double] = [:]
}

/// One line segment's period tables by day set:
/// "wd" Mon-Fri (Mon-Thu when "fri" exists), "fri", "we"
/// Sat/Sun, "ext" Fri/Sat extended-operation window.
/// `from`/`to` are the segment's endpoint station names
/// (for the station page's official-headway table label).
struct ShHeadwaySegment {
    var from: String = ""
    var to: String = ""
    var periods: [String: [ShHeadwayPeriod]] = [:]
}

struct ShHeadwayLine {
    var segments: [ShHeadwaySegment] = []
    var stationSeg: [String: Int] = [:]
}

/// One short-turn direction's first/last at a station
/// (sh-headway.json shortDirs; the short terminus is the
/// dictionary key above this). `deps` carries the fixed
/// 定点班车 departures where published instead of first/last;
/// `lastExt` is a Fri/Sat extended-operation last.
struct ShShortDir {
    var first: String?
    var last: String?
    var lastExt: String?
    var deps: [String] = []
}

struct VtExit {
    var fromStation: String
    var toStation: String
    var fromLine: String
    var toLine: String
    var exit: String
    var entrance: String
}

final class TransferCityData {
    let city: String
    var stations: [TransferStation] = []
    var stationByName: [String: TransferStation] = [:]
    var lines: [String: TransferLine] = [:]
    var lineOrder: [String] = []
    var edges: [(String, String, String)] = []
    var transfers: [String: TransferInfo] = [:]
    var transferOrder: [String] = []   // transfers.json key order (JS `for k in T`)
    var timetable: [String: [String: [TimetableDir]]] = [:]
    /// Full-day departures by station/line/app-direction
    /// (timetable/<city>-full.json); empty for cities without
    /// a harvested full table.
    var fullTimetable: [String: [String: [String: FullDirTimes]]] = [:]
    /// Shanghai official period headways by line key
    /// (timetable/sh-headway.json); empty for other cities.
    /// Feeds next-train ESTIMATES only (still labelled as such).
    var shHeadway: [String: ShHeadwayLine] = [:]
    /// Shanghai Fri/Sat extended last trains by line key ->
    /// station -> app direction -> "HH:mm" (sh-headway.json
    /// lastExt; sh.json keeps the standard Sun–Thu lasts).
    var shLastExt: [String: [String: [String: String]]] = [:]
    /// Shanghai short-turn direction first/last by line key ->
    /// short terminus -> station (sh-headway.json shortDirs).
    var shShortDirs: [String: [String: [String: ShShortDir]]] = [:]
    /// Shanghai Line 16 express (direct) departures by day
    /// group ("g1"/"g2") -> app direction -> station ->
    /// ["HH:mm", ...] (sh-headway.json express16) — the only
    /// official per-train table Shanghai publishes.
    var shExpress16: [String: [String: [String: [String]]]] = [:]
    // Beijing-only registries (nil elsewhere).
    /// Always nil since 2026-12-10: the former per-pair
    /// transfer-time estimate table is no longer bundled or
    /// loaded. Kept so callers optional-chain to their
    /// fallbacks (flat 5-minute transfer, transfers.json
    /// walkMin, measured transfer-dist) instead of crashing
    /// or fabricating a per-pair figure.
    var bjTransferTimes: [String: [String: TransferEst]]?
    var bjTransferDist: [String: [String: Int]]?
    /// Beijing transfer form + estimated walk seconds per
    /// directed pair (web/transfer-form-bj.json, user-supplied
    /// 2026-12-12; display only, no source shown in-app).
    var bjTransferForm: [String: [String: BjTransferForm]]?
    /// Beijing official inter-station distances (bjmoa.cn
    /// 路网车站站间距信息， harvested 2026-12-02;
    /// distances/bj.json): line key -> "A|B" -> metres.
    var bjDistances: [String: [String: Int]]?
    var bjCarriage: TransferJSON?
    var bjDoors: TransferJSON?
    var bjVtExits: [VtExit] = []
    /// 房山线↔9号线 cross-line (through) departures, weekday
    /// only (timetable/bj-through-fs9.json, generated by
    /// web/gen_through_fs9.py from the official-site images):
    /// "FS>9"/"9>FS" -> station -> 9 index-aligned minutes
    /// (-1 = unpaired at that station, harvest gap).
    var bjThroughFS9: [String: [String: [Int]]]?
    /// Restroom nearest-door table (web/restroom-doors-bj.json,
    /// harvested 2026-12-06; only "high" confidence is shown).
    var bjRestroom: TransferJSON?
    /// Stations that exist only in the construction
    /// search copy (C72 merged extension/new-line
    /// stations): set by ConstructionMap48
    /// .augmentedForSearch, empty in operating and
    /// routing data. Guards use it so a stale augmented
    /// engine never leaks them once construction search
    /// closes, even though merged stations now sit in
    /// operating lines' sequences.
    var constructionOnlyStations: Set<String> = []
    init(city: String) { self.city = city }
}

struct BjTransferForm {
    var form: String
    /// Estimated walk seconds; 0 = not in the data (the
    /// form is known, the time is not — display omits it
    /// rather than inventing a figure).
    var sec: Int
    /// Transfer explanation （换乘说明）: tidal windows, hub
    /// routing, virtual-transfer walking route / billing.
    /// Chinese only, like the door-guide tips; no source
    /// is shown in-app.
    var note: String?
    /// Shanghai distance wording: measured values read
    /// 约…, interval estimates read 估算…–…米.
    var distText: String?
    /// Shanghai time wording, same 约 / 估算 convention.
    var timeText: String?
    /// True when distText is an interval estimate (the
    /// dist table then holds its midpoint, marked 含预估
    /// in walking totals).
    var est: Bool = false
}

// MARK: Loader

enum TransferDataLoader {
    /// Resolves a bundle-relative path ("transfer/bj/routes.json")
    /// to a file URL. The app uses Bundle.main; the offline engine
    /// test points it at a staged directory tree.
    static var urlForPath: (String) -> URL? = { path in
        let ns = path as NSString
        let dir = ns.deletingLastPathComponent
        let file = ns.lastPathComponent as NSString
        return Bundle.main.url(forResource: file.deletingPathExtension,
                               withExtension: file.pathExtension,
                               subdirectory: dir.isEmpty ? nil : dir)
    }

    private static func loadJSON(_ path: String) -> TransferJSON? {
        guard let url = urlForPath(path), let data = try? Data(contentsOf: url) else { return nil }
        return TransferJSON.parse(data)
    }

    static func loadCity(_ city: String) -> TransferCityData? {
        guard let routes = loadJSON("transfer/\(city)/routes.json"),
              let stationsJSON = loadJSON("transfer/\(city)/stations.json") else { return nil }
        let d = TransferCityData(city: city)

        // stations.json + lat/lng merge (web does the same at load).
        var latlng: [String: (Double, Double)] = [:]
        if let ll = loadJSON("latlng/latlng-\(city).json"), let pairs = ll.obj {
            for (name, v) in pairs {
                if let a = v.arr, a.count >= 2, let la = a[0].num, let lo = a[1].num {
                    latlng[name] = (la, lo)
                }
            }
        }
        for sj in stationsJSON.arr ?? [] {
            guard let n = sj["n"]?.str else { continue }
            var st = TransferStation(
                n: n,
                py: sj["py"]?.str ?? "",
                ini: sj["ini"]?.str ?? "",
                x: sj["x"]?.num ?? 0,
                y: sj["y"]?.num ?? 0,
                en: sj["en"]?.str ?? "",
                lat: nil, lng: nil,
                aliases: (sj["aliases"]?.arr ?? []).compactMap { aj in
                    guard let an = aj["n"]?.str else { return nil }
                    return TransferStationAlias(
                        n: an,
                        py: aj["py"]?.str ?? "",
                        ini: aj["ini"]?.str ?? "",
                        en: aj["en"]?.str ?? "")
                })
            if let p = latlng[n] { st.lat = p.0; st.lng = p.1 }
            d.stations.append(st)
            if d.stationByName[n] == nil { d.stationByName[n] = st }
        }

        // routes.json: lines in JSON order + edges.
        if let linesObj = routes["lines"]?.obj {
            for (key, lv) in linesObj {
                let line = TransferLine(
                    key: key,
                    name: lv["name"]?.str ?? key,
                    color: lv["color"]?.str ?? "",
                    stations: (lv["stations"]?.arr ?? []).compactMap { $0.str },
                    loop: lv["loop"]?.bool ?? false,
                    trial: lv["trial"]?.bool ?? false)
                d.lines[key] = line
                d.lineOrder.append(key)
            }
        }
        for e in routes["edges"]?.arr ?? [] {
            if let a = e.arr, a.count >= 3, let x = a[0].str, let y = a[1].str, let l = a[2].str {
                d.edges.append((x, y, l))
            }
        }

        // transfers.json (absent in 6 cities — the web tolerates {}).
        if let tj = loadJSON("transfer/\(city)/transfers.json"), let pairs = tj.obj {
            for (name, v) in pairs {
                var info = TransferInfo()
                info.lines = (v["lines"]?.arr ?? []).compactMap { $0.str }
                info.other = v["other"]?.str
                info.otherLines = (v["otherLines"]?.arr ?? []).compactMap { $0.str }
                info.dist = v["dist"]?.str
                info.note = v["note"]?.str
                if let r = v["routable"]?.bool { info.routable = r }
                info.walkMin = v["walkMin"]?.int
                if let ps = v["pairs"]?.arr {
                    info.pairs = ps.map { ($0.arr ?? []).compactMap { $0.str } }
                }
                info.corridor = v["corridor"]?.truthy ?? false
                d.transfers[name] = info
                d.transferOrder.append(name)
            }
        }

        // timetable/<city>.json
        if let tt = loadJSON("timetable/\(city).json"), let pairs = tt.obj {
            for (name, lv) in pairs {
                var byLine: [String: [TimetableDir]] = [:]
                for (line, dirs) in lv.obj ?? [] {
                    byLine[line] = (dirs.arr ?? []).map {
                        TimetableDir(dir: $0["dir"]?.str ?? "",
                                     first: $0["first"]?.str,
                                     last: $0["last"]?.str,
                                     firstWeekday: $0["firstWeekday"]?.str,
                                     firstWeekendHoliday: $0["firstWeekendHoliday"]?.str,
                                     shortDir: $0["shortDir"]?.str,
                                     shortLast: $0["shortLast"]?.str,
                                     estimated: $0["est"]?.truthy ?? false)
                    }
                }
                d.timetable[name] = byLine
            }
        }

        // Full-day timetable (timetable/<city>-full.json;
        // Beijing's is generated by web/convert_bj_full.py from
        // the official harvest). Only cities with a harvested
        // file have one — loadJSON returns nil otherwise.
        // Directions are keyed by the app's own timetable
        // direction names, so lookups line up with
        // TimetableDir.dir.
        if let ft = loadJSON("timetable/\(city)-full.json"), let pairs = ft.obj {
            for (name, lv) in pairs {
                var byLine: [String: [String: FullDirTimes]] = [:]
                for (line, dv) in lv.obj ?? [] {
                    var byDir: [String: FullDirTimes] = [:]
                    for (dir, tv) in dv.obj ?? [] {
                        func mins(_ k: String) -> [Int] {
                            (tv[k]?.arr ?? []).compactMap { $0.int }
                        }
                        func terms(_ k: String) -> [Int: String] {
                            var out: [Int: String] = [:]
                            for (mk, mv) in tv[k]?.obj ?? [] {
                                if let m = Int(mk), let t = mv.str { out[m] = t }
                            }
                            return out
                        }
                        var legend: [(color: String, terminus: String)] = []
                        for item in tv["lg"]?.arr ?? [] {
                            if let c = item["c"]?.str, let t = item["t"]?.str {
                                legend.append((color: c, terminus: t))
                            }
                        }
                        func legendOf(_ k: String) -> [(color: String, terminus: String)] {
                            var out: [(color: String, terminus: String)] = []
                            for item in tv[k]?.arr ?? [] {
                                if let c = item["c"]?.str, let t = item["t"]?.str {
                                    out.append((color: c, terminus: t))
                                }
                            }
                            return out
                        }
                        // B62: optional per-day legend; nil
                        // when the key is absent, [] when the
                        // poster day truly has no legend.
                        func legendOpt(_ k: String)
                            -> [(color: String, terminus: String)]? {
                            guard tv[k] != nil else { return nil }
                            return legendOf(k)
                        }
                        let expressLegend = legendOf("xl")
                        byDir[dir] = FullDirTimes(
                            weekday: mins("w"), weekend: mins("e"),
                            holiday: mins("h"),
                            shortWeekday: Set(mins("sw")),
                            shortWeekend: Set(mins("se")),
                            shortHoliday: Set(mins("sh")),
                            terminusWeekday: terms("tw"),
                            terminusWeekend: terms("te"),
                            terminusHoliday: terms("th"),
                            legend: legend,
                            legendWeekday: legendOpt("lgw"),
                            legendWeekend: legendOpt("lge"),
                            legendHoliday: legendOpt("lgh"),
                            expressWeekday: terms("xw"),
                            expressWeekend: terms("xe"),
                            expressLegend: expressLegend,
                            originWeekday: terms("ow"),
                            originWeekend: terms("oe"),
                            originLegend: legendOf("ol"),
                            originLegendWeekday: legendOpt("olw"),
                            originLegendWeekend: legendOpt("ole"),
                            dwellWeekday: terms("dw"),
                            dwellWeekend: terms("de"),
                            dwellLegend: legendOf("dl"),
                            estimated: tv["est"]?.truthy ?? false)
                    }
                    byLine[line] = byDir
                }
                d.fullTimetable[name] = byLine
            }
        }

        // Shanghai official period headways (timetable/
        // sh-headway.json, generated by web/convert_sh.py from
        // the 2026-12-01 official-site transcription): the
        // "lines" headway tables, the Fri/Sat extended lasts
        // (lastExt), the short-turn direction columns
        // (shortDirs) and Line 16's express departures
        // (express16) — all four wired since 2026-12-06.
        if city == "sh", let hw = loadJSON("timetable/sh-headway.json") {
            if let linesObj = hw["lines"]?.obj {
            for (lineKey, lv) in linesObj {
                var hl = ShHeadwayLine()
                for segv in lv["segments"]?.arr ?? [] {
                    var seg = ShHeadwaySegment()
                    seg.from = segv["from"]?.str ?? ""
                    seg.to = segv["to"]?.str ?? ""
                    for (dayset, plist) in segv["periods"]?.obj ?? [] {
                        var periods: [ShHeadwayPeriod] = []
                        for pv in plist.arr ?? [] {
                            guard let a = pv.arr, a.count >= 3,
                                  let f = a[0].int, let t = a[1].int,
                                  let h = a[2].num else { continue }
                            var per = ShHeadwayPeriod(from: f, to: t, hw: h)
                            if a.count >= 4, let dm = a[3].obj {
                                for (dk, dv) in dm {
                                    if let v = dv.num { per.hwDir[dk] = v }
                                }
                            }
                            periods.append(per)
                        }
                        seg.periods[dayset] = periods
                    }
                    hl.segments.append(seg)
                }
                for (st, sv) in lv["stationSeg"]?.obj ?? [] {
                    if let i = sv.int { hl.stationSeg[st] = i }
                }
                d.shHeadway[lineKey] = hl
            }
            }
            // Fri/Sat extended last trains (lastExt):
            // line -> station -> app direction -> "HH:mm".
            for (lineKey, lv) in hw["lastExt"]?.obj ?? [] {
                var byStation: [String: [String: String]] = [:]
                for (st, dv) in lv.obj ?? [] {
                    var byDir: [String: String] = [:]
                    for (dir, tv) in dv.obj ?? [] {
                        if let t = tv.str { byDir[dir] = t }
                    }
                    if !byDir.isEmpty { byStation[st] = byDir }
                }
                if !byStation.isEmpty { d.shLastExt[lineKey] = byStation }
            }
            // Short-turn direction columns (shortDirs):
            // line -> short terminus -> station -> first/last.
            for (lineKey, lv) in hw["shortDirs"]?.obj ?? [] {
                var byTerm: [String: [String: ShShortDir]] = [:]
                for (term, sv) in lv.obj ?? [] {
                    var byStation: [String: ShShortDir] = [:]
                    for (st, vv) in sv.obj ?? [] {
                        var sd = ShShortDir()
                        sd.first = vv["first"]?.str
                        sd.last = vv["last"]?.str
                        sd.lastExt = vv["lastExt"]?.str
                        sd.deps = (vv["deps"]?.arr ?? []).compactMap { $0.str }
                        byStation[st] = sd
                    }
                    if !byStation.isEmpty { byTerm[term] = byStation }
                }
                if !byTerm.isEmpty { d.shShortDirs[lineKey] = byTerm }
            }
            // Line 16 express departures (express16):
            // day group -> app direction -> station -> times.
            for (grp, gv) in hw["express16"]?.obj ?? [] {
                var byDir: [String: [String: [String]]] = [:]
                for (dir, sv) in gv.obj ?? [] {
                    var byStation: [String: [String]] = [:]
                    for (st, tv) in sv.obj ?? [] {
                        byStation[st] = (tv.arr ?? []).compactMap { $0.str }
                    }
                    byDir[dir] = byStation
                }
                d.shExpress16[grp] = byDir
            }
        }

        if city == "bj" || city == "sh" {
            // Shanghai transfer form/dist (2026-12-13 user docx):
            // per-station form + estimated distance/time, display
            // only, no source shown. Beijing-only tables below
            // (carriage/doors/restroom/through/vt/distances)
            // stay explicitly bj-gated below.
            // bjTransferTimes intentionally stays nil: the former
            // per-pair estimate table is not bundled or loaded
            // (2026-12-10). Callers fall back to the generic
            // 5-minute transfer / transfers.json walkMin /
            // measured transfer-dist; nothing is fabricated.
            if let dj = loadJSON("transfer/\(city)/transfer-dist.json"), let pairs = dj.obj {
                var out: [String: [String: Int]] = [:]
                for (name, pv) in pairs {
                    var m: [String: Int] = [:]
                    for (pair, mv) in pv.obj ?? [] { if let n = mv.int { m[pair] = n } }
                    out[name] = m
                }
                d.bjTransferDist = out
            }
            if city == "bj", let dj = loadJSON("distances/bj.json"), let pairs = dj.obj {
                var out: [String: [String: Int]] = [:]
                for (lineKey, pv) in pairs {
                    var m: [String: Int] = [:]
                    for (pair, mv) in pv.obj ?? [] { if let n = mv.int { m[pair] = n } }
                    out[lineKey] = m
                }
                d.bjDistances = out
            }
            if let fj = loadJSON("transfer/\(city)/transfer-form.json"), let pairs = fj.obj {
                var out: [String: [String: BjTransferForm]] = [:]
                for (name, pv) in pairs {
                    var m: [String: BjTransferForm] = [:]
                    for (pair, mv) in pv.obj ?? [] {
                        if let f = mv["form"]?.str {
                            m[pair] = BjTransferForm(
                                form: f, sec: mv["sec"]?.int ?? 0,
                                note: mv["note"]?.str,
                                distText: mv["distText"]?.str,
                                timeText: mv["timeText"]?.str,
                                est: mv["est"]?.truthy ?? false)
                        }
                    }
                    out[name] = m
                }
                d.bjTransferForm = out
            }
            if city == "bj" {
            d.bjCarriage = loadJSON("transfer/bj/transfer-carriage.json")
            d.bjDoors = loadJSON("transfer/bj/transfer-doors.json")
            d.bjRestroom = loadJSON("transfer/bj/restroom-doors.json")
            }
            if city == "bj", let tj = loadJSON("timetable/bj-through-fs9.json") {
                var out: [String: [String: [Int]]] = [:]
                for dirKey in ["FS>9", "9>FS"] {
                    var byStation: [String: [Int]] = [:]
                    for (st, mv) in tj[dirKey]?["stations"]?.obj ?? [] {
                        byStation[st] = (mv.arr ?? []).compactMap { $0.int }
                    }
                    if !byStation.isEmpty { out[dirKey] = byStation }
                }
                if !out.isEmpty { d.bjThroughFS9 = out }
            }
            if city == "bj", let vj = loadJSON("transfer/bj/vt-exits.json") {
                d.bjVtExits = (vj.arr ?? []).compactMap { e in
                    guard let fs = e["fromStation"]?.str, let ts = e["toStation"]?.str,
                          let fl = e["fromLine"]?.str, let tl = e["toLine"]?.str else { return nil }
                    return VtExit(fromStation: fs, toStation: ts, fromLine: fl, toLine: tl,
                                  exit: e["exit"]?.str ?? "", entrance: e["entrance"]?.str ?? "")
                }
            }
        }

        // 石家庄1号线 2026-12-26 启用 (C73): from that
        // Asia/Shanghai date the operating data is the
        // 30-station 东洋—槐安西路 line with the whole
        // first/last table replaced (dual weekday /
        // weekend-holiday firsts, shared lasts); before it
        // the bundled 26-station 西王—福泽 data stands
        // untouched. Applied here, at the single loader
        // every native face shares (搜索/详情/通长/地图/
        // 规划/备忘录/时刻表), so no face can drift.
        if city == "sjz", SjzLine1Dec26.active {
            SjzLine1Dec26.apply(to: d) { loadJSON($0) }
        }

        // 广州12中段/13二期西段 2026-12-30 12:00（上海）
        // 开通门控：数据按开通后写入，开通前回退。
        if city == "gz", !GzDec30.active {
            GzDec30.revert(to: d)
        }

        // 济南6号线西段 2026-12-27 10:00（上海）预计开通
        // 门控：数据按开通后写入，开通前回退；中段未通，
        // 西段与东段 edges 本就不相连（不贯通规划）。
        if city == "jn", !JnDec27.active {
            JnDec27.revert(to: d)
        }

        // 宁波10号线孔浦—潮塘 2026-12-28 06:30（上海）
        // 预计首班开通门控（慈溪火车站/坎墩不开通，
        // 不在数据内）：开通前回退。
        if city == "nb", !NbDec28.active {
            NbDec28.revert(to: d)
        }

        // 杭州10号线北延+杭德市域 2026-12-30（上海）
        // 预计开通门控（狮子山预留不开通，不在数据
        // 内）：开通前回退。
        if city == "hz", !HzDec30.active {
            HzDec30.revert(to: d)
        }

        return d
    }
}

/// 石家庄1号线东洋—槐安西路启用门控 (C73, user date
/// 2026-12-26; the two source posters carry no effective
/// date, so this is the user's date, never shown as an
/// official announcement). New-station English/pinyin/
/// initials have no source and stay blank; map pins reuse
/// the flagged-estimated construction coordinates already
/// packed in construction-sjz.json (not surveyed — see
/// residuals), and the schematic x/y extend the existing
/// 50/55-pt spacing. No exits/structure/fare mileage is
/// invented: routing mileage stays the schematic estimate
/// every non-Beijing city already uses.
enum SjzLine1Dec26 {
    static var active: Bool { active(now: Date()) }

    static func active(now: Date) -> Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        guard let day = cal.date(from: DateComponents(
            year: 2026, month: 12, day: 26)) else { return false }
        return now >= day
    }

    /// Weekend/holiday first-train set applies on Sat/Sun
    /// and statutory-holiday rest days (same 2026/2027
    /// State Council table the Beijing fare gate uses).
    /// 调休 weekend workdays are not in that table and
    /// follow the plain-weekend rule — the posters do not
    /// say; flagged as a residual, not guessed.
    static func weekendHoliday(now: Date = Date()) -> Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let wd = cal.component(.weekday, from: now)
        if wd == 1 || wd == 7 { return true }
        let c = cal.dateComponents([.year, .month, .day], from: now)
        let key = String(format: "%04d-%02d-%02d",
                         c.year ?? 0, c.month ?? 0, c.day ?? 0)
        return TransferEngine.bjHolidayRestDays.contains(key)
    }

    /// Cache stamp so a process running across midnight
    /// (activation, or weekday↔weekend firsts) reloads.
    static var stamp: String {
        active ? (weekendHoliday() ? "sjz26-we" : "sjz26-wd") : "sjz-old"
    }

    /// Construction segments that become operating on
    /// 2026-12-26; the construction faces drop them from
    /// that date so the extension never draws twice.
    static let openedConstructionLines: Set<String> = [
        "1号线二期北段", "1号线三期",
    ]

    /// West→east operating sequence from 2026-12-26.
    static let stations = [
        "槐安西路", "上庄", "西王", "时光街", "长城桥",
        "和平医院", "烈士陵园", "新百广场", "解放广场",
        "平安大街", "北国商城", "博物院", "体育场", "北宋",
        "谈固", "朝晖桥", "白佛", "留村", "火炬广场",
        "石家庄东站", "南村", "洨河大道", "西庄", "东庄",
        "会展中心", "商务中心", "园博园", "福泽", "东上泽",
        "东洋",
    ]

    /// New stations: schematic x/y (existing spacing
    /// extended) + the flagged-estimated construction
    /// coordinates (construction-sjz.json, estimate flag
    /// 1). English/pinyin/initials blank — no source.
    private static let newStations:
        [(name: String, x: Double, y: Double,
          lat: Double, lng: Double)] = [
        ("槐安西路", -100, 0, 38.03, 114.372),
        ("上庄", -50, 0, 38.039, 114.384),
        ("东上泽", 875, -495, 38.167, 114.616),
        ("东洋", 875, -550, 38.181, 114.617),
    ]

    static func apply(to d: TransferCityData,
                      loadJSON: (String) -> TransferJSON?) {
        for ns in newStations where d.stationByName[ns.name] == nil {
            let st = TransferStation(
                n: ns.name, py: "", ini: "",
                x: ns.x, y: ns.y, en: "",
                lat: ns.lat, lng: ns.lng)
            d.stations.append(st)
            d.stationByName[ns.name] = st
        }
        if var line = d.lines["1"] {
            line.stations = stations
            d.lines["1"] = line
        }
        let have = Set(d.edges.map { "\($0.0)>\($0.1)>\($0.2)" })
        for (a, b) in zip(stations, stations.dropFirst()) {
            if !have.contains("\(a)>\(b)>1"),
               !have.contains("\(b)>\(a)>1") {
                d.edges.append((a, b, "1"))
            }
        }
        // Whole-table replacement from the dated file;
        // `first` resolves to today's set, both raw sets
        // ride along for the labelled display.
        guard let tt = loadJSON("timetable/sjz-20261226.json"),
              let pairs = tt.obj else { return }
        let we = weekendHoliday()
        for (name, lv) in pairs {
            for (line, dirs) in lv.obj ?? [] where line == "1" {
                var byLine = d.timetable[name] ?? [:]
                byLine[line] = (dirs.arr ?? []).map { dir in
                    let wd = dir["firstWeekday"]?.str
                    let wh = dir["firstWeekendHoliday"]?.str
                    return TimetableDir(
                        dir: dir["dir"]?.str ?? "",
                        first: we ? wh : wd,
                        last: dir["last"]?.str,
                        firstWeekday: wd,
                        firstWeekendHoliday: wh)
                }
                d.timetable[name] = byLine
            }
        }
    }
}


/// 广州12号线中段/13号线二期西段开通门控
/// (2026-12-30 12:00 Asia/Shanghai, 官方官宣)。
/// Bundled data is post-opening; before the moment
/// revert() strips the two segments so new stations
/// are unsearchable/unroutable and existing stations
/// keep only their pre-existing lines.
enum GzDec30 {
    static var active: Bool { active(now: Date()) }
    static func active(now: Date) -> Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        guard let t = cal.date(from: DateComponents(
            year: 2026, month: 12, day: 30, hour: 12)) else { return false }
        return now >= t
    }
    static var stamp: String { active ? "gz30-on" : "gz30-off" }
    private static let seg12: Set<String> = [
        "景泰", "柯子岭", "中医药大学", "麓湖",
        "建设六马路", "烈士陵园", "东湖",
    ]
    private static let seg13: Set<String> = [
        "鸦岗", "庆丰", "凰岗", "西洲", "槎龙", "松洲",
        "罗冲围", "西场", "彩虹桥", "纪念堂", "仓边路",
        "建设六马路", "执信", "梅东路", "花城广场北",
        "冼村", "石牌南", "暨大", "员村山顶",
    ]
    private static let fresh: Set<String> = [
        "景泰", "柯子岭", "麓湖", "建设六马路", "鸦岗",
        "庆丰", "凰岗", "槎龙", "松洲", "罗冲围", "仓边路",
        "执信", "梅东路", "花城广场北", "石牌南", "暨大",
        "员村山顶",
    ]
    static func revert(to d: TransferCityData) {
        if var l = d.lines["12"] {
            l.stations.removeAll { seg12.contains($0) }
            d.lines["12"] = l
        }
        if var l = d.lines["13"] {
            l.stations.removeAll { seg13.contains($0) }
            d.lines["13"] = l
        }
        d.edges.removeAll {
            ($0.2 == "12" && (seg12.contains($0.0) || seg12.contains($0.1)))
                || ($0.2 == "13" && (seg13.contains($0.0) || seg13.contains($0.1)))
        }
        d.stations.removeAll { fresh.contains($0.n) }
        for n in fresh { d.stationByName[n] = nil }
        d.transfers["建设六马路"] = nil
        d.transferOrder.removeAll { $0 == "建设六马路" }
        for n in seg12.union(seg13) {
            d.timetable[n]?["12"] = nil
            d.timetable[n]?["13"] = nil
        }
    }
}

/// 济南6号线西段（第一医科大学西门—北坦，12站）
/// 开通门控 (2026-12-27 10:00 Asia/Shanghai, 预计)。
/// Bundled data is post-opening; before the moment
/// revert() strips the west segment so its new stations
/// are unsearchable/unroutable and 济南西站/老屯 keep
/// only their pre-existing lines. The middle section
/// （北坦—山东大学） is not in the data at all, so west
/// and east segments never route through each other.
enum JnDec27 {
    static var active: Bool { active(now: Date()) }
    static func active(now: Date) -> Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        guard let t = cal.date(from: DateComponents(
            year: 2026, month: 12, day: 27, hour: 10)) else { return false }
        return now >= t
    }
    static var stamp: String { active ? "jn27-on" : "jn27-off" }
    private static let seg: Set<String> = [
        "第一医科大学西门", "孟王庄", "医学中心", "济南西站",
        "省会大剧院", "中央公园", "山东会展中心", "老屯",
        "西市场", "经一纬六", "济南站", "北坦",
    ]
    private static let fresh: Set<String> = [
        "第一医科大学西门", "孟王庄", "医学中心", "省会大剧院",
        "中央公园", "山东会展中心", "西市场", "经一纬六",
        "济南站", "北坦",
    ]
    static func revert(to d: TransferCityData) {
        if var l = d.lines["6"] {
            l.stations.removeAll { seg.contains($0) }
            d.lines["6"] = l
        }
        d.edges.removeAll {
            $0.2 == "6" && (seg.contains($0.0) || seg.contains($0.1))
        }
        d.stations.removeAll { fresh.contains($0.n) }
        for n in fresh { d.stationByName[n] = nil }
        for n in seg { d.timetable[n]?["6"] = nil }
    }
}


/// 宁波10号线孔浦—潮塘（12站）开通门控
/// (2026-12-28 06:30 Asia/Shanghai 首班，预计，
/// 浙江在线引宁波轨道交通集团）。慈溪火车站未来
/// 同步高铁站开通、坎墩预留，均不在数据内。
/// Bundled data is post-opening; before the moment
/// revert() strips the line. New-station English/
/// pinyin/coordinates have no official source: blank
/// / schematic x/y only. Line colour #A190C4
/// (user-set 2026-12-27, replaces grey placeholder).
enum NbDec28 {
    static var active: Bool { active(now: Date()) }
    static func active(now: Date) -> Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        guard let t = cal.date(from: DateComponents(
            year: 2026, month: 12, day: 28, hour: 6, minute: 30))
        else { return false }
        return now >= t
    }
    static var stamp: String { active ? "nb28-on" : "nb28-off" }
    private static let seg: Set<String> = [
        "孔浦", "梅堰", "永茂路", "骆兴", "九龙湖", "龙山",
        "掌起", "观海卫", "观附", "逍林", "新城大道", "潮塘",
    ]
    private static let fresh: Set<String> = [
        "九龙湖", "龙山", "掌起", "观海卫", "观附", "逍林",
        "新城大道", "潮塘",
    ]
    static func revert(to d: TransferCityData) {
        d.lines["10"] = nil
        d.edges.removeAll { $0.2 == "10" }
        d.stations.removeAll { fresh.contains($0.n) }
        for n in fresh { d.stationByName[n] = nil }
        for n in seg { d.timetable[n]?["10"] = nil }
    }
}

/// 杭州10号线北延（逸盛路—启航路）+杭德市域铁路
/// （启航路—德清高铁站，贯通运营）开通门控
/// (2026-12-30 Asia/Shanghai，预计；狮子山预留
/// 不开通，不在数据内）。Bundled data is
/// post-opening; before the day revert() strips the
/// extension. New-station English/pinyin/coordinates/
/// first-last have no official source: blank /
/// schematic x/y only.
enum HzDec30 {
    static var active: Bool { active(now: Date()) }
    static func active(now: Date) -> Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        guard let t = cal.date(from: DateComponents(
            year: 2026, month: 12, day: 30)) else { return false }
        return now >= t
    }
    static var stamp: String { active ? "hz30-on" : "hz30-off" }
    private static let seg: Set<String> = [
        "双陈", "云会", "东山漾", "仁和", "启航路", "八字桥",
        "下渚湖", "舞阳", "地信小镇", "春晖公园",
        "德清体育中心", "浙工大莫干山校区", "德清高铁站",
    ]
    static func revert(to d: TransferCityData) {
        if var l = d.lines["10"] {
            l.stations.removeAll { seg.contains($0) }
            d.lines["10"] = l
        }
        d.edges.removeAll {
            $0.2 == "10" && (seg.contains($0.0) || seg.contains($0.1))
        }
        d.stations.removeAll { seg.contains($0.n) }
        for n in seg {
            d.stationByName[n] = nil
            d.timetable[n]?["10"] = nil
        }
    }
}

// MARK: Traditional-Chinese conversion (web toHant, verbatim tables)

func transferToHant(_ s: String) -> String {
    if let exc = TransferTables.hantExc[s] { return exc }
    var out = ""
    out.reserveCapacity(s.count)
    for ch in s {
        let key = String(ch)
        out += TransferTables.hantMap[key] ?? key
    }
    return out
}

func transferTitlePy(_ py: String) -> String {
    guard let first = py.first else { return "" }
    return String(first).uppercased() + String(py.dropFirst())
}
