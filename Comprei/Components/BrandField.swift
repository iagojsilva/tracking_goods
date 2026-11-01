import SwiftData
import SwiftUI

struct BrandField: View {
    @Binding var brand: String
    var onCommit: () -> Void
    @Query(sort: \Product.brand) private var products: [Product]
    @Query(sort: \BuyingItem.brand) private var buyingItems: [BuyingItem]
    @State private var lastCommittedBrand: String
    @FocusState private var isFocused: Bool

    init(brand: Binding<String>, onCommit: @escaping () -> Void = {}) {
        _brand = brand
        self.onCommit = onCommit
        _lastCommittedBrand = State(initialValue: brand.wrappedValue)
    }

    private var suggestions: [String] {
        BrandSuggestions.matches(query: brand, brands: products.map(\.brand) + buyingItems.map(\.brand))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Marca", text: $brand)
                .focused($isFocused)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
                .onSubmit { commit(); isFocused = false }

            if isFocused, !suggestions.isEmpty {
                Text("Marcas já utilizadas")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ForEach(suggestions, id: \.self) { suggestion in
                    Button {
                        brand = suggestion
                        commit()
                        isFocused = false
                    } label: {
                        HStack {
                            Text(suggestion)
                            Spacer()
                            Image(systemName: "arrow.up.left")
                                .font(.caption)
                        }
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Usar marca \(suggestion)")
                }
            }
        }
        .onChange(of: isFocused) { _, focused in
            if !focused { commit() }
        }
        .onDisappear { commit() }
    }

    private func commit() {
        let value = brand.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value != lastCommittedBrand || value != brand else { return }
        brand = value
        onCommit()
        lastCommittedBrand = brand
    }
}
