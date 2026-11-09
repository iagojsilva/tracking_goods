// swiftc Shared/BuyingListActivitySnapshot.swift Tests/BuyingListActivitySnapshotChecks.swift -o /tmp/buying-list-activity-snapshot-checks
import Foundation

@main
struct BuyingListActivitySnapshotChecks {
    static func main() throws {
        let items = (0..<7).map {
            BuyingListActivitySnapshot.Item(id: UUID(), name: "Item \($0)", isBought: $0 % 2 == 0)
        }
        let first = BuyingListActivitySnapshot(name: "Mercado", allItems: items)
        precondition(first.items.map(\.id) == items.filter { !$0.isBought }.prefix(2).map(\.id))
        precondition(first.totalCount == 7 && first.boughtCount == 4 && first.pageCount == 4)
        let last = BuyingListActivitySnapshot(name: "Mercado", allItems: items, page: 100)
        precondition(last.page == 3 && last.items.map(\.id) == [items.last!.id])
        let previous = BuyingListActivitySnapshot(name: "Mercado", allItems: items, page: -100)
        precondition(previous.page == 0)
        let empty = BuyingListActivitySnapshot(name: "Vazia", allItems: [], page: 3)
        precondition(empty.page == 0 && empty.pageCount == 1 && empty.items.isEmpty)
        // Deleting the final item on a page must clamp back to a valid page.
        let removed = BuyingListActivitySnapshot(name: "Mercado", allItems: Array(items.dropLast()), page: 3)
        precondition(removed.page == 2 && removed.items.count == 2)
        let pending = (0..<6).map {
            BuyingListActivitySnapshot.Item(id: UUID(), name: "Compra \($0)", isBought: false)
        }
        let initial = BuyingListActivitySnapshot(name: "Mercado", allItems: pending)
        var purchased = pending
        purchased[0].isBought = true
        let oneBought = BuyingListActivitySnapshot(name: "Mercado", allItems: purchased, previous: initial)
        precondition(oneBought.items.map(\.id) == [pending[1].id, pending[2].id])
        purchased[1].isBought = true
        let pageFinished = BuyingListActivitySnapshot(name: "Mercado", allItems: purchased, previous: initial)
        precondition(pageFinished.items.map(\.id) == [pending[2].id, pending[3].id])
        // Bought items remain accessible at the end in their original relative order.
        let boughtPage = BuyingListActivitySnapshot(name: "Mercado", allItems: purchased, page: 2)
        precondition(boughtPage.items.map(\.id) == [pending[0].id, pending[1].id])
        let laterPage = BuyingListActivitySnapshot(name: "Mercado", allItems: pending, page: 2)
        var laterPurchased = pending
        laterPurchased[4].isBought = true
        laterPurchased[5].isBought = true
        let advanced = BuyingListActivitySnapshot(name: "Mercado", allItems: laterPurchased, page: 2, previous: laterPage)
        precondition(advanced.page == 0 && advanced.items.map(\.id) == [pending[0].id, pending[1].id])
        // Reverting a purchase returns it to the unbought group.
        purchased[0].isBought = false
        let unmarked = BuyingListActivitySnapshot(name: "Mercado", allItems: purchased, previous: boughtPage)
        precondition(unmarked.items.first?.id == pending[0].id)
        let allBought = pending.map { item in
            var item = item
            item.isBought = true
            return item
        }
        let finished = BuyingListActivitySnapshot(name: "Mercado", allItems: allBought, page: 2, previous: laterPage)
        precondition(finished.page == 2 && finished.boughtCount == finished.totalCount)
        let longText = String(repeating: "🧑🏽‍🌾", count: 500)
        let longItems = (0..<100).map { _ in
            BuyingListActivitySnapshot.Item(id: UUID(), name: longText, isBought: false)
        }
        let bounded = BuyingListActivitySnapshot(name: longText, allItems: longItems)
        let encoded = try JSONEncoder().encode(bounded)
        precondition(encoded.count < 4096)
        precondition(tryDecode(encoded) == bounded)
        print("PASS: unbought-first ordering, automatic advancement, purchase reversal, all-bought lists, paging, totals, deletion clamping, bounded payload, Codable round trip")
    }

    static func tryDecode(_ data: Data) -> BuyingListActivitySnapshot {
        try! JSONDecoder().decode(BuyingListActivitySnapshot.self, from: data)
    }
}
