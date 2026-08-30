import Foundation

/// Static configuration for OWLMsg.
enum AppConfig {
    static let displayName = "OWLMsg"
    static let bundleIdentifier = "com.owlmsg.app"

    /// The Messenger UI served from facebook.com. Chosen because it rides the
    /// persistent facebook.com session (no messenger.com login round-trip, which
    /// is broken in an embedded webview — see the design doc / Phase 0 findings).
    static let startURL = URL(string: "https://www.facebook.com/messages/")!

    /// Appended to WebKit's own UA (via `applicationNameForUserAgent`) so the
    /// full string is byte-identical to current desktop Safari — WebKit supplies
    /// the frozen "Intel Mac OS X 10_15_7" platform token real Safari uses.
    /// Meta's E2EE web experience is only supported on Chrome/Safari/Edge, so a
    /// current, non-fingerprintable Safari identity matters. Bump the version
    /// alongside Safari releases (26.6 as of Aug 2026).
    static let safariUASuffix = "Version/26.6 Safari/605.1.15"

    /// Name of the JS → native message handler.
    static let messageHandlerName = "owlmsg"
}
