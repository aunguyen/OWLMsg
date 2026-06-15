import XCTest
@testable import OWLMsgCore

final class UnreadCountParserTests: XCTestCase {
    func testNoBadgeWhenNoCount() {
        XCTAssertEqual(UnreadCountParser.count(fromTitle: "Messenger"), 0)
        XCTAssertEqual(UnreadCountParser.count(fromTitle: "Messenger | Facebook"), 0)
        XCTAssertEqual(UnreadCountParser.count(fromTitle: ""), 0)
    }

    func testParsesLeadingCount() {
        XCTAssertEqual(UnreadCountParser.count(fromTitle: "(1) Messenger | Facebook"), 1)
        XCTAssertEqual(UnreadCountParser.count(fromTitle: "(12) Messenger"), 12)
        XCTAssertEqual(UnreadCountParser.count(fromTitle: "(7) Chat with Ana"), 7)
    }

    func testHandlesNinetyNinePlus() {
        XCTAssertEqual(UnreadCountParser.count(fromTitle: "(99+) Messenger"), 99)
    }

    func testIgnoresNonLeadingParenthetical() {
        // A count is only meaningful as the leading token Messenger uses.
        XCTAssertEqual(UnreadCountParser.count(fromTitle: "Messenger (beta)"), 0)
    }
}

final class BadgeFormatterTests: XCTestCase {
    func testHiddenWhenZeroOrNegative() {
        XCTAssertNil(BadgeFormatter.label(for: 0))
        XCTAssertNil(BadgeFormatter.label(for: -3))
    }

    func testShowsCount() {
        XCTAssertEqual(BadgeFormatter.label(for: 1), "1")
        XCTAssertEqual(BadgeFormatter.label(for: 42), "42")
    }

    func testCollapsesLargeCounts() {
        XCTAssertEqual(BadgeFormatter.label(for: 100), "99+")
        XCTAssertEqual(BadgeFormatter.label(for: 9999), "99+")
    }
}

final class LinkClassifierTests: XCTestCase {
    private func url(_ s: String) -> URL { URL(string: s)! }

    func testMetaHostsStayInApp() {
        XCTAssertFalse(LinkClassifier.opensExternally(url("https://www.facebook.com/messages/")))
        XCTAssertFalse(LinkClassifier.opensExternally(url("https://www.messenger.com/")))
        XCTAssertFalse(LinkClassifier.opensExternally(url("https://www.fbsbx.com/maw_proxy_page/")))
        XCTAssertFalse(LinkClassifier.opensExternally(url("https://scontent.fbcdn.net/v/photo.jpg")))
        XCTAssertFalse(LinkClassifier.opensExternally(url("https://facebook.com/messages")))
    }

    func testExternalHostsOpenInBrowser() {
        XCTAssertTrue(LinkClassifier.opensExternally(url("https://example.com/")))
        XCTAssertTrue(LinkClassifier.opensExternally(url("https://youtube.com/watch?v=x")))
        XCTAssertTrue(LinkClassifier.opensExternally(url("https://notfacebook.com.evil.com/")))
    }

    func testNonWebSchemesOpenExternally() {
        XCTAssertTrue(LinkClassifier.opensExternally(url("mailto:a@b.com")))
        XCTAssertTrue(LinkClassifier.opensExternally(url("tel:+15551234")))
    }
}
