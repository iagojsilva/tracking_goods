// Run on macOS:
// swiftc -parse-as-library TrackingGoods/Model/BuyingList.swift Tests/BuyingListPersistenceChecks.swift -o /tmp/buying-list-checks
// /tmp/buying-list-checks
import Foundation
import SwiftData

@main
struct BuyingListPersistenceChecks {
    @MainActor
    static func main() throws {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let date = calendar.date(from: DateComponents(year: 2026, month: 11, day: 2))!
        precondition(BuyingList.defaultName(existingLists: [], date: date, calendar: calendar) == "Semana 45")
        let first = BuyingList(name: "Semana 45")
        first.createdAt = date
        precondition(BuyingList.defaultName(existingLists: [first], date: date, calendar: calendar) == "Semana 45.1")
        let second = BuyingList(name: "Semana 45.1")
        second.createdAt = date
        precondition(BuyingList.defaultName(existingLists: [first, second], date: date, calendar: calendar) == "Semana 45.2")
        let nextWeek = calendar.date(byAdding: .weekOfYear, value: 1, to: date)!
        precondition(BuyingList.defaultName(existingLists: [first, second], date: nextWeek, calendar: calendar) == "Semana 46")

        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("BuyingListChecks-\(UUID())", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("lists.store")

        func container() throws -> ModelContainer {
            let schema = Schema([BuyingList.self, BuyingItem.self])
            return try ModelContainer(for: schema, configurations: [
                ModelConfiguration(schema: schema, url: url)
            ])
        }

        // Create, rename, edit and reorder before closing the store.
        do {
            let store = try container()
            let context = ModelContext(store)
            let list = BuyingList(name: "Semana")
            context.insert(list)
            let milk = BuyingItem(name: "Leite", position: 0)
            let bread = BuyingItem(name: "Pão", position: 1)
            context.insert(milk)
            context.insert(bread)
            list.items.append(contentsOf: [milk, bread])
            try context.save()
            precondition(list.items.count == 2)
            precondition(milk.list === list && bread.list === list)
            precondition(!list.isDone)
            milk.isBought = true
            precondition(!list.isDone && list.boughtItemCount == 1)
            bread.isBought = true
            precondition(list.isDone)
            bread.isBought = false
            precondition(!list.isDone)
            list.isManuallyCompleted = true
            precondition(list.isDone && !bread.isBought)
            list.isManuallyCompleted = false
            precondition(!list.isDone)
            list.isManuallyCompleted = true
            list.name = "Mercado"
            milk.name = "Leite integral"
            bread.position = 0
            milk.position = 1
            try context.save()
        }

        // A new container must load the saved names, relationships and order.
        do {
            let store = try container()
            let context = ModelContext(store)
            let lists = try context.fetch(FetchDescriptor<BuyingList>())
            precondition(lists.count == 1)
            let list = lists[0]
            precondition(list.name == "Mercado")
            precondition(list.orderedItems.map(\.name) == ["Pão", "Leite integral"])
            precondition(list.isDone && list.isManuallyCompleted)
            precondition(list.boughtItemCount == 1)
            precondition(!list.orderedItems[0].isBought)
            list.isManuallyCompleted = false
            precondition(!list.isDone)
            let item = list.orderedItems[0]
            list.items.removeAll { $0.id == item.id }
            context.delete(item)
            try context.save()
            precondition(tryCount(context, BuyingItem.self) == 1)
            precondition(list.isDone)
            let extra = BuyingItem(name: "Ovos", position: 2)
            context.insert(extra)
            list.items.append(extra)
            precondition(!list.isDone)
            list.items.removeAll { $0.id == extra.id }
            context.delete(extra)
            context.delete(list)
            try context.save()
        }

        // Cascade deletion must leave no orphan items after reopening.
        do {
            let store = try container()
            let context = ModelContext(store)
            precondition(tryCount(context, BuyingList.self) == 0)
            precondition(tryCount(context, BuyingItem.self) == 0)
        }
        precondition(!BuyingList(name: "Vazia").isDone)
        print("PASS: weekly names, CRUD, purchase status, automatic/manual completion, reopen, cascade delete")
    }

    @MainActor
    static func tryCount<T: PersistentModel>(_ context: ModelContext, _ type: T.Type) -> Int {
        do { return try context.fetchCount(FetchDescriptor<T>()) }
        catch { preconditionFailure("Fetch failed: \(error)") }
    }
}
