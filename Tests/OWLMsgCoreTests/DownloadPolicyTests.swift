import XCTest
@testable import OWLMsgCore

final class DownloadPolicyTests: XCTestCase {
    // Content-Disposition: attachment must force a download even for MIME types
    // the web view could render (WebKit does not honor the header on its own).
    func testAttachmentDispositionForcesDownload() {
        XCTAssertTrue(DownloadPolicy.shouldDownloadResponse(
            contentDisposition: "attachment", canShowMIMEType: true))
        XCTAssertTrue(DownloadPolicy.shouldDownloadResponse(
            contentDisposition: "attachment; filename=\"photo.jpg\"", canShowMIMEType: true))
    }

    func testDispositionMatchIsCaseInsensitiveAndTrimmed() {
        XCTAssertTrue(DownloadPolicy.shouldDownloadResponse(
            contentDisposition: " ATTACHMENT; filename=video.mp4", canShowMIMEType: true))
    }

    func testInlineDispositionRenders() {
        XCTAssertFalse(DownloadPolicy.shouldDownloadResponse(
            contentDisposition: "inline", canShowMIMEType: true))
        XCTAssertFalse(DownloadPolicy.shouldDownloadResponse(
            contentDisposition: "inline; filename=photo.jpg", canShowMIMEType: true))
    }

    func testUnrenderableMIMETypeDownloadsWithoutHeader() {
        XCTAssertTrue(DownloadPolicy.shouldDownloadResponse(
            contentDisposition: nil, canShowMIMEType: false))
    }

    func testRenderableResponseWithoutHeaderRenders() {
        XCTAssertFalse(DownloadPolicy.shouldDownloadResponse(
            contentDisposition: nil, canShowMIMEType: true))
    }
}

final class NavigationRouterTests: XCTestCase {
    private func url(_ s: String) -> URL { URL(string: s)! }

    // The `download` attribute (blob: URLs in E2EE chats included) must win over
    // everything — before v0.1.2, blob: links fell into the external-open branch
    // and were silently dropped by NSWorkspace.
    func testDownloadIntentWinsForBlobLinks() {
        XCTAssertEqual(NavigationRouter.decide(
            shouldPerformDownload: true, isLinkActivated: true,
            url: url("blob:https://www.facebook.com/1234-abcd")), .download)
    }

    func testDownloadIntentWinsOverExternalHosts() {
        XCTAssertEqual(NavigationRouter.decide(
            shouldPerformDownload: true, isLinkActivated: true,
            url: url("https://example.com/file.zip")), .download)
    }

    func testExternalLinkClickOpensExternally() {
        XCTAssertEqual(NavigationRouter.decide(
            shouldPerformDownload: false, isLinkActivated: true,
            url: url("https://example.com/")), .openExternally)
    }

    func testMetaLinkClickStaysInApp() {
        XCTAssertEqual(NavigationRouter.decide(
            shouldPerformDownload: false, isLinkActivated: true,
            url: url("https://www.facebook.com/messages/")), .allow)
    }

    func testNonClickNavigationIsAllowed() {
        // Redirects / JS navigations to external hosts are part of auth flows
        // and must not be hijacked into the browser.
        XCTAssertEqual(NavigationRouter.decide(
            shouldPerformDownload: false, isLinkActivated: false,
            url: url("https://example.com/")), .allow)
    }

    func testMissingURLIsAllowed() {
        XCTAssertEqual(NavigationRouter.decide(
            shouldPerformDownload: false, isLinkActivated: true, url: nil), .allow)
    }
}
