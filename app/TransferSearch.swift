import Foundation

// MARK: - Station search, nearby, history (native Transfer page)
//
// Ports of the web's resolveStation / suggestList / sortByLineOrder /
// filteredStations / showNearbyStations math, plus the search
// history (same JSON shape and UserDefaults key as the web's
// localStorage 'metro-search-history').

extension TransferEngine {

    /// Construction gating guard for search/candidates: with
    /// 建设图检索 inactive, plan-only stations （红庙/平谷/雄安…)
    /// must not resolve or appear as candidates even if this
    /// engine still holds the augmented data set from before
    /// the switch closed (user 2026-12-13 丽泽商务区 badge
    /// leak). Operating stations — incl. 丽泽商务区/管庄/
    /// 大兴机场 — are untouched; their construction badges
    /// are filtered in stationLines.
    func planGuarded(_ stations: [TransferStation]) -> [TransferStation] {
        var out = stations
        if city == "bj", BjPlanData.isDec2026Active(city: city) {
            // December face (C73): 22号线 stations resolve,
            // 京雄快线 / construction-insertion stations
            // never do, even on a stale full engine.
            let excluded = BjPlanData.dec2026ExcludedStationNames
            out = out.filter { !excluded.contains($0.n) }
        } else if city == "bj", !BjPlanData.isActive(city: city) {
            let planOnly = BjPlanData.planOnlyStationNames
            out = out.filter { !planOnly.contains($0.n) }
        }
        // Packed construction lines (CON*, user 2026-12-20
        // 建设地图进搜索）: stations served only by them
        // resolve/search only while the 建设地图 is
        // selected, even on a stale augmented engine.
        // C72: merged Beijing branch spurs (BR-*) and the
        // 京雄快线 search line (JX) are construction-only
        // exactly like the packed CON lines.
        func isConstructionKey(_ k: String) -> Bool {
            k.hasPrefix("CON") || k.hasPrefix("BR-") || k == "JX"
        }
        if !ConstructionMap48.isSearchActive(city: city),
           !data.constructionOnlyStations.isEmpty {
            out = out.filter {
                !data.constructionOnlyStations.contains($0.n)
            }
        }
        if !ConstructionMap48.isSearchActive(city: city),
           data.lineOrder.contains(where: isConstructionKey) {
            var operating = Set<String>()
            for k in data.lineOrder where !isConstructionKey(k) {
                operating.formUnion(data.lines[k]?.stations ?? [])
            }
            out = out.filter { operating.contains($0.n) }
        }
        return out
    }

    /// C82 prebuilt index (built once per engine in init):
    /// per-station match fields + line-order presort.
    /// Guard switches are not baked in (see entry doc).
    func buildSuggestIndex() {
        var rank: [String: Int] = [:]
        var pos: [String: Int] = [:]
        for (li, key) in data.lineOrder.enumerated() {
            for (si, name) in (data.lines[key]?.stations ?? [])
                .enumerated() where rank[name] == nil {
                rank[name] = li
                pos[name] = si
            }
        }
        if lineRankCache == nil {
            lineRankCache = (rank, pos)
        }
        suggestIndex = data.stations.enumerated().map { i, st in
            var fields = [st.n, transferToHant(st.n), st.py, st.ini]
            for a in st.aliases {
                fields += [a.n, transferToHant(a.n), a.py, a.ini,
                           a.en.lowercased()]
            }
            return TransferSuggestIndexEntry(
                station: st, fields: fields, originalIndex: i)
        }.sorted { a, b in
            let ra = rank[a.station.n] ?? 9999
            let rb = rank[b.station.n] ?? 9999
            if ra != rb { return ra < rb }
            let pa = pos[a.station.n] ?? 9999
            let pb = pos[b.station.n] ?? 9999
            if pa != pb { return pa < pb }
            return a.originalIndex < b.originalIndex
        }
    }

    /// Names passing the current construction/December
    /// guard, evaluated fresh per query (switch flips do
    /// not rebuild the engine). planGuarded filters purely
    /// by name predicates, so a name set is equivalent.
    private func guardedNames() -> Set<String> {
        Set(planGuarded(data.stations).map { $0.n })
    }

