import Foundation

/// Decides whether a navigation should stay inside the OWLMsg window or open in
/// the user's default browser.
///
/// Messenger spans several Meta domains (facebook.com for the app and auth,
/// fbcdn/fbsbx for media and the 2FA widget, messenger.com). Those stay in-app
/// so chat, calls, and login keep working. Any other host is an outbound link a
/// user clicked in a conversation and belongs in their real browser.
public enum LinkClassifier {
    /// Hosts (matched as suffixes) that belong to the Messenger experience.
    static let inAppHostSuffixes = [
        "facebook.com",
        "messenger.com",
        "fbcdn.net",
        "fbsbx.com",
        "fb.com"
    ]

    /// `true` when the URL should be opened in the system default browser.
    public static func opensExternally(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased() else { return false }

        // Non-web schemes (mailto:, tel:, etc.) always go to the system handler.
        guard scheme == "http" || scheme == "https" else { return true }

        guard let host = url.host?.lowercased() else { return false }

        let isMeta = inAppHostSuffixes.contains { host == $0 || host.hasSuffix("." + $0) }
        return !isMeta
    }
}
