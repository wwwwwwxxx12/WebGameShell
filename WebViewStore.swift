import SwiftUI
import WebKit

// MARK: - 可改配置

enum GameConfig {
    /// 远程网页地址：填了就走线上页面；留空则加载 App 内置的离线游戏
    static let remoteURL = ""

    /// 内置离线入口文件名，位于仓库根目录
    static let localEntry = "index.html"

    /// 自定义 UA。网页游戏常按 UA 判断机型，留空则用系统默认
    static let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

    /// 是否显示左上角返回键（网页内部有多级跳转时有用）
    static let showBackButton = true
}

// MARK: - WebView 容器与加载逻辑

final class WebViewStore: NSObject, ObservableObject, WKNavigationDelegate {
    @Published var canGoBack = false
    @Published var lastError: String?

    lazy var webView: WKWebView = {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.defaultWebpagePreferences.allowsContentJavaScript = true

        // 游戏页面基本都要「禁止缩放、禁止双击放大」，顺便补 viewport
        let script = """
        (function () {
            var head = document.head || document.getElementsByTagName('head')[0];
            if (head && !document.querySelector('meta[name="viewport"]')) {
                var m = document.createElement('meta');
                m.name = 'viewport';
                m.content = 'width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover';
                head.appendChild(m);
            }
            document.addEventListener('gesturestart', function (e) { e.preventDefault(); });
            document.addEventListener('dblclick', function (e) { e.preventDefault(); });
        })();
        """
        let controller = WKUserContentController()
        controller.addUserScript(LocalStorageShim.userScript)
        controller.add(LocalStorageShim.Handler(), name: LocalStorageShim.handlerName)
        controller.addUserScript(
            WKUserScript(source: script, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        )
        config.userContentController = controller

        let view = WKWebView(frame: .zero, configuration: config)
        if !GameConfig.userAgent.isEmpty {
            view.customUserAgent = GameConfig.userAgent
        }
        view.navigationDelegate = self
        view.allowsBackForwardNavigationGestures = true
        view.scrollView.bounces = false
        view.scrollView.contentInsetAdjustmentBehavior = .never
        view.isOpaque = false
        view.backgroundColor = .black
        return view
    }()

    func load() {
        lastError = nil
        let remote = GameConfig.remoteURL.trimmingCharacters(in: .whitespacesAndNewlines)

        if !remote.isEmpty, let url = URL(string: remote) {
            webView.load(URLRequest(url: url))
            return
        }

        let name = (GameConfig.localEntry as NSString).deletingPathExtension
        let ext = (GameConfig.localEntry as NSString).pathExtension

        guard let entry = Bundle.module.url(forResource: name, withExtension: ext) else {
            lastError = "没找到内置页面 \(GameConfig.localEntry)，请确认它和 Package.swift 在同一个目录后重新打包。"
            return
        }

        webView.loadFileURL(entry, allowingReadAccessTo: entry.deletingLastPathComponent())
    }

    // MARK: WKNavigationDelegate

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        canGoBack = webView.canGoBack
        lastError = nil
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        lastError = error.localizedDescription
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        // -999 是主动取消的加载，不算错误
        if (error as NSError).code == NSURLErrorCancelled { return }
        lastError = error.localizedDescription
    }

    /// 大游戏在 iPhone 上偶发被系统回收渲染进程，自动重载一次
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        load()
    }
}
