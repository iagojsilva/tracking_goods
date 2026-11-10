import PhotosUI
import Playgrounds
import SwiftData
import SwiftUI

func formatDate(date: Date) -> String {
    return date.formatted(
        date: .abbreviated,
        time: .omitted
    )
}

struct AddProduct: View {
    let product: Product?

    @Environment(\.dismiss) private var dismiss
    @Environment(DataContainer.self) private var dataContainer

    @State private var productName: String = ""
    @State private var brand: String = ""
    @State private var isFood: Bool = false
    @State private var buyDate: Date = Date()
    @State private var expirationDate: Date = Date()
    @State private var selectedImage: Data? = nil
    @State private var selectedItem: PhotosPickerItem? = nil
    @State private var showingCamera = false
    @State private var showingPhotoLibrary = false
    @State private var completionError: String?

    init(product: Product?) {
        self.product = product
        _productName = State(initialValue: product?.name ?? "")
        _brand = State(initialValue: product?.brand ?? "")
        _isFood = State(initialValue: product?.isFood ?? false)
        _buyDate = State(initialValue: product?.buyDate ?? Date())
        _expirationDate = State(
            initialValue: product?.expirationDate ?? Date()
        )
        _selectedImage = State(initialValue: product?.uiImage)
    }

    var body: some View {
        NavigationStack {
            VStack {
                Form {
                    TextField("Nome do produto", text: $productName)
                    BrandField(brand: $brand)
                    Toggle(isOn: $isFood) {
                        Text("É comida?")
                    }
                    if isFood {
                        DatePicker(
                            "Data de validade",
                            selection: $expirationDate,
                            displayedComponents: .date
                        )
                    }
                    DatePicker(
                        "Data de compra",
                        selection: $buyDate,
                        displayedComponents: .date
                    )

                    Menu {
                        Button("Tirar foto", systemImage: "camera") {
                            showingCamera = true
                        }
                        Button("Escolher da galeria", systemImage: "photo.on.rectangle") {
                            showingPhotoLibrary = true
                        }
                    } label: {
                        Label(
                            selectedImage == nil ? "Adicionar foto" : "Trocar foto",
                            systemImage: "photo"
                        )
                    }
                    .fullScreenCover(isPresented: $showingCamera) {
                        CameraPicker(imageData: $selectedImage)
                    }
                    .photosPicker(
                        isPresented: $showingPhotoLibrary,
                        selection: $selectedItem,
                        matching: .images
                    )
                    if let product {
                        Button(
                            product.finishedDate == nil ? "Finalizar" : "Desfazer finalização",
                            systemImage: product.finishedDate == nil ? "checkmark.circle" : "arrow.uturn.backward"
                        ) {
                            updateCompletion(product)
                        }
                    }
                }

                HStack {
                    ProductCard(
                        product: Product(
                            name: productName,
                            brand: brand,
                            isFood: isFood,
                            buyDate: buyDate,
                            expirationDate: expirationDate,
                            uiImage: selectedImage
                        )
                    )
                }.padding(20)
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(self.product != nil ? "Salvar" : "Adicionar") {
                        if let product {
                            product.name = productName
                            product.brand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
                            product.isFood = isFood
                            product.buyDate = buyDate
                            product.expirationDate = expirationDate
                            product.uiImage = selectedImage
                        } else {
                            let product = Product(
                                name: productName,
                                brand: brand.trimmingCharacters(in: .whitespacesAndNewlines),
                                isFood: isFood,
                                buyDate: buyDate,
                                expirationDate: expirationDate,
                                uiImage: selectedImage
                            )
                            dataContainer.context.insert(product)
                        }
                        try? dataContainer.context.save()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .principal) {
                    Text("Adicionar produto")
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "arrow.left")
                    }
                }
            }

        }
        .alert("Não foi possível atualizar o produto", isPresented: Binding(
            get: { completionError != nil },
            set: { if !$0 { completionError = nil } }
        )) {
            Button("OK", role: .cancel) { completionError = nil }
        } message: {
            Text(completionError ?? "")
        }
        .onChange(
            of: selectedItem,
            { _, newItem in
                Task {
                    if let data = try? await newItem?.loadTransferable(
                        type: Data.self
                    ) {
                        selectedImage = data
                    }
                }
            }
        )
    }

    private func updateCompletion(_ product: Product) {
        guard product.modelContext != nil, !product.isDeleted else { return }
        product.finishedDate = product.finishedDate == nil ? Date() : nil
        do {
            try dataContainer.context.save()
            dismiss()
        } catch {
            dataContainer.context.rollback()
            completionError = error.localizedDescription
        }
    }
}

struct InventoryView: View {
    @State private var productSheet: ProductSheet?
    @State private var cardViewType: CardViewType = .detailed
    @AppStorage("isSimpleView") private var isSimpleView = false

    private var dataContainer: DataContainer
    private var products: [Product]

