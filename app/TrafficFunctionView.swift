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
    @State private var cityKey: String = ""
    @State private var lineKey: String = ""
    @State private var station: String = ""
    @State private var dir: String = ""
    /// 0 工作日 / 1 双休日 / 2 节日 (26D19, 22号线 only).
    @State private var dayIndex: Int = 0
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
        (engine?.ttLineList() ?? []).filter { $0.stations.count >= 2 } // 22号线2026-12-26开通、官方时刻表已接入，交通函数含22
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
                                              dir: dir,
                                              weekend: dayIndex == 1,
                                              holiday: dayIndex == 2)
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

    /// Fare by city (48 cities): Beijing / Shanghai /
    /// Guangzhou use the App fare-engine bands; other
    /// cities use the generic distance bands as an
    /// estimate, labelled as such on the page.
    func cityFare(km: Double) -> Double {
        switch cityKey {
        case "sh":
            // Shanghai bands (2026-12-01 revision, cap 15)
            var f: Double
            if km <= 4 { f = 3 } else if km <= 8 { f = 4 }
            else if km <= 12 { f = 5 } else if km <= 16 { f = 6 }
            else if km <= 23 { f = 7 } else if km <= 30 { f = 8 }
            else if km <= 40 { f = 9 } else if km <= 50 { f = 10 }
            else { f = 10 + ceil((km - 50) / 15) }
            return min(f, 15)
        case "gz":
            if km <= 4 { return 2 }
            if km <= 12 { return 2 + ceil((km - 4) / 4) }
            if km <= 24 { return 4 + ceil((km - 12) / 6) }
            return 6 + ceil((km - 24) / 8)
        default:
            return Self.beijingFare(km: km)
        }
    }

    private var cityName: String {
        SettingsData.cities.first { $0.key == cityKey }?.nameHans
            ?? cityKey
    }
    private var fareIsEstimate: Bool {
        !["bj", "sh", "gz"].contains(cityKey)
    }

    var body: some View {
        List {
            Section {
                Picker("城市", selection: $cityKey) {
                    ForEach(SettingsData.cities, id: \.key) { c in
                        Text(c.nameHans).tag(c.key)
                    }
                    .pickerStyle(.navigationLink)
                }
                if engine == nil {
                    HStack { ProgressView(); Text("加载\(cityName)数据…") }
                } else {
                    Picker("线路", selection: $lineKey) {
                        ForEach(lines, id: \.key) { l in
                            Text(engine?.lineName(l.name, l.key) ?? l.name).tag(l.key)
                        }
                        .pickerStyle(.navigationLink)
                    }
                    if let line {
                        Picker("车站", selection: $station) {
                            ForEach(line.stations, id: \.self) { s in Text(s).tag(s) }
                        }
                        .pickerStyle(.navigationLink)
                    }
                    Picker("方向", selection: $dir) {
                        ForEach(dirs, id: \.dir) { d in Text("开往" + d.dir).tag(d.dir) }
                    }
                    Picker("日型", selection: $dayIndex) {
                        Text("工作日").tag(0)
                        Text("双休日").tag(1)
                        if let engine, !station.isEmpty, !dir.isEmpty,
                           engine.fullHasHolidayTable(
                               station: station,
                               line: lineKey, dir: dir) {
                            Text("节日").tag(2)
                        }
                    }
                    .pickerStyle(.segmented)
                }
            } header: {
                Text("\(cityName)地铁 · 选城市 / 线 / 站 / 方向")
            } footer: {
                Text("48 城均可看：北京按官方全天发车时刻表，其余城市无全天表时按首末班+间隔预估并标注预估（发车时间口径，误差约1分钟，仅供参考）。模型类图像为估算，非官方数据。")
            }

            // ① 时刻函数
            Section("时刻函数") {
                explain("定义：把所选车站、所选方向一整天的发车时刻排成序列 t₁,t₂,…，相邻两班之差就是发车间隔 h(t)=tᵢ₊₁−tᵢ；N(h) 是某个小时内发出的班次数。\n变量：t 是时刻（横轴，4时到次日4时），h 是间隔分钟，N 是班/时。平滑窗口是把相邻几班间隔取平均的班数。\n图像读法：上图曲线越低间隔越小、车越密；下图阶梯越高该小时班次越多。早晚高峰通常间隔压到全天最低、班次冲到最高，深夜和首末班附近间隔拉长、班次稀疏——曲线的高峰低谷就是运营排班的呼吸。\n参数影响：平滑窗口调大曲线更圆滑、能看清高峰平台，但会抹掉单班异常；调小更贴原始每一班，锯齿更多。\n口径：北京用官方全天发车表（真实，误差约1分钟）；其余城市无全天表，按首末班+间隔推算，属预估并已标注。")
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
                explain("定义：票价是里程 d 的阶梯函数 P(d)：里程落在哪一档，就付哪一档的钱，档内多坐不加钱、跨档才涨。\n变量：d 乘车里程（km，横轴），P 票价（元，纵轴）。滑杆选一个具体里程，下面给出对应票价。\n图像读法：横轴从左到右里程变长，台阶一级级抬高；台阶越宽说明这一档覆盖里程越长、越划算，台阶越窄涨价越频繁。短途台阶密、长途台阶宽，就是递远递减。\n参数影响：里程滑杆只移动读数点，不改变阶梯本身；换城市阶梯形状随该城规则变。\n口径：北京/上海/广州按 App 现行票价阶梯（机场线等特殊计价除外）；其余城市暂无独立阶梯数据，按通用阶梯估算并标注，香港/澳门实际为站间矩阵/站数计价，本图不代表实际票价。")
                expr(fareExpr)
                TFChart(points: stride(from: 0.0, through: 100.0, by: 1.0).map {
                    ($0, cityFare(km: $0))
                }, color: lineColor, step: true, xUnit: "km", yUnit: "元")
                param("里程 d", $fareKm, 0...100, unit: "km")
                note("d = \(Int(fareKm)) km → 票价 \(Int(cityFare(km: fareKm))) 元。\(fareNote)")
            }

            // ③ 曲线与舒适度
            Section("曲线与舒适度") {
                explain("定义：用班次密度作拥挤代理，舒适度指数 C(t)=100·e^(−k·N(t)/Nmax)，把一天的舒适程度画成曲线。\n变量：N(t) 该小时班次数，Nmax 全天最多班次数，k 衰减系数，C 指数 0–100（100 最舒适）。\n图像读法：横轴时刻、纵轴指数。平峰班次少、客流小，指数接近高位平台；早晚高峰班次加密、客流集中，指数被压出两个低谷，谷底就是最挤的时段。\n参数影响：k 调大，高峰低谷更深、平峰也略降，曲线对比更强；k 调小，整条曲线抬高变平，默认高峰也没那么挤。\n口径：纯估算模型，班次密不等于一定挤（还取决于断面客流和编组），非官方数据，不代表实际载客率或人数。")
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
                explain("定义：发车间隔 h(t) 同上；运行图是时空图——横轴时间、纵轴车站，一班车在各站的发车点连成一条斜线。\n变量：斜线斜率对应站间运行速度，线与线横向间距对应发车间隔，线条终点站名是该班终点（区间车终点不同）。\n图像读法：线越密间隔越小；斜线越陡（越接近水平）跑得越快；两方向线条交叉成网。早高峰线条最密，深夜稀疏。点入口进运行图可搜发车时间/终点高亮对应班次，标签已抽稀、放大才显更多。\n参数影响：本项无滑杆，换线路/车站/方向/日型即换数据。\n口径：与每条线路运行图同数据，北京官方发车表真实，其余城市首末+间隔预估标注。")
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
                explain("定义：上半是城市日客流序列；下半是排队论 M/M/1 模型，平均等待 W=1/(μ−λ)。\n变量：λ 到达率（人/分钟，如进站客流），μ 服务率（人/分钟，如闸机安检通过能力），ρ=λ/μ 利用率，W 平均等待分钟。\n图像读法：日客流图横轴日期、纵轴万人次，看工作日高、周末低的周周期和节假日尖峰。排队图横轴 ρ、纵轴等待：ρ 在 0.8 以下等待平缓，逼近 1 时陡然冲高——这就是高峰排队突然变长的数学原因。\n参数影响：λ 调大等待变长、当前 W 读数上升；μ 调大等待变短。λ 接近或超过 μ 时队列发散，图上封顶显示。\n口径：日客流为官方发布真实数据（无公开数据的城市不绘）；排队为估算模型，实际还受安检开台数、限流措施影响，非官方。")
                expr("排队等待（M/M/1 估算）W = 1/(μ−λ)（分钟，μ>λ）\nλ 到达率、μ 服务率（人/分钟）")
                let bj = flow.daily[cityKey]
                let hist = (bj?.history ?? []).compactMap { h -> (Double, Double)? in
                    guard let v = h.dailyWan else { return nil }
                    return (Double(h.date.suffix(2)) ?? 0, v)
                }
                if hist.count > 1 {
                    Text("\(cityName)日客流（真实数据，万人次/日）").font(.subheadline)
                    TFChart(points: hist, color: lineColor, xUnit: "日", yUnit: "万", height: 110)
                    if let d = bj?.date, let v = bj?.dailyWan {
                        note("最新：\(d) \(String(format: "%.1f", v)) 万人次（官方发布口径）。")
                    }
                } else if let v = bj?.dailyWan {
                    note("\(cityName)最新日客流 \(String(format: "%.1f", v)) 万人次（\(bj?.date ?? "")，官方发布口径）；历史序列不足，暂不绘曲线。")
                } else {
                    note("\(cityName)日客流数据暂未加载或该城无公开日客流。")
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
                explain("定义：交通流基本图三变量恒等式 q=v·k，Greenshields 假设速度随密度线性下降 v=vf(1−k/kj)，代入得流量抛物线 q=vf·k(1−k/kj)。\n变量：q 流量（单位时间通过量），v 速度，k 密度（单位长度车辆/列车数），vf 自由流速度（没车时能跑多快），kj 阻塞密度（堵死时的密度）。\n图像读法：上图 q 随 k 先升后降，顶点 k=kj/2 处流量最大，是最佳运行点；过了顶点越挤流量反而越小。下图 v 随 k 直线下降到 0。\n参数影响：vf 调大两图整体抬高、最大流量变大；kj 调大抛物线拉宽、顶点右移，系统能容纳更高密度。\n口径：源于公路交通流理论，地铁列车受信号间隔约束不完全适用，这里作类比模型，估算非官方。")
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
                explain("定义：BPR 阻抗函数 t=t₀[1+α(x/c)^β]，描述流量接近通行能力时行程时间如何非线性上升，1964 年美国公路局提出。\n变量：t 实际时间，t₀ 自由流时间（不堵时），x 实际流量，c 通行能力，α、β 形状参数（基准 0.15、4）。\n图像读法：横轴 x/c（饱和度）、纵轴分钟。x/c 在 0.8 以下时间只涨一点，接近 1 开始上翘，超过 1 陡增——超载的代价是指数级的。\n参数影响：α 调大整体阻抗更强；β 调大拐点更尖、超载惩罚更狠；t₀ 调大整图上移。\n口径与局限：公路路段回归参数，用于地铁仅作类比——不刻画站台候车、换乘惩罚、车厢拥挤和排队形成，估算非官方。")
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
                explain("定义：广义费用 C 把一次出行的全部代价折算成分钟：乘车+候车（间隔 h 的一半）+换乘惩罚×次数+拥挤成本+票价÷时间价值；Logit 模型把两种方式的成本差换算成选择概率。\n变量：θ 敏感度参数，替代方式 C 是开车/公交等方案的广义费用，P 地铁选择概率。\n图像读法：横轴替代方式成本、纵轴选地铁概率%。替代越贵（越靠右）概率越接近 100%，替代越便宜概率越低，中间是陡峭的 S 形过渡带。\n参数影响：换乘惩罚/拥挤/乘车时间调大，地铁 C 变大、曲线右移、概率下降；时间价值调大票价折算分钟变小；θ 调大 S 形更陡、乘客对成本差更敏感。\n口径：估算模型，候车用所选站间隔中位数之半，票价按上方里程折算；参数是假设值，非官方客流分配结果。")
                expr("C = 乘车 + 候车(h/2) + 换乘惩罚×次数 + 拥挤成本 + 票价/时间价值\nLogit：Pᵢ = e^(−θCᵢ) / Σⱼ e^(−θCⱼ)")
                let headway = medianHeadway
                let wait = headway / 2
                let fareMin = cityFare(km: fareKm) / max(vot, 0.05)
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
                explain("定义：运行图调度三式：周期 Tcycle=2·单程+折返（列车跑一个往返回到原点的时间），上线列车数 N=⌈Tcycle/h⌉，满载率=断面客流÷运能，运能=(60/h)×定员。\n变量：h 发车间隔（取所选站方向中位数），定员每列载客人数，断面客流高峰每小时通过最挤断面的人数。\n图像读法：横轴间隔 h、纵轴需车列数，阶梯下降：间隔减半，需车约翻倍。间隔越小服务越好，但车队和成本陡增。\n参数影响：单程/折返调大周期变长、需车变多；定员调大运能升、满载率降；断面客流调大满载率升，超过 100% 就是超员。\n口径：单程/折返/定员/断面客流均为可调假设，间隔取真实/预估表的中位数，整体为估算模型，非运营方排班数据。")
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
        .listStyle(.insetGrouped)
        .navigationTitle("交通函数")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if cityKey.isEmpty { cityKey = store.city }
            if engine == nil { loadCity(cityKey) }
            flow.refreshDaily()
        }
        .onChange(of: cityKey) { c in
            if !c.isEmpty { loadCity(c) }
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
        .onChange(of: dayIndex) { _ in refreshCache() }
        .padContentColumn()
    }

    private func loadCity(_ c: String) {
        engine = nil
        NativeCityDataCache.shared.load(c) { data in
            guard cityKey == c else { return }
            guard let data else { refreshCache(); return }
            let e = TransferEngine(data: data,
                                   lang: store.effectiveLanguage)
            engine = e
            dayIndex = e.fullIsWeekend() ? 1 : 0
            let ls = e.ttLineList().filter { $0.stations.count >= 2 }
            if let first = ls.first(where: { $0.name.contains("1号线") }) ?? ls.first {
                lineKey = first.key
                station = first.stations[first.stations.count / 2]
                dir = e.dirsFor(station: station, line: first.key).first?.dir ?? ""
            } else {
                lineKey = ""; station = ""; dir = ""
            }
            refreshCache()
        }
    }

    private var fareExpr: String {
        switch cityKey {
        case "bj":
            return "P(d) = 3 (d≤6)；4 (6<d≤12)；5 (12<d≤22)；\n6 (22<d≤32)；6+⌈(d−32)/20⌉ (d>32)（元，d 为里程 km）"
        case "sh":
            return "P(d) = 3 (d≤4)；4 (≤8)；5 (≤12)；6 (≤16)；7 (≤23)；\n8 (≤30)；9 (≤40)；10 (≤50)；其后每15km +1，封顶15元"
        case "gz":
            return "P(d) = 2 (d≤4)；其后 4km/6km/8km 递远递减 +1 元（元，d 为里程 km）"
        default:
            return "P(d) 按通用计程阶梯估算：3 (d≤6)；4 (≤12)；5 (≤22)；\n6 (≤32)；其后每20km +1（元，d 为里程 km，估算）"
        }
    }

    private var fareNote: String {
        if cityKey == "hk" || cityKey == "mo" {
            return "香港/澳门为站间票价矩阵/站数计价，本图仅为通用阶梯估算，不代表实际票价，以运营方为准。"
        }
        return fareIsEstimate
            ? "\(cityName)暂无独立票价阶梯数据，本图按通用计程阶梯估算标注，仅供参考，以运营方公布为准。"
            : "\(cityName)计程票制阶梯，与 App 现行票价口径一致（机场线等特殊计价除外）；仅供参考，以运营方为准。"
    }

    private var medianHeadway: Double { cachedMedian }

    @ViewBuilder private func expr(_ s: String) -> some View {
        Text(s).font(.system(.subheadline, design: .monospaced))
            .foregroundColor(.primary)
    }

    @ViewBuilder private func explain(_ s: String) -> some View {
        Text(s).font(.footnote).foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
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
        // Stepless look, real steps snap on release
        // (user 2026-12-19): thumb moves continuously,
        // commit snaps to the step grid when one is set.
        Slider(value: binding, in: range) { editing in
            if !editing { commit() }
        }
    }

    private func commit() {
        if let draft {
            if let step, step > 0 {
                let snapped = range.lowerBound
                    + ((draft - range.lowerBound) / step).rounded() * step
                value = min(max(snapped, range.lowerBound), range.upperBound)
            } else {
                value = draft
            }
        }
        draft = nil
    }

    private func fmt(_ v: Double) -> String {
        abs(v - v.rounded()) < 0.005 ? String(Int(v.rounded()))
            : String(format: "%.2f", v)
    }
}
