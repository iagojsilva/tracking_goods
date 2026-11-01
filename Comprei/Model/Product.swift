//
//  ProductModel.swift
//  comprei
//
//  Created by dembele on 10/10/26.
//

import Foundation
import SwiftData
import SwiftUI

@Model
class Product: Identifiable {
    var name: String
    var brand = ""
    var isFood: Bool = false
    var buyDate: Date?
    var expirationDate: Date?
    var finishedDate: Date?
    var uiImage: Data?
    var id = UUID()

    init(
        name: String,
        brand: String = "",
        isFood: Bool = false,
        buyDate: Date?,
        expirationDate: Date?,
        uiImage: Data? = nil,
        id: UUID = UUID()
    ) {
        self.name = name
        self.brand = brand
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
