import UIKit
import AppIntents
import Intents

/// 桌面图标长按快捷菜单：播放/暂停、下一首、我喜欢的音乐、搜索。
/// 静态四项写在 Info.plist（第一次装上就有），
/// 之后按播放状态动态换标题：播着显示「暂停」，停着显示「播放」。
///
/// 为什么以前点什么都只打开 App：这是 SwiftUI 场景生命周期的 App，
/// 系统不走 AppDelegate 的 performActionFor / launchOptions.shortcutItem，
/// 只走 UISceneDelegate 的 windowScene(_:performActionFor:) 和
/// scene(_:willConnectTo:options:) 里的 connectionOptions.shortcutItem。
/// 以前只写了 AppDelegate 那条，永远收不到。现在两条都接，
/// 冷启动先记下、ContentView 上屏立刻真执行，后台点进来直接执行。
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

    /// 系统把长按项送进来就先记下。ContentView 在屏上时
    /// onChange 立刻消费；冷启动还没上屏时 onAppear 消费。
    @MainActor
    static func enqueue(type: String) {
        AppState.shared.pendingQuickAction = type
    }

    @MainActor
    static func perform(type: String) {
        let state = AppState.shared
        switch type {
        case playPause:
            // 还没播过任何歌时「播放」就直接播我喜欢，不点个空
            if state.player.current == nil {
                state.pendingPlayerVisible = true
                playLiked()
            } else {
                state.player.toggle()
            }
        case next:
            if state.player.queue.isEmpty {
                state.pendingPlayerVisible = true
                playLiked()
            } else {
                state.player.next()
            }
        case liked:
            // 真跳转：播我喜欢并打开播放页，看得见在播
            state.pendingPlayerVisible = true
            playLiked()
        case search:
            // 真跳转：先关播放页，再切到搜索页
            state.pendingPlayerVisible = false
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
    /// SiriKit 媒体指令入口：系统后台拉起主 App，
    /// 交给 SiriMediaHandler 真搜真播（音频 handleInApp 那套，
    /// 不把界面顶到前台）。找不到歌 handler 回 failure，
    /// 不假装能播。免费自签 Siri 权限签不出来时系统可能
    /// 不送进来，代码先全接好。
    private let siriMediaHandler = SiriMediaHandler()

    func application(
        _ application: UIApplication,
        handle intent: INIntent,
        completionHandler: @escaping (INIntentResponse) -> Void) {
        switch intent {
        case let mediaIntent as INPlayMediaIntent:
            siriMediaHandler.handle(intent: mediaIntent) { response in
                completionHandler(response)
            }
        case let searchIntent as INSearchForMediaIntent:
            siriMediaHandler.handle(intent: searchIntent) { response in
                completionHandler(response)
            }
        case let addIntent as INAddMediaIntent:
            siriMediaHandler.handle(intent: addIntent) { response in
                completionHandler(response)
            }
        case let affinityIntent as INUpdateMediaAffinityIntent:
            siriMediaHandler.handle(intent: affinityIntent) { response in
                completionHandler(response)
            }
        default:
            completionHandler(
                INIntentResponse(code: .unspecified, userActivity: nil))
        }
    }

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions:
            [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // 启动先把长按菜单标题对上当前状态
        Task { @MainActor in
            let player = AppState.shared.player
            QuickAction.refresh(isPlaying: player.isPlaying,
                                hasCurrent: player.current != nil)
        }
        // Siri / 快捷指令：每次启动把 App Shortcuts 重新登记给系统。
        // 自签重签后包名可能变，只靠包里那份登记会失效，
        // 运行时登记按当前包名走，Siri 才认得到。
        MofShortcuts.updateAppShortcutParameters()
        // SiriKit 媒体授权不在启动时问：免费自签权限签不出来时
        // INPreferences 会抛异常闪退，handler 接好就行
        // 非场景路径兜底（正常走 SceneDelegate，这里留着不丢项）
        if let item = launchOptions?[.shortcutItem]
            as? UIApplicationShortcutItem {
            Task { @MainActor in QuickAction.enqueue(type: item.type) }
        }
        return true
    }

    /// 关键：把场景代理指到 SceneDelegate，不然长按菜单永远送不进来。
    /// 窗口仍由 SwiftUI WindowGroup 管，SceneDelegate 只收快捷项。
    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(
            name: nil, sessionRole: connectingSceneSession.role)
        config.delegateClass = SceneDelegate.self
        return config
    }

    func application(
        _ application: UIApplication,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void) {
        let type = shortcutItem.type
        Task { @MainActor in QuickAction.enqueue(type: type) }
        completionHandler(true)
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    var window: UIWindow?
    /// 冷启动从长按菜单进来：快捷项在 connectionOptions 里。
    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions) {
        if let item = connectionOptions.shortcutItem {
            let type = item.type
            Task { @MainActor in QuickAction.enqueue(type: type) }
        }
    }

    /// App 在后台时从长按菜单进来走这里，以前没接，所以只打开 App。
    func windowScene(
        _ windowScene: UIWindowScene,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void) {
        let type = shortcutItem.type
        Task { @MainActor in QuickAction.enqueue(type: type) }
        completionHandler(true)
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        Task { @MainActor in
            let player = AppState.shared.player
            QuickAction.refresh(isPlaying: player.isPlaying,
                                hasCurrent: player.current != nil)
        }
    }
}
