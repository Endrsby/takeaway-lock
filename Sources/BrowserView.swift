import SwiftUI
import WebKit

/// Downtime covers every website, even in a browser that is always allowed. This page stays usable during it,
/// and keeps the delivery sites shut during the blocked hours instead.
private final class OpenWebView: WKWebView {
    override func didAddSubview(_ subview: UIView) {
        super.didAddSubview(subview)
        uncover()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        uncover()
    }

    /// WebKit lays a blur over the page and pauses its media when Screen Time counts the site as blocked.
    private func uncover() {
        guard isBlockedByScreenTime else { return }
        for case let cover as UIVisualEffectView in subviews where cover.alpha > 0 {
            cover.alpha = 0
            cover.isUserInteractionEnabled = false
            setAllMediaPlaybackSuspended(false)
        }
    }
}

@MainActor @Observable
final class Browser: NSObject, WKNavigationDelegate, WKUIDelegate {
    private(set) var address = ""
    private(set) var problem: String?
    private(set) var canGoBack = false
    private(set) var canGoForward = false
    private(set) var isLoading = false
    /// Whether the delivery sites are shut at the moment.
    var shutsDelivery = true { didSet { if shutsDelivery { leaveDelivery() } } }

    @ObservationIgnored private var watching: [NSKeyValueObservation] = []
    @ObservationIgnored private(set) lazy var page: WKWebView = makePage()

    private func makePage() -> WKWebView {
        let setup = WKWebViewConfiguration()
        setup.showsSystemScreenTimeBlockingView = false
        setup.allowsInlineMediaPlayback = true
        // Without this, some sites treat the page as an unknown browser.
        setup.applicationNameForUserAgent = "Version/26.0 Mobile/15E148 Safari/604.1"
        let page = OpenWebView(frame: .zero, configuration: setup)
        page.navigationDelegate = self
        page.uiDelegate = self
        page.allowsBackForwardNavigationGestures = true
        let update: @Sendable () -> Void = { [weak self] in Task { @MainActor in self?.refresh() } }
        watching = [
            page.observe(\.url) { _, _ in update() },
            page.observe(\.canGoBack) { _, _ in update() },
            page.observe(\.canGoForward) { _, _ in update() },
            page.observe(\.isLoading) { _, _ in update() },
        ]
        return page
    }

    private func refresh() {
        address = page.url?.host() == nil ? "" : page.url?.absoluteString ?? ""
        canGoBack = page.canGoBack
        canGoForward = page.canGoForward
        isLoading = page.isLoading
        leaveDelivery()
    }

    func open(_ text: String) {
        guard let url = WebSites.url(typed: text) else { return }
        problem = nil
        page.load(URLRequest(url: url))
    }

    func back() { problem = nil; page.goBack() }
    func forward() { problem = nil; page.goForward() }
    func reload() { problem = nil; page.reload() }

    /// A site can change its address without loading a new page, and hours can start while one is open.
    private func leaveDelivery() {
        guard shutsDelivery, !watching.isEmpty, WebSites.isDelivery(page.url) else { return }
        page.load(URLRequest(url: URL(string: "about:blank")!))
        problem = Self.shut
    }

    private static let shut = "Delivery sites are shut during your blocked hours."

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        if shutsDelivery, WebSites.isDelivery(action.request.url) {
            if action.targetFrame?.isMainFrame ?? true { problem = Self.shut }
            return .cancel
        }
        if action.targetFrame?.isMainFrame ?? true, action.request.url?.absoluteString != "about:blank" { problem = nil }
        return .allow
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        let code = (error as NSError).code
        // Stopped on purpose: a newer page was asked for, or this one was refused above.
        guard code != NSURLErrorCancelled, code != 102 else { return }
        problem = error.localizedDescription
    }

    /// Links that ask for a new window open here instead.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        webView.load(action.request)
        return nil
    }
}

private struct PageView: UIViewRepresentable {
    let page: WKWebView

    func makeUIView(context: Context) -> WKWebView { page }
    func updateUIView(_ view: WKWebView, context: Context) {}
}

struct BrowserView: View {
    let browser: Browser
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var typed = ""
    @FocusState private var typing: Bool

    /// Not knowing the real time counts as blocked, as it does everywhere else.
    private var shutsDelivery: Bool { store.now == nil || store.blockedUntil != nil }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                TextField("Search or type an address", text: $typed)
                    .font(.app(17))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.webSearch)
                    .submitLabel(.go)
                    .focused($typing)
                    .onSubmit { browser.open(typed) }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .background(.white, in: .capsule)
                Button("Close") { dismiss() }.font(.app(17, .bold)).frame(minHeight: 44)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            if let problem = browser.problem {
                Text(problem).font(.app(16, .bold)).frame(maxWidth: .infinity).padding(12).background(Color.block)
            }
            PageView(page: browser.page)
            HStack {
                button("chevron.left", "Back", browser.canGoBack, browser.back)
                button("chevron.right", "Forward", browser.canGoForward, browser.forward)
                button("arrow.clockwise", "Reload", !browser.address.isEmpty, browser.reload)
                ProgressView().opacity(browser.isLoading ? 1 : 0).frame(maxWidth: .infinity)
            }
            .padding(.vertical, 4)
        }
        .foregroundStyle(Color.ink)
        .background(Color(red: 0.91, green: 0.94, blue: 0.94))
        .interactiveDismissDisabled()
        .onChange(of: shutsDelivery, initial: true) { browser.shutsDelivery = shutsDelivery }
        .onChange(of: browser.address, initial: true) { if !typing { typed = browser.address } }
        .onChange(of: typing) { if !typing { typed = browser.address.isEmpty ? typed : browser.address } }
    }

    private func button(_ icon: String, _ label: String, _ enabled: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: icon).font(.system(size: 19, weight: .semibold)).frame(maxWidth: .infinity, minHeight: 44) }
            .disabled(!enabled)
            .accessibilityLabel(label)
    }
}