    init(dataContainer: DataContainer, products: [Product]) {
        self.dataContainer = dataContainer
        self.products = products
        if isSimpleView {
            _cardViewType = State(initialValue: .simple)
        }
    }

    @ViewBuilder
    private var productCards: some View {
        ForEach(products) { product in
            ProductCard(
                product: product,
                viewType: cardViewType
            )
            .onTapGesture {
                productSheet = .edit(product)
            }
            .contextMenu {
                Button {
                    dataContainer.context.delete(product)
                    try? dataContainer.context.save()
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
    }

    var body: some View {
        NavigationStack {
            CollectionPage(title: "Inventário") {
                if products.isEmpty {
                    CollectionEmptyState(
                        title: "Nenhum produto",
                        systemImage: "shippingbox",
                        description: "Adicione produtos para acompanhar suas compras.",
                        actionTitle: "Adicionar produto",
                        action: { productSheet = .add }
                    )
                } else {
                    ScrollView {
                        if cardViewType == .detailed {
                            LazyVStack {
                                productCards
                            }
                        } else {
                            WrappingHStack(
                                alignment: .leading,
                                horizontalSpacing: 12,
                                verticalSpacing: 12
                            ) {
                                productCards
                            }
                        }
                    }
                    .contentMargins(16, for: .scrollContent)
                }
            }
            .toolbar {
                if !products.isEmpty {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            cardViewType.toggle()
                            if cardViewType == .simple {
                                isSimpleView = true
                            } else {
                                isSimpleView = false
                            }
                        } label: {
                            Image(systemName: "text.justify.left")
                        }
                    }
                    ToolbarSpacer(.fixed, placement: .primaryAction)
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Adicionar produto", systemImage: "plus") {
                        productSheet = .add
                    }
                }
            }
        }
        .sheet(item: $productSheet) { productSheet in
            AddProduct(product: productSheet.product)
        }
    }
}

struct Main: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(DataContainer.self) private var dataContainer
    @Query(sort: \Product.finishedDate) private var products: [Product]
    @Query(sort: \BuyingList.createdAt) private var reminderLists: [BuyingList]

    @State private var navigation = BuyingListNavigation()
    @State private var tab: Int = 1
    @State private var buyingSyncError: String?
    @State private var reminderError: String?

    private var reminderUpdateKey: [String] {
        [scenePhase == .active ? "active" : "inactive"] + reminderLists.map {
            "\($0.id):\($0.isDone):\($0.name)"
        }
    }

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()
            TabView(selection: $tab) {
                Tab("Inventário", systemImage: "barcode.viewfinder", value: 0) {
                    InventoryView(
                        dataContainer: dataContainer,
                        products: products
                    )
                }
                Tab("Compras", systemImage: "basket", value: 1) {
                    GroceriesListView()
                }
            }
        }
        .task {
            do {
                try BuyingListProductSync.synchronize(in: dataContainer.context, backfillCompletedLists: true)
                try dataContainer.context.save()
            } catch {
                dataContainer.context.rollback()
                buyingSyncError = "Não foi possível atualizar os produtos das listas concluídas. \(error.localizedDescription)"
            }
        }
        .environment(navigation)
        .onOpenURL { url in
            guard url.scheme == "comprei", url.host == "buying-list",
                  let id = UUID(uuidString: url.lastPathComponent) else { return }
            do {
                let lists = try dataContainer.context.fetch(FetchDescriptor<BuyingList>())
                guard let list = lists.first(where: { $0.id == id }) else { return }
                let add = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                    .queryItems?.contains(where: { $0.name == "add" && $0.value == "true" }) == true
                tab = 1
                navigation.open(list, addItem: add)
            } catch {
                buyingSyncError = "Não foi possível abrir a lista. \(error.localizedDescription)"
            }
        }
        .onChange(of: tab) { _, selected in
            if selected != 1 { BuyingListLiveActivity.visibleListID = nil }
            else { BuyingListLiveActivity.visibleListID = navigation.path.last?.id }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .inactive, tab == 1 {
                BuyingListLiveActivity.startVisibleList(in: dataContainer.context)
            } else if phase == .background {
                BuyingListLiveActivity.didEnterBackground()
            } else if phase == .active {
                Task { await BuyingListLiveActivity.didBecomeActive(in: dataContainer.context) }
            }
        }
        .buyingError($buyingSyncError)
        .task(id: reminderUpdateKey) {
            guard scenePhase == .active else { return }
            do {
                try await BuyingListReminders.shared.refresh(in: dataContainer.context, requestPermission: true)
            } catch {
                reminderError = error.localizedDescription
            }
        }
        .alert("Não foi possível agendar os lembretes", isPresented: Binding(
            get: { reminderError != nil },
            set: { if !$0 { reminderError = nil } }
        )) {
            Button("OK", role: .cancel) { reminderError = nil }
        } message: {
            Text(reminderError ?? "")
        }
    }
}

#Preview {
    Main().sampleDataContainer()
}
