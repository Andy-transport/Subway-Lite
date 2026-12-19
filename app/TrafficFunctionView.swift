import SwiftUI

// MARK: - 交通函数 (user 2026-12-19)
//
// Settings「通用」入口「交通函数」(icon: user's calculator tile,
// cut out as web/seticon-trafficfunction.b64 -> SetIconTrafficFunction).
// One entry, sub-items inside:
//   时刻函数 / 票价函数 / 曲线与舒适度 / 运行图与发车间隔 /
//   客流与排队 / 交通流基本图 / BPR 阻抗 / 广义费用与 Logit /
//   运行图调度
// Every sub-item shows its function expression, draws the graph
// in the selected Beijing line's colour, and exposes its
// parameters as sliders. Departure-based items use the official
// Beijing full-day departure table (fullDayTable, same data as
// the timetable page and the per-line 运行图); estimated tables
// stay labelled 预估. Model items (comfort / queue / Greenshields
// / BPR / generalised cost) are estimates, never official data,
// and say so on the page.

/// Minimal line/step chart: axes, min/max labels, polyline in
/// the given colour. Points are (x, y) in data units.
struct TFChart: View {
    var points: [(Double, Double)]
    var color: Color
    var step: Bool = false
    var xUnit: String = ""
    var yUnit: String = ""
    var height: CGFloat = 150
    var exportName: String = "交通函数图像"
    var showExport: Bool = true

    var body: some View {
        let pts = points.filter { $0.0.isFinite && $0.1.isFinite }
        VStack(spacing: 2) {
            HStack {
                Text(pts.map { $0.1 }.max().map { fmt($0) + yUnit } ?? "")
                Spacer()
            }
            .font(.caption2).foregroundColor(.secondary)
            GeometryReader { geo in
                let w = geo.size.width, h = geo.size.height
                let xs = pts.map { $0.0 }, ys = pts.map { $0.1 }
                let x0 = xs.min() ?? 0, x1 = xs.max() ?? 1
                let y0 = min(0, ys.min() ?? 0), y1 = max(ys.max() ?? 1, y0 + 0.001)
                let sx: (Double) -> CGFloat = { CGFloat(($0 - x0) / max(x1 - x0, 0.001)) * w }
                let sy: (Double) -> CGFloat = { h - CGFloat(($0 - y0) / (y1 - y0)) * h }
                ZStack {
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: sy(0)))
                        p.addLine(to: CGPoint(x: w, y: sy(0)))
                        p.move(to: CGPoint(x: 0, y: 0))
                        p.addLine(to: CGPoint(x: 0, y: h))
                    }
                    .stroke(Color.secondary.opacity(0.35), lineWidth: 1)
                    if pts.count > 1 {
                        Path { p in
                            p.move(to: CGPoint(x: sx(pts[0].0), y: sy(pts[0].1)))
                            for i in 1..<pts.count {
                                if step {
                                    p.addLine(to: CGPoint(x: sx(pts[i].0), y: sy(pts[i - 1].1)))
                                }
                                p.addLine(to: CGPoint(x: sx(pts[i].0), y: sy(pts[i].1)))
                            }
                        }
                        .stroke(color, style: StrokeStyle(lineWidth: 2, lineJoin: .round))
                    }
                }
            }
            .frame(height: height)
            HStack {
                if showExport {
                ExportDownloadMenu(fileBaseName: exportName) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(exportName).font(.headline)
                        TFChart(points: points, color: color, step: step,
                                xUnit: xUnit, yUnit: yUnit,
                                height: 320, exportName: exportName, showExport: false)
                        Text("轻地铁 Subway Lite · 发车时间口径 · 仅供参考，模型为估算非官方")
                            .font(.caption).foregroundColor(.secondary)
                    }
                    .padding(24)
                }
                }
                Spacer()
                Text(pts.map { $0.0 }.min().map { fmt($0) + xUnit } ?? "")
                Spacer()
                Text(pts.map { $0.0 }.max().map { fmt($0) + xUnit } ?? "")
            }
            .font(.caption2).foregroundColor(.secondary)
        }
    }

    private func fmt(_ v: Double) -> String {
        abs(v - v.rounded()) < 0.05 ? String(Int(v.rounded()))
            : String(format: "%.1f", v)
    }
}

