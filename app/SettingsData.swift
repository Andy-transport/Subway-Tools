// SettingsData.swift — GENERATED, do not hand-edit.
// Sources (this copy, verbatim): web/template.html cityList / soonCityList /
// upcomingLines / rankingList / releaseNotes; web/briefing.json, web/trains.json,
// web/structure/index.json, web/flow.json, web/flow-daily.json and the reserved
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
        City(key: "kh", nameHans: "高雄", nameHant: "高雄", nameEn: "Kaohsiung", logoImageName: "KaohsiungLogo"),
        City(key: "tp", nameHans: "台北", nameHant: "臺北", nameEn: "Taipei", logoImageName: "TaipeiLogo"),
        City(key: "tyu", nameHans: "桃园", nameHant: "桃園", nameEn: "Taoyuan", logoImageName: "TaoyuanLogo"),
        City(key: "tc", nameHans: "台中", nameHant: "臺中", nameEn: "Taichung", logoImageName: "TaichungLogo"),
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

    struct ReleaseNote { let version: String; let date: String; let lines: [[String]] }
    /// Test-line release notes, verbatim from web/template.html (26H train).
    static let releaseNotes: [ReleaseNote] = [
        ReleaseNote(version: "1.0.0", date: "2026-12-09", lines: [
            ["第一版 1.0.0：城轨通（Subway Pulse）正式发布", "第一版 1.0.0：城軌通（Subway Pulse）正式發布", "Version 1.0.0: Subway Pulse is here — the first release"],
            ["覆盖52个城市：线路图、换乘规划、票价、首末班与时刻表、车站结构图、客流与运营通知，一站查询", "覆蓋52個城市：路線圖、換乘規劃、票價、首末班與時刻表、車站結構圖、客流與營運通知，一站查詢", "52 cities covered: line maps, route planning, fares, first/last trains and timetables, station diagrams, ridership and service notices in one place"],
            ["使用方法：在乘车页选择出发站和到达站即可规划路线；在线路图页查看全图，在搜索页查车站与线路，在备忘录里保存常用路线", "使用方法：在乘車頁選擇出發站和到達站即可規劃路線；在路線圖頁查看全圖，在搜尋頁查車站與路線，在備忘錄裡保存常用路線", "How to use: pick origin and destination on the Ride page to plan a route; view the full map on the Line Map page, look up stations and lines in Search, and save frequent routes in Notes"],
        ]),
    ]
    /// Fallbacks for the version display (the bundle values win at runtime).
    static let fallbackShortVersion = "1.1.0"
    static let fallbackBuild = "26H08"
}
