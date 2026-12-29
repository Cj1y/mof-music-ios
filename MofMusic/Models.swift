import Foundation
import AVFoundation
import MediaPlayer
import StoreKit
import UIKit
import ImageIO
import Intents
import CryptoKit
import CoreImage
import Security
import CommonCrypto
import WebKit

// MARK: - 数据模型（Apple Music 第六音源）

struct Song: Codable, Identifiable, Hashable, Sendable {
    var key: String          // netease:123 / qq:MID / kuwo:MUSIC_123
    var title: String
    var artist: String
    var durationMs: Int
    var cover: String
    var source: String       // netease / qq / kugou / qishui / bodian（旧歌单可能有 kuwo）
    var remoteId: String
    // QQ 播放文件名用 mediaMid、喜欢/加歌单用数字 id；其他平台
    // 也可放平台内部编号。旧缓存没有这两个字段也能解。
    var mediaMid: String? = nil
    var numericId: String? = nil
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
    // 登录账号的歌单：平台 + 平台歌单编号 + 所属账号。
    // 旧的网易云 UID 同步歌单没有这些字段，照旧按网易云数字 id。
    var source: String? = nil
    var remoteId: String? = nil
    var accountId: String? = nil
    var subtitle: String? = nil
    // 网易云那个「今天从xxx听起」统一显示每日推荐
    var displayName: String {
        let n = name.trimmingCharacters(in: .whitespaces)
        if n.hasPrefix("今天从") && n.contains("听起") {
            return "每日推荐"
        }
        return name
    }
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

    // Apple 首页推荐单独一份缓存，不和网易云那份混：
    // 切到 Apple 冷启动第一帧就摆 Apple 的，不先露网易云的
    private static let appleRecommendKey = "homeAppleRecommendCacheV1"
    private static let appleRecommendDayKey = "homeAppleRecommendDayV1"
    static var appleRecommend: [Song] {
        // 每日一批：不是今天存的就不摆，拿今天的新批
        let day = UserDefaults.standard
            .string(forKey: appleRecommendDayKey) ?? ""
        let today = DateFormatter.localizedString(
            from: Date(), dateStyle: .short, timeStyle: .none)
        guard day == today else { return [] }
        return cachedRecommend(appleRecommendKey)
    }
    static func saveAppleRecommend(_ songs: [Song]) {
        var seen = Set<String>()
        let clean = songs.filter {
            !$0.title.isEmpty && seen.insert($0.key).inserted
        }
        guard !clean.isEmpty,
              let data = try? JSONEncoder().encode(clean) else { return }
        UserDefaults.standard.set(data, forKey: appleRecommendKey)
        UserDefaults.standard.set(
            DateFormatter.localizedString(
                from: Date(), dateStyle: .short,
                timeStyle: .none),
            forKey: appleRecommendDayKey)
    }
    // 非 Apple 账号首页推荐按账号单独缓存：切酷狗先摆酷狗
    // 那份、切 QQ 先摆 QQ 那份，绝不先露上一平台的推荐。
    // 按天存，昨天的每日推荐不冒充今天的。
    private static func accountRecommendKey(_ accountId: String) -> String {
        let day = DateFormatter.localizedString(
            from: Date(), dateStyle: .short, timeStyle: .none)
        return "homeAccountRecommendV1-\(accountId)-\(day)"
    }
    static func accountRecommend(accountId: String) -> [Song] {
        cachedRecommend(accountRecommendKey(accountId))
    }
    static func saveAccountRecommend(_ songs: [Song],
                                     accountId: String) {
        var seen = Set<String>()
        let clean = songs.filter {
            !$0.title.isEmpty && seen.insert($0.key).inserted
        }
        guard !clean.isEmpty,
              let data = try? JSONEncoder().encode(clean) else { return }
        UserDefaults.standard.set(
            data, forKey: accountRecommendKey(accountId))
    }
    static func initialRecommend() -> [Song] {
        if let account = AccountStore.active() {
            if account.platform == "apple" {
                return appleRecommend
            }
            if account.platform != "netease" {
                return accountRecommend(accountId: account.id)
            }
        }
        return recommend(uid: storedUID)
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

/// 网易云 / QQ音乐 / 酷狗 / 汽水 / 波点 / Apple Music。
/// 默认六路都开；
/// 关掉的源不参与搜歌、语音、播放匹配、封面和歌词匹配。
/// 歌单本身（同步来的歌单、本地歌单）不删歌，播的时候
/// 按这里选的源重新匹配同一首。
enum MusicSource {
    static let all = ["netease", "qq", "kugou", "qishui",
                      "bodian", "apple", "spotify"]
    static let names = ["netease": "网易云", "qq": "QQ音乐",
                        "kugou": "酷狗", "qishui": "汽水",
                        "bodian": "波点", "apple": "Apple Music",
                        "spotify": "Spotify",
                        "kuwo": "酷我"]
    static func name(_ source: String) -> String { names[source] ?? source }
    private static let key = "selectedMusicSources"

    static func enabled() -> [String] {
        guard let saved = UserDefaults.standard.stringArray(forKey: key)
        else { return all }
        // 旧版三源（网易云/QQ/酷我）迁到五源：原来全开的
        // 迁完五路全开；只选了酷我的，换成酷狗顶上不落空。
        var migrated = saved
        if saved.contains("kuwo") {
            migrated.removeAll { $0 == "kuwo" }
            if saved.count >= 3 {
                migrated += ["kugou", "qishui", "bodian"]
            } else if migrated.isEmpty {
                migrated = ["kugou"]
            }
        }
        var clean = all.filter { migrated.contains($0) }
        // Apple Music 是后加的第六路：老选择里没有它，
        // 第一次见到默认开着；她手动关掉后记下，不再加回。
        let appleKey = "appleSourceSeen"
        if !UserDefaults.standard.bool(forKey: appleKey) {
            UserDefaults.standard.set(true, forKey: appleKey)
            if !clean.contains("apple") { clean.append("apple") }
            clean = all.filter { clean.contains($0) }
        }
        // Spotify 是后加的第七路：第一次见到默认开着，
        // 她手动关掉后记下，不再加回。
        let spotifyKey = "spotifySourceSeen"
        if !UserDefaults.standard.bool(forKey: spotifyKey) {
            UserDefaults.standard.set(true, forKey: spotifyKey)
            if !clean.contains("spotify") { clean.append("spotify") }
            clean = all.filter { clean.contains($0) }
        }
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


/// 音质选择：默认标准（128K 小文件，出声最快，她定的不往下降）；
/// 高品质/无损只在她主动选时才拿大文件，拿不到退回标准路。
enum AudioQuality: String, CaseIterable {
    case standard = "标准"
    case high = "高品质"
    case lossless = "无损"
    static var current: AudioQuality {
        AudioQuality(rawValue: UserDefaults.standard
            .string(forKey: "audioQuality") ?? "") ?? .standard
    }
    var neteaseLevel: String {
        switch self {
        case .standard: return "standard"
        case .high: return "exhigh"
        case .lossless: return "lossless"
        }
    }
    var bitrate: Int {
        switch self {
        case .standard: return 128
        case .high: return 320
        case .lossless: return 999
        }
    }
}

// MARK: - 登录账号（五平台多账号，凭证只存 Keychain）

/// 一个登录账号。cookies 是平台凭证（等同登录态），
/// 只存本机 Keychain，不进 UserDefaults、不上云、不打日志。
struct MusicAccount: Codable, Identifiable, Hashable {
    var id: String            // 平台:用户编号
    var platform: String      // netease/qq/kugou/qishui/bodian
    var userId: String
    var nickname: String
    var avatar: String
    var cookies: [String: String]
    var extra: [String: String] = [:]
    var updatedAt: Double = 0
    var expired: Bool = false
}

enum AccountStore {
    private static let service = "us.ci.mmmmmof.mofmusic.accounts"
    private static let accountKey = "musicAccountsV1"
    private static let activeKey = "activeMusicAccountId"
    private static let lock = NSLock()
    private static var cached: [MusicAccount]?

    static func all() -> [MusicAccount] {
        lock.lock(); defer { lock.unlock() }
        if let cached { return cached }
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: accountKey,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data,
              let list = try? JSONDecoder().decode(
                [MusicAccount].self, from: data)
        else { cached = []; return [] }
        cached = list
        return list
    }

    private static func persist(_ list: [MusicAccount]) {
        lock.lock(); cached = list; lock.unlock()
        guard let data = try? JSONEncoder().encode(list) else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: accountKey,
        ]
        SecItemDelete(query as CFDictionary)
        var add = query
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] =
            kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }

    static var activeId: String {
        get { UserDefaults.standard.string(forKey: activeKey) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: activeKey) }
    }

    static func active() -> MusicAccount? {
        let list = all()
        return list.first { $0.id == activeId } ?? list.first
    }

    /// 某平台当前用的账号：激活的正好是这个平台就用它，
    /// 不是就用这个平台最近登录的那个。搜索/播放借凭证时
    /// 按平台拿，不串号。
    static func account(for platform: String) -> MusicAccount? {
        let list = all().filter { $0.platform == platform }
        if let a = active(), a.platform == platform { return a }
        return list.max { $0.updatedAt < $1.updatedAt }
    }

    static func upsert(_ account: MusicAccount) {
        var list = all()
        var next = account
        next.updatedAt = Date().timeIntervalSince1970
        next.expired = false
        if let i = list.firstIndex(where: { $0.id == next.id }) {
            list[i] = next
        } else {
            list.append(next)
        }
        persist(list)
        activeId = next.id
    }

    static func updateCookies(id: String,
                              cookies: [String: String]) {
        guard !cookies.isEmpty else { return }
        var list = all()
        guard let i = list.firstIndex(where: { $0.id == id })
        else { return }
        for (k, v) in cookies where !v.isEmpty {
            list[i].cookies[k] = v
        }
        list[i].updatedAt = Date().timeIntervalSince1970
        persist(list)
    }

    static func markExpired(id: String) {
        var list = all()
        guard let i = list.firstIndex(where: { $0.id == id })
        else { return }
        list[i].expired = true
        persist(list)
    }

    static func remove(id: String) {
        var list = all()
        list.removeAll { $0.id == id }
        persist(list)
        if activeId == id { activeId = list.first?.id ?? "" }
    }

    static func setActive(id: String) {
        guard all().contains(where: { $0.id == id }) else { return }
        activeId = id
        // 切过去的账号算最近用，平台内借凭证优先它
        var list = all()
        if let i = list.firstIndex(where: { $0.id == id }) {
            list[i].updatedAt = Date().timeIntervalSince1970
            persist(list)
        }
    }
}

/// Cookie 头解析/拼装，各平台登录共用。
enum CookieBox {
    static func parse(_ text: String) -> [String: String] {
        var out: [String: String] = [:]
        var cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.lowercased().hasPrefix("cookie:") {
            cleaned = String(cleaned.dropFirst(7))
        }
        // JSON 形式 {"uin":"...","qm_keyst":"..."} 也认
        if let data = cleaned.data(using: .utf8),
           let obj = (try? JSONSerialization.jsonObject(with: data))
               as? [String: Any] {
            for (k, v) in obj {
                let value = PJSON.str(v)
                if !value.isEmpty { out[k] = value }
            }
            if !out.isEmpty { return out }
        }
        cleaned = cleaned.replacingOccurrences(of: "\n", with: ";")
            .replacingOccurrences(of: "\r", with: ";")
        for part in cleaned.split(separator: ";") {
            let kv = part.split(separator: "=", maxSplits: 1)
            guard kv.count == 2 else { continue }
            let k = kv[0].trimmingCharacters(in: .whitespaces)
            let v = kv[1].trimmingCharacters(
                in: CharacterSet.whitespaces.union(
                    CharacterSet(charactersIn: "\"','")))
            if !k.isEmpty, !v.isEmpty { out[k] = v }
        }
        return out
    }

    static func header(_ cookies: [String: String],
                       keys: [String]? = nil) -> String {
        let use = keys ?? Array(cookies.keys).sorted()
        return use.compactMap { k in
            cookies[k].map { "\(k)=\($0)" }
        }.joined(separator: "; ")
    }

    /// 从响应 Set-Cookie 里吸收新凭证（只收白名单键）。
    static func absorb(_ response: HTTPURLResponse?,
                       into cookies: inout [String: String],
                       keys: Set<String>) {
        guard let response,
              let raw = response.value(
                forHTTPHeaderField: "Set-Cookie") else { return }
        // 多个 cookie 逗号分隔，Expires 里也有逗号，按
        // "键=" 出现位置切更稳
        for key in keys {
            guard let r = raw.range(of: "\(key)=") else { continue }
            let tail = raw[r.upperBound...]
            let value = tail.prefix {
                $0 != ";" && $0 != "," && !$0.isWhitespace
            }
            if !value.isEmpty { cookies[key] = String(value) }
        }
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

/// 动态封面只接当前音源：这首歌是哪个平台的，就只去
/// 那个平台找动态封面——网易云（歌曲级，游客身份）、
/// QQ 音乐（专辑级）。其他平台（酷狗/汽水/波点/旧酷我）
/// 没有就回空，播放页照旧静态封面，不去别的平台凑。
/// 网易云地址约半小时过期、QQ 约 6 小时，所以拿到只缓存 20 分钟，
/// 没拿到缓存 6 小时免得每首反复问。
static func dynamicCover(song: Song) async -> String {
let key = song.source + "|" + song.title
    + "|" + song.artist
dynLock.lock()
if let hit = dynCoverCache[key], hit.until > Date() {
dynLock.unlock()
return hit.url
}
dynLock.unlock()
let url: String
switch song.source {
case "netease":
    url = await neteaseDynamicCover(song: song)
case "qq":
    url = await qqDynamicCover(song: song)
default:
    url = ""
}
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

/// 封面只接当前音源：这首歌自带的封面直接用；没封面
/// 就只去它自己那个平台严格认同一首拿封面，认不到回空，
/// 不去别的平台凑。列表一屏很多行，同时只搜 4 首，
/// 认过的记内存，滑回去不重搜。
static func matchedCover(song: Song) async -> String {
    if !song.cover.isEmpty {
        // Apple 资料库记号不等于真有图：云端歌没下载时
        // artwork 抽出来是空，记号摆着界面就一直灰，
        // 还以为有封面不去补。验到真图才算有，
        // 抽不到就往下走 Apple 目录补封面。
        if AppleDirect.isLibraryCover(song.cover) {
            let ref = song.cover
            let hasData = await Task.detached(
                priority: .userInitiated) {
                AppleDirect.libraryCoverData(ref: ref) != nil
            }.value
            if hasData { return song.cover }
        } else {
            return song.cover
        }
    }
    let key = song.key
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
        let cover = await searchMatchedCover(song: song)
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

private static func searchMatchedCover(song: Song) async -> String {
    if song.source == "apple" {
        // 先按歌曲编号去 Apple 目录拿这首自己的封面：
        // 编号对上就是同一首，不用认歌名歌手，
        // 云端歌资料库抽不到图时就靠这条补。
        // 大陆区目录是空的，catalogCovers 会换港/台/美查。
        if !song.remoteId.isEmpty,
           song.remoteId.allSatisfy({ $0.isNumber }),
           let cover = await AppleDirect.catalogCovers(
               storeIds: [song.remoteId])[song.remoteId],
           !cover.isEmpty {
            return cover
        }
        // 资料库里同一首的封面，验到真图才用，
        // 只记记号抽不到图就是歌单里全灰的根子
        if let item = await AppleDirect.libraryMatchAsync(
            title: song.title, artist: song.artist) {
            let ref = AppleDirect.coverRef(for: item)
            if !ref.isEmpty {
                let hasData = await Task.detached(
                    priority: .userInitiated) {
                    AppleDirect.libraryCoverData(ref: ref) != nil
                }.value
                if hasData { return ref }
            }
        }
        // 没编号/编号查不到：去 Apple 目录严格认同一首，
        // 账号地区查不到换港/台/美，不只查账号地区
        if let hit = await AppleDirect.catalogMatch(
            title: song.title, artist: song.artist,
            durationMs: song.durationMs),
           !hit.cover.isEmpty {
            return hit.cover
        }
        return ""
    }
    // 只搜当前音源这一个平台
    let hits = await search(song.artist + " " + song.title,
                            source: song.source, timeout: 6)
    let candidates = hits.filter {
        dynSameSong($0, as: song) && !$0.cover.isEmpty
    }.sorted {
        let a = song.durationMs > 0 && $0.durationMs > 0
            ? abs(song.durationMs - $0.durationMs) : Int.max
        let b = song.durationMs > 0 && $1.durationMs > 0
            ? abs(song.durationMs - $1.durationMs) : Int.max
        return a < b
    }
    return candidates.first?.cover ?? ""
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

static func appleWebToken() async -> String? {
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

static func appleGet(_ s: String, token: String) async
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
            // 登录态直连官方在前，本站多路兜底合并
            async let direct = QQDirect.search(q, offset: offset,
                                               account: AccountStore.account(for: "qq"))
            async let legacy = qqSearch(q, offset: offset, timeout: timeout)
            let (d, l) = await (direct, legacy)
            return Array(cleanSearchResults(mergeSongs(d, l), query: q).prefix(30))
        case "kugou", "qishui", "bodian", "apple", "spotify":
            let hits = await ProviderAPI.search(source, q, offset: offset)
            return Array(cleanSearchResults(hits, query: q).prefix(30))
        case "kuwo":
            return await kuwoSearch(q, offset: offset, timeout: timeout)
        default:
            async let direct = NeteaseDirect.search(
                q, offset: offset, account: AccountStore.account(for: "netease"))
            async let legacy: [Song] = {
                let d = await get("/api/search?q=\(enc(q))&offset=\(offset)",
                                  timeout: timeout)
                return parseSongs(d?["songs"], source: "netease")
            }()
            let (d, l) = await (direct, legacy)
            return Array(cleanSearchResults(mergeSongs(d, l), query: q).prefix(30))
        }
    }

    /// 两路结果合并：先定顺序，后补缺的封面/时长/歌手
    static func mergeSongs(_ first: [Song], _ second: [Song]) -> [Song] {
        var order: [String] = []
        var byKey: [String: Song] = [:]
        for song in first + second {
            if var old = byKey[song.key] {
                if old.cover.isEmpty { old.cover = song.cover }
                if old.durationMs == 0 { old.durationMs = song.durationMs }
                if old.artist.isEmpty { old.artist = song.artist }
                if old.mediaMid == nil { old.mediaMid = song.mediaMid }
                if old.numericId == nil { old.numericId = song.numericId }
                byKey[song.key] = old
            } else {
                byKey[song.key] = song
                order.append(song.key)
            }
        }
        return order.compactMap { byKey[$0] }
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
        if ["kugou", "qishui", "bodian", "apple", "spotify"].contains(source) {
            return await ProviderAPI.searchHome(source)
        }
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
    /// excluding：无限推荐下一批不重复已经摆着的；
    /// limit：这一批拿几首（首页下拉一次 30）。
    static func styleRecommend(liked: [Song],
                               excluding: Set<String> = [],
                               limit: Int = 30,
                               source: String? = nil) async -> [Song] {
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
                    // 首页跟账号走时只搜当前账号平台：
                    // 切酷狗推荐全是酷狗歌，不混其他平台
                    for src in source.map({ [$0] }) ?? enabledSources {
                        let hits = await search(artist, source: src).filter {
                            $0.artist.lowercased().contains(artist.lowercased()) && !likedKeys.contains($0.key) && !excluding.contains($0.key)
                        }
                        for hit in hits where seen.insert(hit.key).inserted {
                            merged.append(hit)
                        }
                    }
                    return (i, Array(merged.prefix(30)))
                }
            }
            var slots = Array(repeating: [Song](), count: rotated.count)
            for await (i, hits) in group { slots[i] = hits }
            return slots
        }
        var out: [Song] = []
        var seen = Set<String>()
        var round = 0
        while out.count < limit {
            var added = false
            for bucket in buckets where round < bucket.count {
                let s = bucket[round]
                if seen.insert(s.key).inserted { out.append(s); added = true }
                if out.count >= limit { break }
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
    /// 其他源先到只扣 300ms 等酷狗，扣满就用先到的，冷启动第一首少等。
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
            let url = await racePlayURL(song: knownSong)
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
        // 时长在 resolveURL 已补过，这里不再补第二遍：
        // QQ 没时长的歌冷启动第一首会白等两次 qq-detail
        let knownSong = song
        // kind: 0 酷我路 / 1 其他路 / 2 扣满 / 3 封顶
        return await withTaskGroup(of: (Int, URL?).self, returning: URL?.self) { group in
            group.addTask { (0, await preferredLane(song: knownSong)) }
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
                                try? await Task.sleep(nanoseconds: 300_000_000)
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

    /// 快路：酷狗优先（照以前酷我优先的规矩换到五路），
    /// 别的源按严格同歌去酷狗找，三种写法并行搜。
    private static func preferredLane(song: Song) async -> URL? {
        guard sourceEnabled("kugou") else { return nil }
        if song.source == "kugou" { return await playURL(song: song) }
        let title = cleanTitle(song.title)
        let artist = firstArtist(song)
        var queries = [title, title + artist, "\(title) \(artist)"]
        var seenQ = Set<String>()
        queries = queries.filter { seenQ.insert($0).inserted }
        let hits = await parallelSearch(queries: queries, source: "kugou", as: song)
        return await raceHitURLs(hits, as: song)
    }

    /// 其他路：原源、同编号镜像（网易云）、网易云/QQ 严格同歌，
    /// 谁先拿到用谁。镜像同编号原唱、128K，不认错歌。
    private static func otherLane(song: Song) async -> URL? {
        await withTaskGroup(of: URL?.self, returning: URL?.self) { group in
            if song.source != "kugou", sourceEnabled(song.source) {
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
        for src in enabledSources
        where src != song.source && src != "kugou" && src != "apple"
            && src != "spotify" {
            lanes.append(("\(title) \(artist)", src))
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
            let u = "https://music-api.gdstudio.xyz/api.php?types=url&source=netease&id=\(song.remoteId)&br=\(AudioQuality.current.bitrate)"
            guard let url = URL(string: u) else { return nil }
            var req = URLRequest(url: url)
            req.setValue(ua, forHTTPHeaderField: "User-Agent")
            req.timeoutInterval = 1.6
            guard let (data, _) = try? await URLSession.shared.data(for: req),
                  let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  let s = obj["url"] as? String,
                  let br = (obj["br"] as? NSNumber)?.intValue,
                  br > 0, br <= AudioQuality.current.bitrate, usableAudioURL(s)
            else { continue }
            return webURL(s)
        }
        return nil
    }

    static func usableAudioURL(_ s: String) -> Bool {
        let t = s.lowercased()
        guard t.hasPrefix("http://") || t.hasPrefix("https://")
        else { return false }
        // 标准档只要小文件；她选了高品质/无损才放行大文件
        if AudioQuality.current == .standard {
            return !t.contains(".flac") && !t.contains("/m800")
                && !t.contains("/f000")
        }
        return true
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
            if song.source == "apple" { continue }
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
            if url == nil, song.source != "kugou" {
                let known = await withKnownDuration(song)
                url = await preferredLane(song: known)
                if let url { storePlayURL(url, key: song.key) }
            }
        }
        guard let url, !url.isFileURL else { return }
        prepareHead(song: song, url: url)
    }

    static func prepareHead(song: Song, url: URL) {
        urlLock.lock()
        if prepared[song.key]?.url != url {
            if prepared.count >= 8,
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
        // Apple Music 没有音频地址，走系统播放器，
        // 不许落到网易云分支拿它的编号去问地址
        // Spotify 没有整首音频地址（官方只给 Premium
        // 设备控制/试听），不拿 30 秒试听冒充整首：
        // 回空，上层按严格同歌去其他已选源找同一首。
        if song.source == "apple" || song.source == "spotify" {
            return nil
        }
        switch song.source {
        case "kugou", "qishui", "bodian":
            return await ProviderAPI.playURL(song)
        case "qq":
            if let u = await QQDirect.playURL(
                song: song, account: AccountStore.account(for: "qq")) { return u }
            let d = await get("/api/qq-detail?mid=\(enc(song.remoteId))", timeout: 3.5)
            if let u = d?["audioUrl"] as? String, usableAudioURL(u) { return webURL(u) }
            return nil
        case "kuwo":
            let rid = song.remoteId.replacingOccurrences(of: "MUSIC_", with: "")
            let u = "https://mobi.kuwo.cn/mobi.s?f=web&source=kwplayercar_ar_6.0.0.9_B_jiakong_vh.apk&from=PC&type=convert_url_with_sign&br=\(AudioQuality.current.bitrate)kmp3&rid=\(rid)&user=C_APK_guanwang_\(Int(Date().timeIntervalSince1970))"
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
            if let u = await NeteaseDirect.playURL(
                song: song, account: AccountStore.account(for: "netease")) { return u }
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
        // v2：旧缓存存的是没逐字的逐行版，换版重拿逐字版
        song.key + "|" + sourceSignature + "|lyricv2"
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
        // 酷狗/汽水/波点自己的歌词先拿（严格同一首，不串）
        if ["kugou", "qishui", "bodian"].contains(song.source),
           sourceEnabled(song.source) {
            let lines = await ProviderAPI.lyrics(song)
            if !lines.isEmpty { return (lines, true) }
        }
        // 歌词也只从所选播放音源拿：选了网易云优先逐字+译文，
        // 没选网易云就只用 QQ 自己的逐行，酷我没有歌词接口
        if sourceEnabled("netease") {
            if song.source == "netease" {
                let (lines, responded) = await neteaseLyrics(id: song.remoteId)
                return (lines ?? [], responded)
            }
            async let own: ([LyricLine], Bool) = {
                if song.source == "qq", sourceEnabled("qq") {
                    let direct = await QQDirect.lyrics(
                        song, account: AccountStore.account(for: "qq"))
                    if !direct.isEmpty { return (direct, true) }
                    let d = await get("/api/qq-detail?mid=\(enc(song.remoteId))")
                    return (parseLRC(d?["lyric"] as? String ?? ""), d != nil)
                }
                return ([], false)
            }()
            async let matched: ([LyricLine]?, Bool) = {
                // Apple 歌名歌手常是繁体，先转简体再认，
                // 不然网易云同一首认不到、逐字拿不回来
                var want = song
                want.title = AppleDirect.hans(song.title)
                want.artist = AppleDirect.hans(song.artist)
                let title = cleanTitle(want.title)
                let artist = firstArtist(want)
                let hits = await search("\(title) \(artist)", source: "netease")
                guard let hit = hits.first(where: {
                    sourceMatch($0, as: want)
                        || sourceMatch($0, as: song)
                })
                else { return (nil, !hits.isEmpty) }
                return await neteaseLyrics(id: hit.remoteId)
            }()
            let (m, mResponded) = await matched
            if let m, !m.isEmpty { return (m, true) }
            let (ownLines, ownResponded) = await own
            return (ownLines, ownResponded || mResponded)
        }
        // 没选网易云：先原源自己的，再 QQ 严格同歌
        if ["kugou", "qishui", "bodian"].contains(song.source),
           sourceEnabled(song.source) {
            let lines = await ProviderAPI.lyrics(song)
            if !lines.isEmpty { return (lines, true) }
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
        let direct = await QQDirect.lyrics(
            match, account: AccountStore.account(for: "qq"))
        if !direct.isEmpty { return (direct, true) }
        let d = await get("/api/qq-detail?mid=\(enc(match.remoteId))")
        return (parseLRC(d?["lyric"] as? String ?? ""), d != nil)
    }

    private static func neteaseLyrics(id: String) async -> ([LyricLine]?, Bool) {
        let direct = await NeteaseDirect.lyrics(
            id: id, account: AccountStore.account(for: "netease"))
        func hasWords(_ lines: [LyricLine]) -> Bool {
            lines.filter { $0.words.count > 1 }.count >= 3
        }
        if hasWords(direct) { return (direct, true) }
        // 直连只拿到逐行不算完：再去网页接口拿逐字版，
        // 有逐字用逐字，没有才退回直连逐行
        let d = await get("/api/lyric?id=\(id)")
        guard let d else {
            return direct.isEmpty ? (nil, false) : (direct, true)
        }
        let lrc = d["lyric"] as? String ?? ""
        let tlrc = d["tlyric"] as? String ?? ""
        let yrc = d["yrc"] as? String ?? ""
        let ytlrc = d["ytlrc"] as? String ?? ""
        let yrcLines = parseYRC(yrc)
        // 有真逐字（至少 3 句、3 句不止一个字）才用逐字那份当基准
        let useYrc = yrcLines.count >= 3
            && yrcLines.filter { $0.words.count > 1 }.count >= 3
        let base = useYrc ? yrcLines : parseLRC(lrc)
        if base.isEmpty {
            return direct.isEmpty ? (nil, true) : (direct, true)
        }
        if !useYrc, !direct.isEmpty { return (direct, true) }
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


// MARK: - 五平台直连（自己写，参照 Antunes 的协议思路）

enum PJSON {
    static func dict(_ v: Any?) -> [String: Any] {
        v as? [String: Any] ?? [:]
    }
    static func list(_ v: Any?) -> [[String: Any]] {
        v as? [[String: Any]] ?? []
    }
    static func str(_ v: Any?) -> String {
        if let s = v as? String { return s }
        if let n = v as? NSNumber { return n.stringValue }
        return ""
    }
    static func int(_ v: Any?) -> Int {
        if let n = v as? NSNumber { return n.intValue }
        return Int(str(v)) ?? 0
    }
    static func int64(_ v: Any?) -> Int64 {
        if let n = v as? NSNumber { return n.int64Value }
        return Int64(str(v)) ?? 0
    }
}

enum ProviderHTTP {
    static func request(
        _ urlString: String, method: String = "GET",
        headers: [String: String] = [:], body: Data? = nil,
        timeout: TimeInterval = 12
    ) async -> (Data, HTTPURLResponse?)? {
        guard let url = URL(string: urlString) else { return nil }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.httpBody = body
        req.timeoutInterval = timeout
        req.httpShouldHandleCookies = false
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
        guard let (data, resp) = try? await URLSession.shared.data(
            for: req) else { return nil }
        return (data, resp as? HTTPURLResponse)
    }

    static func json(
        _ urlString: String, method: String = "GET",
        headers: [String: String] = [:], body: Data? = nil,
        timeout: TimeInterval = 12
    ) async -> ([String: Any], HTTPURLResponse?)? {
        guard let (data, resp) = await request(
            urlString, method: method, headers: headers,
            body: body, timeout: timeout),
              let obj = (try? JSONSerialization.jsonObject(with: data))
                as? [String: Any]
        else { return nil }
        return (obj, resp)
    }

    static func form(_ fields: [String: String]) -> Data {
        fields.map { "\(API.enc($0.key))=\(API.enc($0.value))" }
            .joined(separator: "&").data(using: .utf8) ?? Data()
    }

    static func jsonBody(_ obj: [String: Any]) -> Data {
        (try? JSONSerialization.data(withJSONObject: obj)) ?? Data()
    }
}

// MARK: 网易云直连（eapi + 扫码/短信/Cookie）

enum NeteaseDirect {
    static let cookieKeys: Set<String> = ["MUSIC_U", "__csrf", "NMTID"]
    private static let ua =
        "NeteaseMusic 9.0.90/5038 (iPhone; iOS 16.2; zh_CN)"

    private static var deviceId: String {
        let key = "neteaseDeviceIdV1"
        if let saved = UserDefaults.standard.string(forKey: key),
           saved.count == 52 { return saved }
        let fresh = (0..<26).map {
            _ in String(format: "%02X", UInt8.random(in: 0...255))
        }.joined()
        UserDefaults.standard.set(fresh, forKey: key)
        return fresh
    }

    private static func aesECB(_ data: Data, key: String) -> Data? {
        let keyData = Array(key.utf8)
        var out = [UInt8](repeating: 0, count: data.count + 32)
        var moved = 0
        let status = CCCrypt(
            CCOperation(kCCEncrypt), CCAlgorithm(kCCAlgorithmAES128),
            CCOptions(kCCOptionECBMode | kCCOptionPKCS7Padding),
            keyData, keyData.count, nil,
            [UInt8](data), data.count, &out, out.count, &moved)
        guard status == kCCSuccess else { return nil }
        return Data(out.prefix(moved))
    }

    /// eapi 请求。播放类路径先 iOS 参数，-460 再退桌面参数。
    static func eapi(
        _ path: String, payload: [String: Any],
        cookies: [String: String], iosParams: Bool = false
    ) async -> ([String: Any], [String: String])? {
        let apiPath = "/api" + path
        var body = payload
        var header: [String: Any] = [
            "osver": iosParams ? "16.2" : "17.0",
            "deviceId": deviceId,
            "os": iosParams ? "ios" : "pc",
            "appver": iosParams ? "9.0.90" : "3.1.17.204416",
            "versioncode": "140",
            "mobilename": "iPhone",
            "buildver": String(Int(Date().timeIntervalSince1970)),
            "resolution": "1170x2532",
            "channel": iosParams ? "distribution" : "netease",
            "requestId": "\(Int(Date().timeIntervalSince1970 * 1000))_"
                + String(format: "%04d", Int.random(in: 0...9999)),
            "__csrf": cookies["__csrf"] ?? "",
        ]
        if let u = cookies["MUSIC_U"] { header["MUSIC_U"] = u }
        if let n = cookies["NMTID"] { header["NMTID"] = n }
        body["header"] = header
        body["e_r"] = false
        guard let payloadData = try? JSONSerialization.data(
                withJSONObject: body),
              let payloadText = String(data: payloadData,
                                       encoding: .utf8)
        else { return nil }
        let digest = Insecure.MD5.hash(
            data: Data("nobody\(apiPath)use\(payloadText)md5forencrypt"
                .utf8))
            .map { String(format: "%02x", $0) }.joined()
        let plain = "\(apiPath)-36cd479b6b5-\(payloadText)"
            + "-36cd479b6b5-\(digest)"
        guard let cipher = aesECB(Data(plain.utf8),
                                  key: "e82ckenh8dichen8")
        else { return nil }
        let params = cipher.map { String(format: "%02X", $0) }.joined()
        var cookie = cookies
        cookie["os"] = iosParams ? "ios" : "pc"
        cookie["appver"] = iosParams ? "9.0.90" : "3.1.17.204416"
        let result = await ProviderHTTP.json(
            "https://interface.music.163.com/eapi" + path,
            method: "POST",
            headers: [
                "User-Agent": ua,
                "Content-Type": "application/x-www-form-urlencoded",
                "Cookie": CookieBox.header(cookie),
                "Referer": "https://music.163.com/",
            ],
            body: ProviderHTTP.form(["params": params]))
        guard let (json, resp) = result else { return nil }
        var next = cookies
        CookieBox.absorb(resp, into: &next, keys: cookieKeys)
        return (json, next)
    }

    /// 明文 web api（短信登录走这条）。
    static func webAPI(
        _ path: String, fields: [String: String],
        cookies: [String: String]
    ) async -> ([String: Any], [String: String])? {
        let result = await ProviderHTTP.json(
            "https://music.163.com/api" + path,
            method: "POST",
            headers: [
                "User-Agent": API.ua,
                "Content-Type": "application/x-www-form-urlencoded",
                "Cookie": CookieBox.header(cookies),
                "Referer": "https://music.163.com/",
            ],
            body: ProviderHTTP.form(fields))
        guard let (json, resp) = result else { return nil }
        var next = cookies
        CookieBox.absorb(resp, into: &next, keys: cookieKeys)
        return (json, next)
    }

    static func account(cookies: [String: String]) async
        -> MusicAccount? {
        guard cookies["MUSIC_U"] != nil,
              let (json, next) = await eapi(
                "/nuser/account/get", payload: [:], cookies: cookies),
              PJSON.int(json["code"]) == 200
        else { return nil }
        let profile = PJSON.dict(json["profile"])
        let uid = PJSON.str(profile["userId"])
        guard !uid.isEmpty, uid != "0" else { return nil }
        return MusicAccount(
            id: "netease:\(uid)", platform: "netease", userId: uid,
            nickname: PJSON.str(profile["nickname"]),
            avatar: PJSON.str(profile["avatarUrl"]),
            cookies: next,
            extra: ["vipType": PJSON.str(profile["vipType"])])
    }

    static func playlists(account: MusicAccount) async
        -> [PlaylistInfo] {
        guard let (json, next) = await eapi(
            "/user/playlist",
            payload: ["uid": account.userId, "limit": 2000,
                      "offset": 0, "includeVideo": true],
            cookies: account.cookies)
        else { return [] }
        AccountStore.updateCookies(id: account.id, cookies: next)
        return PJSON.list(json["playlist"]).compactMap { p in
            let pid = PJSON.int64(p["id"])
            guard pid != 0 else { return nil }
            let liked = PJSON.int(p["specialType"]) == 5
            let creator = PJSON.str(PJSON.dict(p["creator"])["userId"])
            return PlaylistInfo(
                id: pid, name: PJSON.str(p["name"]),
                cover: PJSON.str(p["picUrl"]).isEmpty
                    ? PJSON.str(p["coverImgUrl"])
                    : PJSON.str(p["picUrl"]),
                count: PJSON.int(p["trackCount"]), liked: liked,
                source: "netease", remoteId: String(pid),
                accountId: account.id,
                subtitle: liked ? "我喜欢"
                    : (creator == account.userId ? "自建" : "收藏"))
        }
    }

    static func song(_ d: [String: Any]) -> Song? {
        let id = PJSON.int64(d["id"])
        guard id != 0 else { return nil }
        let artists = PJSON.list(d["ar"]).isEmpty
            ? PJSON.list(d["artists"]) : PJSON.list(d["ar"])
        let album = PJSON.dict(d["al"]).isEmpty
            ? PJSON.dict(d["album"]) : PJSON.dict(d["al"])
        let duration = PJSON.int(d["dt"]) != 0
            ? PJSON.int(d["dt"]) : PJSON.int(d["duration"])
        return Song(
            key: "netease:\(id)", title: PJSON.str(d["name"]),
            artist: artists.map { PJSON.str($0["name"]) }
                .filter { !$0.isEmpty }.joined(separator: " / "),
            durationMs: duration,
            cover: PJSON.str(album["picUrl"]),
            source: "netease", remoteId: String(id),
            numericId: String(id))
    }

    static func playlistSongs(account: MusicAccount,
                              playlist: PlaylistInfo) async -> [Song] {
        let pid = playlist.remoteId ?? String(playlist.id)
        guard let (json, next) = await eapi(
            "/v6/playlist/detail",
            payload: ["id": pid, "n": 100000, "s": 8],
            cookies: account.cookies)
        else { return [] }
        AccountStore.updateCookies(id: account.id, cookies: next)
        let pl = PJSON.dict(json["playlist"])
        var songs = PJSON.list(pl["tracks"]).compactMap { song($0) }
        let ids = PJSON.list(pl["trackIds"]).map {
            PJSON.str($0["id"])
        }.filter { !$0.isEmpty }
        if ids.count > songs.count {
            let have = Set(songs.map { $0.remoteId })
            let missing = ids.filter { !have.contains($0) }
            var byId: [String: Song] = [:]
            for s in songs { byId[s.remoteId] = s }
            for start in stride(from: 0, to: missing.count, by: 500) {
                let batch = Array(missing[start..<min(
                    start + 500, missing.count)])
                let c = "[" + batch.map { "{\"id\":\($0)}" }
                    .joined(separator: ",") + "]"
                if let (detail, _) = await eapi(
                    "/v3/song/detail", payload: ["c": c],
                    cookies: next) {
                    for d in PJSON.list(detail["songs"]) {
                        if let s = song(d) { byId[s.remoteId] = s }
                    }
                }
            }
            songs = ids.compactMap { byId[$0] }
        }
        return songs.filter { !$0.title.isEmpty }
    }

    static func likedIds(account: MusicAccount) async -> Set<String> {
        guard let (json, _) = await eapi(
            "/song/like/get", payload: ["uid": account.userId],
            cookies: account.cookies)
        else { return [] }
        return Set((json["ids"] as? [Any] ?? []).map {
            PJSON.str($0)
        }.filter { !$0.isEmpty })
    }

    static func setLiked(account: MusicAccount, song: Song,
                         liked: Bool) async -> Bool {
        guard let (json, next) = await eapi(
            "/radio/like",
            payload: ["alg": "itembased", "trackId": song.remoteId,
                      "like": liked ? "true" : "false", "time": "3"],
            cookies: account.cookies)
        else { return false }
        AccountStore.updateCookies(id: account.id, cookies: next)
        return PJSON.int(json["code"]) == 200
    }

    static func search(_ q: String, offset: Int,
                       account: MusicAccount?) async -> [Song] {
        let cookies = account?.cookies ?? [:]
        guard let (json, next) = await eapi(
            "/cloudsearch/pc",
            payload: ["s": q, "type": 1, "limit": 30,
                      "offset": offset, "total": true],
            cookies: cookies)
        else { return [] }
        if let account {
            AccountStore.updateCookies(id: account.id, cookies: next)
        }
        let result = PJSON.dict(json["result"])
        return PJSON.list(result["songs"]).compactMap { song($0) }
            .filter { !$0.title.isEmpty }
    }

    // MARK: 登录后首页（每日推荐 / 私人雷达 / 私人漫游 / 相似）

    /// 每日推荐歌曲（登录后按账号口味）。
    static func dailySongs(account: MusicAccount) async -> [Song] {
        guard let (json, next) = await eapi(
            "/v3/discovery/recommend/songs", payload: [:],
            cookies: account.cookies)
        else { return [] }
        AccountStore.updateCookies(id: account.id, cookies: next)
        let data = PJSON.dict(json["data"])
        return PJSON.list(data["dailySongs"]).compactMap { song($0) }
            .filter { !$0.title.isEmpty }
    }

    /// 每日推荐歌单（登录后），首页大图后面的推荐歌单用这份。
    static func recommendPlaylists(account: MusicAccount) async
        -> [PlaylistInfo] {
        guard let (json, next) = await eapi(
            "/v1/discovery/recommend/resource", payload: [:],
            cookies: account.cookies)
        else { return [] }
        AccountStore.updateCookies(id: account.id, cookies: next)
        return PJSON.list(json["recommend"]).compactMap { p in
            let pid = PJSON.int64(p["id"])
            guard pid != 0 else { return nil }
            return PlaylistInfo(
                id: pid, name: PJSON.str(p["name"]),
                cover: PJSON.str(p["picUrl"]),
                count: PJSON.int(p["trackCount"]), liked: false,
                source: "netease", remoteId: String(pid),
                accountId: account.id)
        }.filter { !$0.name.isEmpty }
    }

    /// 私人雷达：网易云官方动态歌单，带登录态拿才是自己的。
    static func privateRadar(account: MusicAccount) async -> [Song] {
        let radar = PlaylistInfo(
            id: 3136952023, name: "私人雷达", cover: "",
            count: 0, liked: false, source: "netease",
            remoteId: "3136952023", accountId: account.id)
        return await playlistSongs(account: account, playlist: radar)
    }

    /// 私人漫游（私人 FM）：一次只给几首，连拿三批去重凑一列。
    static func personalRoam(account: MusicAccount) async -> [Song] {
        var out: [Song] = []
        var seen = Set<String>()
        var cookies = account.cookies
        for _ in 0..<3 {
            guard let (json, next) = await eapi(
                "/v1/radio/get", payload: [:], cookies: cookies)
            else { break }
            cookies = next
            for d in PJSON.list(json["data"]) {
                if let s = song(d), !s.title.isEmpty,
                   seen.insert(s.key).inserted {
                    out.append(s)
                }
            }
        }
        AccountStore.updateCookies(id: account.id, cookies: cookies)
        return out
    }

    /// 相似歌曲：按一首网易云歌找相近的。
    static func similarSongs(account: MusicAccount,
                             seedId: String) async -> [Song] {
        guard !seedId.isEmpty,
              let (json, next) = await eapi(
                "/discovery/simiSong",
                payload: ["songid": seedId, "offset": 0, "limit": 30],
                cookies: account.cookies)
        else { return [] }
        AccountStore.updateCookies(id: account.id, cookies: next)
        return PJSON.list(json["songs"]).compactMap { song($0) }
            .filter { !$0.title.isEmpty && $0.remoteId != seedId }
    }

    static func playURL(song: Song,
                        account: MusicAccount?) async -> URL? {
        for ios in [true, false] {
            guard let (json, next) = await eapi(
                "/song/enhance/player/url/v1",
                payload: ["ids": "[\(song.remoteId)]",
                          "level": AudioQuality.current.neteaseLevel,
                          "encodeType": "flac"],
                cookies: account?.cookies ?? [:], iosParams: ios)
            else { continue }
            if let account {
                AccountStore.updateCookies(id: account.id,
                                           cookies: next)
            }
            if PJSON.int(json["code"]) == -460, ios { continue }
            let first = PJSON.list(json["data"]).first ?? [:]
            if first["freeTrialInfo"] != nil,
               !(first["freeTrialInfo"] is NSNull) {
                return nil
            }
            let url = PJSON.str(first["url"])
            if API.usableAudioURL(url) { return API.webURL(url) }
            return nil
        }
        return nil
    }

    static func lyrics(song: Song,
                       account: MusicAccount?) async -> [LyricLine] {
        let cookies = account?.cookies ?? [:]
        if let (json, _) = await eapi(
            "/song/lyric/v1",
            // 版本号 -1 才回逐字 yrc，写 0 只回逐行，
            // 逐字歌词就是这么没的
            payload: ["id": song.remoteId, "cp": false, "lv": -1,
                      "kv": -1, "tv": -1, "rv": -1, "yv": -1,
                      "ytv": -1, "yrv": -1],
            cookies: cookies) {
            let yrc = PJSON.str(PJSON.dict(json["yrc"])["lyric"])
            let lrc = PJSON.str(PJSON.dict(json["lrc"])["lyric"])
            let yrcLines = API.parseYRC(yrc)
            let base = yrcLines.count >= 3 ? yrcLines
                : API.parseLRC(lrc)
            if !base.isEmpty {
                let trans = API.parseLRC(
                    PJSON.str(PJSON.dict(json["ytlrc"])["lyric"]))
                if trans.isEmpty { return base }
                return base.map { line in
                    var l = line
                    if let t = trans.min(by: {
                        abs($0.time - line.time)
                            < abs($1.time - line.time)
                    }), abs(t.time - line.time) < 1.2 {
                        l.translation = t.text
                    }
                    return l
                }
            }
        }
        return []
    }

    // 扫码登录
    static func qrKey() async -> String? {
        guard let (json, _) = await eapi(
            "/login/qrcode/unikey", payload: ["type": 3],
            cookies: [:]),
              PJSON.int(json["code"]) == 200
        else { return nil }
        let key = PJSON.str(PJSON.dict(json["data"])["unikey"])
        return key.isEmpty ? nil : key
    }

    /// code: 800过期 801等待 802已扫 803成功
    static func qrPoll(key: String) async
        -> (code: Int, cookies: [String: String],
            nickname: String, avatar: String) {
        guard let (json, next) = await eapi(
            "/login/qrcode/client/login",
            payload: ["key": key, "type": 3], cookies: [:])
        else { return (0, [:], "", "") }
        return (PJSON.int(json["code"]), next,
                PJSON.str(json["nickname"]),
                PJSON.str(json["avatarUrl"]))
    }

    static func smsSend(phone: String) async -> Bool {
        guard let (json, _) = await webAPI(
            "/sms/captcha/sent",
            fields: ["ctcode": "86", "cellphone": phone,
                     "secrete": "music_middleuser_pclogin"],
            cookies: [:])
        else { return false }
        return PJSON.int(json["code"]) == 200
    }

    static func smsLogin(phone: String, code: String) async
        -> MusicAccount? {
        guard let (json, next) = await webAPI(
            "/w/login/cellphone",
            fields: ["type": "1", "https": "true", "phone": phone,
                     "countrycode": "86", "captcha": code,
                     "remember": "true"],
            cookies: [:]),
              PJSON.int(json["code"]) == 200
        else { return nil }
        return await account(cookies: next)
    }
}

// MARK: QQ 音乐直连（musicu + 扫码/Cookie）

enum QQDirect {
    static let cookieKeys: Set<String> = [
        "uin", "p_uin", "wxuin", "wxopenid", "qm_keyst",
        "qqmusic_key", "music_key", "musickey", "wxskey",
        "wx_skey", "p_skey", "skey", "encryptUin", "euin",
        "openid", "unionid", "refresh_token", "musickeyCreateTime",
        "keyExpiresIn", "ptnick", "logo", "tmeLoginType",
        "str_musicid", "musicid", "loginType",
    ]
    private static let webUA =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
        + "AppleWebKit/537.36 (KHTML, like Gecko) "
        + "Chrome/120.0 Safari/537.36"
    private static let appUA = "QQMusic 14090008(android 10)"

    static var guid: String {
        let key = "qqGuidV1"
        if let saved = UserDefaults.standard.string(forKey: key),
           saved.count == 10 { return saved }
        let fresh = String((0..<10).map {
            _ in String(Int.random(in: 0...9))
        }.joined())
        UserDefaults.standard.set(fresh, forKey: key)
        return fresh
    }

    static func hash5381(_ text: String) -> Int {
        var h = 5381
        for unit in text.utf16 {
            h = (h + (h << 5) + Int(unit)) & 0x7fff_ffff
        }
        return h
    }

    static func gTk(_ cookies: [String: String]) -> Int {
        for k in ["p_skey", "skey", "qm_keyst", "qqmusic_key"] {
            if let v = cookies[k], !v.isEmpty { return hash5381(v) }
        }
        return 5381
    }

    private static func loginType(_ cookies: [String: String]) -> Int {
        Int(cookies["tmeLoginType"] ?? cookies["loginType"] ?? "")
            ?? (cookies["wxuin"] != nil ? 1 : 2)
    }

    private static func authst(_ cookies: [String: String]) -> String {
        cookies["musickey"] ?? cookies["qm_keyst"]
            ?? cookies["qqmusic_key"] ?? cookies["music_key"] ?? ""
    }

    private static func uin(_ cookies: [String: String]) -> String {
        let raw = cookies["uin"] ?? cookies["p_uin"]
            ?? cookies["wxuin"] ?? cookies["str_musicid"]
            ?? cookies["musicid"] ?? "0"
        return raw.replacingOccurrences(of: "o", with: "")
    }

    static func comm(kind: String,
                     cookies: [String: String]) -> [String: Any] {
        switch kind {
        case "desktop":
            return ["ct": 19, "cv": 1859, "uin": 0]
        case "app":
            return ["ct": 11, "cv": 14090008, "v": 14090008,
                    "chid": "10003505", "tmeAppID": "qqmusic",
                    "tmeLoginType": loginType(cookies),
                    "qq": uin(cookies), "uin": uin(cookies),
                    "authst": authst(cookies)]
        case "vkey":
            return ["uin": uin(cookies), "format": "json",
                    "ct": 20, "cv": 0, "authst": authst(cookies),
                    "qq": uin(cookies),
                    "tmeLoginType": loginType(cookies)]
        default:
            return ["ct": 24, "cv": 0, "uin": uin(cookies),
                    "qq": uin(cookies), "format": "json",
                    "tmeLoginType": loginType(cookies),
                    "authst": authst(cookies)]
        }
    }

    /// musicu 一次可带多个 req，返回每个 req 的 data。
    static func musicu(
        _ reqs: [(module: String, method: String,
                  param: [String: Any])],
        kind: String = "web", cookies: [String: String]
    ) async -> ([[String: Any]], [String: String])? {
        var body: [String: Any] = ["comm": comm(kind: kind,
                                                cookies: cookies)]
        for (i, req) in reqs.enumerated() {
            body["req_\(i)"] = ["module": req.module,
                                "method": req.method,
                                "param": req.param]
        }
        let result = await ProviderHTTP.json(
            "https://u.y.qq.com/cgi-bin/musicu.fcg",
            method: "POST",
            headers: [
                "User-Agent": kind == "app" ? appUA : webUA,
                "Content-Type": "application/json",
                "Cookie": CookieBox.header(cookies),
                "Referer": "https://y.qq.com/",
            ],
            body: ProviderHTTP.jsonBody(body))
        guard let (json, resp) = result else { return nil }
        var next = cookies
        CookieBox.absorb(resp, into: &next, keys: cookieKeys)
        var out: [[String: Any]] = []
        for i in reqs.indices {
            let item = PJSON.dict(json["req_\(i)"])
            out.append(PJSON.int(item["code"]) == 0
                ? PJSON.dict(item["data"]) : [:])
        }
        return (out, next)
    }

    static func account(cookies: [String: String]) async
        -> MusicAccount? {
        let hasIdentity = ["uin", "p_uin", "wxuin", "str_musicid"]
            .contains { cookies[$0] != nil }
        let hasKey = ["qm_keyst", "qqmusic_key", "musickey",
                      "music_key", "wxskey", "p_skey", "skey"]
            .contains { cookies[$0] != nil }
        guard hasIdentity, hasKey else { return nil }
        var next = cookies
        var nickname = ""
        var avatar = ""
        var encrypt = cookies["encryptUin"] ?? cookies["euin"] ?? ""
        if let (datas, merged) = await musicu(
            [("music.UnifiedHomepage.UnifiedHomepageSrv",
              "GetHomepageHeader",
              ["uin": encrypt.isEmpty ? uin(cookies) : encrypt,
               "IsQueryTabDetail": 0])],
            kind: "app", cookies: cookies),
           let data = datas.first, !data.isEmpty {
            next = merged
            let base = PJSON.dict(PJSON.dict(data["Info"])["BaseInfo"])
            nickname = PJSON.str(base["Name"]).isEmpty
                ? PJSON.str(base["Nick"]) : PJSON.str(base["Name"])
            avatar = PJSON.str(base["BigAvatar"]).isEmpty
                ? PJSON.str(base["Avatar"])
                : PJSON.str(base["BigAvatar"])
        }
        if nickname.isEmpty {
            // 老主页接口兜底，顺便拿 encrypt_uin
            let url = "https://c.y.qq.com/rsc/fcgi-bin/"
                + "fcg_get_profile_homepage.fcg?cid=205360838"
                + "&userid=0&g_tk=\(gTk(cookies))"
                + "&loginUin=\(uin(cookies))&format=json"
            if let (json, resp) = await ProviderHTTP.json(
                url, headers: [
                    "User-Agent": webUA,
                    "Cookie": CookieBox.header(cookies),
                    "Referer": "https://y.qq.com/",
                ]) {
                CookieBox.absorb(resp, into: &next, keys: cookieKeys)
                let creator = PJSON.dict(
                    PJSON.dict(json["data"])["creator"])
                nickname = PJSON.str(creator["nick"])
                avatar = PJSON.str(creator["headpic"])
                if encrypt.isEmpty {
                    encrypt = PJSON.str(creator["encrypt_uin"])
                }
            }
        }
        if nickname.isEmpty {
            let nick = (cookies["ptnick"] ?? "")
                .removingPercentEncoding ?? ""
            nickname = nick
        }
        // 有真凭证（musickey/qm_keyst）但资料接口没回昵称时，
        // 不再整单判失败——四种登录最后都卡在这一步。
        // 昵称先用平台名，歌单同步时资料会再补。
        let hasRealKey = ["musickey", "qm_keyst", "qqmusic_key"]
            .contains { !(cookies[$0] ?? "").isEmpty }
        guard !nickname.isEmpty || hasRealKey else { return nil }
        if nickname.isEmpty { nickname = "QQ音乐" }
        if !encrypt.isEmpty { next["encryptUin"] = encrypt }
        var uid = uin(next)
        if uid == "0" || uid.isEmpty {
            uid = encrypt.isEmpty
                ? (next["wxopenid"] ?? next["openid"] ?? "") : encrypt
        }
        guard !uid.isEmpty, uid != "0" else { return nil }
        return MusicAccount(
            id: "qq:\(uid)", platform: "qq", userId: uid,
            nickname: nickname, avatar: avatar, cookies: next,
            extra: ["encryptUin": encrypt,
                    "loginType": String(loginType(next))])
    }

    static func song(_ d: [String: Any]) -> Song? {
        let mid = PJSON.str(d["mid"]).isEmpty
            ? PJSON.str(d["songmid"]) : PJSON.str(d["mid"])
        guard !mid.isEmpty else { return nil }
        let album = PJSON.dict(d["album"])
        let albumMid = PJSON.str(album["mid"]).isEmpty
            ? PJSON.str(d["albummid"]) : PJSON.str(album["mid"])
        let pmid = PJSON.str(album["pmid"])
        let coverMid = pmid.isEmpty ? albumMid : pmid
        let file = PJSON.dict(d["file"])
        let mediaMid = PJSON.str(file["media_mid"]).isEmpty
            ? PJSON.str(d["strMediaMid"])
            : PJSON.str(file["media_mid"])
        let numeric = PJSON.str(d["id"]).isEmpty
            ? PJSON.str(d["songid"]) : PJSON.str(d["id"])
        return Song(
            key: "qq:\(mid)",
            title: PJSON.str(d["name"]).isEmpty
                ? PJSON.str(d["songname"]) : PJSON.str(d["name"]),
            artist: PJSON.list(d["singer"]).map {
                PJSON.str($0["name"])
            }.filter { !$0.isEmpty }.joined(separator: " / "),
            durationMs: PJSON.int(d["interval"]) * 1000,
            cover: coverMid.isEmpty ? ""
                : "https://y.gtimg.cn/music/photo_new/"
                + "T002R500x500M000\(coverMid).jpg",
            source: "qq", remoteId: mid,
            mediaMid: mediaMid.isEmpty ? nil : mediaMid,
            numericId: numeric.isEmpty || numeric == "0"
                ? nil : numeric)
    }

    private static func playlistInfo(
        _ p: [String: Any], account: MusicAccount,
        subtitle: String
    ) -> PlaylistInfo? {
        let dissid = [p["dissid"], p["diss_id"], p["tid"],
                      p["dirid"]].map { PJSON.str($0) }
            .first { !$0.isEmpty && $0 != "0" } ?? ""
        let dirid = [p["dirid"], p["dirId"], p["dir_id"]]
            .map { PJSON.int($0) }.first { $0 > 0 } ?? 0
        let name = [p["dirName"], p["diss_name"], p["name"],
                    p["title"]].map { PJSON.str($0) }
            .first { !$0.isEmpty } ?? ""
        guard !dissid.isEmpty, !name.isEmpty,
              !name.contains("空间背景") else { return nil }
        // QQ 我喜欢 dirid 不一定是 201，名字也认
        let liked = dirid == 201 || name == "我喜欢"
            || name == "我喜欢的音乐"
        var cover = [p["logo"], p["picurl"], p["picUrl"],
                     p["cover"], p["imgurl"], p["imgUrl"],
                     p["diss_pic"], p["pic"], p["coverUrl"],
                     p["dirPic"], p["album_pic"]]
            .map { PJSON.str($0) }
            .first { $0.hasPrefix("http") || $0.hasPrefix("//") }
            ?? ""
        if cover.isEmpty {
            // 封面藏在嵌套字典里也认
            for key in ["cover", "pic", "logo", "img"] {
                let d = PJSON.dict(p[key])
                let u = [d["url"], d["picurl"], d["logo"]]
                    .map { PJSON.str($0) }
                    .first { $0.hasPrefix("http")
                        || $0.hasPrefix("//") } ?? ""
                if !u.isEmpty { cover = u; break }
            }
        }
        if cover.hasPrefix("//") { cover = "https:" + cover }
        let count = [p["songNum"], p["song_cnt"], p["songnum"],
                     p["total"]].map { PJSON.int($0) }
            .first { $0 > 0 } ?? 0
        return PlaylistInfo(
            id: Int64(dissid) ?? Int64(abs(dissid.hashValue)),
            name: liked ? "我喜欢的音乐" : name,
            cover: cover, count: count, liked: liked,
            source: "qq", remoteId: dissid,
            accountId: account.id,
            subtitle: liked ? "我喜欢" : subtitle)
    }

    static func playlists(account: MusicAccount) async
        -> [PlaylistInfo] {
        var out: [PlaylistInfo] = []
        var seen = Set<String>()
        func add(_ list: [PlaylistInfo]) {
            for pl in list where seen.insert(pl.remoteId ?? "")
                .inserted { out.append(pl) }
        }
        if let (datas, next) = await musicu(
            [("music.musicasset.PlaylistBaseRead",
              "GetPlaylistByUin", ["uin": account.userId])],
            kind: "app", cookies: account.cookies),
           let data = datas.first {
            AccountStore.updateCookies(id: account.id, cookies: next)
            add(PJSON.list(data["v_playlist"]).compactMap {
                playlistInfo($0, account: account, subtitle: "自建")
            })
        }
        var encrypt = account.extra["encryptUin"]
            ?? account.cookies["encryptUin"] ?? ""
        if encrypt.isEmpty {
            // 网页扫码登录常常没存 encrypt_uin，
            // 没它收藏歌单拿不到，先去主页接口补
            let url = "https://c.y.qq.com/rsc/fcgi-bin/"
                + "fcg_get_profile_homepage.fcg?cid=205360838"
                + "&userid=0&g_tk=\(gTk(account.cookies))"
                + "&loginUin=\(account.userId)&format=json"
            if let (json, _) = await ProviderHTTP.json(
                url, headers: [
                    "User-Agent": webUA,
                    "Cookie": CookieBox.header(account.cookies),
                    "Referer": "https://y.qq.com/",
                ]) {
                let creator = PJSON.dict(
                    PJSON.dict(json["data"])["creator"])
                encrypt = PJSON.str(creator["encrypt_uin"])
            }
        }
        if !encrypt.isEmpty,
           let (datas, _) = await musicu(
            [("music.musicasset.PlaylistFavRead",
              "CgiGetPlaylistFavInfo",
              ["uin": encrypt, "offset": 0, "size": 100])],
            kind: "app", cookies: account.cookies),
           let data = datas.first {
            add(PJSON.list(data["v_list"]).compactMap {
                playlistInfo($0, account: account, subtitle: "收藏")
            })
        }
        if out.isEmpty {
            // 老主页兜底
            let url = "https://c.y.qq.com/rsc/fcgi-bin/"
                + "fcg_get_profile_homepage.fcg?cid=205360838"
                + "&userid=\(account.userId)&g_tk=\(gTk(account.cookies))"
                + "&loginUin=\(account.userId)&format=json"
            if let (json, _) = await ProviderHTTP.json(
                url, headers: [
                    "User-Agent": webUA,
                    "Cookie": CookieBox.header(account.cookies),
                    "Referer": "https://y.qq.com/",
                ]) {
                let data = PJSON.dict(json["data"])
                add(PJSON.list(data["mymusic"]).compactMap {
                    playlistInfo($0, account: account,
                                 subtitle: "自建")
                })
                add(PJSON.list(PJSON.dict(data["mydiss"])["list"])
                    .compactMap {
                        playlistInfo($0, account: account,
                                     subtitle: "自建")
                    })
            }
        }
        // 歌单列表接口不给封面时，拿每单第一首的封面顶上，
        // 不摆灰色空框。只拿 1 首，不拉整单。
        for i in out.indices where out[i].cover.isEmpty {
            let dissid = out[i].remoteId ?? String(out[i].id)
            if let (datas, _) = await musicu(
                [("music.srfDissInfo.aiDissInfo",
                  "uniform_get_Dissinfo",
                  ["disstid": Int(dissid) ?? 0, "userinfo": 1,
                   "tag": 1, "song_begin": 0, "song_num": 1])],
                kind: "app", cookies: account.cookies),
               let data = datas.first {
                var cover = [data["logo"], data["picurl"],
                             data["cover"], data["imgurl"]]
                    .map { PJSON.str($0) }
                    .first { $0.hasPrefix("http")
                        || $0.hasPrefix("//") } ?? ""
                if cover.isEmpty,
                   let first = PJSON.list(data["songlist"]).first,
                   let s = song(first) {
                    cover = s.cover
                }
                if cover.hasPrefix("//") {
                    cover = "https:" + cover
                }
                if !cover.isEmpty { out[i].cover = cover }
            }
        }
        return out
    }

    static func playlistSongs(account: MusicAccount,
                              playlist: PlaylistInfo) async -> [Song] {
        let dissid = playlist.remoteId ?? String(playlist.id)
        let url = "https://c.y.qq.com/qzone/fcg-bin/"
            + "fcg_ucc_getcdinfo_byids_cp.fcg?type=1&json=1&utf8=1"
            + "&onlysong=0&new_format=1&disstid=\(dissid)"
            + "&loginUin=\(account.userId)&g_tk=\(gTk(account.cookies))"
        if let (json, _) = await ProviderHTTP.json(
            url, headers: [
                "User-Agent": webUA,
                "Cookie": CookieBox.header(account.cookies),
                "Referer": "https://y.qq.com/",
            ], timeout: 20) {
            let cd = PJSON.list(json["cdlist"]).first ?? [:]
            let songs = PJSON.list(cd["songlist"])
                .compactMap { song($0) }
                .filter { !$0.title.isEmpty }
            if !songs.isEmpty { return songs }
        }
        if let (datas, _) = await musicu(
            [("music.srfDissInfo.aiDissInfo",
              "uniform_get_Dissinfo",
              ["disstid": Int(dissid) ?? 0, "userinfo": 1,
               "tag": 1, "song_begin": 0, "song_num": 500])],
            kind: "app", cookies: account.cookies),
           let data = datas.first {
            return PJSON.list(data["songlist"])
                .compactMap { song($0) }
                .filter { !$0.title.isEmpty }
        }
        return []
    }

    static func search(_ q: String, offset: Int,
                       account: MusicAccount?) async -> [Song] {
        let page = offset / 30 + 1
        guard let (datas, _) = await musicu(
            [("music.search.SearchCgiService",
              "DoSearchForQQMusicDesktop",
              ["query": q, "search_type": 0, "num_per_page": 30,
               "page_num": page, "grp": 1,
               "remoteplace": "txt.newclient.top"])],
            kind: "desktop", cookies: account?.cookies ?? [:]),
              let data = datas.first
        else { return [] }
        let body = PJSON.dict(data["body"])
        let list = PJSON.list(PJSON.dict(body["song"])["list"])
        return list.compactMap { song($0) }
            .filter { !$0.title.isEmpty }
    }

    static func playURL(song: Song,
                        account: MusicAccount?) async -> URL? {
        let cookies = account?.cookies ?? [:]
        var mediaMid = song.mediaMid ?? ""
        if mediaMid.isEmpty {
            // 旧歌单只有 MID：搜同名认准 MID 补 mediaMid
            let hits = await search(
                song.artist + " " + song.title, offset: 0,
                account: account)
            mediaMid = hits.first {
                $0.remoteId == song.remoteId
            }?.mediaMid ?? ""
        }
        guard !mediaMid.isEmpty else { return nil }
        for filename in ["M500\(mediaMid).mp3",
                         "C400\(mediaMid).m4a"] {
            guard let (datas, next) = await musicu(
                [("CDN.SrfCdnDispatchServer", "GetCdnDispatch",
                  ["guid": guid, "calltype": 0, "userip": ""]),
                 ("vkey.GetVkeyServer", "CgiGetVkey",
                  ["guid": guid, "songmid": [song.remoteId],
                   "songtype": [0], "uin": uin(cookies),
                   "loginflag": 1, "platform": "20",
                   "filename": [filename]])],
                kind: "vkey", cookies: cookies),
                  datas.count >= 2
            else { continue }
            if let account {
                AccountStore.updateCookies(id: account.id,
                                           cookies: next)
            }
            let info = PJSON.list(datas[1]["midurlinfo"]).first ?? [:]
            let purl = PJSON.str(info["purl"])
            let sip = (datas[1]["sip"] as? [Any] ?? [])
                .map { PJSON.str($0) }.first {
                    $0.hasPrefix("http")
                } ?? (datas[0]["sip"] as? [Any] ?? [])
                .map { PJSON.str($0) }.first {
                    $0.hasPrefix("http")
                } ?? ""
            guard !purl.isEmpty, !purl.contains("trial"),
                  !sip.isEmpty else { continue }
            let full = purl.hasPrefix("http") ? purl : sip + purl
            if API.usableAudioURL(full) { return API.webURL(full) }
        }
        return nil
    }

    static func lyrics(song: Song) async -> [LyricLine] {
        let url = "https://c.y.qq.com/lyric/fcgi-bin/"
            + "fcg_query_lyric_new.fcg?songmid=\(song.remoteId)"
            + "&format=json&nobase64=1&g_tk=5381"
        guard let (json, _) = await ProviderHTTP.json(
            url, headers: ["User-Agent": webUA,
                           "Referer": "https://y.qq.com/"])
        else { return [] }
        func clean(_ t: String) -> String {
            t.replacingOccurrences(of: "&apos;", with: "'")
                .replacingOccurrences(of: "&quot;", with: "\"")
                .replacingOccurrences(of: "&amp;", with: "&")
                .replacingOccurrences(of: "&#10;", with: "\n")
        }
        let base = API.parseLRC(clean(PJSON.str(json["lyric"])))
        let trans = API.parseLRC(clean(PJSON.str(json["trans"])))
        if trans.isEmpty { return base }
        return base.map { line in
            var l = line
            if let t = trans.min(by: {
                abs($0.time - line.time) < abs($1.time - line.time)
            }), abs(t.time - line.time) < 1.2 {
                l.translation = t.text
            }
            return l
        }
    }

    static func setLiked(account: MusicAccount, song: Song,
                         liked: Bool) async -> Bool {
        var numeric = song.numericId ?? ""
        if numeric.isEmpty {
            let hits = await search(
                song.artist + " " + song.title, offset: 0,
                account: account)
            numeric = hits.first {
                $0.remoteId == song.remoteId
            }?.numericId ?? ""
        }
        guard let songId = Int(numeric) else { return false }
        guard let (datas, next) = await musicu(
            [("music.musicasset.PlaylistDetailWrite",
              liked ? "AddSonglist" : "DelSonglist",
              ["dirId": 201, "tid": 0, "bFmtUtf8": true,
               "v_songInfo": [["songId": songId,
                               "songType": 0]]])],
            kind: "app", cookies: account.cookies)
        else { return false }
        AccountStore.updateCookies(id: account.id, cookies: next)
        return datas.first.map { !$0.isEmpty } ?? false
    }
}


// MARK: - 酷狗 / 汽水 / 波点直连 + 五平台统一入口（自己写）


enum PCrypto {
    static func md5(_ text: String) -> String {
        Insecure.MD5.hash(data: Data(text.utf8))
            .map { String(format: "%02x", $0) }.joined()
    }
    static func md5Data(_ data: Data) -> String {
        Insecure.MD5.hash(data: data)
            .map { String(format: "%02x", $0) }.joined()
    }
    static func randomLower(_ n: Int) -> String {
        let chars = Array("abcdefghijklmnopqrstuvwxyz0123456789")
        return String((0..<n).map { _ in chars[Int.random(in: 0..<chars.count)] })
    }
    static func randomUpper(_ n: Int) -> String {
        let chars = Array("1234567890ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        return String((0..<n).map { _ in chars[Int.random(in: 0..<chars.count)] })
    }
    /// AES-CBC，key/iv 是十六进制字符串（酷狗短信登录用）
    static func aesCBC256Hex(_ text: String, keyHex: String,
                             ivHex: String) -> String? {
        guard let key = Data(hex: keyHex), let iv = Data(hex: ivHex),
              let out = aesCBC(Data(text.utf8), key: key, iv: iv,
                               encrypt: true) else { return nil }
        return out.map { String(format: "%02x", $0) }.joined()
    }
    static func aesCBC256DecryptHex(_ hex: String, keyHex: String,
                                    ivHex: String) -> String? {
        guard let data = Data(hex: hex), let key = Data(hex: keyHex),
              let iv = Data(hex: ivHex),
              let out = aesCBC(data, key: key, iv: iv, encrypt: false)
        else { return nil }
        return String(data: out, encoding: .utf8)
    }
    /// 酷狗设备注册/删歌单：AES-CBC，key=md5(password)，iv 前 16
    static func aesCBCPassword(_ data: Data, password: String,
                               encrypt: Bool) -> Data? {
        let digest = md5(password)
        guard let key = Data(hex: digest) else { return nil }
        let iv = Data(digest.prefix(16).utf8)
        return aesCBC(data, key: key, iv: iv, encrypt: encrypt)
    }
    static func aesCBC(_ data: Data, key: Data, iv: Data,
                       encrypt: Bool) -> Data? {
        var out = Data(count: data.count + kCCBlockSizeAES128)
        var moved = 0
        let status = out.withUnsafeMutableBytes { o in
            data.withUnsafeBytes { i in
                key.withUnsafeBytes { k in
                    iv.withUnsafeBytes { v in
                        CCCrypt(CCOperation(encrypt ? kCCEncrypt : kCCDecrypt),
                                CCAlgorithm(kCCAlgorithmAES),
                                CCOptions(kCCOptionPKCS7Padding),
                                k.baseAddress, key.count, v.baseAddress,
                                i.baseAddress, data.count,
                                o.baseAddress, o.count, &moved)
                    }
                }
            }
        }
        guard status == kCCSuccess else { return nil }
        return out.prefix(moved)
    }
    static func rsaRaw(_ data: Data, publicKeyBase64: String) -> Data? {
        guard data.count <= 128,
              let keyData = Data(base64Encoded: publicKeyBase64),
              let key = SecKeyCreateWithData(
                keyData as CFData,
                [kSecAttrKeyType: kSecAttrKeyTypeRSA,
                 kSecAttrKeyClass: kSecAttrKeyClassPublic] as CFDictionary,
                nil) else { return nil }
        var padded = data
        padded.append(Data(count: 128 - data.count))
        return SecKeyCreateEncryptedData(
            key, .rsaEncryptionRaw, padded as CFData, nil) as Data?
    }
    static func rsaPKCS1(_ data: Data, publicKeyBase64: String) -> Data? {
        guard let keyData = Data(base64Encoded: publicKeyBase64),
              let key = SecKeyCreateWithData(
                keyData as CFData,
                [kSecAttrKeyType: kSecAttrKeyTypeRSA,
                 kSecAttrKeyClass: kSecAttrKeyClassPublic] as CFDictionary,
                nil) else { return nil }
        return SecKeyCreateEncryptedData(
            key, .rsaEncryptionPKCS1, data as CFData, nil) as Data?
    }
}

extension Data {
    init?(hex: String) {
        let clean = hex.trimmingCharacters(in: .whitespaces)
        guard clean.count % 2 == 0 else { return nil }
        var bytes: [UInt8] = []
        var i = clean.startIndex
        while i < clean.endIndex {
            let j = clean.index(i, offsetBy: 2)
            guard let b = UInt8(clean[i..<j], radix: 16) else { return nil }
            bytes.append(b)
            i = j
        }
        self.init(bytes)
    }
    var hexString: String {
        map { String(format: "%02x", $0) }.joined()
    }
}

enum PUtil {
    /// 平台歌单编号是字符串，PlaylistInfo.id 要数字：稳定哈希，
    /// 真编号放 remoteId，id 只用来认行/缓存。
    static func stableId(_ text: String) -> Int64 {
        var hash: UInt64 = 1469598103934665603
        for b in text.utf8 {
            hash ^= UInt64(b)
            hash &*= 1099511628211
        }
        return Int64(hash & 0x3fff_ffff_ffff_ffff) + 1
    }
    static func clean(_ text: String) -> String {
        text.replacingOccurrences(of: "<em>", with: "")
            .replacingOccurrences(of: "</em>", with: "")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&apos;", with: "'")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
    static func deepString(_ obj: Any?, names: [String]) -> String {
        if let d = obj as? [String: Any] {
            for n in names {
                let v = PJSON.str(d[n])
                if !v.isEmpty { return v }
            }
            for v in d.values {
                let hit = deepString(v, names: names)
                if !hit.isEmpty { return hit }
            }
        } else if let a = obj as? [Any] {
            for v in a {
                let hit = deepString(v, names: names)
                if !hit.isEmpty { return hit }
            }
        }
        return ""
    }
    static func deepInt(_ obj: Any?, names: [String]) -> Int {
        if let d = obj as? [String: Any] {
            for n in names where d[n] != nil { return PJSON.int(d[n]) }
            for v in d.values {
                let hit = deepInt(v, names: names)
                if hit != 0 { return hit }
            }
        } else if let a = obj as? [Any] {
            for v in a {
                let hit = deepInt(v, names: names)
                if hit != 0 { return hit }
            }
        }
        return 0
    }
    static func deepArrays(_ obj: Any?, names: [String]) -> [[String: Any]] {
        if let d = obj as? [String: Any] {
            for n in names {
                if let a = d[n] as? [[String: Any]], !a.isEmpty { return a }
            }
            var best: [[String: Any]] = []
            for v in d.values {
                let hit = deepArrays(v, names: names)
                if hit.count > best.count { best = hit }
            }
            return best
        }
        if let a = obj as? [[String: Any]] { return a }
        return []
    }
    static func queryURL(_ base: String, _ path: String,
                         _ params: [String: String]) -> String {
        var comps = URLComponents(string: base + path)
        comps?.queryItems = params.sorted { $0.key < $1.key }
            .map { URLQueryItem(name: $0.key, value: $0.value) }
        var text = comps?.url?.absoluteString ?? (base + path)
        if path == "/v5/url" {
            text = text.replacingOccurrences(of: "+", with: "%2B")
        }
        return text
    }
}

// MARK: 酷狗

enum KugouDirect {
    private static let gateway = "https://gateway.kugou.com"
    private static let appid = "3116"
    private static let clientver = "11440"
    private static let upstreamAppID = "1005"
    private static let upstreamVer = "20489"
    private static let upstreamSalt = "OIlwieks28dk2k092lksi2UIkp"
    private static let androidKey = "LnT6xpN3khm36zse0QzvmgTZ3waWdRSA"
    private static let webKey = "NVPh5oo715z5DIWAeQlhMDsWXXQV4hwt"
    private static let androidUA =
        "Android15-1070-11440-46-0-DiscoveryDRADProtocol-wifi"
    private static let browserUA =
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
        + "(KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36"
    private static let rsaKey =
        "MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQDECi0Np2UR87scwrvTr72L6oO01rBbbBPriSDFPxr3Z5syug0O24QyQO8bg27+0+4kBzTBTBOZ/WWU0WryL1JSXRTXLgFVxtzIY41Pe7lPOgsfTCn5kZcvKhYKJesKnnJDNr5/abvTGf+rHG3YRwsCHcQ08/q6ifSioBszvb3QiwIDAQAB"

    /// 本机设备身份（不是账号凭证）：guid/mid/mac/dev 存本机，
    /// 登录时带进账号，换账号不串。
    static func device() -> [String: String] {
        let d = UserDefaults.standard
        if let saved = d.dictionary(forKey: "kugouDeviceV1") as? [String: String],
           saved["KUGOU_API_GUID"] != nil { return saved }
        let guid = UUID().uuidString
        let hex = PCrypto.md5(guid)
        let mid = UInt64(hex.prefix(15), radix: 16).map { String($0) } ?? hex
        let dev = ["KUGOU_API_GUID": guid, "KUGOU_API_MID": mid,
                   "KUGOU_API_MAC": PCrypto.randomUpper(12),
                   "KUGOU_API_DEV": PCrypto.randomUpper(16), "dfid": "-"]
        d.set(dev, forKey: "kugouDeviceV1")
        return dev
    }
    private static func creds(_ account: MusicAccount?) -> [String: String] {
        var c = device()
        if let account {
            for (k, v) in account.cookies { c[k] = v }
            for (k, v) in account.extra where c[k] == nil || c[k] == "-" {
                c[k] = v
            }
        }
        return c
    }
    private static func mid(_ c: [String: String]) -> String {
        c["KUGOU_API_MID"] ?? c["mid"] ?? "-"
    }
    private static func dfid(_ c: [String: String]) -> String {
        let v = c["dfid"] ?? c["DFID"] ?? "-"
        return v.isEmpty ? "-" : v
    }
    private static func sign(_ params: [String: String], data: String,
                             salt: String) -> String {
        let body = params.keys.sorted()
            .map { "\($0)=\(params[$0] ?? "")" }.joined()
        return PCrypto.md5("\(salt)\(body)\(data)\(salt)")
    }
    private static func cookieHeader(_ c: [String: String]) -> String {
        var items: [(String, String)] = []
        if let uid = c["userid"], !uid.isEmpty { items.append(("userid", uid)) }
        if let token = c["token"], !token.isEmpty { items.append(("token", token)) }
        items.append(("KUGOU_API_MID", mid(c)))
        items.append(("dfid", dfid(c)))
        return items.map { "\($0.0)=\($0.1)" }.joined(separator: "; ")
    }

    /// 通用请求：concept=true 用 3116 身份（登录/歌单/会员），
    /// false 用 1005 身份（搜索/公开歌单）。web=true 网页签名（扫码）。
    private static func request(
        _ path: String, base: String = gateway, method: String = "GET",
        params extra: [String: String] = [:], body: [String: Any]? = nil,
        bodyRaw: Data? = nil, account: MusicAccount? = nil,
        concept: Bool = true, web: Bool = false,
        headers extraHeaders: [String: String] = [:],
        anonymous: Bool = false
    ) async -> ([String: Any], Data)? {
        let c = creds(account)
        var params: [String: String] = [
            "dfid": dfid(c), "mid": mid(c), "uuid": "-",
            "appid": concept ? appid : upstreamAppID,
            "clientver": concept ? clientver : upstreamVer,
            "clienttime": String(Int(Date().timeIntervalSince1970)),
        ]
        if !anonymous, let uid = c["userid"], !uid.isEmpty,
           let token = c["token"], !token.isEmpty {
            params["userid"] = uid
            params["token"] = token
        }
        for (k, v) in extra { params[k] = v }
        let bodyData = bodyRaw ?? body.map {
            (try? JSONSerialization.data(withJSONObject: $0)) ?? Data()
        }
        let bodyText = bodyData.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        params["signature"] = sign(
            params, data: bodyText,
            salt: web ? webKey : (concept ? androidKey : upstreamSalt))
        var headers: [String: String] = [
            "User-Agent": androidUA, "kg-rc": "1", "kg-thash": "5d816a0",
            "kg-rec": "1", "kg-rf": "B9EDA08A64250DEFFBCADDEE00F8F25F",
            "dfid": dfid(c), "mid": mid(c),
            "clienttime": params["clienttime"] ?? "",
        ]
        if !anonymous, c["token"] != nil {
            headers["Cookie"] = cookieHeader(c)
        }
        if bodyData != nil { headers["Content-Type"] = "application/json" }
        for (k, v) in extraHeaders { headers[k] = v }
        let url = PUtil.queryURL(base, path, params)
        guard let (data, resp) = await ProviderHTTP.request(
            url, method: method, headers: headers, body: bodyData),
              let http = resp, (200..<300).contains(http.statusCode)
        else { return nil }
        let json = (try? JSONSerialization.jsonObject(with: data))
            as? [String: Any] ?? [:]
        return (json, data)
    }

    // 登录：扫码
    static func qrStart() async -> (key: String, url: String)? {
        let text = "https://h5.kugou.com/apps/loginQRCode/html/index.html?appid=\(appid)&"
        guard let (json, _) = await request(
            "/v2/qrcode", base: "https://login-user.kugou.com",
            params: ["appid": "1001", "type": "1", "plat": "4",
                     "qrcode_txt": text, "srcappid": "2919"],
            web: true,
            headers: ["User-Agent": browserUA,
                      "x-router": "login-user.kugou.com"],
            anonymous: true) else { return nil }
        let key = PUtil.deepString(json, names: ["qrcode", "key"])
        guard !key.isEmpty else { return nil }
        return (key, "https://h5.kugou.com/apps/loginQRCode/html/index.html?qrcode=\(API.enc(key))")
    }
    /// code: 0 等待 / 1 已扫 / 2 过期 / 3 成功
    static func qrPoll(key: String) async -> (Int, MusicAccount?) {
        guard let (json, _) = await request(
            "/v2/get_userinfo_qrcode",
            base: "https://login-user.kugou.com",
            params: ["plat": "4", "appid": appid, "srcappid": "2919",
                     "qrcode": key],
            web: true,
            headers: ["User-Agent": browserUA,
                      "x-router": "login-user.kugou.com"],
            anonymous: true) else { return (0, nil) }
        let status = PUtil.deepInt(json, names: ["status"])
        let token = PUtil.deepString(
            json, names: ["token", "user_token", "access_token"])
        let uid = PUtil.deepString(
            json, names: ["userid", "user_id", "uid", "kugooid", "kugouid"])
            .filter { $0.isNumber }
        guard !token.isEmpty, !uid.isEmpty else {
            if status == 2 { return (1, nil) }
            if status == 3 { return (2, nil) }
            return (0, nil)
        }
        let nick = PUtil.deepString(
            json, names: ["nickname", "nick", "username", "uname"])
        let avatar = PUtil.deepString(
            json, names: ["avatar", "pic", "img", "headpic", "user_pic"])
        var cookies = device()
        cookies["userid"] = uid
        cookies["token"] = token
        let account = MusicAccount(
            id: "kugou:\(uid)", platform: "kugou", userId: uid,
            nickname: nick.isEmpty ? "酷狗音乐用户" : nick,
            avatar: avatar, cookies: cookies)
        return (3, account)
    }

    // 登录：短信
    private static func phoneRequest(
        base: String, path: String, data: [String: Any],
        headers: [String: String] = [:]
    ) async -> [String: Any]? {
        guard let (json, _) = await request(
            path, base: base, method: "POST", body: data,
            headers: headers, anonymous: true) else { return nil }
        if PJSON.int(json["status"]) == 1 {
            return json["data"] as? [String: Any] ?? [:]
        }
        return nil
    }
    static func smsSend(phone: String) async -> Bool {
        await phoneRequest(
            base: "https://login-user.kugou.com",
            path: "/v7/send_mobile_code",
            data: ["businessid": 5, "mobile": phone, "plat": 3]) != nil
    }
    static func smsLogin(phone: String, code: String) async -> MusicAccount? {
        var dev = device()
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        let tempKey = PCrypto.randomLower(16)
        let digest = PCrypto.md5(tempKey)
        let guidHex = PCrypto.md5(dev["KUGOU_API_GUID"] ?? "")
        guard let t1 = PCrypto.aesCBC256Hex(
                "|\(now)", keyHex: "5e4ef500e9597fe004bd09a46d8add98",
                ivHex: "04bd09a46d8add98"),
              let t2 = PCrypto.aesCBC256Hex(
                "\(guidHex)|0f607264fc6318a92b9e13c65db7cd3c|\(dev["KUGOU_API_MAC"] ?? "")|\(dev["KUGOU_API_DEV"] ?? "")|\(now)",
                keyHex: "fd14b35e3f81af3817a20ae7adae7020",
                ivHex: "17a20ae7adae7020"),
              let pkPayload = try? JSONSerialization.data(
                withJSONObject: ["clienttime_ms": now, "key": tempKey]),
              let pk = PCrypto.rsaRaw(pkPayload, publicKeyBase64: rsaKey),
              let paramsPayload = try? JSONSerialization.data(
                withJSONObject: ["mobile": phone, "code": code]),
              let paramsText = String(data: paramsPayload, encoding: .utf8),
              let sealed = PCrypto.aesCBC256Hex(
                paramsText, keyHex: digest,
                ivHex: String(digest.suffix(16)))
        else { return nil }
        let masked = phone.count >= 11
            ? String(phone.prefix(2)) + "*****"
                + String(phone.dropFirst(10).prefix(1)) : phone
        let body: [String: Any] = [
            "plat": 1, "support_multi": 1, "t1": t1, "t2": t2,
            "clienttime_ms": now, "mobile": masked,
            "key": PCrypto.md5("\(appid)\(androidKey)\(clientver)\(now)"),
            "pk": pk.hexString, "params": sealed,
            "dfid": dev["dfid"] == "-" ? PCrypto.randomLower(24) : (dev["dfid"] ?? "-"),
            "dev": dev["KUGOU_API_DEV"] ?? "", "gitversion": "5f0b7c4",
        ]
        guard let data = await phoneRequest(
            base: "https://loginserviceretry.kugou.com",
            path: "/v7/login_by_verifycode", data: body,
            headers: ["support-calm": "1",
                      "User-Agent": "Android16-1070-11440-130-0-LOGIN-wifi"])
        else { return nil }
        var token = PJSON.str(data["token"])
        if let secu = data["secu_params"] as? String, !secu.isEmpty,
           let opened = PCrypto.aesCBC256DecryptHex(
               secu, keyHex: digest, ivHex: String(digest.suffix(16))) {
            if let parsed = (try? JSONSerialization.jsonObject(
                    with: Data(opened.utf8))) as? [String: Any] {
                let t = PJSON.str(parsed["token"])
                if !t.isEmpty { token = t }
            } else if !opened.isEmpty { token = opened }
        }
        let uid = PJSON.str(data["userid"]).filter { $0.isNumber }
        guard !uid.isEmpty, uid != "0", !token.isEmpty else { return nil }
        dev["userid"] = uid
        dev["token"] = token
        let nick = PJSON.str(data["nickname"])
        return MusicAccount(
            id: "kugou:\(uid)", platform: "kugou", userId: uid,
            nickname: nick.isEmpty ? "酷狗音乐用户" : nick,
            avatar: PJSON.str(data["pic"]), cookies: dev)
    }

    static func account(cookies: [String: String]) async -> MusicAccount? {
        let uid = (cookies["userid"] ?? cookies["user_id"] ?? "")
            .filter { $0.isNumber }
        guard !uid.isEmpty, let token = cookies["token"], !token.isEmpty
        else { return nil }
        var merged = device()
        for (k, v) in cookies { merged[k] = v }
        merged["userid"] = uid
        let probe = MusicAccount(
            id: "kugou:\(uid)", platform: "kugou", userId: uid,
            nickname: cookies["nickname"] ?? "酷狗音乐用户",
            avatar: cookies["avatar"] ?? "", cookies: merged)
        // 真验：拿歌单，拿不到就不算登录成功
        let lists = await playlists(account: probe)
        guard !lists.isEmpty else { return nil }
        return probe
    }

    static func playlists(account: MusicAccount) async -> [PlaylistInfo] {
        let body: [String: Any] = [
            "total_ver": 979, "type": 2, "page": 1, "pagesize": 200,
            "userid": Int(account.userId) ?? 0,
            "token": account.cookies["token"] ?? "",
        ]
        guard let (json, _) = await request(
            "/v7/get_all_list", method: "POST",
            params: ["total_ver": "979", "type": "2", "page": "1",
                     "pagesize": "200", "userid": account.userId,
                     "token": account.cookies["token"] ?? ""],
            body: body, account: account,
            headers: ["x-router": "cloudlist.service.kugou.com"])
        else { return [] }
        let rows = PUtil.deepArrays(
            json, names: ["lists", "list", "info", "listinfo",
                          "collection_list", "playlist"])
        var seen = Set<String>()
        var out: [PlaylistInfo] = []
        for row in rows {
            guard let pl = playlistInfo(row, account: account),
                  seen.insert(pl.remoteId ?? "").inserted else { continue }
            out.append(pl)
        }
        // 我喜欢排最前
        out.sort { a, b in
            if a.liked != b.liked { return a.liked }
            return false
        }
        return out
    }
    private static func playlistInfo(_ raw: [String: Any],
                                     account: MusicAccount) -> PlaylistInfo? {
        let listId = PJSON.str(raw["listid"] ?? raw["id"] ?? raw["specialid"])
        guard !listId.isEmpty, listId != "0" else { return nil }
        let name = PJSON.str(raw["name"] ?? raw["listname"]
                             ?? raw["list_name"] ?? raw["specialname"]
                             ?? raw["title"])
        let type = PJSON.int(raw["type"])
        let isLiked = name.contains("我喜欢") || PJSON.int(raw["is_def"]) == 1
            || PJSON.int(raw["list_type"]) == 1
        let globalId = PJSON.str(raw["global_collection_id"]
                                 ?? raw["collection_id"] ?? raw["gid"])
        let createGid = PJSON.str(raw["list_create_gid"] ?? raw["create_gid"])
        // remoteId 编码：listid|globalId|createGid|type
        let remote = [listId, globalId, createGid, String(type)]
            .joined(separator: "|")
        return PlaylistInfo(
            id: PUtil.stableId("kugou:\(account.userId):\(listId)"),
            name: name.isEmpty ? "酷狗歌单" : name,
            cover: normalizeCover(PJSON.str(
                raw["pic"] ?? raw["img"] ?? raw["cover"]
                ?? raw["sizable_cover"] ?? raw["list_pic"])),
            count: PJSON.int(raw["count"] ?? raw["song_count"]
                             ?? raw["total"] ?? raw["file_count"]
                             ?? raw["songcount"]),
            liked: isLiked, source: "kugou", remoteId: remote,
            accountId: account.id,
            subtitle: type == 1 ? "收藏的歌单" : "我创建的歌单")
    }
    private static func normalizeCover(_ text: String) -> String {
        var s = text.replacingOccurrences(of: "{size}", with: "400")
        if s.hasPrefix("//") { s = "https:" + s }
        if s.hasPrefix("http://") { s = "https://" + String(s.dropFirst(7)) }
        return s
    }

    static func playlistSongs(account: MusicAccount,
                              playlist: PlaylistInfo) async -> [Song] {
        let parts = (playlist.remoteId ?? "").split(
            separator: "|", omittingEmptySubsequences: false)
            .map(String.init)
        let listId = parts.first ?? String(playlist.id)
        let globalId = parts.count > 1 ? parts[1] : ""
        let createGid = parts.count > 2 ? parts[2] : ""
        let type = parts.count > 3 ? Int(parts[3]) ?? 0 : 0
        if type == 1 {
            // 收藏的歌单：原歌单公开列表
            let gid = createGid.hasPrefix("collection_") ? createGid
                : (globalId.hasPrefix("collection_") ? globalId : "")
            if !gid.isEmpty {
                let songs = await publicPlaylistSongs(
                    globalId: gid, account: account)
                if !songs.isEmpty { return songs }
            }
        }
        return await cloudPlaylistSongs(
            listId: listId, account: account)
    }
    private static func publicPlaylistSongs(
        globalId: String, account: MusicAccount?) async -> [Song] {
        var rows: [[String: Any]] = []
        while rows.count < 2000 {
            guard let (json, _) = await request(
                "/pubsongs/v2/get_other_list_file_nofilt",
                params: ["global_collection_id": globalId,
                         "begin_idx": String(rows.count),
                         "pagesize": "200", "area_code": "1", "plat": "1",
                         "type": "1", "mode": "1", "personal_switch": "1",
                         "extend_fields": "abtags,hot_cmt,popularization"],
                account: account, concept: false) else { break }
            let data = json["data"] as? [String: Any] ?? [:]
            let page = data["songs"] as? [[String: Any]] ?? []
            if page.isEmpty { break }
            rows += page
            let total = PJSON.int(data["count"])
            if total > 0 ? rows.count >= total : page.count < 200 { break }
        }
        return rows.compactMap { song($0) }
    }
    private static func cloudPlaylistSongs(
        listId: String, account: MusicAccount) async -> [Song] {
        var rows: [[String: Any]] = []
        var page = 1
        while rows.count < 3000 {
            let body: [String: Any] = [
                "listid": listId, "page": page, "pagesize": 200,
                "area_code": 1, "show_relate_goods": 0, "allplatform": 1,
                "show_cover": 1, "type": 0,
                "userid": Int(account.userId) ?? 0,
                "token": account.cookies["token"] ?? "",
            ]
            guard let (json, _) = await cloudlistRequest(
                "/v4/get_list_all_file",
                params: ["listid": listId, "page": String(page),
                         "pagesize": "200"],
                body: body, account: account) else { break }
            let batch = PUtil.deepArrays(
                json, names: ["songs", "songlist", "list", "info", "files"])
            if batch.isEmpty { break }
            rows += batch
            if batch.count < 200 { break }
            page += 1
        }
        let sorted = rows.sorted {
            PJSON.int($0["fsort"] ?? $0["sort"] ?? $0["position"])
                < PJSON.int($1["fsort"] ?? $1["sort"] ?? $1["position"])
        }
        return sorted.compactMap { song($0) }
    }
    private static func cloudlistRequest(
        _ path: String, params: [String: String], body: [String: Any],
        account: MusicAccount
    ) async -> ([String: Any], Data)? {
        // 歌单写/读要设备 dfid，没有先注册
        var acct = account
        if dfid(creds(acct)) == "-" {
            if let registered = await registerDevice(account: acct) {
                acct.cookies["dfid"] = registered
                AccountStore.updateCookies(
                    id: acct.id, cookies: ["dfid": registered])
            }
        }
        return await request(
            path, method: "POST", params: params, body: body, account: acct,
            headers: ["x-router": "cloudlist.service.kugou.com"])
    }
    private static func registerDevice(account: MusicAccount) async -> String? {
        let c = creds(account)
        let guid = c["KUGOU_API_GUID"] ?? mid(c)
        let dataMap: [String: Any] = [
            "availableRamSize": 4983533568, "availableRomSize": 48114719,
            "availableSDSize": 48114717, "basebandVer": "",
            "batteryLevel": 100, "batteryStatus": 3, "brand": "Redmi",
            "buildSerial": "unknown", "device": "marble", "imei": guid,
            "imsi": "", "manufacturer": "Xiaomi", "uuid": guid,
            "accelerometer": false, "gyroscope": false,
        ]
        let password = PCrypto.randomLower(6)
        guard let jsonData = try? JSONSerialization.data(
                withJSONObject: dataMap),
              let encrypted = PCrypto.aesCBCPassword(
                jsonData, password: password, encrypt: true),
              let pData = try? JSONSerialization.data(withJSONObject: [
                "aes": password, "uid": Int(account.userId) ?? 0,
                "token": account.cookies["token"] ?? ""]),
              let rsa = PCrypto.rsaPKCS1(pData, publicKeyBase64: rsaKey)
        else { return nil }
        guard let (json, raw) = await request(
            "/risk/v2/r_register_dev",
            base: "https://userservice.kugou.com", method: "POST",
            params: ["part": "1", "platid": "1",
                     "p": rsa.hexString],
            bodyRaw: Data(encrypted.base64EncodedString().utf8),
            account: account,
            headers: ["x-router": "userservice.kugou.com"])
        else { return nil }
        var found = PUtil.deepString(json, names: ["dfid"])
        if found.isEmpty,
           let decrypted = PCrypto.aesCBCPassword(
               Data(base64Encoded: raw) ?? raw,
               password: password, encrypt: false),
           let obj = (try? JSONSerialization.jsonObject(with: decrypted))
               as? [String: Any] {
            found = PUtil.deepString(obj, names: ["dfid"])
        }
        return found.isEmpty ? nil : found
    }

    static func song(_ rawIn: [String: Any]) -> Song? {
        var raw = rawIn
        let audio = raw["audio_info"] as? [String: Any] ?? [:]
        let album = raw["album_info"] as? [String: Any] ?? [:]
        let albumInfo = raw["albuminfo"] as? [String: Any] ?? [:]
        func firstText(_ values: [Any?]) -> String {
            for v in values {
                let t = PUtil.clean(PJSON.str(v))
                if !t.isEmpty { return t }
            }
            return ""
        }
        let singers = raw["singerinfo"] as? [[String: Any]]
            ?? raw["authors"] as? [[String: Any]] ?? []
        let singerNames = singers.compactMap {
            let n = firstText([$0["name"], $0["author_name"],
                               $0["singername"]])
            return n.isEmpty ? nil : n
        }
        var title = firstText([raw["songname"], raw["song_name"],
                               raw["SongName"], raw["OriSongName"],
                               raw["name"], raw["title"]])
        var artist = firstText([raw["singername"], raw["SingerName"],
                                raw["singer_name"], raw["author_name"],
                                raw["artist"],
                                singerNames.joined(separator: " / ")])
        let filename = firstText([raw["filename"], raw["FileName"]])
        if !filename.isEmpty {
            let parts = filename.components(separatedBy: " - ")
            if parts.count >= 2 {
                if artist.isEmpty { artist = PUtil.clean(parts[0]) }
                if title.isEmpty || title == filename {
                    title = PUtil.clean(parts.dropFirst()
                        .joined(separator: " - "))
                }
            } else if title.isEmpty { title = filename }
        }
        let hash = firstText([raw["hash"], raw["Hash"], raw["FileHash"],
                              raw["file_hash"], raw["audio_hash"],
                              audio["hash_128"]]).lowercased()
        let albumAudioId = firstText([raw["album_audio_id"],
                                      raw["AlbumAudioID"], raw["MixSongID"],
                                      raw["mixsongid"], raw["audio_id"],
                                      raw["audioid"], raw["songid"]])
        let albumId = firstText([raw["album_id"], raw["AlbumID"],
                                 raw["albumid"], album["album_id"]])
        guard !title.isEmpty, !hash.isEmpty || !albumAudioId.isEmpty
        else { return nil }
        let trans = raw["trans_param"] as? [String: Any]
            ?? raw["transParam"] as? [String: Any] ?? [:]
        let cover = normalizeCover(firstText([
            raw["pic"], raw["img"], raw["image"], raw["cover"],
            raw["album_sizable_cover"], raw["Image"], raw["ImageUrl"],
            raw["AlbumImg"], album["sizable_cover"],
            trans["union_cover"]]))
        let durRaw = (raw["timelength"] as? NSNumber)?.doubleValue
            ?? (raw["duration"] as? NSNumber)?.doubleValue
            ?? (raw["Duration"] as? NSNumber)?.doubleValue
            ?? Double(PJSON.str(raw["timelength"] ?? raw["duration"])) ?? 0
        let seconds = durRaw > 1000 ? durRaw / 1000 : durRaw
        _ = albumInfo
        return Song(
            key: "kugou:\(hash.isEmpty ? albumAudioId : hash)",
            title: title, artist: artist,
            durationMs: Int(seconds * 1000), cover: cover,
            source: "kugou", remoteId: hash,
            mediaMid: albumAudioId.isEmpty ? nil : albumAudioId,
            numericId: albumId.isEmpty ? nil : albumId)
    }

    static func search(_ q: String, offset: Int,
                       account: MusicAccount?) async -> [Song] {
        let page = offset / 30 + 1
        if let (json, _) = await request(
            "/v2/search/song",
            params: ["privilegefilter": "0", "area_code": "1",
                     "dopicfull": "1", "iscorrection": "1", "keyword": q,
                     "nocollect": "0", "page": String(page),
                     "pagesize": "30", "platform": "AndroidFilter"],
            account: account, concept: false,
            headers: ["x-router": "complexsearch.kugou.com"]) {
            let rows = PUtil.deepArrays(
                json, names: ["lists", "info", "songs", "song", "list"])
            let songs = rows.compactMap { song($0) }
            if !songs.isEmpty { return Array(songs.prefix(30)) }
        }
        // 网页搜索兜底
        let url = "https://songsearch.kugou.com/song_search_v2?keyword=\(API.enc(q))&page=\(page)&pagesize=30"
        guard let (json, _) = await ProviderHTTP.json(
            url, headers: ["User-Agent": browserUA]) else { return [] }
        let rows = PUtil.deepArrays(
            json, names: ["info", "songs", "song", "list"])
        return Array(rows.compactMap { song($0) }.prefix(30))
    }

    static func playURL(song: Song, account: MusicAccount?) async -> URL? {
        var hash = song.remoteId.lowercased()
        var albumAudioId = song.mediaMid ?? ""
        var albumId = song.numericId ?? ""
        if hash.isEmpty {
            // 老歌单只有编号：严格同歌搜回来补 hash
            let hits = await search(
                "\(song.title) \(song.artist)", offset: 0, account: account)
            guard let hit = hits.first(where: { API.sourceMatch($0, as: song) })
            else { return nil }
            hash = hit.remoteId
            albumAudioId = hit.mediaMid ?? albumAudioId
            albumId = hit.numericId ?? albumId
        }
        let profiles = (account?.cookies["token"]?.isEmpty == false)
            ? [true, false] : [false]
        for concept in profiles {
            if let url = await playURLOnce(
                hash: hash, albumAudioId: albumAudioId, albumId: albumId,
                account: account, concept: concept) {
                return url
            }
        }
        return nil
    }
    private static func playURLOnce(
        hash: String, albumAudioId: String, albumId: String,
        account: MusicAccount?, concept: Bool
    ) async -> URL? {
        let c = creds(account)
        let uid = (c["userid"] ?? "").filter { $0.isNumber }
        let token = c["token"] ?? ""
        let playbackAppID = concept ? "3116" : "1005"
        let keySalt = concept ? "185672dd44712f60bb1736df5a377e82"
            : "57ae12eb6890223e355ccfcb74edf70d"
        var params: [String: String] = [
            "mid": mid(c), "dfid": dfid(c), "uuid": "-",
            "clienttime": String(Int(Date().timeIntervalSince1970)),
            "appid": playbackAppID,
            "album_id": albumId.isEmpty ? "0" : albumId,
            "area_code": "1", "hash": hash.lowercased(),
            "ssa_flag": "is_fromtrack", "version": "11430",
            "quality": "\(AudioQuality.current.bitrate)", "IsFreePart": "0", "behavior": "play",
            "pid": concept ? "411" : "2", "pidversion": "3001",
            "cmd": "26",
            "page_id": concept ? "967177915" : "151369488",
            "ppage_id": concept ? "356753938,823673182,967485191"
                : "463467626,350369493,788954147",
            "cdnBackup": "1", "module": "", "clientver": "11430",
            "album_audio_id": albumAudioId.isEmpty ? "0" : albumAudioId,
        ]
        if concept, !uid.isEmpty, uid != "0", !token.isEmpty {
            params["userid"] = uid
            params["token"] = token
        }
        params["key"] = PCrypto.md5(
            "\(hash.lowercased())\(keySalt)\(playbackAppID)\(mid(c))\(uid.isEmpty ? "0" : uid)")
        let salt = concept ? androidKey : upstreamSalt
        params["signature"] = sign(params, data: "", salt: salt)
        var headers: [String: String] = [
            "x-router": "trackercdn.kugou.com", "User-Agent": androidUA,
            "mid": mid(c), "dfid": dfid(c),
            "clienttime": params["clienttime"] ?? "",
            "kg-rc": "1", "kg-thash": "5d816a0",
        ]
        if concept, !uid.isEmpty, !token.isEmpty {
            headers["Cookie"] =
                "userid=\(uid); token=\(token); KUGOU_API_MID=\(mid(c)); dfid=\(dfid(c))"
        }
        let url = PUtil.queryURL(gateway, "/v5/url", params)
        guard let (json, _) = await ProviderHTTP.json(
            url, headers: headers) else { return nil }
        let data = json["data"] as? [String: Any] ?? [:]
        let status = PJSON.int(json["status"] ?? data["status"])
        let err = PJSON.int(json["error_code"] ?? data["error_code"])
        guard status == 1, err == 0 else { return nil }
        // 试听片段不要
        let preview = [json, data].contains { record in
            ["is_free_part", "IsFreePart", "isFreePart"]
                .contains { PJSON.int(record[$0]) != 0 }
        }
        guard !preview else { return nil }
        for record in [json, data] {
            for key in ["url", "play_url", "src", "play_backup_url",
                        "backup_url"] {
                let values = (record[key] as? [Any])
                    ?? [record[key]].compactMap { $0 }
                for v in values {
                    let s = PJSON.str(v)
                    if API.usableAudioURL(s), let u = API.webURL(s) {
                        return u
                    }
                }
            }
        }
        return nil
    }

    static func lyrics(song: Song) async -> [LyricLine] {
        let hash = song.remoteId.uppercased()
        let keyword = "\(song.title) \(song.artist)"
        for path in ["/v1/search", "/search"] {
            let url = "https://lyrics.kugou.com\(path)?ver=1&man=no&client=android&appid=\(upstreamAppID)&clientver=\(upstreamVer)&hash=\(hash)&album_audio_id=\(song.mediaMid ?? "0")&keyword=\(API.enc(keyword))&duration=\(song.durationMs)&lrctxt=1"
            guard let (json, _) = await ProviderHTTP.json(
                url, headers: ["User-Agent": androidUA]) else { continue }
            let candidates = (json["candidates"] as? [[String: Any]])
                ?? ((json["data"] as? [String: Any])?["candidates"]
                    as? [[String: Any]]) ?? []
            for cand in candidates.prefix(5) {
                let id = PJSON.str(cand["id"])
                let key = PJSON.str(cand["accesskey"])
                guard !id.isEmpty, !key.isEmpty else { continue }
                let dl = "https://lyrics.kugou.com/download?ver=1&client=android&id=\(id)&accesskey=\(API.enc(key))&fmt=lrc&charset=utf8"
                guard let (result, _) = await ProviderHTTP.json(
                    dl, headers: ["User-Agent": androidUA]),
                      let content = result["content"] as? String,
                      let data = Data(base64Encoded: content,
                                      options: .ignoreUnknownCharacters),
                      let text = String(data: data, encoding: .utf8)
                else { continue }
                let lines = API.parseLRC(text)
                if !lines.isEmpty { return lines }
            }
        }
        return []
    }

    /// 喜欢/取消：加到「我喜欢」歌单或从里面删。
    /// 删歌要歌单内 fileid，先拉我喜欢整单找。
    static func setLiked(account: MusicAccount, song: Song,
                         liked: Bool) async -> Bool {
        let lists = await playlists(account: account)
        guard let fav = lists.first(where: { $0.liked }) ?? lists.first
        else { return false }
        let listId = (fav.remoteId ?? "").split(separator: "|").first
            .map(String.init) ?? ""
        guard !listId.isEmpty else { return false }
        if liked {
            let resource: [String: Any] = [
                "number": 1,
                "name": song.artist.isEmpty ? song.title
                    : "\(song.artist) - \(song.title)",
                "hash": song.remoteId, "size": 0, "sort": 0,
                "timelen": song.durationMs, "bitrate": 0,
                "album_id": Int(song.numericId ?? "") ?? 0,
                "mixsongid": Int(song.mediaMid ?? "") ?? 0,
            ]
            let body: [String: Any] = [
                "userid": Int(account.userId) ?? 0,
                "token": account.cookies["token"] ?? "",
                "listid": Int(listId) ?? 0, "list_ver": 0, "type": 0,
                "slow_upload": 1, "scene": "false;null",
                "data": [resource],
            ]
            guard let (json, _) = await cloudlistRequest(
                "/v6/add_song",
                params: ["last_time": String(Int(Date().timeIntervalSince1970)),
                         "last_area": "gztx"],
                body: body, account: account) else { return false }
            return PJSON.int(json["status"]) == 1
        }
        // 取消：找 fileid 再删
        let rows = await cloudPlaylistRows(listId: listId, account: account)
        let target = rows.first {
            PJSON.str($0["hash"] ?? $0["Hash"] ?? $0["file_hash"])
                .lowercased() == song.remoteId.lowercased()
        }
        guard let fileId = target.flatMap({
            let v = PJSON.str($0["fileid"] ?? $0["file_id"] ?? $0["id"])
            return v.isEmpty ? nil : v
        }) else { return false }
        let body: [String: Any] = [
            "userid": Int(account.userId) ?? 0,
            "token": account.cookies["token"] ?? "",
            "listid": Int(listId) ?? 0, "list_ver": 0, "type": 0,
            "data": [["fileid": Int(fileId) ?? 0]],
        ]
        guard let (json, _) = await cloudlistRequest(
            "/v6/del_song",
            params: ["last_time": String(Int(Date().timeIntervalSince1970)),
                     "last_area": "gztx"],
            body: body, account: account) else { return false }
        return PJSON.int(json["status"]) == 1
    }
    private static func cloudPlaylistRows(
        listId: String, account: MusicAccount) async -> [[String: Any]] {
        var rows: [[String: Any]] = []
        var page = 1
        while rows.count < 3000 {
            let body: [String: Any] = [
                "listid": listId, "page": page, "pagesize": 200,
                "area_code": 1, "show_relate_goods": 0, "allplatform": 1,
                "show_cover": 1, "type": 0,
                "userid": Int(account.userId) ?? 0,
                "token": account.cookies["token"] ?? "",
            ]
            guard let (json, _) = await cloudlistRequest(
                "/v4/get_list_all_file",
                params: ["listid": listId, "page": String(page),
                         "pagesize": "200"],
                body: body, account: account) else { break }
            let batch = PUtil.deepArrays(
                json, names: ["songs", "songlist", "list", "info", "files"])
            if batch.isEmpty { break }
            rows += batch
            if batch.count < 200 { break }
            page += 1
        }
        return rows
    }

    static func searchHome(account: MusicAccount?)
        async -> (String, [Song], [Song]) {
        async let chart = search("热歌", offset: 0, account: account)
        async let rec = search("热门", offset: 0, account: account)
        let (c, r) = await (chart, rec)
        return ("酷狗 · 热歌", c, r)
    }
}

// MARK: 波点

enum BodianDirect {
    private static let apiOrigin = "https://bd-api.kuwo.cn"
    private static let lyricOrigin = "https://mlyric.kuwo.cn"

    static func deviceId() -> String {
        let d = UserDefaults.standard
        if let saved = d.string(forKey: "bodianDeviceV1"),
           saved.count == 32 { return saved }
        let made = (0..<16).map { _ in
            String(format: "%02x", UInt8.random(in: 0...255))
        }.joined()
        d.set(made, forKey: "bodianDeviceV1")
        return made
    }
    private static func formEncode(_ items: [(String, String)]) -> String {
        var allowed = CharacterSet(
            charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
        allowed.insert(charactersIn: "*-._")
        func encode(_ v: String) -> String {
            v.split(separator: " ", omittingEmptySubsequences: false)
                .map { $0.addingPercentEncoding(
                    withAllowedCharacters: allowed) ?? "" }
                .joined(separator: "+")
        }
        return items.map { "\(encode($0.0))=\(encode($0.1))" }
            .joined(separator: "&")
    }
    private static func sign(path: String, query: String,
                             body: String = "") -> String {
        var seed = "kuwotest" + String(query.filter {
            $0.isASCII && ($0.isLetter || $0.isNumber)
        }.sorted())
        if !body.isEmpty { seed += PCrypto.md5(body + "kuwotest") }
        return PCrypto.md5(seed + path)
    }
    private static func call(
        _ path: String, params: [(String, String)] = [],
        body: [String: Any]? = nil, method: String = "GET",
        signed: Bool = false, anonymous: Bool = false,
        lyric: Bool = false, account: MusicAccount? = nil
    ) async -> [String: Any]? {
        let uid = anonymous ? "-1" : (account?.userId ?? "-1")
        let token = anonymous ? "" : (account?.cookies["token"] ?? "")
        var query = params + [("uid", uid), ("token", token)]
        var bodyText = ""
        var bodyData: Data?
        if let body, method != "GET" {
            bodyData = try? JSONSerialization.data(
                withJSONObject: body, options: [.sortedKeys])
            bodyText = bodyData.flatMap {
                String(data: $0, encoding: .utf8)
            } ?? ""
        }
        if signed {
            query.append(("timestamp",
                          String(Int64(Date().timeIntervalSince1970 * 1000))))
            query.append(("sign", sign(
                path: path, query: formEncode(query), body: bodyText)))
        }
        let url = (lyric ? lyricOrigin : apiOrigin) + path + "?"
            + formEncode(query)
        var headers: [String: String] = [
            "User-Agent": "Dart/3.3 (dart:io)", "plat": "win",
            "channel": "W1", "ver": "1.1.7", "svrver": "13",
            "api-ver": "application/json", "brand": "Windows",
            "net": "wifi", "devid": deviceId(), "qimei36": deviceId(),
            "Content-Type": "application/json",
        ]
        if !anonymous, let account {
            headers["uid"] = account.userId
            headers["token"] = account.cookies["token"] ?? ""
        }
        guard let (json, resp) = await ProviderHTTP.json(
            url, method: method, headers: headers, body: bodyData),
              let http = resp, (200..<300).contains(http.statusCode),
              PJSON.int(json["code"]) == 200
        else { return nil }
        return json
    }
    private static func data(
        _ path: String, _ params: [(String, String)] = [],
        account: MusicAccount? = nil, signed: Bool = false
    ) async -> [String: Any]? {
        await call("/api/\(path)", params: params, signed: signed,
                   account: account)?["data"] as? [String: Any]
    }

    static func qrStart() async -> (key: String, url: String)? {
        guard let json = await call(
            "/api/ucenter/login/qrCode", signed: true, anonymous: true),
              let key = (json["data"] as? [String: Any])?["qrCode"]
                as? String, !key.isEmpty else { return nil }
        let url = "https://bodian-oia.kuwo.cn/bodian/download.html?pageName=login_pc&pt=3&id=\(API.enc(key))"
        return (key, url)
    }
    /// code: 0 等待 / 1 已扫 / 2 过期 / 3 成功
    static func qrPoll(key: String) async -> (Int, MusicAccount?) {
        guard let json = await call(
            "/api/ucenter/login/qrCodeStatus",
            params: [("qrCode", key)], signed: true, anonymous: true)
        else { return (0, nil) }
        let status = PJSON.int(
            (json["data"] as? [String: Any])?["status"])
        switch status {
        case 1: return (0, nil)
        case 2: return (2, nil)
        case 3: break
        default: return (0, nil)
        }
        guard let login = await call(
            "/api/ucenter/users/login",
            body: ["authType": 10, "qrCode": key], method: "POST",
            signed: true, anonymous: true)?["data"] as? [String: Any]
        else { return (1, nil) }
        guard let account = makeAccount(login) else { return (1, nil) }
        return (3, account)
    }
    private static func makeAccount(_ login: [String: Any]) -> MusicAccount? {
        let user = login["userInfo"] as? [String: Any]
            ?? login["user"] as? [String: Any] ?? [:]
        let uid = [login["id"], login["uid"], user["id"], user["uid"]]
            .map { PJSON.str($0) }.first { !$0.isEmpty && $0 != "0" } ?? ""
        let token = PJSON.str(login["token"])
        guard !uid.isEmpty, !token.isEmpty else { return nil }
        let nick = PJSON.str(user["nickname"])
        return MusicAccount(
            id: "bodian:\(uid)", platform: "bodian", userId: uid,
            nickname: nick.isEmpty ? "波点音乐用户" : nick,
            avatar: coverText(user["headImg"] ?? user["avatarUrl"]),
            cookies: ["userid": uid, "token": token])
    }
    static func account(cookies: [String: String]) async -> MusicAccount? {
        let uid = (cookies["userid"] ?? cookies["uid"] ?? "")
            .filter { $0.isNumber }
        guard !uid.isEmpty, let token = cookies["token"], !token.isEmpty
        else { return nil }
        let probe = MusicAccount(
            id: "bodian:\(uid)", platform: "bodian", userId: uid,
            nickname: cookies["nickname"] ?? "波点音乐用户",
            avatar: cookies["avatar"] ?? "",
            cookies: ["userid": uid, "token": token])
        let lists = await playlists(account: probe)
        guard !lists.isEmpty else { return nil }
        return probe
    }
    private static func coverText(_ v: Any?) -> String {
        var s = PJSON.str(v)
        if s.hasPrefix("http://") { s = "https://" + String(s.dropFirst(7)) }
        return s
    }
    static func song(_ item: [String: Any]) -> Song? {
        let id = PJSON.str(item["id"])
        guard !id.isEmpty, id != "0" else { return nil }
        let title = PJSON.str(item["songName"]).isEmpty
            ? PJSON.str(item["name"]) : PJSON.str(item["songName"])
        guard !title.isEmpty else { return nil }
        var artist = PJSON.str(item["artist"])
        if let artists = item["artists"] as? [[String: Any]], !artists.isEmpty {
            let names = artists.map { PJSON.str($0["name"]) }
                .filter { !$0.isEmpty }
            if !names.isEmpty { artist = names.joined(separator: " / ") }
        }
        let freeSign = PJSON.str(item["freeSign"]).isEmpty
            ? PJSON.str(item["fsig"]) : PJSON.str(item["freeSign"])
        return Song(
            key: "bodian:\(id)", title: PUtil.clean(title),
            artist: PUtil.clean(artist),
            durationMs: PJSON.int(item["duration"]) * 1000,
            cover: coverText(item["albumPic"] ?? item["pic"]),
            source: "bodian", remoteId: id,
            mediaMid: freeSign.isEmpty ? nil : freeSign,
            numericId: PJSON.str(item["albumId"]).isEmpty
                ? nil : PJSON.str(item["albumId"]))
    }
    private static func playlistInfo(
        _ item: [String: Any], source: Int, account: MusicAccount,
        liked: Bool = false, subtitle: String) -> PlaylistInfo? {
        let id = PJSON.str(item["id"])
        guard !id.isEmpty, id != "0" else { return nil }
        return PlaylistInfo(
            id: PUtil.stableId("bodian:\(account.userId):\(id)"),
            name: PJSON.str(item["name"]).isEmpty
                ? "波点歌单" : PJSON.str(item["name"]),
            cover: coverText(item["pic700"] ?? item["pic500"]
                             ?? item["pic300"] ?? item["pic"]),
            count: PJSON.int(item["musicCount"] ?? item["musicCnt"]),
            liked: liked, source: "bodian",
            remoteId: "\(id)|\(source)", accountId: account.id,
            subtitle: subtitle)
    }
    static func playlists(account: MusicAccount) async -> [PlaylistInfo] {
        let user: [(String, String)] = [("userId", account.userId),
                                        ("fromUid", account.userId)]
        async let ownedTask = data("service/playlist/userCreate", user,
                                   account: account)
        async let favTask = data("service/playlist/fond", user,
                                 account: account)
        async let collectedTask = allPages(
            "service/collect/4/list", extra: user, field: "playLists",
            firstPage: 1, account: account)
        let (owned, fav, collected) = await (ownedTask, favTask, collectedTask)
        var out: [PlaylistInfo] = []
        var seen = Set<String>()
        if let fav, fav["id"] != nil,
           var pl = playlistInfo(fav, source: 5, account: account,
                                 liked: true, subtitle: "我喜欢的音乐") {
            if pl.name.isEmpty { pl.name = "我喜欢的音乐" }
            out.append(pl)
            seen.insert(pl.remoteId ?? "")
        }
        for row in owned?["playLists"] as? [[String: Any]] ?? [] {
            guard let pl = playlistInfo(
                row, source: 5, account: account,
                subtitle: "我创建的歌单"),
                  seen.insert(pl.remoteId ?? "").inserted else { continue }
            out.append(pl)
        }
        for row in collected where PJSON.int(row["sourceType"]) != 6 {
            let src = PJSON.int(row["sourceType"]) == 0
                ? 4 : PJSON.int(row["sourceType"])
            guard let pl = playlistInfo(
                row, source: src, account: account,
                subtitle: "收藏的歌单"),
                  seen.insert(pl.remoteId ?? "").inserted else { continue }
            out.append(pl)
        }
        return out
    }
    private static func allPages(
        _ path: String, extra: [(String, String)] = [], field: String,
        firstPage: Int, account: MusicAccount? = nil
    ) async -> [[String: Any]] {
        var rows: [[String: Any]] = []
        var page = firstPage
        while rows.count < 2000 {
            guard let d = await data(
                path, extra + [("pn", String(page)), ("rn", "100")],
                account: account) else { break }
            let batch = d["resultList"] as? [[String: Any]]
                ?? d[field] as? [[String: Any]] ?? []
            if batch.isEmpty { break }
            rows += batch
            let total = PJSON.int(d["total"])
            let fetched = (page - firstPage + 1) * 100
            if total > 0 ? fetched >= total : batch.count < 100 { break }
            page += 1
        }
        return rows
    }
    static func playlistSongs(account: MusicAccount,
                              playlist: PlaylistInfo) async -> [Song] {
        let parts = (playlist.remoteId ?? "").split(separator: "|")
            .map(String.init)
        let id = parts.first ?? ""
        let source = parts.count > 1 ? parts[1] : "4"
        guard !id.isEmpty else { return [] }
        let rows = await allPages(
            "service/playlist/\(id)/musicList",
            extra: [("source", source)], field: "list", firstPage: 1,
            account: account)
        return rows.compactMap { song($0) }
    }
    static func search(_ q: String, offset: Int,
                       account: MusicAccount?) async -> [Song] {
        let page = offset / 30
        guard let d = await data(
            "search/music/list",
            [("keyword", q), ("correct", "1"),
             ("pn", String(page)), ("rn", "30")],
            account: account) else { return [] }
        let rows = d["resultList"] as? [[String: Any]] ?? []
        return Array(rows.compactMap { song($0) }.prefix(30))
    }
    static func playURL(song: Song, account: MusicAccount?) async -> URL? {
        let freeSign = song.mediaMid ?? ""
        guard let right = await call(
            "/api/play/music/v2/checkRight",
            params: [("musicId", song.remoteId), ("freeSign", freeSign)],
            signed: true, account: account)?["data"] as? [String: Any]
        else { return nil }
        let status = PJSON.int(right["status"])
        // 3 试听 / 7 无权限，都不播片段
        guard status != 3, status != 7 else { return nil }
        guard let audio = await call(
            "/api/play/music/v2/audioUrl",
            params: [("devId", deviceId()), ("musicId", song.remoteId),
                     ("format", "mp3"), ("br", "\(AudioQuality.current.bitrate)kmp3"),
                     ("freeSign", freeSign)],
            signed: true, account: account)?["data"] as? [String: Any]
        else { return nil }
        let address = PJSON.str(audio["audioHttpsUrl"]).isEmpty
            ? PJSON.str(audio["audioUrl"])
            : PJSON.str(audio["audioHttpsUrl"])
        guard API.usableAudioURL(address) else { return nil }
        return API.webURL(address)
    }
    static func lyrics(song: Song) async -> [LyricLine] {
        let query = "type=lyric&req=2&lrcx=1&rid=\(song.remoteId)&songname=&artist=&corp=kuwo&fromchannel=bodian"
        let encoded = Data(query.utf8).base64EncodedString()
        guard let json = await call(
            "/mobi.s", params: [("f", "bodian"), ("q", encoded)],
            anonymous: true, lyric: true),
              let content = (json["data"] as? [String: Any])?["content"]
                as? String,
              let data = Data(base64Encoded: content)
        else { return [] }
        let text = String(decoding: data, as: UTF8.self)
        return parseBodianLyric(text)
    }
    /// 波点逐字：[kuwo:八进制] 因子，<a,b> 解出字偏移/时长，
    /// 同时间第二行是译文。
    static func parseBodianLyric(_ text: String) -> [LyricLine] {
        var factors = 11
        if let r = text.range(of: "[kuwo:"),
           let end = text[r.upperBound...].firstIndex(of: "]"),
           let v = Int(text[r.upperBound..<end], radix: 8) {
            factors = v
        }
        let startFactor = max(1, factors / 10)
        let durFactor = max(1, factors % 10)
        var lines: [LyricLine] = []
        var translations: [Int: String] = [:]
        var seen = Set<Int>()
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard line.hasPrefix("["), let close = line.firstIndex(of: "]")
            else { continue }
            let stamp = String(line[line.index(after: line.startIndex)..<close])
            let parts = stamp.split(separator: ":")
            guard parts.count == 2, let m = Int(parts[0]),
                  let s = Double(parts[1]) else { continue }
            let startMs = m * 60_000 + Int((s * 1000).rounded())
            let body = String(line[line.index(after: close)...])
            // 拆 <a,b>字
            var words: [LyricWord] = []
            var plain = ""
            var rest = body
            while let lt = rest.firstIndex(of: "<"),
                  let gt = rest.firstIndex(of: ">"), lt < gt {
                plain += String(rest[..<lt])
                let inside = rest[rest.index(after: lt)..<gt]
                    .split(separator: ",")
                let after = String(rest[rest.index(after: gt)...])
                let nextLt = after.firstIndex(of: "<") ?? after.endIndex
                let word = String(after[..<nextLt])
                if inside.count == 2, let a = Int(inside[0]),
                   let b = Int(inside[1]), !word.isEmpty {
                    let off = abs((a + b) / (2 * startFactor))
                    let dur = abs((a - b) / (2 * durFactor))
                    words.append(LyricWord(
                        start: Double(startMs + off) / 1000,
                        duration: Double(max(dur, 1)) / 1000, text: word))
                    plain += word
                } else {
                    plain += word
                }
                rest = String(after[nextLt...])
            }
            plain += rest
            plain = plain.trimmingCharacters(in: .whitespaces)
            if plain.isEmpty { continue }
            if !seen.insert(startMs).inserted {
                translations[startMs] = plain
                continue
            }
            lines.append(LyricLine(
                time: Double(startMs) / 1000, text: plain, words: words))
        }
        lines.sort { $0.time < $1.time }
        return lines.enumerated().map { i, line in
            var l = line
            l.seq = i
            if let t = translations[Int((line.time * 1000).rounded())] {
                l.translation = t
            }
            return l
        }
    }
    static func setLiked(account: MusicAccount, song: Song,
                         liked: Bool) async -> Bool {
        let lists = await playlists(account: account)
        guard let fav = lists.first(where: { $0.liked }) else { return false }
        let listId = (fav.remoteId ?? "").split(separator: "|").first
            .map(String.init) ?? ""
        guard let listNum = Int64(listId),
              let musicNum = Int64(song.remoteId) else { return false }
        let path = "/api/service/playlist/music" + (liked ? "" : "/delete")
        return await call(
            path, body: ["playListId": listNum,
                         "musicIdList": [musicNum]],
            method: "POST", signed: true, account: account) != nil
    }
    static func searchHome(account: MusicAccount?)
        async -> (String, [Song], [Song]) {
        async let chart = search("热歌", offset: 0, account: account)
        async let rec = search("热门", offset: 0, account: account)
        let (c, r) = await (chart, rec)
        return ("波点 · 热歌", c, r)
    }
}

// MARK: 汽水

/// 汽水登录签名：隔离 WKWebView 里加载字节官方 bdms.js，
/// 由 SDK 给 passport 请求加 a_bogus/msToken。自己写的最小版，
/// 不把账号凭证发给任何第三方签名服务。
@MainActor
final class QishuiPassport: NSObject, WKNavigationDelegate {
    static let shared = QishuiPassport()
    private var web: WKWebView?
    private var ready = false
    private var navContinuation: CheckedContinuation<Bool, Never>?
    private var seed = ""

    private func ensureWeb() async -> WKWebView? {
        if let web, ready { return web }
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        let view = WKWebView(frame: CGRect(x: 0, y: 0, width: 900, height: 600),
                             configuration: config)
        view.navigationDelegate = self
        web = view
        ready = false
        var bytes = [UInt8](repeating: 0, count: 88)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        seed = Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
        let loaded: Bool = await withCheckedContinuation { cont in
            navContinuation = cont
            view.load(URLRequest(url: URL(string: "https://api.qishui.com/")!))
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 20_000_000_000)
                if let c = navContinuation {
                    navContinuation = nil
                    c.resume(returning: false)
                }
            }
        }
        guard loaded else { return nil }
        let bootstrap = """
        if (location.origin !== 'https://api.qishui.com') throw new Error('origin');
        localStorage.setItem('xmst', securitySeed);
        localStorage.setItem('xmsty', securitySeed);
        window.mofPassportToken = securitySeed;
        const context = {hardwareConcurrency:navigator.hardwareConcurrency,
          webdriver:Boolean(navigator.webdriver), plugins:navigator.plugins?.length || 0,
          innerHeight:window.innerHeight, innerWidth:window.innerWidth,
          outerHeight:window.outerHeight, outerWidth:window.outerWidth,
          request_host:'resources', request_pathname:'/main.asar/main.html',
          browser:{t:String(Date.now()).split('').reverse().join(''),
            bit_protocol:'false', bit_helper:false}};
        const bytes = new TextEncoder().encode(JSON.stringify(context));
        window.mofPassportSourceInfo = Array.from(bytes,b=>(b^5).toString(16)).join('');
        window.mofSigLen = 0;
        const nativeOpen = XMLHttpRequest.prototype.open;
        XMLHttpRequest.prototype.open = function(method, address) {
          try {
            const parsed = new URL(address, location.href);
            if (parsed.origin === location.origin &&
                parsed.pathname.startsWith('/passport/')) {
              window.mofSigLen = (parsed.searchParams.get('a_bogus') || '').length;
            }
          } catch (_) {}
          return nativeOpen.apply(this, arguments);
        };
        await new Promise((resolve, reject) => {
          const script = document.createElement('script');
          script.charset = 'utf-8';
          const timeout = setTimeout(() => reject(new Error('sdk timeout')), 15000);
          script.src = 'https://lf-headquarters-speed.yhgfb-cn-static.com/obj/rc-client-security/web/stable/1.0.0.41/bdms.js';
          script.onload = () => { clearTimeout(timeout); resolve(); };
          script.onerror = () => { clearTimeout(timeout); reject(new Error('sdk')); };
          document.head.appendChild(script);
        });
        if (typeof window.bdms?.init !== 'function') throw new Error('sdk');
        await window.bdms.init({aid: 386088, paths: ['/passport']});
        return true;
        """
        do {
            let ok = try await view.callAsyncJavaScript(
                bootstrap, arguments: ["securitySeed": seed],
                in: nil, contentWorld: .page)
            guard ok as? Bool == true else { return nil }
        } catch { return nil }
        ready = true
        return view
    }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        navContinuation?.resume(returning: true)
        navContinuation = nil
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!,
                 withError error: Error) {
        navContinuation?.resume(returning: false)
        navContinuation = nil
    }
    func webView(_ webView: WKWebView,
                 didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        navContinuation?.resume(returning: false)
        navContinuation = nil
    }
    func reset() {
        web?.stopLoading()
        web = nil
        ready = false
    }
    /// 发一个 passport 请求，返回 (json, cookieHeader)
    func send(path: String, query: [String: String],
              form: [String: String]?) async -> ([String: Any], String)? {
        guard let view = await ensureWeb() else { return nil }
        var params = query
        params.merge([
            "aid": "386088", "passport_jssdk_version": "2.4.13",
            "passport_jssdk_type": "normal", "is_from_ttaccountsdk": "1",
            "language": "zh", "account_sdk_source": "web",
            "p_js_v": "2.4.13", "p_js_t": "pro", "p_zt": "3.3.5",
            "p_ver": "1.0.29", "p_bd": "1.0.0.41",
            "is_from_iesaccountsaas": "1",
            "request_host": "app%3A%2F%2Fresources", "is_new_login": "1",
            "device_platform": "PC", "version_code": "3.5.2",
            "device_id": QishuiDirect.passportDeviceId,
            "did": QishuiDirect.passportDeviceId,
            "install_id": QishuiDirect.passportInstallId,
            "iid": QishuiDirect.passportInstallId,
        ]) { _, current in current }
        var comps = URLComponents(string: "https://api.qishui.com" + path)
        comps?.queryItems = params.sorted { $0.key < $1.key }
            .map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let address = comps?.url?.absoluteString else { return nil }
        let body: String? = form.map {
            var c = URLComponents()
            c.queryItems = $0.sorted { $0.key < $1.key }
                .map { URLQueryItem(name: $0.key, value: $0.value) }
            return (c.percentEncodedQuery ?? "")
                .replacingOccurrences(of: "+", with: "%2B")
        }
        let script = """
        const destination = new URL(address);
        if (destination.origin !== location.origin ||
            !destination.pathname.startsWith('/passport/')) throw new Error('dest');
        destination.searchParams.set('msToken', window.mofPassportToken);
        destination.searchParams.set('account_sdk_source_info',
                                     window.mofPassportSourceInfo);
        window.mofSigLen = 0;
        return await new Promise((resolve, reject) => {
          const xhr = new XMLHttpRequest();
          xhr.open(method, destination.href, true);
          xhr.withCredentials = true;
          xhr.timeout = 20000;
          if (body !== null) xhr.setRequestHeader(
            'Content-Type', 'application/x-www-form-urlencoded');
          xhr.onload = () => resolve({status:xhr.status,
            text:xhr.responseText, sig:window.mofSigLen});
          xhr.onerror = () => reject(new Error('network'));
          xhr.ontimeout = () => reject(new Error('timeout'));
          xhr.send(body);
        });
        """
        do {
            let value = try await view.callAsyncJavaScript(
                script,
                arguments: ["address": address,
                            "method": form == nil ? "GET" : "POST",
                            "body": body as Any? ?? NSNull()],
                in: nil, contentWorld: .page)
            guard let response = value as? [String: Any],
                  let text = response["text"] as? String,
                  let obj = (try? JSONSerialization.jsonObject(
                      with: Data(text.utf8))) as? [String: Any]
            else { return nil }
            let cookies = await allCookies(view)
            let header = cookies.filter {
                let domain = $0.domain.trimmingCharacters(
                    in: CharacterSet(charactersIn: "."))
                return domain == "qishui.com"
                    || domain.hasSuffix(".qishui.com")
            }.sorted { $0.name < $1.name }
                .map { "\($0.name)=\($0.value)" }.joined(separator: "; ")
            return (obj, header)
        } catch { return nil }
    }
    private func allCookies(_ view: WKWebView) async -> [HTTPCookie] {
        await withCheckedContinuation { cont in
            view.configuration.websiteDataStore.httpCookieStore
                .getAllCookies { cont.resume(returning: $0) }
        }
    }
}

enum QishuiDirect {
    static var passportDeviceId: String {
        let d = UserDefaults.standard
        if let saved = d.string(forKey: "qishuiPassportDevice"),
           saved.count == 16 { return saved }
        let made = String(UInt64.random(
            in: 1_000_000_000_000_000...9_999_999_999_999_999))
        d.set(made, forKey: "qishuiPassportDevice")
        return made
    }
    static var passportInstallId: String {
        let d = UserDefaults.standard
        if let saved = d.string(forKey: "qishuiPassportInstall"),
           saved.count == 15 { return saved }
        let made = String(UInt64.random(
            in: 100_000_000_000_000...999_999_999_999_999))
        d.set(made, forKey: "qishuiPassportInstall")
        return made
    }
    private static let accountCookieKeys: Set<String> = [
        "sessionid", "sessionid_ss", "sid_guard", "sid_tt", "uid_tt",
        "uid_tt_ss", "ssid_ucp_v1", "session_tlb_tag",
        "passport_csrf_token", "passport_csrf_token_default",
    ]
    static func cookieHeader(_ account: MusicAccount?) -> String {
        guard let account else { return "" }
        let stored = CookieBox.parse(account.cookies["cookie"] ?? "")
            .filter { accountCookieKeys.contains($0.key) }
        if !stored.isEmpty { return CookieBox.header(stored) }
        let sid = account.cookies["sessionid"] ?? ""
        return sid.isEmpty ? "" : "sessionid=\(sid);"
    }
    private static func request(
        host: String = "https://api.qishui.com", path: String,
        query: [String: String] = [:], payload: [String: Any]? = nil,
        account: MusicAccount? = nil, cookie: String? = nil,
        userAgent: String? = nil
    ) async -> [String: Any]? {
        var comps = URLComponents(string: host + path)
        comps?.queryItems = query.sorted { $0.key < $1.key }
            .map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = comps?.url?.absoluteString else { return nil }
        var headers: [String: String] = [
            "User-Agent": userAgent ?? (host.contains("api.qishui")
                ? "LunaPC/3.0.0(290101097)" : "Luna/19.1.0 Android"),
            "Accept": "application/json",
            "Cookie": cookie ?? cookieHeader(account),
        ]
        var body: Data?
        if let payload {
            body = try? JSONSerialization.data(withJSONObject: payload)
            headers["Content-Type"] = "application/json; charset=utf-8"
            if let body {
                headers["X-SS-STUB"] = PCrypto.md5Data(body).uppercased()
            }
        }
        guard let (json, resp) = await ProviderHTTP.json(
            url, method: payload == nil ? "GET" : "POST",
            headers: headers, body: body),
              let http = resp, (200..<300).contains(http.statusCode)
        else { return nil }
        for name in ["status_code", "error_code"] {
            if let code = json[name], PJSON.int(code) != 0 { return nil }
        }
        return json
    }
    static func imageURL(_ value: Any?) -> String {
        if let list = value as? [Any] {
            for item in list {
                let url = imageURL(item)
                if !url.isEmpty { return url }
            }
            return ""
        }
        var raw = ""
        if let text = value as? String {
            raw = text
        } else if let object = value as? [String: Any] {
            let uri = PJSON.str(object["uri"])
            let template = PJSON.str(object["template_prefix"])
            if !uri.isEmpty, !template.isEmpty, !uri.contains("://") {
                return "https://p3-luna.douyinpic.com/img/\(uri)~\(template)-resize:960:960.png"
            }
            var candidate = imageURL(object["urls"])
            if candidate.isEmpty { candidate = imageURL(object["url_list"]) }
            if candidate.isEmpty {
                candidate = imageURL(object["url"])
                if candidate.isEmpty { candidate = uri }
            }
            if !uri.isEmpty, candidate.hasSuffix("/"),
               !candidate.contains(uri) { candidate += uri }
            raw = candidate
        }
        if raw.hasPrefix("//") { raw = "https:" + raw }
        return raw
    }
    static func song(_ object: [String: Any]?) -> Song? {
        guard let object else { return nil }
        let id = PJSON.str(object["id"])
        let title = PJSON.str(object["name"])
        guard !id.isEmpty, !title.isEmpty else { return nil }
        let album = object["album"] as? [String: Any] ?? [:]
        let artists = (object["artists"] as? [[String: Any]] ?? [])
            .map {
                PJSON.str($0["name"] ?? $0["simple_display_name"]
                          ?? ($0["user_info"] as? [String: Any])?["nickname"])
            }.filter { !$0.isEmpty }
        var cover = imageURL(album["url_cover"] ?? album["cover_url"])
        if cover.isEmpty {
            cover = imageURL(object["url_cover"] ?? object["cover_url"])
        }
        let duration = (object["duration"] as? NSNumber)?.doubleValue
            ?? (object["duration_ms"] as? NSNumber)?.doubleValue ?? 0
        return Song(
            key: "qishui:\(id)", title: PUtil.clean(title),
            artist: artists.joined(separator: " / "),
            durationMs: Int(duration), cover: cover, source: "qishui",
            remoteId: id,
            numericId: PJSON.str(album["id"]).isEmpty
                ? nil : PJSON.str(album["id"]))
    }
    private static func trackEntity(_ resource: [String: Any])
        -> [String: Any]? {
        let entity = resource["entity"] as? [String: Any] ?? resource
        return (entity["track_wrapper"] as? [String: Any])?["track"]
            as? [String: Any] ?? entity["track"] as? [String: Any]
    }
    private static func playlistInfo(
        _ object: [String: Any], account: MusicAccount) -> PlaylistInfo? {
        let id = PJSON.str(object["id"])
        guard !id.isEmpty else { return nil }
        let name = ["public_title", "title", "name"]
            .map { PJSON.str(object[$0]) }.first { !$0.isEmpty } ?? "汽水歌单"
        let type = PJSON.int(object["type"] ?? object["playlist_type"])
        let liked = name.contains("我喜欢")
        return PlaylistInfo(
            id: PUtil.stableId("qishui:\(account.userId):\(id)"),
            name: name,
            cover: imageURL(object["url_cover"] ?? object["cover_url"]),
            count: PJSON.int(object["count_tracks"] ?? object["track_count"]),
            liked: liked, source: "qishui",
            remoteId: "\(id)|\(type)", accountId: account.id,
            subtitle: "汽水歌单")
    }
    static func profile(cookie: String) async -> [String: Any]? {
        guard let body = await request(
            path: "/luna/pc/me", query: ["aid": "386088"], cookie: cookie)
        else { return nil }
        let root = body["data"] as? [String: Any] ?? body
        let profile = body["my_info"] as? [String: Any]
            ?? body["user"] as? [String: Any]
            ?? root["my_info"] as? [String: Any]
            ?? root["user"] as? [String: Any] ?? root
        guard !PJSON.str(profile["id"]).isEmpty else { return nil }
        return profile
    }
    private static func makeAccount(sessionId: String,
                                    profile: [String: Any],
                                    cookie: String) -> MusicAccount? {
        let uid = PJSON.str(profile["id"])
        guard !uid.isEmpty, !sessionId.isEmpty else { return nil }
        let nick = PJSON.str(profile["nickname"] ?? profile["name"])
        var avatar = ""
        for key in ["medium_avatar_url", "large_avatar_url", "avatar_url",
                    "avatar_medium", "thumb_avatar_url", "avatar_thumb",
                    "url_avatar", "avatar"] {
            let url = imageURL(profile[key])
            if url.hasPrefix("http") { avatar = url; break }
        }
        let kept = CookieBox.parse(cookie)
            .filter { accountCookieKeys.contains($0.key) }
        return MusicAccount(
            id: "qishui:\(uid)", platform: "qishui", userId: uid,
            nickname: nick.isEmpty ? "汽水音乐用户" : nick, avatar: avatar,
            cookies: ["sessionid": sessionId,
                      "cookie": CookieBox.header(kept)])
    }
    static func account(cookies: [String: String]) async -> MusicAccount? {
        var jar = CookieBox.parse(cookies["cookie"] ?? "")
        if let sid = cookies["sessionid"] ?? cookies["sessionid_ss"] {
            jar["sessionid"] = sid
        }
        for (k, v) in cookies where accountCookieKeys.contains(k) {
            jar[k] = v
        }
        guard let sid = jar["sessionid"] ?? jar["sessionid_ss"],
              !sid.isEmpty else { return nil }
        let header = CookieBox.header(
            jar.filter { accountCookieKeys.contains($0.key) })
        guard let profile = await profile(cookie: header) else { return nil }
        return makeAccount(sessionId: sid, profile: profile, cookie: header)
    }
    // 扫码登录
    private static var qrCookies: [String: String] = [:]
    static func qrStart() async -> (key: String, url: String)? {
        await MainActor.run { QishuiPassport.shared.reset() }
        let query = ["need_logo": "false", "need_short_url": "false",
                     "is_new_login": "1", "next": "https://api.qishui.com"]
        guard let (body, cookie) = await QishuiPassport.shared.send(
            path: "/passport/web/get_qrcode/", query: query, form: nil)
        else { return nil }
        let data = body["data"] as? [String: Any] ?? body
        let token = PJSON.str(data["token"])
        guard !token.isEmpty else { return nil }
        qrCookies[token] = cookie
        // 扫码地址：index_url 里的 token 换成 scan_login 路由
        let index = PJSON.str(data["qrcode_index_url"])
        var scan = index
        if let comps = URLComponents(string: index),
           let scanToken = comps.queryItems?
               .first(where: { $0.name == "token" })?.value {
            var dest = URLComponents()
            dest.scheme = "https"
            dest.host = "bff-pc.qishui.com"
            dest.path = "/light/invoke/scan_login"
            dest.queryItems = [
                URLQueryItem(name: "token", value: scanToken),
                URLQueryItem(name: "os", value: "Windows"),
                URLQueryItem(name: "computer_name", value: "Mof Music"),
            ]
            scan = dest.url?.absoluteString ?? index
        }
        return (token, scan)
    }
    /// code: 0 等待 / 1 已扫 / 2 过期 / 3 成功 / 4 要安全验证
    static func qrPoll(key: String) async -> (Int, MusicAccount?) {
        let form = ["token": key, "need_logo": "false",
                    "need_short_url": "false", "is_frontier": "true",
                    "is_new_login": "1", "next": "https://api.qishui.com"]
        guard let (body, cookie) = await QishuiPassport.shared.send(
            path: "/passport/web/check_qrconnect/", query: [:], form: form)
        else { return (0, nil) }
        let data = body["data"] as? [String: Any] ?? body
        let error = PJSON.int(data["error_code"] ?? body["error_code"]
                              ?? body["status_code"])
        if error == 2046 { return (4, nil) }
        let status = PJSON.str(data["status"] ?? data["qr_status"]
                               ?? body["status"]).lowercased()
        if ["expired", "cancelled", "canceled", "timeout", "-1"]
            .contains(status) || [2, 10001].contains(error) {
            return (2, nil)
        }
        var jar = CookieBox.parse(qrCookies[key] ?? "")
        for (k, v) in CookieBox.parse(cookie) { jar[k] = v }
        for (k, v) in CookieBox.parse(PJSON.str(data["session_cookie"])) {
            jar[k] = v
        }
        qrCookies[key] = CookieBox.header(jar)
        switch status {
        case "new", "unscanned", "": return (0, nil)
        case "1", "scanned", "scaned": return (1, nil)
        case "confirmed", "3", "success", "confirm":
            guard let sid = jar["sessionid"] ?? jar["sessionid_ss"],
                  !sid.isEmpty else { return (1, nil) }
            let header = CookieBox.header(
                jar.filter { accountCookieKeys.contains($0.key) })
            guard let profile = await profile(cookie: header)
            else { return (1, nil) }
            qrCookies[key] = nil
            return (3, makeAccount(sessionId: sid, profile: profile,
                                   cookie: header))
        default:
            return error == 0 ? (0, nil) : (2, nil)
        }
    }
    private static func mixed(_ text: String) -> String {
        Data(text.utf8).map { String(format: "%02x", $0 ^ 5) }.joined()
    }
    static func smsSend(phone: String) async -> Bool {
        await MainActor.run { QishuiPassport.shared.reset() }
        let form = ["is6Digits": "1", "mix_mode": "1",
                    "mobile": mixed("+86 \(phone)"),
                    "type": mixed("24"), "fixed_mix_mode": "1"]
        guard let (body, _) = await QishuiPassport.shared.send(
            path: "/passport/web/send_code/", query: [:], form: form)
        else { return false }
        let data = body["data"] as? [String: Any] ?? body
        return PJSON.int(data["error_code"] ?? body["error_code"]) == 0
    }
    static func smsLogin(phone: String, code: String) async -> MusicAccount? {
        let form = ["service": "https://api.qishui.com", "mix_mode": "1",
                    "mobile": mixed("+86 \(phone)"),
                    "code": mixed(code), "fixed_mix_mode": "1"]
        guard let (body, cookie) = await QishuiPassport.shared.send(
            path: "/passport/web/sms_login/", query: [:], form: form)
        else { return nil }
        let data = body["data"] as? [String: Any] ?? body
        guard PJSON.int(data["error_code"] ?? body["error_code"]) == 0
        else { return nil }
        var jar = CookieBox.parse(cookie)
        for (k, v) in CookieBox.parse(PJSON.str(data["session_cookie"])) {
            jar[k] = v
        }
        guard let sid = jar["sessionid"] ?? jar["sessionid_ss"],
              !sid.isEmpty else { return nil }
        let header = CookieBox.header(
            jar.filter { accountCookieKeys.contains($0.key) })
        guard let profile = await profile(cookie: header) else { return nil }
        return makeAccount(sessionId: sid, profile: profile, cookie: header)
    }
    static func playlists(account: MusicAccount) async -> [PlaylistInfo] {
        var cursor = ""
        var seen = Set<String>()
        var out: [PlaylistInfo] = []
        for _ in 0..<40 {
            guard let body = await request(
                path: "/luna/pc/me/playlist",
                query: ["aid": "386088", "iid": "27960026095955",
                        "version_code": "30020100", "cursor": cursor,
                        "count": "50"],
                account: account),
                  let rows = body["playlists"] as? [[String: Any]]
            else { break }
            for row in rows {
                guard let pl = playlistInfo(row, account: account),
                      seen.insert(pl.remoteId ?? "").inserted else { continue }
                out.append(pl)
            }
            let hasMore = ["1", "true"].contains(
                PJSON.str(body["has_more"]).lowercased())
            cursor = PJSON.str(body["next_cursor"])
            if !hasMore || cursor.isEmpty { break }
        }
        out.sort { a, b in a.liked && !b.liked }
        return out
    }
    static func playlistSongs(account: MusicAccount,
                              playlist: PlaylistInfo) async -> [Song] {
        let parts = (playlist.remoteId ?? "").split(separator: "|")
            .map(String.init)
        let id = parts.first ?? ""
        let type = parts.count > 1 ? Int(parts[1]) ?? 0 : 0
        guard !id.isEmpty else { return [] }
        var cursor = ""
        var songs: [Song] = []
        var seen = Set<String>()
        for _ in 0..<60 {
            var body = await request(
                path: "/luna/pc/playlist/detail",
                query: ["aid": "386088", "playlist_id": id,
                        "cursor": cursor, "count": "50",
                        "app_name": "luna_pc", "device_platform": "windows",
                        "version_code": "30030000"],
                account: account, userAgent: "LunaPC/3.3.0(359450208)")
            if body == nil {
                body = await request(
                    host: "https://beta-luna.douyin.com",
                    path: "/luna/playlist/detail",
                    payload: ["playlist_id": id, "playlist_type": type,
                              "cursor": cursor, "count": 50],
                    account: account)
            }
            guard let body else { break }
            let root = body["data"] as? [String: Any] ?? body
            let resources = root["media_resources"] as? [[String: Any]] ?? []
            for resource in resources {
                if let s = song(trackEntity(resource)),
                   seen.insert(s.key).inserted { songs.append(s) }
            }
            let hasMore = ["1", "true"].contains(
                PJSON.str(root["has_more"]).lowercased())
            cursor = PJSON.str(root["next_cursor"])
            if !hasMore || cursor.isEmpty { break }
        }
        return songs
    }
    static func search(_ q: String, offset: Int,
                       account: MusicAccount?) async -> [Song] {
        // 先无签名 PC 搜索（带登录 cookie），拿不到再走 app 搜索
        var cursor = "0"
        var collected: [Song] = []
        var seen = Set<String>()
        for _ in 0..<8 {
            guard let body = await request(
                path: "/luna/pc/search/track",
                query: ["aid": "386088", "q": q, "count": "20",
                        "cursor": cursor],
                account: account) else { break }
            let groups = body["result_groups"] as? [[String: Any]] ?? []
            let resources = groups.flatMap {
                $0["data"] as? [[String: Any]] ?? []
            }
            for resource in resources {
                if let s = song(trackEntity(resource)),
                   seen.insert(s.key).inserted { collected.append(s) }
            }
            let page = groups.first {
                ["1", "true"].contains(
                    PJSON.str($0["has_more"]).lowercased())
            } ?? groups.first
            let next = PJSON.str(page?["next_cursor"]
                                 ?? body["next_cursor"] ?? body["cursor"])
            if collected.count >= offset + 30 || next.isEmpty
                || next == cursor { break }
            cursor = next
        }
        if collected.count > offset {
            return Array(collected.dropFirst(offset).prefix(30))
        }
        return offset == 0 ? Array(collected.prefix(30)) : []
    }
    private static func trackBody(trackId: String,
                                  account: MusicAccount?)
        async -> [String: Any]? {
        if let body = await request(
            path: "/luna/pc/track_v2",
            query: ["track_id": trackId, "media_type": "track",
                    "aid": "386088", "device_platform": "web",
                    "channel": "pc_web"],
            account: account,
            userAgent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36") {
            return body
        }
        return await request(
            host: "https://beta-luna.douyin.com",
            path: "/luna/h5/seo_track",
            query: ["track_id": trackId, "device_platform": "web"],
            account: account,
            userAgent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36")
    }
    private static func trackObject(_ body: [String: Any]) -> [String: Any] {
        let seo = body["seo_track"] as? [String: Any]
        return [body["track"], body["track_info"], seo?["track"]]
            .compactMap { $0 as? [String: Any] }
            .first { !$0.isEmpty } ?? [:]
    }
    struct Stream {
        var url: String
        var bitrate: Int
        var size: Int
        var format: String
        var quality: String
        var playAuth: String
    }
    private static func streams(body: [String: Any],
                                fullMs: Int) -> [Stream] {
        let seo = body["seo_track"] as? [String: Any]
        let track = trackObject(body)
        let player = body["track_player"] as? [String: Any]
            ?? seo?["track_player"] as? [String: Any] ?? [:]
        var model = player["video_model"]
        for _ in 0..<3 {
            guard let text = model as? String else { break }
            model = try? JSONSerialization.jsonObject(
                with: Data(text.utf8), options: .fragmentsAllowed)
        }
        let range = track["playable_range"] as? [String: Any] ?? [:]
        let playableMs = (range["duration"] as? NSNumber)?.doubleValue ?? 0
        let restricted = (range["start"] as? NSNumber)?.doubleValue ?? 0 != 0
            || (playableMs > 0 && playableMs < Double(fullMs) - 1000)
        if restricted { return [] }
        var out: [Stream] = []
        func collect(_ node: Any?, durationMs: Double, auth: String,
                     depth: Int) {
            guard depth < 12 else { return }
            if let list = node as? [Any] {
                for entry in list {
                    collect(entry, durationMs: durationMs, auth: auth,
                            depth: depth + 1)
                }
                return
            }
            guard let entry = node as? [String: Any] else { return }
            let meta = entry["video_meta"] as? [String: Any] ?? [:]
            let encryption = entry["encrypt_info"] as? [String: Any]
                ?? entry["EncryptInfo"] as? [String: Any]
                ?? entry["encryptInfo"] as? [String: Any] ?? [:]
            let ownAuth = [entry["play_auth"], entry["PlayAuth"],
                           entry["spade_a"], encryption["spade_a"],
                           encryption["SpadeA"], encryption["spadeA"],
                           encryption["PlayAuth"], encryption["play_auth"]]
                .map { PJSON.str($0) }.first { !$0.isEmpty } ?? auth
            let duration = (entry["video_duration"] as? NSNumber)?.doubleValue
                ?? (entry["duration"] as? NSNumber)?.doubleValue
                ?? (entry["Duration"] as? NSNumber)?.doubleValue
                ?? (meta["duration"] as? NSNumber)?.doubleValue ?? 0
            let ms = duration > 0
                ? (duration > 1000 ? duration : duration * 1000)
                : durationMs
            let addresses = ["main_url", "main_play_url", "MainPlayUrl",
                             "MainUrl", "url", "backup_url",
                             "backup_play_url", "BackupPlayUrl",
                             "BackupUrl", "backup_url_1"]
            if let url = addresses.lazy
                .map({ PJSON.str(entry[$0]) })
                .first(where: { $0.hasPrefix("https://") }),
               ms > 0, ms >= Double(fullMs) - 1000 {
                let rate = [entry["bitrate"], entry["Bitrate"],
                            entry["BitRate"], meta["bitrate"],
                            meta["real_bitrate"]]
                    .compactMap { ($0 as? NSNumber)?.doubleValue }
                    .first { $0 > 0 } ?? 0
                let bitrate = rate > 0 && rate < 10000
                    ? Int(rate * 1000) : Int(rate)
                let formats = [entry["codec_type"], meta["codec_type"],
                               entry["format"], entry["Format"],
                               entry["vtype"], meta["format"]]
                    .map { PJSON.str($0).lowercased() }
                out.append(Stream(
                    url: url, bitrate: bitrate,
                    size: PJSON.int(entry["size"] ?? entry["Size"]
                                    ?? entry["file_size"] ?? meta["size"]),
                    format: formats.first { !$0.isEmpty } ?? "",
                    quality: PJSON.str(entry["quality"] ?? entry["Quality"]
                                       ?? entry["definition"]
                                       ?? meta["quality"]
                                       ?? entry["gear_des_key"]),
                    playAuth: ownAuth))
            }
            for child in entry.values {
                collect(child, durationMs: ms, auth: ownAuth,
                        depth: depth + 1)
            }
        }
        collect(model, durationMs: 0, auth: "", depth: 0)
        return out
    }
    static func playURL(song: Song, account: MusicAccount?) async -> URL? {
        guard let body = await trackBody(
            trackId: song.remoteId, account: account) else { return nil }
        let track = trackObject(body)
        let fullMs = Int((track["duration"] as? NSNumber)?.doubleValue
                         ?? Double(song.durationMs))
        guard fullMs > 0 else { return nil }
        var found = streams(body: body, fullMs: fullMs)
        if found.isEmpty {
            // url_player_info 指向播放信息 JSON
            let seo = body["seo_track"] as? [String: Any]
            let player = body["track_player"] as? [String: Any]
                ?? seo?["track_player"] as? [String: Any] ?? [:]
            let infoURL = PJSON.str(player["url_player_info"])
            if infoURL.hasPrefix("https://"),
               let (json, _) = await ProviderHTTP.json(infoURL) {
                let result = json["Result"] as? [String: Any]
                    ?? json["result"] as? [String: Any] ?? [:]
                let info = result["Data"] as? [String: Any]
                    ?? result["data"] as? [String: Any] ?? [:]
                found = streams(
                    body: ["track": track,
                           "track_player": [
                               "video_model": info["PlayInfoList"]
                                   ?? info["play_info_list"] ?? []]],
                    fullMs: fullMs)
            }
        }
        // 低音质优先：明文流里挑码率最低但完整的；加密流要整首下载解密，
        // 只在没有明文时用，并且挑最小的。
        let plain = found.filter { $0.playAuth.isEmpty }
            .sorted { $0.bitrate < $1.bitrate }
        if let first = plain.first, API.usableAudioURL(first.url) {
            return API.webURL(first.url)
        }
        let encrypted = found.filter { !$0.playAuth.isEmpty }
            .sorted { ($0.size == 0 ? Int.max : $0.size)
                < ($1.size == 0 ? Int.max : $1.size) }
        for stream in encrypted.prefix(2) {
            if let file = await QishuiAudioDecrypt.prepare(
                stream: stream, trackId: song.remoteId,
                userId: account?.userId ?? "") {
                return file
            }
        }
        return nil
    }
    static func lyrics(song: Song) async -> [LyricLine] {
        guard let body = await trackBody(
            trackId: song.remoteId, account: nil) else { return [] }
        let seo = body["seo_track"] as? [String: Any]
        let payloads = [body["lyric"], seo?["lyric"],
                        trackObject(body)["lyric"]]
            .compactMap { $0 as? [String: Any] }
        var translation = ""
        for payload in payloads {
            let translations = payload["translations"] as? [String: String]
            let languages = payload["lang_translations"]
                as? [String: [String: Any]]
            let hit = [translations?["cn"],
                       languages?["CHINESE"]?["content"] as? String]
                .compactMap { $0 }.first { !API.parseLRC($0).isEmpty }
            if let hit { translation = hit; break }
        }
        for payload in payloads {
            guard let content = payload["content"] as? String,
                  !content.isEmpty else { continue }
            var lines = parseKRC(content)
            if lines.isEmpty { lines = API.parseLRC(content) }
            if lines.isEmpty { continue }
            if !translation.isEmpty {
                let trans = API.parseLRC(translation)
                lines = lines.map { line in
                    var l = line
                    if let t = trans.min(by: {
                        abs($0.time - line.time) < abs($1.time - line.time)
                    }), abs(t.time - line.time) < 1.2 {
                        l.translation = t.text
                    }
                    return l
                }
            }
            return lines
        }
        return []
    }
    /// KRC 逐字：[句开始ms,句时长ms]<字偏移ms,字时长ms,0>字…
    static func parseKRC(_ text: String) -> [LyricLine] {
        var out: [LyricLine] = []
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard line.hasPrefix("["), let close = line.firstIndex(of: "]")
            else { continue }
            let head = line[line.index(after: line.startIndex)..<close]
                .split(separator: ",")
            guard head.count >= 1, let startMs = Double(head[0])
            else { continue }
            var rest = String(line[line.index(after: close)...])
            var words: [LyricWord] = []
            var plain = ""
            while rest.hasPrefix("<") {
                guard let gt = rest.firstIndex(of: ">") else { break }
                let inside = rest[rest.index(after: rest.startIndex)..<gt]
                    .split(separator: ",")
                rest = String(rest[rest.index(after: gt)...])
                let nextLt = rest.firstIndex(of: "<") ?? rest.endIndex
                let word = String(rest[..<nextLt])
                rest = String(rest[nextLt...])
                if inside.count >= 2, let off = Double(inside[0]),
                   let dur = Double(inside[1]), !word.isEmpty {
                    words.append(LyricWord(
                        start: (startMs + off) / 1000,
                        duration: dur / 1000, text: word))
                    plain += word
                }
            }
            if words.isEmpty { continue }
            out.append(LyricLine(time: startMs / 1000, text: plain,
                                 words: words))
        }
        return out.sorted { $0.time < $1.time }.enumerated().map { i, line in
            var l = line; l.seq = i; return l
        }
    }
    static func setLiked(account: MusicAccount, song: Song,
                         liked: Bool) async -> Bool {
        var payload: [String: Any] = [
            "media": [["type": "track", "id": song.remoteId]]]
        if liked { payload["scene"] = "" }
        let path = "/luna/pc/me/collection/media" + (liked ? "" : "/delete")
        guard let body = await request(
            path: path, payload: payload, account: account,
            userAgent: "LunaPC/3.3.0(359450208)") else { return false }
        return PJSON.str(body["status_code"]) == "0"
            || (body["status_code"] == nil
                && body["status_info"] is [String: Any])
    }
    static func searchHome(account: MusicAccount?)
        async -> (String, [Song], [Song]) {
        // 热歌榜
        var chart: [Song] = []
        if let body = await request(
            path: "/luna/pc/charts/7036274230471712007",
            query: ["aid": "386088", "app_name": "luna_pc",
                    "device_platform": "windows",
                    "version_code": "30030000", "region": "cn"],
            account: account),
           let rows = (body["chart"] as? [String: Any])?["track_ranks"]
               as? [[String: Any]] {
            chart = rows.compactMap { song($0["track"] as? [String: Any]) }
        }
        if chart.isEmpty {
            chart = await search("热歌", offset: 0, account: account)
        }
        let rec = await search("热门", offset: 0, account: account)
        return ("汽水 · 热歌榜", chart, rec)
    }
}

/// 汽水加密音频：play_auth 解出 AES 密钥，整首下载后按
/// MP4 senc 样本表 CTR 解密成本地 m4a。自己写的最小版。
enum QishuiAudioDecrypt {
    static var directory: URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("MofQishuiAudio", isDirectory: true)
    }
    static func key(from playAuth: String) -> Data? {
        guard let data = Data(base64Encoded:
                playAuth.trimmingCharacters(in: .whitespacesAndNewlines)),
              data.count >= 3 else { return nil }
        let padding = Int(data[0] ^ data[1] ^ data[2]) - 48
        guard padding >= 0, padding <= data.count - 2 else { return nil }
        let encoded = Array(data[1..<(data.count - padding)])
        let prefix: [UInt8] = [0xfa, 0x55]
        let decoded = encoded.enumerated().map { index, byte in
            let previous = index < 2 ? prefix[index] : encoded[index - 2]
            let value = Int(byte ^ previous) - index.nonzeroBitCount - 21
            return UInt8(value < 0 ? value + 255 : value)
        }
        guard decoded.count >= 33,
              let skip = Int(String(UnicodeScalar(decoded[0])), radix: 36),
              decoded.count - skip == 33 else { return nil }
        let hex = String(decoding: decoded[1..<33], as: UTF8.self)
        guard hex.count == 32 else { return nil }
        return Data(hex: hex)
    }
    static func prepare(stream: QishuiDirect.Stream, trackId: String,
                        userId: String) async -> URL? {
        guard let key = key(from: stream.playAuth),
              let url = URL(string: stream.url) else { return nil }
        let identity = "\(userId)|\(trackId)|\(stream.url)|\(key.base64EncodedString())"
        let name = PCrypto.md5(identity) + ".m4a"
        let destination = directory.appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: destination.path) {
            return destination
        }
        var req = URLRequest(url: url)
        req.setValue("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36",
                     forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 60
        guard let (download, resp) = try? await URLSession.shared
                .download(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200
        else { return nil }
        defer { try? FileManager.default.removeItem(at: download) }
        let ok = await Task.detached(priority: .utility) {
            decryptFile(download, to: destination, key: key)
        }.value
        return ok ? destination : nil
    }
    private struct Box {
        var type: String
        var start: Int
        var payload: Range<Int>
        var end: Int { payload.upperBound }
    }
    private static func read(_ bytes: Data, _ offset: Int,
                             _ count: Int = 4) -> UInt64 {
        bytes[offset..<offset + count].reduce(0) { ($0 << 8) | UInt64($1) }
    }
    private static func boxes(in bytes: Data,
                              range: Range<Int>) -> [Box]? {
        var out: [Box] = []
        var cursor = range.lowerBound
        while cursor < range.upperBound {
            let remaining = range.upperBound - cursor
            guard remaining >= 8, out.count < 8192 else { return nil }
            var size = read(bytes, cursor)
            let header = size == 1 ? 16 : 8
            if size == 1 {
                guard remaining >= header else { return nil }
                size = read(bytes, cursor + 8, 8)
            } else if size == 0 {
                size = UInt64(remaining)
            }
            guard size >= UInt64(header), size <= UInt64(remaining) else { return nil }
            let end = cursor + Int(size)
            let type = String(
                decoding: bytes[cursor + 4..<cursor + 8], as: UTF8.self)
            out.append(Box(type: type, start: cursor,
                           payload: cursor + header..<end))
            cursor = end
        }
        return out
    }
    static func decryptFile(_ source: URL, to destination: URL,
                            key: Data) -> Bool {
        guard let bytes = try? Data(contentsOf: source, options: .mappedIfSafe),
              let top = boxes(in: bytes, range: 0..<bytes.count),
              let movie = top.first(where: { $0.type == "moov" }),
              let media = top.first(where: { $0.type == "mdat" }),
              key.count == 16 else { return false }
        var current = movie
        for type in ["trak", "mdia", "minf", "stbl"] {
            guard let next = boxes(in: bytes, range: current.payload)?
                    .first(where: { $0.type == type }) else { return false }
            current = next
        }
        let table = current
        guard let children = boxes(in: bytes, range: table.payload),
              let movieChildren = boxes(in: bytes, range: movie.payload),
              let sizes = children.first(where: { $0.type == "stsz" }),
              sizes.payload.count >= 12,
              let description = children.first(where: { $0.type == "stsd" }),
              description.payload.count >= 8,
              let encryption = (children + movieChildren)
                  .first(where: { $0.type == "senc" }),
              encryption.payload.count >= 8 else { return false }
        let sizeOffset = sizes.payload.lowerBound
        let fixedSize = Int(read(bytes, sizeOffset + 4))
        let sampleCount = Int(read(bytes, sizeOffset + 8))
        var info = encryption.payload.lowerBound
        let flags = read(bytes, info) & 0x00ff_ffff
        guard flags & ~2 == 0, sampleCount > 0,
              sampleCount <= 4_194_304,
              sampleCount == Int(read(bytes, info + 4)) else { return false }
        info += 8
        guard let entries = boxes(
                in: bytes,
                range: description.payload.lowerBound + 8..<description.end),
              let entry = entries.first(where: { $0.type == "enca" }),
              entry.payload.count >= 28,
              let entryChildren = boxes(
                in: bytes,
                range: entry.payload.lowerBound + 28..<entry.end)
        else { return false }
        let protection = (entryChildren + children)
            .first { $0.type == "sinf" }
        let protectionChildren = protection.flatMap {
            boxes(in: bytes, range: $0.payload)
        } ?? []
        let format = (protectionChildren + entryChildren)
            .first { $0.type == "frma" && $0.payload.count >= 4 }
        let original = format.map {
            bytes.subdata(in: $0.payload.lowerBound..<$0.payload.lowerBound + 4)
        } ?? Data("mp4a".utf8)
        let scheme = protectionChildren.first { $0.type == "schi" }
        let trackEncryption = scheme.flatMap {
            boxes(in: bytes, range: $0.payload)?.first { $0.type == "tenc" }
        }
        let ivLength = trackEncryption.flatMap {
            $0.payload.count >= 8 ? Int(bytes[$0.payload.lowerBound + 7]) : nil
        } ?? 8
        guard [8, 16].contains(ivLength) else { return false }
        let manager = FileManager.default
        try? manager.createDirectory(
            at: directory, withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        let staging = directory.appendingPathComponent(UUID().uuidString)
        guard manager.createFile(
            atPath: staging.path, contents: nil,
            attributes: [.posixPermissions: 0o600]),
              let output = try? FileHandle(forWritingTo: staging)
        else { return false }
        defer { try? manager.removeItem(at: staging) }
        func writeClear(_ range: Range<Int>) -> Bool {
            let typeOffset = entry.start + 4
            do {
                if range.contains(typeOffset) {
                    try output.write(
                        contentsOf: bytes[range.lowerBound..<typeOffset])
                    try output.write(contentsOf: original)
                    try output.write(
                        contentsOf: bytes[typeOffset + 4..<range.upperBound])
                } else {
                    try output.write(contentsOf: bytes[range])
                }
                return true
            } catch { return false }
        }
        guard writeClear(0..<media.payload.lowerBound) else { return false }
        var position = media.payload.lowerBound
        for sample in 0..<sampleCount {
            let size = fixedSize > 0
                ? fixedSize : Int(read(bytes, sizeOffset + 12 + sample * 4))
            guard size > 0, size <= media.end - position,
                  ivLength <= encryption.end - info else { return false }
            var iv = Data(bytes[info..<info + ivLength])
            iv.append(Data(count: 16 - ivLength))
            info += ivLength
            let end = position + size
            guard let cipher = CTRCipher(key: key, iv: iv) else {
                return false
            }
            if flags & 2 == 0 {
                guard let plain = cipher.apply(bytes[position..<end]),
                      (try? output.write(contentsOf: plain)) != nil
                else { return false }
                position = end
                continue
            }
            guard encryption.end - info >= 2 else { return false }
            let count = Int(read(bytes, info, 2))
            info += 2
            guard count <= (encryption.end - info) / 6 else { return false }
            for _ in 0..<count {
                let clear = Int(read(bytes, info, 2))
                let encrypted = Int(read(bytes, info + 2))
                info += 6
                guard clear <= end - position,
                      encrypted <= end - position - clear else { return false }
                guard (try? output.write(
                        contentsOf: bytes[position..<position + clear])) != nil
                else { return false }
                position += clear
                if encrypted > 0 {
                    guard let plain = cipher.apply(
                            bytes[position..<position + encrypted]),
                          (try? output.write(contentsOf: plain)) != nil
                    else { return false }
                    position += encrypted
                }
            }
            guard (try? output.write(contentsOf: bytes[position..<end])) != nil
            else { return false }
            position = end
        }
        guard position == media.end, info == encryption.end,
              writeClear(media.end..<bytes.count) else { return false }
        try? output.close()
        do {
            try manager.moveItem(at: staging, to: destination)
        } catch {
            return manager.fileExists(atPath: destination.path)
        }
        return true
    }
    private final class CTRCipher {
        private let ref: CCCryptorRef
        init?(key: Data, iv: Data) {
            var cryptor: CCCryptorRef?
            let status = key.withUnsafeBytes { k in
                iv.withUnsafeBytes { v in
                    CCCryptorCreateWithMode(
                        CCOperation(kCCDecrypt), CCMode(kCCModeCTR),
                        CCAlgorithm(kCCAlgorithmAES), CCPadding(ccNoPadding),
                        v.baseAddress, k.baseAddress, key.count,
                        nil, 0, 0, CCModeOptions(kCCModeOptionCTR_BE),
                        &cryptor)
                }
            }
            guard status == kCCSuccess, let cryptor else { return nil }
            ref = cryptor
        }
        deinit { CCCryptorRelease(ref) }
        func apply(_ input: Data) -> Data? {
            var result = Data(count: input.count)
            var written = 0
            let status = result.withUnsafeMutableBytes { o in
                input.withUnsafeBytes { i in
                    CCCryptorUpdate(ref, i.baseAddress, input.count,
                                    o.baseAddress, o.count, &written)
                }
            }
            guard status == kCCSuccess, written == input.count else {
                return nil
            }
            return result
        }
    }
}

// MARK: - Apple Music（第六音源，老路：公开搜歌 + 系统播放器）
//
// 不走 MusicKit：那条要付费开发者后台按包名开通，免费自签
// 开不了。这条靠她自己的会员和资料库授权：搜歌走公开目录
// 拿编号，播放交给系统播放器按编号播，歌单同步读资料库
// 歌单。拿不到音频地址，所以不能下载缓存；收藏写不回
// Apple 资料库（那也要 MusicKit），本地收藏照旧。
enum AppleDirect {
    static func authorizationStatus() -> SKCloudServiceAuthorizationStatus {
        SKCloudServiceController.authorizationStatus()
    }

    /// 系统回调不回来就一直等 = 界面卡死（没登录
    /// Apple Music、只开 Apple 音源时最容易撞上）：
    /// 所有系统回调都加超时，超时按拿不到处理，
    /// 界面先活过来，不无限等。
    private final class ResumeOnce<T>: @unchecked Sendable {
        private let lock = NSLock()
        private var done = false
        private var cont: CheckedContinuation<T, Never>?
        init(_ cont: CheckedContinuation<T, Never>) {
            self.cont = cont
        }
        func resume(_ value: T) {
            lock.lock()
            if done { lock.unlock(); return }
            done = true
            let c = cont; cont = nil
            lock.unlock()
            c?.resume(returning: value)
        }
    }

    private static func callbackTimeout<T>(
        seconds: Double, fallback: T,
        register: (@escaping (T) -> Void) -> Void) async -> T {
        await withCheckedContinuation { cont in
            let box = ResumeOnce(cont)
            register { box.resume($0) }
            DispatchQueue.global().asyncAfter(
                deadline: .now() + seconds) {
                box.resume(fallback)
            }
        }
    }

    @discardableResult
    static func requestAuthorization() async
        -> SKCloudServiceAuthorizationStatus {
        let status = authorizationStatus()
        // 已拒绝/受限再请求系统不会弹窗、回调可能
        // 不回来，直接按现状返回，不等
        if status != .notDetermined { return status }
        return await callbackTimeout(
            seconds: 15, fallback: authorizationStatus()) { done in
            SKCloudServiceController.requestAuthorization {
                done($0)
            }
        }
    }

    /// 她账号的地区。编号是按地区发的，别的地区的编号
    /// 在她账号上可能播不了，所以搜歌先搜账号地区。
    private static var storefrontCache: String?
    private static let storefrontLock = NSLock()

    static func storefront() async -> String? {
        // 地区只问一次就记住：以前每搜一次、每行补
        // 封面都问一遍系统，没登录时回调慢/不回来，
        // 搜索和封面全排队等它，看着就是卡死
        storefrontLock.lock()
        let cached = storefrontCache
        storefrontLock.unlock()
        if let cached { return cached }
        let controller = SKCloudServiceController()
        let code: String? = await callbackTimeout(
            seconds: 3, fallback: nil) { done in
            controller.requestStorefrontCountryCode { code, _ in
                done(code)
            }
        }
        withExtendedLifetime(controller) {}
        let result = (code?.isEmpty == false)
            ? code : Locale.current.region?.identifier
        if let result, !result.isEmpty {
            storefrontLock.lock()
            storefrontCache = result
            storefrontLock.unlock()
        }
        return result
    }

    /// Apple 目录请求统一超时：以前没设超时，
    /// 一个地区能等系统默认 60 秒，搜歌连换
    /// 四个地区就是几分钟没反应
    private static func catalogData(_ url: URL) async -> Data? {
        var req = URLRequest(url: url)
        req.timeoutInterval = 8
        guard let (data, resp) = try? await URLSession.shared
            .data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200
        else { return nil }
        return data
    }

    /// Apple 没歌/播不了的原因，写清给她看，
    /// 不只摆一句「播不了」：未授权、没会员、
    /// 都不是就回 nil，上层再写别的可能。
    static func unavailableReason() async -> String? {
        switch authorizationStatus() {
        case .denied, .restricted:
            return "Apple Music 未授权，去「我的」账号里授权同步"
        case .notDetermined:
            return "Apple Music 还没授权，去「我的」账号里授权同步"
        default:
            break
        }
        let controller = SKCloudServiceController()
        let caps: SKCloudServiceCapability? =
            await callbackTimeout(seconds: 3, fallback: nil) {
                done in
                controller.requestCapabilities {
                    caps, _ in done(caps)
                }
            }
        withExtendedLifetime(controller) {}
        if let caps,
           !caps.contains(.musicCatalogPlayback) {
            return "Apple Music 没会员，播不了整首"
        }
        return nil
    }

    static func hans(_ s: String) -> String {
        let t = NSMutableString(string: s)
        CFStringTransform(t, nil, "Hant-Hans" as CFString, false)
        return t as String
    }

    private static func song(from r: [String: Any],
                             region: String) -> Song? {
        guard (r["kind"] as? String) == "song",
              let trackId = (r["trackId"] as? NSNumber)?.stringValue,
              let title = r["trackName"] as? String, !title.isEmpty
        else { return nil }
        // 不能串流的（只有购买/试听）不摆，点了也播不了
        if let streamable = (r["isStreamable"] as? NSNumber)?.boolValue,
           !streamable { return nil }
        let cover = (r["artworkUrl100"] as? String ?? "")
            .replacingOccurrences(of: "100x100", with: "600x600")
        return Song(key: "apple:\(trackId)", title: title,
                    artist: r["artistName"] as? String ?? "",
                    durationMs: (r["trackTimeMillis"] as? NSNumber)?
                        .intValue ?? 0,
                    cover: cover, source: "apple",
                    remoteId: trackId, mediaMid: region)
    }

    private static func searchRegion(_ q: String,
                                     region: String) async -> [Song] {
        var comps = URLComponents(string: "https://itunes.apple.com/search")!
        comps.queryItems = [
            URLQueryItem(name: "term", value: q),
            URLQueryItem(name: "media", value: "music"),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "limit", value: "50"),
            URLQueryItem(name: "country", value: region),
        ]
        guard let url = comps.url,
              let data = await catalogData(url),
              let obj = (try? JSONSerialization.jsonObject(with: data))
                as? [String: Any],
              let results = obj["results"] as? [[String: Any]]
        else { return [] }
        return results.compactMap { song(from: $0, region: region) }
    }

    /// 先搜账号地区（编号能播）；账号地区没有才换港/台/美，
    /// 播的时候再认资料库/账号地区同一首兜底。
    static func search(_ q: String, offset: Int) async -> [Song] {
        var regions: [String] = []
        for r in [await storefront(), "HK", "TW", "US"] {
            if let r, !r.isEmpty, !regions.contains(r) {
                regions.append(r)
            }
        }
        for region in regions {
            let hits = await searchRegion(q, region: region)
            if !hits.isEmpty {
                return Array(hits.dropFirst(min(offset, hits.count)))
            }
        }
        return []
    }

    /// 严格认同一首（歌名本体+歌手整名+版本+时长），
    /// 给播放兜底和试播用。短歌名只要歌手整名对上也认：
    /// 以前短歌名没时长一律不认，《晴天》这种永远播不了。
    static func strictMatch(_ hits: [Song], title: String,
                            artist: String,
                            durationMs: Int) -> Song? {
        let wantTitle = hans(title)
        let cleanWant = API.cleanTitlePublic(wantTitle)
        let mine = Set(API.artistTokens(hans(artist)))
        var best: (Int, Song)? = nil
        for hit in hits {
            let hitTitle = hans(hit.title)
            guard API.cleanTitlePublic(hitTitle) == cleanWant,
                  API.versionMatches(hitTitle, wantTitle)
            else { continue }
            let theirs = Set(API.artistTokens(hans(hit.artist)))
            let exact = !mine.intersection(theirs).isEmpty
            let contain = mine.contains { a in
                theirs.contains { b in
                    min(a.count, b.count) >= 3
                        && (a.contains(b) || b.contains(a))
                }
            }
            guard exact || contain else { continue }
            let score: Int
            if durationMs > 0, hit.durationMs > 0 {
                let limit = cleanWant.count <= 2 ? 4000 : 6000
                let diff = abs(durationMs - hit.durationMs)
                guard diff <= limit else { continue }
                score = diff + (exact ? 0 : 2000)
            } else {
                guard exact else { continue }
                score = 10000
            }
            if best == nil || score < best!.0 { best = (score, hit) }
        }
        return best?.1
    }

    /// 在账号地区严格认同一首，拿能播的编号
    static func accountRegionMatch(title: String, artist: String,
                                   durationMs: Int) async -> Song? {
        guard let region = await storefront() else { return nil }
        let primary = artist.components(separatedBy: "/").first?
            .trimmingCharacters(in: .whitespaces) ?? artist
        for term in ["\(title) \(primary)", "\(primary) \(title)",
                     title] where !term.trimmingCharacters(
                        in: .whitespaces).isEmpty {
            let hits = await searchRegion(term, region: region)
            if let hit = strictMatch(hits, title: title,
                                     artist: artist,
                                     durationMs: durationMs) {
                return hit
            }
        }
        return nil
    }

    /// 查封面用的地区顺序：账号地区在前，港/台/美兜底。
    /// 大陆区公开目录搜歌/查编号都是空的（实测），
    /// 只查账号地区封面永远补不到，所以大陆区直接跳过，
    /// 封面是同一张图，哪个区查到都一样。
    private static func coverRegions() async -> [String] {
        var regions: [String] = []
        for r in [await storefront(), "HK", "TW", "US"] {
            if let r, !r.isEmpty, r.uppercased() != "CN",
               !regions.contains(r.uppercased()) {
                regions.append(r.uppercased())
            }
        }
        return regions.isEmpty ? ["HK", "TW", "US"] : regions
    }

    /// 按歌曲编号批量去 Apple 目录拿封面：编号对上
    /// 就是同一首自己的封面，不用认歌名歌手，
    /// 一次查 100 首。歌单里几百首云端歌抽不到
    /// 资料库图，全靠这条补齐，不一首一首搜。
    static func catalogCovers(storeIds: [String]) async
        -> [String: String] {
        let ids = Array(Set(storeIds.filter {
            !$0.isEmpty && $0.allSatisfy({ $0.isNumber })
        }))
        guard !ids.isEmpty else { return [:] }
        var out: [String: String] = [:]
        for region in await coverRegions() {
            let missing = ids.filter { out[$0] == nil }
            if missing.isEmpty { break }
            for start in stride(from: 0, to: missing.count,
                                by: 100) {
                let chunk = Array(missing[start..<min(
                    start + 100, missing.count)])
                var comps = URLComponents(
                    string: "https://itunes.apple.com/lookup")!
                comps.queryItems = [
                    URLQueryItem(name: "id",
                                 value: chunk.joined(separator: ",")),
                    URLQueryItem(name: "country", value: region),
                ]
                guard let url = comps.url,
                      let data = await catalogData(url),
                      let obj = (try? JSONSerialization
                        .jsonObject(with: data)) as? [String: Any],
                      let results = obj["results"]
                        as? [[String: Any]]
                else { continue }
                for r in results {
                    guard let trackId = (r["trackId"] as? NSNumber)?
                            .stringValue,
                          let art = r["artworkUrl100"] as? String,
                          !art.isEmpty else { continue }
                    out[trackId] = art.replacingOccurrences(
                        of: "100x100", with: "600x600")
                }
            }
        }
        return out
    }

    /// 没编号时去 Apple 目录严格认同一首拿封面，
    /// 账号地区查不到换港/台/美（大陆区目录是空的）。
    static func catalogMatch(title: String, artist: String,
                             durationMs: Int) async -> Song? {
        let primary = artist.components(separatedBy: "/").first?
            .trimmingCharacters(in: .whitespaces) ?? artist
        for region in await coverRegions() {
            for term in ["\(title) \(primary)",
                         "\(primary) \(title)", title]
            where !term.trimmingCharacters(
                in: .whitespaces).isEmpty {
                let hits = await searchRegion(term, region: region)
                if let hit = strictMatch(
                    hits, title: title, artist: artist,
                    durationMs: durationMs), !hit.cover.isEmpty {
                    return hit
                }
            }
        }
        return nil
    }

    /// 一批 Apple 歌封面补齐：有编号的批量查目录换成
    /// 真封面地址；没封面的按歌名+歌手去重后严格认
    /// 同一首补（同专辑多首只搜一次）。资料库记号
    /// 抽不到图的，界面那层还会再补，这里先把
    /// 能批量拿到的全拿齐，打开歌单就不灰一片。
    static func fillCovers(_ songs: [Song]) async -> [Song] {
        guard songs.contains(where: { $0.source == "apple" })
        else { return songs }
        var out = songs
        let byId = await catalogCovers(storeIds: out.compactMap {
            $0.source == "apple" ? $0.remoteId : nil
        })
        for i in out.indices where out[i].source == "apple" {
            if let cover = byId[out[i].remoteId],
               !cover.isEmpty {
                out[i].cover = cover
            }
        }
        // 还没封面的：同一首歌名+歌手只搜一次，
        // 最多搜 60 组，剩下的滑到哪行界面补哪行，
        // 不为补封面把打开歌单拖住
        var groups: [String: [Int]] = [:]
        for i in out.indices
        where out[i].source == "apple" && out[i].cover.isEmpty {
            let key = hans(out[i].title).lowercased() + "|"
                + hans(out[i].artist).lowercased()
            groups[key, default: []].append(i)
        }
        let keys = Array(groups.keys.prefix(60))
        guard !keys.isEmpty else { return out }
        let found = await withTaskGroup(
            of: (String, String).self) { group in
            var running = 0
            var next = 0
            var acc: [String: String] = [:]
            while next < keys.count || running > 0 {
                while running < 4, next < keys.count {
                    let key = keys[next]
                    next += 1
                    running += 1
                    let sample = out[groups[key]!.first!]
                    group.addTask {
                        let hit = await catalogMatch(
                            title: sample.title,
                            artist: sample.artist,
                            durationMs: sample.durationMs)
                        return (key, hit?.cover ?? "")
                    }
                }
                if let pair = await group.next() {
                    running -= 1
                    if !pair.1.isEmpty { acc[pair.0] = pair.1 }
                }
            }
            return acc
        }
        for (key, cover) in found {
            for i in groups[key] ?? [] { out[i].cover = cover }
        }
        return out
    }

    static func searchHome() async -> (String, [Song], [Song]) {
        let region = (await storefront() ?? "US").lowercased()
        let address = "https://itunes.apple.com/\(region)/rss/topsongs/limit=25/json"
        guard let url = URL(string: address),
              let data = await catalogData(url),
              let obj = (try? JSONSerialization.jsonObject(with: data))
                as? [String: Any],
              let feed = obj["feed"] as? [String: Any],
              let entries = feed["entry"] as? [[String: Any]]
        else { return ("", [], []) }
        func label(_ v: Any?) -> String {
            (v as? [String: Any])?["label"] as? String ?? ""
        }
        var songs: [Song] = []
        for e in entries {
            let id = ((e["id"] as? [String: Any])?["attributes"]
                as? [String: Any])?["im:id"] as? String ?? ""
            let title = label(e["im:name"])
            guard !id.isEmpty, !title.isEmpty else { continue }
            let images = e["im:image"] as? [[String: Any]] ?? []
            let cover = (images.last?["label"] as? String ?? "")
                .replacingOccurrences(of: "55x55", with: "600x600")
                .replacingOccurrences(of: "60x60", with: "600x600")
                .replacingOccurrences(of: "170x170", with: "600x600")
            songs.append(Song(key: "apple:\(id)", title: title,
                              artist: label(e["im:artist"]),
                              durationMs: 0, cover: cover,
                              source: "apple", remoteId: id,
                              mediaMid: region.uppercased()))
        }
        return ("Apple Music · 热门歌曲", songs, songs)
    }

    /// Apple 首页推荐同步：免费自签这条路拿不到 Apple
    /// 官方个性化推荐（那要 MusicKit），就按她资料库
    /// 常听歌手出歌（播放次数/评分算口味，每天轮换一批），
    /// 再用 Apple 热门歌曲补满。切到 Apple 主页就换这份。
    /// 每日一批 30 首；下拉刷新/滑到底再拿下一批 30，
    /// excluding 是已经摆着的，不重复。池子够大，
    /// 一直刷一直有（资料库常听 + 热门 + 常听艺人目录歌）。
    static func homeRecommend(excluding: Set<String> = [],
                              limit: Int = 30) async -> [Song] {
        var personal: [Song] = []
        if authorizationStatus() == .authorized {
            let items = (MPMediaQuery.songs().items ?? [])
                .filter { !($0.title ?? "").isEmpty }
            // 歌手名繁简转换每首只算一次：以前排序
            // 比较里反复转，资料库歌多时排一次序
            // 就能卡很久
            var artistScore: [String: Int] = [:]
            var artistKey: [UInt64: String] = [:]
            for item in items {
                let artist = hans(item.artist ?? "")
                    .lowercased()
                artistKey[item.persistentID] = artist
                artistScore[artist, default: 0]
                    += item.playCount + item.rating * 3
            }
            let ranked = items.sorted {
                let a = artistScore[artistKey[$0.persistentID]
                    ?? ""] ?? 0
                let b = artistScore[artistKey[$1.persistentID]
                    ?? ""] ?? 0
                if a != b { return a > b }
                if $0.playCount != $1.playCount {
                    return $0.playCount > $1.playCount
                }
                return ($0.lastPlayedDate ?? .distantPast)
                    > ($1.lastPlayedDate ?? .distantPast)
            }
            // 常听池里每天轮换起点，不天天同一批
            let pool = Array(ranked.prefix(300))
            if !pool.isEmpty {
                let day = Calendar.current.ordinality(
                    of: .day, in: .year, for: Date()) ?? 0
                // 每天换起点；同一天刷下一批接着往后走
                let start = (day + excluding.count)
                    % pool.count
                let rotated = Array(pool[start...])
                    + Array(pool[..<start])
                var perArtist: [String: Int] = [:]
                for item in rotated {
                    let artist = hans(item.artist ?? "")
                        .lowercased()
                    guard (perArtist[artist] ?? 0) < 4 else { continue }
                    let candidate = song(from: item)
                    guard !excluding.contains(candidate.key)
                    else { continue }
                    perArtist[artist, default: 0] += 1
                    personal.append(candidate)
                    if personal.count >= limit { break }
                }
            }
        }
        let chart = await searchHome().1
        // 主页卡封面先补齐再摆：资料库记号抽不到图
        // 主页就灰卡，按编号批量查目录换真封面
        let filledPersonal = await fillCovers(personal)
        var seen: Set<String> = []
        var out: [Song] = []
        for song in filledPersonal + chart {
            let key = API.cleanTitlePublic(hans(song.title))
                + "|" + hans(song.artist).lowercased()
            guard !excluding.contains(song.key),
                  seen.insert(key).inserted else { continue }
            out.append(song)
            if out.count >= limit { break }
        }
        // 还不够 30：常听艺人目录热门歌补，一直刷一直有
        if out.count < limit {
            let region = await catalogRegion()
            for artist in topArtists(liked: [],
                                     recommend: out).prefix(4) {
                let search = await catalogGet(
                    "/v1/catalog/\(region)/search?term="
                    + encTerm(artist)
                    + "&types=songs&limit=25&platform=web")
                let items = ((search?["results"]
                    as? [String: Any])?["songs"]
                    as? [String: Any])?["data"]
                    as? [[String: Any]] ?? []
                for item in items {
                    guard let song = catalogSong(item),
                          !excluding.contains(song.key)
                    else { continue }
                    let key = API.cleanTitlePublic(
                        hans(song.title)) + "|"
                        + hans(song.artist).lowercased()
                    guard seen.insert(key).inserted else { continue }
                    out.append(song)
                    if out.count >= limit { break }
                }
                if out.count >= limit { break }
            }
        }
        return out
    }

    // MARK: Apple 真卡（照她视频：电台/艺人/精选集/专辑/官方歌单）
    //
    // 内容全是真数据：艺人图、艺人热门歌、专辑曲目、
    // 官方歌单曲目走 Apple 目录（amp-api，账号地区）；
    // 你的精选集/你的电台走她资料库常听+我喜欢。
    // 官方个性化卡（她账号那张精选集/电台本体）要
    // MusicKit 付费权限+用户令牌，免费自签拿不到，
    // 这里用她真资料库按同样子做，不冒充官方那张。

    struct HomeCard: Identifiable {
        var id: String
        var kind: String  // station/artist/favorites/album/playlist
        var eyebrow: String
        var title: String
        var subtitle: String
        var cover: String
        var mainArt: String
        var smallArts: [String]
        var bgHex: String
        var detail: String
        var songs: [Song]
        var numbered: Bool
    }

    private static func artworkURL(_ attrs: [String: Any],
                                   size: Int = 600) -> String {
        let art = attrs["artwork"] as? [String: Any] ?? [:]
        let url = art["url"] as? String ?? ""
        return url.replacingOccurrences(of: "{w}", with: "\(size)")
            .replacingOccurrences(of: "{h}", with: "\(size)")
    }

    private static func catalogSong(_ item: [String: Any]) -> Song? {
        let attrs = item["attributes"] as? [String: Any] ?? [:]
        guard let id = item["id"] as? String, !id.isEmpty,
              let title = attrs["name"] as? String, !title.isEmpty
        else { return nil }
        return Song(key: "apple:\(id)", title: title,
                    artist: attrs["artistName"] as? String ?? "",
                    durationMs: (attrs["durationInMillis"]
                        as? NSNumber)?.intValue ?? 0,
                    cover: artworkURL(attrs), source: "apple",
                    remoteId: id)
    }

    private static func catalogRegion() async -> String {
        let code = (await storefront() ?? "cn").lowercased()
        return code.isEmpty ? "cn" : code
    }

    private static func catalogGet(_ path: String) async
        -> [String: Any]? {
        guard let token = await API.appleWebToken() else {
            return nil
        }
        return await API.appleGet(
            "https://amp-api.music.apple.com" + path, token: token)
    }

    private static func encTerm(_ s: String) -> String {
        s.addingPercentEncoding(
            withAllowedCharacters: .urlQueryAllowed) ?? s
    }

    /// 常听歌手：资料库播放次数/评分 + 我喜欢/推荐出现次数
    private static func topArtists(liked: [Song],
                                   recommend: [Song]) -> [String] {
        var score: [String: Int] = [:]
        if authorizationStatus() == .authorized {
            for item in MPMediaQuery.songs().items ?? [] {
                let artist = hans(item.artist ?? "")
                    .components(separatedBy: "/").first?
                    .trimmingCharacters(in: .whitespaces) ?? ""
                guard !artist.isEmpty else { continue }
                score[artist, default: 0]
                    += item.playCount + item.rating * 3 + 1
            }
        }
        for song in liked + recommend {
            let artist = hans(song.artist)
                .components(separatedBy: "/").first?
                .trimmingCharacters(in: .whitespaces) ?? ""
            guard !artist.isEmpty else { continue }
            score[artist, default: 0] += 2
        }
        return score.sorted {
            $0.value != $1.value ? $0.value > $1.value
                : $0.key < $1.key
        }.map(\.key)
    }

    static func homeCards(liked: [Song],
                          recommend: [Song]) async -> [HomeCard] {
        let region = await catalogRegion()
        let artists = topArtists(liked: liked, recommend: recommend)
        // 自己的歌池：我喜欢 + 推荐里的 Apple 歌，去重
        var seenPool = Set<String>()
        let pool = (liked + recommend).filter {
            $0.source == "apple" && seenPool.insert($0.key).inserted
        }
        var cards: [HomeCard] = []

        // 你的电台：红橙箭头卡，播常听池打乱
        if pool.count >= 8 {
            cards.append(HomeCard(
                id: "station", kind: "station",
                eyebrow: "专属电台", title: "你的电台",
                subtitle: artists.prefix(3).joined(separator: "、"),
                cover: "", mainArt: "", smallArts: [],
                bgHex: "e8253c",
                detail: "根据你常听的艺人和歌曲为你播放。",
                songs: Array(pool.shuffled().prefix(50)),
                numbered: false))
        }

        // 艺人卡：大圆艺人图 + 两个小圆，热门歌真曲目
        var artistArts: [String] = []
        var albumCard: HomeCard? = nil
        for artist in artists.prefix(3) {
            guard cards.filter({ $0.kind == "artist" }).count < 2
            else { break }
            let search = await catalogGet(
                "/v1/catalog/\(region)/search?term="
                + encTerm(artist)
                + "&types=artists,songs&limit=25&platform=web")
            let results = search?["results"] as? [String: Any] ?? [:]
            let artistItems = (results["artists"]
                as? [String: Any])?["data"] as? [[String: Any]] ?? []
            guard let artistItem = artistItems.first(where: {
                let name = ($0["attributes"] as? [String: Any])?["name"]
                    as? String ?? ""
                return hans(name).lowercased()
                    == hans(artist).lowercased()
            }) ?? artistItems.first,
                  let artistId = artistItem["id"] as? String
            else { continue }
            let aAttrs = artistItem["attributes"]
                as? [String: Any] ?? [:]
            let mainArt = artworkURL(aAttrs)
            if !mainArt.isEmpty { artistArts.append(mainArt) }
            // 热门歌：艺人页 top-songs 在前，搜索结果补满
            var songs: [Song] = []
            var seen = Set<String>()
            let view = await catalogGet(
                "/v1/catalog/\(region)/artists/\(artistId)"
                + "?views=top-songs,latest-release,featured-albums"
                + "&platform=web")
            let views = ((view?["data"] as? [[String: Any]])?.first?["views"]
                as? [String: Any]) ?? [:]
            let topItems = (views["top-songs"] as? [String: Any])?["data"]
                as? [[String: Any]] ?? []
            for item in topItems {
                if let song = catalogSong(item),
                   seen.insert(song.key).inserted {
                    songs.append(song)
                }
            }
            let songItems = (results["songs"] as? [String: Any])?["data"]
                as? [[String: Any]] ?? []
            for item in songItems {
                guard let song = catalogSong(item),
                      hans(song.artist).lowercased()
                        .contains(hans(artist).lowercased()),
                      seen.insert(song.key).inserted else { continue }
                songs.append(song)
                if songs.count >= 25 { break }
            }
            // 别一首凑：热门歌够 8 首才摆艺人卡
            if songs.count >= 8, !mainArt.isEmpty {
                let bg = (aAttrs["artwork"] as? [String: Any])?["bgColor"]
                    as? String ?? "1c2a6b"
                cards.append(HomeCard(
                    id: "artist:\(artistId)", kind: "artist",
                    eyebrow: "\(artist)参与的作品",
                    title: "\(artist)与类似艺人",
                    subtitle: songs.prefix(3).map(\.title)
                        .joined(separator: "、"),
                    cover: mainArt, mainArt: mainArt,
                    smallArts: [], bgHex: bg,
                    detail: "", songs: songs, numbered: false))
            }
            // 专辑卡：这位艺人最新发布/代表专辑，真曲目
            if albumCard == nil {
                let albumItems = (views["latest-release"]
                    as? [String: Any])?["data"] as? [[String: Any]]
                    ?? (views["featured-albums"] as? [String: Any])?["data"]
                        as? [[String: Any]] ?? []
                if let album = albumItems.first,
                   let albumId = album["id"] as? String {
                    let detail = await catalogGet(
                        "/v1/catalog/\(region)/albums/\(albumId)"
                        + "?include=tracks&platform=web")
                    let data = (detail?["data"]
                        as? [[String: Any]])?.first
                    let attrs = data?["attributes"]
                        as? [String: Any] ?? [:]
                    let trackItems = (((data?["relationships"]
                        as? [String: Any])?["tracks"]
                        as? [String: Any])?["data"]
                        as? [[String: Any]]) ?? []
                    let tracks = trackItems.compactMap(catalogSong)
                    // 单曲专辑一首不凑大卡
                    if tracks.count >= 3 {
                        let year = (attrs["releaseDate"] as? String ?? "")
                            .prefix(4)
                        let genre = (attrs["genreNames"] as? [String])?
                            .first ?? ""
                        albumCard = HomeCard(
                            id: "album:\(albumId)", kind: "album",
                            eyebrow: artist,
                            title: attrs["name"] as? String ?? "",
                            subtitle: [genre, String(year)]
                                .filter { !$0.isEmpty }
                                .joined(separator: " · "),
                            cover: artworkURL(attrs),
                            mainArt: artworkURL(attrs),
                            smallArts: [], bgHex: "222222",
                            detail: (attrs["editorialNotes"]
                                as? [String: Any])?["short"]
                                as? String ?? "",
                            songs: tracks, numbered: true)
                    }
                }
            }
        }
        // 艺人卡小圆：其他常听艺人的真图
        for i in cards.indices where cards[i].kind == "artist" {
            cards[i].smallArts = artistArts.filter {
                $0 != cards[i].mainArt
            }.prefix(2).map { $0 }
        }
        if let albumCard {
            // 专辑卡摆电台后面，照视频顺序
            cards.insert(albumCard, at: min(1, cards.count))
        }

        // 你的精选集：紫卡，底下常听艺人名单
        if pool.count >= 8 {
            cards.append(HomeCard(
                id: "favorites", kind: "favorites",
                eyebrow: "专属精选", title: "你的精选集",
                subtitle: artists.prefix(6)
                    .joined(separator: "、"),
                cover: "", mainArt: "", smallArts: [],
                bgHex: "5b2ee5",
                detail: "为你量身打造的歌单，听得越多，"
                    + "Apple Music 推荐的音乐就越符合你的口味。",
                songs: Array(pool.prefix(50)), numbered: false))
        }

        // 官方歌单卡：Apple 目录热门歌单排行真歌单
        let charts = await catalogGet(
            "/v1/catalog/\(region)/charts?types=playlists"
            + "&limit=5&platform=web")
        let chartList = (charts?["results"] as? [String: Any])?["playlists"]
            as? [[String: Any]] ?? []
        let playlistItems = chartList.first?["data"]
            as? [[String: Any]] ?? []
        for item in playlistItems.prefix(2) {
            guard let pid = item["id"] as? String else { continue }
            let attrs = item["attributes"] as? [String: Any] ?? [:]
            let tracksData = await catalogGet(
                "/v1/catalog/\(region)/playlists/\(pid)/tracks"
                + "?limit=50&platform=web")
            let tracks = (tracksData?["data"] as? [[String: Any]] ?? [])
                .compactMap(catalogSong)
            guard tracks.count >= 8 else { continue }
            cards.append(HomeCard(
                id: "playlist:\(pid)", kind: "playlist",
                eyebrow: "Apple Music",
                title: attrs["name"] as? String ?? "",
                subtitle: (attrs["curatorName"] as? String)
                    ?? "Apple Music",
                cover: artworkURL(attrs),
                mainArt: artworkURL(attrs), smallArts: [],
                bgHex: "1a7a3c",
                detail: (attrs["description"] as? [String: Any])?["standard"]
                    as? String ?? "",
                songs: tracks, numbered: false))
            break
        }
        return cards
    }

    // MARK: 歌单同步（读资料库歌单）

    private static func stableId(_ text: String) -> Int64 {
        var hash: UInt64 = 1469598103934665603
        for b in text.utf8 {
            hash ^= UInt64(b)
            hash = hash &* 1099511628211
        }
        return Int64(hash & 0x3FFF_FFFF_FFFF_FFFF)
    }

    // MARK: 资料库封面（歌单/歌曲/头像都抓）

    /// 资料库封面没有网址：图存进封面缓存，cover 字段记
    /// apple-cover://album/<专辑编号>（没专辑编号记
    /// item/<歌曲编号>），界面读图时先查本地缓存、没有
    /// 再从资料库抽图存下。同一张专辑只存一份，
    /// 不每首各存一份撑爆封面缓存。
    static func coverRef(for item: MPMediaItem) -> String {
        guard item.artwork != nil else { return "" }
        let albumId = (item.value(
            forProperty: MPMediaItemPropertyAlbumPersistentID)
            as? NSNumber)?.uint64Value ?? 0
        if albumId != 0 { return "apple-cover://album/\(albumId)" }
        return "apple-cover://item/\(item.persistentID)"
    }

    static func isLibraryCover(_ cover: String) -> Bool {
        cover.hasPrefix("apple-cover://")
    }

    /// 抽不到图的记号记下来：云端歌没下载时每行
    /// 都查一遍资料库又慢又灰，记下失败直接走
    /// Apple 目录补封面，十分钟后再试（下载了能恢复）。
    private static var coverFailAt: [String: Date] = [:]
    private static let coverFailLock = NSLock()

    /// 按记号从资料库抽封面图存进封面缓存，返回图数据。
    /// 本地已有直接用本地，不重抽（缓存了别动）。
    static func libraryCoverData(ref: String) -> Data? {
        guard isLibraryCover(ref) else { return nil }
        let key = "cover:" + ref
        if let data = DiskCache.cover.data(for: key) { return data }
        coverFailLock.lock()
        let failedAt = coverFailAt[ref]
        coverFailLock.unlock()
        if let failedAt,
           Date().timeIntervalSince(failedAt) < 600 {
            return nil
        }
        func fail() -> Data? {
            coverFailLock.lock()
            coverFailAt[ref] = Date()
            coverFailLock.unlock()
            return nil
        }
        guard authorizationStatus() == .authorized else {
            return fail()
        }
        let parts = ref.dropFirst("apple-cover://".count)
            .split(separator: "/")
        guard parts.count == 2, let pid = UInt64(parts[1])
        else { return fail() }
        let query = MPMediaQuery.songs()
        query.addFilterPredicate(MPMediaPropertyPredicate(
            value: NSNumber(value: pid),
            forProperty: parts[0] == "album"
                ? MPMediaItemPropertyAlbumPersistentID
                : MPMediaItemPropertyPersistentID))
        // 同专辑多首挨个试，600 抽不到换原图尺寸/300，
        // 一首抽不到不代表整张专辑都抽不到
        for item in (query.items ?? [])
        where item.artwork != nil {
            guard let artwork = item.artwork else { continue }
            for size in [CGSize(width: 600, height: 600),
                         artwork.bounds.size,
                         CGSize(width: 300, height: 300)]
            where size.width > 0 && size.height > 0 {
                if let image = artwork.image(at: size),
                   let jpg = image.jpegData(
                       compressionQuality: 0.9) {
                    DiskCache.cover.store(data: jpg, for: key)
                    coverFailLock.lock()
                    coverFailAt[ref] = nil
                    coverFailLock.unlock()
                    return jpg
                }
            }
        }
        return fail()
    }

    /// 切到 Apple 马上同步：所有歌单里歌曲的封面后台
    /// 全抓一遍存本地（同专辑一份、已有跳过），之后
    /// 列表/播放页/断网都直接读本地。低优先级慢慢抓，
    /// 不抢滑动和播放；眼前要看的格子不等它，
    /// 界面自己先抽（libraryCoverData）。
    private static var coverSyncing = false
    private static let coverSyncLock = NSLock()
    static func syncAllCovers() {
        coverSyncLock.lock()
        if coverSyncing { coverSyncLock.unlock(); return }
        coverSyncing = true
        coverSyncLock.unlock()
        Task.detached(priority: .utility) {
            defer {
                coverSyncLock.lock()
                coverSyncing = false
                coverSyncLock.unlock()
            }
            guard authorizationStatus() == .authorized else { return }
            let collections = MPMediaQuery.playlists()
                .collections ?? []
            // 先按编号批量查目录封面下载存本地：
            // 云端歌资料库抽不到图，目录这份才是真图，
            // 存下后列表/播放页/断网都直接读本地
            let storeIds = collections.flatMap { $0.items }
                .map(\.playbackStoreID)
                .filter { !$0.isEmpty }
            let byId = await catalogCovers(storeIds: storeIds)
            var seenURL: Set<String> = []
            var downloaded = 0
            for cover in byId.values
            where seenURL.insert(cover).inserted {
                let key = "cover:" + cover
                if DiskCache.cover.peekURL(for: key) != nil {
                    continue
                }
                guard let url = URL(string: cover),
                      let raw = await catalogData(url),
                      !raw.isEmpty else { continue }
                DiskCache.cover.store(data: raw, for: key)
                downloaded += 1
                if downloaded % 20 == 0 {
                    try? await Task.sleep(
                        nanoseconds: 200_000_000)
                }
            }
            // 没编号/目录查不到的，再从资料库抽
            var seen: Set<String> = []
            var done = 0
            for collection in collections {
                for item in collection.items {
                    let ref = coverRef(for: item)
                    guard !ref.isEmpty,
                          seen.insert(ref).inserted else { continue }
                    if DiskCache.cover.peekURL(
                        for: "cover:" + ref) != nil { continue }
                    _ = libraryCoverData(ref: ref)
                    done += 1
                    if done % 20 == 0 {
                        try? await Task.sleep(
                            nanoseconds: 200_000_000)
                    }
                }
            }
        }
    }

    /// 歌单封面真抓到才算：资料库歌曲有 artwork 对象
    /// 不等于图抽得出来（云端歌没下载时抽出来是空），
    /// 以前只记记号，界面抽不到就一直空着。
    /// 先验资料库真图，抽不到就去 Apple 目录严格认
    /// 歌单里同一首拿它的封面（还是 Apple 自己的封面）。
    private static func playlistCover(
        items: [MPMediaItem],
        byId: [String: String]) async -> String {
        // 先用批量按编号查到的目录封面：第一首有图的
        // 就用它，不抽资料库、不搜歌
        for item in items.prefix(12) {
            if let cover = byId[item.playbackStoreID],
               !cover.isEmpty {
                return cover
            }
        }
        for item in items.prefix(8) {
            let ref = coverRef(for: item)
            if !ref.isEmpty, libraryCoverData(ref: ref) != nil {
                return ref
            }
        }
        // 还没有就去 Apple 目录严格认同一首，
        // 换港/台/美查，不只查账号地区（大陆区是空的）
        for item in items.prefix(5) {
            guard let title = item.title, !title.isEmpty,
                  let hit = await catalogMatch(
                    title: title, artist: item.artist ?? "",
                    durationMs: Int(item.playbackDuration * 1000)),
                  !hit.cover.isEmpty else { continue }
            return hit.cover
        }
        return ""
    }

    /// 资料库授权和 Apple Music 授权是两回事：
    /// 只认后者时歌单查询会回空，主页我喜欢 0 首。
    private static func mediaAuthorized() async -> Bool {
        switch MPMediaLibrary.authorizationStatus() {
        case .authorized:
            return true
        case .notDetermined:
            let status: MPMediaLibraryAuthorizationStatus =
                await callbackTimeout(
                    seconds: 15,
                    fallback: MPMediaLibrary.authorizationStatus()) {
                    done in
                    MPMediaLibrary.requestAuthorization { done($0) }
                }
            return status == .authorized
        default:
            return authorizationStatus() == .authorized
        }
    }

    static func playlists(account: MusicAccount) async -> [PlaylistInfo] {
        guard await mediaAuthorized() else { return [] }
        let collections = MPMediaQuery.playlists().collections ?? []
        var bases: [(Int, PlaylistInfo, [MPMediaItem])] =
            collections.enumerated().compactMap { index, collection in
                guard let playlist = collection as? MPMediaPlaylist,
                      let name = playlist.name, !name.isEmpty
                else { return nil }
                let remoteId = String(playlist.persistentID)
                let liked = name.contains("最爱")
                    || name.contains("喜欢")
                    || name.contains("喜爱")
                    || name.contains("红心")
                    || name.lowercased().contains("favorite")
                    || name.lowercased().contains("loved")
                let info = PlaylistInfo(
                    id: stableId("apple:" + remoteId), name: name,
                    cover: "", count: collection.count, liked: liked,
                    source: "apple", remoteId: remoteId,
                    accountId: account.id, subtitle: "Apple Music")
                return (index, info, collection.items)
            }
        // 没有「最爱」歌单时，用资料库里评过分的歌
        // 合成我喜欢，主页不摆 0 首
        if !bases.contains(where: { $0.1.liked }) {
            let rated = (MPMediaQuery.songs().items ?? [])
                .filter { $0.rating > 0 }
            if !rated.isEmpty {
                let info = PlaylistInfo(
                    id: stableId("apple:liked"),
                    name: "我喜欢的音乐", cover: "",
                    count: rated.count, liked: true,
                    source: "apple", remoteId: "apple-liked",
                    accountId: account.id,
                    subtitle: "Apple Music")
                bases.insert((-1, info, rated), at: 0)
            }
        }
        // 所有歌单前几首的编号一次批量查目录封面，
        // 切到 Apple 歌单封面马上出，不一单搜一遍
        let byId = await catalogCovers(storeIds: bases.flatMap {
            $0.2.prefix(12).map(\.playbackStoreID)
        })
        // 每个歌单封面并行抓，切到 Apple 马上有图，
        // 不一个歌单一个歌单排队等
        return await withTaskGroup(
            of: (Int, PlaylistInfo).self) { group in
            for (index, info, items) in bases {
                group.addTask {
                    var info = info
                    info.cover = await playlistCover(
                        items: items, byId: byId)
                    return (index, info)
                }
            }
            var out: [(Int, PlaylistInfo)] = []
            for await pair in group { out.append(pair) }
            return out.sorted { $0.0 < $1.0 }.map(\.1)
        }
    }

    static func playlistSongs(playlist: PlaylistInfo) async -> [Song] {
        guard await mediaAuthorized(),
              let remoteId = playlist.remoteId else { return [] }
        if remoteId == "apple-liked" {
            let rated = (MPMediaQuery.songs().items ?? [])
                .filter { $0.rating > 0 }
            return await fillCovers(rated.map { song(from: $0) })
        }
        guard let pid = UInt64(remoteId) else { return [] }
        let collections = MPMediaQuery.playlists().collections ?? []
        guard let found = collections.first(where: {
            ($0 as? MPMediaPlaylist)?.persistentID == pid
        }) else { return [] }
        // 歌单内封面先批量补齐再摆：云端歌资料库
        // 抽不到图，只记记号打开就是全灰
        return await fillCovers(found.items.map { song(from: $0) })
    }

    static func song(from item: MPMediaItem) -> Song {
        let storeId = item.playbackStoreID
        let remoteId = storeId.isEmpty
            ? "lib:\(item.persistentID)" : storeId
        return Song(key: "apple:\(remoteId)",
                    title: item.title ?? "",
                    artist: item.artist ?? "",
                    durationMs: Int(item.playbackDuration * 1000),
                    // 歌曲封面也抓：资料库这首自己的封面
                    cover: coverRef(for: item),
                    source: "apple", remoteId: remoteId)
    }

    /// 资料库全量扫描放后台：播放页在主线程扫
    /// 整个资料库，歌多就整页卡住
    static func libraryMatchAsync(title: String,
                                  artist: String) async
        -> MPMediaItem? {
        await Task.detached(priority: .userInitiated) {
            libraryMatch(title: title, artist: artist)
        }.value
    }

    /// 资料库里严格同一首（歌名+歌手，繁简都认）
    static func libraryMatch(title: String,
                             artist: String) -> MPMediaItem? {
        guard authorizationStatus() == .authorized else { return nil }
        let wantTitle = API.cleanTitlePublic(hans(title))
        let mine = Set(API.artistTokens(hans(artist)))
        let items = MPMediaQuery.songs().items ?? []
        return items.first { item in
            guard API.cleanTitlePublic(hans(item.title ?? ""))
                    == wantTitle else { return false }
            let theirs = Set(API.artistTokens(hans(item.artist ?? "")))
            return !mine.intersection(theirs).isEmpty
        }
    }

    static func libraryItem(persistentID: UInt64) -> MPMediaItem? {
        guard authorizationStatus() == .authorized else { return nil }
        let query = MPMediaQuery.songs()
        query.addFilterPredicate(MPMediaPropertyPredicate(
            value: NSNumber(value: persistentID),
            forProperty: MPMediaItemPropertyPersistentID))
        return query.items?.first
    }
}


// MARK: Spotify（网页登录 sp_dc，歌单/喜欢/搜索/收藏）

/// Spotify 没有公开整首播放地址：登录后同步歌单、
/// 我喜欢、搜索、收藏写回；播放按严格同歌去其他
/// 已选源找同一首原唱，不拿 30 秒试听冒充整首。
/// 登录走官方网页，凭证 sp_dc 只存本机 Keychain，
/// 换来的 access token 只放内存、过期自动重换。
enum SpotifyDirect {
    private static let ua =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
        + "AppleWebKit/537.36 (KHTML, like Gecko) "
        + "Chrome/134.0.0.0 Safari/537.36"
    private static var tokenCache: [String: (String, Date)] = [:]
    private static let tokenLock = NSLock()

    /// 换凭证的表单要严格编码：跳回地址里的 : 和 /
    /// 不编码，有些情况下服务器认不出、直接换不到。
    private static func strictForm(
        _ fields: [String: String]) -> Data {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return fields.map { key, value in
            let k = key.addingPercentEncoding(
                withAllowedCharacters: allowed) ?? key
            let v = value.addingPercentEncoding(
                withAllowedCharacters: allowed) ?? value
            return "\(k)=\(v)"
        }.joined(separator: "&").data(using: .utf8) ?? Data()
    }

    /// 授权登录（照 Apple 授权同步那套）：系统浏览器
    /// OAuth + PKCE，Google 不拦。拿到 refresh token
    /// 存 Keychain，access token 只放内存过期重换。
    /// 只回 access token 没回 refresh 时也先接住，
    /// 别把已经拿到的凭证扔掉报换不到。
    static func oauthCookies(code: String, verifier: String,
                             clientId: String,
                             redirect: String =
                                 "mofmusic://spotify-auth")
        async -> [String: String]? {
        for attempt in 0..<3 {
            if attempt > 0 {
                try? await Task.sleep(
                    nanoseconds: UInt64(attempt) * 1_500_000_000)
            }
            let r = await ProviderHTTP.json(
                "https://accounts.spotify.com/api/token",
                method: "POST",
                headers: ["Content-Type":
                    "application/x-www-form-urlencoded"],
                body: strictForm([
                    "grant_type": "authorization_code",
                    "code": code,
                    "redirect_uri": redirect,
                    "client_id": clientId,
                    "code_verifier": verifier]),
                timeout: 12)
            let status = r?.1?.statusCode ?? 0
            if let obj = r?.0 {
                var out: [String: String] = [
                    "sp_client_id": clientId]
                if let refresh = obj["refresh_token"]
                    as? String, !refresh.isEmpty {
                    out["sp_oauth_refresh"] = refresh
                }
                if let access = obj["access_token"]
                    as? String, !access.isEmpty {
                    out["sp_oauth_access"] = access
                    let expSec = PJSON.int64(
                        obj["expires_in"])
                    let exp = Date().timeIntervalSince1970
                        + Double(expSec > 240
                                 ? expSec - 120 : 1800)
                    out["sp_oauth_exp"] = String(Int(exp))
                }
                if out["sp_oauth_refresh"] != nil
                    || out["sp_oauth_access"] != nil {
                    return out
                }
            }
            // 限流或服务器临时出错才重试；code 本身
            // 不对时重试也没用，直接报换不到。
            guard status == 429 || status >= 500
                    || r == nil else { return nil }
        }
        return nil
    }

    private static func oauthToken(cookies: [String: String])
        async -> String? {
        guard let refresh = cookies["sp_oauth_refresh"],
              !refresh.isEmpty,
              let clientId = cookies["sp_client_id"],
              !clientId.isEmpty else { return nil }
        // refresh token 可能轮换，用最新那份
        let latest = UserDefaults.standard.string(
            forKey: "spotifyRefresh:" + String(refresh.prefix(16)))
        let useRefresh = (latest?.isEmpty == false)
            ? latest! : refresh
        tokenLock.lock()
        if let hit = tokenCache[useRefresh], hit.1 > Date() {
            tokenLock.unlock(); return hit.0
        }
        tokenLock.unlock()
        let r = await ProviderHTTP.json(
            "https://accounts.spotify.com/api/token",
            method: "POST",
            headers: ["Content-Type":
                "application/x-www-form-urlencoded"],
            body: strictForm([
                "grant_type": "refresh_token",
                "refresh_token": useRefresh,
                "client_id": clientId]),
            timeout: 12)
        guard let obj = r?.0,
              let value = obj["access_token"] as? String,
              !value.isEmpty else { return nil }
        if let rotated = obj["refresh_token"] as? String,
           !rotated.isEmpty, rotated != useRefresh {
            UserDefaults.standard.set(
                rotated,
                forKey: "spotifyRefresh:"
                    + String(refresh.prefix(16)))
        }
        let expSec = PJSON.int64(obj["expires_in"])
        let exp = Date().addingTimeInterval(
            expSec > 240 ? Double(expSec - 120) : 1800)
        tokenLock.lock(); tokenCache[useRefresh] = (value, exp)
        tokenLock.unlock()
        return value
    }

    private static func storedAccess(
        _ cookies: [String: String]) -> String? {
        guard let access = cookies["sp_oauth_access"],
              !access.isEmpty,
              let expText = cookies["sp_oauth_exp"],
              let exp = Double(expText),
              exp > Date().timeIntervalSince1970
        else { return nil }
        return access
    }

    private static func token(cookies: [String: String])
        async -> String? {
        if cookies["sp_oauth_refresh"] != nil {
            if let value = await oauthToken(cookies: cookies) {
                return value
            }
            // 刷新被限流时，没过期的那份先顶上，
            // 别一限流就整账号登不上。
            return storedAccess(cookies)
        }
        if cookies["sp_oauth_access"] != nil {
            return storedAccess(cookies)
        }
        guard let spdc = cookies["sp_dc"], !spdc.isEmpty
        else { return nil }
        tokenLock.lock()
        if let hit = tokenCache[spdc], hit.1 > Date() {
            tokenLock.unlock(); return hit.0
        }
        tokenLock.unlock()
        var parts = ["sp_dc=\(spdc)"]
        for name in ["sp_key", "sp_t"] {
            if let v = cookies[name], !v.isEmpty {
                parts.append("\(name)=\(v)")
            }
        }
        let cookie = parts.joined(separator: "; ")
        let headers = ["User-Agent": ua, "Cookie": cookie,
                       "Referer": "https://open.spotify.com/"]
        // 旧 get_access_token 已停用：现在要带网页播放器
        // 的时间码去 /api/token 换，少了就一直换不到，
        // 登录页就会报凭证失效。先问服务器时间对齐。
        var serverTime = Int(Date().timeIntervalSince1970)
        if let st = await ProviderHTTP.json(
            "https://open.spotify.com/api/server-time",
            headers: headers, timeout: 8)?.0 {
            let t = PJSON.int64(st["serverTime"])
            if t > 0 { serverTime = Int(t) }
        }
        let localTime = Int(Date().timeIntervalSince1970)
        for (ver, secret) in totpSecrets {
            let totp = totpCode(secret: secret, time: localTime)
            let totpServer = totpCode(secret: secret,
                                      time: serverTime)
            let r = await ProviderHTTP.json(
                "https://open.spotify.com/api/token"
                + "?reason=init&productType=web-player"
                + "&totp=\(totp)&totpServer=\(totpServer)"
                + "&totpVer=\(ver)",
                headers: headers, timeout: 10)
            guard let obj = r?.0,
                  obj["isAnonymous"] as? Bool != true,
                  let value = obj["accessToken"] as? String,
                  !value.isEmpty else { continue }
            let expMs = PJSON.int64(
                obj["accessTokenExpirationTimestampMs"])
            let exp = expMs > 0
                ? Date(timeIntervalSince1970:
                        Double(expMs) / 1000 - 120)
                : Date().addingTimeInterval(1800)
            tokenLock.lock(); tokenCache[spdc] = (value, exp)
            tokenLock.unlock()
            return value
        }
        return nil
    }

    /// 网页播放器时间码的密钥，最新版在前，轮换了
    /// 旧版会被服务器拒，自动试下一版。
    private static let totpSecrets: [(Int, String)] = [
        (61, ",7/*F(\"rLJ2oxaKL^f+E1xvP@N"),
        (60, "OmE{ZA.J^\":0FG\\Uz?[@WW"),
        (59, "{iOFn;4}<1PFYKPV?5{%u14]M>/V0hDH"),
    ]

    private static func totpCode(secret: String,
                                 time: Int) -> String {
        var key = ""
        for (i, scalar) in secret.unicodeScalars.enumerated() {
            key += String(Int(scalar.value) ^ (i % 33 + 9))
        }
        var counter = UInt64(max(0, time) / 30)
        var counterBytes = [UInt8](repeating: 0, count: 8)
        for i in stride(from: 7, through: 0, by: -1) {
            counterBytes[i] = UInt8(counter & 0xff)
            counter >>= 8
        }
        let mac = HMAC<Insecure.SHA1>.authenticationCode(
            for: Data(counterBytes),
            using: SymmetricKey(data: Data(key.utf8)))
        let bytes = [UInt8](mac)
        let offset = Int(bytes[bytes.count - 1] & 0x0f)
        let code = (Int(bytes[offset] & 0x7f) << 24)
            | (Int(bytes[offset + 1]) << 16)
            | (Int(bytes[offset + 2]) << 8)
            | Int(bytes[offset + 3])
        return String(format: "%06d", code % 1_000_000)
    }

    private static func api(_ path: String,
                            account: MusicAccount?,
                            method: String = "GET",
                            body: Data? = nil)
        async -> [String: Any]? {
        guard let account,
              let value = await token(cookies: account.cookies)
        else { return nil }
        var headers = ["Authorization": "Bearer \(value)",
                       "User-Agent": ua]
        if body != nil {
            headers["Content-Type"] = "application/json"
        }
        var refreshed = false
        var waitSeconds: UInt64 = 0
        for attempt in 0..<4 {
            if waitSeconds > 0 {
                try? await Task.sleep(
                    nanoseconds: waitSeconds
                        * 1_000_000_000)
                waitSeconds = 0
            }
            let r = await ProviderHTTP.json(
                "https://api.spotify.com/v1" + path,
                method: method, headers: headers, body: body,
                timeout: 12)
            let status = r?.1?.statusCode ?? 0
            if status == 401, !refreshed {
                // token 被提前作废：清缓存重换一次
                refreshed = true
                tokenLock.lock()
                if let spdc = account.cookies["sp_dc"] {
                    tokenCache[spdc] = nil
                }
                if let refresh =
                    account.cookies["sp_oauth_refresh"] {
                    tokenCache[refresh] = nil
                }
                tokenLock.unlock()
                guard let fresh = await token(
                    cookies: account.cookies)
                else { return nil }
                headers["Authorization"] = "Bearer \(fresh)"
                continue
            }
            // 这个登录入口很容易被限流：429 时等一下
            // 再试，别一次被限就报凭证失效。写操作
            // 不重试，免得重复收藏。
            if (status == 429
                || (status >= 500 && method == "GET")),
               attempt < 3 {
                waitSeconds = UInt64(attempt + 1) * 2
                continue
            }
            return r?.0
        }
        return nil
    }

    static func account(cookies: [String: String])
        async -> MusicAccount? {
        let keep = cookies.filter {
            ["sp_dc", "sp_key", "sp_t",
             "sp_oauth_refresh", "sp_oauth_access",
             "sp_oauth_exp",
             "sp_client_id"].contains($0.key)
        }
        guard keep["sp_dc"] != nil
                || keep["sp_oauth_refresh"] != nil
                || keep["sp_oauth_access"] != nil
        else { return nil }
        let probe = MusicAccount(
            id: "spotify:probe", platform: "spotify",
            userId: "", nickname: "", avatar: "", cookies: keep)
        guard let me = await api("/me", account: probe),
              !PJSON.str(me["id"]).isEmpty else { return nil }
        let uid = PJSON.str(me["id"])
        let images = PJSON.list(me["images"])
        return MusicAccount(
            id: "spotify:\(uid)", platform: "spotify",
            userId: uid,
            nickname: PJSON.str(me["display_name"]).isEmpty
                ? "Spotify" : PJSON.str(me["display_name"]),
            avatar: images.first.map { PJSON.str($0["url"]) } ?? "",
            cookies: keep)
    }

    private static func song(_ track: [String: Any]) -> Song? {
        let id = PJSON.str(track["id"])
        let title = PJSON.str(track["name"])
        guard !id.isEmpty, !title.isEmpty,
              track["is_local"] as? Bool != true else { return nil }
        let artists = PJSON.list(track["artists"])
            .map { PJSON.str($0["name"]) }
            .filter { !$0.isEmpty }.joined(separator: " / ")
        let images = PJSON.list(PJSON.dict(track["album"])["images"])
        // images 大到小排，取中间那张够清晰又不拖列表
        let cover = images.count > 1
            ? PJSON.str(images[1]["url"])
            : (images.first.map { PJSON.str($0["url"]) } ?? "")
        return Song(key: "spotify:\(id)", title: title,
                    artist: artists,
                    durationMs: PJSON.int(track["duration_ms"]),
                    cover: cover, source: "spotify",
                    remoteId: id)
    }

    private static func tracks(_ items: [[String: Any]]) -> [Song] {
        items.compactMap { item in
            song(PJSON.dict(item["track"]).isEmpty
                 ? item : PJSON.dict(item["track"]))
        }
    }

    static func search(_ q: String, offset: Int,
                       account: MusicAccount?) async -> [Song] {
        guard let account else { return [] }
        let d = await api(
            "/search?type=track&limit=30&offset=\(offset)"
            + "&q=\(API.enc(q))", account: account)
        return tracks(PJSON.list(
            PJSON.dict(d?["tracks"])["items"]))
    }

    static func searchHome(account: MusicAccount?)
        async -> (String, [Song], [Song]) {
        guard let account else { return ("Spotify", [], []) }
        async let recent = api(
            "/me/player/recently-played?limit=30", account: account)
        async let top = api(
            "/me/top/tracks?limit=30&time_range=short_term",
            account: account)
        let (r, t) = await (recent, top)
        var seen = Set<String>()
        let recentSongs = tracks(PJSON.list(r?["items"]))
            .filter { seen.insert($0.key).inserted }
        let topSongs = tracks(PJSON.list(t?["items"]))
        return ("最近播放", recentSongs, topSongs)
    }

    static func playlists(account: MusicAccount)
        async -> [PlaylistInfo] {
        var out: [PlaylistInfo] = []
        // 我喜欢（Liked Songs）单独一份，排最前
        if let liked = await api("/me/tracks?limit=1",
                                 account: account) {
            let total = PJSON.int(liked["total"])
            let first = tracks(PJSON.list(liked["items"])).first
            out.append(PlaylistInfo(
                id: PUtil.stableId("spotify:liked"),
                name: "我喜欢的音乐", cover: first?.cover ?? "",
                count: total, liked: true, source: "spotify",
                remoteId: "spotify-liked",
                accountId: account.id, subtitle: "Spotify"))
        }
        var offset = 0
        while offset < 500 {
            guard let d = await api(
                "/me/playlists?limit=50&offset=\(offset)",
                account: account) else { break }
            let items = PJSON.list(d["items"])
            if items.isEmpty { break }
            for item in items {
                let rid = PJSON.str(item["id"])
                guard !rid.isEmpty else { continue }
                let images = PJSON.list(item["images"])
                out.append(PlaylistInfo(
                    id: PUtil.stableId("spotify:" + rid),
                    name: PJSON.str(item["name"]),
                    cover: images.first.map {
                        PJSON.str($0["url"]) } ?? "",
                    count: PJSON.int(
                        PJSON.dict(item["tracks"])["total"]),
                    liked: false, source: "spotify",
                    remoteId: rid, accountId: account.id,
                    subtitle: "Spotify"))
            }
            if items.count < 50 { break }
            offset += 50
        }
        return out
    }

    static func playlistSongs(account: MusicAccount,
                              playlist: PlaylistInfo)
        async -> [Song] {
        guard let rid = playlist.remoteId else { return [] }
        var out: [Song] = []
        var seen = Set<String>()
        var offset = 0
        while offset < 5000 {
            let path = rid == "spotify-liked"
                ? "/me/tracks?limit=50&offset=\(offset)"
                : "/playlists/\(rid)/tracks?limit=100"
                  + "&offset=\(offset)"
            guard let d = await api(path, account: account)
            else { break }
            let items = PJSON.list(d["items"])
            if items.isEmpty { break }
            for s in tracks(items)
            where seen.insert(s.key).inserted {
                out.append(s)
            }
            let page = rid == "spotify-liked" ? 50 : 100
            if items.count < page { break }
            offset += page
        }
        return out
    }

    static func setLiked(account: MusicAccount, song: Song,
                         liked: Bool) async -> Bool {
        guard !song.remoteId.isEmpty,
              let value = await token(cookies: account.cookies)
        else { return false }
        // 成功回 200 空体，看状态码不看字典
        let r = await ProviderHTTP.request(
            "https://api.spotify.com/v1/me/tracks"
            + "?ids=\(API.enc(song.remoteId))",
            method: liked ? "PUT" : "DELETE",
            headers: ["Authorization": "Bearer \(value)",
                      "User-Agent": ua],
            timeout: 10)
        return (r?.1?.statusCode ?? 0) / 100 == 2
    }
}

// MARK: 七平台统一入口（搜索/播放/歌词/歌单/收藏/登录）

enum ProviderAPI {
    static func search(_ source: String, _ q: String,
                       offset: Int) async -> [Song] {
        let account = AccountStore.account(for: source)
        switch source {
        case "kugou":
            return await KugouDirect.search(q, offset: offset, account: account)
        case "qishui":
            return await QishuiDirect.search(q, offset: offset, account: account)
        case "bodian":
            return await BodianDirect.search(q, offset: offset, account: account)
        case "apple":
            return await AppleDirect.search(q, offset: offset)
        case "spotify":
            return await SpotifyDirect.search(q, offset: offset,
                                              account: account)
        default:
            return []
        }
    }
    static func searchHome(_ source: String)
        async -> (String, [Song], [Song]) {
        let account = AccountStore.account(for: source)
        switch source {
        case "kugou":
            return await KugouDirect.searchHome(account: account)
        case "qishui":
            return await QishuiDirect.searchHome(account: account)
        case "bodian":
            return await BodianDirect.searchHome(account: account)
        case "apple":
            return await AppleDirect.searchHome()
        case "spotify":
            return await SpotifyDirect.searchHome(account: account)
        default:
            return ("", [], [])
        }
    }
    static func playURL(_ song: Song) async -> URL? {
        let account = AccountStore.account(for: song.source)
        switch song.source {
        case "kugou":
            return await KugouDirect.playURL(song: song, account: account)
        case "qishui":
            return await QishuiDirect.playURL(song: song, account: account)
        case "bodian":
            return await BodianDirect.playURL(song: song, account: account)
        default:
            return nil
        }
    }
    static func lyrics(_ song: Song) async -> [LyricLine] {
        switch song.source {
        case "kugou": return await KugouDirect.lyrics(song: song)
        case "qishui": return await QishuiDirect.lyrics(song: song)
        case "bodian": return await BodianDirect.lyrics(song: song)
        default: return []
        }
    }
    static func playlists(account: MusicAccount) async -> [PlaylistInfo] {
        switch account.platform {
        case "netease": return await NeteaseDirect.playlists(account: account)
        case "qq": return await QQDirect.playlists(account: account)
        case "kugou": return await KugouDirect.playlists(account: account)
        case "qishui": return await QishuiDirect.playlists(account: account)
        case "bodian": return await BodianDirect.playlists(account: account)
        case "apple": return await AppleDirect.playlists(account: account)
        case "spotify":
            return await SpotifyDirect.playlists(account: account)
        default: return []
        }
    }
    static func playlistSongs(account: MusicAccount,
                              playlist: PlaylistInfo) async -> [Song] {
        switch account.platform {
        case "netease":
            return await NeteaseDirect.playlistSongs(
                account: account, playlist: playlist)
        case "qq":
            return await QQDirect.playlistSongs(
                account: account, playlist: playlist)
        case "kugou":
            return await KugouDirect.playlistSongs(
                account: account, playlist: playlist)
        case "qishui":
            return await QishuiDirect.playlistSongs(
                account: account, playlist: playlist)
        case "bodian":
            return await BodianDirect.playlistSongs(
                account: account, playlist: playlist)
        case "apple":
            return await AppleDirect.playlistSongs(playlist: playlist)
        case "spotify":
            return await SpotifyDirect.playlistSongs(
                account: account, playlist: playlist)
        default:
            return []
        }
    }
    /// 收藏/取消收藏同步到歌曲所在平台（账号优先当前激活账号）
    static func setLiked(song: Song, liked: Bool) async -> Bool {
        guard let account = AccountStore.account(for: song.source)
        else { return false }
        switch song.source {
        case "netease":
            return await NeteaseDirect.setLiked(
                account: account, song: song, liked: liked)
        case "qq":
            return await QQDirect.setLiked(
                account: account, song: song, liked: liked)
        case "kugou":
            return await KugouDirect.setLiked(
                account: account, song: song, liked: liked)
        case "qishui":
            return await QishuiDirect.setLiked(
                account: account, song: song, liked: liked)
        case "bodian":
            return await BodianDirect.setLiked(
                account: account, song: song, liked: liked)
        case "spotify":
            return await SpotifyDirect.setLiked(
                account: account, song: song, liked: liked)
        default:
            return false
        }
    }
    /// 粘贴 Cookie 登录校验（校验通过才算登录成功）
    static func validate(platform: String,
                         cookies: [String: String]) async -> MusicAccount? {
        switch platform {
        case "netease": return await NeteaseDirect.account(cookies: cookies)
        case "qq": return await QQDirect.account(cookies: cookies)
        case "kugou": return await KugouDirect.account(cookies: cookies)
        case "qishui": return await QishuiDirect.account(cookies: cookies)
        case "bodian": return await BodianDirect.account(cookies: cookies)
        case "spotify":
            return await SpotifyDirect.account(cookies: cookies)
        default: return nil
        }
    }
    /// 各平台支持的登录方式（QQ 只网页扫码，网易云只网页登录）
    static func loginMethods(_ platform: String) -> [String] {
        switch platform {
        case "netease": return ["网页登录"]
        case "qq": return ["网页扫码"]
        case "kugou": return ["扫码登录", "短信登录", "Cookie 登录"]
        case "qishui": return ["扫码登录", "短信登录", "网页登录", "Cookie 登录"]
        case "bodian": return ["扫码登录", "Cookie 登录"]
        case "apple": return ["授权同步"]
        case "spotify": return ["网页登录"]
        default: return []
        }
    }
    static func qrStart(platform: String, method: String)
        async -> (key: String, url: String)? {
        switch (platform, method) {
        case ("netease", _):
            guard let key = await NeteaseDirect.qrKey() else { return nil }
            return (key, "https://music.163.com/login?codekey=\(key)")
        case ("qq", "微信扫码"): return await QQLogin.wechatStart()
        case ("qq", _): return await QQLogin.qqStart()
        case ("kugou", _): return await KugouDirect.qrStart()
        case ("qishui", _): return await QishuiDirect.qrStart()
        case ("bodian", _): return await BodianDirect.qrStart()
        default: return nil
        }
    }
    /// code: 0 等待 / 1 已扫 / 2 过期 / 3 成功 / 4 要安全验证
    static func qrPoll(platform: String, method: String, key: String)
        async -> (Int, MusicAccount?) {
        switch (platform, method) {
        case ("netease", _):
            let r = await NeteaseDirect.qrPoll(key: key)
            switch r.code {
            case 800: return (2, nil)
            case 802: return (1, nil)
            case 803:
                if let acc = await NeteaseDirect.account(cookies: r.cookies) {
                    return (3, acc)
                }
                return (2, nil)
            default: return (0, nil)
            }
        case ("qq", "微信扫码"): return await QQLogin.wechatPoll(key: key)
        case ("qq", _): return await QQLogin.qqPoll(key: key)
        case ("kugou", _): return await KugouDirect.qrPoll(key: key)
        case ("qishui", _): return await QishuiDirect.qrPoll(key: key)
        case ("bodian", _): return await BodianDirect.qrPoll(key: key)
        default: return (2, nil)
        }
    }
    static func smsSend(platform: String, phone: String) async -> Bool {
        switch platform {
        case "netease": return await NeteaseDirect.smsSend(phone: phone)
        case "kugou": return await KugouDirect.smsSend(phone: phone)
        case "qishui": return await QishuiDirect.smsSend(phone: phone)
        default: return false
        }
    }
    static func smsLogin(platform: String, phone: String,
                         code: String) async -> MusicAccount? {
        switch platform {
        case "netease":
            return await NeteaseDirect.smsLogin(phone: phone, code: code)
        case "kugou":
            return await KugouDirect.smsLogin(phone: phone, code: code)
        case "qishui":
            return await QishuiDirect.smsLogin(phone: phone, code: code)
        default:
            return nil
        }
    }
}

// MARK: QQ / 微信扫码登录

enum QQLogin {
    private struct Jar {
        var cookies: [String: [String: String]] = [:]
    }
    private static var qqJar = Jar()
    private static var wxJar = Jar()
    private static let desktopUA =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36"

    private static func collect(into jar: inout Jar, key: String,
                                resp: HTTPURLResponse) {
        guard let header = resp.allHeaderFields as? [String: String]
        else { return }
        let parsed = HTTPCookie.cookies(
            withResponseHeaderFields: header, for: resp.url ?? URL(string: "https://qq.com")!)
        var map = jar.cookies[key] ?? [:]
        for cookie in parsed {
            let domain = cookie.domain
                .trimmingCharacters(in: CharacterSet(charactersIn: "."))
            if domain == "qq.com" || domain.hasSuffix(".qq.com")
                || domain == "weixin.qq.com" {
                map[cookie.name] = cookie.value
            }
        }
        jar.cookies[key] = map
    }
    private static func raw(_ url: String, jar: Jar, key: String,
                            referer: String,
                            method: String = "GET",
                            body: Data? = nil)
        async -> (Data, HTTPURLResponse)? {
        guard let address = URL(string: url) else { return nil }
        var req = URLRequest(url: address)
        req.httpMethod = method
        req.httpBody = body
        if body != nil {
            req.setValue("application/x-www-form-urlencoded",
                         forHTTPHeaderField: "Content-Type")
        }
        req.setValue(desktopUA, forHTTPHeaderField: "User-Agent")
        req.setValue(referer, forHTTPHeaderField: "Referer")
        let cookie = CookieBox.header(jar.cookies[key] ?? [:])
        if !cookie.isEmpty {
            req.setValue(cookie, forHTTPHeaderField: "Cookie")
        }
        req.timeoutInterval = 12
        // 不自动跟随重定向，手动收 cookie
        let session = URLSession(
            configuration: .ephemeral, delegate: NoRedirectDelegate.shared,
            delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        guard let (data, resp) = try? await session.data(for: req),
              let http = resp as? HTTPURLResponse else { return nil }
        return (data, http)
    }
    final class NoRedirectDelegate: NSObject, URLSessionTaskDelegate {
        static let shared = NoRedirectDelegate()
        func urlSession(_ session: URLSession, task: URLSessionTask,
                        willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest,
                        completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }
    private static func hash33(_ text: String) -> Int {
        var hash = 0
        for scalar in text.unicodeScalars {
            hash = (hash << 5) &+ hash &+ Int(scalar.value)
            hash &= 0x7fff_ffff
        }
        return hash
    }
    // QQ 扫码
    static func qqStart() async -> (key: String, url: String)? {
        let key = UUID().uuidString
        qqJar.cookies[key] = [:]
        // 先开一次登录页拿 pt_login_sig，轮询时要带
        if let (_, page) = await raw(
            "https://xui.ptlogin2.qq.com/cgi-bin/xlogin?appid=716027609&daid=383&style=33&login_text=%E6%8E%88%E6%9D%83%E5%B9%B6%E7%99%BB%E5%BD%95&hide_title_bar=1&hide_border=1&target=self&s_url=https%3A%2F%2Fgraph.qq.com%2Foauth2.0%2Flogin_jump&pt_3rd_aid=100497308&pt_feedback_link=https%3A%2F%2Fsupport.qq.com%2Fproducts%2F77942%3FcustomInfo%3D.appid716027609",
            jar: qqJar, key: key,
            referer: "https://y.qq.com/") {
            collect(into: &qqJar, key: key, resp: page)
        }
        let url = "https://ssl.ptlogin2.qq.com/ptqrshow?appid=716027609&e=2&l=M&s=3&d=72&v=4&t=\(Double.random(in: 0...1))&daid=383&pt_3rd_aid=100497308"
        guard let (imageData, resp) = await raw(
            url, jar: qqJar, key: key,
            referer: "https://xui.ptlogin2.qq.com/") else { return nil }
        collect(into: &qqJar, key: key, resp: resp)
        guard let qrsig = qqJar.cookies[key]?["qrsig"], !qrsig.isEmpty
        else { return nil }
        // ptqrshow 回的就是二维码图片本身（和 qrsig 绑定），
        // 把图片数据给登录页直接显示，不能拿链接再生成二维码。
        guard !imageData.isEmpty else { return nil }
        return (key, "data:image/png;base64,"
                + imageData.base64EncodedString())
    }
    static func qqPoll(key: String) async -> (Int, MusicAccount?) {
        guard let qrsig = qqJar.cookies[key]?["qrsig"] else { return (2, nil) }
        let token = hash33(qrsig)
        let loginSig = qqJar.cookies[key]?["pt_login_sig"] ?? ""
        let stamp = Int(Date().timeIntervalSince1970 * 1000)
        let url = "https://ssl.ptlogin2.qq.com/ptqrlogin?u1=https%3A%2F%2Fgraph.qq.com%2Foauth2.0%2Flogin_jump&ptqrtoken=\(token)&ptredirect=0&h=1&t=1&g=1&from_ui=1&ptlang=2052&action=0-0-\(stamp)&js_ver=20102616&js_type=1&login_sig=\(loginSig)&pt_uistyle=40&aid=716027609&daid=383&pt_3rd_aid=100497308"
        guard let (data, resp) = await raw(
            url, jar: qqJar, key: key,
            referer: "https://xui.ptlogin2.qq.com/") else { return (0, nil) }
        collect(into: &qqJar, key: key, resp: resp)
        let text = String(decoding: data, as: UTF8.self)
        // ptuiCB('66','0','','0','二维码未失效。','')
        guard let range = text.range(
            of: #"ptuiCB\('(\d+)'"#, options: .regularExpression) else {
            return (0, nil)
        }
        let codeText = String(text[range])
            .filter { $0.isNumber }
        switch codeText {
        case "66": return (0, nil)
        case "67": return (1, nil)
        case "65", "68":
            qqJar.cookies[key] = nil
            return (2, nil)
        case "0":
            // 成功：跟随跳转收 cookie，再走 graph 授权换 QQ 音乐凭证
            var next = text.components(separatedBy: "'")
                .first { $0.hasPrefix("http") } ?? ""
            var chainCode = ""
            for _ in 0..<8 where !next.isEmpty {
                if let comps = URLComponents(string: next),
                   let found = comps.queryItems?
                       .first(where: { $0.name == "code" })?.value,
                   !found.isEmpty { chainCode = found }
                guard let (_, jump) = await raw(
                    next, jar: qqJar, key: key,
                    referer: "https://xui.ptlogin2.qq.com/") else { break }
                collect(into: &qqJar, key: key, resp: jump)
                next = jump.value(forHTTPHeaderField: "Location") ?? ""
            }
            if !chainCode.isEmpty {
                qqJar.cookies[key]?["mof_code"] = chainCode
            }
            // graph 靠 uin 认人，只有 p_uin 时派生一份
            if qqJar.cookies[key]?["uin"] == nil,
               let pUin = qqJar.cookies[key]?["p_uin"]
                   ?? qqJar.cookies[key]?["pt2gguin"] {
                qqJar.cookies[key]?["uin"] = pUin
            }
            if let account = await exchange(key: key) {
                qqJar.cookies[key] = nil
                return (3, account)
            }
            return (2, nil)
        default:
            return (0, nil)
        }
    }
    private static func exchange(key: String) async -> MusicAccount? {
        var code = qqJar.cookies[key]?["mof_code"] ?? ""
        if code.isEmpty {
            let jar = qqJar.cookies[key] ?? [:]
            let gTk = QQDirect.gTk(jar)
            let redirect = "https://y.qq.com/portal/wx_redirect.html"
                + "?login_type=2&surl=https://y.qq.com/"
            let params: [(String, String)] = [
                ("response_type", "code"),
                ("client_id", "100497308"),
                ("redirect_uri", redirect),
                ("scope", "get_user_info,get_info"),
                ("state", "state"),
                ("switch", ""), ("from_ptlogin", "1"),
                ("src", "1"), ("update_auth", "1"),
                ("openapi", "1010_1030"),
                ("g_tk", String(gTk)),
                ("auth_time",
                 String(Int(Date().timeIntervalSince1970 * 1000))),
                ("ui", "9B5F2A"),
            ]
            func enc(_ v: String) -> String {
                v.addingPercentEncoding(
                    withAllowedCharacters: .alphanumerics
                        .union(CharacterSet(charactersIn: "-._~")))
                    ?? v
            }
            let query = params.map { "\($0.0)=\(enc($0.1))" }
                .joined(separator: "&")
            // 先 POST（graph 授权接口要求 POST），没 code 再 GET
            for (method, body) in [("POST", query), ("GET", "")] {
                let authURL = method == "GET"
                    ? "https://graph.qq.com/oauth2.0/authorize?" + query
                    : "https://graph.qq.com/oauth2.0/authorize"
                guard let (_, resp) = await raw(
                    authURL, jar: qqJar, key: key,
                    referer: "https://graph.qq.com/",
                    method: method,
                    body: body.isEmpty ? nil : Data(body.utf8))
                else { continue }
                collect(into: &qqJar, key: key, resp: resp)
                let location = resp.value(
                    forHTTPHeaderField: "Location") ?? ""
                if let comps = URLComponents(string: location),
                   let found = comps.queryItems?
                       .first(where: { $0.name == "code" })?.value,
                   !found.isEmpty {
                    code = found
                    break
                }
            }
        }
        guard !code.isEmpty else { return nil }
        // 用 code 换 QQ 音乐凭证
        guard let (datas, _) = await QQDirect.musicu(
            [("QQConnectLogin.LoginServer", "QQLogin", ["code": code])],
            kind: "web", cookies: qqJar.cookies[key] ?? [:]),
              let data = datas.first, !data.isEmpty else { return nil }
        var merged = qqJar.cookies[key] ?? [:]
        merged["mof_code"] = nil
        for field in ["musickey", "qm_keyst", "qqmusic_key", "encryptUin",
                      "euin", "openid", "unionid", "refresh_token",
                      "musickeyCreateTime", "keyExpiresIn"] {
            let value = PJSON.str(data[field])
            if !value.isEmpty { merged[field] = value }
        }
        let uin = PJSON.str(data["loginUin"] ?? data["uin"])
        if !uin.isEmpty, merged["uin"] == nil {
            merged["uin"] = uin
        }
        if merged["tmeLoginType"] == nil {
            merged["tmeLoginType"] = "2"
        }
        return await QQDirect.account(cookies: merged)
    }
    // 微信扫码
    static func wechatStart() async -> (key: String, url: String)? {
        let key = UUID().uuidString
        wxJar.cookies[key] = [:]
        let url = "https://open.weixin.qq.com/connect/qrconnect?appid=wx48db31d50e334801&redirect_uri=https%3A%2F%2Fy.qq.com%2Fportal%2Fwx_redirect.html%3Flogin_type%3D1%26surl%3Dhttps%3A%2F%2Fy.qq.com%2F&response_type=code&scope=snsapi_login&state=STATE"
        guard let (data, resp) = await raw(
            url, jar: wxJar, key: key,
            referer: "https://y.qq.com/") else { return nil }
        collect(into: &wxJar, key: key, resp: resp)
        let html = String(decoding: data, as: UTF8.self)
        var uuid = ""
        for pattern in [#"/connect/qrcode/([A-Za-z0-9_-]+)"#,
                        #"uuid=([A-Za-z0-9_-]+)"#] {
            if let range = html.range(
                of: pattern, options: .regularExpression) {
                uuid = String(html[range])
                    .components(separatedBy: "/").last ?? ""
                uuid = uuid.replacingOccurrences(of: "uuid=",
                                                 with: "")
                if !uuid.isEmpty { break }
            }
        }
        guard !uuid.isEmpty else { return nil }
        wxJar.cookies[key]?["mof_uuid"] = uuid
        return (key, "https://open.weixin.qq.com/connect/confirm?uuid=\(uuid)")
    }
    static func wechatPoll(key: String) async -> (Int, MusicAccount?) {
        guard let uuid = wxJar.cookies[key]?["mof_uuid"] else { return (2, nil) }
        let url = "https://lp.open.weixin.qq.com/connect/l/qrconnect?uuid=\(uuid)&f=url&_=\(Int(Date().timeIntervalSince1970 * 1000))"
        guard let (data, resp) = await raw(
            url, jar: wxJar, key: key,
            referer: "https://open.weixin.qq.com/") else { return (0, nil) }
        collect(into: &wxJar, key: key, resp: resp)
        let text = String(decoding: data, as: UTF8.self)
        // window.wx_errcode=408;window.wx_code='';
        var errcode = ""
        var code = ""
        if let r = text.range(of: #"wx_errcode=(\d+)"#,
                              options: .regularExpression) {
            errcode = String(text[r]).filter { $0.isNumber }
        }
        if let r = text.range(of: #"wx_code='([^']*)'"#,
                              options: .regularExpression) {
            code = String(text[r])
                .replacingOccurrences(of: "wx_code='", with: "")
                .replacingOccurrences(of: "'", with: "")
        }
        switch errcode {
        case "408": return (0, nil)
        case "404": return (1, nil)
        case "402", "403":
            wxJar.cookies[key] = nil
            return (2, nil)
        case "405":
            guard !code.isEmpty,
                  let (datas, _) = await QQDirect.musicu(
                      [("music.login.LoginServer", "Login",
                        ["code": code, "strAppid": "wx48db31d50e334801"])],
                      kind: "web", cookies: [:]),
                  let payload = datas.first, !payload.isEmpty
            else { return (2, nil) }
            var merged: [String: String] = [:]
            for field in ["musickey", "qm_keyst", "qqmusic_key",
                          "encryptUin", "euin", "openid", "unionid",
                          "wxuin", "wxopenid", "refresh_token",
                          "musickeyCreateTime", "keyExpiresIn"] {
                let value = PJSON.str(payload[field])
                if !value.isEmpty { merged[field] = value }
            }
            let uin = PJSON.str(payload["loginUin"] ?? payload["uin"])
            if !uin.isEmpty { merged["uin"] = uin }
            merged["tmeLoginType"] = "1"
            wxJar.cookies[key] = nil
            if let account = await QQDirect.account(cookies: merged) {
                return (3, account)
            }
            return (2, nil)
        default:
            return (0, nil)
        }
    }
}

extension QQDirect {
    static func lyrics(_ song: Song,
                       account: MusicAccount?) async -> [LyricLine] {
        await lyrics(song: song)
    }
}
extension NeteaseDirect {
    static func lyrics(id: String,
                       account: MusicAccount?) async -> [LyricLine] {
        let stub = Song(key: "netease:\(id)", title: "", artist: "",
                        durationMs: 0, cover: "", source: "netease",
                        remoteId: id)
        return await lyrics(song: stub, account: account)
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
    /// 封面缓存上限同歌曲：AppState 把歌曲上限接进来，
    /// 存新封面后超限删最久没用的。歌曲/歌词不设这个，
    /// 歌曲照旧存完手动 prune。
    var limitBytesProvider: (() -> Int64)?
    private let lock = NSLock()
    private var saveWork: DispatchWorkItem?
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

    /// 账本里全部 key 一次拿走：列表算下载标记先和本单
    /// 取交集，只验交集那几首，不整单逐首查磁盘。
    func cachedKeysSnapshot() -> Set<String> {
        locked { knownKeys }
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
            saveLocked(immediate: true)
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
        if let limit = limitBytesProvider?() {
            prune(limitBytes: limit, keepKey: key)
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

    /// 超出上限才删最久没用的，keepKey（正在播/刚存的）不删。
    /// 歌曲和封面都按她设的同一个上限走。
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
            saveLocked(immediate: true)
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
            saveLocked(immediate: true)
        }
    }

    private func saveLocked(immediate: Bool = false) {
        // 存封面/记使用时间这类高频改账合并写：滚动中一排
        // 新封面以前每张全量编码+原子写一遍还持锁，串行
        // 堵帧。现在 1.5 秒内攒成一次；删/清/超限删立刻写。
        // 文件本身已落盘，启动对账会把没记上的文件补回账，
        // 合并写不丢缓存，只晚记账。
        if immediate {
            saveWork?.cancel()
            saveWork = nil
            writeIndexLocked()
            return
        }
        saveWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.locked { self.writeIndexLocked() }
        }
        saveWork = work
        DispatchQueue.global(qos: .utility)
            .asyncAfter(deadline: .now() + 1.5, execute: work)
    }

    private func writeIndexLocked() {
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
    /// 拉进度/点歌词跳转就 +1：歌词靠它分清是正常唱到下一句
    /// 还是大跳过去的，大跳直接落位、不做滚动动画，
    /// 不然几行歌词在路上交叉重叠、闪一下。
    @Published var seekSerial: Int = 0
}


/// 锁屏 3:4 封面资产盒：先把动态封面对象挂给系统，
/// 预览图/视频备好再喂给系统请求，不等下载导出完才挂，
/// 免得锁屏先摆方形静态封面、点不开全屏。
final class LockArtworkBox: @unchecked Sendable {
    private let lock = NSLock()
    private var preview: UIImage?
    private var file: URL?
    private var previewDone = false
    private var fileDone = false
    private var previewWaiters: [(UIImage?) -> Void] = []
    private var fileWaiters: [(URL?) -> Void] = []

    func requestPreview(_ completion: @escaping (UIImage?) -> Void) {
        lock.lock()
        if previewDone { let v = preview; lock.unlock(); completion(v); return }
        previewWaiters.append(completion); lock.unlock()
    }
    func requestFile(_ completion: @escaping (URL?) -> Void) {
        lock.lock()
        if fileDone { let v = file; lock.unlock(); completion(v); return }
        fileWaiters.append(completion); lock.unlock()
    }
    func setPreview(_ image: UIImage?) {
        lock.lock(); preview = image; previewDone = true
        let waiters = previewWaiters; previewWaiters = []; lock.unlock()
        waiters.forEach { $0(image) }
    }
    func setFile(_ url: URL?) {
        lock.lock(); file = url; fileDone = true
        let waiters = fileWaiters; fileWaiters = []; lock.unlock()
        waiters.forEach { $0(url) }
    }
    func fail() { setPreview(nil); setFile(nil) }
}

@MainActor
final class Player: ObservableObject {
    let clock = PlaybackClock()
    @Published var queue: [Song] = []
    @Published var index: Int = -1
    // 播放/加载状态没变不发通知：以前周期回调每 0.5 秒
    // （Apple 每 0.1 秒）把 isPlaying=true、loading=false
    // 原样再写一遍，@Published 照样通知，观察 Player 的
    // 根视图和列表整树重算，播放时滑动信息流就一卡一卡；
    // 暂停时周期回调不跑，所以暂停不卡。现在值真变才通知。
    private var isPlayingStored = false
    var isPlaying: Bool {
        get { isPlayingStored }
        set {
            guard newValue != isPlayingStored else { return }
            objectWillChange.send()
            isPlayingStored = newValue
        }
    }
    private var loadingStored = false
    var loading: Bool {
        get { loadingStored }
        set {
            guard newValue != loadingStored else { return }
            objectWillChange.send()
            loadingStored = newValue
        }
    }
    var currentTime: Double {
        get { clock.time }
        set { if abs(clock.time - newValue) > 0.01 { clock.time = newValue } }
    }
    var duration: Double {
        get { clock.duration }
        set { if abs(clock.duration - newValue) > 0.01 { clock.duration = newValue } }
    }
    /// 播放模式记本机：冷启动不重置。直接赋值（菜单里
    /// player.mode = .shuffle）和 setMode/cycleMode 都走这里存。
    @Published var mode: PlayMode =
        PlayMode(rawValue: UserDefaults.standard
            .string(forKey: "playMode") ?? "") ?? .sequence
    /// 播放列表摆的顺序变了就 +1（切模式/重新打乱/换队列），
    /// 播放列表靠它只重摆当前歌附近，不整单一次全画。
    @Published var queueOrderVersion = 0
    @Published var lyrics: [LyricLine] = []
    /// 这首歌词还没加载出来的起始时间：切歌 5 秒内
    /// 歌词页不显示「暂无歌词」，只是还没加载出来，
    /// 不是真没歌词；5 秒后还空才显示
    @Published var lyricsEmptySince: Date? = nil
    /// 当前歌的动态封面视频地址，空就是没有，播放页用静态封面
    @Published var dynamicCoverURL: String = ""
    @Published var dynamicCoverKey: String = ""
    @Published var showTranslation = true
    @Published var message: String = ""
    /// 定时关闭：到点暂停。语音和播放列表更多里都能设/取消。
    @Published var sleepDeadline: Date? = nil
    private var sleepTask: Task<Void, Never>? = nil
    func setSleepTimer(minutes: Int?) {
        sleepTask?.cancel()
        guard let minutes, minutes > 0 else {
            sleepDeadline = nil
            return
        }
        sleepDeadline = Date().addingTimeInterval(
            TimeInterval(minutes * 60))
        sleepTask = Task { @MainActor [weak self] in
            try? await Task.sleep(
                nanoseconds: UInt64(minutes) * 60_000_000_000)
            guard let self, !Task.isCancelled else { return }
            self.sleepDeadline = nil
            if self.isPlaying { self.toggle() }
        }
    }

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

    private var avPlayer: AVQueuePlayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var shuffleOrder: [Int] = []
    private var playToken = 0
    /// 刚拉完进度还没落稳的目标秒数：AVPlayer 跳转是异步的，
    /// 落稳前周期回调还会报旧时间，不拦住歌词就先跳过去
    /// 又闪回旧句、再跳回来。报的时间离目标近了才放行。
    private var pendingSeekTarget: Double?
    private var pendingSeekFrom: Double = 0
    private var pendingSeekUntil = Date.distantPast
    private var cacheTask: Task<Void, Never>?
    private var watchdogTask: Task<Void, Never>?
    private var loadingTask: Task<Void, Never>?
    private var retriedKeys: Set<String> = []
    var onSongPlayed: ((Song) -> Void)?
    var cacheLimitBytes: () -> Int64 = { 2_000_000_000 }
    var shouldAutoDownload: () -> Bool = { true }
    /// 切歌无缝衔接开关（设置里）：开着就提前把下一首
    /// 挂进播放队列，这首播完系统直接接下一首，不停顿。
    var gaplessEnabled: () -> Bool = { true }
    private var gaplessItem: AVPlayerItem? = nil
    private var gaplessFromItem: AVPlayerItem? = nil
    private var gaplessIndex: Int? = nil
    private var gaplessURL: URL? = nil
    private var gaplessTask: Task<Void, Never>? = nil
    let songCache = DiskCache.song
    /// 摘耳机时是不是正在播：是才记下，戴上才恢复；
    /// 本来就暂停的不许戴上自己响。
    private var pausedByHeadphoneRemoval = false
    /// 锁屏全屏封面：只挂 3:4 竖版（方形那版会让系统停在
    /// 方封面卡片，进不了全屏）。有动态封面用动态的裁 3:4，
    /// 没有就用封面图生成 3:4，对象先挂、资产后喂。
    private var lockArtworkTask: Task<Void, Never>?
    private var lockDynamicTask: Task<Void, Never>?
    private var lockArtworkID: String = ""
    private var lockArtworkInfo: [String: Any] = [:]
    private var lockArtworkBox: LockArtworkBox?
    private var lockSquareBox: LockArtworkBox?
    /// 锁屏控件当前显示的歌词句，换句才重写系统信息
    private var lockLyricLine: String = ""
    /// 桌面小组件上次写的数据签名：歌/播放状态/歌词表
    /// 没变、位置没跳，就不重复写不重复叫醒小组件，
    /// 免得半秒一次把小组件刷新额度耗光。
    private var widgetSignature: String = ""
    private var widgetPublishedAt = Date.distantPast
    private var widgetPublishedPosition: Double = 0
    /// 小组件封面取色试过哪张封面：没取到也别半秒重试一次
    private var widgetColorTriedCover: String = ""
    /// 上次补发系统播放信息的时间：补发最多几秒一次，
    /// 不每半秒重写一遍把岛刷闪。
    private var lastNowPlayingHeal = Date.distantPast
    /// Apple Music 歌走系统播放器（没有音频地址给 AVPlayer）：
    /// 正在用系统播放器时为 true，进度靠轮询同步回时钟，
    /// 播完/被停靠轮询发现再走现有队列的下一首。
    private var appleActive = false
    private var applePollTask: Task<Void, Never>?
    /// Apple 起播核对中：这时系统里可能还是旧歌/错候选，
    /// 实时同步不许把它们当成用户在 Apple Music 切的歌。
    private var appleStarting = false
    /// 已确认真出过声。暂停也要同步，不能等轮询先
    /// 看到 playing 才认暂停，不然快速暂停按钮还亮着。
    private var appleHeard = false
    private var lastAppleSyncDate = Date()
    private var lastAppleRepeatMode: MPMusicRepeatMode?
    private var lastAppleShuffleMode: MPMusicShuffleMode?
    private var suppressAppleModeSync = false

    init() {
        setupRemoteCommands()
        setupHeadphoneRoute()
        setupNowPlayingRecovery()
        setupAppleSync()
        // 冷启动先把播放器建好：第一首点下去只换播放项，
        // 不在点歌那一下才建 AVPlayer/挂观察者/热解码器。
        // 不 setActive，不抢别的 App 的声音。
        avPlayer = AVQueuePlayer()
        avPlayer?.actionAtItemEnd = .advance
        avPlayer?.automaticallyWaitsToMinimizeStalling = false
        addObservers()
    }

    /// Apple Music 两边实时互通：系统播放器一变
    /// （暂停/继续/切歌）立刻同步回播放页，不等轮询；
    /// 拉进度没有通知，靠下面 0.1 秒轮询跟上。
    private func setupAppleSync() {
        let system = MPMusicPlayerController.systemMusicPlayer
        system.beginGeneratingPlaybackNotifications()
        let center = NotificationCenter.default
        for name in [
            Notification.Name.MPMusicPlayerControllerPlaybackStateDidChange,
            Notification.Name.MPMusicPlayerControllerNowPlayingItemDidChange,
        ] {
            center.addObserver(forName: name, object: system,
                               queue: .main) { [weak self] _ in
                Task { @MainActor in
                    _ = self?.syncAppleFromSystem()
                }
            }
        }
        center.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                _ = self?.syncAppleFromSystem()
                self?.publishWidget(force: true)
            }
        }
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
                        if self.appleActive {
                            MPMusicPlayerController
                                .systemMusicPlayer.pause()
                        }
                        self.isPlaying = false
                        self.publishWidget(force: true)
                        if !self.appleActive {
                            self.updateNowPlayingState()
                        }
                    }
                case .newDeviceAvailable:
                    let nowHeadphone = AVAudioSession.sharedInstance()
                        .currentRoute.outputs.contains {
                            headphoneTypes.contains($0.portType)
                        }
                    if nowHeadphone, self.pausedByHeadphoneRemoval,
                       self.current != nil {
                        self.pausedByHeadphoneRemoval = false
                        if self.appleActive {
                            MPMusicPlayerController
                                .systemMusicPlayer.play()
                        } else {
                            try? AVAudioSession.sharedInstance()
                                .setActive(true)
                            self.avPlayer?.play()
                        }
                        self.isPlaying = true
                        self.publishWidget(force: true)
                        if !self.appleActive {
                            self.updateNowPlayingState()
                        }
                    }
                default:
                    break
                }
            }
        }
    }

    /// 退出应用音频不上灵动岛的根子：系统播放信息只在挂歌
    /// 那一下发一次，之后换歌词句、暂停继续都先读现有的
    /// 再改，读不到就直接放弃。信息一旦被系统清掉（退后台、
    /// 来电/别的 App 抢音频、语音切过音频类别），就再也
    /// 没人补发，歌还在响、岛上却没有。这里三路补：
    /// 退后台前确认一遍、打断结束恢复时补发、播放中每半秒
    /// 巡检发现信息没了/状态不对/时长是 0 就补发。
    private func setupNowPlayingRecovery() {
        let center = NotificationCenter.default
        for name in [UIApplication.willResignActiveNotification,
                     UIApplication.didEnterBackgroundNotification] {
            center.addObserver(forName: name, object: nil,
                               queue: .main) { [weak self] _ in
                Task { @MainActor in
                    // 退后台前把当前歌/句/封面色写给小组件，
                    // 桌面和待机显示才跟得上
                    self?.publishWidget(force: true)
                    self?.republishNowPlaying()
                }
            }
        }
        center.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil, queue: .main) { [weak self] note in
            guard let raw = note.userInfo?[
                    AVAudioSessionInterruptionTypeKey] as? UInt,
                  AVAudioSession.InterruptionType(rawValue: raw)
                    == .ended else { return }
            let options = (note.userInfo?[
                AVAudioSessionInterruptionOptionKey] as? UInt)
                .map { AVAudioSession.InterruptionOptions(
                    rawValue: $0) } ?? []
            Task { @MainActor in
                guard let self, self.isPlaying,
                      self.current != nil else { return }
                self.ensurePlaybackSession()
                if options.contains(.shouldResume) {
                    self.avPlayer?.play()
                }
                self.republishNowPlaying()
            }
        }
    }

    /// 音频类别必须是播放类并激活，系统才把这路音频
    /// 当正在播放的音乐摆上灵动岛。语音用完切回播放类
    /// 那一步若漏了/失败了，这里兜底切回来。
    private func ensurePlaybackSession() {
        let session = AVAudioSession.sharedInstance()
        if session.category != .playback {
            try? session.setCategory(.playback, mode: .default,
                                     options: [])
        }
        try? session.setActive(true)
    }

    /// 整份重发系统播放信息（歌名歌手时长进度封面都在），
    /// 远程控制开关也顺手确认开着。
    private func republishNowPlaying() {
        // Apple 歌的系统信息归系统播放器管，不许覆盖
        guard !appleActive, isPlaying, let song = current else { return }
        ensurePlaybackSession()
        let remote = MPRemoteCommandCenter.shared()
        remote.togglePlayPauseCommand.isEnabled = true
        remote.playCommand.isEnabled = true
        remote.pauseCommand.isEnabled = true
        remote.nextTrackCommand.isEnabled = true
        remote.previousTrackCommand.isEnabled = true
        remote.changePlaybackPositionCommand.isEnabled = true
        lastNowPlayingHeal = Date()
        updateNowPlaying(song: song)
    }

    /// 播放中巡检（周期回调每半秒调）：信息没了、系统
    /// 状态不是正在播、速率写的是 0、时长还是 0（有些歌
    /// 拿来时没时长，真时长后到却没人补写），任一成立
    /// 就补发。几秒最多补一次，不刷岛。
    private var lastHealCheck = Date.distantPast
    private func healNowPlaying() {
        guard !appleActive, isPlaying, current != nil else { return }
        // 周期回调每 0.5 秒调到这里，以前每次都读一遍
        // nowPlayingInfo（带封面对象）检查；巡检 3 秒一次够，
        // 其余时候直接返回，不和滑动抢主线程
        guard Date().timeIntervalSince(lastHealCheck) > 3
        else { return }
        lastHealCheck = Date()
        let center = MPNowPlayingInfoCenter.default()
        guard let info = center.nowPlayingInfo else {
            if Date().timeIntervalSince(lastNowPlayingHeal) > 2 {
                republishNowPlaying()
            }
            return
        }
        let rate = (info[MPNowPlayingInfoPropertyPlaybackRate]
            as? NSNumber)?.doubleValue ?? 0
        let publishedDuration =
            (info[MPMediaItemPropertyPlaybackDuration]
                as? NSNumber)?.doubleValue ?? 0
        let durationStale = duration > 0
            && abs(publishedDuration - duration) > 2
        guard center.playbackState != .playing || rate == 0
                || durationStale else { return }
        guard Date().timeIntervalSince(lastNowPlayingHeal) > 3
        else { return }
        lastNowPlayingHeal = Date()
        ensurePlaybackSession()
        updateNowPlayingState()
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

    /// 播放全部：切顺序模式，从第一首开始一首接一首播到尾。
    func playAllSequential(songs: [Song]) {
        guard !songs.isEmpty else { return }
        setMode(.sequence)
        play(songs: songs, startAt: 0)
    }

    /// 随机播放：切随机模式，随机抽一首开始，不从第一首开始；
    /// 后面按这次打乱的固定顺序走。歌单只有一首时就播那首。
    func playRandom(songs: [Song]) {
        guard !songs.isEmpty else { return }
        setMode(.shuffle)
        let start: Int
        if songs.count > 1 {
            let pool = Array(songs.indices.dropFirst())
                .filter { songs[$0].key != current?.key }
            start = (pool.isEmpty ? Array(songs.indices.dropFirst()) : pool)
                .randomElement() ?? 0
        } else {
            start = 0
        }
        play(songs: songs, startAt: start)
    }

    /// 下一首播放（插队）：插到当前歌后面，当前播完就播它。
    /// 随机模式同时插到随机顺序的下一位，不被打乱顺序顶掉。
    /// 没在播就直接播这首。
    func playNext(_ song: Song) {
        guard !queue.isEmpty, queue.indices.contains(index) else {
            play(song: song)
            return
        }
        if current?.key == song.key { return }
        let insertAt = index + 1
        queue.insert(song, at: insertAt)
        if shuffleOrder.count == queue.count - 1 {
            shuffleOrder = shuffleOrder.map {
                $0 >= insertAt ? $0 + 1 : $0
            }
            if let pos = shuffleOrder.firstIndex(of: index) {
                shuffleOrder.insert(insertAt, at: pos + 1)
            } else {
                shuffleOrder.append(insertAt)
            }
        }
        queueOrderVersion += 1
        warmAhead()
        refreshGapless()
    }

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
        UserDefaults.standard.set(mode.rawValue, forKey: "playMode")
        if newMode == .shuffle { rebuildShuffle() }
        else if changed { queueOrderVersion += 1 }
        if appleActive, !suppressAppleModeSync {
            applyAppleModeToSystem()
        }
        refreshGapless()
    }

    /// Mof 里的播放模式写回 Apple Music：
    /// 单曲循环对单曲重复，随机对随机，顺序都关。
    private func applyAppleModeToSystem() {
        let system = MPMusicPlayerController.systemMusicPlayer
        system.repeatMode = mode == .single ? .one : .none
        system.shuffleMode = mode == .shuffle ? .songs : .off
        lastAppleRepeatMode = system.repeatMode
        lastAppleShuffleMode = system.shuffleMode
    }

    /// Apple Music 里改了重复/随机，Mof 跟着改；
    /// 只认和上次已知不一样的变化，不把自己刚写的
    /// 又当外部变化来回打架。
    private func adoptAppleModeFromSystem() {
        let system = MPMusicPlayerController.systemMusicPlayer
        let repeatMode = system.repeatMode
        let shuffleMode = system.shuffleMode
        guard repeatMode != lastAppleRepeatMode
                || shuffleMode != lastAppleShuffleMode else { return }
        lastAppleRepeatMode = repeatMode
        lastAppleShuffleMode = shuffleMode
        let wanted: PlayMode = repeatMode == .one ? .single
            : (shuffleMode != .off ? .shuffle : .sequence)
        guard wanted != mode else { return }
        suppressAppleModeSync = true
        setMode(wanted)
        suppressAppleModeSync = false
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
        pendingSeekTarget = nil
        currentTime = 0
        duration = Double(song.durationMs) / 1000
        isPlaying = true
        // 本地歌词同步摆上，不先空着等网络
        lyrics = API.cachedLyrics(song: song) ?? []
        lyricsEmptySince = lyrics.isEmpty ? Date() : nil
        lockLyricLine = ""
        // 切歌立刻同步小组件（Apple 歌也一样），
        // 不等歌词/封面回来桌面还挂上一首
        publishWidget(force: true)
        // 音频优先：动态封面/封面匹配/蒙太奇色/最近播放存盘
        // 全等挂上音频再跑（startCompanions）。以前点歌同一拍
        // 就起两路封面搜索（五源各搜一遍），冷启动第一首和
        // 拿播放地址抢连接，第一声就慢。
        if dynamicCoverKey != song.key {
            dynamicCoverKey = song.key
            dynamicCoverURL = ""
            clearLockArtwork()
        }
        if !retrying {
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
        if song.source == "apple" {
            startApple(song: song, token: token)
            return
        }
        if appleActive || appleStarting {
            // 切回其他源：停掉系统播放器，别两路一起响
            appleActive = false
            appleStarting = false
            applePollTask?.cancel()
            MPMusicPlayerController.systemMusicPlayer.pause()
        }
        scheduleWatchdog(song: song, token: token)
        // 本地缓存优先、同步起播：点开立刻挂本地文件，
        // 不绕异步、不拿网络地址，断网也秒播
        if let local = localAudioURL(song: song) {
            mount(url: local, song: song, token: token)
            startCompanions(song: song, token: token, retrying: retrying)
            loadLyrics(song: song, token: token)
            warmAhead()
            // 音频在本地但歌词/封面还没存的，顺手补齐，下次断网全有
            cacheCompanions(song: song)
            return
        }
        // 地址还没拿到就先把这首发给系统：拿地址这几秒里
        // 退出应用，岛上也得是这首，不能空着/还挂上一首。
        // 挂上音频时 mount 会再发一遍对齐进度。
        ensurePlaybackSession()
        updateNowPlaying(song: song)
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
            startCompanions(song: song, token: token, retrying: retrying)
            loadLyrics(song: song, token: token)
            warmAhead()
            if !finalURL.isFileURL {
                scheduleCacheDownload(song: song, url: finalURL, token: token)
            } else {
                cacheCompanions(song: song)
            }
        }
    }

    /// 音频挂上后再跑的陪衬活：封面搜索、蒙太奇色、
    /// 最近播放存盘、长按菜单。延迟一小拍让开头音频先缓冲，
    /// 切歌了就作废，不给旧歌补封面。
    private func startCompanions(song: Song, token: Int,
                                 retrying: Bool) {
        QuickAction.refresh(isPlaying: true, hasCurrent: true)
        if !retrying { onSongPlayed?(song) }
        Task { [weak self] in
            // 封面切换/打开动画先跑完，陪衬活 1.8 秒后空闲再跑
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            guard let self, token == self.playToken,
                  self.current?.key == song.key else { return }
            MontageColorCache.prewarm(cover: song.cover)
            Task {
                let url = await API.dynamicCover(song: song)
                if self.current?.key == song.key {
                    self.applyDynamicCover(song: song, url: url)
                }
            }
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
    }

    /// 看门狗从点歌算（照网页）：3 秒还没出声就换路重新竞速，
    /// 再 3 秒还不出声才下一首。以前只在挂上后等 5 秒，
    /// 地址拿不到时根本没人管，切歌就卡死在那。
    private func scheduleWatchdog(song: Song, token: Int) {
        watchdogTask?.cancel()
        if song.source == "apple" { return }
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
        // 切歌动画期间不抢：1.2 秒后还停在这首才预备
        // 上下首地址/开头，连切时旧预备自动作废
        let token = playToken
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard let self, token == self.playToken else { return }
            self.warmAheadNow()
        }
    }
    private func warmAheadNow() {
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
            .filter { $0.source != "apple"
                && songCache.peekURL(for: $0.key) == nil }
        if !songs.isEmpty {
            Task { await API.prefetchPlayURLs(songs) }
        }
        prepareGapless(token: playToken)
    }

    private func loadLyrics(song: Song, token: Int) {
        // 本地有就用本地，不发网络请求
        if let local = API.cachedLyrics(song: song) {
            if token == playToken {
                lyrics = local
                if !local.isEmpty { lyricsEmptySince = nil }
                updateLockLyric()
            }
            return
        }
        Task {
            let lines = await API.lyrics(song: song)
            if token == playToken {
                lyrics = lines
                if !lines.isEmpty { lyricsEmptySince = nil }
                updateLockLyric()
            }
        }
    }

    /// 把封面和歌词也存本机，和音频一致：缓存歌断网时
    /// 音频、封面、歌词全本地，不缺一样。
    private func cacheCompanions(song: Song) {
        // 存封面/歌词是后台活，动画和起播先走，2.5 秒后低优先级跑
        Task.detached(priority: .utility) {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            if API.cachedLyrics(song: song) == nil {
                _ = await API.lyrics(song: song)
            }
            guard !song.cover.isEmpty else { return }
            let key = "cover:" + CoverMemory.normalize(song.cover)
            guard DiskCache.cover.data(for: key) == nil,
                  let url = API.webURL(CoverMemory.largeURL(song.cover,
                                                             pixels: 1024))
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
        clearGapless()
        // 预备好的播放项直接挂（开头已备），没备的现建；
        // 不等缓冲攒够才出声，有多少先播多少，照网页点下去就响
        let item = API.takePreparedItem(song: song, url: url)
            ?? AVPlayerItem(url: url)
        item.preferredForwardBufferDuration = 4
        if let p = avPlayer {
            p.removeAllItems()
            p.insert(item, after: nil)
        } else {
            avPlayer = AVQueuePlayer(items: [item])
            addObservers()
        }
        avPlayer?.actionAtItemEnd = .advance
        avPlayer?.automaticallyWaitsToMinimizeStalling = false
        ensurePlaybackSession()
        avPlayer?.playImmediately(atRate: 1)
        isPlaying = true
        updateNowPlaying(song: song)
        // 起播先走，下一首无缝衔接稍后备，不抢第一声；
        // 快播完时 seek 和 warmAhead 还会再催一次
        gaplessTask?.cancel()
        gaplessTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 800_000_000)
            guard let self, token == self.playToken
            else { return }
            self.prepareGapless(token: token)
        }
    }

    // MARK: 切歌无缝衔接

    private func clearGapless(removeQueued: Bool = false) {
        gaplessTask?.cancel()
        gaplessTask = nil
        if removeQueued, let item = gaplessItem {
            avPlayer?.remove(item)
        }
        gaplessItem = nil
        gaplessFromItem = nil
        gaplessIndex = nil
        gaplessURL = nil
    }

    /// 开关或播放模式变了：关就撤掉已挂的下一首，
    /// 开就马上备下一首，不用等这首播完才生效。
    func refreshGapless() {
        if gaplessEnabled() {
            clearGapless(removeQueued: true)
            prepareGapless(token: playToken)
        } else {
            clearGapless(removeQueued: true)
        }
    }

    private func gaplessNextIndex() -> Int? {
        guard queue.indices.contains(index) else { return nil }
        switch mode {
        case .single:
            return index
        case .shuffle:
            guard let pos = shuffleOrder.firstIndex(of: index),
                  pos + 1 < shuffleOrder.count else { return nil }
            return shuffleOrder[pos + 1]
        case .sequence:
            return index + 1 < queue.count ? index + 1 : nil
        }
    }

    /// 把下一首提前挂进播放队列：这首一播完系统
    /// 直接接下一首，中间不停顿、不用现拿地址。
    /// Apple Music 走系统播放器，不挂；下一首是
    /// Apple 的也不挂，播完照旧走 startCurrent。
    private func prepareGapless(token: Int) {
        guard gaplessEnabled(), !appleActive, !appleStarting,
              gaplessItem == nil,
              let currentSong = current,
              currentSong.source != "apple",
              let nextIndex = gaplessNextIndex(),
              queue.indices.contains(nextIndex)
        else { return }
        let nextSong = queue[nextIndex]
        guard nextSong.source != "apple",
              let player = avPlayer,
              let currentItem = player.currentItem,
              player.items().count == 1
        else { return }
        let fromIndex = index
        Task { @MainActor [weak self] in
            guard let self else { return }
            let url: URL?
            if let local = self.localAudioURL(song: nextSong) {
                url = local
            } else {
                url = await API.resolveURL(song: nextSong)
            }
            guard let url, token == self.playToken,
                  self.index == fromIndex,
                  self.gaplessItem == nil,
                  self.gaplessEnabled(),
                  let player = self.avPlayer,
                  player.currentItem === currentItem,
                  player.items().count == 1,
                  self.gaplessNextIndex() == nextIndex
            else { return }
            let item = API.takePreparedItem(
                song: nextSong, url: url)
                ?? AVPlayerItem(url: url)
            // 无缝衔接要提前把开头备足，播完直接出声
            item.preferredForwardBufferDuration = 12
            player.insert(item, after: currentItem)
            self.gaplessItem = item
            self.gaplessFromItem = currentItem
            self.gaplessIndex = nextIndex
            self.gaplessURL = url
        }
    }

    /// 队列已经无缝接到下一首：声音不用再挂，
    /// 只把界面状态换到下一首（歌词/封面/锁屏/最近）。
    private func advanceGapless(to nextIndex: Int) {
        guard queue.indices.contains(nextIndex) else { return }
        let url = gaplessURL
        gaplessItem = nil
        gaplessFromItem = nil
        gaplessIndex = nil
        gaplessURL = nil
        index = nextIndex
        let song = queue[nextIndex]
        retriedKeys.remove(song.key)
        playToken += 1
        let token = playToken
        loading = false
        message = ""
        pendingSeekTarget = nil
        currentTime = 0
        duration = Double(song.durationMs) / 1000
        isPlaying = true
        lyrics = API.cachedLyrics(song: song) ?? []
        lyricsEmptySince = lyrics.isEmpty ? Date() : nil
        lockLyricLine = ""
        if dynamicCoverKey != song.key {
            dynamicCoverKey = song.key
            dynamicCoverURL = ""
            clearLockArtwork()
        }
        ensurePlaybackSession()
        updateNowPlaying(song: song)
        scheduleWatchdog(song: song, token: token)
        startCompanions(song: song, token: token,
                        retrying: false)
        loadLyrics(song: song, token: token)
        warmAhead()
        if let url, !url.isFileURL {
            scheduleCacheDownload(song: song, url: url,
                                  token: token)
        } else {
            cacheCompanions(song: song)
        }
        prepareGapless(token: token)
    }

    private func addObservers() {
        guard let p = avPlayer else { return }
        timeObserver = p.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main) { [weak self] t in
            guard let self else { return }
            Task { @MainActor in
                let reported = t.seconds.isFinite ? t.seconds : 0
                if let target = self.pendingSeekTarget {
                    if abs(reported - target) <= 1.2
                        || Date() > self.pendingSeekUntil {
                        self.pendingSeekTarget = nil
                        self.currentTime = reported
                    }
                    // 还在报跳转前的旧时间：不写时钟，
                    // 歌词停在目标句，不闪回旧句
                } else {
                    self.currentTime = reported
                }
                if let d = self.avPlayer?.currentItem?.duration.seconds, d.isFinite, d > 0 {
                    self.duration = d
                }
                if t.seconds > 0.3 { self.loading = false }
                // 加载中 rate 本来就是 0，不许把播放意图翻成暂停；
                // 真暂停走 toggle，播完走 handleEnded
                if (self.avPlayer?.rate ?? 0) > 0 { self.isPlaying = true }
                self.updateLockLyric()
                self.healNowPlaying()
            }
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main) { [weak self] note in
            Task { @MainActor in
                guard let self,
                      let ended = note.object as? AVPlayerItem
                else { return }
                // 无缝衔接：队列已自动接到下一首，
                // 播完的是上一首、当前项已是下一首，
                // 只换界面状态，不重新挂歌
                if ended === self.gaplessFromItem,
                   let nextItem = self.gaplessItem,
                   self.avPlayer?.currentItem === nextItem,
                   let nextIndex = self.gaplessIndex {
                    self.advanceGapless(to: nextIndex)
                    return
                }
                guard ended === self.avPlayer?.currentItem
                else { return }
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
            if appleActive {
                let system = MPMusicPlayerController.systemMusicPlayer
                system.currentPlaybackTime = 0
                system.play()
                appleHeard = true
                currentTime = 0
                clock.seekSerial += 1
                lastAppleSyncDate = Date()
            } else {
                avPlayer?.seek(to: .zero)
                avPlayer?.play()
            }
            isPlaying = true
            // 单曲循环回到开头：小组件时间表也要从头排，
            // 不然桌面停在最后一句
            publishWidget(force: true)
        } else {
            next(auto: true)
        }
    }

    /// Apple Music 起播：先授权，再逐个候选试——
    /// 歌自带的编号、资料库同一首、账号地区同一首的编号。
    /// 每个候选都等系统真播起来并核对歌名，播错/播不了
    /// 就换下一个，不让错歌接着响（搜《晴天》播成
    /// 《回到过去》就是旧队列没停、编号又播不了）。
    private func startApple(song: Song, token: Int) {
        avPlayer?.pause()
        applePollTask?.cancel()
        appleActive = false
        appleStarting = true
        appleHeard = false
        Task { @MainActor in
            let auth = await AppleDirect.requestAuthorization()
            guard token == playToken else { return }
            guard auth == .authorized else {
                appleActive = false
                appleStarting = false
                isPlaying = false
                loading = false
                message = await AppleDirect.unavailableReason()
                    ?? "Apple Music 未授权，去「我的」账号里授权同步"
                return
            }
            let system = MPMusicPlayerController.systemMusicPlayer
            system.pause()
            var tried = Set<String>()
            // 候选一：歌自带编号（资料库歌可能是 lib: 开头）
            // 候选二：资料库同一首  候选三：账号地区同一首
            for attempt in 0..<3 {
                guard token == playToken else { return }
                let label: String
                switch attempt {
                case 0:
                    if song.remoteId.hasPrefix("lib:"),
                       let pid = UInt64(song.remoteId.dropFirst(4)),
                       let item = AppleDirect.libraryItem(
                           persistentID: pid) {
                        label = "lib:\(pid)"
                        guard tried.insert(label).inserted else { continue }
                        system.setQueue(with: MPMediaItemCollection(
                            items: [item]))
                    } else if !song.remoteId.isEmpty {
                        label = song.remoteId
                        guard tried.insert(label).inserted else { continue }
                        system.setQueue(with: [song.remoteId])
                    } else { continue }
                case 1:
                    guard let item = await AppleDirect
                        .libraryMatchAsync(
                            title: song.title,
                            artist: song.artist)
                    else { continue }
                    label = "lib:\(item.persistentID)"
                    guard tried.insert(label).inserted else { continue }
                    system.setQueue(with: MPMediaItemCollection(
                        items: [item]))
                default:
                    guard let hit = await AppleDirect
                        .accountRegionMatch(
                            title: song.title, artist: song.artist,
                            durationMs: song.durationMs)
                    else { continue }
                    label = hit.remoteId
                    guard tried.insert(label).inserted else { continue }
                    system.setQueue(with: [hit.remoteId])
                }
                // prepareToPlay 回调不回来（没会员/
                // 没登录时出现过）不能一直等：6 秒
                // 没回就当这个候选播不了，换下一个，
                // 播放页不卡死在加载中
                let prepError: Error? = await withCheckedContinuation {
                    cont in
                    let lock = NSLock()
                    var done = false
                    func finish(_ error: Error?) {
                        lock.lock()
                        if done { lock.unlock(); return }
                        done = true
                        lock.unlock()
                        cont.resume(returning: error)
                    }
                    system.prepareToPlay { finish($0) }
                    DispatchQueue.global().asyncAfter(
                        deadline: .now() + 6) {
                        finish(NSError(
                            domain: "MofMusicApple", code: -1))
                    }
                }
                guard token == playToken else { return }
                if prepError != nil { continue }
                system.play()
                // 等真播起来并核对是这首
                var verified = false
                for _ in 0..<60 {
                    try? await Task.sleep(nanoseconds: 100_000_000)
                    guard token == playToken else { return }
                    if system.playbackState == .playing,
                       let item = system.nowPlayingItem,
                       appleItemMatches(item, song: song) {
                        verified = true
                        break
                    }
                    if system.playbackState == .stopped { break }
                }
                if verified {
                    appleStarting = false
                    appleActive = true
                    appleHeard = true
                    isPlaying = true
                    loading = false
                    message = ""
                    if let d = system.nowPlayingItem?
                        .playbackDuration, d > 0 {
                        duration = d
                    }
                    // 起播前在播放页拉的进度，播起来立刻落到那
                    if let target = pendingSeekTarget,
                       Date() <= pendingSeekUntil {
                        system.currentPlaybackTime = target
                        currentTime = target
                    } else {
                        let t = system.currentPlaybackTime
                        if t.isFinite, t >= 0 { currentTime = t }
                    }
                    lastAppleSyncDate = Date()
                    applyAppleModeToSystem()
                    publishWidget(force: true)
                    startCompanions(song: song, token: token,
                                    retrying: false)
                    loadLyrics(song: song, token: token)
                    warmAhead()
                    pollApple(token: token)
                    return
                }
                // 没播起来/播的不是这首：停掉换下一个候选
                system.pause()
            }
            guard token == playToken else { return }
            appleActive = false
            appleStarting = false
            isPlaying = false
            loading = false
            publishWidget(force: true)
            // 失败原因写清：未授权/没会员先说，
            // 都不是就是这首在账号地区播不了
            message = await AppleDirect.unavailableReason()
                ?? "Apple Music 播不了这首，账号地区可能没这首"
        }
    }

    /// 系统里这首是不是 Mof 当前这首：歌名本体和
    /// 歌手都对上才算，繁简都认。编号不同不算换歌
    /// （账号地区候选编号本来就可能和歌自带的不同）。
    private func appleItemMatches(_ item: MPMediaItem,
                                  song: Song) -> Bool {
        guard API.cleanTitlePublic(
                AppleDirect.hans(item.title ?? ""))
                == API.cleanTitlePublic(
                    AppleDirect.hans(song.title))
        else { return false }
        let mine = Set(API.artistTokens(
            AppleDirect.hans(song.artist)))
        let theirs = Set(API.artistTokens(
            AppleDirect.hans(item.artist ?? "")))
        return mine.isEmpty || theirs.isEmpty
            || !mine.intersection(theirs).isEmpty
    }

    /// 在 Apple Music 里切了别的歌：Mof 播放页跟着换，
    /// 歌词/封面/进度一起换，不停在上一首。
    /// 这首本来就在 Mof 队列里就跳到它那位，
    /// 不在就占当前位，下一首照原队列往下走。
    private func adoptAppleItem(_ item: MPMediaItem,
                                state: MPMusicPlaybackState) {
        let adopted = AppleDirect.song(from: item)
        guard !adopted.title.isEmpty,
              queue.indices.contains(index) else { return }
        if let existing = queue.firstIndex(
            where: { $0.key == adopted.key }) {
            index = existing
        }
        queue[index] = adopted
        lyrics = API.cachedLyrics(song: adopted) ?? []
        lyricsEmptySince = lyrics.isEmpty ? Date() : nil
        dynamicCoverKey = adopted.key
        dynamicCoverURL = ""
        clearLockArtwork()
        lockLyricLine = ""
        pendingSeekTarget = nil
        if item.playbackDuration > 0 {
            duration = item.playbackDuration
        }
        let t = MPMusicPlayerController.systemMusicPlayer
            .currentPlaybackTime
        currentTime = t.isFinite && t >= 0 ? t : 0
        clock.seekSerial += 1
        lastAppleSyncDate = Date()
        isPlaying = state == .playing
            || state == .seekingForward
            || state == .seekingBackward
        appleHeard = isPlaying
        loading = false
        message = ""
        publishWidget(force: true)
        startCompanions(song: adopted, token: playToken,
                        retrying: false)
        loadLyrics(song: adopted, token: playToken)
        warmAhead()
    }

    /// 把系统播放器的真实状态同步回播放页时钟：
    /// 播放/暂停、拉进度、切歌、重复/随机都跟。
    /// 返回 false 表示这路同步该停了（播完走下一首）。
    @discardableResult
    private func syncAppleFromSystem() -> Bool {
        guard appleActive, !appleStarting,
              let song = current, song.source == "apple"
        else { return false }
        let system = MPMusicPlayerController.systemMusicPlayer
        let state = system.playbackState
        let item = system.nowPlayingItem
        if let item, state != .stopped,
           !appleItemMatches(item, song: song) {
            adoptAppleItem(item, state: state)
            adoptAppleModeFromSystem()
            return appleActive
        }
        adoptAppleModeFromSystem()
        if state == .stopped {
            isPlaying = false
            if appleHeard {
                appleActive = false
                appleHeard = false
                handleEnded()
            }
            return false
        }
        let now = Date()
        let reported = system.currentPlaybackTime
        if reported.isFinite, reported >= 0 {
            if let target = pendingSeekTarget {
                let landed = target >= pendingSeekFrom
                    ? reported >= target - 0.45
                    : reported <= target + 0.45
                if landed || now > pendingSeekUntil {
                    pendingSeekTarget = nil
                    currentTime = reported
                }
                // 系统还没落到拉的目标：时钟停在目标，
                // 不被旧时间拽回去，歌词不闪回旧句
            } else {
                let elapsed = now.timeIntervalSince(
                    lastAppleSyncDate)
                let expected = currentTime
                    + (isPlaying && state == .playing
                       ? elapsed : 0)
                if abs(reported - expected) > 1.2 {
                    // Apple Music 里拉了进度/重播/单曲循环
                    // 回到开头：歌词直接定位，不整列飞过去
                    clock.seekSerial += 1
                }
                currentTime = reported
            }
        }
        lastAppleSyncDate = now
        if let d = item?.playbackDuration, d > 0 {
            duration = d
        }
        switch state {
        case .playing, .seekingForward, .seekingBackward:
            appleHeard = true
            isPlaying = true
            if currentTime > 0.3 { loading = false }
        case .paused, .interrupted:
            isPlaying = false
            loading = false
        default:
            break
        }
        // Apple Music 里暂停/拉进度，小组件跟着同步；
        // 没变化时 publishWidget 自己会挡掉，不重复写
        publishWidget()
        return appleActive
    }

    /// 0.25 秒跟一次系统进度（歌词逐字靠锚点推算，不用 0.1 秒刷时钟压动画）：播放页进度条和歌词
    /// 实时走；暂停时也跟，Apple Music 里拉进度
    /// 播放页立刻落到同一句。暂停/切歌另有通知即时同步。
    private func pollApple(token: Int) {
        applePollTask?.cancel()
        applePollTask = Task { @MainActor in
            while !Task.isCancelled, token == playToken,
                  appleActive {
                if !syncAppleFromSystem() { return }
                let foreground = UIApplication.shared
                    .applicationState == .active
                try? await Task.sleep(
                    nanoseconds: foreground
                        ? 250_000_000 : 500_000_000)
            }
        }
    }

    func toggle() {
        guard let song = current else { return }
        if song.source == "apple" {
            pausedByHeadphoneRemoval = false
            let system = MPMusicPlayerController.systemMusicPlayer
            // 以系统真实状态为准：Apple Music 里刚暂停，
            // Mof 这边按播放就该恢复，不被旧状态带偏
            if appleActive, system.playbackState == .playing {
                system.pause()
                isPlaying = false
                let t = system.currentPlaybackTime
                if t.isFinite, t >= 0 { currentTime = t }
                lastAppleSyncDate = Date()
            } else if appleActive {
                system.play()
                isPlaying = true
                appleHeard = true
                lastAppleSyncDate = Date()
            } else {
                retriedKeys.remove(song.key)
                startCurrent()
            }
            publishWidget(force: true)
            QuickAction.refresh(isPlaying: isPlaying,
                                hasCurrent: true)
            return
        }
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
            ensurePlaybackSession()
            avPlayer?.play()
            isPlaying = true
        }
        updateNowPlayingState()
    }

    func next(auto: Bool = false) {
        guard !queue.isEmpty else { return }
        // 下一首已无缝挂好：手动切也直接接过去，
        // 不重新拿地址重新缓冲
        if !auto, mode != .single,
           let nextIndex = gaplessIndex,
           gaplessNextIndex() == nextIndex,
           gaplessItem != nil {
            avPlayer?.advanceToNextItem()
            if avPlayer?.currentItem === gaplessItem {
                advanceGapless(to: nextIndex)
                return
            }
            clearGapless()
        }
        if mode == .shuffle {
            guard let pos = shuffleOrder.firstIndex(of: index) else { return }
            let np = pos + 1
            if np >= shuffleOrder.count {
                if auto {
                    isPlaying = false
                    publishWidget(force: true)
                    QuickAction.refresh(isPlaying: false, hasCurrent: true)
                    return
                }
                index = shuffleOrder[0]
            } else { index = shuffleOrder[np] }
        } else {
            if index + 1 >= queue.count {
                if auto {
                    isPlaying = false
                    publishWidget(force: true)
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
        pendingSeekTarget = target
        pendingSeekFrom = currentTime
        pendingSeekUntil = Date().addingTimeInterval(
            appleStarting ? 15 : 2.5)
        clock.seekSerial += 1
        if current?.source == "apple" {
            // 播放页拉进度立刻写进系统播放器，Apple Music
            // 里同一位置；还没起播完先记目标，播起来落过去。
            // 落稳前同步不许拿旧时间把歌词拽回去。
            if appleActive {
                MPMusicPlayerController.systemMusicPlayer
                    .currentPlaybackTime = target
            }
            currentTime = target
            lastAppleSyncDate = Date()
            publishWidget(force: true)
            return
        }
        avPlayer?.seek(to: CMTime(seconds: target, preferredTimescale: 600),
                       toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] finished in
            Task { @MainActor in
                guard let self, finished,
                      self.pendingSeekTarget == target else { return }
                self.pendingSeekTarget = nil
            }
        }
        currentTime = target
        updateNowPlayingState()
        if duration - target < 20 {
            prepareGapless(token: playToken)
        }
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

    /// 锁屏控件实时歌词：系统没有歌词字段，当前句放标题位，
    /// 歌名歌手放歌手位；没歌词/前奏照旧歌名歌手。
    private var lockLyricText: String {
        var text = ""
        for line in lyrics {
            if line.time <= currentTime + 0.15 {
                if !line.text.isEmpty { text = line.text }
            } else { break }
        }
        return text
    }
    private func lockTitleArtist(song: Song) -> (String, String) {
        let lyric = lockLyricText
        if lyric.isEmpty { return (song.title, song.artist) }
        return (lyric, "\(song.title) · \(song.artist)")
    }
    /// 把当前歌和整首歌词时间表写给桌面小组件：
    /// 小组件只显示当前一句、按时间表自己换句。
    /// 切歌、播放/暂停、拉进度、歌词刚加载好时才真写，
    /// 其余时候签名对上就直接返回，不抢滑动和播放。
    private func publishWidget(force: Bool = false) {
        guard let song = current else { return }
        let now = Date()
        // 封面色先用本地记下的/本地封面当场算，不等网络；
        // 还没有就后台下小图取色，取到后签名变了，
        // 周期回调下一次就会把新色写给小组件。
        let entry = MontageColorCache.seed(cover: song.cover)
        if entry == nil, !song.cover.isEmpty,
           widgetColorTriedCover != song.cover {
            widgetColorTriedCover = song.cover
            let cover = song.cover
            Task.detached(priority: .utility) {
                var data: Data? = nil
                if AppleDirect.isLibraryCover(cover) {
                    data = AppleDirect.libraryCoverData(ref: cover)
                } else if let url = API.webURL(
                    CoverMemory.largeURL(cover, pixels: 300)),
                          let (raw, resp) = try? await URLSession
                            .shared.data(from: url),
                          (resp as? HTTPURLResponse)?
                            .statusCode == 200 {
                    data = raw
                }
                guard let data,
                      let img = downsampledImage(data: data,
                                                 maxPixel: 48),
                      let got = MontageColorCache.entry(from: img)
                else { return }
                MontageColorCache.store(cover: cover, entry: got)
            }
        }
        // 签名把歌、歌手、封面、封面色、播放状态、
        // 整份歌词都算进去：以前只算歌词条数和首尾时间，
        // 封面换了/歌词换了同条数时小组件一直是旧的。
        var lyricHash = Hasher()
        for line in lyrics {
            lyricHash.combine(line.time)
            lyricHash.combine(line.text)
        }
        let signature = song.key
            + "|\(song.title)|\(song.artist)|\(song.cover)"
            + "|\(entry.map { "\($0.r),\($0.g),\($0.b)" } ?? "-")"
            + "|\(isPlaying)|\(Int(duration))"
            + "|\(lyrics.count)|\(lyricHash.finalize())"
        // 位置和上次写的对不上（拉了进度/切了歌）也要重写；
        // 正常播放位置自己往前走，不算跳。
        let expected = widgetPublishedPosition
            + (isPlaying
               ? now.timeIntervalSince(widgetPublishedAt) : 0)
        let jumped = abs(currentTime - expected) > 2
        guard force || signature != widgetSignature || jumped
        else { return }
        widgetSignature = signature
        widgetPublishedAt = now
        widgetPublishedPosition = currentTime
        WidgetStore.save(WidgetSnapshot(
            title: song.title,
            artist: song.artist,
            isPlaying: isPlaying,
            position: currentTime,
            updatedAt: now,
            duration: duration,
            lines: lyrics.compactMap { line in
                line.text.isEmpty ? nil
                    : WidgetSnapshot.Line(time: line.time,
                                          text: line.text)
            },
            coverRed: entry?.r,
            coverGreen: entry?.g,
            coverBlue: entry?.b))
    }

    private func updateLockLyric() {
        publishWidget()
        guard !appleActive, let song = current else { return }
        let lyric = lockLyricText
        guard lyric != lockLyricLine else { return }
        lockLyricLine = lyric
        guard var info = MPNowPlayingInfoCenter.default()
            .nowPlayingInfo else {
            // 信息被系统清了：整份补发，不许直接放弃，
            // 不然歌在响岛上没这首
            if isPlaying { republishNowPlaying() }
            return
        }
        let (title, artist) = lockTitleArtist(song: song)
        info[MPMediaItemPropertyTitle] = title
        info[MPMediaItemPropertyArtist] = artist
        if duration > 0 {
            info[MPMediaItemPropertyPlaybackDuration] = duration
        }
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
        info[MPNowPlayingInfoPropertyPlaybackRate] =
            isPlaying ? 1.0 : 0.0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState =
            isPlaying ? .playing : .paused
    }

    private func updateNowPlaying(song: Song) {
        publishWidget()
        if appleActive || song.source == "apple" { return }
        let (lockTitle, lockArtist) = lockTitleArtist(song: song)
        lockLyricLine = lockLyricText
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: lockTitle,
            MPMediaItemPropertyArtist: lockArtist,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0,
            // 标明是音频：系统岛认准这是本 App 的播放，
            // 点岛/封面才跳回 App，不标会被当普通信息摆着
            MPNowPlayingInfoPropertyMediaType:
                MPNowPlayingInfoMediaType.audio.rawValue,
        ]
        // 锁屏 3:4 全屏封面先挂上；这函数会被封面匹配等事
        // 反复调，不带上会被这次重写冲掉。
        ensureLockArtwork(song: song)
        if lockArtworkID.hasPrefix(song.key + "|") {
            for (k, v) in lockArtworkInfo { info[k] = v }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        // 告诉系统现在在播，耳机单击才知道该发暂停还是恢复
        MPNowPlayingInfoCenter.default().playbackState =
            isPlaying ? .playing : .paused
        QuickAction.refresh(isPlaying: isPlaying, hasCurrent: true)
        if !song.cover.isEmpty,
           let url = API.webURL(CoverMemory.largeURL(song.cover,
                                                     pixels: 1024)) {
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
                   let img = downsampledImage(data: data, maxPixel: 1024) {
                    // 静态图给完整方形大图：系统岛/控件中心
                    // 摆的是方形位，3:4 图在那会被裁掉上下；
                    // 锁屏全屏走下面 3:4 动态封面，不靠这张
                    let shown = Self.squareCoverImage(
                        image: img,
                        size: CGSize(width: 1024, height: 1024)) ?? img
                    let art = MPMediaItemArtwork(boundsSize: shown.size) { _ in shown }
                    await MainActor.run { [weak self] in
                        guard let self, self.current?.key == key
                        else { return }
                        var now = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? info
                        now[MPMediaItemPropertyArtwork] = art
                        MPNowPlayingInfoCenter.default().nowPlayingInfo = now
                    }
                }
            }
        }
    }

    // MARK: 锁屏全屏封面（只挂 3:4）

    /// 参照 Antunes 的锁屏做法自己写：第一次发布曲目信息时
    /// 就把 3:4 动态封面对象挂上，预览/视频用请求回调后喂；
    /// 只给 3:4 不给 1:1，系统才进全屏，不停在方封面。
    /// 有真动态封面优先裁成 3:4，没有就拿封面图生成 3:4
    /// （虚化底 + 完整封面居中、上下渐隐），每首都能全屏。
    private func registerLockArtwork(song: Song, id: String,
                                     box: LockArtworkBox,
                                     squareBox: LockArtworkBox) {
        lockArtworkID = id
        lockArtworkBox = box
        lockSquareBox = squareBox
        lockArtworkInfo = [:]
        guard #available(iOS 26.0, *) else { return }
        let supported = MPNowPlayingInfoCenter
            .supportedAnimatedArtworkKeys
        // 两份都挂：锁屏全屏用 3:4，系统岛方形位用 1:1
        // 完整方形大图，不拿 3:4 去裁、也不拿方形占锁屏
        if supported.contains(
            MPNowPlayingInfoProperty3x4AnimatedArtwork) {
            lockArtworkInfo[MPNowPlayingInfoProperty3x4AnimatedArtwork] =
                MPMediaItemAnimatedArtwork(
                    artworkID: id + "|3x4",
                    previewImageRequestHandler: { _, completion in
                        box.requestPreview(completion)
                    },
                    videoAssetFileURLRequestHandler: { _, completion in
                        box.requestFile(completion)
                    })
        }
        if supported.contains(
            MPNowPlayingInfoProperty1x1AnimatedArtwork) {
            lockArtworkInfo[MPNowPlayingInfoProperty1x1AnimatedArtwork] =
                MPMediaItemAnimatedArtwork(
                    artworkID: id + "|1x1",
                    previewImageRequestHandler: { _, completion in
                        squareBox.requestPreview(completion)
                    },
                    videoAssetFileURLRequestHandler: { _, completion in
                        squareBox.requestFile(completion)
                    })
        }
    }

    private func publishLockArtwork() {
        guard var now = MPNowPlayingInfoCenter.default()
            .nowPlayingInfo else {
            if isPlaying { republishNowPlaying() }
            return
        }
        for (k, v) in lockArtworkInfo { now[k] = v }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = now
    }

    private func ensureLockArtwork(song: Song) {
        if lockArtworkID.hasPrefix(song.key + "|dynamic|") { return }
        let id = song.key + "|cover|" + song.cover
        if lockArtworkID == id { return }
        prepareGeneratedLockArtwork(song: song, id: id, publish: false)
    }

    private func applyDynamicCover(song: Song, url: String) {
        dynamicCoverURL = url
        guard !url.isEmpty, let remote = API.webURL(url) else {
            lockDynamicTask?.cancel()
            ensureLockArtwork(song: song)
            publishLockArtwork()
            return
        }
        let id = song.key + "|dynamic|" + url
        if lockArtworkID == id { return }
        // 动态视频备好前先挂封面生成的 3:4。以前先把空的
        // 动态对象挂给系统等下载导出，系统等不到资产就
        // 退回方形静态卡，锁屏看着就是方封面。
        ensureLockArtwork(song: song)
        publishLockArtwork()
        lockDynamicTask?.cancel()
        lockDynamicTask = Task(priority: .utility) { [weak self] in
            let made = await Self.makeLockArtwork(song: song,
                                                  remote: remote)
            guard !Task.isCancelled, let self,
                  self.current?.key == song.key,
                  self.dynamicCoverURL == url else { return }
            // 备不出来就留着生成的 3:4，不换、不掉回方封面
            guard let made else { return }
            self.lockArtworkTask?.cancel()
            let box = LockArtworkBox()
            box.setPreview(made.preview)
            box.setFile(made.file)
            let squareBox = LockArtworkBox()
            squareBox.setPreview(made.squarePreview)
            squareBox.setFile(made.squareFile)
            self.registerLockArtwork(song: song, id: id, box: box,
                                     squareBox: squareBox)
            self.publishLockArtwork()
        }
    }

    private func prepareGeneratedLockArtwork(song: Song, id: String,
                                             publish: Bool) {
        lockArtworkTask?.cancel()
        let box = LockArtworkBox()
        let squareBox = LockArtworkBox()
        registerLockArtwork(song: song, id: id, box: box,
                            squareBox: squareBox)
        if publish { publishLockArtwork() }
        lockArtworkTask = Task(priority: .utility) { [weak self] in
            await Self.fillGeneratedLockArtwork(
                song: song, box: box, squareBox: squareBox)
            guard let self, self.lockArtworkID == id else { return }
        }
    }

    private func clearLockArtwork() {
        lockDynamicTask?.cancel()
        lockDynamicTask = nil
        lockArtworkTask?.cancel()
        lockArtworkTask = nil
        lockArtworkBox?.fail()
        lockArtworkBox = nil
        lockSquareBox?.fail()
        lockSquareBox = nil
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

    /// 封面图生成 3:4：预览图先喂系统，视频随后生成再喂。
    private nonisolated static func fillGeneratedLockArtwork(
        song: Song, box: LockArtworkBox, squareBox: LockArtworkBox
    ) async {
        guard let image = await lockCoverImage(song: song) else {
            box.fail(); squareBox.fail(); return
        }
        box.setPreview(lockComposition(
            image: image, size: CGSize(width: 768, height: 1024)))
        squareBox.setPreview(squareCoverImage(
            image: image, size: CGSize(width: 1024, height: 1024)))
        box.setFile(await generatedLockVideo(
            song: song, image: image,
            size: CGSize(width: 900, height: 1200), tag: "tall"))
        squareBox.setFile(await generatedLockVideo(
            song: song, image: image,
            size: CGSize(width: 900, height: 900), tag: "square"))
    }

    /// 完整方形大图：封面整张放进方形，不裁边；
    /// 本身方形的直接铺满，非方形的虚化底衬完整图。
    private nonisolated static func squareCoverImage(
        image: UIImage, size: CGSize
    ) -> UIImage? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format)
            .image { ctx in
                let rect = CGRect(origin: .zero, size: size)
                averageColor(image: image).setFill(); ctx.fill(rect)
                let scale = min(size.width / max(image.size.width, 1),
                                size.height / max(image.size.height, 1))
                let w = image.size.width * scale
                let h = image.size.height * scale
                image.draw(in: CGRect(x: (size.width - w) / 2,
                                      y: (size.height - h) / 2,
                                      width: w, height: h))
            }
    }

    private nonisolated static func lockCoverImage(
        song: Song
    ) async -> UIImage? {
        let coverKey = "cover:" + CoverMemory.normalize(song.cover)
        if let data = DiskCache.cover.data(for: coverKey),
           let img = downsampledImage(data: data, maxPixel: 1024) {
            return img
        }
        guard !song.cover.isEmpty,
              let url = API.webURL(CoverMemory.largeURL(song.cover,
                                                        pixels: 1024)),
              let (data, resp) = try? await URLSession.shared.data(
                from: url),
              (resp as? HTTPURLResponse)?.statusCode == 200
        else { return nil }
        return downsampledImage(data: data, maxPixel: 1024)
    }

    /// 封面平均色：锁屏上下取色铺满，系统控件/状态栏跟着适配。
    private nonisolated static func averageColor(
        image: UIImage
    ) -> UIColor {
        guard let cg = image.cgImage else { return .darkGray }
        let ci = CIImage(cgImage: cg)
        let filter = CIFilter(name: "CIAreaAverage",
                              parameters: [
                                kCIInputImageKey: ci,
                                kCIInputExtentKey: CIVector(
                                    cgRect: ci.extent)])
        guard let out = filter?.outputImage else { return .darkGray }
        var pixel = [UInt8](repeating: 0, count: 4)
        CIContext().render(
            out, toBitmap: &pixel, rowBytes: 4,
            bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
            format: .RGBA8,
            colorSpace: CGColorSpaceCreateDeviceRGB())
        return UIColor(red: CGFloat(pixel[0]) / 255,
                       green: CGFloat(pixel[1]) / 255,
                       blue: CGFloat(pixel[2]) / 255, alpha: 1)
    }

    /// 3:4 画面：同图虚化铺满打底取色，完整封面居中，
    /// 上下边缘渐隐进虚化底，不留方框硬边。
    private nonisolated static func lockComposition(
        image: UIImage, size: CGSize
    ) -> UIImage? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format)
            .image { ctx in
                let rect = CGRect(origin: .zero, size: size)
                // 上下先用封面平均色铺满取色，不留黑边
                Self.averageColor(image: image).setFill(); ctx.fill(rect)
                // 虚化底：放大铺满后高斯虚化
                if let cg = image.cgImage {
                    let ci = CIImage(cgImage: cg)
                    let scale = max(size.width / ci.extent.width,
                                    size.height / ci.extent.height)
                    let scaled = ci.transformed(by: CGAffineTransform(
                        scaleX: scale, y: scale))
                    let dx = (size.width - scaled.extent.width) / 2
                        - scaled.extent.origin.x
                    let dy = (size.height - scaled.extent.height) / 2
                        - scaled.extent.origin.y
                    let placed = scaled.transformed(
                        by: CGAffineTransform(translationX: dx, y: dy))
                    let blurred = placed.clampedToExtent()
                        .applyingFilter("CIGaussianBlur",
                                        parameters: [kCIInputRadiusKey: 42.0])
                        .applyingFilter("CIColorControls",
                                        parameters: [
                                            kCIInputSaturationKey: 1.3,
                                            kCIInputBrightnessKey: 0.03])
                        .cropped(to: rect)
                    if let out = CIContext().createCGImage(
                        blurred, from: rect) {
                        UIImage(cgImage: out).draw(in: rect)
                    }
                }
                // 只在底部轻压暗让系统控件好读，上下保留封面色
                let shadeColors = [UIColor.clear.cgColor,
                                   UIColor.clear.cgColor,
                                   UIColor.black.withAlphaComponent(0.30).cgColor] as CFArray
                if let shade = CGGradient(
                    colorsSpace: CGColorSpaceCreateDeviceRGB(),
                    colors: shadeColors,
                    locations: [0, 0.62, 1]) {
                    ctx.cgContext.drawLinearGradient(
                        shade, start: .zero,
                        end: CGPoint(x: 0, y: size.height),
                        options: [])
                }
                // 前景封面整宽居中，上下渐隐
                let fgW = size.width
                let fgH = fgW * image.size.height
                    / max(image.size.width, 1)
                let fgRect = CGRect(x: 0, y: (size.height - fgH) / 2,
                                    width: fgW, height: fgH)
                let cg = ctx.cgContext
                cg.saveGState()
                let fade = min(150, fgH * 0.16)
                let colors = [UIColor.clear.cgColor,
                              UIColor.black.cgColor,
                              UIColor.black.cgColor,
                              UIColor.clear.cgColor] as CFArray
                let stops: [CGFloat] = [
                    0, fade / max(fgH, 1),
                    1 - fade / max(fgH, 1), 1]
                if let grad = CGGradient(
                    colorsSpace: CGColorSpaceCreateDeviceRGB(),
                    colors: colors, locations: stops) {
                    // 用渐变作遮罩：先画封面到透明层再 destinationIn
                    cg.beginTransparencyLayer(auxiliaryInfo: nil)
                    image.draw(in: fgRect)
                    cg.setBlendMode(.destinationIn)
                    cg.drawLinearGradient(
                        grad,
                        start: CGPoint(x: 0, y: fgRect.minY),
                        end: CGPoint(x: 0, y: fgRect.maxY),
                        options: [])
                    cg.endTransparencyLayer()
                } else {
                    image.draw(in: fgRect)
                }
                cg.restoreGState()
            }
    }

    private nonisolated static func lockArtworkDir() -> URL? {
        guard let caches = FileManager.default.urls(
            for: .cachesDirectory, in: .userDomainMask).first
        else { return nil }
        let dir = caches.appendingPathComponent(
            "LockAnimatedArtwork", isDirectory: true)
        try? FileManager.default.createDirectory(
            at: dir, withIntermediateDirectories: true)
        return dir
    }

    private nonisolated static func lockHash(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8))
            .map { String(format: "%02x", $0) }.joined().prefix(24)
            .description
    }

    /// 生成 3:4 静止视频（2 秒 30 帧，循环无接缝），缓存复用。
    private nonisolated static func generatedLockVideo(
        song: Song, image: UIImage, size: CGSize, tag: String
    ) async -> URL? {
        guard let dir = lockArtworkDir() else { return nil }
        let hash = lockHash(song.key + "|cover-v3|" + song.cover)
        let file = dir.appendingPathComponent(
            "\(hash)-cover-\(tag).mp4")
        let cached = ((try? FileManager.default.attributesOfItem(
            atPath: file.path)[.size] as? NSNumber)?.int64Value ?? 0)
        if cached > 10_000 { return file }
        let frame = tag == "square"
            ? squareCoverImage(image: image, size: size)
            : lockComposition(image: image, size: size)
        guard let frame, let cg = frame.cgImage else { return nil }
        let width = Int(size.width), height = Int(size.height)
        let tmp = file.appendingPathExtension("tmp.mp4")
        try? FileManager.default.removeItem(at: tmp)
        guard let writer = try? AVAssetWriter(outputURL: tmp,
                                              fileType: .mp4)
        else { return nil }
        let settings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 2_500_000,
                AVVideoMaxKeyFrameIntervalKey: 30,
                AVVideoExpectedSourceFrameRateKey: 30,
            ],
        ]
        let input = AVAssetWriterInput(mediaType: .video,
                                       outputSettings: settings)
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String:
                    kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey as String: width,
                kCVPixelBufferHeightKey as String: height,
            ])
        guard writer.canAdd(input) else { return nil }
        writer.add(input)
        guard writer.startWriting() else { return nil }
        writer.startSession(atSourceTime: .zero)
        var buffer: CVPixelBuffer?
        let attrs: [String: Any] = [
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
        ]
        guard CVPixelBufferCreate(kCFAllocatorDefault, width, height,
                                  kCVPixelFormatType_32BGRA,
                                  attrs as CFDictionary, &buffer)
                == kCVReturnSuccess, let buffer else {
            writer.cancelWriting(); return nil
        }
        CVPixelBufferLockBaseAddress(buffer, [])
        if let base = CVPixelBufferGetBaseAddress(buffer),
           let ctx = CGContext(
            data: base, width: width, height: height,
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
                | CGBitmapInfo.byteOrder32Little.rawValue) {
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: width,
                                    height: height))
        }
        CVPixelBufferUnlockBaseAddress(buffer, [])
        for frameIndex in 0..<60 {
            while !input.isReadyForMoreMediaData {
                try? await Task.sleep(nanoseconds: 5_000_000)
                if Task.isCancelled { writer.cancelWriting(); return nil }
            }
            adaptor.append(buffer, withPresentationTime:
                CMTime(value: Int64(frameIndex), timescale: 30))
        }
        input.markAsFinished()
        await withCheckedContinuation { cont in
            writer.finishWriting { cont.resume() }
        }
        let got = ((try? FileManager.default.attributesOfItem(
            atPath: tmp.path)[.size] as? NSNumber)?.int64Value ?? 0)
        guard writer.status == .completed, got > 10_000 else {
            try? FileManager.default.removeItem(at: tmp); return nil
        }
        try? FileManager.default.removeItem(at: file)
        guard (try? FileManager.default.moveItem(at: tmp, to: file))
                != nil else { return nil }
        pruneLockArtwork(dir: dir, keepPrefix: hash)
        return file
    }

    /// 真动态封面备两版：锁屏 3:4 + 系统岛 1:1 完整方形。
    /// 比例对上直接用原文件，否则居中裁到目标比例导出。
    private nonisolated static func makeLockArtwork(
        song: Song, remote: URL
    ) async -> (preview: UIImage?, file: URL,
                squarePreview: UIImage?, squareFile: URL)? {
        guard let dir = lockArtworkDir() else { return nil }
        let hash = lockHash(song.key + "|v3|" + remote.absoluteString)
        let isHLS = remote.pathExtension.lowercased() == "m3u8"
        let ext = ["mp4", "mov", "m4v"].contains(
            remote.pathExtension.lowercased())
            ? remote.pathExtension.lowercased() : "mp4"
        let sourceFile = dir.appendingPathComponent(
            "\(hash)-source.\(ext)")
        let assetURL: URL
        if isHLS {
            assetURL = remote
        } else {
            guard await downloadLockVideo(remote: remote,
                                          to: sourceFile)
            else { return nil }
            assetURL = sourceFile
        }
        let asset = AVURLAsset(url: assetURL)
        guard let track = try? await asset.loadTracks(
                withMediaType: .video).first,
              let natural = try? await track.load(.naturalSize),
              natural.width > 0, natural.height > 0,
              let preferred = try? await track.load(
                .preferredTransform)
        else { return nil }
        let fps = (try? await track.load(.nominalFrameRate)) ?? 0
        let duration = (try? await asset.load(.duration)) ?? .zero
        let hasAudio = !((try? await asset.loadTracks(
            withMediaType: .audio)) ?? []).isEmpty
        let shown = CGRect(origin: .zero, size: natural)
            .applying(preferred)
        let aspect = abs(shown.width) / max(abs(shown.height), 1)

        func variant(target: CGSize, suffix: String) async -> URL? {
            let want = target.width / target.height
            let direct = !isHLS && !hasAudio && fps <= 60.5
                && abs(aspect - want) < 0.03
            if direct { return sourceFile }
            let file = dir.appendingPathComponent(
                "\(hash)-\(suffix).mp4")
            let ready = ((try? FileManager.default.attributesOfItem(
                atPath: file.path)[.size] as? NSNumber)?
                .int64Value ?? 0) > 10_000
            if ready, await Self.lockFileAspect(file, want) { return file }
            let ok = await Self.exportLockVideo(
                asset: asset, track: track, natural: natural,
                preferred: preferred, fps: fps,
                duration: duration, target: target, to: file)
            return ok ? file : nil
        }

        guard let tall = await variant(
                target: CGSize(width: 900, height: 1200),
                suffix: "tall"),
              let square = await variant(
                target: CGSize(width: 900, height: 900),
                suffix: "square")
        else { return nil }
        // 喂给系统前验真比例：旧缓存方文件/导出错位都不许挂
        guard await lockFileAspect(tall, 0.75),
              await lockFileAspect(square, 1.0),
              let preview = lockPreviewImage(
                file: tall, size: CGSize(width: 768, height: 1024)),
              abs(preview.size.width
                  / max(preview.size.height, 1) - 0.75) < 0.03,
              let squarePreview = lockPreviewImage(
                file: square, size: CGSize(width: 1024, height: 1024)),
              abs(squarePreview.size.width
                  / max(squarePreview.size.height, 1) - 1.0) < 0.03
        else { return nil }
        pruneLockArtwork(dir: dir, keepPrefix: hash)
        return (preview, tall, squarePreview, square)
    }

    private nonisolated static func lockFileAspect(
        _ file: URL, _ want: CGFloat
    ) async -> Bool {
        let asset = AVURLAsset(url: file)
        guard let track = try? await asset.loadTracks(
                withMediaType: .video).first,
              let natural = try? await track.load(.naturalSize),
              let preferred = try? await track.load(
                .preferredTransform)
        else { return false }
        let shown = CGRect(origin: .zero, size: natural)
            .applying(preferred)
        guard shown.width != 0, shown.height != 0 else { return false }
        return abs(abs(shown.width) / abs(shown.height) - want) < 0.03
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

    /// 居中裁成 3:4 导出（只留画面、最多 30 秒、最高 30 帧）。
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
        file: URL, size: CGSize
    ) -> UIImage? {
        let generator = AVAssetImageGenerator(
            asset: AVURLAsset(url: file))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = size
        guard let cg = try? generator.copyCGImage(
            at: .zero, actualTime: nil) else { return nil }
        return UIImage(cgImage: cg)
    }

    /// 锁屏封面缓存别越攒越大：当前这首留着，其余封顶 150MB。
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
            total += size
            if f.lastPathComponent.hasPrefix(keepPrefix) { continue }
            if total > 150_000_000 { try? fm.removeItem(at: f) }
        }
    }

    private func updateNowPlayingState() {
        publishWidget()
        if appleActive { return }
        guard var info = MPNowPlayingInfoCenter.default().nowPlayingInfo else {
            // 信息没了就整份补发（暂停状态也补，岛上摆暂停），
            // 以前直接放弃，暂停再继续也上不了岛
            if let song = current {
                updateNowPlaying(song: song)
            }
            return
        }
        if let song = current {
            let (title, artist) = lockTitleArtist(song: song)
            info[MPMediaItemPropertyTitle] = title
            info[MPMediaItemPropertyArtist] = artist
            lockLyricLine = lockLyricText
        }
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

/// 迷你封面藏/露单独一个小状态：以前挂在 AppState 上，
/// 打开/退出播放页一改它，整棵视图树（歌单千首列表
/// 在内）全重算，退出后列表停一下。现在只有迷你
/// 控件自己听它，别的页面不陪跑。
final class MiniCoverFlyState: ObservableObject {
    static let shared = MiniCoverFlyState()
    @Published var hidden = false
}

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
    @Published var coverCacheGB: Double = 2     // 封面缓存上限单独设，1-5 或自定义
    @Published var coverCacheCustom: Bool = false
    // 默认预设（她 2026-12-18 定的）：没选过就按这些，选过记住选择
    @Published var songCoverOn: Bool = true     // 歌单内歌曲封面默认开
    // 收藏到歌单：存目标歌单 id，导入/自建/Mof歌单都可选；
    // "liked" 是我喜欢的音乐，老值 "mof" 按第一个歌单（Mof歌单）算
    @Published var favTarget: String = "mof" { didSet { rebuildFavoriteKeys() } }
    @Published var homeMode: String = "推荐"     // 主页模式默认推荐
    @Published var homeStyle: String = "默认"    // 主页样式默认「默认」
    @Published var homeRecommendMode: String = "每日推荐"  // 首页歌曲推荐：每日推荐/无限
    // 小组件歌单默认每日推荐；设置里可改成任意歌单。
    // 远程歌单另存一份信息，切账号/冷启动还没拉歌单时
    // 也认得选的是哪一单、能直接拿歌。
    @Published var widgetPlaylist: String = "daily"
    @Published var widgetPlaylistInfo: PlaylistInfo? = nil
    @Published var playerStyle: String = "经典"  // 播放器样式默认经典
    @Published var landStyle: String = "跟随"    // 横屏播放样式默认跟随
    @Published var forceFullscreen: Bool = false  // 强制全屏隐藏状态栏，默认关
    @Published var lyricLeft: Bool = true       // 歌词居左默认开；封面页歌词常开、无开关
    @Published var autoDownload: Bool = true    // 音频下载：播过的歌自动下载到本地，默认开
    @Published var gaplessOn: Bool = true       // 切歌无缝衔接默认开
    @Published var islandMascotOn: Bool = true  // 灵动岛团子默认开
    @Published var islandEyeSize: String = "小眼睛"  // 团子眼睛默认小眼睛
    @Published var audioQuality: String = "标准"  // 音质默认标准
    @Published var selectedSources: [String] = MusicSource.enabled() // 播放音源，默认全开
    @Published var toast: String = ""
    // 图标长按「搜索」等快捷菜单要切的页，ContentView 收到就切
    @Published var pendingTab: Int? = nil
    /// 语音「搜索xxx」：切到搜索页后 SearchView 消费并出结果
    @Published var pendingSearchQuery: String? = nil
    @Published var pendingSearchSource: String? = nil
    // 图标长按菜单待执行项：冷启动先记下，ContentView 上屏就真执行；
    // 后台点进来 ContentView 还在，onChange 立刻执行。不再只打开 App。
    @Published var pendingQuickAction: String? = nil
    // 长按「搜索」要先关播放页才看得见搜索页；「我喜欢」播了打开播放页
    @Published var pendingPlayerVisible: Bool? = nil
    /// 语音「打开设置/打开账号」：切到我的页后由 MineView 打开
    @Published var pendingSettings = false
    @Published var pendingAccounts = false
    /// 语音「查看艺人/查看专辑」：根视图查当前歌艺人后打开
    @Published var pendingVoiceArtist = false
    @Published var pendingVoiceAlbums = false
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
    // 迷你封面藏/露在 MiniCoverFlyState，不挂这里
    // （挂这里一改整树重算，见那个类注释）。
    // 五平台账号（凭证只存 Keychain）：当前账号的歌单/收藏跟随切换
    @Published var accounts: [MusicAccount] = AccountStore.all()
    @Published var activeAccountId: String = AccountStore.active()?.id ?? ""
    @Published var accountPlaylists: [PlaylistInfo] = []
    @Published var accountLikedSongs: [Song] = []
    @Published var accountLikedKeys: Set<String> = []
    @Published var accountLoading = false
    private var accountEpoch = 0
    var activeAccount: MusicAccount? {
        accounts.first { $0.id == activeAccountId } ?? accounts.first
    }
    var accountLikedPlaylist: PlaylistInfo? {
        accountPlaylists.first { $0.liked }
    }
    func refreshAccounts() {
        accounts = AccountStore.all()
        activeAccountId = AccountStore.active()?.id ?? ""
    }
    private var lastAccountRefreshAt: Double = 0
    /// 歌单页/收藏弹窗打开时调：超过一分钟没刷新就后台拿最新
    /// 歌单列表、封面、首数，界面自己跟着换，不堵打开
    func refreshAccountDataIfStale() {
        guard activeAccount != nil, !accountLoading else { return }
        guard Date().timeIntervalSince1970 - lastAccountRefreshAt > 60
        else { return }
        refreshAccountData()
    }
    /// 歌单详情拿到最新封面/首数后，回写歌单列表那份，
    /// 列表页、主页大图、收藏弹窗不再摆旧封面旧首数
    func updatePlaylistMeta(_ pl: PlaylistInfo, cover: String,
                            count: Int) {
        func fix(_ list: inout [PlaylistInfo]) -> Bool {
            guard let i = list.firstIndex(where: {
                $0.id == pl.id && $0.source == pl.source
                    && $0.remoteId == pl.remoteId
                    && $0.accountId == pl.accountId
            }) else { return false }
            var changed = false
            if !cover.isEmpty, list[i].cover != cover {
                list[i].cover = cover; changed = true
            }
            if count > 0, list[i].count != count {
                list[i].count = count; changed = true
            }
            return changed
        }
        // 没变不赋值：直接改 @Published 数组哪怕值一样
        // 也发通知，整树陪着重算，刚进歌单就卡一下。
        // 先改副本，真变了才写回。
        var aList = accountPlaylists
        if fix(&aList) { accountPlaylists = aList }
        var bList = syncedPlaylists
        if fix(&bList) {
            syncedPlaylists = bList
            save()
        }
    }
    func refreshAccountData() {
        lastAccountRefreshAt = Date().timeIntervalSince1970
        refreshAccounts()
        guard let account = activeAccount else {
            accountPlaylists = []; accountLikedSongs = []; accountLikedKeys = []; return
        }
        accountEpoch += 1
        let epoch = accountEpoch
        accountLoading = true
        Task { [weak self] in
            let playlists = await ProviderAPI.playlists(account: account)
            guard let self, epoch == self.accountEpoch else { return }
            self.accountPlaylists = playlists
            // 我喜欢整单还没拉完，加载状态先别关：
            // 主页/我的页我喜欢等的是当前账号那份
            if account.platform == "apple" {
                // 切到 Apple 马上同步封面：歌单封面已随歌单
                // 一起回来，歌曲封面后台全抓存本地
                AppleDirect.syncAllCovers()
                // 头像抓错了：免费自签这条路 Apple 不给用户
                // 头像，以前拿歌单封面顶头像是错的。清掉那份
                // 错头像，界面摆名字首字圆（照 Apple 主页），
                // 不再拿任何封面冒充头像。
                if !account.avatar.isEmpty,
                   self.activeAccountId == account.id {
                    var updated = account
                    updated.avatar = ""
                    AccountStore.upsert(updated)
                    self.accounts = AccountStore.all()
                }
            }
            let likedPlaylist = playlists.first(where: { $0.liked })
                ?? playlists.first(where: {
                    $0.name.contains("我喜欢")
                        || $0.name.contains("最爱")
                        || $0.name.lowercased()
                            .contains("favorite")
                        || $0.name.lowercased().contains("loved")
                })
            if let liked = likedPlaylist {
                let songs = await ProviderAPI.playlistSongs(
                    account: account, playlist: liked)
                guard epoch == self.accountEpoch else { return }
                // 「我的」页我喜欢直接摆这份，不再只留 key
                // 害得登录同步了那边还是本地空收藏
                self.accountLikedSongs = songs
                self.accountLikedKeys = Set(songs.map { $0.key })
                // 我喜欢封面跟第一首、首数认整单，回写歌单列表
                if let i = self.accountPlaylists.firstIndex(
                    where: { $0.liked }) {
                    if let c = songs.first?.cover, !c.isEmpty {
                        self.accountPlaylists[i].cover = c
                    }
                    if !songs.isEmpty {
                        self.accountPlaylists[i].count = songs.count
                    }
                }
            }
            if epoch == self.accountEpoch {
                self.accountLoading = false
            }
        }
    }
    func switchAccount(_ account: MusicAccount) {
        AccountStore.setActive(id: account.id)
        accountPlaylists = []
        accountLikedSongs = []
        accountLikedKeys = []
        // 搜索默认跟随当前账号平台
        if !selectedSources.contains(account.platform) {
            setSource(account.platform, enabled: true)
        }
        refreshAccountData()
        showToast("已切换到 \(MusicSource.name(account.platform))")
    }
    func addAccount(_ account: MusicAccount) {
        AccountStore.upsert(account)
        AccountStore.setActive(id: account.id)
        if !selectedSources.contains(account.platform) {
            setSource(account.platform, enabled: true)
        }
        refreshAccountData()
        showToast("登录成功")
    }
    func removeAccount(_ account: MusicAccount) {
        AccountStore.remove(id: account.id)
        if activeAccountId == account.id {
            accountPlaylists = []; accountLikedSongs = []; accountLikedKeys = []
        }
        refreshAccountData()
        showToast("已退出该账号")
    }

    init() {
        load()
        rebuildFavoriteKeys()
        player.cacheLimitBytes = { [weak self] in
            Int64((self?.cacheGB ?? 2) * 1_000_000_000)
        }
        // 封面缓存上限单独一个数，不跟歌曲共用
        DiskCache.cover.limitBytesProvider = { [weak self] in
            Int64((self?.coverCacheGB ?? 2) * 1_000_000_000)
        }
        player.shouldAutoDownload = { [weak self] in self?.autoDownload ?? true }
        player.gaplessEnabled = { [weak self] in self?.gaplessOn ?? true }
        if !uid.isEmpty {
            // 云端拉取等首帧画完再跑，不和启动渲染抢主线程，
            // 也不在第一帧就改歌单列表
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                await self?.pullCloud()
            }
        }
        if activeAccount != nil {
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: 800_000_000)
                self?.refreshAccountData()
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
                .map { ($0.displayName, "sync:\($0.id)") }
            + localPlaylists.map { ($0.name, "local:\($0.id)") }
    }

    // 小组件歌单：默认每日推荐，当前账号歌单、网易云
    // 同步歌单、本地歌单全可选。名字带来源，免得
    // 同名歌单分不清选的是哪一单。
    private func widgetRemoteValue(_ pl: PlaylistInfo) -> String {
        "account:\(pl.accountId ?? "")|\(pl.source ?? "netease")|\(pl.remoteId ?? String(pl.id))"
    }
    private func widgetPlaylistLabel(_ pl: PlaylistInfo,
                                     group: String) -> String {
        "\(group) · \(pl.liked ? "我喜欢的音乐" : pl.displayName)"
    }
    var widgetPlaylistOptions: [(String, String)] {
        var options: [(String, String)] = [("每日推荐", "daily")]
        if let account = activeAccount {
            options += accountPlaylists.map {
                (widgetPlaylistLabel(
                    $0, group: MusicSource.name(account.platform)),
                 widgetRemoteValue($0))
            }
        }
        options += syncedPlaylists
            .filter { syncEnabled[String($0.id)] ?? true }
            .map {
                (widgetPlaylistLabel($0, group: "网易云同步"),
                 "sync:\($0.id)")
            }
        options += localPlaylists.map {
            ("本地 · \($0.name)", "local:\($0.id)")
        }
        // 选过的远程歌单不在当前列表里（切了账号/还没拉到）
        // 也留着这一项，不让设置里勾选凭空消失。
        if !options.contains(where: { $0.1 == widgetPlaylist }),
           let info = widgetPlaylistInfo {
            let group = info.source.map(MusicSource.name) ?? "歌单"
            options.append((widgetPlaylistLabel(info, group: group),
                            widgetPlaylist))
        }
        return options
    }
    var widgetPlaylistName: String {
        if widgetPlaylist == "daily" { return "每日推荐" }
        if let hit = widgetPlaylistOptions.first(
            where: { $0.1 == widgetPlaylist }) {
            return hit.0
        }
        if widgetPlaylist.hasPrefix("local:") {
            let id = String(widgetPlaylist.dropFirst("local:".count))
            if let pl = localPlaylists.first(where: { $0.id == id }) {
                return "本地 · \(pl.name)"
            }
        }
        if let info = widgetPlaylistInfo {
            return info.liked ? "我喜欢的音乐" : info.displayName
        }
        return "每日推荐"
    }
    func selectWidgetPlaylist(_ value: String) {
        widgetPlaylist = value
        if value.hasPrefix("account:") {
            widgetPlaylistInfo = accountPlaylists.first {
                widgetRemoteValue($0) == value
            } ?? widgetPlaylistInfo
        } else if value.hasPrefix("sync:"),
                  let id = Int64(value.dropFirst("sync:".count)) {
            widgetPlaylistInfo = syncedPlaylists.first { $0.id == id }
        } else {
            widgetPlaylistInfo = nil
        }
        persist()
    }

    /// 每日推荐那份歌：跟当前账号走。网易云拿真每日
    /// 推荐；别的平台先用今天缓存的那批，没有再拿
    /// 平台推荐；没账号用首页推荐。拿不到才退公开推荐，
    /// 不拿我喜欢冒充每日推荐。
    private func widgetDailySongs() async -> [Song] {
        if let account = activeAccount {
            if account.platform == "netease" {
                let daily = await NeteaseDirect.dailySongs(
                    account: account)
                if !daily.isEmpty {
                    HomeCache.saveRecommend(daily, uid: uid)
                    return daily
                }
                let cached = HomeCache.recommend(uid: uid)
                if !cached.isEmpty { return cached }
            } else if account.platform == "apple" {
                let cached = HomeCache.appleRecommend
                if !cached.isEmpty { return cached }
                let fresh = await AppleDirect.homeRecommend(
                    excluding: [], limit: 30)
                if !fresh.isEmpty {
                    HomeCache.saveAppleRecommend(fresh)
                    return fresh
                }
            } else {
                let cached = HomeCache.accountRecommend(
                    accountId: account.id)
                if !cached.isEmpty { return cached }
                var fresh: [Song] = []
                if !accountLikedSongs.isEmpty {
                    fresh = await API.styleRecommend(
                        liked: accountLikedSongs, limit: 30,
                        source: account.platform)
                }
                if fresh.isEmpty {
                    let home = await API.searchHome(
                        source: account.platform)
                    fresh = home.recommend.isEmpty
                        ? home.chart : home.recommend
                }
                fresh = fresh.filter { $0.source == account.platform }
                if !fresh.isEmpty {
                    HomeCache.saveAccountRecommend(
                        fresh, accountId: account.id)
                    return fresh
                }
            }
        } else if let account = AccountStore.account(for: "netease") {
            let daily = await NeteaseDirect.dailySongs(account: account)
            if !daily.isEmpty { return daily }
        }
        let cached = HomeCache.initialRecommend()
        if !cached.isEmpty { return cached }
        return await API.recommendSongs()
    }

    private func widgetRemoteSongs(_ pl: PlaylistInfo) async -> [Song] {
        let key: String
        if let source = pl.source, let accountId = pl.accountId {
            key = "pl-\(source)-\(accountId)-\(pl.remoteId ?? String(pl.id))"
        } else {
            key = "pl-\(pl.id)"
        }
        // 打开过的歌单先用本机整单，点小组件立刻起播，
        // 不等整单重新拉完。
        if let cached = await PlaylistCache.load(key),
           !cached.songs.isEmpty {
            return cached.songs
        }
        if let accountId = pl.accountId,
           let account = AccountStore.all().first(
               where: { $0.id == accountId }) {
            let fresh = await ProviderAPI.playlistSongs(
                account: account, playlist: pl)
            if !fresh.isEmpty {
                PlaylistCache.save(
                    key: key, name: pl.name,
                    cover: pl.cover.isEmpty
                        ? (fresh.first?.cover ?? "") : pl.cover,
                    songs: fresh)
            }
            return fresh
        }
        let fetched = await API.playlistSongs(id: pl.id)
        if !fetched.songs.isEmpty {
            PlaylistCache.save(
                key: key,
                name: fetched.name.isEmpty ? pl.name : fetched.name,
                cover: fetched.cover.isEmpty ? pl.cover : fetched.cover,
                songs: fetched.songs)
        }
        return fetched.songs
    }

    private func widgetSelectedSongs() async -> [Song] {
        if widgetPlaylist == "daily" {
            return await widgetDailySongs()
        }
        if widgetPlaylist.hasPrefix("local:") {
            let id = String(widgetPlaylist.dropFirst("local:".count))
            return localPlaylists.first { $0.id == id }?.songs ?? []
        }
        if widgetPlaylist.hasPrefix("sync:"),
           let id = Int64(widgetPlaylist.dropFirst("sync:".count)),
           let pl = syncedPlaylists.first(where: { $0.id == id })
               ?? widgetPlaylistInfo {
            return await widgetRemoteSongs(pl)
        }
        if widgetPlaylist.hasPrefix("account:") {
            let pl = accountPlaylists.first {
                widgetRemoteValue($0) == widgetPlaylist
            } ?? widgetPlaylistInfo
            if let pl { return await widgetRemoteSongs(pl) }
        }
        return []
    }

    /// 点小组件起播：从设置选的歌单起播，整单进队列
    /// （下一首还在这一单里），不打开软件。随机还是
    /// 顺序跟应用内上次选的播放模式，不写死：随机
    /// 就随机抽一首开头，顺序/单曲就从第一首开头，
    /// 后面怎么走也照那个模式（player.mode 本机记住，
    /// 冷启动点小组件也认上次选择）。选的歌单空了/
    /// 拿不到歌就退每日推荐，不点个空。
    @discardableResult
    func playWidgetPlaylistRandom() async -> Bool {
        var songs = await widgetSelectedSongs()
        if songs.isEmpty, widgetPlaylist != "daily" {
            songs = await widgetDailySongs()
        }
        songs = Self.cleanSongs(songs)
        guard !songs.isEmpty else { return false }
        var start = 0
        if player.mode == .shuffle {
            start = Int.random(in: songs.indices)
            if songs.count > 1, let current = player.current,
               songs[start].key == current.key {
                start = (start + 1) % songs.count
            }
        }
        player.play(songs: songs, startAt: start)
        return true
    }

    private func rebuildFavoriteKeys() {
        // isFavorite 每行渲染都问，查集合，不扫近千首的数组
        favoriteKeys = favTarget == "liked"
            ? Set(favorites.map { $0.key })
            : Set((favPlaylist?.songs ?? []).map { $0.key })
    }

    func isFavorite(_ song: Song) -> Bool {
        favoriteKeys.contains(song.key)
            || accountLikedKeys.contains(song.key)
    }

    func toggleFavorite(_ song: Song) {
        let intendedLiked = !isFavorite(song)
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
        syncPlatformLiked(song, liked: intendedLiked)
    }

    /// 收藏弹窗选「我喜欢的音乐」：只动喜欢列表，
    /// 不看设置里预设的收藏目标
    func toggleLikedSong(_ song: Song) {
        // 打勾认账号我喜欢那份：已在账号我喜欢里的，
        // 点一下是拿出来，不是再往本地收藏加一遍
        let inLiked = favorites.contains { $0.key == song.key }
            || accountLikedKeys.contains(song.key)
        let nowLiked = !inLiked
        if nowLiked {
            if !favorites.contains(where: { $0.key == song.key }) {
                favorites.insert(song, at: 0)
            }
            showToast("已添加到 我喜欢的音乐")
        } else {
            favorites.removeAll { $0.key == song.key }
            accountLikedSongs.removeAll { $0.key == song.key }
            showToast("已从 我喜欢的音乐 移除")
        }
        save()
        pushCloud()
        syncPlatformLiked(song, liked: nowLiked)
    }

    /// 收藏弹窗选某个本地歌单：已在里面就拿出来，
    /// 不在就加进去，云端跟着同步
    func toggleSong(_ song: Song, inLocalPlaylist playlistId: String) {
        guard let i = localPlaylists.firstIndex(
            where: { $0.id == playlistId }) else { return }
        if localPlaylists[i].songs.contains(
            where: { $0.key == song.key }) {
            localPlaylists[i].songs.removeAll { $0.key == song.key }
            showToast("已从 \(localPlaylists[i].name) 移除")
        } else {
            localPlaylists[i].songs.insert(song, at: 0)
            showToast("已添加到 \(localPlaylists[i].name)")
        }
        save()
        pushCloud()
    }

    // 同步到歌曲所在平台的「我喜欢」（有该平台账号才同步，
    // 失败只提示，不回滚本地）
    private func syncPlatformLiked(_ song: Song, liked nowLiked: Bool) {
        if AccountStore.account(for: song.source) != nil {
            if nowLiked { accountLikedKeys.insert(song.key) }
            else { accountLikedKeys.remove(song.key) }
            if activeAccount?.platform == song.source {
                accountLikedSongs.removeAll { $0.key == song.key }
                if nowLiked { accountLikedSongs.insert(song, at: 0) }
            }
            Task { [weak self] in
                let ok = await ProviderAPI.setLiked(
                    song: song, liked: nowLiked)
                if !ok {
                    self?.showToast("平台收藏同步失败")
                }
            }
        }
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
        let limit = Int64(cacheGB * 1_000_000_000)
        player.songCache.prune(limitBytes: limit,
                               keepKey: player.current?.key)
        save()
    }

    func applyCoverCacheLimit() {
        let limit = Int64(coverCacheGB * 1_000_000_000)
        coverCache.prune(limitBytes: limit)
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
        let coverCacheGB = coverCacheGB
        let coverCacheCustom = coverCacheCustom
        let songCoverOn = songCoverOn, favTarget = favTarget
        let homeMode = homeMode, homeStyle = homeStyle
        let homeRecommendMode = homeRecommendMode
        let widgetPlaylist = widgetPlaylist
        let widgetPlaylistInfo = widgetPlaylistInfo
        let playerStyle = playerStyle, landStyle = landStyle
        let forceFullscreen = forceFullscreen
        let lyricLeft = lyricLeft, autoDownload = autoDownload
        let gaplessOn = gaplessOn
        let islandMascotOn = islandMascotOn, islandEyeSize = islandEyeSize
        let audioQuality = audioQuality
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
            d.set(coverCacheGB, forKey: "coverCacheGB")
            d.set(coverCacheCustom, forKey: "coverCacheCustom")
            d.set(songCoverOn, forKey: "songCoverOn")
            d.set(favTarget, forKey: "favTarget")
            d.set(homeMode, forKey: "homeMode")
            d.set(homeStyle, forKey: "homeStyle")
            d.set(homeRecommendMode, forKey: "homeRecommendMode")
            d.set(widgetPlaylist, forKey: "widgetPlaylist")
            if let widgetPlaylistInfo,
               let data = try? JSONEncoder().encode(widgetPlaylistInfo) {
                d.set(data, forKey: "widgetPlaylistInfo")
            } else {
                d.removeObject(forKey: "widgetPlaylistInfo")
            }
            d.set(playerStyle, forKey: "playerStyle")
            d.set(landStyle, forKey: "landStyle")
            d.set(forceFullscreen, forKey: "forceFullscreen")
            d.set(lyricLeft, forKey: "lyricLeft")
            d.set(autoDownload, forKey: "autoDownload")
            d.set(gaplessOn, forKey: "gaplessOn")
            d.set(islandMascotOn, forKey: "islandMascotOn")
            d.set(islandEyeSize, forKey: "islandEyeSize")
            d.set(audioQuality, forKey: "audioQuality")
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
        // 封面单独上限：没单独设过就先跟歌曲那个数一样，
        // 不因为升级把已有封面缓存突然清掉
        let coverGB = d.double(forKey: "coverCacheGB")
        coverCacheGB = coverGB > 0 ? coverGB : cacheGB
        coverCacheCustom = d.bool(forKey: "coverCacheCustom")
        // 没存过就用默认预设，存过才用她的选择
        songCoverOn = d.object(forKey: "songCoverOn") as? Bool ?? true
        favTarget = d.string(forKey: "favTarget") ?? "mof"
        homeMode = d.string(forKey: "homeMode") ?? "推荐"
        homeStyle = d.string(forKey: "homeStyle") ?? "默认"
        homeRecommendMode = d.string(forKey: "homeRecommendMode") ?? "每日推荐"
        widgetPlaylist = d.string(forKey: "widgetPlaylist") ?? "daily"
        if let data = d.data(forKey: "widgetPlaylistInfo") {
            widgetPlaylistInfo = try? JSONDecoder().decode(
                PlaylistInfo.self, from: data)
        }
        playerStyle = d.string(forKey: "playerStyle") ?? "经典"
        landStyle = d.string(forKey: "landStyle") ?? "跟随"
        forceFullscreen = d.object(forKey: "forceFullscreen") as? Bool ?? false
        lyricLeft = d.object(forKey: "lyricLeft") as? Bool ?? true
        autoDownload = d.object(forKey: "autoDownload") as? Bool ?? true
        gaplessOn = d.object(forKey: "gaplessOn") as? Bool ?? true
        islandMascotOn = d.object(forKey: "islandMascotOn") as? Bool ?? true
        islandEyeSize = d.string(forKey: "islandEyeSize") ?? "小眼睛"
        if !["小眼睛", "大眼睛"].contains(islandEyeSize) {
            islandEyeSize = "小眼睛"
        }
        audioQuality = d.string(forKey: "audioQuality") ?? "标准"
        if AudioQuality(rawValue: audioQuality) == nil {
            audioQuality = "标准"
        }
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
        if !["每日推荐", "无限"].contains(homeRecommendMode) {
            homeRecommendMode = "每日推荐"
        }
        if widgetPlaylist != "daily",
           !widgetPlaylist.hasPrefix("local:"),
           !widgetPlaylist.hasPrefix("sync:"),
           !widgetPlaylist.hasPrefix("account:") {
            widgetPlaylist = "daily"
            widgetPlaylistInfo = nil
        }
        if !["经典", "极简"].contains(playerStyle) { playerStyle = "经典" }
        if !["跟随", "空间", "蒙太奇"].contains(landStyle) { landStyle = "跟随" }
        if !cacheGB.isFinite || cacheGB <= 0 || cacheGB > 20 { cacheGB = 2 }
        if !coverCacheGB.isFinite || coverCacheGB <= 0
            || coverCacheGB > 20 { coverCacheGB = cacheGB }
    }

    /// 设置里勾选播放音源：至少留一个，改完清旧源缓存、
    /// 当前封面按新选择重配，搜索页跟着增减。
    func setSource(_ source: String, enabled: Bool) {
        let next = MusicSource.setEnabled(source, enabled)
        guard next != selectedSources else { return }
        selectedSources = next
        API.clearSourceCaches()
        player.refreshSourceCover()
        // 打开 Apple 音源马上同步资料库封面
        if source == "apple", enabled {
            AppleDirect.syncAllCovers()
        }
        persist()
    }

    func persist() { save() }
}
