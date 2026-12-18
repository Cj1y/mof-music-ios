import Foundation
import UIKit
#if canImport(ActivityKit)
import ActivityKit
#endif

/// 灵动岛歌词：播放时起一份 Live Activity，显示封面 + 当前句，
/// 换句更新，暂停/切歌/拖进度同步，播完收掉。
///
/// 系统限制（不是我们能绕的）：
/// - 只有展开、紧凑、最小三种样子，紧凑态放不下整句，
///   只能封面 + 一截字；展开和锁屏横幅能看整句。
/// - 状态数据上限 4KB，封面只带小缩略图。
/// - 更新太密系统会合并/延迟，所以只逐句更新，不逐字。
/// - 活动最长 8 小时；用户在设置里关了实时活动就起不来。
/// - 后台切歌只能更新已有活动，新起一份要等 App 回前台；
///   所以播放时在前台起好，后台只更新不新起。
/// - 和系统音乐的灵动岛会并存，系统决定先露哪个，
///   长按展开能看到歌词这份。
@MainActor
final class LyricLiveActivity {
    static let shared = LyricLiveActivity()

    private var activityID: String?
    private var activitySongKey: String?
    private var lastSignature = ""
    private var lastSentAt = Date.distantPast
    private var pendingTask: Task<Void, Never>?
    private var coverThumbs: [String: Data] = [:]
    private var coverLoading: Set<String> = []

    /// 播放状态有任何变化都叫这里：点歌、切歌、暂停、继续、
    /// 拖进度、歌词到了、时间走过一句。没真变化就不发更新。
    func sync(player: Player) {
        guard #available(iOS 16.1, *) else { return }
        guard let song = player.current else { return }
        let lyric = Self.currentLyric(player: player, song: song)
        let cover = coverThumbs[song.key]
        let signature = "\(song.key)|\(lyric)|\(player.isPlaying)|\(cover?.count ?? 0)"
        guard signature != lastSignature else { return }

        // 换句太密时合并：同一首、播放状态没变，0.7 秒内只发最后一次，
        // 不然系统会把更新合并掉，岛上反而跳句。
        let now = Date()
        let sameSong = activitySongKey == song.key
        if sameSong, now.timeIntervalSince(lastSentAt) < 0.7 {
            pendingTask?.cancel()
            pendingTask = Task { [weak self, weak player] in
                try? await Task.sleep(nanoseconds: 700_000_000)
                guard let self, let player, !Task.isCancelled else { return }
                self.lastSignature = ""
                self.sync(player: player)
            }
            return
        }
        pendingTask?.cancel()
        lastSignature = signature
        lastSentAt = now

        if cover == nil { loadCoverThumb(song: song, player: player) }

        let state = LyricActivityAttributes.ContentState(
            title: song.title,
            artist: song.artist,
            lyric: lyric,
            isPlaying: player.isPlaying,
            coverJPEG: cover)
        Task { await self.apply(state: state, song: song) }
    }

    /// 队列播完 / 停播：收掉岛上那份，不留过期歌词
    func end() {
        pendingTask?.cancel()
        lastSignature = ""
        activitySongKey = nil
        guard #available(iOS 16.1, *) else { return }
        let id = activityID
        activityID = nil
        Task {
            for activity in Activity<LyricActivityAttributes>.activities
            where id == nil || activity.id == id {
                await Self.endActivity(activity)
            }
        }
    }

    private static func currentLyric(player: Player, song: Song) -> String {
        let t = player.currentTime
        if let line = player.lyrics.last(where: { $0.time <= t }) {
            let text = line.text.trimmingCharacters(in: .whitespaces)
            if !text.isEmpty { return text }
        }
        // 前奏 / 间奏空行 / 还没拿到歌词：显示歌名，不空着
        return song.title
    }

