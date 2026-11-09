import SwiftData
import SwiftUI

// All list mutations save explicitly so failures can be shown and rolled back.
@MainActor
func saveBuyingChange(
    in context: ModelContext,
    error: Binding<String?>,
    change: () -> Void
) -> Bool {
    change()
    do {
        try BuyingListProductSync.synchronize(in: context)
        try context.save()
        // Finish updating scheduled reminders even if the view disappears or the app backgrounds.
        Task {
            await BuyingListLiveActivity.refresh(in: context)
            do {
                try await BuyingListReminders.shared.refresh(in: context, requestPermission: false)
            } catch {
                print("Could not update buying list reminders: \(error)")
            }
        }
        return true
    } catch let saveError {
        context.rollback()
        error.wrappedValue = "Não foi possível salvar as alterações. \(saveError.localizedDescription)"
        return false
    }
}

extension View {
    func buyingError(_ message: Binding<String?>) -> some View {
        alert("Não foi possível salvar", isPresented: Binding(
            get: { message.wrappedValue != nil },
            set: { if !$0 { message.wrappedValue = nil } }
        )) {
            Button("OK", role: .cancel) { message.wrappedValue = nil }
        } message: {
            Text(message.wrappedValue ?? "")
        }
    }
}

struct GroceriesListView: View {
    @Environment(BuyingListNavigation.self) private var navigation
    @Environment(\.modelContext) private var context
    @Query(sort: \BuyingList.createdAt, order: .reverse) private var buyingLists: [BuyingList]
    @State private var editingList: BuyingList?
    @State private var deletingList: BuyingList?
    @State private var errorMessage: String?

    var body: some View {
        @Bindable var navigation = navigation
        NavigationStack(path: $navigation.path) {
            CollectionPage(title: "Listas de compras") {
                if buyingLists.isEmpty {
                    CollectionEmptyState(
                        title: "Nenhuma lista de compras",
                        systemImage: "basket",
                        description: "Crie uma lista e adicione o que você precisa comprar.",
                        actionTitle: "Criar lista",
                        action: createList
                    )
                } else {
                    List {
                        ForEach(buyingLists) { list in
                            NavigationLink(value: list) {
                                HStack(spacing: 12) {
                                    Image(systemName: list.isDone ? "checkmark.circle.fill" : "list.bullet")
                                        .font(.title2)
                                        .foregroundStyle(.tint)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(list.name)
                                        if list.isDone {
                                            Text("Concluída")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer()
                                    Text("\(list.boughtItemCount)/\(list.items.count)")
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.vertical, 6)
                            }
                            .swipeActions {
                                Button("Excluir", role: .destructive) { deletingList = list }
                                Button("Renomear") { editingList = list }
                                    .tint(.blue)
                            }
                            .contextMenu {
                                Button("Renomear", systemImage: "pencil") { editingList = list }
                                Button("Excluir lista", systemImage: "trash", role: .destructive) {
                                    deletingList = list
                                }
                            }
                        }
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Nova lista", systemImage: "plus", action: createList)
                }
            }
            .navigationDestination(for: BuyingList.self) { list in
                GroceriesFormView(buyingList: list, focusNewItemOnOpen: navigation.addItemListID == list.id)
            }
            .sheet(item: $editingList) { BuyingListNameSheet(list: $0) }
            .confirmationDialog(
                "Excluir a lista “\(deletingList?.name ?? "")”?",
                isPresented: Binding(
                    get: { deletingList != nil },
                    set: { if !$0 { deletingList = nil } }
                ), titleVisibility: .visible
            ) {
                Button("Excluir lista", role: .destructive) {
                    if let list = deletingList {
                        _ = saveBuyingChange(in: context, error: $errorMessage) {
                            context.delete(list)
                        }
                    }
                    deletingList = nil
                }
            } message: {
                Text("Todos os itens desta lista também serão excluídos, incluindo os produtos vinculados no inventário.")
            }
            .buyingError($errorMessage)
        }
    }
    private func createList() {
        let list = BuyingList(name: BuyingList.defaultName(existingLists: buyingLists))
        if saveBuyingChange(in: context, error: $errorMessage, change: {
            context.insert(list)
        }) {
            navigation.open(list, addItem: true)
        }
    }
}

private struct BuyingListNameSheet: View {
    let list: BuyingList
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var errorMessage: String?
    @State private var confirmsRename = false
    @State private var renameConfirmed = false
    @FocusState private var isFocused: Bool

    init(list: BuyingList) {
        self.list = list
        _name = State(initialValue: list.name)
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Nome da lista", text: $name)
                        .font(.title2.weight(.semibold))
                        .focused($isFocused)
                        .submitLabel(.done)
                        .onSubmit(save)
                } header: {
                    Image(systemName: "list.bullet.circle.fill")
                        .font(.system(size: 64))
                        .foregroundStyle(.tint)
                        .frame(maxWidth: .infinity)
                        .padding()
                }
            }
            .background(TapOutsideToDismissKeyboard { isFocused = false })
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Renomear lista")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar", action: save)
                        .disabled(trimmedName.isEmpty)
                }
            }
            .confirmationDialog("Alterar lista concluída?", isPresented: $confirmsRename, titleVisibility: .visible) {
                Button("Salvar alteração") { renameConfirmed = true; save() }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Esta lista está vinculada a produtos no inventário. Alterações nos itens afetam esses produtos.")
            }
            .task { isFocused = true }
            .buyingError($errorMessage)
        }
    }

    private func save() {
        guard !trimmedName.isEmpty else { return }
        if (list.isDone || list.completedAt != nil), !renameConfirmed, trimmedName != list.name {
            confirmsRename = true
            return
        }
        if saveBuyingChange(in: context, error: $errorMessage, change: {
            list.name = trimmedName
        }) { dismiss() }
    }
}