    func resolveStation(_ q0: String?) -> TransferStation? {
        guard var q = q0 else { return nil }
        q = q.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return nil }
        var matches: [TransferStation] = []
        for st in planGuarded(data.stations) {
            if st.n.lowercased() == q { return st }
            if st.aliases.contains(where: { $0.n.lowercased() == q || $0.en.lowercased() == q }) { return st }
            if st.n.contains(q) || st.py.contains(q) || st.ini.contains(q) || st.matchesAlias(q) {
                matches.append(st)
            }
        }
        return matches.count == 1 ? matches[0] : nil
    }

    /// Web sortByLineOrder: first-seen line rank, then position
    /// along that line; original order breaks remaining ties.
    func sortByLineOrder(_ list: [TransferStation]) -> [TransferStation] {
        if list.isEmpty { return list }
        let rankPos: (rank: [String: Int], pos: [String: Int])
        if let cache = lineRankCache {
            rankPos = cache
        } else {
            var rank: [String: Int] = [:]
            var pos: [String: Int] = [:]
            for (li, key) in data.lineOrder.enumerated() {
                let sts = data.lines[key]?.stations ?? []
                for (si, name) in sts.enumerated() where rank[name] == nil {
                    rank[name] = li
                    pos[name] = si
                }
            }
            rankPos = (rank, pos)
            lineRankCache = rankPos
        }
        return list.enumerated().sorted { a, b in
            let ra = rankPos.rank[a.element.n] ?? 9999
            let rb = rankPos.rank[b.element.n] ?? 9999
            if ra != rb { return ra < rb }
            let pa = rankPos.pos[a.element.n] ?? 9999
            let pb = rankPos.pos[b.element.n] ?? 9999
            if pa != pb { return pa < pb }
            return a.offset < b.offset
        }.map { $0.element }
    }

    struct Suggestion {
        var st: TransferStation
        var lines: [LineBadgeInfo]
    }

    /// Web suggestList: substring match over name / Traditional name
    /// / pinyin / initials, query stripped of zero-width + spaces,
    /// sorted by line order, one row per station, cap 8.
    func suggestList(query rawQuery: String) -> [Suggestion] {
        var q = rawQuery
        q = q.unicodeScalars.filter { !($0.value >= 0x200B && $0.value <= 0x200D) && $0.value != 0xFEFF }
            .map { String($0) }.joined()
        q = q.filter { !$0.isWhitespace }.lowercased()
        if q.isEmpty { return [] }
        // C82: scan the prebuilt, line-order-presorted
        // index; dedupe by name and stop at 8 (equivalent
        // to the old match-all + sort + cap — see
        // TransferSuggestIndexEntry). Guard re-evaluated
        // per query, never baked into the index.
        let guarded = guardedNames()
        var seenNames = Set<String>()
        var out: [Suggestion] = []
        for entry in suggestIndex where out.count < 8 {
            let st = entry.station
            guard guarded.contains(st.n),
                  entry.fields.contains(where: { $0.contains(q) }),
                  seenNames.insert(st.n).inserted
            else { continue }
            out.append(Suggestion(st: st,
                                  lines: searchStationLines(st.n)))
        }
        return out
    }

    /// Web filteredStations (Search tab semantics; used for the
    /// pick-from-search flow parity).
    /// C71 watchdog mitigation (2026-12-24): result cap
    /// 200 -> 80. C81: 80 -> 40 after the same watchdog
    /// signature recurred on C79 (iPhone 14 Pro / iOS
    /// 26.5, search surface) — fewer rows for the hosting
    /// view to measure/scroll through, alongside badge
    /// glass forced off on iOS 26 and the ViewThatFits
    /// removal in stationRow. Count text reports the
    /// capped count, as before.
    func filteredStations(query: String) -> [TransferStation] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let list: [TransferStation]
        if q.isEmpty {
            list = planGuarded(data.stations)
        } else {
            // C82: same original-order match + prefix(40)
            // semantics, over the prebuilt index fields
            // (no per-key Traditional conversion).
            let guarded = guardedNames()
            list = Array(suggestIndex
                .filter {
                    guarded.contains($0.station.n)
                        && $0.fields.contains(where: {
                            $0.contains(q)
                        })
                }
                .sorted { $0.originalIndex < $1.originalIndex }
                .prefix(40)
                .map { $0.station })
        }
        var seen = Set<String>()
        return sortByLineOrder(list).filter { seen.insert($0.n).inserted }
    }

    // MARK: Nearby stations

    func haversineKm(_ lat1: Double, _ lng1: Double, _ lat2: Double, _ lng2: Double) -> Double {
        let R = 6371.0
        let dLat = (lat2 - lat1) * Double.pi / 180
        let dLng = (lng2 - lng1) * Double.pi / 180
        let a = sin(dLat / 2) * sin(dLat / 2)
            + cos(lat1 * Double.pi / 180) * cos(lat2 * Double.pi / 180) * sin(dLng / 2) * sin(dLng / 2)
        return 2 * R * asin(sqrt(a))
    }

    struct NearbyItem {
        var st: TransferStation
        var dist: Double
        var distText: String
    }

    struct NearbyResult {
        var smartList: [NearbyItem] = []
        var stripList: [NearbyItem] = []
        var nearbyList: [NearbyItem] = []
        var msg: String = ""
        var note: String = ""
    }

    /// Web showNearbyStations math (without the UI side effects).
    func computeNearby(lat: Double, lng: Double) -> NearbyResult {
        var list: [NearbyItem] = []
        var have = 0
        for s in data.stations {
            guard let slat = s.lat, let slng = s.lng else { continue }
            have += 1
            let d = haversineKm(lat, lng, slat, slng)
            let dt = d < 1
                ? t("tr.nearby.m", ["n": String(Int((d * 1000).rounded()))])
                : t("tr.nearby.km", ["n": String(format: "%.1f", d)])
            list.append(NearbyItem(st: s, dist: d, distText: dt))
        }
        list.sort { $0.dist < $1.dist }
        var res = NearbyResult()
        res.smartList = list.filter { $0.dist <= 1.5 }
        res.stripList = list.filter { $0.dist <= 1.5 }
        res.nearbyList = Array(list.filter { $0.dist <= 1.5 }.prefix(5))
        if list.isEmpty {
            res.msg = t("tr.nearby.nodata")
        } else if res.nearbyList.isEmpty {
            // No "2 公里内暂无车站" line (user removed it); the smart card's
            // own "1.5 公里内暂无车站" hint covers this state.
        } else if have < data.stations.count {
            res.note = t("tr.nearby.partial", ["have": String(have), "total": String(data.stations.count)])
        }
        return res
    }
}

