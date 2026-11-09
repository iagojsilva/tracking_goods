import Foundation
import SwiftData

@MainActor
enum BuyingListItemActions {
    enum Action { case setBought(Bool), remove }
    enum ActionError: LocalizedError {
        case unavailable
        var errorDescription: String? { "Esta lista ou item não está mais disponível para edição." }
    }

    static func apply(
        _ action: Action, listID: UUID, itemID: UUID, in context: ModelContext, date: Date = Date()
    ) throws {
        let lists = try context.fetch(FetchDescriptor<BuyingList>())
        guard let list = lists.first(where: { $0.id == listID && !$0.isDeleted && !$0.isDone }),
              let item = list.items.first(where: { $0.id == itemID && !$0.isDeleted }) else {
            throw ActionError.unavailable
        }
        do {
            switch action {
            case .setBought(let bought): item.setBought(bought, date: date)
            case .remove:
                list.items.removeAll { $0.id == itemID }
                context.delete(item)
            }
            try BuyingListProductSync.synchronize(in: context)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}
