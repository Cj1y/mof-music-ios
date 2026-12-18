import Foundation
import AVFoundation
import MediaPlayer
import UIKit
import ImageIO

// MARK: - 数据模型

struct Song: Codable, Identifiable, Hashable {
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
enum HomeCache {
    private static let recommendKey = "homeRecommendCacheV1"
    private static let playlistsKey = "homeRecommendPlaylistsCacheV1"

    static var recommend: [Song] {
        guard let data = UserDefaults.standard.data(forKey: recommendKey),
              let songs = try? JSONDecoder().decode([Song].self, from: data)
        else { return [] }
        var seen = Set<String>()
        return songs.filter { !$0.title.isEmpty && seen.insert($0.key).inserted }
    }

    static var playlists: [PlaylistInfo] {
        guard let data = UserDefaults.standard.data(forKey: playlistsKey),
              let list = try? JSONDecoder().decode([PlaylistInfo].self, from: data)
        else { return [] }
        var seen = Set<Int64>()
        return list.filter { !$0.name.isEmpty && seen.insert($0.id).inserted }
    }

    static func saveRecommend(_ songs: [Song]) {
        var seen = Set<String>()
        let clean = songs.filter { !$0.title.isEmpty && seen.insert($0.key).inserted }
        guard !clean.isEmpty, let data = try? JSONEncoder().encode(clean) else { return }
        UserDefaults.standard.set(data, forKey: recommendKey)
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

struct LyricLine: Identifiable, Hashable {
    var time: Double
    var text: String
    var translation: String = ""
    var seq: Int = 0
    var id: Int { seq }
}

// MARK: - 接口（走真站已有接口，网页版不动）

enum API {
    static let base = "https://mmmmmof.us.ci"
    static let ua = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

    static func get(_ path: String) async -> [String: Any]? {
        guard let url = URL(string: base + path) else { return nil }
        var req = URLRequest(url: url)
        req.setValue(ua, forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 20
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
                let title = (d["title"] as? String) ?? (d["song"] as? String) ?? ""
                let artist = (d["artist"] as? String) ?? (d["singer"] as? String) ?? ""
                var dur = (d["duration"] as? NSNumber)?.intValue ?? 0
                if dur == 0, let t = (d["time"] as? NSNumber)?.intValue { dur = t * 1000 }
                return Song(key: "kuwo:\(rid)", title: title, artist: artist,
                            durationMs: dur, cover: d["cover"] as? String ?? "",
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

    static func search(_ q: String, source: String, offset: Int = 0) async -> [Song] {
        switch source {
        case "qq":
            let d = await get("/api/qq-search?q=\(enc(q))")
            return parseSongs(d?["songs"], source: "qq")
        case "kuwo":
            let d = await get("/api/kuwo-search?q=\(enc(q))")
            return parseSongs(d?["songs"], source: "kuwo")
        default:
            let d = await get("/api/search?q=\(enc(q))&offset=\(offset)")
            return parseSongs(d?["songs"], source: "netease")
        }
    }

    static func searchArtists(_ q: String) async -> [ArtistInfo] {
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
        let d = await get("/api/search-home?source=\(source)")
        return (d?["chartName"] as? String ?? "排行",
                parseSongs(d?["chart"], source: source),
                parseSongs(d?["recommend"], source: source))
    }

    static func recommendSongs() async -> [Song] {
        let d = await get("/api/recommend/songs")
        return parseSongs(d?["songs"], source: "netease")
    }

    /// 同步后按喜欢的风格推荐：我喜欢里常听的歌手，每天换一批，
    /// 找这些歌手的歌，排除已喜欢的。拿不够就用普通推荐补。
    static func styleRecommend(liked: [Song]) async -> [Song] {
        var freq: [String: Int] = [:]
        for s in liked {
            for part in s.artist.split(separator: "/") {
                let name = part.trimmingCharacters(in: .whitespaces)
                if !name.isEmpty { freq[name, default: 0] += 1 }
            }
        }
        let artists = freq.sorted { $0.value > $1.value }.prefix(6).map { $0.key }
        guard !artists.isEmpty else { return await recommendSongs() }
        let day = Int(Date().timeIntervalSince1970 / 86400)
        let start = artists.isEmpty ? 0 : day % artists.count
        let rotated = Array(artists[start...]) + Array(artists[..<start])
        let likedKeys = Set(liked.map { $0.key })
        // 6 个歌手一起搜，不一个一个排队等
        let buckets: [[Song]] = await withTaskGroup(of: (Int, [Song]).self) { group in
            for (i, artist) in rotated.enumerated() {
                group.addTask {
                    let hits = await search(artist, source: "netease").filter {
                        $0.artist.lowercased().contains(artist.lowercased()) && !likedKeys.contains($0.key)
                    }
                    return (i, Array(hits.prefix(8)))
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
        if out.count < 10 {
            for s in await recommendSongs() where seen.insert(s.key).inserted {
                out.append(s)
                if out.count >= 30 { break }
            }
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

    static func artistSongs(id: Int64) async -> (name: String, cover: String, songs: [Song]) {
        let d = await get("/api/artist?id=\(id)")
        return (d?["name"] as? String ?? "", d?["cover"] as? String ?? "",
                parseSongs(d?["songs"], source: "netease"))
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
    private static let urlLock = NSLock()

    static func cachedPlayURL(key: String) -> URL? {
        urlLock.lock(); defer { urlLock.unlock() }
        guard let hit = urlCache[key], Date().timeIntervalSince(hit.at) < 300 else { return nil }
        return hit.url
    }

    private static func storePlayURL(_ url: URL, key: String) {
        urlLock.lock(); urlCache[key] = (url, Date()); urlLock.unlock()
    }

    /// 拿能播的地址：原源和严格同歌兜底两路一起拿，谁先拿到用谁，
    /// 不再等原源几秒拿不到才去兜底。同一首同时只拿一次，
    /// 提前拿还没完时点歌就等那一次，不重复发。
    static func resolveURL(song: Song) async -> URL? {
        if let hit = cachedPlayURL(key: song.key) { return hit }
        urlLock.lock()
        if let task = urlInflight[song.key] {
            urlLock.unlock()
            return await task.value
        }
        let task = Task<URL?, Never> {
            let url = await racePlayURL(song: song)
            if let url { storePlayURL(url, key: song.key) }
            urlLock.lock(); urlInflight[song.key] = nil; urlLock.unlock()
            return url
        }
        urlInflight[song.key] = task
        urlLock.unlock()
        return await task.value
    }

    private static func racePlayURL(song: Song) async -> URL? {
        await withTaskGroup(of: URL?.self, returning: URL?.self) { group in
            group.addTask { await playURL(song: song) }
            group.addTask { await sameSongFallback(song: song) }
            for await url in group {
                if let url {
                    group.cancelAll()
                    return url
                }
            }
            return nil
        }
    }

    /// 提前拿前几首的播放地址（列表打开时、播着时拿下一首），
    /// 点下去不用再等拿地址。一次最多 4 首一起拿，不刷爆接口。
    static func prefetchPlayURLs(_ songs: [Song]) async {
        var i = 0
        while i < songs.count {
            let chunk = Array(songs[i..<min(i + 4, songs.count)])
            await withTaskGroup(of: Void.self) { group in
                for song in chunk {
                    group.addTask { _ = await resolveURL(song: song) }
                }
            }
            i += 4
        }
    }

    /// 严格同歌兜底：歌名本体 + 歌手对上、时长差 ≤6 秒（短歌名 ≤4 秒），
    /// 不换翻唱/DJ/Live。酷我优先，其次网易云。
    private static func sameSongFallback(song: Song) async -> URL? {
        let title = cleanTitle(song.title)
        let artist = song.artist.split(separator: "/").first.map { String($0).trimmingCharacters(in: .whitespaces) } ?? song.artist
        func ok(_ c: Song) -> Bool {
            guard cleanTitle(c.title) == title else { return false }
            let ca = c.artist.lowercased(), sa = artist.lowercased()
            guard ca.contains(sa) || sa.contains(ca.split(separator: "/").first.map { String($0).trimmingCharacters(in: .whitespaces) } ?? ca) else { return false }
            let bad = ["dj", "live", "翻唱", "cover", "伴奏", "remix", "盗版", "pirated", "bootleg", "unofficial"]
            let ct = c.title.lowercased(), st = song.title.lowercased()
            for b in bad where ct.contains(b) != st.contains(b) { return false }
            if song.durationMs > 0 && c.durationMs > 0 {
                let limit = title.count <= 2 ? 4000 : 6000
                if abs(song.durationMs - c.durationMs) > limit { return false }
            } else { return false }
            return true
        }
        if song.source != "kuwo" {
            let hits = await search(title + artist, source: "kuwo").filter(ok)
            for hit in hits.prefix(3) {
                if Task.isCancelled { return nil }
                if let u = await playURL(song: hit) { return u }
            }
        }
        if song.source != "netease" {
            let hits = await search("\(title) \(artist)", source: "netease").filter(ok)
            for hit in hits.prefix(3) {
                if Task.isCancelled { return nil }
                if let u = await playURL(song: hit) { return u }
            }
        }
        return nil
    }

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
        if let hit = cachedPlayURL(key: song.key) { return hit }
        let url = await rawPlayURL(song: song)
        if let url { storePlayURL(url, key: song.key) }
        return url
    }

    private static func rawPlayURL(song: Song) async -> URL? {
        switch song.source {
        case "qq":
            let d = await get("/api/qq-detail?mid=\(enc(song.remoteId))")
            if let u = d?["audioUrl"] as? String, !u.isEmpty { return webURL(u) }
            return nil
        case "kuwo":
            let rid = song.remoteId.replacingOccurrences(of: "MUSIC_", with: "")
            let u = "https://mobi.kuwo.cn/mobi.s?f=web&source=kwplayercar_ar_6.0.0.9_B_jiakong_vh.apk&from=PC&type=convert_url_with_sign&br=128kmp3&rid=\(rid)&user=C_APK_guanwang_\(Int(Date().timeIntervalSince1970))"
            guard let url = URL(string: u) else { return nil }
            var req = URLRequest(url: url)
            req.setValue(ua, forHTTPHeaderField: "User-Agent")
            req.timeoutInterval = 8
            guard let (data, _) = try? await URLSession.shared.data(for: req),
                  let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  let dd = obj["data"] as? [String: Any],
                  let s = dd["url"] as? String, s != "None", !s.isEmpty,
                  !s.lowercased().contains(".flac") else { return nil }
            return webURL(s)
        default:
            let d = await get("/api/url?id=\(song.remoteId)")
            if let u = d?["url"] as? String, !u.isEmpty { return webURL(u) }
            return nil
        }
    }

    static func lyrics(song: Song) async -> [LyricLine] {
        var lrc = "", tlrc = ""
        if song.source == "qq" {
            let d = await get("/api/qq-detail?mid=\(enc(song.remoteId))")
            lrc = d?["lyric"] as? String ?? ""
        } else if song.source == "netease" {
            let d = await get("/api/lyric?id=\(song.remoteId)")
            lrc = d?["lyric"] as? String ?? ""
            tlrc = d?["tlyric"] as? String ?? ""
        }
        if lrc.isEmpty { return [] }
        let trans = parseLRC(tlrc)
        var tmap: [Int: String] = [:]
        for t in trans { tmap[Int(t.time * 10)] = t.text }
        return parseLRC(lrc).map { line in
            var l = line
            l.translation = tmap[Int(line.time * 10)] ?? ""
            return l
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
    let dir: URL
    private let defaultsKey: String
    // key -> [size, lastUsed]
    private var index: [String: [Double]] = [:]
    private var knownKeys: Set<String> = []
    private var totalCached: Int64 = 0
    private var saveWork: DispatchWorkItem?
    // 封面行并发加载会同时读写 index，不加锁字典并发改会直接闪退
    private let lock = NSLock()
    private func locked<T>(_ body: () -> T) -> T {
        lock.lock(); defer { lock.unlock() }; return body()
    }

    init(name: String) {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        dir = base.appendingPathComponent(name, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defaultsKey = "cache-index-\(name)"
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let obj = try? JSONDecoder().decode([String: [Double]].self, from: data) {
            index = obj
        }
        // 对账：文件没了的账删掉；记录不全（少于两项）的也删掉，免得 touch 越界闪退
        index = index.filter { $0.value.count >= 2 && FileManager.default.fileExists(atPath: fileURL(for: $0.key).path) }
        knownKeys = Set(index.keys)
        totalCached = index.values.reduce(0) { $0 + Int64($1.first ?? 0) }
    }

    private func fileURL(for key: String) -> URL {
        let safe = key.replacingOccurrences(of: ":", with: "_")
            .replacingOccurrences(of: "/", with: "_")
        return dir.appendingPathComponent(safe)
    }

    func cachedURL(for key: String) -> URL? {
        let u = fileURL(for: key)
        guard FileManager.default.fileExists(atPath: u.path) else { return nil }
        touch(key)
        return u
    }

    /// 只看有没有，不改账（列表行渲染时用，渲染里不能改数据）
    func peekURL(for key: String) -> URL? {
        // 列表行每次渲染都问，查内存集合，不查文件系统
        locked { knownKeys.contains(key) } ? fileURL(for: key) : nil
    }

    func fileSize(for key: String) -> Int64 {
        locked { Int64(index[key]?.first ?? 0) }
    }

    func remove(_ key: String) {
        locked {
            try? FileManager.default.removeItem(at: fileURL(for: key))
            if let old = index.removeValue(forKey: key) {
                totalCached -= Int64(old.first ?? 0)
            }
            knownKeys.remove(key)
            saveLocked()
        }
    }

    func data(for key: String) -> Data? {
        guard let u = cachedURL(for: key) else { return nil }
        return try? Data(contentsOf: u)
    }

    func store(data: Data, for key: String) {
        let u = fileURL(for: key)
        try? data.write(to: u, options: .atomic)
        locked {
            totalCached += Int64(data.count) - Int64(index[key]?.first ?? 0)
            index[key] = [Double(data.count), Date().timeIntervalSince1970]
            knownKeys.insert(key)
            saveLocked()
        }
    }

    func store(fileAt src: URL, for key: String) {
        let u = fileURL(for: key)
        try? FileManager.default.removeItem(at: u)
        guard (try? FileManager.default.moveItem(at: src, to: u)) != nil else { return }
        let size = (try? FileManager.default.attributesOfItem(atPath: u.path)[.size] as? NSNumber)?.doubleValue ?? 0
        locked {
            totalCached += Int64(size) - Int64(index[key]?.first ?? 0)
            index[key] = [size, Date().timeIntervalSince1970]
            knownKeys.insert(key)
            saveLocked()
        }
    }

    private func touch(_ key: String) {
        // 封面每行读一次都改账写盘是卡顿大头：一分钟内只记一次
        locked {
            guard var v = index[key] else { return }
            let now = Date().timeIntervalSince1970
            guard now - (v.last ?? 0) > 60 else { return }
            v[1] = now; index[key] = v; saveLocked()
        }
    }

    var totalBytes: Int64 { locked { totalCached } }
    var count: Int { locked { index.count } }

    /// 超出上限：按最久没用删，keepKey（正在播）不删
    func prune(limitBytes: Int64, keepKey: String? = nil) {
        locked {
            var total = totalCached
            if total <= limitBytes { return }
            let sorted = index.sorted { ($0.value.last ?? 0) < ($1.value.last ?? 0) }
            for (key, v) in sorted {
                if total <= limitBytes { break }
                if key == keepKey { continue }
                try? FileManager.default.removeItem(at: fileURL(for: key))
                total -= Int64(v.first ?? 0)
                index.removeValue(forKey: key)
                knownKeys.remove(key)
            }
            totalCached = total
            saveLocked()
        }
    }

    func clearAll() {
        locked {
            for key in index.keys { try? FileManager.default.removeItem(at: fileURL(for: key)) }
            index = [:]
            knownKeys = []
            totalCached = 0
            saveLocked()
        }
    }

    private func saveLocked() {
        // 索引别每存一张封面就整份编码写盘：攒 2 秒后台写一次。
        // 进程被杀最多丢最近 2 秒的账，文件还在、账对不上会被对账清掉，不崩。
        saveWork?.cancel()
        let snapshot = index
        let key = defaultsKey
        let work = DispatchWorkItem {
            if let data = try? JSONEncoder().encode(snapshot) {
                UserDefaults.standard.set(data, forKey: key)
            }
        }
        saveWork = work
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 2, execute: work)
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
        return UIImage(data: data)
    }
    let thumbOptions: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceShouldCacheImmediately: true,
        kCGImageSourceThumbnailMaxPixelSize: max(32, maxPixel),
    ]
    guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, thumbOptions as CFDictionary) else {
        return UIImage(data: data)
    }
    return UIImage(cgImage: cg)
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
    @Published var lyrics: [LyricLine] = []
    @Published var showTranslation = true
    @Published var message: String = ""

    var current: Song? { (index >= 0 && index < queue.count) ? queue[index] : nil }

    private var avPlayer: AVPlayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var shuffleOrder: [Int] = []
    private var playToken = 0
    private var cacheTask: Task<Void, Never>?
    var onSongPlayed: ((Song) -> Void)?
    var cacheLimitBytes: () -> Int64 = { 2_000_000_000 }
    var shouldAutoDownload: () -> Bool = { true }
    let songCache = DiskCache(name: "SongCache")

    init() {
        setupRemoteCommands()
    }

    func play(songs: [Song], startAt: Int) {
        guard !songs.isEmpty else { return }
        queue = songs
        index = min(max(0, startAt), songs.count - 1)
        rebuildShuffle()
        startCurrent()
    }

    func play(song: Song) { play(songs: [song], startAt: 0) }

    private func rebuildShuffle() {
        shuffleOrder = Array(queue.indices).shuffled()
        // 当前歌放随机单第一位，上一首下一首按这份固定顺序走
        if let pos = shuffleOrder.firstIndex(of: index) {
            shuffleOrder.remove(at: pos)
            shuffleOrder.insert(index, at: 0)
        }
    }

    func cycleMode() {
        switch mode {
        case .sequence: mode = .single
        case .single: mode = .shuffle; rebuildShuffle()
        case .shuffle: mode = .sequence
        }
    }

    private func startCurrent() {
        guard let song = current else { return }
        playToken += 1
        let token = playToken
        loading = true
        message = ""
        currentTime = 0
        duration = Double(song.durationMs) / 1000
        lyrics = []
        onSongPlayed?(song)
        Task {
            // 本地缓存优先：播过的歌断网也能播
            if let local = songCache.cachedURL(for: song.key), songCache.fileSize(for: song.key) > 50_000 {
                guard token == playToken else { return }
                mount(url: local, song: song, token: token)
                loadLyrics(song: song, token: token)
                prefetchNext()
                return
            }
            // 原源和严格同歌兜底两路一起拿，提前拿过的直接命中缓存
            let url = await API.resolveURL(song: song)
            guard token == playToken else { return }
            guard let finalURL = url else {
                loading = false
                message = "加载中"
                // 拿不到就自动下一首，不卡住
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                if token == playToken { next(auto: true) }
                return
            }
            mount(url: finalURL, song: song, token: token)
            loadLyrics(song: song, token: token)
            prefetchNext()
            scheduleCacheDownload(song: song, url: finalURL, token: token)
        }
    }

    /// 提前拿下一首的播放地址，切歌不用再等拿地址
    private func prefetchNext() {
        let nextIndex: Int?
        if mode == .shuffle {
            if let pos = shuffleOrder.firstIndex(of: index), pos + 1 < shuffleOrder.count {
                nextIndex = shuffleOrder[pos + 1]
            } else { nextIndex = nil }
        } else if mode == .sequence, index + 1 < queue.count {
            nextIndex = index + 1
        } else { nextIndex = nil }
        guard let nextIndex, queue.indices.contains(nextIndex) else { return }
        let song = queue[nextIndex]
        Task { await API.prefetchPlayURLs([song]) }
    }

    private func loadLyrics(song: Song, token: Int) {
        Task {
            let lines = await API.lyrics(song: song)
            if token == playToken { lyrics = lines }
        }
    }

    /// 播稳了再后台存整首到本地，下次断网也能播；快速切歌不存
    private func scheduleCacheDownload(song: Song, url: URL, token: Int) {
        cacheTask?.cancel()
        cacheTask = Task {
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            guard !Task.isCancelled, token == playToken, isPlaying else { return }
            guard shouldAutoDownload() else { return }
            guard songCache.cachedURL(for: song.key) == nil else { return }
            var req = URLRequest(url: url)
            req.setValue(API.ua, forHTTPHeaderField: "User-Agent")
            guard let (tmp, resp) = try? await URLSession.shared.download(for: req),
                  let http = resp as? HTTPURLResponse, http.statusCode == 200,
                  (http.mimeType ?? "").contains("audio") || (http.mimeType ?? "").contains("octet-stream"),
                  ((try? FileManager.default.attributesOfItem(atPath: tmp.path)[.size] as? NSNumber)?.int64Value ?? 0) > 50_000
            else { return }
            songCache.store(fileAt: tmp, for: song.key)
            songCache.prune(limitBytes: cacheLimitBytes(), keepKey: song.key)
            objectWillChange.send()
        }
    }

    private func mount(url: URL, song: Song, token: Int) {
        let item = AVPlayerItem(url: url)
        if let p = avPlayer {
            p.replaceCurrentItem(with: item)
        } else {
            avPlayer = AVPlayer(playerItem: item)
            avPlayer?.automaticallyWaitsToMinimizeStalling = true
            addObservers()
        }
        try? AVAudioSession.sharedInstance().setActive(true)
        avPlayer?.play()
        isPlaying = true
        loading = false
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
                let playing = (self.avPlayer?.rate ?? 0) > 0
                if self.isPlaying != playing { self.isPlaying = playing }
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
                guard let self, (note.object as? AVPlayerItem) === self.avPlayer?.currentItem else { return }
                self.loading = false
                self.isPlaying = false
                self.message = "加载中"
                self.next(auto: true)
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
        guard current != nil else { return }
        if isPlaying {
            avPlayer?.pause()
            isPlaying = false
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
                if auto { isPlaying = false; return }
                index = shuffleOrder[0]
            } else { index = shuffleOrder[np] }
        } else {
            if index + 1 >= queue.count {
                if auto { isPlaying = false; return }
                index = 0
            } else { index += 1 }
        }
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
        startCurrent()
    }

    // MARK: 锁屏 / 灵动岛

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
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
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        if !song.cover.isEmpty, let url = API.webURL(song.cover) {
            let key = song.key
            Task.detached {
                if let (data, _) = try? await URLSession.shared.data(from: url),
                   let img = downsampledImage(data: data, maxPixel: 600) {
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

    private func updateNowPlayingState() {
        guard var info = MPNowPlayingInfoCenter.default().nowPlayingInfo else { return }
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
        info[MPMediaItemPropertyPlaybackDuration] = duration
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}

// MARK: - 全局状态

@MainActor
final class AppState: ObservableObject {
    let player = Player()
    let coverCache = DiskCache(name: "CoverCache")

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
    @Published var favTarget: String = "mof" { didSet { rebuildFavoriteKeys() } }    // 收藏默认进 Mof歌单（选择栏左边）
    @Published var homeMode: String = "推荐"     // 主页模式默认推荐
    @Published var homeStyle: String = "默认"    // 主页样式默认「默认」
    @Published var playerStyle: String = "经典"  // 播放器样式默认经典
    @Published var landStyle: String = "跟随"    // 横屏播放样式默认跟随
    @Published var lyricLeft: Bool = true       // 歌词居左默认开；封面页歌词常开、无开关
    @Published var autoDownload: Bool = true    // 音频下载：播过的歌自动下载到本地，默认开
    @Published var toast: String = ""

    init() {
        load()
        rebuildFavoriteKeys()
        player.cacheLimitBytes = { [weak self] in
            Int64((self?.cacheGB ?? 2) * 1_000_000_000)
        }
        player.shouldAutoDownload = { [weak self] in self?.autoDownload ?? true }
        player.onSongPlayed = { [weak self] song in
            guard let self else { return }
            self.recent.removeAll { $0.key == song.key }
            self.recent.insert(song, at: 0)
            if self.recent.count > 100 { self.recent = Array(self.recent.prefix(100)) }
            self.save()
        }
    }

    var isSynced: Bool { !uid.isEmpty }
    var likedPlaylist: PlaylistInfo? { syncedPlaylists.first { $0.liked } }

    private func rebuildFavoriteKeys() {
        // isFavorite 每行渲染都问，查集合，不扫近千首的数组
        favoriteKeys = favTarget == "mof"
            ? Set((localPlaylists.first?.songs ?? []).map { $0.key })
            : Set(favorites.map { $0.key })
    }

    func isFavorite(_ song: Song) -> Bool {
        favoriteKeys.contains(song.key)
    }

    func toggleFavorite(_ song: Song) {
        if favTarget == "mof" {
            if localPlaylists.isEmpty {
                localPlaylists = [LocalPlaylist(id: "mof-default", name: "Mof歌单", songs: [])]
            }
            if isFavorite(song) {
                localPlaylists[0].songs.removeAll { $0.key == song.key }
            } else {
                localPlaylists[0].songs.insert(song, at: 0)
                showToast("已添加到 Mof歌单")
            }
        } else if isFavorite(song) {
            favorites.removeAll { $0.key == song.key }
        } else {
            favorites.insert(song, at: 0)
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
        syncedPlaylists = result.playlists
        for p in result.playlists where syncEnabled[String(p.id)] == nil {
            syncEnabled[String(p.id)] = true
        }
        save()
        await pullCloud()
        pushCloud()
        return true
    }

    func logout() {
        uid = ""
        nickname = ""
        avatar = ""
        syncedPlaylists = []
        save()
    }

    /// 云端 Mof 歌单：绑 UID 存云端，本地空时从云端恢复，不覆盖
    private func pullCloud() async {
        guard !uid.isEmpty,
              let d = await API.get("/api/sync/bind?uid=\(uid)"),
              (d["found"] as? Bool) == true,
              let data = d["data"] as? [String: Any],
              let raw = data["localPlaylists"] as? [[String: Any]],
              let json = try? JSONSerialization.data(withJSONObject: raw),
              let lists = try? JSONDecoder().decode([LocalPlaylist].self, from: json)
        else { return }
        if localPlaylists.allSatisfy({ $0.songs.isEmpty }) && !lists.isEmpty {
            localPlaylists = lists
            save()
        }
    }

    private var pushTask: Task<Void, Never>?
    func pushCloud() {
        guard !uid.isEmpty else { return }
        pushTask?.cancel()
        pushTask = Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            let listsData = (try? JSONEncoder().encode(localPlaylists)) ?? Data()
            let lists = (try? JSONSerialization.jsonObject(with: listsData)) ?? []
            _ = await API.post("/api/sync/bind", body: [
                "uid": uid, "nickname": nickname, "avatar": avatar,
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
        let lyricLeft = lyricLeft, autoDownload = autoDownload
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
            d.set(lyricLeft, forKey: "lyricLeft")
            d.set(autoDownload, forKey: "autoDownload")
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
        lyricLeft = d.object(forKey: "lyricLeft") as? Bool ?? true
        autoDownload = d.object(forKey: "autoDownload") as? Bool ?? true
        searchHistory = d.stringArray(forKey: "searchHistory") ?? []
        func get<T: Decodable>(_ k: String) -> T? {
            guard let data = d.data(forKey: k) else { return nil }
            return try? JSONDecoder().decode(T.self, from: data)
        }
        syncedPlaylists = get("syncedPlaylists") ?? []
        syncEnabled = get("syncEnabled") ?? [:]
        localPlaylists = get("localPlaylists") ?? [LocalPlaylist(id: "mof-default", name: "Mof歌单", songs: [])]
        favorites = get("favorites") ?? []
        recent = get("recent") ?? []
    }

    func persist() { save() }
}
