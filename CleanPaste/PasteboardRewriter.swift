import AppKit

enum RewriteResult {
    case rewritten
    case skipped
}

enum PasteboardRewriter {
    // Types that indicate password manager concealed content
    private static let concealedType = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")

    // File types — skip the entire pasteboard if any are present
    private static let fileTypes: Set<NSPasteboard.PasteboardType> = [
        .fileURL,
        NSPasteboard.PasteboardType("NSFilenamesPboardType"),
        NSPasteboard.PasteboardType("public.file-url"),
    ]

    // Image types — skip if present
    private static let imageTypes: Set<NSPasteboard.PasteboardType> = [
        .png,
        .tiff,
        NSPasteboard.PasteboardType("public.png"),
        NSPasteboard.PasteboardType("public.tiff"),
        NSPasteboard.PasteboardType("public.jpeg"),
    ]

    static func rewrite(_ pasteboard: NSPasteboard) -> RewriteResult {
        guard let types = pasteboard.types else { return .skipped }
        let typeSet = Set(types)

        // Skip concealed (password manager) content
        if typeSet.contains(concealedType) {
            return .skipped
        }

        // Skip if file types are present (even if string is also present)
        if !typeSet.isDisjoint(with: fileTypes) {
            return .skipped
        }

        // Skip if image types are present
        if !typeSet.isDisjoint(with: imageTypes) {
            return .skipped
        }

        // Extract plain text
        guard let plainText = extractPlainText(from: pasteboard, types: typeSet) else {
            return .skipped
        }

        // Apply link cleaning
        let stripTracking = UserDefaults.standard.object(forKey: "stripTrackingParams") as? Bool ?? true
        let cleaned = stripTracking ? LinkCleaner.clean(plainText) : plainText

        // Write back as plain text
        pasteboard.clearContents()

        let trimmed = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        let isSingleURL = isSingleURL(trimmed)

        pasteboard.setString(cleaned, forType: .string)

        if isSingleURL {
            pasteboard.setString(trimmed, forType: NSPasteboard.PasteboardType("public.url"))
        }

        return .rewritten
    }

    private static func extractPlainText(from pasteboard: NSPasteboard, types: Set<NSPasteboard.PasteboardType>) -> String? {
        // Priority 1: RTF
        if types.contains(.rtf), let rtfData = pasteboard.data(forType: .rtf) {
            if let attributed = try? NSAttributedString(data: rtfData, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil) {
                return attributed.string
            }
        }

        // Priority 2: HTML
        if types.contains(.html), let htmlData = pasteboard.data(forType: .html) {
            if let attributed = try? NSAttributedString(data: htmlData, options: [.documentType: NSAttributedString.DocumentType.html, .characterEncoding: String.Encoding.utf8.rawValue], documentAttributes: nil) {
                return attributed.string
            }
        }

        // Priority 3: Plain string
        if types.contains(.string), let str = pasteboard.string(forType: .string) {
            return str
        }

        return nil
    }

    private static func isSingleURL(_ text: String) -> Bool {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return false
        }
        let range = NSRange(text.startIndex..., in: text)
        let matches = detector.matches(in: text, range: range)
        return matches.count == 1 && matches[0].range == range
    }
}
