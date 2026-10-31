//
//  ProductModel.swift
//  MyApp
//
//  Created by dembele on 10/10/26.
//

import Foundation
import SwiftData
import SwiftUI

class BuyingList: Identifiable {
    var name: String
    var products: [Product]

    init(products: [Product] = [], name: String) {
        self.products = products
        self.name = name
    }

    static func mockedBuyingList() -> [BuyingList] {
        return [
            BuyingList(name: "Semana 45"),
            BuyingList(name: "Semana 46"),
            BuyingList(name: "Semana 47"),
            BuyingList(name: "Semana 47.1"),
            BuyingList(name: "Semana 47.2"),
            BuyingList(name: "Semana 47.3"),
            BuyingList(name: "Semana 48"),
            BuyingList(name: "Semana 49"),
            BuyingList(name: "Semana 49.1"),
            BuyingList(name: "Semana 50"),
        ]
    }
}

@Model
class Product: Identifiable {
    var name: String
    var isFood: Bool = false
    var buyDate: Date?
    var expirationDate: Date?
    var finishedDate: Date?
    var uiImage: Data?
    var id = UUID()

    init(
        name: String,
        isFood: Bool = false,
        buyDate: Date?,
        expirationDate: Date?,
        uiImage: Data? = nil,
        id: UUID = UUID()
    ) {
        self.name = name
        self.isFood = isFood
        self.buyDate = buyDate
        self.expirationDate = expirationDate
        self.finishedDate = nil
        self.uiImage = uiImage
        self.id = id
    }

    static func new(name: String) -> Product {
        return Product(
            name: name,
            isFood: false,
            buyDate: nil,
            expirationDate: nil,
            uiImage: nil,
        )
    }

    static func mockedProducts() -> [Product] {
        return [
            Product(
                name: "DR PEANUT - PASTA DE AMENDOIN",
                isFood: true,
                buyDate: Date(),
                expirationDate: Date(),
                uiImage: UIImage(named: "peanut")?.pngData()
            ),
            Product(
                name: "AURORA - Asa de frango temperada",
                isFood: true,
                buyDate: Date(),
                expirationDate: Date(),
                uiImage: UIImage(named: "chicken")?.pngData()
            ),
            Product(
                name: "AURORA - Asa de frango temperada",
                isFood: true,
                buyDate: Date(),
                expirationDate: Date(),
                uiImage: UIImage(named: "chicken")?.pngData()
            ),
            Product(
                name: "AURORA - Asa de frango temperada",
                isFood: true,
                buyDate: Date(),
                expirationDate: Date(),
                uiImage: UIImage(named: "chicken")?.pngData()
            ),
            Product(
                name: "AURORA - Asa de frango temperada",
                isFood: true,
                buyDate: Date(),
                expirationDate: Date(),
                uiImage: UIImage(named: "chicken")?.pngData()
            ),
            Product(
                name: "AURORA - Asa de frango temperada",
                isFood: true,
                buyDate: Date(),
                expirationDate: Date(),
                uiImage: UIImage(named: "chicken")?.pngData()
            ),
        ]
    }
}
