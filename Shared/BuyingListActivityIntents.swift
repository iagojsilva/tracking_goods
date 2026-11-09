import AppIntents
import Foundation

struct SetBuyingItemBoughtIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Marcar compra na lista"
    @Parameter(title: "Lista") var listID: String
    @Parameter(title: "Item") var itemID: String
    @Parameter(title: "Comprado") var bought: Bool

    init() {}
    init(listID: UUID, itemID: UUID, bought: Bool) {
        self.listID = listID.uuidString
        self.itemID = itemID.uuidString
        self.bought = bought
    }

    @MainActor func perform() async throws -> some IntentResult {
#if !WIDGET_EXTENSION
        await BuyingListLiveActivity.perform(listID: listID, itemID: itemID, action: .setBought(bought))
#endif
        return .result()
    }
}

struct RemoveBuyingItemIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Remover item da lista"
    @Parameter(title: "Lista") var listID: String
    @Parameter(title: "Item") var itemID: String

    init() {}
    init(listID: UUID, itemID: UUID) {
        self.listID = listID.uuidString
        self.itemID = itemID.uuidString
    }

    @MainActor func perform() async throws -> some IntentResult {
#if !WIDGET_EXTENSION
        await BuyingListLiveActivity.perform(listID: listID, itemID: itemID, action: .remove)
#endif
        return .result()
    }
}

struct BuyingListActivityPageIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Ver itens da lista"
    @Parameter(title: "Lista") var listID: String
    @Parameter(title: "Página") var page: Int

    init() {}
    init(listID: UUID, page: Int) {
        self.listID = listID.uuidString
        self.page = page
    }

    @MainActor func perform() async throws -> some IntentResult {
#if !WIDGET_EXTENSION
        await BuyingListLiveActivity.showPage(listID: listID, page: page)
#endif
        return .result()
    }
}