enum BuyingItemField: Hashable {
    case item(UUID)
    case newItem
}

struct GroceriesFormView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(BuyingListNavigation.self) private var navigation
    let buyingList: BuyingList
    var focusNewItemOnOpen = false
    @State private var hasFocusedOnOpen = false
    @State private var showsEditConfirmation = false

    private var needsEditConfirmation: Bool {
        buyingList.isDone
    }
    @Environment(\.modelContext) private var context
    @State private var newItemName = ""
    @State private var isRenaming = false
    @State private var isImportingReceipt = false
    @State private var errorMessage: String?
    @State private var focusedField: BuyingItemField?

    var body: some View {
        ScrollViewReader { proxy in
            List {
                Section {
                    ForEach(buyingList.orderedItems) { item in
                        BuyingItemRow(
                            item: item,
                            focusedField: $focusedField,
                            onNext: { focusNextItem(after: item) },
                            onDelete: { deleteItems([item]) }
                        )
                        .id(BuyingItemField.item(item.id))
                    }
                    .onDelete(perform: deleteItems)
                    .onMove(perform: moveItems)

                    HStack {
                        Image(systemName: "circle")
                            .foregroundStyle(.secondary)
                            .font(.title2)
                            .frame(width: 32, height: 44)
                        BuyingListTextField(
                            placeholder: "Adicionar item",
                            text: $newItemName,
                            focusedField: $focusedField,
                            field: .newItem,
                            onReturn: {
                                if addItem() { focusedField = .newItem }
                            }
                        )
                        if !newItemName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Button("Adicionar", systemImage: "arrow.up.circle.fill") { addItem() }
                                .labelStyle(.iconOnly)
                                .buttonStyle(.borderless)
                        }
                    }
                    .id(BuyingItemField.newItem)
                } footer: {
                    Text("\(buyingList.boughtItemCount) de \(buyingList.items.count) comprados")
                }
                .disabled(needsEditConfirmation)

                Section {
                    if buyingList.isDone {
                        Label("Lista concluída", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                    if buyingList.isManuallyCompleted {
                        Button("Reabrir lista", systemImage: "arrow.uturn.backward") {
                            showsEditConfirmation = true
                        }
                        .confirmationDialog("Reabrir lista?", isPresented: $showsEditConfirmation, titleVisibility: .visible) {
                            Button("Reabrir e atualizar produtos") { setManuallyCompleted(false) }
                            Button("Cancelar", role: .cancel) {}
                        } message: {
                            Text("As alterações nesta lista atualizarão os produtos vinculados no inventário. Desmarcar ou excluir um item removerá seu produto.")
                        }
                    } else if !buyingList.isDone {
                        Button("Concluir lista", systemImage: "checkmark.circle") {
                            setManuallyCompleted(true)
                        }
                    }
                } footer: {
                    if buyingList.isManuallyCompleted {
                        Text("Os itens comprados estão no inventário. Alterações nesta lista atualizarão os produtos vinculados.")
                    } else if !buyingList.isDone {
                        Text("Conclua a lista para adicionar os itens comprados ao inventário. Os itens desmarcados não serão adicionados.")
                    }
                }
            }
            .onChange(of: focusedField) { _, field in
                if let field { proxy.scrollTo(field, anchor: .center) }
            }
            .onChange(of: buyingList.items.count) { _, _ in
                if focusedField == .newItem { proxy.scrollTo(BuyingItemField.newItem, anchor: .center) }
            }
        }
        .background(TapOutsideToDismissKeyboard { focusedField = nil })
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(buyingList.name)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if focusNewItemOnOpen, !hasFocusedOnOpen {
                hasFocusedOnOpen = true
                focusedField = .newItem
                if navigation.addItemListID == buyingList.id { navigation.addItemListID = nil }
            }
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                Button {
                    focusedField = nil
                    isRenaming = true
                } label: {
                    HStack(spacing: 6) {
                        Text(buyingList.name)
                            .font(.headline)
                            .lineLimit(1)
                        Image(systemName: "pencil")
                            .font(.caption)
                    }
                    .foregroundStyle(.primary)
                }
                .accessibilityLabel("Renomear lista: \(buyingList.name)")
                .disabled(needsEditConfirmation)
            }
            ToolbarItemGroup(placement: .primaryAction) {
                Button("Importar cupom", systemImage: "doc.text.viewfinder") {
                    focusedField = nil
                    isImportingReceipt = true
                }
                .disabled(needsEditConfirmation)
                EditButton()
                    .disabled(needsEditConfirmation)
                Menu {
                    Button("Renomear lista", systemImage: "pencil") {
                        isRenaming = true
                    }
                } label: {
                    Label("Opções da lista", systemImage: "ellipsis.circle")
                }
                .disabled(needsEditConfirmation)
            }
            ToolbarItemGroup(placement: .bottomBar) {
                Button("Novo item", systemImage: "plus.circle.fill") {
                    focusedField = .newItem
                }
                .disabled(needsEditConfirmation)
                Spacer()
                if focusedField == .newItem {
                    Button("Concluído") {
                        if newItemName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            focusedField = nil
                        } else if addItem() { focusedField = nil }
                    }
                }
            }
        }
        .onChange(of: focusedField) { previous, current in
            if previous == .newItem, current != .newItem { addItem() }
        }
        .onAppear { BuyingListLiveActivity.visibleListID = buyingList.id }
        .onChange(of: scenePhase) { _, phase in
            if phase == .inactive {
                focusedField = nil
                addItem()
            }
        }
        .onChange(of: navigation.addItemRequest) { _, _ in
            if navigation.addItemListID == buyingList.id, !buyingList.isDone {
                focusedField = .newItem
                navigation.addItemListID = nil
            }
        }
        .onDisappear {
            addItem()
            if BuyingListLiveActivity.visibleListID == buyingList.id {
                BuyingListLiveActivity.visibleListID = nil
            }
        }
        .sheet(isPresented: $isImportingReceipt) { ReceiptImportView(list: buyingList) }
        .sheet(isPresented: $isRenaming) { BuyingListNameSheet(list: buyingList) }
        .buyingError($errorMessage)
    }

    @discardableResult
    private func addItem() -> Bool {
        let name = newItemName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, buyingList.modelContext != nil, !buyingList.isDeleted else { return false }
        let saved = saveBuyingChange(in: context, error: $errorMessage) {
            let position = (buyingList.items.map(\.position).max() ?? -1) + 1
            let item = BuyingItem(name: name, position: position)
            context.insert(item)
            buyingList.items.append(item)
        }
        if saved { newItemName = "" }
        return saved
    }

    private func setManuallyCompleted(_ completed: Bool) {
        // Save any pending entry before deciding whether the list is complete.
        if !newItemName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            guard addItem() else { return }
        }
        focusedField = nil
        _ = saveBuyingChange(in: context, error: $errorMessage) {
            buyingList.isManuallyCompleted = completed
            if completed && buyingList.completedAt == nil { buyingList.completedAt = Date() }
        }
    }

    private func focusNextItem(after item: BuyingItem) {
        let items = buyingList.orderedItems
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        focusedField = index + 1 < items.count ? .item(items[index + 1].id) : .newItem
    }

    private func deleteItems(at offsets: IndexSet) {
        let items = buyingList.orderedItems
        _ = deleteItems(offsets.map { items[$0] })
    }

    @discardableResult
    private func deleteItems(_ items: [BuyingItem]) -> Bool {
        let items = items.filter { $0.modelContext != nil && !$0.isDeleted }
        guard !items.isEmpty else { return false }
        let deletedIDs = Set(items.map(\.id))
        let saved = saveBuyingChange(in: context, error: $errorMessage) {
            buyingList.items.removeAll { deletedIDs.contains($0.id) }
            for item in items { context.delete(item) }
        }
        if saved, case let .item(id) = focusedField, deletedIDs.contains(id) {
            focusedField = nil
        }
        return saved
    }

    private func moveItems(from offsets: IndexSet, to destination: Int) {
        var items = buyingList.orderedItems
        items.move(fromOffsets: offsets, toOffset: destination)
        _ = saveBuyingChange(in: context, error: $errorMessage) {
            for (index, item) in items.enumerated() { item.position = index }
        }
    }
}

