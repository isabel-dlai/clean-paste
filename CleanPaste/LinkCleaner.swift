import Foundation

enum LinkCleaner {
    // Tracking parameters to strip (case-insensitive regex match)
    private static let trackingParamPattern = try! NSRegularExpression(
        pattern: #"^(utm_.*|fbclid|gclid|mc_eid|mc_cid|_hsenc|_hsmi|ref|ref_src|igshid|yclid|msclkid)$"#,
        options: .caseInsensitive
    )

    static func clean(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)

        // Check if the entire string is a single URL
        if let url = asSingleURL(trimmed) {
            return stripTrackingParams(from: url)
        }

        // Scan for URLs within the text and clean each one
        return cleanURLsInText(text)
    }

    private static func asSingleURL(_ text: String) -> URL? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return nil
        }
        let range = NSRange(text.startIndex..., in: text)
        let matches = detector.matches(in: text, range: range)

        if matches.count == 1, matches[0].range == range, let url = matches[0].url {
            return url
        }
        return nil
    }

    private static func cleanURLsInText(_ text: String) -> String {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return text
        }

        let nsText = text as NSString
        let fullRange = NSRange(location: 0, length: nsText.length)
        let matches = detector.matches(in: text, range: fullRange)

        guard !matches.isEmpty else { return text }

        var result = ""
        var lastEnd = text.startIndex

        for match in matches {
            guard let matchRange = Range(match.range, in: text), let url = match.url else { continue }

            // Append text before this match
            result += text[lastEnd..<matchRange.lowerBound]

            // Clean the URL and use the cleaned version
            let originalURLString = String(text[matchRange])
            let cleaned = stripTrackingParams(from: url)

            // If cleaning changed the URL, use cleaned version; otherwise keep original text
            if cleaned != originalURLString {
                result += cleaned
            } else {
                result += originalURLString
            }

            lastEnd = matchRange.upperBound
        }

        // Append any remaining text after the last match
        result += text[lastEnd...]

        return result
    }

    private static func stripTrackingParams(from url: URL) -> String {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url.absoluteString
        }

        guard let queryItems = components.queryItems, !queryItems.isEmpty else {
            return url.absoluteString
        }

        let filtered = queryItems.filter { item in
            let name = item.name
            let range = NSRange(name.startIndex..., in: name)
            return trackingParamPattern.firstMatch(in: name, range: range) == nil
        }

        if filtered.isEmpty {
            // All params stripped — leave trailing ?
            components.queryItems = nil
            var result = components.string ?? url.absoluteString
            // Preserve trailing ? when all query params are stripped
            if !result.contains("?") {
                // Find where query started in original
                if url.absoluteString.contains("?") {
                    result += "?"
                }
            }
            return result
        } else {
            components.queryItems = filtered
        }

        return components.string ?? url.absoluteString
    }
}