    @available(iOS 16.1, *)
    private func apply(state: LyricActivityAttributes.ContentState,
                       song: Song) async {
        // 同一首：更新已有那份（后台也能更新）
        if activitySongKey == song.key, let id = activityID,
           let activity = Activity<LyricActivityAttributes>.activities
               .first(where: { $0.id == id }) {
            await Self.updateActivity(activity, state: state)
            return
        }
        // 换歌：旧的先收掉，再起新的
        for activity in Activity<LyricActivityAttributes>.activities {
            await Self.endActivity(activity)
        }
        activityID = nil
        activitySongKey = nil
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let attributes = LyricActivityAttributes(songKey: song.key)
        do {
            let activity: Activity<LyricActivityAttributes>
            if #available(iOS 16.2, *) {
                activity = try Activity.request(
                    attributes: attributes,
                    content: ActivityContent(state: state,
                                             staleDate: Self.staleDate(state)),
                    pushType: nil)
            } else {
                activity = try Activity.request(
                    attributes: attributes,
                    contentState: state,
                    pushType: nil)
            }
            activityID = activity.id
            activitySongKey = song.key
        } catch {
            // 后台新起会被系统拒、用户关了实时活动也会拒：
            // 不报错打扰，下一次状态变化（回前台/换句）再试
            lastSignature = ""
        }
    }

    @available(iOS 16.1, *)
    private static func updateActivity(
        _ activity: Activity<LyricActivityAttributes>,
        state: LyricActivityAttributes.ContentState) async {
        if #available(iOS 16.2, *) {
            await activity.update(
                ActivityContent(state: state, staleDate: staleDate(state)))
        } else {
            await activity.update(using: state)
        }
    }

    @available(iOS 16.1, *)
    private static func endActivity(
        _ activity: Activity<LyricActivityAttributes>) async {
        if #available(iOS 16.2, *) {
            await activity.end(nil, dismissalPolicy: .immediate)
        } else {
            await activity.end(using: nil, dismissalPolicy: .immediate)
        }
    }

    /// 暂停久了让系统把这份标旧（变淡/收起），别一直挂着旧歌词；
    /// 播放中不设过期，靠换句更新续命（系统上限 8 小时）。
    private static func staleDate(
        _ state: LyricActivityAttributes.ContentState) -> Date? {
        state.isPlaying ? nil : Date().addingTimeInterval(15 * 60)
    }

    // MARK: 小封面（状态上限 4KB，只能塞缩略图）

    private func loadCoverThumb(song: Song, player: Player) {
        guard !song.cover.isEmpty, !coverLoading.contains(song.key)
        else { return }
        coverLoading.insert(song.key)
        let coverKey = "cover:" + CoverMemory.normalize(song.cover)
        let url = API.webURL(CoverMemory.largeURL(song.cover, pixels: 300))
        Task.detached(priority: .utility) { [weak self] in
            var data = DiskCache.cover.data(for: coverKey)
            if data == nil, let url,
               let (raw, resp) = try? await URLSession.shared.data(from: url),
               (resp as? HTTPURLResponse)?.statusCode == 200 {
                data = raw
            }
            let thumb = data.flatMap { Self.makeThumb(data: $0) }
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.coverLoading.remove(song.key)
                guard let thumb else { return }
                if self.coverThumbs.count > 30 { self.coverThumbs = [:] }
                self.coverThumbs[song.key] = thumb
                // 封面到了补发一次，还是这首才发
                if player.current?.key == song.key {
                    self.lastSignature = ""
                    self.sync(player: player)
                }
            }
        }
    }

    /// 压到 1800 字节以内：状态 JSON 里图片是 base64，
    /// 会涨三分之一，留足余量给歌词和歌名，不超 4KB 上限。
    private nonisolated static func makeThumb(data: Data) -> Data? {
        for (pixels, quality) in [(56, 0.5), (48, 0.45), (40, 0.4), (32, 0.35)] {
            guard let img = downsampledImage(data: data,
                                             maxPixel: CGFloat(pixels)),
                  let jpg = img.jpegData(compressionQuality: CGFloat(quality))
            else { continue }
            if jpg.count <= 1800 { return jpg }
        }
        return nil
    }
}
