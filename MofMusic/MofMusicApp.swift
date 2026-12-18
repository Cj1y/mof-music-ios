import SwiftUI
import AVFoundation

@main
struct MofMusicApp: App {
    // 图标长按快捷菜单走 AppDelegate（冷启动/后台都真执行）
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        Self.configureAudioSession()
        // 玻璃只在导航层，全用系统控件：底栏/搜索圆钮/迷你槽位/
        // 返回更多/菜单弹窗都交给系统，不自绘背景。
        // 前提是 Xcode 26+ 编译，见 .github/workflows/build-ipa.yml。
    }

    private static func configureAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [])
        } catch {
            NSLog("MofMusic: AVAudioSession 配置失败: \(error.localizedDescription)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
