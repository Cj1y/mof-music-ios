import Foundation
import AVFoundation
import MediaPlayer
import UIKit
import ImageIO
import Intents
import CryptoKit

// MARK: - 数据模型

struct Song: Codable, Identifiable, Hashable, Sendable {
    var key: String          // netease:123 / qq:MID / kuwo:MUSIC_123
    var title: String
    var artist: String
    var durationMs: Int
    var cover: String
    var source: String       // netease / qq / kuwo
    var remoteId: String
    var id: String { key }
    var durationText: String {
        let s = max(0, durationMs / 1000)
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

struct PlaylistInfo: Codable, Identifiable, Hashable {
    var id: Int64
    var name: String
    var cover: String
    var count: Int
    var liked: Bool
}

/// 主页缓存：每次拿到一版今日推荐 / 推荐歌单就存下来，
/// 下次打开先摆缓存的，后台再刷新换新版，不会先空着再突然冒出来。
/// 刷新失败或拿到空的，就留着缓存那版，不清空。
/// 预装首屏数据：公开推荐/排行打包进 App，第一次打开、没网、
/// 接口慢时主页和搜索也有东西，不空不闪。拿到真数据就换真数据，
/// 这不是用户数据，也不冒充同步结果。
enum SeedData {
    private static let raw = #"""
{"recommend": [{"id": 3468913157, "title": "把烦恼带走", "artist": "ZT", "duration": 166933, "cover": "https://p1.music.126.net/wRD3YpmhEl38yyF9cP-NyA==/109951174393454388.jpg", "maxbr": 999000, "fee": 8}, {"id": 3420071631, "title": "这么爱你为什么", "artist": "鯨", "duration": 160000, "cover": "https://p2.music.126.net/GxF30q8h5nyJCWKWNT2NQw==/109951173737674388.jpg", "maxbr": 999000, "fee": 8}, {"id": 3415652573, "title": "MELTING SNOW 雪融", "artist": "曹唐果TANGGUO", "duration": 243200, "cover": "https://p2.music.126.net/NC9DtAnlrNU4N0HMs1YejQ==/109951173669904417.jpg", "maxbr": 999000, "fee": 8}, {"id": 3419935234, "title": "Butterfly Girl", "artist": "phifi", "duration": 170232, "cover": "https://p2.music.126.net/0qkqDEWBqIMFwFAgo2a5GA==/109951173735118616.jpg", "maxbr": 999000, "fee": 8}, {"id": 3418047421, "title": "失序爱", "artist": "Bunny killer", "duration": 136842, "cover": "https://p2.music.126.net/4Tb4O8ZnVEY37mmTbxvDCw==/109951173713468834.jpg", "maxbr": 999000, "fee": 0}, {"id": 3414449762, "title": "Brand New", "artist": "m9 / Rin / IceTeeth", "duration": 178320, "cover": "https://p2.music.126.net/xlqlzvQvqnRMd1nqWnzguQ==/109951173671249565.jpg", "maxbr": 999000, "fee": 8}, {"id": 3412646418, "title": "纸飞机", "artist": "冰凝伞 / m9 / 阴雨天", "duration": 132799, "cover": "https://p2.music.126.net/QArlShe4W638Ru1J-HKc2Q==/109951173652463026.jpg", "maxbr": 999000, "fee": 8}, {"id": 3408856810, "title": "不擅生长的树", "artist": "房东的猫", "duration": 278858, "cover": "https://p2.music.126.net/4_WWJJSmNBicnKbRzGjMEw==/109951173444248706.jpg", "maxbr": 999000, "fee": 8}, {"id": 3409278275, "title": "宿草经年", "artist": "月引 / 璟轩 / 莺", "duration": 267022, "cover": "https://p2.music.126.net/6HqaXVCU5jOKKAEvs1FH2w==/109951173603048264.jpg", "maxbr": 999000, "fee": 8}, {"id": 3408356724, "title": "倾斜的婚礼", "artist": "道雀Bzz", "duration": 174000, "cover": "https://p2.music.126.net/X7-vwRkiuB9rUZ6yfjbqFw==/109951173499156625.jpg", "maxbr": 999000, "fee": 8}, {"id": 2163210456, "title": "两 难", "artist": "加木", "duration": 170000, "cover": "https://p2.music.126.net/Qvenb5t_hL37b7hRfscjaw==/109951169686160429.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}, {"id": 3462903358, "title": "成全", "artist": "江辰", "duration": 220753, "cover": "https://p2.music.126.net/KEyTobXu64eE_5XKe1Wtsw==/109951174306188045.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}, {"id": 1842728629, "title": "如果呢", "artist": "郑润泽", "duration": 257532, "cover": "https://p2.music.126.net/-xMsNLpquZTmMZlIztTgHg==/109951165953469081.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}, {"id": 1973665667, "title": "海屿你", "artist": "马也_Crabbit", "duration": 295940, "cover": "https://p2.music.126.net/RfguLkQJ8aMVkiIaxdy70Q==/109951170483263672.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}, {"id": 2729390570, "title": "伞", "artist": "江辰", "duration": 209017, "cover": "https://p2.music.126.net/nl3_xgb3EkQ8E_PBPeKxSg==/109951172477768747.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}, {"id": 1851652156, "title": "忘不掉的你", "artist": "h3R3", "duration": 172173, "cover": "https://p2.music.126.net/4BCskpY6Rmm-QReHnY8W6Q==/109951166071009318.jpg", "maxbr": 999000, "fee": 1, "source": "netease"}, {"id": 2041026502, "title": "愿与愁", "artist": "林俊杰", "duration": 231586, "cover": "https://p2.music.126.net/vtnI8JpimWnZSzkXdmIB3w==/109951168558210782.jpg", "maxbr": 999000, "fee": 1, "source": "netease"}, {"id": 287398, "title": "我不难过", "artist": "孙燕姿", "duration": 320400, "cover": "https://p2.music.126.net/Pzxy6py26NgNmhJjYMf2RQ==/109951169724216323.jpg", "maxbr": 999000, "fee": 1, "source": "netease"}, {"id": 2741144144, "title": "99", "artist": "TizzyT", "duration": 282188, "cover": "https://p2.music.126.net/D-kiZM7mbHrqdB6X8Yoi8Q==/109951171947326885.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}, {"id": 3382908505, "title": "玻璃", "artist": "Gareth.T", "duration": 185040, "cover": "https://p2.music.126.net/MSKoQP60up7v3y1P1d3JIQ==/109951173234747322.jpg", "maxbr": 999000, "fee": 1, "source": "netease"}, {"id": 2600493765, "title": "恋人", "artist": "李荣浩", "duration": 275912, "cover": "https://p2.music.126.net/0bk3Iqe2OZGBH2Iuyx7RzA==/109951170045577565.jpg", "maxbr": 999000, "fee": 1, "source": "netease"}, {"id": 1334270252, "title": "谢谢一辈子", "artist": "成龙", "duration": 292905, "cover": "https://p2.music.126.net/zNPtqdQ2XSVApEYZJUgMeQ==/109951163736768613.jpg", "maxbr": 999000, "fee": 1, "source": "netease"}, {"id": 167691, "title": "天龙八部之宿敌", "artist": "许嵩", "duration": 263340, "cover": "https://p2.music.126.net/Ezo6K3rPFowvnkDtxf-w6Q==/109951172321459335.jpg", "maxbr": 999000, "fee": 1, "source": "netease"}, {"id": 27867073, "title": "연애의 조건 (LOVE OPTIONS)", "artist": "BESTie", "duration": 194118, "cover": "https://p2.music.126.net/qQzg5t51Hqbv_oiyNcGT9Q==/109951174317388290.jpg", "maxbr": 999000, "fee": 1, "source": "netease"}, {"id": 3342319503, "title": "明知故犯", "artist": "Max李玄", "duration": 166416, "cover": "https://p2.music.126.net/H2DFRdwP2y5SuCAn-Tuikw==/109951172568091306.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}], "playlists": [{"id": 691394551, "name": "那人那景都将在遗忘中重新拾起", "cover": "https://p1.music.126.net/LmEn2OfY3SbJ96t-FU2_Pw==/109951164026376663.jpg", "count": 96}, {"id": 123243715, "name": "[声线] 空 灵 女 声", "cover": "https://p1.music.126.net/3RANMlMM-udSsHyInyVbrQ==/528865105234307.jpg", "count": 59}, {"id": 3136179094, "name": "华语经典丨不容错过的神级Live现场", "cover": "https://p1.music.126.net/8g2Pn9Xw1m7cFhxOlc3BMg==/109951167875709379.jpg", "count": 113}, {"id": 2015408138, "name": "爱情不卑微不施舍，别以为你是谁", "cover": "https://p1.music.126.net/cMStfVtF2S9BweyhlcHKnQ==/109951163124871887.jpg", "count": 113}, {"id": 2430524968, "name": "别急，甜甜的恋爱马上就轮到你了", "cover": "https://p1.music.126.net/vZ5ef3WzRneTTydXSzPauQ==/109951165994871935.jpg", "count": 306}, {"id": 717848220, "name": "Trap Remix丨当欧美热单遇上毒性低音", "cover": "https://p1.music.126.net/zrMDwLyZk17F3unB8ZyYYQ==/18872017579261383.jpg", "count": 78}, {"id": 129627424, "name": "如果你想听民谣，可以从这些歌曲开始。", "cover": "https://p1.music.126.net/KzeifdqziIovPjKqtEOdVA==/3274345632105421.jpg", "count": 110}, {"id": 606061417, "name": "『纯音』世界本来很静，喧闹的是人心", "cover": "https://p1.music.126.net/tq2fMWkShhtIVpwW77_Q7A==/18713687906560937.jpg", "count": 46}, {"id": 443637511, "name": "欧美轻快小调//让烦恼随风飘散", "cover": "https://p1.music.126.net/nfQKnQ4qCy2sDSDsSSYCzA==/18776360069195764.jpg", "count": 15}, {"id": 7487805161, "name": "说不出口的话歌词一句一句都替你讲了", "cover": "https://p1.music.126.net/Uv5ovfOWKt-5X_9zWJSE1Q==/109951174482979039.jpg", "count": 86}, {"id": 2088799380, "name": "日系温柔女声| 沐浴在歌声中的暖阳下", "cover": "https://p1.music.126.net/Y2nqa5UA22IQzoOX6cWIpg==/109951164395932097.jpg", "count": 123}, {"id": 115900031, "name": "【健身运动】必备单曲", "cover": "https://p1.music.126.net/6u3Pl-NDyZpMn0zmS2Qkdw==/3298534890107663.jpg", "count": 309}], "chartName": "网易云 · 热歌榜", "chart": [{"id": 2163210456, "title": "两 难", "artist": "加木", "duration": 170000, "cover": "https://p2.music.126.net/Qvenb5t_hL37b7hRfscjaw==/109951169686160429.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}, {"id": 3462903358, "title": "成全", "artist": "江辰", "duration": 220753, "cover": "https://p2.music.126.net/KEyTobXu64eE_5XKe1Wtsw==/109951174306188045.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}, {"id": 1842728629, "title": "如果呢", "artist": "郑润泽", "duration": 257532, "cover": "https://p2.music.126.net/-xMsNLpquZTmMZlIztTgHg==/109951165953469081.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}, {"id": 1973665667, "title": "海屿你", "artist": "马也_Crabbit", "duration": 295940, "cover": "https://p2.music.126.net/RfguLkQJ8aMVkiIaxdy70Q==/109951170483263672.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}, {"id": 2729390570, "title": "伞", "artist": "江辰", "duration": 209017, "cover": "https://p2.music.126.net/nl3_xgb3EkQ8E_PBPeKxSg==/109951172477768747.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}, {"id": 1851652156, "title": "忘不掉的你", "artist": "h3R3", "duration": 172173, "cover": "https://p2.music.126.net/4BCskpY6Rmm-QReHnY8W6Q==/109951166071009318.jpg", "maxbr": 999000, "fee": 1, "source": "netease"}, {"id": 2041026502, "title": "愿与愁", "artist": "林俊杰", "duration": 231586, "cover": "https://p2.music.126.net/vtnI8JpimWnZSzkXdmIB3w==/109951168558210782.jpg", "maxbr": 999000, "fee": 1, "source": "netease"}, {"id": 287398, "title": "我不难过", "artist": "孙燕姿", "duration": 320400, "cover": "https://p2.music.126.net/Pzxy6py26NgNmhJjYMf2RQ==/109951169724216323.jpg", "maxbr": 999000, "fee": 1, "source": "netease"}, {"id": 2741144144, "title": "99", "artist": "TizzyT", "duration": 282188, "cover": "https://p2.music.126.net/D-kiZM7mbHrqdB6X8Yoi8Q==/109951171947326885.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}, {"id": 3382908505, "title": "玻璃", "artist": "Gareth.T", "duration": 185040, "cover": "https://p2.music.126.net/MSKoQP60up7v3y1P1d3JIQ==/109951173234747322.jpg", "maxbr": 999000, "fee": 1, "source": "netease"}, {"id": 2600493765, "title": "恋人", "artist": "李荣浩", "duration": 275912, "cover": "https://p2.music.126.net/0bk3Iqe2OZGBH2Iuyx7RzA==/109951170045577565.jpg", "maxbr": 999000, "fee": 1, "source": "netease"}, {"id": 1334270252, "title": "谢谢一辈子", "artist": "成龙", "duration": 292905, "cover": "https://p2.music.126.net/zNPtqdQ2XSVApEYZJUgMeQ==/109951163736768613.jpg", "maxbr": 999000, "fee": 1, "source": "netease"}, {"id": 167691, "title": "天龙八部之宿敌", "artist": "许嵩", "duration": 263340, "cover": "https://p2.music.126.net/Ezo6K3rPFowvnkDtxf-w6Q==/109951172321459335.jpg", "maxbr": 999000, "fee": 1, "source": "netease"}, {"id": 27867073, "title": "연애의 조건 (LOVE OPTIONS)", "artist": "BESTie", "duration": 194118, "cover": "https://p2.music.126.net/qQzg5t51Hqbv_oiyNcGT9Q==/109951174317388290.jpg", "maxbr": 999000, "fee": 1, "source": "netease"}, {"id": 3342319503, "title": "明知故犯", "artist": "Max李玄", "duration": 166416, "cover": "https://p2.music.126.net/H2DFRdwP2y5SuCAn-Tuikw==/109951172568091306.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}], "searchRecommend": [{"id": 3468913157, "title": "把烦恼带走", "artist": "ZT", "duration": 166933, "cover": "https://p1.music.126.net/wRD3YpmhEl38yyF9cP-NyA==/109951174393454388.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}, {"id": 3420071631, "title": "这么爱你为什么", "artist": "鯨", "duration": 160000, "cover": "https://p2.music.126.net/GxF30q8h5nyJCWKWNT2NQw==/109951173737674388.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}, {"id": 3415652573, "title": "MELTING SNOW 雪融", "artist": "曹唐果TANGGUO", "duration": 243200, "cover": "https://p2.music.126.net/NC9DtAnlrNU4N0HMs1YejQ==/109951173669904417.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}, {"id": 3419935234, "title": "Butterfly Girl", "artist": "phifi", "duration": 170232, "cover": "https://p2.music.126.net/0qkqDEWBqIMFwFAgo2a5GA==/109951173735118616.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}, {"id": 3418047421, "title": "失序爱", "artist": "Bunny killer", "duration": 136842, "cover": "https://p2.music.126.net/4Tb4O8ZnVEY37mmTbxvDCw==/109951173713468834.jpg", "maxbr": 999000, "fee": 0, "source": "netease"}, {"id": 3414449762, "title": "Brand New", "artist": "m9 / Rin / IceTeeth", "duration": 178320, "cover": "https://p2.music.126.net/xlqlzvQvqnRMd1nqWnzguQ==/109951173671249565.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}, {"id": 3412646418, "title": "纸飞机", "artist": "冰凝伞 / m9 / 阴雨天", "duration": 132799, "cover": "https://p2.music.126.net/QArlShe4W638Ru1J-HKc2Q==/109951173652463026.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}, {"id": 3408856810, "title": "不擅生长的树", "artist": "房东的猫", "duration": 278858, "cover": "https://p2.music.126.net/4_WWJJSmNBicnKbRzGjMEw==/109951173444248706.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}, {"id": 3409278275, "title": "宿草经年", "artist": "月引 / 璟轩 / 莺", "duration": 267022, "cover": "https://p2.music.126.net/6HqaXVCU5jOKKAEvs1FH2w==/109951173603048264.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}, {"id": 3408356724, "title": "倾斜的婚礼", "artist": "道雀Bzz", "duration": 174000, "cover": "https://p2.music.126.net/X7-vwRkiuB9rUZ6yfjbqFw==/109951173499156625.jpg", "maxbr": 999000, "fee": 8, "source": "netease"}]}
"""#
    private static let obj: [String: Any] = {
        (try? JSONSerialization.jsonObject(with: Data(raw.utf8))) as? [String: Any] ?? [:]
    }()
    static var recommend: [Song] { API.parseSongs(obj["recommend"], source: "netease") }
    static var chart: [Song] { API.parseSongs(obj["chart"], source: "netease") }
    static var searchRecommend: [Song] { API.parseSongs(obj["searchRecommend"], source: "netease") }
    static var chartName: String { obj["chartName"] as? String ?? "排行" }
    static var playlists: [PlaylistInfo] {
        ((obj["playlists"] as? [[String: Any]]) ?? []).compactMap { d in
            guard let id = (d["id"] as? NSNumber)?.int64Value else { return nil }
            return PlaylistInfo(id: id, name: d["name"] as? String ?? "",
                                cover: d["cover"] as? String ?? "",
                                count: (d["count"] as? NSNumber)?.intValue ?? 0, liked: false)
        }
    }
}

enum HomeCache {
    // 今日推荐缓存分开存：没同步一份默认的，同步后按 UID 一人一份
    // 用户的。同步了就只摆用户那份，默认预装/默认缓存一律不摆，
    // 不让用户推荐和默认推荐来回换、互相打架。
    private static let legacyRecommendKey = "homeRecommendCacheV1"
    private static let defaultRecommendKey = "homeDefaultRecommendCacheV2"
    private static func userRecommendKey(_ uid: String) -> String {
        "homeUserRecommendCacheV1-\(uid)"
    }
    private static let playlistsKey = "homeRecommendPlaylistsCacheV1"

    /// 冷启动第一帧还没拿到状态时，先按存着的 UID 决定摆哪份
    static var storedUID: String {
        UserDefaults.standard.string(forKey: "uid") ?? ""
    }

    private static func cachedRecommend(_ key: String) -> [Song] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let songs = try? JSONDecoder().decode([Song].self, from: data)
        else { return [] }
        var seen = Set<String>()
        return songs.filter { !$0.title.isEmpty && seen.insert($0.key).inserted }
    }

    static func recommend(uid: String) -> [Song] {
        // 旧版默认和用户共用一份缓存，分不清是谁的，直接扔掉不用
        UserDefaults.standard.removeObject(forKey: legacyRecommendKey)
        if uid.isEmpty {
            let cached = cachedRecommend(defaultRecommendKey)
            return cached.isEmpty ? SeedData.recommend : cached
        }
        // 同步后没有用户缓存就先空着等用户推荐，绝不拿默认的顶
        return cachedRecommend(userRecommendKey(uid))
    }

    static var playlists: [PlaylistInfo] {
        guard let data = UserDefaults.standard.data(forKey: playlistsKey),
              let list = try? JSONDecoder().decode([PlaylistInfo].self, from: data)
        else { return SeedData.playlists }
        var seen = Set<Int64>()
        let clean = list.filter { !$0.name.isEmpty && seen.insert($0.id).inserted }
        return clean.isEmpty ? SeedData.playlists : clean
    }

    static func saveRecommend(_ songs: [Song], uid: String) {
        var seen = Set<String>()
        let clean = songs.filter { !$0.title.isEmpty && seen.insert($0.key).inserted }
        guard !clean.isEmpty, let data = try? JSONEncoder().encode(clean) else { return }
        let key = uid.isEmpty ? defaultRecommendKey : userRecommendKey(uid)
        UserDefaults.standard.set(data, forKey: key)
    }

    static func savePlaylists(_ list: [PlaylistInfo]) {
        var seen = Set<Int64>()
        let clean = list.filter { !$0.name.isEmpty && seen.insert($0.id).inserted }
        guard !clean.isEmpty, let data = try? JSONEncoder().encode(clean) else { return }
        UserDefaults.standard.set(data, forKey: playlistsKey)
    }
}

/// 歌单缓存：打开过的歌单整单存本机（内存 + 磁盘），
/// 再打开先直接摆缓存的歌和封面，不转圈、不重新拉整单；
/// 缓存超过 15 分钟才在后台悄悄刷新，拿到新的才换，拿到空的留旧版。
/// 以前每次点进歌单都重新拉近千首 + 封面逐行重加载，体验太差。
struct CachedPlaylist: Codable {
    var name: String
    var cover: String
    var songs: [Song]
    var savedAt: Double
}

enum PlaylistCache {
    private static var memoryStore: [String: CachedPlaylist] = [:]
    private static let lock = NSLock()
    static let ttl: Double = 15 * 60

    private static var dir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let d = base.appendingPathComponent("PlaylistCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
    private static func file(_ key: String) -> URL {
        dir.appendingPathComponent(key.replacingOccurrences(of: "/", with: "_") + ".json")
    }

    static func memory(_ key: String) -> CachedPlaylist? {
        lock.lock(); defer { lock.unlock() }
        return memoryStore[key]
    }

    /// 冷启动点进艺人页/歌单页时同步读磁盘缓存，第一帧就摆歌，
    /// 不先转圈再冒出来。缓存文件不大（近千首约 200KB），解码很快。
    static func cached(_ key: String) -> CachedPlaylist? {
        if let hit = memory(key) { return hit }
        guard let data = try? Data(contentsOf: file(key)),
              let c = try? JSONDecoder().decode(CachedPlaylist.self, from: data),
              !c.songs.isEmpty else { return nil }
        lock.lock(); memoryStore[key] = c; lock.unlock()
        return c
    }

    /// 内存没有就读磁盘（后台读，不堵主线程），读到放进内存
    static func load(_ key: String) async -> CachedPlaylist? {
        if let hit = memory(key) { return hit }
        let url = file(key)
        let loaded = await Task.detached(priority: .userInitiated) { () -> CachedPlaylist? in
            guard let data = try? Data(contentsOf: url),
                  let c = try? JSONDecoder().decode(CachedPlaylist.self, from: data),
                  !c.songs.isEmpty else { return nil }
            return c
        }.value
        if let loaded {
            lock.lock(); memoryStore[key] = loaded; lock.unlock()
        }
        return loaded
    }

    static func isFresh(_ c: CachedPlaylist) -> Bool {
        Date().timeIntervalSince1970 - c.savedAt < ttl
    }

    static func save(key: String, name: String, cover: String, songs: [Song]) {
        guard !songs.isEmpty else { return }
        let c = CachedPlaylist(name: name, cover: cover, songs: songs,
                               savedAt: Date().timeIntervalSince1970)
        lock.lock(); memoryStore[key] = c; lock.unlock()
        let url = file(key)
        let dirURL = dir
        Task.detached(priority: .utility) {
            if let data = try? JSONEncoder().encode(c) {
                try? data.write(to: url, options: .atomic)
            }
            // 最多留 40 个歌单缓存，多了删最久没更新的
            let fm = FileManager.default
            if let files = try? fm.contentsOfDirectory(
                at: dirURL, includingPropertiesForKeys: [.contentModificationDateKey]),
               files.count > 40 {
                let sorted = files.sorted {
                    let a = (try? $0.resourceValues(forKeys: [.contentModificationDateKey]))?
                        .contentModificationDate ?? .distantPast
                    let b = (try? $1.resourceValues(forKeys: [.contentModificationDateKey]))?
                        .contentModificationDate ?? .distantPast
                    return a < b
                }
                for f in sorted.prefix(files.count - 40) { try? fm.removeItem(at: f) }
            }
        }
    }
}

struct LocalPlaylist: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var songs: [Song]
    // 网页版的排序/导入标记，跟着云端走，原生同步时不能冲掉
    var sortMode: String? = nil
    var sortAt: Double? = nil
    var neImported: Bool? = nil
    // 改名时间：云端合并时认新名字，旧云端名不盖回来；
    // 自定义封面存本机文件（PlaylistCoverStore），不进这份数据，
    // 同步/加歌/删歌都不碰它，自定义封面永远优先于第一首歌封面
    var nameAt: Double? = nil
}

struct AlbumInfo: Codable, Identifiable, Hashable {
    var id: Int64
    var name: String
    var cover: String
    var count: Int
    var publishTime: Double
    // 来源平台和平台自己的编号：网易云用数字 id，QQ 用 albumMID。
    // 可选字段，旧缓存里没有也能解，不会把已缓存专辑弄丢。
    var source: String? = nil
    var remoteId: String? = nil
    var artist: String? = nil
    var yearText: String {
        guard publishTime > 0 else { return "" }
        let d = Date(timeIntervalSince1970: publishTime / 1000)
        return String(Calendar.current.component(.year, from: d))
    }
}

/// 自建歌单封面：新建时选的照片存本机文件，不进云端同步数据，
/// 免得一张图把同步包撑大。按歌单 id 存，删歌单时一起删。
enum PlaylistCoverStore {
    private static var dir: URL {
        let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("PlaylistCovers", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
    private static func file(_ id: String) -> URL {
        dir.appendingPathComponent(id.replacingOccurrences(of: "/", with: "_") + ".jpg")
    }
    static func save(_ data: Data, for id: String) {
        guard let img = UIImage(data: data) else { return }
        let maxSide: CGFloat = 600
        let scale = min(1, maxSide / max(img.size.width, img.size.height))
        let size = CGSize(width: img.size.width * scale, height: img.size.height * scale)
        let resized = UIGraphicsImageRenderer(size: size).image { _ in
            img.draw(in: CGRect(origin: .zero, size: size))
        }
        guard let jpg = resized.jpegData(compressionQuality: 0.82) else { return }
        try? jpg.write(to: file(id), options: .atomic)
    }
    static func image(for id: String) -> UIImage? {
        guard let data = try? Data(contentsOf: file(id)) else { return nil }
        return UIImage(data: data)
    }
    static func remove(for id: String) {
        try? FileManager.default.removeItem(at: file(id))
    }
}

struct ArtistInfo: Codable, Identifiable, Hashable {
    var id: Int64
    var name: String
    var cover: String
    var alias: String
    var musicSize: Int
}

struct LyricWord: Hashable, Codable {
    var start: Double
    var duration: Double
    var text: String
}

struct LyricLine: Identifiable, Hashable, Codable {
    var time: Double
    var text: String
    var translation: String = ""
    var seq: Int = 0
    var words: [LyricWord] = []
    var id: Int { seq }
}

// MARK: - 播放音源（设置里单选/多选，至少留一个）

/// 网易云 / QQ音乐 / 酷我。默认三个都开（和以前一样）；
/// 关掉的源不参与搜歌、语音、播放匹配、封面和歌词匹配。
/// 歌单本身（同步来的歌单、本地歌单）不删歌，播的时候
/// 按这里选的源重新匹配同一首。
enum MusicSource {
    static let all = ["netease", "qq", "kuwo"]
    static let names = ["netease": "网易云", "qq": "QQ音乐",
                        "kuwo": "酷我"]
    private static let key = "selectedMusicSources"

    static func enabled() -> [String] {
        guard let saved = UserDefaults.standard.stringArray(forKey: key)
        else { return all }
        let clean = all.filter { saved.contains($0) }
        return clean.isEmpty ? all : clean
    }

    static func isEnabled(_ source: String) -> Bool {
        enabled().contains(source)
    }

    @discardableResult
    static func setEnabled(_ source: String, _ on: Bool) -> [String] {
        var next = enabled()
        if on {
            if !next.contains(source) { next.append(source) }
        } else if next.count > 1 {
            next.removeAll { $0 == source }
        }
        next = all.filter { next.contains($0) }
        UserDefaults.standard.set(next, forKey: key)
        return next
    }
}

// MARK: - 接口（走真站已有接口，网页版不动）

/// 同时最多几路搜封面，列表/瀑布一屏几十首不一起刷接口
actor SourceMatchGate {
    private let limit: Int
    private var running = 0
    private var waiters: [CheckedContinuation<Void, Never>] = []
    init(limit: Int) { self.limit = limit }
    func acquire() async {
        if running < limit { running += 1; return }
        await withCheckedContinuation { waiters.append($0) }
    }
    func release() {
        if waiters.isEmpty { running = max(0, running - 1) }
        else { waiters.removeFirst().resume() }
    }
}

enum API {
    static let base = "https://mmmmmof.us.ci"
    static let ua = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

    static func get(_ path: String, timeout: TimeInterval = 12) async -> [String: Any]? {
        guard let url = URL(string: base + path) else { return nil }
        var req = URLRequest(url: url)
        req.setValue(ua, forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = timeout
        guard let (data, _) = try? await URLSession.shared.data(for: req) else { return nil }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    static func post(_ path: String, body: [String: Any]) async -> [String: Any]? {
        guard let url = URL(string: base + path) else { return nil }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue(ua, forHTTPHeaderField: "User-Agent")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(base, forHTTPHeaderField: "Origin")
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        req.timeoutInterval = 30
        guard let (data, _) = try? await URLSession.shared.data(for: req) else { return nil }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    static func enc(_ s: String) -> String {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&=+")
        return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
    }

    /// http 地址升 https（ATS 会拦 http 音频/封面），不是 http(s) 的不要
    static func webURL(_ s: String) -> URL? {
        var t = s.trimmingCharacters(in: .whitespaces)
        if t.hasPrefix("http://") { t = "https://" + t.dropFirst(7) }
        guard t.hasPrefix("https://") else { return nil }
        return URL(string: t)
    }

    static var enabledSources: [String] { MusicSource.enabled() }
    static func sourceEnabled(_ source: String) -> Bool {
        MusicSource.isEnabled(source)
    }
    static var sourceSignature: String {
        enabledSources.joined(separator: ",")
    }

// MARK: 动态封面（各平台都找，能拿就抓，拿不到用静态封面）

private static var dynCoverCache: [String: (url: String, until: Date)] = [:]
private static var appleToken: (value: String, exp: Date)?
private static var neteaseGuest: (value: String, exp: Date)?
private static let dynLock = NSLock()

/// 动态封面地址：不管这首歌从哪个平台播，都去各平台找同一首的
/// 动态封面——网易云（歌曲级，游客身份）、QQ 音乐（专辑级）、
/// Apple Music（专辑级）三路一起找，认准同一首才用，
/// 本平台的优先。酷我/酷狗/Spotify 没有匿名能拿的动态封面
/// （酷狗只有它自己 App 本机缓存，Spotify 要登录 Cookie），
/// 不硬凑。对不上、没有，就回空，播放页照旧静态封面。
/// 网易云地址约半小时过期、QQ 约 6 小时，所以拿到只缓存 20 分钟，
/// 没拿到缓存 6 小时免得每首反复问。
static func dynamicCover(song: Song) async -> String {
let enabled = enabledSources
let key = enabled.joined(separator: ",") + "|" + song.title
    + "|" + song.artist
dynLock.lock()
if let hit = dynCoverCache[key], hit.until > Date() {
dynLock.unlock()
return hit.url
}
dynLock.unlock()
// 只去设置里选了的播放音源找；三个都开时才带 Apple Music
// （它不在播放音源选项里，单选/多选子集时不越界拿封面）
async let neTask: String = enabled.contains("netease")
    ? await neteaseDynamicCover(song: song) : ""
async let qqTask: String = enabled.contains("qq")
    ? await qqDynamicCover(song: song) : ""
async let appleTask: String = enabled.count == MusicSource.all.count
    ? await appleDynamicCover(title: song.title,
                              artist: song.artist) : ""
let found: [String: String] = ["netease": await neTask,
"qq": await qqTask,
"apple": await appleTask]
var order = song.source == "qq"
    ? ["qq", "netease", "apple"] : ["netease", "qq", "apple"]
order = order.filter {
    $0 == "apple" ? enabled.count == MusicSource.all.count
                  : enabled.contains($0)
}
let url = order.compactMap { found[$0] }.first { !$0.isEmpty } ?? ""
dynLock.lock()
dynCoverCache[key] = (url, Date().addingTimeInterval(
url.isEmpty ? 6 * 3600 : 20 * 60))
dynLock.unlock()
return url
}

/// 跨平台认同一首：歌名本体 + 歌手整名 + 版本 + 时长差，
/// 同 sameSong；一边没时长时歌名歌手版本都对上才认，
/// 短歌名没时长不认（同名别人的太多）。
private static func dynSameSong(_ c: Song, as song: Song) -> Bool {
if sameSong(c, as: song) { return true}
guard c.durationMs == 0 || song.durationMs == 0,
cleanTitle(c.title) == cleanTitle(song.title),
cleanTitle(song.title).count > 2,
versionMatches(c.title, song.title)
else { return false}
return !Set(artistTokens(c.artist))
.intersection(Set(artistTokens(song.artist))).isEmpty
}

private static func dynMatch(song: Song, source: String) async -> Song? {
if song.source == source { return song}
let hits = await search(song.artist + " " + song.title,
source: source, timeout: 6)
return hits.first { dynSameSong($0, as: song)}
}

// MARK: 静态封面按播放音源匹配

private static var matchedCoverCache: [String: String] = [:]
private static var matchedCoverInflight: [String: Task<String, Never>] = [:]
private static let matchedCoverLock = NSLock()
private static let matchedCoverGate = SourceMatchGate(limit: 4)

/// 这首歌在所选播放音源里的封面。原歌就是所选源的直接用；
/// 不是就去所选源严格认同一首拿封面，认不到回空（不拿
/// 没选的源的封面顶）。列表一屏很多行，同时只搜 4 首，
/// 认过的记内存，滑回去不重搜。
static func matchedCover(song: Song) async -> String {
    if sourceEnabled(song.source), !song.cover.isEmpty {
        return song.cover
    }
    let enabled = enabledSources
    let key = enabled.joined(separator: ",") + "|" + song.key
        + "|" + song.title + "|" + song.artist
        + "|" + String(song.durationMs)
    matchedCoverLock.lock()
    if let hit = matchedCoverCache[key] {
        matchedCoverLock.unlock()
        return hit
    }
    if let task = matchedCoverInflight[key] {
        matchedCoverLock.unlock()
        return await task.value
    }
    let task = Task<String, Never> {
        await matchedCoverGate.acquire()
        let cover = await searchMatchedCover(song: song,
                                             enabled: enabled)
        await matchedCoverGate.release()
        matchedCoverLock.lock()
        matchedCoverCache[key] = cover
        matchedCoverInflight[key] = nil
        matchedCoverLock.unlock()
        return cover
    }
    matchedCoverInflight[key] = task
    matchedCoverLock.unlock()
    return await task.value
}

private static func searchMatchedCover(song: Song,
                                       enabled: [String]) async -> String {
    let found: [String: String] = await withTaskGroup(
        of: (String, String).self) { group in
        for source in enabled {
            group.addTask {
                if song.source == source, !song.cover.isEmpty {
                    return (source, song.cover)
                }
                let hits = await search(song.artist + " " + song.title,
                                        source: source, timeout: 6)
                let candidates = hits.filter {
                    dynSameSong($0, as: song) && !$0.cover.isEmpty
                }.sorted {
                    let a = song.durationMs > 0 && $0.durationMs > 0
                        ? abs(song.durationMs - $0.durationMs) : Int.max
                    let b = song.durationMs > 0 && $1.durationMs > 0
                        ? abs(song.durationMs - $1.durationMs) : Int.max
                    return a < b
                }
                return (source, candidates.first?.cover ?? "")
            }
        }
        var out: [String: String] = [:]
        for await (source, cover) in group { out[source] = cover }
        return out
    }
    // 封面优先网易云、QQ、酷我（enabled 本来就是这个顺序）
    return enabled.compactMap { found[$0] }
        .first { !$0.isEmpty } ?? ""
}

/// 播放音源变了：旧源备好的地址/动态封面不能再用，
/// 全清掉，下一首按新选择重新匹配。下载好的歌不动。
static func clearSourceCaches() {
    dynLock.lock(); dynCoverCache = [:]; dynLock.unlock()
    matchedCoverLock.lock()
    matchedCoverCache = [:]
    matchedCoverLock.unlock()
    urlLock.lock()
    urlCache = [:]
    prepared = [:]
    warmQueue = []
    warmSeen = [:]
    urlLock.unlock()
}

// MARK: 网易云动态封面（游客身份）

private static func neteaseDynamicCover(song: Song) async -> String {
guard let match = await dynMatch(song: song, source: "netease"),
!match.remoteId.isEmpty,
match.remoteId.allSatisfy({ $0.isNumber})
else { return ""}
for _ in 0..<2 {
guard let guest = await neteaseGuestToken() else { return ""}
let (code, url) = await neteaseDynamicCoverFetch(
id: match.remoteId, guest: guest)
if code == 301 {
// 游客身份被拒：丢掉换一个再问一次
dynLock.lock()
if neteaseGuest?.value == guest { neteaseGuest = nil}
dynLock.unlock()
UserDefaults.standard.removeObject(
forKey: "neteaseGuestMusicA")
continue
}
return url
}
return ""
}

private static func neteaseDynamicCoverFetch(id: String, guest: String)
async -> (code: Int, url: String) {
guard let u = URL(string: "https://music.163.com/api/songplay/"
+ "dynamic-cover?songId=\(id)")
else { return (0, "")}
var req = URLRequest(url: u)
req.httpShouldHandleCookies = false
req.setValue(ua, forHTTPHeaderField: "User-Agent")
req.setValue("https://music.163.com/", forHTTPHeaderField: "Referer")
req.setValue("os=pc; MUSIC_A=\(guest)", forHTTPHeaderField: "Cookie")
req.timeoutInterval = 6
guard let (data, _) = try? await URLSession.shared.data(for: req),
let d = (try? JSONSerialization.jsonObject(with: data))
as? [String: Any],
let code = (d["code"] as? NSNumber)?.intValue
else { return (0, "")}
guard code == 200,
let inner = d["data"] as? [String: Any],
let v = inner["videoPlayUrl"] as? String,
let host = URL(string: v)?.host?.lowercased(),
host.hasSuffix(".music.126.net"),
webURL(v) != nil
else { return (code, "")}
return (code, v.hasPrefix("http://") ? "https://" + v.dropFirst(7) : v)
}

/// 网易云游客身份：/api/register/anonimous 发 MUSIC_A，
/// 存本机复用（半年有效），注册常被间歇拒绝，连试 3 次。
private static func neteaseGuestToken() async -> String? {
dynLock.lock()
if let g = neteaseGuest, g.exp > Date().addingTimeInterval(86_400) {
dynLock.unlock()
return g.value
}
dynLock.unlock()
if let saved = UserDefaults.standard.string(
forKey: "neteaseGuestMusicA"),!saved.isEmpty {
let exp = Date(timeIntervalSince1970: UserDefaults.standard
.double(forKey: "neteaseGuestExp"))
if exp > Date().addingTimeInterval(86_400) {
dynLock.lock()
neteaseGuest = (saved, exp)
dynLock.unlock()
return saved
}
}
for attempt in 0..<3 {
if attempt > 0 {
try? await Task.sleep(nanoseconds: 1_000_000_000)
}
if let fresh = await registerNeteaseGuest() {
dynLock.lock()
neteaseGuest = fresh
dynLock.unlock()
UserDefaults.standard.set(fresh.value,
forKey: "neteaseGuestMusicA")
UserDefaults.standard.set(fresh.exp.timeIntervalSince1970,
forKey: "neteaseGuestExp")
return fresh.value
}
}
return nil
}

private static func registerNeteaseGuest()
async -> (value: String, exp: Date)? {
let deviceID = (0..<26).map {
_ in String(format: "%02X", UInt8.random(in: 0...255))
}.joined()
// 游客注册 username 的混淆密钥是网易云客户端协议固定常量
let xorKey = Array("3go8&$8*3*3h0k(2)2".utf8)
let mixed = Array(deviceID.utf8).enumerated().map {
$0.element ^ xorKey[$0.offset % xorKey.count]
}
let digest = Data(Insecure.MD5.hash(data: Data(mixed)))
.base64EncodedString()
let username = Data("\(deviceID) \(digest)".utf8)
.base64EncodedString()
guard let encoded = username.addingPercentEncoding(
withAllowedCharacters:.alphanumerics),
let u = URL(string: "https://music.163.com/api/register/"
+ "anonimous?username=\(encoded)")
else { return nil}
var req = URLRequest(url: u)
req.httpShouldHandleCookies = false
req.setValue(ua, forHTTPHeaderField: "User-Agent")
req.setValue("https://music.163.com/", forHTTPHeaderField: "Referer")
req.setValue("os=pc", forHTTPHeaderField: "Cookie")
req.timeoutInterval = 6
guard let (data, resp) = try? await URLSession.shared.data(for: req),
let http = resp as? HTTPURLResponse, http.statusCode == 200,
let d = (try? JSONSerialization.jsonObject(with: data))
as? [String: Any],
(d["code"] as? NSNumber)?.intValue == 200,
let setCookie = http.value(forHTTPHeaderField: "Set-Cookie")
else { return nil}
let cookies = HTTPCookie.cookies(
withResponseHeaderFields: ["Set-Cookie": setCookie], for: u)
guard let cookie = cookies.first(
where: { $0.name == "MUSIC_A" && !$0.value.isEmpty})
else { return nil}
return (cookie.value,
cookie.expiresDate ?? Date().addingTimeInterval(150 * 86_400))
}

// MARK: QQ 音乐动态封面（专辑级）

private static func qqDynamicCover(song: Song) async -> String {
guard let match = await dynMatch(song: song, source: "qq")
else { return ""}
var albumMid = qqAlbumMid(fromCover: match.cover)
if albumMid.isEmpty {
albumMid = await qqAlbumMid(songMid: match.remoteId)
}
guard !albumMid.isEmpty,
let vid = await qqDynamicCoverVid(albumMid: albumMid),
!vid.isEmpty
else { return ""}
return await qqMvURL(vid: vid)
}

/// QQ 封面地址里 M000 后面那段就是专辑 mid
private static func qqAlbumMid(fromCover cover: String) -> String {
guard let r = cover.range(of: "M000") else { return ""}
let tail = cover[r.upperBound...]
let mid = tail.prefix { $0.isLetter || $0.isNumber}
return mid.count >= 10 ? String(mid) : ""
}

private static func qqAlbumMid(songMid: String) async -> String {
guard !songMid.isEmpty else { return ""}
let d = await externalJSON(
"https://c.y.qq.com/v8/fcg-bin/fcg_play_single_song.fcg"
+ "?songmid=\(enc(songMid))&format=json"
+ "&platform=yqq.json&needNewCode=0",
referer: "https://y.qq.com/", timeout: 6)
let first = (d?["data"] as? [[String: Any]])?.first
return (first?["album"] as? [String: Any])?["mid"] as? String ?? ""
}

private static func qqMusicu(body: [String: Any]) async -> [String: Any]? {
await externalJSON("https://u.y.qq.com/cgi-bin/musicu.fcg",
referer: "https://y.qq.com/", body: body,
timeout: 6)
}

private static func qqDynamicCoverVid(albumMid: String) async -> String? {
let comm: [String: Any] = ["ct": 11, "cv": "1003006",
"v": "1003006", "os_ver": "15",
"phonetype": "24122RKC7C",
"tmeAppID": "qqmusiclight",
"nettype": "NETWORK_WIFI", "udid": "0"]
let d = await qqMusicu(body: [
"comm": comm,
"request": ["method": "GetAlbumDetail",
"module": "music.musichallAlbum.AlbumInfoServer",
"param": ["albumMid": albumMid]]])
let data = (d?["request"] as? [String: Any])?["data"]
as? [String: Any]
let basic = data?["basicInfo"] as? [String: Any]
return (basic?["dynamicCoverVid"] as? String)?
.trimmingCharacters(in:.whitespaces)
}

/// vid 换 mp4 地址（带签名约 6 小时）：720 宽那档优先，
/// 画面 3:4 竖幅、中间是方形封面，播放页铺满裁中间。
private static func qqMvURL(vid: String) async -> String {
let d = await qqMusicu(body: [
"comm": ["ct": 24, "cv": 0],
"req": ["module": "music.stream.MvUrlProxy",
"method": "GetMvUrls", "param": ["vids": [vid]]]])
let byVid = (d?["req"] as? [String: Any])?["data"]
as? [String: Any]
let files = (byVid?[vid] as? [String: Any])?["mp4"]
as? [[String: Any]] ?? []
var byType: [Int: String] = [:]
for f in files {
guard let type = (f["filetype"] as? NSNumber)?.intValue,
let raw = (f["freeflow_url"] as? [String])?.first,
webURL(raw) != nil
else { continue}
byType[type] = raw.hasPrefix("http://") ? "https://" + raw.dropFirst(7) : raw
}
for type in [30, 20, 40, 10, 60] {
if let url = byType[type] { return url}
}
return ""
}

// MARK: Apple Music 动态封面（专辑级）

private static func appleWebToken() async -> String? {
dynLock.lock()
if let t = appleToken, t.exp > Date().addingTimeInterval(120) {
dynLock.unlock()
return t.value
}
dynLock.unlock()
func text(_ s: String) async -> String? {
guard let u = URL(string: s) else { return nil}
var req = URLRequest(url: u)
req.setValue(ua, forHTTPHeaderField: "User-Agent")
req.timeoutInterval = 8
guard let (data, _) = try? await URLSession.shared.data(for: req)
else { return nil}
return String(data: data, encoding:.utf8)
}
guard let home = await text("https://music.apple.com/us/browse"),
let bundle = firstMatch(home, #"/assets/index[^"']*\.js"#),
let js = await text("https://music.apple.com" + bundle),
let token = firstMatch(
js, #"eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+"#)
else { return nil}
var exp = Date().addingTimeInterval(3600)
let parts = token.split(separator: ".")
if parts.count == 3 {
var b64 = String(parts[1])
.replacingOccurrences(of: "-", with: "+")
.replacingOccurrences(of: "_", with: "/")
while b64.count % 4 != 0 { b64 += "="}
if let data = Data(base64Encoded: b64),
let payload = (try? JSONSerialization.jsonObject(with: data))
as? [String: Any],
let e = (payload["exp"] as? NSNumber)?.doubleValue {
exp = Date(timeIntervalSince1970: e)
}
}
dynLock.lock()
appleToken = (token, exp)
dynLock.unlock()
return token
}

private static func firstMatch(_ s: String, _ pattern: String) -> String? {
guard let re = try? NSRegularExpression(pattern: pattern),
let m = re.firstMatch(
in: s, range: NSRange(s.startIndex..., in: s)),
let r = Range(m.range, in: s)
else { return nil}
return String(s[r])
}

private static func appleGet(_ s: String, token: String) async
-> [String: Any]? {
guard let u = URL(string: s) else { return nil}
var req = URLRequest(url: u)
req.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
req.setValue("https://music.apple.com", forHTTPHeaderField: "Origin")
req.setValue("https://music.apple.com/", forHTTPHeaderField: "Referer")
req.setValue(ua, forHTTPHeaderField: "User-Agent")
req.timeoutInterval = 8
guard let (data, _) = try? await URLSession.shared.data(for: req)
else { return nil}
return (try? JSONSerialization.jsonObject(with: data))
as? [String: Any]
}

/// 对名：去空格标点、去括号里的版本字，大小写不分
private static func dynNorm(_ s: String) -> String {
var t = s.lowercased()
for pair in [("（", "）"), ("(", ")"), ("[", "]")] {
while let a = t.range(of: pair.0),
let b = t.range(of: pair.1,
range: a.upperBound..<t.endIndex) {
t.removeSubrange(a.lowerBound..<b.upperBound)
}
}
return t.filter { $0.isLetter || $0.isNumber}
}

private static func appleDynamicCover(title: String,
artist: String) async -> String {
guard let token = await appleWebToken() else { return ""}
let wantTitle = dynNorm(title)
let wantArtist = dynNorm(artist)
guard !wantTitle.isEmpty, !wantArtist.isEmpty else { return ""}
for region in ["cn", "us", "hk", "tw"] {
let term = enc(artist + " " + title)
guard let d = await appleGet(
"https://amp-api.music.apple.com/v1/catalog/\(region)/search"
+ "?term=\(term)&types=songs"
+ "&include%5Bsongs%5D=albums&limit=8&platform=web",
token: token),
let songs = ((d["results"] as? [String: Any])?["songs"]
as? [String: Any])?["data"] as? [[String: Any]]
else { continue}
for s in songs {
let attrs = s["attributes"] as? [String: Any] ?? [:]
let name = dynNorm(attrs["name"] as? String ?? "")
let singer = dynNorm(attrs["artistName"] as? String ?? "")
guard name == wantTitle,
singer.contains(wantArtist)
|| wantArtist.contains(singer),
let albumId = (((s["relationships"]
as? [String: Any])?["albums"] as? [String: Any])?["data"]
as? [[String: Any]])?.first?["id"] as? String
else { continue}
guard let ad = await appleGet(
"https://amp-api.music.apple.com/v1/catalog/\(region)"
+ "/albums/\(albumId)"
+ "?extend=editorialVideo&platform=web",
token: token),
let album = (ad["data"] as? [[String: Any]])?.first,
let editorial = (album["attributes"]
as? [String: Any])?["editorialVideo"]
as? [String: Any]
else { continue}
// 方形优先，没有用竖版；这张专辑没有就看下一首对上的
for shape in ["motionDetailSquare", "motionDetailTall"] {
if let video = (editorial[shape] as? [String: Any])?["video"]
as? String, webURL(video) != nil {
return video
}
}
}
}
return ""
}

    static func parseSongs(_ raw: Any?, source: String) -> [Song] {
        guard let list = raw as? [[String: Any]] else { return [] }
        return list.compactMap { d in
            if source == "qq" {
                guard let mid = d["mid"] as? String, !mid.isEmpty else { return nil }
                return Song(key: "qq:\(mid)", title: d["title"] as? String ?? "",
                            artist: d["artist"] as? String ?? "",
                            durationMs: (d["duration"] as? NSNumber)?.intValue ?? 0,
                            cover: d["cover"] as? String ?? "", source: "qq", remoteId: mid)
            }
            if source == "kuwo" {
                guard let rid = d["rid"] as? String, !rid.isEmpty else { return nil }
                let title = cleanKuwoText((d["title"] as? String) ?? (d["song"] as? String) ?? "")
                let artist = cleanKuwoText((d["artist"] as? String) ?? (d["singer"] as? String) ?? "")
                var dur = (d["duration"] as? NSNumber)?.intValue
                    ?? Int(d["duration"] as? String ?? "") ?? 0
                if dur == 0 {
                    let t = (d["time"] as? NSNumber)?.intValue
                        ?? Int(d["time"] as? String ?? "") ?? 0
                    dur = t * 1000
                }
                // 正版路封面在 picture，官方兜底路在 cover，都认
                let cover = (d["cover"] as? String) ?? (d["picture"] as? String) ?? ""
                return Song(key: "kuwo:\(rid)", title: title, artist: artist,
                            durationMs: dur, cover: cover,
                            source: "kuwo", remoteId: rid)
            }
            guard let idNum = d["id"] as? NSNumber else { return nil }
            let id = idNum.int64Value
            return Song(key: "netease:\(id)", title: d["title"] as? String ?? "",
                        artist: d["artist"] as? String ?? "",
                        durationMs: (d["duration"] as? NSNumber)?.intValue ?? 0,
                        cover: d["cover"] as? String ?? "", source: "netease",
                        remoteId: String(id))
        }.filter { !$0.title.isEmpty }
    }

    /// 酷我回来的字带实体和转义：&apos; 是撇号，\\& 是歌手分隔，
    /// 不清洗歌手就对不上、标题也难看
    static func cleanKuwoText(_ t: String) -> String {
        t.replacingOccurrences(of: "\\&", with: " / ")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&amp;", with: "&")
            .trimmingCharacters(in: .whitespaces)
    }

    static func search(_ q: String, source: String, offset: Int = 0,
                       timeout: TimeInterval = 12) async -> [Song] {
        // 没选的播放音源一律不搜：搜索页、语音、兜底、导入都走这里
        guard sourceEnabled(source) else { return [] }
        switch source {
        case "qq":
            return await qqSearch(q, offset: offset, timeout: timeout)
        case "kuwo":
            return await kuwoSearch(q, offset: offset, timeout: timeout)
        default:
            let d = await get("/api/search?q=\(enc(q))&offset=\(offset)", timeout: timeout)
            return parseSongs(d?["songs"], source: "netease")
        }
    }

    /// 盗版/另一版标记：翻唱、伴奏、片段、铃声、DJ、bootleg 等。
    /// 搜的词里自己带了这个标记（想找 Live/DJ 版）就不滤那一项。
    private static func isPirated(_ song: Song, query: String) -> Bool {
        let t = song.title.lowercased()
        let q = query.lowercased()
        let markers = ["cover:", "cover：", "翻唱", "伴奏", "ktv", "消音",
                       "片段", "铃声", "dj", "bootleg", "盗版", "非官方",
                       "unofficial", "搬运", "reupload", "纯音乐", "钢琴版",
                       "吉他版", "remix"]
        for m in markers where t.contains(m) && !q.contains(m) { return true }
        // 十几秒的片段/前奏不是正版整首
        if song.durationMs > 0, song.durationMs < 45_000 { return true }
        return false
    }

    /// 滤盗版、去重，正版整首排前面，Live/演唱会版排后面不删
    private static func cleanSearchResults(_ songs: [Song], query: String) -> [Song] {
        var seen = Set<String>()
        let kept = songs.filter { song in
            !isPirated(song, query: query) && seen.insert(song.key).inserted
        }
        let q = query.lowercased()
        func liveRank(_ song: Song) -> Int {
            let t = song.title.lowercased()
            let live = t.contains("live") || t.contains("演唱会")
                || t.contains("现场") || t.contains("demo")
            return live && !q.contains("live") && !q.contains("演唱会") ? 1 : 0
        }
        return kept.enumerated()
            .sorted { (liveRank($0.element), $0.offset) < (liveRank($1.element), $1.offset) }
            .map { $0.element }
    }

    /// 酷我搜索照网页：先走正版那路（oiapi，带封面/时长/专辑，
    /// 周杰伦搜出来全是正版整首），失败换 limit 重试，
    /// 还空才走本站转的酷我官方搜索兜底（那路没封面、
    /// 还混用户上传的盗版，必须滤）。
    /// 以前原生只走官方兜底那路，所以没封面、满屏盗版。
    private static func kuwoSearch(_ q: String, offset: Int = 0,
                                   timeout: TimeInterval) async -> [Song] {
        // 自动加载下一批：按页拿，offset 每批加 30
        let page = offset / 30 + 1
        for limit in [30, 10] {
            let d = await externalJSON(
                "https://oiapi.net/api/Kuwo?msg=\(enc(q))&page=\(page)&limit=\(limit)",
                referer: "https://www.kuwo.cn/", timeout: min(timeout, 7))
            let items = ((d?["data"] as? [String: Any])?["items"] as? [[String: Any]])
                ?? (d?["data"] as? [[String: Any]]) ?? []
            let songs = parseSongs(items, source: "kuwo")
            if !songs.isEmpty {
                return Array(cleanSearchResults(songs, query: q).prefix(30))
            }
        }
        // 后面页正版路没了就停，不拿第一页兜底重复摆
        if page > 1 { return [] }
        let d = await get("/api/kuwo-search?q=\(enc(q))", timeout: timeout)
        let songs = Array(cleanSearchResults(parseSongs(d?["songs"], source: "kuwo"),
                                             query: q).prefix(30))
        return await enrichKuwoCovers(songs)
    }

    /// 酷我缺封面的按 rid 拿专辑图地址补上（官方 pic 接口回图地址）
    private static func enrichKuwoCovers(_ songs: [Song]) async -> [Song] {
        var songs = songs
        let missing = songs.indices.filter { songs[$0].cover.isEmpty }
        guard !missing.isEmpty else { return songs }
        let filled: [(Int, String)] = await withTaskGroup(of: (Int, String).self) { group in
            for i in missing {
                group.addTask {
                    let rid = songs[i].remoteId.replacingOccurrences(of: "MUSIC_", with: "")
                    guard let url = URL(string:
                        "https://artistpicserver.kuwo.cn/pic.web?corp=kuwo&type=rid_pic&pictype=500&size=500&rid=\(rid)")
                    else { return (i, "") }
                    var req = URLRequest(url: url)
                    req.setValue(ua, forHTTPHeaderField: "User-Agent")
                    req.timeoutInterval = 4
                    guard let (data, _) = try? await URLSession.shared.data(for: req),
                          let text = String(data: data, encoding: .utf8)?
                            .trimmingCharacters(in: .whitespacesAndNewlines),
                          text.hasPrefix("http") else { return (i, "") }
                    return (i, text.hasPrefix("http://")
                            ? "https://" + text.dropFirst(7) : text)
                }
            }
            var out: [(Int, String)] = []
            for await item in group { out.append(item) }
            return out
        }
        for (i, cover) in filled where !cover.isEmpty { songs[i].cover = cover }
        return songs
    }

    /// QQ 搜索照网页多路一起跑：手机直连官方全量（带封面/时长）、
    /// 本站转联想+歌手歌单、meting（带封面）。按 mid 合并，
    /// 缺封面/时长的从别的路补，还缺的拿 qq-detail 补，
    /// 不再整片没封面没时长。
    private static func qqSearch(_ q: String, offset: Int = 0,
                                 timeout: TimeInterval) async -> [Song] {
        // 自动加载下一批：直连按页拿，本站和 meting 拿够数再切这一批
        let page = offset / 30 + 1
        async let directTask: [Song] = {
            let d = await externalJSON(
                "https://c.y.qq.com/soso/fcgi-bin/client_search_cp?ct=24&new_json=1&p=\(page)&n=30&w=\(enc(q))&format=json&inCharset=utf8&outCharset=utf-8",
                referer: "https://y.qq.com/", timeout: min(timeout, 6))
            let list = (((d?["data"] as? [String: Any])?["song"] as? [String: Any])?["list"]
                as? [[String: Any]]) ?? []
            return list.compactMap { it in
                guard let mid = (it["mid"] as? String) ?? (it["songmid"] as? String),
                      !mid.isEmpty else { return nil }
                let albumMid = (it["album"] as? [String: Any])?["mid"] as? String ?? ""
                return Song(key: "qq:\(mid)",
                            title: (it["name"] as? String) ?? (it["songname"] as? String) ?? "",
                            artist: ((it["singer"] as? [[String: Any]]) ?? [])
                                .compactMap { $0["name"] as? String }.joined(separator: " / "),
                            durationMs: ((it["interval"] as? NSNumber)?.intValue ?? 0) * 1000,
                            cover: albumMid.isEmpty ? ""
                                : "https://y.gtimg.cn/music/photo_new/T002R500x500M000\(albumMid).jpg",
                            source: "qq", remoteId: mid)
            }.filter { !$0.title.isEmpty }
        }()
        async let workerTask: [Song] = {
            let d = await get("/api/qq-search?q=\(enc(q))", timeout: timeout)
            return Array(parseSongs(d?["songs"], source: "qq")
                .dropFirst(offset).prefix(30))
        }()
        async let metingTask: [Song] = {
            let list = await externalJSONArray(
                "https://api.qijieya.cn/meting/?type=search&id=\(enc(q))&limit=\(offset + 30)&server=tencent",
                referer: "https://y.qq.com/", timeout: min(timeout, 8))
            return Array(list.compactMap { it in
                let url = it["url"] as? String ?? ""
                guard let mid = URLComponents(string: url)?
                    .queryItems?.first(where: { $0.name == "id" })?.value,
                      !mid.isEmpty else { return nil }
                // pic 里的 id 就是专辑 mid，直接拼官方封面
                let pic = it["pic"] as? String ?? ""
                let albumMid = URLComponents(string: pic)?
                    .queryItems?.first(where: { $0.name == "id" })?.value ?? ""
                return Song(key: "qq:\(mid)", title: it["name"] as? String ?? "",
                            artist: it["artist"] as? String ?? "",
                            durationMs: 0,
                            cover: albumMid.isEmpty ? pic
                                : "https://y.gtimg.cn/music/photo_new/T002R500x500M000\(albumMid).jpg",
                            source: "qq", remoteId: mid)
            }.filter { !$0.title.isEmpty }.dropFirst(offset).prefix(30))
        }()
        let lanes = await [directTask, workerTask, metingTask]
        // 合并：先到的路定顺序，后面的路只补缺的封面/时长
        var order: [String] = []
        var byKey: [String: Song] = [:]
        for lane in lanes {
            for song in lane {
                if var old = byKey[song.key] {
                    if old.cover.isEmpty { old.cover = song.cover }
                    if old.durationMs == 0 { old.durationMs = song.durationMs }
                    if old.artist.isEmpty { old.artist = song.artist }
                    byKey[song.key] = old
                } else {
                    byKey[song.key] = song
                    order.append(song.key)
                }
            }
        }
        var songs = Array(cleanSearchResults(order.compactMap { byKey[$0] },
                                             query: q).prefix(30))
        // 还缺封面/时长的，拿 qq-detail 补（只补缺的，不换歌）
        let missing = songs.indices.filter {
            songs[$0].cover.isEmpty || songs[$0].durationMs == 0
        }
        if !missing.isEmpty {
            let filled: [(Int, Int, String)] = await withTaskGroup(
                of: (Int, Int, String).self) { group in
                for i in missing {
                    group.addTask {
                        let d = await get("/api/qq-detail?mid=\(enc(songs[i].remoteId))",
                                          timeout: 4)
                        return (i, (d?["duration"] as? NSNumber)?.intValue ?? 0,
                                d?["cover"] as? String ?? "")
                    }
                }
                var out: [(Int, Int, String)] = []
                for await item in group { out.append(item) }
                return out
            }
            for (i, duration, cover) in filled {
                if songs[i].durationMs == 0 { songs[i].durationMs = duration }
                if songs[i].cover.isEmpty { songs[i].cover = cover }
            }
        }
        return songs
    }

    static func searchArtists(_ q: String) async -> [ArtistInfo] {
        // 艺人搜索是网易云的，没选网易云就不出艺人
        guard sourceEnabled("netease") else { return [] }
        let d = await get("/api/search-artist?q=\(enc(q))")
        guard let list = d?["artists"] as? [[String: Any]] else { return [] }
        return list.compactMap { a in
            guard let id = (a["id"] as? NSNumber)?.int64Value else { return nil }
            return ArtistInfo(id: id, name: a["name"] as? String ?? "",
                              cover: a["cover"] as? String ?? "",
                              alias: a["alias"] as? String ?? "",
                              musicSize: (a["musicSize"] as? NSNumber)?.intValue ?? 0)
        }
    }

    static func searchHome(source: String) async -> (chartName: String, chart: [Song], recommend: [Song]) {
        guard sourceEnabled(source) else { return ("排行", [], []) }
        let d = await get("/api/search-home?source=\(source)")
        var chart = parseSongs(d?["chart"], source: source)
        var recommend = parseSongs(d?["recommend"], source: source)
        if source == "kuwo" {
            // 酷我排行那路不带封面，按 rid 补
            chart = await enrichKuwoCovers(chart)
            recommend = await enrichKuwoCovers(recommend)
        }
        return (d?["chartName"] as? String ?? "排行", chart, recommend)
    }

    static func recommendSongs() async -> [Song] {
        if sourceEnabled("netease") {
            let d = await get("/api/recommend/songs")
            return parseSongs(d?["songs"], source: "netease")
        }
        // 没选网易云：推荐也从所选源的搜索首页拿
        guard let first = enabledSources.first else { return [] }
        return await searchHome(source: first).recommend
    }

    /// 同步后按喜欢的风格推荐：我喜欢里常听的歌手，每天换一批，
    /// 找这些歌手的歌，排除已喜欢的。只用用户风格的歌，
    /// 拿不够也不拿默认推荐补，免得两种推荐混在一起。
    static func styleRecommend(liked: [Song]) async -> [Song] {
        var freq: [String: Int] = [:]
        for s in liked {
            for part in s.artist.split(separator: "/") {
                let name = part.trimmingCharacters(in: .whitespaces)
                if !name.isEmpty { freq[name, default: 0] += 1 }
            }
        }
        let artists = freq.sorted { $0.value > $1.value }.prefix(6).map { $0.key }
        guard !artists.isEmpty else { return [] }
        let day = Int(Date().timeIntervalSince1970 / 86400)
        let start = artists.isEmpty ? 0 : day % artists.count
        let rotated = Array(artists[start...]) + Array(artists[..<start])
        let likedKeys = Set(liked.map { $0.key })
        // 6 个歌手一起搜，不一个一个排队等
        let buckets: [[Song]] = await withTaskGroup(of: (Int, [Song]).self) { group in
            for (i, artist) in rotated.enumerated() {
                group.addTask {
                    var merged: [Song] = []
                    var seen = Set<String>()
                    for source in enabledSources {
                        let hits = await search(artist, source: source).filter {
                            $0.artist.lowercased().contains(artist.lowercased()) && !likedKeys.contains($0.key)
                        }
                        for hit in hits where seen.insert(hit.key).inserted {
                            merged.append(hit)
                        }
                    }
                    return (i, Array(merged.prefix(15)))
                }
            }
            var slots = Array(repeating: [Song](), count: rotated.count)
            for await (i, hits) in group { slots[i] = hits }
            return slots
        }
        var out: [Song] = []
        var seen = Set<String>()
        var round = 0
        while out.count < 30 {
            var added = false
            for bucket in buckets where round < bucket.count {
                let s = bucket[round]
                if seen.insert(s.key).inserted { out.append(s); added = true }
                if out.count >= 30 { break }
            }
            if !added { break }
            round += 1
        }
        return out
    }

    static func recommendPlaylists() async -> [PlaylistInfo] {
        let d = await get("/api/recommend/playlists")
        guard let list = d?["playlists"] as? [[String: Any]] else { return [] }
        return list.compactMap { p in
            guard let id = (p["id"] as? NSNumber)?.int64Value else { return nil }
            return PlaylistInfo(id: id, name: p["name"] as? String ?? "",
                                cover: p["cover"] as? String ?? "",
                                count: (p["count"] as? NSNumber)?.intValue ?? 0, liked: false)
        }
    }

    static func playlistSongs(id: Int64) async -> (name: String, cover: String, songs: [Song]) {
        let d = await get("/api/playlist?id=\(id)")
        return (d?["name"] as? String ?? "", d?["cover"] as? String ?? "",
                parseSongs(d?["songs"], source: "netease"))
    }

    /// 直连平台公开接口（QQ 歌手歌/专辑）：原生没有跨域限制，
    /// 手机直接拿，不走本站中转。拿不到回 nil，上层用搜索兜底。
    static func externalJSON(_ urlString: String, referer: String,
                             body: [String: Any]? = nil,
                             timeout: TimeInterval = 12) async -> [String: Any]? {
        guard let url = URL(string: urlString) else { return nil }
        var req = URLRequest(url: url)
        req.setValue(ua, forHTTPHeaderField: "User-Agent")
        req.setValue(referer, forHTTPHeaderField: "Referer")
        req.timeoutInterval = timeout
        if let body {
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        }
        guard let (data, _) = try? await URLSession.shared.data(for: req) else { return nil }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    static func externalJSONArray(_ urlString: String, referer: String,
                                  timeout: TimeInterval = 12) async -> [[String: Any]] {
        guard let url = URL(string: urlString) else { return [] }
        var req = URLRequest(url: url)
        req.setValue(ua, forHTTPHeaderField: "User-Agent")
        req.setValue(referer, forHTTPHeaderField: "Referer")
        req.timeoutInterval = timeout
        guard let (data, _) = try? await URLSession.shared.data(for: req) else { return [] }
        return (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] ?? []
    }

    /// 歌手字段拆成一个个名字：合作曲「徐明浩 / GALI」拆开逐个认，
    /// 只认整名对上的，不认 Galil、Gali33 这种名字像的别人
    static func artistTokens(_ s: String) -> [String] {
        var t = s.replacingOccurrences(of: "\\&", with: "/")
        for sep in [" feat. ", " feat ", " ft. ", " featuring "] {
            t = t.replacingOccurrences(of: sep, with: "/", options: .caseInsensitive)
        }
        return t.components(separatedBy: CharacterSet(charactersIn: "/&、,，;；+"))
            .map { normalizeName($0) }
            .filter { !$0.isEmpty }
    }

    static func isSameArtist(_ song: Song, names: Set<String>) -> Bool {
        !names.isEmpty && !Set(artistTokens(song.artist)).intersection(names).isEmpty
    }

    /// 版本标记一致才算同一首：原版不认 Live/Remix/DJ/翻唱/伴奏那版
    static func versionMatches(_ a: String, _ b: String) -> Bool {
        let bad = ["dj", "live", "翻唱", "cover", "伴奏", "remix", "盗版",
                   "pirated", "bootleg", "unofficial", "ktv", "演唱会"]
        let at = a.lowercased(), bt = b.lowercased()
        for x in bad where at.contains(x) != bt.contains(x) { return false }
        func version(_ t: String) -> String {
            guard let i = t.firstIndex(where: { "（([".contains($0) }) else { return "" }
            return normalizeName(String(t[i...]))
        }
        let av = version(a), bv = version(b)
        if !av.isEmpty || !bv.isEmpty {
            for k in ["live", "remix", "伴奏", "翻唱", "cover", "dj", "sped", "slowed"]
            where av.contains(k) != bv.contains(k) { return false }
        }
        return true
    }

    /// 三平台歌曲合并去重：网易云热门顺序当底，QQ/酷我独有的歌
    /// 插到前 30 首后面（不埋到几百首末尾找不到）。同歌认法：
    /// 歌名本体一致 + 版本标记一致 + 歌手整名对上 + 时长差 ≤6 秒
    /// （短歌名 ≤4 秒）；一边没时长时歌名歌手版本都对上才算同歌。
    /// 重复的那首不重复摆，只把缺的封面/时长补到留下的那首上。
    static func mergeArtistSongs(base: [Song], extras: [Song]) -> [Song] {
        var merged = base
        var unique: [Song] = []
        var seenKeys = Set(base.map { $0.key })
        // 按歌名本体建索引，几百首底单不用每首全扫一遍
        var byTitle: [String: [Int]] = [:]
        for (i, song) in merged.enumerated() {
            byTitle[cleanTitle(song.title), default: []].append(i)
        }
        func isDup(_ s: Song, of e: Song) -> Bool {
            guard cleanTitle(e.title) == cleanTitle(s.title),
                  versionMatches(e.title, s.title),
                  !Set(artistTokens(e.artist)).intersection(artistTokens(s.artist)).isEmpty
            else { return false }
            if e.durationMs > 0 && s.durationMs > 0 {
                let limit = cleanTitle(s.title).count <= 2 ? 4000 : 6000
                if abs(e.durationMs - s.durationMs) > limit { return false }
            }
            return true
        }
        for s in extras {
            if !seenKeys.insert(s.key).inserted { continue }
            if let idxs = byTitle[cleanTitle(s.title)],
               let i = idxs.first(where: { isDup(s, of: merged[$0]) }) {
                if merged[i].cover.isEmpty { merged[i].cover = s.cover }
                if merged[i].durationMs == 0 { merged[i].durationMs = s.durationMs }
                continue
            }
            if let i = unique.firstIndex(where: { isDup(s, of: $0) }) {
                if unique[i].cover.isEmpty { unique[i].cover = s.cover }
                if unique[i].durationMs == 0 { unique[i].durationMs = s.durationMs }
                continue
            }
            unique.append(s)
        }
        if unique.isEmpty { return merged }
        merged.insert(contentsOf: unique, at: min(30, merged.count))
        return merged
    }

    /// 专辑合并：同名专辑只摆一张（缺的封面/首数/日期互相补），
    /// 最新发布在最前，没日期的排后面
    static func mergeAlbums(base: [AlbumInfo], extras: [AlbumInfo]) -> [AlbumInfo] {
        var out = base
        for a in extras where !a.name.isEmpty {
            if let i = out.firstIndex(where: {
                normalizeName($0.name) == normalizeName(a.name)
            }) {
                if out[i].cover.isEmpty { out[i].cover = a.cover }
                if out[i].count == 0 { out[i].count = a.count }
                if out[i].publishTime == 0 { out[i].publishTime = a.publishTime }
            } else {
                out.append(a)
            }
        }
        return out.sorted { x, y in
            if x.publishTime != y.publishTime { return x.publishTime > y.publishTime }
            return false
        }
    }

    /// QQ 这位歌手的歌和专辑：先联想找歌手（整名对上才认，
    /// 不认名字像的），认准 singerMid 后直连拿歌手歌单（热门序，
    /// 前 180 首）和专辑列表（最新在前，前 90 张）。
    /// 找不到歌手就退回 QQ 搜索、只留整名对上的歌。
    static func qqArtist(name: String, alias: String,
                         names: Set<String>) async -> (songs: [Song], albums: [AlbumInfo]) {
        if name.isEmpty || !sourceEnabled("qq") { return ([], []) }
        var singerMid = ""
        for q in [name, alias] where !q.isEmpty && singerMid.isEmpty {
            let d = await externalJSON(
                "https://c.y.qq.com/splcloud/fcgi-bin/smartbox_new.fcg?key=\(enc(q))&format=json",
                referer: "https://y.qq.com/")
            let singers = (((d?["data"] as? [String: Any])?["singer"] as? [String: Any])?["itemlist"]
                as? [[String: Any]]) ?? []
            if let hit = singers.first(where: {
                names.contains(normalizeName($0["name"] as? String ?? ""))
            }), let mid = hit["mid"] as? String, !mid.isEmpty {
                singerMid = mid
            }
        }
        guard !singerMid.isEmpty else {
            let hits = await search(name, source: "qq").filter { isSameArtist($0, names: names) }
            return (hits, [])
        }
        async let songsTask = qqSingerSongs(mid: singerMid, names: names)
        async let albumsTask = qqSingerAlbums(mid: singerMid)
        let songs = await songsTask
        let albums = await albumsTask
        return (songs, albums)
    }

    private static func qqSingerSongs(mid: String, names: Set<String>) async -> [Song] {
        let pages: [[Song]] = await withTaskGroup(of: (Int, [Song]).self) { group in
            for (slot, begin) in [0, 60, 120].enumerated() {
                group.addTask {
                    let body: [String: Any] = [
                        "comm": ["ct": 24, "cv": 0],
                        "req_0": ["module": "musichall.song_list_server",
                                  "method": "GetSingerSongList",
                                  "param": ["singerMid": mid, "begin": begin,
                                            "num": 60, "order": 1]],
                    ]
                    let d = await externalJSON("https://u.y.qq.com/cgi-bin/musicu.fcg",
                                               referer: "https://y.qq.com/", body: body)
                    let list = (((d?["req_0"] as? [String: Any])?["data"] as? [String: Any])?["songList"]
                        as? [[String: Any]]) ?? []
                    let songs = list.compactMap { row -> Song? in
                        guard let info = row["songInfo"] as? [String: Any],
                              let songMid = info["mid"] as? String, !songMid.isEmpty
                        else { return nil }
                        let singers = (info["singer"] as? [[String: Any]]) ?? []
                        let artist = singers.compactMap { $0["name"] as? String }
                            .filter { !$0.isEmpty }.joined(separator: " / ")
                        let albumMid = (info["album"] as? [String: Any])?["mid"] as? String ?? ""
                        return Song(
                            key: "qq:\(songMid)",
                            title: (info["name"] as? String) ?? (info["title"] as? String) ?? "",
                            artist: artist,
                            durationMs: ((info["interval"] as? NSNumber)?.intValue ?? 0) * 1000,
                            cover: albumMid.isEmpty ? ""
                                : "https://y.gtimg.cn/music/photo_new/T002R500x500M000\(albumMid).jpg",
                            source: "qq", remoteId: songMid)
                    }.filter { !$0.title.isEmpty && isSameArtist($0, names: names) }
                    return (slot, songs)
                }
            }
            var slots = Array(repeating: [Song](), count: 3)
            for await (slot, songs) in group { slots[slot] = songs }
            return slots
        }
        var out: [Song] = []
        var seen = Set<String>()
        for page in pages {
            for song in page where seen.insert(song.key).inserted { out.append(song) }
        }
        return out
    }

    private static func qqSingerAlbums(mid: String) async -> [AlbumInfo] {
        let pages: [[AlbumInfo]] = await withTaskGroup(of: (Int, [AlbumInfo]).self) { group in
            for (slot, begin) in [0, 30, 60].enumerated() {
                group.addTask {
                    let d = await externalJSON(
                        "https://c.y.qq.com/v8/fcg-bin/fcg_v8_singer_album.fcg?singermid=\(mid)&order=time&begin=\(begin)&num=30&format=json",
                        referer: "https://y.qq.com/")
                    let list = ((d?["data"] as? [String: Any])?["list"] as? [[String: Any]]) ?? []
                    let fmt = DateFormatter()
                    fmt.dateFormat = "yyyy-MM-dd"
                    fmt.locale = Locale(identifier: "en_US_POSIX")
                    let albums = list.compactMap { a -> AlbumInfo? in
                        guard let albumMid = a["albumMID"] as? String, !albumMid.isEmpty,
                              let albumName = a["albumName"] as? String, !albumName.isEmpty
                        else { return nil }
                        // 只留这位歌手真参与的专辑（合作专辑也算）
                        let singers = (a["singers"] as? [[String: Any]]) ?? []
                        if !singers.isEmpty,
                           !singers.contains(where: { ($0["singer_mid"] as? String) == mid }) {
                            return nil
                        }
                        let pub = (a["pubTime"] as? String).flatMap { fmt.date(from: $0) }
                        return AlbumInfo(
                            id: Int64(a["albumID"] as? String ?? "") ?? 0,
                            name: albumName,
                            cover: "https://y.gtimg.cn/music/photo_new/T002R500x500M000\(albumMid).jpg",
                            count: 0,
                            publishTime: pub.map { $0.timeIntervalSince1970 * 1000 } ?? 0,
                            source: "qq", remoteId: albumMid,
                            artist: a["singerName"] as? String ?? "")
                    }
                    return (slot, albums)
                }
            }
            var slots = Array(repeating: [AlbumInfo](), count: 3)
            for await (slot, albums) in group { slots[slot] = albums }
            return slots
        }
        var out: [AlbumInfo] = []
        var seen = Set<String>()
        for page in pages {
            for album in page where seen.insert(album.remoteId ?? album.name).inserted {
                out.append(album)
            }
        }
        return out
    }

    /// 酷我这位歌手的歌：酷我没有能直连的歌手页接口，走酷我搜索
    /// 拿，只留歌手整名对上的（合作曲拆开认），名字像的别人不要
    static func kuwoArtistSongs(name: String, alias: String,
                                names: Set<String>) async -> [Song] {
        if name.isEmpty { return [] }
        var queries = [name]
        if !alias.isEmpty && normalizeName(alias) != normalizeName(name) {
            queries.append(alias)
        }
        var out: [Song] = []
        var seen = Set<String>()
        for q in queries {
            for song in await search(q, source: "kuwo")
            where isSameArtist(song, names: names) && seen.insert(song.key).inserted {
                out.append(song)
            }
        }
        return out
    }

    static func artistSongs(id: Int64, name: String = "",
                            alias: String = "") async -> (name: String, cover: String, songs: [Song]) {
        let r = await artistDetail(id: id, name: name, alias: alias)
        return (r.name, r.cover, r.songs)
    }

    /// 艺人页三平台一起接：网易云全部歌曲（热门在前、分页拿全）
    /// + QQ 歌手歌/专辑 + 酷我搜索认准同艺人的歌，三路一起拿，
    /// 合并去重不重复摆，专辑合并最新在前。点哪首都是原平台的歌，
    /// 播不了再走严格同歌兜底，不换翻唱。
    static func artistDetail(id: Int64, name: String = "",
                             alias: String = "") async -> (name: String, cover: String, songs: [Song], albums: [AlbumInfo]) {
        let names = Set([name, alias].map { normalizeName($0) }.filter { !$0.isEmpty })
        let enabled = enabledSources
        async let neTask: (name: String, cover: String, songs: [Song], albums: [AlbumInfo]) =
            enabled.contains("netease")
                ? await neteaseArtistDetail(id: id)
                : ("", "", [], [])
        async let qqTask = qqArtist(name: name, alias: alias, names: names)
        async let kwTask = kuwoArtistSongs(name: name, alias: alias, names: names)
        let ne = await neTask
        let qq = await qqTask
        let kw = await kwTask
        // 只摆所选源的歌：第一个有歌的源当底，其余所选源补独有
        let buckets = [ne.songs, qq.songs, kw].filter { !$0.isEmpty }
        let songs = buckets.first.map {
            mergeArtistSongs(base: $0,
                             extras: Array(buckets.dropFirst()).flatMap { $0 })
        } ?? []
        let albums = mergeAlbums(base: ne.albums, extras: qq.albums)
        return (ne.name.isEmpty ? name : ne.name, ne.cover, songs, albums)
    }

    /// 网易云艺人全部歌曲 + 专辑，照网页接口
    private static func neteaseArtistDetail(id: Int64) async -> (name: String, cover: String, songs: [Song], albums: [AlbumInfo]) {
        let d = await get("/api/artist?id=\(id)")
        let artistName = d?["name"] as? String ?? ""
        let albums = ((d?["albums"] as? [[String: Any]]) ?? []).compactMap { a -> AlbumInfo? in
            guard let aid = (a["id"] as? NSNumber)?.int64Value else { return nil }
            return AlbumInfo(id: aid, name: a["name"] as? String ?? "",
                             cover: a["cover"] as? String ?? "",
                             count: (a["count"] as? NSNumber)?.intValue ?? 0,
                             publishTime: (a["publishTime"] as? NSNumber)?.doubleValue ?? 0,
                             source: "netease", remoteId: String(aid), artist: artistName)
        }
        return (artistName, d?["cover"] as? String ?? "",
                parseSongs(d?["songs"], source: "netease"), albums)
    }

    static func albumSongs(id: Int64) async -> (name: String, cover: String, artist: String, publishTime: Double, songs: [Song]) {
        guard sourceEnabled("netease") else { return ("", "", "", 0, []) }
        let d = await get("/api/album?id=\(id)")
        return (d?["name"] as? String ?? "", d?["cover"] as? String ?? "",
                d?["artist"] as? String ?? "",
                (d?["publishTime"] as? NSNumber)?.doubleValue ?? 0,
                parseSongs(d?["songs"], source: "netease"))
    }

    /// 专辑详情按来源拿：QQ 专辑直连 QQ 拿整张，网易云照旧。
    /// 点歌队列整张换成该专辑，歌都是原平台的，播不了严格同歌兜底。
    static func albumSongs(album: AlbumInfo) async -> (name: String, cover: String, artist: String, publishTime: Double, songs: [Song]) {
        // 专辑是没选的源的就不拿它的歌，免得点进去全是没选源
        if let src = album.source, !sourceEnabled(src) {
            return (album.name, "", album.artist ?? "",
                    album.publishTime, [])
        }
        if album.source == "qq", let mid = album.remoteId, !mid.isEmpty {
            let d = await externalJSON(
                "https://c.y.qq.com/v8/fcg-bin/fcg_v8_album_info_cp.fcg?albummid=\(mid)&format=json",
                referer: "https://y.qq.com/")
            let data = (d?["data"] as? [String: Any]) ?? [:]
            let list = (data["list"] as? [[String: Any]]) ?? []
            let songs = list.compactMap { row -> Song? in
                guard let songMid = row["songmid"] as? String, !songMid.isEmpty
                else { return nil }
                let singers = (row["singer"] as? [[String: Any]]) ?? []
                let artist = singers.compactMap { $0["name"] as? String }
                    .filter { !$0.isEmpty }.joined(separator: " / ")
                let albumMid = row["albummid"] as? String ?? mid
                return Song(
                    key: "qq:\(songMid)",
                    title: row["songname"] as? String ?? "",
                    artist: artist,
                    durationMs: ((row["interval"] as? NSNumber)?.intValue ?? 0) * 1000,
                    cover: "https://y.gtimg.cn/music/photo_new/T002R500x500M000\(albumMid).jpg",
                    source: "qq", remoteId: songMid)
            }.filter { !$0.title.isEmpty }
            let fmt = DateFormatter()
            fmt.dateFormat = "yyyy-MM-dd"
            fmt.locale = Locale(identifier: "en_US_POSIX")
            let pub = (data["aDate"] as? String).flatMap { fmt.date(from: $0) }
            return (data["name"] as? String ?? album.name,
                    album.cover,
                    data["singername"] as? String ?? album.artist ?? "",
                    pub.map { $0.timeIntervalSince1970 * 1000 } ?? album.publishTime,
                    songs)
        }
        return await albumSongs(id: album.id)
    }

    static func syncUser(uid: String) async -> (nickname: String, avatar: String, playlists: [PlaylistInfo])? {
        guard let d = await get("/api/sync/user?uid=\(enc(uid))"),
              (d["ok"] as? Bool) == true else { return nil }
        let list = (d["playlists"] as? [[String: Any]]) ?? []
        let pls = list.compactMap { p -> PlaylistInfo? in
            guard let id = (p["id"] as? NSNumber)?.int64Value else { return nil }
            return PlaylistInfo(id: id, name: p["name"] as? String ?? "",
                                cover: p["cover"] as? String ?? "",
                                count: (p["count"] as? NSNumber)?.intValue ?? 0,
                                liked: (p["liked"] as? Bool) ?? false)
        }
        return (d["nickname"] as? String ?? "", d["avatar"] as? String ?? "", pls)
    }

    // 播放地址缓存：拿一次地址要几秒（网易云独家歌还会拿不到），
    // 拿到的先存 5 分钟，点歌/切歌直接用；提前拿的也存这里。
    private static var urlCache: [String: (url: URL, at: Date)] = [:]
    private static var urlInflight: [String: Task<URL?, Never>] = [:]
    private static var urlInflightGen: [String: Int] = [:]
    private static var urlGen = 0
    private static let urlLock = NSLock()

    static func cachedPlayURL(key: String) -> URL? {
        urlLock.lock(); defer { urlLock.unlock() }
        guard let hit = urlCache[key], Date().timeIntervalSince(hit.at) < 300 else { return nil }
        return hit.url
    }

    private static func storePlayURL(_ url: URL, key: String) {
        urlLock.lock(); urlCache[key] = (url, Date()); urlLock.unlock()
    }

    /// 拿能播的地址：照网页竞速。酷我一路（严格同歌）、其他源一路
    /// （原源/同编号镜像/网易云QQ严格同歌）同时跑；酷我先到直接用，
    /// 其他源先到只扣 700ms 等酷我（酷我体验最快），扣满就用先到的。
    /// 每路都有短超时（搜索 4 秒、拿地址 3.5~4 秒），整首 8 秒封顶，
    /// 不再一路挂 20 秒把切歌卡死。同一首同时只拿一次，
    /// 提前拿还没完时点歌就等那一次；force 是看门狗换路，
    /// 不等旧那次、重新竞速。
    static func resolveURL(song: Song, force: Bool = false) async -> URL? {
        let knownSong = await withKnownDuration(song)
        // 本地缓存了就直接用本地文件，不拿网络地址、不等网络；
        // 时长对不上的旧盗版缓存删掉重新拿
        if let local = DiskCache.song.peekURL(for: song.key),
           ((try? FileManager.default.attributesOfItem(atPath: local.path)[.size] as? NSNumber)?.int64Value ?? 0) > 50_000 {
            if cachedDurationMatches(url: local, song: knownSong) {
                return local
            }
            DiskCache.song.remove(song.key)
        }
        if !force, let hit = cachedPlayURL(key: song.key) { return hit }
        urlLock.lock()
        if !force, let task = urlInflight[song.key] {
            urlLock.unlock()
            return await task.value
        }
        urlGen += 1
        let gen = urlGen
        let task = Task<URL?, Never> {
            let url = await racePlayURL(song: song)
            if let url { storePlayURL(url, key: song.key) }
            urlLock.lock()
            if urlInflightGen[song.key] == gen {
                urlInflight[song.key] = nil
                urlInflightGen[song.key] = nil
            }
            urlLock.unlock()
            return url
        }
        urlInflightGen[song.key] = gen
        urlInflight[song.key] = task
        urlLock.unlock()
        return await task.value
    }

    /// QQ 搜索歌时长常是 0：兜底认歌前先拿 qq-detail 补真时长。
    /// 《搁浅》原曲 240 秒没时长，酷我兜底路 DJ 版 151 秒
    /// 标题剥成「搁浅」、歌手写周杰伦，没时长可比就被当正版。
    private static func withKnownDuration(_ song: Song) async -> Song {
        if song.durationMs != 0 || song.source != "qq"
            || !sourceEnabled("qq") { return song }
        let detail = await get("/api/qq-detail?mid=\(enc(song.remoteId))",
                               timeout: 3.5)
        var result = song
        if let detail = detail,
           let duration = detail["duration"] as? NSNumber {
            result.durationMs = duration.intValue
        }
        return result
    }

    private static func racePlayURL(song: Song) async -> URL? {
        let knownSong = await withKnownDuration(song)
        // kind: 0 酷我路 / 1 其他路 / 2 扣满 / 3 封顶
        return await withTaskGroup(of: (Int, URL?).self, returning: URL?.self) { group in
            group.addTask { (0, await kuwoLane(song: knownSong)) }
            group.addTask { (1, await otherLane(song: knownSong)) }
            group.addTask {
                try? await Task.sleep(nanoseconds: 8_000_000_000)
                return (3, nil)
            }
            var held: URL?
            var kuwoDone = false
            var holdStarted = false
            for await (kind, url) in group {
                switch kind {
                case 0:
                    kuwoDone = true
                    if let url { group.cancelAll(); return url }
                    if let held { group.cancelAll(); return held }
                case 1:
                    if let url {
                        if kuwoDone { group.cancelAll(); return url }
                        held = url
                        if !holdStarted {
                            holdStarted = true
                            group.addTask {
                                try? await Task.sleep(nanoseconds: 700_000_000)
                                return (2, nil)
                            }
                        }
                    }
                case 2:
                    if let held { group.cancelAll(); return held }
                default:
                    group.cancelAll(); return held
                }
            }
            return held
        }
    }

    /// 酷我路：酷我歌拿自己的；别的源按严格同歌去酷我找，
    /// 三种写法（只歌名/无空格/有空格）并行搜，不串行等。
    private static func kuwoLane(song: Song) async -> URL? {
        guard sourceEnabled("kuwo") else { return nil }
        if song.source == "kuwo" { return await playURL(song: song) }
        let title = cleanTitle(song.title)
        let artist = firstArtist(song)
        var queries = [title, title + artist, "\(title) \(artist)"]
        var seenQ = Set<String>()
        queries = queries.filter { seenQ.insert($0).inserted }
        let hits = await parallelSearch(queries: queries, source: "kuwo", as: song)
        return await raceHitURLs(hits, as: song)
    }

    /// 其他路：原源、同编号镜像（网易云）、网易云/QQ 严格同歌，
    /// 谁先拿到用谁。镜像同编号原唱、128K，不认错歌。
    private static func otherLane(song: Song) async -> URL? {
        await withTaskGroup(of: URL?.self, returning: URL?.self) { group in
            if song.source != "kuwo", sourceEnabled(song.source) {
                group.addTask { await playURL(song: song) }
            }
            if song.source == "netease", sourceEnabled("netease") {
                group.addTask { await mirrorURL(song: song) }
            }
            group.addTask { await otherFallback(song: song) }
            for await url in group {
                if let url { group.cancelAll(); return url }
            }
            return nil
        }
    }

    private static func otherFallback(song: Song) async -> URL? {
        let title = cleanTitle(song.title)
        let artist = firstArtist(song)
        var lanes: [(String, String)] = []
        if song.source != "netease", sourceEnabled("netease") {
            lanes.append(("\(title) \(artist)", "netease"))
        }
        if song.source != "qq", sourceEnabled("qq") {
            lanes.append(("\(title) \(artist)", "qq"))
        }
        guard !lanes.isEmpty else { return nil }
        let hits = await withTaskGroup(of: [Song].self, returning: [Song].self) { group in
            for (q, src) in lanes {
                group.addTask {
                    await search(q, source: src, timeout: 4)
                        .filter { sourceMatch($0, as: song) }
                }
            }
            var all: [Song] = []
            for await part in group { all += part }
            return sortedHits(all, as: song)
        }
        return await raceHitURLs(hits, as: song)
    }

    private static func firstArtist(_ song: Song) -> String {
        song.artist.split(separator: "/").first
            .map { String($0).trimmingCharacters(in: .whitespaces) } ?? song.artist
    }

    private static func sortedHits(_ hits: [Song], as song: Song) -> [Song] {
        var seen = Set<String>()
        let uniq = hits.filter { seen.insert($0.key).inserted }
        return uniq.sorted {
            let a = song.durationMs > 0 && $0.durationMs > 0
                ? abs(song.durationMs - $0.durationMs) : Int.max
            let b = song.durationMs > 0 && $1.durationMs > 0
                ? abs(song.durationMs - $1.durationMs) : Int.max
            return a < b
        }
    }

    private static func parallelSearch(queries: [String], source: String,
                                       as song: Song) async -> [Song] {
        await withTaskGroup(of: [Song].self, returning: [Song].self) { group in
            for q in queries {
                group.addTask {
                    await search(q, source: source, timeout: 4)
                        .filter { sourceMatch($0, as: song) }
                }
            }
            var all: [Song] = []
            for await part in group { all += part }
            return sortedHits(all, as: song)
        }
    }

    /// 候选前 3 首同时拿地址，谁先拿到用谁，不一首首串行等。
    /// 只让时长最接近的那档一起竞速：正版差 0 秒时，
    /// 差几秒的另一版不许靠拿地址快抢先播。
    private static func raceHitURLs(_ hits: [Song], as song: Song) async -> URL? {
        var best = Int.max
        for hit in hits {
            let diff = abs(song.durationMs - hit.durationMs)
            if diff < best { best = diff }
        }
        if best == Int.max { best = 0 }
        var top: [Song] = []
        for hit in hits where abs(song.durationMs - hit.durationMs) <= best + 1000 {
            top.append(hit)
            if top.count >= 3 { break }
        }
        guard !top.isEmpty else { return nil }
        return await withTaskGroup(of: URL?.self, returning: URL?.self) { group in
            for hit in top { group.addTask { await playURL(song: hit) } }
            for await url in group {
                if let url { group.cancelAll(); return url }
            }
            return nil
        }
    }

    /// 同编号镜像 128K（照网页 gd 路）：独家歌官方拿不到时，
    /// 同一首原唱的小文件地址。只认 128 以内、不要 FLAC 大文件。
    private static func mirrorURL(song: Song) async -> URL? {
        for attempt in 0..<2 {
            if attempt > 0 {
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
            if Task.isCancelled { return nil }
            let u = "https://music-api.gdstudio.xyz/api.php?types=url&source=netease&id=\(song.remoteId)&br=128"
            guard let url = URL(string: u) else { return nil }
            var req = URLRequest(url: url)
            req.setValue(ua, forHTTPHeaderField: "User-Agent")
            req.timeoutInterval = 1.6
            guard let (data, _) = try? await URLSession.shared.data(for: req),
                  let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  let s = obj["url"] as? String,
                  let br = (obj["br"] as? NSNumber)?.intValue,
                  br > 0, br <= 128, usableAudioURL(s)
            else { continue }
            return webURL(s)
        }
        return nil
    }

    static func usableAudioURL(_ s: String) -> Bool {
        let t = s.lowercased()
        return (t.hasPrefix("http://") || t.hasPrefix("https://"))
            && !t.contains(".flac") && !t.contains("/m800") && !t.contains("/f000")
    }

    // MARK: 预备（地址 + 开头音频，照网页 warm）

    private static var warmQueue: [Song] = []
    private static var warmRunning = 0
    private static var warmSeen: [String: Date] = [:]
    private static var prepared: [String: (url: URL, item: AVPlayerItem, at: Date)] = [:]

    /// 屏幕上那行出现就备：滑到哪备到哪，4 路并行、去重、
    /// 5 分钟内备过的不重复备，不拖滑动、不刷爆接口。
    static func warmVisible(_ song: Song) {
        enqueueWarm([song], front: false)
    }

    /// 下一首/列表开头优先备，插到队头。
    static func prefetchPlayURLs(_ songs: [Song]) async {
        enqueueWarm(songs, front: true)
    }

    private static func enqueueWarm(_ songs: [Song], front: Bool) {
        urlLock.lock()
        let now = Date()
        var fresh: [Song] = []
        for song in songs {
            if cachedPlayURLLocked(key: song.key) != nil { continue }
            if DiskCache.song.peekURL(for: song.key) != nil { continue }
            if let at = warmSeen[song.key], now.timeIntervalSince(at) < 300 { continue }
            if warmQueue.contains(where: { $0.key == song.key }) { continue }
            warmSeen[song.key] = now
            fresh.append(song)
        }
        if front { warmQueue = fresh + warmQueue } else { warmQueue += fresh }
        if warmQueue.count > 60 {
            // 队尾没轮到的撤掉已备标记，下次滑回来还能再备
            for dropped in warmQueue[60...] { warmSeen[dropped.key] = nil }
            warmQueue = Array(warmQueue.prefix(60))
        }
        urlLock.unlock()
        pumpWarm()
    }

    private static func cachedPlayURLLocked(key: String) -> URL? {
        guard let hit = urlCache[key], Date().timeIntervalSince(hit.at) < 300
        else { return nil }
        return hit.url
    }

    private static func pumpWarm() {
        while true {
            urlLock.lock()
            guard warmRunning < 4, !warmQueue.isEmpty else {
                urlLock.unlock(); return
            }
            let song = warmQueue.removeFirst()
            warmRunning += 1
            urlLock.unlock()
            Task {
                await warmOne(song)
                urlLock.lock(); warmRunning -= 1; urlLock.unlock()
                pumpWarm()
            }
        }
    }

    /// 预备只备原源 + 酷我一路（照网页 kuwoOnly），不刷整套搜索；
    /// 地址备好再备开头：建好播放项预加载 + 拉开头 256KB，
    /// 点下去挂上就能出声。
    private static func warmOne(_ song: Song) async {
        var url: URL?
        if enabledSources.count < MusicSource.all.count {
            // 只选了部分源：预备也只按所选源匹配
            url = await resolveURL(song: song)
        } else {
            url = await playURL(song: song)
            if url == nil, song.source != "kuwo" {
                let known = await withKnownDuration(song)
                url = await kuwoLane(song: known)
                if let url { storePlayURL(url, key: song.key) }
            }
        }
        guard let url, !url.isFileURL else { return }
        prepareHead(song: song, url: url)
    }

    static func prepareHead(song: Song, url: URL) {
        urlLock.lock()
        if prepared[song.key]?.url != url {
            if prepared.count >= 24,
               let oldest = prepared.min(by: { $0.value.at < $1.value.at })?.key {
                prepared[oldest] = nil
            }
            let item = AVPlayerItem(url: url)
            item.preferredForwardBufferDuration = 4
            prepared[song.key] = (url, item, Date())
            item.asset.loadValuesAsynchronously(
                forKeys: ["playable", "tracks", "duration"]) {}
        }
        urlLock.unlock()
        // 开头 256KB 先拉一遍：连接和 CDN 边缘先热好
        Task.detached(priority: .utility) {
            var req = URLRequest(url: url)
            req.setValue(ua, forHTTPHeaderField: "User-Agent")
            req.setValue("bytes=0-262143", forHTTPHeaderField: "Range")
            req.timeoutInterval = 6
            _ = try? await URLSession.shared.data(for: req)
        }
    }

    /// 挂歌时拿预备好的播放项（用一次就撤，下次重新备）
    static func takePreparedItem(song: Song, url: URL) -> AVPlayerItem? {
        urlLock.lock(); defer { urlLock.unlock() }
        guard let hit = prepared[song.key], hit.url == url else { return nil }
        prepared[song.key] = nil
        return hit.item
    }

    static func forgetPlayURL(key: String) {
        urlLock.lock(); urlCache[key] = nil; urlLock.unlock()
    }

    /// 严格同歌兜底：歌名本体 + 歌手对上、时长差 ≤6 秒（短歌名 ≤4 秒），
    /// 不换翻唱/DJ/Live。酷我优先，其次网易云。
    /// 搜索写法多试几种（无空格/有空格/只歌名）：酷我搜「可爱女人周杰伦」
    /// 和「可爱女人 周杰伦」结果不一样，只试一种会漏掉原唱。
    static func normalizeName(_ t: String) -> String {
        t.lowercased().filter { !$0.isWhitespace && !"·・-—_.,，。'’\"“”".contains($0) }
    }
    /// 播放匹配认同一首：三个源都开照旧严格（两边都要时长）；
    /// 只选了部分源时，原歌可能没时长（QQ 搜索常没时长，
    /// 又不能去没选的 QQ 补），歌名歌手版本都对上、
    /// 歌名不短才认，短歌名没时长不认。
    static func sourceMatch(_ c: Song, as song: Song) -> Bool {
        if sameSong(c, as: song) { return true }
        guard enabledSources.count < MusicSource.all.count
        else { return false }
        return dynSameSong(c, as: song)
    }

    static func sameSong(_ c: Song, as song: Song) -> Bool {
        let title = cleanTitle(song.title)
        guard cleanTitle(c.title) == title else { return false }
        // 歌手整名对上才认：周杰伦♚ 这种名字里带原唱名的盗版不认
        let mine = Set(artistTokens(song.artist))
        let theirs = Set(artistTokens(c.artist))
        guard !mine.intersection(theirs).isEmpty else { return false }
        guard versionMatches(c.title, song.title) else { return false }
        // 两边都得有时长、差得在限内才认。没时长不认兜底：
        // 酷我官方兜底路会把 DJ/翻唱版标题剥干净、歌手写原唱，
        // 只看歌名歌手就会把盗版当正版（QQ《搁浅》151 秒 DJ 版）。
        guard song.durationMs > 0, c.durationMs > 0 else { return false }
        let limit = title.count <= 2 ? 4000 : 6000
        if abs(song.durationMs - c.durationMs) > limit { return false }
        return true
    }

    /// 本地缓存时长和原曲对得上才用，旧盗版缓存删掉重拿。
    /// 读不出时长就不动本地文件，别误删好缓存。
    static func cachedDurationMatches(url: URL, song: Song) -> Bool {
        if song.durationMs <= 0 { return true }
        let file: AVAudioFile
        do {
            file = try AVAudioFile(forReading: url)
        } catch {
            return true
        }
        let rate = file.fileFormat.sampleRate
        if rate <= 0 { return true }
        let seconds = Double(file.length) / rate
        if !seconds.isFinite || seconds <= 0 { return true }
        let limit: Double = cleanTitle(song.title).count <= 2 ? 4.0 : 6.0
        let want = Double(song.durationMs) / 1000.0
        return abs(seconds - want) <= limit
    }

    static func cleanTitlePublic(_ t: String) -> String { cleanTitle(t) }
    private static func cleanTitle(_ t: String) -> String {
        var s = t
        for sep in ["(", "（", "[", "【"] {
            if let r = s.range(of: sep) { s = String(s[..<r.lowerBound]) }
        }
        return s.trimmingCharacters(in: .whitespaces).lowercased()
    }

    /// 拿播放地址。网易云走本站 /api/url（128K 小文件）；QQ 走 qq-detail；
    /// 酷我走 mobi 128kmp3。拿不到返回 nil，上层再严格同歌兜底。
    static func playURL(song: Song) async -> URL? {
        guard sourceEnabled(song.source) else { return nil }
        if let hit = cachedPlayURL(key: song.key) { return hit }
        let url = await rawPlayURL(song: song)
        if let url { storePlayURL(url, key: song.key) }
        return url
    }

    private static func rawPlayURL(song: Song) async -> URL? {
        switch song.source {
        case "qq":
            let d = await get("/api/qq-detail?mid=\(enc(song.remoteId))", timeout: 3.5)
            if let u = d?["audioUrl"] as? String, usableAudioURL(u) { return webURL(u) }
            return nil
        case "kuwo":
            let rid = song.remoteId.replacingOccurrences(of: "MUSIC_", with: "")
            let u = "https://mobi.kuwo.cn/mobi.s?f=web&source=kwplayercar_ar_6.0.0.9_B_jiakong_vh.apk&from=PC&type=convert_url_with_sign&br=128kmp3&rid=\(rid)&user=C_APK_guanwang_\(Int(Date().timeIntervalSince1970))"
            guard let url = URL(string: u) else { return nil }
            var req = URLRequest(url: url)
            req.setValue(ua, forHTTPHeaderField: "User-Agent")
            req.timeoutInterval = 4
            guard let (data, _) = try? await URLSession.shared.data(for: req),
                  let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  let dd = obj["data"] as? [String: Any],
                  let s = dd["url"] as? String, s != "None", !s.isEmpty,
                  !s.lowercased().contains(".flac") else { return nil }
            return webURL(s)
        default:
            let d = await get("/api/url?id=\(song.remoteId)", timeout: 3.5)
            if let u = d?["url"] as? String, usableAudioURL(u) { return webURL(u) }
            return nil
        }
    }

    // 歌词缓存：以前歌词根本没存本机，每次点开都走网络拿，
    // 缓存歌断网播得出声却没歌词，在线也要等。现在拿过一次
    // 就存本机（含逐字和译文），点开先读本地，不等网络。
    private struct CachedLyrics: Codable {
        var at: Double
        var lines: [LyricLine]
    }
    private static var lyricMemory: [String: [LyricLine]] = [:]
    private static let lyricLock = NSLock()

    private static func lyricCacheKey(_ song: Song) -> String {
        song.key + "|" + sourceSignature
    }

    /// 同步读本地歌词（内存/磁盘），有就立刻摆，不等网络
    static func cachedLyrics(song: Song) -> [LyricLine]? {
        lyricLock.lock()
        let mem = lyricMemory[lyricCacheKey(song)]
        lyricLock.unlock()
        if let mem { return mem }
        guard let data = DiskCache.lyric.data(for: lyricCacheKey(song)),
              let cached = try? JSONDecoder().decode(CachedLyrics.self, from: data)
        else { return nil }
        // 空歌词只记 7 天（怕当时是接口抽风），有歌词一直用本地
        if cached.lines.isEmpty,
           Date().timeIntervalSince1970 - cached.at > 7 * 86_400 {
            return nil
        }
        lyricLock.lock(); lyricMemory[lyricCacheKey(song)] = cached.lines; lyricLock.unlock()
        return cached.lines
    }

    private static func storeLyrics(_ lines: [LyricLine], song: Song) {
        lyricLock.lock(); lyricMemory[lyricCacheKey(song)] = lines; lyricLock.unlock()
        let cached = CachedLyrics(at: Date().timeIntervalSince1970, lines: lines)
        if let data = try? JSONEncoder().encode(cached) {
            // 旧的空记录要能被新歌词换掉：先删再存。
            // 按所选源分开记，换源不拿旧源歌词顶
            DiskCache.lyric.remove(lyricCacheKey(song))
            DiskCache.lyric.store(data: data, for: lyricCacheKey(song))
        }
    }

    static func lyrics(song: Song) async -> [LyricLine] {
        if let local = cachedLyrics(song: song) { return local }
        let (lines, responded) = await fetchLyrics(song: song)
        // 接口真回了才记账：断网/接口没回不记空，免得以后永远没歌词
        if responded || !lines.isEmpty { storeLyrics(lines, song: song) }
        return lines
    }

    private static func fetchLyrics(song: Song) async -> ([LyricLine], Bool) {
        // 歌词也只从所选播放音源拿：选了网易云优先逐字+译文，
        // 没选网易云就只用 QQ 自己的逐行，酷我没有歌词接口
        if sourceEnabled("netease") {
            if song.source == "netease" {
                let (lines, responded) = await neteaseLyrics(id: song.remoteId)
                return (lines ?? [], responded)
            }
            async let own: ([LyricLine], Bool) = {
                if song.source == "qq", sourceEnabled("qq") {
                    let d = await get("/api/qq-detail?mid=\(enc(song.remoteId))")
                    return (parseLRC(d?["lyric"] as? String ?? ""), d != nil)
                }
                return ([], false)
            }()
            async let matched: ([LyricLine]?, Bool) = {
                let title = cleanTitle(song.title)
                let artist = firstArtist(song)
                let hits = await search("\(title) \(artist)", source: "netease")
                guard let hit = hits.first(where: { sourceMatch($0, as: song) })
                else { return (nil, !hits.isEmpty) }
                return await neteaseLyrics(id: hit.remoteId)
            }()
            let (m, mResponded) = await matched
            if let m, !m.isEmpty { return (m, true) }
            let (ownLines, ownResponded) = await own
            return (ownLines, ownResponded || mResponded)
        }
        guard sourceEnabled("qq") else { return ([], true) }
        var qqSong: Song? = song.source == "qq" ? song : nil
        if qqSong == nil {
            let hits = await search(firstArtist(song) + " " + cleanTitle(song.title),
                                    source: "qq")
            qqSong = hits.first { sourceMatch($0, as: song) }
            if qqSong == nil { return ([], !hits.isEmpty) }
        }
        guard let match = qqSong else { return ([], false) }
        let d = await get("/api/qq-detail?mid=\(enc(match.remoteId))")
        return (parseLRC(d?["lyric"] as? String ?? ""), d != nil)
    }

    private static func neteaseLyrics(id: String) async -> ([LyricLine]?, Bool) {
        let d = await get("/api/lyric?id=\(id)")
        guard let d else { return (nil, false) }
        let lrc = d["lyric"] as? String ?? ""
        let tlrc = d["tlyric"] as? String ?? ""
        let yrc = d["yrc"] as? String ?? ""
        let ytlrc = d["ytlrc"] as? String ?? ""
        let yrcLines = parseYRC(yrc)
        // 有真逐字（至少 3 句、3 句不止一个字）才用逐字那份当基准
        let useYrc = yrcLines.count >= 3
            && yrcLines.filter { $0.words.count > 1 }.count >= 3
        let base = useYrc ? yrcLines : parseLRC(lrc)
        if base.isEmpty { return (nil, true) }
        let transRaw = (useYrc && !parseLRC(ytlrc).isEmpty) ? ytlrc : tlrc
        let trans = parseLRC(transRaw)
        if trans.isEmpty { return (base, true) }
        // 译文按时间就近对齐（两份句首差零点几秒也对得上）
        let merged = base.map { line in
            var l = line
            if let t = trans.min(by: { abs($0.time - line.time) < abs($1.time - line.time) }),
               abs(t.time - line.time) < 1.2 {
                l.translation = t.text
            }
            return l
        }
        return (merged, true)
    }

    /// 逐字歌词 yrc：[句开始ms,句时长ms](字开始ms,字时长ms,0)字(…)字…
    static func parseYRC(_ text: String) -> [LyricLine] {
        var out: [LyricLine] = []
        for raw in text.split(separator: "\n") {
            let line = String(raw)
            guard line.hasPrefix("["), let close = line.firstIndex(of: "]") else { continue }
            let head = line[line.index(after: line.startIndex)..<close]
                .split(separator: ",")
            guard head.count >= 1, let startMs = Double(head[0]) else { continue }
            var rest = String(line[line.index(after: close)...])
            var words: [LyricWord] = []
            while rest.hasPrefix("(") {
                guard let c = rest.firstIndex(of: ")") else { break }
                let inside = rest[rest.index(after: rest.startIndex)..<c]
                    .split(separator: ",")
                rest = String(rest[rest.index(after: c)...])
                let nextParen = rest.firstIndex(of: "(") ?? rest.endIndex
                let w = String(rest[..<nextParen])
                rest = String(rest[nextParen...])
                if inside.count >= 2, let ws = Double(inside[0]),
                   let wd = Double(inside[1]), !w.isEmpty {
                    words.append(LyricWord(start: ws / 1000, duration: wd / 1000, text: w))
                }
            }
            let txt = words.map { $0.text }.joined()
                .trimmingCharacters(in: .whitespaces)
            if txt.isEmpty { continue }
            out.append(LyricLine(time: startMs / 1000, text: txt, words: words))
        }
        return out.sorted { $0.time < $1.time }.enumerated().map { i, line in
            var l = line; l.seq = i; return l
        }
    }

    static func parseLRC(_ text: String) -> [LyricLine] {
        var out: [LyricLine] = []
        for raw in text.split(separator: "\n") {
            var rest = String(raw)
            var times: [Double] = []
            while rest.hasPrefix("[") {
                guard let close = rest.firstIndex(of: "]") else { break }
                let inside = String(rest[rest.index(after: rest.startIndex)..<close])
                let parts = inside.split(separator: ":")
                if parts.count == 2, let m = Double(parts[0]), let s = Double(parts[1]) {
                    times.append(m * 60 + s)
                }
                rest = String(rest[rest.index(after: close)...])
            }
            let txt = rest.trimmingCharacters(in: .whitespaces)
            if txt.isEmpty { continue }
            for t in times { out.append(LyricLine(time: t, text: txt)) }
        }
        return out.sorted { $0.time < $1.time }.enumerated().map { i, line in
            var l = line; l.seq = i; return l
        }
    }
}

// MARK: - 本地缓存（歌曲 + 封面，超限删最久没用的）

final class DiskCache {
    /// 全 App 共用同一份实例：以前播放器、界面、接口各开一份同目录
    /// 缓存，账本互相覆盖，文件明明在、账上却查不到，点开又走网络。
    static let song = DiskCache(name: "SongCache")
    static let cover = DiskCache(name: "CoverCache")
    static let lyric = DiskCache(name: "LyricCache")
    let dir: URL
    private let indexFile: URL
    // key -> [size, lastUsed]。账本存缓存目录里的文件，每次改立刻落盘，
    // 不再攒 2 秒写 UserDefaults——进程被杀丢账后，旧版对账把文件
    // 当没账删掉/不认，封面 350 张过会儿变 200 多就是这么来的。
    // 现在磁盘文件是真相：启动扫目录，文件在就认账，数量只增不乱减。
    private var index: [String: [Double]] = [:]
    private var knownKeys: Set<String> = []
    private var knownFiles: Set<String> = []
    private var totalCached: Int64 = 0
    private let lock = NSLock()
    private func locked<T>(_ body: () -> T) -> T {
        lock.lock(); defer { lock.unlock() }; return body()
    }

    /// 旧账本可能有坏数（无穷大、负数、离谱大）：先洗干净，
    /// 不然 Int64(坏数) 在启动时直接崩。
    private static func cleanIndex(_ obj: [String: [Double]]) -> [String: [Double]] {
        var out: [String: [Double]] = [:]
        for (k, v) in obj where v.count >= 2 {
            let size = v[0], used = v[1]
            guard size.isFinite, used.isFinite, size > 0, size < 1e12 else { continue }
            out[k] = [size, min(max(used, 0), 4_102_444_800)]
        }
        return out
    }
    static func safeBytes(_ v: Double) -> Int64 {
        guard v.isFinite, v > 0 else { return 0 }
        return Int64(min(v, 1e12))
    }

    init(name: String) {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        dir = base.appendingPathComponent(name, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        indexFile = dir.appendingPathComponent("index.json")
        if let data = try? Data(contentsOf: indexFile),
           let obj = try? JSONDecoder().decode([String: [Double]].self, from: data) {
            index = Self.cleanIndex(obj)
        }
        // 旧版账在 UserDefaults，搬过来，别让老缓存变没账
        if index.isEmpty,
           let data = UserDefaults.standard.data(forKey: "cache-index-\(name)"),
           let obj = try? JSONDecoder().decode([String: [Double]].self, from: data) {
            index = Self.cleanIndex(obj)
        }
        // 启动第一帧只认账本，不扫盘、不写盘：扫几百个文件 + 逐个
        // 反推 key 是 O(n²)，还堵在 AppState 初始化里，启动慢/被杀
        // 就像闪退。账本里的本地文件照样能直接用（peek 按文件名认）。
        knownKeys = Set(index.keys)
        knownFiles = Set(index.keys.map { fileName(for: $0) })
        totalCached = index.values.reduce(0) { $0 + Self.safeBytes($1.first ?? 0) }
        // 对账放后台：文件在、账没有的补账，数量不乱减；
        // 只补不删，免得和正在存的新文件打架。
        let snapshot = index
        let dirURL = dir
        Task.detached(priority: .utility) { [weak self] in
            let fm = FileManager.default
            let files = (try? fm.contentsOfDirectory(
                at: dirURL, includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey])) ?? []
            // 文件名 -> 账里 key，一次建表，不逐文件扫全部 key
            var byFile: [String: String] = [:]
            for k in snapshot.keys {
                byFile[k.replacingOccurrences(of: ":", with: "_")
                    .replacingOccurrences(of: "/", with: "_")] = k
            }
            var found: [String: [Double]] = [:]
            for f in files where f.lastPathComponent != "index.json" {
                let vals = try? f.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
                let size = Double(vals?.fileSize ?? 0)
                guard size > 0, size < 1e12 else { continue }
                // 音频文件带扩展名（.mp3 等）：先剥掉再认账，
                // 不然对账把 key 认成带 .mp3 的，永远查不到
                var stem = f.lastPathComponent
                for ext in [".mp3", ".m4a", ".aac", ".flac", ".ogg", ".wav"]
                where stem.lowercased().hasSuffix(ext) {
                    stem = String(stem.dropLast(ext.count))
                }
                let key = byFile[stem]
                    ?? stem.replacingOccurrences(of: "_", with: ":")
                let used = vals?.contentModificationDate?.timeIntervalSince1970
                    ?? Date().timeIntervalSince1970
                found[key] = [size, snapshot[key]?.last ?? used]
            }
            guard let self, !found.isEmpty else { return }
            self.locked {
                for (k, v) in found where self.index[k] == nil {
                    self.index[k] = v
                }
                self.knownKeys = Set(self.index.keys)
                self.knownFiles = Set(self.index.keys.map { self.fileName(for: $0) })
                self.totalCached = self.index.values.reduce(0) {
                    $0 + Self.safeBytes($1.first ?? 0)
                }
                self.saveLocked()
            }
        }
    }

    private func fileName(for key: String) -> String {
        key.replacingOccurrences(of: ":", with: "_")
            .replacingOccurrences(of: "/", with: "_")
    }
    private func fileURL(for key: String) -> URL {
        dir.appendingPathComponent(fileName(for: key))
    }
    /// 本地真文件：无扩展名（旧版存的）和带音频扩展名的都认。
    /// 以前只认无扩展名那一个，带扩展名/账没对上的文件明明在
    /// 磁盘上却查不到，点开照样走网络等半天。
    func existingFileURL(for key: String) -> URL? {
        let base = fileURL(for: key)
        let fm = FileManager.default
        if fm.fileExists(atPath: base.path) { return base }
        for ext in ["mp3", "m4a", "aac", "flac", "ogg", "wav"] {
            let u = base.appendingPathExtension(ext)
            if fm.fileExists(atPath: u.path) { return u }
        }
        return nil
    }

    func cachedURL(for key: String) -> URL? {
        guard let u = existingFileURL(for: key) else { return nil }
        touch(key)
        return u
    }

    /// 只看有没有，不改账（列表行渲染时用，渲染里不能改数据）
    func peekURL(for key: String) -> URL? {
        // 账上有或磁盘上有都算本地有：账没对上时也不能当没缓存
        if locked({ knownFiles.contains(fileName(for: key)) }) {
            if let u = existingFileURL(for: key) { return u }
        }
        return existingFileURL(for: key)
    }

    /// 把旧版无扩展名的音频文件改名带上扩展名：AVPlayer 认不出
    /// 无扩展名文件类型时会挂着不出声，看着像缓存没用、点开卡。
    func renameToExt(_ key: String, ext: String) -> URL? {
        guard let cur = existingFileURL(for: key) else { return nil }
        if cur.pathExtension.lowercased() == ext { return cur }
        let dest = fileURL(for: key).appendingPathExtension(ext)
        try? FileManager.default.removeItem(at: dest)
        guard (try? FileManager.default.moveItem(at: cur, to: dest)) != nil
        else { return cur }
        locked {
            knownFiles.insert(dest.lastPathComponent)
        }
        return dest
    }

    func fileSize(for key: String) -> Int64 {
        locked { Self.safeBytes(index[key]?.first ?? 0) }
    }

    func remove(_ key: String) {
        locked {
            if let u = existingFileURL(for: key) {
                try? FileManager.default.removeItem(at: u)
            }
            try? FileManager.default.removeItem(at: fileURL(for: key))
            if let old = index.removeValue(forKey: key) {
                totalCached -= Self.safeBytes(old.first ?? 0)
            }
            knownKeys.remove(key); knownFiles.remove(fileName(for: key))
            saveLocked()
        }
    }

    func data(for key: String) -> Data? {
        guard let u = cachedURL(for: key) else { return nil }
        return try? Data(contentsOf: u)
    }

    func store(data: Data, for key: String) {
        // 本地已有就别动、别重写：缓存了就用本地那份
        if existingFileURL(for: key) != nil {
            touch(key)
            return
        }
        let u = fileURL(for: key)
        try? data.write(to: u, options: .atomic)
        locked {
            totalCached += Int64(data.count) - Self.safeBytes(index[key]?.first ?? 0)
            index[key] = [Double(data.count), Date().timeIntervalSince1970]
            knownKeys.insert(key); knownFiles.insert(fileName(for: key))
            saveLocked()
        }
    }

    func store(fileAt src: URL, for key: String, ext: String = "") {
        if existingFileURL(for: key) != nil {
            try? FileManager.default.removeItem(at: src)
            touch(key)
            return
        }
        // 音频带扩展名存，AVPlayer 一眼认出类型、本地秒播
        let u = ext.isEmpty ? fileURL(for: key)
            : fileURL(for: key).appendingPathExtension(ext)
        try? FileManager.default.removeItem(at: u)
        guard (try? FileManager.default.moveItem(at: src, to: u)) != nil else { return }
        let size = (try? FileManager.default.attributesOfItem(atPath: u.path)[.size] as? NSNumber)?.doubleValue ?? 0
        locked {
            totalCached += Self.safeBytes(size) - Self.safeBytes(index[key]?.first ?? 0)
            index[key] = [min(max(size, 0), 1e12), Date().timeIntervalSince1970]
            knownKeys.insert(key); knownFiles.insert(fileName(for: key))
            saveLocked()
        }
    }

    private func touch(_ key: String) {
        // 一分钟内只记一次，免得列表滑动时不停写盘
        locked {
            guard var v = index[key], v.count >= 2 else { return }
            let now = Date().timeIntervalSince1970
            guard now - (v.last ?? 0) > 60 else { return }
            v[1] = now; index[key] = v; saveLocked()
        }
    }

    var totalBytes: Int64 { locked { totalCached } }
    var count: Int { locked { index.count } }

    /// 超出上限才删最久没用的，keepKey（正在播）不删。
    /// 封面不再调这个（见 CoverImage）：封面缓存了别动，
    /// 只在她手动点清除时清。歌曲按她设的上限走。
    func prune(limitBytes: Int64, keepKey: String? = nil) {
        locked {
            var total = totalCached
            if total <= limitBytes { return }
            let sorted = index.sorted { ($0.value.last ?? 0) < ($1.value.last ?? 0) }
            for (key, v) in sorted {
                if total <= limitBytes { break }
                if key == keepKey { continue }
                if let u = existingFileURL(for: key) {
                    try? FileManager.default.removeItem(at: u)
                }
                total -= Self.safeBytes(v.first ?? 0)
                index.removeValue(forKey: key)
                knownKeys.remove(key); knownFiles.remove(fileName(for: key))
            }
            totalCached = total
            saveLocked()
        }
    }

    func clearAll() {
        locked {
            // 整个目录清（包括没账的孤儿文件），只留账本文件重写
            let files = (try? FileManager.default.contentsOfDirectory(
                at: dir, includingPropertiesForKeys: nil)) ?? []
            for f in files where f.lastPathComponent != "index.json" {
                try? FileManager.default.removeItem(at: f)
            }
            index = [:]
            knownKeys = []; knownFiles = []
            totalCached = 0
            saveLocked()
        }
    }

    private func saveLocked() {
        // 立刻写、原子写。账不大（几百条），写一次很快；
        // 攒着写正是丢账的源头，不攒了。
        if let data = try? JSONEncoder().encode(index) {
            try? data.write(to: indexFile, options: .atomic)
        }
    }
}

func formatBytes(_ b: Int64) -> String {
    if b >= 1_000_000_000 { return String(format: "%.2f GB", Double(b) / 1_000_000_000) }
    if b >= 1_000_000 { return String(format: "%.1f MB", Double(b) / 1_000_000) }
    if b >= 1_000 { return String(format: "%.0f KB", Double(b) / 1_000) }
    return "\(b) B"
}

/// 封面原图可能几千像素，整张解码再虚化会爆内存被系统杀（看起来像闪退）。
/// 按需要的大小缩略解码。
func downsampledImage(data: Data, maxPixel: CGFloat) -> UIImage? {
    let options: [CFString: Any] = [kCGImageSourceShouldCache: false]
    guard let src = CGImageSourceCreateWithData(data as CFData, options as CFDictionary) else {
        return data.count < 2_000_000 ? UIImage(data: data) : nil
    }
    let thumbOptions: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceShouldCacheImmediately: true,
        kCGImageSourceThumbnailMaxPixelSize: max(32, maxPixel),
    ]
    guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, thumbOptions as CFDictionary) else {
        // 缩略失败不回退整张原图解码：大原图首屏一起解容易被系统杀
        return data.count < 2_000_000 ? UIImage(data: data) : nil
    }
    return UIImage(cgImage: cg)
}

/// 只读图片头里的像素宽，不解码。以前判断缓存图够不够大要整张
/// 解一遍 1200，瀑布滑动时几十个格子一起解，帧率被拖垮还闪。
func imagePixelWidth(data: Data) -> CGFloat? {
    guard let src = CGImageSourceCreateWithData(data as CFData, nil),
          let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil)
            as? [CFString: Any],
          let w = props[kCGImagePropertyPixelWidth] as? NSNumber
    else { return nil }
    return CGFloat(w.doubleValue)
}

// MARK: - 播放器

enum PlayMode: String, CaseIterable {
    case sequence = "顺序播放"
    case single = "单曲循环"
    case shuffle = "随机播放"
}

/// 播放进度单独一个发布源：进度每 0.5 秒变一次，
/// 不能挂在 Player 上，不然所有观察 Player 的列表行每半秒全刷一遍。
@MainActor
final class PlaybackClock: ObservableObject {
    @Published var time: Double = 0
    @Published var duration: Double = 0
}

@MainActor
final class Player: ObservableObject {
    let clock = PlaybackClock()
    @Published var queue: [Song] = []
    @Published var index: Int = -1
    @Published var isPlaying = false
    @Published var loading = false
    var currentTime: Double {
        get { clock.time }
        set { if abs(clock.time - newValue) > 0.01 { clock.time = newValue } }
    }
    var duration: Double {
        get { clock.duration }
        set { if abs(clock.duration - newValue) > 0.01 { clock.duration = newValue } }
    }
    @Published var mode: PlayMode = .sequence
    /// 播放列表摆的顺序变了就 +1（切模式/重新打乱/换队列），
    /// 播放列表靠它只重摆当前歌附近，不整单一次全画。
    @Published var queueOrderVersion = 0
    @Published var lyrics: [LyricLine] = []
    /// 当前歌的动态封面视频地址，空就是没有，播放页用静态封面
    @Published var dynamicCoverURL: String = ""
    @Published var dynamicCoverKey: String = ""
    @Published var showTranslation = true
    @Published var message: String = ""

    var current: Song? { (index >= 0 && index < queue.count) ? queue[index] : nil }

    /// 播放列表摆的顺序：随机播放摆打乱后的固定顺序，
    /// 顺序播放（和单曲循环）回默认排序。里面存的是
    /// 原队列下标，点列表里的歌按这个下标跳，不跳错歌。
    var queueOrder: [Int] {
        if mode == .shuffle && shuffleOrder.count == queue.count {
            return shuffleOrder
        }
        return Array(queue.indices)
    }
    var displayQueue: [Song] {
        queueOrder.compactMap {
            queue.indices.contains($0) ? queue[$0] : nil
        }
    }

    private var avPlayer: AVPlayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var shuffleOrder: [Int] = []
    private var playToken = 0
    private var cacheTask: Task<Void, Never>?
    private var watchdogTask: Task<Void, Never>?
    private var loadingTask: Task<Void, Never>?
    private var retriedKeys: Set<String> = []
    var onSongPlayed: ((Song) -> Void)?
    var cacheLimitBytes: () -> Int64 = { 2_000_000_000 }
    var shouldAutoDownload: () -> Bool = { true }
    let songCache = DiskCache.song
    /// 摘耳机时是不是正在播：是才记下，戴上才恢复；
    /// 本来就暂停的不许戴上自己响。
    private var pausedByHeadphoneRemoval = false
    /// 锁屏沉浸动态封面：备好的系统动态封面（方形/3:4），
    /// lockArtworkID 对上当前歌和动态封面地址才挂到锁屏信息上，
    /// 切歌/换源先清掉，不把上一首的动态封面挂到下一首。
    private var lockArtworkTask: Task<Void, Never>?
    private var lockArtworkID: String = ""
    private var lockArtworkInfo: [String: Any] = [:]

    init() {
        setupRemoteCommands()
        setupHeadphoneRoute()
    }

    /// 摘下耳机自动暂停，戴上恢复播放。
    /// 只认耳机类输出（有线/蓝牙/AirPlay 耳机等）断开和接上，
    /// 扬声器、车载等普通路由变化不乱暂停。
    private func setupHeadphoneRoute() {
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil, queue: .main) { [weak self] note in
            guard let raw = note.userInfo?[
                    AVAudioSessionRouteChangeReasonKey] as? UInt,
                  let reason = AVAudioSession.RouteChangeReason(
                    rawValue: raw) else { return }
            let previous = note.userInfo?[
                AVAudioSessionRouteChangePreviousRouteKey]
                as? AVAudioSessionRouteDescription
            Task { @MainActor in
                guard let self else { return }
                let headphoneTypes: Set<AVAudioSession.Port> = [
                    .headphones, .bluetoothA2DP, .bluetoothHFP,
                    .bluetoothLE, .airPlay, .usbAudio,
                ]
                switch reason {
                case .oldDeviceUnavailable:
                    let wasHeadphone = previous?.outputs.contains {
                        headphoneTypes.contains($0.portType)
                    } ?? false
                    if wasHeadphone, self.isPlaying {
                        self.pausedByHeadphoneRemoval = true
                        self.avPlayer?.pause()
                        self.isPlaying = false
                        self.updateNowPlayingState()
                    }
                case .newDeviceAvailable:
                    let nowHeadphone = AVAudioSession.sharedInstance()
                        .currentRoute.outputs.contains {
                            headphoneTypes.contains($0.portType)
                        }
                    if nowHeadphone, self.pausedByHeadphoneRemoval,
                       self.current != nil {
                        self.pausedByHeadphoneRemoval = false
                        try? AVAudioSession.sharedInstance()
                            .setActive(true)
                        self.avPlayer?.play()
                        self.isPlaying = true
                        self.updateNowPlayingState()
                    }
                default:
                    break
                }
            }
        }
    }

#if false
    /// 每次真播一首就捐赠 INPlayMediaIntent，
    /// 系统才会在 Siri 建议/首选音乐 App 选择里认这个 App。
    private func donatePlayIntent(song: Song) {
        let item = INMediaItem(
            identifier: song.key,
            title: song.title,
            type: .song,
            artwork: API.webURL(song.cover).map { INImage(url: $0) },
            artist: song.artist)
        let intent = INPlayMediaIntent(
            mediaItems: [item],
            mediaContainer: nil,
            playShuffled: mode == .shuffle,
            playbackRepeatMode: mode == .single ? .one
                : (mode == .sequence ? .all : .none),
            resumePlayback: false)
        intent.suggestedInvocationPhrase = "播放\(song.title)"
        let interaction = INInteraction(intent: intent, response: nil)
        interaction.groupIdentifier = "mofmusic.play"
        interaction.donate { _ in }
    }

#endif

    /// 播放音源变了：当前歌封面按新选择重新匹配，
    /// 正在播的音频不打断，下一首起按新源匹配。
    func refreshSourceCover() {
        guard let song = current else { return }
        dynamicCoverKey = song.key
        dynamicCoverURL = ""
        clearLockArtwork()
        Task {
            let url = await API.dynamicCover(song: song)
            if self.current?.key == song.key {
                self.applyDynamicCover(song: song, url: url)
            }
        }
        Task {
            let cover = await API.matchedCover(song: song)
            guard self.current?.key == song.key,
                  self.queue.indices.contains(self.index) else { return }
            if self.queue[self.index].cover != cover {
                self.queue[self.index].cover = cover
            }
            if let cur = self.current {
                self.updateNowPlaying(song: cur)
            }
        }
    }

    func play(songs: [Song], startAt: Int) {
        guard !songs.isEmpty else { return }
        retriedKeys = []
        queue = songs
        index = min(max(0, startAt), songs.count - 1)
        rebuildShuffle()
        startCurrent()
    }

    func play(song: Song) { play(songs: [song], startAt: 0) }

    private func rebuildShuffle() {
        queueOrderVersion += 1
        shuffleOrder = Array(queue.indices).shuffled()
        // 当前歌放随机单第二位，前面留一首当上一首：
        // 打开播放列表定位当前时，上一首下一首都能看到。
        // 上一首下一首按这份固定顺序走，不每切一首现抽。
        if queue.count > 1,
           let pos = shuffleOrder.firstIndex(of: index) {
            shuffleOrder.remove(at: pos)
            shuffleOrder.insert(index, at: 1)
        }
    }

    func cycleMode() {
        switch mode {
        case .sequence: setMode(.single)
        case .single: setMode(.shuffle)
        case .shuffle: setMode(.sequence)
        }
    }

    /// 直接定播放模式（语音用）：随机就当场打乱一份固定顺序，
    /// 顺序/单曲回默认排序，播放列表跟着变。
    func setMode(_ newMode: PlayMode) {
        let changed = mode != newMode
        mode = newMode
        if newMode == .shuffle { rebuildShuffle() }
        else if changed { queueOrderVersion += 1 }
    }

    /// 本地缓存文件：有且够大才算数；太小的是坏文件，删掉走网络
    /// 重新下，别拿坏缓存把歌卡死。旧版无扩展名的先认出类型改名，
    /// AVPlayer 认不出无扩展名文件会挂着不出声。
    private func localAudioURL(song: Song) -> URL? {
        guard let local = songCache.cachedURL(for: song.key) else { return nil }
        let size = (try? FileManager.default
            .attributesOfItem(atPath: local.path)[.size] as? NSNumber)?
            .int64Value ?? 0
        guard size > 50_000 else {
            songCache.remove(song.key)
            return nil
        }
        if !API.cachedDurationMatches(url: local, song: song) {
            songCache.remove(song.key)
            return nil
        }
        if local.pathExtension.isEmpty,
           let ext = Self.audioExt(fileAt: local) {
            return songCache.renameToExt(song.key, ext: ext) ?? local
        }
        return local
    }

    /// 读文件头认音频类型（mp3/m4a/flac/ogg/wav）
    static func audioExt(fileAt url: URL) -> String? {
        guard let fh = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? fh.close() }
        guard let head = try? fh.read(upToCount: 12), head.count >= 4
        else { return nil }
        let b = [UInt8](head)
        if b.starts(with: [0x49, 0x44, 0x33]) { return "mp3" }        // ID3
        if b[0] == 0xFF, b[1] & 0xE0 == 0xE0 { return "mp3" }          // 帧头
        if head.count >= 8, b[4] == 0x66, b[5] == 0x74,
           b[6] == 0x79, b[7] == 0x70 { return "m4a" }                // ftyp
        if b.starts(with: [0x66, 0x4C, 0x61, 0x43]) { return "flac" }  // fLaC
        if b.starts(with: [0x4F, 0x67, 0x67, 0x53]) { return "ogg" }   // OggS
        if b.starts(with: [0x52, 0x49, 0x46, 0x46]) { return "wav" }   // RIFF
        return "mp3"
    }

    private func startCurrent(retrying: Bool = false) {
        guard let song = current else { return }
        playToken += 1
        let token = playToken
        // 加载中 5 秒后才出（照网页）：点歌切歌先不出声也不弹，
        // 5 秒还不出声才显示。loading 只管这行字。
        loading = false
        message = ""
        currentTime = 0
        duration = Double(song.durationMs) / 1000
        isPlaying = true
        // 本地歌词同步摆上，不先空着等网络
        lyrics = API.cachedLyrics(song: song) ?? []
        // 蒙太奇专辑色后台先备好，转过去打开第一帧就是专辑色，
        // 不先闪默认红（只用本地封面，不另外下图）
        MontageColorCache.prewarm(cover: song.cover)
        // 动态封面后台抓，能拿就拿，不挡起播；切歌先清掉旧的
        if dynamicCoverKey != song.key {
            dynamicCoverKey = song.key
            dynamicCoverURL = ""
            clearLockArtwork()
            Task {
                let url = await API.dynamicCover(song: song)
                if self.current?.key == song.key {
                    self.applyDynamicCover(song: song, url: url)
                }
            }
            // 静态封面也按所选播放音源匹配，认到就换当前歌封面
            // （迷你/播放页/背景/锁屏都跟着用这张）
            Task {
                let cover = await API.matchedCover(song: song)
                guard !cover.isEmpty, self.current?.key == song.key,
                      self.queue.indices.contains(self.index),
                      self.queue[self.index].cover != cover else { return }
                self.queue[self.index].cover = cover
                if let cur = self.current {
                    self.updateNowPlaying(song: cur)
                }
            }
        }
        // 切歌同步图标长按菜单标题
        QuickAction.refresh(isPlaying: true, hasCurrent: true)
        if !retrying {
            onSongPlayed?(song)
            // donatePlayIntent(song: song)
            loadingTask?.cancel()
            loadingTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                guard let self, !Task.isCancelled,
                      self.current?.key == song.key,
                      self.currentTime < 0.5,
                      (self.avPlayer?.rate ?? 0) == 0 else { return }
                self.loading = true
            }
        }
        scheduleWatchdog(song: song, token: token)
        // 本地缓存优先、同步起播：点开立刻挂本地文件，
        // 不绕异步、不拿网络地址，断网也秒播
        if let local = localAudioURL(song: song) {
            mount(url: local, song: song, token: token)
            loadLyrics(song: song, token: token)
            warmAhead()
            // 音频在本地但歌词/封面还没存的，顺手补齐，下次断网全有
            cacheCompanions(song: song)
            return
        }
        Task {
            // 酷我/其他源竞速拿地址，提前备过的直接命中
            let url = await API.resolveURL(song: song, force: retrying)
            guard token == playToken else { return }
            guard let finalURL = url else {
                // 拿不到先换路再竞速一次，还拿不到才下一首，不干等
                if !retriedKeys.contains(song.key) {
                    retriedKeys.insert(song.key)
                    API.forgetPlayURL(key: song.key)
                    startCurrent(retrying: true)
                } else {
                    next(auto: true)
                }
                return
            }
            mount(url: finalURL, song: song, token: token)
            loadLyrics(song: song, token: token)
            warmAhead()
            if !finalURL.isFileURL {
                scheduleCacheDownload(song: song, url: finalURL, token: token)
            } else {
                cacheCompanions(song: song)
            }
        }
    }

    /// 看门狗从点歌算（照网页）：3 秒还没出声就换路重新竞速，
    /// 再 3 秒还不出声才下一首。以前只在挂上后等 5 秒，
    /// 地址拿不到时根本没人管，切歌就卡死在那。
    private func scheduleWatchdog(song: Song, token: Int) {
        watchdogTask?.cancel()
        watchdogTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard let self, !Task.isCancelled, token == self.playToken,
                  self.current?.key == song.key else { return }
            let heard = self.currentTime >= 0.5
                || (self.avPlayer?.rate ?? 0) > 0
            guard !heard else { return }
            if !self.retriedKeys.contains(song.key) {
                self.retriedKeys.insert(song.key)
                if let asset = self.avPlayer?.currentItem?.asset as? AVURLAsset,
                   asset.url.isFileURL {
                    self.songCache.remove(song.key)
                }
                API.forgetPlayURL(key: song.key)
                self.startCurrent(retrying: true)
            } else {
                self.next(auto: true)
            }
        }
    }

    /// 上一首、下一首、下下首、下下下首的地址和开头都备上
    /// （照网页 warmAhead），切哪首都不用现等。
    private func warmAhead() {
        var idxs: [Int] = []
        if mode == .shuffle {
            if let pos = shuffleOrder.firstIndex(of: index) {
                for d in [1, 2, 3, -1] {
                    let p = pos + d
                    if shuffleOrder.indices.contains(p) { idxs.append(shuffleOrder[p]) }
                }
            }
        } else {
            for d in [1, 2, 3, -1] {
                let p = index + d
                if queue.indices.contains(p) { idxs.append(p) }
            }
        }
        let songs = idxs.map { queue[$0] }
            .filter { songCache.peekURL(for: $0.key) == nil }
        guard !songs.isEmpty else { return }
        Task { await API.prefetchPlayURLs(songs) }
    }

    private func loadLyrics(song: Song, token: Int) {
        // 本地有就用本地，不发网络请求
        if let local = API.cachedLyrics(song: song) {
            if token == playToken {
                lyrics = local
            }
            return
        }
        Task {
            let lines = await API.lyrics(song: song)
            if token == playToken {
                lyrics = lines
            }
        }
    }

    /// 把封面和歌词也存本机，和音频一致：缓存歌断网时
    /// 音频、封面、歌词全本地，不缺一样。
    private func cacheCompanions(song: Song) {
        Task.detached(priority: .utility) {
            if API.cachedLyrics(song: song) == nil {
                _ = await API.lyrics(song: song)
            }
            guard !song.cover.isEmpty else { return }
            let key = "cover:" + CoverMemory.normalize(song.cover)
            guard DiskCache.cover.data(for: key) == nil,
                  let url = API.webURL(CoverMemory.largeURL(song.cover,
                                                             pixels: 900))
            else { return }
            var req = URLRequest(url: url)
            req.setValue(API.ua, forHTTPHeaderField: "User-Agent")
            if let (raw, resp) = try? await URLSession.shared.data(for: req),
               (resp as? HTTPURLResponse)?.statusCode == 200,
               let img = downsampledImage(data: raw, maxPixel: 1200),
               let jpg = img.jpegData(compressionQuality: 0.9) {
                DiskCache.cover.store(data: jpg, for: key)
            }
        }
    }

    /// 播稳了再后台存整首到本地，下次断网也能播；快速切歌不存
    private func scheduleCacheDownload(song: Song, url: URL, token: Int) {
        let previous = cacheTask
        cacheTask = Task {
            await previous?.value
            // 排队等过的不再多等 2 秒，不然连播几首缓存越排越后
            if previous == nil {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
            }
            guard !Task.isCancelled else { return }
            guard shouldAutoDownload() else { return }
            guard songCache.cachedURL(for: song.key) == nil else {
                cacheCompanions(song: song)
                return
            }
            // 下载地址会过期/被拦：失败就忘掉旧地址、重新拿一次再下，
            // 以前失败一次就永远没缓存，看着像缓存了其实没有
            var attemptURL: URL? = url
            for attempt in 0..<2 {
                guard let dl = attemptURL, !dl.isFileURL else { return }
                var req = URLRequest(url: dl)
                req.setValue(API.ua, forHTTPHeaderField: "User-Agent")
                if let (tmp, resp) = try? await URLSession.shared.download(for: req),
                   let http = resp as? HTTPURLResponse, http.statusCode == 200,
                   !(http.mimeType ?? "").contains("text/html"),
                   ((try? FileManager.default.attributesOfItem(atPath: tmp.path)[.size] as? NSNumber)?.int64Value ?? 0) > 50_000 {
                    let ext = Self.audioExt(fileAt: tmp) ?? "mp3"
                    songCache.store(fileAt: tmp, for: song.key, ext: ext)
                    songCache.prune(limitBytes: cacheLimitBytes(), keepKey: song.key)
                    objectWillChange.send()
                    cacheCompanions(song: song)
                    return
                }
                if attempt == 0 {
                    API.forgetPlayURL(key: song.key)
                    attemptURL = await API.resolveURL(song: song)
                }
            }
        }
    }

    private func mount(url: URL, song: Song, token: Int) {
        guard token == playToken else { return }
        // 预备好的播放项直接挂（开头已备），没备的现建；
        // 不等缓冲攒够才出声，有多少先播多少，照网页点下去就响
        let item = API.takePreparedItem(song: song, url: url)
            ?? AVPlayerItem(url: url)
        item.preferredForwardBufferDuration = 4
        if let p = avPlayer {
            p.replaceCurrentItem(with: item)
        } else {
            avPlayer = AVPlayer(playerItem: item)
            addObservers()
        }
        avPlayer?.automaticallyWaitsToMinimizeStalling = false
        try? AVAudioSession.sharedInstance().setActive(true)
        avPlayer?.playImmediately(atRate: 1)
        isPlaying = true
        updateNowPlaying(song: song)
    }

    private func addObservers() {
        guard let p = avPlayer else { return }
        timeObserver = p.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main) { [weak self] t in
            guard let self else { return }
            Task { @MainActor in
                self.currentTime = t.seconds.isFinite ? t.seconds : 0
                if let d = self.avPlayer?.currentItem?.duration.seconds, d.isFinite, d > 0 {
                    self.duration = d
                }
                if t.seconds > 0.3 { self.loading = false }
                // 加载中 rate 本来就是 0，不许把播放意图翻成暂停；
                // 真暂停走 toggle，播完走 handleEnded
                if (self.avPlayer?.rate ?? 0) > 0 { self.isPlaying = true }
            }
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main) { [weak self] note in
            Task { @MainActor in
                guard let self, (note.object as? AVPlayerItem) === self.avPlayer?.currentItem else { return }
                self.handleEnded()
            }
        }
        NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime, object: nil, queue: .main) { [weak self] note in
            Task { @MainActor in
                guard let self, (note.object as? AVPlayerItem) === self.avPlayer?.currentItem,
                      let song = self.current else { return }
                if !self.retriedKeys.contains(song.key) {
                    self.retriedKeys.insert(song.key)
                    if let asset = (note.object as? AVPlayerItem)?.asset
                        as? AVURLAsset, asset.url.isFileURL {
                        self.songCache.remove(song.key)
                    }
                    API.forgetPlayURL(key: song.key)
                    self.startCurrent(retrying: true)
                } else {
                    self.next(auto: true)
                }
            }
        }
    }

    private func handleEnded() {
        if mode == .single {
            avPlayer?.seek(to: .zero)
            avPlayer?.play()
            isPlaying = true
        } else {
            next(auto: true)
        }
    }

    func toggle() {
        guard let song = current else { return }
        // 手动暂停/恢复了，摘耳机记的那笔作废，
        // 不许戴上时又自己响/自己停
        pausedByHeadphoneRemoval = false
        if avPlayer?.currentItem?.status == .failed {
            retriedKeys.remove(song.key)
            startCurrent()
            return
        }
        if isPlaying {
            avPlayer?.pause()
            isPlaying = false
        } else if avPlayer?.currentItem == nil {
            // 暂停时播放项没了/坏了（摘耳机、后台被清）：
            // 重新挂这首播，不能对着空播放器按播放没反应
            retriedKeys.remove(song.key)
            startCurrent()
            return
        } else {
            try? AVAudioSession.sharedInstance().setActive(true)
            avPlayer?.play()
            isPlaying = true
        }
        updateNowPlayingState()
    }

    func next(auto: Bool = false) {
        guard !queue.isEmpty else { return }
        if mode == .shuffle {
            guard let pos = shuffleOrder.firstIndex(of: index) else { return }
            let np = pos + 1
            if np >= shuffleOrder.count {
                if auto {
                    isPlaying = false
                    QuickAction.refresh(isPlaying: false, hasCurrent: true)
                    return
                }
                index = shuffleOrder[0]
            } else { index = shuffleOrder[np] }
        } else {
            if index + 1 >= queue.count {
                if auto {
                    isPlaying = false
                    QuickAction.refresh(isPlaying: false, hasCurrent: true)
                    return
                }
                index = 0
            } else { index += 1 }
        }
        if let song = current { retriedKeys.remove(song.key) }
        startCurrent()
    }

    func previous(force: Bool = false) {
        guard !queue.isEmpty else { return }
        // force：封面右滑切上一首，不管这首播了几秒都真切；
        // 按钮照旧，播过 3 秒先回到这首开头
        if !force, currentTime > 3 {
            seek(to: 0)
            return
        }
        if mode == .shuffle {
            guard let pos = shuffleOrder.firstIndex(of: index) else { return }
            index = shuffleOrder[max(0, pos - 1)]
        } else {
            index = max(0, index - 1)
        }
        if let song = current { retriedKeys.remove(song.key) }
        startCurrent()
    }

    func seek(to seconds: Double) {
        let target = seconds.isFinite ? min(max(0, seconds), max(duration, 0)) : 0
        avPlayer?.seek(to: CMTime(seconds: target, preferredTimescale: 600))
        currentTime = target
        updateNowPlayingState()
    }

    func jump(to i: Int) {
        guard i >= 0 && i < queue.count else { return }
        index = i
        if let song = current { retriedKeys.remove(song.key) }
        startCurrent()
    }

    // MARK: 锁屏 / 灵动岛

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        // 耳机单击发的是 togglePlayPause，不是 play/pause：
        // 以前没接这个，耳机按一下暂停/恢复都没反应。
        center.togglePlayPauseCommand.isEnabled = true
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.toggle() }
            return .success
        }
        center.playCommand.isEnabled = true
        center.pauseCommand.isEnabled = true
        center.nextTrackCommand.isEnabled = true
        center.previousTrackCommand.isEnabled = true
        center.changePlaybackPositionCommand.isEnabled = true
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in if self?.isPlaying == false { self?.toggle() } }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in if self?.isPlaying == true { self?.toggle() } }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.next() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.previous() }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            if let e = event as? MPChangePlaybackPositionCommandEvent {
                Task { @MainActor in self?.seek(to: e.positionTime) }
            }
            return .success
        }
        center.seekForwardCommand.isEnabled = false
        center.seekBackwardCommand.isEnabled = false
    }

    private func updateNowPlaying(song: Song) {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: song.title,
            MPMediaItemPropertyArtist: song.artist,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
        ]
        // 锁屏沉浸动态封面备好了就一起挂上；这函数会被封面
        // 匹配等事反复调，不带上动态封面会被这次重写冲掉。
        if dynamicCoverKey == song.key,
           lockArtworkID == song.key + "|" + dynamicCoverURL {
            for (k, v) in lockArtworkInfo { info[k] = v }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        // 告诉系统现在在播，耳机单击才知道该发暂停还是恢复
        MPNowPlayingInfoCenter.default().playbackState =
            isPlaying ? .playing : .paused
        QuickAction.refresh(isPlaying: isPlaying, hasCurrent: true)
        if !song.cover.isEmpty,
           let url = API.webURL(CoverMemory.largeURL(song.cover,
                                                     pixels: 900)) {
            let key = song.key
            let coverKey = "cover:" + CoverMemory.normalize(song.cover)
            Task.detached {
                // 锁屏封面先读本地缓存，断网也有；没有才下并存本地
                var data = DiskCache.cover.data(for: coverKey)
                if data == nil,
                   let (raw, resp) = try? await URLSession.shared.data(from: url),
                   (resp as? HTTPURLResponse)?.statusCode == 200,
                   let img0 = downsampledImage(data: raw, maxPixel: 1200),
                   let jpg = img0.jpegData(compressionQuality: 0.9) {
                    DiskCache.cover.store(data: jpg, for: coverKey)
                    data = jpg
                }
                if let data,
                   let img = downsampledImage(data: data, maxPixel: 900) {
                    let art = MPMediaItemArtwork(boundsSize: img.size) { _ in img }
                    await MainActor.run { [weak self] in
                        guard self?.current?.key == key else { return }
                        var now = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? info
                        now[MPMediaItemPropertyArtwork] = art
                        MPNowPlayingInfoCenter.default().nowPlayingInfo = now
                    }
                }
            }
        }
    }

    // MARK: 锁屏沉浸动态封面

    /// 动态封面地址到手：播放页照旧用，锁屏另备一份系统
    /// 动态封面（MPMediaItemAnimatedArtwork，iOS 26 起）。
    /// 系统只认本机文件、不认远程地址，所以后台把视频下到
    /// 本机，方形（1:1）和竖版（3:4）两版都备：原视频比例
    /// 对上的直接用，另一版居中裁出来。备好挂到锁屏信息上，
    /// 锁屏点封面就能沉浸全屏动；没动态封面/老系统照旧静态。
    private func applyDynamicCover(song: Song, url: String) {
        dynamicCoverURL = url
        prepareLockArtwork(song: song, urlString: url)
    }

    private func clearLockArtwork() {
        lockArtworkTask?.cancel()
        lockArtworkTask = nil
        lockArtworkID = ""
        lockArtworkInfo = [:]
        if #available(iOS 26.0, *),
           var now = MPNowPlayingInfoCenter.default().nowPlayingInfo {
            now.removeValue(
                forKey: MPNowPlayingInfoProperty1x1AnimatedArtwork)
            now.removeValue(
                forKey: MPNowPlayingInfoProperty3x4AnimatedArtwork)
            MPNowPlayingInfoCenter.default().nowPlayingInfo = now
        }
    }

    private func prepareLockArtwork(song: Song, urlString: String) {
        let id = song.key + "|" + urlString
        if lockArtworkID == id, !lockArtworkInfo.isEmpty { return }
        lockArtworkTask?.cancel()
        lockArtworkID = id
        lockArtworkInfo = [:]
        guard !urlString.isEmpty,
              let remote = API.webURL(urlString) else { return }
        guard #available(iOS 26.0, *) else { return }
        let supported = MPNowPlayingInfoCenter
            .supportedAnimatedArtworkKeys
        guard !supported.isEmpty else { return }
        lockArtworkTask = Task(priority: .utility) { [weak self] in
            let info = await Self.makeLockArtwork(
                song: song, remote: remote, supported: supported)
            guard !Task.isCancelled, !info.isEmpty,
                  let self, self.current?.key == song.key,
                  self.lockArtworkID == id,
                  self.dynamicCoverURL == urlString else { return }
            self.lockArtworkInfo = info
            guard var now = MPNowPlayingInfoCenter.default()
                .nowPlayingInfo else { return }
            for (k, v) in info { now[k] = v }
            MPNowPlayingInfoCenter.default().nowPlayingInfo = now
        }
    }

    @available(iOS 26.0, *)
    private nonisolated static func makeLockArtwork(
        song: Song, remote: URL, supported: [String]
    ) async -> [String: Any] {
        let fm = FileManager.default
        guard let caches = fm.urls(for: .cachesDirectory,
                                   in: .userDomainMask).first
        else { return [:] }
        let dir = caches.appendingPathComponent(
            "LockAnimatedArtwork", isDirectory: true)
        try? fm.createDirectory(at: dir,
                                withIntermediateDirectories: true)
        let digest = SHA256.hash(
            data: Data((song.key + "|" + remote.absoluteString).utf8))
        let hash = digest.map { String(format: "%02x", $0) }
            .joined().prefix(24)
        let isHLS = remote.pathExtension.lowercased() == "m3u8"
        let ext = ["mp4", "mov", "m4v"].contains(
            remote.pathExtension.lowercased())
            ? remote.pathExtension.lowercased() : "mp4"
        let sourceFile = dir.appendingPathComponent(
            "\(hash)-source.\(ext)")
        // HLS 不能直接下成一个文件，留远程地址走导出裁切；
        // mp4 先下到本机，比例对上的那版直接用原文件。
        let assetURL: URL
        if isHLS {
            assetURL = remote
        } else {
            guard await downloadLockVideo(remote: remote,
                                          to: sourceFile)
            else { return [:] }
            assetURL = sourceFile
        }
        let asset = AVURLAsset(url: assetURL)
        guard let track = try? await asset.loadTracks(
                withMediaType: .video).first,
              let natural = try? await track.load(.naturalSize),
              natural.width > 0, natural.height > 0,
              let preferred = try? await track.load(
                .preferredTransform)
        else { return [:] }
        let fps = (try? await track.load(.nominalFrameRate)) ?? 0
        let duration = (try? await asset.load(.duration)) ?? .zero
        let hasAudio = !((try? await asset.loadTracks(
            withMediaType: .audio)) ?? []).isEmpty
        let shown = CGRect(origin: .zero, size: natural)
            .applying(preferred)
        let aspect = abs(shown.width) / max(abs(shown.height), 1)
        let variants: [(key: String, name: String, size: CGSize)] = [
            (MPNowPlayingInfoProperty1x1AnimatedArtwork,
             "square", CGSize(width: 720, height: 720)),
            (MPNowPlayingInfoProperty3x4AnimatedArtwork,
             "tall", CGSize(width: 720, height: 960)),
        ]
        var info: [String: Any] = [:]
        for variant in variants where supported.contains(variant.key) {
            if Task.isCancelled { return [:] }
            let targetAspect = variant.size.width / variant.size.height
            // 原文件能直接用的条件：本机文件、比例对上、帧率
            // 不超 60、没声音轨（动态封面不该带声）
            let direct = !isHLS && !hasAudio && fps <= 60.5
                && abs(aspect - targetAspect) < 0.03
            let file = direct ? sourceFile
                : dir.appendingPathComponent(
                    "\(hash)-\(variant.name).mp4")
            if !direct {
                let ready = ((try? fm.attributesOfItem(
                    atPath: file.path)[.size] as? NSNumber)?
                    .int64Value ?? 0) > 10_000
                if !ready {
                    let ok = await exportLockVideo(
                        asset: asset, track: track, natural: natural,
                        preferred: preferred, fps: fps,
                        duration: duration, target: variant.size,
                        to: file)
                    if !ok { continue }
                }
            }
            let preview = lockPreviewImage(file: file)
            info[variant.key] = MPMediaItemAnimatedArtwork(
                artworkID: song.key + "-" + variant.name,
                previewImageRequestHandler: { _ in preview },
                videoAssetFileURLRequestHandler: { _ in file })
        }
        pruneLockArtwork(dir: dir, keepPrefix: String(hash))
        return info
    }

    private nonisolated static func downloadLockVideo(
        remote: URL, to file: URL
    ) async -> Bool {
        let fm = FileManager.default
        let size = ((try? fm.attributesOfItem(atPath: file.path)[.size]
            as? NSNumber)?.int64Value ?? 0)
        if size > 10_000 { return true }
        var req = URLRequest(url: remote)
        req.setValue(API.ua, forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 25
        guard let (tmp, resp) = try? await URLSession.shared
                .download(for: req),
              let http = resp as? HTTPURLResponse,
              http.statusCode == 200,
              !(http.mimeType ?? "").contains("text/html"),
              !(http.mimeType ?? "").contains("json")
        else { return false }
        let got = ((try? fm.attributesOfItem(atPath: tmp.path)[.size]
            as? NSNumber)?.int64Value ?? 0)
        guard got > 10_000, got < 60_000_000 else { return false }
        try? fm.removeItem(at: file)
        return (try? fm.moveItem(at: tmp, to: file)) != nil
    }

    /// 居中裁成目标比例导出（只留画面、最多 30 秒、最高 30 帧），
    /// 方形封面裁出 3:4 竖版、竖版裁出方形，锁屏沉浸才有竖版用。
    private nonisolated static func exportLockVideo(
        asset: AVURLAsset, track: AVAssetTrack, natural: CGSize,
        preferred: CGAffineTransform, fps: Float,
        duration: CMTime, target: CGSize, to file: URL
    ) async -> Bool {
        let seconds = duration.seconds
        let clip = seconds.isFinite && seconds > 0
            ? min(seconds, 30) : 10
        let range = CMTimeRange(
            start: .zero,
            duration: CMTime(seconds: clip, preferredTimescale: 600))
        let comp = AVMutableComposition()
        guard let compTrack = comp.addMutableTrack(
                withMediaType: .video,
                preferredTrackID: kCMPersistentTrackID_Invalid),
              (try? compTrack.insertTimeRange(
                range, of: track, at: .zero)) != nil
        else { return false }
        let shown = CGRect(origin: .zero, size: natural)
            .applying(preferred)
        let scale = max(target.width / max(abs(shown.width), 1),
                        target.height / max(abs(shown.height), 1))
        let center = CGPoint(x: shown.midX * scale,
                             y: shown.midY * scale)
        let transform = preferred
            .concatenating(CGAffineTransform(
                scaleX: scale, y: scale))
            .concatenating(CGAffineTransform(
                translationX: target.width / 2 - center.x,
                y: target.height / 2 - center.y))
        let layer = AVMutableVideoCompositionLayerInstruction(
            assetTrack: compTrack)
        layer.setTransform(transform, at: .zero)
        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = range
        instruction.layerInstructions = [layer]
        let composition = AVMutableVideoComposition()
        composition.renderSize = target
        let rate = fps > 0 ? min(max(Int32(fps.rounded()), 1), 30) : 30
        composition.frameDuration = CMTime(value: 1, timescale: rate)
        composition.instructions = [instruction]
        guard let session = AVAssetExportSession(
                asset: comp,
                presetName: AVAssetExportPresetHighestQuality)
        else { return false }
        let tmp = file.appendingPathExtension("tmp.mp4")
        try? FileManager.default.removeItem(at: tmp)
        session.videoComposition = composition
        session.outputURL = tmp
        session.outputFileType = .mp4
        await withCheckedContinuation { cont in
            session.exportAsynchronously { cont.resume() }
        }
        let fm = FileManager.default
        let size = ((try? fm.attributesOfItem(atPath: tmp.path)[.size]
            as? NSNumber)?.int64Value ?? 0)
        guard session.status == .completed, size > 10_000 else {
            try? fm.removeItem(at: tmp)
            return false
        }
        try? fm.removeItem(at: file)
        return (try? fm.moveItem(at: tmp, to: file)) != nil
    }

    /// 预览图用视频第一帧，系统加载视频/低电量时先摆这张。
    private nonisolated static func lockPreviewImage(
        file: URL
    ) -> UIImage? {
        let generator = AVAssetImageGenerator(
            asset: AVURLAsset(url: file))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 720, height: 960)
        guard let cg = try? generator.copyCGImage(
            at: .zero, actualTime: nil) else { return nil }
        return UIImage(cgImage: cg)
    }

    /// 锁屏动态封面缓存别越攒越大：当前这首留着，
    /// 其余按最近用的留、总量封顶 150MB，旧的删。
    private nonisolated static func pruneLockArtwork(
        dir: URL, keepPrefix: String
    ) {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(
            at: dir, includingPropertiesForKeys: [
                .fileSizeKey, .contentModificationDateKey])
        else { return }
        let sorted = files.sorted {
            let a = (try? $0.resourceValues(
                forKeys: [.contentModificationDateKey]))?
                .contentModificationDate ?? .distantPast
            let b = (try? $1.resourceValues(
                forKeys: [.contentModificationDateKey]))?
                .contentModificationDate ?? .distantPast
            return a > b
        }
        var total: Int64 = 0
        for f in sorted {
            let size = Int64((try? f.resourceValues(
                forKeys: [.fileSizeKey]))?.fileSize ?? 0)
            if f.lastPathComponent.hasPrefix(keepPrefix) {
                total += size
                continue
            }
            total += size
            if total > 150_000_000 { try? fm.removeItem(at: f) }
        }
    }

    private func updateNowPlayingState() {
        guard var info = MPNowPlayingInfoCenter.default().nowPlayingInfo else { return }
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
        info[MPMediaItemPropertyPlaybackDuration] = duration
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState =
            isPlaying ? .playing : .paused
        // 暂停/继续/拖进度同步长按菜单标题
        QuickAction.refresh(isPlaying: isPlaying, hasCurrent: current != nil)
    }
}

// MARK: - 全局状态

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()
    let player = Player()
    let coverCache = DiskCache.cover

    @Published var uid: String = ""
    @Published var nickname: String = ""
    @Published var avatar: String = ""
    @Published var syncedPlaylists: [PlaylistInfo] = []
    @Published var syncEnabled: [String: Bool] = [:]
    @Published var localPlaylists: [LocalPlaylist] = [] { didSet { rebuildFavoriteKeys() } }
    @Published var favorites: [Song] = [] { didSet { rebuildFavoriteKeys() } }
    private var favoriteKeys: Set<String> = []
    @Published var recent: [Song] = []
    @Published var searchHistory: [String] = []
    @Published var cacheGB: Double = 2          // 歌曲缓存上限默认 2G，1-5 或自定义
    @Published var cacheCustom: Bool = false
    // 默认预设（她 2026-12-18 定的）：没选过就按这些，选过记住选择
    @Published var songCoverOn: Bool = true     // 歌单内歌曲封面默认开
    // 收藏到歌单：存目标歌单 id，导入/自建/Mof歌单都可选；
    // "liked" 是我喜欢的音乐，老值 "mof" 按第一个歌单（Mof歌单）算
    @Published var favTarget: String = "mof" { didSet { rebuildFavoriteKeys() } }
    @Published var homeMode: String = "推荐"     // 主页模式默认推荐
    @Published var homeStyle: String = "默认"    // 主页样式默认「默认」
    @Published var playerStyle: String = "经典"  // 播放器样式默认经典
    @Published var landStyle: String = "跟随"    // 横屏播放样式默认跟随
    @Published var forceFullscreen: Bool = false  // 强制全屏隐藏状态栏，默认关
    @Published var lyricLeft: Bool = true       // 歌词居左默认开；封面页歌词常开、无开关
    @Published var autoDownload: Bool = true    // 音频下载：播过的歌自动下载到本地，默认开
    @Published var selectedSources: [String] = MusicSource.enabled() // 播放音源，默认全开
    @Published var toast: String = ""
    // 图标长按「搜索」等快捷菜单要切的页，ContentView 收到就切
    @Published var pendingTab: Int? = nil
    // 图标长按菜单待执行项：冷启动先记下，ContentView 上屏就真执行；
    // 后台点进来 ContentView 还在，onChange 立刻执行。不再只打开 App。
    @Published var pendingQuickAction: String? = nil
    // 长按「搜索」要先关播放页才看得见搜索页；「我喜欢」播了打开播放页
    @Published var pendingPlayerVisible: Bool? = nil
    // 自定义歌单封面换了就 +1，列表/详情的封面图跟着重读本机文件，
    // 不然编辑保存后还摆旧图（歌单 id 没变，task 不会自己重跑）
    @Published var playlistCoverVersion: Int = 0
    // 迷你播放器封面在屏幕上的真位置（量出来的，不估）：
    // 打开播放页封面从这里飞入、关闭飞回这里，照 Apple Music。
    // 不用 @Published，量位置不触发重画。
    var miniCoverFrame: CGRect = .zero
    // 播放页全屏呈现期间，底下迷你栏被系统盖住/做动画，
    // 这时量到的位置会漂、宽高还会不等。呈现期间不许覆盖
    // 上面那个真位置，不然封面飞的目标一边飞一边变、还变形，
    // 整页落错位盖在主页上看着重叠。关页后才恢复量。
    var playerPresented = false
    // 打开/收回封面飞的时候，迷你控件自己的封面藏起来，
    // 控件上只留播放页封面缩小放过去的那一张，不叠两张。
    // 落稳撤播放页的同一帧再露出来，位置一模一样换手。
    @Published var miniCoverHiddenForFly = false

    init() {
        load()
        rebuildFavoriteKeys()
        player.cacheLimitBytes = { [weak self] in
            Int64((self?.cacheGB ?? 2) * 1_000_000_000)
        }
        player.shouldAutoDownload = { [weak self] in self?.autoDownload ?? true }
        if !uid.isEmpty {
            // 云端拉取等首帧画完再跑，不和启动渲染抢主线程，
            // 也不在第一帧就改歌单列表
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                await self?.pullCloud()
            }
        }
        player.onSongPlayed = { [weak self] song in
            guard let self else { return }
            self.recent.removeAll { $0.key == song.key }
            self.recent.insert(song, at: 0)
            if self.recent.count > 100 { self.recent = Array(self.recent.prefix(100)) }
            self.save()
            // 最近播放变了，Siri 一句点歌能认的歌名跟着更新
            MofShortcuts.updateAppShortcutParameters()
        }
    }

    var isSynced: Bool { !uid.isEmpty }
    var likedPlaylist: PlaylistInfo? { syncedPlaylists.first { $0.liked } }

    /// 收藏目标歌单：选的那个导入/自建歌单；选了我喜欢的音乐
    /// 或歌单被删了就退回第一个（Mof歌单）
    var favPlaylist: LocalPlaylist? {
        guard favTarget != "liked" else { return nil }
        return localPlaylists.first { $0.id == favTarget } ?? localPlaylists.first
    }
    var favTargetName: String {
        favTarget == "liked" ? "我喜欢的音乐" : (favPlaylist?.name ?? "Mof歌单")
    }
    var favTargetId: String {
        favTarget == "liked" ? "liked" : (favPlaylist?.id ?? "mof")
    }

    // 主页模式：推荐 / 我喜欢的音乐 / 所有歌单都可选。
    // 本地歌单（Mof歌单、自建、导入）存 "local:<id>"，
    // 网易云同步歌单存 "sync:<id>"；老值「Mof歌单」
    // 按第一个本地歌单算，老值「我喜欢的音乐」同 "liked"。
    var homeLocalPlaylist: LocalPlaylist? {
        if homeMode == "Mof歌单" { return localPlaylists.first }
        guard homeMode.hasPrefix("local:") else { return nil }
        let id = String(homeMode.dropFirst("local:".count))
        return localPlaylists.first { $0.id == id }
    }
    var homeSyncedPlaylist: PlaylistInfo? {
        guard homeMode.hasPrefix("sync:"),
              let id = Int64(homeMode.dropFirst("sync:".count)) else { return nil }
        return syncedPlaylists.first { $0.id == id }
    }
    var homeModeName: String {
        if homeMode == "推荐" { return "推荐" }
        if homeMode == "liked" || homeMode == "我喜欢的音乐" {
            return "我喜欢的音乐"
        }
        if let pl = homeLocalPlaylist { return pl.name }
        if let pl = homeSyncedPlaylist {
            return pl.liked ? "我喜欢的音乐" : pl.name
        }
        return "推荐"
    }
    var homeModeSelectedId: String {
        if homeMode == "我喜欢的音乐" { return "liked" }
        if homeMode == "Mof歌单", let first = localPlaylists.first {
            return "local:\(first.id)"
        }
        return homeMode
    }
    var homeModeOptions: [(String, String)] {
        [("推荐", "推荐"), ("我喜欢的音乐", "liked")]
            + syncedPlaylists
                .filter { !$0.liked && (syncEnabled[String($0.id)] ?? true) }
                .map { ($0.name, "sync:\($0.id)") }
            + localPlaylists.map { ($0.name, "local:\($0.id)") }
    }

    private func rebuildFavoriteKeys() {
        // isFavorite 每行渲染都问，查集合，不扫近千首的数组
        favoriteKeys = favTarget == "liked"
            ? Set(favorites.map { $0.key })
            : Set((favPlaylist?.songs ?? []).map { $0.key })
    }

    func isFavorite(_ song: Song) -> Bool {
        favoriteKeys.contains(song.key)
    }

    func toggleFavorite(_ song: Song) {
        if favTarget == "liked" {
            if isFavorite(song) {
                favorites.removeAll { $0.key == song.key }
            } else {
                favorites.insert(song, at: 0)
            }
        } else {
            if localPlaylists.isEmpty {
                localPlaylists = [LocalPlaylist(id: "mof-default", name: "Mof歌单", songs: [])]
            }
            let targetId = favPlaylist?.id ?? localPlaylists[0].id
            guard let i = localPlaylists.firstIndex(where: { $0.id == targetId }) else { return }
            if isFavorite(song) {
                localPlaylists[i].songs.removeAll { $0.key == song.key }
            } else {
                localPlaylists[i].songs.insert(song, at: 0)
                showToast("已添加到 \(localPlaylists[i].name)")
            }
        }
        save()
        pushCloud()
    }

    func addToLocalPlaylist(_ playlistId: String, song: Song) {
        guard let i = localPlaylists.firstIndex(where: { $0.id == playlistId }) else { return }
        if !localPlaylists[i].songs.contains(where: { $0.key == song.key }) {
            localPlaylists[i].songs.append(song)
            save()
            pushCloud()
            showToast("已添加到 \(localPlaylists[i].name)")
        }
    }

    func showToast(_ s: String) {
        toast = s
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if toast == s { toast = "" }
        }
    }

    func applyCacheLimit() {
        player.songCache.prune(limitBytes: Int64(cacheGB * 1_000_000_000),
                               keepKey: player.current?.key)
        save()
    }

    // MARK: UID 同步

    func syncWithUID(_ input: String) async -> Bool {
        let digits = input.filter { $0.isNumber }
        // 链接里找 id=数字，否则整串数字当 UID
        var found = ""
        if let r = input.range(of: "id=") {
            found = String(input[r.upperBound...].prefix { $0.isNumber })
        }
        if found.isEmpty { found = digits }
        guard found.count >= 5, let result = await API.syncUser(uid: found) else { return false }
        uid = found
        nickname = result.nickname
        avatar = result.avatar
        syncedPlaylists = Self.cleanSynced(result.playlists)
        for p in result.playlists where syncEnabled[String(p.id)] == nil {
            syncEnabled[String(p.id)] = true
        }
        save()
        await pullCloud()
        pushCloud()
        return true
    }

    func logout() {
        pushTask?.cancel()
        cloudPulled = false
        uid = ""
        nickname = ""
        avatar = ""
        syncedPlaylists = []
        save()
    }

    /// 云端 Mof 歌单：绑定后从云端恢复。本地空就整份恢复；
    /// 本地有歌也不覆盖云端、不被云端覆盖：两边按歌单 id 合并，
    /// 同一歌单歌曲取并集（本地顺序在前，云端多的补后面）。
    /// 以前本地只要有一首歌就不拉云端，换机/重装绑了 UID
    /// 云端歌单也不回来，就是这个。
    private var cloudPulled = false
    func pullCloud() async {
        guard !uid.isEmpty else { return }
        guard let d = await API.get("/api/sync/bind?uid=\(uid)") else {
            return   // 拉失败：不许 push，免得本地旧/空把云端盖掉
        }
        guard (d["found"] as? Bool) == true,
              let data = d["data"] as? [String: Any],
              let raw = data["localPlaylists"] as? [[String: Any]],
              let json = try? JSONSerialization.data(withJSONObject: raw),
              let rawCloud = try? JSONDecoder().decode([LocalPlaylist].self, from: json)
        else { cloudPulled = true; return }
        cloudPulled = true
        guard !rawCloud.isEmpty else { return }
        let cloud = Self.cleanLocalPlaylists(rawCloud)
        let localEmpty = localPlaylists.allSatisfy { $0.songs.isEmpty }
        if localEmpty {
            // 整份恢复云端，但本地刚改过的新名字（nameAt 更新）不被旧云端名盖掉，
            // 本地新建的空歌单也留着，不因为恢复云端就消失
            var restored = cloud
            for l in localPlaylists {
                if let i = restored.firstIndex(where: { $0.id == l.id }) {
                    if (l.nameAt ?? 0) > (restored[i].nameAt ?? 0) {
                        restored[i].name = l.name
                        restored[i].nameAt = l.nameAt
                    }
                } else {
                    restored.append(l)
                }
            }
            localPlaylists = Self.cleanLocalPlaylists(restored)
            save()
            return
        }
        var merged = localPlaylists
        for c in cloud {
            if let i = merged.firstIndex(where: { $0.id == c.id }) {
                let have = Set(merged[i].songs.map { $0.key })
                merged[i].songs += c.songs.filter { !have.contains($0.key) }
                if (c.nameAt ?? 0) > (merged[i].nameAt ?? 0) {
                    merged[i].name = c.name
                    merged[i].nameAt = c.nameAt
                }
                if merged[i].sortMode == nil { merged[i].sortMode = c.sortMode }
                if merged[i].sortAt == nil { merged[i].sortAt = c.sortAt }
                if merged[i].neImported == nil { merged[i].neImported = c.neImported }
            } else if !(c.songs.isEmpty && merged.contains { $0.name == c.name }) {
                merged.append(c)
            }
        }
        merged = Self.cleanLocalPlaylists(merged)
        if merged != localPlaylists {
            localPlaylists = merged
            save()
        }
    }

    private var pushTask: Task<Void, Never>?
    func pushCloud(allowEmpty: Bool = false) {
        // 没拉过云端之前不推：本地空/旧的那份推上去会把云端冲掉
        guard !uid.isEmpty, cloudPulled else { return }
        // 空歌单一般不推（防冲掉云端歌）；改名/编辑是她明确操作，
        // allowEmpty 放行，不然 0 首歌单改了名永远同步不到云端
        guard allowEmpty || !localPlaylists.allSatisfy({ $0.songs.isEmpty }) else { return }
        pushTask?.cancel()
        // 调用时就固定 UID 和歌单快照：登出重绑不会把旧歌单推到新 UID
        let snapUID = uid, snapName = nickname, snapAvatar = avatar
        let snapLists = localPlaylists
        pushTask = Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            let listsData = (try? JSONEncoder().encode(snapLists)) ?? Data()
            let lists = (try? JSONSerialization.jsonObject(with: listsData)) ?? []
            _ = await API.post("/api/sync/bind", body: [
                "uid": snapUID, "nickname": snapName, "avatar": snapAvatar,
                "localPlaylists": lists,
            ])
        }
    }

    // MARK: 持久化

    private static let saveQueue = DispatchQueue(label: "mof.state.save", qos: .utility)

    private func save() {
        // 歌单近千首，每播一首就在主线程整份编码写盘会卡一下：
        // 先抓快照，后台串行写，顺序不乱。
        let uid = uid, nickname = nickname, avatar = avatar
        let cacheGB = cacheGB, cacheCustom = cacheCustom
        let songCoverOn = songCoverOn, favTarget = favTarget
        let homeMode = homeMode, homeStyle = homeStyle
        let playerStyle = playerStyle, landStyle = landStyle
        let forceFullscreen = forceFullscreen
        let lyricLeft = lyricLeft, autoDownload = autoDownload
        let selectedSources = selectedSources
        let searchHistory = searchHistory
        let syncedPlaylists = syncedPlaylists, syncEnabled = syncEnabled
        let localPlaylists = localPlaylists, favorites = favorites, recent = recent
        Self.saveQueue.async {
            let d = UserDefaults.standard
            d.set(uid, forKey: "uid")
            d.set(nickname, forKey: "nickname")
            d.set(avatar, forKey: "avatar")
            d.set(cacheGB, forKey: "cacheGB")
            d.set(cacheCustom, forKey: "cacheCustom")
            d.set(songCoverOn, forKey: "songCoverOn")
            d.set(favTarget, forKey: "favTarget")
            d.set(homeMode, forKey: "homeMode")
            d.set(homeStyle, forKey: "homeStyle")
            d.set(playerStyle, forKey: "playerStyle")
            d.set(landStyle, forKey: "landStyle")
            d.set(forceFullscreen, forKey: "forceFullscreen")
            d.set(lyricLeft, forKey: "lyricLeft")
            d.set(autoDownload, forKey: "autoDownload")
            d.set(selectedSources, forKey: "selectedMusicSources")
            d.set(searchHistory, forKey: "searchHistory")
            func put<T: Encodable>(_ v: T, _ k: String) {
                if let data = try? JSONEncoder().encode(v) { d.set(data, forKey: k) }
            }
            put(syncedPlaylists, "syncedPlaylists")
            put(syncEnabled, "syncEnabled")
            put(localPlaylists, "localPlaylists")
            put(favorites, "favorites")
            put(recent, "recent")
        }
    }

    /// 旧数据/云端数据可能有重复 id、重复歌：列表 ForEach 撞 id
    /// 在新系统上会直接崩。进状态前先去重合并，歌不丢。
    static func cleanSongs(_ songs: [Song]) -> [Song] {
        var seen = Set<String>()
        return songs.filter { !$0.key.isEmpty && seen.insert($0.key).inserted }
    }
    static func cleanLocalPlaylists(_ lists: [LocalPlaylist]) -> [LocalPlaylist] {
        var out: [LocalPlaylist] = []
        var pos: [String: Int] = [:]
        for var pl in lists {
            if pl.id.isEmpty { pl.id = "mof-\(out.count)" }
            pl.songs = cleanSongs(pl.songs)
            if let i = pos[pl.id] {
                let have = Set(out[i].songs.map { $0.key })
                out[i].songs += pl.songs.filter { !have.contains($0.key) }
            } else {
                pos[pl.id] = out.count
                out.append(pl)
            }
        }
        return out.isEmpty
            ? [LocalPlaylist(id: "mof-default", name: "Mof歌单", songs: [])] : out
    }
    static func cleanSynced(_ lists: [PlaylistInfo]) -> [PlaylistInfo] {
        var seen = Set<Int64>()
        return lists.filter { seen.insert($0.id).inserted }
    }

    private func load() {
        let d = UserDefaults.standard
        uid = d.string(forKey: "uid") ?? ""
        nickname = d.string(forKey: "nickname") ?? ""
        avatar = d.string(forKey: "avatar") ?? ""
        let gb = d.double(forKey: "cacheGB")
        cacheGB = gb > 0 ? gb : 2
        cacheCustom = d.bool(forKey: "cacheCustom")
        // 没存过就用默认预设，存过才用她的选择
        songCoverOn = d.object(forKey: "songCoverOn") as? Bool ?? true
        favTarget = d.string(forKey: "favTarget") ?? "mof"
        homeMode = d.string(forKey: "homeMode") ?? "推荐"
        homeStyle = d.string(forKey: "homeStyle") ?? "默认"
        playerStyle = d.string(forKey: "playerStyle") ?? "经典"
        landStyle = d.string(forKey: "landStyle") ?? "跟随"
        forceFullscreen = d.object(forKey: "forceFullscreen") as? Bool ?? false
        lyricLeft = d.object(forKey: "lyricLeft") as? Bool ?? true
        autoDownload = d.object(forKey: "autoDownload") as? Bool ?? true
        selectedSources = MusicSource.enabled()
        searchHistory = d.stringArray(forKey: "searchHistory") ?? []
        func get<T: Decodable>(_ k: String) -> T? {
            guard let data = d.data(forKey: k) else { return nil }
            return try? JSONDecoder().decode(T.self, from: data)
        }
        syncedPlaylists = Self.cleanSynced(get("syncedPlaylists") ?? [])
        syncEnabled = get("syncEnabled") ?? [:]
        localPlaylists = Self.cleanLocalPlaylists(
            get("localPlaylists") ?? [LocalPlaylist(id: "mof-default", name: "Mof歌单", songs: [])])
        favorites = Self.cleanSongs(get("favorites") ?? [])
        recent = Array(Self.cleanSongs(get("recent") ?? []).prefix(100))
        // 设置值洗一遍：怪值不让主页/播放页走进不存在的样式
        if !["推荐", "我喜欢的音乐", "Mof歌单", "liked"].contains(homeMode),
           !homeMode.hasPrefix("local:"), !homeMode.hasPrefix("sync:") {
            homeMode = "推荐"
        }
        if !["默认", "瀑布"].contains(homeStyle) { homeStyle = "默认" }
        if !["经典", "极简"].contains(playerStyle) { playerStyle = "经典" }
        if !["跟随", "空间", "蒙太奇"].contains(landStyle) { landStyle = "跟随" }
        if !cacheGB.isFinite || cacheGB <= 0 || cacheGB > 20 { cacheGB = 2 }
    }

    /// 设置里勾选播放音源：至少留一个，改完清旧源缓存、
    /// 当前封面按新选择重配，搜索页跟着增减。
    func setSource(_ source: String, enabled: Bool) {
        let next = MusicSource.setEnabled(source, enabled)
        guard next != selectedSources else { return }
        selectedSources = next
        API.clearSourceCaches()
        player.refreshSourceCover()
        persist()
    }

    func persist() { save() }
}
