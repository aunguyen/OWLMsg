import AppKit
import WebKit
import OWLMsgCore

/// Owns and configures the Messenger `WKWebView` and implements its delegates:
/// persistent login, calls (media capture), attachment upload/download,
/// external-link handling, call popups, and the JS bridge.
final class WebViewController: NSObject, WKScriptMessageHandler, WKNavigationDelegate,
                               WKUIDelegate, WKDownloadDelegate, NSWindowDelegate {
    private(set) var webView: WKWebView!
    private var callWindows: [ObjectIdentifier: NSWindow] = [:]

    /// Per-download state: where it's being written, and (for a download spawned
    /// by a `window.open` popup) a strong ref that keeps the source web view
    /// alive after its blank window is closed, until the download completes.
    private var activeDownloads: [ObjectIdentifier: (destination: URL?, sourcePopup: WKWebView?)] = [:]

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
        config.applicationNameForUserAgent = AppConfig.safariUASuffix
        config.preferences.isElementFullscreenEnabled = true // fullscreen video

        let controller = WKUserContentController()
        controller.addUserScript(
            WKUserScript(source: JSBridge.script, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        )
        controller.add(self, name: AppConfig.messageHandlerName)
        config.userContentController = controller

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = self
        webView.uiDelegate = self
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
        // Popups (call windows) share this content controller and would clobber
        // the badge / fire phantom notifications: only the main view counts.
        guard message.webView === webView,
              let body = message.body as? [String: Any],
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
        if webView === self.webView { beginSettling() }
    }

    // A popup whose only navigation failed (or became a download, which cancels
    // it with NSURLErrorCancelled) has nothing to show — close the blank window.
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        if webView !== self.webView, webView.url == nil {
            callWindows[ObjectIdentifier(webView)]?.close()
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        switch NavigationRouter.decide(
            shouldPerformDownload: navigationAction.shouldPerformDownload,
            isLinkActivated: navigationAction.navigationType == .linkActivated,
            url: navigationAction.request.url
        ) {
        case .download:
            decisionHandler(.download)
        case .openExternally:
            if let url = navigationAction.request.url { NSWorkspace.shared.open(url) }
            decisionHandler(.cancel)
        case .allow:
            decisionHandler(.allow)
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        // Content-Disposition: attachment (Messenger's CDN download links) and
        // unrenderable MIME types both become downloads — WebKit converts neither
        // on its own.
        let disposition = (navigationResponse.response as? HTTPURLResponse)?
            .value(forHTTPHeaderField: "Content-Disposition")
        let download = DownloadPolicy.shouldDownloadResponse(
            contentDisposition: disposition,
            canShowMIMEType: navigationResponse.canShowMIMEType
        )
        decisionHandler(download ? .download : .allow)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        adopt(download, from: webView)
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        adopt(download, from: webView)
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
        // As a sheet on the web view's window — a modeless panel from a
        // background app can appear behind everything ("attach did nothing").
        if let window = webView.window {
            panel.beginSheetModal(for: window) { completionHandler($0 == .OK ? panel.urls : nil) }
        } else {
            NSApp.activate(ignoringOtherApps: true)
            panel.begin { completionHandler($0 == .OK ? panel.urls : nil) }
        }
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

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 640),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered, defer: false
        )
        window.title = AppConfig.displayName
        window.center()
        window.contentView = popup
        window.isReleasedWhenClosed = false
        window.delegate = self // teardown on close — red button included
        window.makeKeyAndOrderFront(nil)

        callWindows[ObjectIdentifier(popup)] = window
        return popup
    }

    // JS `window.close()` — route through the window so windowWillClose cleans up.
    func webViewDidClose(_ webView: WKWebView) {
        callWindows[ObjectIdentifier(webView)]?.close()
    }

    /// Closing a call/popup window by ANY path must unload its page. Without
    /// this, the red button left the web view alive off-screen with the mic and
    /// camera still capturing.
    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow,
              let entry = callWindows.first(where: { $0.value === window }) else { return }
        callWindows.removeValue(forKey: entry.key)
        if let popup = window.contentView as? WKWebView {
            popup.stopLoading()
            popup.loadHTMLString("", baseURL: nil) // unload → media capture stops
            window.contentView = nil
        }
    }

    // JS dialogs — native, but as window sheets: `runModal` blocked the whole
    // app (every window, calls included) until dismissed.
    private func present(_ alert: NSAlert, over webView: WKWebView,
                         completion: @escaping (NSApplication.ModalResponse) -> Void) {
        if let window = webView.window {
            alert.beginSheetModal(for: window, completionHandler: completion)
        } else {
            completion(alert.runModal())
        }
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let alert = NSAlert()
        alert.messageText = AppConfig.displayName
        alert.informativeText = message
        present(alert, over: webView) { _ in completionHandler() }
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let alert = NSAlert()
        alert.messageText = AppConfig.displayName
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Cancel")
        present(alert, over: webView) { completionHandler($0 == .alertFirstButtonReturn) }
    }

    // Unimplemented, JS `prompt()` silently returned null.
    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        let alert = NSAlert()
        alert.messageText = AppConfig.displayName
        alert.informativeText = prompt
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Cancel")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = defaultText ?? ""
        alert.accessoryView = field
        present(alert, over: webView) {
            completionHandler($0 == .alertFirstButtonReturn ? field.stringValue : nil)
        }
    }

    // MARK: - Downloads

    /// Wires a new WKDownload up, and if it came from a popup opened solely to
    /// trigger it (navigation never committed), closes that blank window while
    /// keeping the popup web view alive until the download completes.
    private func adopt(_ download: WKDownload, from webView: WKWebView) {
        download.delegate = self
        var entry: (destination: URL?, sourcePopup: WKWebView?) = (nil, nil)
        if webView !== self.webView, webView.url == nil,
           let window = callWindows[ObjectIdentifier(webView)] {
            entry.sourcePopup = webView
            window.close()
        }
        activeDownloads[ObjectIdentifier(download)] = entry
    }

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Downloads")
        // Filename comes from `suggestedFilename`, never the URL — blob: URLs
        // (E2EE media) carry no usable name.
        let destination = uniqueDestination(in: downloads, filename: suggestedFilename)
        activeDownloads[ObjectIdentifier(download)]?.destination = destination
        completionHandler(destination)
    }

    func downloadDidFinish(_ download: WKDownload) {
        let entry = activeDownloads.removeValue(forKey: ObjectIdentifier(download))
        let name = entry?.destination?.lastPathComponent ?? "Attachment"
        onNotification?("Download complete", "\(name) saved to Downloads.")
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        let entry = activeDownloads.removeValue(forKey: ObjectIdentifier(download))
        let name = entry?.destination?.lastPathComponent ?? "attachment"
        NSLog("OWLMsg download failed: \(error.localizedDescription)")
        onNotification?("Download failed", "Couldn't save \(name): \(error.localizedDescription)")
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
