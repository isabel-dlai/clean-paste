import XCTest
@testable import CleanPaste

final class PasteboardRewriterTests: XCTestCase {

    private let pasteboard = NSPasteboard.general

    override func setUp() {
        super.setUp()
        pasteboard.clearContents()
    }

    // MARK: - Plain text passthrough

    func testPlainTextRemainsPlainText() {
        pasteboard.setString("Hello, world!", forType: .string)
        let result = PasteboardRewriter.rewrite(pasteboard)
        XCTAssertEqual(result, .rewritten)
        XCTAssertEqual(pasteboard.string(forType: .string), "Hello, world!")
    }

    // MARK: - RTF stripping

    func testRTFIsStrippedToPlainText() {
        let rtfString = #"{\rtf1\ansi Hello \b Bold\b0  World}"#
        guard let rtfData = rtfString.data(using: .utf8) else {
            XCTFail("Could not create RTF data")
            return
        }
        pasteboard.clearContents()
        pasteboard.setData(rtfData, forType: .rtf)
        pasteboard.setString("Hello Bold World", forType: .string)

        let result = PasteboardRewriter.rewrite(pasteboard)
        XCTAssertEqual(result, .rewritten)

        let output = pasteboard.string(forType: .string)
        XCTAssertNotNil(output)
        // Should not contain RTF formatting
        XCTAssertFalse(output?.contains("\\b") ?? true)
    }

    // MARK: - Skip concealed type

    func testSkipsConcealedType() {
        pasteboard.clearContents()
        pasteboard.setString("secret-password", forType: .string)
        pasteboard.setData(Data(), forType: NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"))

        let result = PasteboardRewriter.rewrite(pasteboard)
        XCTAssertEqual(result, .skipped)
    }

    // MARK: - Skip file types

    func testSkipsFileURL() {
        pasteboard.clearContents()
        pasteboard.setString("/path/to/file", forType: .string)
        pasteboard.setString("file:///path/to/file", forType: .fileURL)

        let result = PasteboardRewriter.rewrite(pasteboard)
        XCTAssertEqual(result, .skipped)
    }

    // MARK: - Skip image types

    func testSkipsImageContent() {
        pasteboard.clearContents()
        pasteboard.setString("image description", forType: .string)
        pasteboard.setData(Data(), forType: .png)

        let result = PasteboardRewriter.rewrite(pasteboard)
        XCTAssertEqual(result, .skipped)
    }

    // MARK: - Empty pasteboard

    func testSkipsEmptyPasteboard() {
        pasteboard.clearContents()
        let result = PasteboardRewriter.rewrite(pasteboard)
        XCTAssertEqual(result, .skipped)
    }

    // MARK: - URL type written for single URL

    func testWritesPublicURLForSingleURL() {
        pasteboard.clearContents()
        pasteboard.setString("https://example.com", forType: .string)

        let result = PasteboardRewriter.rewrite(pasteboard)
        XCTAssertEqual(result, .rewritten)
        XCTAssertNotNil(pasteboard.string(forType: NSPasteboard.PasteboardType("public.url")))
    }

    func testDoesNotWritePublicURLForNonURL() {
        pasteboard.clearContents()
        pasteboard.setString("Just some text", forType: .string)

        let result = PasteboardRewriter.rewrite(pasteboard)
        XCTAssertEqual(result, .rewritten)
        XCTAssertNil(pasteboard.string(forType: NSPasteboard.PasteboardType("public.url")))
    }

    // MARK: - Emoji and special characters

    func testPreservesEmoji() {
        pasteboard.clearContents()
        pasteboard.setString("Hello 👋🌍 World!", forType: .string)

        let result = PasteboardRewriter.rewrite(pasteboard)
        XCTAssertEqual(result, .rewritten)
        XCTAssertEqual(pasteboard.string(forType: .string), "Hello 👋🌍 World!")
    }

    func testPreservesCJK() {
        pasteboard.clearContents()
        pasteboard.setString("你好世界 こんにちは 안녕하세요", forType: .string)

        let result = PasteboardRewriter.rewrite(pasteboard)
        XCTAssertEqual(result, .rewritten)
        XCTAssertEqual(pasteboard.string(forType: .string), "你好世界 こんにちは 안녕하세요")
    }

    func testPreservesZWJ() {
        let zwjSequence = "👨‍👩‍👧‍👦"
        pasteboard.clearContents()
        pasteboard.setString(zwjSequence, forType: .string)

        let result = PasteboardRewriter.rewrite(pasteboard)
        XCTAssertEqual(result, .rewritten)
        XCTAssertEqual(pasteboard.string(forType: .string), zwjSequence)
    }
}