private struct BuyingItemRow: View {
    let item: BuyingItem
    @Environment(\.modelContext) private var context
    @State private var name: String
    @State private var errorMessage: String?
    @State private var isExpanded = false
    @State private var isEmptyDeletionScheduled = false
    let focusedField: Binding<BuyingItemField?>
    let onNext: () -> Void
    let onDelete: () -> Bool

    init(
        item: BuyingItem,
        focusedField: Binding<BuyingItemField?>,
        onNext: @escaping () -> Void,
        onDelete: @escaping () -> Bool
    ) {
        self.focusedField = focusedField
        self.onNext = onNext
        self.onDelete = onDelete
        self.item = item
        _name = State(initialValue: item.name)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button {
                    _ = saveBuyingChange(in: context, error: $errorMessage) {
                        item.setBought(!item.isBought)
                    }
                } label: {
                    Image(systemName: item.isBought ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                        .foregroundStyle(item.isBought ? Color.accentColor : Color.secondary)
                        .frame(width: 32, height: 44)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(item.isBought ? "Marcar \(item.name) como não comprado" : "Marcar \(item.name) como comprado")
                .accessibilityValue(item.isBought ? "Comprado" : "Não comprado")

                BuyingListTextField(
                    placeholder: "Nome do item",
                    text: $name,
                    focusedField: focusedField,
                    field: .item(item.id),
                    isBought: item.isBought,
                    onReturn: { onNext(); commit() }
                )
                .fixedSize(horizontal: false, vertical: true)
                .onChange(of: focusedField.wrappedValue) { previous, current in
                    if previous == .item(item.id), current != .item(item.id) { commit() }
                }
                .onDisappear { commit() }

                Button {
                    commit()
                    focusedField.wrappedValue = nil
                    isExpanded.toggle()
                } label: {
                    Image(systemName: isExpanded ? "info.circle.fill" : "info.circle")
                        .font(.title3)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Detalhes de \(item.name)")
                .accessibilityValue(isExpanded ? "Expandido" : "Recolhido")
            }
            .fixedSize(horizontal: false, vertical: true)
            // Keep UIKit's input frame stable while the space below it expands.
            .transaction { $0.animation = nil }

            VStack(alignment: .leading, spacing: 0) {
                if isExpanded {
                    BuyingItemDetailsView(item: item)
                        .padding(.leading, 40)
                        .padding(.trailing, 8)
                        .padding(.vertical, 12)
                        .transition(.identity)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .contentShape(Rectangle())
        .contextMenu {
            Button("Excluir item", systemImage: "trash", role: .destructive) {
                _ = onDelete()
            }
        }
        .accessibilityAction(named: "Excluir item") { _ = onDelete() }
        .buyingError($errorMessage)
    }

    private func commit() {
        guard item.modelContext != nil, !item.isDeleted else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            // UIKit must finish resigning the field before List removes its cell.
            // A synchronous deletion here can reenter endEditing / cell updates.
            guard !isEmptyDeletionScheduled else { return }
            isEmptyDeletionScheduled = true
            DispatchQueue.main.async {
                isEmptyDeletionScheduled = false
                guard item.modelContext != nil, !item.isDeleted,
                      focusedField.wrappedValue != .item(item.id),
                      name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                if !onDelete() { name = item.name }
            }
            return
        }
        guard trimmed != item.name else { name = trimmed; return }
        do {
            if let code = item.receiptProductCode {
                try ReceiptProductName.remember(code: code, name: trimmed, in: context)
            }
        } catch {
            context.rollback()
            errorMessage = "Não foi possível salvar o nome do produto."
            return
        }
        let saved = saveBuyingChange(in: context, error: $errorMessage) { item.name = trimmed }
        name = saved ? trimmed : item.name
    }
}
