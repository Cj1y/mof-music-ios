import SwiftUI
import AVFoundation
import UIKit

@main
struct MofMusicApp: App {
    init() {
        Self.configureAudioSession()
        Self.configureGlassBars()
    }

    private static func configureAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [])
        } catch {
            NSLog("MofMusic: AVAudioSession 配置失败: \(error.localizedDescription)")
        }
    }

    /// 底栏 + 导航栏（返回键所在栏）用 iOS 原生玻璃质感：
    /// 系统毛玻璃材质 + 高光边，不自己画假玻璃。
    private static func configureGlassBars() {
        let tab = UITabBarAppearance()
        tab.configureWithDefaultBackground()
        tab.backgroundEffect = UIBlurEffect(style: .systemUltraThinMaterial)
        tab.shadowColor = UIColor.separator.withAlphaComponent(0.35)
        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab

        let nav = UINavigationBarAppearance()
        nav.configureWithDefaultBackground()
        nav.backgroundEffect = UIBlurEffect(style: .systemUltraThinMaterial)
        nav.shadowColor = UIColor.separator.withAlphaComponent(0.35)
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
