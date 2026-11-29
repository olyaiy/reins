import Observation
import SwiftUI
import WebKit

/// One browser shared by the window. It lives in the app model, so closing
/// and reopening the panel keeps the page and its history.
@MainActor
@Observable
final class BrowserModel: NSObject, WKNavigationDelegate {
    var address = ""
    var isLoading = false
    var canGoBack = false
    var hasPage = false

    @ObservationIgnored let webView: WKWebView

    override init() {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        webView.navigationDelegate = self
        webView.allowsBackForwardNavigationGestures = true
    }

    /// Accepts a URL, a bare host such as `localhost:5173`, or search words.
    func load(_ input: String) {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let url = Self.url(for: text) else { return }
        address = url.absoluteString
        hasPage = true
        webView.load(URLRequest(url: url))
    }

    func back() { webView.goBack() }

    func reloadOrStop() {
        if isLoading { webView.stopLoading() } else { webView.reload() }
    }

    static func url(for text: String) -> URL? {
        if text.hasPrefix("http://") || text.hasPrefix("https://") || text.hasPrefix("file://") || text.hasPrefix("about:") {
            return URL(string: text)
        }
        let isLocal = text.hasPrefix("localhost") || text.hasPrefix("127.0.0.1") || text.hasPrefix("[::1]")
        if isLocal { return URL(string: "http://\(text)") }
        if text.contains("."), !text.contains(" ") { return URL(string: "https://\(text)") }
        var search = URLComponents(string: "https://duckduckgo.com/")
        search?.queryItems = [URLQueryItem(name: "q", value: text)]
        return search?.url
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        isLoading = true
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        address = webView.url?.absoluteString ?? address
        canGoBack = webView.canGoBack
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoading = false
        canGoBack = webView.canGoBack
        address = webView.url?.absoluteString ?? address
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        isLoading = false
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        isLoading = false
    }
}

/// The right-hand well. Its top bar is just back, the address, reload and close.
struct BrowserWell: View {
    @Environment(AppModel.self) private var model
    @ViewState private var editing = ""
    @FocusState private var addressFocused: Bool

    var body: some View {
        let browser = model.browser

        VStack(spacing: 0) {
            HStack(spacing: 2) {
                if browser.canGoBack {
                    IconButton(systemImage: "chevron.left", label: "Back") { browser.back() }
                }
                TextField("Search or enter address", text: $editing)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                    .foregroundStyle(addressFocused ? Theme.text : Theme.secondary)
                    .focused($addressFocused)
                    .onSubmit {
                        browser.load(editing)
                        addressFocused = false
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 28)
                    .background(addressFocused ? Theme.raised : .clear, in: .rect(cornerRadius: Radius.row, style: .continuous))
                if browser.hasPage {
                    IconButton(
                        systemImage: browser.isLoading ? "xmark" : "arrow.clockwise",
                        label: browser.isLoading ? "Stop loading" : "Reload"
                    ) { browser.reloadOrStop() }
                }
                IconButton(systemImage: "sidebar.right", label: "Hide browser (⌘\\)") { model.togglePanel() }
            }
            .padding(.leading, browser.canGoBack ? 8 : 12)
            .padding(.trailing, 8)
            .frame(height: Chrome.headerHeight)

            ZStack {
                WebView(webView: browser.webView)
                    .opacity(browser.hasPage ? 1 : 0)
                if !browser.hasPage {
                    VStack(spacing: 10) {
                        Image(systemName: "globe")
                            .font(.system(size: 28, weight: .light))
                            .foregroundStyle(Theme.tertiary)
                        Text("Type an address or a search above")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.secondary)
                    }
                }
            }
            .clipShape(.rect(cornerRadius: Radius.well - 8, style: .continuous))
            .padding([.horizontal, .bottom], 8)
        }
        .background(Theme.well, in: .rect(cornerRadius: Radius.well, style: .continuous))
        .onAppear {
            editing = browser.address
            if !browser.hasPage { addressFocused = true }
        }
        .onChange(of: browser.address) { _, address in
            if !addressFocused { editing = address }
        }
    }
}

private struct WebView: NSViewRepresentable {
    let webView: WKWebView

    func makeNSView(context: Context) -> WKWebView { webView }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}
