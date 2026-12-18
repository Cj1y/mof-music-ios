import ActivityKit
import Foundation

/// 灵动岛 / 锁屏歌词（Live Activity）的数据。
/// 这份文件主 App 和小组件扩展各编一份，两边必须一致。
///
/// 系统限制（说清）：
/// - 状态数据上限 4KB，封面只能塞一张很小的缩略图，
///   大图塞不进去；所以这里只带小图 JPEG。
/// - 更新太频繁系统会合并/延迟，逐字做不了，只逐句更新。
struct LyricActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var title: String
        var artist: String
        /// 当前在播那一句；前奏没歌词时是歌名
        var lyric: String
        var isPlaying: Bool
        /// 小封面缩略图（JPEG，压到状态上限以内）；没有就不带
        var coverJPEG: Data?
    }

    /// 哪首歌，换歌就换一份活动，不串歌
    var songKey: String
}
