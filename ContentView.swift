import SwiftUI
import WebKit

struct ContentView: View {
    @StateObject private var store = WebViewStore()

    var body: some View {
        ZStack(alignment: .topLeading) {
            WebViewHost(store: store)
                .ignoresSafeArea()
                .background(Color.black)

            if GameConfig.showBackButton && store.canGoBack {
                Button {
                    store.webView.goBack()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 38, height: 38)
                        .background(Color.black.opacity(0.35))
                        .clipShape(Circle())
                }
                .padding(.leading, 12)
                .padding(.top, 8)
            }

            if let error = store.lastError {
                VStack(spacing: 12) {
                    Text("页面加载失败")
                        .font(.headline)
                        .foregroundColor(.white)
                    Text(error)
                        .font(.footnote)
                        .foregroundColor(.white.opacity(0.75))
                        .multilineTextAlignment(.center)
                    Button("重试") { store.load() }
                        .buttonStyle(.borderedProminent)
                }
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black.opacity(0.85))
            }
        }
        .preferredColorScheme(.dark)
    }
}

struct WebViewHost: UIViewRepresentable {
    let store: WebViewStore

    func makeUIView(context: Context) -> WKWebView {
        store.load()
        return store.webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}