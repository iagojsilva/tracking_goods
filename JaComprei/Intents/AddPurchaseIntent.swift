import AppIntents
import Foundation
import SwiftData

struct AddPurchaseIntent: AppIntent {
    static var title: LocalizedStringResource = "Adicionar compra"
    static var description = IntentDescription(
        "Adiciona um item à lista de compras aberta mais recente. Se todas as listas estiverem concluídas, cria uma nova lista."
    )
    static var supportedModes: IntentModes { .background }

    @Parameter(title: "Item", requestValueDialog: "O que você precisa comprar?")
    var itemName: String

    static var parameterSummary: some ParameterSummary {
        Summary("Adicionar \(\.$itemName) à lista de compras")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard !itemName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw $itemName.needsValueError("Qual item você precisa comprar?")
        }

        let added: BuyingListActions.AddedItem
        do {
            let container = try DataContainer.persistentModelContainer()
            added = try BuyingListActions.addItem(named: itemName, in: container.mainContext)
        } catch {
            throw PurchaseError.couldNotSave
        }
        return .result(dialog: "Adicionei \(added.name) à lista \(added.listName).")
    }

    private enum PurchaseError: LocalizedError {
        case couldNotSave

        var errorDescription: String? {
            "Não foi possível salvar o item no Já Comprei. Tente novamente."
        }
    }
}

struct JaCompreiShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddPurchaseIntent(),
            phrases: [
                "Adicionar compra no \(.applicationName)",
                "Adicionar item no \(.applicationName)",
                "Preciso comprar no \(.applicationName)"
            ],
            shortTitle: "Adicionar compra",
            systemImageName: "basket.badge.plus"
        )
    }
}
