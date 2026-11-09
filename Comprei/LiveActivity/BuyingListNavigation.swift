import Foundation
import SwiftUI

@Observable
@MainActor
final class BuyingListNavigation {
    var path: [BuyingList] = []
    var addItemListID: UUID?
    var addItemRequest = UUID()

    func open(_ list: BuyingList, addItem: Bool) {
        addItemListID = addItem && !list.isDone ? list.id : nil
        addItemRequest = UUID()
        path = [list]
    }
}
