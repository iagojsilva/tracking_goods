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

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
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
                    Image(systemName: "camera.viewfinder")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 100)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }
            }.frame(width: 120)

            if viewType == .detailed {
                VStack(alignment: .leading, spacing: 8) {
                    Text(product.name)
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
