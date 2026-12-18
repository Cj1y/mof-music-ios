import SwiftUI
import AVFoundation

@main
struct MofMusicApp: App {
    init() {
        Self.configureAudioSession()
        // iOS 27 规范：玻璃只在导航层，标准栏自己带玻璃；
        // 不再自绘 UITabBar/UINavigationBar 背景，那会和系统玻璃、滚动边缘效果打架。
        // 底栏/迷你播放器是照网页液态玻璃的悬浮胶囊（见 ContentView 的 DockView）。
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
