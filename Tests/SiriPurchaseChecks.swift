// Run on macOS:
// swiftc -parse-as-library Comprei/Model/BuyingList.swift Comprei/Model/BuyingListActions.swift Tests/SiriPurchaseChecks.swift -o /tmp/siri-purchase-checks
// /tmp/siri-purchase-checks
import Foundation
import SwiftData

@main
struct SiriPurchaseChecks {
    @MainActor
    static func main() throws {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let date = calendar.date(from: DateComponents(year: 2026, month: 11, day: 2, hour: 12))!
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("SiriPurchaseChecks-\(UUID())", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("lists.store")
        func makeContainer() throws -> ModelContainer {
            let schema = Schema([BuyingList.self, BuyingItem.self])
            return try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
        }

        let selectedID: UUID
        let createdID: UUID
        do {
            let container = try makeContainer()
            let context = ModelContext(container)
            do {
                _ = try BuyingListActions.addItem(named: " \n ", in: context)
                preconditionFailure("An empty name must be rejected")
            } catch BuyingListActions.ValidationError.emptyName {}
            let emptyCount = try context.fetchCount(FetchDescriptor<BuyingList>())
            precondition(emptyCount == 0)

            let first = try BuyingListActions.addItem(named: "  sabonete \n", in: context, date: date, calendar: calendar)
            precondition(first.name == "sabonete" && first.listName == "Semana 45")
            let older = try context.fetch(FetchDescriptor<BuyingList>())[0]
            precondition(older.items.count == 1 && !older.items[0].isBought)
            precondition(older.items[0].isFood)

            let newer = BuyingList(name: "Mercado")
            newer.createdAt = date.addingTimeInterval(60)
            context.insert(newer)
            let existing = BuyingItem(name: "Pão", position: 4)
            context.insert(existing)
            newer.items.append(existing)
            selectedID = newer.id

            let manual = BuyingList(name: "Encerrada manualmente")
            manual.createdAt = date.addingTimeInterval(120)
            manual.isManuallyCompleted = true
            context.insert(manual)

            let automatic = BuyingList(name: "Tudo comprado")
            automatic.createdAt = date.addingTimeInterval(180)
            context.insert(automatic)
            let bought = BuyingItem(name: "Leite", position: 0)
            bought.isBought = true
            context.insert(bought)
            automatic.items.append(bought)
            try context.save()

            automatic.isManuallyCompleted = true
            let added = try BuyingListActions.addItem(named: "Arroz", in: context, date: date, calendar: calendar)
            precondition(added.listID == newer.id)
            precondition(newer.orderedItems.map(\.name) == ["Pão", "Arroz"])
            precondition(newer.orderedItems.last?.position == 5)
            precondition(older.items.count == 1)
            precondition(manual.items.isEmpty && manual.isManuallyCompleted)
            precondition(automatic.isDone && automatic.items.count == 1)

            older.isManuallyCompleted = true
            newer.isManuallyCompleted = true
            try context.save()
            let created = try BuyingListActions.addItem(named: "Ovos", in: context, date: date, calendar: calendar)
            precondition(created.listName == "Semana 45.4")
            precondition(created.listID != newer.id)
            createdID = created.listID
        }

        do {
            let container = try makeContainer()
            let context = ModelContext(container)
            let lists = try context.fetch(FetchDescriptor<BuyingList>())
            let selected = lists.first { $0.id == selectedID }!
            precondition(selected.orderedItems.map(\.name) == ["Pão", "Arroz"])
            precondition(selected.isManuallyCompleted)
            let created = lists.first { $0.id == createdID }!
            precondition(created.items.count == 1 && created.items[0].name == "Ovos")
            precondition(!created.items[0].isBought && !created.isDone)
            let added = try BuyingListActions.addItem(named: "Café", in: context)
            precondition(added.listID == createdID)
            precondition(created.orderedItems.map(\.name) == ["Ovos", "Café"])
        }
        print("PASS: empty input, weekly list creation, latest open list, completed-list exclusion, append order, persistence")
    }
}
