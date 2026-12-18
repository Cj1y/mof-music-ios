import UIKit

/// 桌面图标长按快捷菜单：播放/暂停、下一首、我喜欢的音乐、搜索。
/// 静态四项写在 Info.plist（第一次装上就有），
/// 之后按播放状态动态换标题：播着显示「暂停」，停着显示「播放」。
/// 冷启动点进来和后台点进来都真执行，不是摆样子。
enum QuickAction {
    static let playPause = "com.mofmusic.shortcut.playPause"
    static let next = "com.mofmusic.shortcut.next"
    static let liked = "com.mofmusic.shortcut.liked"
    static let search = "com.mofmusic.shortcut.search"

    @MainActor
    static func refresh(isPlaying: Bool, hasCurrent: Bool) {
        let playTitle = hasCurrent ? (isPlaying ? "暂停" : "播放")
                                   : "播放我喜欢的音乐"
        UIApplication.shared.shortcutItems = [
            UIApplicationShortcutItem(
                type: playPause,
                localizedTitle: playTitle,
                localizedSubtitle: nil,
                icon: UIApplicationShortcutIcon(
                    systemImageName: isPlaying && hasCurrent
                        ? "pause.fill" : "play.fill"),
                userInfo: nil),
            UIApplicationShortcutItem(
                type: next,
                localizedTitle: "下一首",
                localizedSubtitle: nil,
                icon: UIApplicationShortcutIcon(systemImageName: "forward.fill"),
                userInfo: nil),
            UIApplicationShortcutItem(
                type: liked,
                localizedTitle: "我喜欢的音乐",
                localizedSubtitle: nil,
                icon: UIApplicationShortcutIcon(systemImageName: "heart.fill"),
                userInfo: nil),
            UIApplicationShortcutItem(
                type: search,
                localizedTitle: "搜索",
                localizedSubtitle: nil,
                icon: UIApplicationShortcutIcon(systemImageName: "magnifyingglass"),
                userInfo: nil),
        ]
    }

    @MainActor
    static func perform(type: String) {
        let state = AppState.shared
        switch type {
        case playPause:
            // 还没播过任何歌时「播放」就直接播我喜欢，不点个空
            if state.player.current == nil {
                playLiked()
            } else {
                state.player.toggle()
            }
        case next:
            if state.player.queue.isEmpty {
                playLiked()
            } else {
                state.player.next()
            }
        case liked:
            playLiked()
        case search:
            state.pendingTab = 3
        default:
            break
        }
    }

    @MainActor
    static func playLiked() {
        Task { try? await PlayLikedIntent().perform() }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    private var pendingShortcutType: String?

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions:
            [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // 启动先把长按菜单标题对上当前状态；
        // 上次没收掉的灵动岛歌词（App 被杀）一并清掉，不挂旧歌词
        Task { @MainActor in
            let player = AppState.shared.player
            QuickAction.refresh(isPlaying: player.isPlaying,
                                hasCurrent: player.current != nil)
            if player.current == nil { LyricLiveActivity.shared.end() }
        }
        // 冷启动从长按菜单进来：先记下，等首帧和状态就绪再执行，
        // 不然歌单还没读出来，点了跟没点一样
        if let item = launchOptions?[.shortcutItem]
            as? UIApplicationShortcutItem {
            pendingShortcutType = item.type
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                guard let type = self?.pendingShortcutType else { return }
                self?.pendingShortcutType = nil
                Task { @MainActor in QuickAction.perform(type: type) }
            }
            return false
        }
        return true
    }

    func application(
        _ application: UIApplication,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void) {
        let type = shortcutItem.type
        Task { @MainActor in QuickAction.perform(type: type) }
        completionHandler(true)
    }
}
