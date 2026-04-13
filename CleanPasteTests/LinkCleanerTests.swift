import XCTest
@testable import CleanPaste

final class LinkCleanerTests: XCTestCase {

    // MARK: - Bare URLs with tracking params

    func testStripsUTMParams() {
        let input = "https://example.com/page?utm_source=twitter&utm_medium=social&utm_campaign=launch"
        let expected = "https://example.com/page?"
        XCTAssertEqual(LinkCleaner.clean(input), expected)
    }

    func testStripsFbclid() {
        let input = "https://example.com/article?fbclid=abc123"
        let expected = "https://example.com/article?"
        XCTAssertEqual(LinkCleaner.clean(input), expected)
    }

    func testStripsGclid() {
        let input = "https://example.com/?gclid=xyz789"
        let expected = "https://example.com/?"
        XCTAssertEqual(LinkCleaner.clean(input), expected)
    }

    func testStripsMixedTrackingParams() {
        let input = "https://example.com/page?utm_source=google&ref=homepage&valid=keep&mc_eid=abc"
        let result = LinkCleaner.clean(input)
        XCTAssertTrue(result.contains("valid=keep"))
        XCTAssertFalse(result.contains("utm_source"))
        XCTAssertFalse(result.contains("ref="))
        XCTAssertFalse(result.contains("mc_eid"))
    }

    func testStripsMsclkid() {
        let input = "https://example.com/?msclkid=abc123"
        let expected = "https://example.com/?"
        XCTAssertEqual(LinkCleaner.clean(input), expected)
    }

    func testStripsIgshid() {
        let input = "https://instagram.com/p/abc?igshid=12345"
        let expected = "https://instagram.com/p/abc?"
        XCTAssertEqual(LinkCleaner.clean(input), expected)
    }

    // MARK: - URLs without tracking params (should be unchanged)

    func testPreservesCleanURL() {
        let input = "https://example.com/page?id=42&lang=en"
        XCTAssertEqual(LinkCleaner.clean(input), input)
    }

    func testPreservesURLWithoutQuery() {
        let input = "https://example.com/path/to/page"
        XCTAssertEqual(LinkCleaner.clean(input), input)
    }

    // MARK: - Fragments

    func testPreservesFragment() {
        let input = "https://example.com/page?utm_source=twitter#section-2"
        let result = LinkCleaner.clean(input)
        XCTAssertTrue(result.contains("#section-2"))
        XCTAssertFalse(result.contains("utm_source"))
    }

    func testPreservesFragmentNoQuery() {
        let input = "https://example.com/page#top"
        XCTAssertEqual(LinkCleaner.clean(input), input)
    }

    // MARK: - Non-URL text

    func testPlainTextUnchanged() {
        let input = "Hello, this is just plain text with no URLs."
        XCTAssertEqual(LinkCleaner.clean(input), input)
    }

    func testEmptyString() {
        XCTAssertEqual(LinkCleaner.clean(""), "")
    }

    // MARK: - URLs inside text

    func testCleansURLInsideSentence() {
        let input = "Check this out: https://example.com/page?utm_source=twitter and let me know."
        let result = LinkCleaner.clean(input)
        XCTAssertFalse(result.contains("utm_source"))
        XCTAssertTrue(result.contains("Check this out:"))
        XCTAssertTrue(result.contains("and let me know."))
    }

    func testMultipleURLsInText() {
        let input = "Visit https://a.com?utm_source=x and https://b.com?valid=1&fbclid=abc for info."
        let result = LinkCleaner.clean(input)
        XCTAssertFalse(result.contains("utm_source"))
        XCTAssertFalse(result.contains("fbclid"))
        XCTAssertTrue(result.contains("valid=1"))
    }

    // MARK: - Case insensitivity

    func testCaseInsensitiveTracking() {
        let input = "https://example.com/page?UTM_SOURCE=twitter&UTM_MEDIUM=social"
        let result = LinkCleaner.clean(input)
        XCTAssertFalse(result.contains("UTM_SOURCE"))
        XCTAssertFalse(result.contains("UTM_MEDIUM"))
    }

    // MARK: - All params stripped leaves trailing ?

    func testAllParamsStrippedLeavesTrailingQuestionMark() {
        let input = "https://example.com/page?utm_source=twitter"
        let result = LinkCleaner.clean(input)
        XCTAssertTrue(result.hasSuffix("?") || result.contains("?#"))
    }

    // MARK: - Edge cases

    func testURLWithOnlyFragment() {
        let input = "https://example.com/#section"
        XCTAssertEqual(LinkCleaner.clean(input), input)
    }

    func testWhitespaceAroundURL() {
        let input = "  https://example.com/page?fbclid=abc  "
        let result = LinkCleaner.clean(input)
        XCTAssertFalse(result.contains("fbclid"))
    }
}