// MARK: - Search history

struct SearchHistoryEntry: Equatable, Hashable {
    var city: String
    var from: String
    var to: String
    var ts: Double
}

enum TransferHistory {
    static let defaultsKey = "metro-search-history"

    static func load() -> [SearchHistoryEntry] {
        guard let raw = UserDefaults.standard.string(forKey: defaultsKey),
              let json = TransferJSON.parse(Data(raw.utf8)),
              let arr = json.arr else { return [] }
        return arr.compactMap { e in
            guard let c = e["city"]?.str, let f = e["from"]?.str, let t = e["to"]?.str else { return nil }
            return SearchHistoryEntry(city: c, from: f, to: t, ts: e["ts"]?.num ?? 0)
        }
    }

    static func save(_ list: [SearchHistoryEntry]) {
        let objs: [[String: Any]] = list.map {
            ["city": $0.city, "from": $0.from, "to": $0.to, "ts": $0.ts]
        }
        if let data = try? JSONSerialization.data(withJSONObject: objs),
           let s = String(data: data, encoding: .utf8) {
            UserDefaults.standard.set(s, forKey: defaultsKey)
        }
    }

    /// Web saveSearchHistory: dedupe same OD, newest first, cap 10
    /// per city.
    static func record(_ list: inout [SearchHistoryEntry], city: String, from: String, to: String) {
        let entry = SearchHistoryEntry(city: city, from: from, to: to,
                                       ts: Date().timeIntervalSince1970 * 1000)
        list.removeAll { $0.city == entry.city && $0.from == entry.from && $0.to == entry.to }
        list.insert(entry, at: 0)
        var counts: [String: Int] = [:]
        var kept: [SearchHistoryEntry] = []
        for h in list {
            counts[h.city, default: 0] += 1
            if counts[h.city]! <= 10 { kept.append(h) }
        }
        list = kept
        save(list)
    }
}
