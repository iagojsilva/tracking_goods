import Foundation

enum BrandSuggestions {
    /// Preserve the first spelling while matching case and accents consistently.
    static func matches(query: String, brands: [String], limit: Int = 6) -> [String] {
        let query = key(query)
        var seen = Set<String>()
        return brands.compactMap { value -> String? in
            let brand = value.trimmingCharacters(in: .whitespacesAndNewlines)
            let normalized = key(brand)
            guard !normalized.isEmpty, seen.insert(normalized).inserted else { return nil }
            guard query.isEmpty || (normalized.contains(query) && normalized != query) else { return nil }
            return brand
        }
        .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        .prefix(max(0, limit))
        .map { $0 }
    }

    private static func key(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }
}