struct TrafficFunctionView: View {
    @EnvironmentObject var store: SettingsStore
    @StateObject private var flow = FlowStore()
    @State private var engine: TransferEngine?
    @State private var lineKey: String = ""
    @State private var station: String = ""
    @State private var dir: String = ""
    @State private var weekend: Bool = false
    // Cached departure-derived series (2026-12-19 滑杆卡顿):
    // recomputed only when line/station/dir/weekend changes,
    // never on slider drags.
    @State private var cachedDeps: (mins: [Int], estimated: Bool) = ([], false)
    @State private var cachedHeadways: [(Double, Double)] = []
    @State private var cachedPerHour: [(Double, Double)] = []
    @State private var cachedMedian: Double = 5

    // Adjustable parameters (defaults are the textbook /
    // reference values named on each card).
    @State private var smoothWin: Double = 3      // 时刻函数平滑窗
    @State private var fareKm: Double = 18        // 票价函数里程
    @State private var comfortK: Double = 1.2     // 舒适度衰减系数
    @State private var queueLambda: Double = 40   // 到达率 人/分钟
    @State private var queueMu: Double = 60       // 服务率 人/分钟
    @State private var vf: Double = 60            // 自由流速度 km/h
    @State private var kj: Double = 120           // 阻塞密度
    @State private var bprAlpha: Double = 0.15
    @State private var bprBeta: Double = 4
    @State private var bprT0: Double = 30         // 自由流时间 分钟
    @State private var rideMin: Double = 30       // 乘车时间
    @State private var transferCount: Double = 1
    @State private var transferPenalty: Double = 8
    @State private var crowdCost: Double = 5
    @State private var vot: Double = 0.5          // 时间价值 元/分钟
    @State private var logitTheta: Double = 0.08
    @State private var altCost: Double = 55       // 替代方式广义费用
    @State private var oneWayMin: Double = 45     // 单程运行时间
    @State private var turnMin: Double = 6        // 折返时间（两端合计）
    @State private var trainCap: Double = 1400    // 列车定员
    @State private var sectionFlow: Double = 18000 // 高峰断面客流 人/小时

    private var lines: [TransferEngine.TtLineInfo] {
        (engine?.ttLineList() ?? []).filter { $0.stations.count >= 2 }
    }
    private var line: TransferEngine.TtLineInfo? {
        lines.first { $0.key == lineKey } ?? lines.first
    }
    private var lineColor: Color {
        Color(hex: line?.color ?? "#007AFF")
    }
    private var dirs: [TimetableDir] {
        guard let engine, let line, !station.isEmpty else { return [] }
        return engine.dirsFor(station: station, line: line.key)
    }

    /// Official departure minutes (service-day) for the pick.
    private var departures: (mins: [Int], estimated: Bool) { cachedDeps }
    private var headways: [(Double, Double)] { cachedHeadways }
    private var perHour: [(Double, Double)] { cachedPerHour }

    private func refreshCache() {
        guard let engine, let line, !station.isEmpty, !dir.isEmpty,
              let table = engine.fullDayTable(station: station, line: line.key,
                                              dir: dir, weekend: weekend)
        else {
            cachedDeps = ([], false); cachedHeadways = []
            cachedPerHour = []; cachedMedian = 5
            return
        }
        var mins: [Int] = []
        for row in table.byHour {
            for m in row.minutes {
                mins.append(row.hour * 60 + m + (row.hour < 4 ? 1440 : 0))
            }
        }
        mins.sort()
        cachedDeps = (mins, table.estimated)
        var raw: [(Double, Double)] = []
        if mins.count > 1 {
            for i in 1..<mins.count {
                raw.append((Double(mins[i]) / 60.0,
                            Double(mins[i] - mins[i - 1])))
            }
        }
        cachedHeadways = raw
        var count: [Int: Int] = [:]
        for m in mins { count[m / 60, default: 0] += 1 }
        cachedPerHour = count.keys.sorted()
            .map { (Double($0), Double(count[$0] ?? 0)) }
        if mins.count > 1 {
            let hs = (1..<mins.count)
                .map { Double(mins[$0] - mins[$0 - 1]) }.sorted()
            cachedMedian = hs[hs.count / 2]
        } else { cachedMedian = 5 }
    }

