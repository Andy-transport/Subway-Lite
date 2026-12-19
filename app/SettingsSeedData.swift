// SettingsSeedData.swift — GENERATED, do not hand-edit.
// Verbatim JSON seeds from this copy (web/briefing.json, web/trains.json,
// web/flow.json, web/flow-daily.json and the
// reserved-station list from web/template.html reservedData()), embedded
// because build.sh copies only web/offline/index.html into the bundle — the
// JSON files themselves are not bundle resources. Online refresh (same URLs
// as the web) may replace them at runtime.
import Foundation

enum SettingsSeedData {
    static let briefingJSON = #"""
{"items":[{"city":"bj","color":"#F4C1CA","date":"预计2026年底","date_en":"Expected end of 2026","id":"bj22","source":"北京日报","source_en":"Beijing Daily","summary":"22号线（平谷线）平谷段四站四区间建设已全部完成，其中马坊物流港站、马昌营站、平谷站已通过工程验收，站内装修和出入口建设均已完成，站前广场完成80%，区间铺轨、电力架设、信号安装全部完成，目前正在进行通车试运行。红庙至平谷段8月25日已进入空载试运行，全线20座车站主体结构封顶、附属结构完成96%、设备安装装修完成90%，年底基本具备开通条件。通车后平谷城区到红庙站约53分钟，燕郊至北京城市副中心最快9分钟，将大幅缓解跨省通勤压力。","summary_en":"Construction of the four stations and four sections on the Pinggu stretch of Line 22 (Pinggu Line) is complete: Mafang Logistics Port, Machangying and Pinggu stations have passed project acceptance, with station fitting-out and entrances finished, station squares 80% done, and track laying, power and signalling all complete; trial running ahead of opening is under way. The Hongmiao–Pinggu section entered no-load trial operation on 25 August, with all 20 station structures topped out, ancillary works 96% complete and equipment and finishing 90% complete; it should basically be ready to open by year-end. Once open, Pinggu to Hongmiao will take about 53 minutes, and Yanjiao to Beijing’s sub-centre as little as 9 minutes, easing cross-province commuting.","title":"北京22号线预计2026年底开通","title_en":"Beijing Line 22 expected to open by end of 2026"},{"city":"bj","color":"#8E8E93","date":"预计2026年","date_en":"Expected 2026","id":"bjR1","source":"北京市发展和改革委员会","source_en":"Beijing Municipal Commission of Development and Reform","summary":"京雄快线即雄安轨道交通R1线，一期工程大兴机场至雄安航站楼，全长86.21公里，设站8座，由北京市轨道交通运营管理有限公司管理运营，将与北京地铁大兴机场线贯通运营；北京市发改委披露，预计将于2026年上半年具备开通初期运营条件。","summary_en":"The Jingxiong Express is Xiong'an Rail Transit Line R1. Phase 1 runs from Daxing Airport to Xiong'an Terminal, 86.21 km long with 8 stations, managed and operated by Beijing Rail Transit Operation Management Company, and will run through with the Daxing Airport Express. The Beijing Municipal Commission of Development and Reform has disclosed that it is expected to be ready for initial operation in the first half of 2026.","title":"京雄快线预计2026年开通","title_en":"Jingxiong Express expected to open in 2026"},{"city":"sh","color":"#401AA6","date":"预计2026年底","date_en":"Expected end of 2026","id":"sh22","source":"上海轨道交通","source_en":"Shanghai Metro","summary":"22号线（崇明线）全长约42.9公里、设8座车站，自浦东金吉路至崇明裕安，最高时速120公里，是上海首条跨长江地铁线，2026年4月已实现全线轨道贯通，目前正推进车辆交付与调试，力争年底具备开通条件。通车后崇明将首次接入上海地铁网，东滩至浦东金桥约30分钟。","summary_en":"Line 22 (Chongming Line) runs about 42.9 km with 8 stations, from Jinji Road in Pudong to Yu'an on Chongming Island, at up to 120 km/h — Shanghai's first metro line across the Yangtze. Track laying finished in April 2026 and vehicle delivery and testing are under way, aiming to be ready for opening by year-end. Once open, Chongming joins the Shanghai metro network for the first time, with Dongtan to Jinqiao in about 30 minutes.","title":"上海22号线预计2026年底开通","title_en":"Shanghai Line 22 expected to open by end of 2026"},{"city":"gz","color":"#59621D","date":"预计2026年底","date_en":"Expected end of 2026","id":"gz12","source":"广州地铁 / 广州日报","source_en":"Guangzhou Metro / Guangzhou Daily","summary":"12号线中段（广州体育馆—二沙岛）全长8.8公里、设7座车站，土建工程已基本完成，10月31日起与东西两段启动贯通跑图试运行；11月20日，广州地铁确认中段7座车站及轨行区已全部完成临时“三权”移交，正开展系统综合联调及不载客试运行。建设六马路站将与五号线淘金站实现付费区换乘。按计划年底开通后，12号线将实现浔峰岗至大学城南全线贯通，广州地铁运营里程将迈上800公里新台阶。","summary_en":"The 8.8 km, 7-station middle section of Line 12 (Guangzhou Gymnasium – Ersha Island) has largely finished civil works and began through trial running with the east and west sections on 31 October; on 20 November Guangzhou Metro confirmed all seven stations and the track area have completed the provisional handover of the three management rights, and system integration testing and no-load trial running are now under way. Jianshe Liulu station will offer a paid-area interchange with Line 5’s Taojin station. Once it opens by year-end as planned, Line 12 will run through from Xunfenggang to Higher Education Mega Center South, and Guangzhou’s network will pass 800 km.","title":"广州12号线中段预计2026年底开通","title_en":"Guangzhou Line 12 (middle section) expected to open by end of 2026"},{"city":"gz","color":"#888600","date":"预计2026年底","date_en":"Expected end of 2026","id":"gz13","source":"广州地铁 / 广州日报","source_en":"Guangzhou Metro / Guangzhou Daily","summary":"13号线二期西段（鸦岗—天河公园）全长25.3公里、设19座车站，10月24日起进入贯通跑图试运行，11月15日全部车站完成移交运营调试，11月16日跑图阶段结束；11月20日，广州地铁确认19座车站及轨行区已全部完成临时“三权”移交，正开展系统综合联调及不载客试运行，同日移交的还有建设六马路站、仓边路站。自11月17日起，既有13号线（天河公园至新沙）列车到发时刻相应调整，天河公园站乘客下车站台也有所调整，广州地铁提醒乘客提前留意站内指引。按计划年底开通后，13号线将实现朝阳至鱼珠全线贯通，有助于分流5号线东西向通勤压力，广州地铁运营里程将迈上800公里新台阶。","summary_en":"The 25.3 km, 19-station western section of Line 13 Phase 2 (Yagang – Tianhe Park) began through trial running on 24 October; all 19 stations were handed over for operational testing on 15 November and the trial-running phase ended on 16 November. On 20 November Guangzhou Metro confirmed all 19 stations and the track area have completed the provisional handover of the three management rights, with system integration testing and no-load trial running under way; Jianshe Liulu and Cangbianlu stations were handed over the same day. From 17 November, timetables on the existing Line 13 (Tianhe Park – Xinsha) were adjusted and the alighting platform at Tianhe Park changed, with passengers advised to check station signs. Once it opens by year-end as planned, Line 13 will run through from Chaoyang to Yuzhu, easing east–west commuter pressure on Line 5, and Guangzhou’s network will pass 800 km.","title":"广州13号线二期西段预计2026年底开通","title_en":"Guangzhou Line 13 Phase 2 (west section) expected to open by end of 2026"},{"city":"sy","color":"#FEDC00","date":"预计2027","date_en":"Expected 2027","id":"sy6","source":"沈阳轨道交通","source_en":"Shenyang Metro","summary":"在建，预计2027年开通。","summary_en":"Under construction, expected to open in 2027.","title":"沈阳6号线预计2027年开通","title_en":"Shenyang Line 6 expected to open in 2027"},{"city":"sy","color":"#0095D2","date":"预计2027","date_en":"Expected 2027","id":"sy9","source":"沈阳轨道交通","source_en":"Shenyang Metro","summary":"在建，预计2027年开通。","summary_en":"Under construction, expected to open in 2027.","title":"沈阳9号线二期预计2027年开通","title_en":"Shenyang Line 9 Phase 2 expected to open in 2027"},{"city":"sz","color":"#DE7C00","date":"预计2027","date_en":"Expected 2027","id":"sz13","source":"广东省交通运输厅","source_en":"Guangdong Provincial Department of Transport","summary":"13号线二期（南延）始于东角头站、终于深圳湾口岸站，全长约4.1公里，全线地下敷设、设站3座，建成后将进一步满足南山蛇口片区市民的出行需求。目前车站主体已全部完成，正按计划推进，预计2027年开通。13号线一期南段已于2024年底投入运营，全线于2025年底贯通，北延段于2026年6月28日开通。","summary_en":"The south extension of Line 13 Phase 2 runs from Dongjiaotou to Shenzhen Bay Checkpoint, about 4.1 km fully underground with 3 stations, and will further serve travel demand in Shekou, Nanshan, once open. Station structures are now 100% complete and work is proceeding as planned towards a 2027 opening. The southern section of Line 13 Phase 1 entered service at the end of 2024, the full Phase 1 line opened at the end of 2025, and the northern extension opened on 28 June 2026.","title":"深圳13号线南延预计2027年开通","title_en":"Shenzhen Line 13 (south extension) expected to open in 2027"},{"city":"cq","color":"#0057B8","date":"预计2027","date_en":"Expected 2027","id":"cq27","source":"新重庆-重庆晨报","source_en":"New Chongqing – Chongqing Morning Post","summary":"27003车、27004车已于近日运抵璧山停车场并完成吊装落轨，车辆接收取得阶段性进展，为后续车辆调试、全线联调联试打下基础。27号线全长约56公里、设15座车站，设计时速140公里，仍按计划推进，预计2027年开通。","summary_en":"Trains 27003 and 27004 have arrived at the Bishan depot and been lifted onto the tracks, a milestone in vehicle delivery ahead of testing and full-line joint commissioning. Line 27 runs about 56 km with 15 stations at a design speed of 140 km/h, and remains on schedule for a 2027 opening.","title":"重庆27号线一期预计2027年开通","title_en":"Chongqing Line 27 Phase 1 expected to open in 2027"},{"city":"cd","color":"#A7C6ED","date":"预计2027","date_en":"Expected 2027","id":"cdS5","source":"成都轨道交通","source_en":"Chengdu Metro","summary":"在建，预计2027年开通。","summary_en":"Under construction, expected to open in 2027.","title":"成都S5线预计2027年开通","title_en":"Chengdu Line S5 expected to open in 2027"},{"city":"tj","color":"#006BA6","date":"预计2027","date_en":"Expected 2027","id":"tjZ2","source":"新浪网","source_en":"Sina.com","summary":"Z2线一期是串联天津中心城区与滨海新区的骨干轨道交通线路，沿线串联空港经济区、经开区西区、高新区渤龙湖科技园、滨海—中关村科技园等重点产业片区。11月19日，洞庭路站跨洞庭路连续梁施工顺利完成，较既定节点提前13天，标志着该项目重难点跨路施工取得关键性突破，为后续区间结构贯通创造了条件。线路仍按计划推进，预计2027年开通。","summary_en":"Line Z2 Phase 1 is the backbone metro line linking central Tianjin with Binhai New Area, serving the Airport Economic Zone, the western Tianjin Economic-Technological Development Area, the Bolonghu Science Park and the Binhai–Zhongguancun Science Park. On 19 November, the continuous beam crossing Dongting Road at Dongtinglu station was completed, 13 days ahead of schedule — a breakthrough on one of the project’s hardest road-crossing sections, paving the way for the remaining structural works. The line remains on schedule for a 2027 opening.","title":"天津Z2线预计2027年开通","title_en":"Tianjin Line Z2 expected to open in 2027"},{"city":"dl","color":"#888888","date":"在建 · 延期","date_en":"Under construction · Delayed","id":"dl4","source":"大连轨道交通","source_en":"Dalian Metro","summary":"大连4号线建设延期，开通时间未定。","summary_en":"Dalian Line 4 construction is delayed; no opening date announced.","title":"大连4号线建设延期","title_en":"Dalian Line 4 construction delayed"},{"city":"hf","color":"#888888","date":"2026年11月19日","date_en":"19 November 2026","id":"hfS1","source":"市场星报","source_en":"Market Star News","summary":"11月19日，合肥轨道S1线（合肥段）省中医院西区站至新桥2号航站楼站区段正式开通初期运营，全长约31.3公里，安全评估等各项开通筹备工作已全部完成。作为市域快线，S1线着力打造一站式智慧出行体系，将大幅缩短合肥主城区与新桥国际机场之间的通勤时间。","summary_en":"On 19 November, the Hefei section of Line S1 (Shengzhongyiyuan West Zone – Xinqiao Terminal 2) entered initial operation. The roughly 31.3 km section completed all safety assessments and opening preparations. As a suburban express line built around one-stop smart travel, it will sharply cut travel time between central Hefei and Xinqiao International Airport.","title":"合肥S1线（合肥段）11月19日开通初期运营","title_en":"Hefei Line S1 (Hefei section) opens for trial operation on 19 November"},{"city":"wlmq","color":"#888888","date":"2026年11月15日","date_en":"15 November 2026","id":"wlmq2","source":"中国新闻网","source_en":"China News Service","summary":"11月15日，乌鲁木齐地铁2号线北段（华山街—南门）开通运营，全长约13.94公里、设10座车站，乘客可在南门站与1号线无缝换乘，打通主城区到高铁枢纽的快速通道。乌鲁木齐由此正式进入“双地铁城市”行列，2号线运营时间为7:40至23:30，全程最高票价4元。","summary_en":"On 15 November, the northern section of Ürümqi Metro Line 2 (Huashan Street – Nanmen) opened for operation. The roughly 13.94 km section serves 10 stations, with a seamless interchange to Line 1 at Nanmen, opening a fast link from the city centre to the high-speed rail hub. Ürümqi is now officially a two-line metro city; Line 2 runs 07:40–23:30 with a maximum fare of ¥4.","title":"乌鲁木齐地铁2号线北段开通运营","title_en":"Ürümqi Metro Line 2 (north section) opens for operation"},{"city":"cq","color":"#888888","date":"2026年11月12日","date_en":"12 November 2026","id":"cq15","source":"新重庆-重庆日报","source_en":"New Chongqing – Chongqing Daily","summary":"11月12日，重庆轨道交通15号线井口至两江影视城段开通初期运营，全长47.9公里，采用GoA4全自动运行模式，最高时速140公里，是重庆首条城轨快线。随着该线开通，重庆轨道交通运营里程突破600公里，建成全球规模最大的山地城市轨道交通网络。15号线串联西部科学城与两江新区，将有效缓解沿线通勤压力。","summary_en":"On 12 November, the Jingkou – Liangjiang Movie City section of Chongqing Line 15 entered initial operation. The 47.9 km section runs in GoA4 fully automatic mode at up to 140 km/h — Chongqing's first urban rail express line. With it, Chongqing's network passed 600 km, the world's largest mountain-city metro network. Line 15 links the Western Science City with Liangjiang New Area and will ease commuter pressure along the route.","title":"重庆15号线井口至两江影视城段开通初期运营","title_en":"Chongqing Line 15 (Jingkou – Liangjiang Movie City) opens for trial operation"},{"city":"cc","color":"#888888","date":"预计2026年底","date_en":"Expected end of 2026","id":"cc1s","source":"中国吉林网","source_en":"China Jilin Net","summary":"据吉林省发展和改革委员会消息，长春轨道交通1号线南延工程已进入空载试运行阶段，采取分段开通方案：先期段红石、兴创路、兴博路、兴启路4站计划2026年底开通，柳家、永春南两站计划2027年底开通。南延线全长7公里，沿人民大街向南延伸，将扩大1号线服务范围，优化南部区域公共交通体系。","summary_en":"According to the Jilin Provincial Development and Reform Commission, the south extension of Changchun Line 1 has entered no-load trial operation and will open in stages: the first four stations (Hongshi, Xingchuanglu, Xingbolu, Xingqilu) are planned to open by the end of 2026, with Liujia and Yongchunnan to follow by the end of 2027. The 7 km extension runs south along Renmin Avenue, widening Line 1's coverage and improving public transport in the city's south.","title":"长春1号线南延进入空载试运行，先期段预计年底开通","title_en":"Changchun Line 1 south extension enters trial operation; first section expected by year-end"},{"city":"gz","color":"#888888","date":"2026年11月","date_en":"November 2026","id":"gzsd","source":"南方网","source_en":"Southcn.com","summary":"随着穗深城际铁路竹料至新塘南段建成开通，珠三角城际“一横两纵”骨干网正式实现全线闭环，558公里城际铁路串珠成网，广州白云国际机场与深圳宝安国际机场首次实现轨道直连，粤港澳大湾区“主要城市间1小时通达”由规划目标变为通勤现实。这段线路是新线建设中最后一块、也是难度最大的拼图，标志着珠三角城际从“线型布局”跨入“网络运营”新阶段。","summary_en":"With the Zhuliao–Xintang South section of the Guangzhou–Shenzhen intercity railway open, the Pearl River Delta intercity network's \"one horizontal, two vertical\" backbone is now fully connected: 558 km of intercity rail form a single network, and Guangzhou Baiyun and Shenzhen Bao'an airports are directly linked by rail for the first time, turning the Greater Bay Area goal of one-hour travel between major cities into reality. The section was the last and hardest piece of the new network, marking the shift from individual lines to network operation.","title":"穗深城际竹料至新塘南段开通，珠三角城际骨干网闭环","title_en":"Guangzhou–Shenzhen intercity section opens, completing the Pearl River Delta backbone network"},{"city":"gz","color":"#888888","date":"预计2026年底","date_en":"Expected end of 2026","id":"gz4gq","source":"广州日报","source_en":"Guangzhou Daily","summary":"11月20日，广州地铁确认四号线官桥站已顺利完成临时“三权”移交，车站属地管理权、调度指挥权、设备使用权正式移交运营单位，标志着官桥站由建设阶段转入运营调试阶段，将在年底前开通运营。官桥站位于番禺区，北接新造站、南连石碁站，为高架侧式车站，开通后将与广东城际官桥北站实现换乘，进一步增强四号线对广州“南拓轴”沿线地区的带动作用。","summary_en":"On 20 November, Guangzhou Metro confirmed that Guanqiao station on Line 4 has completed its provisional handover of the three management rights — local management, dispatch command and equipment use — moving from construction into operational testing, with opening planned before year-end. The elevated side-platform station in Panyu District sits between Xinzao and Shiji stations and will interchange with Guangdong Intercity’s Guanqiaobei station, strengthening Line 4’s role along Guangzhou’s southern expansion corridor.","title":"广州4号线官桥站年底前开通运营","title_en":"Guangzhou Line 4’s Guanqiao station to open by year-end"}],"updated":"2026-11-22"}
"""#

    static let trainsJSON = #"""
{"updated": "2026-12-18", "cities": [{"key": "bj", "name": "北京", "name_en": "Beijing", "trains": [{"model": "DKZ4(G)", "img": "TrainIconDKZ4G.png", "maker": "中车长春轨道客车股份有限公司/北京地铁车辆装备有限公司", "line": "1号线-八通线", "spec": "80 km/h · 6准B · 3M3T · GoA2 · 31组 · 1998-2001造", "color": "#C23A30", "motor": "东洋电机 TDK-6175-A 三相异步电机，180 kW", "signalling": "卡斯柯 Urbalis 888 CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "DKZ4(G)型为北京1号线-八通线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6准B编组、3M3T动拖配置。", "fleet": "01 001–01 031"}, {"model": "SFM01(B)", "img": "TrainIconSFM01B.png", "maker": "中车青岛四方机车车辆股份有限公司/北京地铁车辆装备有限公司", "line": "1号线-八通线", "spec": "80 km/h · 6准B · 3M3T · GoA2 · 18组 · 2003-2005造", "color": "#C23A30", "motor": "TDK-6175-B / YQ-180-2 三相异步电机，180 kW", "signalling": "卡斯柯 Urbalis 888 CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "SFM01(B)型为北京1号线-八通线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用6准B编组、3M3T动拖配置。", "fleet": "01 071–01 078、01 085–01 094"}, {"model": "SFM02(B)", "img": "TrainIconSFM02B.png", "maker": "中车青岛四方机车车辆股份有限公司", "line": "1号线-八通线", "spec": "80 km/h · 6准B · 3M3T · GoA2 · 6组 · 2003-2004造", "color": "#C23A30", "motor": "TDK-6175-B / YQ-180-2 三相异步电机，180 kW", "signalling": "卡斯柯 Urbalis 888 CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "SFM02(B)型为北京1号线-八通线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用6准B编组、3M3T动拖配置。", "fleet": "01 079–01 084"}, {"model": "SFM04(B)", "img": "TrainIconSFM04B.png", "maker": "中车青岛四方机车车辆股份有限公司/北京地铁车辆装备有限公司", "line": "1号线-八通线", "spec": "80 km/h · 6准B · 3M3T · GoA2 · 20组 · 2006造", "color": "#C23A30", "signalling": "卡斯柯 Urbalis 888 CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "SFM04(B)型为北京1号线-八通线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用6准B编组、3M3T动拖配置。", "fleet": "01 032–01 051"}, {"model": "SFM04A(B)", "img": "TrainIconSFM04B.png", "maker": "中车青岛四方机车车辆股份有限公司/北京地铁车辆装备有限公司", "line": "1号线-八通线", "spec": "80 km/h · 6准B · 3M3T · GoA2 · 19组 · 2011造", "color": "#C23A30", "signalling": "卡斯柯 Urbalis 888 CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "SFM04A(B)型为北京1号线-八通线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用6准B编组、3M3T动拖配置。", "fleet": "01 052–01 070"}, {"model": "SFM07(B)", "img": "TrainIconSFM07B.png", "maker": "中车青岛四方机车车辆股份有限公司/北京地铁车辆装备有限公司", "line": "1号线-八通线", "spec": "80 km/h · 6准B · 3M3T · GoA2 · 6组 · 2007-2008造", "color": "#C23A30", "motor": "TDK-6175-B / YQ-180-2 三相异步电机，180 kW", "signalling": "卡斯柯 Urbalis 888 CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "SFM07(B)型为北京1号线-八通线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用6准B编组、3M3T动拖配置。", "fleet": "01 095–01 100"}, {"model": "BDK06", "img": "TrainIconBDK06A.png", "maker": "北京地铁车辆装备有限公司", "line": "1号线-八通线", "spec": "90 km/h · 6准B · 3M3T · GoA2 · 7组 · 2019造", "color": "#C23A30", "signalling": "卡斯柯 Urbalis 888 CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "BDK06型为北京1号线-八通线使用的地铁列车，由北京地铁车辆装备有限公司制造，采用6准B编组、3M3T动拖配置。", "fleet": "01 108–01 112"}, {"model": "BDK06", "img": "TrainIconBDK06B.png", "maker": "北京地铁车辆装备有限公司", "line": "1号线-八通线", "spec": "90 km/h · 6准B · 3M3T · GoA2 · 5组 · 2021造", "color": "#C23A30", "signalling": "卡斯柯 Urbalis 888 CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "BDK06型为北京1号线-八通线使用的地铁列车，由北京地铁车辆装备有限公司制造，采用6准B编组、3M3T动拖配置。", "fleet": "01 108–01 112"}, {"model": "BDK09（CCD5102）", "img": "TrainIconBDK09.png", "maker": "中车长春轨道客车股份有限公司/北京地铁车辆装备有限公司", "line": "1号线-八通线", "spec": "90 km/h · 6准B · 3M3T · GoA2 · 28组 · 2025-2026造", "color": "#C23A30", "signalling": "卡斯柯 Urbalis 888 CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "BDK09（CCD5102）型为北京1号线-八通线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6准B编组、3M3T动拖配置。", "fleet": "01 001–01 028（拟覆盖原DKZ4编号，陆续上线）"}, {"model": "CCD5116", "img": "TrainIconBDK09.png", "maker": "中车长春轨道客车股份有限公司", "line": "1号线-八通线", "spec": "90 km/h · 6准B · 3M3T · GoA2 · 6组 · 2026-2027造", "color": "#C23A30", "signalling": "卡斯柯 Urbalis 888 CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "CCD5116型为北京1号线-八通线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6准B编组、3M3T动拖配置。"}, {"model": "BJD02", "img": "TrainIconBJD02.png", "maker": "北京地铁车辆装备有限公司", "line": "2号线", "spec": "80 km/h · 6准B · 3M3T · GoA2 · 20组 · 2007-2008造", "color": "#006098", "signalling": "卡斯柯 Urbalis 888 CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "BJD02型为北京2号线使用的地铁列车，由北京地铁车辆装备有限公司制造，采用6准B编组、3M3T动拖配置。"}, {"model": "DKZ16(B)", "img": "TrainIconDKZ16B.png", "maker": "中车长春轨道客车股份有限公司", "line": "2号线", "spec": "80 km/h · 6准B · 3M3T · GoA2 · 30组 · 2007-2008造", "color": "#006098", "motor": "三菱 MB-5114-B / MB-5114-B2 三相异步电机，180 kW", "signalling": "卡斯柯 Urbalis 888 CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "DKZ16(B)型为北京2号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6准B编组、3M3T动拖配置。", "fleet": "02 001–02 050（与BJD02合计50组，批次划分未核）"}, {"model": "SFM86", "img": "TrainIconSFM86.png", "maker": "中车青岛四方机车车辆股份有限公司", "line": "3号线", "spec": "90 km/h · 4A · 3M1T · GoA4 · 18组 · 2021-2023造", "color": "#D90627", "signalling": "CBTC，GoA4", "mt": "3M1T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "SFM86型为北京3号线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用4A编组、3M1T动拖配置。", "fleet": "03 021–03 038"}, {"model": "ZBM06", "img": "TrainIconZBM06.png", "maker": "河北京车轨道交通车辆装备有限公司", "line": "3号线", "spec": "90 km/h · 4A · 3M1T · GoA4 · 20组 · 2021-2023造", "color": "#D90627", "signalling": "CBTC，GoA4", "mt": "3M1T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "ZBM06型为北京3号线使用的地铁列车，由河北京车轨道交通车辆装备有限公司制造，采用4A编组、3M1T动拖配置。", "fleet": "03 001–03 020"}, {"model": "SFM05", "maker": "中车青岛四方机车车辆股份有限公司", "line": "4号线(含大兴线)", "spec": "80 km/h · 6B · 3M3T · GoA2 · 86组 · 2008-2011造", "color": "#008E9C", "motor": "庞巴迪 MJC 220-1 三相异步电机，180 kW", "signalling": "SelTrac CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "SFM05型为北京4号线(含大兴线)使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用6B编组、3M3T动拖配置。", "fleet": "001–053、061–093", "img": "TrainIconSFM05.png"}, {"model": "DKZ13(B)", "maker": "中车长春轨道客车股份有限公司/北京地铁车辆装备有限公司", "line": "5号线", "spec": "90 km/h · 6B · 3M3T · GoA2 · 61组 · 2006-2011造", "color": "#A6217F", "motor": "日立 HS34532-02RB 三相异步电机，180 kW", "signalling": "CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "DKZ13(B)型为北京5号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6B编组、3M3T动拖配置。", "fleet": "05 001–05 061", "img": "TrainIconDKZ13B.png"}, {"model": "DKZ47(B)", "img": "TrainIconDKZ47B.png", "maker": "中车长春轨道客车股份有限公司/北京地铁车辆装备有限公司", "line": "6号线", "spec": "110 km/h · 8B · 6M2T · GoA2 · 64组 · 2011-2014造", "color": "#D29700", "signalling": "卡斯柯 Urbalis CBTC，GoA2", "mt": "6M2T", "power": "DC 1500V 接触网供电", "opSpeed": "100 km/h", "desc": "DKZ47(B)型为北京6号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用8B编组、6M2T动拖配置。", "fleet": "06 001–06 064"}, {"model": "DKZ106", "img": "TrainIconDKZ106.png", "maker": "中车长春轨道客车股份有限公司/北京地铁车辆装备有限公司", "line": "6号线", "spec": "110 km/h · 8B · 6M2T · GoA2 · 20组 · 2018-2019造", "color": "#D29700", "signalling": "卡斯柯 Urbalis CBTC，GoA2", "mt": "6M2T", "power": "DC 1500V 接触网供电", "opSpeed": "100 km/h", "desc": "DKZ106型为北京6号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用8B编组、6M2T动拖配置。", "fleet": "06 065–06 084"}, {"model": "ZBM13", "img": "TrainIconZBM13.png", "maker": "河北京车轨道交通车辆装备有限公司", "line": "6号线", "spec": "110 km/h · 8B · 6M2T · GoA2 · 8组 · 2023-2024造", "color": "#D29700", "signalling": "卡斯柯 Urbalis CBTC，GoA2", "mt": "6M2T", "power": "DC 1500V 接触网供电", "opSpeed": "100 km/h", "desc": "ZBM13型为北京6号线使用的地铁列车，由河北京车轨道交通车辆装备有限公司制造，采用8B编组、6M2T动拖配置。", "fleet": "06 085–06 092"}, {"model": "BDK01", "maker": "北京地铁车辆装备有限公司", "line": "7号线", "spec": "110 km/h · 8B · 6M2T · GoA2 · 35组 · 2012-2013造", "color": "#F6C582", "motor": "中车株洲电机 YQ-190-9 三相异步电机，190 kW", "signalling": "北京交控科技 LCF-300 CBTC，GoA2", "mt": "6M2T", "power": "DC 1500V 第三轨供电", "opSpeed": "80 km/h", "desc": "BDK01型为北京7号线使用的地铁列车，由北京地铁车辆装备有限公司制造，采用8B编组、6M2T动拖配置。", "fleet": "07 001–07 035"}, {"model": "BDK05", "maker": "北京地铁车辆装备有限公司", "line": "7号线", "spec": "110 km/h · 8B · 6M2T · GoA2 · 33组 · 2018-2019造", "color": "#F6C582", "motor": "中车株洲电机 YQ-190-9 三相异步电机，190 kW", "signalling": "北京交控科技 LCF-300 CBTC，GoA2", "mt": "6M2T", "power": "DC 1500V 第三轨供电", "opSpeed": "80 km/h", "desc": "BDK05型为北京7号线使用的地铁列车，由北京地铁车辆装备有限公司制造，采用8B编组、6M2T动拖配置。", "fleet": "07 036–07 068"}, {"model": "SFM12(B)", "maker": "中车青岛四方机车车辆股份有限公司/北京地铁车辆装备有限公司", "line": "8号线", "spec": "90 km/h · 6B · 3M3T · GoA2 · 39组 · 2010-2012造", "color": "#009B6B", "motor": "三菱 MB-5139-A2 三相异步电机，180 kW", "signalling": "中国通号 FZL300 CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "SFM12(B)型为北京8号线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用6B编组、3M3T动拖配置。", "fleet": "08 001–08 039"}, {"model": "SFM42", "maker": "中车青岛四方机车车辆股份有限公司", "line": "8号线", "spec": "90 km/h · 6B · 3M3T · GoA2 · 73组 · 2016-2018造", "color": "#009B6B", "motor": "中车株洲电机 YQ-190-24 三相异步电机，180 kW（个别车组为永磁同步电机试验车）", "signalling": "中国通号 FZL300 CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "SFM42型为北京8号线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用6B编组、3M3T动拖配置。", "fleet": "08 040–08 112"}, {"model": "DKZ33(B)", "maker": "中车长春轨道客车股份有限公司", "line": "9号线", "spec": "90 km/h · 6B · 3M3T · GoA2 · 24组 · 2011-2012造", "color": "#8FC31F", "motor": "湘潭电机 YQ-180-5 系列三相异步电机，180 kW", "signalling": "卡斯柯 Urbalis 888 CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "DKZ33(B)型为北京9号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6B编组、3M3T动拖配置。", "fleet": "09 001–09 024"}, {"model": "BDK04", "maker": "北京地铁车辆装备有限公司", "line": "9号线", "spec": "90 km/h · 6B · 3M3T · GoA2 · 14组 · 2018-2019造", "color": "#8FC31F", "motor": "湘潭电机 YQ-180-5 系列三相异步电机，180 kW", "signalling": "卡斯柯 Urbalis 888 CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "BDK04型为北京9号线使用的地铁列车，由北京地铁车辆装备有限公司制造，采用6B编组、3M3T动拖配置。", "fleet": "09 025–09 038"}, {"model": "DKZ15(B)", "maker": "中车长春轨道客车股份有限公司", "line": "10号线", "spec": "90 km/h · 6B · 3M3T · GoA2 · 43组 · 2007造", "color": "#009BC0", "motor": "东洋电机原设计 TDK-6175-C 三相异步电机，180 kW", "signalling": "西门子 Trainguard MT CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "DKZ15(B)型为北京10号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6B编组、3M3T动拖配置。", "fleet": "10 001–10 043"}, {"model": "DKZ34(B)", "maker": "中车长春轨道客车股份有限公司/北京地铁车辆装备有限公司/中车大连机车车辆有限公司", "line": "10号线", "spec": "90 km/h · 6B · 3M3T · GoA2 · 73组 · 2011-2013造", "color": "#009BC0", "motor": "YQ-180-5B 三相异步电机，180 kW", "signalling": "西门子 Trainguard MT CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "DKZ34(B)型为北京10号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6B编组、3M3T动拖配置。", "fleet": "10 044–10 116"}, {"model": "ZBM04 (BRMA01)", "maker": "河北京车轨道交通车辆装备有限公司", "line": "11号线", "spec": "110 km/h · 4A · 3M1T · GoA4 · 5组 · 2021-2022造", "color": "#ED796B", "signalling": "北京交控科技 CBTC，GoA4", "mt": "3M1T", "power": "DC 1500V 接触网供电", "opSpeed": "100 km/h", "desc": "ZBM04 (BRMA01)型为北京11号线使用的地铁列车，由河北京车轨道交通车辆装备有限公司制造，采用4A编组、3M1T动拖配置。", "fleet": "11 001–11 005"}, {"model": "ZBM05 (BRMA11)", "maker": "河北京车轨道交通车辆装备有限公司", "line": "12号线", "spec": "90 km/h · 4A · 3M1T · GoA4 · 46组 · 2021-2023造", "color": "#9C4F01", "signalling": "中国通号全自动运行信号系统，GoA4", "mt": "3M1T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "ZBM05 (BRMA11)型为北京12号线使用的地铁列车，由河北京车轨道交通车辆装备有限公司制造，采用4A编组、3M1T动拖配置。", "fleet": "12 001–12 084（与CCD5049合计，批次划分未核）"}, {"model": "CCD5049", "maker": "中车长春轨道客车股份有限公司", "line": "12号线", "spec": "90 km/h · 4A · 3M1T · GoA4 · 40组 · 2022-2023造", "color": "#9C4F01", "signalling": "中国通号全自动运行信号系统，GoA4", "mt": "3M1T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "CCD5049型为北京12号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用4A编组、3M1T动拖配置。", "fleet": "12 001–12 084（与ZBM05合计，批次划分未核）"}, {"model": "DKZ6(B)", "maker": "中车长春轨道客车股份有限公司", "line": "13号线", "spec": "80 km/h · 6准B · 3M3T · GoA1 · 1组 · 2002造", "color": "#F9E700", "motor": "日立 HS34532-01RB 三相异步电机，180 kW", "signalling": "ATP，GoA1", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "DKZ6(B)型为北京13号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6准B编组、3M3T动拖配置。", "fleet": "H402"}, {"model": "DKZ5（B）", "maker": "中车长春轨道客车股份有限公司/北京地铁车辆装备有限公司", "line": "13号线", "spec": "80 km/h · 6准B · 3M3T · GoA1 · 55组 · 2002-2004造", "color": "#F9E700", "motor": "日立 HS34532-01RB 三相异步电机，180 kW", "signalling": "ATP，GoA1", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "DKZ5（B）型为北京13号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6准B编组、3M3T动拖配置。", "fleet": "H401、H403–H456"}, {"model": "ZBM15 (BRMB11)", "maker": "河北京车轨道交通车辆装备有限公司", "line": "13号线/18号线", "spec": "100 km/h · 6准B · 4M2T · GoA3 · 44组 · 2023-2026造", "color": "#F9E700", "motor": "天津纵西 ZXAM1902A-4A / ZXAM1902A-4S 三相异步电机，190 kW", "signalling": "CBTC，GoA3", "mt": "4M2T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "ZBM15 (BRMB11)型为北京13号线/18号线使用的地铁列车，由河北京车轨道交通车辆装备有限公司制造，采用6准B编组、4M2T动拖配置。", "fleet": "13 001–13 021、18 024–18 044"}, {"model": "CCD5091", "maker": "中车长春轨道客车股份有限公司", "line": "13号线/18号线", "spec": "100 km/h · 6准B · 4M2T · GoA3 · 9组 · 2024-2026造", "color": "#F9E700", "motor": "天津纵西 ZXAM1902A-4S 三相异步电机，190 kW", "signalling": "CBTC，GoA3", "mt": "4M2T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "CCD5091型为北京13号线/18号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6准B编组、4M2T动拖配置。", "fleet": "18 045–18 053"}, {"model": "ZBM18 (BRMB12)", "maker": "河北京车轨道交通车辆装备有限公司", "line": "13号线", "spec": "100 km/h · 6准B · 4M2T · GoA3 · 53组 · 2026-2027造", "color": "#F9E700", "signalling": "CBTC，GoA3", "mt": "4M2T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "ZBM18 (BRMB12)型为北京13号线使用的地铁列车，由河北京车轨道交通车辆装备有限公司制造，采用6准B编组、4M2T动拖配置。", "fleet": "H418–H419（增购中）"}, {"model": "DKZ53", "maker": "中车长春轨道客车股份有限公司", "line": "14号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 38组 · 2012造", "color": "#D5A7A1", "motor": "庞巴迪原设计 MJA 250-18 三相异步电机，200 kW", "signalling": "北京交控科技 CBTC，GoA2", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "DKZ53型为北京14号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6A编组、4M2T动拖配置。", "fleet": "201–238"}, {"model": "SFM18", "maker": "中车青岛四方机车车辆股份有限公司", "line": "14号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 25组 · 2012-2014造", "color": "#D5A7A1", "motor": "庞巴迪原设计 MJA 250-18 三相异步电机，200 kW", "signalling": "北京交控科技 CBTC，GoA2", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "SFM18型为北京14号线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用6A编组、4M2T动拖配置。", "fleet": "239–263"}, {"model": "DKZ31", "maker": "中车长春轨道客车股份有限公司/北京地铁车辆装备有限公司", "line": "15号线", "spec": "110 km/h · 6B · 4M2T · GoA2 · 32组 · 2010造", "color": "#5B2C68", "motor": "阿尔斯通原设计 4ECA-2120-C 三相异步电机，200 kW", "signalling": "日本信号 SPARCS CBTC，GoA2", "mt": "4M2T", "power": "DC 750V 第三轨供电", "opSpeed": "100 km/h", "desc": "DKZ31型为北京15号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6B编组、4M2T动拖配置。", "fleet": "15 033–15 034"}, {"model": "DKZ31", "maker": "中车长春轨道客车股份有限公司/北京地铁车辆装备有限公司", "line": "15号线", "spec": "110 km/h · 6B · 4M2T · GoA2 · 2组 · 2013-2014造", "color": "#5B2C68", "motor": "阿尔斯通原设计 4ECA-2120-C 三相异步电机，200 kW", "signalling": "日本信号 SPARCS CBTC，GoA2", "mt": "4M2T", "power": "DC 750V 第三轨供电", "opSpeed": "100 km/h", "desc": "DKZ31型为北京15号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6B编组、4M2T动拖配置。", "fleet": "15 033–15 034"}, {"model": "BDK08", "maker": "河北京车轨道交通车辆装备有限公司", "line": "15号线", "spec": "120 km/h · 6B · 4M2T · GoA2 · 22组 · 2022-2024造", "color": "#5B2C68", "motor": "阿尔斯通原设计 4ECA-2120-C 三相异步电机，200 kW", "signalling": "日本信号 SPARCS CBTC，GoA2", "mt": "4M2T", "power": "DC 750V 第三轨供电", "opSpeed": "100 km/h", "desc": "BDK08型为北京15号线使用的地铁列车，由河北京车轨道交通车辆装备有限公司制造，采用6B编组、4M2T动拖配置。", "fleet": "15 035–15 056"}, {"model": "DKZ93", "maker": "中车长春轨道客车股份有限公司", "line": "16号线", "spec": "90 km/h · 8A · 6M2T · GoA2 · 35组 · 2016-2020造", "color": "#76A32E", "motor": "庞巴迪原设计 MJA 250-23 三相异步电机，200 kW", "signalling": "CBTC，GoA2", "mt": "6M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "DKZ93型为北京16号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用8A编组、6M2T动拖配置。", "fleet": "301–335"}, {"model": "SFM40", "maker": "中车青岛四方机车车辆股份有限公司", "line": "16号线", "spec": "90 km/h · 8A · 6M2T · GoA2 · 29组 · 2016-2020造", "color": "#76A32E", "motor": "庞巴迪原设计 MJA 250-23 三相异步电机，200 kW", "signalling": "CBTC，GoA2", "mt": "6M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "SFM40型为北京16号线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用8A编组、6M2T动拖配置。", "fleet": "336–364"}, {"model": "CCD5035", "maker": "中车长春轨道客车股份有限公司", "line": "17号线", "spec": "110 km/h · 8A · 6M2T · GoA4 · 38组 · 2021-2024造", "color": "#00A9A9", "motor": "庞巴迪原设计 MJA 250-36 三相异步电机，250 kW", "signalling": "北京交控科技全自动运行系统，GoA4", "mt": "6M2T", "power": "DC 1500V 接触网供电", "opSpeed": "100 km/h", "desc": "CCD5035型为北京17号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用8A编组、6M2T动拖配置。", "fleet": "539–578"}, {"model": "SFM79", "maker": "中车青岛四方机车车辆股份有限公司", "line": "17号线", "spec": "120 km/h · 8A · 6M2T · GoA4 · 38组 · 2021-2024造", "color": "#00A9A9", "motor": "庞巴迪原设计 MJA 250-36 三相异步电机，250 kW", "signalling": "北京交控科技全自动运行系统，GoA4", "mt": "6M2T", "power": "DC 1500V 接触网供电", "opSpeed": "100 km/h", "desc": "SFM79型为北京17号线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用8A编组、6M2T动拖配置。", "fleet": "501–538"}, {"model": "CCD5034", "maker": "中车长春轨道客车股份有限公司", "line": "19号线", "spec": "140 km/h · 8A · 6M2T · GoA4 · 15组 · 2021造", "color": "#D6ABC1", "signalling": "北京交控科技全自动运行系统，GoA4", "mt": "6M2T", "power": "DC 1500V 接触网供电", "opSpeed": "100 km/h", "desc": "CCD5034型为北京19号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用8A编组、6M2T动拖配置。", "fleet": "19 016–19 025"}, {"model": "SFM80", "maker": "中车青岛四方机车车辆股份有限公司", "line": "19号线", "spec": "135 km/h · 8A · 6M2T · GoA4 · 10组 · 2021造", "color": "#D6ABC1", "signalling": "北京交控科技全自动运行系统，GoA4", "mt": "6M2T", "power": "DC 1500V 接触网供电", "opSpeed": "100 km/h", "desc": "SFM80型为北京19号线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用8A编组、6M2T动拖配置。", "fleet": "19 001–19 015"}, {"model": "ZBS01 (BRSD01)", "maker": "河北京车轨道交通车辆装备有限公司", "line": "市郊22号线", "spec": "160 km/h · 8D · 6M2T · GoA4 · 1组 · 2020-06-05造", "color": "#F4C1CA", "note": "样车：2020-06-05进入调试（首个批量订单项目）。", "signalling": "GoA4（信号系统未核）", "mt": "6M2T", "desc": "ZBS01 (BRSD01)型为北京市郊22号线使用的地铁列车，由河北京车轨道交通车辆装备有限公司制造，采用8D编组、6M2T动拖配置。"}, {"model": "ZBS06 (BRSD11)", "maker": "河北京车轨道交通车辆装备有限公司", "line": "市郊22号线/市郊23号线", "spec": "160 km/h · 8D · 6M2T · GoA4 · 48组 · 2024-2026造", "color": "#F4C1CA", "note": "订单：48列，车号22 001–22 048；2023-12-20发布招标计划，2024-03-05正式招标，2024年4月河北京车开始试制；载客量1814人，座位400余个。", "signalling": "GoA4（信号系统未核）", "mt": "6M2T", "desc": "ZBS06 (BRSD11)型为北京市郊22号线/市郊23号线使用的地铁列车，由河北京车轨道交通车辆装备有限公司制造，采用8D编组、6M2T动拖配置。", "fleet": "22 001–22 048"}, {"model": "DKZ32(B)", "maker": "中车长春轨道客车股份有限公司", "line": "亦庄线(24号线)", "spec": "90 km/h · 6B · 3M3T · GoA2 · 23组 · 2010造", "color": "#E40077", "signalling": "北京交控科技 LCF-300 CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "DKZ32(B)型为北京亦庄线(24号线)使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6B编组、3M3T动拖配置。", "fleet": "YZ001–YZ023"}, {"model": "CED5001", "maker": "北京中车长客二七轨道装备有限公司/北京地铁车辆装备有限公司", "line": "亦庄线(24号线)", "spec": "90 km/h · 6B · 4M2T · GoA2 · 4组 · 2023-2024造", "color": "#E40077", "signalling": "北京交控科技 LCF-300 CBTC，GoA2", "mt": "4M2T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "CED5001型为北京亦庄线(24号线)使用的地铁列车，由北京中车长客二七轨道装备有限公司制造，采用6B编组、4M2T动拖配置。", "fleet": "YZ024–YZ027"}, {"model": "BJD01", "maker": "中车长春轨道客车股份有限公司/北京地铁车辆装备有限公司", "line": "房山线(25号线)/9号线", "spec": "110 km/h · 6B · 4M2T · GoA2 · 21组 · 2010造", "color": "#E46022", "motor": "中车株洲电机 YQ-190-3 三相异步电机，190 kW", "signalling": "卡斯柯 Urbalis 888 CBTC，GoA2", "mt": "4M2T", "power": "DC 750V 第三轨供电", "opSpeed": "100 km/h", "desc": "BJD01型为北京房山线(25号线)/9号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6B编组、4M2T动拖配置。", "fleet": "FS001–FS021"}, {"model": "DKZ76", "maker": "中车长春轨道客车股份有限公司", "line": "燕房线(25号线)", "spec": "90 km/h · 4B · 2M2T · GoA4 · 15组 · 2015-2016造", "color": "#E46022", "signalling": "北京交控科技全自动运行系统，GoA4", "mt": "2M2T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "DKZ76型为北京燕房线(25号线)使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用4B编组、2M2T动拖配置。", "fleet": "YF001–YF015"}, {"model": "SFM16", "maker": "中车青岛四方机车车辆股份有限公司", "line": "燕房线(25号线)", "spec": "100 km/h · 4B · 2M2T · GoA4 · 1组 · 2017造", "color": "#E46022", "motor": "中车株洲电机 YQ-190-3A 三相异步电机", "signalling": "北京交控科技全自动运行系统，GoA4", "mt": "2M2T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "SFM16型为北京燕房线(25号线)使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用4B编组、2M2T动拖配置。", "fleet": "YF016"}, {"model": "BDK03", "maker": "北京地铁车辆装备有限公司", "line": "房山线(25号线)/9号线", "spec": "110 km/h · 6B · 4M2T · GoA2 · 23组 · 2019-2020造", "color": "#E46022", "motor": "中车株洲电机 YQ-190-3 三相异步电机，190 kW", "signalling": "卡斯柯 Urbalis 888 CBTC，GoA2", "mt": "4M2T", "power": "DC 750V 第三轨供电", "opSpeed": "100 km/h", "desc": "BDK03型为北京房山线(25号线)/9号线使用的地铁列车，由北京地铁车辆装备有限公司制造，采用6B编组、4M2T动拖配置。", "fleet": "FS022–FS044"}, {"model": "BGM01", "maker": "中车唐山机车车辆有限公司", "line": "S1线(26号线)", "spec": "110 km/h · 6x · 6M · GoA3 · 10组 · 2016-2017造", "color": "#B35A20", "signalling": "CBTC，GoA3", "mt": "6M", "power": "DC 1500V 两侧接触轨供电", "opSpeed": "100 km/h", "desc": "BGM01型为北京S1线使用的中低速磁浮列车，由中车唐山机车车辆有限公司制造，采用6x编组。", "fleet": "S1001–S1010"}, {"model": "SFM13(B)", "maker": "中车青岛四方机车车辆股份有限公司", "line": "昌平线(27号线)", "spec": "135 km/h · 6B · 4M2T · GoA2 · 15组 · 2010-2011造", "color": "#DE82B2", "motor": "三菱原设计 MB-5139-A2 三相异步电机，180 kW", "signalling": "CBTC，GoA2", "mt": "4M2T", "power": "DC 750V 第三轨供电", "opSpeed": "100 km/h", "desc": "SFM13(B)型为北京昌平线(27号线)使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用6B编组、4M2T动拖配置。", "fleet": "CP001–CP015"}, {"model": "SFM21", "maker": "中车青岛四方机车车辆股份有限公司", "line": "昌平线(27号线)", "spec": "135 km/h · 6B · 4M2T · GoA2 · 12组 · 2014-2015造", "color": "#DE82B2", "motor": "三菱原设计 MB-5139-A2 三相异步电机，180 kW", "signalling": "CBTC，GoA2", "mt": "4M2T", "power": "DC 750V 第三轨供电", "opSpeed": "100 km/h", "desc": "SFM21型为北京昌平线(27号线)使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用6B编组、4M2T动拖配置。", "fleet": "CP028–CP032"}, {"model": "SFM21", "maker": "中车青岛四方机车车辆股份有限公司", "line": "昌平线(27号线)", "spec": "135 km/h · 6B · 4M2T · GoA2 · 5组 · 2017-2018造", "color": "#DE82B2", "motor": "三菱原设计 MB-5139-A2 三相异步电机，180 kW", "signalling": "CBTC，GoA2", "mt": "4M2T", "power": "DC 750V 第三轨供电", "opSpeed": "100 km/h", "desc": "SFM21型为北京昌平线(27号线)使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用6B编组、4M2T动拖配置。", "fleet": "CP028–CP032"}, {"model": "BDK07", "maker": "北京地铁车辆装备有限公司", "line": "昌平线(27号线)", "spec": "110 km/h · 6B · 4M2T · GoA2 · 18组 · 2020-2022造", "color": "#DE82B2", "motor": "中车株洲电机 YQ-190 系列三相异步电机，190 kW", "signalling": "CBTC，GoA2", "mt": "4M2T", "power": "DC 750V 第三轨供电", "opSpeed": "100 km/h", "desc": "BDK07型为北京昌平线(27号线)使用的地铁列车，由北京地铁车辆装备有限公司制造，采用6B编组、4M2T动拖配置。", "fleet": "CP033–CP050"}, {"model": "SFM93", "maker": "中车青岛四方机车车辆股份有限公司", "line": "昌平线(27号线)", "spec": "135 km/h · 6B · 4M2T · GoA2 · 18组 · 2020-2022造", "color": "#DE82B2", "motor": "中车株洲电机 YQ-190 系列三相异步电机，190 kW", "signalling": "CBTC，GoA2", "mt": "4M2T", "power": "DC 750V 第三轨供电", "opSpeed": "100 km/h", "desc": "SFM93型为北京昌平线(27号线)使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用6B编组、4M2T动拖配置。", "fleet": "CP051–CP068"}, {"model": "Sirio", "maker": "中车大连机车车辆有限公司/珠海中车装备工程有限公司", "line": "西郊线", "spec": "80 km/h · 5x · 2M1T2F · GoA1 · 31组 · 2017-2018造", "color": "#E50619", "motor": "三相异步牵引电机，单台 106 kW（型号未核）", "signalling": "移动闭塞，GoA1", "mt": "2M1T2F", "power": "DC 750V 接触网供电", "opSpeed": "70 km/h", "desc": "Sirio型为北京西郊线使用的有轨电车，由中车大连机车车辆有限公司制造，采用5x编组。", "fleet": "XJ 001–XJ 031"}, {"model": "QKZ5(B)", "maker": "长春长客-庞巴迪轨道车辆有限公司", "line": "首都机场线", "spec": "110 km/h · 4LA · 4M · GoA3 · 10组 · 2007-2008造", "color": "#A29BBB", "motor": "直线感应电机（型号/功率未核）", "signalling": "卡斯柯 Urbalis 888 CBTC，GoA3", "mt": "4M", "power": "DC 750V 第三轨供电", "opSpeed": "90 km/h", "desc": "QKZ5(B)型为北京首都机场线使用的市域/机场快轨列车，由长春长客-庞巴迪轨道车辆有限公司制造，采用4LA编组。", "fleet": "L1 101–L1 110"}, {"model": "CCD3004", "maker": "长春长客-庞巴迪轨道车辆有限公司", "line": "首都机场线", "spec": "110 km/h · 4LA · 4M · GoA3 · 5组 · 2021造", "color": "#A29BBB", "motor": "直线感应电机（型号/功率未核）", "signalling": "卡斯柯 Urbalis 888 CBTC，GoA3", "mt": "4M", "power": "DC 750V 第三轨供电", "opSpeed": "90 km/h", "desc": "CCD3004型为北京首都机场线使用的市域/机场快轨列车，由长春长客-庞巴迪轨道车辆有限公司制造，采用4LA编组。", "fleet": "L1 111–L1 115"}, {"model": "GSYE20", "maker": "中车青岛四方机车车辆股份有限公司", "line": "大兴机场线", "spec": "160 km/h · 8D · 4M4T · GoA4 · 8组 · 2019造", "color": "#004A9F", "signalling": "北京交控科技/卡斯柯全自动运行系统，GoA4", "mt": "4M4T", "power": "AC 25kV 接触网供电", "opSpeed": "160 km/h", "desc": "GSYE20型为北京大兴机场线使用的市域/机场快轨列车，由中车青岛四方机车车辆股份有限公司制造，采用8D编组。", "fleet": "JC001–JC008"}, {"model": "暂无型号", "maker": "中车长春轨道客车股份有限公司", "line": "大兴机场线", "spec": "160 km/h · 8D · 4M4T · GoA4 · 1组 · 2019造", "color": "#004A9F", "signalling": "北京交控科技/卡斯柯全自动运行系统，GoA4", "mt": "4M4T", "power": "AC 25kV 接触网供电", "opSpeed": "160 km/h", "desc": "该批次为北京大兴机场线的8D编组列车，由中车长春轨道客车股份有限公司制造，公开资料中暂未见确定型号。", "fleet": "JC009–JC010（维基记为CJ3市域型2组）"}, {"model": "GSYE23", "maker": "中车青岛四方机车车辆股份有限公司", "line": "大兴机场线", "spec": "160 km/h · 4D · 2M2T · GoA4 · 4组 · 2020造", "color": "#004A9F", "signalling": "北京交控科技/卡斯柯全自动运行系统，GoA4", "mt": "2M2T", "power": "AC 25kV 接触网供电", "opSpeed": "160 km/h", "desc": "GSYE23型为北京大兴机场线使用的市域/机场快轨列车，由中车青岛四方机车车辆股份有限公司制造，采用4D编组。", "fleet": "JC401–JC404"}, {"model": "ZBS04", "maker": "河北京车轨道交通车辆装备有限公司", "line": "大兴机场线", "spec": "160 km/h · 8D · 4M4T · GoA4 · 1组 · 2023造", "color": "#004A9F", "signalling": "北京交控科技/卡斯柯全自动运行系统，GoA4", "mt": "4M4T", "power": "AC 25kV 接触网供电", "opSpeed": "160 km/h", "desc": "ZBS04型为北京大兴机场线使用的市域/机场快轨列车，由河北京车轨道交通车辆装备有限公司制造，采用8D编组。"}, {"model": "XYGYG120QM", "maker": "沈阳新阳光机电科技有限公司", "line": "前门大街", "spec": "6 km/h · 1x · 1M · GoA0 · 1组 · 2023造", "color": "#330000", "signalling": "人工驾驶，GoA0", "mt": "1M", "desc": "XYGYG120QM型为北京前门大街使用的有轨电车，由沈阳新阳光机电科技有限公司制造，采用1x编组。"}, {"model": "BQK02", "maker": "北京地铁车辆装备有限公司", "line": "亦庄新城T1线", "spec": "70 km/h · 5x · 2M1T2F · GoA1 · 19组 · 2018造", "color": "#E6081B", "signalling": "GoA1（信号系统未核）", "mt": "2M1T2F", "power": "DC 750V 接触网供电", "opSpeed": "70 km/h", "desc": "BQK02型为北京亦庄新城T1线使用的地铁列车，由北京地铁车辆装备有限公司制造，采用5x编组、2M1T2F动拖配置。", "fleet": "YZ 101–YZ 119"}, {"model": "Innovia APM100", "maker": "庞巴迪运输Bombardier Transportation", "line": "首都国际机场旅客捷运系统", "spec": "60 km/h · 2x · -- · GoA4 · 18组 · 2008造", "color": "#7E74EF", "signalling": "全自动运行系统，GoA4", "desc": "Innovia APM100型为北京首都国际机场旅客捷运系统使用的地铁列车，由庞巴迪运输Bombardier Transportation制造，采用2x编组。"}, {"model": "Innovia APM300R", "maker": "中车浦镇庞巴迪运输系统有限公司", "line": "首都国际机场旅客捷运系统", "spec": "80 km/h · 1x · -- · GoA4 · 9组 · 2021-2022造", "color": "#7E74EF", "signalling": "全自动运行系统，GoA4", "desc": "Innovia APM300R型为北京首都国际机场旅客捷运系统使用的地铁列车，由中车浦镇庞巴迪运输系统有限公司制造，采用1x编组。"}, {"model": "ZBS03 (BRSD02)", "maker": "河北京车轨道交通车辆装备有限公司", "line": "京雄快线/大兴机场线", "spec": "200 km/h · 4D · 2M2T · GoA4 · 1组 · 2022-2023造", "color": "#0868AA", "signalling": "GoA4（信号系统未核）", "mt": "2M2T", "desc": "ZBS03 (BRSD02)型为北京京雄快线/大兴机场线使用的市域/机场快轨列车，由河北京车轨道交通车辆装备有限公司制造，采用4D编组。"}, {"model": "D型城际动车组", "maker": "中车唐山机车车辆有限公司", "line": "京雄快线/大兴机场线", "spec": "200 km/h · 4D · 2M2T · GoA4 · 1组 · 2023-07造", "color": "#0868AA", "signalling": "GoA4（信号系统未核）", "mt": "2M2T", "desc": "D型城际动车组型为北京京雄快线/大兴机场线使用的市域/机场快轨列车，由中车唐山机车车辆有限公司制造，采用4D编组。"}, {"model": "GSYE61", "maker": "中车青岛四方机车车辆股份有限公司", "line": "京雄快线/大兴机场线", "spec": "200 km/h · 8D · 4M4T · GoA4 · 4组 · 2025-2026造", "color": "#0868AA", "signalling": "GoA4（信号系统未核）", "mt": "4M4T", "desc": "GSYE61型为北京京雄快线/大兴机场线使用的市域/机场快轨列车，由中车青岛四方机车车辆股份有限公司制造，采用8D编组。"}, {"model": "暂无 型号", "maker": "中车唐山机车车辆有限公司", "line": "京雄快线/大兴机场线", "spec": "200 km/h · 8D · 4M4T · GoA4 · 7组 · 2025-2026造", "color": "#0868AA", "signalling": "GoA4（信号系统未核）", "mt": "4M4T", "desc": "该批次为北京京雄快线/大兴机场线的8D编组列车，由中车唐山机车车辆有限公司制造，公开资料中暂未见确定型号。"}, {"model": "GSYE62", "maker": "中车青岛四方机车车辆股份有限公司", "line": "京雄快线/大兴机场线", "spec": "200 km/h · 4D · 3M1T · GoA4 · 4组 · 2026造", "color": "#0868AA", "signalling": "GoA4（信号系统未核）", "mt": "3M1T", "desc": "GSYE62型为北京京雄快线/大兴机场线使用的市域/机场快轨列车，由中车青岛四方机车车辆股份有限公司制造，采用4D编组。"}, {"model": "ARCG-6-D", "maker": "重庆艾博瑞威轨道交通设备有限公司", "line": "魏公芳华里", "spec": "7 km/h · 4节编组 · 1M3T · GoA0 · 1组 · 2025造", "color": "#F88ADF", "signalling": "人工驾驶，GoA0", "mt": "1M3T", "desc": "ARCG-6-D型为北京魏公芳华里使用的有轨电车，由重庆艾博瑞威轨道交通设备有限公司制造，采用4节编组编组。"}]}, {"key": "sy", "name": "沈阳", "name_en": "Shenyang", "trains": [{"model": "DKZ18", "maker": "中车长春轨道客车股份有限公司/中车大连机车车辆有限公司", "line": "1号线", "spec": "90 km/h · 6B · 3M3T · GoA2 · 23组 · 2007-2010造", "color": "#FE0000", "motor": "三菱原设计牵引系统三相异步电机，190 kW", "signalling": "Ansaldo STS CBTC，GoA2", "mt": "3M3T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "DKZ18型为沈阳1号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6B编组、3M3T动拖配置。", "fleet": "0101–0123"}, {"model": "SY1", "maker": "中车大连机车车辆有限公司", "line": "1号线", "spec": "90 km/h · 6B · 3M3T · GoA2 · 10组 · 2016造", "color": "#FE0000", "signalling": "Ansaldo STS CBTC，GoA2", "mt": "3M3T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "SY1型为沈阳1号线使用的地铁列车，由中车大连机车车辆有限公司制造，采用6B编组、3M3T动拖配置。", "fleet": "0124–0133"}, {"model": "SY1DY", "maker": "中车大连机车车辆有限公司", "line": "1号线", "spec": "90 km/h · 6B · 3M3T · GoA2 · 27组 · 2024-2025造", "color": "#FE0000", "signalling": "Ansaldo STS CBTC，GoA2", "mt": "3M3T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "SY1DY型为沈阳1号线使用的地铁列车，由中车大连机车车辆有限公司制造，采用6B编组、3M3T动拖配置。", "fleet": "0134–0160"}, {"model": "SFM09", "maker": "中车青岛四方机车车辆股份有限公司", "line": "2号线", "spec": "90 km/h · 6B · 3M3T · GoA2 · 20组 · 2010-2011造", "color": "#F7B52C", "signalling": "CBTC，GoA2", "mt": "3M3T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "SFM09型为沈阳2号线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用6B编组、3M3T动拖配置。", "fleet": "0201–0220"}, {"model": "SFM29", "maker": "中车青岛四方机车车辆股份有限公司", "line": "2号线", "spec": "90 km/h · 6B · 3M3T · GoA2 · 11组 · 2015-2016造", "color": "#F7B52C", "signalling": "CBTC，GoA2", "mt": "3M3T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "SFM29型为沈阳2号线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用6B编组、3M3T动拖配置。", "fleet": "0221–0231"}, {"model": "SYM02", "maker": "中车大连机车车辆有限公司", "line": "2号线", "spec": "90 km/h · 6B · 3M3T · GoA2 · 43组 · 2022-2023造", "color": "#F7B52C", "signalling": "CBTC，GoA2", "mt": "3M3T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "SYM02型为沈阳2号线使用的地铁列车，由中车大连机车车辆有限公司制造，采用6B编组、3M3T动拖配置。", "fleet": "0232–0274"}, {"model": "SYM03", "maker": "中车大连机车车辆有限公司", "line": "3号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 48组 · 2023-2025造", "color": "#E1679E", "signalling": "CBTC，GoA2", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "SYM03型为沈阳3号线使用的地铁列车，由中车大连机车车辆有限公司制造，采用6B编组、4M2T动拖配置。", "fleet": "0301–0348"}, {"model": "SYM04", "maker": "中车大连机车车辆有限公司", "line": "4号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 35组 · 2021-2023造", "color": "#7A439A", "signalling": "CBTC，GoA2", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "SYM04型为沈阳4号线使用的地铁列车，由中车大连机车车辆有限公司制造，采用6B编组、4M2T动拖配置。", "fleet": "0401–0435"}, {"model": "SYM09", "maker": "中车大连机车车辆有限公司", "line": "9号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 30组 · 2018-2019造", "color": "#018CD1", "signalling": "卡斯柯 Urbalis 888 CBTC，GoA2", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "SYM09型为沈阳9号线使用的地铁列车，由中车大连机车车辆有限公司制造，采用6B编组、4M2T动拖配置。", "fleet": "0901–0930"}, {"model": "SYM10", "maker": "中车大连机车车辆有限公司", "line": "10号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 27组 · 2019-2020造", "color": "#81B72E", "signalling": "CBTC，GoA2", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "SYM10型为沈阳10号线使用的地铁列车，由中车大连机车车辆有限公司制造，采用6B编组、4M2T动拖配置。", "fleet": "1001–1027"}, {"model": "QKZ", "maker": "中车长春轨道客车股份有限公司", "line": "沈阳浑南现代有轨电车", "spec": "70 km/h · 3x · 2M1T · GoA0 · 20组 · 2012-2013造", "signalling": "人工驾驶，GoA0", "power": "DC 750V 接触网供电", "desc": "QKZ型为沈阳沈阳浑南现代有轨电车使用的有轨电车，由中车长春轨道客车股份有限公司制造，采用3x编组。"}, {"model": "QKZ", "maker": "中车长春轨道客车股份有限公司", "line": "沈阳浑南现代有轨电车", "spec": "70 km/h · 3x · 2M1T · GoA0 · 30组 · 2014-2016造", "signalling": "人工驾驶，GoA0", "power": "DC 750V 接触网供电", "desc": "QKZ型为沈阳沈阳浑南现代有轨电车使用的有轨电车，由中车长春轨道客车股份有限公司制造，采用3x编组。"}, {"model": "QKZ", "maker": "中车长春轨道客车股份有限公司", "line": "沈阳浑南现代有轨电车", "spec": "70 km/h · 3x · -- · GoA0 · 30组 · 2014-2016造", "signalling": "人工驾驶，GoA0", "power": "DC 750V 接触网供电", "desc": "QKZ型为沈阳沈阳浑南现代有轨电车使用的有轨电车，由中车长春轨道客车股份有限公司制造，采用3x编组。"}, {"model": "SF", "maker": "珠海中车装备工程有限公司", "line": "沈阳浑南现代有轨电车", "spec": "70 km/h · 3x · 2M1T · GoA0 · 5组 · 2020-2021造", "signalling": "人工驾驶，GoA0", "mt": "2M1T", "power": "DC 750V 接触网供电", "desc": "SF型为沈阳沈阳浑南现代有轨电车使用的有轨电车，由珠海中车装备工程有限公司制造，采用3x编组。"}]}, {"key": "sh", "name": "上海", "name_en": "Shanghai", "trains": [{"model": "01A02", "maker": "戴姆勒-克莱斯勒铁路运输系统（Adtranz）", "line": "1号线", "spec": "90 km/h · 8A · 6M2T · GoA2 · 5组 · 1992-1994造", "color": "#E3002B", "motor": "中车株洲电机JD-118A三相异步电动机（改造换装）", "signalling": "GRS Micro Cabmatic ATC（准移动闭塞）", "mt": "6M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "01A02为上海1号线使用的8节A型车，由戴姆勒-克莱斯勒铁路运输系统（Adtranz）制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "111–113、115、116"}, {"model": "01A03", "maker": "戴姆勒-克莱斯勒铁路运输系统（Adtranz）", "line": "1号线", "spec": "90 km/h · 8A · 6M2T · GoA2 · 9组 · 1997-2001造", "color": "#E3002B", "motor": "西门子1TB2010-1GA02三相异步电动机", "signalling": "GRS Micro Cabmatic ATC（准移动闭塞）", "mt": "6M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "01A03为上海1号线使用的8节A型车，由戴姆勒-克莱斯勒铁路运输系统（Adtranz）制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "117–125"}, {"model": "01A04", "maker": "戴姆勒-克莱斯勒铁路运输系统（Adtranz）", "line": "1号线", "spec": "90 km/h · 8A · 6M2T · GoA2 · 12组 · 1997-2001造", "color": "#E3002B", "motor": "西门子1TB2010-1GA02三相异步电动机", "signalling": "GRS Micro Cabmatic ATC（准移动闭塞）", "mt": "6M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "01A04为上海1号线使用的8节A型车，由戴姆勒-克莱斯勒铁路运输系统（Adtranz）制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "126–137"}, {"model": "01A05", "maker": "法国阿尔斯通公司/上海阿尔斯通交通设备有限公司 / 中车南京浦镇车辆有限公司", "line": "1号线", "spec": "90 km/h · 8A · 6M2T · GoA2 · 16组 · 2006-2007造", "color": "#E3002B", "signalling": "GRS Micro Cabmatic ATC（准移动闭塞）", "mt": "6M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "01A05为上海1号线使用的8节A型车，由法国阿尔斯通公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0140–0155"}, {"model": "01A06", "maker": "中车株洲电力机车有限公司", "line": "1号线", "spec": "90 km/h · 8A · 6M2T · GoA2 · 11组 · 2016-2018造", "color": "#E3002B", "signalling": "GRS Micro Cabmatic ATC（准移动闭塞）", "mt": "6M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "01A06为上海1号线使用的8节A型车，由中车株洲电力机车有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0156–0166"}, {"model": "01A07", "maker": "中车株洲电力机车有限公司", "line": "1号线", "spec": "90 km/h · 8A · 6M2T · GoA2 · 20组 · 2018-2020造", "color": "#E3002B", "signalling": "GRS Micro Cabmatic ATC（准移动闭塞）", "mt": "6M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "01A07为上海1号线使用的8节A型车，由中车株洲电力机车有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "01067–01086"}, {"model": "02A01", "maker": "Adtranz-Siemens", "line": "2号线", "spec": "90 km/h · 8A · 6M2T · GoA2 · 16组 · 1999-2001造", "color": "#8CC220", "motor": "西门子1TB2010-1GA02三相异步电动机", "signalling": "卡斯柯TRANAVI CBTC", "mt": "6M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "02A01为上海2号线使用的8节A型车，由Adtranz-Siemens制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "201–216"}, {"model": "02A02", "maker": "中车南京浦镇车辆有限公司/上海轨道交通设备发展有限公司", "line": "2号线", "spec": "90 km/h · 8A · 6M2T · GoA3 · 21组 · 2007-2009造", "color": "#8CC220", "signalling": "卡斯柯TRANAVI CBTC", "mt": "6M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "02A02为上海2号线使用的8节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0233–0253"}, {"model": "02A03", "maker": "上海轨道交通设备发展有限公司/中车南京浦镇车辆有限公司", "line": "2号线", "spec": "90 km/h · 8A · 6M2T · GoA3 · 16组 · 2009-2010造", "color": "#8CC220", "signalling": "卡斯柯TRANAVI CBTC", "mt": "6M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "02A03为上海2号线使用的8节A型车，由上海轨道交通设备发展有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0254–0269"}, {"model": "PM109 (02A04)", "maker": "中车南京浦镇车辆有限公司/上海轨道交通设备发展有限公司", "line": "2号线", "spec": "90 km/h · 8A · 6M2T · GoA3 · 16组 · 2017造", "color": "#8CC220", "signalling": "卡斯柯TRANAVI CBTC", "mt": "6M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM109 (02A04)为上海2号线使用的8节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0270–0285"}, {"model": "02A05", "maker": "中车株洲电力机车有限公司", "line": "2号线", "spec": "90 km/h · 8A · 6M2T · GoA3 · 31组 · 2018-2020造", "color": "#8CC220", "signalling": "卡斯柯TRANAVI CBTC", "mt": "6M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "02A05为上海2号线使用的8节A型车，由中车株洲电力机车有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "02086–02116"}, {"model": "PM216 (03A01)", "maker": "法国阿尔斯通公司/中车南京浦镇车辆有限公司", "line": "3号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 28组 · 2002-2004造", "color": "#FCD600", "signalling": "阿尔斯通SACEM/URBALIS 200准移动闭塞", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM216 (03A01)为上海3号线使用的6节A型车，由法国阿尔斯通公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "301–328"}, {"model": "DKZ58 (03A02)", "maker": "中车长春轨道客车股份有限公司/上海阿尔斯通交通设备有限公司", "line": "3号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 8组 · 2014-2017造", "color": "#FCD600", "signalling": "阿尔斯通SACEM/URBALIS 200准移动闭塞", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "DKZ58 (03A02)为上海3号线使用的6节A型车，由中车长春轨道客车股份有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0329–0336"}, {"model": "04A01", "maker": "中车株洲电力机车有限公司", "line": "4号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 28组 · 2005-2006造", "color": "#461D84", "signalling": "阿尔斯通SACEM/URBALIS 200准移动闭塞", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "04A01为上海4号线使用的6节A型车，由中车株洲电力机车有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0401–0428"}, {"model": "DKZ58 (04A02)", "maker": "中车长春轨道客车股份有限公司/上海阿尔斯通交通设备有限公司", "line": "4号线/3号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 27组 · 2014-2017造", "color": "#461D84", "signalling": "阿尔斯通SACEM/URBALIS 200准移动闭塞", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "DKZ58 (04A02)为上海4号线/3号线使用的6节A型车，由中车长春轨道客车股份有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0429–0455"}, {"model": "05C01", "maker": "上海阿尔斯通交通设备有限公司", "line": "5号线", "spec": "80 km/h · 4C · 2M2T · GoA3 · 17组 · 2002-2004造", "color": "#944D9A", "signalling": "上海电气泰雷兹TSTCBTC 2.0 CBTC", "mt": "2M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "05C01为上海5号线使用的4节C型车，由上海阿尔斯通交通设备有限公司制造。运营最高速度80km/h。", "fleet": "501–513、515–518"}, {"model": "CCD5001 (05C02)", "maker": "中车长春轨道客车股份有限公司/上海阿尔斯通交通设备有限公司", "line": "5号线", "spec": "110 km/h · 6C · 4M2T · GoA3 · 33组 · 2017-2018造", "color": "#944D9A", "signalling": "上海电气泰雷兹TSTCBTC 2.0 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "CCD5001 (05C02)为上海5号线使用的6节C型车，由中车长春轨道客车股份有限公司制造。车辆设计速度110km/h，日常运营最高速度80km/h。", "fleet": "0519–0551"}, {"model": "06C01", "maker": "上海阿尔斯通交通设备有限公司", "line": "6号线", "spec": "80 km/h · 4C · 2M2T · GoA2 · 21组 · 2007-2008造", "color": "#D40068", "signalling": "上海电气泰雷兹SelTrac MS CBTC", "mt": "2M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "06C01为上海6号线使用的4节C型车，由上海阿尔斯通交通设备有限公司制造。运营最高速度80km/h。", "fleet": "0601–0603、0605–0613、0615–0623"}, {"model": "DKZ20 (06C02)", "maker": "中车长春轨道客车股份有限公司/上海阿尔斯通交通设备有限公司", "line": "6号线", "spec": "80 km/h · 4C · 2M2T · GoA2 · 11组 · 2009-2010造", "color": "#D40068", "motor": "日立HS34532-03RB，180kW/台", "signalling": "上海电气泰雷兹SelTrac MS CBTC", "mt": "2M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "DKZ20 (06C02)为上海6号线使用的4节C型车，由中车长春轨道客车股份有限公司制造。运营最高速度80km/h。", "fleet": "0625–0633、0635–0636"}, {"model": "DKZ44 (06C03)", "maker": "中车长春轨道客车股份有限公司/上海阿尔斯通交通设备有限公司", "line": "6号线", "spec": "80 km/h · 4C · 2M2T · GoA2 · 18组 · 2012-2013造", "color": "#D40068", "motor": "日立HS34532-03RB，180kW/台", "signalling": "上海电气泰雷兹SelTrac MS CBTC", "mt": "2M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "DKZ44 (06C03)为上海6号线使用的4节C型车，由中车长春轨道客车股份有限公司制造。运营最高速度80km/h。", "fleet": "0637–0643、0645–0653、0655–0656"}, {"model": "CCD5010 (06C04)", "maker": "中车长春轨道客车股份有限公司/上海阿尔斯通交通设备有限公司", "line": "6号线", "spec": "80 km/h · 4C · 2M2T · GoA2 · 26组 · 2018-2020造", "color": "#D40068", "signalling": "上海电气泰雷兹SelTrac MS CBTC", "mt": "2M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "CCD5010 (06C04)为上海6号线使用的4节C型车，由中车长春轨道客车股份有限公司制造。运营最高速度80km/h。", "fleet": "06057–06082"}, {"model": "DKZ2x (07A01)", "maker": "长春长客-庞巴迪轨道车辆有限公司", "line": "7号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 42组 · 2008-2010造", "color": "#ED6F00", "motor": "庞巴迪MJC 250-1三相异步电动机", "signalling": "上海电气泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "DKZ2x (07A01)为上海7号线使用的6节A型车，由长春长客-庞巴迪轨道车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0701–0742"}, {"model": "DKZ100 (07A02)", "maker": "长春长客-庞巴迪轨道车辆有限公司", "line": "7号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 30组 · 2017-2019造", "color": "#ED6F00", "signalling": "上海电气泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "DKZ100 (07A02)为上海7号线使用的6节A型车，由长春长客-庞巴迪轨道车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0743–0772"}, {"model": "CCD5030 (07A03)", "maker": "中车长春轨道客车股份有限公司", "line": "7号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 7组 · 2019-2020造", "color": "#ED6F00", "signalling": "上海电气泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "CCD5030 (07A03)为上海7号线使用的6节A型车，由中车长春轨道客车股份有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "07073–07079"}, {"model": "08C01", "maker": "上海阿尔斯通交通设备有限公司", "line": "8号线", "spec": "80 km/h · 6C · 4M2T · GoA2 · 28组 · 2006-2008造", "color": "#0094D8", "signalling": "上海电气泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "08C01为上海8号线使用的6节C型车，由上海阿尔斯通交通设备有限公司制造。运营最高速度80km/h。", "fleet": "0801–0828"}, {"model": "DKZ21 (08C02)", "maker": "中车长春轨道客车股份有限公司/上海阿尔斯通交通设备有限公司", "line": "8号线", "spec": "80 km/h · 7C · 5M2T · GoA2 · 18组 · 2008-2010造", "color": "#0094D8", "motor": "日立HS34532-03RB，180kW/台", "signalling": "上海电气泰雷兹SelTrac MS CBTC", "mt": "5M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "DKZ21 (08C02)为上海8号线使用的7节C型车，由中车长春轨道客车股份有限公司制造。运营最高速度80km/h。", "fleet": "0829–0846"}, {"model": "DKZ39 (08C03)", "maker": "中车长春轨道客车股份有限公司/上海阿尔斯通交通设备有限公司", "line": "8号线", "spec": "80 km/h · 7C · 5M2T · GoA2 · 20组 · 2010-2012造", "color": "#0094D8", "motor": "日立HS34532-03RB，180kW/台", "signalling": "上海电气泰雷兹SelTrac MS CBTC", "mt": "5M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "DKZ39 (08C03)为上海8号线使用的7节C型车，由中车长春轨道客车股份有限公司制造。运营最高速度80km/h。", "fleet": "0847–0866"}, {"model": "08C04", "maker": "中车长春轨道客车股份有限公司/上海阿尔斯通交通设备有限公司", "line": "8号线", "spec": "80 km/h · 7C · 5M2T · GoA2 · 24组 · 2018-2020造", "color": "#0094D8", "signalling": "上海电气泰雷兹SelTrac MS CBTC", "mt": "5M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "08C04为上海8号线使用的7节C型车，由中车长春轨道客车股份有限公司制造。运营最高速度80km/h。", "fleet": "08067–08090"}, {"model": "09A01", "maker": "长春长客-庞巴迪轨道车辆有限公司", "line": "9号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 10组 · 2004-2005造", "color": "#87CAED", "motor": "庞巴迪4EBA 4040，220kW/台", "signalling": "上海电气泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "09A01为上海9号线使用的6节A型车，由长春长客-庞巴迪轨道车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0901–0910"}, {"model": "09A02", "maker": "长春长客-庞巴迪轨道车辆有限公司", "line": "9号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 41组 · 2007-2008造", "color": "#87CAED", "motor": "庞巴迪MJC 250-1三相异步电动机", "signalling": "上海电气泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "09A02为上海9号线使用的6节A型车，由长春长客-庞巴迪轨道车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0911–0951"}, {"model": "DKZ87 (09A03)", "maker": "长春长客-庞巴迪轨道车辆有限公司", "line": "9号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 36组 · 2016-2018造", "color": "#87CAED", "signalling": "上海电气泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "DKZ87 (09A03)为上海9号线使用的6节A型车，由长春长客-庞巴迪轨道车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0953–0988"}, {"model": "CCD5018 (09A04)", "maker": "长春长客-庞巴迪轨道车辆有限公司", "line": "9号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 17组 · 2019-2022造", "color": "#87CAED", "signalling": "上海电气泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "CCD5018 (09A04)为上海9号线使用的6节A型车，由长春长客-庞巴迪轨道车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "09089–09105"}, {"model": "PM164 (10A01)", "maker": "中车南京浦镇车辆有限公司/上海阿尔斯通交通设备有限公司", "line": "10号线", "spec": "90 km/h · 6A · 4M2T · GoA4 · 41组 · 2009-2012造", "color": "#C6AFD4", "motor": "阿尔斯通4LCA-2138三相异步电动机", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM164 (10A01)为上海10号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "1001–1041"}, {"model": "PM108 (10A02)", "maker": "中车南京浦镇车辆有限公司/上海阿尔斯通交通设备有限公司", "line": "10号线", "spec": "100 km/h · 6A · 4M2T · GoA4 · 26组 · 2018造", "color": "#C6AFD4", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM108 (10A02)为上海10号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度100km/h，日常运营最高速度80km/h。", "fleet": "10042–10067"}, {"model": "11A01", "maker": "中车株洲电力机车有限公司", "line": "11号线", "spec": "110 km/h · 6A · 4M2T · GoA2 · 66组 · 2008-2010造", "color": "#871C2B", "motor": "西门子1TB2010-1GA02，190kW/台", "signalling": "上海电气泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "11A01为上海11号线使用的6节A型车，由中车株洲电力机车有限公司制造。车辆设计速度110km/h，日常运营最高速度100km/h。", "fleet": "1101–1166"}, {"model": "DKZ4x (11A02)", "maker": "中车长春轨道客车股份有限公司", "line": "11号线", "spec": "110 km/h · 6A · 4M2T · GoA2 · 6组 · 2015-2016造", "color": "#871C2B", "signalling": "上海电气泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "DKZ4x (11A02)为上海11号线使用的6节A型车，由中车长春轨道客车股份有限公司制造。车辆设计速度110km/h，日常运营最高速度100km/h。", "fleet": "1167–1172"}, {"model": "11A03", "maker": "中车株洲电力机车有限公司", "line": "11号线", "spec": "110 km/h · 6A · 4M2T · GoA2 · 10组 · 2015-2016造", "color": "#871C2B", "signalling": "上海电气泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "11A03为上海11号线使用的6节A型车，由中车株洲电力机车有限公司制造。车辆设计速度110km/h，日常运营最高速度100km/h。", "fleet": "1173–1182"}, {"model": "DKZ4x (12A01)", "maker": "长春长客-庞巴迪轨道车辆有限公司", "line": "12号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 41组 · 2012-2013造", "color": "#007B61", "motor": "庞巴迪MJC 250-1三相异步电动机", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "DKZ4x (12A01)为上海12号线使用的6节A型车，由长春长客-庞巴迪轨道车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "1201–1241"}, {"model": "CCD5003 (12A02)", "maker": "长春长客-庞巴迪轨道车辆有限公司", "line": "12号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 15组 · 2017-2018造", "color": "#007B61", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "CCD5003 (12A02)为上海12号线使用的6节A型车，由长春长客-庞巴迪轨道车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "1242–1256"}, {"model": "CCD5019 (12A03)", "maker": "长春长客-庞巴迪轨道车辆有限公司", "line": "12号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 19组 · 2019-2020造", "color": "#007B61", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "CCD5019 (12A03)为上海12号线使用的6节A型车，由长春长客-庞巴迪轨道车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "12057–12075"}, {"model": "PM0U (13A01)", "maker": "中车南京浦镇车辆有限公司", "line": "13号线", "spec": "100 km/h · 6A · 4M2T · GoA2 · 24组 · 2012造", "color": "#E999C0", "motor": "西门子1TB2010-1GA02三相异步电动机", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM0U (13A01)为上海13号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度100km/h，日常运营最高速度80km/h。", "fleet": "1301–1324"}, {"model": "PM085 (13A02)", "maker": "中车南京浦镇车辆有限公司", "line": "13号线", "spec": "100 km/h · 6A · 4M2T · GoA2 · 38组 · 2015造", "color": "#E999C0", "motor": "中车株洲电机YQ-210-1三相异步电动机", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM085 (13A02)为上海13号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度100km/h，日常运营最高速度80km/h。", "fleet": "1325–1362"}, {"model": "PM255 (13A03)", "maker": "中车南京浦镇车辆有限公司", "line": "13号线", "spec": "90 km/h · 6A · 4M2T · GoA3 · 30组 · 2023-2025造", "color": "#E999C0", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM255 (13A03)为上海13号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "PMAAK (13A04)", "maker": "中车南京浦镇车辆有限公司", "line": "13号线", "spec": "90 km/h · 6A · 4M2T · GoA3 · 6组 · 2025造", "color": "#E999C0", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PMAAK (13A04)为上海13号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "PM125 (14A01)", "maker": "中车南京浦镇车辆有限公司", "line": "14号线", "spec": "100 km/h · 8A · 6M2T · GoA4 · 49组 · 2019造", "color": "#626020", "signalling": "上海电气泰雷兹TSTCBTC 2.0 CBTC", "mt": "6M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM125 (14A01)为上海14号线使用的8节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度100km/h，日常运营最高速度80km/h。", "fleet": "14001–14049"}, {"model": "CCD5026 (15A01)", "maker": "中车长春轨道客车股份有限公司/上海阿尔斯通交通设备有限公司", "line": "15号线", "spec": "90 km/h · 6A · 4M2T · GoA4 · 54组 · 2018-2021造", "color": "#BCA886", "signalling": "卡斯柯/阿尔斯通Urbalis CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "CCD5026 (15A01)为上海15号线使用的6节A型车，由中车长春轨道客车股份有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "15001–15054"}, {"model": "16A01", "maker": "中车株洲电力机车有限公司", "line": "16号线", "spec": "120 km/h · 3A · 2M1T · GoA2 · 46组 · 2012造", "color": "#98D1C0", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "2M1T", "power": "DC1500V第三轨供电", "opSpeed": "120 km/h", "desc": "16A01为上海16号线使用的3节A型车，由中车株洲电力机车有限公司制造。运营最高速度120km/h。", "fleet": "1601–1646"}, {"model": "16A02", "maker": "中车株洲电力机车有限公司", "line": "16号线", "spec": "120 km/h · 6A · 4M2T · GoA2 · 15组 · 2019-2020造", "color": "#98D1C0", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V第三轨供电", "opSpeed": "120 km/h", "desc": "16A02为上海16号线使用的6节A型车，由中车株洲电力机车有限公司制造。运营最高速度120km/h。", "fleet": "16047–16061"}, {"model": "DKZ96 (17A01)", "maker": "中车长春轨道客车股份有限公司/上海阿尔斯通交通设备有限公司", "line": "17号线", "spec": "110 km/h · 6A · 4M2T · GoA3 · 26组 · 2017-2018造", "color": "#BC796F", "signalling": "卡斯柯TRANAVI CBTC", "mt": "4M2T", "power": "DC1500V第三轨供电", "opSpeed": "100 km/h", "desc": "DKZ96 (17A01)为上海17号线使用的6节A型车，由中车长春轨道客车股份有限公司制造。车辆设计速度110km/h，日常运营最高速度100km/h。", "fleet": "1701–1728中的26组（17A01合计28组）"}, {"model": "DKZ97 (17A01)", "maker": "中车长春轨道客车股份有限公司/上海阿尔斯通交通设备有限公司", "line": "17号线", "spec": "110 km/h · 6A · 4M2T · GoA3 · 1组 · 2017-2018造", "color": "#BC796F", "signalling": "卡斯柯TRANAVI CBTC", "mt": "4M2T", "power": "DC1500V第三轨供电", "opSpeed": "100 km/h", "desc": "DKZ97 (17A01)为上海17号线使用的6节A型车，由中车长春轨道客车股份有限公司制造。车辆设计速度110km/h，日常运营最高速度100km/h。", "fleet": "1701–1728中的1组（17A01合计28组）"}, {"model": "DKZ98 (17A01)", "maker": "中车长春轨道客车股份有限公司/上海阿尔斯通交通设备有限公司", "line": "17号线", "spec": "110 km/h · 6A · 4M2T · GoA3 · 1组 · 2017-2018造", "color": "#BC796F", "signalling": "卡斯柯TRANAVI CBTC", "mt": "4M2T", "power": "DC1500V第三轨供电", "opSpeed": "100 km/h", "desc": "DKZ98 (17A01)为上海17号线使用的6节A型车，由中车长春轨道客车股份有限公司制造。车辆设计速度110km/h，日常运营最高速度100km/h。", "fleet": "1701–1728中的1组（17A01合计28组）"}, {"model": "CCD5077 (17A02)", "maker": "上海阿尔斯通交通设备有限公司", "line": "17号线", "spec": "110 km/h · 6A · 4M2T · GoA3 · 10组 · 2023-2024造", "color": "#BC796F", "signalling": "卡斯柯TRANAVI CBTC", "mt": "4M2T", "power": "DC1500V第三轨供电", "opSpeed": "100 km/h", "desc": "CCD5077 (17A02)为上海17号线使用的6节A型车，由上海阿尔斯通交通设备有限公司制造。车辆设计速度110km/h，日常运营最高速度100km/h。", "fleet": "17029–17038"}, {"model": "18A01", "maker": "中车株洲电力机车有限公司", "line": "18号线", "spec": "90 km/h · 6A · 4M2T · GoA4 · 50组 · 2019-2021造", "color": "#C4984F", "signalling": "阿尔斯通Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "18A01为上海18号线使用的6节A型车，由中车株洲电力机车有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "18001–18050"}, {"model": "18A02", "maker": "中车株洲电力机车有限公司", "line": "18号线", "spec": "90 km/h · 6A · 4M2T · GoA4 · 6组 · 2024-2025造", "color": "#C4984F", "signalling": "阿尔斯通Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "18A02为上海18号线使用的6节A型车，由中车株洲电力机车有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "PMAP2", "maker": "中车南京浦镇车辆有限公司", "line": "21号线", "spec": "-- · 6A · -- · 37组 · 2025-2026造", "color": "#F7AF00", "signalling": "CBTC移动闭塞（GoA4全自动运行）", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "PMAP2为上海21号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。运营最高速度100km/h。"}, {"model": "PMAP3", "maker": "中车南京浦镇车辆有限公司", "line": "21号线", "spec": "-- · 6A · -- · 6组 · 2026-2027造", "color": "#F7AF00", "signalling": "CBTC移动闭塞（GoA4全自动运行）", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "PMAP3为上海21号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。运营最高速度100km/h。"}, {"model": "Innovia APM300", "maker": "中车浦镇庞巴迪运输系统有限公司", "line": "浦江线", "spec": "80 km/h · 4x · 4M · GoA4 · 11组 · 2017-2018造", "color": "#B5B5B6", "motor": "庞巴迪1512-AF牵引电机", "signalling": "富欣智控JeRail CBTC（GoA4）", "mt": "4M", "power": "DC±375V第三轨供电", "opSpeed": "80 km/h", "desc": "Innovia APM300为上海浦江线使用的胶轮自动导向车辆，由中车浦镇庞巴迪制造。列车采用全自动无人驾驶，运营最高速度80km/h。", "fleet": "T0101–T0111"}, {"model": "CCD5008 (JY01A01)", "maker": "中车长春轨道客车股份有限公司", "line": "浦东国际机场旅客捷运系统东线/浦东国际机场旅客捷运系统西线", "spec": "110 km/h · 4A · 3M1T · GoA3 · 7组 · 2019造", "color": "#FFA501", "mt": "3M1T", "power": "DC1500V第三轨供电（正线）/接触网供电（车辆段）", "opSpeed": "80 km/h", "desc": "CCD5008为浦东国际机场旅客捷运系统使用的4节A型车，由中车长春轨道客车制造。列车在机场隔离区内自动运行，最高运行速度80km/h。"}, {"model": "PM193", "maker": "中车南京浦镇车辆有限公司", "line": "临港新片区中运量1号线", "spec": "80 km/h · 3DRT · 2M1T · GoA4 · 9组 · 2019造", "color": "#0062A8", "signalling": "iDRT数字轨道导向/运行控制系统", "mt": "2M1T", "power": "超级电容储能供电（站台充电）", "opSpeed": "70 km/h", "desc": "PM193为临港新片区中运量1号线使用的数字轨道胶轮电车，由中车南京浦镇车辆制造。车辆靠磁钉导向并以超级电容储能供电，最高运行速度70km/h。"}, {"model": "PM206", "maker": "中车南京浦镇车辆有限公司", "line": "临港新片区中运量2号线", "spec": "80 km/h · 3DRT · 2M1T · GoA4 · 5组 · 2022造", "color": "#0062A8", "signalling": "iDRT数字轨道导向/运行控制系统", "mt": "2M1T", "power": "氢燃料电池动力", "desc": "PM206为临港新片区中运量线路使用的数字轨道胶轮电车，由中车南京浦镇车辆制造。该批车辆采用氢燃料电池动力，公开运营参数有限。"}, {"model": "PM221", "maker": "中车南京浦镇车辆有限公司", "line": "临港新片区中运量3号线", "spec": "80 km/h · 3DRT · 2M1T · GoA4 · 7组 · 2022造", "color": "#0062A8", "signalling": "iDRT数字轨道导向/运行控制系统", "mt": "2M1T", "power": "氢燃料电池动力", "desc": "PM221为临港新片区中运量线路使用的数字轨道胶轮电车，由中车南京浦镇车辆制造。该批车辆采用氢燃料电池动力，公开运营参数有限。"}, {"model": "Citadis 302", "maker": "上海阿尔斯通交通设备有限公司", "line": "松江T1线/松江T2线", "spec": "70 km/h · 5x · 2M1T2F · GoA1 · 30组 · 2017-2019造", "color": "#E50012", "mt": "2M1T2F", "power": "DC750V接触网供电", "opSpeed": "70 km/h", "desc": "Citadis 302为松江有轨电车T1/T2线使用的5模块低地板电车，由上海阿尔斯通制造。车辆由司机驾驶并与道路交通混行区段并存，最高速度70km/h。", "fleet": "SJ0101–SJ0130"}, {"model": "TR-08(4编组)", "maker": "Thyssenkrupp/Siemens", "line": "磁浮线", "spec": "431 km/h · 4x · 4M · GoA4 · 1组 · 2002造", "color": "#008B9A", "motor": "长定子直线同步电机", "mt": "4M", "power": "磁浮轨道分段供电（长定子直线电机）", "opSpeed": "300 km/h", "desc": "TR-08(4编组)为上海磁浮线使用的常导高速磁浮列车，由Thyssenkrupp制造。列车靠长定子直线电机推进，现行运营最高速度300km/h，低于早期431km/h的运行速度。"}, {"model": "TR-08(5编组)", "maker": "Thyssenkrupp/Siemens", "line": "磁浮线", "spec": "431 km/h · 5x · 4M · GoA4 · 2组 · 2002造", "color": "#008B9A", "motor": "长定子直线同步电机", "mt": "4M", "power": "磁浮轨道分段供电（长定子直线电机）", "opSpeed": "300 km/h", "desc": "TR-08(5编组)为上海磁浮线使用的常导高速磁浮列车，由Thyssenkrupp制造。列车靠长定子直线电机推进，现行运营最高速度300km/h，低于早期431km/h的运行速度。"}, {"model": "电力飞车", "maker": "中车长春轨道客车股份有限公司/航空工业成都飞机工业(集团)有限责任公司", "line": "磁浮线", "spec": "500 km/h · 4x · 4M · GoA4 · 1组 · 2008造", "color": "#008B9A", "motor": "长定子直线同步电机", "mt": "4M", "power": "磁浮轨道分段供电（长定子直线电机）", "desc": "电力飞车为国产常导高速磁浮列车，由中车长春轨道客车等研制。作为备用/试验车辆，其公开运营参数有限，设计速度500km/h不等于日常运营速度。"}]}, {"key": "hb", "name": "哈尔滨", "name_en": "Harbin", "trains": [{"model": "DKZ46", "maker": "中车长春轨道客车股份有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 17组 · 2011-2013造", "color": "#E50012", "signalling": "京三制作所信号系统，GoA2", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "DKZ46型为哈尔滨1号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6B编组、4M2T动拖配置。", "fleet": "0101–0117"}, {"model": "CCD5032", "maker": "中车长春轨道客车股份有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 30组 · 2019-2021造", "color": "#47BD44", "signalling": "CBTC，GoA2", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "CCD5032型为哈尔滨2号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6B编组、4M2T动拖配置。", "fleet": "02 01–02 30（后增购至02 36）"}, {"model": "CCD5036", "maker": "中车长春轨道客车股份有限公司", "line": "3号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 2019-2021造", "color": "#FABF00", "signalling": "CBTC，GoA2", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "CCD5036型为哈尔滨3号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6B编组、4M2T动拖配置。"}]}, {"key": "dl", "name": "大连", "name_en": "Dalian", "trains": [{"model": "DLDT-1", "maker": "中车大连机车车辆有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2", "color": "#22AC38", "signalling": "CBTC，GoA2", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "DLDT-1型为大连1号线使用的地铁列车，由中车大连机车车辆有限公司制造，采用6B编组、4M2T动拖配置。"}, {"model": "DLDT-1", "maker": "中车大连机车车辆有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2", "color": "#0097E0", "signalling": "CBTC，GoA2", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "DLDT-1型为大连2号线使用的地铁列车，由中车大连机车车辆有限公司制造，采用6B编组、4M2T动拖配置。"}, {"model": "FG00", "maker": "中车大连机车车辆有限公司", "line": "3号线", "spec": "100 km/h · 4B · 2M2T · GoA2 · 10组 · 2002-2003造", "color": "#E4007F", "signalling": "CBTC，GoA2", "mt": "2M2T", "power": "DC 1500V 接触网供电", "opSpeed": "100 km/h", "desc": "FG00型为大连3号线使用的地铁列车，由中车大连机车车辆有限公司制造，采用4B编组、2M2T动拖配置。", "fleet": "FG0001–FG0010"}, {"model": "FG01", "maker": "中车大连机车车辆有限公司", "line": "3号线", "spec": "100 km/h · 4B · 2M2T · GoA2 · 10组 · 2007-2008造", "color": "#E4007F", "signalling": "CBTC，GoA2", "mt": "2M2T", "power": "DC 1500V 接触网供电", "opSpeed": "100 km/h", "desc": "FG01型为大连3号线使用的地铁列车，由中车大连机车车辆有限公司制造，采用4B编组、2M2T动拖配置。", "fleet": "FG0011–FG0020"}, {"model": "FG02", "maker": "中车大连机车车辆有限公司", "line": "3号线", "spec": "100 km/h · 4B · 2M2T · GoA2 · 8组 · 2007-2008造", "color": "#E4007F", "signalling": "CBTC，GoA2", "mt": "2M2T", "power": "DC 1500V 接触网供电", "opSpeed": "100 km/h", "desc": "FG02型为大连3号线使用的地铁列车，由中车大连机车车辆有限公司制造，采用4B编组、2M2T动拖配置。", "fleet": "FG0021–FG0028"}, {"model": "FG3", "maker": "中车大连机车车辆有限公司", "line": "3号线", "spec": "100 km/h · 4B · 2M2T · GoA2 · 10组 · 2016-2018造", "color": "#E4007F", "signalling": "CBTC，GoA2", "mt": "2M2T", "power": "DC 1500V 接触网供电", "opSpeed": "100 km/h", "desc": "FG3型为大连3号线使用的地铁列车，由中车大连机车车辆有限公司制造，采用4B编组、2M2T动拖配置。", "fleet": "FG0029–FG0038"}, {"model": "DLDT5", "maker": "中车大连机车车辆有限公司", "line": "5号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 29组 · 2022造", "color": "#FF0000", "signalling": "CBTC，GoA2", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "DLDT5型为大连5号线使用的地铁列车，由中车大连机车车辆有限公司制造，采用6B编组、4M2T动拖配置。", "fleet": "0501–0529"}, {"model": "FG2", "maker": "中车大连机车车辆有限公司", "line": "12号线", "spec": "100 km/h · 4B · 2M2T · GoA2 · 16组 · 2013造", "color": "#4D4398", "signalling": "CBTC，GoA2", "mt": "2M2T", "power": "DC 1500V 接触网供电", "desc": "FG2型为大连12号线使用的地铁列车，由中车大连机车车辆有限公司制造，采用4B编组、2M2T动拖配置。", "fleet": "FG2001–FG2016"}, {"model": "DLDT-1G", "maker": "中车大连机车车辆有限公司", "line": "13号线/3号线支线", "spec": "135 km/h · 4B · 2M2T · GoA0 · 20组 · 2020-2021造", "color": "#FDE801", "signalling": "CBTC，GoA0", "mt": "2M2T", "power": "DC 1500V 接触网供电", "desc": "DLDT-1G型为大连13号线/3号线支线使用的地铁列车，由中车大连机车车辆有限公司制造，采用4B编组、2M2T动拖配置。"}, {"model": "FG4", "maker": "中车大连机车车辆有限公司/珠海中车装备工程有限公司", "line": "202路", "spec": "70 km/h · 3x · 2M1T · GoA0 · 8组 · 2016-2018造", "color": "#00B2E3", "signalling": "人工驾驶，GoA0", "mt": "2M1T", "power": "DC 600V 接触网供电", "desc": "FG4型为大连202路使用的有轨电车，由中车大连机车车辆有限公司制造，采用3x编组。"}, {"model": "DL3000", "maker": "日本车辆/满铁沙河口工厂", "line": "201路", "spec": "45 km/h · 1x · 0.5M0.5T · GoA0 · 43组 · 1934-1943造", "color": "#00A199", "signalling": "人工驾驶，GoA0", "mt": "0.5M0.5T", "power": "DC 600V 接触网供电", "desc": "DL3000型为大连201路使用的有轨电车，由日本车辆制造，采用1x编组。"}, {"model": "DL4000", "maker": "满铁沙河口工厂", "line": "201路", "spec": "45 km/h · 1x · 0.5M0.5T · GoA0 · 14组 · 1935-1938造", "color": "#00A199", "signalling": "人工驾驶，GoA0", "mt": "0.5M0.5T", "power": "DC 600V 接触网供电", "desc": "DL4000型为大连201路使用的有轨电车，由满铁沙河口工厂制造，采用1x编组。"}, {"model": "DL6WA", "maker": "大连现代轨道交通有限公司", "line": "202路", "spec": "60 km/h · 3x · 2M1T · GoA1 · 52组 · 2002-2005造", "color": "#00B2E3", "signalling": "人工驾驶，GoA1", "mt": "2M1T", "power": "DC 600V 接触网供电", "desc": "DL6WA型为大连202路使用的有轨电车，由大连现代轨道交通有限公司制造，采用3x编组。"}]}, {"key": "jh", "name": "金华", "name_en": "Jinhua", "trains": [{"model": "CCD5038", "maker": "中车长春轨道客车股份有限公司", "line": "金义线/义东线", "spec": "135 km/h · 6B · 4M2T · GoA3 · 23组 · 2019-2021造", "color": "#C03A35", "signalling": "众合科技BiTRACON CBTC", "mt": "4M2T", "power": "DC1500V第三轨供电", "opSpeed": "120 km/h", "desc": "CCD5038为金华金义线/义东线使用的6节B型车，由中车长春轨道客车股份有限公司制造。车辆设计速度135km/h，日常运营最高速度120km/h。"}, {"model": "CCD5052", "maker": "中车长春轨道客车股份有限公司", "line": "金义线/义东线", "spec": "135 km/h · 6B · 4M2T · GoA3 · 27组 · 2022-2023造", "color": "#C03A35", "signalling": "众合科技BiTRACON CBTC", "mt": "4M2T", "power": "DC1500V第三轨供电", "opSpeed": "120 km/h", "desc": "CCD5052为金华金义线/义东线使用的6节B型车，由中车长春轨道客车股份有限公司制造。车辆设计速度135km/h，日常运营最高速度120km/h。"}]}, {"key": "cz", "name": "常州", "name_en": "Changzhou", "trains": [{"model": "PM111", "maker": "中车南京浦镇车辆有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 36组 · 2017-2019造", "color": "#E50012", "signalling": "新誉庞巴迪CITYFLO 650 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM111为常州1号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "PM162", "maker": "中车南京浦镇车辆有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 21组 · 2020-2021造", "color": "#51B5CD", "signalling": "新誉庞巴迪CITYFLO 650 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM162为常州2号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}]}, {"key": "cq", "name": "重庆", "name_en": "Chongqing", "trains": [{"model": "DKZ101", "maker": "中车长春轨道客车股份有限公司", "line": "环线", "spec": "110 km/h · 6As · 5M1T · GoA2 · 66组 · 2016-2019造", "color": "#ECA309", "signalling": "交控科技CBTC", "mt": "5M1T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2016-2019造的66组批次，由中车长春轨道客车制造的DKZ101型列车，用于重庆环线，采用6As编组。服务于该线日常城市客运。"}, {"model": "DKZ40", "maker": "中车长春轨道客车股份有限公司", "line": "1号线", "spec": "110 km/h · 6B · 4M2T · GoA2 · 6组 · 2010-2013造", "color": "#DB0E2D", "signalling": "西门子列车卫士连续式移动闭塞ATC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2010-2013造的6组批次，由中车长春轨道客车制造的DKZ40型列车，用于重庆1号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "DKZ51", "maker": "中车长春轨道客车股份有限公司", "line": "1号线", "spec": "110 km/h · 6B · 4M2T · GoA2 · 16组 · 2012-2014造", "color": "#DB0E2D", "signalling": "西门子列车卫士连续式移动闭塞ATC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2012-2014造的16组批次，由中车长春轨道客车制造的DKZ51型列车，用于重庆1号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "CCD5027", "maker": "中车长春轨道客车股份有限公司", "line": "1号线", "spec": "110 km/h · 6B · 4M2T · GoA2 · 11组 · 2018-2019造", "color": "#DB0E2D", "signalling": "西门子列车卫士连续式移动闭塞ATC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2018-2019造的11组批次，由中车长春轨道客车制造的CCD5027型列车，用于重庆1号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "CCD5042", "maker": "中车长春轨道客车股份有限公司", "line": "1号线", "spec": "110 km/h · 6B · 4M2T · GoA2 · 6组 · 2020-2021造", "color": "#DB0E2D", "signalling": "西门子列车卫士连续式移动闭塞ATC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2020-2021造的6组批次，由中车长春轨道客车制造的CCD5042型列车，用于重庆1号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "CCD5064", "maker": "中车长春轨道客车股份有限公司", "line": "1号线/6号线", "spec": "110 km/h · 6B · 4M2T · GoA2 · 12组 · 2022-2023造", "color": "#DB0E2D", "signalling": "西门子列车卫士连续式移动闭塞ATC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2022-2023造的12组批次，由中车长春轨道客车制造的CCD5064型列车，用于重庆1号线/6号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "QKZ2/CCD3007(B)", "maker": "重庆中车长客轨道车辆有限公司", "line": "2号线", "spec": "80 km/h · 8x · 6M2T · GoA0 · 6组 · 2006-2008造", "color": "#01743B", "motor": "日立HS37631-02RB（105 kW）", "signalling": "日本信号ATP/TD及CBTC兼容系统", "mt": "6M2T", "power": "DC1500V轨道梁侧面刚性接触悬挂（集电靴受电）", "opSpeed": "75 km/h", "desc": "本条为2006-2008造的6组批次，由重庆中车长客轨道车辆制造的QKZ2/CCD3007(B)型列车，用于重庆2号线，采用8x编组。为跨座式单轨列车，适应重庆山地地形与大坡度。", "fleet": "02022–02027（改造后）"}, {"model": "QKZ9/CCD3007(C)", "maker": "重庆中车长客轨道车辆有限公司", "line": "2号线", "spec": "80 km/h · 6x · 5M1T · GoA2 · 22组 · 2010-2013造", "color": "#01743B", "signalling": "日本信号ATP/TD及CBTC兼容系统", "mt": "5M1T", "power": "DC1500V轨道梁侧面刚性接触悬挂（集电靴受电）", "opSpeed": "75 km/h", "desc": "本条为2010-2013造的22组批次，由重庆中车长客轨道车辆制造的QKZ9/CCD3007(C)型列车，用于重庆2号线，采用6x编组。为跨座式单轨列车，适应重庆山地地形与大坡度。"}, {"model": "CCD3007", "maker": "重庆中车长客轨道车辆有限公司", "line": "2号线", "spec": "80 km/h · 8x · 6M2T · GoA2 · 12组 · 2020-2021造", "color": "#01743B", "motor": "永济YJ-193（105 kW）", "signalling": "日本信号ATP/TD及CBTC兼容系统", "mt": "6M2T", "power": "DC1500V轨道梁侧面刚性接触悬挂（集电靴受电）", "opSpeed": "75 km/h", "desc": "本条为2020-2021造的12组批次，由重庆中车长客轨道车辆制造的CCD3007型列车，用于重庆2号线，采用8x编组。为跨座式单轨列车，适应重庆山地地形与大坡度。"}, {"model": "CCD3012", "maker": "重庆中车长客轨道车辆有限公司", "line": "2号线", "spec": "80 km/h · 8x · 6M2T · GoA2 · 7组 · 2022-2023造", "color": "#01743B", "motor": "永济YJ-193（105 kW）", "signalling": "日本信号ATP/TD及CBTC兼容系统", "mt": "6M2T", "power": "DC1500V轨道梁侧面刚性接触悬挂（集电靴受电）", "opSpeed": "75 km/h", "desc": "本条为2022-2023造的7组批次，由重庆中车长客轨道车辆制造的CCD3012型列车，用于重庆2号线，采用8x编组。为跨座式单轨列车，适应重庆山地地形与大坡度。"}, {"model": "QKZ11", "maker": "重庆中车长客轨道车辆有限公司", "line": "3号线/空港线", "spec": "110 km/h · 8x · 5M1T/6M2T · GoA2 · 58组 · 2010-2013造", "color": "#034488", "signalling": "日立CBTC", "mt": "5M1T/6M2T", "power": "DC1500V轨道梁侧面刚性接触悬挂（集电靴受电）", "opSpeed": "75 km/h", "desc": "本条为2010-2013造的58组批次，由重庆中车长客轨道车辆制造的QKZ11型列车，用于重庆3号线/空港线，采用8x编组。为跨座式单轨列车，适应重庆山地地形与大坡度。"}, {"model": "QKZ12", "maker": "重庆中车长客轨道车辆有限公司", "line": "3号线/空港线", "spec": "110 km/h · 8x · 6M2T · GoA2 · 26组 · 2014-2017造", "color": "#034488", "signalling": "日立CBTC", "mt": "6M2T", "power": "DC1500V轨道梁侧面刚性接触悬挂（集电靴受电）", "opSpeed": "75 km/h", "desc": "本条为2014-2017造的26组批次，由重庆中车长客轨道车辆制造的QKZ12型列车，用于重庆3号线/空港线，采用8x编组。为跨座式单轨列车，适应重庆山地地形与大坡度。"}, {"model": "CCD5015", "maker": "中车长春轨道客车股份有限公司", "line": "4号线", "spec": "110 km/h · 6As · 5M1T · GoA2 · 13组 · 2018-2019造", "color": "#D78136", "signalling": "众合科技CBTC", "mt": "5M1T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2018-2019造的13组批次，由中车长春轨道客车制造的CCD5015型列车，用于重庆4号线，采用6As编组。服务于该线日常城市客运。"}, {"model": "CCD5061", "maker": "中车长春轨道客车股份有限公司", "line": "4号线", "spec": "110 km/h · 6As · 5M1T · GoA2 · 36组 · 2021-2023造", "color": "#D78136", "signalling": "众合科技CBTC", "mt": "5M1T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2021-2023造的36组批次，由中车长春轨道客车制造的CCD5061型列车，用于重庆4号线，采用6As编组。服务于该线日常城市客运。"}, {"model": "SFM44", "maker": "中车青岛四方机车车辆股份有限公司", "line": "5号线", "spec": "110 km/h · 6As · 5M1T · GoA2 · 32组 · 2016-2019造", "color": "#0B96CF", "signalling": "中国通号CBTC", "mt": "5M1T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2016-2019造的32组批次，由中车青岛四方机车车辆制造的SFM44型列车，用于重庆5号线，采用6As编组。服务于该线日常城市客运。"}, {"model": "CCD5070", "maker": "中车长春轨道客车股份有限公司", "line": "5号线", "spec": "110 km/h · 6As · 5M1T · GoA2 · 17组 · 2022-2024造", "color": "#0B96CF", "signalling": "中国通号CBTC", "mt": "5M1T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2022-2024造的17组批次，由中车长春轨道客车制造的CCD5070型列车，用于重庆5号线，采用6As编组。服务于该线日常城市客运。"}, {"model": "CCD5098", "maker": "中车长春轨道客车股份有限公司", "line": "6号线", "spec": "110 km/h · 6B · 4M2T · GoA2 · 7组", "color": "#EA7190", "signalling": "西门子列车卫士连续式移动闭塞ATC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条共7组，由中车长春轨道客车制造的CCD5098型列车，用于重庆6号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "DKZ36", "maker": "中车长春轨道客车股份有限公司", "line": "6号线/国博线/1号线", "spec": "110 km/h · 6B · 4M2T · GoA2 · 26组 · 2010-2012造", "color": "#EA7190", "signalling": "西门子列车卫士（主线）/中国通号CBTC（国博线）", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2010-2012造的26组批次，由中车长春轨道客车制造的DKZ36型列车，用于重庆6号线/国博线/1号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "DKZ52", "maker": "中车长春轨道客车股份有限公司", "line": "6号线/国博线", "spec": "110 km/h · 6B · 4M2T · GoA2 · 16组 · 2012-2015造", "color": "#EA7190", "signalling": "西门子列车卫士（主线）/中国通号CBTC（国博线）", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2012-2015造的16组批次，由中车长春轨道客车制造的DKZ52型列车，用于重庆6号线/国博线，采用6B编组。服务于该线日常城市客运。"}, {"model": "DKZ56", "maker": "中车长春轨道客车股份有限公司", "line": "6号线/国博线", "spec": "110 km/h · 6B · 4M2T · GoA2 · 21组 · 2013-2015造", "color": "#EA7190", "signalling": "西门子列车卫士（主线）/中国通号CBTC（国博线）", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2013-2015造的21组批次，由中车长春轨道客车制造的DKZ56型列车，用于重庆6号线/国博线，采用6B编组。服务于该线日常城市客运。"}, {"model": "DKZ57", "maker": "中车长春轨道客车股份有限公司", "line": "6号线/国博线/1号线", "spec": "110 km/h · 6B · 4M2T · GoA2 · 19组 · 2014-2015造", "color": "#EA7190", "signalling": "西门子列车卫士（主线）/中国通号CBTC（国博线）", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2014-2015造的19组批次，由中车长春轨道客车制造的DKZ57型列车，用于重庆6号线/国博线/1号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "CCD5048", "maker": "中车长春轨道客车股份有限公司", "line": "国博线", "spec": "110 km/h · 6B · 4M2T · GoA2 · 12组 · 2020-2021造", "color": "#EA7190", "signalling": "中国通号CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2020-2021造的12组批次，由中车长春轨道客车制造的CCD5048型列车，用于重庆国博线，采用6B编组。服务于该线日常城市客运。"}, {"model": "CCD5039", "maker": "中车长春轨道客车股份有限公司", "line": "9号线", "spec": "110 km/h · 6As · 5M1T · GoA2 · 37组 · 2019-2021造", "color": "#851D40", "signalling": "中国通号CBTC", "mt": "5M1T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2019-2021造的37组批次，由中车长春轨道客车制造的CCD5039型列车，用于重庆9号线，采用6As编组。服务于该线日常城市客运。"}, {"model": "CCD5056", "maker": "中车长春轨道客车股份有限公司", "line": "9号线", "spec": "110 km/h · 6As · 5M1T · GoA2 · 10组 · 2021-2022造", "color": "#851D40", "signalling": "中国通号CBTC", "mt": "5M1T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2021-2022造的10组批次，由中车长春轨道客车制造的CCD5056型列车，用于重庆9号线，采用6As编组。服务于该线日常城市客运。"}, {"model": "DKZ108", "maker": "中车长春轨道客车股份有限公司", "line": "10号线", "spec": "110 km/h · 6As · 5M1T · GoA2 · 26组 · 2016-2018造", "color": "#592B8E", "signalling": "铁科院通号所MTC-I CBTC", "mt": "5M1T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2016-2018造的26组批次，由中车长春轨道客车制造的DKZ108型列车，用于重庆10号线，采用6As编组。服务于该线日常城市客运。"}, {"model": "CCD5058", "maker": "中车长春轨道客车股份有限公司", "line": "10号线", "spec": "110 km/h · 6As · 5M1T · GoA2 · 27组 · 2021-2023造", "color": "#592B8E", "signalling": "铁科院通号所MTC-I CBTC", "mt": "5M1T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2021-2023造的27组批次，由中车长春轨道客车制造的CCD5058型列车，用于重庆10号线，采用6As编组。服务于该线日常城市客运。"}, {"model": "CCD5089", "maker": "中车长春轨道客车股份有限公司", "line": "15号线", "spec": "140 km/h · 6D · 4M2T · GoA4 · 34组 · 2025-2028造", "color": "#0056B6", "mt": "4M2T", "power": "AC25kV接触网（受电弓受电）", "opSpeed": "140 km/h", "desc": "本条为2025-2028造的34组批次，由中车长春轨道客车制造的CCD5089型列车，用于重庆15号线，采用6D编组。具备GoA4级全自动运行能力。"}, {"model": "CCD5060", "maker": "中车长春轨道客车股份有限公司", "line": "18号线", "spec": "110 km/h · 6As · 5M1T · GoA2 · 37组 · 2021-2023造", "color": "#47BCB3", "motor": "永磁同步牵引电机", "mt": "5M1T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2021-2023造的37组批次，由中车长春轨道客车制造的CCD5060型列车，用于重庆18号线，采用6As编组。服务于该线日常城市客运。"}, {"model": "CCD5090", "maker": "中车长春轨道客车股份有限公司", "line": "重庆轨道交通27号线", "spec": "-- · 6D · -- · GoA2 · 32组", "power": "AC25kV接触网（受电弓受电）", "opSpeed": "140 km/h", "desc": "本条共32组，由中车长春轨道客车制造的CCD5090型列车，用于重庆27号线，采用6D编组。面向市域或快速走廊，站间距与运行速度高于普通市区线。"}, {"model": "CCD5086", "maker": "中车长春轨道客车股份有限公司", "line": "璧铜线", "spec": "160 km/h · 4D · 3M1T · GoA3 · 6组 · 2024造", "color": "#01559E", "mt": "3M1T", "power": "AC25kV接触网（受电弓受电）", "opSpeed": "140 km/h", "desc": "本条为2024造的6组批次，由中车长春轨道客车制造的CCD5086型列车，用于重庆璧铜线，采用4D编组。面向市域或快速走廊，站间距与运行速度高于普通市区线。"}, {"model": "CCD5051", "maker": "中车长春轨道客车股份有限公司", "line": "江跳线", "spec": "135 km/h · 6As · 5M1T · GoA2 · 15组 · 2020-2022造", "color": "#016EB3", "signalling": "中国通号CBTC", "mt": "5M1T", "power": "DC1500V/AC25kV双流制接触网（受电弓受电）", "opSpeed": "120 km/h", "desc": "本条为2020-2022造的15组批次，由中车长春轨道客车制造的CCD5051型列车，用于重庆江跳线，采用6As编组。面向市域或快速走廊，站间距与运行速度高于普通市区线。"}, {"model": "比亚迪云巴", "maker": "广安比亚迪实业有限公司", "line": "璧山云巴", "spec": "80 km/h · 2x · 2M · GoA4 · 11组 · 2019-2020造", "color": "#0062A8", "signalling": "比亚迪全自动运行系统", "mt": "2M", "power": "车载电池供电（车站充电）", "opSpeed": "80 km/h", "desc": "本条为2019-2020造的11组批次，由广安比亚迪实业制造的比亚迪云巴型列车，用于重庆璧山云巴，采用2x编组。采用胶轮导轨与全自动运行，适合中低运量走廊。"}, {"model": "CCD301x", "maker": "重庆中车长客轨道车辆有限公司", "line": "江北国际机场单轨捷运系统", "spec": "80 km/h · 1x · 2M · GoA4 · 2组 · 2024-2025造", "color": "#4683EC", "motor": "永磁同步电机", "signalling": "和利时GoA4全自动运行系统", "mt": "2M", "power": "车载超级电容储能供电", "opSpeed": "80 km/h", "desc": "本条为2024-2025造的2组批次，由重庆中车长客轨道车辆制造的CCD301x型列车，用于重庆江北国际机场单轨捷运系统，采用1x编组。为跨座式单轨列车，适应重庆山地地形与大坡度。"}, {"model": "暂无型号", "maker": "-", "line": "长江索道", "spec": "-- · 1x · --", "color": "#AA9500", "opSpeed": "21.6 km/h（6 m/s）", "desc": "重庆长江索道往复式车厢，跨越长江连接渝中与南岸。单厢载客量约80人，运行速度约6米/秒，是兼具城市交通与观光功能的索道。"}, {"model": "暂无型号", "maker": "-", "line": "礼嘉时光缆车", "spec": "-- · 1x · -- · GoA0", "color": "#E50012", "opSpeed": "8.64 km/h（2.4 m/s）", "desc": "礼嘉智慧公园内的地面缆车，采用单轨鱼腹交汇式布置。线路长约550米，车厢载客50人加司机1人，单程约4分钟。"}, {"model": "暂无型号", "maker": "沈阳新阳光机电科技有限公司", "line": "观音桥星光缆车", "spec": "5 km/h · 1x · 1M · GoA0", "color": "#BD892A", "mt": "1M", "opSpeed": "5 km/h", "desc": "观音桥商圈的观光缆车车辆，运行速度较低。公开资料对其牵引与编号信息较少，故相关字段留空。"}]}, {"key": "cc", "name": "长春", "name_en": "Changchun", "trains": [{"model": "DKZ60", "maker": "中车长春轨道客车股份有限公司", "line": "1号线", "spec": "90 km/h · 6B · -- · GoA2 · 22组 · 2014-2016造", "color": "#C4000B", "signalling": "GSM-R闭塞（维基条目记述），GoA2", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "DKZ60型为长春1号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6B编组、4M2T动拖配置。"}, {"model": "DKZ61", "maker": "中车长春轨道客车股份有限公司", "line": "2号线", "spec": "90 km/h · 6B · -- · GoA2 · 22组 · 2014-2016造", "color": "#126BB2", "signalling": "GSM-R闭塞（维基条目记述），GoA2", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "DKZ61型为长春2号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6B编组、4M2T动拖配置。"}, {"model": "QKZ3 (CCQG2000)", "maker": "中车长春轨道客车股份有限公司", "line": "3号线", "spec": "80 km/h · 3C2 · 2M1T · GoA2 · 20组 · 2007造", "color": "#0C8C41", "signalling": "GSM-R闭塞（维基条目记述），GoA2", "mt": "2M1T", "power": "DC 750V 接触网供电", "opSpeed": "60 km/h", "desc": "QKZ3 (CCQG2000)型为长春3号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用3C2编组、2M1T动拖配置。"}, {"model": "QKZ7 (CCQG3000)", "maker": "中车长春轨道客车股份有限公司", "line": "3号线/4号线", "spec": "80 km/h · 6C2 · 4M2T · GoA2 · 40组 · 2010-2012造", "color": "#0C8C41", "motor": "斯柯达 11MLU 3443 K/4（部分车组为中车永济 YJ146A）三相异步电机", "signalling": "GSM-R闭塞（维基条目记述），GoA2", "mt": "4M2T", "power": "DC 750V 接触网供电", "opSpeed": "60 km/h", "desc": "QKZ7 (CCQG3000)型为长春3号线/4号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6C2编组、4M2T动拖配置。", "fleet": "301–340（3001–3040）"}, {"model": "CCD3001 (CCQG3500)", "maker": "中车长春轨道客车股份有限公司", "line": "3号线/8号线", "spec": "80 km/h · 6C2 · 4M2T · GoA2 · 31组 · 2017造", "color": "#0C8C41", "signalling": "GSM-R闭塞（维基条目记述），GoA2", "mt": "4M2T", "power": "DC 750V 接触网供电", "opSpeed": "60 km/h", "desc": "CCD3001 (CCQG3500)型为长春3号线/8号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6C2编组、4M2T动拖配置。"}, {"model": "CCD3001 (CCQG4000)", "maker": "中车长春轨道客车股份有限公司", "line": "3号线/4号线", "spec": "80 km/h · 6C2 · 4M2T · GoA2 · 27组 · 2021-2022造", "color": "#0C8C41", "signalling": "GSM-R闭塞（维基条目记述），GoA2", "mt": "4M2T", "power": "DC 750V 接触网供电", "opSpeed": "60 km/h", "desc": "CCD3001 (CCQG4000)型为长春3号线/4号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6C2编组、4M2T动拖配置。"}, {"model": "CCD5074", "maker": "中车长春轨道客车股份有限公司", "line": "2号线", "spec": "90 km/h · 6B · -- · GoA2 · 18组 · 2023-2024造", "color": "#126BB2", "signalling": "GSM-R闭塞（维基条目记述），GoA2", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "CCD5074型为长春2号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6B编组。"}, {"model": "CCD5075", "maker": "中车长春轨道客车股份有限公司", "line": "6号线", "spec": "90 km/h · 6B · -- · GoA2 · 31组 · 2023-2024造", "color": "#E48AA4", "signalling": "GSM-R闭塞（维基条目记述），GoA2", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "CCD5075型为长春6号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6B编组。"}, {"model": "SY-YG14-2 (809型)", "maker": "沈阳新阳光机电科技有限公司", "line": "54路", "spec": "45 km/h · 1x · 1M · GoA0 · 1组 · 2002造", "color": "#2CA6E0", "signalling": "人工驾驶，GoA0", "mt": "1M", "power": "DC 600V 接触网供电", "desc": "SY-YG14-2 (809型)型为长春54路使用的有轨电车，由沈阳新阳光机电科技有限公司制造，采用1x编组。"}, {"model": "SY-YG16-B/D (900型)", "maker": "沈阳新阳光机电科技有限公司", "line": "54路/55路", "spec": "70 km/h · 1x · 1M · GoA0 · 44组 · 2014造", "color": "#2CA6E0", "signalling": "人工驾驶，GoA0", "mt": "1M", "power": "DC 600V 接触网供电", "desc": "SY-YG16-B/D (900型)型为长春54路/55路使用的有轨电车，由沈阳新阳光机电科技有限公司制造，采用1x编组。"}, {"model": "SY-YG12-1 (仿200型)", "maker": "沈阳新阳光机电科技有限公司", "line": "54路", "spec": "70 km/h · 1x · -- · GoA0 · 2组 · 2017造", "color": "#2CA6E0", "signalling": "人工驾驶，GoA0", "power": "DC 600V 接触网供电", "desc": "SY-YG12-1 (仿200型)型为长春54路使用的有轨电车，由沈阳新阳光机电科技有限公司制造，采用1x编组。"}, {"model": "长春号", "maker": "沈阳新阳光机电科技有限公司", "line": "55路", "spec": "70 km/h · 1x · -- · GoA0 · 1组 · 2017造", "color": "#A65A2A", "signalling": "人工驾驶，GoA0", "power": "DC 600V 接触网供电", "desc": "长春号型为长春55路使用的有轨电车，由沈阳新阳光机电科技有限公司制造，采用1x编组。"}]}, {"key": "sz", "name": "深圳", "name_en": "Shenzhen", "trains": [{"model": "01A2206庞", "maker": "长春长客-庞巴迪轨道车辆有限公司", "line": "1号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 22组 · 2004-2005造", "color": "#00AE42", "signalling": "西门子 Trainguard LZB 700M", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳1号线的6节编组A型列车，深圳地铁最早投入运营的一批A型车，属庞巴迪MOVIA平台，首列车在德国组装。", "fleet": "0101–0122"}, {"model": "DKZ25 (01A0406长)", "maker": "中车长春轨道客车股份有限公司", "line": "1号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 4组 · 2008造", "color": "#00AE42", "signalling": "西门子 Trainguard LZB 700M", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳1号线的6节编组A型列车，为1号线续建增购的少量列车，是国内较早自主研制的A型地铁车之一。", "fleet": "0123–0126"}, {"model": "SZL01 (01A2606株)", "maker": "中车株洲电力机车有限公司", "line": "1号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 26组 · 2007-2009造", "color": "#00AE42", "signalling": "西门子 Trainguard LZB 700M", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳1号线的6节编组A型列车，1号线续建工程的主力增购车，牵引系统由西门子供货。", "fleet": "0127–0152"}, {"model": "SZL01 (01A3306株)", "maker": "中车株洲电力机车有限公司", "line": "1号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 33组 · 2014-2015造", "color": "#00AE42", "signalling": "西门子 Trainguard LZB 700M", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳1号线的6节编组A型列车，1号线后一批增购车，其中一列曾用作碳化硅牵引试验车。", "fleet": "0153–0185"}, {"model": "DKZ25 (02A3506长)", "maker": "中车长春轨道客车股份有限公司", "line": "2号线/8号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 35组 · 2009-2011造", "color": "#BC4700", "signalling": "卡斯柯 Urbalis CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳2号线/8号线的6节编组A型列车，2号线首批车，与8号线贯通运营，牵引系统为庞巴迪供货。", "fleet": "0201–0235"}, {"model": "DKZ25 (02A1606长)", "maker": "中车长春轨道客车股份有限公司", "line": "2号线/8号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 16组 · 2012-2014造", "color": "#BC4700", "signalling": "卡斯柯 Urbalis CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳2号线/8号线的6节编组A型列车，2号线增购车，个别列车的牵引系统供应商与其余列车不同。", "fleet": "0236–0251"}, {"model": "SZL02 (02A0606株)", "maker": "中车株洲电力机车有限公司", "line": "2号线/8号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 6组 · 2017-2019造", "color": "#BC4700", "signalling": "卡斯柯 Urbalis CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳2号线/8号线的6节编组A型列车，2号线少量增购车，牵引系统为中车时代电气供货。", "fleet": "0252–0257"}, {"model": "DKZ24 (03B4306长)", "maker": "中车长春轨道客车股份有限公司", "line": "3号线", "spec": "110 km/h · 6B · 4M2T · GoA2 · 43组 · 2008-2010造", "color": "#00A7E1", "signalling": "卡斯柯 TRANAVI CBTC", "mt": "4M2T", "power": "DC 1500V 第三轨受电", "opSpeed": "100 km/h", "desc": "深圳3号线的6节编组B型列车，3号线首批B型车，早期采用庞巴迪信号，2024年后全线信号升级。", "fleet": "0301–0343"}, {"model": "PM076 (03B3306浦)", "maker": "中车南京浦镇车辆有限公司/广东南车轨道交通车辆有限公司", "line": "3号线", "spec": "110 km/h · 6B · 4M2T · GoA2 · 33组 · 2014-2016造", "color": "#00A7E1", "signalling": "卡斯柯 TRANAVI CBTC", "mt": "4M2T", "power": "DC 1500V 第三轨受电", "opSpeed": "100 km/h", "desc": "深圳3号线的6节编组B型列车，3号线三期增购车，与首批车同属一个车辆平台。", "fleet": "0344–0376"}, {"model": "PMA01 (03B2206浦)", "maker": "中车南京浦镇车辆有限公司", "line": "3号线", "spec": "-- · 6B · 4M2T · GoA2 · 12组 · 2024-2025造", "color": "#00A7E1", "signalling": "卡斯柯 TRANAVI CBTC", "mt": "4M2T", "power": "DC 1500V 第三轨受电", "opSpeed": "100 km/h", "desc": "深圳3号线的6节编组B型列车，3号线新一批增购车，牵引系统为江苏经纬轨道供货。", "fleet": "0377–0398（与下一条合批编号）"}, {"model": "PMA02 (03B2206浦)", "maker": "中车南京浦镇车辆有限公司", "line": "3号线", "spec": "-- · 6B · 4M2T · GoA2 · 10组 · 2024-2025造", "color": "#00A7E1", "signalling": "卡斯柯 TRANAVI CBTC", "mt": "4M2T", "power": "DC 1500V 第三轨受电", "opSpeed": "100 km/h", "desc": "深圳3号线的6节编组B型列车，3号线新一批增购车，牵引系统为江苏经纬轨道供货。", "fleet": "0377–0398（与上一条合批编号）"}, {"model": "PM071", "maker": "中车南京浦镇车辆有限公司", "line": "4号线", "spec": "90 km/h · 6A · 3M3T · GoA2 · 28组 · 2010-2014造", "color": "#E1251B", "signalling": "西门子 Trainguard LZB 700M", "mt": "3M3T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳4号线的6节编组A型列车，4号线首批车，最初为4节编组，后扩编为6节，牵引系统为ABB供货。", "fleet": "0401–0428"}, {"model": "PM124", "maker": "中车南京浦镇车辆有限公司", "line": "4号线", "spec": "90 km/h · 6A · 3M3T · GoA2 · 24组 · 2017-2019造", "color": "#E1251B", "signalling": "西门子 Trainguard LZB 700M", "mt": "3M3T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳4号线的6节编组A型列车，4号线三期增购车，牵引系统为南京华士供货。", "fleet": "0429–0452"}, {"model": "SZL05 (05A0806株)", "maker": "中车株洲电力机车有限公司", "line": "5号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 8组 · 2009-2011造", "color": "#A25EB5", "signalling": "卡斯柯 Urbalis CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳5号线的6节编组A型列车，5号线首批车的一部分，牵引系统为株洲南车时代电气供货。", "fleet": "0523–0530"}, {"model": "SZL05 (05A2206株)", "maker": "中车株洲电力机车有限公司", "line": "5号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 22组 · 2009-2011造", "color": "#A25EB5", "signalling": "卡斯柯 Urbalis CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳5号线的6节编组A型列车，5号线首批车，牵引系统为西门子供货。", "fleet": "0501–0522"}, {"model": "DKZ25 (05A2106长)", "maker": "中车长春轨道客车股份有限公司", "line": "5号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 21组 · 2014-2015造", "color": "#A25EB5", "signalling": "卡斯柯 Urbalis CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳5号线的6节编组A型列车，5号线二期增购车，牵引系统为庞巴迪供货。", "fleet": "0531–0551"}, {"model": "SZL05 (05A0706株)", "maker": "中车株洲电力机车有限公司", "line": "5号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 7组 · 2017-2019造", "color": "#A25EB5", "signalling": "卡斯柯 Urbalis CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳5号线的6节编组A型列车，5号线少量增购车，牵引系统为中车时代电气供货。", "fleet": "0552–0558"}, {"model": "CCD5094 (05A3906长)", "maker": "中车长春轨道客车股份有限公司", "line": "5号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 39组 · 2024-2025造", "color": "#A25EB5", "signalling": "卡斯柯 Urbalis CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳5号线的6节编组A型列车，5号线最新一批增购车，牵引系统为中车时代电气供货。", "fleet": "0559–0597"}, {"model": "PM129 (06A5106浦)", "maker": "中车南京浦镇车辆有限公司/中车广东轨道交通车辆有限公司", "line": "6号线", "spec": "110 km/h · 6A · 4M2T · GoA2 · 51组 · 2018-2020造", "color": "#00C4B3", "signalling": "卡斯柯 Urbalis CBTC", "mt": "4M2T", "power": "DC 1500V 接触网与第三轨双受电", "opSpeed": "100 km/h", "desc": "深圳6号线的6节编组A型列车，6号线列车可同时以接触网和第三轨受电，是深圳地铁中少见的双受电车型。", "fleet": "0601–0651"}, {"model": "PM212 (6ZB0906浦)", "maker": "中车南京浦镇车辆有限公司", "line": "6号线支线", "spec": "135 km/h · 6B · 4M2T · GoA4 · 9组 · 2022-2024造", "color": "#037777", "motor": "永磁同步牵引电动机（后4列）", "signalling": "卡斯柯 Urbalis CBTC", "mt": "4M2T", "power": "DC 1500V 接触网与第三轨双受电", "opSpeed": "120 km/h", "desc": "深圳6号线支线的6节编组B型列车，6号线支线全自动运行列车，前后两批牵引系统供应商不同，后一批采用永磁同步牵引。", "fleet": "6Z01–6Z09"}, {"model": "DKZ8x (07A0203长)", "maker": "中车长春轨道客车股份有限公司", "line": "7号线", "spec": "90 km/h · 3A · 2M1T · GoA2 · 2组 · 2015-2016造", "color": "#0033A1", "signalling": "北京交控科技 CBTC", "mt": "2M1T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳7号线的3节编组A型列车，7号线少量3节编组列车，用于深云车辆段接驳等短编组运行。", "fleet": "0742（公开资料记为1列3节编组）"}, {"model": "DKZ8x (07A4016长)", "maker": "中车长春轨道客车股份有限公司", "line": "7号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 41组 · 2015-2016造", "color": "#0033A1", "signalling": "北京交控科技 CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳7号线的6节编组A型列车，7号线主力列车，牵引系统为中车时代电气供货。", "fleet": "0701–0741"}, {"model": "08A2406株", "maker": "中车株洲电力机车有限公司", "line": "8号线/2号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 24组 · 2017-2020造", "color": "#BC4700", "signalling": "卡斯柯 Urbalis CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳8号线/2号线的6节编组A型列车，8号线列车与2号线贯通运营，因此同时带有两套列车编号。", "fleet": "主编号0258–0281、副编号0801–0824"}, {"model": "DKZ78 (09A2906长)", "maker": "中车长春轨道客车股份有限公司", "line": "9号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 26组 · 2015-2017造", "color": "#7A6569", "signalling": "泰雷兹 SelTrac CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳9号线的6节编组A型列车，9号线首批车，牵引系统为中车时代电气供货。", "fleet": "0901–0929（与DKZ79/80/81合批编号）"}, {"model": "DKZ79 (09A2906长)", "maker": "中车长春轨道客车股份有限公司", "line": "9号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 1组 · 2015-2017造", "color": "#7A6569", "signalling": "泰雷兹 SelTrac CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳9号线的6节编组A型列车，9号线首批车中的单列区分型号，公开编号与同批车合并编排。", "fleet": "0901–0929（与DKZ78/80/81合批编号）"}, {"model": "DKZ80 (09A2906长)", "maker": "中车长春轨道客车股份有限公司", "line": "9号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 1组 · 2015-2017造", "color": "#7A6569", "signalling": "泰雷兹 SelTrac CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳9号线的6节编组A型列车，9号线首批车中的单列区分型号，公开编号与同批车合并编排。", "fleet": "0901–0929（与DKZ78/79/81合批编号）"}, {"model": "DKZ81 (09A2906长)", "maker": "中车长春轨道客车股份有限公司", "line": "9号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 1组 · 2015-2017造", "color": "#7A6569", "signalling": "泰雷兹 SelTrac CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳9号线的6节编组A型列车，9号线首批车中的单列区分型号，公开编号与同批车合并编排。", "fleet": "0901–0929（与DKZ78/79/80合批编号）"}, {"model": "CCD5020 (09A2206长)", "maker": "中车长春轨道客车股份有限公司", "line": "9号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 22组 · 2018-2020造", "color": "#7A6569", "signalling": "泰雷兹 SelTrac CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳9号线的6节编组A型列车，9号线二期增购车，牵引系统为英威腾供货。", "fleet": "0930–0951"}, {"model": "CCD5023 (10A3508长)", "maker": "中车长春轨道客车股份有限公司", "line": "10号线", "spec": "90 km/h · 8A · 6M2T · GoA2 · 35组 · 2018-2020造", "color": "#F8779D", "motor": "永磁同步牵引电动机（部分列车）", "signalling": "北京交控科技 CBTC", "mt": "6M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳10号线的8节编组A型列车，10号线8节编组列车，部分列车采用永磁同步牵引。", "fleet": "1001–1035"}, {"model": "SZL11 (11A3308株)", "maker": "中车株洲电力机车有限公司", "line": "11号线", "spec": "135 km/h · 8A · 6M2T · GoA4 · 33组 · 2013-2015造", "color": "#682145", "signalling": "卡斯柯 CBTC", "mt": "6M2T", "power": "DC 1500V 接触网受电", "opSpeed": "120 km/h", "desc": "深圳11号线的8节编组A型列车，11号线机场快线列车，编组中设有商务车厢。", "fleet": "1101–1133"}, {"model": "CCD5085 (11A4008长)", "maker": "中车长春轨道客车股份有限公司", "line": "11号线", "spec": "135 km/h · 8A · 6M2T · GoA4 · 40组 · 2024-2025造", "color": "#682145", "motor": "永磁同步牵引电动机", "signalling": "卡斯柯 CBTC", "mt": "6M2T", "power": "DC 1500V 接触网受电", "opSpeed": "120 km/h", "desc": "深圳11号线的8节编组A型列车，11号线二期及增购列车，采用永磁同步牵引。", "fleet": "1134–1173"}, {"model": "PM196 (12A5606浦)", "maker": "中车南京浦镇车辆有限公司/中车广东轨道交通车辆有限公司", "line": "12号线", "spec": "90 km/h · 6A · 4M2T · GoA4 · 56组 · 2021-2023造", "color": "#A78EAD", "signalling": "北京交控科技 CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳12号线的6节编组A型列车，12号线全自动运行列车，牵引系统为庞巴迪供货。", "fleet": "1201–1256"}, {"model": "PMA8R (12A2006浦)", "maker": "中车南京浦镇车辆有限公司", "line": "12号线", "spec": "90 km/h · 6A · 4M2T · GoA4 · 20组 · 2024-2025造", "color": "#A78EAD", "motor": "永磁同步牵引电动机", "signalling": "北京交控科技 CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳12号线的6节编组A型列车，12号线增购列车，采用永磁同步牵引。", "fleet": "1257–1276"}, {"model": "SFM108 (13A1908四)", "maker": "中车青岛四方机车车辆股份有限公司", "line": "13号线", "spec": "120 km/h · 8A · 6M2T · GoA4 · 19组 · 2022-2024造", "color": "#DA830A", "signalling": "北京交控科技 CBTC", "mt": "6M2T", "power": "DC 1500V 接触网受电", "opSpeed": "100 km/h", "desc": "深圳13号线的8节编组A型列车，13号线全自动运行列车，牵引系统为西门子供货。", "fleet": "1301–1355（全线编号段）"}, {"model": "CCD5055 (14A4408长)", "maker": "中车长春轨道客车股份有限公司", "line": "14号线", "spec": "135 km/h · 8A · 6M2T · GoA4 · 44组 · 2020-2023造", "color": "#E5CA6B", "signalling": "北京交控科技 CBTC", "mt": "6M2T", "power": "DC 1500V 接触网受电", "opSpeed": "120 km/h", "desc": "深圳14号线的8节编组A型列车，14号线东部快线列车，8节编组全自动运行。", "fleet": "1401–1444"}, {"model": "SZL16 (16A3206株)", "maker": "中车株洲电力机车有限公司", "line": "16号线", "spec": "90 km/h · 6A · 4M2T · GoA4 · 32组 · 2022-2023造", "color": "#1E22AA", "signalling": "卡斯柯 Urbalis 888 CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳16号线的6节编组A型列车，16号线全自动运行列车，牵引系统为江苏经纬轨道供货。", "fleet": "1601–1632"}, {"model": "SZL16 (16A1206株)", "maker": "中车株洲电力机车有限公司", "line": "16号线", "spec": "90 km/h · 6A · 4M2T · GoA4 · 12组 · 2024-2025造", "color": "#1E22AA", "motor": "混合磁阻电机（永磁同步牵引）", "signalling": "卡斯柯 Urbalis 888 CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "深圳16号线的6节编组A型列车，16号线增购列车，采用永磁同步牵引与混合磁阻电机。", "fleet": "1633–1644"}, {"model": "CCD5054 (20A0908长)", "maker": "中车长春轨道客车股份有限公司", "line": "20号线", "spec": "140 km/h · 8A · 6M2T · GoA4 · 9组 · 2020-2021造", "color": "#009DC0", "signalling": "卡斯柯 TRANAVI Qiji TACS", "mt": "6M2T", "power": "DC 1500V 接触网受电", "opSpeed": "120 km/h", "desc": "深圳20号线的8节编组A型列车，20号线列车采用车车通信的TACS信号制式，是深圳较早应用该技术的线路。", "fleet": "2001–2009"}, {"model": "比亚迪云巴", "maker": "广安比亚迪实业有限公司", "line": "坪山云巴1号线", "spec": "80 km/h · 4x · 4M · GoA4 · 12组 · 2022-2023造", "color": "#0061A8", "signalling": "比亚迪 DICS900 CBTC（GoA4无人驾驶）", "mt": "4M", "power": "车载电池储能，停站时顶部授流充电", "desc": "深圳坪山云巴1号线的4节编组列车，比亚迪云巴为胶轮导向的低运量系统，靠车载电池运行、停站充电，无人驾驶。"}, {"model": "暂无型号", "maker": "中车株洲电力机车有限公司", "line": "龙华1路/龙华2路", "spec": "80 km/h · 4x · 3M1T · GoA1 · 15组 · 2016-2017造", "color": "#A17666", "signalling": "半独立路权，道路信号优先", "mt": "3M1T", "power": "超级电容储能，停站时站台上方接触网快速充电", "desc": "深圳龙华1路/龙华2路的4节编组列车，龙华有轨电车增购车辆，制式与首批车相同，靠超级电容储能运行。"}, {"model": "暂无型号", "maker": "中车株洲电力机车有限公司", "line": "龙华1路/龙华2路", "spec": "80 km/h · 4x · 3M1T · GoA1 · 5组 · 2025-2026造", "color": "#A17666", "signalling": "半独立路权，道路信号优先", "mt": "3M1T", "power": "超级电容储能，停站时站台上方接触网快速充电", "desc": "深圳龙华1路/龙华2路的4节编组列车，龙华有轨电车增购车辆，制式与首批车相同，靠超级电容储能运行。"}, {"model": "Innovia APM300", "maker": "中车浦镇阿尔斯通运输系统有限公司", "line": "宝安国际机场旅客捷运系统", "spec": "80 km/h · 3x · 3M · GoA4 · 6组 · 2019-2020造", "color": "#AB004F", "mt": "3M", "desc": "深圳宝安国际机场旅客捷运系统的3节编组列车，宝安机场旅客捷运列车为胶轮APM系统，无人驾驶往返于航站楼与卫星厅。"}]}, {"key": "cd", "name": "成都", "name_en": "Chengdu", "trains": [{"model": "SFM06", "maker": "中车青岛四方机车车辆股份有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 17组 · 2007-2009造", "color": "#000F9F", "signalling": "众合科技/安萨尔多STS CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2012-2013造的3组批次，由中车青岛四方机车车辆制造的SFM06型列车，用于成都1号线，采用6B编组。服务于该线日常城市客运。", "fleet": "101–120（两批SFM06合计）"}, {"model": "SFM06", "maker": "中车青岛四方机车车辆股份有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 3组 · 2012-2013造", "color": "#000F9F", "signalling": "众合科技/安萨尔多STS CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2012-2013造的3组批次，由中车青岛四方机车车辆制造的SFM06型列车，用于成都1号线，采用6B编组。服务于该线日常城市客运。", "fleet": "101–120（两批SFM06合计）"}, {"model": "SFM26", "maker": "中车青岛四方机车车辆股份有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 9组 · 2012-2013造", "color": "#000F9F", "signalling": "众合科技/安萨尔多STS CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2012-2013造的9组批次，由中车青岛四方机车车辆制造的SFM26型列车，用于成都1号线，采用6B编组。服务于该线日常城市客运。", "fleet": "121–147（SFM26与SFM32合计）"}, {"model": "SFM32", "maker": "中车青岛四方机车车辆股份有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 18组 · 2014-2015造", "color": "#000F9F", "signalling": "众合科技/安萨尔多STS CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2014-2015造的18组批次，由中车青岛四方机车车辆制造的SFM32型列车，用于成都1号线，采用6B编组。服务于该线日常城市客运。", "fleet": "121–147（SFM26与SFM32合计）"}, {"model": "SFM52", "maker": "中车青岛四方机车车辆股份有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 26组 · 2017-2018造", "color": "#000F9F", "signalling": "众合科技/安萨尔多STS CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2017-2018造的26组批次，由中车青岛四方机车车辆制造的SFM52型列车，用于成都1号线，采用6B编组。服务于该线日常城市客运。", "fleet": "148–173"}, {"model": "SFM14", "maker": "中车青岛四方机车车辆股份有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 42组 · 2013-2014造", "color": "#FF5C35", "signalling": "众合科技/安萨尔多STS CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2013-2014造的42组批次，由中车青岛四方机车车辆制造的SFM14型列车，用于成都2号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "SFM32", "maker": "中车青岛四方机车车辆股份有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 18组 · 2013-2014造", "color": "#FF5C35", "signalling": "众合科技/安萨尔多STS CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2013-2014造的18组批次，由中车青岛四方机车车辆制造的SFM32型列车，用于成都2号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "SFM87", "maker": "中车青岛四方机车车辆股份有限公司/成都中车四方轨道车辆有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 10组 · 2020-2021造", "color": "#FF5C35", "signalling": "众合科技/安萨尔多STS CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2020-2021造的10组批次，由中车青岛四方机车车辆/成都中车四方轨道车辆制造的SFM87型列车，用于成都2号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "DKZ67", "maker": "中车长春轨道客车股份有限公司/中车成都机车车辆有限公司", "line": "3号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 72组 · 2014-2016造", "color": "#E4007F", "motor": "阿尔斯通OptONIX牵引系统（含牵引电机）", "signalling": "交控科技CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2014-2016造的72组批次，由中车长春轨道客车/中车成都机车车辆制造的DKZ67型列车，用于成都3号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "DKZ68", "maker": "中车长春轨道客车股份有限公司", "line": "4号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 62组 · 2014-2016造", "color": "#12AB4A", "motor": "阿尔斯通OptONIX牵引系统（含牵引电机）", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2014-2016造的62组批次，由中车长春轨道客车制造的DKZ68型列车，用于成都4号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "CCD5013", "maker": "中车长春轨道客车股份有限公司", "line": "5号线", "spec": "110 km/h · 8A · 6M2T · GoA2 · 62组 · 2018-2022造", "color": "#C028B9", "motor": "阿尔斯通OptONIX牵引系统（含牵引电机）", "signalling": "交控科技CBTC", "mt": "6M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2018-2022造的62组批次，由中车长春轨道客车制造的CCD5013型列车，用于成都5号线，采用8A编组。服务于该线日常城市客运。"}, {"model": "SFM58", "maker": "中车青岛四方机车车辆股份有限公司/成都中车四方轨道车辆有限公司", "line": "6号线", "spec": "90 km/h · 8A · 6M2T · GoA2 · 75组 · 2017-2020造", "color": "#B38112", "signalling": "众合科技/安萨尔多STS CBTC", "mt": "6M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2017-2020造的75组批次，由中车青岛四方机车车辆/成都中车四方轨道车辆制造的SFM58型列车，用于成都6号线，采用8A编组。服务于该线日常城市客运。"}, {"model": "SFM12x", "maker": "中车青岛四方机车车辆股份有限公司/成都中车四方轨道车辆有限公司", "line": "6号线", "spec": "90 km/h · 8A · 6M2T · GoA2 · 33组 · 2023-2024造", "color": "#B38112", "signalling": "众合科技/安萨尔多STS CBTC", "mt": "6M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2023-2024造的33组批次，由中车青岛四方机车车辆/成都中车四方轨道车辆制造的SFM12x型列车，用于成都6号线，采用8A编组。服务于该线日常城市客运。"}, {"model": "SFM45", "maker": "中车青岛四方机车车辆股份有限公司/成都中车四方轨道车辆有限公司", "line": "7号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 44组 · 2016-2017造", "color": "#54C8E8", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2016-2017造的44组批次，由中车青岛四方机车车辆/成都中车四方轨道车辆制造的SFM45型列车，用于成都7号线，采用6A编组。服务于该线日常城市客运。"}, {"model": "SFM88", "maker": "中车青岛四方机车车辆股份有限公司/成都中车四方轨道车辆有限公司", "line": "7号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 10组 · 2022-2024造", "color": "#54C8E8", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2022-2024造的10组批次，由中车青岛四方机车车辆/成都中车四方轨道车辆制造的SFM88型列车，用于成都7号线，采用6A编组。服务于该线日常城市客运。"}, {"model": "CCD5022", "maker": "中车长春轨道客车股份有限公司", "line": "8号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 43组 · 2018-2020造", "color": "#C3D600", "signalling": "交控科技CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2018-2020造的43组批次，由中车长春轨道客车制造的CCD5022型列车，用于成都8号线，采用6A编组。服务于该线日常城市客运。"}, {"model": "CCD5072", "maker": "中车长春轨道客车股份有限公司", "line": "8号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 11组 · 2023-2025造", "color": "#C3D600", "signalling": "交控科技CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2023-2025造的11组批次，由中车长春轨道客车制造的CCD5072型列车，用于成都8号线，采用6A编组。服务于该线日常城市客运。"}, {"model": "CCD5021", "maker": "中车长春轨道客车股份有限公司", "line": "9号线", "spec": "110 km/h · 8A · 6M2T · GoA4 · 25组 · 2018-2020造", "color": "#E4A210", "motor": "阿尔斯通OptONIX牵引系统（含牵引电机）", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "6M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2018-2020造的25组批次，由中车长春轨道客车制造的CCD5021型列车，用于成都9号线，采用8A编组。具备GoA4级全自动运行能力。"}, {"model": "SFM46", "maker": "中车青岛四方机车车辆股份有限公司", "line": "10号线", "spec": "120 km/h · 6A · 4M2T · GoA2 · 6组 · 2016-2018造", "color": "#003DA6", "signalling": "众合科技/安萨尔多STS CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2016-2018造的6组批次，由中车青岛四方机车车辆制造的SFM46型列车，用于成都10号线，采用6A编组。服务于该线日常城市客运。"}, {"model": "SFM57", "maker": "中车青岛四方机车车辆股份有限公司", "line": "10号线", "spec": "120 km/h · 6A · 4M2T · GoA2 · 40组 · 2017-2019造", "color": "#003DA6", "signalling": "众合科技/安萨尔多STS CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2017-2019造的40组批次，由中车青岛四方机车车辆制造的SFM57型列车，用于成都10号线，采用6A编组。服务于该线日常城市客运。"}, {"model": "SFM116", "maker": "中车青岛四方机车车辆股份有限公司", "line": "10号线", "spec": "110 km/h · 6A · 4M2T · GoA2 · 2组 · 2022造", "color": "#003DA6", "signalling": "众合科技/安萨尔多STS CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2022造的2组批次，由中车青岛四方机车车辆制造的SFM116型列车，用于成都10号线，采用6A编组。服务于该线日常城市客运。"}, {"model": "CCD5076", "maker": "中车长春轨道客车股份有限公司", "line": "13号线", "spec": "160 km/h · 8A · 6M2T · GoA4 · 30组 · 2024-2025造", "color": "#C1AD04", "signalling": "交控科技CBTC（自主虚拟编组AVCOS）", "mt": "6M2T", "power": "AC25kV接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2024-2025造的30组批次，由中车长春轨道客车制造的CCD5076型列车，用于成都13号线，采用8A编组。具备GoA4级全自动运行能力。"}, {"model": "SFM64", "maker": "中车成都机车车辆有限公司", "line": "17号线", "spec": "160 km/h · 8A · 6M2T · GoA2 · 20组 · 2018-2021造", "color": "#81E0A8", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "6M2T", "power": "AC25kV接触网（受电弓受电）", "opSpeed": "140 km/h", "desc": "本条为2018-2021造的20组批次，由中车成都机车车辆制造的SFM64型列车，用于成都17号线，采用8A编组。面向市域或快速走廊，站间距与运行速度高于普通市区线。"}, {"model": "SFM64", "maker": "中车成都机车车辆有限公司", "line": "18号线", "spec": "160 km/h · 8A · 6M2T · GoA2 · 26组 · 2019-2020造", "color": "#115E66", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "6M2T", "power": "AC25kV接触网（受电弓受电）", "opSpeed": "140 km/h", "desc": "本条为2019-2020造的26组批次，由中车成都机车车辆制造的SFM64型列车，用于成都18号线，采用8A编组。面向市域或快速走廊，站间距与运行速度高于普通市区线。"}, {"model": "SFM115", "maker": "中车成都机车车辆有限公司", "line": "17号线/18号线", "spec": "160 km/h · 8A · 6M2T · GoA2 · 39组 · 2023-2024造", "color": "#81E0A8", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "6M2T", "power": "AC25kV接触网（受电弓受电）", "opSpeed": "140 km/h（18号线区段）", "desc": "本条为2023-2024造的39组批次，由中车成都机车车辆制造的SFM115型列车，用于成都17号线/18号线，采用8A编组。面向市域或快速走廊，站间距与运行速度高于普通市区线。"}, {"model": "SFM113", "maker": "中车青岛四方机车车辆股份有限公司/成都中车四方轨道车辆有限公司", "line": "19号线", "spec": "160 km/h · 4A · 3M1T · GoA2 · 45组 · 2022-2024造", "color": "#9FA1CE", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "3M1T", "power": "AC25kV接触网（受电弓受电）", "opSpeed": "160 km/h", "desc": "本条为2022-2024造的45组批次，由中车青岛四方机车车辆/成都中车四方轨道车辆制造的SFM113型列车，用于成都19号线，采用4A编组。面向市域或快速走廊，站间距与运行速度高于普通市区线。"}, {"model": "SFM117", "maker": "中车青岛四方机车车辆股份有限公司", "line": "27号线", "spec": "90 km/h · 6B · 4M2T · GoA4 · 29组 · 2022-2024造", "color": "#00A2E3", "signalling": "交控科技CBTC（自主虚拟编组AVCOS）", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2022-2024造的29组批次，由中车青岛四方机车车辆制造的SFM117型列车，用于成都27号线，采用6B编组。具备GoA4级全自动运行能力。"}, {"model": "CCD5073", "maker": "中车长春轨道客车股份有限公司", "line": "30号线", "spec": "-- · 6B · 4M2T · GoA4 · 36组 · 2024-2025造", "color": "#F08EA9", "signalling": "交控科技PB-TACS车车通信列控系统", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2024-2025造的36组批次，由中车长春轨道客车制造的CCD5073型列车，用于成都30号线，采用6B编组。具备GoA4级全自动运行能力。"}, {"model": "SFM121", "maker": "中车青岛四方机车车辆股份有限公司", "line": "市域S3线", "spec": "160 km/h · 4A · 3M1T · GoA2 · 11组 · 2022-2024造", "color": "#76787C", "mt": "3M1T", "power": "AC25kV接触网（受电弓受电）", "opSpeed": "160 km/h", "desc": "本条为2022-2024造的11组批次，由中车青岛四方机车车辆制造的SFM121型列车，用于成都市域S3线，采用4A编组。面向市域或快速走廊，站间距与运行速度高于普通市区线。"}, {"model": "CCD301x", "maker": "中车长春轨道客车股份有限公司/成都市新筑路桥机械股份有限公司", "line": "都江堰M—TR旅游客运专线", "spec": "70 km/h · 3x · -- · 22组 · 2022-2023造", "color": "#5A9ED9", "power": "接触网受电（电压未核实）", "opSpeed": "70 km/h", "desc": "本条为2022-2023造的22组批次，由中车长春轨道客车/成都市新筑路桥机械制造的CCD301x型列车，用于成都都江堰M—TR旅游客运专线，采用3x编组。为低地板现代有轨电车，服务地面及高架区段。"}, {"model": "QKZ29", "maker": "成都中车长客轨道车辆有限公司/成都市新筑路桥机械股份有限公司", "line": "蓉2号线/蓉2号线支线", "spec": "70 km/h · 5x · -- · 42组 · 2017-2018造", "color": "#39D52C", "signalling": "卡斯柯CBTC", "power": "DC750V接触网（车载储能辅助）", "opSpeed": "70 km/h", "desc": "本条为2017-2018造的42组批次，由成都中车长客轨道车辆/成都市新筑路桥机械制造的QKZ29型列车，用于成都蓉2号线/蓉2号线支线，采用5x编组。为低地板现代有轨电车，服务地面及高架区段。"}, {"model": "Innovia APM300", "maker": "中车浦镇阿尔斯通运输系统有限公司", "line": "天府国际机场旅客捷运系统", "spec": "80 km/h · 2x · 2M · GoA4 · 2组 · 2020-2021造", "color": "#F78921", "mt": "2M", "opSpeed": "80 km/h", "desc": "本条为2020-2021造的2组批次，由中车浦镇阿尔斯通运输系统制造的Innovia APM300型列车，用于成都天府国际机场旅客捷运系统，采用2x编组。为机场航站楼间旅客捷运车辆，支持全自动运行。"}, {"model": "暂无型号", "maker": "中车资阳机车有限公司", "line": "都四", "spec": "120 km/h · 4节编组 · 4M", "color": "#000000", "mt": "4M", "power": "DC1500V第三轨受电", "opSpeed": "轮轨段120 km/h；齿轨段30 km/h", "desc": "都江堰至四姑娘山山地铁路的四节全动车齿轨列车，兼顾轮轨与齿轨驱动。轮轨段最高120公里/小时，齿轨段最高30公里/小时，面向高山旅游客运。"}, {"model": "SY-10", "maker": "沈阳新阳光机电科技有限公司", "line": "安仁古镇", "spec": "45 km/h · 1x · 1M · GoA0 · 2组 · 2016造", "color": "#061C68", "mt": "1M", "desc": "安仁古镇旅游有轨电车车辆，服务古镇观光接驳。公开资料对其供电制式与列控系统记载不足，相关字段留空。"}]}, {"key": "qd", "name": "青岛", "name_en": "Qingdao", "trains": [{"model": "SFM62", "maker": "中车青岛四方机车车辆股份有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 66组 · 2019-2020造", "color": "#D8A41D", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "3M3T", "power": "DC1500V第三轨受电（下接触集电靴）", "opSpeed": "100 km/h", "desc": "本条为2019-2020造的66组批次，由中车青岛四方机车车辆制造的SFM62型列车，用于青岛1号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "CETROVO", "maker": "中车青岛四方机车车辆股份有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 1组 · 2024造", "color": "#D8A41D", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "3M3T", "power": "DC1500V第三轨受电（下接触集电靴）", "opSpeed": "100 km/h", "desc": "本条为2024造的1组批次，由中车青岛四方机车车辆制造的CETROVO型列车，用于青岛1号线，采用6B编组。服务于该线日常城市客运。", "fleet": "0167"}, {"model": "SFM43", "maker": "中车青岛四方机车车辆股份有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 25组 · 2016-2017造", "color": "#C32A05", "signalling": "泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V第三轨受电（下接触集电靴）", "opSpeed": "80 km/h", "desc": "本条为2016-2017造的25组批次，由中车青岛四方机车车辆制造的SFM43型列车，用于青岛2号线，采用6B编组。服务于该线日常城市客运。", "fleet": "0201–0225"}, {"model": "SFM84？", "maker": "中车青岛四方机车车辆股份有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 2020-2021造", "color": "#C32A05", "signalling": "泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V第三轨受电（下接触集电靴）", "opSpeed": "80 km/h", "desc": "本条为2020-2021造批次，由中车青岛四方机车车辆制造的SFM84？型列车，用于青岛2号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "SFM12x", "maker": "中车青岛四方机车车辆股份有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 2024-2025造", "color": "#C32A05", "signalling": "泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V第三轨受电（下接触集电靴）", "opSpeed": "80 km/h", "desc": "本条为2024-2025造批次，由中车青岛四方机车车辆制造的SFM12x型列车，用于青岛2号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "SFM17", "maker": "中车青岛四方机车车辆股份有限公司", "line": "3号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 24组 · 2013-2015造", "color": "#006DBB", "motor": "阿尔斯通4ECA-2120F（200 kW）", "signalling": "泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V第三轨受电（下接触集电靴）", "opSpeed": "80 km/h", "desc": "本条为2013-2015造的24组批次，由中车青岛四方机车车辆制造的SFM17型列车，用于青岛3号线，采用6B编组。服务于该线日常城市客运。", "fleet": "M0301–M0324"}, {"model": "SFM55？", "maker": "中车青岛四方机车车辆股份有限公司", "line": "3号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 2015-2016造", "color": "#006DBB", "signalling": "泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V第三轨受电（下接触集电靴）", "opSpeed": "80 km/h", "desc": "本条为2016造的1组批次，由中车青岛四方机车车辆制造的SFM55？型列车，用于青岛3号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "SFM55？", "maker": "中车青岛四方机车车辆股份有限公司", "line": "3号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 1组 · 2016造", "color": "#006DBB", "signalling": "泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V第三轨受电（下接触集电靴）", "opSpeed": "80 km/h", "desc": "本条为2016造的1组批次，由中车青岛四方机车车辆制造的SFM55？型列车，用于青岛3号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "SFM103", "maker": "中车青岛四方机车车辆股份有限公司", "line": "4号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 37组 · 2021-2023造", "color": "#00763D", "signalling": "泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V第三轨受电（下接触集电靴）", "opSpeed": "80 km/h", "desc": "本条为2021-2023造的37组批次，由中车青岛四方机车车辆制造的SFM103型列车，用于青岛4号线，采用6B编组。服务于该线日常城市客运。", "fleet": "首列M0401（共37列，完整范围未核实）"}, {"model": "SFM118", "maker": "中车青岛四方机车车辆股份有限公司", "line": "6号线", "spec": "135 km/h · 6B · 4M2T · GoA4 · 29组 · 2022-2024造", "color": "#6AA4D7", "signalling": "上海富欣智控TACS/CBTC", "mt": "4M2T", "power": "DC1500V第三轨受电（下接触集电靴）", "opSpeed": "100 km/h", "desc": "本条为2022-2024造的29组批次，由中车青岛四方机车车辆制造的SFM118型列车，用于青岛6号线，采用6B编组。具备GoA4级全自动运行能力。"}, {"model": "SFM12x", "maker": "中车青岛四方机车车辆股份有限公司", "line": "青岛地铁7号线", "spec": "-- · 6B · -- · GoA2 · 2024-2025造", "motor": "永磁牵引电机", "mt": "4M2T", "power": "DC1500V第三轨受电（下接触集电靴）", "opSpeed": "100 km/h", "desc": "本条为2024-2025造批次，由中车青岛四方机车车辆制造的SFM12x型列车，用于青岛7号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "SFM143", "maker": "中车青岛四方机车车辆股份有限公司", "line": "青岛地铁8号线支线", "spec": "-- · -- · --", "motor": "永磁牵引电机", "mt": "4M2T", "power": "DC1500V第三轨受电（下接触集电靴）", "opSpeed": "120 km/h", "desc": "由中车青岛四方机车车辆制造的SFM143型列车，用于青岛8号线支线，采用编组。面向市域或快速走廊，站间距与运行速度高于普通市区线。"}, {"model": "SFM71", "maker": "中车青岛四方机车车辆股份有限公司", "line": "8号线", "spec": "135 km/h · 6B · 4M2T · GoA2 · 67组 · 2018-2020造", "color": "#A62670", "signalling": "泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V第三轨受电（下接触集电靴）", "opSpeed": "120 km/h", "desc": "本条为2018-2020造的67组批次，由中车青岛四方机车车辆制造的SFM71型列车，用于青岛8号线，采用6B编组。面向市域或快速走廊，站间距与运行速度高于普通市区线。"}, {"model": "SFM12x", "maker": "中车青岛四方机车车辆股份有限公司", "line": "8号线", "spec": "-- · 6B · -- · GoA2 · 1组 · 2024-2025造", "color": "#A62670", "signalling": "泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V第三轨受电（下接触集电靴）", "opSpeed": "120 km/h", "desc": "本条为2024-2025造的1组批次，由中车青岛四方机车车辆制造的SFM12x型列车，用于青岛8号线，采用6B编组。面向市域或快速走廊，站间距与运行速度高于普通市区线。"}, {"model": "SFM41", "maker": "中车青岛四方机车车辆股份有限公司", "line": "11号线(蓝谷快线)", "spec": "135 km/h · 4B · 3M1T · GoA2 · 40组 · 2016-2018造", "color": "#304299", "mt": "3M1T", "power": "DC1500V第三轨受电（下接触集电靴）", "opSpeed": "120 km/h", "desc": "本条为2016-2018造的40组批次，由中车青岛四方机车车辆制造的SFM41型列车，用于青岛11号线(蓝谷快线)，采用4B编组。面向市域或快速走廊，站间距与运行速度高于普通市区线。", "fleet": "首列11021（共40列，完整范围未核实）"}, {"model": "SFM49", "maker": "中车青岛四方机车车辆股份有限公司", "line": "13号线(西海岸快线)", "spec": "135 km/h · 4B · 3M1T · GoA2 · 62组 · 2016-2018造", "color": "#00AB84", "mt": "3M1T", "power": "DC1500V第三轨受电（下接触集电靴）", "opSpeed": "分段100/105/115 km/h", "desc": "本条为2016-2018造的62组批次，由中车青岛四方机车车辆制造的SFM49型列车，用于青岛13号线(西海岸快线)，采用4B编组。服务于该线日常城市客运。"}, {"model": "SFY03", "maker": "中车青岛四方机车车辆股份有限公司", "line": "城阳1号线", "spec": "70 km/h · 3编组铰接 · 3动架/1拖架 · GoA0 · 6组 · 2015造", "color": "#C79F62", "mt": "3动架/1拖架", "power": "DC750V架空接触网（受电弓受电）", "opSpeed": "70 km/h", "desc": "本条为2015造的1组批次，由中车青岛四方机车车辆制造的SFY03型列车，用于青岛城阳1号线，采用编组。为低地板现代有轨电车，服务地面及高架区段。"}, {"model": "SFY03", "maker": "中车青岛四方机车车辆股份有限公司", "line": "城阳1号线", "spec": "70 km/h · 3编组铰接 · 3动架/1拖架 · GoA0 · 1组 · 2015造", "color": "#C79F62", "mt": "3动架/1拖架", "power": "DC750V架空接触网（受电弓受电）", "opSpeed": "70 km/h", "desc": "本条为2015造的1组批次，由中车青岛四方机车车辆制造的SFY03型列车，用于青岛城阳1号线，采用编组。为低地板现代有轨电车，服务地面及高架区段。"}]}, {"key": "sjz", "name": "石家庄", "name_en": "Shijiazhuang", "trains": [{"model": "暂无型号", "maker": "中车唐山机车车辆有限公司", "line": "1号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 25组 · 2016-2017造", "color": "#E8222E", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2018-2019造批次，由中车唐山机车车辆制造的公开资料未见统一型号的列车，用于石家庄1号线，采用6A编组。服务于该线日常城市客运。"}, {"model": "暂无型号", "maker": "中车唐山机车车辆有限公司", "line": "1号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 2018-2019造", "color": "#E8222E", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2018-2019造批次，由中车唐山机车车辆制造的公开资料未见统一型号的列车，用于石家庄1号线，采用6A编组。服务于该线日常城市客运。"}, {"model": "SFM7x", "maker": "中车青岛四方机车车辆股份有限公司", "line": "2号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 2019-2020造", "color": "#F7C500", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2019-2020造批次，由中车青岛四方机车车辆制造的SFM7x型列车，用于石家庄2号线，采用6A编组。服务于该线日常城市客运。"}, {"model": "SFM39", "maker": "中车青岛四方机车车辆股份有限公司", "line": "3号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 20组 · 2016-2017造", "color": "#35C0EA", "signalling": "交控科技CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2016-2017造的20组批次，由中车青岛四方机车车辆制造的SFM39型列车，用于石家庄3号线，采用6A编组。服务于该线日常城市客运。"}, {"model": "SFM85？", "maker": "中车青岛四方机车车辆股份有限公司", "line": "3号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 2020-2021造", "color": "#35C0EA", "signalling": "交控科技CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2020-2021造批次，由中车青岛四方机车车辆制造的SFM85？型列车，用于石家庄3号线，采用6A编组。服务于该线日常城市客运。"}]}, {"key": "tj", "name": "天津", "name_en": "Tianjin", "trains": [{"model": "DKZ9", "maker": "中车长春轨道客车股份有限公司", "line": "1号线", "spec": "90 km/h · 6准B · 3M3T · GoA2 · 8组 · 2004-2005造", "color": "#E50012", "motor": "三菱 MB-5114-A 三相异步电机", "signalling": "CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "DKZ9型为天津1号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6准B编组、3M3T动拖配置。", "fleet": "118–125"}, {"model": "DKZ14", "maker": "中车长春轨道客车股份有限公司", "line": "1号线", "spec": "90 km/h · 6准B · 3M3T · GoA2 · 17组 · 2004-2006造", "color": "#E50012", "motor": "三菱 MB-5114-A 三相异步电机", "signalling": "CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "DKZ14型为天津1号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6准B编组、3M3T动拖配置。", "fleet": "101–117（维基记为DKZ12型）"}, {"model": "暂无型号", "maker": "唐山轨道客车股份有限公司", "line": "1号线", "spec": "90 km/h · 6准B · 3M3T · GoA2 · 19组 · 2015-2016造", "color": "#E50012", "signalling": "CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "该批次为天津1号线的6准B编组列车，由唐山轨道客车股份有限公司制造，公开资料中暂未见确定型号。", "fleet": "145–160"}, {"model": "暂无型号", "maker": "唐山轨道客车股份有限公司", "line": "1号线", "spec": "90 km/h · 6准B · 3M3T · GoA2 · 16组 · 2024造", "color": "#E50012", "signalling": "CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "该批次为天津1号线的6准B编组列车，由唐山轨道客车股份有限公司制造，公开资料中暂未见确定型号。", "fleet": "145–160"}, {"model": "TJM02", "maker": "中车大连机车车辆有限公司", "line": "2号线", "spec": "90 km/h · 6B · 3M3T · GoA2 · 23组 · 2009-2011造", "color": "#EAD900", "signalling": "庞巴迪 CITYFLO 650 CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "TJM02型为天津2号线使用的地铁列车，由中车大连机车车辆有限公司制造，采用6B编组、3M3T动拖配置。", "fleet": "201–223"}, {"model": "DKZ63", "maker": "中车大连机车车辆有限公司", "line": "2号线", "spec": "80 km/h · 6B · 3M3T · GoA2 · 4组 · 2014-2015造", "color": "#EAD900", "signalling": "庞巴迪 CITYFLO 650 CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "DKZ63型为天津2号线使用的地铁列车，由中车大连机车车辆有限公司制造，采用6B编组、3M3T动拖配置。", "fleet": "224–227"}, {"model": "暂无型号", "maker": "中车大连机车车辆有限公司", "line": "2号线", "spec": "90 km/h · 6B · 3M3T · GoA2 · 2023-2025造", "color": "#EAD900", "signalling": "庞巴迪 CITYFLO 650 CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "80 km/h", "desc": "该批次为天津2号线的6B编组列车，由中车大连机车车辆有限公司制造，公开资料中暂未见确定型号。"}, {"model": "SFM10", "maker": "中车青岛四方机车车辆股份有限公司", "line": "3号线", "spec": "80 km/h · 6B · 3M3T · GoA2 · 27组 · 2010-2011造", "color": "#0CA0E2", "signalling": "CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "70 km/h", "desc": "SFM10型为天津3号线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用6B编组、3M3T动拖配置。", "fleet": "328–331"}, {"model": "SFM10", "maker": "中车青岛四方机车车辆股份有限公司", "line": "3号线", "spec": "80 km/h · 6B · 3M3T · GoA2 · 4组 · 2014造", "color": "#0CA0E2", "signalling": "CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "70 km/h", "desc": "SFM10型为天津3号线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用6B编组、3M3T动拖配置。", "fleet": "328–331"}, {"model": "SFM12x", "maker": "中车青岛四方机车车辆股份有限公司", "line": "3号线", "spec": "80 km/h · 6B · 3M3T · GoA2 · 2023造", "color": "#0CA0E2", "signalling": "CBTC，GoA2", "mt": "3M3T", "power": "DC 750V 第三轨供电", "opSpeed": "70 km/h", "desc": "SFM12x型为天津3号线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用6B编组、3M3T动拖配置。"}, {"model": "暂无型号", "maker": "唐山轨道客车股份有限公司", "line": "4号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 19组 · 2020-2021造", "color": "#1C7636", "signalling": "CBTC，GoA2", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "该批次为天津4号线的6B编组列车，由唐山轨道客车股份有限公司制造，公开资料中暂未见确定型号。"}, {"model": "暂无型号", "maker": "唐山轨道客车股份有限公司", "line": "4号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 2025-2026造", "color": "#1C7636", "signalling": "CBTC，GoA2", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "该批次为天津4号线的6B编组列车，由唐山轨道客车股份有限公司制造，公开资料中暂未见确定型号。"}, {"model": "暂无型号", "maker": "唐山轨道客车股份有限公司", "line": "5号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 30组 · 2016-2017造", "color": "#FF7300", "signalling": "CBTC，GoA2", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "该批次为天津5号线的6B编组列车，由唐山轨道客车股份有限公司制造，公开资料中暂未见确定型号。"}, {"model": "SFM1xx", "maker": "中车唐山机车车辆有限公司", "line": "5号线", "spec": "90 km/h · 7B · 5M2T · GoA2 · 1组 · 2019造", "color": "#FF7300", "signalling": "CBTC，GoA2", "mt": "5M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "SFM1xx型为天津5号线使用的地铁列车，由中车唐山机车车辆有限公司制造，采用7B编组、5M2T动拖配置。"}, {"model": "SFM33", "maker": "中车青岛四方机车车辆股份有限公司", "line": "6号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 15组 · 2015-2015造", "color": "#E24BAF", "signalling": "CBTC，GoA2", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "SFM33型为天津6号线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用6B编组、4M2T动拖配置。"}, {"model": "SFM73", "maker": "中车青岛四方机车车辆股份有限公司", "line": "6号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 30组 · 2017-2018造", "color": "#E24BAF", "signalling": "CBTC，GoA2", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "SFM73型为天津6号线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用6B编组、4M2T动拖配置。"}, {"model": "SFM104", "maker": "中车青岛四方机车车辆股份有限公司", "line": "7号线", "spec": "-- · 6A · 4M2T · GoA2 · 28组 · 2022-2024造", "color": "#B07731", "signalling": "CBTC，GoA2", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "SFM104型为天津7号线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用6A编组、4M2T动拖配置。"}, {"model": "CCD5057", "maker": "中车长春轨道客车股份有限公司", "line": "8号线", "spec": "90 km/h · 6A · 4M2T · GoA4 · 15组 · 2021-2022造", "color": "#75409B", "signalling": "CBTC，GoA4", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "CCD5057型为天津8号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6A编组、4M2T动拖配置。"}, {"model": "CCD509x", "maker": "中车长春轨道客车股份有限公司", "line": "8号线", "spec": "90 km/h · 6A · 4M2T · GoA4 · 2024-2025造", "color": "#75409B", "signalling": "CBTC，GoA4", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "CCD509x型为天津8号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6A编组、4M2T动拖配置。"}, {"model": "CCD510x", "maker": "中车长春轨道客车股份有限公司", "line": "8号线", "spec": "90 km/h · 6A · 4M2T · GoA4 · 2024-2025造", "color": "#75409B", "signalling": "CBTC，GoA4", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "CCD510x型为天津8号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用6A编组、4M2T动拖配置。"}, {"model": "DKZ7", "maker": "中车长春轨道客车股份有限公司", "line": "9号线", "spec": "110 km/h · 4B · 2M2T · GoA2 · 29组 · 2003-2005造", "color": "#024FA3", "signalling": "CBTC，GoA2", "mt": "2M2T", "power": "DC 1500V 接触网供电", "opSpeed": "100 km/h", "desc": "DKZ7型为天津9号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用4B编组、2M2T动拖配置。", "fleet": "BMT101–BMT129"}, {"model": "DKZ19", "maker": "中车长春轨道客车股份有限公司", "line": "9号线", "spec": "110 km/h · 4B · 2M2T · GoA2 · 9组 · 2009-2010造", "color": "#024FA3", "signalling": "CBTC，GoA2", "mt": "2M2T", "power": "DC 1500V 接触网供电", "opSpeed": "100 km/h", "desc": "DKZ19型为天津9号线使用的地铁列车，由中车长春轨道客车股份有限公司制造，采用4B编组、2M2T动拖配置。", "fleet": "BMT130–BMT138"}, {"model": "SFM134", "maker": "中车青岛四方机车车辆股份有限公司", "line": "9号线", "spec": "110 km/h · 4B · 2M2T · GoA2 · 10组 · 2024-2025造", "color": "#024FA3", "signalling": "CBTC，GoA2", "mt": "2M2T", "power": "DC 1500V 接触网供电", "opSpeed": "100 km/h", "desc": "SFM134型为天津9号线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用4B编组、2M2T动拖配置。"}, {"model": "SFM89", "maker": "中车青岛四方机车车辆股份有限公司", "line": "10号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 22组 · 2019-2021造", "color": "#C4D702", "signalling": "CBTC，GoA2", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "SFM89型为天津10号线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用6B编组、4M2T动拖配置。"}, {"model": "暂无型号", "maker": "唐山轨道客车股份有限公司", "line": "11号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 23组 · 2022-2023造", "color": "#1D4384", "signalling": "CBTC，GoA2", "mt": "4M2T", "power": "DC 1500V 接触网供电", "opSpeed": "80 km/h", "desc": "该批次为天津11号线的6B编组列车，由唐山轨道客车股份有限公司制造，公开资料中暂未见确定型号。"}, {"model": "暂无型号", "maker": "中车大连机车车辆有限公司", "line": "Z4线", "spec": "120 km/h · 6A · 4M2T · 2025-2026造", "color": "#AC89B7", "signalling": "CBTC", "mt": "4M2T", "power": "DC 1500V 接触网供电", "desc": "该批次为天津Z4线的6A编组列车，由中车大连机车车辆有限公司制造，公开资料中暂未见确定型号。"}, {"model": "SFM120", "maker": "中车青岛四方机车车辆股份有限公司", "line": "津静线/5号线", "spec": "135 km/h · 6B · 4M2T · GoA2 · 4组 · 2023-2024造", "color": "#F7B5C7", "signalling": "CBTC，GoA2", "mt": "2M1T", "power": "DC 1500V 接触网供电", "opSpeed": "120 km/h", "desc": "SFM120型为天津津静线/5号线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用3B编组、2M1T动拖配置。"}, {"model": "SFM120", "maker": "中车青岛四方机车车辆股份有限公司", "line": "津静线/5号线", "spec": "135 km/h · 3B · 2M1T · GoA2 · 10组 · 2023-2024造", "color": "#F7B5C7", "signalling": "CBTC，GoA2", "mt": "2M1T", "power": "DC 1500V 接触网供电", "opSpeed": "120 km/h", "desc": "SFM120型为天津津静线/5号线使用的地铁列车，由中车青岛四方机车车辆股份有限公司制造，采用3B编组、2M1T动拖配置。"}]}, {"key": "wx", "name": "无锡", "name_en": "Wuxi", "trains": [{"model": "WXL1", "maker": "中车株洲电力机车有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 23组 · 2013-2014造", "color": "#E50012", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V第三轨供电", "opSpeed": "80 km/h", "desc": "WXL1为无锡1号线使用的6节B型车，由中车株洲电力机车有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "WXL1(B)", "maker": "中车株洲电力机车有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 5组 · 2019造", "color": "#E50012", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V第三轨供电", "opSpeed": "80 km/h", "desc": "WXL1(B)为无锡1号线使用的6节B型车，由中车株洲电力机车有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "PM065", "maker": "中车南京浦镇车辆有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 23组 · 2013-2015造", "color": "#1EAA39", "signalling": "Wireless-CBTC移动闭塞", "mt": "4M2T", "power": "DC1500V第三轨供电", "opSpeed": "80 km/h", "desc": "PM065为无锡2号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "PM122", "maker": "中车南京浦镇车辆有限公司", "line": "3号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 27组 · 2017-2020造", "color": "#036EB7", "signalling": "Wireless-CBTC移动闭塞", "mt": "4M2T", "power": "DC1500V第三轨供电", "opSpeed": "80 km/h", "desc": "PM122为无锡3号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "PM147", "maker": "中车南京浦镇车辆有限公司", "line": "3号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 1组 · 2019造", "color": "#036EB7", "signalling": "Wireless-CBTC移动闭塞", "mt": "4M2T", "power": "DC1500V第三轨供电", "opSpeed": "80 km/h", "desc": "PM147为无锡3号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0320"}, {"model": "WXL4", "maker": "中车株洲电力机车有限公司", "line": "4号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 25组 · 2020-2021造", "color": "#9813A8", "signalling": "Wireless-CBTC移动闭塞", "mt": "4M2T", "power": "DC1500V第三轨供电", "opSpeed": "80 km/h", "desc": "WXL4为无锡4号线使用的6节B型车，由中车株洲电力机车有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "PMANJ", "maker": "中车南京浦镇车辆有限公司", "line": "无锡地铁5号线", "spec": "-- · 4B · -- · 41组 · 2025-2027造", "power": "DC1500V第三轨供电", "desc": "PMANJ为无锡地铁5号线使用的4节B型车，由中车南京浦镇车辆有限公司制造。该型为在建或增购批次车辆，公开的电机、信号与车组编号信息尚不完整。"}, {"model": "WXS1", "maker": "中车株洲电力机车有限公司", "line": "S1线/1号线", "spec": "135 km/h · 6B · 4M2T · GoA2 · 32组 · 2023-2024造", "color": "#E50012", "motor": "中车株洲所tDriver-MD1040永磁同步牵引电机，230kW/台", "signalling": "CBTC移动闭塞", "mt": "4M2T", "power": "DC1500V第三轨供电", "opSpeed": "120 km/h", "desc": "WXS1为无锡S1线/1号线使用的6节B型车，由中车株洲电力机车有限公司制造。车辆设计速度135km/h，日常运营最高速度120km/h。", "fleet": "S101–S132"}]}, {"key": "ly", "name": "洛阳", "name_en": "Luoyang", "trains": []}, {"key": "dg", "name": "东莞", "name_en": "Dongguan", "trains": [{"model": "PM246", "maker": "中车南京浦镇车辆有限公司/中车广东轨道交通车辆有限公司", "line": "1号线", "spec": "135 km/h · 6B · 4M2T · GoA4 · 34组 · 2023-2025造", "color": "#4471C6", "signalling": "CBTC（GoA4全自动运行）", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "120 km/h", "desc": "东莞1号线的6节编组B型列车，东莞1号线全自动运行列车，6节编组B型车。"}, {"model": "PM063", "maker": "中车南京浦镇车辆有限公司/中车广东轨道交通车辆有限公司", "line": "2号线", "spec": "135 km/h · 6B · 4M2T · GoA2 · 20组 · 2013造", "color": "#E62B2C", "motor": "庞巴迪 MJA 250-19 三相交流牵引电动机", "signalling": "西门子 Trainguard MT CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "120 km/h", "desc": "东莞2号线的6节编组B型列车，东莞2号线首批车，牵引系统为庞巴迪供货。", "fleet": "02001–02020"}, {"model": "PM220", "maker": "中车广东轨道交通车辆有限公司", "line": "2号线", "spec": "135 km/h · 6B · 4M2T · GoA2 · 9组 · 2022造", "color": "#E62B2C", "signalling": "西门子 Trainguard MT CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "120 km/h", "desc": "东莞2号线的6节编组B型列车，东莞2号线增购车，与首批车同线运行。"}]}, {"key": "ty", "name": "太原", "name_en": "Taiyuan", "trains": [{"model": "TYM01", "maker": "中车大连机车车辆有限公司", "line": "1号线", "spec": "110 km/h · 6A · 4M2T · GoA4 · 2023-2025造", "color": "#1B5EAB", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2023-2025造批次，由中车大连机车车辆制造的TYM01型列车，用于太原1号线，采用6A编组。具备GoA4级全自动运行能力。"}, {"model": "TYM02", "maker": "中车大连机车车辆有限公司", "line": "2号线", "spec": "110 km/h · 6A · 4M2T · GoA4 · 24组 · 2019-2020造", "color": "#DA2B30", "signalling": "西门子信号系统（CBTC）", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2019-2020造的24组批次，由中车大连机车车辆制造的TYM02型列车，用于太原2号线，采用6A编组。具备GoA4级全自动运行能力。"}]}, {"key": "nt", "name": "南通", "name_en": "Nantong", "trains": [{"model": "PM163", "maker": "中车南京浦镇车辆有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 35组 · 2020-2022造", "color": "#E20210", "signalling": "卡斯柯CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM163为南通1号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0101–0135"}, {"model": "PM191", "maker": "中车南京浦镇车辆有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 21组 · 2022造", "color": "#5392E2", "signalling": "卡斯柯CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM191为南通2号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "PMA25", "maker": "中车南京浦镇车辆有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 2023-2025造", "color": "#5392E2", "signalling": "卡斯柯CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PMA25为南通2号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}]}, {"key": "lz", "name": "兰州", "name_en": "Lanzhou", "trains": [{"model": "DKZ92", "maker": "中车长春轨道客车股份有限公司", "line": "1号线", "spec": "90 km/h · 6A · -- · 26组 · 2015-2017造", "color": "#0097CE", "signalling": "卡斯柯CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2015-2017造的26组批次，由中车长春轨道客车制造的DKZ92型列车，用于兰州1号线，采用6A编组。服务于该线日常城市客运。"}, {"model": "CCD5067", "maker": "中车长春轨道客车股份有限公司", "line": "2号线", "spec": "90 km/h · 6A · -- · 10组 · 2022-2023造", "color": "#F40B3D", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2022-2023造的10组批次，由中车长春轨道客车制造的CCD5067型列车，用于兰州2号线，采用6A编组。服务于该线日常城市客运。"}]}, {"key": "hhht", "name": "呼和浩特", "name_en": "Hohhot", "trains": [{"model": "CCD5024", "maker": "中车长春轨道客车股份有限公司", "line": "1号线", "spec": "90 km/h · 6B · -- · GoA3 · 24组 · 2018-2020造", "color": "#E50012", "signalling": "交控科技CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2018-2020造的24组批次，由中车长春轨道客车制造的CCD5024型列车，用于呼和浩特1号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "CCD5028", "maker": "中车长春轨道客车股份有限公司", "line": "2号线", "spec": "90 km/h · 6B · -- · GoA3 · 10组 · 2018-2020造", "color": "#009FE8", "signalling": "中国通号CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2018-2020造的10组批次，由中车长春轨道客车制造的CCD5028型列车，用于呼和浩特2号线，采用6B编组。服务于该线日常城市客运。"}]}, {"key": "tz", "name": "台州", "name_en": "Taizhou", "trains": [{"model": "D型市域动车组", "maker": "中车唐山机车车辆有限公司/台州唐车轨道交通装备公司", "line": "市域S1线", "spec": "140 km/h · 4D · 2M2T · GoA4 · 31组 · 2022-04造", "color": "#3783D9", "mt": "2M2T", "power": "AC25kV接触网供电", "opSpeed": "140 km/h", "desc": "D型市域动车组为台州市域S1线使用的4节市域D型车，由中车唐山机车车辆有限公司制造。运营最高速度140km/h。"}, {"model": "D型市域动车组", "maker": "中车唐山机车车辆有限公司/台州唐车轨道交通装备公司", "line": "台州市域铁路S2线", "spec": "140 km/h · 4D · 2M2T · GoA4 · 25组", "signalling": "CBTC系统", "mt": "2M2T", "power": "AC25kV接触网供电", "opSpeed": "140 km/h", "desc": "D型市域动车组为台州市域铁路S2线使用的4节市域D型车，由中车唐山机车车辆有限公司制造。运营最高速度140km/h。"}]}, {"key": "gz", "name": "广州", "name_en": "Guangzhou", "trains": [{"model": "A1", "maker": "Adtranz-Siemens", "line": "1号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 21组 · 1996-1999造", "color": "#F3D03E", "motor": "西门子 1TB2010-0GA02 鼠笼式三相异步牵引电动机（190 kW）", "signalling": "西门子 Trainguard LZB 700M", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "广州1号线的6节编组A型列车，广州地铁最早的一批A型车，由西门子与Adtranz联合供货。", "fleet": "1x01-02 至 1x41-42"}, {"model": "A3", "maker": "长春长客-庞巴迪轨道车辆有限公司", "line": "1号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 8组 · 2006造", "color": "#F3D03E", "signalling": "西门子 Trainguard LZB 700M", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "广州1号线的6节编组A型列车，1号线增购车，属庞巴迪MOVIA平台。"}, {"model": "A4", "maker": "中车株洲电力机车有限公司", "line": "2号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 27组 · 2009-2011造", "color": "#00629B", "motor": "西门子 1TB2010-1GA02 三相异步牵引电动机", "signalling": "西门子 Trainguard LZB 700M", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "广州2号线的6节编组A型列车，2号线首批A型车。", "fleet": "02x001-002 至 02x053-054"}, {"model": "A5", "maker": "中车株洲电力机车有限公司", "line": "2号线/8号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 32组 · 2011-2014造", "color": "#00629B", "motor": "南车株洲电机 YQ-190-5 三相异步牵引电动机", "signalling": "西门子 Trainguard LZB 700M", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "广州2号线/8号线的6节编组A型列车，为2号线与8号线拆分运营增购的A型车，末列曾试验英威腾牵引。", "fleet": "08x101-102 至 08x163-164"}, {"model": "CCD5062 (A8)", "maker": "中车长春轨道客车股份有限公司", "line": "8号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 13组 · 2022-2023造", "color": "#00629B", "motor": "永磁同步牵引电动机（多数为 tDriver-MD1041）", "signalling": "西门子 Trainguard LZB 700M", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "广州8号线的6节编组A型列车，8号线增购车，整批采用永磁同步牵引。", "fleet": "08x213-214 至 08x237-238"}, {"model": "B1", "maker": "西门子/中车株洲电力机车有限公司", "line": "3号线", "spec": "135 km/h · 3B · 2M1T · GoA2 · 40组 · 2005-2007造", "color": "#ECA154", "motor": "西门子 1TB2013-1GA02 三相异步牵引电动机（230 kW）", "signalling": "泰雷兹 SelTrac IS", "mt": "2M1T", "power": "DC 1500V 接触网受电", "opSpeed": "120 km/h", "desc": "广州3号线的3节编组B型列车，3号线首批车为3节编组，运营时两列重联成6节。", "fleet": "03x001 至 03x040"}, {"model": "B2", "maker": "中车株洲电力机车有限公司", "line": "3号线", "spec": "135 km/h · 6B · 4M2T · GoA2 · 25组 · 2009-2011造", "color": "#ECA154", "motor": "西门子 1TB2013-0GB02 三相异步牵引电动机", "signalling": "泰雷兹 SelTrac IS", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "120 km/h", "desc": "广州3号线的6节编组B型列车，3号线北延增购的6节编组B型车。"}, {"model": "B4", "maker": "中车株洲电力机车有限公司/广州中车轨道交通装备有限公司", "line": "3号线", "spec": "135 km/h · 6B · 4M2T · GoA2 · 26组 · 2011-2013造", "color": "#ECA154", "motor": "西门子 1TB2013-0GB02 三相异步牵引电动机（个别列车试验国产YQ-230）", "signalling": "泰雷兹 SelTrac IS", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "120 km/h", "desc": "广州3号线的6节编组B型列车，3号线增购车，其中一列曾装国产化牵引电机试验。"}, {"model": "B10", "maker": "广州中车轨道交通装备有限公司", "line": "3号线", "spec": "135 km/h · 6B · 4M2T · GoA2 · 10组 · 2021-2022造", "color": "#ECA154", "signalling": "泰雷兹 SelTrac IS", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "120 km/h", "desc": "广州3号线的6节编组B型列车，3号线较晚一批增购车，是广州地铁中较晚仍用非国产化牵引系统的车型。"}, {"model": "CCD5059 (B11)", "maker": "中车长春轨道客车股份有限公司", "line": "3号线", "spec": "135 km/h · 6B · 4M2T · GoA2 · 18组 · 2022-2023造", "color": "#ECA154", "motor": "永磁同步牵引电动机 tDriver-MD1040", "signalling": "泰雷兹 SelTrac IS", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "120 km/h", "desc": "广州3号线的6节编组B型列车，3号线最新增购车，采用永磁同步牵引，个别列车试验碳化硅器件。", "fleet": "03x163-164 至 03x197-198"}, {"model": "SFM03 (L1)", "maker": "中车青岛四方机车车辆股份有限公司", "line": "4号线", "spec": "100 km/h · 4LB · 4M · GoA2 · 30组 · 2005-2007造", "color": "#00843D", "motor": "三菱 MB-7009-A 三相异步直线电动机（155 kW）", "signalling": "西门子 Trainguard MT CBTC", "mt": "4M", "power": "DC 1500V 第三轨受电（车辆段接触网双受流）", "opSpeed": "90 km/h", "desc": "广州4号线的4节编组直线电机B型列车，4号线直线电机列车，靠车载直线电机与轨道反应板产生牵引力。", "fleet": "04x001-002 至 04x059-060"}, {"model": "SFM37 (L5)", "maker": "中车广东轨道交通车辆有限公司", "line": "4号线", "spec": "100 km/h · 4LB · 4M · GoA2 · 27组 · 2016-2017造", "color": "#00843D", "motor": "国产化直线电动机 tDriver-MV2", "signalling": "西门子 Trainguard MT CBTC", "mt": "4M", "power": "DC 1500V 第三轨受电（车辆段接触网双受流）", "opSpeed": "90 km/h", "desc": "广州4号线的4节编组直线电机B型列车，4号线增购直线电机列车，牵引电机已国产化。", "fleet": "04x061-062 至 04x113-114"}, {"model": "SFM08 (L2)", "maker": "中车青岛四方机车车辆股份有限公司", "line": "5号线", "spec": "100 km/h · 6LB · 6M · GoA2 · 30组 · 2008-2010造", "color": "#C5003E", "motor": "三相异步直线电动机", "signalling": "西门子 Trainguard MT CBTC", "mt": "6M", "power": "DC 1500V 第三轨受电（车辆段接触网双受流）", "opSpeed": "90 km/h", "desc": "广州5号线的6节编组直线电机B型列车，5号线首批直线电机列车，6节编组全动车。"}, {"model": "SFM19 (L4)", "maker": "中车青岛四方机车车辆股份有限公司", "line": "5号线", "spec": "100 km/h · 6LB · 6M · GoA2 · 20组 · 2011-2012造", "color": "#C5003E", "motor": "国产化三相异步直线电动机", "signalling": "西门子 Trainguard MT CBTC", "mt": "6M", "power": "DC 1500V 第三轨受电（车辆段接触网双受流）", "opSpeed": "90 km/h", "desc": "广州5号线的6节编组直线电机B型列车，5号线后一批增购车，直线电机为国产化产品。"}, {"model": "SFM19 (L4)", "maker": "中车青岛四方机车车辆股份有限公司", "line": "5号线", "spec": "100 km/h · 6LB · 6M · GoA2 · 12组 · 2013造", "color": "#C5003E", "motor": "国产化三相异步直线电动机", "signalling": "西门子 Trainguard MT CBTC", "mt": "6M", "power": "DC 1500V 第三轨受电（车辆段接触网双受流）", "opSpeed": "90 km/h", "desc": "广州5号线的6节编组直线电机B型列车，5号线后一批增购车，直线电机为国产化产品。"}, {"model": "SFM9x (L7)", "maker": "中车广东轨道交通车辆有限公司", "line": "5号线", "spec": "100 km/h · 6LB · 6M · GoA2 · 14组 · 2021-2023造", "color": "#C5003E", "motor": "三相异步直线电动机", "signalling": "西门子 Trainguard MT CBTC", "mt": "6M", "power": "DC 1500V 第三轨受电（车辆段接触网双受流）", "opSpeed": "90 km/h", "desc": "广州5号线的6节编组直线电机B型列车，5号线最新增购的直线电机列车。"}, {"model": "SFM15 (L3)", "maker": "中车青岛四方机车车辆股份有限公司", "line": "6号线", "spec": "100 km/h · 4LB · 4M · GoA2 · 51组 · 2011-2013/2016造", "color": "#80225F", "motor": "三菱 MB-7009-B 三相异步直线电动机（165 kW）", "signalling": "卡斯柯 Urbalis 888 CBTC", "mt": "4M", "power": "DC 1500V 第三轨受电（车辆段接触网双受流）", "opSpeed": "90 km/h", "desc": "广州6号线的4节编组直线电机B型列车，6号线首批直线电机列车，4节编组全动车。", "fleet": "06x001-002 至 06x101-102"}, {"model": "SFM76 (L6)", "maker": "中车广东轨道交通车辆有限公司", "line": "6号线", "spec": "100 km/h · 4LB · 4M · GoA2 · 38组 · 2020-2022造", "color": "#80225F", "motor": "三相异步直线电动机", "signalling": "卡斯柯 Urbalis 888 CBTC", "mt": "4M", "power": "DC 1500V 第三轨受电（车辆段接触网双受流）", "opSpeed": "90 km/h", "desc": "广州6号线的4节编组直线电机B型列车，6号线增购直线电机列车。"}, {"model": "B5", "maker": "中车株洲电力机车有限公司/广州中车轨道交通装备有限公司", "line": "7号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 23组 · 2015-2016造", "color": "#97D700", "motor": "中车株洲电机 YQ-190-8G 三相异步牵引电动机", "signalling": "铁科智控 MTC-I CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "广州7号线的6节编组B型列车，7号线首批B型车。", "fleet": "07x001-002 至 07x045-046"}, {"model": "SFM72 (B9)", "maker": "佛山中车四方轨道车辆有限公司", "line": "7号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 13组 · 2019-2021造", "color": "#97D700", "motor": "中车株洲电机 YQ-190-2F 三相异步牵引电动机", "signalling": "铁科智控 MTC-I CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "广州7号线的6节编组B型列车，7号线西延增购车。", "fleet": "07x047-048 至 07x071-072"}, {"model": "SFM9x (B12)", "maker": "中车株洲电力机车有限公司/广州中车轨道交通装备有限公司", "line": "7号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 19组 · 2023-2025造", "color": "#97D700", "motor": "永磁同步牵引电动机 TGJ-50S24-3", "signalling": "铁科智控 MTC-I CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "广州7号线的6节编组B型列车，7号线二期增购车，采用永磁同步牵引。", "fleet": "07x073-074 至 07x109-110"}, {"model": "A2", "maker": "长春长客-庞巴迪轨道车辆有限公司", "line": "8号线/1号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 26组 · 2002-2005造", "color": "#008C95", "signalling": "西门子 Trainguard LZB 700M", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "广州8号线/1号线的6节编组A型列车，原为2号线车辆，属庞巴迪MOVIA平台，后调配至8号线与1号线使用。"}, {"model": "GZL8 (A6)", "maker": "中车株洲电力机车有限公司/广州中车轨道交通装备有限公司", "line": "8号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 24组 · 2018-2020造", "color": "#008C95", "motor": "中车株洲电机 YQ-190-8F 三相异步牵引电动机", "signalling": "西门子 Trainguard LZB 700M", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "广州8号线的6节编组A型列车，8号线北延增购A型车。", "fleet": "08x165-166 至 08x211-212"}, {"model": "GZL9 (B6)", "maker": "中车株洲电力机车有限公司/广州中车轨道交通装备有限公司", "line": "9号线", "spec": "135 km/h · 6B · 4M2T · GoA2 · 16组 · 2016-2018造", "color": "#71CC98", "motor": "ABB AMXM280 三相异步牵引电动机", "signalling": "泰雷兹 SelTrac CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "120 km/h", "desc": "广州9号线的6节编组B型列车，9号线B型车，牵引电机由ABB供货。", "fleet": "09x001-002 起共16列"}, {"model": "GZL10 (B13)", "maker": "中车株洲电力机车有限公司", "line": "10号线", "spec": "90 km/h · 6B · 4M2T · GoA4 · 43组 · 2023-2025造", "color": "#6E90B9", "motor": "永磁同步牵引电动机 TGJ-50S24-5", "signalling": "CBTC（GoA4全自动运行）", "mt": "4M2T", "power": "DC 1500V 接触网受电", "desc": "广州10号线的6节编组B型列车，10号线全自动运行列车，采用永磁同步牵引。", "fleet": "10x001-002 至 10x085-086"}, {"model": "GZL11 (A9)", "maker": "中车株洲电力机车有限公司", "line": "11号线", "spec": "90 km/h · 8A · 6M2T · GoA4 · 55组 · 2023-2024造", "color": "#FABC26", "motor": "永磁同步牵引电动机 tDriver-MD1041.J1", "signalling": "CBTC（GoA4全自动运行）", "mt": "6M2T", "power": "DC 1500V 接触网受电", "desc": "广州11号线的8节编组A型列车，11号线环线8节编组全自动运行列车，采用永磁同步牵引。", "fleet": "11x001-002 至 11x109-110"}, {"model": "GZL12 (A10)", "maker": "中车株洲电力机车有限公司", "line": "12号线", "spec": "90 km/h · 6A · 4M2T · GoA4 · 47组 · 2024-2025造", "color": "#59611F", "motor": "永磁同步牵引电动机", "signalling": "CBTC（GoA4全自动运行）", "mt": "4M2T", "power": "DC 1500V 接触网受电", "desc": "广州12号线的6节编组A型列车，12号线全自动运行列车，采用永磁同步牵引。"}, {"model": "GZM13 (A7)", "maker": "中车大连机车车辆有限公司", "line": "13号线", "spec": "110 km/h · 8A · 6M2T · GoA2 · 17组 · 2016-2017造", "color": "#8E8C13", "motor": "湘潭电机 YQ-190-10B 三相异步牵引电动机", "signalling": "卡斯柯 Urbalis 888 CBTC", "mt": "6M2T", "power": "DC 1500V 接触网受电", "opSpeed": "100 km/h", "desc": "广州13号线的8节编组A型列车，13号线8节编组A型车。", "fleet": "13x001-002 至 13x033-034"}, {"model": "B7", "maker": "广州中车轨道交通装备有限公司", "line": "14号线/21号线", "spec": "135 km/h · 6B · 4M2T · GoA2 · 30组 · 2017-2019造", "color": "#81312F", "motor": "中车株洲电机 YQ-230-1 三相异步牵引电动机", "signalling": "上海电气泰雷兹 SelTrac CBTC", "mt": "4M2T", "power": "DC 1500V 第三轨受电", "opSpeed": "120 km/h", "desc": "广州14号线/21号线的6节编组B型列车，14号线快线B型车，可与21号线列车调配使用。", "fleet": "14001-14002 至 14059-14060"}, {"model": "B14", "maker": "广州中车轨道交通装备有限公司", "line": "14号线/21号线", "spec": "135 km/h · 6B · 4M2T · GoA2 · 16组 · 2023造", "color": "#81312F", "motor": "永磁同步牵引电动机 tDriver-MD1040 (J3)", "signalling": "上海电气泰雷兹 SelTrac CBTC", "mt": "4M2T", "power": "DC 1500V 第三轨受电", "opSpeed": "120 km/h", "desc": "广州14号线/21号线的6节编组B型列车，14号线与21号线增购车，采用永磁同步牵引。", "fleet": "14x061-062 至 14x091-092"}, {"model": "市域D1型 (D1)", "maker": "中车株洲电力机车有限公司", "line": "18号线/22号线", "spec": "180 km/h · 8D · 6M2T · GoA3 · 25组 · 2020-2022造", "color": "#1D51B6", "motor": "中车株洲电机 YQ-250-4A 三相异步牵引电动机（300 kW）", "signalling": "铁科智控 MTC-I CBTC", "mt": "6M2T", "power": "AC 25kV 接触网受电", "opSpeed": "160 km/h", "desc": "广州18号线/22号线的8节编组市域D型列车，18号线市域D型车，8节编组，服务于南北快线。", "fleet": "18x001-002 至 18x049-050"}, {"model": "SRC160CZ", "maker": "中车株洲电力机车有限公司", "line": "18号线", "spec": "180 km/h · 8D · 6M2T · GoA3 · 1组 · 2025-12造", "color": "#1D51B6", "signalling": "铁科智控 MTC-I CBTC", "mt": "6M2T", "power": "AC 25kV 接触网受电", "opSpeed": "160 km/h", "desc": "广州18号线的8节编组市域D型列车，18号线新造的单列市域车，公开技术细节尚少。"}, {"model": "B8", "maker": "广州中车轨道交通装备有限公司", "line": "21号线/14号线", "spec": "135 km/h · 6B · 4M2T · GoA2 · 33组 · 2016-2018造", "color": "#332877", "motor": "中车株洲电机 YQ-230-1 三相异步牵引电动机", "signalling": "上海电气泰雷兹 SelTrac CBTC", "mt": "4M2T", "power": "DC 1500V 第三轨受电", "opSpeed": "120 km/h", "desc": "广州21号线/14号线的6节编组B型列车，21号线快线B型车，可与14号线列车调配使用。", "fleet": "21001-21002 至 21065-21066"}, {"model": "市域D2型 (D2)", "maker": "中车株洲电力机车有限公司/广州中车轨道交通装备有限公司", "line": "22号线/18号线", "spec": "180 km/h · 8D · 6M2T · GoA3 · 15组 · 2020-2022造", "color": "#91453B", "motor": "中车株洲电机 YQ-250-4A 三相异步牵引电动机（300 kW）", "signalling": "铁科智控 MTC-I CBTC", "mt": "6M2T", "power": "AC 25kV 接触网受电", "opSpeed": "160 km/h", "desc": "广州22号线/18号线的8节编组市域D型列车，22号线市域D型车，8节编组。", "fleet": "22x001-002 至 22x029-030"}, {"model": "Innovia APM100", "maker": "庞巴迪运输Bombardier Transportation", "line": "珠江新城核心区市政交通项目旅客自动输送系统", "spec": "60 km/h · 2x · 2M · GoA4 · 7组 · 2009-2010造", "color": "#00B5E2", "signalling": "全自动运行（GoA4）", "mt": "2M", "power": "3AC 600V 第三轨受电（胶轮）", "desc": "广州珠江新城核心区市政交通项目旅客自动输送系统的2节编组列车，珠江新城APM为胶轮旅客自动输送系统，无人驾驶短途接驳。"}, {"model": "CNDDB", "maker": "中车株洲电力机车有限公司/广州中车轨道交通装备有限公司", "line": "海珠环岛新型", "spec": "80 km/h · 4x · 3M1T · 7组 · 2014造", "color": "#009877", "mt": "3M1T", "power": "超级电容储能，站内快速充电，区间无触网运行", "opSpeed": "70 km/h", "desc": "广州海珠环岛新型的4节编组列车，海珠有轨电车为100%低地板车辆，靠超级电容储能无触网运行、站内快速充电。"}, {"model": "THP1", "maker": "中车株洲电力机车有限公司/广州中车轨道交通装备有限公司", "line": "黄埔1号线", "spec": "80 km/h · 4x · 3M1T · 16组 · 2019-2020造", "color": "#BF0008", "motor": "中车株洲电机 YQ-110A 三相异步牵引电动机（110 kW）", "mt": "3M1T", "power": "DC 750V 超级电容与钛酸锂电池储能，站内充电", "opSpeed": "70 km/h", "desc": "广州黄埔1号线的4节编组列车，黄埔有轨电车1号线车辆，采用超级电容与钛酸锂电池混合储能，区间无接触网。"}, {"model": "THP2", "maker": "中车株洲电力机车有限公司/广州中车轨道交通装备有限公司", "line": "黄埔2号线", "spec": "80 km/h · 4x · 3M1T · 12组 · 2022-2023造", "color": "#206A97", "mt": "3M1T", "desc": "广州黄埔2号线的4节编组列车，黄埔有轨电车2号线车辆，为储能式低地板有轨电车。"}, {"model": "SFM27 (B3)", "maker": "佛山中车四方轨道车辆有限公司", "line": "佛山1号线", "spec": "-- · 4B · 2M2T · GoA2 · 6组 · 2015-2016造", "color": "#C4D600", "signalling": "西门子 Trainguard MT CBTC", "mt": "2M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "广州佛山1号线的4节编组B型列车，广佛线增购B型车，4节编组。"}, {"model": "SFM77", "maker": "中车青岛四方机车车辆股份有限公司", "line": "佛山1号线", "spec": "-- · 4B · 2M2T · GoA2 · 18组 · 2019-2020造", "color": "#C4D600", "signalling": "西门子 Trainguard MT CBTC", "mt": "2M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "广州佛山1号线的4节编组B型列车，广佛线后一批增购B型车，4节编组。"}, {"model": "DKZ29 (B3)", "maker": "中车长春轨道客车股份有限公司", "line": "佛山1号线", "spec": "90 km/h · 4B · 2M2T · GoA2 · 27组 · 2010-2011造", "color": "#C4D600", "signalling": "西门子 Trainguard MT CBTC", "mt": "2M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "广州佛山1号线的4节编组B型列车，广佛线首批B型车，4节编组。"}, {"model": "SFM53", "maker": "佛山中车四方轨道车辆有限公司", "line": "佛山2号线", "spec": "120 km/h · 6B · 4M2T · GoA2 · 25组 · 2019-2021造", "color": "#FF010B", "motor": "中车株洲电机 YQ-190-29B/C 三相异步牵引电动机", "signalling": "CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "100 km/h", "desc": "广州佛山2号线的6节编组B型列车，佛山2号线6节编组B型车，个别列车试验永磁同步牵引。"}, {"model": "SFM9x", "maker": "佛山中车四方轨道车辆有限公司", "line": "佛山2号线", "spec": "120 km/h · 6B · 4M2T · GoA2 · 2020-2021造", "color": "#FF010B", "signalling": "CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "100 km/h", "desc": "广州佛山2号线的6节编组B型列车，佛山2号线同型车辆，公开批次信息不完整。"}]}, {"key": "nj", "name": "南京", "name_en": "Nanjing", "trains": [{"model": "NJ01-01", "maker": "中车南京浦镇车辆有限公司", "line": "1号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 20组 · 2004-2005造", "color": "#0097CE", "motor": "阿尔斯通4LCA-2138三相异步电动机", "signalling": "西门子Trainguard LZB 700 M（FTGS准移动闭塞）", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "NJ01-01为南京1号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "NJ01-02", "maker": "中车南京浦镇车辆有限公司", "line": "1号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 21组 · 2007-2008造", "color": "#0097CE", "signalling": "西门子Trainguard LZB 700 M（FTGS准移动闭塞）", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "NJ01-02为南京1号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "PM0A (NJ01-03)", "maker": "中车南京浦镇车辆有限公司", "line": "1号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 4组 · 2010-2011造", "color": "#0097CE", "signalling": "西门子Trainguard LZB 700 M（FTGS准移动闭塞）", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM0A (NJ01-03)为南京1号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "PM079 (NJ01-04)", "maker": "中车南京浦镇车辆有限公司", "line": "1号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 13组 · 2014-2015造", "color": "#0097CE", "signalling": "西门子Trainguard LZB 700 M（FTGS准移动闭塞）", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM079 (NJ01-04)为南京1号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "PM148 (NJ01-05)", "maker": "中车南京浦镇车辆有限公司", "line": "1号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 9组 · 2020造", "color": "#0097CE", "signalling": "西门子Trainguard LZB 700 M（FTGS准移动闭塞）", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM148 (NJ01-05)为南京1号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "NJ02-01", "maker": "中车南京浦镇车辆有限公司", "line": "2号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 35组 · 2009-2011造", "color": "#AB0A3D", "signalling": "西门子Trainguard MT CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "NJ02-01为南京2号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "PM105 (NJ02-02)", "maker": "中车南京浦镇车辆有限公司", "line": "2号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 14组 · 2017-2018造", "color": "#AB0A3D", "signalling": "西门子Trainguard MT CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM105 (NJ02-02)为南京2号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "PM149 (NJ02-03)", "maker": "中车南京浦镇车辆有限公司", "line": "2号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 10组 · 2019-2021造", "color": "#AB0A3D", "signalling": "西门子Trainguard MT CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM149 (NJ02-03)为南京2号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "PM055 (NJ03-01)", "maker": "中车南京浦镇车辆有限公司", "line": "3号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 46组 · 2013-2015造", "color": "#009845", "signalling": "西门子Trainguard MT CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM055 (NJ03-01)为南京3号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "车号001002–091092（46列）"}, {"model": "PM172 (NJ03-02)", "maker": "中车南京浦镇车辆有限公司", "line": "3号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 12组 · 2020-2021造", "color": "#009845", "signalling": "西门子Trainguard MT CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM172 (NJ03-02)为南京3号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "车号093094–115116（12列）"}, {"model": "P0086 (NJ03-03)", "maker": "中车南京浦镇车辆有限公司", "line": "3号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 4组 · 2024造", "color": "#009845", "signalling": "西门子Trainguard MT CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "P0086 (NJ03-03)为南京3号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "PM073 (NJ04-01)", "maker": "中车南京浦镇车辆有限公司", "line": "4号线", "spec": "120 km/h · 6B · 4M2T · GoA2 · 29组 · 2014-2017造", "color": "#7E57C5", "signalling": "泰雷兹SelTrac CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "PM073 (NJ04-01)为南京4号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度120km/h，日常运营最高速度100km/h。"}, {"model": "PM132 (NJ05-01)", "maker": "中车南京浦镇车辆有限公司", "line": "5号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 50组 · 2018-2023造", "color": "#FDDA24", "signalling": "西门子Trainguard MT CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM132 (NJ05-01)为南京5号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "PM223 (NJ06-01)", "maker": "中车南京浦镇车辆有限公司", "line": "6号线/S1号线", "spec": "120 km/h · 6B · 4M2T · GoA2 · 43组 · 2022-2024造", "color": "#02B2AB", "motor": "西安阿尔斯通永济4ECA-2120-I三相异步电动机", "signalling": "CBTC移动闭塞", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "PM223 (NJ06-01)为南京6号线/S1号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度120km/h，日常运营最高速度100km/h。"}, {"model": "PM156 (NJ07-01)", "maker": "中车南京浦镇车辆有限公司", "line": "7号线", "spec": "90 km/h · 6B · 4M2T · GoA4 · 53组 · 2019-2022造", "color": "#4B772A", "signalling": "西门子Trainguard MT CBTC（GoA4）", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM156 (NJ07-01)为南京7号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "PM224 (NJ09-01)", "maker": "中车南京浦镇车辆有限公司", "line": "9号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 20组 · 2022-2024造", "color": "#FA4517", "signalling": "CBTC移动闭塞", "mt": "4M2T", "power": "DC1500V接触网供电", "desc": "PM224 (NJ09-01)为南京9号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。该型为在建或增购批次车辆，公开的电机、信号与车组编号信息尚不完整。"}, {"model": "PM056 (NJ10-01)", "maker": "中车南京浦镇车辆有限公司", "line": "10号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 21组 · 2013-2014造", "color": "#BC955C", "signalling": "西门子Trainguard LZB 700 M（FTGS准移动闭塞）", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM056 (NJ10-01)为南京10号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "车号001002–041042（21列）"}, {"model": "PM225 (NJ10-02)", "maker": "中车南京浦镇车辆有限公司", "line": "10号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 15组 · 2022-2023造", "color": "#BC955C", "signalling": "西门子Trainguard LZB 700 M（FTGS准移动闭塞）", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM225 (NJ10-02)为南京10号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "PM060", "maker": "中车南京浦镇车辆有限公司", "line": "S1号线/6号线", "spec": "120 km/h · 6B · 4M2T · GoA2 · 15组 · 2013-2014造", "color": "#00AFAA", "signalling": "泰雷兹SelTrac CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "PM060为南京S1号线/6号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度120km/h，日常运营最高速度100km/h。"}, {"model": "PMA9(A)", "maker": "中车南京浦镇车辆有限公司", "line": "S2号线(宁马城际)", "spec": "-- · 4B · -- · GoA2 · 25组 · 2024-2025造", "color": "#BB353E", "signalling": "CBTC移动闭塞", "power": "DC1500V接触网供电", "opSpeed": "120 km/h", "desc": "PMA9(A)为南京S2号线(宁马城际)使用的4节B型车，由中车南京浦镇车辆有限公司制造。运营最高速度120km/h。"}, {"model": "PM083", "maker": "中车南京浦镇车辆有限公司", "line": "S3号线", "spec": "135 km/h · 6B · 4M2T · GoA2 · 24组 · 2015-2017造", "color": "#B36A94", "signalling": "CBTC移动闭塞", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "PM083为南京S3号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度135km/h，日常运营最高速度100km/h。"}, {"model": "PM222", "maker": "中车南京浦镇车辆有限公司", "line": "S4号线(宁滁城际)", "spec": "160 km/h · 4D · 2M2T · GoA2 · 14组 · 2022-2024造", "color": "#FF661F", "signalling": "CBTC移动闭塞", "mt": "2M2T", "power": "AC25kV接触网供电", "opSpeed": "140 km/h", "desc": "PM222为南京S4号线(宁滁城际)使用的4节市域D型车，由中车南京浦镇车辆有限公司制造。车辆设计速度160km/h，日常运营最高速度140km/h。"}, {"model": "PM176", "maker": "中车南京浦镇车辆有限公司", "line": "S6号线(宁句城际)", "spec": "135 km/h · 4B · 3M1T · GoA2 · 33组 · 2020造", "color": "#B58BD7", "signalling": "CBTC移动闭塞", "mt": "3M1T", "power": "DC1500V接触网供电", "opSpeed": "120 km/h", "desc": "PM176为南京S6号线(宁句城际)使用的4节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度135km/h，日常运营最高速度120km/h。"}, {"model": "PM106", "maker": "中车南京浦镇车辆有限公司", "line": "S7号线", "spec": "135 km/h · 4B · 3M1T · GoA2 · 11组 · 2016造", "color": "#EC9BAD", "signalling": "CBTC移动闭塞", "mt": "3M1T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "PM106为南京S7号线使用的4节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度135km/h，日常运营最高速度100km/h。"}, {"model": "PM070", "maker": "中车南京浦镇车辆有限公司", "line": "S8号线", "spec": "135 km/h · 4B · 3M1T · GoA2 · 26组 · 2013-2014造", "color": "#EC7700", "signalling": "阿尔斯通CBTC", "mt": "3M1T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "PM070为南京S8号线使用的4节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度135km/h，日常运营最高速度100km/h。"}, {"model": "PM150", "maker": "中车南京浦镇车辆有限公司", "line": "S8号线", "spec": "135 km/h · 4B · 3M1T · GoA2 · 4组 · 2019-2021造", "color": "#EC7700", "signalling": "阿尔斯通CBTC", "mt": "3M1T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "PM150为南京S8号线使用的4节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度135km/h，日常运营最高速度100km/h。"}, {"model": "PM107", "maker": "中车南京浦镇车辆有限公司", "line": "S9号线", "spec": "135 km/h · 3B · 2M1T · GoA2 · 12组 · 2017-2018造", "color": "#F5B335", "signalling": "CBTC移动闭塞", "mt": "2M1T", "power": "DC1500V接触网供电", "opSpeed": "120 km/h", "desc": "PM107为南京S9号线使用的3节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度135km/h，日常运营最高速度120km/h。"}, {"model": "PM068", "maker": "中车南京浦镇车辆有限公司", "line": "麒麟", "spec": "80 km/h · 5Tram · 2M2F1T · GoA1 · 7组 · 2014造", "color": "#0DAC67", "mt": "2M2F1T", "power": "车载储能供电（车站接触网充电，区间无接触网）", "opSpeed": "70 km/h", "desc": "PM068为南京麒麟使用的5节低地板有轨电车，由中车南京浦镇车辆有限公司制造。车辆为100%低地板现代有轨电车，最高速度70km/h，日常运行受道路路口信号影响。"}, {"model": "PM075", "maker": "中车南京浦镇车辆有限公司", "line": "麒麟", "spec": "80 km/h · 5Tram · 2M2F1T · GoA1 · 1组 · 2015造", "color": "#0DAC67", "mt": "2M2F1T", "power": "车载储能供电（车站接触网充电，区间无接触网）", "opSpeed": "70 km/h", "desc": "PM075为南京麒麟使用的5节低地板有轨电车，由中车南京浦镇车辆有限公司制造。车辆为100%低地板现代有轨电车，最高速度70km/h，日常运行受道路路口信号影响。"}, {"model": "PM135", "maker": "苏州中车轨道交通车辆有限公司", "line": "麒麟", "spec": "80 km/h · 5Tram · 2M2F1T · GoA1 · 4组 · 2018造", "color": "#0DAC67", "mt": "2M2F1T", "power": "车载储能供电（车站接触网充电，区间无接触网）", "opSpeed": "70 km/h", "desc": "PM135为南京麒麟使用的5节低地板有轨电车，由苏州中车轨道交通车辆有限公司制造。车辆为100%低地板现代有轨电车，最高速度70km/h，日常运行受道路路口信号影响。"}, {"model": "PM069", "maker": "中车南京浦镇车辆有限公司", "line": "河西", "spec": "80 km/h · 5Tram · 2M2F1T · GoA1 · 7组 · 2014造", "color": "#00A199", "mt": "2M2F1T", "power": "车载储能供电（车站接触网充电，区间无接触网）", "opSpeed": "70 km/h", "desc": "PM069为南京河西使用的5节低地板有轨电车，由中车南京浦镇车辆有限公司制造。车辆为100%低地板现代有轨电车，最高速度70km/h，日常运行受道路路口信号影响。"}]}, {"key": "wh", "name": "武汉", "name_en": "Wuhan", "trains": [{"model": "DKZ8", "maker": "中车长春轨道客车股份有限公司", "line": "1号线", "spec": "90 km/h · 4B · 2M2T · GoA2 · 12组 · 2003-2004造", "color": "#0067A4", "motor": "东芝 SEA-402 三相异步牵引电动机", "signalling": "泰雷兹 SelTrac IS（国内首条 CBTC）", "mt": "2M2T", "power": "DC 750V 第三轨受电", "opSpeed": "80 km/h", "desc": "武汉1号线的4节编组B型列车，武汉1号线首批B型车，是国内较早开通的CBTC线路车辆。", "fleet": "A01–A12"}, {"model": "DKZ54", "maker": "中车长春轨道客车股份有限公司", "line": "1号线", "spec": "90 km/h · 4B · 2M2T · GoA2 · 14组 · 2013-2014造", "color": "#0067A4", "signalling": "泰雷兹 SelTrac IS（国内首条 CBTC）", "mt": "2M2T", "power": "DC 750V 第三轨受电", "opSpeed": "80 km/h", "desc": "武汉1号线的4节编组B型列车，武汉1号线增购B型车，牵引逆变器为东芝系产品。", "fleet": "A34–A47"}, {"model": "WHL1", "maker": "中车株洲电力机车有限公司", "line": "1号线", "spec": "90 km/h · 4B · 2M2T · GoA2 · 21组 · 2009-2010造", "color": "#0067A4", "motor": "大连东芝 SEA-402 三相异步牵引电动机", "signalling": "泰雷兹 SelTrac IS（国内首条 CBTC）", "mt": "2M2T", "power": "DC 750V 第三轨受电", "opSpeed": "80 km/h", "desc": "武汉1号线的4节编组B型列车，武汉1号线二期车辆。", "fleet": "A13–A33"}, {"model": "CCD5046？", "maker": "中车长春轨道客车股份有限公司", "line": "1号线", "spec": "90 km/h · 4B · 2M2T · GoA2 · 25组 · 2016-2018造", "color": "#0067A4", "motor": "中车株洲电机 YQ-190系列三相异步牵引电动机", "signalling": "泰雷兹 SelTrac IS（国内首条 CBTC）", "mt": "2M2T", "power": "DC 750V 第三轨受电", "opSpeed": "80 km/h", "desc": "武汉1号线的4节编组B型列车，武汉1号线最新一批增购车。", "fleet": "A48–A72"}, {"model": "WHL2", "maker": "中车株洲电力机车有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA3 · 30组 · 2011-2013造", "color": "#E99BC1", "motor": "西门子 1TB2010-1GA02 三相异步牵引电动机", "signalling": "卡斯柯 Urbalis 888 CBTC", "mt": "4M2T", "power": "DC 750V 第三轨受电", "opSpeed": "80 km/h", "desc": "武汉2号线的6节编组B型列车，武汉2号线少量增购车，与首批车同型。", "fleet": "B01–B33（与首批合批编号）"}, {"model": "DKZ94", "maker": "中车长春轨道客车股份有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA3 · 12组 · 2015-2016造", "color": "#E99BC1", "signalling": "卡斯柯 Urbalis 888 CBTC", "mt": "4M2T", "power": "DC 750V 第三轨受电", "opSpeed": "80 km/h", "desc": "武汉2号线的6节编组B型列车，武汉2号线增购B型车。", "fleet": "B34–B45"}, {"model": "WHL2", "maker": "中车株洲电力机车有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA3 · 3组 · 2016造", "color": "#E99BC1", "motor": "西门子 1TB2010-1GA02 三相异步牵引电动机", "signalling": "卡斯柯 Urbalis 888 CBTC", "mt": "4M2T", "power": "DC 750V 第三轨受电", "opSpeed": "80 km/h", "desc": "武汉2号线的6节编组B型列车，武汉2号线少量增购车，与首批车同型。", "fleet": "B01–B33（与首批合批编号）"}, {"model": "CCD5004", "maker": "中车长春轨道客车股份有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA3 · 40组 · 2017-2019造", "color": "#E99BC1", "motor": "纵西 ZXAM-1902A-4 三相异步牵引电动机", "signalling": "卡斯柯 Urbalis 888 CBTC", "mt": "4M2T", "power": "DC 750V 第三轨受电", "opSpeed": "80 km/h", "desc": "武汉2号线的6节编组B型列车，武汉2号线南延及增购车辆。", "fleet": "B46–B85"}, {"model": "DKZ55", "maker": "中车长春轨道客车股份有限公司", "line": "3号线", "spec": "90 km/h · 6B · 4M2T · GoA3 · 29组 · 2013-2015造", "color": "#DAB866", "motor": "南车株洲电机 YQ-190-13 三相异步牵引电动机", "signalling": "泰雷兹 SelTrac CBTC", "mt": "4M2T", "power": "DC 750V 第三轨受电", "opSpeed": "80 km/h", "desc": "武汉3号线的6节编组B型列车，武汉3号线首批B型车。", "fleet": "C01–C29"}, {"model": "CCD5041", "maker": "中车长春轨道客车股份有限公司", "line": "3号线", "spec": "90 km/h · 6B · 4M2T · GoA3 · 19组 · 2020-2022造", "color": "#DAB866", "motor": "中车株洲电机 YQ-190系列三相异步牵引电动机", "signalling": "泰雷兹 SelTrac CBTC", "mt": "4M2T", "power": "DC 750V 第三轨受电", "opSpeed": "80 km/h", "desc": "武汉3号线的6节编组B型列车，武汉3号线增购车辆。", "fleet": "C30–C48"}, {"model": "WHL4", "maker": "中车株洲电力机车有限公司", "line": "4号线", "spec": "90 km/h · 6B · 4M2T · GoA3 · 15组 · 2013造", "color": "#B8D200", "motor": "西门子 1TB2010-1GA02 三相异步牵引电动机", "signalling": "卡斯柯 Urbalis 888 CBTC", "mt": "4M2T", "power": "DC 750V 第三轨受电", "opSpeed": "80 km/h", "desc": "武汉4号线的6节编组B型列车，武汉4号线首批B型车。", "fleet": "D01–D15"}, {"model": "DKZ64？", "maker": "中车长春轨道客车股份有限公司/武汉中车长客轨道车辆有限公司", "line": "4号线", "spec": "90 km/h · 6B · 4M2T · GoA3 · 24组 · 2014-2015造", "color": "#B8D200", "motor": "中车株洲电机 YQ-190-13 三相异步牵引电动机", "signalling": "卡斯柯 Urbalis 888 CBTC", "mt": "4M2T", "power": "DC 750V 第三轨受电", "opSpeed": "80 km/h", "desc": "武汉4号线的6节编组B型列车，武汉4号线二期车辆。", "fleet": "D16–D39"}, {"model": "CCD5017", "maker": "中车长春轨道客车股份有限公司", "line": "4号线", "spec": "90 km/h · 6B · 4M2T · GoA3 · 31组 · 2018-2020造", "color": "#B8D200", "motor": "纵西 ZXAM1902A-4 三相异步牵引电动机", "signalling": "卡斯柯 Urbalis 888 CBTC", "mt": "4M2T", "power": "DC 750V 第三轨受电", "opSpeed": "80 km/h", "desc": "武汉4号线的6节编组B型列车，武汉4号线增购车辆。", "fleet": "D40–D70"}, {"model": "CCD5029", "maker": "中车长春轨道客车股份有限公司", "line": "5号线", "spec": "90 km/h · 6A · 4M2T · GoA4 · 35组 · 2019-2021造", "color": "#E65E52", "motor": "中车株洲电机 YQ-190系列三相异步牵引电动机", "signalling": "北京交控科技 CBTC（GoA4全自动运行）", "mt": "4M2T", "power": "DC 1500V 第三轨受电", "opSpeed": "80 km/h", "desc": "武汉5号线的6节编组A型列车，武汉5号线全自动运行A型车。", "fleet": "E01–E35"}, {"model": "WHL6", "maker": "中车株洲电力机车有限公司/武汉中车株机轨道交通装备有限公司", "line": "6号线", "spec": "90 km/h · 6A · 4M2T · GoA3 · 40组 · 2016造", "color": "#007733", "motor": "东芝 SEA-439A 三相异步牵引电动机", "signalling": "卡斯柯 Urbalis 888 CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "武汉6号线的6节编组A型列车，武汉6号线二期车辆。", "fleet": "F41–F51"}, {"model": "WHL6", "maker": "中车株洲电力机车有限公司/武汉中车株机轨道交通装备有限公司", "line": "6号线", "spec": "90 km/h · 6A · 4M2T · GoA3 · 11组 · 2021造", "color": "#007733", "motor": "东芝 SEA-439A 三相异步牵引电动机", "signalling": "卡斯柯 Urbalis 888 CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "武汉6号线的6节编组A型列车，武汉6号线二期车辆。", "fleet": "F41–F51"}, {"model": "DKZ103", "maker": "中车长春轨道客车股份有限公司", "line": "7号线", "spec": "110 km/h · 6A · 4M2T · GoA3 · 40组 · 2016-2018造", "color": "#EE7800", "motor": "湘潭电机 YQ-190-12B 三相异步牵引电动机", "signalling": "泰雷兹 SelTrac CBTC", "mt": "4M2T", "power": "DC 1500V 第三轨受电", "opSpeed": "100 km/h", "desc": "武汉7号线的6节编组A型列车，武汉7号线首批A型车。", "fleet": "G01–G40"}, {"model": "WHL7", "maker": "中车株洲电力机车有限公司", "line": "7号线", "spec": "110 km/h · 6A · 4M2T · GoA3 · 15组 · 2018造", "color": "#EE7800", "motor": "中车株洲电机 YQ-190系列三相异步牵引电动机", "signalling": "泰雷兹 SelTrac CBTC", "mt": "4M2T", "power": "DC 1500V 第三轨受电", "opSpeed": "100 km/h", "desc": "武汉7号线的6节编组A型列车，武汉7号线增购车辆。", "fleet": "G41–G55"}, {"model": "CCD5069", "maker": "中车长春轨道客车股份有限公司", "line": "7号线", "spec": "110 km/h · 6A · 4M2T · GoA3 · 30组 · 2021-2023造", "color": "#EE7800", "motor": "湘潭电机 YQ-190-12C 三相异步牵引电动机", "signalling": "泰雷兹 SelTrac CBTC", "mt": "4M2T", "power": "DC 1500V 第三轨受电", "opSpeed": "100 km/h", "desc": "武汉7号线的6节编组A型列车，武汉7号线北延车辆。", "fleet": "G56–G85"}, {"model": "CCD5080", "maker": "中车长春轨道客车股份有限公司", "line": "5号线", "spec": "90 km/h · 6A · 4M2T · GoA4 · 7组 · 2023-2024造", "color": "#E65E52", "signalling": "北京交控科技 CBTC（GoA4全自动运行）", "mt": "4M2T", "power": "DC 1500V 第三轨受电", "opSpeed": "80 km/h", "desc": "武汉5号线的6节编组A型列车，武汉5号线增购全自动运行列车。", "fleet": "E36–E42"}, {"model": "DKZ104", "maker": "中车长春轨道客车股份有限公司", "line": "8号线", "spec": "90 km/h · 6A · 4M2T · GoA3 · 20组 · 2016-2018造", "color": "#9AAEAD", "motor": "西门子 1TB2010-1GA02 三相异步牵引电动机", "signalling": "CBTC", "mt": "4M2T", "power": "DC 1500V 第三轨受电", "opSpeed": "80 km/h", "desc": "武汉8号线的6节编组A型列车，武汉8号线首批A型车。", "fleet": "H01–H20"}, {"model": "WHL8", "maker": "中车株洲电力机车有限公司", "line": "8号线", "spec": "90 km/h · 6A · 4M2T · GoA3 · 27组 · 2019-2021造", "color": "#9AAEAD", "motor": "东芝 SEA-439B 三相异步牵引电动机", "signalling": "CBTC", "mt": "4M2T", "power": "DC 1500V 第三轨受电", "opSpeed": "80 km/h", "desc": "武汉8号线的6节编组A型列车，武汉8号线二三期车辆。", "fleet": "H21–H47"}, {"model": "CCD5005", "maker": "中车长春轨道客车股份有限公司", "line": "11号线", "spec": "110 km/h · 6A · 4M2T · GoA3 · 12组 · 2017-2018造", "color": "#FDD000", "motor": "中车株洲电机 YQ-190-26 三相异步牵引电动机", "signalling": "泰雷兹 SelTrac CBTC", "mt": "4M2T", "power": "DC 1500V 第三轨受电", "opSpeed": "100 km/h", "desc": "武汉11号线的6节编组A型列车，武汉11号线东段首批A型车。", "fleet": "K01–K12"}, {"model": "CCD5047", "maker": "中车长春轨道客车股份有限公司", "line": "11号线", "spec": "110 km/h · 6A · 4M2T · GoA3 · 22组 · 2020-2022造", "color": "#FDD000", "motor": "鼠笼式三相异步牵引电动机", "signalling": "泰雷兹 SelTrac CBTC", "mt": "4M2T", "power": "DC 1500V 第三轨受电", "opSpeed": "100 km/h", "desc": "武汉11号线的6节编组A型列车，武汉11号线增购车辆。", "fleet": "K13–K34"}, {"model": "CCD509x", "maker": "中车长春轨道客车股份有限公司", "line": "12号线", "spec": "80 km/h · 6A · 4M2T · GoA4 · 79组 · 2024-2026造", "color": "#4096DF", "signalling": "卡斯柯 CBTC（GoA4全自动运行）", "mt": "4M2T", "power": "DC 1500V 接触网受电", "desc": "武汉12号线的6节编组A型列车，武汉12号线环线全自动运行列车，采用接触网供电。"}, {"model": "WHL16", "maker": "中车株洲电力机车有限公司", "line": "16号线", "spec": "135 km/h · 4A · 3M1T · GoA3 · 23组 · 2020-2023造", "color": "#D9577D", "motor": "中车株洲电机 YQ-230系列三相异步牵引电动机", "signalling": "卡斯柯 Urbalis 888 CBTC", "mt": "3M1T", "power": "DC 1500V 第三轨受电", "opSpeed": "120 km/h", "desc": "武汉16号线的4节编组A型列车，武汉16号线4节编组A型车，服务于汉南方向。", "fleet": "P01–P23"}, {"model": "WHL19", "maker": "中车株洲电力机车有限公司", "line": "19号线", "spec": "135 km/h · 6A · 4M2T · GoA3 · 15组 · 2021-2023造", "color": "#18A079", "signalling": "卡斯柯 Urbalis 888 CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "120 km/h", "desc": "武汉19号线的6节编组A型列车，武汉19号线市域A型车，6节编组，采用接触网供电。"}, {"model": "WHL21", "maker": "中车株洲电力机车有限公司", "line": "21号线(阳逻线)", "spec": "110 km/h · 4A · 3M1T · GoA3 · 25组 · 2016-2017造", "color": "#B60081", "signalling": "CBTC", "mt": "3M1T", "power": "DC 1500V 第三轨受电", "opSpeed": "100 km/h", "desc": "武汉21号线(阳逻线)的4节编组A型列车，阳逻线4节编组A型车，预留扩编至6节的条件。", "fleet": "U01–U25"}, {"model": "CCD300x", "maker": "中车长春轨道客车股份有限公司", "line": "光谷L1线/光谷L2线/光谷L3线", "spec": "70 km/h · 5x · -- · GoA0 · 26组 · 2017-2018造", "color": "#BAB0D9", "desc": "武汉光谷L1线/光谷L2线/光谷L3线的5节编组列车，光谷有轨电车增购的5模块低地板车辆。"}, {"model": "CCD300x", "maker": "中车长春轨道客车股份有限公司", "line": "光谷L1线/光谷L2线/光谷L3线", "spec": "70 km/h · 5x · -- · GoA0 · 17组 · 2018-2019造", "color": "#BAB0D9", "desc": "武汉光谷L1线/光谷L2线/光谷L3线的5节编组列车，光谷有轨电车增购的5模块低地板车辆。"}, {"model": "暂无型号", "maker": "中车株洲电力机车有限公司", "line": "车都T1线", "spec": "80 km/h · 4x · 3M1T · GoA1 · 21组 · 2016-2017造", "color": "#B28146", "mt": "3M1T", "power": "超级电容储能，停站充电", "desc": "武汉车都T1线的4节编组列车，车都T1线储能式有轨电车，停站充电运行。"}, {"model": "SFS04", "maker": "中车青岛四方机车车辆股份有限公司", "line": "光谷空轨旅游专线", "spec": "70 km/h · 2x · 2M · GoA4 · 2022造", "color": "#38A9E5", "mt": "2M", "desc": "武汉光谷空轨旅游专线的2节编组列车，光谷空轨为悬挂式单轨系统，列车吊挂在轨道梁下方运行。"}]}, {"key": "hz", "name": "杭州", "name_en": "Hangzhou", "trains": [{"model": "PM0(G)", "maker": "中车南京浦镇车辆有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 48组 · 2010-2012造", "color": "#DF4661", "signalling": "安萨尔多CBTC移动闭塞", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM0(G)为杭州1号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "01001–01048"}, {"model": "PM121", "maker": "中车南京浦镇车辆有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 24组 · 2017-2019造", "color": "#DF4661", "signalling": "安萨尔多CBTC移动闭塞", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM121为杭州1号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "01049–01072"}, {"model": "PM144", "maker": "中车南京浦镇车辆有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 8组 · 2019-2020造", "color": "#DF4661", "signalling": "安萨尔多CBTC移动闭塞", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM144为杭州1号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "01073–01080"}, {"model": "PM066", "maker": "中车南京浦镇车辆有限公司/杭州中车车辆有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 27组 · 2013-2014造", "color": "#DE5307", "signalling": "安萨尔多STS CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM066为杭州2号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "02001–02027"}, {"model": "PM098", "maker": "杭州中车车辆有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 17组 · 2016-2017造", "color": "#DE5307", "signalling": "安萨尔多STS CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM098为杭州2号线使用的6节B型车，由杭州中车车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "02028–02044"}, {"model": "PM134", "maker": "杭州中车车辆有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 2组 · 2018造", "color": "#DE5307", "signalling": "安萨尔多STS CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM134为杭州2号线使用的6节B型车，由杭州中车车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "02045–02046"}, {"model": "PM138", "maker": "中车南京浦镇车辆有限公司/杭州中车车辆有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 20组 · 2019-2020造", "color": "#DE5307", "signalling": "安萨尔多STS CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM138为杭州2号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "02047–02066"}, {"model": "PM178", "maker": "中车南京浦镇车辆有限公司/杭州中车车辆有限公司", "line": "3号线", "spec": "90 km/h · 6AH · 4M2T · GoA2 · 78组 · 2020-2023造", "color": "#FFCD00", "signalling": "众合科技BiTRACON CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM178为杭州3号线使用的6节AH型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "03001–03078"}, {"model": "PMAQ3", "maker": "中车南京浦镇车辆有限公司", "line": "3号线", "spec": "-- · 6AH · -- · 14组 · 2025-2026造", "color": "#FFCD00", "signalling": "众合科技BiTRACON CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PMAQ3为杭州3号线使用的6节AH型车，由中车南京浦镇车辆有限公司制造。运营最高速度80km/h。"}, {"model": "PM082", "maker": "中车南京浦镇车辆有限公司", "line": "4号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 29组 · 2014-2015造", "color": "#6CC24A", "signalling": "众合科技BiTRACON CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM082为杭州4号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "04001–04029"}, {"model": "PM174", "maker": "中车南京浦镇车辆有限公司", "line": "4号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 32组 · 2020-2022造", "color": "#6CC24A", "signalling": "众合科技BiTRACON CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM174为杭州4号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "04030–04061"}, {"model": "PMAQ1", "maker": "中车南京浦镇车辆有限公司", "line": "4号线", "spec": "-- · 6B · -- · 14组 · 2025-2026造", "color": "#6CC24A", "signalling": "众合科技BiTRACON CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PMAQ1为杭州4号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。运营最高速度80km/h。"}, {"model": "PM126", "maker": "杭州中车车辆有限公司", "line": "5号线", "spec": "90 km/h · 6AH · 4M2T · GoA2 · 61组 · 2017-2019造", "color": "#00AEC7", "signalling": "众合科技BiTRACON CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM126为杭州5号线使用的6节AH型车，由杭州中车车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "05001–05061"}, {"model": "PMAAD", "maker": "中车南京浦镇车辆有限公司", "line": "5号线", "spec": "90 km/h · 6AH · 4M2T · GoA2 · 9组 · 2024-2025造", "color": "#00AEC7", "signalling": "众合科技BiTRACON CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PMAAD为杭州5号线使用的6节AH型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "05062–05070"}, {"model": "PM119", "maker": "中车南京浦镇车辆有限公司/杭州中车车辆有限公司", "line": "6号线", "spec": "120 km/h · 6AH · 4M2T · GoA2 · 42组 · 2016-2018造", "color": "#274EE9", "signalling": "众合科技BiTRACON CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "PM119为杭州6号线使用的6节AH型车，由中车南京浦镇车辆有限公司制造。车辆设计速度120km/h，日常运营最高速度100km/h。", "fleet": "06001–06042"}, {"model": "PM146", "maker": "中车南京浦镇车辆有限公司/杭州中车车辆有限公司", "line": "6号线", "spec": "120 km/h · 6AH · 4M2T · GoA2 · 12组 · 2019-2021造", "color": "#274EE9", "signalling": "众合科技BiTRACON CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "PM146为杭州6号线使用的6节AH型车，由中车南京浦镇车辆有限公司制造。车辆设计速度120km/h，日常运营最高速度100km/h。", "fleet": "06043–06054"}, {"model": "PM157", "maker": "杭州中车车辆有限公司", "line": "7号线", "spec": "110 km/h · 6A · 4M2T · GoA2 · 34组 · 2019-2021造", "color": "#87179D", "signalling": "众合科技BiTRACON CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "PM157为杭州7号线使用的6节A型车，由杭州中车车辆有限公司制造。车辆设计速度110km/h，日常运营最高速度100km/h。", "fleet": "07001–07034"}, {"model": "PM158", "maker": "杭州中车车辆有限公司", "line": "8号线", "spec": "110 km/h · 6A · 4M2T · GoA2 · 11组 · 2020-2021造", "color": "#AB1459", "motor": "湘潭电机YQ-230-1A/YQ-230-1B，230kW/台", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "PM158为杭州8号线使用的6节A型车，由杭州中车车辆有限公司制造。车辆设计速度110km/h，日常运营最高速度100km/h。", "fleet": "08001–08011"}, {"model": "PM145", "maker": "杭州中车车辆有限公司", "line": "9号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 31组 · 2019-2021造", "color": "#BE4D00", "signalling": "CBTC移动闭塞", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM145为杭州9号线使用的6节B型车，由杭州中车车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "09001–09031"}, {"model": "PMAQ5", "maker": "中车南京浦镇车辆有限公司", "line": "9号线", "spec": "-- · 6B · -- · 10组 · 2025-2026造", "color": "#BE4D00", "signalling": "CBTC移动闭塞", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PMAQ5为杭州9号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。运营最高速度80km/h。", "fleet": "09032–09041"}, {"model": "PM170", "maker": "中车南京浦镇车辆有限公司", "line": "10号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 16组 · 2020-2021造", "color": "#DAAA00", "motor": "天津纵西ZXAM1901A-4A，190kW/台", "signalling": "CBTC移动闭塞", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM170为杭州10号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "10001–10016"}, {"model": "PMAQ8", "maker": "中车南京浦镇车辆有限公司", "line": "杭州地铁12号线", "spec": "-- · 4AH · -- · 29组 · 2025-2027造", "power": "DC1500V接触网供电", "desc": "PMAQ8为杭州地铁12号线使用的6节AH型车，由中车南京浦镇车辆有限公司制造。该型为在建或增购批次车辆，公开的电机、信号与车组编号信息尚不完整。"}, {"model": "PMAQ8", "maker": "中车南京浦镇车辆有限公司", "line": "杭州地铁12号线", "spec": "-- · 6AH · -- · 4组 · 2025-2027造", "power": "DC1500V接触网供电", "desc": "PMAQ8为杭州地铁12号线使用的6节AH型车，由中车南京浦镇车辆有限公司制造。该型为在建或增购批次车辆，公开的电机、信号与车组编号信息尚不完整。"}, {"model": "PMAQ7", "maker": "中车南京浦镇车辆有限公司", "line": "杭州地铁15号线", "spec": "-- · 6AH · -- · 53组 · 2026-2027造", "power": "DC1500V接触网供电", "desc": "PMAQ7为杭州地铁15号线使用的6节AH型车，由中车南京浦镇车辆有限公司制造。该型为在建或增购批次车辆，公开的电机、信号与车组编号信息尚不完整。"}, {"model": "PM133", "maker": "中车南京浦镇车辆有限公司", "line": "16号线", "spec": "135 km/h · 4B · 3M1T · GoA2 · 21组 · 2018-2020造", "color": "#FFB25B", "signalling": "泰雷兹SelTrac CBTC", "mt": "3M1T", "power": "DC1500V接触网供电", "opSpeed": "120 km/h", "desc": "PM133为杭州16号线使用的4节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度135km/h，日常运营最高速度120km/h。", "fleet": "16001–16021"}, {"model": "PMAQ4", "maker": "中车南京浦镇车辆有限公司", "line": "杭州地铁18号线", "spec": "-- · 6A · -- · 4组 · 2026-2027造", "power": "DC1500V接触网供电", "desc": "PMAQ4为杭州地铁18号线使用的4节A型车，由中车南京浦镇车辆有限公司制造。该型为在建或增购批次车辆，公开的电机、信号与车组编号信息尚不完整。"}, {"model": "PMAQ4", "maker": "中车南京浦镇车辆有限公司", "line": "杭州地铁18号线", "spec": "-- · 4A · -- · 42组 · 2026-2027造", "power": "DC1500V接触网供电", "desc": "PMAQ4为杭州地铁18号线使用的4节A型车，由中车南京浦镇车辆有限公司制造。该型为在建或增购批次车辆，公开的电机、信号与车组编号信息尚不完整。"}, {"model": "PM179", "maker": "中车南京浦镇车辆有限公司/杭州中车车辆有限公司", "line": "19号线", "spec": "135 km/h · 6A · 4M2T · GoA2 · 45组 · 2021-2023造", "color": "#58BFD0", "signalling": "CBTC移动闭塞", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "120 km/h", "desc": "PM179为杭州19号线使用的6节A型车，由中车南京浦镇车辆有限公司制造。车辆设计速度135km/h，日常运营最高速度120km/h。", "fleet": "19001–19045"}, {"model": "PMAB5", "maker": "中车南京浦镇车辆有限公司", "line": "10号线/杭德城际", "spec": "120 km/h · 4A · 3M1T · GoA2 · 21组 · 2025-2026造", "color": "#DAAA00", "signalling": "CBTC移动闭塞", "mt": "3M1T", "power": "DC1500V接触网供电", "opSpeed": "120 km/h", "desc": "PMAB5为杭州10号线/杭德城际使用的4节A型车，由中车南京浦镇车辆有限公司制造。运营最高速度120km/h。"}, {"model": "PM143", "maker": "杭州中车车辆有限公司", "line": "杭海城际", "spec": "135 km/h · 4B · 3M1T · GoA2 · 17组 · 2019-2021造", "color": "#5B9BD5", "signalling": "CBTC移动闭塞", "mt": "3M1T", "power": "DC1500V接触网供电", "opSpeed": "120 km/h", "desc": "PM143为杭州杭海城际使用的4节B型车，由杭州中车车辆有限公司制造。车辆设计速度135km/h，日常运营最高速度120km/h。", "fleet": "HH001–HH017"}, {"model": "PM258", "maker": "杭州中车车辆有限公司", "line": "杭海城际", "spec": "135 km/h · 4B · 3M1T · GoA2 · 6组 · 2023-2024造", "color": "#5B9BD5", "signalling": "CBTC移动闭塞", "mt": "3M1T", "power": "DC1500V接触网供电", "opSpeed": "120 km/h", "desc": "PM258为杭州杭海城际使用的4节B型车，由杭州中车车辆有限公司制造。车辆设计速度135km/h，日常运营最高速度120km/h。", "fleet": "HH018–HH023"}, {"model": "PM139", "maker": "中车南京浦镇车辆有限公司", "line": "绍兴1号线(杭绍线)", "spec": "110 km/h · 6B · 4M2T · GoA2 · 18组 · 2019-2021造", "color": "#EF0303", "motor": "中车株洲电机YQ-190-25D/YQ-190-25E，190kW/台", "signalling": "CBTC移动闭塞", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "PM139为杭州绍兴1号线(杭绍线)使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度110km/h，日常运营最高速度100km/h。", "fleet": "01001–01018"}, {"model": "ZBM02", "maker": "河北京车轨道交通车辆装备有限公司", "line": "绍兴1号线(杭绍线)", "spec": "120 km/h · 6B · 4M2T · GoA2 · 27组 · 2020-2022造", "color": "#EF0303", "signalling": "CBTC移动闭塞", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "ZBM02为杭州绍兴1号线(杭绍线)使用的6节B型车，由河北京车轨道交通车辆装备有限公司制造。车辆设计速度120km/h，日常运营最高速度100km/h。", "fleet": "01019–01045"}]}, {"key": "zz", "name": "郑州", "name_en": "Zhengzhou", "trains": [{"model": "ZZL1", "maker": "中车株洲电力机车有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 25组 · 2011-2013造", "color": "#E60011", "signalling": "众合科技CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2011-2013造的25组批次，由中车株洲电力机车制造的ZZL1型列车，用于郑州1号线，采用6B编组。服务于该线日常城市客运。", "fleet": "0101–0125"}, {"model": "SFM48", "maker": "中车青岛四方机车车辆股份有限公司/郑州中车四方轨道车辆有限公司", "line": "1号线", "spec": "-- · 6B · 4M2T · GoA2 · 30组 · 2016-2019造", "color": "#E60011", "signalling": "众合科技CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2016-2019造的30组批次，由中车青岛四方机车车辆/郑州中车四方轨道车辆制造的SFM48型列车，用于郑州1号线，采用6B编组。服务于该线日常城市客运。", "fleet": "0126–0155"}, {"model": "SFM12x", "maker": "中车青岛四方机车车辆股份有限公司", "line": "1号线", "spec": "-- · 6B · 4M2T · GoA2 · 2024-2025造", "color": "#E60011", "signalling": "众合科技CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2024-2025造批次，由中车青岛四方机车车辆制造的SFM12x型列车，用于郑州1号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "ZZL2", "maker": "中车株洲电力机车有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 41组 · 2014-2016造", "color": "#F5D93F", "signalling": "中国通号CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2014-2016造的41组批次，由中车株洲电力机车制造的ZZL2型列车，用于郑州2号线，采用6B编组。服务于该线日常城市客运。", "fleet": "0201–0241"}, {"model": "SFM90", "maker": "中车青岛四方机车车辆股份有限公司/郑州中车四方轨道车辆有限公司", "line": "3号线", "spec": "-- · 6A · 4M2T · GoA2 · 36组 · 2020-2022造", "color": "#F39939", "signalling": "卡斯柯CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2020-2022造的36组批次，由中车青岛四方机车车辆/郑州中车四方轨道车辆制造的SFM90型列车，用于郑州3号线，采用6A编组。服务于该线日常城市客运。"}, {"model": "SFM101", "maker": "中车青岛四方机车车辆股份有限公司", "line": "3号线", "spec": "-- · 6A · 4M2T · GoA2 · 36组 · 2021-2023造", "color": "#F39939", "signalling": "卡斯柯CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2021-2023造的36组批次，由中车青岛四方机车车辆制造的SFM101型列车，用于郑州3号线，采用6A编组。服务于该线日常城市客运。"}, {"model": "SFM78", "maker": "中车青岛四方机车车辆股份有限公司/郑州中车四方轨道车辆有限公司", "line": "4号线", "spec": "-- · 6B · 4M2T · GoA2 · 31组 · 2019-2021造", "color": "#00A0E8", "signalling": "卡斯柯CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2019-2021造的31组批次，由中车青岛四方机车车辆/郑州中车四方轨道车辆制造的SFM78型列车，用于郑州4号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "ZZL5", "maker": "中车株洲电力机车有限公司", "line": "5号线", "spec": "90 km/h · 6A · 4M2T · GoA2 · 2018-2019造", "color": "#006A34", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2018-2019造批次，由中车株洲电力机车制造的ZZL5型列车，用于郑州5号线，采用6A编组。服务于该线日常城市客运。"}, {"model": "SFM100", "maker": "中车青岛四方机车车辆股份有限公司", "line": "6号线", "spec": "-- · 6A · 4M2T · GoA2 · 31组 · 2020-2024造", "color": "#AA139C", "signalling": "上海电气泰雷兹CBTC 2.0", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2020-2024造的31组批次，由中车青岛四方机车车辆制造的SFM100型列车，用于郑州6号线，采用6A编组。服务于该线日常城市客运。"}, {"model": "SFM106", "maker": "中车青岛四方机车车辆股份有限公司", "line": "7号线", "spec": "-- · 6A · 4M2T · GoA2 · 30组 · 2022-2024造", "color": "#D59F54", "signalling": "卡斯柯CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2022-2024造的30组批次，由中车青岛四方机车车辆制造的SFM106型列车，用于郑州7号线，采用6A编组。服务于该线日常城市客运。"}, {"model": "SFM111", "maker": "中车青岛四方机车车辆股份有限公司/郑州中车四方轨道车辆有限公司", "line": "8号线", "spec": "-- · 4A · 3M1T · GoA2 · 20组 · 2022-2024造", "color": "#E5E489", "mt": "3M1T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2022-2024造的20组批次，由中车青岛四方机车车辆/郑州中车四方轨道车辆制造的SFM111型列车，用于郑州8号线，采用4A编组。服务于该线日常城市客运。"}, {"model": "SFM112", "maker": "中车青岛四方机车车辆股份有限公司/郑州中车四方轨道车辆有限公司", "line": "8号线", "spec": "-- · 6A · 4M2T · GoA2 · 15组 · 2022-2024造", "color": "#E5E489", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2022-2024造的15组批次，由中车青岛四方机车车辆/郑州中车四方轨道车辆制造的SFM112型列车，用于郑州8号线，采用6A编组。服务于该线日常城市客运。"}, {"model": "SFM102", "maker": "中车青岛四方机车车辆股份有限公司", "line": "10号线", "spec": "-- · 6A · 4M2T · GoA4 · 14组 · 2021-2023造", "color": "#BD5A52", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2021-2023造的14组批次，由中车青岛四方机车车辆制造的SFM102型列车，用于郑州10号线，采用6A编组。具备GoA4级全自动运行能力。"}, {"model": "SFM107", "maker": "中车青岛四方机车车辆股份有限公司/郑州中车四方轨道车辆有限公司", "line": "12号线", "spec": "-- · 6B · 4M2T · GoA4 · 15组 · 2021-2023造", "color": "#165EA3", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2021-2023造的15组批次，由中车青岛四方机车车辆/郑州中车四方轨道车辆制造的SFM107型列车，用于郑州12号线，采用6B编组。具备GoA4级全自动运行能力。"}, {"model": "SFM59", "maker": "中车青岛四方机车车辆股份有限公司/郑州中车四方轨道车辆有限公司", "line": "14号线/9号线(城郊线)", "spec": "-- · 6B · 4M2T · GoA2 · 33组 · 2018-2020造", "color": "#B189BD", "signalling": "卡斯柯CBTC（14号线）", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2018-2020造的33组批次，由中车青岛四方机车车辆/郑州中车四方轨道车辆制造的SFM59型列车，用于郑州14号线/9号线(城郊线)，采用6B编组。服务于该线日常城市客运。"}, {"model": "SFM99", "maker": "中车青岛四方机车车辆股份有限公司", "line": "郑许城际线", "spec": "135 km/h · 4B · 3M1T · GoA4 · 20组 · 2021造", "color": "#1D4053", "mt": "3M1T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "120 km/h", "desc": "本条为2021造的20组批次，由中车青岛四方机车车辆制造的SFM99型列车，用于郑州郑许城际线，采用4B编组。具备GoA4级全自动运行能力。", "fleet": "ZX01、ZX03、ZX05、ZX07、ZX09、ZX11、ZX13、ZX15、ZX17、ZX19（郑州段10组）"}, {"model": "SFM110", "maker": "中车青岛四方机车车辆股份有限公司/郑州中车四方轨道车辆有限公司", "line": "取消项目(合并入SFM112)", "spec": "-- · 4A · -- · GoA2 · 6组 · 2022-2024造", "desc": "SFM110为郑州地铁原计划的4节A型车项目，后合并入SFM112型6节编组方案，未按原方案投入运营。故其运营速度、动拖比与编号等字段留空。"}]}, {"key": "xa", "name": "西安", "name_en": "Xi'an", "trains": [{"model": "XAM01", "maker": "中车大连机车车辆有限公司", "line": "1号线", "spec": "90 km/h · 6B · 3M3T · GoA2 · 25组 · 2011-2012造", "color": "#3F8CCF", "signalling": "西门子Trainguard MT CBTC", "mt": "3M3T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2011-2012造的25组批次，由中车大连机车车辆制造的XAM01型列车，用于西安1号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "XAM01(B)", "maker": "中车大连机车车辆有限公司", "line": "1号线", "spec": "90 km/h · 6B · 3M3T · GoA2 · 29组 · 2013-2016造", "color": "#3F8CCF", "signalling": "西门子Trainguard MT CBTC", "mt": "3M3T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2013-2016造的29组批次，由中车大连机车车辆制造的XAM01(B)型列车，用于西安1号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "XAM01(C)", "maker": "中车大连机车车辆有限公司", "line": "1号线", "spec": "90 km/h · 6B · 3M3T · GoA2 · 15组 · 2022-2023造", "color": "#3F8CCF", "signalling": "西门子Trainguard MT CBTC", "mt": "3M3T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2022-2023造的15组批次，由中车大连机车车辆制造的XAM01(C)型列车，用于西安1号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "DKZ27", "maker": "中车长春轨道客车股份有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 22组 · 2008-2011造", "color": "#D12E1A", "signalling": "浙大网新ASTS/众合BiTRACON CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2008-2011造的22组批次，由中车长春轨道客车制造的DKZ27型列车，用于西安2号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "DKZ75", "maker": "中车长春轨道客车股份有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 25组 · 2014-2016造", "color": "#D12E1A", "signalling": "浙大网新ASTS/众合BiTRACON CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2014-2016造的25组批次，由中车长春轨道客车制造的DKZ75型列车，用于西安2号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "暂无型号", "maker": "中车大连机车车辆有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 26组 · 2022-2023造", "color": "#D12E1A", "signalling": "浙大网新ASTS/众合BiTRACON CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2022-2023造的26组批次，由中车大连机车车辆制造的公开资料未见统一型号的列车，用于西安2号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "CCD5043", "maker": "中车长春轨道客车股份有限公司", "line": "3号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 29组 · 2020-2021造", "color": "#B56CA1", "signalling": "西门子Trainguard MT CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2020-2021造的29组批次，由中车长春轨道客车制造的CCD5043型列车，用于西安3号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "XAM03", "maker": "中车大连机车车辆有限公司", "line": "3号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 41组 · 2015-2016造", "color": "#B56CA1", "signalling": "西门子Trainguard MT CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2015-2016造的41组批次，由中车大连机车车辆制造的XAM03型列车，用于西安3号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "DKZ109", "maker": "中车长春轨道客车股份有限公司", "line": "4号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 45组 · 2017-2018造", "color": "#5EAD9F", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2017-2018造的45组批次，由中车长春轨道客车制造的DKZ109型列车，用于西安4号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "CCD5037", "maker": "中车长春轨道客车股份有限公司", "line": "5号线/4号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 67组 · 2020-2021造", "color": "#C7D43E", "motor": "阿尔斯通OptONIX牵引系统（含牵引电机）", "signalling": "交控科技CBTC（5号线）/卡斯柯Urbalis 888 CBTC（4号线）", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2020-2021造的67组批次，由中车长春轨道客车制造的CCD5037型列车，用于西安5号线/4号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "XAM06", "maker": "中车大连机车车辆有限公司", "line": "6号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 53组 · 2019-2022造", "color": "#767DB7", "signalling": "众合BiTRACON CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2019-2022造的53组批次，由中车大连机车车辆制造的XAM06型列车，用于西安6号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "XAM08", "maker": "中车大连机车车辆有限公司", "line": "8号线", "spec": "90 km/h · 6A · 4M2T · GoA4 · 79组", "color": "#EFAE00", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条共79组，由中车大连机车车辆制造的XAM08型列车，用于西安8号线，采用6A编组。具备GoA4级全自动运行能力。"}, {"model": "CCD5033", "maker": "中车长春轨道客车股份有限公司", "line": "9号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 29组 · 2019-2021造", "color": "#E59931", "signalling": "中国通号CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2019-2021造的29组批次，由中车长春轨道客车制造的CCD5033型列车，用于西安9号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "CCD5082", "maker": "中车长春轨道客车股份有限公司", "line": "10号线", "spec": "110 km/h · 6B · 4M2T · GoA4 · 16组 · 2023-2025造", "color": "#00A353", "signalling": "中国通号CBTC", "mt": "3M1T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2023-2025造的15组批次，由中车长春轨道客车制造的CCD5082型列车，用于西安10号线，采用4B编组。具备GoA4级全自动运行能力。"}, {"model": "CCD5082", "maker": "中车长春轨道客车股份有限公司", "line": "10号线", "spec": "110 km/h · 4B · 3M1T · GoA4 · 15组 · 2023-2025造", "color": "#00A353", "signalling": "中国通号CBTC", "mt": "3M1T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2023-2025造的15组批次，由中车长春轨道客车制造的CCD5082型列车，用于西安10号线，采用4B编组。具备GoA4级全自动运行能力。"}, {"model": "CCD5009", "maker": "中车长春轨道客车股份有限公司", "line": "14号线", "spec": "110 km/h · 6B · 4M2T · GoA2 · 15组 · 2018-2019造", "color": "#53B1C5", "signalling": "中国通号CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2018-2019造的15组批次，由中车长春轨道客车制造的CCD5009型列车，用于西安14号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "CCD5050", "maker": "中车长春轨道客车股份有限公司", "line": "14号线", "spec": "110 km/h · 6B · 4M2T · GoA2 · 13组 · 2020-2021造", "color": "#53B1C5", "signalling": "中国通号CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2020-2021造的13组批次，由中车长春轨道客车制造的CCD5050型列车，用于西安14号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "CCD5065", "maker": "中车长春轨道客车股份有限公司", "line": "14号线", "spec": "110 km/h · 6B · 4M2T · GoA2 · 4组 · 2022-2024造", "color": "#53B1C5", "signalling": "中国通号CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2022-2024造的4组批次，由中车长春轨道客车制造的CCD5065型列车，用于西安14号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "CCD5083", "maker": "中车长春轨道客车股份有限公司", "line": "15号线", "spec": "110 km/h · 6A · 4M2T · GoA4 · 6组 · 2024-2025造", "color": "#FF628C", "signalling": "中国通号信号系统（CBTC）", "mt": "3M1T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2024-2025造的11组批次，由中车长春轨道客车制造的CCD5083型列车，用于西安15号线，采用4A编组。具备GoA4级全自动运行能力。"}, {"model": "CCD5083", "maker": "中车长春轨道客车股份有限公司", "line": "15号线", "spec": "110 km/h · 4A · 3M1T · GoA4 · 11组 · 2024-2025造", "color": "#FF628C", "signalling": "中国通号信号系统（CBTC）", "mt": "3M1T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2024-2025造的11组批次，由中车长春轨道客车制造的CCD5083型列车，用于西安15号线，采用4A编组。具备GoA4级全自动运行能力。"}, {"model": "CCD5066", "maker": "中车长春轨道客车股份有限公司", "line": "16号线", "spec": "110 km/h · 6B · 4M2T · GoA4 · 13组 · 2022-2023造", "color": "#DF8563", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2022-2023造的13组批次，由中车长春轨道客车制造的CCD5066型列车，用于西安16号线，采用6B编组。具备GoA4级全自动运行能力。"}, {"model": "比亚迪云巴", "maker": "广安比亚迪实业有限公司", "line": "高新云巴", "spec": "80 km/h · 3x · 3M · GoA4 · 26组 · 2023-2024造", "color": "#4A9AD5", "signalling": "比亚迪全自动运行系统", "mt": "3M", "power": "车载锂离子电池供电（车站充电）", "opSpeed": "80 km/h", "desc": "本条为2023-2024造的26组批次，由广安比亚迪实业制造的比亚迪云巴型列车，用于西安高新云巴，采用3x编组。采用胶轮导轨与全自动运行，适合中低运量走廊。"}, {"model": "CL300", "maker": "中车株洲电力机车研究所有限公司", "line": "咸阳高新区智轨A1线", "spec": "70 km/h · 3x · 2M1T · GoA4 · 2019-2022造", "color": "#0062A8", "mt": "2M1T", "power": "车载电池储能供电（充电站快充）", "opSpeed": "70 km/h", "desc": "本条为2019-2022造批次，由中车株洲电力机车研究所制造的CL300型列车，用于西安咸阳高新区智轨A1线，采用3x编组。采用虚拟轨道跟随的胶轮电子导向方式，无实体钢轨。"}, {"model": "CL310", "maker": "中车株洲电力机车研究所有限公司", "line": "西咸新区智轨示范线1号线", "spec": "70 km/h · 3x · 2M1T · GoA4 · 5组 · 2021造", "color": "#3385FF", "mt": "2M1T", "power": "磷酸铁锂电池储能供电（充电站快充）", "opSpeed": "70 km/h", "desc": "本条为2021造的5组批次，由中车株洲电力机车研究所制造的CL310型列车，用于西安西咸新区智轨示范线1号线，采用3x编组。采用虚拟轨道跟随的胶轮电子导向方式，无实体钢轨。"}, {"model": "CL310", "maker": "中车株洲电力机车研究所有限公司", "line": "昆明池景区智轨旅游观光专线", "spec": "70 km/h · 3x · 2M1T · GoA4 · 6组 · 2021造", "color": "#A8EDC1", "mt": "2M1T", "power": "磷酸铁锂电池储能供电（充电站快充）", "opSpeed": "70 km/h", "desc": "本条为2021造的6组批次，由中车株洲电力机车研究所制造的CL310型列车，用于西安昆明池景区智轨旅游观光专线，采用3x编组。采用虚拟轨道跟随的胶轮电子导向方式，无实体钢轨。"}]}, {"key": "su", "name": "苏州", "name_en": "Suzhou", "trains": [{"model": "PM0(K)", "maker": "中车南京浦镇车辆有限公司", "line": "1号线", "spec": "90 km/h · 4B · 2M2T · GoA2 · 25组 · 2011造", "color": "#8DC21F", "motor": "西门子1TB2010-1GA02，190kW/台", "signalling": "西门子Trainguard MT CBTC", "mt": "2M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM0(K)为苏州1号线使用的4节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0101–0125"}, {"model": "PM087", "maker": "中车南京浦镇车辆有限公司", "line": "1号线", "spec": "90 km/h · 4B · 2M2T · GoA2 · 22组 · 2015造", "color": "#8DC21F", "motor": "西门子1TB2010-1GA02，190kW/台", "signalling": "西门子Trainguard MT CBTC", "mt": "2M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM087为苏州1号线使用的4节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0126–0147"}, {"model": "PM061", "maker": "中车南京浦镇车辆有限公司", "line": "2号线", "spec": "90 km/h · 5B · 3M2T · GoA2 · 23组 · 2013-2015造", "color": "#E50012", "motor": "斯柯达设计/江苏经纬ML-3836-K/4，190kW/台", "signalling": "西门子Trainguard MT CBTC", "mt": "3M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM061为苏州2号线使用的5节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0201–0223"}, {"model": "PM080", "maker": "中车南京浦镇车辆有限公司", "line": "2号线", "spec": "90 km/h · 5B · 3M2T · GoA2 · 17组 · 2014造", "color": "#E50012", "motor": "斯柯达设计/江苏经纬ML-3836-K/4，190kW/台", "signalling": "西门子Trainguard MT CBTC", "mt": "3M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM080为苏州2号线使用的5节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0224–0240"}, {"model": "PM208", "maker": "中车南京浦镇车辆有限公司/苏州中车轨道交通车辆有限公司", "line": "2号线", "spec": "90 km/h · 5B · 3M2T · GoA2 · 20组 · 2022造", "color": "#E50012", "motor": "江苏经纬WIND-TMM-1Y460-570SNJ10，190kW/台", "signalling": "西门子Trainguard MT CBTC", "mt": "3M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM208为苏州2号线使用的5节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "PM247", "maker": "中车南京浦镇车辆有限公司", "line": "3号线", "spec": "110 km/h · 6B · 4M2T · GoA4 · 50组 · 2023造", "color": "#EE7800", "motor": "江苏经纬WIND-TMM-1Y460-570SNJ16，200kW/台", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "PM247为苏州3号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度110km/h，日常运营最高速度100km/h。", "fleet": "0301–0351"}, {"model": "PM081", "maker": "中车南京浦镇车辆有限公司", "line": "4号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 40组 · 2015造", "color": "#036EB7", "motor": "斯柯达设计/江苏经纬5ML-3836-K/4，190kW/台", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM081为苏州4号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0401–0440"}, {"model": "PM254", "maker": "中车南京浦镇车辆有限公司/苏州中车轨道交通车辆有限公司", "line": "4号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 10组 · 2023造", "color": "#036EB7", "motor": "江苏经纬WIND-TMM-1T506-659YNJ03混合磁阻同步电机，190kW/台", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM254为苏州4号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0441–0450"}, {"model": "PM142", "maker": "中车南京浦镇车辆有限公司", "line": "5号线", "spec": "90 km/h · 6B · 4M2T · GoA4 · 50组 · 2019造", "color": "#E93DAD", "motor": "江苏经纬WIND-TMM-1Y474-614SNJ04，190kW/台", "signalling": "西门子Trainguard MT R3 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM142为苏州5号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0501–0550"}, {"model": "PM186", "maker": "中车南京浦镇车辆有限公司", "line": "6号线", "spec": "90 km/h · 6B · 4M2T · GoA4 · 40组 · 2022造", "color": "#41B6E7", "signalling": "北京交控LCF-300 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM186为苏州6号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0601–0640"}, {"model": "PM259", "maker": "中车南京浦镇车辆有限公司/苏州中车轨道交通车辆有限公司", "line": "7号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 50组 · 2024造", "color": "#A87BCA", "motor": "江苏经纬WIND-TMM-1Y474-614SNJ01，190kW/台", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM259为苏州7号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。"}, {"model": "PM211", "maker": "中车南京浦镇车辆有限公司", "line": "8号线", "spec": "90 km/h · 6B · 4M2T · GoA4 · 41组 · 2023造", "color": "#9E8D00", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "80 km/h", "desc": "PM211为苏州8号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度90km/h，日常运营最高速度80km/h。", "fleet": "0801–0841"}, {"model": "11A01", "maker": "中车株洲电力机车有限公司", "line": "上海11号线", "spec": "110 km/h · 6A · 4M2T · GoA2 · 66组 · 2008-2013造", "color": "#871C2B", "motor": "西门子1TB2010-1GA02，190kW/台", "signalling": "上海电气泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "11A01为苏州上海11号线使用的6节A型车，由中车株洲电力机车有限公司制造。车辆设计速度110km/h，日常运营最高速度100km/h。", "fleet": "1101–1166"}, {"model": "DKZ4x (11A02)", "maker": "中车长春轨道客车股份有限公司", "line": "上海11号线", "spec": "110 km/h · 6A · 4M2T · GoA2 · 6组 · 2015-2016造", "color": "#871C2B", "signalling": "上海电气泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "DKZ4x (11A02)为苏州上海11号线使用的6节A型车，由中车长春轨道客车股份有限公司制造。车辆设计速度110km/h，日常运营最高速度100km/h。", "fleet": "1167–1172"}, {"model": "11A03", "maker": "中车株洲电力机车有限公司", "line": "上海11号线", "spec": "110 km/h · 6A · 4M2T · GoA2 · 10组 · 2015-2016造", "color": "#871C2B", "signalling": "上海电气泰雷兹SelTrac MS CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "11A03为苏州上海11号线使用的6节A型车，由中车株洲电力机车有限公司制造。车辆设计速度110km/h，日常运营最高速度100km/h。", "fleet": "1173–1182"}, {"model": "PM187", "maker": "中车南京浦镇车辆有限公司", "line": "11号线", "spec": "110 km/h · 6B · 4M2T · GoA4 · 35组 · 2022-2023造", "color": "#F1C6A6", "signalling": "卡斯柯Urbalis 888 CBTC", "mt": "4M2T", "power": "DC1500V接触网供电", "opSpeed": "100 km/h", "desc": "PM187为苏州11号线使用的6节B型车，由中车南京浦镇车辆有限公司制造。车辆设计速度110km/h，日常运营最高速度100km/h。", "fleet": "1101–1135"}, {"model": "PM067", "maker": "中车南京浦镇车辆有限公司", "line": "高新1号线", "spec": "80 km/h · 5Tram · 2M2F1T · 18组 · 2014造", "color": "#E50012", "mt": "2M2F1T", "power": "DC750V接触网供电", "opSpeed": "70 km/h", "desc": "PM067为苏州高新1号线使用的5节低地板有轨电车，由中车南京浦镇车辆有限公司制造。车辆为100%低地板现代有轨电车，最高速度70km/h，日常运行受道路路口信号影响。"}, {"model": "PM100", "maker": "中车南京浦镇车辆有限公司", "line": "高新2号线", "spec": "80 km/h · 3Tram · 2M1F · 9组 · 2017造", "color": "#E50012", "mt": "2M1F", "power": "DC750V接触网供电", "opSpeed": "70 km/h", "desc": "PM100为苏州高新2号线使用的3节低地板有轨电车，由中车南京浦镇车辆有限公司制造。车辆为100%低地板现代有轨电车，最高速度70km/h，日常运行受道路路口信号影响。"}, {"model": "PM089", "maker": "中车南京浦镇车辆有限公司", "line": "高新2号线/高新1号线", "spec": "80 km/h · 5Tram · 2M2F1T · 18组 · 2017-2018造", "color": "#009FE8", "mt": "2M2F1T", "power": "DC750V接触网供电", "opSpeed": "70 km/h", "desc": "PM089为苏州高新2号线/高新1号线使用的5节低地板有轨电车，由中车南京浦镇车辆有限公司制造。车辆为100%低地板现代有轨电车，最高速度70km/h，日常运行受道路路口信号影响。"}]}, {"key": "hf", "name": "合肥", "name_en": "Hefei", "trains": [{"model": "PM078", "maker": "中车南京浦镇车辆有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 26组 · 2015造", "color": "#C4000B", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2015造的26组批次，由中车南京浦镇车辆制造的PM078型列车，用于合肥1号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "PM161", "maker": "合肥中车轨道交通车辆有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 15组 · 2020-2021造", "color": "#C4000B", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2020-2021造的15组批次，由合肥中车轨道交通车辆制造的PM161型列车，用于合肥1号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "PM183", "maker": "中车南京浦镇车辆有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 9组 · 2021-2022造", "color": "#C4000B", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2021-2022造的9组批次，由中车南京浦镇车辆制造的PM183型列车，用于合肥1号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "PM090", "maker": "中车南京浦镇车辆有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 28组 · 2016造", "color": "#036EB7", "signalling": "上海电气泰雷兹CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2016造的28组批次，由中车南京浦镇车辆制造的PM090型列车，用于合肥2号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "PM184", "maker": "合肥中车轨道交通车辆有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 20组 · 2021-2022造", "color": "#036EB7", "signalling": "上海电气泰雷兹CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2021-2022造的20组批次，由合肥中车轨道交通车辆制造的PM184型列车，用于合肥2号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "PM242", "maker": "合肥中车轨道交通车辆有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 12组 · 2023造", "color": "#036EB7", "signalling": "上海电气泰雷兹CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2023造的12组批次，由合肥中车轨道交通车辆制造的PM242型列车，用于合肥2号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "PM136", "maker": "合肥中车轨道交通车辆有限公司", "line": "3号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 45组 · 2018造", "color": "#006934", "signalling": "北京通号FZL300 CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2018造的45组批次，由合肥中车轨道交通车辆制造的PM136型列车，用于合肥3号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "PM243", "maker": "合肥中车轨道交通车辆有限公司", "line": "3号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 18组 · 2023造", "color": "#006934", "signalling": "北京通号FZL300 CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2023造的18组批次，由合肥中车轨道交通车辆制造的PM243型列车，用于合肥3号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "PM159", "maker": "中车南京浦镇车辆有限公司", "line": "4号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 46组 · 2020-2022造", "color": "#FF7F26", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2020-2022造的46组批次，由中车南京浦镇车辆制造的PM159型列车，用于合肥4号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "PM192", "maker": "合肥中车轨道交通车辆有限公司", "line": "4号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 1组 · 2020-2022造", "color": "#FF7F26", "motor": "永磁同步牵引电机（试验列车）", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2020-2022造的1组批次，由合肥中车轨道交通车辆制造的PM192型列车，用于合肥4号线，采用6B编组。服务于该线日常城市客运。", "fleet": "0438号车组"}, {"model": "PM241", "maker": "合肥中车轨道交通车辆有限公司", "line": "4号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 5组 · 2023造", "color": "#FF7F26", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2023造的5组批次，由合肥中车轨道交通车辆制造的PM241型列车，用于合肥4号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "PM160", "maker": "合肥中车轨道交通车辆有限公司", "line": "5号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 46组 · 2020-2022造", "color": "#B5E51D", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2020-2022造的46组批次，由合肥中车轨道交通车辆制造的PM160型列车，用于合肥5号线，采用6B编组。服务于该线日常城市客运。"}, {"model": "PMA8(S)", "maker": "合肥中车轨道交通车辆有限公司", "line": "6号线", "spec": "-- · 6B · -- · GoA4 · 42组 · 2024-2026造", "color": "#C99FCD", "signalling": "中车时代电气t Safer-UC3000 CBTC", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2024-2026造的42组批次，由合肥中车轨道交通车辆制造的PMA8(S)型列车，用于合肥6号线，采用6B编组。具备GoA4级全自动运行能力。"}, {"model": "PMA8(T)", "maker": "合肥中车轨道交通车辆有限公司", "line": "7号线", "spec": "-- · 6B · -- · GoA4 · 19组 · 2024-2025造", "color": "#F1CC40", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2024-2025造的19组批次，由合肥中车轨道交通车辆制造的PMA8(T)型列车，用于合肥7号线，采用6B编组。具备GoA4级全自动运行能力。"}, {"model": "PMA8(U)", "maker": "合肥中车轨道交通车辆有限公司", "line": "8号线", "spec": "-- · 6B · 4M2T · GoA4 · 19组 · 2024-2025造", "color": "#65AEE3", "signalling": "中国通号FZL-400 CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2024-2025造的19组批次，由合肥中车轨道交通车辆制造的PMA8(U)型列车，用于合肥8号线，采用6B编组。具备GoA4级全自动运行能力。"}, {"model": "PMAPB", "maker": "中车南京浦镇车辆有限公司", "line": "S1线", "spec": "135 km/h · 4B · 3M1T · GoA4 · 21组 · 2025-2027造", "color": "#B8A283", "mt": "3M1T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "120 km/h", "desc": "本条为2025-2027造的21组批次，由中车南京浦镇车辆制造的PMAPB型列车，用于合肥S1线，采用4B编组。具备GoA4级全自动运行能力。"}]}, {"key": "jn", "name": "济南", "name_en": "Jinan", "trains": [{"model": "SFM6x", "maker": "中车青岛四方机车车辆股份有限公司", "line": "1号线", "spec": "120 km/h · 4B · 3M1T · GoA2 · 2018-2019造", "color": "#C228A4", "signalling": "上海电气泰雷兹CBTC", "mt": "3M1T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2018-2019造批次，由中车青岛四方机车车辆制造的SFM6x型列车，用于济南1号线，采用4B编组。服务于该线日常城市客运。"}, {"model": "SFM75", "maker": "中车青岛四方机车车辆股份有限公司", "line": "2号线", "spec": "110 km/h · 6B · 4M2T · GoA4 · 2019-2020造", "color": "#FDBC40", "signalling": "交控科技CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2019-2020造批次，由中车青岛四方机车车辆制造的SFM75型列车，用于济南2号线，采用6B编组。具备GoA4级全自动运行能力。"}, {"model": "SFM68", "maker": "中车青岛四方机车车辆股份有限公司", "line": "3号线", "spec": "100 km/h · 6B · 4M2T · GoA2 · 38组 · 2018-2021造", "color": "#003DA6", "signalling": "卡斯柯CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2018-2021造的38组批次，由中车青岛四方机车车辆制造的SFM68型列车，用于济南3号线，采用6B编组。服务于该线日常城市客运。", "fleet": "首列R0301（共38列，完整范围未核实）"}, {"model": "SFM", "maker": "中车青岛四方机车车辆股份有限公司", "line": "4号线", "spec": "90 km/h · 6A · -- · GoA4 · 2024-2025造", "color": "#178F3B", "signalling": "交控科技CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2024-2025造批次，由中车青岛四方机车车辆制造的SFM型列车，用于济南4号线，采用6A编组。具备GoA4级全自动运行能力。"}, {"model": "SFM", "maker": "中车青岛四方机车车辆股份有限公司", "line": "6号线", "spec": "90 km/h · 6A · -- · GoA4 · 2024-2025造", "color": "#5EB8E9", "signalling": "卡斯柯CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "80 km/h", "desc": "本条为2024-2025造批次，由中车青岛四方机车车辆制造的SFM型列车，用于济南6号线，采用6A编组。具备GoA4级全自动运行能力。"}, {"model": "SFM", "maker": "中车青岛四方机车车辆股份有限公司", "line": "8号线", "spec": "110 km/h · 6A · -- · GoA4 · 2024-2025造", "color": "#583C8B", "signalling": "交控科技CBTC", "mt": "4M2T", "power": "DC1500V接触网（受电弓受电）", "opSpeed": "100 km/h", "desc": "本条为2024-2025造批次，由中车青岛四方机车车辆制造的SFM型列车，用于济南8号线，采用6A编组。具备GoA4级全自动运行能力。"}, {"model": "SFY08", "maker": "中车青岛四方机车车辆股份有限公司", "line": "济阳线", "spec": "80 km/h · 3编组铰接 · 3动架/1拖架 · GoA1 · 22组 · 2024-2025造", "color": "#7AC0BF", "mt": "3动架/1拖架", "power": "DC750V架空接触网（受电弓受电）", "opSpeed": "70 km/h", "desc": "本条为2024-2025造的22组批次，由中车青岛四方机车车辆制造的SFY08型列车，用于济南济阳线，采用编组。为低地板现代有轨电车，服务地面及高架区段。"}, {"model": "比亚迪云巴", "maker": "广安比亚迪实业有限公司", "line": "高新东区环线", "spec": "80 km/h · 2x · 2M · GoA4 · 2024-2025造", "color": "#009EE3", "signalling": "比亚迪全自动运行系统", "mt": "2M", "power": "车载刀片电池供电（车站自动充电）", "opSpeed": "80 km/h", "desc": "本条为2024-2025造批次，由广安比亚迪实业制造的比亚迪云巴型列车，用于济南高新东区环线，采用2x编组。具备GoA4级全自动运行能力。"}]}, {"key": "cs", "name": "长沙", "name_en": "Changsha", "trains": [{"model": "CSL1", "maker": "中车株洲电力机车有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2", "color": "#E50012", "motor": "永磁同步牵引电动机（190 kW）", "signalling": "CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "长沙1号线的6节编组B型列车，长沙1号线永磁同步牵引的单列试验/首装车辆。"}, {"model": "CSL1", "maker": "中车株洲电力机车有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2", "color": "#E50012", "motor": "永磁同步牵引电动机（190 kW）", "signalling": "CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "长沙1号线的6节编组B型列车，长沙1号线永磁同步牵引的单列试验/首装车辆。"}, {"model": "CSL1", "maker": "中车株洲电力机车有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 1组 · 2015造", "color": "#E50012", "motor": "永磁同步牵引电动机（190 kW）", "signalling": "CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "长沙1号线的6节编组B型列车，长沙1号线永磁同步牵引的单列试验/首装车辆。"}, {"model": "CSL2", "maker": "中车株洲电力机车有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 32组 · 2013-2017造", "color": "#009FE8", "motor": "永磁同步牵引电动机", "signalling": "中车时代电气 CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "长沙2号线的6节编组B型列车，长沙2号线西延二期车辆，改用永磁同步牵引。"}, {"model": "CSL2", "maker": "中车株洲电力机车有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 6组 · 2018-2020造", "color": "#009FE8", "motor": "永磁同步牵引电动机", "signalling": "中车时代电气 CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "长沙2号线的6节编组B型列车，长沙2号线西延二期车辆，改用永磁同步牵引。"}, {"model": "CSL2", "maker": "中车株洲电力机车有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 26组 · 2021-2024造", "color": "#009FE8", "motor": "永磁同步牵引电动机", "signalling": "中车时代电气 CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "长沙2号线的6节编组B型列车，长沙2号线西延二期车辆，改用永磁同步牵引。"}, {"model": "CSL3", "maker": "中车株洲电力机车有限公司", "line": "3号线", "spec": "90 km/h · 6B · 4M2T · 34组 · 2019-2020造", "color": "#8DC21F", "signalling": "CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "长沙3号线的6节编组B型列车，长沙3号线增购车辆，兼顾西环线贯通运营。"}, {"model": "CSL3", "maker": "中车株洲电力机车有限公司", "line": "3号线", "spec": "90 km/h · 6B · 4M2T · 16组 · 2022-2023造", "color": "#8DC21F", "signalling": "CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "长沙3号线的6节编组B型列车，长沙3号线增购车辆，兼顾西环线贯通运营。"}, {"model": "CSL4", "maker": "中车株洲电力机车有限公司", "line": "4号线", "spec": "90 km/h · 6B · 4M2T · 32组 · 2017-2018造", "color": "#A0308D", "signalling": "中车株洲所自主 CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "长沙4号线的6节编组B型列车，长沙4号线B型车，信号系统为中车株洲所自主CBTC的首个应用。"}, {"model": "CSL5", "maker": "中车株洲电力机车有限公司", "line": "5号线", "spec": "80 km/h · 6B · 4M2T · 24组 · 2018-2019造", "color": "#FFDA00", "signalling": "CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "长沙5号线的6节编组B型列车，长沙5号线B型车。"}, {"model": "CSL6", "maker": "中车株洲电力机车有限公司", "line": "6号线", "spec": "90 km/h · 6A · 4M2T · 51组 · 2021-2022造", "color": "#3543B6", "motor": "湘潭电机 YQ-190-7C 三相异步牵引电动机", "signalling": "CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "长沙6号线的6节编组A型列车，长沙6号线6节编组A型车，连接黄花机场。"}, {"model": "暂无型号", "maker": "中车株洲电力机车有限公司", "line": "磁浮机场快线(S2)", "spec": "110 km/h · 3x · 3M · GoA2 · 7组 · 2015-2016造", "color": "#FF507A", "mt": "3M", "opSpeed": "140 km/h", "desc": "长沙磁浮机场快线(S2)的3节编组列车，长沙磁浮快线新一代列车，最高运行140公里/小时。"}, {"model": "暂无型号", "maker": "中车株洲电力机车有限公司", "line": "磁浮机场快线(S2)", "spec": "160 km/h · 3x · 3M · GoA2 · 2组 · 2020造", "color": "#FF507A", "mt": "3M", "opSpeed": "140 km/h", "desc": "长沙磁浮机场快线(S2)的3节编组列车，长沙磁浮快线新一代列车，最高运行140公里/小时。"}]}, {"key": "fz", "name": "福州", "name_en": "Fuzhou", "trains": [{"model": "暂无型号", "maker": "泉州中车唐车轨道车辆有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 28组 · 2015-2017造", "color": "#E50012", "motor": "中车株洲电机 YQ-190-8系列三相异步牵引电动机（190 kW）", "signalling": "西门子 CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "福州1号线的6节编组B型列车，福州1号线B型车，车型名为福龙B2，由泉州中车唐车生产。"}, {"model": "暂无型号", "maker": "泉州中车唐车轨道车辆有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 31组 · 2018-2019造", "color": "#1EAA39", "signalling": "西门子 CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "福州2号线的6节编组B型列车，福州2号线B型车，由泉州中车唐车生产。"}, {"model": "暂无型号", "maker": "泉州中车唐车轨道车辆有限公司", "line": "4号线", "spec": "90 km/h · 6B · 4M2T · GoA4 · 32组 · 2022-2023造", "color": "#FB803E", "signalling": "西门子 Trainguard MT CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "福州4号线的6节编组B型列车，福州4号线环线列车，具备全自动运行条件。"}, {"model": "暂无型号", "maker": "泉州中车唐车轨道车辆有限公司", "line": "5号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 22组 · 2021-2022造", "color": "#8B3D67", "signalling": "西门子 Trainguard MT CBTC", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "福州5号线的6节编组B型列车，福州5号线B型车，由泉州中车唐车生产。"}, {"model": "暂无型号", "maker": "泉州中车唐车轨道车辆有限公司", "line": "6号线", "spec": "110 km/h · 4B · 3M1T · GoA2 · 22组 · 2021-2022造", "color": "#2B64D7", "signalling": "西门子 CBTC", "mt": "3M1T", "power": "DC 1500V 接触网受电", "opSpeed": "100 km/h", "desc": "福州6号线的4节编组B型列车，福州6号线4节编组B型车，服务于滨海新城方向。"}, {"model": "暂无型号", "maker": "泉州中车唐车轨道车辆有限公司", "line": "滨海快线", "spec": "140 km/h · 4A · 3M1T · GoA2 · 30组 · 2024-2025造", "color": "#00ADB9", "signalling": "CBTC", "mt": "3M1T", "power": "AC 25kV 接触网受电", "opSpeed": "140 km/h", "desc": "福州滨海快线的4节编组A型列车，滨海快线市域A型车，4节编组，连接福州站与长乐机场方向。", "fleet": "F1××式编号（共30列）"}]}, {"key": "km", "name": "昆明", "name_en": "Kunming", "trains": [{"model": "KML1", "maker": "中车株洲电力机车有限公司", "line": "1号线", "spec": "110 km/h · 6B · 4M2T · GoA2 · 40组 · 2011-2013造", "color": "#E50012", "motor": "中车株洲电机 YQ-190-6系列三相异步牵引电动机", "signalling": "卡斯柯 Urbalis 888 CBTC", "mt": "4M2T", "power": "DC 750V 第三轨下部受流", "opSpeed": "80 km/h", "desc": "昆明1号线的6节编组B型列车，昆明1号线增购车辆。"}, {"model": "KML1", "maker": "中车株洲电力机车有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 2023-2024造", "color": "#E50012", "motor": "中车株洲电机 YQ-190-6系列三相异步牵引电动机", "signalling": "卡斯柯 Urbalis 888 CBTC", "mt": "4M2T", "power": "DC 750V 第三轨下部受流", "opSpeed": "80 km/h", "desc": "昆明1号线的6节编组B型列车，昆明1号线增购车辆。"}, {"model": "KML2", "maker": "中车株洲电力机车有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 2023-2024造", "color": "#004298", "motor": "中车株洲电机 YQ-190-6系列三相异步牵引电动机", "signalling": "卡斯柯 Urbalis 888 CBTC", "mt": "4M2T", "power": "DC 750V 第三轨下部受流", "opSpeed": "80 km/h", "desc": "昆明2号线的6节编组B型列车，昆明2号线增购车辆，与1号线贯通运营。"}, {"model": "KML3", "maker": "中车株洲电力机车有限公司", "line": "3号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 2016-2017造", "color": "#C027B9", "signalling": "卡斯柯 Urbalis 888 CBTC", "mt": "4M2T", "power": "DC 750V 第三轨下部受流", "opSpeed": "80 km/h", "desc": "昆明3号线的6节编组B型列车，昆明3号线B型车，第三轨下部受流。"}, {"model": "KML4", "maker": "中车株洲电力机车有限公司", "line": "4号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 2019-2020造", "color": "#F29600", "signalling": "CBTC", "mt": "4M2T", "power": "DC 1500V 第三轨下部受流", "opSpeed": "80 km/h", "desc": "昆明4号线的6节编组B型列车，昆明4号线B型车，改用DC 1500V第三轨供电。"}, {"model": "KML5", "maker": "中车株洲电力机车有限公司", "line": "5号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 26组 · 2021-2022造", "color": "#57A450", "signalling": "CBTC", "mt": "4M2T", "power": "DC 1500V 第三轨下部受流", "opSpeed": "80 km/h", "desc": "昆明5号线的6节编组B型列车，昆明5号线B型车，带有牵引蓄电池，可在无外电时短距离自走行。"}, {"model": "KML6", "maker": "中车株洲电力机车有限公司", "line": "6号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 2016-2017造", "color": "#00A199", "signalling": "卡斯柯 Urbalis 888 CBTC", "mt": "4M2T", "power": "DC 750V 第三轨下部受流", "opSpeed": "80 km/h", "desc": "昆明6号线的6节编组B型列车，昆明6号线机场线B型车，第三轨下部受流。"}, {"model": "暂无型号", "maker": "中车株洲电力机车有限公司", "line": "长水机场旅客捷运系统", "spec": "80 km/h · 7x · 4M3F · GoA3 · 5组 · 2020-2021造", "color": "#645189", "motor": "中车株洲电机 YQ-130系列牵引电动机", "mt": "4M3F", "desc": "昆明长水机场旅客捷运系统的7节编组列车，长水机场旅客捷运列车，在航站楼与卫星厅之间接驳旅客。"}]}, {"key": "nc", "name": "南昌", "name_en": "Nanchang", "trains": [{"model": "DKZ65？", "maker": "北车长春轨道客车股份有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 27组 · 2014-2015造", "color": "#E50012", "motor": "鼠笼式三相异步牵引电动机（190 kW）", "signalling": "上海电气泰雷兹 SelTrac CBTC（延线为 TSTCBTC 2.0）", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "南昌1号线的6节编组B型列车，南昌1号线首批B型车。", "fleet": "0101–0127"}, {"model": "暂无型号", "maker": "中车长春轨道客车股份有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 12组 · 2020造", "color": "#E50012", "motor": "鼠笼式三相异步牵引电动机（190 kW）", "signalling": "上海电气泰雷兹 SelTrac CBTC（延线为 TSTCBTC 2.0）", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "南昌1号线的6节编组B型列车，南昌1号线增购车。", "fleet": "0128–0139"}, {"model": "CCD5092", "maker": "中车长春轨道客车股份有限公司/江西中车长客轨道车辆股份有限公司", "line": "1号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 26组 · 2024-2025造", "color": "#E50012", "motor": "鼠笼式三相异步牵引电动机（个别列车试验永磁同步）", "signalling": "上海电气泰雷兹 SelTrac CBTC（延线为 TSTCBTC 2.0）", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "南昌1号线的6节编组B型列车，南昌1号线延线车辆，个别列车装永磁同步电机试验。", "fleet": "0140–0165"}, {"model": "DKZ95？", "maker": "中车长春轨道客车股份有限公司/江西中车长客轨道车辆股份有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 22组 · 2016-2017造", "color": "#F7B52C", "motor": "三相交流鼠笼式异步牵引电动机", "signalling": "上海电气泰雷兹 SelTrac CBTC（东延为 TSTCBTC 2.0）", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "南昌2号线的6节编组B型列车，南昌2号线首批B型车。", "fleet": "0201–0222"}, {"model": "CCD5007？", "maker": "江西中车长客轨道车辆股份有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 12组 · 2017-2019造", "color": "#F7B52C", "motor": "三相交流鼠笼式异步牵引电动机", "signalling": "上海电气泰雷兹 SelTrac CBTC（东延为 TSTCBTC 2.0）", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "南昌2号线的6节编组B型列车，南昌2号线增购车。", "fleet": "0223–0234"}, {"model": "CCD5093", "maker": "中车长春轨道客车股份有限公司/江西中车长客轨道车辆股份有限公司", "line": "2号线", "spec": "90 km/h · 6B · 4M2T · GoA2 · 26组 · 2024-2025造", "color": "#F7B52C", "signalling": "上海电气泰雷兹 SelTrac CBTC（东延为 TSTCBTC 2.0）", "mt": "4M2T", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "南昌2号线的6节编组B型列车，南昌2号线东延车辆。", "fleet": "0235–0260"}, {"model": "CCD5016", "maker": "江西中车长客轨道车辆股份有限公司", "line": "3号线", "spec": "90 km/h · 6B · -- · GoA2 · 32组 · 2020造", "color": "#0080C7", "signalling": "国睿科技 GNTC-CBTC-I", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "南昌3号线的6节编组B型列车，南昌3号线B型车，信号系统为国产自主CBTC。", "fleet": "0301–0332"}, {"model": "CCD5045", "maker": "江西中车长客轨道车辆股份有限公司", "line": "4号线", "spec": "90 km/h · 6B · -- · GoA2 · 46组 · 2021造", "color": "#1AA86C", "signalling": "上海电气泰雷兹 SelTrac CBTC", "power": "DC 1500V 接触网受电", "opSpeed": "80 km/h", "desc": "南昌4号线的6节编组B型列车，南昌4号线B型车。", "fleet": "0401–0446"}]}]}
"""#

    static let flowJSON = #"""
{
 "meta": {
  "generated": "2026-11-29",
  "purpose": "Subway Tools 客流数据页 (passenger-flow data page) — 2025 full-year update (research package; flow.json remains the 2024 file until swapped)",
  "cities": 29,
  "units": {
   "dailyAvgWan": "万人次/日",
   "annualYi": "亿人次/年",
   "peakDayWan": "万人次（单日）",
   "lines.dailyAvgWan": "万人次/日",
   "busiestStations.dailyWan": "万人次/日（period 字段注明是全年日均还是单日值）"
  },
  "conventions": [
   "annualYi/dailyAvgWan 默认 2025 年（CAMET《城市轨道交通2025年度统计和分析报告》表4 全制式口径为主源，2026-03-31 发布，2026-11-29 打开全文核实；各城 sources 注明）。口径例外：无锡采用地铁（大运能）口径以与 2024 年采用值同口径（全制式值见 conflicts）；沈阳采用地铁口径（市交通运输局精确值=CAMET 地铁表）；青岛采用运营方年度报告值。苏州 2025 全制式与 2024 MOT 口径可能不完全同口径，见 conflicts。",
   "peakDayWan 为截至 2026-11-29 的历史单日最高纪录；2025 更新仅昆明（146.16万，2025-12-31）与洛阳（57.55万，2025-04-05）两城经核实刷新，其余保持。",
   "dailyAvgDerived=true 表示日均由已核实的年总量÷当年天数推算（2025 年 365 天），非来源明示。本版推算城：沈阳、无锡（地铁口径）。",
   "lines 仅收录来源明示的各线日均（杭州 1/5 号线为平均工作日客运量，period 已注明）；无 2025 分线发布的城市保留原有分线条目及其 period。busiestStations 仅收录来源公布的车站客流数值，period 注明口径（全年日均/单日客运量/单日最高乘降量）；CAMET 表4「车站最高日乘降量」仅补入原为空的城市，period 明示乘降口径，与客运量口径不可直接比较。",
   "无法核实的字段一律为 null / 空数组；来源冲突记录在 conflicts 字段（2024 年冲突原文保留，2025 年冲突以「【2025更新】」续记），未静默取舍。"
  ],
  "sourcePriority": "CAMET 年度统计和分析报告 > 运营方官方发布/年报 > 市交通主管部门 > 引用运营方的权威媒体。2025 年主源为 CAMET《城市轨道交通2025年度统计和分析报告》（2026-03-31）表4/表5，全文 PDF 已于 2026-11-29 打开核实；交通运输部 2025 年速报城市级表为图片未能直开，城别值仅经维基引注追溯时在 conflicts 中注明；Railway Gazette International 年度表作交叉核对。"
 },
 "cities": [
  {
   "annualYear": 2025,
   "annualYi": 35.756755,
   "busiestStations": [
    {
     "dailyWan": 20.76,
     "period": "2024年",
     "station": "北京南站"
    }
   ],
   "city": "北京",
   "conflicts": "中文维基信息框日均991.55万人次（2024年）与北京市轨道交通指挥中心989.61不一致（维基似按365天计），采用指挥中心值。单日峰值为历史纪录1375.38万人次（2019-07-12）；2024年内单日最高为1255.12万人次（2024-07-19）。 【2025更新】采用CAMET表4：客运量357567.55万人次（35.756755亿）、日均979.64万人次（来源明示）。交叉核对：京投公司发布2025年度服务质量评价（北京日报客户端经新浪财经）记客运量35.76亿、日均979.80万、工作日日均1114.54万，与CAMET差0.16万/日（取整级）；《北京市2025年国民经济和社会发展统计公报》记轨道交通全年客运总量35.7亿人次（取整，30条/909公里）；中文维基信息框记35.74亿人次（2025年），疑为交通运输部速报口径（约35.7357亿），与CAMET差0.02亿（0.06%）。21世纪经济报道（东方财富转载）记35.7亿/日均约979万，为媒体汇总。峰值不更新：中华网（引北京市轨道交通指挥中心数据，已打开）记2025-07-11达1250.34万为当年单日新高、尚未突破历史最高纪录1375.38万（2019-07-12）；中文维基（2026-11-12抓取）仍记1375.38万（2019-07-12）为最高纪录。分线/车站年日均：北京市轨道交通指挥中心《2025年客流概况》经多轮搜索未找到（2024年版含10号线149.55万等分线日均+车站日均），10号线维基仍为2024年值，故lines2025留空；王府井35.94万为CAMET表4单日最高乘降量（进+出站），非全年日均，与2024年北京南站20.76万（年日均）口径不同，编码时已在period注明。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 979.64,
   "key": "bj",
   "lines": [
    {
     "dailyAvgWan": 149.55,
     "line": "10号线",
     "period": "2024年"
    },
    {
     "dailyAvgWan": 91.77,
     "line": "4-大兴线",
     "period": "2024年"
    }
   ],
   "peakDayDate": "2019-07-12",
   "peakDayWan": 1375.38,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "北京日报（新浪财经转载），引北京市轨道交通指挥中心2024年客流概况",
     "supports": "annualYi, dailyAvgWan, lines, busiestStations",
     "url": "https://finance.sina.cn/2025-04-23/detail-ineuctzx4487094.d.html"
    },
    {
     "accessed": "2026-11-28",
     "name": "《北京市2024年国民经济和社会发展统计公报》（北京市人民政府网站）",
     "supports": "annualYi（交叉核对：36.2亿）",
     "url": "https://www.beijing.gov.cn/renwen/bjgk/csjs/202503/t20250325_4044025.html"
    },
    {
     "accessed": "2026-11-28",
     "name": "维基百科：北京地铁",
     "supports": "peakDayWan",
     "url": "https://zh.wikipedia.org/wiki/%E5%8C%97%E4%BA%AC%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》表4（2025年各城市全制式城轨交通客运情况统计汇总表）",
     "supports": "北京客运量357567.55万人次、日均979.64万人次；车站最高日乘降量王府井35.94万（2025/05/02）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "北京市人民政府《北京市2025年国民经济和社会发展统计公报》",
     "supports": "轨道交通全年客运总量35.7亿人次（取整），30条线路/909公里",
     "url": "https://www.beijing.gov.cn/cs/gncs/zcwj/202603/t20260327_4568228.html"
    },
    {
     "accessed": "2026-11-29",
     "name": "新浪财经/北京日报客户端（京投公司发布2025年度服务质量评价）",
     "supports": "2025年客运量35.76亿人次、日均979.80万人次、工作日日均1114.54万人次",
     "url": "https://finance.sina.cn/2026-04-26/detail-inhvvkkk8588910.d.html"
    },
    {
     "accessed": "2026-11-29",
     "name": "中华网《北京轨道交通客运量创新高 暑期出行高峰再现》（2025-07-15，引北京市轨道交通指挥中心数据）",
     "supports": "2025-07-11客运量1250.34万人次为当年新高，未突破历史纪录1375.38万（2019-07-12）；peak unchanged依据",
     "url": "https://news.china.com/socialgd/10000169/20250715/48609874.html"
    },
    {
     "accessed": "2026-11-29",
     "name": "中文维基百科 北京地铁（交叉核对）",
     "supports": "年客流量35.74亿人次（2025年，冲突记录）；日均仍为991.55万（2024年）；最高纪录1375.38万（2019-07-12）未变",
     "url": "https://zh.wikipedia.org/wiki/%E5%8C%97%E4%BA%AC%E5%9C%B0%E9%93%81"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 6.975,
   "busiestStations": [],
   "city": "沈阳",
   "conflicts": "2024年：沈阳市国资委转载运营方2024年度总结检索摘要称「全年总客运量突破6亿人次，日均客运量178万人次，单日最大客运量255万人次」（原文页429未能打开，仅摘要，且255万未注日期）；RGI年总量658.1百万人次（6.581亿，采用值）推导日均179.81万（65810万÷366，dailyAvgDerived=true），与摘要178万差约1%，可能为统计范围差异（RGI另列有轨电车表）。2025年：维基信息框记日均191.8万人次、年客流7.0亿人次，正文同引运营方2025-12-31发布称「全年客运量7.0亿乘次，日均客流量210万乘次」——同一条目内日均自相矛盾（191.8×365≈7.0亿，210万疑为阶段日均），故不采用2025日均，仅采用与RGI 2025年700.1百万人次互证的7.0亿量级与单日峰值288.93万乘次（2025-12-31，运营方发布）。无来源明示的分线日均与车站日均，lines/busiestStations留空。 【2025更新】沈阳市交通运输局（官方，已打开）：2025年沈阳地铁全线网累计客运量69747.85万人次（6.9748亿），与CAMET表5大运能（地铁）口径69747.85万完全一致；日均按/365推算191.09万（derived=true）。CAMET表4全制式口径70010.58万/日均191.81万，差额262.73万为沈阳有轨电车（CAMET表7低运能262.73万）；维基/RGI的7.0亿与191.8万即全制式取整口径。210万为阶段日均（中新网辽宁/商业报道称日均达210万、年接近7亿；210×365=7.67亿≠7.0亿），不是全年日均，不采用。191.8 vs 210冲突由此解决：全年日均约191万（地铁口径推算191.09/全制式191.81），210万为时点日均。峰值288.93万（2025-12-31）已是现值，无更新记录。",
   "dailyAvgDerived": true,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 191.09,
   "key": "sy",
   "lines": [],
   "peakDayDate": "2025-12-31",
   "peakDayWan": 288.93,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "Railway Gazette International — Shenyang Metro (Traffic表：2024年658.1百万人次、2025年700.1百万人次；日均由此推导)",
     "supports": "annualYi, dailyAvgWan（推导）",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china-organisations/shenyang-metro-co-ltd-sym/"
    },
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科「沈阳地铁」（最高288.93万乘次，2025-12-31，引沈阳地铁2025-12-31发布；2025年全年7.0亿乘次）",
     "supports": "peakDayWan",
     "url": "https://zh.wikipedia.org/wiki/%E6%B2%88%E9%98%B3%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-29",
     "name": "沈阳市交通运输局（2026-07-14发布）",
     "supports": "2025年沈阳地铁全线网累计客运量69747.85万人次",
     "url": "https://jtj.shenyang.gov.cn/zwgk/fdzdgknr/jyta/rdjy/202607/t20260723_5061617.html"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》表4/表5/表7",
     "supports": "表5地铁口径69747.85万人次；表4全制式70010.58万人次、日均191.81万；表7有轨电车262.73万人次（差额来源）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "Railway Gazette International — Shenyang Metro Traffic表",
     "supports": "2025年客运量700.1m（全制式取整，与CAMET表4一致）",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china-organisations/shenyang-metro-co-ltd-sym/"
    },
    {
     "accessed": "2026-11-29",
     "name": "中文维基百科 沈阳地铁（交叉核对）",
     "supports": "信息框191.8万/年7.0亿（2025）、最高288.93万（2025-12-31）；正文210万为时点口径",
     "url": "https://zh.wikipedia.org/wiki/%E6%B2%88%E9%98%B3%E5%9C%B0%E9%93%81"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 37.15927,
   "busiestStations": [
    {
     "dailyWan": 67.99,
     "period": "2025年车站最高日乘降量（2025-05-02，CAMET表4，乘降量口径，非全年日均）",
     "station": "人民广场"
    }
   ],
   "city": "上海",
   "conflicts": "2024年全年客运量无权威来源明示值，未填：Fandom载37.49亿（无出处聚合）、Anystat/维基列表37.738亿、信息图37.74亿、中文维基日均1033.87万×366≈37.84亿、市交委日均1027万×366≈37.59亿，各源互不一致。日均：市交委年报1027万人次 vs 中文维基1033.87万人次，采用市交委值。各线与车站仅有排名（2号线、1号线、9号线日均前三；虹桥火车站、人民广场、上海火车站、南京东路、静安寺前五），无公开日均数值。 【2025更新】2025年总量已找到（flow.json现annualYi=null可填）：采用CAMET表4客运量371592.70万人次（37.15927亿）、日均1018.06万人次（来源明示；37.15927亿/365=1018.08万自洽）。《2025年上海市国民经济和社会发展统计公报》（轨道数据来自市交委）记轨道交通客运量37.16亿人次（22条含金山铁路+市域机场线/962公里/532站），与CAMET互证。冲突：上海市交通委《2025年上海市轨道交通客流情况分析报告》记全网37.1亿、日均1015万（906公里口径，取整），与37.16亿差约3万/日，属里程口径+取整差；中文维基记年37.0亿人次（2025年，交通运输部速报口径约37.004亿）；21世纪经济报道记37亿/日均1014万（媒体汇总）。峰值不更新：交委分析报告明示2025年全年最高日为2025-12-31的1293万，历史纪录仍为2024-03-08的1339万；中文维基仍记最高纪录1339.7万（2024-03-08）。分线日均仅机场联络线4.3万为明示数值（峰值7.2万，2025-12-31）；2/1/9号线仅排名前三，无数值。人民广场67.99万为CAMET单日最高乘降量，非全年日均，period已注明。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 1018.06,
   "key": "sh",
   "lines": [
    {
     "dailyAvgWan": 4.3,
     "line": "机场联络线（市域机场线）",
     "period": "2025全年日均（上海市交通委《2025年上海市轨道交通客流情况分析报告》）"
    }
   ],
   "peakDayDate": "2024-03-08",
   "peakDayWan": 1339.7,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "上海市交通委员会：《2024年上海交通运行年报》城市客运篇",
     "supports": "dailyAvgWan, peakDayWan",
     "url": "https://jtw.sh.gov.cn/xwfb2/20250910/9e1b77cc0d9544fb9fd383ca696aa995.html"
    },
    {
     "accessed": "2026-11-28",
     "name": "维基百科：上海地铁（引上海地铁2024-03-09发布）",
     "supports": "peakDayWan（1339.7精确值）",
     "url": "https://zh.wikipedia.org/wiki/%E4%B8%8A%E6%B5%B7%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》表4",
     "supports": "上海客运量371592.70万人次、日均1018.06万人次；车站最高日乘降量人民广场67.99万（2025/05/02）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "上海市交通委员会《2025年上海市轨道交通客流情况分析报告》",
     "supports": "2025全网37.1亿、日均1015万（冲突记录）；2025最高日2025-12-31达1293万、历史纪录仍为2024-03-08的1339万；机场联络线2025日均4.3万（峰值7.2万，12-31）；2/1/9号线日均排名前三",
     "url": "https://jtw.sh.gov.cn/xwfb2/20260313/ba36df53847348a593e9bf3293354ee8.html"
    },
    {
     "accessed": "2026-11-29",
     "name": "上海市统计局《2025年上海市国民经济和社会发展统计公报》（轨道数据来自市交委）",
     "supports": "轨道交通客运量37.16亿人次，22条（含金山铁路+市域机场线）/962公里/532站",
     "url": "https://tjj.sh.gov.cn/tjgb/20260330/e0772941e8e041eaaad2df850b44ef98.html"
    },
    {
     "accessed": "2026-11-29",
     "name": "中文维基百科 上海地铁（交叉核对）",
     "supports": "年客流量37.0亿人次（2025年，冲突记录）；日均1033.87万（2024年平均）；最高纪录1339.7万（2024-03-08）未变",
     "url": "https://zh.wikipedia.org/wiki/%E4%B8%8A%E6%B5%B7%E5%9C%B0%E9%93%81"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 4.162915,
   "busiestStations": [
    {
     "dailyWan": 26.33,
     "period": "2025年车站最高日乘降量（2025-12-31，CAMET表4，乘降量口径，非全年日均）",
     "station": "博物馆"
    }
   ],
   "city": "哈尔滨",
   "conflicts": "2024年全年客运量未找到可核实来源，故日均/年客运量采用2025年数据（114万/日、4.16亿，中文维基百科信息框，与黑龙江日报/生活报所载2025年客流强度1.246万人次/公里·日×91.57km≈114万/日相互印证）。中文维基百科《世界城市轨道交通年乘客量列表》（引央视新闻客户端/四川在线2026-01-20）记哈尔滨2025年进站量268.751百万人次，与客运量口径不同（进站量不含换乘），不可直接比较。《哈尔滨日报》2025年12月报道称当月总量3561.76万、日均110.45万，两者÷31不自洽（3561.76÷31≈114.9万），该月日均未采用。 【2025更新】现行flow.json的2025年4.16亿/日均114万已获更强官方来源确认：CAMET《城市轨道交通2025年度统计和分析报告》表4记客运量41629.15万人次（=4.162915亿）、日均114.05万人次（来源明示，与41629.15÷365自洽）、客运强度1.25万人次/公里·日（生活报2026-01-26引交通运输部为1.246，舍入差）、进站量26875.76万人次（与此前世界年乘客量列表268.751百万进站口径一致）。峰值：未找到高于173万（2024-12-31）的已核实新纪录——新华社2026-01-02称2025-12-31全市地铁客运量“超172万人次”（未给精确值、未称纪录），中文维基（2026-11中旬抓取）仍记最高173.00万（2024-12-31），故peak不更新。分线日均：无2025年官方分线日均（CAMET仅有未注明线路名的线路最高日客运量63.89万）。车站26.33万为单日最高乘降量，非日均。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 114.05,
   "key": "hb",
   "lines": [],
   "peakDayDate": "2024-12-31",
   "peakDayWan": 173,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科《哈尔滨地铁》",
     "supports": "dailyAvgWan, annualYi, peakDayWan, peakDayDate",
     "url": "https://zh.wikipedia.org/wiki/%E5%93%88%E5%B0%94%E6%BB%A8%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-28",
     "name": "中国经营报（新浪财经转载）《情绪旅游风靡 文旅融合更需创新》2025-01-13",
     "supports": "peakDayWan, peakDayDate",
     "url": "https://finance.sina.cn/2025-01-13/detail-ineevkut2611614.d.html?vt=4&cid=76675&node_id=76675"
    },
    {
     "accessed": "2026-11-28",
     "name": "哈尔滨日报（新浪财经转载）2026-01-23（2025年12月客流及车站月总量）",
     "supports": "busiestStations context (monthly totals only, excluded from JSON)",
     "url": "https://finance.sina.cn/2026-01-23/detail-inhifztz6575039.d.html?vt=4"
    },
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科《世界城市轨道交通年乘客量列表》",
     "supports": "conflicts (2025 boardings 268.751M, different scope from passenger trips)",
     "url": "https://zh.wikipedia.org/wiki/%E4%B8%96%E7%95%8C%E5%9F%8E%E5%B8%82%E8%BB%8C%E9%81%93%E4%BA%A4%E9%80%9A%E5%B9%B4%E4%B9%98%E5%AE%A2%E9%87%8F%E5%88%97%E8%A1%A8"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》（协会信息2026年第3期，总第78期，2026-03-31）表4/表5",
     "supports": "annualYi2025, dailyAvgWan2025, busiestStations2025（博物馆26.33万，2025-12-31）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "新华社《中外游客相聚“尔滨”体验冰雪跨年》（西部网转载，2026-01-02）",
     "supports": "conflicts（2025-12-31客运量超172万，未破173万纪录的旁证）",
     "url": "https://news.cnwest.com/szyw/a/2026/01/02/23269478.html"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 2.713,
   "busiestStations": [],
   "city": "大连",
   "conflicts": "年总量口径差异：RGI记2024年276.6百万人次（2.766亿，采用值）、2025年271.3百万人次（2.713亿）；中文维基记2025年2.61亿人次、日均71.57万人次（两者自洽：26100万÷365≈71.5万），与RGI 2025年值差约4%，疑为统计范围差异（是否含市郊线/有轨电车等），未擅自合并。2024日均无来源明示值，由RGI 2024年总量推导75.57万（27660万÷366，dailyAvgDerived=true）。单日峰值125.82万人次（2023-04-30）经维基、中国城市轨道交通系统表检索摘要、本地宝摘要多源一致。无来源明示的分线日均与车站日均，lines/busiestStations留空。 【2025更新】CAMET表4（官方协会报告，已打开）：大连客运量27131.72万人次（2.713亿）、日均74.33万人次（表5地铁20282.44万+表6中运能5843.28万+表7有轨电车1006.00万=27131.72万）；RGI 271.3m一致。维基信息框2.61亿/日均71.57万（标2025）与CAMET差约4%，且其引文为交通运输部2025-01-15速报（2024年数据），标注与来源不符，判定为陈旧/误标，不采用。未找到大连运营方2025年全年总结原文页（大连市2025统计公报摘要交通部分未含地铁客运量），以CAMET为准。峰值125.82万（2023-04-30）无更新证据，不更新。无2025分线/分站年均数据。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 74.33,
   "key": "dl",
   "lines": [],
   "peakDayDate": "2023-04-30",
   "peakDayWan": 125.82,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "Railway Gazette International — Dalian Rapid Transit (Traffic表：2024年276.6百万人次；日均由此推导)",
     "supports": "annualYi, dailyAvgWan（推导）",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china/dalian-rapid-transit-drt/"
    },
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科「大连地铁」（最高纪录125.82万人次，2023年4月30日；2025年日均71.57万人次、年乘客量2.61亿人次）",
     "supports": "peakDayWan",
     "url": "https://zh.wikipedia.org/wiki/%E5%A4%A7%E8%BF%9E%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》表4/表5/表6/表7",
     "supports": "大连客运量27131.72万人次、日均74.33万人次；分系统构成20282.44+5843.28+1006.00万人次",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "Railway Gazette International — Dalian Rapid Transit Traffic表",
     "supports": "2025年客运量271.3m，与CAMET一致",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china/dalian-rapid-transit-drt/"
    },
    {
     "accessed": "2026-11-29",
     "name": "中文维基百科 大连地铁（交叉核对）",
     "supports": "信息框2.61亿/日均71.57万（标2025）引文为2025-01-15速报（2024数据），与CAMET冲突，作冲突记录",
     "url": "https://zh.wikipedia.org/wiki/%E5%A4%A7%E8%BF%9E%E5%9C%B0%E9%93%81"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 0.501262,
   "busiestStations": [],
   "city": "金华",
   "conflicts": "2024年日均13.21万为推算值（年客运量4834万÷366天），运营方未直接公布2024年日均。粤语维基百科仍记单日最高23.12万（2023年五一，《金华日报》2024-04-12），已被2025-05-01的28.02万刷新。Railway Gazette年客运量序列（2023年36.98M、2024年48.34M、2025年50.13M）与《金华日报》2023年3697.51万、金华轨道交通控股集团2025年“超5000万”表述相互印证。 【2025更新】2025年客运量5012.62万人次（=0.501262亿）、日均13.73万人次（CAMET明示，与÷365自洽）；RGI年表2025年50.13百万人次（舍入一致），金华市轨道交通控股集团2026-01-29新闻发布会“2025年全年客流超5000万人次”三源一致。峰值：CAMET表4记2025年线路最高日客运量28.02万（金义东线为单一线路，即全网最高日），与现行峰值28.02万（2025-05-01）一致；另有未核实线索——《金华晚报》电子版2026-05-07检索摘要称2026-05-01全线总客运量28.79万人次，若属实将刷新纪录，但该PDF本次打开返回429且未找到其他载有此数的可打开页面，按“须打开原文”规则不采用，待后续打开核实后更新。分线日均：无（单一线路，无分段日均发布）。车站：CAMET表4金华车站最高日乘降量为空（/），无合格车站日均，留空。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 13.73,
   "key": "jh",
   "lines": [],
   "peakDayDate": "2025-05-01",
   "peakDayWan": 28.02,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "Railway Gazette International（金华轨道交通机构数据页）",
     "supports": "annualYi",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china/jinhua-rail-transit/"
    },
    {
     "accessed": "2026-11-28",
     "name": "浙江在线/潮新闻 2025-05-07（引金华市轨道交通集团）",
     "supports": "peakDayWan, peakDayDate",
     "url": "https://jinhua.zjol.com.cn/yw18694/202505/t20250507_30980289.shtml"
    },
    {
     "accessed": "2026-11-28",
     "name": "中国发展网 2026-01-29（金华轨道交通控股集团：2025年全年客流超5000万）",
     "supports": "annualYi corroboration (2025)",
     "url": "https://jjdf.chinadevelopment.com.cn/fzjj/2026/01/1981028.shtml"
    },
    {
     "accessed": "2026-11-28",
     "name": "金华日报电子版 2024-04-12（2023年总客流3697.51万、日均10.13万、单日最高23.12万）",
     "supports": "annualYi corroboration (2023), conflicts (superseded peak)",
     "url": "https://epaper.jhnews.com.cn/jhrb/jhrbpaper/pc/att/202404/12/e1acfdaf-dcb1-4fff-b70d-120ca0494460.pdf"
    },
    {
     "accessed": "2026-11-28",
     "name": "浙江在线（金华日报）2024-03-08（2024年春运40天客流）",
     "supports": "busiestStations context (ranking and period totals only, excluded from JSON)",
     "url": "https://zjnews.zjol.com.cn/zjnews/202403/t20240308_26698589.shtml"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》（2026-03-31）表4/表6",
     "supports": "annualYi2025, dailyAvgWan2025, conflicts（2025年最高日28.02万）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "Railway Gazette International — Jinhua Rail Transit（Traffic表：2025年50.13百万人次）",
     "supports": "annualYi2025（交叉核对）",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china/jinhua-rail-transit/"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国发展网2026-01-29（金华市轨道交通控股集团发布会：2025年全年客流超5000万人次）",
     "supports": "annualYi2025（交叉核对）",
     "url": "https://jjdf.chinadevelopment.com.cn/fzjj/2026/01/1981028.shtml"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 0.74085,
   "busiestStations": [
    {
     "dailyWan": 10.71,
     "period": "2025年车站最高日乘降量（2025-08-16，CAMET表4，乘降量口径，非全年日均）",
     "station": "文化宫"
    }
   ],
   "city": "常州",
   "conflicts": "中文维基百科称单日最高41.3万乘次（2025-08-16，引常州地铁2025-08-17发布），本次未找到第二来源核实，暂不采用；峰值取双源核实的40.03万（2024-12-31，为含延运至次日01:55的运营日口径）。此前纪录为36.22万（2024-08-17）。2024年日均19.76万＝年总量7210.9万÷365天（÷366天为19.70万）。分线日均为2021年2号线开通首月运营数据，非2024年年均，使用时须注意时段。 【2025更新】2025年客运量7408.50万人次（=0.74085亿）、日均20.30万人次（CAMET明示，与÷365自洽）。峰值41.3万（2025-08-16）仍只有中文维基单源（引常州地铁2025-08-17发布，英文维基为同源转载），本次多轮检索未找到第二来源核实全网41.3万，故不采用、peak不更新；CAMET表4仅旁证该日为高峰日：文化宫站最高日乘降量10.71万发生于2025-08-16、2025年线路最高日客运量32.89万（未注明线路名），与41.3万量级不矛盾但不能替代全网值核实。分线日均：无2025年官方分线日均，flow.json中2021年开通首月数据（1号线13.0/2号线5.1）无2025年替代来源，lines2025留空。车站10.71万为单日最高乘降量，非日均。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 20.3,
   "key": "cz",
   "lines": [
    {
     "dailyAvgWan": 13,
     "line": "1号线",
     "period": "2021年6月28日—7月27日"
    },
    {
     "dailyAvgWan": 5.1,
     "line": "2号线",
     "period": "2021年6月28日—7月27日"
    }
   ],
   "peakDayDate": "2024-12-31",
   "peakDayWan": 40.03,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科《常州地铁》（引交通运输部）",
     "supports": "dailyAvgWan, annualYi",
     "url": "https://zh.wikipedia.org/wiki/%E5%B8%B8%E5%B7%9E%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-28",
     "name": "江苏省国资委 2025-02-17（全年双线客流突破7200万）",
     "supports": "annualYi corroboration",
     "url": "https://jsgzw.jiangsu.gov.cn/art/2025/2/17/art_11708_11491893.html"
    },
    {
     "accessed": "2026-11-28",
     "name": "新华日报·交汇点（新浪财经转载）2025-01-01",
     "supports": "peakDayWan, peakDayDate",
     "url": "https://finance.sina.cn/2025-01-01/detail-inecmwyx1603048.d.html?cre=tianyi&mod=wlocal&loc=15&r=0&rfunc=92&tj=cxvertical_wlocal&tr=1047&pos=341"
    },
    {
     "accessed": "2026-11-28",
     "name": "常州市人民政府（英文）2021年（2号线开通首月客流）",
     "supports": "lines",
     "url": "https://www.changzhou.gov.cn/ns_news/549162789008428"
    },
    {
     "accessed": "2026-11-28",
     "name": "江苏省交通运输厅（新华日报）2024-09-23",
     "supports": "conflicts (earlier record 36.22万， 2024-08-17)",
     "url": "https://jtyst.jiangsu.gov.cn/art/2024/9/23/art_41651_11367605.html"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》（2026-03-31）表4/表5",
     "supports": "annualYi2025, dailyAvgWan2025, busiestStations2025（文化宫10.71万，2025-08-16）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 15.163831,
   "busiestStations": [
    {
     "dailyWan": 35.37,
     "period": "2025年车站最高日乘降量（2025-10-03，CAMET表4，乘降量口径，非全年日均）",
     "station": "小什字"
    }
   ],
   "city": "重庆",
   "conflicts": "全年14.45亿乘次（交通运输部口径，含市郊铁路江跳线/璧铜线）与日均394.85万人次×366一致；另一口径14.17亿（信息图/Railway Gazette/历年交通发展年报告，疑不含市郊铁路）与之相差约0.28亿。单日峰值615.0万人次（2025-12-31）为历史纪录；2024年内最高614.8万人次（2024-12-31）。各线仅有单日数据（2号线+3号线单轨合计2024年日均约103万人次为两线合计，非单线值，未纳入）；车站无日均公开值。 【2025更新】口径辨析：采用CAMET表4客运量151638.31万人次（15.163831亿）、日均415.45万人次（来源明示）；重庆市人民政府网（引重庆交通开投集团，2026-04-19）记2025日均415.5万、全年突破15.16亿，与CAMET一致。冲突：《2025年重庆市国民经济和社会发展统计公报》记轨道营运里程501公里、日均410.59万——501公里与CAMET 580.76公里差约80公里，约等于江跳线28.2+璧铜线37.5+云巴15.4，判定公报不含市郊线+云巴（410.59万×365≈14.99亿）；flow.json 2024现值14.45亿为交通运输部含市郊口径，故2025须用全网口径15.16亿/415.45万，公报410.59万作冲突记录。峰值不更新：中文维基信息框记最高615万（2025-12-31）即现行峰值（正文614.8万/2024-12-31为旧值未同步）。分线：重庆市政府网文中4号线日均13.48万为2026年西延开通后阶段值，不作2025分线日均，lines2025留空。小什字35.37万为CAMET单日最高乘降量，非全年日均，period已注明。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 415.45,
   "key": "cq",
   "lines": [],
   "peakDayDate": "2025-12-31",
   "peakDayWan": 615.0,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "重庆市发展和改革委员会：听证会公告（2025-05-13）",
     "supports": "dailyAvgWan",
     "url": "https://fzggw.cq.gov.cn/zwxx/tzgg/202505/t20250513_14607383_wap.html"
    },
    {
     "accessed": "2026-11-28",
     "name": "维基百科：重庆轨道交通（引交通运输部2025-01-15）",
     "supports": "annualYi, peakDayWan（2024年内最高）",
     "url": "https://zh.wikipedia.org/wiki/%E9%87%8D%E5%BA%86%E8%BD%A8%E9%81%93%E4%BA%A4%E9%80%9A"
    },
    {
     "accessed": "2026-11-28",
     "name": "重庆市人民政府网（引重庆交通开投集团）",
     "supports": "peakDayWan（2024年内最高）",
     "url": "https://cq.gov.cn/ywdt/jrcq/202501/t20250120_14181130.html"
    },
    {
     "accessed": "2026-11-28",
     "name": "上游新闻（中华网转载）",
     "supports": "peakDayWan",
     "url": "https://news.china.com/socialgd/10000169/20260101/49127590.html"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》表4",
     "supports": "重庆客运量151638.31万人次、日均415.45万人次；车站最高日乘降量小什字35.37万（2025/10/03）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "重庆市人民政府网（引重庆交通开投集团，2026-04-19）",
     "supports": "2025年日均415.5万人次、全年客运量突破15.16亿人次；4号线日均13.48万为2026年西延开通后阶段值（不作2025分线日均）",
     "url": "https://www.cq.gov.cn/ywdt/jrcq/202604/t20260419_15620861.html"
    },
    {
     "accessed": "2026-11-29",
     "name": "重庆市统计局《2025年重庆市国民经济和社会发展统计公报》",
     "supports": "轨道营运里程501公里、日均410.59万人次（不含市郊线+云巴口径，冲突记录）",
     "url": "https://www.cq.gov.cn/zwgk/zfxxgkml/sjfb_120853/tjgb/202603/t20260326_15568523.html"
    },
    {
     "accessed": "2026-11-29",
     "name": "中文维基百科 重庆轨道交通（交叉核对）",
     "supports": "信息框平均395.93万（2024年）、最高615万（2025-12-31）未变、年14.45亿（2024年）；正文614.8万（2024-12-31）为旧值",
     "url": "https://zh.wikipedia.org/wiki/%E9%87%8D%E5%BA%86%E8%BD%A8%E9%81%93%E4%BA%A4%E9%80%9A"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 2.813,
   "busiestStations": [],
   "city": "长春",
   "conflicts": "2024年：RGI年总量271.1百万人次（2.711亿，采用值）推导日均74.07万（27110万÷366，dailyAvgDerived=true）；旧版维基检索摘要记日均74.01万乘次、年客流2.71亿乘次（2024年，引交通运输部速报），两者仅差0.06万，互为印证。单日峰值：采用已打开核实的新浪/中国吉林网报道107.21万人次（2025-09-20，长春轨道交通集团数据，前纪录为2024-12-31的103.55万）；现行维基信息框记更高值115.68万乘次（2026-09-28，5号线开通首日），高楼迷论坛摘要另称2026-09-24全网「突破120万人次」（分线合计约120.77万）——论坛值与维基115.68万互相矛盾且均无运营方/主流媒体原文打开核实，不采用，待核实后更新。分线仅有单日分线值（如2025-09-20各线客运量），非日均，lines留空；无车站日均数据，busiestStations留空。 【2025更新】CAMET表4（官方协会报告，已打开）：长春客运量28130.71万人次（2.813亿）、日均77.07万人次（表5地铁19407.23万+表6中运能8723.48万=28130.71万）；RGI 281.3m、维基2.81亿一致。未找到运营方/统计公报的2025全年客运量原文页（长春市2025统计公报摘要未含地铁客运量），以CAMET为准。峰值不更新：2026-09-28的115.68万经《长春晚报》（已打开）核实确有其事（5号线开通首日，晚报未称纪录），但运营方微博（仅搜索摘要）称其为历史次高；更高值2026-09-24约120.77万（分线相加）与2026-08-28的108.05万仅见于高楼迷论坛，无已打开的运营方/媒体原文。维基信息框将115.68万标为最高与次高说法矛盾。按规则不采用任何峰值更新，保留107.21万（2025-09-20）并在此标注待核：真实纪录疑为2026-09-24的约120万，需运营方原文确认。维基信息框日均96.33万标注为2026年近期日均，非2025年，不采用。无2025分线/分站年均数据（仅有2026-09-28单日分线值）。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 77.07,
   "key": "cc",
   "lines": [],
   "peakDayDate": "2025-09-20",
   "peakDayWan": 107.21,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "Railway Gazette International — Changchun Rail Transit (Traffic表：2024年271.1百万人次；日均由此推导)",
     "supports": "annualYi, dailyAvgWan（推导）",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china-organisations/changchun-rail-transit-corp-crt/"
    },
    {
     "accessed": "2026-11-28",
     "name": "新浪财经/中国吉林网（2025-09-20客运量107.21万人次刷新纪录，数据来源长春轨道交通集团）",
     "supports": "peakDayWan",
     "url": "https://finance.sina.cn/2025-09-21/detail-infrhiah2406672.d.html"
    },
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科「长春轨道交通」（2025年2.81亿乘次；信息框115.68万乘次2026-09-28仅列入conflicts未采用）",
     "supports": "annualYi（2025年交叉核对）",
     "url": "https://zh.wikipedia.org/wiki/%E9%95%BF%E6%98%A5%E8%BD%A8%E9%81%93%E4%BA%A4%E9%80%9A"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》表4/表5/表6",
     "supports": "长春客运量28130.71万人次、日均77.07万人次；车站最高日乘降量5.08万（长春站，2025/10/08）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "《长春晚报》2026-09-30（电子报PDF）",
     "supports": "2026-09-28（5号线开通首日）全线网客运量115.68万人次及当日分线值；未称纪录",
     "url": "https://epaper.changchunews.cn/ccwb/attachment/202609/30/dfaec0ec-9094-4024-a6cf-807ba0ac2cd5.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "Railway Gazette International — Changchun Rail Transit Traffic表",
     "supports": "2025年客运量281.3m，与CAMET一致",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china/changchun-rail-transit-corp-crt/"
    },
    {
     "accessed": "2026-11-29",
     "name": "中文维基百科 长春轨道交通（交叉核对）",
     "supports": "年2.81亿（2025）；信息框最高115.68万（2026-09-28）与运营方次高说法矛盾，作冲突记录",
     "url": "https://zh.wikipedia.org/wiki/%E9%95%BF%E6%98%A5%E8%BD%A8%E9%81%93%E4%BA%A4%E9%80%9A"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 32.850731,
   "busiestStations": [
    {
     "dailyWan": 76.49,
     "period": "2025年车站最高日乘降量（2025-12-31，CAMET表4，乘降量口径，非全年日均）",
     "station": "深圳北站"
    }
   ],
   "city": "深圳",
   "conflicts": "日均846.17万人次由全年30.97亿÷366推算（dailyAvgDerived）。另有深圳地铁2024年年度报告摘要（仅见搜索片段、页面未打开）载日均847.49万人次、全年30.97亿，其日均与31.02亿口径相符（847.49×366≈31.02亿）；Railway Gazette/信息图载2024年31.02亿，与年报30.97亿相差0.05亿，疑口径差异（含/不含港铁深圳及有轨电车）。单日峰值1305万人次（2025-12-31）为历史纪录（18条运营线路含有轨电车）；2024年内最高1188.49万人次（2024-12-31）。各线与车站仅有单日纪录，无年度日均公开值。 【2025更新】无冲突：CAMET表4客运量328507.31万人次（32.850731亿）、日均900.02万人次（来源明示），与深铁集团发布（新浪财经转深圳发布）2025全年32.85亿（+5.9%）、日均900.02万完全一致；中文维基同（年32.85亿、日均900.02万，2025年）；21世纪经济报道亦记32.85亿。峰值不更新：2025-12-31达1305万（18线含有轨，历史最高）即现行峰值，中文维基仍记1305万（2025-12-31）。分线：深铁发布含2025-12-31单日分线值（如5号线185.04万），为单日拆分，不作全年日均，lines2025留空。深圳北站76.49万为CAMET单日最高乘降量，非全年日均，period已注明。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 900.02,
   "key": "sz",
   "lines": [],
   "peakDayDate": "2025-12-31",
   "peakDayWan": 1305,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "南方+/深圳发布/深圳特区报（新浪财经转载）",
     "supports": "annualYi, peakDayWan（2024年内最高）",
     "url": "https://finance.sina.cn/2025-02-20/detail-inemctnx3643137.d.html?cid=76729&node_id=76729&vt=4"
    },
    {
     "accessed": "2026-11-28",
     "name": "Shenzhen Daily（深圳日报英文版）",
     "supports": "peakDayWan（2024年内最高）",
     "url": "https://www.szdaily.com/content/2025-01/02/content_31420377.htm"
    },
    {
     "accessed": "2026-11-28",
     "name": "广东省交通运输厅：2024-12-31单日客流峰值",
     "supports": "peakDayWan（2024年内最高1188.49精确值）",
     "url": "https://td.gd.gov.cn/zwgk_n/jslyxxgk/xmgs/content/post_4644257.html"
    },
    {
     "accessed": "2026-11-28",
     "name": "维基百科：深圳地铁",
     "supports": "peakDayWan",
     "url": "https://zh.wikipedia.org/wiki/%E6%B7%B1%E5%9C%B3%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-28",
     "name": "21世纪经济报道（东方财富转载），引广州地铁及深圳数据",
     "supports": "peakDayWan（1305交叉核对）",
     "url": "https://finance.eastmoney.com/a/202601013607494140.html"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》表4",
     "supports": "深圳客运量328507.31万人次、日均900.02万人次；车站最高日乘降量深圳北站76.49万（2025/12/31）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "新浪财经（转深圳发布/深铁集团，2026-01-01）",
     "supports": "2025全年32.85亿人次（+5.9%）、日均900.02万人次；2025-12-31达1305万（18线含有轨，历史最高）；当日单日分线值（单日拆分，不作日均）",
     "url": "https://finance.sina.cn/2026-01-01/detail-inheumpq8479701.d.html"
    },
    {
     "accessed": "2026-11-29",
     "name": "中文维基百科 深圳地铁（交叉核对）",
     "supports": "日均900.02万（2025年）、年32.85亿人次（2025年）；最高1305万（2025-12-31）未变",
     "url": "https://zh.wikipedia.org/wiki/%E6%B7%B1%E5%9C%B3%E5%9C%B0%E9%93%81"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 22.564587,
   "busiestStations": [
    {
     "dailyWan": 54.12,
     "period": "2025年车站最高日乘降量（2025-09-30，CAMET表4，乘降量口径，非全年日均）",
     "station": "成都东客站"
    }
   ],
   "city": "成都",
   "conflicts": "日均：成都轨道集团603.68万人次（2024年）与全年22.09亿÷366一致；中文维基605.2万乘次系按365天计；CAMET摘要转引（仅见搜索片段、页面未打开）载22.12亿/日均604.33万人次。单日峰值1003.09万人次（2025-12-31）为全线网合计（地铁991.20+市域郊铁路5.93+有轨电车5.96），不含轨电车为997.13万人次；2024年内最高826.80万乘次（2024-12-31）。1号线日均约80万人次为约数（全年累计超2.67亿人次，截至2024-12-26）。车站仅有工作日早高峰小时出站量前三（天府三街、世纪城、孵化园），无日均数值。四川在线一文误将1号线全年2.67亿写为线网全年，未采用。 【2025更新】仅CAMET一家全量官方源：表4客运量225645.87万人次（22.564587亿）、日均618.21万人次（来源明示）。冲突：21世纪经济报道（东方财富转载，媒体汇总）记22.44亿，差0.12亿（0.5%），未采用。运营方核查为负结果：成都轨道集团公司债券年度报告（2025年，已打开全文）中“客运量”仅见全国CAMET引文，无成都2025年总量/日均；成都市统计公报新浪转载页打开返回429（upstream unavailable），按规则未重试，公报是否含轨道年总量未核实（搜索摘要显示公报正文以周转量为主，未见轨道客运量句）。“截至2025年11月21.23亿/日均615万”为阶段值（仅搜索摘要，未打开原文），不采用。峰值不更新：现行1003.09万（2025-12-31）；中文维基仍为2024年值（日均605.2万、最高826.80万/2024-12-31、年22.09亿）未更新，2026年未见破纪录报道——成都峰值unchanged结论置信度弱于其他五城（维基未更新，无2025年内最高日官方发布打开核实）。无2025分线日均/车站年日均发布；成都东客站54.12万为CAMET单日最高乘降量，非全年日均，period已注明。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 618.21,
   "key": "cd",
   "lines": [
    {
     "dailyAvgWan": 80,
     "line": "1号线",
     "period": "2024年（约）"
    }
   ],
   "peakDayDate": "2025-12-31",
   "peakDayWan": 1003.09,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "四川在线（引成都轨道集团2024年数据）",
     "supports": "dailyAvgWan",
     "url": "https://sichuan.scol.com.cn/ggxw/202502/82900189.html"
    },
    {
     "accessed": "2026-11-28",
     "name": "华西都市报2024-12-27 A5版（封面新闻PDF），引成都轨道集团",
     "supports": "dailyAvgWan, lines",
     "url": "https://wmgimg.thecover.cn//pdf/hxdsb/20241227/A5.pdf?=1735551215"
    },
    {
     "accessed": "2026-11-28",
     "name": "维基百科：成都地铁",
     "supports": "annualYi, peakDayWan（2024年内最高）",
     "url": "https://zh.wikipedia.org/wiki/%E6%88%90%E9%83%BD%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-28",
     "name": "Wikipedia: Chengdu Metro（引成都地铁2026-01-01发布）",
     "supports": "peakDayWan",
     "url": "https://en.wikipedia.org/wiki/Chengdu_Metro"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》表4",
     "supports": "成都客运量225645.87万人次、日均618.21万人次；车站最高日乘降量成都东客站54.12万（2025/09/30）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "成都轨道交通集团有限公司公司债券年度报告（2025年）",
     "supports": "负结果：全文“客运量”仅全国CAMET引文，无成都2025年全年客运量/日均（conflicts记录）",
     "url": "https://xppdf.stcn.com/bond/2026/04/30/5c718019e1e59a4f9ad633ea9536ec60.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "21世纪经济报道五城客流文（东方财富转载，2026-03-23，媒体汇总）",
     "supports": "成都22.44亿（冲突记录，未采用）；另记上海37亿/日均1014万、北京35.7亿/日均约979万、广州33.21亿、深圳32.85亿",
     "url": "https://finance.eastmoney.com/a/202603233681047884.html"
    },
    {
     "accessed": "2026-11-29",
     "name": "中文维基百科 成都地铁（交叉核对，未更新）",
     "supports": "信息框仍为2024年值：日均605.2万、最高826.80万（2024-12-31）、年22.09亿；2025年值未更新（conflicts/峰值置信度记录）",
     "url": "https://zh.wikipedia.org/wiki/%E6%88%90%E9%83%BD%E5%9C%B0%E9%93%81"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 5.34,
   "busiestStations": [],
   "city": "青岛",
   "conflicts": "2024年总量：RGI 530.6百万人次（5.306亿，采用值）与《青岛日报》2024大数据摘要5.29亿人次（PDF原文429未能打开，仅检索摘要）、旧版维基5.3亿人次（检索摘要）有约0.3%差异，属口径/舍入差异。2024日均：由RGI年总量推导144.97万（53060万÷366，dailyAvgDerived=true）；《青岛日报》摘要记「日均144万人次」（舍入值），旧版维基记145.36万人次（2024年，检索摘要），三者接近，采用推导值并标注。现行维基条目已更新为2025年口径（日均146.30万人次、年客流5.34亿人次），与2024年口径并存于此说明。单日峰值235万人次（2024-05-02）经维基、界面新闻、《青岛日报》摘要多源一致。分线：仅有2024年分线年总量摘要（1号线1.44亿、2号线/3号线各1.14亿人次），无来源明示的分线日均，不推导，lines留空。车站：仅有2024年客运量前十名次（青岛北站、台东、五四广场等，无数值）及2024-05-02单日车站值检索摘要（原文未能打开），busiestStations留空。 【2025更新】运营方《2025年度青岛地铁运营服务责任报告》（经观海新闻/新浪财经报道，已打开）：累计服务5.34亿人次；维基信息框日均146.30万（2025）恰等于53400/365。CAMET表4全制式口径为53577.96万人次（5.358亿）/日均146.79万，较运营方口径高约0.3%（含低运能系统168.40万等全制式范围），按运营方优先原则采用5.34亿/146.30万。运营报告称2025单日客运量10次超200万，但未公布超越235万（2024-05-02）的纪录值，峰值不更新。市交通运输局口径（仅搜索摘要，未打开）称年客运量5.3亿、日均约150万，为约数，未采用。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 146.3,
   "key": "qd",
   "lines": [],
   "peakDayDate": "2024-05-02",
   "peakDayWan": 235,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "Railway Gazette International — Qingdao Metro (Traffic表：2024年530.6百万人次；日均由此推导)",
     "supports": "annualYi, dailyAvgWan（推导）",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china-organisations/qingdao-metro-co-ltd-qdm/"
    },
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科「青岛地铁」（最高235万人次，2024年5月2日）",
     "supports": "peakDayWan",
     "url": "https://zh.wikipedia.org/wiki/%E9%9D%92%E5%B2%9B%E5%B8%82%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-28",
     "name": "界面新闻（2023年全网客运量超4.7亿人次；单日最大客运量235万人次，2024年5月2日）",
     "supports": "peakDayWan（交叉核对）",
     "url": "https://www.jiemian.com/article/11161840.html"
    },
    {
     "accessed": "2026-11-29",
     "name": "新浪财经/观海新闻（引《2025年度青岛地铁运营服务责任报告》）",
     "supports": "2025累计服务5.34亿人次；单日客运量10次超200万人次",
     "url": "https://finance.sina.cn/2026-02-08/detail-inhmapym0355444.d.html"
    },
    {
     "accessed": "2026-11-29",
     "name": "中文维基百科 青岛地铁（信息框，引青岛日报2026-02-09）",
     "supports": "日均146.30万人次（2025）、年客流量5.34亿人次（2025）；最高235万（2024-05-02）未变",
     "url": "https://zh.wikipedia.org/wiki/%E9%9D%92%E5%B2%9B%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》表4",
     "supports": "全制式口径客运量53577.96万人次、日均146.79万人次（与运营方口径差约0.3%，作冲突记录）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "Railway Gazette International — Qingdao Metro Traffic表",
     "supports": "2025年客运量535.8m，与CAMET全制式口径一致",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china-organisations/qingdao-metro-co-ltd-qdm/"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 1.893427,
   "busiestStations": [
    {
     "dailyWan": 30.26,
     "period": "2025年车站最高日乘降量（2025-12-31，CAMET表4，乘降量口径，非全年日均）",
     "station": "新百广场"
    }
   ],
   "city": "石家庄",
   "conflicts": "单日最高295.78万发生在2023-12-16至2024-01-01免费乘车期间（日期据中文维基百科；数值经运营方官网首页与《河北经济日报》电子版2025-06-27核实）。2024年日均54.31万与年客运量1.98亿为四舍五入关系（54.31万×365天≈1.982亿）。世界年乘客量列表另记2025年进站量130.555百万人次（进站口径，与客运量不同）。 【2025更新】2025年客运量18934.27万人次（=1.893427亿）、日均51.87万人次（CAMET明示，与÷365自洽）；RGI年表2025年189.34百万人次、《石家庄日报》2026-04-22“2025年石家庄地铁日均客运量51.87万人次”三源一致。峰值：295.78万（2023-12-31，免费乘车期）未被刷新——2025年日均仅51.87万，CAMET线路最高日56.82万，量级远低于纪录，故peak不更新。分线日均：无2025年官方分线日均。车站30.26万为单日最高乘降量，非日均。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 51.87,
   "key": "sjz",
   "lines": [],
   "peakDayDate": "2023-12-31",
   "peakDayWan": 295.78,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科《石家庄地铁》（引交通运输部2025-01-15）",
     "supports": "dailyAvgWan, annualYi, peakDayWan, peakDayDate",
     "url": "https://zh.wikipedia.org/wiki/%E7%9F%B3%E5%AE%B6%E5%BA%84%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-28",
     "name": "河北经济日报电子版 2025-06-27",
     "supports": "peakDayWan (value), annualYi corroboration (近1.96亿， 2024-06-26至2025-06-26)",
     "url": "https://epaper.hbjjrb.com/att/202506/27/cad53f14-1da1-4b2c-8c97-4303a56c3a63.pdf"
    },
    {
     "accessed": "2026-11-28",
     "name": "石家庄轨道交通官方网站首页",
     "supports": "peakDayWan (value, via search index snippet; direct fetch failed)",
     "url": "https://www.sjzmetro.cn/index.html"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》（2026-03-31）表4/表5",
     "supports": "annualYi2025, dailyAvgWan2025, busiestStations2025（新百广场30.26万，2025-12-31）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "Railway Gazette International — Shijiazhuang Metro（Traffic表：2025年189.34百万人次）",
     "supports": "annualYi2025（交叉核对）",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china-organisations/shijiazhuang-metro/"
    },
    {
     "accessed": "2026-11-29",
     "name": "《石家庄日报》2026-04-22（新浪财经转载：2025年日均客运量51.87万人次）",
     "supports": "dailyAvgWan2025（交叉核对）",
     "url": "https://finance.sina.cn/2026-04-22/detail-inhvinuq6313334.d.html"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 6.74,
   "busiestStations": [
    {
     "dailyWan": 13,
     "period": "2026年1月（天津日报报道，约数）",
     "station": "营口道"
    }
   ],
   "city": "天津",
   "conflicts": "年客运量精度差异：中文维基百科（2024年版信息框）为6.4亿（约数）；Railway Gazette为2024年641.4百万人次（=6.414亿）。算术核对：64140万/366=175.25万，与日均175.34万接近。中文维基百科天津地铁条目现已更新为2025年数据（年6.74亿、日均184.69万、单日最高332.34万2025-12-31），与天津政务网/天津日报2026-01-02报道一致；该报道称2025年日均较2024年增长约5.4%，反推2024年日均约175.2万，与175.34万吻合。单日纪录：2024-12-31的281.7万已被2025-12-31的332.34万取代。各线日均客流无运营方公开年度数据。营口道站日均约13万人次为《天津日报》2026-01-30报道的当前约数（运营方人员介绍），非年度排名；同报道另有鞍山道站日均约3万、海光寺站约2.8万，未列入。 【2025更新】口径：CAMET表4全制式67411.45万人次/日均184.69万人次（原文数），与天津政务网转天津日报（2026-01-02）运营方口径日均184.69万/年6.74亿完全一致；CAMET表5地铁（大运能）口径61586.91万人次，差额约5825万人次为市域/有轨电车（津滨/津静等），采用全制式（运营方自报亦为6.74亿）。车站：CAMET为天津站2025-12-31乘降量37.16万（单日、上下车合计），与flow.json现有营口道约13万（2026-01约数、客运量口径）不可直接比较，合并时勿混口径。峰值：2025-12-31的332.34万仍为最高，2026年检索未见更高单日，故不更新。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 184.69,
   "key": "tj",
   "lines": [],
   "peakDayDate": "2025-12-31",
   "peakDayWan": 332.34,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科《天津地铁》（2024年信息框：日均175.34万、年6.4亿；条目现已更新至2025年数据）",
     "supports": "annualYi, dailyAvgWan",
     "url": "https://zh.wikipedia.org/wiki/%E5%A4%A9%E6%B4%A5%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-28",
     "name": "Railway Gazette International — Tianjin Rail Transit Group (TRT) Traffic表（2024年641.4百万人次）",
     "supports": "annualYi（交叉核对）",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china/tianjin-rail-transit-group-trt/"
    },
    {
     "accessed": "2026-11-28",
     "name": "天津政务网转天津日报《332.34万人次！轨道交通日客运量创新高》（2026-01-02）",
     "supports": "peakDayWan, peakDayDate（并核对2025年年/日均及2024年增速）",
     "url": "https://www.tj.gov.cn/sy/tjxw/202601/t20260102_7213216.html"
    },
    {
     "accessed": "2026-11-28",
     "name": "《天津日报》电子报2026-01-30第8版《一条地铁的50年》（营口道站日均客流量约13万人次）",
     "supports": "busiestStations",
     "url": "https://epaper.tianjinwe.com/tjrb/resfile/2026-01-30/08/08.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "CAMET《城市轨道交通2025年度统计和分析报告》（2026-03-31）表4/表5",
     "supports": "天津2025全制式客运量67411.45万人次、日均184.69万人次；表5地铁口径61586.91万人次；车站最高日乘降量天津站37.16万人次（2025-12-31）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "天津政务网转天津日报《2025年天津地铁日均客运量184.69万人次》（2026-01-02）",
     "supports": "天津地铁2025年日均184.69万人次、全年6.74亿人次（同比+5.4%）；2025-12-31单日332.34万人次（峰值确认）",
     "url": "https://www.tj.gov.cn/sy/tjxw/202601/t20260102_7213216.html"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 2.280482,
   "busiestStations": [
    {
     "dailyWan": 41.24,
     "period": "2025年最高日乘降量（单日，2025-12-31，CAMET表4；乘降量=上车+下车，非日均客运量）",
     "station": "三阳广场"
    }
   ],
   "city": "无锡",
   "conflicts": "年客运量冲突：中文维基百科（引交通运输部2025-01-15）为22803.4万人次（=2.28亿，日均62.3万，22803.4/366=62.30精确吻合）；无锡市统计局《2024年无锡市国民经济和社会发展统计公报》（2025-04-28，轨道交通数据来自市地铁集团）为线网客流总量2.42亿人次，差0.14亿（约6%），疑统计口径不同（如S1线江阴段计入方式）。JSON取与日均自洽的2.28亿，2.42亿在此记录。单日纪录141.12万人次（2024-02-16）处于春节免费乘车期；收费日纪录较低（2024-12-31约131.99万、2025-12-31约135.19万，仅见论坛/聚合站转述，未采用）。各线日均仅有2015—2016年旧数据（1号线约13.3万、2号线约9.3万，2016年），已过时不采用。车站单日进站量（三阳广场23.12万等，2024-12-31）仅见论坛转述，未采用。 【合并裁决】2025 年采用地铁（大运能）口径 2.280482 亿（CAMET 表5 22804.82 万人次），日均 62.48 万为推算值（22804.82÷365，dailyAvgDerived=true），以与 2024 年采用值（MOT 地铁口径 2.28 亿/62.3 万）同口径；全制式口径 2.42 亿/日均 66.20 万（CAMET 表4，无锡市统计局 2025 公报同值，含 S1 线约 1358 万）见下条冲突记录，未采用。 【2025更新】口径冲突延续2024年（2.28亿vs2.42亿）：CAMET表4全制式24162.57万人次/日均66.20万人次（原文数），无锡市统计局《2025年无锡市国民经济和社会发展统计公报》（数据来自市地铁集团）线网客流总量2.42亿人次与之吻合；CAMET表5地铁口径22804.82万人次，差额约1358万人次为S1线（市域）。采用全制式2.42亿/66.20万；注意flow.json 2024年采用2.28亿（MOT地铁口径），合并时两年口径不一致，须在flow.json中标注或统一。峰值：2025-12-31收费日135.19万仅见论坛/夸克百科（检索摘要，未打开官方页），且低于现峰值141.12万（2024-02-16免费期），故不更新；CAMET表4三阳广场41.24万为车站乘降量非线网峰值。",
   "dailyAvgDerived": true,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 62.48,
   "key": "wx",
   "lines": [],
   "peakDayDate": "2024-02-16",
   "peakDayWan": 141.12,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科《无锡地铁》（信息框及客流量节，2024年数据引交通运输部2025-01-15）",
     "supports": "annualYi, dailyAvgWan, peakDayWan, peakDayDate",
     "url": "https://zh.wikipedia.org/wiki/%E6%97%A0%E9%94%A1%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-28",
     "name": "无锡市统计局《2024年无锡市国民经济和社会发展统计公报》（2025-04-28：线网客流总量2.42亿人次）",
     "supports": "conflicts（annualYi另一数值2.42亿）",
     "url": "https://tj.wuxi.gov.cn/doc/2025/04/28/4554442.shtml"
    },
    {
     "accessed": "2026-11-29",
     "name": "CAMET《城市轨道交通2025年度统计和分析报告》（2026-03-31）表4/表5",
     "supports": "无锡2025全制式客运量24162.57万人次、日均66.20万人次；表5地铁口径22804.82万人次；车站最高日乘降量三阳广场41.24万人次（2025-12-31）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "无锡市统计局《2025年无锡市国民经济和社会发展统计公报》（2026-05-09，新浪财经转载无锡日报）",
     "supports": "2025年线网客流总量2.42亿人次（5条线、141.17公里，轨道交通数据来自市地铁集团），与CAMET全制式吻合",
     "url": "https://finance.sina.cn/2026-05-09/detail-inhxfxrt3725586.d.html"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 0.674475,
   "busiestStations": [
    {
     "dailyWan": 19.62,
     "period": "2025年车站最高日乘降量（2025-04-05，CAMET表4，乘降量口径，非全年日均）",
     "station": "解放路"
    }
   ],
   "city": "洛阳",
   "conflicts": "《洛阳日报》十四五专栏（洛阳交通投资集团2025年11月转发）称2025年牡丹文化节期间单日最高57.55万，未公布具体日期，如属实已刷新54.32万纪录，暂列冲突待核。高楼迷转引运营方2024年总结称2024-04-05单日为54.35万，与维基54.32万差0.03万。2024年日均19.21万＝年总量7011.7万÷365天（÷366天为19.16万）。运营方《洛阳地铁》杂志第6期另记2025年全年6744.75万、日均18.5万（任务优先2024年，仅作背景）。 【2025更新】2025年客运量6744.75万人次（=0.674475亿）、日均18.48万人次（CAMET明示精确值；运营方《洛阳地铁》第6期记日均18.5万为舍入值，两者一致）。峰值57.55万已核实并更新：运营方杂志《洛阳地铁》第6期（2026-04，洛阳市轨道交通集团主办）客运部2025年度纪实明示“清明节期间……4月5日单日客流量突破57.55万人次，创历史新高”，同刊服务数据栏记“单日峰值57.55万”；《洛阳日报》十四五专栏（洛阳交投转发）同记57.55万（未注日期）；CAMET表4解放路站最高日乘降量19.62万发生日期同为2025-04-05，三源互证，取代现行54.32万（2024-04-05）。分线日均：无2025年官方分线日均（CAMET仅有未注明线路名的线路最高日35.55万）。车站19.62万为单日最高乘降量，非日均。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 18.48,
   "key": "ly",
   "lines": [],
   "peakDayDate": "2025-04-05",
   "peakDayWan": 57.55,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科《洛阳轨道交通》（引交通运输部）",
     "supports": "dailyAvgWan, annualYi, peakDayWan, peakDayDate",
     "url": "https://zh.wikipedia.org/wiki/%E6%B4%9B%E9%98%B3%E8%BD%A8%E9%81%93%E4%BA%A4%E9%80%9A"
    },
    {
     "accessed": "2026-11-28",
     "name": "洛阳日报《奋进洛阳·辉煌“十四五”》（洛阳交通投资集团转发）",
     "supports": "conflicts (2025 festival peak 57.55万， undated)",
     "url": "https://www.lyjtjt.com/company_news/218.html"
    },
    {
     "accessed": "2026-11-28",
     "name": "《洛阳地铁》杂志第6期（FLBOOK）",
     "supports": "conflicts/context (2025 annual 6744.75万， daily 18.5万）",
     "url": "https://res.flbook.com.cn/t/60hCt22zUu"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》（2026-03-31）表4/表5",
     "supports": "annualYi2025, dailyAvgWan2025, busiestStations2025（解放路19.62万，2025-04-05）, peakDayDate（旁证）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "《洛阳地铁》第6期（2026年04月，洛阳市轨道交通集团有限责任公司主办，FLBOOK文字版）",
     "supports": "annualYi2025（6744.75万）, dailyAvgWan2025（18.5万舍入）, peakDayWan, peakDayDate（4月5日57.55万创历史新高）",
     "url": "https://res.flbook.com.cn/t/60hCt22zUu"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 34.017125,
   "busiestStations": [
    {
     "dailyWan": 40.63,
     "period": "2025全年日均（广州地铁集团2025年《年报》，经羊城晚报）",
     "station": "体育西路"
    },
    {
     "dailyWan": 32.21,
     "period": "2025全年日均（广州地铁集团2025年《年报》，经羊城晚报）",
     "station": "嘉禾望岗"
    },
    {
     "dailyWan": 26.42,
     "period": "2025全年日均（广州地铁集团2025年《年报》，经羊城晚报）",
     "station": "珠江新城"
    }
   ],
   "city": "广州",
   "conflicts": "日均：地铁线网887.9万人次 vs 全制式轨道交通线网约898万人次（广州地铁集团2024年年报）；全年约32.8亿与898×366≈32.87亿相符、与887.9×366≈32.50亿不符，32.8亿疑为全制式口径。单日峰值1409.3万人次（2025-12-31）为历史纪录；2024年内最高1220.2万人次（2024-12-31）。车站数值引自2024年年报，原文未明示“日均”；论坛转录的年报对比表标为日均客流量并列体育西路46.27万人次居首，未经权威页面核实未纳入。各线无年度日均公开值（仅有2024年暑期及单日数据）。 【2025更新】口径辨析（多源并存，已明示未静默取舍）：采用CAMET表4全制式客运量340171.25万人次（34.017125亿）、日均931.98万人次（来源明示；注广佛线全线计入广州）。广州地铁集团2025年《年报》地铁线网口径33.99亿/日均931.2万，与CAMET差0.03亿（0.09%），可互证；年报全制式口径34.39亿/日均943.6万另含城际铁路（广东城际），与CAMET全制式不同口径，不采用；21世纪经济报道33.21亿为更窄口径媒体汇总；中文维基日均931.2万（2025年）、年34亿人次。交通运输部2025年速报（经新浪转载，已打开）记广州日均931.2万、2025-12-31达1409.3万，城市级总量表为图片未直读。峰值不更新：1409.3万（2025-12-31）即现行峰值，中文维基仍记此值。分线日均仅18号线14.13万（2024年11.4万）、21号线29.83万（2024年28.57万）为年报明示值；13/18/22号线另有日均同比增速（+17.54%/+23.95%/+10.87%）、3号线-4.71%，仅增速不编码。车站采用年报2025年日均前三（体育西路40.63/嘉禾望岗32.21/珠江新城26.42）；CAMET表4另有体育西路单日最高乘降量72.21万（2025-12-31），为单日乘降量口径，未编码，避免与年日均混用。论坛（高楼迷）转录的前十车站表与羊城晚报前三一致，弱源不采用。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 931.98,
   "key": "gz",
   "lines": [
    {
     "dailyAvgWan": 14.13,
     "line": "18号线",
     "period": "2025全年日均（广州地铁集团2025年《年报》，经新快报）"
    },
    {
     "dailyAvgWan": 29.83,
     "line": "21号线",
     "period": "2025全年日均（广州地铁集团2025年《年报》，经新快报）"
    }
   ],
   "peakDayDate": "2025-12-31",
   "peakDayWan": 1409.3,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "21世纪经济报道（东方财富转载），引广州地铁",
     "supports": "dailyAvgWan, peakDayWan",
     "url": "https://finance.eastmoney.com/a/202601013607494140.html"
    },
    {
     "accessed": "2026-11-28",
     "name": "广东省交通运输厅：广州地铁集团2024年《年报》《社会责任报告》摘要",
     "supports": "annualYi",
     "url": "https://td.gd.gov.cn/dtxw_n/gdjrxw/content/mpost_4731922.html"
    },
    {
     "accessed": "2026-11-28",
     "name": "广东省交通运输厅：2024-12-31单日客流峰值",
     "supports": "peakDayWan（2024年内最高）",
     "url": "https://td.gd.gov.cn/zwgk_n/jslyxxgk/xmgs/content/post_4644257.html"
    },
    {
     "accessed": "2026-11-28",
     "name": "新快报（新浪科技转载），引广州地铁集团2024年《年报》",
     "supports": "busiestStations",
     "url": "https://finance.sina.cn/tech/2026-01-28/detail-inhiuqfs4342464.d.html?fromtech=1&oid=WA%200812%202782%205310%20Jasa%20Bikin%20Plafon%20Mewah%20Murah%20Gondangrejo%20Karanganyar&vt=4"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》表4",
     "supports": "广州客运量340171.25万人次、日均931.98万人次（广佛线全线计入广州）；车站最高日乘降量体育西路72.21万（2025/12/31，单日乘降量，未编码）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "新浪科技/新快报《广州地铁集团发布2025年〈年报〉》（2026-06-09）",
     "supports": "年报口径：全制式34.39亿/日均943.6万，其中地铁线网33.99亿/日均931.2万",
     "url": "https://finance.sina.cn/tech/2026-06-09/detail-iniatpie5225975.d.html"
    },
    {
     "accessed": "2026-11-29",
     "name": "羊城晚报电子报（2026-06-09，A06版，引广州地铁集团2025年《年报》）",
     "supports": "全制式34.39亿/943.6万、地铁线网33.99亿/931.2万、2025-12-31达1409.3万；车站2025日均体育西路40.63万（首）、嘉禾望岗32.21万、珠江新城26.42万；13/18/22号线日均同比增速",
     "url": "https://ep.ycwb.com/epaper/ycwb/resfile/2026-06-09/A06/ycwb20260609A06.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "新浪科技/新快报（引广州地铁集团2025年《年报》，2026-06-11）",
     "supports": "地铁线网33.99亿/931.2万；18号线2025日均14.13万（2024年11.4万）；21号线2025日均29.83万（2024年28.57万）；3号线日均同比-4.71%",
     "url": "https://finance.sina.cn/tech/2026-06-11/detail-iniaxzpm1141046.d.html"
    },
    {
     "accessed": "2026-11-29",
     "name": "新浪财经（交通运输部2025年城市轨道交通运营数据速报转载，2026-01-21）",
     "supports": "全国54城332.4亿（+3.1%）；广州日均931.2万、2025-12-31达1409.3万；深圳2025-12-31达1305万（城市级总量表为图片，未直读）",
     "url": "https://finance.sina.cn/2026-01-21/detail-inhiaqzt6522025.d.html?cid=76729&node_id=76729&vt=4"
    },
    {
     "accessed": "2026-11-29",
     "name": "中文维基百科 广州地铁（交叉核对）",
     "supports": "日均931.2万（2025年）、年34亿人次（2025年）；最高1409.3万（2025-12-31）未变",
     "url": "https://zh.wikipedia.org/wiki/%E5%B9%BF%E5%B7%9E%E5%9C%B0%E9%93%81"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 11.34,
   "busiestStations": [
    {
     "dailyWan": 58.66,
     "period": "2025年最高日乘降量（单日，2025-03-22，CAMET表4；乘降量=上车+下车，非日均客运量）",
     "station": "新街口"
    }
   ],
   "city": "南京",
   "conflicts": "年客运量：中文维基百科历年表（引交通运输部2025-01-15）为10.92亿人次；Railway Gazette南京地铁页为2024年1093.5百万人次（=10.935亿），差0.015亿，属四舍五入/口径差异。南京地铁官网2024年总结为约11亿乘次（约数，与10.92亿一致）。单日纪录：2024-12-31为423.3万人次，2025-12-31的533.1万人次为现行最高。各线日均客流无运营方公开的年度数据（仅有单日分线数据，如2024-12-31：1号线109.6万、2号线97万、3号线86.1万、7号线29.9万，不可作日均）。新街口为全市日均进站客流最大车站（江苏省政府网2024-02-11），但无近期日均数值公开。 【2025更新】口径：CAMET《城市轨道交通2025年度统计和分析报告》表4全制式口径（113393.62万人次，日均310.67万人次，均为原文数，非推算）；同报告表5地铁（大运能）口径仅99287.04万人次，差额约14107万人次为市域线（宁句/宁溧/宁高/宁滁等）与有轨电车，合并时须注意与2024年MOT口径10.92亿是否同口径。中文维基历年表2025行作11.34亿/日均310.63万，与CAMET日均差0.04万（年量差13.67万人次），属四舍五入/统计时点微差，采用CAMET。峰值：2025-12-31的533.1万仍为最高，2026年检索未见更高单日（2026-11-27为443.15万列历史第9、2026-10-04为443.05万列历史第7，仅检索摘要），故不更新。分线日均：CAMET未公布各线2025日均客运量，故lines2025为空。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 310.67,
   "key": "nj",
   "lines": [],
   "peakDayDate": "2025-12-31",
   "peakDayWan": 533.1,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科《南京地铁》（信息框及历年客运量表，2024年数据引交通运输部2025-01-15）",
     "supports": "annualYi, dailyAvgWan",
     "url": "https://zh.wikipedia.org/wiki/%E5%8D%97%E4%BA%AC%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-28",
     "name": "Railway Gazette International — Nanjing Metro (NJM) Traffic表",
     "supports": "annualYi（交叉核对）",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china-organisations/nanjing-metro-njm/"
    },
    {
     "accessed": "2026-11-28",
     "name": "新浪财经转新京报《“跨年夜”我国多地轨道交通单日客运量创历史新高》（2026-01-01，据官方公开信息梳理）",
     "supports": "peakDayWan, peakDayDate",
     "url": "https://finance.sina.cn/tech/2026-01-01/detail-inhevhtp5274945.d.html?vt=4"
    },
    {
     "accessed": "2026-11-29",
     "name": "CAMET《城市轨道交通2025年度统计和分析报告》（协会信息第3期总第78期，2026-03-31）表4",
     "supports": "南京2025全制式客运量113393.62万人次、日均310.67万人次；车站最高日乘降量新街口58.66万人次（2025-03-22）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "中文维基百科「南京地铁」历年客流量表（交叉核对）",
     "supports": "历年表2025行11.34亿/310.63万，与CAMET量级一致（微差见conflicts）；信息框仍为2024年数",
     "url": "https://zh.wikipedia.org/wiki/%E5%8D%97%E4%BA%AC%E5%9C%B0%E9%93%81"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 14.44,
   "busiestStations": [
    {
     "dailyWan": 38.19,
     "period": "2025年最高日乘降量（单日，2025-10-03，CAMET表4；乘降量=上车+下车，非日均客运量）",
     "station": "江汉路"
    }
   ],
   "city": "武汉",
   "conflicts": "年客运量冲突：中文维基百科（引交通运输部2025-01-15，历年表源自武汉市统计局）为14.68亿人次；《武汉晚报》2025-01-02引武汉地铁为14.57亿乘次，差0.11亿。日均402.13万×366=147180万，与14.68亿（146800万）不完全吻合（146800/366=401.09万），存在约0.26%内部不一致。Railway Gazette为2024年1467.0百万人次（=14.67亿），与14.68亿接近。单日纪录：2024-09-14的597.54万、2024-12-31的541.4万均已被2025-12-31的602.2万取代。各线日均客流无运营方公开年度数据（仅定性：2号线最繁忙，新闻称日均接近/约100万乘次，为约数不可编码）。车站：江汉路客运量最大、香港路换乘量最大（2019年定性说法），无年度日均数值公开；2025-12-31单日进站量（汉口火车站25.7万、光谷广场18.60万、武汉火车站13.04万）为单日数据，不作日均。 【2025更新】口径冲突（与2024年14.68亿vs14.57亿同类）：CAMET表4全制式144359.20万人次/日均395.50万人次（原文数），武汉市统计局客流表（经中文维基转引）2025年144300万人次与之吻合；运营方（武汉地铁，经新浪财经2026-01-01）地铁口径2025累计14.34亿乘次，与CAMET表5地铁口径143369.87万人次吻合，差额约989万人次为有轨电车。采用全制式14.44亿/395.50万；地铁口径年量÷365约392.79万仅为算术换算、非原文数，未编码。峰值：2025-12-31的602.2万仍为最高（2026-10极目新闻仍称最高日602.20万，仅检索摘要），故不更新。2025-12-31单日分线/车站量（2号线146.35万、汉口火车站25.7万等）为单日值非日均，未编码入lines2025。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 395.5,
   "key": "wh",
   "lines": [],
   "peakDayDate": "2025-12-31",
   "peakDayWan": 602.2,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科《武汉地铁》（信息框及客流量表，2024年数据引交通运输部2025-01-15/武汉市统计局）",
     "supports": "annualYi, dailyAvgWan, peakDayWan",
     "url": "https://zh.wikipedia.org/wiki/%E6%AD%A6%E6%B1%89%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-28",
     "name": "新浪财经转新京报《“跨年夜”我国多地轨道交通单日客运量创历史新高》（2026-01-01）",
     "supports": "peakDayWan, peakDayDate",
     "url": "https://finance.sina.cn/tech/2026-01-01/detail-inhevhtp5274945.d.html?vt=4"
    },
    {
     "accessed": "2026-11-28",
     "name": "《武汉晚报》2025-01-02（引武汉地铁：2024年总客运量14.57亿乘次）",
     "supports": "conflicts（annualYi另一数值14.57亿）",
     "url": "https://whwb.cjn.cn/resfile/2025-01-02/5/B2025-01-02A0501.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "CAMET《城市轨道交通2025年度统计和分析报告》（2026-03-31）表4/表5",
     "supports": "武汉2025全制式客运量144359.20万人次、日均395.50万人次；表5地铁口径143369.87万人次；车站最高日乘降量江汉路38.19万人次（2025-10-03）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "新浪财经《武汉地铁2025年12月31日客运量602.2万乘次创新高》（2026-01-01，运营方数据）",
     "supports": "2025-12-31单日602.2万乘次（峰值确认）；2025累计14.34亿乘次（地铁口径，与CAMET表5吻合）；当日2号线146.35万等单日分线值",
     "url": "https://finance.sina.cn/2026-01-01/detail-inheumpq8469734.d.html?vt=4"
    },
    {
     "accessed": "2026-11-29",
     "name": "中文维基百科「武汉地铁」客流量表（源：武汉市统计局，交叉核对）",
     "supports": "统计局口径2025年144300万人次，与CAMET全制式吻合；信息框仍为2024年数",
     "url": "https://zh.wikipedia.org/wiki/%E6%AD%A6%E6%B1%89%E5%9C%B0%E9%93%81"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 15.01,
   "busiestStations": [
    {
     "dailyWan": 34.58,
     "period": "2025年最高日乘降量（单日，2025-05-02，CAMET表4；乘降量=上车+下车，非日均客运量）",
     "station": "龙翔桥"
    }
   ],
   "city": "杭州",
   "conflicts": "日均冲突：中文维基百科信息框（引交通运输部2025-01-15）为402.7万人次；《都市快报》（杭州日报报业电子报2025-01-28）为401.6万人次。算术核对：14.7亿/366=401.64万，与401.6万吻合；402.7万×366=14.74亿。Railway Gazette为2024年1469.8百万人次（不含杭海线约5百万），与14.7亿一致。单日纪录：中文维基百科信息框仍列548.32万人次（2024-12-31），已被2025-12-31的581.58万人次取代。各线日均存在不可调和冲突，故lines留空：中文维基百科《杭州地铁1号线》信息框称1号线日均61.69万人次（2024年，引杭州网/都市快报2025-07-22，未能找到原文）；而《都市快报》2025-01-28称1号线2024年日均80多万人次、5号线60多万人次，《城市轨道交通研究》论文亦称1号线日均80万人次以上；且1号线2025年年客运量3.25亿人次（港铁公司新闻稿）对应日均约89万，支持80多万量级，61.69万疑为进站量口径或错误。80多万为约数不可编码为数值。车站：龙翔桥为1号线客流第一大站、单日最高超30万人次（节假日），无年度日均数值公开。 【2025更新】口径：CAMET表4全制式150149.60万人次/日均411.37万人次（原文数）；表5地铁口径与之相同，Railway Gazette 2025年1501.5百万并注明不含杭海线（另约5百万），即CAMET杭州数不含杭海城际，合并时注意。1号线2024年61.69万vs80+万冲突：港铁2025年度业绩公告（已打开原文）载1号线2025年客运量325百万、平均工作日90.2万，量级支持80+万一侧（全年÷365约89万仅为算术旁证，未编码）；61.69万（2024，维基引）与之不可调和，疑为进站量口径或误载，不采用。5号线同公告：全年246百万、平均工作日74.5万。lines2025中两值为工作日均值、非全日均值，已在period注明。峰值：2025-12-31的581.58万仍为最高，2026年检索未见更高单日（2026-03-14周六近500万，仅检索摘要），故不更新。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 411.37,
   "key": "hz",
   "lines": [
    {
     "dailyAvgWan": 90.2,
     "line": "1号线",
     "period": "2025年平均工作日客运量（港铁2025年度业绩公告原文；全年325百万人次）"
    },
    {
     "dailyAvgWan": 74.5,
     "line": "5号线",
     "period": "2025年平均工作日客运量（港铁2025年度业绩公告原文；全年246百万人次）"
    }
   ],
   "peakDayDate": "2025-12-31",
   "peakDayWan": 581.58,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科《杭州地铁》（信息框，2024年数据引交通运输部2025-01-15）",
     "supports": "annualYi, dailyAvgWan",
     "url": "https://zh.wikipedia.org/wiki/%E6%9D%AD%E5%B7%9E%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-28",
     "name": "《都市快报》2025-01-28（杭州日报报业电子报：2024年日均401.6万人次；1号线日均80多万、5号线60多万）",
     "supports": "conflicts（dailyAvgWan另一数值401.6万；各线约数）",
     "url": "https://mdaily.hangzhou.com.cn/dskb/2025/01/28/article_detail_2_20250128A021.html"
    },
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科《杭州地铁1号线》（信息框：1号线日均61.69万人次2024年、年客运量3.25亿人次2025年）",
     "supports": "conflicts（1号线日均61.69万，与80多万冲突）",
     "url": "https://zh.wikipedia.org/wiki/%E6%9D%AD%E5%B7%9E%E5%9C%B0%E9%93%811%E5%8F%B7%E7%BA%BF"
    },
    {
     "accessed": "2026-11-28",
     "name": "新浪财经转新京报《“跨年夜”我国多地轨道交通单日客运量创历史新高》（2026-01-01）",
     "supports": "peakDayWan, peakDayDate",
     "url": "https://finance.sina.cn/tech/2026-01-01/detail-inhevhtp5274945.d.html?vt=4"
    },
    {
     "accessed": "2026-11-29",
     "name": "CAMET《城市轨道交通2025年度统计和分析报告》（2026-03-31）表4",
     "supports": "杭州2025全制式客运量150149.60万人次、日均411.37万人次；车站最高日乘降量龙翔桥34.58万人次（2025-05-02）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "港铁公司2025年度业绩公告（PR-26-020-E，2026-03-12）",
     "supports": "杭州地铁1号线2025年客运量325百万、平均工作日90.2万；5号线2025年客运量246百万、平均工作日74.5万",
     "url": "https://www.mtr.com.hk/archive/corporate/en/press_release/PR-26-020-E.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "Railway Gazette International「Hangzhou Metro (HZM)」Traffic表（交叉核对）",
     "supports": "2025年客运量1501.5百万（注明不含杭海线，杭海另约5百万），与CAMET吻合",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china/hangzhou-metro-hzm/"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 8.23,
   "busiestStations": [
    {
     "dailyWan": 42.07,
     "period": "2025年最高日乘降量（单日，2025-12-31，CAMET表4；乘降量=上车+下车，非日均客运量）",
     "station": "郑州东站"
    }
   ],
   "city": "郑州",
   "conflicts": "无重大数值冲突。算术核对：6.97亿/366=190.4万，与日均191万（约数）吻合；Railway Gazette为2024年697.3百万人次，与6.97亿一致。单日纪录：2024-12-31的427.95万人次已被2025-12-31的456.89万人次取代。各线日均客流无运营方公开年度数据，仅有单日分线数据（2025-12-31：1号线83.30万、5号线76.17万、2号线66.90万等；2024-12-31：5号线74.66万、1号线73.89万、2号线63.96万等），不可作日均。车站无年度日均排名公开，仅单日进站量前三（2025-12-31：郑州东站16.73万、二七广场7.99万、郑州火车站7.46万；2024-12-31：二七广场11.81万、郑州东站9.10万、东风路8.13万）。 【2025更新】口径：CAMET表4全制式82332.77万人次/日均225.57万人次（原文数），表5地铁口径相同（无有轨电车差额）。Railway Gazette检索摘要2025年823.3百万与之吻合，但该页本次未打开（仅摘要），不列入sources。郑州地铁运营方2025年全年总结未检索到（博客称日均224万，仅检索摘要且来源弱，未采用）。峰值：2025-12-31的456.89万仍为最高，2026年检索未见更高单日，故不更新。分线日均：CAMET未公布各线2025日均，2025-12-31单日分线值（见SOURCES.md）为单日非日均，未编码。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 225.57,
   "key": "zz",
   "lines": [],
   "peakDayDate": "2025-12-31",
   "peakDayWan": 456.89,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科《郑州地铁》（信息框，2024年数据引交通运输部2025-01-15）",
     "supports": "annualYi, dailyAvgWan",
     "url": "https://zh.wikipedia.org/wiki/%E9%83%91%E5%B7%9E%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-28",
     "name": "新浪财经《456.89万人次！郑州地铁线网日客运量再创新高》（2026-01-01，郑州地铁数据）",
     "supports": "peakDayWan, peakDayDate（单日分线/进站量见sources.md）",
     "url": "https://finance.sina.cn/2026-01-01/detail-inheumpv3121354.d.html?vt=4"
    },
    {
     "accessed": "2026-11-28",
     "name": "河南新浪转大象新闻《427.95万人次！郑州地铁线网单日客运量再创历史新高》（2025-01-02，引郑州地铁）",
     "supports": "conflicts（2024-12-31单日纪录，已被取代）",
     "url": "https://henan.sina.cn/news/z/2025-01-02/detail-inecprkc0708545.d.html?oid=3821722782466214&vt=4"
    },
    {
     "accessed": "2026-11-29",
     "name": "CAMET《城市轨道交通2025年度统计和分析报告》（2026-03-31）表4",
     "supports": "郑州2025全制式客运量82332.77万人次、日均225.57万人次；车站最高日乘降量郑州东站42.07万人次（2025-12-31）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 15.613878,
   "busiestStations": [
    {
     "dailyWan": 44.85,
     "period": "2025年车站最高日乘降量（2025-05-02，CAMET表4，乘降量口径，非全年日均）",
     "station": "钟楼"
    }
   ],
   "city": "西安",
   "conflicts": "2024年年客运量：Railway Gazette为1406.4百万人次（14.064亿），英文维基为13.99亿（其引注[1]实为2021年成绩单，引注已失效，未采用）。2025-12-31单日最高：新京报/英文维基为623.8万，中文维基信息框为622.9万。2024年单日纪录为553.9万（2024-12-31）。日均384.26万由年客运量140640万÷366推算。 【2025更新】2025年客运量156138.78万人次（=15.613878亿）、日均427.78万人次（CAMET表4全制式口径明示，与÷365自洽）；RGI年表2025年1561.4百万人次（舍入一致）。口径冲突：中文维基信息框记2025年15.24亿乘次/日均417.56万（注：含西户线、不含西安云巴；信息框无可见引注），比CAMET全制式低约2.4%，差额与CAMET表5全制式−大运能1140.63万（市域快轨西户线+云巴导轨式胶轮+电子导向胶轮）量级相符，疑维基口径不含云巴等低运能制式；按flow.json来源优先级采用CAMET全制式。峰值：现行623.8万（2025-12-31）未发现更新纪录（中文维基信息框记622.9万同日，差0.9万，flow.json已记录此冲突）；2026年未检索到更高单日官方报道（CAMET 2026年五一通报检索摘要记西安大运能6日日均474.87万，原文未打开，量级低于纪录）。分线日均：CAMET仅公布客运强度（西安地铁2号线2.65万人次/公里·日），无逐线日均表，lines2025留空；CAMET表4线路最高日客运量126.23万为单线单日值、未注明线路名，非日均。车站44.85万为单日最高乘降量，非日均，且乘降口径与flow.json既有车站客运量口径不同。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 427.78,
   "key": "xa",
   "lines": [],
   "peakDayDate": "2025-12-31",
   "peakDayWan": 623.8,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "Railway Gazette International — Xian Metro (XAM) Traffic表",
     "supports": "annualYi",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china-organisations/xian-metro-xam/"
    },
    {
     "accessed": "2026-11-28",
     "name": "新京报（新浪财经转载）《跨年夜我国多地轨道交通单日客运量创历史新高》2026-01-01",
     "supports": "peakDayWan, peakDayDate",
     "url": "https://finance.sina.cn/2026-01-01/detail-inhevhtm2797685.d.html"
    },
    {
     "accessed": "2026-11-28",
     "name": "英文维基百科 Xi'an Metro（信息框：2025-12-31峰值6.238百万）",
     "supports": "peakDayWan, peakDayDate",
     "url": "https://en.wikipedia.org/wiki/Xi%27an_Metro"
    },
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科 西安地铁（正文：2024-12-31达553.9万；信息框2025年数据）",
     "supports": "conflicts",
     "url": "https://zh.wikipedia.org/wiki/%E8%A5%BF%E5%AE%89%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》（协会信息2026年第3期，总第78期，2026-03-31）表3/表4/表5",
     "supports": "annualYi2025, dailyAvgWan2025, busiestStations2025（钟楼44.85万，2025-05-02）, conflicts（表5大运能154998.15万、2号线客运强度2.65、线路最高日126.23万）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "Railway Gazette International — Xian Metro (XAM)（Traffic表：2025年1561.4百万人次）",
     "supports": "annualYi2025（交叉核对）",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china-organisations/xian-metro-xam/"
    },
    {
     "accessed": "2026-11-29",
     "name": "中文维基百科「西安地铁」（信息框：2025年15.24亿乘次、日均417.56万、最高622.9万（2025-12-31），注含西户线不含西安云巴）",
     "supports": "conflicts（15.24亿/417.56万另一口径；峰值622.9万）",
     "url": "https://zh.wikipedia.org/wiki/%E8%A5%BF%E5%AE%89%E5%9C%B0%E9%93%81"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 6.960674,
   "busiestStations": [
    {
     "dailyWan": 15.3,
     "period": "2024-12-31单日",
     "station": "乐桥"
    },
    {
     "dailyWan": 15.1,
     "period": "2024-12-31单日",
     "station": "东方之门"
    },
    {
     "dailyWan": 12.3,
     "period": "2024-12-31单日",
     "station": "星海广场"
    }
   ],
   "city": "苏州",
   "conflicts": "2024年年客运量：中文维基引交通运输部《2024年城市轨道交通运营数据速报》为6.03亿（日均165.23万与之配套），Railway Gazette为637.9百万（6.379亿），口径不同（疑含昆山段/有轨电车差异），采用交通运输部口径。中文维基正文旧纪录307.4万（2024-10-02）已被2024-12-31的347.63万取代。 【2025更新】2025年客运量69606.74万人次（=6.960674亿）、日均190.70万人次（CAMET表4全制式口径明示，与÷365自洽）；RGI年表2025年696.1百万人次（舍入一致）。口径冲突：英文维基引运营方2026-02-13「数说2025」记日均193.5万/全年约7.00亿（运营方原文未打开），比CAMET高约1.5%，疑统计范围/舍入差异（CAMET表5大运能64701.37万，全制式−大运能4905.37万为市域快轨/有轨电车/电子导向等）；交通运输部2025速报苏州城别值未直接取得（速报原文页未打开）。按flow.json来源优先级采用CAMET全制式。峰值：现行347.63万（2024-12-31）未发现更新纪录——检索摘要（中共江苏省委新闻网转载，原文未打开核实）称2025-12-31跨年夜运送311.53万人次，低于纪录；2026年未检索到更高单日官方报道（CAMET 2026年五一通报检索摘要记苏州大运能6日日均253.29万，原文未打开，量级低于纪录）。分线日均：无2025年官方分线日均。车站：未找到运营方公布的2025年车站单日客运量（flow.json既有乐桥15.3/东方之门15.1/星海广场12.3为2024-12-31单日客运量）；CAMET表4东方之门30.79万为2025-05-02单日最高乘降量，乘降口径与客运量口径不同、不可直接比较。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 190.7,
   "key": "su",
   "lines": [],
   "peakDayDate": "2024-12-31",
   "peakDayWan": 347.63,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科 苏州地铁（信息框：日均165.23万、年6.03亿、最高347.63万；年客运量引交通运输部2025-01-15）",
     "supports": "dailyAvgWan, annualYi, peakDayWan, peakDayDate",
     "url": "https://zh.wikipedia.org/wiki/%E8%8B%8F%E5%B7%9E%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-28",
     "name": "新华日报·交汇点（新浪财经转载）《苏州347.6万人次！江苏多地地铁单日客流再刷新》2025-01-01",
     "supports": "peakDayWan, peakDayDate, busiestStations",
     "url": "https://finance.sina.cn/2025-01-01/detail-inecmwyx1603048.d.html?cre=tianyi&mod=wlocal&loc=15&r=0&rfunc=92&tj=cxvertical_wlocal&tr=1047&pos=341"
    },
    {
     "accessed": "2026-11-28",
     "name": "Railway Gazette International — Suzhou Rail Transit Traffic表",
     "supports": "conflicts",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china/suzhou-rail-transit-srt/"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》（协会信息2026年第3期，总第78期，2026-03-31）表3/表4/表5",
     "supports": "annualYi2025, dailyAvgWan2025, busiestStations2025（东方之门30.79万，2025-05-02）, conflicts（表5大运能64701.37万）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "Railway Gazette International — Suzhou Rail Transit (SRT)（Traffic表：2025年696.1百万人次）",
     "supports": "annualYi2025（交叉核对）",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china/suzhou-rail-transit-srt/"
    },
    {
     "accessed": "2026-11-29",
     "name": "英文维基百科 Suzhou Metro（信息框：2025年日均1.935百万、全年700百万，引运营方2026-02-13「跳动的数字里，藏着苏州地铁与你的365天」数说2025，原文未打开）",
     "supports": "conflicts（193.5万/约7.00亿另一口径）",
     "url": "https://en.wikipedia.org/wiki/Suzhou_Metro"
    },
    {
     "accessed": "2026-11-29",
     "name": "中文维基百科「苏州地铁」（仍为2024年口径：日均165.23万、年6.03亿引交通运输部2025-01-15速报；最高347.63万（2024-12-31））",
     "supports": "conflicts（2024年口径现状；峰值347.63万）",
     "url": "https://zh.wikipedia.org/wiki/%E8%8B%8F%E5%B7%9E%E5%9C%B0%E9%93%81"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 5.69318,
   "busiestStations": [
    {
     "dailyWan": 35.82,
     "period": "2025年车站最高日乘降量（2025-12-31，CAMET表4，乘降量口径，非全年日均）",
     "station": "合肥南站"
    }
   ],
   "city": "合肥",
   "conflicts": "年客运量两源一致（中文维基引交通运输部5.24亿；Railway Gazette 524.43百万）。2025-12-31单日361.28万见中文维基信息框（引合肥轨道交通2026-01-01发布），论坛转载的运营方分线数据与之吻合；此前纪录335.14万（2024-12-31）仅见论坛转载，未单独采用。安徽财经网2026-11-20称单日最高突破256万，与上述纪录矛盾，疑为旧闻，未采用。 【2025更新】2025年客运量56931.80万人次（=5.69318亿）、日均155.98万人次（CAMET表4明示，与÷365自洽）；RGI年表2025年569.32百万人次（舍入一致）。合肥2025年仅地铁制式运营（CAMET表5大运能=全制式56931.80万；S1线2026-11-19才开通），无制式口径差。中文维基仍为2024年口径（143.68万/5.24亿），其历年客运量表2025行空白；交通运输部2025速报合肥城别值未直接取得（速报原文页未打开）。峰值：现行361.28万（2025-12-31）未发现更新纪录——2026年检索仅见论坛日客流帖（量级约200–250万/日，非官方来源，未采用），未检索到官方创新高报道。分线日均：无2025年官方分线日均。车站35.82万为单日最高乘降量，非日均。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 155.98,
   "key": "hf",
   "lines": [],
   "peakDayDate": "2025-12-31",
   "peakDayWan": 361.28,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科 合肥轨道交通（信息框：日均143.68万、年5.24亿[交通运输部2025-01-15]、最高361.28万[合肥轨道交通2026-01-01]）",
     "supports": "dailyAvgWan, annualYi, peakDayWan, peakDayDate",
     "url": "https://zh.wikipedia.org/wiki/%E5%90%88%E8%82%A5%E8%BD%A8%E9%81%93%E4%BA%A4%E9%80%9A"
    },
    {
     "accessed": "2026-11-28",
     "name": "Railway Gazette International — Hefei Metro Traffic表",
     "supports": "annualYi",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china-organisations/hefei-metro/"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》（协会信息2026年第3期，总第78期，2026-03-31）表3/表4/表5",
     "supports": "annualYi2025, dailyAvgWan2025, busiestStations2025（合肥南站35.82万，2025-12-31）, conflicts（表5大运能=全制式）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "Railway Gazette International — Hefei Metro（Traffic表：2025年569.32百万人次）",
     "supports": "annualYi2025（交叉核对）",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china-organisations/hefei-metro/"
    },
    {
     "accessed": "2026-11-29",
     "name": "中文维基百科「合肥轨道交通」（仍为2024年口径：日均143.68万、年5.24亿引交通运输部2025-01-15速报；最高361.28万（2025-12-31）引合肥轨道交通2026-01-01发布；历年表2025行空白）",
     "supports": "conflicts（2024年口径现状；峰值361.28万）",
     "url": "https://zh.wikipedia.org/wiki/%E5%90%88%E8%82%A5%E8%BD%A8%E9%81%93%E4%BA%A4%E9%80%9A"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 1.337571,
   "busiestStations": [
    {
     "dailyWan": 12.65,
     "period": "2025年车站最高日乘降量（2025-12-31，CAMET表4，乘降量口径，非全年日均）",
     "station": "八涧堡"
    }
   ],
   "city": "济南",
   "conflicts": "无重大冲突。中文维基运量数据表：2024年年客运量11639.9万人次（1.16399亿，取1.16）、日均31.80万人次，来源为交通运输部《2024年城市轨道交通运营数据速报》（中国交通企业管理协会转载）。2024年单日最高未见公开报道，缺。 【2025更新】2025年客运量13375.71万人次（=1.337571亿）、日均36.65万人次（CAMET表4明示，与÷365自洽）；中文维基运量数据表2025行（引交通运输部2026-01-20速报）同记13375.7万/36.65万，RGI年表2025年133.76百万人次，三源一致，无数值冲突。口径注：中文维基注明其数据不含云巴；CAMET表4济南值与之完全一致，但CAMET表6分制式明细未读到（见md缺口说明），无法确认CAMET济南全制式是否含云巴客流——两源数值一致，不影响采用值。峰值：现行145.23万（2025-12-31，不含云巴）未发现更新纪录——中华网2026-11-16（引交通运输部2026年8—10月速报）仍以2025-12-31的145万为历史峰值，2026年10月日均117.2万为月度日均非单日峰值；6号线西段截至2026-11-16尚未开通（年底开通在即）。分线日均：无2025年官方分线日均。车站12.65万为单日最高乘降量，非日均。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 36.65,
   "key": "jn",
   "lines": [],
   "peakDayDate": "2025-12-31",
   "peakDayWan": 145.23,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科 济南轨道交通（运量数据表及信息框：最高145.23万，2025-12-31）",
     "supports": "dailyAvgWan, annualYi, peakDayWan, peakDayDate",
     "url": "https://zh.wikipedia.org/wiki/%E6%B5%8E%E5%8D%97%E8%BD%A8%E9%81%93%E4%BA%A4%E9%80%9A"
    },
    {
     "accessed": "2026-11-28",
     "name": "济南市人民政府国有资产监督管理委员会《145万人次！济南地铁高速发展背后的转型逻辑》",
     "supports": "peakDayWan, peakDayDate",
     "url": "https://jngzw.jinan.gov.cn/col/col25610/art/2026/art_3418d59af8754a088694447506ee72dc.html"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》（协会信息2026年第3期，总第78期，2026-03-31）表3/表4",
     "supports": "annualYi2025, dailyAvgWan2025, busiestStations2025（八涧堡12.65万，2025-12-31）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "Railway Gazette International — Jinan Metro（Traffic表：2025年133.76百万人次）",
     "supports": "annualYi2025（交叉核对）",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china/jinan-metro/"
    },
    {
     "accessed": "2026-11-29",
     "name": "中文维基百科「济南轨道交通」（运量数据表2025行：年客运量13375.7万、日均36.65万，引交通运输部2026-01-20速报；注数据不含云巴；最高145.23万（2025-12-31））",
     "supports": "annualYi2025, dailyAvgWan2025（交叉核对）, conflicts（不含云巴注；峰值145.23万）",
     "url": "https://zh.wikipedia.org/wiki/%E6%B5%8E%E5%8D%97%E8%BD%A8%E9%81%93%E4%BA%A4%E9%80%9A"
    },
    {
     "accessed": "2026-11-29",
     "name": "中华网山东频道2026-11-16《连续3月两项指标进入全国前20，济南轨道交通客流大步迈入「常态高位」》（来源：天下泉城，引交通运输部2026年8—10月城市轨道交通运营数据速报）",
     "supports": "conflicts（峰值旁证：2026-11-16仍以2025-12-31的145万为历史峰值；2026年10月日均117.2万为月度日均）",
     "url": "https://sd.china.com/dsyw/20000932/20261116/26028766.html"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 10.178981,
   "busiestStations": [
    {
     "dailyWan": 31.74,
     "period": "2025-05-01单日",
     "station": "五一广场"
    },
    {
     "dailyWan": 26.19,
     "period": "2025-05-01单日",
     "station": "万家丽广场"
    },
    {
     "dailyWan": 21.56,
     "period": "2025-05-01单日",
     "station": "长沙火车南站"
    }
   ],
   "city": "长沙",
   "conflicts": "2024年年客运量：中文维基引交通运输部为10.27亿，Railway Gazette为1031.6百万（10.316亿），小幅口径差，采用交通运输部口径。2024年单日纪录397.71万（2024-12-31，三湘都市报引长沙地铁），已被2025-12-31的467.5万取代。最忙车站为2025-05-01单日数据，非年日均。 【2025更新】2025年客运量101789.81万人次（=10.178981亿）、日均278.88万人次（CAMET表4全制式口径明示，与÷365自洽）；RGI年表2025年1017.9百万人次（舍入一致）。长沙2025年无新线开通（2号线西延二期2026-09-04开通），2025年总量略低于2024年交通运输部口径10.27亿。CAMET表5大运能101581.62万，全制式−大运能208.19万为磁浮+云巴。其他口径：LH Ratings报告检索摘要称日均280万/最高日468.1万（原文未打开，疑含磁浮口径），仅记录不采用；中文维基仍为2024年口径（280.57万/10.27亿）。峰值：现行467.5万（2025-12-31）未发现更新纪录——CAMET 2026年五一通报检索摘要记长沙大运能6日日均379.86万（原文未打开），量级低于纪录。分线日均：CAMET仅公布客运强度（长沙地铁2号线2.57万人次/公里·日），无逐线日均表，lines2025留空。车站：未找到运营方公布的2025年车站单日客运量（flow.json既有五一广场31.74/万家丽广场26.19/长沙火车南站21.56为2025-05-01单日客运量）；CAMET表4五一广场58.12万为2025-05-02单日最高乘降量，乘降口径与客运量口径不同（比值约1.83），不可直接比较。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 278.88,
   "key": "cs",
   "lines": [],
   "peakDayDate": "2025-12-31",
   "peakDayWan": 467.5,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科 长沙地铁（信息框：日均280.57万、年10.27亿[交通运输部2025-01-15]、最高467.5万）",
     "supports": "dailyAvgWan, annualYi, peakDayWan, peakDayDate",
     "url": "https://zh.wikipedia.org/wiki/%E9%95%BF%E6%B2%99%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-28",
     "name": "新京报（新浪财经转载）《跨年夜我国多地轨道交通单日客运量创历史新高》2026-01-01",
     "supports": "peakDayWan, peakDayDate",
     "url": "https://finance.sina.cn/2026-01-01/detail-inhevhtm2797685.d.html"
    },
    {
     "accessed": "2026-11-28",
     "name": "三湘都市报 2025-04-06 A2版（引长沙地铁：2024-12-31达397.71万）",
     "supports": "conflicts",
     "url": "https://epaper.voc.com.cn/sxdsb//images/2025-04/06/A2/20250406A2_pdf.pdf"
    },
    {
     "accessed": "2026-11-28",
     "name": "长沙晚报（湖南在线转载）《407.7万人次！长沙地铁客流创新高》2025-05-02（引长沙地铁车站排名）",
     "supports": "busiestStations",
     "url": "https://hunan.voc.com.cn/mobile/news/202505/29334887.html"
    },
    {
     "accessed": "2026-11-28",
     "name": "Railway Gazette International — Changsha Metro Group Traffic表",
     "supports": "conflicts",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china-organisations/changsha-metro-group-csm/"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》（协会信息2026年第3期，总第78期，2026-03-31）表3/表4/表5",
     "supports": "annualYi2025, dailyAvgWan2025, busiestStations2025（五一广场58.12万，2025-05-02）, conflicts（表5大运能101581.62万、2号线客运强度2.57）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "Railway Gazette International — Changsha Metro Group (CSM)（Traffic表：2025年1017.9百万人次）",
     "supports": "annualYi2025（交叉核对）",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china-organisations/changsha-metro-group-csm/"
    },
    {
     "accessed": "2026-11-29",
     "name": "中文维基百科「长沙地铁」（仍为2024年口径：日均280.57万、年10.27亿引交通运输部2025-01-15速报；最高467.5万（2025-12-31））",
     "supports": "conflicts（2024年口径现状；峰值467.5万）",
     "url": "https://zh.wikipedia.org/wiki/%E9%95%BF%E6%B2%99%E5%9C%B0%E9%93%81"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 3.207182,
   "busiestStations": [
    {
     "dailyWan": 18.65,
     "period": "2025年车站最高日乘降量（2025-12-31，CAMET表4，乘降量口径，非全年日均）",
     "station": "东街口"
    }
   ],
   "city": "福州",
   "conflicts": "2024年年客运量仅Railway Gazette给出305.7百万（3.057亿，取3.06），未找到中文权威来源，日均83.52万由30570万÷366推算。2025年口径冲突：中文维基引交通运输部为3.15亿（不含滨海快线，日均86.29万），Railway Gazette为320.7百万。2024年单日最高未见公开报道，缺。2026-05-01的189.35万为免费乘车期间数据。 【2025更新】2025年客运量32071.82万人次（=3.207182亿）、日均87.87万人次（CAMET表4全制式口径明示，与÷365自洽）；RGI年表2025年320.7百万人次（舍入一致）。口径冲突：中文维基（引交通运输部2026-01-20速报）记2025年3.15亿/日均86.29万，与CAMET表5大运能31496.27万吻合，即不含滨海快线（市域快轨，2025-09-29开通，CAMET全制式−大运能575.55万）；按flow.json来源优先级采用CAMET全制式（含滨海快线）。峰值：现行189.35万（2026-05-01）未发现更新纪录——检索摘要称2026-05-02为183.83万（福州晚报）、2025-12-31为148.06万（福州日报），均未打开原文；2026年国庆报道为日均口径（超174万）非单日峰值。分线日均：无2025年官方分线日均。车站18.65万为单日最高乘降量，非日均。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 87.87,
   "key": "fz",
   "lines": [],
   "peakDayDate": "2026-05-01",
   "peakDayWan": 189.35,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "Railway Gazette International — Fuzhou Metro Traffic表",
     "supports": "annualYi",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china/fuzhou-metro-fzm/"
    },
    {
     "accessed": "2026-11-28",
     "name": "中新网（新浪财经转载）《福州地铁客流连创新高》2026-05-03（引福建省交通运输厅）",
     "supports": "peakDayWan, peakDayDate",
     "url": "https://finance.sina.cn/2026-05-03/detail-inhwqvrp0949956.d.html"
    },
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科 福州地铁（信息框：2025年日均86.29万、年3.15亿不含滨海快线、最高189.35万）",
     "supports": "peakDayWan, peakDayDate, conflicts",
     "url": "https://zh.wikipedia.org/wiki/%E7%A6%8F%E5%B7%9E%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》（协会信息2026年第3期，总第78期，2026-03-31）表3/表4/表5",
     "supports": "annualYi2025, dailyAvgWan2025, busiestStations2025（东街口18.65万，2025-12-31）, conflicts（表5大运能31496.27万）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "Railway Gazette International — Fuzhou Metro (FZM)（Traffic表：2025年320.7百万人次）",
     "supports": "annualYi2025（交叉核对）",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china/fuzhou-metro-fzm/"
    },
    {
     "accessed": "2026-11-29",
     "name": "中文维基百科「福州地铁」（2025年日均86.29万、年3.15亿，引交通运输部2026-01-20速报；最高189.35万（2026-05-01））",
     "supports": "conflicts（3.15亿/86.29万另一口径；峰值189.35万）",
     "url": "https://zh.wikipedia.org/wiki/%E7%A6%8F%E5%B7%9E%E5%9C%B0%E9%93%81"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 2.986,
   "busiestStations": [],
   "city": "昆明",
   "conflicts": "单日峰值：维基百科（引交通运输部2025-01-15速报）记126.04万乘次（2023-12-31）；新浪新闻检索摘要（原文页429未能打开）称2025-12-31线网客运量146.16万人次创历史最高（昆明市公共交通集团数据）——未打开原文核实，不采用，待核实后更新。日均：84.22万（维基/交通运输部口径）与RGI年总量307.4百万人次÷366≈83.99万有约0.2万差异，属统计口径/舍入差异，采用来源明示值84.22万。 【2025更新】昆明市统计公报为约数（约2.99亿/日均约81.8万）；CAMET表4精确值29855.46万人次（2.9855亿）/日均81.80万，RGI 298.6m一致。采用CAMET/RGI精确值2.986亿，公报约数互证。峰值：原126.04万（2023-12-31）已被2025-12-31的146.16万超越（昆明日报/掌上春城引昆明市公共交通集团，称创历史最高纪录，已打开核实）。无2025分线/分站年均数据。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 81.8,
   "key": "km",
   "lines": [],
   "peakDayDate": "2025-12-31",
   "peakDayWan": 146.16,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科「昆明地铁」（全年/日均引交通运输部2025-01-15速报）",
     "supports": "annualYi, dailyAvgWan, peakDayWan",
     "url": "https://zh.wikipedia.org/wiki/%E6%98%86%E6%98%8E%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-28",
     "name": "Railway Gazette International — Kunming Rail Transit (Traffic表：2024年307.4百万人次)",
     "supports": "annualYi（交叉核对）",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china-organisations/kunming-rail-transit-kmrt/"
    },
    {
     "accessed": "2026-11-29",
     "name": "昆明市人民政府《2025年昆明市国民经济和社会发展统计公报》",
     "supports": "2025全年线网累计客运量约2.99亿人次、日均约81.8万人次（地铁数据来自昆明轨道交通集团）",
     "url": "https://www.km.gov.cn/c/2026-05-22/5108870.shtml"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》（协会信息2026年第3期/总第78期）表4",
     "supports": "昆明客运量29855.46万人次、日均81.80万人次；车站最高日乘降量21.29万（东风广场，2025/12/31）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "新浪新闻/昆明日报掌上春城（引昆明市公共交通集团）",
     "supports": "2025年12月31日昆明轨道交通线网客运量146.16万人次，创历史最高纪录",
     "url": "https://k.sina.cn/article_5116298586_130f4855a02001fpwm.html?from=news&subch=onews"
    },
    {
     "accessed": "2026-11-29",
     "name": "Railway Gazette International — Kunming Rail Transit (KMRT) Traffic表",
     "supports": "2025年客运量298.6m，与CAMET/公报互证",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china-organisations/kunming-rail-transit-kmrt/"
    },
    {
     "accessed": "2026-11-29",
     "name": "中文维基百科 昆明地铁（交叉核对）",
     "supports": "旧峰值126.04万（2023-12-31）来源为交通运输部2025-01-15速报（2024数据），已被2025峰值超越",
     "url": "https://zh.wikipedia.org/wiki/%E6%98%86%E6%98%8E%E5%9C%B0%E9%93%81"
    }
   ]
  },
  {
   "annualYear": 2025,
   "annualYi": 4.317,
   "busiestStations": [
    {
     "dailyWan": 44.75,
     "period": "2024-10-01",
     "station": "地铁大厦"
    },
    {
     "dailyWan": 22.7,
     "period": "2025-10-01",
     "station": "地铁大厦"
    },
    {
     "dailyWan": 20.81,
     "period": "2025-10-01",
     "station": "八一广场"
    },
    {
     "dailyWan": 17.77,
     "period": "2025-10-01",
     "station": "八一馆"
    },
    {
     "dailyWan": 15.25,
     "period": "2025-10-01",
     "station": "秋水广场"
    },
    {
     "dailyWan": 14.89,
     "period": "2025-10-01",
     "station": "万寿宫"
    }
   ],
   "city": "南昌",
   "conflicts": "日均：维基年度表119.93万人次（2024年，43895.36万人次÷366）与江西日报等报道「日均客流超120万人次」为舍入表述差异，采用精确值119.93万。单日峰值：维基单日客流表记269.96万乘次（2025-10-01，各线1号线115.41/2号线64.24/3号线49.45/4号线40.87万）；微博检索摘要另有「272.84万人次」及不同分线数值（1号线109.16/2号线77.61/3号线43.23/4号线42.84万），摘要未标明年份、原文未打开，可能为2026-10-01数据，不采用。车站44.75万为2024年「车站最高日乘降量」（地铁大厦，2024-10-01），与2025-10-01车站客流表数值口径/日期不同，period已分别标注单日日期，均非全年日均。 【2025更新】南昌地铁客流表2025行：年客运量43167.2万（CAMET表4为43167.15万，一致）、日均118.27万。分线表2025行四线日均合计118.27万与线网日均一致，但分线年客运量合计43059.38万与线网43167.2万差107.82万；3号线年7800万/365=21.37万与表列日均21.67万不符（7800/360=21.67），按表列值记录并标注。车站表2025-10-01地铁大厦22.70万与年度表同日车站最高日乘降量47.20万口径不同（乘降量含进出站），busiestStations采用车站表客运量口径。峰值269.96万（2025-10-01）已是现值，无更新记录。南昌日报2026-04-03报道（仅搜索摘要，未打开）称2025日均约118.27万、1号线43.42/2号线31.19，与表值一致，未作为已核实来源计入。",
   "dailyAvgDerived": false,
   "dailyAvgPeriod": "2025年",
   "dailyAvgWan": 118.27,
   "key": "nc",
   "lines": [
    {
     "dailyAvgWan": 43.42,
     "line": "1号线",
     "period": "2025全年日均"
    },
    {
     "dailyAvgWan": 31.19,
     "line": "2号线",
     "period": "2025全年日均"
    },
    {
     "dailyAvgWan": 21.67,
     "line": "3号线",
     "period": "2025全年日均"
    },
    {
     "dailyAvgWan": 21.99,
     "line": "4号线",
     "period": "2025全年日均"
    }
   ],
   "peakDayDate": "2025-10-01",
   "peakDayWan": 269.96,
   "sources": [
    {
     "accessed": "2026-11-28",
     "name": "中文维基百科「南昌地铁」客流章节（年度线网客流表、年度分线客流表、单日客流表、车站客流表；全年引交通运输部2025-01-15速报及CAMET）",
     "supports": "annualYi, dailyAvgWan, peakDayWan, lines, busiestStations",
     "url": "https://zh.wikipedia.org/wiki/%E5%8D%97%E6%98%8C%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-28",
     "name": "Railway Gazette International — Nanchang Rail Transit (Traffic表：2024年439.0百万人次)",
     "supports": "annualYi（交叉核对）",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china-organisations/nanchang-rail-transit-co-ltd-ncrt/"
    },
    {
     "accessed": "2026-11-29",
     "name": "中文维基百科 南昌地铁 客流章节（年度线网客流表/年度分线客流表/车站客流表，源自运营方发布）",
     "supports": "2025行：年客运量43167.2万人次、日均118.27万；分线日均1号线43.42/2号线31.19/3号线21.67/4号线21.99；2025-10-01五站单日客运量",
     "url": "https://zh.wikipedia.org/wiki/%E5%8D%97%E6%98%8C%E5%9C%B0%E9%93%81"
    },
    {
     "accessed": "2026-11-29",
     "name": "中国城市轨道交通协会《城市轨道交通2025年度统计和分析报告》表4",
     "supports": "南昌客运量43167.15万人次、日均118.27万人次；车站最高日乘降量47.20万（地铁大厦，2025/10/01）",
     "url": "https://infosharingp2-oss.camet.org.cn/resources/manual/2026/03/31/789660015317061.pdf"
    },
    {
     "accessed": "2026-11-29",
     "name": "Railway Gazette International — Nanchang Rail Transit Traffic表",
     "supports": "2025年客运量431.7m，与CAMET/维基表互证",
     "url": "https://www.railwaygazette.com/data/knowledge-hub/organisation-categories/organisation-countries/china-organisations/nanchang-rail-transit-co-ltd-ncrt/"
    }
   ]
  }
 ]
}
"""#

    static let flowDailyJSON = #"""
{
 "updated": "2026-11-29",
 "cities": {
  "sh": {
   "date": "2026-11-28",
   "dailyWan": 841,
   "source": "上海地铁shmetro微博"
  },
  "gz": {
   "date": "2026-11-28",
   "dailyWan": 1045.1,
   "source": "广州地铁微博"
  },
  "sz": {
   "date": "2026-11-28",
   "dailyWan": 920.41,
   "source": "深圳地铁微博（不含4、13号线）"
  },
  "cd": {
   "date": "2026-11-28",
   "dailyWan": 581.08,
   "source": "成都地铁运营微博（地铁+市域+有轨合计）"
  },
  "cq": {
   "date": "2026-11-28",
   "dailyWan": 422.4,
   "source": "重庆轨道交通微博"
  },
  "nj": {
   "date": "2026-11-28",
   "dailyWan": 441.41,
   "source": "南京地铁微博",
   "lines": [
    {
     "line": "1号线",
     "dailyWan": 87.07
    },
    {
     "line": "2号线",
     "dailyWan": 85.33
    },
    {
     "line": "3号线",
     "dailyWan": 60.7
    },
    {
     "line": "4号线",
     "dailyWan": 22.14
    },
    {
     "line": "5号线",
     "dailyWan": 50.47
    },
    {
     "line": "6号线",
     "dailyWan": 35.2
    },
    {
     "line": "7号线",
     "dailyWan": 31.23
    },
    {
     "line": "10号线",
     "dailyWan": 19.56
    },
    {
     "line": "S1号线",
     "dailyWan": 12.33
    },
    {
     "line": "S2号线",
     "dailyWan": 5.25
    },
    {
     "line": "S3号线",
     "dailyWan": 9.63
    },
    {
     "line": "S6号线",
     "dailyWan": 6.2
    },
    {
     "line": "S7号线",
     "dailyWan": 1.64
    },
    {
     "line": "S8号线",
     "dailyWan": 10.94
    },
    {
     "line": "S9号线",
     "dailyWan": 3.73
    }
   ]
  },
  "wh": {
   "date": "2026-11-28",
   "dailyWan": 471.18,
   "source": "武汉地铁运营微博（含换乘）"
  },
  "zz": {
   "date": "2026-11-28",
   "dailyWan": 280.44,
   "source": "郑州地铁微博",
   "lines": [
    {
     "line": "1号线",
     "dailyWan": 49.53
    },
    {
     "line": "2号线",
     "dailyWan": 40.59
    },
    {
     "line": "3号线",
     "dailyWan": 26.45
    },
    {
     "line": "4号线",
     "dailyWan": 19.03
    },
    {
     "line": "5号线",
     "dailyWan": 42.12
    },
    {
     "line": "6号线",
     "dailyWan": 14.86
    },
    {
     "line": "7号线",
     "dailyWan": 20.74
    },
    {
     "line": "8号线",
     "dailyWan": 26.32
    },
    {
     "line": "10号线",
     "dailyWan": 12.5
    },
    {
     "line": "12号线",
     "dailyWan": 6.66
    },
    {
     "line": "14号线",
     "dailyWan": 3.29
    },
    {
     "line": "郑许线",
     "dailyWan": 4.06
    },
    {
     "line": "城郊线",
     "dailyWan": 14.29
    }
   ]
  },
  "xa": {
   "date": "2026-11-28",
   "dailyWan": 425.1,
   "source": "西安地铁运营分公司微博",
   "lines": [
    {
     "line": "1号线",
     "dailyWan": 57.5
    },
    {
     "line": "2号线",
     "dailyWan": 86.2
    },
    {
     "line": "3号线",
     "dailyWan": 55
    },
    {
     "line": "4号线",
     "dailyWan": 48.1
    },
    {
     "line": "5号线",
     "dailyWan": 34.6
    },
    {
     "line": "6号线",
     "dailyWan": 48.1
    },
    {
     "line": "8号(环)线",
     "dailyWan": 54.3
    },
    {
     "line": "9号线",
     "dailyWan": 8.8
    },
    {
     "line": "10号线",
     "dailyWan": 9.2
    },
    {
     "line": "14号线",
     "dailyWan": 8.4
    },
    {
     "line": "15号线",
     "dailyWan": 12.3
    },
    {
     "line": "16号线",
     "dailyWan": 1.8
    },
    {
     "line": "西户线",
     "dailyWan": 0.8
    }
   ]
  },
  "su": {
   "date": "2026-11-28",
   "dailyWan": 233.1,
   "source": "苏州地铁微博"
  },
  "hf": {
   "date": "2026-11-28",
   "dailyWan": 230.0,
   "source": "合肥轨道交通微博",
   "lines": [
    {
     "line": "1号线",
     "dailyWan": 28.46
    },
    {
     "line": "2号线",
     "dailyWan": 49.58
    },
    {
     "line": "3号线",
     "dailyWan": 42.06
    },
    {
     "line": "4号线",
     "dailyWan": 30.86
    },
    {
     "line": "5号线",
     "dailyWan": 31.3
    },
    {
     "line": "6号线",
     "dailyWan": 24
    },
    {
     "line": "7号线",
     "dailyWan": 7.82
    },
    {
     "line": "8号线",
     "dailyWan": 13.46
    },
    {
     "line": "S1线",
     "dailyWan": 2.47
    }
   ]
  },
  "sy": {
   "date": "2026-11-28",
   "dailyWan": 187.01,
   "source": "沈阳地铁运营微博"
  },
  "bj": {
   "date": "2026-11-27",
   "dailyWan": 1148.94,
   "source": "北京轨指中心微信公众号",
   "lines": [
    {
     "line": "1-八通线",
     "dailyWan": 93.32
    },
    {
     "line": "2号线",
     "dailyWan": 59.51
    },
    {
     "line": "3号线",
     "dailyWan": 15.07
    },
    {
     "line": "4-大兴线",
     "dailyWan": 98.07
    },
    {
     "line": "5号线",
     "dailyWan": 69.2
    },
    {
     "line": "6号线",
     "dailyWan": 92.76
    },
    {
     "line": "7号线",
     "dailyWan": 52.38
    },
    {
     "line": "8号线",
     "dailyWan": 63.37
    },
    {
     "line": "9号线",
     "dailyWan": 41.62
    },
    {
     "line": "10号线",
     "dailyWan": 160.1
    },
    {
     "line": "11号线",
     "dailyWan": 0.66
    },
    {
     "line": "12号线",
     "dailyWan": 26.29
    },
    {
     "line": "13号线",
     "dailyWan": 41.22
    },
    {
     "line": "14号线",
     "dailyWan": 80.5
    },
    {
     "line": "15号线",
     "dailyWan": 38.53
    },
    {
     "line": "16号线",
     "dailyWan": 38.04
    },
    {
     "line": "17号线",
     "dailyWan": 37.62
    },
    {
     "line": "18号线",
     "dailyWan": 11.02
    },
    {
     "line": "19号线",
     "dailyWan": 23.76
    },
    {
     "line": "昌平线",
     "dailyWan": 41.29
    },
    {
     "line": "房山线",
     "dailyWan": 27.2
    },
    {
     "line": "亦庄线",
     "dailyWan": 19.73
    },
    {
     "line": "燕房线",
     "dailyWan": 3.13
    },
    {
     "line": "S1线",
     "dailyWan": 5.62
    },
    {
     "line": "亦庄T1线",
     "dailyWan": 0.17
    },
    {
     "line": "西郊线",
     "dailyWan": 1.2
    },
    {
     "line": "首都机场线",
     "dailyWan": 2.52
    },
    {
     "line": "大兴机场线",
     "dailyWan": 5.07
    }
   ]
  }
 }
}
"""#

    static let reservedJSON = #"""
[{"lines": "1号线-八通线/7号线", "station": "花庄", "reserved": "S6", "location": "站厅南侧（对称接口）", "status": "预留中，等待新线路接入"}, {"lines": "3号线", "station": "朝阳站", "reserved": "M20（R4）", "location": "3号线站台北侧（蓝色卷帘门）\n3号线站厅北侧（空白区域）", "status": "预留中，等待新线路接入"}, {"lines": "3号线", "station": "东坝北", "reserved": "L4", "location": "3/12号线站厅南侧 预留空白区", "status": "预留中，等待新线路接入"}, {"lines": "4号线", "station": "西四", "reserved": "M6/M3", "location": "4号线站台中部（中间三角房）\n4号线站厅中部（钢卷帘门）", "status": "可能预留废弃"}, {"lines": "6号线", "station": "田村", "reserved": "M3", "location": "6号线站台中部（节点楼梯）\n6号线站厅中部（台阶）", "status": "预留中，等待新线路"}, {"lines": "6号线", "station": "东四", "reserved": "中国美术馆-东四 3-5-6-8枢纽", "location": "6号线站厅西侧（深入接口）", "status": "规划变动，预留废弃"}, {"lines": "6号线", "station": "运河商务区", "reserved": "M18", "location": "6号线站台南侧（节点楼梯）\n6号线站厅南侧（对称接口）", "status": "改造中，已经接入22号线"}, {"lines": "6号线", "station": "通运门", "reserved": "S6", "location": "6号线站台（节点楼梯）\n6号线站厅（对称接口）", "status": "预留中，后续未知"}, {"lines": "7号线", "station": "大郊亭", "reserved": "M28", "location": "7号线站厅", "status": "改造中，已经接入28号线"}, {"lines": "7号线", "station": "万盛西", "reserved": "S6", "location": "7号线站厅南侧", "status": "预留中，等待新线路接入"}, {"lines": "8号线", "station": "奥林匹克森林公园", "reserved": "快速公交（BRT）", "location": "8号线站台（北侧）\n8号线站厅/15号线G口\n（入口通道按换乘站规模设计，预留了扩展空间）", "status": "规划变动，预留废弃"}, {"lines": "8号线", "station": "中国美术馆", "reserved": "中国美术馆-东四 3-5-6-8枢纽", "location": "8号线站厅北侧，站厅东北侧呈斜面 下面可活动\n（内部有一钢质卷帘门）", "status": "规划变动，预留废弃"}, {"lines": "8号线", "station": "天桥", "reserved": "M20（R4）", "location": "8号线站厅", "status": "预留中，等待新线路接入"}, {"lines": "9号线", "station": "六里桥东", "reserved": "M11", "location": "7号线站厅北侧卷帘门", "status": "规划变动，预留废弃"}, {"lines": "9号线", "station": "白堆子", "reserved": "M3", "location": "9号线站台南侧（卷帘门），直梯预留B2层\n9号线站厅", "status": "预留可能需要做些调整，启用需改造"}, {"lines": "10号线", "station": "西钓鱼台", "reserved": "M3", "location": "10号线站台北侧（铁门）\n10号线站厅北侧（预留）", "status": "预留中，等待新线路接入"}, {"lines": "10号线", "station": "安贞门", "reserved": "8-10联络线", "location": "10号线站台", "status": "联络线，偶尔使用"}, {"lines": "10号线", "station": "劲松", "reserved": "M7", "location": "10号线站厅中部（结构性）", "status": "规划变动，预留废弃"}, {"lines": "10号线", "station": "潘家园", "reserved": "M11", "location": "10号线站台北侧（节点）\n10号线站厅北侧（预留空间）", "status": "预留中，等待新线路\n（是否可以启用或者改造未知）"}, {"lines": "14号线", "station": "高家园", "reserved": null, "location": null, "status": "预留车站，等待周边拆迁"}, {"lines": "14号线", "station": "红庙", "reserved": "M22/20（R4）", "location": "14号线站台中部（准节点）", "status": "优化中，已经接入22号线\n持续预留20（R4）号线"}, {"lines": "15号线", "station": "顺义", "reserved": "S6", "location": "15号线站厅中部，共同站厅（南侧，北侧）\n15号线进站通道，两线共用，直梯预留B3层", "status": "预留中，等待新线路"}, {"lines": "4/16号线", "station": "西苑", "reserved": "M15", "location": "16-4换乘通道中部空白区（西北/东南侧）", "status": "预留中，等待新线路"}, {"lines": "14/16号线", "station": "丽泽商务区", "reserved": "大兴机场线/M11/房山线（北延）", "location": "14/16号线站厅/16号线站台", "status": "预留中，等待新线路\n（是否可以启用或者改造未知）"}, {"lines": "17号线", "station": "天通苑东", "reserved": "M17支", "location": "17号线轨道", "status": "预留中，等待新线路"}, {"lines": "17号线", "station": "潘家园西", "reserved": "M11", "location": "17号线叠落式站厅北侧，上下两层（预留空间）", "status": "预留中，等待新线路"}, {"lines": "5号线", "station": "张自忠路", "reserved": "M3", "location": "站厅东侧蓝色卷帘门 预留接口", "status": "预留中，等待新线路接入"}, {"lines": "18号线", "station": "龙泽西站", "reserved": "M19", "location": "站厅中部墙", "status": "预留中，等待新线路接入"}, {"lines": "13号线/昌平线", "station": "清河站", "reserved": "M19支线", "location": "站厅", "status": "预留中，等待新线路接入"}, {"lines": "昌平线", "station": "清河小营桥", "reserved": "M19支线", "location": "对侧站台", "status": "预留中，等待新线路接入"}, {"city": "sh", "lines": "1号线", "station": "新客站（上海火车站）", "reserved": "铁路东出站通道便捷换乘", "location": "站厅与铁路出站通道衔接处", "status": "已废弃（因铁路检票口位移至出站通道外，预留接口未启用）"}, {"city": "sh", "lines": "1号线", "station": "上海南站", "reserved": "原L1线（15号线前身）", "location": "1号线与3号线站台之间，H型换乘预留站台", "status": "已废弃（预留按4C编组设计，后15号线改为6A编组；且站台与1号线站厅同层，使用会分割站厅。15号线最终另建车站，通道换乘）"}, {"city": "sh", "lines": "1号线", "station": "徐家汇", "reserved": "早期规划线路穿越及换乘", "location": "西南楼梯间", "status": "未实施"}, {"city": "sh", "lines": "1号线", "station": "黄陂南路", "reserved": "未明确（预留出入口）", "location": "车站南侧", "status": "已废弃（周边建筑拆除重建，预留出口上方现为新天地广场）"}, {"city": "sh", "lines": "2号线", "station": "浦东机场", "reserved": "远期延伸", "location": "下行方向", "status": "预留中（延伸条件保留）"}, {"city": "sh", "lines": "3号线", "station": "虹口足球场", "reserved": "原16号线（RML规划L2线）", "location": "3号线站厅层下方高架二层线位空间", "status": "已废弃（原规划终点站及折返线，后规划调整，空间改为他用/商铺）"}, {"city": "sh", "lines": "3号线", "station": "上海火车站", "reserved": "3/4号线分离计划", "location": "车站北侧空地", "status": "预留结构荒废（分离工程曾推进，预留空间未按原计划启用）"}, {"city": "sh", "lines": "4号线", "station": "上海体育场", "reserved": "原11号线", "location": "节点换乘楼梯", "status": "已废弃"}, {"city": "sh", "lines": "4号线", "station": "海伦路", "reserved": "10号线", "location": "内圈方向站台末端", "status": "预留换乘通道"}, {"city": "sh", "lines": "4号线", "station": "蓝村路", "reserved": "6号线", "location": "站台高架桩基（较粗柱体为预留结构）", "status": "预留中（结构可见）"}, {"city": "sh", "lines": "4号线", "station": "大木桥路 / 大连路 / 浦东大道", "reserved": "12号线等后续线路", "location": "站台节点", "status": "部分预留结构已实施，换乘方式后续有所调整"}, {"city": "sh", "lines": "5号线", "station": "平庄公路", "reserved": "5号线南延伸待建站", "location": "预留站址，紧邻规划沪乍杭高铁奉贤站", "status": "预留中，站体尚未开工，仅有轨道部分预留"}, {"city": "sh", "lines": "5号线", "station": "贵都路 / 灯塔路（及部分老线段、南延预留站）", "reserved": "5号线预留站", "location": "线路沿线", "status": "部分有预留突出结构，开通可能性视后续规划而定"}, {"city": "sh", "lines": "6号线", "station": "民生路", "reserved": "18号线", "location": "联络线接口及节点换乘楼梯", "status": "预留结构已实施，后按18号线方案接入"}, {"city": "sh", "lines": "6号线", "station": "上南路", "reserved": "原8号线（南北向方案）", "location": "站内预留结构", "status": "已废弃（原8号线走向调整，预留未按原方案使用）"}, {"city": "sh", "lines": "7号线", "station": "静安寺", "reserved": "14号线", "location": "站厅", "status": "预留换乘通道（待建/后续实施）"}, {"city": "sh", "lines": "7号线", "station": "祁华路", "reserved": "原15号线", "location": "车站结构预留", "status": "已废弃（15号线改道，另设锦秋路站）"}, {"city": "sh", "lines": "7号线", "station": "美兰湖", "reserved": "远期延伸", "location": "上行方向", "status": "预留延伸接口"}, {"city": "sh", "lines": "8号线", "station": "沈杜公路", "reserved": "南延伸", "location": "预留延伸接口/高架跳水台", "status": "原延伸预留后由浦江线替代，结构遗留"}, {"city": "sh", "lines": "8号线", "station": "中兴路", "reserved": "用途不明（疑似为4号线“大环”方案预留）", "location": "站层图接口", "status": "预留接口存在，原规划方案未实施"}, {"city": "sh", "lines": "9号线", "station": "马当路", "reserved": "13号线", "location": "金运路方向站台末端节点接口；站厅换乘接口", "status": "已废弃（节点接口因消防或其他原因废弃，现场可见节点遗存；实际换乘改为L型站厅换乘）"}, {"city": "sh", "lines": "9号线", "station": "佘山", "reserved": "分流侧式站台", "location": "车站", "status": "未实施"}, {"city": "sh", "lines": "9号线", "station": "泗泾—佘山区间", "reserved": "支线接轨站", "location": "区间预留一站接轨条件", "status": "是否废弃未见明确结论，预留状态存疑"}, {"city": "sh", "lines": "9号线", "station": "松江南站", "reserved": "上行方向延伸", "location": "站端", "status": "预留延伸条件"}, {"city": "sh", "lines": "9号线", "station": "杨高中路", "reserved": "原规划叠交换乘", "location": "站体", "status": "未按叠交节点实施，原因与云山路类似"}, {"city": "sh", "lines": "10号线", "station": "伊犁路", "reserved": "15号线", "location": "换乘节点", "status": "已废弃（15号线编组调整后，原预留换乘条件废弃）"}, {"city": "sh", "lines": "10号线", "station": "海伦路", "reserved": "4号线/后续可能为19号线", "location": "基隆路方向站台末端", "status": "预留换乘通道"}, {"city": "sh", "lines": "10号线", "station": "国权路", "reserved": "18号线", "location": "原预留区段", "status": "18号线北移，未在原预留区段实施"}, {"city": "sh", "lines": "11号线", "station": "曹杨路", "reserved": "14号线（同台换乘）", "location": "叠岛预留", "status": "已废弃/改造为实训基地（14号线编组由6改8，预留条件不再匹配，最终改为出站换乘）"}, {"city": "sh", "lines": "11号线", "station": "御桥", "reserved": "18号线", "location": "站台节点", "status": "部分废弃（18号线方案改变，岛式改间隔侧式，一处预留变为无障碍电梯，另一处废弃）"}, {"city": "sh", "lines": "11号线", "station": "迪士尼", "reserved": "21号线", "location": "上行方向外侧存车线，平行双岛预留", "status": "预留中，即将启用（21号线站台土建在11号线建设时已修好封存）"}, {"city": "sh", "lines": "11号线", "station": "严御路（康恒路）", "reserved": "11号线北段二期远期预留车站（整站预留）", "location": "御桥—浦三路区间", "status": "土建已完工，曾长期过站不开通；后完成改造，已开通运营。预留与24号线的换乘可能性仍在研究中"}, {"city": "sh", "lines": "12号线", "station": "顾戴路", "reserved": "原16号线 → 后调整为26号线", "location": "地下一层预留站台层（12号线在地下二层，挖深为上层预留）", "status": "原16号线预留已废弃/转移，该预留站台层后明确给26号线使用"}, {"city": "sh", "lines": "12号线", "station": "七莘路", "reserved": "远期延伸", "location": "上行方向", "status": "预留延伸条件（在建）"}, {"city": "sh", "lines": "13号线", "station": "祁连山南路", "reserved": "26号线（原16号线）", "location": "站厅换乘接口", "status": "预留中（线路编号随规划调整变更，接口保留）"}, {"city": "sh", "lines": "13号线", "station": "金运路", "reserved": "嘉闵线（原17号线）", "location": "站台节点换乘 + 站厅换乘接口", "status": "预留中"}, {"city": "sh", "lines": "13号线", "station": "张江路", "reserved": "原度假区线", "location": "站厅换乘通道", "status": "已废弃（原度假区线规划取消）；下行方向预留延伸条件仍保留"}, {"city": "sh", "lines": "14号线", "station": "龙居路", "reserved": "车站建成但长期无法开通（非站内换乘预留废弃，而是整站功能受限）", "location": "浦东大道，4805厂旁", "status": "4号口和2号风亭因动迁问题无法建设，车站仅满足过站条件，长期无法开通运营"}, {"city": "sh", "lines": "14号线", "station": "真新新村", "reserved": "原规划叠交换乘", "location": "站体", "status": "站体西移，改为通道换乘，原叠交预留未按计划实现"}, {"city": "sh", "lines": "15号线", "station": "上海南站（原L1预留）", "reserved": null, "location": null, "status": "见1号线条目。原预留站台废弃，15号线另建车站。"}, {"city": "sh", "lines": "15号线", "station": "紫竹高新区", "reserved": "23号线", "location": "站厅层预留换乘通道土建", "status": "预留中（23号线建设时序在后，先期实施换乘通道土建）"}, {"city": "sh", "lines": "15号线", "station": "丰翔路 / 罗秀路 / 古浪路", "reserved": "后续规划线路", "location": "节点/通道接口", "status": "部分由原节点换乘预留调整为通道接口或盾穿预留"}, {"city": "sh", "lines": "15号线", "station": "西闸公路", "reserved": "15号线南延伸预留车站", "location": "兰香湖南路—汇丰北路之间", "status": "预留站，地下结构框架预留，开通时间待定"}, {"city": "sh", "lines": "16号线", "station": "原16号线（RML规划中的L2线等）", "reserved": null, "location": null, "status": "原16号线（RML规划中的L2线等）的预留多处因规划变更而废弃或转移，散见于3号线虹口足球场、12号线顾戴路、13号线祁连山南路等条目。现16号线本身的站内预留记录较少。"}, {"city": "sh", "lines": "18号线", "station": "江杨南路", "reserved": "18号线二期建成但暂不开放的预留/暂缓开通站", "location": "宝山区，与19号线规划换乘", "status": "18号线站体已建成，因周边宝武钢铁地块未开发，暂不开放，列车不停站通过；预留与19号线换乘条件"}, {"city": "sh", "lines": "磁浮线", "station": "虹桥枢纽（磁浮预留站台）", "reserved": "磁浮线", "location": "虹桥枢纽", "status": "原磁浮预留站台废弃，后改造为嘉闵线、机场联络线、示范区线站台使用"}, {"city": "sy", "lines": "2号线", "station": "市府广场（人民广场）", "reserved": "7号线", "location": "地下四层为7号线站台预留，地下二层为2、7号线共用站厅。", "status": "土建预留已实施，长期闲置。2号线建设时即按2/7号线换乘站修建了完整四层地下空间，7号线三站两区间土建预埋甚至经过市发改委正式批复。但7号线至今未获批开工，预留空间招商失败，成为沈阳地铁“结构建好了却等不来线路”的典型。"}, {"city": "sy", "lines": "6号线", "station": "三好桥（工程名沈水路）", "reserved": "8号线", "location": "站内同台换乘条件的岛式叠式站台。", "status": "6号线建设时已预留同台换乘土建，8号线尚无具体建设时间表。"}, {"city": "sy", "lines": "6号线", "station": "沈阳大学", "reserved": "4号线", "location": "4号线车站东侧，B1层站厅预留换乘通道。", "status": "4号线建设时已做出部分预留，6号线车站位于4号线车站东侧，两线车站同期建设，换乘条件已在土建层面落实。"}, {"city": "sy", "lines": "6号线", "station": "6号线北端", "reserved": "二期工程衔接条件", "location": "线路北端终点鸭绿江北街站方向。", "status": "预留中。6号线一期建设时在线路北端预留二期工程衔接条件，为后续北延（对接沈北新区高铁站等方向）保留土建接口。"}, {"city": "sy", "lines": "9号线", "station": "曹仲车辆段", "reserved": "9号线二期停车库扩建空间", "location": "车辆段范围内预留空地。", "status": "预留已兑现。一期车辆段建设时即预留空地，明确服务于二期新建停车库，二期工程已按预留方案开工建设。"}, {"city": "sy", "lines": "9号线", "station": "长安桥南街", "reserved": "远期M5", "location": "9号线二期车站。", "status": "预留接口/换乘条件。9号线二期环评批复明确该站与远期M5换乘。"}, {"city": "sy", "lines": "9号线", "station": "新立堡桥", "reserved": "远期M13", "location": "9号线二期车站。", "status": "远期预留站，土建预留中。环评批复明确该站与远期M13换乘，且“预留的新立堡桥车站工程不在本次评价范围内”，属于先期预留、远期实施的车站。"}, {"city": "sy", "lines": "10号线", "station": "智慧大街（南延线）", "reserved": "8号线", "location": "车站主体结构内。", "status": "预留工程已正式开工。10号线南延线智慧大街站预留8号线换乘接口及节点工程已进入实施阶段，采用L型换乘方式，为远期第四轮建设规划预留条件。"}, {"city": "sy", "lines": "10号线", "station": "班家寨", "reserved": "18号线", "location": "原规划10号线二期与18号线换乘站。", "status": "已废弃/取消，且不再预留。受18号线审批收紧、周边发展不成熟、拆迁成本过高等因素影响，班家寨站整体取消建设，原站址改为通风井，最新规划中已移除该站并不再保留预留建设条件。"}, {"city": "sy", "lines": "规划层面的预留废弃", "station": "4号线支线", "reserved": "原4号线支线（苏家屯方向）", "location": null, "status": "规划预留已废弃。2017年线网优化后，官方明确“不再预留4号线支线”，苏家屯地区改由6号线、14号线（纵向）及15号线、16号线（横向）的“两横两纵”网络覆盖。"}, {"city": "sz", "lines": "1号线", "station": "大剧院", "reserved": "早期规划的2号线（今8号线前身）、3号线", "location": "站内道岔及联络线结构", "status": "已废弃，道岔已被拆除。1号线建设时在大剧院站预留了道岔和联络线，以备未来服务2号线和3号线；但后续规划调整，2号线改走人民南—东门路，3号线也改线，大剧院一度成为非换乘站。这处预留是深圳地铁史上最早的废弃预留之一。"}, {"city": "sz", "lines": "1号线", "station": "桃园", "reserved": "12号线", "location": "1号线站台侧式节点", "status": "已废弃。1号线建设时为12号线做了侧式节点预留，但12号线最终改为T型通道换乘，原预留结构未用上。"}, {"city": "sz", "lines": "3号线", "station": "塘坑", "reserved": "18号线（原规划13号线）", "location": "站内联络线接轨条件", "status": "大概率废弃。3号线在塘坑站预留了与18号线（原13号线）的联络线接轨条件，以便18号线车辆进入3号线横岗车辆段维修；但18号线编组已改变，且塘坑站预计将“交而不换”，预留联络线大概率不再启用。"}, {"city": "sz", "lines": "4号线", "station": "上塘", "reserved": "6号线", "location": "高架站同台换乘桥梁结构，为国内首座预留同台换乘条件的高架车站", "status": "已彻底废弃。4号线上塘站建设时即预留了与6号线同台换乘的高架结构，但2012年6号线规划调整，改于上塘站北侧另设上芬站，同台预留结构永久闲置，无法再利用。"}, {"city": "sz", "lines": "6号线", "station": "长圳", "reserved": "18号线", "location": "高架换乘接口及联络线预留", "status": "已废弃/部分改作他用。6号线长圳站建设时预留了与18号线的高架换乘接口和联络线条件，但18号线规划已改为地下敷设，高架预留无法匹配，原有结构废弃，部分空间被改作设备区使用。"}, {"city": "sz", "lines": "6号线", "station": "体育中心", "reserved": "24号线", "location": "站内通道接口", "status": "预留中（通道预留，24号线尚在远期规划中）。"}, {"city": "sz", "lines": "7号线", "station": "福邻", "reserved": "分步实施的预留车站，非换乘预留", "location": "皇岗口岸站与赤尾站之间", "status": "预留近十年，近期启动续建前期工作。7号线2016年开通时，福邻站仅按“过站方案”实施了部分主体土建，出入口、风亭等附属设施未建，列车长期不停站通过，被称为“幽灵站”。原因是车站位于边防管理区内，需配合落马洲河套地区开发进度。2026年，深圳地铁已发布福邻站预留续建工程勘察设计招标，车站有望“苏醒”。"}, {"city": "sz", "lines": "7号线", "station": "黄贝岭", "reserved": "老8号线（早期规划）", "location": "站厅南部D出口附近凸起结构", "status": "已废弃，改造为存储区。黄贝岭站建设时在站厅南侧预留了对接老8号线站厅的通道节点，但8号线后续改走莲塘方向另建新线，预留接口从未启用，凸起内部空间被改作车站设施存储区域。11号线二期未来若东延至黄贝岭，或有可能利用该结构，但老8号线的原始预留用途已终结。"}, {"city": "sz", "lines": "10号线", "station": "贝尔路", "reserved": "25号线", "location": "站内节点/站厅接口", "status": "预留中。10号线贝尔路站建设时已为25号线做出预留，25号线一期已开工，未来在此换乘。"}, {"city": "sz", "lines": "14号线", "station": "坳背", "reserved": "21号线", "location": "双岛式站台，一次性建成完整换乘结构", "status": "预留完整，但新线未获批，长期闲置。14号线坳背站建设时直接按换乘枢纽标准一次性建成了双岛站台和换乘通道，超前预留21号线。但21号线一期（坳背至龙园段）上报五期规划后未获国家批准，理由是沿线人口岗位密度暂不达标，预留结构开通多年仍未等来线路，成为深圳最典型的“建好了却用不上”的换乘预留。"}, {"city": "sz", "lines": "规划层面已取消的预留/设站", "station": "福保西（22号线）", "reserved": "规划站点取消", "location": null, "status": "2020年随22号线详细规划草案公示，后因线路规划调整被取消，未实际建设。"}, {"city": "sz", "lines": "规划层面已取消的预留/设站", "station": "白石路（29号线）", "reserved": "规划站点取消", "location": null, "status": "29号线原规划在白石路设站，2024年详细规划调整时，为避绕华侨城国家湿地公园并优化线位，取消白石路站。"}, {"city": "sz", "lines": "规划层面已取消的预留/设站", "station": "深圳湾超级总部基地（深莞增城际预留）", "reserved": "深莞增城际", "location": "中央绿轴综合工程地下二层", "status": "土建预留中。深莞增城际车站站厅层、站台层及与29号线的换乘通道已在中央绿轴综合工程中同步实施土建预留。"}, {"city": "hb", "lines": "3号线", "location": "道外区北马路与一条街交叉口，地下两层岛式站台车站", "reserved": "规划4号线换乘结构", "source": "https://zh.wikipedia.org/wiki/%E5%8C%97%E9%A9%AC%E8%B7%AF%E7%AB%99", "station": "北马路", "status": "预留，未启用"}, {"city": "hb", "lines": "3号线", "location": "南岗区哈尔滨西站东广场地下，地下三层预留站台层", "reserved": "规划6号线岛式站台", "source": "https://zh.wikipedia.org/wiki/%E5%93%88%E5%B0%94%E6%BB%A8%E8%A5%BF%E7%AB%99_(%E5%9C%B0%E9%93%81)", "station": "哈尔滨西站", "status": "预留，未启用"}, {"city": "hb", "lines": "2号线", "location": "松北区松北大道与世贸大道交叉口，车站北侧", "reserved": "规划4号线换乘节点及联络线", "source": "https://zh.wikipedia.org/wiki/%E4%B8%96%E8%8C%82%E5%A4%A7%E9%81%93%E7%AB%99", "station": "世茂大道", "status": "预留，未启用"}, {"city": "hb", "lines": "3号线", "location": "南岗区红旗大街与长江路交叉口", "reserved": "规划6号线换乘节点及联络线", "source": "https://zh.wikipedia.org/wiki/%E4%BC%9A%E5%B1%95%E4%B8%AD%E5%BF%83%E7%AB%99_(%E5%93%88%E5%B0%94%E6%BB%A8%E5%B8%82)", "station": "会展中心", "status": "预留，未启用"}, {"city": "hb", "lines": "1号线", "location": "南岗区东大直街与鞍山街交叉口，地下二层", "reserved": "规划线路地下二层换乘结构（来源未指明线路）", "source": "https://zh.wikipedia.org/wiki/%E5%8C%BB%E5%A4%A7%E4%B8%80%E9%99%A2%E7%AB%99", "station": "医大一院", "status": "预留，未启用"}, {"city": "dl", "lines": "13号线", "location": "普兰店振兴街与普兰店开发区之间", "reserved": "预留车站（高架侧式站台）", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A7%E8%BF%9E%E5%9C%B0%E9%93%8113%E5%8F%B7%E7%BA%BF", "station": "平安河", "status": "预留车站，未启用"}, {"city": "dl", "lines": "13号线", "location": "长店堡与石河北海之间", "reserved": "预留车站（地面侧式站台）", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A7%E8%BF%9E%E5%9C%B0%E9%93%8113%E5%8F%B7%E7%BA%BF", "station": "五里台", "status": "预留车站，未启用"}, {"city": "dl", "lines": "13号线", "location": "石河黄旗与四十里之间", "reserved": "预留车站", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A7%E8%BF%9E%E5%9C%B0%E9%93%8113%E5%8F%B7%E7%BA%BF", "station": "五十里", "status": "预留车站，未启用"}, {"city": "dl", "lines": "13号线", "location": "三十里堡与二十里堡之间", "reserved": "预留车站", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A7%E8%BF%9E%E5%9C%B0%E9%93%8113%E5%8F%B7%E7%BA%BF", "station": "西三十里", "status": "预留车站，未启用"}, {"city": "dl", "lines": "12号线", "location": "龙王塘与山川柳之间", "reserved": "预留车站", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A7%E8%BF%9E%E5%9C%B0%E9%93%8112%E5%8F%B7%E7%BA%BF", "station": "李塘沟", "status": "预留车站，未启用"}, {"city": "dl", "lines": "12号线", "location": "李塘沟与塔河湾之间", "reserved": "预留车站", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A7%E8%BF%9E%E5%9C%B0%E9%93%8112%E5%8F%B7%E7%BA%BF", "station": "山川柳", "status": "预留车站，未启用"}, {"city": "dl", "lines": "12号线", "location": "塔河湾与郭水路之间", "reserved": "预留车站", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A7%E8%BF%9E%E5%9C%B0%E9%93%8112%E5%8F%B7%E7%BA%BF", "station": "大学城", "status": "预留车站，未启用"}, {"city": "dl", "lines": "12号线", "location": "大学城与旅顺之间", "reserved": "预留车站", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A7%E8%BF%9E%E5%9C%B0%E9%93%8112%E5%8F%B7%E7%BA%BF", "station": "郭水路", "status": "预留车站，未启用"}, {"city": "dl", "lines": "12号线", "location": "旅顺与石板桥之间", "reserved": "预留车站（高架侧式站台）", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A7%E8%BF%9E%E5%9C%B0%E9%93%8112%E5%8F%B7%E7%BA%BF", "station": "寺沟", "status": "预留车站，未启用"}, {"city": "dl", "lines": "12号线", "location": "寺沟与铁山之间", "reserved": "预留车站", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A7%E8%BF%9E%E5%9C%B0%E9%93%8112%E5%8F%B7%E7%BA%BF", "station": "石板桥", "status": "预留车站，未启用"}, {"city": "dl", "lines": "3号线", "location": "3号线主线沿线（来源未给具体位置）", "reserved": "预留车站", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A7%E8%BF%9E%E5%9C%B0%E9%93%813%E5%8F%B7%E7%BA%BF", "station": "高城山", "status": "预留车站，择期建设"}, {"city": "dl", "lines": "3号线", "location": "小窑湾与双D港之间", "reserved": "预留车站", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A7%E8%BF%9E%E5%9C%B0%E9%93%813%E5%8F%B7%E7%BA%BF", "station": "黄海大道", "status": "预留车站，择期建设"}, {"city": "dl", "lines": "12号线", "location": "旅顺口区，12号线沿线", "reserved": "预留换乘4号线", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A7%E8%BF%9E%E5%9C%B0%E9%93%81", "station": "旅顺", "status": "预留换乘，未启用"}, {"city": "dl", "lines": "5号线", "location": "甘井子区，5号线北端终点", "reserved": "1号线（地下双岛式站台，预留贯通运营）", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A7%E8%BF%9E%E5%9C%B0%E9%93%815%E5%8F%B7%E7%BA%BF", "station": "后关", "status": "预留，未启用"}, {"city": "jh", "lines": "金义东线金义段", "location": "双龙北街与人民西路交叉口，金华火车站南广场南侧", "reserved": "远期规划金西线换乘条件", "source": "https://www.yx-cb.cn/post/2297.html", "station": "金华站", "status": "预留土建/换乘条件，未启用"}, {"city": "jh", "lines": "金义东线金义段", "location": "婺城区李渔路与八一南街交叉口", "reserved": "规划金永武线、金兰线三线换乘，近期预留土建及施工条件", "source": "https://www.yx-cb.cn/post/2297.html", "station": "八一南街", "status": "预留，未启用"}, {"city": "jh", "lines": "金义东线金义段", "location": "站前大道与金瓯路交叉口", "reserved": "远期规划金西线换乘，预留土建及施工条件", "source": "https://www.yx-cb.cn/post/2297.html", "station": "金华南站", "status": "预留，未启用"}, {"city": "jh", "lines": "金义东线金义段", "location": "国贸大道与富港大道交叉口西南侧（初步设计称官塘下站）", "reserved": "远期义乌轨道交通4号线换乘，预留土建及施工条件", "source": "https://www.yx-cb.cn/post/2297.html", "station": "官塘", "status": "预留，未启用"}, {"city": "jh", "lines": "金义东线金义段", "location": "塘雅与综保区之间", "reserved": "缓建车站", "source": "https://zh.wikipedia.org/wiki/%E9%87%91%E5%8D%8E%E8%BD%A8%E9%81%93%E4%BA%A4%E9%80%9A", "station": "车辆段", "status": "缓建，未启用"}, {"city": "cz", "lines": "1号线", "location": "新北区晋陵北路与汉江东路交叉口，地下二层", "reserved": "6号线站台层", "source": "https://zh.wikipedia.org/wiki/%E6%96%B0%E5%8C%BA%E5%85%AC%E5%9B%AD%E7%AB%99", "station": "新区公园", "status": "预留站台层，6号线在建"}, {"city": "cz", "lines": "2号线", "location": "天宁区东方西路与横塘河东路交叉口东侧，地下二层", "reserved": "6号线站台层及联络线", "source": "https://zh.wikipedia.org/wiki/%E7%B4%AB%E4%BA%91%E7%AB%99", "station": "紫云", "status": "预留站台层，6号线在建"}, {"city": "cz", "lines": "2号线", "location": "钟楼区怀德路与劳动西路交叉口北侧，地下三层岛式站台车站", "reserved": "5号线平行通道换乘", "source": "https://zh.wikipedia.org/wiki/%E6%80%80%E5%BE%B7%E7%AB%99_(%E5%B8%B8%E5%B7%9E%E5%B8%82)", "station": "怀德", "status": "5号线在建，换乘未启用"}, {"city": "cz", "lines": "1号线", "location": "天宁区飞龙东路与永宁路交叉口", "reserved": "5号线平行布置、站厅换乘", "source": "https://zh.wikipedia.org/wiki/%E7%BF%A0%E7%AB%B9%E7%AB%99_(%E5%B8%B8%E5%B7%9E%E5%B8%82)", "station": "翠竹", "status": "5号线在建，换乘未启用"}, {"city": "cq", "lines": "4号线", "location": "两江新区铁山坪街道海尔路，高架站3层", "reserved": "18号线预留站台", "source": "https://zh.wikipedia.org/wiki/%E5%A4%AA%E5%B9%B3%E5%86%B2%E7%AB%99", "station": "太平冲", "status": "预留站台，未启用"}, {"city": "cq", "lines": "4号线", "location": "两江新区，铁山坪与果园物流枢纽之间", "reserved": "远期8号线换乘（方式未明）", "source": "https://zh.wikipedia.org/wiki/%E9%87%8D%E5%BA%86%E8%BD%A8%E9%81%93%E4%BA%A4%E9%80%9A4%E5%8F%B7%E7%BA%BF", "station": "鹿栖", "status": "预留换乘，未启用"}, {"city": "cq", "lines": "4号线", "location": "两江新区，三板溪与龙兴之间", "reserved": "远期8号线换乘（方式未明）", "source": "https://zh.wikipedia.org/wiki/%E9%87%8D%E5%BA%86%E8%BD%A8%E9%81%93%E4%BA%A4%E9%80%9A4%E5%8F%B7%E7%BA%BF", "station": "龙驿大道", "status": "预留换乘，未启用"}, {"city": "cq", "lines": "4号线", "location": "两江新区复盛站综合交通枢纽", "reserved": "远期26号线换乘（方式未明；15号线为建设中换乘）", "source": "https://zh.wikipedia.org/wiki/%E9%87%8D%E5%BA%86%E8%BD%A8%E9%81%93%E4%BA%A4%E9%80%9A4%E5%8F%B7%E7%BA%BF", "station": "复盛", "status": "预留换乘，未启用"}, {"city": "cq", "lines": "4号线西延伸段、环线", "location": "两江新区，石马河立交与盘溪之间", "reserved": "远期规划21号线同台换乘", "source": "https://zh.wikipedia.org/wiki/%E9%87%8D%E5%BA%86%E8%BD%A8%E9%81%93%E4%BA%A4%E9%80%9A4%E5%8F%B7%E7%BA%BF", "station": "玉带山", "status": "预留，未启用"}, {"city": "cc", "lines": "2号线", "location": "二道区东吉林大路与雾开河大街交叉口，地下三层平行双岛式站台", "reserved": "9号线外侧站台（同向同台换乘，假墙封闭）", "source": "https://zh.wikipedia.org/wiki/%E9%9B%BE%E5%BC%80%E6%B2%B3%E5%A4%A7%E8%A1%97%E7%AB%99", "station": "雾开河大街", "status": "预留站台，9号线在建"}, {"city": "cc", "lines": "6号线、7号线", "location": "绿园区飞跃路与东风大街交叉口，车站东北侧", "reserved": "车站东北侧预留单线联络线（6号线北行正线—7号线西行正线）", "source": "https://zh.wikipedia.org/wiki/%E9%A3%9E%E8%B7%83%E5%B9%BF%E5%9C%BA%E7%AB%99", "station": "飞跃广场", "status": "预留联络线"}, {"city": "cd", "lines": "27号线", "location": "金牛区金府路、育仁北路与金牛大道茶店子路交叉口地下", "reserved": "规划12号线换乘厅换乘条件及东南象限联络线", "source": "https://zh.wikipedia.org/wiki/%E9%87%91%E7%89%9B%E5%85%AC%E5%9B%AD%E7%AB%99", "station": "金牛公园", "status": "预留，未启用"}, {"city": "cd", "lines": "18号线、19号线", "location": "简阳市天府国际机场1、2号航站楼之间综合交通换乘中心内", "reserved": "成都市域铁路S13线预留岛式站台", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A9%E5%BA%9C%E6%9C%BA%E5%9C%BA1%E5%8F%B72%E5%8F%B7%E8%88%AA%E7%AB%99%E6%A5%BC%E7%AB%99", "station": "天府机场1号2号航站楼", "status": "预留站台，S13线未开工"}, {"city": "cd", "lines": "18号线", "location": "福田与天府机场1号2号航站楼之间", "reserved": "预留车站", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A9%E5%BA%9C%E6%9C%BA%E5%9C%BA1%E5%8F%B72%E5%8F%B7%E8%88%AA%E7%AB%99%E6%A5%BC%E7%AB%99", "station": "天府机场3号4号航站楼", "status": "预留站，未启用"}, {"city": "cd", "lines": "7号线", "location": "青羊大道与家园路交叉口", "reserved": "13号线预留通道换乘条件（站厅公共区东侧12米付费区通道，后优化为十字节点换乘）", "source": "https://umt1998.tongji.edu.cn/cn/article/pdf/preview/10.16037/j.1007-869x.2020.07.026.pdf", "station": "东坡路", "status": "原预留通道，13号线建设中改造"}, {"city": "qd", "lines": "8号线", "location": "市北区周口路与郑州路交叉口，地下二层双岛式站台", "reserved": "7号线预留站台/轨道（内侧站台，假墙封闭；5号线在建T型节点换乘）", "source": "https://zh.wikipedia.org/wiki/%E9%97%AB%E5%AE%B6%E5%B1%B1%E7%AB%99", "station": "闫家山", "status": "预留，未启用"}, {"city": "qd", "lines": "8号线", "location": "城阳区正阳西路与祥和路交叉口，地下二层一岛两侧站台", "reserved": "8号线支线预留侧式站台（两侧，现状封闭）", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A7%E6%B6%A7%E7%AB%99_(%E9%9D%92%E5%B2%9B%E5%B8%82)", "station": "大涧", "status": "预留站台，未启用"}, {"city": "qd", "lines": "8号线", "location": "城阳区国铁红岛站北广场下方，地下二层", "reserved": "规划12号线预留轨道（与8号线平行双岛）", "source": "https://zh.wikipedia.org/wiki/%E7%BA%A2%E5%B2%9B%E7%81%AB%E8%BD%A6%E7%AB%99_(%E5%9C%B0%E9%93%81)", "station": "红岛火车站", "status": "预留，未启用"}, {"city": "qd", "lines": "8号线", "location": "城阳区国铁红岛站北广场下方，地下三层", "reserved": "规划10号线预留岛式站台（T型换乘）", "source": "https://zh.wikipedia.org/wiki/%E7%BA%A2%E5%B2%9B%E7%81%AB%E8%BD%A6%E7%AB%99_(%E5%9C%B0%E9%93%81)", "station": "红岛火车站", "status": "预留站台，未启用"}, {"city": "qd", "lines": "8号线", "location": "市南/市北区，8号线南段沿山东路", "reserved": "未来5号线通道换乘", "source": "https://epaper.qingdaonews.com/qdzb/html/2026-09/22/content_144792_3862504.htm?curr=", "station": "澳柯玛桥", "status": "预留换乘，5号线在建"}, {"city": "sjz", "lines": "1号线", "location": "裕华区裕华东路与天山南大街交叉口，地下二层平行双岛式站台", "reserved": "6号线外侧轨道双岛同台换乘（外侧假墙封闭）及西侧联络线", "source": "https://zh.wikipedia.org/wiki/%E7%95%99%E6%9D%91%E7%AB%99", "station": "留村", "status": "预留站台，6号线在建"}, {"city": "sjz", "lines": "3号线", "location": "裕华区塔北路与昆仑南大街交叉口地下", "reserved": "6号线T型节点换乘（6号线地下三层岛式站台）", "source": "https://zh.wikipedia.org/wiki/%E5%8D%97%E8%B1%86%E7%AB%99", "station": "南豆", "status": "6号线车站建设中，换乘未启用"}, {"city": "tj", "lines": "3号线、4号线", "location": "和平区，地下二层", "reserved": "3—4号线换乘通道部分结构（3号线建设时于地下二层预建）", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A9%E6%B4%A5%E5%9C%B0%E9%93%814%E5%8F%B7%E7%BA%BF", "station": "和平路", "status": "通道未打通，现出站换乘"}, {"city": "tj", "lines": "3号线、7号线", "location": "河西区天塔附近", "reserved": "7号线建设时预留站厅通道换乘条件", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A9%E6%B4%A5%E5%9C%B0%E9%93%813%E5%8F%B7%E7%BA%BF", "station": "天塔", "status": "通道方案未明确，初期出站换乘"}, {"city": "tj", "lines": "1号线、7号线", "location": "南开区海光寺附近", "reserved": "7号线海光寺站建设时预留站厅通道换乘条件", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A9%E6%B4%A5%E5%9C%B0%E9%93%81%E4%B8%80%E5%8F%B7%E7%BA%BF", "station": "海光寺", "status": "初期出站换乘，通道未启用"}, {"city": "wx", "lines": "3号线", "location": "新吴区硕放机场停车场地下，地下二层岛式站台南侧股道", "reserved": "苏州地铁换乘接口及预留月台", "source": "https://zh.wikipedia.org/wiki/%E7%A1%95%E6%94%BE%E6%9C%BA%E5%9C%BA%E7%AB%99", "station": "硕放机场", "status": "预留接口/月台，未启用"}, {"city": "wx", "lines": "3号线", "location": "长江路与金城路交叉口附近", "reserved": "预留换乘（规划5号线）", "source": "https://zh.wikipedia.org/wiki/%E6%97%A0%E9%94%A1%E5%9C%B0%E9%93%813%E5%8F%B7%E7%BA%BF", "station": "太湖花园", "status": "预留换乘，未启用"}, {"city": "ly", "station": "牡丹广场", "lines": "1号线", "reserved": "3号线（规划）", "location": "1号线南侧平行设置地下两层岛式站台换乘结构", "status": "预留中，3号线未建", "source": "https://zh.wikipedia.org/wiki/%E7%89%A1%E4%B8%B9%E5%B9%BF%E5%9C%BA%E7%AB%99"}, {"city": "ly", "station": "市民之家", "lines": "2号线", "reserved": "3号线（规划）", "location": "地下双岛式站台", "status": "预留中，3号线未建", "source": "https://zh.wikipedia.org/wiki/%E6%B4%9B%E9%98%B3%E8%BD%A8%E9%81%93%E4%BA%A4%E9%80%9A2%E5%8F%B7%E7%BA%BF"}, {"city": "dg", "station": "西平", "lines": "2号线", "reserved": "广惠城际（西平西站）", "location": "站台中部预留与城际站台直接换乘通道", "status": "未启用，假墙封闭；现经站厅换乘", "source": "https://zh.wikipedia.org/wiki/%E8%A5%BF%E5%B9%B3%E7%AB%99_(%E4%B8%9C%E8%8E%9E%E5%B8%82)"}, {"city": "dg", "station": "广东医大", "lines": "1号线", "reserved": "3号线（规划）", "location": "地下二层双岛式站台内侧预留股道", "status": "现状封闭，连续同台换乘预留", "source": "https://zh.wikipedia.org/wiki/%E5%B9%BF%E4%B8%9C%E5%8C%BB%E5%A4%A7%E7%AB%99"}, {"city": "dg", "station": "松山湖", "lines": "1号线", "reserved": "3号线（规划）", "location": "1号线修建时已预留3号线站台（连续同台换乘）", "status": "预留中，3号线未建", "source": "https://zh.wikipedia.org/wiki/%E4%B8%9C%E8%8E%9E%E8%BD%A8%E9%81%93%E4%BA%A4%E9%80%9A3%E5%8F%B7%E7%BA%BF"}, {"city": "dg", "station": "凤山", "lines": "1号线", "reserved": "1号线支线（规划）", "location": "地下二层双岛式站台内侧预留股道", "status": "现状封闭", "source": "https://zh.wikipedia.org/wiki/%E5%87%A4%E5%B1%B1%E7%AB%99_(%E4%B8%9C%E8%8E%9E%E5%B8%82)"}, {"city": "dg", "station": "黄江", "lines": "1号线", "reserved": "4号线（规划）", "location": "地下二层一岛一侧式站台预留股道", "status": "现状封闭", "source": "https://zh.wikipedia.org/wiki/%E9%BB%84%E6%B1%9F%E7%AB%99"}, {"city": "ty", "station": "下元", "lines": "1号线", "reserved": "3号线（规划）", "location": "地下三层岛式预留站台；十字及岛侧垂直换乘结构，1号线两侧侧式站台暂未使用", "status": "预留中，3号线未开通", "source": "https://zh.wikipedia.org/wiki/%E4%B8%8B%E5%85%83%E7%AB%99_(%E5%A4%AA%E5%8E%9F%E5%B8%82)"}, {"city": "ty", "station": "北营", "lines": "1号线", "reserved": "3号线（规划）", "location": "地下二层岛式预留站台（龙兴街北侧）；L型换乘结构", "status": "预留中，3号线未开通", "source": "https://zh.wikipedia.org/wiki/%E5%8C%97%E8%90%A5%E7%AB%99_(%E5%9C%B0%E9%93%81)"}, {"city": "nt", "station": "航运学院", "lines": "1号线", "reserved": "3号线（规划）", "location": "预留地下三层换乘节点结构", "status": "预留中，3号线未建", "source": "https://zh.wikipedia.org/wiki/%E8%88%AA%E8%BF%90%E5%AD%A6%E9%99%A2%E7%AB%99"}, {"city": "nt", "station": "友谊桥", "lines": "1号线", "reserved": "1号线远期拆分东延", "location": "车站东侧预留线路拆分岔线井工程", "status": "预留中", "source": "https://zh.wikipedia.org/wiki/%E5%8F%8B%E8%B0%8A%E6%A1%A5%E7%AB%99"}, {"city": "nt", "station": "园林路", "lines": "2号线", "reserved": "7号线（远期）", "location": "远期线路穿越处地墙采用玻璃纤维筋、设加固区并布置桩基托换，预留盾构穿越条件", "status": "预留穿越条件，7号线未建", "source": "https://www.jsti.com/web/upload/at/file/20260509/1778295024500506XoGb.pdf"}, {"city": "lz", "station": "兰州西站北广场", "lines": "1号线", "reserved": "2号线（二期规划）", "location": "地下二层岛式预留站台；站台预留节点换乘通道接口", "status": "未启用", "source": "https://zh.wikipedia.org/wiki/%E5%85%B0%E5%B7%9E%E8%A5%BF%E7%AB%99%E5%8C%97%E5%B9%BF%E5%9C%BA%E7%AB%99"}, {"city": "lz", "station": "均家滩", "lines": "2号线", "reserved": "4号线（规划）", "location": "地下二层岛式预留站台（沿雁滩路）；T型换乘结构", "status": "未启用", "source": "https://zh.wikipedia.org/wiki/%E5%9D%87%E5%AE%B6%E6%BB%A9%E7%AB%99"}, {"city": "lz", "station": "雁白大桥", "lines": "2号线", "reserved": "3号线（规划）", "location": "地下二层岛式预留站台（沿雁北路）", "status": "轨道现状封闭，站台现作2号线换向通道", "source": "https://zh.wikipedia.org/wiki/%E9%9B%81%E7%99%BD%E5%A4%A5%E6%A1%A5%E7%AB%99"}, {"city": "hhht", "station": "呼和浩特东站", "lines": "1号线", "reserved": "3号线（规划）", "location": "预留换乘站（来源未载具体位置）", "status": "预留中，3号线未建", "source": "https://gaoloumi.cc/forum.php?mod=viewthread&action=printable&tid=3274512"}, {"city": "hhht", "station": "艺术学院", "lines": "1号线", "reserved": "4号线（远期）", "location": "T型节点换乘，1号线实施换乘节点并预留远期接驳条件", "status": "预留中，4号线未建", "source": "https://gaoloumi.cc/forum.php/gaoloumi.cc/qqnews:/forum.php?mod=redirect&goto=findpost&pid=20830673&ptid=2689886"}, {"city": "hhht", "station": "西龙王庙", "lines": "1号线", "reserved": "5号线（规划）", "location": "预留换乘站（来源未载具体位置）", "status": "预留中，5号线未建", "source": "https://gaoloumi.cc/forum.php?mod=viewthread&action=printable&tid=3274512"}, {"city": "hhht", "station": "百合路", "lines": "2号线", "reserved": "3号线（规划）", "location": "与规划3号线T字换乘，换乘处为地下三层结构", "status": "预留中，3号线未建", "source": "https://gaoloumi.cc/forum.php/gaoloumi.cc/static/image/smiley/default/template/template/forum.php?mod=viewthread&tid=3274512&page=2"}, {"city": "tz", "station": "台州火车站", "lines": "S1线", "reserved": "S2线（建设中）", "location": "地下三层岛式站台（S2线部分）", "status": "建设中，未来付费区内换乘", "source": "https://zh.wikipedia.org/wiki/%E5%8F%B0%E5%B7%9E%E7%81%AB%E8%BD%A6%E7%AB%99%E7%AB%99"}, {"city": "gz", "station": "白云公园", "lines": "2号线", "reserved": "原12号线（已改线）/佛山6号线（远期规划）", "location": "地下二层预留岛式站台部分结构（齐心路地下，仅建成与2号线重叠部分）", "status": "未使用，扶梯楼梯位置以地板覆盖；可能供佛山6号线", "source": "https://zh.wikipedia.org/wiki/%E7%99%BD%E4%BA%91%E5%85%AC%E5%9B%AD%E7%AB%99"}, {"city": "gz", "station": "大石", "lines": "3号线", "reserved": "原7号线（已改线）/佛山4号线（规划）", "location": "地下一层站厅北端预留侧式站台部分结构", "status": "闲置，搪瓷板封闭；可能不使用此预留", "source": "https://www.wikiwand.com/zh-cn/%E5%A4%A7%E7%9F%B3%E7%AB%99_(%E5%9C%B0%E9%93%81)"}, {"city": "gz", "station": "增城广场", "lines": "21号线", "reserved": "16号线（规划）", "location": "地下三层预留岛式站台部分结构（荔新大道地下）", "status": "预留中，16号线建设时扩建", "source": "https://zh.wikipedia.org/wiki/%E5%A2%9E%E5%9F%8E%E5%B9%BF%E5%9C%BA%E7%AB%99"}, {"city": "gz", "station": "植物园", "lines": "6号线", "reserved": "20号线（远期拆解）", "location": "地下二层外侧岛式站台及轨行区（已铺轨）", "status": "玻璃板假墙封闭，待拆解延长为20号线", "source": "https://zh.wikipedia.org/wiki/%E6%A4%8D%E7%89%A9%E5%9B%AD%E7%AB%99_(%E5%B9%BF%E5%B7%9E%E5%B8%82)"}, {"city": "gz", "station": "大学城北", "lines": "4号线/12号线", "reserved": "12号线支线（规划）", "location": "12号线地下二、三层西南侧预留站台面；路轨北端预留分岔", "status": "现状封闭，玻璃假墙", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A7%E5%AD%A6%E5%9F%8E%E5%8C%97%E7%AB%99_(%E5%B9%BF%E5%B7%9E%E5%B8%82)"}, {"city": "gz", "station": "赤岗塔", "lines": "12号线", "reserved": "28号线/佛穗莞城际（建设中）", "location": "地下四层站台外侧预留站台面", "status": "现状封闭，假墙", "source": "https://zh.wikipedia.org/wiki/%E8%B5%A4%E5%B2%97%E5%A1%94%E7%AB%99"}, {"city": "gz", "station": "赤岗塔", "lines": "12号线", "reserved": "APM线延伸（无稳定规划）", "location": "与12号线站厅同层预留APM列车穿过条件", "status": "预留中", "source": "https://zh.wikipedia.org/wiki/%E8%B5%A4%E5%B2%97%E5%A1%94%E7%AB%99"}, {"city": "gz", "station": "花围", "lines": "10号线", "reserved": "10号线支线（远期规划）", "location": "地下二层双岛式站台内侧预留站台面", "status": "现状封闭，装饰板假墙", "source": "https://zh.wikipedia.org/wiki/%E8%8A%B1%E5%9B%B4%E7%AB%99"}, {"city": "gz", "station": "花围", "lines": "10号线", "reserved": "佛山11号线（规划）", "location": "地下三层预留岛式站台部分结构", "status": "预留中", "source": "https://zh.wikipedia.org/wiki/%E8%8A%B1%E5%9B%B4%E7%AB%99"}, {"city": "nj", "station": "鼓楼", "lines": "1号线/4号线", "reserved": "原规划3号线（后调整）", "location": "1号线站台上方预留换乘通道及上层站台（西北-东南朝向）", "status": "已改设备层，4号线另建站台", "source": "https://zh.wikipedia.org/wiki/%E9%BC%93%E6%A5%BC%E7%AB%99_(%E5%8D%97%E4%BA%AC%E5%9C%B0%E9%93%81)"}, {"city": "nj", "station": "绿博园", "lines": "10号线", "reserved": "9号线（建设中）", "location": "地下三层岛式站台，预留换乘接口", "status": "建设中，未启用", "source": "http://zh.wikipedia.org/wiki/%E7%BB%BF%E5%8D%9A%E5%9B%AD%E7%AB%99_(%E5%8D%97%E4%BA%AC%E5%B8%82)"}, {"city": "nj", "station": "钟阜路", "lines": "7号线", "reserved": "9号线（在建）", "location": "地下二层9号线站台；站厅预留换乘通道入口，T型节点", "status": "在建，未启用", "source": "https://zh.wikipedia.org/wiki/%E9%92%9F%E9%98%9C%E8%B7%AF%E7%AB%99"}, {"city": "nj", "station": "清凉山", "lines": "7号线", "reserved": "13号线（规划）", "location": "地下三层预留站厅层、地下四层预留站台层", "status": "预留中，13号线未建", "source": "https://zh.wikipedia.org/wiki/%E6%B8%85%E5%87%89%E5%B1%B1%E7%AB%99"}, {"city": "nj", "station": "栖霞山", "lines": "6号线", "reserved": "14号线（规划）", "location": "地下三层预留岛式站台；换乘节点埋深27米", "status": "预留中，14号线未建", "source": "https://zh.wikipedia.org/wiki/%E6%A0%96%E9%9C%9E%E5%B1%B1%E7%AB%99_(%E5%8D%97%E4%BA%AC%E5%9C%B0%E9%93%81)"}, {"city": "nj", "station": "仙林湖", "lines": "4号线", "reserved": "S5号线（建设中）", "location": "地上三层西侧两条预留股道及侧式站台面", "status": "建设中，暂未启用；未来同台换乘", "source": "https://zh.wikipedia.org/wiki/%E4%BB%99%E6%9E%97%E6%B9%96%E7%AB%99"}, {"city": "nj", "station": "红山新城", "lines": "6号线", "reserved": "9号线（在建）", "location": "地下二层双岛四线内侧预留股道", "status": "在建，未启用；同台换乘设计", "source": "https://zh.wikipedia.org/wiki/%E7%BA%A2%E5%B1%B1%E6%96%B0%E5%9F%8E%E7%AB%99"}, {"city": "nj", "station": "南京站", "lines": "1号线/3号线", "reserved": "9号线（建设中）", "location": "地下四层北侧预留股道及岛式站台", "status": "建设中，未启用", "source": "https://zh.wikipedia.org/wiki/%E5%8D%97%E4%BA%AC%E7%AB%99_(%E5%9C%B0%E9%93%81)"}, {"city": "nj", "station": "集庆门大街", "lines": "2号线", "reserved": "原2号线过江线/2-9号线接驳线（规划）", "location": "站台中间第三股道及西侧预留站台", "status": "西侧假墙围挡；方案暂未确定", "source": "https://zh.wikipedia.org/wiki/%E9%9B%86%E5%BA%86%E9%97%A8%E5%A4%A7%E8%A1%97%E7%AB%99"}, {"city": "nj", "station": "龙江", "lines": "4号线", "reserved": "9号线（建设中）", "location": "地下三层岛式站台", "status": "建设中，未启用", "source": "https://zh.wikipedia.org/wiki/%E9%BE%99%E6%B1%9F%E7%AB%99_(%E5%8D%97%E4%BA%AC%E5%B8%82)"}, {"city": "wh", "station": "光谷广场", "lines": "2号线/11号线", "reserved": "9号线（规划）", "location": "地下一层侧式预留站台", "status": "预留中，9号线未开工", "source": "https://zh.wikipedia.org/wiki/%E5%85%89%E8%B0%B7%E5%B9%BF%E5%9C%BA%E7%AB%99"}, {"city": "wh", "station": "省农科院", "lines": "8号线", "reserved": "13号线（规划）", "location": "地下二层岛式站台；8号线站台预留换乘节点，T型换乘", "status": "预留中，13号线规划阶段", "source": "https://zh.wikipedia.org/wiki/%E7%9C%81%E5%86%9C%E7%A7%91%E9%99%A2%E7%AB%99"}, {"city": "hz", "station": "知行路", "lines": "19号线", "reserved": "远期线路（来源未载编号）", "location": "车站东侧换乘节点北侧预留接口", "status": "预留远期换乘条件", "source": "https://zh.wikipedia.org/wiki/%E7%9F%A5%E8%A1%8C%E8%B7%AF%E7%AB%99"}, {"city": "hz", "station": "南湖东", "lines": "5号线", "reserved": "13号线（规划）", "location": "站台中部预留换乘节点/换乘通道", "status": "预留中", "source": "https://zh.wikipedia.org/wiki/%E5%8D%97%E6%B9%96%E4%B8%9C%E7%AB%99_(%E6%9D%AD%E5%B7%9E%E5%B8%82)"}, {"city": "hz", "station": "文海南路", "lines": "1号线/8号线", "reserved": "1/8号线联络线（已取消）", "location": "1号线湘湖方向路轨预留联络线接口", "status": "预留作废", "source": "https://zh.wikipedia.org/wiki/%E6%96%87%E6%B5%B7%E5%8D%97%E8%B7%AF%E7%AB%99"}, {"city": "hz", "station": "海创园", "lines": "19号线", "reserved": "12号线（建设中）", "location": "地下三层预留站台；站厅预留换乘通道", "status": "建设中，未启用", "source": "https://zh.wikipedia.org/wiki/%E6%B5%B7%E5%88%9B%E5%9B%AD%E7%AB%99"}, {"city": "hz", "station": "高教路", "lines": "3号线", "reserved": "12号线（建设中）", "location": "地下二层12号线站台；3号线站台中部换乘节点预留", "status": "建设中，未启用", "source": "https://zh.wikipedia.org/wiki/%E9%AB%98%E6%95%99%E8%B7%AF%E7%AB%99"}, {"city": "zz", "station": "嵩淮", "lines": "6号线", "reserved": "原9号线/最新规划18号线", "location": "嵩山南路地下预留车站主体，B2层站台；6号线站台西端预留换乘通道口", "status": "站厅开放，站台未开放；线路未批复", "source": "https://zh.wikipedia.org/wiki/%E5%B5%A9%E6%B7%AE%E7%AB%99"}, {"city": "zz", "station": "大学科技园", "lines": "8号线", "reserved": "原9号线（线路尚不确定）", "location": "B3层预留站台层；8号线站台中部楼梯换乘节点", "status": "未开放", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A7%E5%AD%A6%E7%A7%91%E6%8A%80%E5%9B%AD%E7%AB%99"}, {"city": "zz", "station": "绿城广场", "lines": "1号线/10号线", "reserved": "9号线（规划）", "location": "嵩山南路东侧已建9号线车站，B2层岛式站台及换乘通道", "status": "站厅开放，站台未启用", "source": "https://zh.wikipedia.org/wiki/%E7%BB%BF%E5%9F%8E%E5%B9%BF%E5%9C%BA%E7%AB%99"}, {"city": "zz", "station": "惠济区政府", "lines": "2号线", "reserved": "3号线北延（规划）", "location": "天河路地下同期建设3号线车站主体，B2层站台", "status": "预留结构，未开放", "source": "https://zh.wikipedia.org/wiki/%E6%83%A0%E6%B5%8E%E5%8C%BA%E6%94%BF%E5%BA%9C%E7%AB%99"}, {"city": "zz", "station": "文体中心", "lines": "郑许线", "reserved": "11号线（未来）", "location": "预留地下三层车站", "status": "未开放", "source": "https://zh.wikipedia.org/wiki/%E6%96%87%E4%BD%93%E4%B8%AD%E5%BF%83%E7%AB%99"}, {"city": "zz", "station": "经开中心广场", "lines": "5号线", "reserved": "11号线（远期规划）", "location": "5号线站南侧经开第八大街地下预留地下四层车站", "status": "预留结构，未对外开放", "source": "https://zh.wikipedia.org/wiki/%E7%BB%8F%E5%BC%80%E4%B8%AD%E5%BF%83%E5%B9%BF%E5%9C%BA%E7%AB%99"}, {"city": "xa", "lines": "1号线", "location": "咸阳市秦都区宝泉路与彩虹二路路口，站台北端预留垂直换乘接口", "reserved": "11号线（规划）垂直换乘接口", "source": "https://zh.wikipedia.org/wiki/%E5%AE%9D%E6%B3%89%E8%B7%AF%E7%AB%99", "station": "宝泉路", "status": "预留，未启用"}, {"city": "xa", "lines": "1号线", "location": "未央区三桥街道", "reserved": "12号线（规划）垂直换乘", "source": "https://zh.wikipedia.org/wiki/%E6%B2%A3%E4%B8%9C%E8%87%AA%E8%B4%B8%E5%9B%AD%E7%AB%99", "station": "沣东自贸园", "status": "预留，未启用"}, {"city": "xa", "lines": "16号线", "location": "长安区", "reserved": "11号线（规划）垂直换乘", "source": "https://zh.wikipedia.org/wiki/%E7%BB%86%E6%9F%B3%E8%90%A5%E7%AB%99", "station": "细柳营", "status": "预留，未启用"}, {"city": "su", "lines": "6号线/8号线", "location": "工业园区中新大道东与星湖街交叉口，12号线站台在西侧地下三层，6/8号线站台地下二层", "reserved": "12号线（规划，设计称星湖街快线）站体", "source": "https://zh.wikipedia.org/wiki/%E7%90%BC%E5%A7%AC%E5%A2%A9%E7%AB%99", "station": "琼姬墩", "status": "12号线站体已同步建成，节点楼梯近期不投入使用"}, {"city": "su", "lines": "8号线", "location": "相城区相城大道与阳澄湖东路交叉口，站台中央预留换乘通道，未来T字节点换乘", "reserved": "10号线（规划）换乘通道", "source": "https://zh.wikipedia.org/wiki/%E5%A4%8F%E5%9C%A9%E7%AB%99", "station": "夏圩", "status": "预留，未启用"}, {"city": "su", "lines": "5号线", "location": "姑苏区竹辉路与莫邪路交叉口，1号口附近，未来1号口改造成换乘通道并停用", "reserved": "13号线（规划）远期换乘预留", "source": "https://zh.wikipedia.org/wiki/%E7%AB%B9%E8%BE%89%E6%A1%A5%E7%AB%99", "station": "竹辉桥", "status": "预留，未启用"}, {"city": "hf", "lines": "6号线", "location": "瑶海区高亮路与龙岗路交叉口南侧", "reserved": "6号线（本站暂缓开通）", "source": "https://zh.wikipedia.org/wiki/%E5%B8%82%E5%8D%9A%E7%89%A9%E9%A6%86%E7%AB%99_(%E5%90%88%E8%82%A5%E5%B8%82)", "station": "市博物馆", "status": "暂缓开通，因市博物馆未完工；未查到预留换乘结构"}, {"city": "hf", "lines": "3号线", "location": "肥西县深圳路/杭埠河大道，与停车场上盖同步建设", "reserved": "3号线（本站暂缓开通）", "source": "https://zh.wikipedia.org/wiki/%E9%A6%86%E9%A9%BF%E7%AB%99", "station": "馆驿", "status": "建设中/暂缓开通；未查到预留换乘结构"}, {"city": "jn", "lines": "3号线", "location": "历下区花园东路与奥体西路交叉口，M6站位于3号线西侧、沿祝甸路东西向、地下三层，岛-岛T型", "reserved": "M6线（远期）换乘结构", "source": "https://zh.wikipedia.org/wiki/%E8%8A%B1%E5%9B%AD%E4%B8%9C%E8%B7%AF%E7%AB%99", "station": "花园东路", "status": "3号线先期实施，结构预留换乘条件，未启用"}, {"city": "jn", "lines": "4号线", "location": "市中区经十路与纬二路/英雄山路交叉口，T型换乘预留", "reserved": "5号线（规划）部分站体", "source": "https://zh.wikipedia.org/wiki/%E5%85%AB%E4%B8%80%E7%AB%8B%E4%BA%A4%E6%A1%A5%E7%AB%99", "station": "八一立交桥", "status": "4号线工程代建5号线部分站体，未启用"}, {"city": "jn", "lines": "2号线", "location": "来源未述具体位置", "reserved": "5号线（规划）重叠部分站体及换乘节点", "source": "https://zh.wikipedia.org/wiki/%E6%B5%8E%E5%8D%97%E5%9C%B0%E9%93%81", "station": "济泺路", "status": "工程已建设重叠部分站体及换乘节点，未启用"}, {"city": "jn", "lines": "4号线", "location": "CBD基础设施工程代建，T型换乘", "reserved": "7号线（在建）站体及联络线", "source": "https://zh.wikipedia.org/wiki/%E6%B5%8E%E5%8D%97%E5%9C%B0%E9%93%81", "station": "转山西路（万象城）", "status": "代建站体，未启用"}, {"city": "jn", "lines": "6号线", "location": "CBD基础设施工程代建，十字换乘", "reserved": "7号线（在建）站体及联络线", "source": "https://zh.wikipedia.org/wiki/%E6%B5%8E%E5%8D%97%E5%9C%B0%E9%93%81", "station": "中央商务区", "status": "代建站体，未启用"}, {"city": "cs", "lines": "3号线", "location": "天心区劳动中路与韶山中路交叉口", "reserved": "7号线（建设中）换乘条件", "source": "https://zh.wikipedia.org/wiki/%E4%B8%9C%E5%A1%98%E7%AB%99", "station": "东塘", "status": "3号线建设时已预留换乘条件，7号线预计2027年开通"}, {"city": "cs", "lines": "6号线", "location": "来源未述具体位置", "reserved": "7号线（建设中）换乘条件", "source": "https://zh.wikipedia.org/wiki/%E9%95%BF%E6%B2%99%E5%9C%B07%E5%8F%B7%E7%BA%BF", "station": "窑岭湘雅二医院", "status": "6号线建设时已预留换乘条件，未启用"}, {"city": "cs", "lines": "5号线", "location": "雨花区万家丽路与湘府东路交叉口，地下二层岛式，站台中间预留换乘结构", "reserved": "8号线（规划）换乘结构", "source": "https://zh.wikipedia.org/wiki/%E6%9D%BF%E5%A1%98%E5%86%B2%E7%AB%99", "station": "板塘冲", "status": "预留，未启用"}, {"city": "cs", "lines": "4号线", "location": "雨花区韶山中路与黄土岭路交叉口一带", "reserved": "7号线（建设中）换乘条件", "source": "https://zh.wikipedia.org/wiki/%E9%95%BF%E6%B2%99%E5%9C%B04%E5%8F%B7%E7%BA%BF", "station": "砂子塘", "status": "4号线条目称建设时已预留换乘条件；7号线条目称预留情况未知，来源不一致"}, {"city": "fz", "lines": "4号线", "location": "晋安区塔头路与长乐北路/三八路交叉口，换乘节点段开挖深度约26.8米", "reserved": "7号线（远期，站页称）换乘节点", "source": "https://zh.wikipedia.org/wiki/%E4%B8%89%E8%A7%92%E6%B1%A0%E7%AB%99", "station": "三角池", "status": "远期预留，未启用"}, {"city": "fz", "lines": "5号线", "location": "仓山区盘屿路与东岭路交叉口", "reserved": "7号线（远期，站页称）换乘", "source": "https://zh.wikipedia.org/wiki/%E4%B8%9C%E5%B2%AD%E7%AB%99", "station": "东岭", "status": "远期预留，未启用"}, {"city": "fz", "lines": "1号线/滨海快线", "location": "晋安区福州站南广场，未来7号线地下三层、位于站前路东西向", "reserved": "7号线（远期，站页称）站厅换乘", "source": "https://zh.wikipedia.org/wiki/%E7%A6%8F%E5%B7%9E%E7%81%AB%E8%BD%A6%E7%AB%99%E7%AB%99", "station": "福州火车站", "status": "远期预留，未启用"}, {"city": "fz", "lines": "5号线", "location": "仓山区金洲南路与浦上大道交叉口", "reserved": "两个换乘通道接口（预留线路来源未明确）", "source": "https://zh.wikipedia.org/wiki/%E6%B5%A6%E4%B8%8A%E5%A4%A7%E9%81%93%E7%AB%99", "station": "浦上大道", "status": "接口预留，未启用"}, {"city": "fz", "lines": "滨海快线", "location": "仓山区南台大道与义序路交叉口", "reserved": "滨海快线（本站预留站主体结构）", "source": "https://zh.wikipedia.org/wiki/%E7%9B%96%E5%B1%B1%E7%AB%99", "station": "盖山", "status": "仅预留主体结构，尚未建设出入口，不停靠"}, {"city": "fz", "lines": "滨海快线", "location": "长乐区", "reserved": "滨海快线（本站预留站主体结构）", "source": "https://zh.wikipedia.org/wiki/%E8%8E%B2%E8%8A%B1%E5%B1%B1%E7%AB%99_(%E7%A6%8F%E5%B7%9E%E5%B8%82)", "station": "莲花山", "status": "仅预留主体结构，尚未建设出入口，不停靠"}, {"city": "fz", "lines": "滨海快线", "location": "闽侯县祥谦镇，国道G324与规划路口西侧，高架站", "reserved": "S1线（规划）换乘条件及轨行区", "source": "https://fgw.fujian.gov.cn/zfxxgkzl/zfxxgkml/yzdgkdqtxx/202004/t20200409_5233752.htm", "station": "祥谦", "status": "初步设计批复要求预留换乘条件，未启用"}, {"city": "km", "lines": "5号线", "location": "官渡区环湖东路与云秀路交叉口西侧，地下二层平行双岛，5号线南侧、预留2号线北侧", "reserved": "2号线（建设中）站台", "source": "https://zh.wikipedia.org/wiki/%E5%AE%9D%E4%B8%B0%E7%AB%99_(%E6%98%86%E6%98%8E%E5%B8%82)", "station": "宝丰", "status": "2号线站台未启用"}, {"city": "km", "lines": "2号线", "location": "官渡区北京路与环城南路交叉口，地下二/三层东侧1号线站台", "reserved": "1号线站台（拆分后同台换乘）", "source": "https://zh.wikipedia.org/wiki/%E7%8E%AF%E5%9F%8E%E5%8D%97%E8%B7%AF%E7%AB%99", "station": "环城南路", "status": "目前仅启用2号线站台，1/2号线贯通运营，1号线站台未启用"}, {"city": "km", "lines": "1号线", "location": "呈贡区云南白药街与欣惠路交叉口，车站西侧出入段线及至规划9号线联络线", "reserved": "9号线（规划）联络线接轨条件", "source": "https://zh.wikipedia.org/wiki/%E5%A4%A7%E5%AD%A6%E5%9F%8E%E5%8D%97%E7%AB%99_(%E6%98%86%E6%98%8E%E5%B8%82)", "station": "大学城南", "status": "预留接轨/联络条件，未启用"}, {"city": "nc", "lines": "2号线", "location": "青山湖区罗家镇广州大道，地下三层，7号线月台预计地下二层", "reserved": "7号线（原5号线调整）换乘结构/空间", "source": "https://zh.wikipedia.org/wiki/%E5%9B%BD%E5%B1%95%E4%B8%AD%E5%BF%83%E7%AB%99", "station": "国展中心", "status": "换乘结构/空间预留，7号线未启用"}, {"city": "nc", "lines": "2号线", "location": "青山湖区罗家镇南昌东站西广场/高铁站正下方，同步建设7号线站台站厅、共用站厅，行轨区域预留联络线空间", "reserved": "7号线（2022版规划）站台站厅", "source": "https://zh.wikipedia.org/wiki/%E5%8D%97%E6%98%8C%E4%B8%9C%E7%AB%99_(%E5%9C%B0%E9%93%81)", "station": "南昌东站", "status": "同步建成，未启用"}, {"city": "nc", "lines": "4号线", "location": "西湖区抚生南路与云锦路交叉口，站台中间预留换乘节点，T型垂直换乘", "reserved": "7号线（规划）换乘节点", "source": "https://zh.wikipedia.org/wiki/%E5%8D%97%E6%98%8C%E5%9C%B0%E9%93%81", "station": "观洲", "status": "预留，未启用"}, {"city": "nc", "lines": "4号线", "location": "站厅头端预留节点，L型通道换乘（具体位置来源未述）", "reserved": "5号线（规划）换乘节点", "source": "https://zh.wikipedia.org/wiki/%E5%8D%97%E6%98%8C%E5%9C%B0%E9%93%81", "station": "民园路西", "status": "预留，未启用"}, {"city": "nc", "lines": "1号线", "location": "站台中间，十字垂直换乘节点", "reserved": "原5号线换乘节点", "source": "https://zh.wikipedia.org/wiki/%E5%8D%97%E6%98%8C%E5%9C%B0%E9%93%81", "station": "高新大道", "status": "有预留，目前无规划接入"}, {"city": "nc", "lines": "3号线", "location": "3号线站台尾端/原5号线站台中间，T型垂直换乘", "reserved": "原5号线换乘节点", "source": "https://zh.wikipedia.org/wiki/%E5%8D%97%E6%98%8C%E5%9C%B0%E9%93%81", "station": "梁万", "status": "预留，未启用"}, {"city": "hk", "lines": "东铁线", "location": "湾仔区会议道地底，L4/L5两层侧叠式月台旁预留岛式月台延伸位置", "reserved": "北港岛线/将军澳线延线预留岛式月台及轨道", "source": "https://zh.wikipedia.org/wiki/%E4%BC%9A%E5%B1%95%E7%AB%99", "station": "会展", "status": "北港岛线暂时搁置，预留月台未启用"}, {"city": "hk", "lines": "机场快线/东涌线", "location": "中环民祥街地底，L2层1号月台北面，1998年6月与车站主体同步完工、尚未装修", "reserved": "机场快线2号月台（预留落客月台）", "source": "https://zh.wikipedia.org/wiki/%E9%A6%99%E6%B8%AF%E7%AB%99", "station": "香港", "status": "未启用，轨道用作列车调动/后备车辆短暂停放"}, {"city": "hk", "lines": "观塘线/屯马线", "location": "黄大仙区大磡，观塘线大堂东南/月台及大堂东面", "reserved": "原东九龙线预留大堂、月台基座、扶手电梯空间", "source": "https://zh-yue.wikipedia.org/wiki/鑽石山站", "station": "钻石山", "status": "预留结构未开放，沙中线计划修订后将不会用到（废弃预留）"}, {"city": "xz", "lines": "6号线", "location": "云龙区汉风路与峨嵋路交叉口，5号线站台地下二层、6号线地下三层，L型节点连接6号线站台南侧与5号线站台西侧", "reserved": "5号线（建设中）站台", "source": "https://zh.wikipedia.org/wiki/%E4%B8%80%E4%B8%AD%E5%8D%97%E7%AB%99", "station": "一中南", "status": "5号线站台未启用"}, {"city": "xz", "lines": "3号线", "location": "鼓楼区驮篮山路与金工路交叉口，4号线站台地下二层、3号线地下三层，T型节点连接3号线站台西侧与4号线站台中部", "reserved": "4号线（建设中）站台", "source": "https://zh.wikipedia.org/wiki/%E7%BB%8F%E8%B4%B8%E5%AD%A6%E6%A0%A1%E7%AB%99", "station": "经贸学校", "status": "4号线站台未启用"}, {"city": "xz", "lines": "1号线", "location": "云龙区和平大道与汉源大道交叉口，4号线地下三层，L型节点连接1号线站台东侧与4号线站台南侧", "reserved": "4号线（建设中）站体", "source": "https://zh.wikipedia.org/wiki/%E4%B9%94%E5%AE%B6%E6%B9%96%E7%AB%99", "station": "乔家湖", "status": "4号线站体建设中，未启用"}, {"city": "xz", "lines": "1号线", "location": "云龙区和平大道与爱民路交叉口一带", "reserved": "5号线（部分开工）站体/换乘节点", "source": "https://zh.wikipedia.org/wiki/%E5%BE%90%E5%B7%9E%E5%9C%B0%E9%93%815%E5%8F%B7%E7%BA%BF", "station": "黄山垅", "status": "5号线先行建设黄山垅站与1号线节点，2025-09-28开工，未启用"}, {"city": "xm", "lines": "6号线", "location": "角江路与角美大道交叉口", "reserved": "规划轨道交通线路换乘条件（来源未命名）", "source": "http://fgw.fujian.gov.cn/zfxxgkzl/zfxxgkml/yzdgkdqtxx/201912/t20191220_5165595.htm", "station": "角江路", "status": "初步设计批复要求预留换乘条件，预留线路未建"}, {"city": "xm", "lines": "3号线", "location": "翔安区鸿翔东路与石厝路交叉口，双岛四线车站", "reserved": "厦大翔安校区支线接轨条件", "source": "https://zh.wikipedia.org/wiki/%E5%8E%A6%E9%97%A8%E5%9C%B0%E9%93%81", "station": "浦边", "status": "预留远期支线接入/接轨，未启用"}, {"city": "wuhu", "lines": "1号线", "location": "弋江区芜湖南站（1号线条目旧称弋江站站）", "reserved": "3号线（规划）联络线", "source": "https://zh.wikipedia.org/wiki/%E8%8A%9C%E6%B9%96%E8%BD%A8%E9%81%93%E4%BA%A4%E9%80%9A1%E5%8F%B7%E7%BA%BF", "station": "芜湖南站", "status": "1号线预留与3号线联络线，未启用"}, {"city": "wz", "station": "秀屿", "lines": "S1线", "reserved": "S1线（预留站本身）", "location": "动车南—新桥之间，高架站", "status": "预留站，未启用", "source": "https://zh.wikipedia.org/wiki/%E6%B8%A9%E5%B7%9E%E5%B8%82%E5%9F%9F%E9%93%81%E8%B7%AFS1%E7%BA%BF"}, {"city": "wz", "station": "温州火车站", "lines": "S1线", "reserved": "S3线（规划中）", "location": "龙霞路—惠民路之间，鹿城区", "status": "预留站，未启用；S3规划换乘", "source": "https://zh.wikipedia.org/wiki/%E6%B8%A9%E5%B7%9E%E5%B8%82%E5%9F%9F%E9%93%81%E8%B7%AFS1%E7%BA%BF"}, {"city": "wz", "station": "文昌", "lines": "S1线", "reserved": "S1线（预留站本身，原名文昌路）", "location": "三垟湿地—龙腾路之间", "status": "预留站，未启用", "source": "https://zjnews.zjol.com.cn/zjnews/wznews/201810/t20181015_8481247.shtml?open_source=weibo_search"}, {"city": "wlmq", "station": "铁路局", "lines": "1号线", "reserved": "4号线", "location": "地下四层预留4号线站台层（1号线站台在地下三层）", "status": "未启用，4号线建设中", "source": "https://zh.wikipedia.org/wiki/%E9%93%81%E8%B7%AF%E5%B1%80%E7%AB%99_(%E4%B9%8C%E9%B2%81%E6%9C%A8%E9%BD%90%E5%B8%82)"}, {"city": "wlmq", "station": "碾子沟", "lines": "2号线", "reserved": "3号线", "location": "地下三层预留3号线站台层（2号线站台在地下二层）", "status": "未启用，3号线待复工", "source": "https://zh.wikipedia.org/wiki/%E7%A2%BE%E5%AD%90%E6%B2%9F%E7%AB%99"}, {"city": "wlmq", "station": "乌鲁木齐站", "lines": "2号线", "reserved": "4号线", "location": "2号线站台层下方预留4号线月台层", "status": "未启用，4号线建设中", "source": "https://zh.wikipedia.org/wiki/%E4%B9%8C%E9%B2%81%E6%9C%A8%E9%BD%90%E7%AB%99_(%E5%9C%B0%E9%93%81)"}, {"city": "sx", "station": "明珠广场", "lines": "1号线", "reserved": "5号线（规划）", "location": "车站预留换乘结构（工程名金柯桥大道站；具体层位来源未载）", "status": "预留中，5号线规划中", "source": "https://zh.wikipedia.org/wiki/%E6%98%8E%E7%8F%A0%E5%B9%BF%E5%9C%BA%E7%AB%99_(%E7%BB%8D%E5%85%B4%E5%B8%82)"}, {"city": "sx", "station": "城市广场", "lines": "1号线", "reserved": "4号线", "location": "同步实施4号线车站换乘节点，T型换乘（4号线沿胜利路东西向）", "status": "节点已同步实施，4号线建设中未启用", "source": "https://zjnews.zjol.com.cn/zjnews/sxnews/201810/t20181011_8455316.shtml"}, {"city": "sx", "station": "城南大道", "lines": "1号线", "reserved": "3号线（规划）", "location": "同步实施规划3号线车站换乘节点，T型换乘（3号线沿城南大道东西向）", "status": "预留中，3号线规划中", "source": "https://zjnews.zjol.com.cn/zjnews/sxnews/201810/t20181011_8455316.shtml"}, {"city": "sx", "station": "袍中路", "lines": "2号线", "reserved": "5号线（规划）", "location": "地下三层预留岛式站台（2号线站台在地下二层）", "status": "预留中，5号线规划中", "source": "https://zh.wikipedia.org/wiki/%E8%A2%8D%E4%B8%AD%E8%B7%AF%E7%AB%99"}, {"city": "sx", "station": "恂南", "lines": "2号线", "reserved": "未来规划地铁线路（来源未载明线路号）", "location": "车站西侧预留换乘结构与联络线岔道", "status": "预留中，等待规划线路", "source": "http://zh.wikipedia.org/wiki/%E6%81%82%E5%8D%97%E7%AB%99"}, {"city": "nb", "station": "国际会议中心", "lines": "4号线", "reserved": "8号线二期（规划）", "location": "车站南端预留通道换乘条件", "status": "预留中，8号线二期规划中", "source": "https://zh.wikipedia.org/wiki/%E5%9B%BD%E9%99%85%E4%BC%9A%E8%AE%AE%E4%B8%AD%E5%BF%83%E7%AB%99"}, {"city": "nb", "station": "榭嘉", "lines": "8号线", "reserved": "5号线二期（规划）", "location": "预留与5号线二期换乘条件（工程名云飞路站，洪大南路与云飞路口）", "status": "预留中，5号线二期规划中", "source": "http://daily.cnnb.com.cn/nbwb/images/2021-11/11/A10/nbwb20211111A10.pdf"}, {"city": "nb", "station": "云飞路", "lines": "7号线", "reserved": "5号线二期（规划）", "location": "预留与5号线二期换乘条件（工程名康桥南路站；具体位置来源未载）", "status": "预留中，5号线二期规划中", "source": "http://daily.cnnb.com.cn/nbwb/images/2021-09/09/A3/nbwb20210909A3.pdf"}, {"city": "nn", "station": "埌东客运站", "lines": "1号线", "reserved": "6号线", "location": "地下二层1号线双岛式站台内侧为6号线月台预留位置", "status": "未启用，6号线建设中", "source": "https://zh.wikipedia.org/wiki/%E5%9F%8C%E4%B8%9C%E5%AE%A2%E8%BF%90%E7%AB%99_(%E5%9C%B0%E9%93%81)"}, {"city": "nn", "station": "长堽路", "lines": "3号线", "reserved": "7号线（规划）", "location": "换乘站设计预留换乘接口条件（具体位置来源未载）", "status": "预留中，7号线规划中", "source": "https://m.nn.bendibao.com/traffic/42378.shtm"}, {"city": "nn", "station": "朝阳广场", "lines": "1号线/2号线", "reserved": "7号线（规划）", "location": "远期通道换乘（具体接口位置来源未载）", "status": "预留中，7号线规划中", "source": "https://zh.wikipedia.org/wiki/%E6%9C%9D%E9%98%B3%E5%B9%BF%E5%9C%BA%E7%AB%99"}, {"city": "gy", "station": "贵阳火车站", "lines": "1号线", "reserved": "4号线（规划）", "location": "建设时已预留4号线换乘条件（具体位置来源未载）", "status": "预留中，4号线规划中", "source": "https://zh.wikipedia.org/wiki/%E8%B4%B5%E9%98%B3%E7%81%AB%E8%BD%A6%E7%AB%99_(%E5%9C%B0%E9%93%81)"}, {"city": "gy", "station": "兴筑路", "lines": "2号线", "reserved": "S2线（规划）", "location": "地下三层预留S2线站台层（2号线站台在地下二层）", "status": "未启用，S2线规划中暂不具备建设条件", "source": "https://zh.wikipedia.org/wiki/%E5%85%B4%E7%AD%91%E8%B7%AF%E7%AB%99"}, {"city": "gy", "station": "中兴路", "lines": "2号线", "reserved": "S3线（规划）", "location": "地上三层2号线站台北侧预留S3线侧式站台，预留单向同台换乘条件", "status": "未启用，等待S3线", "source": "https://zh.wikipedia.org/wiki/%E4%B8%AD%E5%85%B4%E8%B7%AF%E7%AB%99_(%E8%B4%B5%E9%98%B3%E5%B8%82)"}, {"city": "gy", "station": "花溪公园", "lines": "3号线", "reserved": "S4线（规划）", "location": "地下二层双岛式站台内侧为S4线预留轨道，现被假墙封闭", "status": "未启用封闭中，远期双向同台换乘", "source": "https://zh.wikipedia.org/wiki/%E8%8A%B1%E6%BA%AA%E5%85%AC%E5%9B%AD%E7%AB%99_(%E8%B4%B5%E9%98%B3%E5%B8%82)"}, {"city": "fs", "station": "佛山西站", "lines": "3号线", "reserved": "4号线", "location": "地下二层西侧岛式站台及中央岛式站台西侧预留4号线，地下三层预留换乘通道", "status": "未启用，4号线在建", "source": "https://zh.wikipedia.org/wiki/%E4%BD%9B%E5%B1%B1%E8%A5%BF%E7%AB%99_(%E5%9C%B0%E9%93%81)"}, {"city": "fs", "station": "佛山西站", "lines": "3号线/4号线", "reserved": "原广州地铁28号线支线（已搁置）", "location": "北广场下方已提前建设另一车站站体，中央站台预留通往该站台的换乘节点", "status": "预留站体未来归属未明朗", "source": "https://zh.wikipedia.org/wiki/%E4%BD%9B%E5%B1%B1%E8%A5%BF%E7%AB%99_(%E5%9C%B0%E9%93%81)"}, {"city": "fs", "station": "佛山站", "lines": "3号线", "reserved": "7号线/15号线（规划）", "location": "地下二层为7号线、15号线土建预留，两线站体平行并排与3号线呈68°相交", "status": "预留中，两线远期规划", "source": "https://zh.wikipedia.org/wiki/%E4%BD%9B%E5%B1%B1%E7%AB%99_(%E5%9C%B0%E9%93%81)"}, {"city": "fs", "station": "林岳东", "lines": "2号线", "reserved": "11号线（规划）", "location": "地下二层预留11号线车站部分结构，地下三层预留岛式站台部分结构", "status": "未启用，11号线规划中", "source": "https://zh.wikipedia.org/wiki/%E6%9E%97%E5%B2%B3%E4%B8%9C%E7%AB%99"}, {"city": "fs", "station": "东乐路", "lines": "3号线", "reserved": "11号线（规划）", "location": "地下四层预留11号线岛式站台部分结构，3号线站台中部预留扶梯/楼梯位置", "status": "未启用，11号线规划中", "source": "https://zh.wikipedia.org/wiki/%E4%B8%9C%E4%B9%90%E8%B7%AF%E7%AB%99"}, {"city": "fs", "station": "中山公园", "lines": "3号线", "reserved": "原7号线（已改线）", "location": "地下三层预留岛式站台部分结构及换乘节点", "status": "7号线改至佛山站换乘，预留部分能否再用未知", "source": "https://zh.wikipedia.org/wiki/%E4%B8%AD%E5%B1%B1%E5%85%AC%E5%9B%AD%E7%AB%99_(%E4%BD%9B%E5%B1%B1%E5%B8%82)"}, {"city": "chuzhou", "station": "腰铺", "lines": "S4号线（滁州轨道交通1号线）", "reserved": "S4号线（预留站本身）", "location": "丰乐大道与滁阳路交叉口，高架三层侧式", "status": "预留站，暂缓开通", "source": "https://zh.wikipedia.org/wiki/%E8%85%B0%E9%93%BA%E7%AB%99"}, {"city": "chuzhou", "station": "担子", "lines": "S4号线（滁州轨道交通1号线）", "reserved": "S4号线（预留站本身）", "location": "龙蟠大道与紫薇路交叉口，高架三层侧式", "status": "预留站，暂缓开通", "source": "https://zh.wikipedia.org/wiki/%E5%8D%97%E4%BA%AC%E5%9C%B0%E9%93%81S4%E5%8F%B7%E7%BA%BF"}, {"city": "chuzhou", "station": "水口", "lines": "S4号线（滁州轨道交通1号线）", "reserved": "S4号线（预留站本身）", "location": "新城大道来河东，高架三层侧式", "status": "预留站，暂缓开通", "source": "https://zh.wikipedia.org/wiki/%E5%8D%97%E4%BA%AC%E5%9C%B0%E9%93%81S4%E5%8F%B7%E7%BA%BF"}, {"city": "chuzhou", "station": "相官", "lines": "S4号线（滁州轨道交通1号线）", "reserved": "S4号线（预留站本身）", "location": "来安县汊河镇104国道，高架三层侧式", "status": "预留站，暂缓开通", "source": "https://zh.wikipedia.org/wiki/%E7%9B%B8%E5%AE%98%E7%AB%99"}, {"city": "mo", "station": "妈阁", "lines": "氹仔线", "reserved": "西线（原第二期，远期规划）", "location": "站内预留空间连接第二期路线（具体位置来源未载）", "status": "预留中，西线远期规划", "source": "https://zh.wikipedia.org/wiki/%E5%AA%BD%E9%96%A3%E7%AB%99"}, {"city": "mo", "station": "东城中", "lines": "东线（兴建中）", "reserved": "规划MZ线/南线", "location": "新城A区中央绿廊中部下方地下站，维持预留与规划MZ线换乘条件", "status": "东线建设中，预留换乘未启用", "source": "https://zh.wikipedia.org/wiki/%E6%96%B0%E5%9F%8EA%E5%8D%80%E4%B8%AD%E7%AB%99"}]
"""#

}
