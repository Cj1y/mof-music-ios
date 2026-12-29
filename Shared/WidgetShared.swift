import Foundation
import WidgetKit

/// 桌面小组件和主 App 共用的数据：主 App 把当前歌、
/// 播放位置和整首歌词时间表写进 App Group，
/// 小组件按时间表自己换句，不用主 App 一句句叫醒它。
/// 只显示当前这一句（她 2026-12-29 定），上下句不摆。
struct WidgetSnapshot: Codable {
    struct Line: Codable {
        var time: Double
        var text: String
    }

    var title: String
    var artist: String
    var isPlaying: Bool
    /// 写下这一刻的播放位置（秒）
    var position: Double
    /// 写下这一刻的墙上时间
    var updatedAt: Date
    var duration: Double
    var lines: [Line]

    /// 某一时刻正在唱的那一句。前奏还没到第一句、
    /// 或者这首没歌词，就摆歌名，不摆空的。
    func currentText(at date: Date) -> String {
        let pos = position
            + (isPlaying ? date.timeIntervalSince(updatedAt) : 0)
        var text = ""
        for line in lines {
            if line.time <= pos + 0.15 {
                if !line.text.isEmpty { text = line.text }
            } else { break }
        }
        return text.isEmpty ? title : text
    }

    /// 接下来换句的墙上时间（播放中才有），
    /// 小组件时间线按这些点排，到了自动换下一句。
    func upcomingLineDates(from date: Date,
                           limit: Int = 60) -> [Date] {
        guard isPlaying else { return [] }
        let pos = position + date.timeIntervalSince(updatedAt)
        var out: [Date] = []
        for line in lines where line.time > pos + 0.15 {
            if line.text.isEmpty { continue }
            out.append(date.addingTimeInterval(line.time - pos))
            if out.count >= limit { break }
        }
        return out
    }
}

enum WidgetStore {
    static let kind = "MofMusicLyricWidget"
    static let groupID = "group.com.mofmusic.app"
    private static let key = "widgetSnapshot"

    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: groupID)
    }

    static func save(_ snapshot: WidgetSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot)
        else { return }
        defaults?.set(data, forKey: key)
        // 主 App 这边也留一份，方便排查写没写进去；
        // 小组件只读 App Group 那份。
        UserDefaults.standard.set(data, forKey: key)
        WidgetCenter.shared.reloadTimelines(ofKind: kind)
    }

    static func load() -> WidgetSnapshot? {
        guard let data = defaults?.data(forKey: key)
        else { return nil }
        return try? JSONDecoder().decode(
            WidgetSnapshot.self, from: data)
    }
}
