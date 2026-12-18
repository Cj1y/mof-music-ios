import SwiftUI
import AVFoundation

@main
struct MofMusicApp: App {
    init() {
        Self.configureAudioSession()
    }

    /// 后台播放：playback 类别 + 激活。
    /// 配合 Info.plist 的 UIBackgroundModes = audio，
    /// 切后台 / 锁屏后网页里的音频才能继续放。
    private static func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            // 只设类别、不在这里激活：真正播放时系统会激活，
            // 免得刚打开 App 就把用户正在听的其他音乐打断。
            try session.setCategory(.playback, mode: .default, options: [])
        } catch {
            // 设置失败不拦启动，网页照常打开；只是后台播放可能受影响。
            NSLog("MofMusic: AVAudioSession 配置失败: \(error.localizedDescription)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
