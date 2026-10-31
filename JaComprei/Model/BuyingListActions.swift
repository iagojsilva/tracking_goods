import Foundation
import SwiftData

@MainActor
enum BuyingListActions {
    struct AddedItem {
        let name: String
        let listName: String
        let listID: UUID
    }

    enum ValidationError: Error {
        case emptyName
    }

    /// Append to the newest unfinished list, creating a weekly list when needed.
    static func addItem(
        named name: String,
        in context: ModelContext,
        date: Date = Date(),
        calendar: Calendar = .current
    ) throws -> AddedItem {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw ValidationError.emptyName }

        let lists = try context.fetch(FetchDescriptor<BuyingList>(
            sortBy: [SortDescriptor(\BuyingList.createdAt, order: .reverse)]
        ))
        let list: BuyingList
        if let openList = lists.first(where: { !$0.isDone }) {
            list = openList
        } else {
            list = BuyingList(name: BuyingList.defaultName(
                existingLists: lists, date: date, calendar: calendar
            ))
            list.createdAt = date
            context.insert(list)
        }

        let position = (list.items.map(\.position).max() ?? -1) + 1
        let item = BuyingItem(name: name, position: position)
        item.createdAt = date
        context.insert(item)
        list.items.append(item)
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        return AddedItem(name: name, listName: list.name, listID: list.id)
    }
}
