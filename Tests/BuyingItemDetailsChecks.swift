// Run on macOS:
// swiftc -parse-as-library Comprei/Model/BuyingList.swift Comprei/Model/BrandSuggestions.swift Tests/BuyingItemDetailsChecks.swift -o /tmp/item-details-checks
// /tmp/item-details-checks
import Foundation
import SwiftData

@main
struct BuyingItemDetailsChecks {
    @MainActor
    static func main() throws {
        let productBrands = [" Nestlé ", "Aurora", ""]
        let itemBrands = ["nestle", "AURORA", "Camil", "  "]
        let brands = productBrands + itemBrands
        precondition(BrandSuggestions.matches(query: "", brands: brands) == ["Aurora", "Camil", "Nestlé"])
        precondition(BrandSuggestions.matches(query: "ne", brands: brands) == ["Nestlé"])
        precondition(BrandSuggestions.matches(query: "NESTLE", brands: brands).isEmpty)
        precondition(BrandSuggestions.matches(query: "  AU ", brands: brands) == ["Aurora"])
        precondition(BrandSuggestions.matches(query: "unknown", brands: brands).isEmpty)
        precondition(BrandSuggestions.matches(query: "", brands: brands, limit: 1).count == 1)

        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ItemDetailsChecks-\(UUID())", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("lists.store")
        func container() throws -> ModelContainer {
            let schema = Schema([BuyingList.self, BuyingItem.self])
            return try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
        }
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let photo = Data([0, 1, 2, 3, 4, 5])
        do {
            let store = try container()
            let context = ModelContext(store)
            let list = BuyingList(name: "Mercado")
            context.insert(list)
            let item = BuyingItem(name: "Leite", position: 0)
            precondition(item.isFood && item.brand.isEmpty && item.expirationDate == nil && item.uiImage == nil)
            context.insert(item)
            list.items.append(item)
            item.brand = "Nestlé"
            item.expirationDate = date
            item.uiImage = photo
            try context.save()
        }
        do {
            let store = try container()
            let context = ModelContext(store)
            let item = try context.fetch(FetchDescriptor<BuyingItem>())[0]
            precondition(item.isFood && item.brand == "Nestlé")
            precondition(item.expirationDate == date && item.uiImage == photo)
            item.isFood = false
            item.brand = "Marca nova"
            item.expirationDate = nil
            item.uiImage = nil
            try context.save()
        }
        do {
            let store = try container()
            let context = ModelContext(store)
            let item = try context.fetch(FetchDescriptor<BuyingItem>())[0]
            precondition(!item.isFood && item.brand == "Marca nova")
            precondition(item.expirationDate == nil && item.uiImage == nil)
        }
        print("PASS: food default, item metadata persistence/removal, brand matching, deduplication, custom brands")
    }
}
