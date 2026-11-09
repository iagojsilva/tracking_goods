// swiftc -parse-as-library Comprei/Model/BuyingList.swift Comprei/Model/Product.swift Comprei/Model/BuyingListItemActions.swift Tests/BuyingListItemActionChecks.swift -o /tmp/buying-list-item-action-checks
import Foundation
import SwiftData

@main
struct BuyingListItemActionChecks {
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
        let listID: UUID
        let itemID: UUID
        let boughtAt = Date(timeIntervalSince1970: 1_800_000_000)
        do {
            let container = try store()
            let context = ModelContext(container)
            let list = BuyingList(name: "Mercado")
            context.insert(list)
            let item = BuyingItem(name: "Leite", position: 0)
            context.insert(item)
            list.items.append(item)
            let other = BuyingList(name: "Outra lista")
            context.insert(other)
            try context.save()
            listID = list.id
            itemID = item.id
            // A stale or forged action may not mutate an item from a different list.
            do {
                try BuyingListItemActions.apply(.remove, listID: other.id, itemID: item.id, in: context)
                preconditionFailure("Wrong list should be rejected")
            } catch BuyingListItemActions.ActionError.unavailable {}
            try BuyingListItemActions.apply(.setBought(true), listID: listID, itemID: itemID, in: context, date: boughtAt)
            precondition(item.isBought && item.boughtAt == boughtAt && !list.isDone)
            // Duplicate deliveries set an explicit value, preserving the original purchase date.
            try BuyingListItemActions.apply(.setBought(true), listID: listID, itemID: itemID, in: context)
            precondition(item.boughtAt == boughtAt)
            list.isManuallyCompleted = true
            try BuyingListProductSync.synchronize(in: context)
            try context.save()
            do {
                try BuyingListItemActions.apply(.remove, listID: listID, itemID: itemID, in: context)
                preconditionFailure("Completed list must remain protected")
            } catch BuyingListItemActions.ActionError.unavailable {}
            list.isManuallyCompleted = false
            try context.save()
        }
        // A cold app intent sees the same persisted list, purchase date, and linked inventory item.
        do {
            let container = try store()
            let context = ModelContext(container)
            let item = try context.fetch(FetchDescriptor<BuyingItem>())[0]
            precondition(item.boughtAt == boughtAt)
            try BuyingListItemActions.apply(.setBought(false), listID: listID, itemID: itemID, in: context)
            precondition(!item.isBought && item.boughtAt == nil)
            let products = try context.fetch(FetchDescriptor<Product>())
            precondition(products.isEmpty)
            try BuyingListItemActions.apply(.remove, listID: listID, itemID: itemID, in: context)
            let lists = try context.fetch(FetchDescriptor<BuyingList>())
            let list = lists.first { $0.id == listID }!
            precondition(list.items.isEmpty && !list.isDone)
            do {
                try BuyingListItemActions.apply(.remove, listID: listID, itemID: itemID, in: context)
                preconditionFailure("Deleted item should be rejected")
            } catch BuyingListItemActions.ActionError.unavailable {}
            context.delete(list)
            try context.save()
            do {
                try BuyingListItemActions.apply(.setBought(true), listID: listID, itemID: itemID, in: context)
                preconditionFailure("Deleted list should be rejected")
            } catch BuyingListItemActions.ActionError.unavailable {}
        }
        print("PASS: persisted actions, purchase timestamps, duplicate actions, list isolation, completed/deleted list protection, inventory sync, empty list")
    }
}
