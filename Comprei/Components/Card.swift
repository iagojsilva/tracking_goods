//
//  Card.swift
//  comprei
//
//  Created by dembele on 18/10/26.
//

import SwiftUI

enum CardViewType {
    case simple
    case detailed

    mutating func toggle() {
        if self == .detailed {
            self = .simple
        } else {
            self = .detailed
        }
    }
}

struct ProductCard: View {
    var product: Product
    var viewType: CardViewType = .detailed

    init(product: Product, viewType: CardViewType = .detailed) {
        self.product = product
        self.viewType = viewType
    }

    // The default iPhone photo ratio, in portrait orientation.
    private let simpleCardWidth: CGFloat = 110
    private var simpleCardHeight: CGFloat { simpleCardWidth * 4 / 3 }

    private var simpleCard: some View {
        ZStack {
            Color.cardBackground
            if let data = product.uiImage, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: simpleCardWidth, height: simpleCardHeight)
                    .clipped()
                    .saturation(product.finishedDate != nil ? 0 : 1)
            } else {
                Text(product.name)
                    .strikethrough(product.finishedDate != nil)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.primaryText)
                    .multilineTextAlignment(.center)
                    .lineLimit(6)
                    .minimumScaleFactor(0.75)
                    .padding(12)
            }
        }
        .frame(width: simpleCardWidth, height: simpleCardHeight)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color("DividerColor"), lineWidth: 1)
        }
        .accessibilityLabel(product.name)
    }

    private var detailedImage: some View {
        HStack(alignment: .center) {
            if let uiImage = UIImage(
                data: product.uiImage ?? Data.init(capacity: 1)
            ) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 110)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .saturation(product.finishedDate != nil ? 0 : 1)
            } else {
                Text(product.name)
                    .strikethrough(product.finishedDate != nil)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.primaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(12)
                    .frame(width: 110, alignment: .center)
                    .frame(minHeight: 110, alignment: .center)
                    .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 16))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16)
                            .strokeBorder(Color("DividerColor"), lineWidth: 1)
                    }
            }
        }.frame(width: 120)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Group {
                if viewType == .simple {
                    simpleCard
                } else {
                    detailedImage
                }
            }
            .frame(width: viewType == .simple ? 110 : 120)

            if viewType == .detailed {
                VStack(alignment: .leading, spacing: 8) {
                    Text(product.name)
                        .strikethrough(product.finishedDate != nil)
                        .font(.headline)
                        .padding(
                            EdgeInsets(
                                top: 12,
                                leading: 0,
                                bottom: 0,
                                trailing: 0
                            )
                        )
                    Spacer()
                        .frame(width: 0, height: 0)
                    if !product.brand.isEmpty {
                        Text(product.brand)
                            .font(.subheadline)
                            .foregroundStyle(Color.secondaryText)
                    }
                    if let buyDate = product.buyDate {
                        Label(
                            "Comprado em \(formatDate(date: buyDate))",
                            systemImage: "bag"
                        )
                        .foregroundStyle(Color.secondaryText)
                    }
                    if product.isFood {
                        if let expirationDate = product.expirationDate {
                            Label(
                                "Estraga em \(formatDate(date: expirationDate))",
                                systemImage: "calendar"
                            )
                            .foregroundStyle(Color.secondaryText)
                        }
                    }

                    if let date = product.finishedDate {
                        Label(
                            "Finalizado em \(formatDate(date: date))",
                            systemImage: "calendar"
                        )
                        .foregroundStyle(Color.secondaryText)
                    }

                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

        }
    }
}

#Preview {
    ProductCard(product: Product.mockedProducts()[0], viewType: .simple)
        .padding(20)
}

#Preview("No photo · Light") {
    VStack(spacing: 24) {
        ProductCard(product: Product.new(name: "Leite integral"), viewType: .simple)
        ProductCard(product: Product.new(name: "Pasta de amendoim sem açúcar"))
    }
    .padding(20)
    .background(Color.appBackground)
    .preferredColorScheme(.light)
}

#Preview("No photo · Dark") {
    VStack(spacing: 24) {
        ProductCard(product: Product.new(name: "Leite integral"), viewType: .simple)
        ProductCard(product: Product.new(name: "Pasta de amendoim sem açúcar"))
    }
    .padding(20)
    .background(Color.appBackground)
    .preferredColorScheme(.dark)
}
