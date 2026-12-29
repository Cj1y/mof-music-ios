import Foundation
import WidgetKit
import AppIntents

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
    /// 封面取色（0...1）。旧快照没这三个字段也能解，
    /// 没取到色时为空，小组件用深灰底，不用固定紫色。
    var coverRed: Double? = nil
    var coverGreen: Double? = nil
    var coverBlue: Double? = nil

    var hasCoverColor: Bool {
        coverRed != nil && coverGreen != nil && coverBlue != nil
    }

    /// 封面色太亮就用黑字，不然白字，远看也认得出。
    var darkText: Bool {
        guard let r = coverRed, let g = coverGreen,
              let b = coverBlue else { return false }
        func lin(_ c: Double) -> Double {
            c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * lin(r) + 0.7152 * lin(g)
            + 0.0722 * lin(b) > 0.179
    }

    /// 某一时刻正在唱的那一句。前奏还没到第一句、
    /// 或者这首没歌词，就摆歌名，不摆空的。
    func currentText(at date: Date) -> String {
        let pos = position
            + (isPlaying ? date.timeIntervalSince(updatedAt) : 0)
        // 歌已经播完、主 App 还没写下一首：摆歌名，
        // 不许最后一句一直挂在桌面上冒充还在唱。
        if isPlaying, duration > 0, pos > duration + 2 {
            return title
        }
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
    /// 工程里写的名字。自签时工具会把 App Group 改名：
    /// SideStore/AltStore 改成 group.com.mofmusic.app.<团队号>
    /// 并把真名写进主 App 和扩展的 ALTAppGroups；
    /// BariStore 也会给组名加上团队号。以前代码写死原名，
    /// 主 App 写一处、小组件读另一处，所以一直不同步。
    static let groupID = "group.com.mofmusic.app"
    private static let key = "widgetSnapshot"

    /// 运行时真正能用的共享组名，按可信程度排：
    /// 1. 自签工具写进 Info.plist 的 ALTAppGroups
    /// 2. 从自签后的包名尾巴推出团队号拼的组名
    /// 3. 工程里写的原名（付费签名/模拟器）
    static var groupIDs: [String] {
        var out: [String] = []
        func add(_ id: String?) {
            guard let id, id.hasPrefix("group."),
                  !out.contains(id) else { return }
            out.append(id)
        }
        let info = Bundle.main.infoDictionary
        for id in info?["ALTAppGroups"] as? [String] ?? [] {
            add(id)
        }
        add(info?["ALTAppGroup"] as? String)
        // 自签后包名形如 com.mofmusic.app.<团队号>，
        // 扩展是 com.mofmusic.app.widget.<团队号>
        if let bundleID = Bundle.main.bundleIdentifier {
            for prefix in ["com.mofmusic.app.widget.",
                           "com.mofmusic.app."] {
                if bundleID.hasPrefix(prefix) {
                    let tail = bundleID.dropFirst(prefix.count)
                    if let team = tail.split(separator: ".").first,
                       !team.isEmpty {
                        add(groupID + "." + team)
                    }
                }
            }
        }
        add(groupID)
        return out
    }

    static func save(_ snapshot: WidgetSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot)
        else { return }
        // 候选组名都写一遍：没授权的那份只会落进自己
        // 沙盒、不共享；真授权的那份主 App 和小组件
        // 两边都认，写进去小组件就读得到。
        for id in groupIDs {
            let defaults = UserDefaults(suiteName: id)
            defaults?.set(data, forKey: key)
            defaults?.synchronize()
        }
        UserDefaults.standard.set(data, forKey: key)
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func load() -> WidgetSnapshot? {
        // 先读自签真名那份，最后才读原名，免得自己
        // 沙盒里旧的原名数据盖住共享的那份。
        for id in groupIDs {
            guard let data = UserDefaults(suiteName: id)?
                .data(forKey: key),
                  let snapshot = try? JSONDecoder().decode(
                    WidgetSnapshot.self, from: data)
            else { continue }
            return snapshot
        }
        return nil
    }
}


/// 点小组件直接播放/暂停，不跳进软件（她 2026-12-29 定）。
/// AudioPlaybackIntent 由系统在主 App 进程后台执行，
/// 软件没开也能起播；小组件扩展只认这个类型摆按钮，
/// 真正播放的代码只编进主 App（WIDGET 标记区分）。
@available(iOS 17.0, *)
struct WidgetPlayIntent: AudioPlaybackIntent {
    static var title: LocalizedStringResource = "播放或暂停"
    static var openAppWhenRun: Bool = false
    static var isDiscoverable: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult {
        #if !WIDGET
        let state = AppState.shared
        if state.player.isPlaying {
            // 正在播：点小组件暂停，不跳转
            state.player.toggle()
        } else if await state.playWidgetPlaylistRandom() {
            // 没在播：从设置选的小组件歌单起播
            // （默认每日推荐），随机/顺序跟应用内
            // 上次选的播放模式，不打开软件
        } else if state.player.current != nil {
            state.player.toggle()
        } else {
            _ = try? await PlayLikedIntent().perform()
        }
        #endif
        return .result()
    }
}
