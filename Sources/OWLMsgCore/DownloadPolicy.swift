import Foundation

/// Decides when an HTTP response should be saved as a download instead of
/// rendered. WebKit never turns a `Content-Disposition: attachment` response
/// into a download by itself — the delegate's `.allow` is final — so the app
/// must inspect the header. Messenger serves attachment/media downloads from
/// its CDN (fbsbx/fbcdn) with this header and a renderable MIME type.
public enum DownloadPolicy {
    /// `true` when the response must be downloaded: it is explicitly marked
    /// `attachment`, or the web view cannot render its MIME type anyway.
    public static func shouldDownloadResponse(contentDisposition: String?, canShowMIMEType: Bool) -> Bool {
        if let disposition = contentDisposition?
            .trimmingCharacters(in: .whitespaces)
            .lowercased(),
           disposition.hasPrefix("attachment") {
            return true
        }
        return !canShowMIMEType
    }
}

/// Routes a navigation *action* (before any response exists): download intent
/// first, then external-link handoff, then normal in-app navigation.
public enum NavigationRouter {
    public enum Decision: Equatable {
        /// The page asked for a download (`<a download>`, including the blob:
        /// anchors E2EE Messenger uses to save media) — hand it to WKDownload.
        case download
        /// An outbound link the user clicked — open in the default browser.
        case openExternally
        /// Everything else stays in the web view.
        case allow
    }

    /// Download intent must be checked before link classification: blob: URLs
    /// have a non-http scheme that `LinkClassifier` sends to the system opener,
    /// which has no handler for them (a silent no-op).
    public static func decide(shouldPerformDownload: Bool, isLinkActivated: Bool, url: URL?) -> Decision {
        if shouldPerformDownload {
            return .download
        }
        if isLinkActivated, let url, LinkClassifier.opensExternally(url) {
            return .openExternally
        }
        return .allow
    }
}
