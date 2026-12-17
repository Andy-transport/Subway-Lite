// SettingsData.swift — GENERATED, do not hand-edit.
// Sources (this copy, verbatim): web/template.html cityList / soonCityList /
// upcomingLines / rankingList / releaseNotes; web/briefing.json, web/trains.json,
// web/flow.json, web/flow-daily.json and the reserved
// list are embedded as JSON text in SettingsSeedData.swift.
import Foundation

enum SettingsData {
    struct City: Hashable { let key: String; let nameHans: String; let nameHant: String; let nameEn: String; let logoImageName: String }
    static let cities: [City] = [
        City(key: "bj", nameHans: "北京", nameHant: "北京", nameEn: "Beijing", logoImageName: "BeijingLogo"),
        City(key: "sy", nameHans: "沈阳", nameHant: "瀋陽", nameEn: "Shenyang", logoImageName: "ShenyangLogo"),
        City(key: "sh", nameHans: "上海", nameHant: "上海", nameEn: "Shanghai", logoImageName: "ShanghaiLogo"),
        City(key: "hb", nameHans: "哈尔滨", nameHant: "哈爾濱", nameEn: "Harbin", logoImageName: "HarbinLogo"),
        City(key: "dl", nameHans: "大连", nameHant: "大連", nameEn: "Dalian", logoImageName: "DalianLogo"),
        City(key: "jh", nameHans: "金华", nameHant: "金華", nameEn: "Jinhua", logoImageName: "JinhuaLogo"),
        City(key: "cz", nameHans: "常州", nameHant: "常州", nameEn: "Changzhou", logoImageName: "ChangzhouLogo"),
        City(key: "cq", nameHans: "重庆", nameHant: "重慶", nameEn: "Chongqing", logoImageName: "ChongqingLogo"),
        City(key: "cc", nameHans: "长春", nameHant: "長春", nameEn: "Changchun", logoImageName: "ChangchunLogo"),
        City(key: "sz", nameHans: "深圳", nameHant: "深圳", nameEn: "Shenzhen", logoImageName: "ShenzhenLogo"),
        City(key: "cd", nameHans: "成都", nameHant: "成都", nameEn: "Chengdu", logoImageName: "ChengduLogo"),
        City(key: "qd", nameHans: "青岛", nameHant: "青島", nameEn: "Qingdao", logoImageName: "QingdaoLogo"),
        City(key: "sjz", nameHans: "石家庄", nameHant: "石家莊", nameEn: "Shijiazhuang", logoImageName: "ShijiazhuangLogo"),
        City(key: "tj", nameHans: "天津", nameHant: "天津", nameEn: "Tianjin", logoImageName: "TianjinLogo"),
        City(key: "wx", nameHans: "无锡", nameHant: "無錫", nameEn: "Wuxi", logoImageName: "WuxiLogo"),
        City(key: "ly", nameHans: "洛阳", nameHant: "洛陽", nameEn: "Luoyang", logoImageName: "LuoyangLogo"),
        City(key: "dg", nameHans: "东莞", nameHant: "東莞", nameEn: "Dongguan", logoImageName: "DongguanLogo"),
        City(key: "ty", nameHans: "太原", nameHant: "太原", nameEn: "Taiyuan", logoImageName: "TaiyuanLogo"),
        City(key: "nt", nameHans: "南通", nameHant: "南通", nameEn: "Nantong", logoImageName: "NantongLogo"),
        City(key: "lz", nameHans: "兰州", nameHant: "蘭州", nameEn: "Lanzhou", logoImageName: "LanzhouLogo"),
        City(key: "hhht", nameHans: "呼和浩特", nameHant: "呼和浩特", nameEn: "Hohhot", logoImageName: "HohhotLogo"),
        City(key: "tz", nameHans: "台州", nameHant: "台州", nameEn: "Taizhou", logoImageName: "TaizhouLogo"),
        City(key: "gz", nameHans: "广州", nameHant: "廣州", nameEn: "Guangzhou", logoImageName: "GuangzhouLogo"),
        City(key: "nj", nameHans: "南京", nameHant: "南京", nameEn: "Nanjing", logoImageName: "NanjingLogo"),
        City(key: "wh", nameHans: "武汉", nameHant: "武漢", nameEn: "Wuhan", logoImageName: "WuhanLogo"),
        City(key: "hz", nameHans: "杭州", nameHant: "杭州", nameEn: "Hangzhou", logoImageName: "HangzhouLogo"),
        City(key: "zz", nameHans: "郑州", nameHant: "鄭州", nameEn: "Zhengzhou", logoImageName: "ZhengzhouLogo"),
        City(key: "xa", nameHans: "西安", nameHant: "西安", nameEn: "Xi’an", logoImageName: "XianLogo"),
        City(key: "su", nameHans: "苏州", nameHant: "蘇州", nameEn: "Suzhou", logoImageName: "SuzhouLogo"),
        City(key: "hf", nameHans: "合肥", nameHant: "合肥", nameEn: "Hefei", logoImageName: "HefeiLogo"),
        City(key: "jn", nameHans: "济南", nameHant: "濟南", nameEn: "Jinan", logoImageName: "JinanLogo"),
        City(key: "cs", nameHans: "长沙", nameHant: "長沙", nameEn: "Changsha", logoImageName: "ChangshaLogo"),
        City(key: "fz", nameHans: "福州", nameHant: "福州", nameEn: "Fuzhou", logoImageName: "FuzhouLogo"),
        City(key: "km", nameHans: "昆明", nameHant: "昆明", nameEn: "Kunming", logoImageName: "KunmingLogo"),
        City(key: "nc", nameHans: "南昌", nameHant: "南昌", nameEn: "Nanchang", logoImageName: "NanchangLogo"),
        City(key: "hk", nameHans: "香港", nameHant: "香港", nameEn: "Hong Kong", logoImageName: "HongkongLogo"),
        City(key: "xz", nameHans: "徐州", nameHant: "徐州", nameEn: "Xuzhou", logoImageName: "XuzhouLogo"),
        City(key: "xm", nameHans: "厦门", nameHant: "廈門", nameEn: "Xiamen", logoImageName: "XiamenLogo"),
        City(key: "wuhu", nameHans: "芜湖", nameHant: "蕪湖", nameEn: "Wuhu", logoImageName: "WuhuLogo"),
        City(key: "wz", nameHans: "温州", nameHant: "溫州", nameEn: "Wenzhou", logoImageName: "WenzhouLogo"),
        City(key: "wlmq", nameHans: "乌鲁木齐", nameHant: "烏魯木齊", nameEn: "Urumqi", logoImageName: "UrumqiLogo"),
        City(key: "sx", nameHans: "绍兴", nameHant: "紹興", nameEn: "Shaoxing", logoImageName: "ShaoxingLogo"),
        City(key: "nb", nameHans: "宁波", nameHant: "寧波", nameEn: "Ningbo", logoImageName: "NingboLogo"),
        City(key: "nn", nameHans: "南宁", nameHant: "南寧", nameEn: "Nanning", logoImageName: "NanningLogo"),
        City(key: "gy", nameHans: "贵阳", nameHant: "貴陽", nameEn: "Guiyang", logoImageName: "GuiyangLogo"),
        City(key: "fs", nameHans: "佛山", nameHant: "佛山", nameEn: "Foshan", logoImageName: "FoshanLogo"),
        City(key: "chuzhou", nameHans: "滁州", nameHant: "滁州", nameEn: "Chuzhou", logoImageName: "ChuzhouLogo"),
        City(key: "mo", nameHans: "澳门", nameHant: "澳門", nameEn: "Macao", logoImageName: "MacauLogo"),
    ]
    static func cityName(_ key: String, lang: SettingsLanguage) -> String {
        guard let c = cities.first(where: { $0.key == key }) else { return key }
        switch lang { case .zhHans: return c.nameHans; case .zhHant: return c.nameHant; case .english, .spanishMX, .japanese, .german, .portugueseBR: return c.nameEn; case .system: return cityName(key, lang: SettingsLanguage.systemLanguage()) }
    }

