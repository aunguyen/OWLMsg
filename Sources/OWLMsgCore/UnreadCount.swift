import Foundation

/// Parses the unread-conversation count from a Messenger page title.
///
/// Messenger sets the document title to forms like `"(3) Messenger | Facebook"`,
/// `"(12) Messenger"`, or just `"Messenger"` when nothing is unread.
public enum UnreadCountParser {
    /// Returns the leading parenthesised count, or `0` when none is present.
    public static func count(fromTitle title: String) -> Int {
        // Match a leading "(N)" possibly after whitespace, e.g. "(3) Messenger".
        guard let open = title.firstIndex(of: "("),
              let close = title[open...].firstIndex(of: ")") else {
            return 0
        }
        let inside = title[title.index(after: open)..<close]
            .trimmingCharacters(in: .whitespaces)
        // Messenger occasionally renders "99+"; take the leading digits.
        let digits = inside.prefix { $0.isNumber }
        return Int(digits) ?? 0
    }
}

/// Formats an unread count into a dock-tile / menu badge label.
public enum BadgeFormatter {
    /// `nil` hides the badge (count <= 0). Counts above 99 collapse to "99+".
    public static func label(for count: Int) -> String? {
        guard count > 0 else { return nil }
        return count > 99 ? "99+" : String(count)
    }
}
