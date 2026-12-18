import SwiftUI
import WebKit
import UIKit

/// 全屏 WKWebView，加载在线版 Mof Music（https://mmmmmof.us.ci/）。
/// 更新跟真站走，不用重新打包 / 重签。
struct WebView: UIViewRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()

        // 持久存储：localStorage / IndexedDB / Cache Storage 都落盘保留。
        // UID 绑定、Mof 歌单、封面缓存都在网页存储里，
        // 必须用 default()，绝不能用 nonPersistent()。
        configuration.websiteDataStore = WKWebsiteDataStore.default()

        // 音频自动播放放开：点歌后网页直接出声，不用再多点一下。
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.allowsInlineMediaPlayback = true
        configuration.allowsPictureInPictureMediaPlayback = true

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator

        // 全屏铺满：不让系统给 scrollView 自动加安全区内边距，
        // 安全区完全交给网页的 env(safe-area-inset-*) 处理。
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.bounces = false

        // 不开边缘滑动返回：这是单页应用，边缘手势留给网页自己的滑动操作。
        webView.allowsBackForwardNavigationGestures = false

        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        // 不在这里重复 load，避免 SwiftUI 刷新时把正在播的歌打断。
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        // target="_blank" / window.open：在同一个 WebView 里打开，
        // 不然点了没反应。
        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if navigationAction.targetFrame == nil,
               let targetURL = navigationAction.request.url {
                webView.load(URLRequest(url: targetURL))
            }
            return nil
        }

        // 网页进程被系统回收（内存紧张时）后自动重载，
        // 不然会白屏。重载后靠持久存储恢复 UID 绑定和歌单。
        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            webView.reload()
        }

        // JS alert / confirm / prompt：WKWebView 默认不弹，
        // 不接的话网页里点了确认类按钮会像没反应。
        func webView(
            _ webView: WKWebView,
            runJavaScriptAlertPanelWithMessage message: String,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping () -> Void
        ) {
            presentAlert(on: webView, message: message) {
                completionHandler()
            }
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptConfirmPanelWithMessage message: String,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping (Bool) -> Void
        ) {
            presentAlert(on: webView, message: message, showCancel: true) { confirmed in
                completionHandler(confirmed)
            }
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptTextInputPanelWithPrompt prompt: String,
            defaultText: String?,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping (String?) -> Void
        ) {
            guard let presenter = Self.topViewController(from: webView) else {
                completionHandler(nil)
                return
            }
            let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
            alert.addTextField { textField in
                textField.text = defaultText
            }
            alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in
                completionHandler(nil)
            })
            alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in
                completionHandler(alert.textFields?.first?.text)
            })
            presenter.present(alert, animated: true)
        }

        private func presentAlert(
            on webView: WKWebView,
            message: String,
            showCancel: Bool = false,
            completion: @escaping (Bool) -> Void
        ) {
            guard let presenter = Self.topViewController(from: webView) else {
                completion(false)
                return
            }
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            if showCancel {
                alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in
                    completion(false)
                })
            }
            alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in
                completion(true)
            })
            presenter.present(alert, animated: true)
        }

        private static func topViewController(from view: UIView) -> UIViewController? {
            var responder: UIResponder? = view
            while let current = responder {
                if let viewController = current as? UIViewController {
                    var top = viewController
                    while let presented = top.presentedViewController {
                        top = presented
                    }
                    return top
                }
                responder = current.next
            }
            return nil
        }
    }
}
