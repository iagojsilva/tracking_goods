// swiftc -parse-as-library Comprei/Model/BuyingList.swift Comprei/Model/Product.swift Tests/CompletedListProductChecks.swift -o /tmp/completed-list-checks
import Foundation
import SwiftData

@main
struct CompletedListProductChecks {
    @MainActor
    static func count(_ context: ModelContext) -> Int {
        try! context.fetchCount(FetchDescriptor<Product>())
    }

    @MainActor
    static func main() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let schema = Schema([BuyingList.self, BuyingItem.self, Product.self])
        let url = directory.appendingPathComponent("checks.store")
        func store() throws -> ModelContainer {
            try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
        }
        do {
            let container = try store()
            let context = ModelContext(container)
            let list = BuyingList(name: "Mercado")
            context.insert(list)
            let item = BuyingItem(name: "Leite", position: 0)
            context.insert(item)
            list.items.append(item)
            item.isBought = true
            precondition(!list.isDone)
            try BuyingListProductSync.synchronize(in: context)
            try context.save()
            precondition(count(context) == 0)
            list.isManuallyCompleted = true
            try context.save()
            try BuyingListProductSync.synchronize(in: context, backfillCompletedLists: true)
            try context.save()
            let product = try context.fetch(FetchDescriptor<Product>())[0]
            let id = product.id
            let buyDate = product.buyDate
            product.finishedDate = Date()
            try context.save()
            item.name = "Leite integral"
            item.brand = "Marca"
            item.expirationDate = Date()
            item.uiImage = Data([1, 2])
            try BuyingListProductSync.synchronize(in: context)
            try context.save()
            precondition(product.id == id && product.name == item.name && product.brand == "Marca")
            precondition(product.buyDate == buyDate && product.finishedDate != nil)
            precondition(product.uiImage == item.uiImage && product.expirationDate == item.expirationDate)
            list.isManuallyCompleted = false
            try BuyingListProductSync.synchronize(in: context)
            list.isManuallyCompleted = true
            try BuyingListProductSync.synchronize(in: context)
            try context.save()
            precondition(count(context) == 1)
        }
        do {
            let container = try store()
            let context = ModelContext(container)
            let list = try context.fetch(FetchDescriptor<BuyingList>())[0]
            try BuyingListProductSync.synchronize(in: context, backfillCompletedLists: true)
            try context.save()
            precondition(count(context) == 1)
            let item = list.items[0]
            let product = try context.fetch(FetchDescriptor<Product>())[0]
            precondition(product.sourceItemID == item.id && product.sourceListID == list.id)
            item.isBought = false
            try BuyingListProductSync.synchronize(in: context)
            try context.save()
            precondition(count(context) == 0)
            item.isBought = true
            try BuyingListProductSync.synchronize(in: context)
            try context.save()
            context.delete(list)
            try BuyingListProductSync.synchronize(in: context)
            try context.save()
            precondition(count(context) == 0)
        }
        print("PASS: manual completion, product creation, metadata sync, stable identity, reopen, persistence, removal")
    }
}
