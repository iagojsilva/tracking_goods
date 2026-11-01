import Foundation

struct ReceiptEntry: Identifiable, Sendable {
    var id = UUID()
    var code: String
    var name: String
    var isIncluded = true
}

// Brazilian NFC-e item headers: item number, product code, description.
// Quantity, unit price, taxes and totals are deliberately excluded.
nonisolated enum ReceiptParser {
    static func parse(lines: [String]) -> [ReceiptEntry] {
        let pattern = #"^\s*\d{1,3}\s+(\d{4,14})\s+(.+?)\s*$"#
        let regex = try! NSRegularExpression(pattern: pattern)
        return lines.compactMap { line in
            let range = NSRange(line.startIndex..., in: line)
            guard let match = regex.firstMatch(in: line, range: range),
                  let code = Range(match.range(at: 1), in: line),
                  let name = Range(match.range(at: 2), in: line) else { return nil }
            let description = String(line[name])
                .replacingOccurrences(of: #"\s+\d+(?:[,.]\d+)?\s*(?:KG|UN|UND|G|L|ML)\s*[Xx×].*$"#,
                                      with: "", options: [.regularExpression, .caseInsensitive])
                .replacingOccurrences(of: #"\s+\d+[,.]\d{2}\s*$"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard description.rangeOfCharacter(from: .letters) != nil else { return nil }
            return ReceiptEntry(code: String(line[code]), name: description)
        }
    }
}