    /// More-cities directory: CAMET 2026-Q3 minus the supported cities, plus the
    /// Xiong'an placeholder (1 entry left; the other 12 became supported cities
    /// in 2026-12, Xuchang dropped — no metro). logoStem is the web/upcoming-logos/*.b64
    /// stem when a verified logo exists on disk, else nil (grey M fallback, same as web).
    static let soonCities: [(name: String, logoStem: String?)] = [
        ("雄安", "xiongan"),
    ]

    struct UpcomingLine { let key: String; let cityKey: String; let badge: String; let colorHex: String; let dateKey: String; let km: String; let stations: String; let interchanges: String; let approx: Bool }
    static let upcomingLines: [UpcomingLine] = [
        UpcomingLine(key: "bj22", cityKey: "bj", badge: "22", colorHex: "F4C1CA", dateKey: "2026", km: "", stations: "20", interchanges: "", approx: false),
        UpcomingLine(key: "bjjx", cityKey: "bj", badge: "R1", colorHex: "8E8E93", dateKey: "2026y", km: "86.21", stations: "8", interchanges: "1", approx: false),
        UpcomingLine(key: "sh22", cityKey: "sh", badge: "22", colorHex: "401AA6", dateKey: "2026", km: "42.9", stations: "8", interchanges: "", approx: true),
        UpcomingLine(key: "gz12", cityKey: "gz", badge: "12", colorHex: "59621D", dateKey: "2026", km: "8.8", stations: "7", interchanges: "", approx: false),
        UpcomingLine(key: "gz13", cityKey: "gz", badge: "13", colorHex: "888600", dateKey: "2026", km: "25.3", stations: "19", interchanges: "", approx: false),
        UpcomingLine(key: "sy6", cityKey: "sy", badge: "6", colorHex: "FEDC00", dateKey: "2027", km: "", stations: "", interchanges: "", approx: false),
        UpcomingLine(key: "sy9", cityKey: "sy", badge: "9", colorHex: "0095D2", dateKey: "2027", km: "", stations: "", interchanges: "", approx: false),
        UpcomingLine(key: "sz13", cityKey: "sz", badge: "13", colorHex: "DE7C00", dateKey: "2027", km: "4.1", stations: "3", interchanges: "", approx: true),
        UpcomingLine(key: "cq27", cityKey: "cq", badge: "27", colorHex: "0057B8", dateKey: "2027", km: "56", stations: "15", interchanges: "", approx: true),
        UpcomingLine(key: "cdS5", cityKey: "cd", badge: "S5", colorHex: "A7C6ED", dateKey: "2027", km: "", stations: "", interchanges: "", approx: false),
        UpcomingLine(key: "tjZ2", cityKey: "tj", badge: "Z2", colorHex: "006BA6", dateKey: "2027", km: "", stations: "", interchanges: "", approx: false),
    ]
    static func upcoming(for cityKey: String) -> [UpcomingLine] { upcomingLines.filter { $0.cityKey == cityKey } }

