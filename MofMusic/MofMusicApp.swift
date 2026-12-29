import SwiftUI
import AVFoundation
import UIKit
import QuartzCore

@main
struct MofMusicApp: App {
    // 图标长按快捷菜单走 AppDelegate（冷启动/后台都真执行）
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        Self.configureAudioSession()
        FrameRate120Driver.shared.start()
        NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil, queue: .main) { _ in CoverMemory.trim() }
        NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil, queue: .main) { _ in CoverMemory.trim() }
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
                .onOpenURL { url in
                    // 桌面小组件点开：直接进播放页
                    if url.scheme == "mofmusic",
                       url.host == "player" {
                        AppState.shared.pendingPlayerVisible = true
                    }
                }
        }
    }
}


/// 性能 120 帧全拉满：App 在前台就常驻一个只要 120 帧的
/// CADisplayLink，ProMotion 屏刷新率抬到 120，滑动和所有
/// 动画都按 120 帧走，不等某个动画自己申请。回调不做事，
/// 不抢主线程；退后台暂停，回前台恢复，不在后台耗电。
/// Info.plist 的 CADisableMinimumFrameDurationOnPhone
/// 已经放开上限，这里是把刷新率真要满。
final class FrameRate120Driver: NSObject {
    static let shared = FrameRate120Driver()
    private var link: CADisplayLink?
    private var started = false

    func start() {
        guard !started else { return }
        started = true
        let link = CADisplayLink(
            target: self, selector: #selector(tick(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(
            minimum: 80, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        self.link = link
        NotificationCenter.default.addObserver(
            self, selector: #selector(pause),
            name: UIApplication.didEnterBackgroundNotification,
            object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(resume),
            name: UIApplication.willEnterForegroundNotification,
            object: nil)
    }

    @objc private func pause() { link?.isPaused = true }
    @objc private func resume() { link?.isPaused = false }
    @objc private func tick(_ link: CADisplayLink) {}
}
