import Foundation

// Keep only one page in ActivityKit's payload; the full list stays in SwiftData.
nonisolated struct BuyingListActivitySnapshot: Codable, Hashable {
    nonisolated struct Item: Codable, Hashable, Identifiable {
        var id: UUID
        var name: String
        var isBought: Bool
    }

    var name: String
    var items: [Item]
    var boughtCount: Int
    var totalCount: Int
    var page: Int
    var pageCount: Int
    var errorMessage: String?

    init(
        name: String, allItems: [Item], page requestedPage: Int = 0,
        error: String? = nil, previous: Self? = nil
    ) {
        self.name = String(name.unicodeScalars.prefix(80))
        let unbought = allItems.filter { !$0.isBought }
        let bought = allItems.filter(\.isBought)
        let orderedItems = unbought + bought
        totalCount = allItems.count
        boughtCount = bought.count
        pageCount = max(1, (allItems.count + 1) / 2)
        page = min(max(0, requestedPage), pageCount - 1)
        if let previous, !unbought.isEmpty {
            let remainingIDs = Set(unbought.map(\.id))
            let previousPending = previous.items.filter { !$0.isBought }
            let finishedPage = !previousPending.isEmpty && previousPending.allSatisfy { !remainingIDs.contains($0.id) }
            let pageHasPending = orderedItems.dropFirst(page * 2).prefix(2).contains { !$0.isBought }
            if finishedPage || !pageHasPending { page = 0 }
        }
        items = orderedItems.dropFirst(page * 2).prefix(2).map {
            Item(id: $0.id, name: String($0.name.unicodeScalars.prefix(120)), isBought: $0.isBought)
        }
        errorMessage = error
    }
}
