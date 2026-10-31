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
    @State private var isFood: Bool = false
    @State private var buyDate: Date = Date()
    @State private var expirationDate: Date = Date()
    @State private var selectedImage: Data? = nil
    @State private var selectedItem: PhotosPickerItem? = nil
    @State private var showingCamera = false

    init(product: Product?) {
        self.product = product
        _productName = State(initialValue: product?.name ?? "")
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

                    Button("Tirar foto") {
                        showingCamera = true
                    }
                    .fullScreenCover(isPresented: $showingCamera) {
                        CameraPicker(imageData: $selectedImage)
                    }
                    PhotosPicker(
                        "Selecione imagem do produto",
                        selection: $selectedItem,
                        matching: .images
                    )
                    if let product {
                        if product.finishedDate == nil {
                            Button {
                                product.finishedDate = Date()
                                dismiss()
                            } label: {
                                Text("Finalizar")
                            }
                        }
                    }
                }

                HStack {
                    ProductCard(
                        product: Product(
                            name: productName,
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
                            product.isFood = isFood
                            product.buyDate = buyDate
                            product.expirationDate = expirationDate
                            product.uiImage = selectedImage
                        } else {
                            let product = Product(
                                name: productName,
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

        }.onChange(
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
            ZStack {
                Color.appBackground
                    .ignoresSafeArea()

                ScrollView {
                    if cardViewType == .detailed {
                        LazyVStack {
                            productCards
                        }
                    } else {
                        WrappingHStack(
                            alignment: .leading,
                            horizontalSpacing: 0
                        ) {
                            productCards
                        }
                    }
                }
                .contentMargins(16, for: .scrollContent)
            }
            .toolbar {
                ToolbarItem(placement: .title) {
                    Text("Produtos")
                }
                ToolbarItem {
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
                ToolbarSpacer()
                ToolbarItem {
                    Button {
                        productSheet = .add
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
        }
        .overlay {
            if products.isEmpty {
                ContentUnavailableView {
                    Label(
                        "Voce não registrou nenhum produto ainda",
                        systemImage: "shippingbox"
                    )
                }
            }
        }
        .sheet(item: $productSheet) { productSheet in
            AddProduct(product: productSheet.product)
        }
    }
}

struct GroceriesFormView: View {
    @State private var text: String = ""
    @State private var isSelected: Bool = false
    @State private var products: [Product] = []

    @ViewBuilder
    func item(product: Product?) -> some View {
        HStack {
            Button {
                if let product = product {
                    if product.buyDate != nil {
                        product.buyDate = nil
                    } else {
                        product.buyDate = Date()
                    }
                }
            } label: {
                Image(systemName: product?.buyDate != nil ? "circle.fill" : "circle")
            }
            if let product = product {
                Text(product.name)
            } else {
                TextField("qualquer coisa...", text: $text)
                    .onSubmit {
                        products.append(Product.new(name: text))
                        text = ""
                    }
            }
        }
    }

    var body: some View {
        List {
            item(product: nil)
            ForEach(products) { product in
                item(product: product)
            }
        }
        .navigationTitle("Compras")
    }
}

struct GroceriesListView: View {

    let formString = "groceries/form"
    @State private var isFormPresented = false

    @State private var buyingLists: [BuyingList]

    init(buyingLists: [BuyingList]) {
        self.buyingLists = buyingLists
    }

    var body: some View {
        NavigationStack {
            ZStack {
                List {
                    ForEach(buyingLists) { buyingList in
                        Text(buyingList.name)
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .title) {
                    Text("Lista de compras")
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isFormPresented = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .navigationDestination(isPresented: $isFormPresented) {
                GroceriesFormView()
            }
        }
    }
}

struct Main: View {
    @Environment(DataContainer.self) private var dataContainer
    @Query(sort: \Product.finishedDate) private var products: [Product]

    @State private var tab: Int = 1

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
                    GroceriesListView(
                        buyingLists: BuyingList.mockedBuyingList()
                    )
                }
            }
        }
    }
}

#Preview {
    Main().sampleDataContainer()
}
