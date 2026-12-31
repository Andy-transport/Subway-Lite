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
        UpcomingLine(key: "bjjx", cityKey: "bj", badge: "R1", colorHex: "8E8E93", dateKey: "2027y", km: "86.21", stations: "8", interchanges: "1", approx: false),
        UpcomingLine(key: "bj1z", cityKey: "bj", badge: "1", colorHex: "8E8E93", dateKey: "2027y", km: "21", stations: "10", interchanges: "3", approx: false),
        UpcomingLine(key: "sh22", cityKey: "sh", badge: "22", colorHex: "401AA6", dateKey: "2027y", km: "42.9", stations: "8", interchanges: "", approx: true),
        UpcomingLine(key: "gz12", cityKey: "gz", badge: "12", colorHex: "59621D", dateKey: "2026", km: "8.8", stations: "7", interchanges: "", approx: false),
        UpcomingLine(key: "gz13", cityKey: "gz", badge: "13", colorHex: "888600", dateKey: "2026", km: "25.3", stations: "19", interchanges: "", approx: false),
        UpcomingLine(key: "jn6", cityKey: "jn", badge: "6", colorHex: "41B6E6", dateKey: "2026", km: "14.8", stations: "12", interchanges: "", approx: false),
        UpcomingLine(key: "nb10", cityKey: "nb", badge: "10", colorHex: "8E8E93", dateKey: "2026", km: "64", stations: "12", interchanges: "", approx: true),
        UpcomingLine(key: "hz10", cityKey: "hz", badge: "10", colorHex: "DAAA00", dateKey: "2026", km: "", stations: "13", interchanges: "", approx: false),
        // 26C36: colour sampled from the 大南边门 station
        // sign photo (~#F5B921); 34.51 km / 29 stations
        // verified against public sources 2026-12-20.
        UpcomingLine(key: "sy6", cityKey: "sy", badge: "6", colorHex: "F5B921", dateKey: "2027", km: "34.51", stations: "29", interchanges: "", approx: false),
        UpcomingLine(key: "sy9", cityKey: "sy", badge: "9", colorHex: "0095D2", dateKey: "2027", km: "", stations: "", interchanges: "", approx: false),
        UpcomingLine(key: "sz13", cityKey: "sz", badge: "13", colorHex: "DE7C00", dateKey: "2027", km: "4.1", stations: "3", interchanges: "", approx: true),
        UpcomingLine(key: "cq27", cityKey: "cq", badge: "27", colorHex: "0057B8", dateKey: "2027", km: "56", stations: "15", interchanges: "", approx: true),
        UpcomingLine(key: "cdS5", cityKey: "cd", badge: "S5", colorHex: "A7C6ED", dateKey: "2027", km: "", stations: "", interchanges: "", approx: false),
        UpcomingLine(key: "tjZ2", cityKey: "tj", badge: "Z2", colorHex: "006BA6", dateKey: "2027", km: "", stations: "", interchanges: "", approx: false),
        // Shijiazhuang (user 2026-12-20): opening dates only, km/stations
        // not confirmed here so left blank; colours per station signage.
        UpcomingLine(key: "sjz4", cityKey: "sjz", badge: "4", colorHex: "9400D3", dateKey: "2027-09", km: "", stations: "", interchanges: "", approx: false),
        UpcomingLine(key: "sjz5", cityKey: "sjz", badge: "5", colorHex: "FF8C00", dateKey: "2027end", km: "", stations: "", interchanges: "", approx: false),
        UpcomingLine(key: "sjz6", cityKey: "sjz", badge: "6", colorHex: "00CED1", dateKey: "2027end", km: "", stations: "", interchanges: "", approx: false),
    ]
    static func upcoming(for cityKey: String) -> [UpcomingLine] { upcomingLines.filter { $0.cityKey == cityKey && !(($0.key == "gz12" || $0.key == "gz13") && GzDec30.active) && !($0.key == "jn6" && JnDec27.active) && !($0.key == "nb10" && NbDec28.active) && !($0.key == "hz10" && HzDec30.active) } }

    struct RankingRow { let rank: Int; let name: String; let km: String; let cityKey: String; let colorHex: String; let source: String; let date: String; let note: String; var kmNext: String = ""; var kmFrom: String = "" }
    // Overall data cutoff for the ranking page footer (2026-12-05 user:
    // per-row sources removed, one unified 截止时间 line at the bottom).
    // Re-added 2026-12-05 after the new-cities wiring restore clobbered it.
    static let rankingCutoff = "2026-12-27"
    static let ranking: [RankingRow] = [
        RankingRow(rank: 1, name: "北京", km: "987", cityKey: "bj", colorHex: "005ab4", source: "", date: "", note: ""),
        RankingRow(rank: 2, name: "上海", km: "881.5", cityKey: "sh", colorHex: "e60012", source: "", date: "", note: ""),
        RankingRow(rank: 3, name: "广州", km: "772.6", cityKey: "gz", colorHex: "edcf3b", source: "", date: "", note: "", kmNext: "814", kmFrom: "2026-12-30T12:00:00+08:00"),
        RankingRow(rank: 4, name: "成都", km: "719.6", cityKey: "cd", colorHex: "0f0f96", source: "", date: "", note: ""),
        RankingRow(rank: 5, name: "深圳", km: "653.7", cityKey: "sz", colorHex: "00a051", source: "", date: "", note: ""),
        RankingRow(rank: 6, name: "武汉", km: "624.0", cityKey: "wh", colorHex: "0067a4", source: "", date: "", note: ""),
        RankingRow(rank: 7, name: "重庆", km: "560.3", cityKey: "cq", colorHex: "0a814b", source: "", date: "", note: ""),
        RankingRow(rank: 8, name: "南京", km: "556.8", cityKey: "nj", colorHex: "009ace", source: "", date: "", note: ""),
        RankingRow(rank: 9, name: "杭州", km: "516.0", cityKey: "hz", colorHex: "df4661", source: "", date: "", note: ""),
        RankingRow(rank: 10, name: "西安", km: "404.1", cityKey: "xa", colorHex: "0077c8", source: "", date: "", note: ""),
        RankingRow(rank: 11, name: "天津", km: "393.7", cityKey: "tj", colorHex: "cb333b", source: "", date: "", note: ""),
        RankingRow(rank: 12, name: "郑州", km: "382.7", cityKey: "zz", colorHex: "e60012", source: "", date: "", note: ""),
        RankingRow(rank: 13, name: "青岛", km: "374.0", cityKey: "qd", colorHex: "317c5b", source: "", date: "", note: ""),
        RankingRow(rank: 14, name: "苏州", km: "355.4", cityKey: "su", colorHex: "64b735", source: "", date: "", note: ""),
        RankingRow(rank: 15, name: "沈阳", km: "314.2", cityKey: "sy", colorHex: "d4b686", source: "", date: "", note: ""),
        RankingRow(rank: 16, name: "宁波", km: "360", cityKey: "", colorHex: "宁波市政府（英文版）", source: "", date: "", note: "", kmNext: "419", kmFrom: "2026-12-28T06:30:00+08:00"),
        RankingRow(rank: 17, name: "合肥", km: "275.5", cityKey: "hf", colorHex: "e71f24", source: "", date: "", note: ""),
        RankingRow(rank: 18, name: "大连", km: "237.1", cityKey: "dl", colorHex: "0d579a", source: "", date: "", note: ""),
        RankingRow(rank: 19, name: "长沙", km: "230.6", cityKey: "cs", colorHex: "e60012", source: "", date: "", note: ""),
        RankingRow(rank: 20, name: "济南", km: "233", cityKey: "jn", colorHex: "0079c3", source: "", date: "", note: ""),
        RankingRow(rank: 21, name: "长春", km: "201.9", cityKey: "cc", colorHex: "e50011", source: "", date: "", note: ""),
        RankingRow(rank: 22, name: "昆明", km: "165.9", cityKey: "km", colorHex: "da322a", source: "", date: "", note: ""),
        RankingRow(rank: 23, name: "南昌", km: "160.2", cityKey: "nc", colorHex: "e60039", source: "", date: "", note: ""),
        RankingRow(rank: 24, name: "佛山", km: "153.1", cityKey: "", colorHex: "佛山新闻传媒中心", source: "", date: "", note: ""),
        RankingRow(rank: 25, name: "贵阳", km: "146.5", cityKey: "", colorHex: "中文维基", source: "", date: "", note: ""),
        RankingRow(rank: 26, name: "福州", km: "143.9", cityKey: "fz", colorHex: "cb333b", source: "", date: "", note: ""),
        RankingRow(rank: 27, name: "南宁", km: "132.5", cityKey: "", colorHex: "南宁市交通运输局", source: "", date: "", note: ""),
        RankingRow(rank: 28, name: "无锡", km: "110.8", cityKey: "wx", colorHex: "ee2737", source: "", date: "", note: ""),
        RankingRow(rank: 29, name: "厦门", km: "98.4", cityKey: "", colorHex: "英文维基", source: "", date: "", note: ""),
        RankingRow(rank: 30, name: "东莞", km: "95.3", cityKey: "", colorHex: "中文维基", source: "", date: "", note: ""),
        RankingRow(rank: 31, name: "徐州", km: "95.1", cityKey: "", colorHex: "城轨协会 2026 上半年统计", source: "", date: "", note: ""),
        RankingRow(rank: 32, name: "哈尔滨", km: "91.6", cityKey: "hb", colorHex: "c00030", source: "", date: "", note: ""),
        RankingRow(rank: 33, name: "石家庄", km: "74.3", cityKey: "sjz", colorHex: "e53e30", source: "", date: "", note: ""),
        RankingRow(rank: 34, name: "绍兴", km: "64.5", cityKey: "", colorHex: "浙江省交通运输厅", source: "", date: "", note: ""),
        RankingRow(rank: 35, name: "南通", km: "58.8", cityKey: "", colorHex: "中文维基", source: "", date: "", note: ""),
        RankingRow(rank: 36, name: "常州", km: "54.0", cityKey: "cz", colorHex: "cd5c5c", source: "", date: "", note: ""),
        RankingRow(rank: 37, name: "温州", km: "52.5", cityKey: "", colorHex: "城轨协会 2026 上半年统计", source: "", date: "", note: ""),
        RankingRow(rank: 38, name: "太原", km: "51.7", cityKey: "", colorHex: "中文维基", source: "", date: "", note: ""),
        RankingRow(rank: 39, name: "呼和浩特", km: "49.0", cityKey: "", colorHex: "中文维基", source: "", date: "", note: ""),
        RankingRow(rank: 40, name: "洛阳", km: "43.5", cityKey: "ly", colorHex: "c4608c", source: "", date: "", note: ""),
        RankingRow(rank: 41, name: "乌鲁木齐", km: "39.5", cityKey: "", colorHex: "中文维基", source: "", date: "", note: ""),
        RankingRow(rank: 42, name: "兰州", km: "33.5", cityKey: "", colorHex: "兰州市轨道交通有限公司官网", source: "", date: "", note: ""),    ]

    /// 26C92 year-end mileage: gated kmNext values switch on
    /// their opening moment (Guangzhou 2026-12-30 12:00,
    /// Ningbo 2026-12-28 06:30, Asia/Shanghai); rows sort by
    /// the effective value and renumber, mirroring the web
    /// rankingDisplay. Cities without an official new total
    /// keep the old value.
    static var rankingDisplay: [RankingRow] {
        let fmt = ISO8601DateFormatter()
        let now = Date()
        let effective = ranking.map { row -> RankingRow in
            var r = row
            if !row.kmNext.isEmpty, let from = fmt.date(from: row.kmFrom), now >= from {
                r = RankingRow(rank: row.rank, name: row.name, km: row.kmNext,
                               cityKey: row.cityKey, colorHex: row.colorHex,
                               source: row.source, date: row.date, note: row.note)
            }
            return r
        }
        return effective.sorted { (Double($0.km) ?? 0) > (Double($1.km) ?? 0) }
            .enumerated().map { i, row in
                RankingRow(rank: i + 1, name: row.name, km: row.km,
                           cityKey: row.cityKey, colorHex: row.colorHex,
                           source: row.source, date: row.date, note: row.note)
            }
    }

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
            ["修复打开闪退；乘车页新排版：出发/到达卡、搜索/取消与四入口按新版式排布（Apple Pay 图标换为卡片图标）；Duo 展开侧栏改为悬浮，长按侧栏显示名称；路线方案在 Duo 展开与 iPad 上换新版大卡片（线路标志与系统底色不变）；时刻表区间车圆圈染色玻璃加深，亦庄 T1 估算时刻旁标注请以站内屏幕显示的到站时间为准；启动页恢复原海报图；Duo 展开与 iPad 改主页面和次页面左右平铺，次页面不再盖住主页面；按 Duo 九条规范自检：布局改按窗口与安全区、网格偶数列、工具栏图标带标题；搜索与取消按钮只显示文字，时刻表顶部改为工作日、双休日、切换方向三个按钮，搜索记录与创作团队加分隔线，规划图作者折叠显示、下载按钮换液态玻璃，修复切后台回来染色玻璃消失；全部城市补齐全天时刻表：北京为官方时刻表，其余城市按首末班与发车间隔推算并标注估算，上海、香港、澳门按运营方公开间隔推算；深色与浅色开屏图（含 iPad 横版、Duo 外屏，内屏同 iPad）换新图；车站卡出发/到达改回之前的样式；修复规划图封面不显示；车型 CCD5102 与 BDK09 合并为同一车型；修复平铺时右侧次页面开着点搜索不显示路线方案；路线方案排序改为原生玻璃滑动并缩小；时刻表工作日、双休日、切换方向三按钮改为不滑动、点按切换；进站提示提前 1 分钟；其他班次时刻表可点选分钟调整班次，出行时间同步更新；修复规划路线在地图上不显示；修复集结点算出结果却不打开结果页；修复平铺时集结点页没有返回按钮退不出来；切换城市增加动画；iPad 平铺时点搜索或打开路线详情，上一页面立即消失；时刻表区间车圆圈换新版配色（筛选调色盘 39 色去掉绢，共 38 色）；iOS 26 欢迎页之后新增「关闭部分液态玻璃」按钮，只关时刻表分钟圈等数量较多的玻璃、按钮卡片底栏不变，设置「外观」里可改回，iOS 27 与 iOS 26 以下不变；车站页不再每秒整页刷新、切换城市页不再反复重绘；平铺时车站详情页内显示中文站名与英文名，，退出按钮在右侧原生玻璃；北京时刻表按官网海报逐站逐点逐时完全核对，补齐缺失班次与区间终点标注；北京时刻表残留再核：7号线双合/高楼金标注、6号线与房山线昌平线区间和始发标注、其余线路缺班假班逐项修正；修复线路图无法下载：手动点下载不再被自动下载开关挡住，备用下载源补全，规划图下载生成图片改走 Blob 不再卡在生成中；北京时刻表残留再修：1号线始发/终点标注与建国门、国贸整槽按海报重核，3/5/15/18号线逐槽复核（3号线无交路，不标区间车），房山线分钟修正，7号线图例按工作日/双休日分开，首都机场线按周五与周一至周四·双休日选表，西郊线与亦庄T1估算间隔统一并标注预估；北京时刻表剩余残留清零：花庄、环球度假区与八通线东段双休日始发标注、15/18号线不确定槽、15号线空心圈终点马泉营、房山线余槽逐项按海报修正，首都机场线选班与缓存按星期修正，西郊线脚注按线说明，亦庄T1改为真实14站并补九号村（首末班为估算）；北京时刻表残留再清：首末班漏解析班次与区间尾巴标注补齐、图例缺项补全，质量门警告清零，亦庄T1各站坐标补齐；北京时刻表邻站连贯性全表扫描补漏删假、双休日推定分钟与区间末班逐张核海报补齐，线路图暂缓开通站点击不再误开邻站，九号村线路图卡片补预估标注；北京时刻表纯标注缺失簇逐图补齐区间终点与始发标注（6/9/房山、10号线、其余有海报线路、4/14号线等）；Duo 展开内容铺满、侧栏悬浮，切换城市页铺满；重庆15号线井口至两江影视城段开通运营（18站、7座换乘站），首末班07:30–20:30、最小间隔9分钟，各站首末班为官方时刻，全天分钟网格按9分钟间隔推算并标注估算，车型速度按官方140 km/h修正；福州、天津线路图换 RMP 最新版（福州2/6号线延伸段、天津8号线入图），站坐标同步新图；小组件换新版：下一班车大字分钟、线路站点条与末班车提示，新增大号总览、快捷入口与末班车小组件（四入口沿用乘车页标识），深色模式同步更新；旧版首末班车小组件保留（已添加的不变），只有一条、两条或三条线路时内容居中，线路之间留间隔。北京时刻表残留并行再核：6号线潞城终点与停靠标注全线补齐、10号线小簇与西土城标注、8号线等同族标注逐站补齐、16/17号线192张海报逐分钟核对修正，9号线丰台南路与科怡路站序更正。新版下一班车小组件改为静态不可编辑，车站跟随 App 内「设为小组件车站」的选择，旧版首末班车小组件仍可长按编辑。修复点取消后线路徽章残留在出发/到达卡和搜索按钮上的问题，城市胶囊切换动画优化。修复从路线详情跳线路图时缩放过大只看到一个站的问题，定位改为全图 3 倍；真实地图数据加载失败时留在地图页可重试，不再自动切回线路图；打包增加小组件与灵动岛扩展完整性校验，缺扩展直接报错不发包。修复点取消后取消按钮跳没、只剩半宽搜索按钮的问题，搜索与取消改为等宽并排、取消后仍在原位。修复线路图终点绿框不显示：进入线路图时同步出发/到达端点，规划路线终点站补绿框标记，地图选站自动交替出发与到达。修复定位路线时路线描边的白色（深色模式）/灰色（浅色模式）边带覆盖原有线路的问题：边带改细并半透明，交叉的原有线路可透出。搜索记录整行点击任意位置都可重新搜索，右侧删除按钮除外。线路图定位、重置缩放、搜索三钮改为右侧竖排，避开状态栏。北京时刻表残留按官方海报逐处复核：数据与海报不符的改到海报原值（长春桥20:46改20:40、土桥始发标注补齐等），官方海报之间不一致的保留各站海报原样。北京时刻表分钟逐一全核（逐站逐方向逐日型逐分钟对官方海报），数据与海报不符的分钟与标注改到海报原值，官方海报之间不一致的保留各站原样；规划图作者署名更正：北京地铁线网图作者 langonginc（RMP Gallery）、北京建设图作者闫总、北京远期规划建设图作者寒；Duo 横屏与 iPad 搜索页内容居中显示，搜索页新增退出按钮，全 App 平铺右侧页与弹层补齐退出按钮；施工封闭与暂缓开通车站不再显示时刻表，只显示封闭/暂缓开通提示（建设线路预估首末班保留）。修复线路图页模板未渲染满屏原始标记的问题；线路图三钮右侧竖排只在 iPhone Duo 显示，普通 iPhone 与 iPad 改回右上横排。", "修復打開閃退；乘車頁新排版：出發/到達卡、搜尋/取消與四入口按新版式排布（Apple Pay 圖標換為卡片圖標）；Duo 展開側欄改為懸浮，長按側欄顯示名稱；路線方案在 Duo 展開與 iPad 上換新版大卡片（線路標誌與系統底色不變）；時刻表區間車圓圈染色玻璃加深，亦庄 T1 估算時刻旁標註請以站內屏幕顯示的到站時間為準；啟動頁恢復原海報圖；Duo 展開與 iPad 改主頁面和次頁面左右平鋪，次頁面不再蓋住主頁面；按 Duo 九條規範自檢：佈局改按視窗與安全區、網格偶數列、工具列圖標帶標題；搜尋與取消按鈕只顯示文字，時刻表頂部改為工作日、雙休日、切換方向三個按鈕，搜尋記錄與創作團隊加分隔線，規劃圖作者折疊顯示、下載按鈕換液態玻璃，修復切後台回來染色玻璃消失；全部城市補齊全天時刻表：北京為官方時刻表，其餘城市按首末班與發車間隔推算並標註估算，上海、香港、澳門按營運方公開間隔推算；深色與淺色開屏圖（含 iPad 橫版、Duo 外屏，內屏同 iPad）換新圖；車站卡出發/到達改回之前的樣式；修復規劃圖封面不顯示；車型 CCD5102 與 BDK09 合併為同一車型；修復平鋪時右側次頁面開著點搜尋不顯示路線方案；路線方案排序改為原生玻璃滑動並縮小；時刻表工作日、雙休日、切換方向三按鈕改為不滑動、點按切換；進站提示提前 1 分鐘；其他班次時刻表可點選分鐘調整班次，出行時間同步更新；修復規劃路線在地圖上不顯示；修復集結點算出結果卻不打開結果頁；修復平鋪時集結點頁沒有返回按鈕退不出來；切換城市增加動畫；iPad 平鋪時點搜尋或打開路線詳情，上一頁面立即消失；時刻表區間車圓圈換新版配色（篩選調色盤 39 色去掉絹，共 38 色）；iOS 26 歡迎頁之後新增「關閉部分液態玻璃」按鈕，只關時刻表分鐘圈等數量較多的玻璃、按鈕卡片底欄不變，設定「外觀」裡可改回，iOS 27 與 iOS 26 以下不變；車站頁不再每秒整頁刷新、切換城市頁不再反覆重繪；平鋪時車站詳情頁內顯示中文站名與英文名，，退出按鈕在右側原生玻璃；北京時刻表按官網海報逐站逐點逐時完全核對，補齊缺失班次與區間終點標註；北京時刻表殘留再核：7號線雙合/高樓金標註、6號線與房山線昌平線區間和始發標註、其餘線路缺班假班逐項修正；修復路線圖無法下載：手動點下載不再被自動下載開關擋住，備用下載源補全，規劃圖下載生成圖片改走 Blob 不再卡在生成中；北京時刻表殘留再修：1號線始發/終點標註與建國門、國貿整槽按海報重核，3/5/15/18號線逐槽複核（3號線無交路，不標區間車），房山線分鐘修正，7號線圖例按工作日/雙休日分開，首都機場線按週五與週一至週四·雙休日選表，西郊線與亦庄T1估算間隔統一並標註預估；北京時刻表剩餘殘留清零：花莊、環球度假區與八通線東段雙休日始發標註、15/18號線不確定槽、15號線空心圈終點馬泉營、房山線餘槽逐項按海報修正，首都機場線選班與快取按星期修正，西郊線腳註按線說明，亦庄T1改為真實14站並補九號村（首末班為估算）；北京時刻表殘留再清：首末班漏解析班次與區間尾巴標註補齊、圖例缺項補全，質量門警告清零，亦庄T1各站坐標補齊；北京時刻表鄰站連貫性全表掃描補漏刪假、雙休日推定分鐘與區間末班逐張核海報補齊，路線圖暫緩開通站點擊不再誤開鄰站，九號村路線圖卡片補預估標註；北京時刻表純標註缺失簇逐圖補齊區間終點與始發標註（6/9/房山、10號線、其餘有海報線路、4/14號線等）；Duo 展開內容鋪滿、側欄懸浮，切換城市頁鋪滿；重慶15號線井口至兩江影視城段開通運營（18站、7座換乘站），首末班07:30–20:30、最小間隔9分鐘，各站首末班為官方時刻，全天分鐘網格按9分鐘間隔推算並標註估算，車型速度按官方140 km/h修正；福州、天津路線圖換 RMP 最新版（福州2/6號線延伸段、天津8號線入圖），站坐標同步新圖；小組件換新版：下一班車大字分鐘、路線站點條與末班車提示，新增大號總覽、快捷入口與末班車小組件（四入口沿用乘車頁標識），深色模式同步更新；舊版首末班車小組件保留（已加入的不變），只有一條、兩條或三條路線時內容居中，路線之間留間隔。北京時刻表殘留並行再核：6號線潞城終點與停靠標註全線補齊、10號線小簇與西土城標註、8號線等同族標註逐站補齊、16/17號線192張海報逐分鐘核對修正，9號線豐台南路與科怡路站序更正。新版下一班車小組件改為靜態不可編輯，車站跟隨 App 內「設為小組件車站」的選擇，舊版首末班車小組件仍可長按編輯。修復點取消後線路徽章殘留在出發/到達卡和搜尋按鈕上的問題，城市膠囊切換動畫優化。修復從路線詳情跳路線圖時縮放過大只看到一個站的問題，定位改為全圖 3 倍；真實地圖資料載入失敗時留在地圖頁可重試，不再自動切回路線圖；打包增加小組件與靈動島擴展完整性校驗，缺擴展直接報錯不發包。修復點取消後取消按鈕跳沒、只剩半寬搜尋按鈕的問題，搜尋與取消改為等寬並排、取消後仍在原位。修復路線圖終點綠框不顯示：進入路線圖時同步出發/到達端點，規劃路線終點站補綠框標記，地圖選站自動交替出發與到達。修復定位路線時路線描邊的白色（深色模式）/灰色（淺色模式）邊帶覆蓋原有線路的問題：邊帶改細並半透明，交叉的原有線路可透出。搜尋記錄整行點擊任意位置都可重新搜尋，右側刪除按鈕除外。路線圖定位、重置縮放、搜尋三鈕改為右側直排，避開狀態列。北京時刻表殘留按官方海報逐處複核：資料與海報不符的改到海報原值（長春橋20:46改20:40、土橋始發標註補齊等），官方海報之間不一致的保留各站海報原樣。北京時刻表分鐘逐一全核（逐站逐方向逐日型逐分鐘對官方海報），資料與海報不符的分鐘與標註改到海報原值，官方海報之間不一致的保留各站原樣；規劃圖作者署名更正：北京地鐵線網圖作者 langonginc（RMP Gallery）、北京建設圖作者闫總、北京遠期規劃建設圖作者寒；Duo 橫屏與 iPad 搜尋頁內容居中顯示，搜尋頁新增退出按鈕，全 App 平鋪右側頁與彈層補齊退出按鈕；施工封閉與暫緩開通車站不再顯示時刻表，只顯示封閉/暫緩開通提示（建設線路預估首末班保留）。修復路線圖頁模板未渲染滿屏原始標記的問題；路線圖三鈕右側直排只在 iPhone Duo 顯示，普通 iPhone 與 iPad 改回右上橫排。", "Fixed a crash on launch; new Ride layout: origin/destination card, Search/Cancel and the four entries follow the new layout (Apple Pay now uses a card icon); the unfolded Duo sidebar now floats, and long-pressing it shows the tab names; route results use the new large cards on unfolded Duo and iPad (line badges and system colours unchanged); timetable short-route glass circles are deeper, and Yizhuang T1 estimated times now note to follow station screens; the launch screen is back to the original poster image; unfolded Duo and iPad now tile the main and secondary pages side by side instead of covering the main page; Duo nine-rule self-check: layout now follows the window and safe area, grids use even column counts, and toolbar icons carry titles; Search and Cancel are text-only, the timetable top is now three buttons (Weekdays, Weekends, Switch direction), search history and the creation team get divider lines, planning-map authors fold away and its download button is Liquid Glass, tinted glass no longer vanishes after backgrounding, and every city now has a full-day timetable: Beijing uses the official timetable, other cities are estimated from first/last times and headways and labelled as estimates, with Shanghai, Hong Kong and Macao derived from operators’ published headways; new light and dark launch posters (including iPad landscape and the Duo outer screen; the inner screen uses the iPad poster); station-card departure/destination buttons are back to the earlier style; planning-map covers that failed to load are fixed; train models CCD5102 and BDK09 are merged as the same train; searching while a secondary page is open in the tiled layout now shows the route results; route-result sorting now slides as native glass and is smaller; the timetable Weekdays / Weekends / Switch direction buttons no longer slide and switch on tap; arriving-train announcements now come one minute earlier; in the Other trains timetable, tap a minute to change trains and the trip times update with it; fixed the planned route not showing on the map; fixed the meeting point computing a result but never opening the result page; fixed the meeting point page having no back button in the tiled layout; switching city is now animated; in the iPad tiled layout, searching or opening route details now replaces the previous page immediately; timetable short-route circles use the new palette (the filtered 39-colour card minus 绢, 38 colours); on iOS 26 a Turn Off Part of Liquid Glass button now follows the welcome page — it only turns off the numerous small glass surfaces such as timetable minute circles, buttons, cards and the tab bar are unchanged, it can be changed back in Settings > Appearance, and iOS 27 and below iOS 26 are unchanged; station pages no longer rebuild every second, and the city switcher no longer redraws repeatedly; in the tiled layout the station detail now shows the station name in-page with a native-glass exit button on the right; Beijing timetables fully checked station by station against the official posters, with missing trains and short-route terminus labels restored; remaining Beijing timetable items rechecked: Line 7 Shuanghe/Gaoloujin labels, short-route and origin labels on Line 6, the Fangshan and Changping lines, and missing or spurious trains on other lines corrected item by item; fixed line maps failing to download: manual Download taps are no longer blocked by the automatic-download switches, backup download sources are complete, and planning-map image generation now uses a Blob instead of stalling; remaining Beijing timetable items fixed again: Line 1 origin/terminus labels and the Jianguomen/Guomao slots rechecked against the posters, Lines 3/5/15/18 rechecked slot by slot (Line 3 has no short workings, so none are labelled), Fangshan line minutes corrected, Line 7 legends split by weekday/weekend, the Capital Airport Express now picks its Friday vs Mon–Thu/weekend table, and Xijiao/Yizhuang T1 estimated headways are unified and labelled as estimates. Remaining Beijing timetable items are cleared: origin labels for Huazhuang, Universal Resort and the eastern Batong section on weekends, the uncertain Line 15/18 slots, Line 15 hollow-ring Maquanying termini and the remaining Fangshan slots are corrected against the posters; Capital Airport Express train picking and caching now follow the weekday, the Xijiao footnote is per line, and Yizhuang T1 now uses its real 14 stations including Jiuhaocun (first/last times estimated). Remaining Beijing timetable items cleared again: missing first/last trains and short-route tail labels restored, missing legend entries completed, quality-gate warnings at zero, and Yizhuang T1 station coordinates completed. Beijing timetables were scanned station-to-station for coherence to restore missing trains and remove spurious ones, weekend inferred minutes and short-route last trains were verified poster by poster, tapping a deferred station on the line map no longer opens a neighbour, and Jiuhaocun’s line-map card now shows its estimate label. Beijing timetable annotation clusters were completed poster by poster with short-route terminus and origin labels (Lines 6/9/Fangshan, Line 10, other poster lines, Lines 4/14 and more); unfolded Duo content now fills the page with the sidebar floating over it, and the switch-city pages fill the width. Chongqing Line 15 (Jingkou – Liangjiang Movie City, 18 stations, 7 interchanges) is in operation, first/last trains 07:30–20:30 with a 9-minute minimum headway; per-station first/last times are official, and the all-day minute grid is estimated from the 9-minute headway, and the train speed is corrected to the official 140 km/h; Fuzhou and Tianjin line maps are updated to the latest RMP editions (Fuzhou Line 2/6 extensions and Tianjin Line 8 now drawn), with station coordinates synced to the new maps. Widgets are redesigned: a big next-train minute count, a line station strip and last-train accent, plus a new large overview and shortcut / last-train widgets (the four entries keep the Ride page icons), with dark mode updated to match; the old first/last-train widget is kept (already-added instances are unchanged), and its content is centred when the station has one, two or three lines, with a gap between the line groups. Remaining Beijing timetable items were rechecked in parallel: Line 6 Lucheng terminus and dwell labels completed along the line, Line 10 small clusters and Xitucheng labels, same-family labels on Line 8 and others completed station by station, Lines 16/17 verified minute by minute against all 192 posters, and the Line 9 Fengtai Nanlu / Keyi Lu station order corrected. The redesigned next-train widget is now static and not editable; its station follows the in-app Set as Widget Station pick, while the old first/last-train widget stays long-press editable. Fixed line badges lingering over the origin/destination card and Search button after tapping Cancel, and smoothed the city capsule animation. Fixed the line map opening zoomed in on a single station when jumping from route details (locating now uses 3x the full-map view); if real-map data fails to load the map page now stays put with a retry instead of switching itself back to the line map; packaging now verifies the widget and Live Activity extensions are embedded and fails rather than shipping without them. Fixed the Cancel button jumping away after tapping it, leaving only a half-width Search button; Search and Cancel now share the row equally and Cancel stays in place after clearing. Fixed the missing destination green square on the line map: origin/destination endpoints now sync when entering the map, the planned route's destination station gets its green-square marker, and map station picking alternates origin and destination automatically. Fixed the located route's white (dark mode) / grey (light mode) edge band covering the map's own lines: the band is now a thin translucent edge, so crossing lines show through. Tapping anywhere on a search-history row re-runs that search, except the delete button on the right. The line map's locate, reset-zoom and search buttons now sit in a vertical capsule on the right side, clear of the status bar.Remaining Beijing timetable items were rechecked against the official posters item by item: anything differing from its station poster now matches the poster (e.g. Changchunqiao 20:46 corrected to 20:40, Tuqiao origin labels completed), while places where official posters disagree with each other keep each station's own poster times. Beijing timetable minutes fully rechecked one by one (every station, direction, day type and minute against the official posters); minutes and labels differing from a station's poster now match the poster, while disagreements between official posters keep each station's own times. Planning-map credits corrected: Beijing network map by langonginc (RMP Gallery), Beijing construction map by 闫总， Beijing long-term plan by 寒. Search content is centred on Duo landscape and iPad, search gains an exit button, and exit buttons are completed across tiled side pages and sheets. Stations closed for construction or deferred no longer show timetables, only a closed/deferred notice (construction-line estimated first/last trains are kept). Fixed the line-map page showing raw unrendered template markers; the vertical map-tools capsule on the right is now iPhone Duo only, with regular iPhone and iPad back to the top-right horizontal capsule."],
            ["取消行程关岛：取消/退出行程时立即关闭灵动岛与实时活动，并取消到站提醒。", "取消行程關島：取消/退出行程時立即關閉靈動島與即時活動，並取消到站提醒。", "Cancel closes the island: Cancelling or ending a trip now immediately closes the Dynamic Island and Live Activity and cancels the arrival reminder."],
            ["规划图：设置「通用」线路图下载改为规划图，城市列表可按城市名、拼音、首字母搜索，有更新的城市带绿色标记；点进城市看规划图卡片（更新日期与作者），点下载仍存为图片文件。", "規劃圖：設定「通用」路線圖下載改為規劃圖，城市列表可按城市名、拼音、首字母搜尋，有更新的城市帶綠色標記；點進城市看規劃圖卡片（更新日期與作者），點下載仍存為圖片檔案。", "Planning maps: Line-map download in Settings > General is now Planning maps — search cities by name, pinyin or initials, updated cities carry a green label, and each city opens planning-map cards with update date and author; Download still saves an image file."],
            ["车站档案：设置「通用」新增车站档案，可下载保存为文件；北京 3 号线换乘站图纸云端动态更新，", "車站檔案：設定「通用」新增車站檔案，可下載儲存為檔案；北京 3 號線換乘站圖紙雲端動態更新，", "Station archive: Station archive is now in Settings > General and can be saved as a file; the Beijing Line 3 interchange drawings update from the cloud."],
            ["线路图下载存文件：线路图与配线图可生成图片文件保存，在设置「通用」「规划图」下载。", "路線圖下載存檔案：路線圖與配線圖可生成圖片檔案儲存，在設定「通用」「規劃圖」下載。", "Save line maps as files: Line maps and track-layout diagrams can be saved as image files from Settings > General > Planning maps."],
            ["搜索时间修复：修复搜索条件设置日期时间不生效；选择非今天日期时，页眉会显示完整日期与时间。", "搜尋時間修復：修復搜尋條件設定日期時間不生效；選擇非今天日期時，頁首會顯示完整日期與時間。", "Search time fix: Fixed date/time choices in search conditions not taking effect; non-today dates now show in full in the header."],
            ["权限页补齐：获取权限页补齐相册（仅写入），定位、通知、灵动岛与相册四项一次看清；选中站名玻璃标签也更清晰。", "權限頁補齊：取得權限頁補齊相簿（僅寫入），定位、通知、靈動島與相簿四項一次看清；選中站名玻璃標籤也更清晰。", "Permissions completed: The permissions page now includes Photos (add only) alongside location, notifications and the Dynamic Island; the selected-station glass label is clearer too."],
            ["北京22号线开通切换：2026年12月26日0时起，22号线在普通模式下可搜索、可规划路线、可加入备忘录，地图显示22号线站钉；原地图取消，2026年12月线网图改为地图。建设地图仍需打开建设图检索后查看。", "北京22號線開通切換：2026年12月26日0時起，22號線在普通模式下可搜尋、可規劃路線、可加入備忘錄，地圖顯示22號線站釘；原地圖取消，2026年12月線網圖改為地圖。建設地圖仍需開啟建設圖檢索後查看。", "Beijing Line 22 opening switch: from 00:00 on 26 December 2026, Line 22 is searchable, routable and available in Notes in ordinary mode, with its station pins on the map; the old map is retired and the December 2026 network map becomes the Map. The construction map still requires the construction-search switch."],
            ["感谢测试者干什么的反馈。", "感謝測試者干什麼的反饋。", "Thanks to tester 干什么 for the feedback."],
        ]),
    ]
    /// Fallbacks for the version display (the bundle values win at runtime).
    static let fallbackShortVersion = "1.0.0"
    /// Train string matching MetroTrainBuild in Info.plist
    /// (CFBundleVersion is its numeric form: 26A57 -> 26.1.57,
    /// A=1, future B=2, ...). Keep in step at each bump.
    static let fallbackBuild = "26D15"
}
