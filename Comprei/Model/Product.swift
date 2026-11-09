//
//  ProductModel.swift
//  comprei
//
//  Created by dembele on 10/10/26.
//

import Foundation
import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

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
    var sourceListID: UUID?
    var sourceItemID: UUID?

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
#if canImport(UIKit)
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
#else
        return []
#endif
    }
}

// Product provenance survives reopening a list and prevents duplicate inventory entries.
@MainActor
enum BuyingListProductSync {
    static func synchronize(in context: ModelContext, backfillCompletedLists: Bool = false) throws {
        let changed = context.changedModelsArray + context.insertedModelsArray + context.deletedModelsArray
        var listIDs = Set(changed.compactMap { ($0 as? BuyingList)?.id })
        for case let item as BuyingItem in changed {
            if let id = item.list?.id { listIDs.insert(id) }
        }
        let deletedItemIDs = Set(context.deletedModelsArray.compactMap { ($0 as? BuyingItem)?.id })
        let products = try context.fetch(FetchDescriptor<Product>())
        for product in products where product.sourceItemID.map({ deletedItemIDs.contains($0) }) == true {
            context.delete(product)
        }
        let lists = try context.fetch(FetchDescriptor<BuyingList>())
        if backfillCompletedLists {
            listIDs.formUnion(lists.filter { $0.isManuallyCompleted && $0.completedAt == nil }.map(\.id))
        }
        for list in lists where listIDs.contains(list.id) && !list.isDeleted {
            guard list.isManuallyCompleted || list.completedAt != nil else { continue }
            if list.completedAt == nil { list.completedAt = Date() }
            for item in list.items where !item.isDeleted {
                let linked = products.first { !$0.isDeleted && $0.sourceItemID == item.id }
                guard item.isBought else {
                    if let linked { context.delete(linked) }
                    continue
                }
                let product: Product
                if let linked { product = linked }
                else {
                    guard list.isManuallyCompleted else { continue }
                    product = Product(name: item.name, buyDate: item.boughtAt ?? list.completedAt, expirationDate: nil)
                    product.sourceListID = list.id
                    product.sourceItemID = item.id
                    context.insert(product)
                }
                product.name = item.name
                // Older items have no purchase timestamp; preserve their existing date.
                product.buyDate = item.boughtAt ?? product.buyDate ?? list.completedAt
                product.brand = item.brand
                product.isFood = item.isFood
                product.expirationDate = item.isFood ? item.expirationDate : nil
                product.uiImage = item.uiImage
            }
        }
        let deletedListIDs = Set(context.deletedModelsArray.compactMap { ($0 as? BuyingList)?.id })
        for product in products where product.sourceListID.map({ deletedListIDs.contains($0) }) == true {
            if !product.isDeleted { context.delete(product) }
        }
    }
}