    struct RankingRow { let rank: Int; let name: String; let km: String; let cityKey: String; let colorHex: String; let source: String; let date: String; let note: String }
    // Overall data cutoff for the ranking page footer (2026-12-05 user:
    // per-row sources removed, one unified 截止时间 line at the bottom).
    // Re-added 2026-12-05 after the new-cities wiring restore clobbered it.
    static let rankingCutoff = "2026-11-19"
    static let ranking: [RankingRow] = [
        RankingRow(rank: 1, name: "北京", km: "909.0", cityKey: "bj", colorHex: "005ab4", source: "北京市交通委", date: "2025 年底", note: ""),
        RankingRow(rank: 2, name: "上海", km: "906.0", cityKey: "sh", colorHex: "e60012", source: "上海市交通委", date: "2025-12-27", note: "纯地铁 816.0 公里"),
        RankingRow(rank: 3, name: "广州", km: "779.9", cityKey: "gz", colorHex: "edcf3b", source: "广州地铁集团官网", date: "2025-06-29", note: ""),
        RankingRow(rank: 4, name: "成都", km: "758.2", cityKey: "cd", colorHex: "0f0f96", source: "成都轨道交通集团评级报告", date: "2026-03-31", note: ""),
        RankingRow(rank: 5, name: "南京", km: "658.1", cityKey: "nj", colorHex: "009ace", source: "英文维基", date: "2026-09-29", note: ""),
        RankingRow(rank: 6, name: "深圳", km: "653.7", cityKey: "sz", colorHex: "00a051", source: "深铁集团半年报（新浪财经）", date: "2026-06", note: ""),
        RankingRow(rank: 7, name: "重庆", km: "625.0", cityKey: "cq", colorHex: "0a814b", source: "中文维基", date: "2026-11-12", note: ""),
        RankingRow(rank: 8, name: "武汉", km: "581.0", cityKey: "wh", colorHex: "0067a4", source: "新华社", date: "2026-10-29", note: ""),
        RankingRow(rank: 9, name: "杭州", km: "562.0", cityKey: "hz", colorHex: "df4661", source: "英文维基", date: "2022-09-22 起", note: ""),
        RankingRow(rank: 10, name: "郑州", km: "450.0", cityKey: "zz", colorHex: "e60012", source: "21 世纪经济报道", date: "2024-12-29", note: ""),
        RankingRow(rank: 11, name: "西安", km: "423.2", cityKey: "xa", colorHex: "0077c8", source: "英文维基", date: "2026-06-30", note: ""),
        RankingRow(rank: 12, name: "天津", km: "391.0", cityKey: "tj", colorHex: "cb333b", source: "天津政务网", date: "2026-01-18", note: ""),
        RankingRow(rank: 13, name: "青岛", km: "365.0", cityKey: "qd", colorHex: "317c5b", source: "青岛市政府网", date: "2026-09-22", note: ""),
        RankingRow(rank: 14, name: "宁波", km: "约 360", cityKey: "", colorHex: "宁波市政府（英文版）", source: "宁波市政府（英文版）", date: "2026-09-22", note: ""),
        RankingRow(rank: 15, name: "苏州", km: "约 350", cityKey: "su", colorHex: "64b735", source: "江苏省交通运输厅", date: "2024-12-01", note: ""),
        RankingRow(rank: 16, name: "合肥", km: "306.8", cityKey: "hf", colorHex: "e71f24", source: "英文维基", date: "2026-11-19", note: ""),
        RankingRow(rank: 17, name: "济南", km: "248.5", cityKey: "jn", colorHex: "0079c3", source: "大众新闻", date: "2025-12-30", note: ""),
        RankingRow(rank: 18, name: "长沙", km: "247.9", cityKey: "cs", colorHex: "e60012", source: "长沙市交通运输局", date: "2026-09-04", note: ""),
        RankingRow(rank: 19, name: "大连", km: "237.7", cityKey: "dl", colorHex: "0d579a", source: "英文维基", date: "2023-03-17 起", note: ""),
        RankingRow(rank: 20, name: "沈阳", km: "218.0", cityKey: "sy", colorHex: "d4b686", source: "沈阳地铁集团官网", date: "2026-06-30", note: ""),
        RankingRow(rank: 21, name: "福州", km: "210.3", cityKey: "fz", colorHex: "cb333b", source: "中新网", date: "2025-12-10", note: ""),
        RankingRow(rank: 22, name: "长春", km: "194.1", cityKey: "cc", colorHex: "e50011", source: "新浪财经", date: "2026-09-28", note: ""),
        RankingRow(rank: 23, name: "昆明", km: "165.9", cityKey: "km", colorHex: "da322a", source: "云南日报网", date: "2025-04-11", note: ""),
        RankingRow(rank: 24, name: "南昌", km: "160.2", cityKey: "nc", colorHex: "e60039", source: "江西日报", date: "2025-06-28", note: ""),
        RankingRow(rank: 25, name: "佛山", km: "153.1", cityKey: "", colorHex: "佛山新闻传媒中心", source: "佛山新闻传媒中心", date: "2026-11-03", note: ""),
        RankingRow(rank: 26, name: "贵阳", km: "149.1", cityKey: "", colorHex: "中文维基", source: "中文维基", date: "2024-12-28", note: ""),
        RankingRow(rank: 27, name: "无锡", km: "142.0", cityKey: "wx", colorHex: "ee2737", source: "中共江苏省委新闻网", date: "2026-09-08", note: ""),
        RankingRow(rank: 28, name: "南宁", km: "132.6", cityKey: "", colorHex: "南宁市交通运输局", source: "南宁市交通运输局", date: "2025-09-26", note: ""),
        RankingRow(rank: 29, name: "温州", km: "116.8", cityKey: "", colorHex: "城轨协会 2026 上半年统计", source: "城轨协会 2026 上半年统计", date: "2026-06-30", note: ""),
        RankingRow(rank: 30, name: "厦门", km: "98.4", cityKey: "", colorHex: "英文维基", source: "英文维基", date: "2025-12-31", note: ""),
        RankingRow(rank: 31, name: "东莞", km: "95.3", cityKey: "", colorHex: "中文维基", source: "中文维基", date: "2025-11-28", note: ""),
        RankingRow(rank: 32, name: "徐州", km: "95.1", cityKey: "", colorHex: "城轨协会 2026 上半年统计", source: "城轨协会 2026 上半年统计", date: "2026-06-30", note: ""),
        RankingRow(rank: 33, name: "哈尔滨", km: "91.6", cityKey: "hb", colorHex: "c00030", source: "黑龙江省人民政府网", date: "2024-11-26", note: ""),
        RankingRow(rank: 34, name: "石家庄", km: "78.2", cityKey: "sjz", colorHex: "e53e30", source: "新华社", date: "2025 年上半年", note: ""),
        RankingRow(rank: 35, name: "绍兴", km: "64.5", cityKey: "", colorHex: "浙江省交通运输厅", source: "浙江省交通运输厅", date: "2025-12-30", note: ""),
        RankingRow(rank: 36, name: "南通", km: "60.0", cityKey: "", colorHex: "中文维基", source: "中文维基", date: "2023-12-27", note: ""),
        RankingRow(rank: 37, name: "常州", km: "54.0", cityKey: "cz", colorHex: "cd5c5c", source: "常州市政府", date: "2021-06-28", note: ""),
        RankingRow(rank: 38, name: "太原", km: "52.4", cityKey: "", colorHex: "中文维基", source: "中文维基", date: "2025-02-22", note: ""),
        RankingRow(rank: 39, name: "呼和浩特", km: "49.0", cityKey: "", colorHex: "中文维基", source: "中文维基", date: "2020-10-01 起", note: ""),
        RankingRow(rank: 41, name: "乌鲁木齐", km: "45.5", cityKey: "", colorHex: "中文维基", source: "中文维基", date: "2026-11-15", note: ""),
        RankingRow(rank: 42, name: "洛阳", km: "43.6", cityKey: "ly", colorHex: "c4608c", source: "中文维基", date: "2021-12-26", note: ""),
        RankingRow(rank: 43, name: "兰州", km: "35.0", cityKey: "", colorHex: "兰州市轨道交通有限公司官网", source: "兰州市轨道交通有限公司官网", date: "2026-06", note: ""),
    ]

