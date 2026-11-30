import Observation
import SwiftUI
import WebKit
import PiKit
@testable import ReinsCore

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
        .background(WellBackground())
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
