import Foundation
import WebKit

/// 网页以 file:// 方式加载时，WKWebView 里的 localStorage 可能直接抛异常，
/// 游戏存档就会丢。这里在页面脚本执行前塞一个兼容层：
/// 先把已有存档注入成内存对象，写入时同步到 UserDefaults。
enum LocalStorageShim {
    static let handlerName = "webgameStore"
    private static let defaultsKey = "webgame.localStorage"

    static func loadSnapshot() -> [String: String] {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey),
              let dict = try? JSONDecoder().decode([String: String].self, from: data) else {
            return [:]
        }
        return dict
    }

    static func saveSnapshot(_ dict: [String: Any]) {
        var clean: [String: String] = [:]
        for (k, v) in dict {
            clean[k] = "\(v)"
        }
        guard let data = try? JSONEncoder().encode(clean) else { return }
        UserDefaults.standard.set(data, forKey: defaultsKey)
    }

    static var userScript: WKUserScript {
        let snapshot = (try? JSONSerialization.data(withJSONObject: loadSnapshot())) ?? Data("{}".utf8)
        let json = String(data: snapshot, encoding: .utf8) ?? "{}"

        let js = """
        (function () {
            var supports = true;
            try {
                window.localStorage.setItem('__probe__', '1');
                window.localStorage.removeItem('__probe__');
            } catch (e) {
                supports = false;
            }
            if (supports) { return; }

            var store = \(json);
            function persist() {
                try { window.webkit.messageHandlers.\(handlerName).postMessage(store); } catch (e) {}
            }
            var api = {
                getItem: function (k) {
                    k = String(k);
                    return Object.prototype.hasOwnProperty.call(store, k) ? store[k] : null;
                },
                setItem: function (k, v) { store[String(k)] = String(v); persist(); },
                removeItem: function (k) { delete store[String(k)]; persist(); },
                clear: function () { store = {}; persist(); },
                key: function (i) { return Object.keys(store)[i] || null; }
            };
            Object.defineProperty(api, 'length', { get: function () { return Object.keys(store).length; } });
            try {
                Object.defineProperty(window, 'localStorage', { value: api, configurable: true });
            } catch (e) {}
        })();
        """
        return WKUserScript(source: js, injectionTime: .atDocumentStart, forMainFrameOnly: true)
    }

    final class Handler: NSObject, WKScriptMessageHandler {
        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let dict = message.body as? [String: Any] else { return }
            LocalStorageShim.saveSnapshot(dict)
        }
    }
}