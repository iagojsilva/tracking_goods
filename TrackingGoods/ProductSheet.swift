//
//  ProductSheet.swift
//  TrackingGoods
//
//  Created by dembele on 12/10/26.
//

import Foundation

enum ProductSheet: Identifiable {
    case add
    case edit(Product)

    var id: String {
        switch self {
        case .add:
            return "add"
        case .edit(let product):
            return "edit-\(product.id)"
        }
    }

    var product: Product? {
        switch self {
        case .add:
            return nil
        case .edit(let product):
            return product
        }
    }
}