    /// Smoothed headways for display; smoothing window is a
    /// slider, applied on commit only (see TFParamSlider).
    private var smoothHeadways: [(Double, Double)] {
        let raw = cachedHeadways
        let win = max(1, Int(smoothWin.rounded()))
        guard win > 1, raw.count > 1 else { return raw }
        return raw.enumerated().map { i, p in
            let lo = max(0, i - win / 2)
            let hi = min(raw.count - 1, lo + win - 1)
            let avg = raw[lo...hi].map { $0.1 }.reduce(0, +)
                / Double(hi - lo + 1)
            return (p.0, avg)
        }
    }

    static func beijingFare(km: Double) -> Double {
        if km <= 6 { return 3 }
        if km <= 12 { return 4 }
        if km <= 22 { return 5 }
        if km <= 32 { return 6 }
        return 6 + ceil((km - 32) / 20)
    }

    var body: some View {
        List {
            Section {
                if engine == nil {
                    HStack { ProgressView(); Text("加载北京数据…") }
                } else {
                    Picker("线路", selection: $lineKey) {
                        ForEach(lines, id: \.key) { l in
                            Text(engine?.lineName(l.name, l.key) ?? l.name).tag(l.key)
                        }
                    }
                    if let line {
                        Picker("车站", selection: $station) {
                            ForEach(line.stations, id: \.self) { s in Text(s).tag(s) }
                        }
                    }
                    Picker("方向", selection: $dir) {
                        ForEach(dirs, id: \.dir) { d in Text("开往" + d.dir).tag(d.dir) }
                    }
                    Picker("日型", selection: $weekend) {
                        Text("工作日").tag(false)
                        Text("双休日").tag(true)
                    }
                    .pickerStyle(.segmented)
                }
            } header: {
                Text("北京地铁 · 选线 / 站 / 方向")
            } footer: {
                Text("时刻类图像按官方发车时刻表绘制（发车时间口径）；时刻表仅供参考，误差约1分钟。模型类图像为估算，非官方数据。")
            }

            // ① 时刻函数
            Section("时刻函数") {
                expr("h(t) = tᵢ₊₁ − tᵢ（相邻发车间隔，分钟）\nN(h) = 该小时发车班次")
                if departures.estimated { note("本站该方向为首末+间隔预估表，图像为预估。") }
                if headways.isEmpty {
                    note("本站该方向暂无全天发车数据。")
                } else {
                    TFChart(points: smoothHeadways, color: lineColor, xUnit: "时", yUnit: "分")
                    TFChart(points: perHour, color: lineColor, step: true,
                            xUnit: "时", yUnit: "班/时", height: 110)
                    param("平滑窗口", $smoothWin, 1...9, step: 2, unit: "班")
                }
            }

            // ② 票价函数
            Section("票价函数") {
                expr("P(d) = 3 (d≤6)；4 (6<d≤12)；5 (12<d≤22)；\n6 (22<d≤32)；6+⌈(d−32)/20⌉ (d>32)（元，d 为里程 km）")
                TFChart(points: stride(from: 0.0, through: 100.0, by: 1.0).map {
                    ($0, Self.beijingFare(km: $0))
                }, color: lineColor, step: true, xUnit: "km", yUnit: "元")
                param("里程 d", $fareKm, 0...100, unit: "km")
                note("d = \(Int(fareKm)) km → 票价 \(Int(Self.beijingFare(km: fareKm))) 元。北京计程票制（首都机场线、大兴机场线除外），与 App 现行票价口径一致；仅供参考，以运营方为准。")
            }

            // ③ 曲线与舒适度
            Section("曲线与舒适度") {
                expr("C(t) = 100 · e^(−k·N(t)/Nmax)\nN(t) 为该小时班次（高峰班次密、客流大，作拥挤代理）")
                if perHour.isEmpty {
                    note("暂无发车数据，无法绘制。")
                } else {
                    let nmax = max(perHour.map { $0.1 }.max() ?? 1, 1)
                    TFChart(points: perHour.map {
                        ($0.0, 100 * exp(-comfortK * $0.1 / nmax))
                    }, color: lineColor, xUnit: "时", yUnit: "指数")
                    param("衰减系数 k", $comfortK, 0.2...3, unit: "")
                }
                note("舒适度指数为按发车间隔/时段的估算模型，非官方数据，不代表实际载客率或人数。")
            }

            // ④ 运行图与发车间隔
            Section("运行图与发车间隔") {
                expr("h(t) = tᵢ₊₁ − tᵢ；运行图为时空图（横轴时间、纵轴车站）")
                if headways.isEmpty {
                    note("本站该方向暂无全天发车数据。")
                } else {
                    TFChart(points: headways, color: lineColor, xUnit: "时", yUnit: "分")
                }
                if let engine, let line {
                    NavigationLink {
                        RunningDiagramView(translate: { store.t($0, vars: $1) },
                                           engine: engine,
                                           lineKey: line.key,
                                           lineName: engine.lineName(line.name, line.key),
                                           colorHex: line.color)
                    } label: {
                        Text("打开\(engine.lineName(line.name, line.key))运行图")
                    }
                }
                note("与每条线路的运行图同数据（官方发车时刻；无全天表为预估并标注）。")
            }

            // ⑤ 客流与排队
            Section("客流与排队") {
                expr("排队等待（M/M/1 估算）W = 1/(μ−λ)（分钟，μ>λ）\nλ 到达率、μ 服务率（人/分钟）")
                let bj = flow.daily["bj"]
                let hist = (bj?.history ?? []).compactMap { h -> (Double, Double)? in
                    guard let v = h.dailyWan else { return nil }
                    return (Double(h.date.suffix(2)) ?? 0, v)
                }
                if hist.count > 1 {
                    Text("北京日客流（真实数据，万人次/日）").font(.subheadline)
                    TFChart(points: hist, color: lineColor, xUnit: "日", yUnit: "万", height: 110)
                    if let d = bj?.date, let v = bj?.dailyWan {
                        note("最新：\(d) \(String(format: "%.1f", v)) 万人次（官方发布口径）。")
                    }
                } else if let v = bj?.dailyWan {
                    note("北京最新日客流 \(String(format: "%.1f", v)) 万人次（\(bj?.date ?? "")，官方发布口径）；历史序列不足，暂不绘曲线。")
                } else {
                    note("北京日客流数据暂未加载。")
                }
                let lam = queueLambda, mu = max(queueMu, queueLambda + 1)
                TFChart(points: stride(from: 0.0, through: 0.98, by: 0.02).map { rho in
                    (rho, min(1 / (mu * (1 - rho)), 10))
                }, color: lineColor, xUnit: "ρ=λ/μ", yUnit: "分", height: 110)
                param("到达率 λ", $queueLambda, 5...120, unit: "人/分")
                param("服务率 μ", $queueMu, 10...160, unit: "人/分")
                note("当前 W = \(String(format: "%.2f", 1 / (mu - lam))) 分钟。排队为估算模型，非官方数据。")
            }

            // ⑥ 交通流基本图
            Section("交通流基本图") {
                expr("q = v·k\nGreenshields：v = vf·(1 − k/kj)\nq = vf·k·(1 − k/kj)（抛物线，k=kj/2 时 q 最大）")
                TFChart(points: stride(from: 0.0, through: kj, by: max(kj / 60, 1)).map { k in
                    (k, vf * k * (1 - k / kj))
                }, color: lineColor, xUnit: "k", yUnit: "q")
                TFChart(points: stride(from: 0.0, through: kj, by: max(kj / 60, 1)).map { k in
                    (k, vf * (1 - k / kj))
                }, color: lineColor, xUnit: "k", yUnit: "km/h", height: 110)
                param("自由流速度 vf", $vf, 20...120, unit: "km/h")
                param("阻塞密度 kj", $kj, 40...300, unit: "")
                note("qmax = vf·kj/4 = \(Int(vf * kj / 4))（k = kj/2 = \(Int(kj / 2))）。基本图源于公路交通流，地铁为类比模型，估算非官方。")
            }

            // ⑦ BPR 阻抗
            Section("BPR 阻抗函数") {
                expr("t = t₀ · [1 + α·(x/c)^β]\n基准 α=0.15、β=4（公路回归参数，可调）")
                TFChart(points: stride(from: 0.0, through: 2.0, by: 0.05).map { r in
                    (r, bprT0 * (1 + bprAlpha * pow(r, bprBeta)))
                }, color: lineColor, xUnit: "x/c", yUnit: "分")
                param("α", $bprAlpha, 0...1, unit: "")
                param("β", $bprBeta, 1...8, unit: "")
                param("自由流时间 t₀", $bprT0, 5...90, unit: "分")
                note("局限：BPR 为公路路段阻抗回归，用于地铁仅作类比——不刻画站台候车、换乘惩罚、车厢拥挤与排队，估算非官方。")
            }

            // ⑧ 广义费用与 Logit
            Section("广义费用与 Logit 分配") {
                expr("C = 乘车 + 候车(h/2) + 换乘惩罚×次数 + 拥挤成本 + 票价/时间价值\nLogit：Pᵢ = e^(−θCᵢ) / Σⱼ e^(−θCⱼ)")
                let headway = medianHeadway
                let wait = headway / 2
                let fareMin = Self.beijingFare(km: fareKm) / max(vot, 0.05)
                let cost = rideMin + wait + transferPenalty * transferCount
                    + crowdCost + fareMin
                let pMetro = 1 / (1 + exp(-logitTheta * (altCost - cost)))
                TFChart(points: stride(from: 0.0, through: 120.0, by: 2.0).map { alt in
                    (alt, 100 / (1 + exp(-logitTheta * (alt - cost))))
                }, color: lineColor, xUnit: "替代方式C", yUnit: "%")
                param("乘车时间", $rideMin, 5...120, unit: "分")
                param("换乘次数", $transferCount, 0...4, step: 1, unit: "次")
                param("单次换乘惩罚", $transferPenalty, 0...20, unit: "分")
                param("拥挤成本", $crowdCost, 0...20, unit: "分")
                param("时间价值", $vot, 0.1...2, unit: "元/分")
                param("Logit 参数 θ", $logitTheta, 0.01...0.3, unit: "")
                param("替代方式广义费用", $altCost, 10...120, unit: "分")
                note("候车取所选站方向间隔中位数之半（h≈\(String(format: "%.1f", headway)) 分钟，候车≈\(String(format: "%.1f", wait)) 分钟）；票价按上方里程 d 折算。C = \(String(format: "%.1f", cost)) 分钟，地铁选择概率 ≈ \(Int((pMetro * 100).rounded()))%。估算模型，非官方。")
            }

            // ⑨ 运行图调度
            Section("运行图调度") {
                expr("周期 Tcycle = 2·T单程 + T折返\n上线列车数 N = ⌈Tcycle / h⌉\n满载率 = 断面客流 / (60/h × 列车定员)")
                let headway = max(medianHeadway, 0.5)
                let cycle = 2 * oneWayMin + turnMin
                let trains = ceil(cycle / headway)
                let capacity = 60 / headway * trainCap
                let load = sectionFlow / max(capacity, 1)
                TFChart(points: stride(from: 1.0, through: 15.0, by: 0.5).map { h in
                    (h, ceil(cycle / h))
                }, color: lineColor, step: true, xUnit: "h 分", yUnit: "列")
                param("单程运行时间", $oneWayMin, 10...120, unit: "分")
                param("折返时间（两端合计）", $turnMin, 0...30, unit: "分")
                param("列车定员", $trainCap, 200...3000, step: 50, unit: "人")
                param("高峰断面客流", $sectionFlow, 1000...60000, step: 500, unit: "人/时")
                note("按所选站方向间隔中位数 h≈\(String(format: "%.1f", headway)) 分钟：Tcycle = \(Int(cycle)) 分钟，上线列车 N = \(Int(trains)) 列，运能 ≈ \(Int(capacity)) 人/时，满载率 ≈ \(Int((load * 100).rounded()))%。单程/折返/定员/断面客流为可调假设，估算非官方。")
            }
        }
        .navigationTitle("交通函数")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if engine == nil {
                NativeCityDataCache.shared.load("bj") { data in
                    guard let data else { return }
                    let e = TransferEngine(data: data, lang: store.effectiveLanguage)
                    engine = e
                    weekend = e.fullIsWeekend()
                    let ls = e.ttLineList().filter { $0.stations.count >= 2 }
                    if let first = ls.first(where: { $0.name.contains("1号线") }) ?? ls.first {
                        lineKey = first.key
                        station = first.stations[first.stations.count / 2]
                        dir = e.dirsFor(station: station, line: first.key).first?.dir ?? ""
                    }
                    refreshCache()
                }
            }
            flow.refreshDaily()
        }
        .onChange(of: lineKey) { _ in
            guard let line else { return }
            if !line.stations.contains(station) {
                station = line.stations[line.stations.count / 2]
            }
            dir = dirs.first?.dir ?? ""
            refreshCache()
        }
        .onChange(of: station) { _ in
            if !dirs.contains(where: { $0.dir == dir }) {
                dir = dirs.first?.dir ?? ""
            }
            refreshCache()
        }
        .onChange(of: dir) { _ in refreshCache() }
        .onChange(of: weekend) { _ in refreshCache() }
        .padContentColumn()
    }

    private var medianHeadway: Double { cachedMedian }

    @ViewBuilder private func expr(_ s: String) -> some View {
        Text(s).font(.system(.subheadline, design: .monospaced))
            .foregroundColor(.primary)
    }

    @ViewBuilder private func note(_ s: String) -> some View {
        Text(s).font(.footnote).foregroundColor(.secondary)
    }

    @ViewBuilder private func param(_ label: String, _ value: Binding<Double>,
                                    _ range: ClosedRange<Double>,
                                    step: Double? = nil, unit: String) -> some View {
        TFParamSlider(label: label, value: value, range: range,
                      step: step, unit: unit)
    }

    private func fmtVal(_ v: Double) -> String {
        abs(v - v.rounded()) < 0.005 ? String(Int(v.rounded()))
            : String(format: "%.2f", v)
    }
}

/// Parameter slider that does not recompute the page while
/// dragging (user 2026-12-19 滑杆调节卡顿): the draft value
/// lives in this row only, the label follows the thumb, and
/// the binding commits on release — charts redraw once.
struct TFParamSlider: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double? = nil
    let unit: String
    @State private var draft: Double? = nil

    var body: some View {
        let shown = draft ?? value
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(label).font(.subheadline)
                Spacer()
                Text(fmt(shown) + (unit.isEmpty ? "" : " " + unit))
                    .font(.subheadline).foregroundColor(.secondary)
            }
            slider(shown)
        }
    }

    @ViewBuilder private func slider(_ shown: Double) -> some View {
        let binding = Binding<Double>(
            get: { draft ?? value },
            set: { draft = $0 })
        if let step {
            Slider(value: binding, in: range, step: step) { editing in
                if !editing { commit() }
            }
        } else {
            Slider(value: binding, in: range) { editing in
                if !editing { commit() }
            }
        }
    }

    private func commit() {
        if let draft { value = draft }
        draft = nil
    }

    private func fmt(_ v: Double) -> String {
        abs(v - v.rounded()) < 0.005 ? String(Int(v.rounded()))
            : String(format: "%.2f", v)
    }
}