    struct ReleaseNote { let version: String; let date: String; let lines: [[String]]; let updateLines: [[String]] }
    /// First release only (user 2026-12-09): the latest build is
    /// version 1.0.0, with no earlier release entries. Two first-
    /// update popups (user 2026-12-12): lines = introduction,
    /// updateLines = update notes, shown in that order. Update
    /// notes synced to the B18 features (user 2026-12-17).
    static let releaseNotes: [ReleaseNote] = [
        ReleaseNote(version: "1.0.0", date: "2026-12-17", lines: [
            ["轻地铁（Subway Lite）——让城市出行更简单。", "輕地鐵（Subway Lite）——讓城市出行更簡單。", "Subway Lite — making city travel simpler."],
            ["轻地铁是一款面向城市轨道交通出行场景的综合查询工具，致力于为用户提供便捷、高效、全面的轨道交通信息服务。", "輕地鐵是一款面向城市軌道交通出行場景的綜合查詢工具，致力於為用戶提供便捷、高效、全面的軌道交通資訊服務。", "Subway Lite is an all-in-one inquiry tool for urban rail transit, dedicated to providing convenient, efficient and comprehensive rail transit information."],
            ["应用覆盖多个城市的轨道交通网络，提供线路图查询、站点信息、换乘规划、票价计算、首末班车查询等实用功能，帮助用户快速了解城市轨道交通网络，合理规划出行路线。", "應用覆蓋多個城市的軌道交通網絡，提供路線圖查詢、站點資訊、換乘規劃、票價計算、首末班車查詢等實用功能，幫助用戶快速了解城市軌道交通網絡，合理規劃出行路線。", "Covering rail transit networks in many cities, the app offers line maps, station information, transfer planning, fare calculation, first and last train times and more, helping you understand the network and plan your journey with ease."],
            ["同时，轻地铁支持小组件、灵动岛及 Siri 快捷指令等 iOS 系统功能，并提供线路动态、交通资讯等信息，让出行信息获取更加直观、高效。", "同時，輕地鐵支援小組件、靈動島及 Siri 快捷指令等 iOS 系統功能，並提供路線動態、交通資訊等資訊，讓出行資訊獲取更加直觀、高效。", "Subway Lite also supports iOS features such as widgets, Live Activities on the Dynamic Island and Siri shortcuts, and provides service updates and transit news, making travel information more intuitive and efficient to access."],
            ["从线路查询到行程规划，从站点信息到运营动态，轻地铁希望将分散的城市轨道交通信息整合起来，为每一次出行提供便利。", "從路線查詢到行程規劃，從站點資訊到營運動態，輕地鐵希望將分散的城市軌道交通資訊整合起來，為每一次出行提供便利。", "From line inquiries to trip planning, and from station information to service updates, Subway Lite brings scattered urban rail transit information together to make every journey easier."],
            ["轻地铁，让每一段旅程都有迹可循。", "輕地鐵，讓每一段旅程都有跡可循。", "Subway Lite — every journey, on track."],
        ], updateLines: [
            ["修复打开闪退；乘车页新排版：出发/到达卡、搜索/取消与四入口按新版式排布（Apple Pay 图标换为卡片图标）；Duo 展开侧栏改为悬浮，长按侧栏显示名称；路线方案在 Duo 展开与 iPad 上换新版大卡片（线路标志与系统底色不变）；时刻表区间车圆圈染色玻璃加深，亦庄 T1 估算时刻旁标注请以站内屏幕显示的到站时间为准；启动页恢复原海报图；Duo 展开与 iPad 改主页面和次页面左右平铺，次页面不再盖住主页面；按 Duo 九条规范自检：布局改按窗口与安全区、网格偶数列、工具栏图标带标题；搜索与取消按钮只显示文字，时刻表顶部改为工作日、双休日、切换方向三个按钮，搜索记录与创作团队加分隔线，规划图作者折叠显示、下载按钮换液态玻璃，修复切后台回来染色玻璃消失；全部城市补齐全天时刻表：北京为官方时刻表，其余城市按首末班与发车间隔推算并标注估算，上海、香港、澳门按运营方公开间隔推算；深色与浅色开屏图（含 iPad 横版、Duo 外屏，内屏同 iPad）换新图；车站卡出发/到达改回之前的样式。", "修復打開閃退；乘車頁新排版：出發/到達卡、搜尋/取消與四入口按新版式排布（Apple Pay 圖標換為卡片圖標）；Duo 展開側欄改為懸浮，長按側欄顯示名稱；路線方案在 Duo 展開與 iPad 上換新版大卡片（線路標誌與系統底色不變）；時刻表區間車圓圈染色玻璃加深，亦庄 T1 估算時刻旁標註請以站內屏幕顯示的到站時間為準；啟動頁恢復原海報圖；Duo 展開與 iPad 改主頁面和次頁面左右平鋪，次頁面不再蓋住主頁面；按 Duo 九條規範自檢：佈局改按視窗與安全區、網格偶數列、工具列圖標帶標題；搜尋與取消按鈕只顯示文字，時刻表頂部改為工作日、雙休日、切換方向三個按鈕，搜尋記錄與創作團隊加分隔線，規劃圖作者折疊顯示、下載按鈕換液態玻璃，修復切後台回來染色玻璃消失；全部城市補齊全天時刻表：北京為官方時刻表，其餘城市按首末班與發車間隔推算並標註估算，上海、香港、澳門按營運方公開間隔推算；深色與淺色開屏圖（含 iPad 橫版、Duo 外屏，內屏同 iPad）換新圖；車站卡出發/到達改回之前的樣式。", "Fixed a crash on launch; new Ride layout: origin/destination card, Search/Cancel and the four entries follow the new layout (Apple Pay now uses a card icon); the unfolded Duo sidebar now floats, and long-pressing it shows the tab names; route results use the new large cards on unfolded Duo and iPad (line badges and system colours unchanged); timetable short-route glass circles are deeper, and Yizhuang T1 estimated times now note to follow station screens; the launch screen is back to the original poster image; unfolded Duo and iPad now tile the main and secondary pages side by side instead of covering the main page; Duo nine-rule self-check: layout now follows the window and safe area, grids use even column counts, and toolbar icons carry titles; Search and Cancel are text-only, the timetable top is now three buttons (Weekdays, Weekends, Switch direction), search history and the creation team get divider lines, planning-map authors fold away and its download button is Liquid Glass, tinted glass no longer vanishes after backgrounding, and every city now has a full-day timetable: Beijing uses the official timetable, other cities are estimated from first/last times and headways and labelled as estimates, with Shanghai, Hong Kong and Macao derived from operators’ published headways; new light and dark launch posters (including iPad landscape and the Duo outer screen; the inner screen uses the iPad poster); station-card departure/destination buttons are back to the earlier style."],
            ["取消行程关岛：取消/退出行程时立即关闭灵动岛与实时活动，并取消到站提醒。", "取消行程關島：取消/退出行程時立即關閉靈動島與即時活動，並取消到站提醒。", "Cancel closes the island: Cancelling or ending a trip now immediately closes the Dynamic Island and Live Activity and cancels the arrival reminder."],
            ["规划图：设置「通用」线路图下载改为规划图，城市列表可按城市名、拼音、首字母搜索，有更新的城市带绿色标记；点进城市看规划图卡片（更新日期与作者），点下载仍存为图片文件。", "規劃圖：設定「通用」路線圖下載改為規劃圖，城市列表可按城市名、拼音、首字母搜尋，有更新的城市帶綠色標記；點進城市看規劃圖卡片（更新日期與作者），點下載仍存為圖片檔案。", "Planning maps: Line-map download in Settings > General is now Planning maps — search cities by name, pinyin or initials, updated cities carry a green label, and each city opens planning-map cards with update date and author; Download still saves an image file."],
            ["车站档案：设置「通用」新增车站档案，可下载保存为文件；北京 3 号线换乘站图纸云端动态更新，", "車站檔案：設定「通用」新增車站檔案，可下載儲存為檔案；北京 3 號線換乘站圖紙雲端動態更新，", "Station archive: Station archive is now in Settings > General and can be saved as a file; the Beijing Line 3 interchange drawings update from the cloud."],
            ["线路图下载存文件：线路图与配线图可生成图片文件保存，在设置「通用」「规划图」下载。", "路線圖下載存檔案：路線圖與配線圖可生成圖片檔案儲存，在設定「通用」「規劃圖」下載。", "Save line maps as files: Line maps and track-layout diagrams can be saved as image files from Settings > General > Planning maps."],
            ["搜索时间修复：修复搜索条件设置日期时间不生效；选择非今天日期时，页眉会显示完整日期与时间。", "搜尋時間修復：修復搜尋條件設定日期時間不生效；選擇非今天日期時，頁首會顯示完整日期與時間。", "Search time fix: Fixed date/time choices in search conditions not taking effect; non-today dates now show in full in the header."],
            ["权限页补齐：获取权限页补齐相册（仅写入），定位、通知、灵动岛与相册四项一次看清；选中站名玻璃标签也更清晰。", "權限頁補齊：取得權限頁補齊相簿（僅寫入），定位、通知、靈動島與相簿四項一次看清；選中站名玻璃標籤也更清晰。", "Permissions completed: The permissions page now includes Photos (add only) alongside location, notifications and the Dynamic Island; the selected-station glass label is clearer too."],
        ]),
    ]
    /// Fallbacks for the version display (the bundle values win at runtime).
    static let fallbackShortVersion = "1.0.0"
    /// Train string matching MetroTrainBuild in Info.plist
    /// (CFBundleVersion is its numeric form: 26A57 -> 26.1.57,
    /// A=1, future B=2, ...). Keep in step at each bump.
    static let fallbackBuild = "26B39"
}
