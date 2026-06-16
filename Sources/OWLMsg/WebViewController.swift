import AppKit
import WebKit
import OWLMsgCore

/// Owns and configures the Messenger `WKWebView` and implements its delegates:
/// persistent login, calls (media capture), attachment upload/download,
/// external-link handling, call popups, and the JS bridge.
final class WebViewController: NSObject, WKScriptMessageHandler, WKNavigationDelegate,
                               WKUIDelegate, WKDownloadDelegate {
    private(set) var webView: WKWebView!
    private var callWindows: [ObjectIdentifier: NSWindow] = [:]

    // New-message notifications are derived from the unread count in the title.
    private var lastUnreadCount = 0
    private var isSettling = false       // suppress notifications right after a (re)load
    private var settleTimer: Timer?
    private static let settleSeconds: TimeInterval = 5

    /// Latest unread count parsed from the page title.
    var onUnreadCountChange: ((Int) -> Void)?
    /// A web notification the page raised (title, body).
    var onNotification: ((String, String) -> Void)?

    override init() {
        super.init()
        webView = makeWebView()
    }

    func load() {
        beginSettling()
        webView.load(URLRequest(url: AppConfig.startURL))
    }

    func reload() {
        beginSettling()
        if webView.url == nil {
            load()
        } else {
            webView.reload()
        }
    }

    // MARK: - Configuration

    private func makeWebView() -> WKWebView {
        let config = WKWebViewConfiguration()

        // Persistent store keeps the facebook.com session across launches.
        let store = WKWebsiteDataStore.default()
        disableTrackingPrevention(on: store)
        config.websiteDataStore = store

        config.mediaTypesRequiringUserActionForPlayback = []

        let controller = WKUserContentController()
        controller.addUserScript(
            WKUserScript(source: JSBridge.script, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        )
        controller.add(self, name: AppConfig.messageHandlerName)
        config.userContentController = controller

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.customUserAgent = AppConfig.userAgent
        webView.allowsBackForwardNavigationGestures = true
        return webView
    }

    /// WebKit's Intelligent Tracking Prevention partitions/blocks cross-site
    /// cookies, which interferes with Facebook's multi-domain auth. Disabling it
    /// makes cookies behave like a normal browser. Private API — fine for a
    /// personal, non-App-Store app.
    private func disableTrackingPrevention(on store: WKWebsiteDataStore) {
        let selector = Selector(("_setResourceLoadStatisticsEnabled:"))
        guard store.responds(to: selector) else {
            NSLog("OWLMsg: ITP selector unavailable")
            return
        }
        typealias SetBoolFn = @convention(c) (NSObject, Selector, ObjCBool) -> Void
        let fn = unsafeBitCast(store.method(for: selector), to: SetBoolFn.self)
        fn(store, selector, ObjCBool(false))
    }

    // MARK: - JS bridge

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any],
              let type = body["type"] as? String else { return }

        switch type {
        case "title":
            let title = body["title"] as? String ?? ""
            handleUnread(count: UnreadCountParser.count(fromTitle: title))
        default:
            break
        }
    }

    /// Updates the badge from the unread count and, when the count *increases*
    /// after the page has settled, raises a new-message notification.
    private func handleUnread(count: Int) {
        onUnreadCountChange?(count)

        // During the post-(re)load settle window the title flickers 0 -> N as the
        // SPA boots, which would look like a brand-new message. Re-baseline silently.
        if isSettling {
            lastUnreadCount = count
            return
        }

        // Only notify when not looking at the app (you'd see the message anyway).
        if count > lastUnreadCount && !NSApplication.shared.isActive {
            let body = count == 1 ? "You have a new message." : "You have \(count) unread conversations."
            onNotification?("Messenger", body)
        }
        lastUnreadCount = count
    }

    /// Suppress notifications for a few seconds after a navigation so the title's
    /// transient 0 -> N flicker on (re)load doesn't fire a phantom toast.
    private func beginSettling() {
        isSettling = true
        settleTimer?.invalidate()
        settleTimer = Timer.scheduledTimer(withTimeInterval: Self.settleSeconds, repeats: false) { [weak self] _ in
            self?.isSettling = false
        }
    }

    // MARK: - Navigation

    // Any full page load (including Facebook-driven re-auth) starts a settle window.
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        beginSettling()
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if navigationAction.navigationType == .linkActivated,
           let url = navigationAction.request.url,
           LinkClassifier.opensExternally(url) {
            NSWorkspace.shared.open(url)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        // Anything the view can't render (attachments, etc.) becomes a download.
        decisionHandler(navigationResponse.canShowMIMEType ? .allow : .download)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    // MARK: - UI delegate (calls, uploads, popups)

    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
                 decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        decisionHandler(.grant) // macOS still shows its own camera/mic TCC prompt
    }

    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping ([URL]?) -> Void) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.begin { completionHandler($0 == .OK ? panel.urls : nil) }
    }

    /// Calls and other popups open in their own window so `window.close()` works.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url, LinkClassifier.opensExternally(url) {
            NSWorkspace.shared.open(url)
            return nil
        }

        let popup = WKWebView(frame: .zero, configuration: configuration)
        popup.navigationDelegate = self
        popup.uiDelegate = self
        popup.customUserAgent = AppConfig.userAgent

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 640),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered, defer: false
        )
        window.title = AppConfig.displayName
        window.center()
        window.contentView = popup
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)

        callWindows[ObjectIdentifier(popup)] = window
        return popup
    }

    func webViewDidClose(_ webView: WKWebView) {
        if let window = callWindows.removeValue(forKey: ObjectIdentifier(webView)) {
            window.close()
        }
    }

    // JS dialogs — keep them native so confirmations in calls/chats work.
    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let alert = NSAlert()
        alert.messageText = AppConfig.displayName
        alert.informativeText = message
        alert.runModal()
        completionHandler()
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let alert = NSAlert()
        alert.messageText = AppConfig.displayName
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Cancel")
        completionHandler(alert.runModal() == .alertFirstButtonReturn)
    }

    // MARK: - Downloads

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Downloads")
        completionHandler(uniqueDestination(in: downloads, filename: suggestedFilename))
    }

    func downloadDidFinish(_ download: WKDownload) {
        NSSound.beep()
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        NSLog("OWLMsg download failed: \(error.localizedDescription)")
    }

    private func uniqueDestination(in directory: URL, filename: String) -> URL {
        let name = filename.isEmpty ? "download" : filename
        var candidate = directory.appendingPathComponent(name)
        let fm = FileManager.default
        guard fm.fileExists(atPath: candidate.path) else { return candidate }

        let base = candidate.deletingPathExtension().lastPathComponent
        let ext = candidate.pathExtension
        var index = 1
        repeat {
            let suffix = ext.isEmpty ? "\(base) \(index)" : "\(base) \(index).\(ext)"
            candidate = directory.appendingPathComponent(suffix)
            index += 1
        } while fm.fileExists(atPath: candidate.path)
        return candidate
    }
}
