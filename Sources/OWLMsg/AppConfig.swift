import Foundation

/// Static configuration for OWLMsg.
enum AppConfig {
    static let displayName = "OWLMsg"
    static let bundleIdentifier = "com.owlmsg.app"

    /// The Messenger UI served from facebook.com. Chosen because it rides the
    /// persistent facebook.com session (no messenger.com login round-trip, which
    /// is broken in an embedded webview — see the design doc / Phase 0 findings).
    static let startURL = URL(string: "https://www.facebook.com/messages/")!

    /// A current desktop Safari UA so Meta serves the full experience (and calls).
    static let userAgent =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_6) AppleWebKit/605.1.15 " +
        "(KHTML, like Gecko) Version/17.6 Safari/605.1.15"

    /// Name of the JS → native message handler.
    static let messageHandlerName = "owlmsg"
}
