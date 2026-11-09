import Foundation
import SwiftData

@Model
final class BuyingList {
    var id = UUID()
    var name: String
    var createdAt = Date()
    var isManuallyCompleted = false
    var completedAt: Date?
    @Relationship(deleteRule: .cascade, inverse: \BuyingItem.list)
    var items: [BuyingItem] = []

    init(name: String) {
        self.name = name
    }

    var boughtItemCount: Int { items.filter(\.isBought).count }

    var isDone: Bool {
        isManuallyCompleted
    }

    static func defaultName(
        existingLists: [BuyingList],
        date: Date = Date(),
        calendar: Calendar = .current
    ) -> String {
        let week = calendar.component(.weekOfYear, from: date)
        let baseName = "Semana \(week)"
        let listsThisWeek = existingLists.filter {
            calendar.isDate($0.createdAt, equalTo: date, toGranularity: .weekOfYear)
        }
        let existingNames = Set(listsThisWeek.map(\.name))
        var suffix = listsThisWeek.count
        var name = suffix == 0 ? baseName : "\(baseName).\(suffix)"
        while existingNames.contains(name) {
            suffix += 1
            name = "\(baseName).\(suffix)"
        }
        return name
    }

    var orderedItems: [BuyingItem] {
        items.sorted {
            if $0.position == $1.position { return $0.createdAt < $1.createdAt }
            return $0.position < $1.position
        }
    }
}

@Model
final class BuyingItem {
    var id = UUID()
    var name: String
    var position: Int
    var createdAt = Date()
    var isBought = false
    var boughtAt: Date?
    var isFood = true
    var receiptProductCode: String?
    var brand = ""
    var expirationDate: Date?
    @Attribute(.externalStorage) var uiImage: Data?
    var list: BuyingList?

    init(name: String, position: Int) {
        self.name = name
        self.position = position
    }

    func setBought(_ bought: Bool, date: Date = Date()) {
        guard bought != isBought else { return }
        isBought = bought
        boughtAt = bought ? date : nil
    }
}
