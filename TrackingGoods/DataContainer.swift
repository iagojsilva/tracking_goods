//
//  DataContainer.swift
//  TrackingGoods
//
//  Created by dembele on 12/10/26.
//

import Foundation
import SwiftData
import SwiftUI

@Observable
@MainActor
class DataContainer {
    var modelContainer: ModelContainer
    
    var context: ModelContext {
        modelContainer.mainContext
    }
    
    init(includeSample: Bool) {
        let schema = Schema([
            Product.self,
            BuyingList.self,
            BuyingItem.self
        ])
        
        let modelConfiguration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: includeSample,
        )
        
        do {
            modelContainer = try ModelContainer(for: schema, configurations: [modelConfiguration])
            
            if includeSample {
                loadSampleProducts()
            }
            
            try context.save()
        } catch {
            print("fatalError")
            fatalError("Could not create ModelContainer: \(error)")
        }
    }
    
    private func loadSampleProducts() {
        for product in Product.mockedProducts() {
            context.insert(product)
        }
    }
}

let sampleContainer = DataContainer(includeSample: true)

extension View {
    func sampleDataContainer() -> some View {
        self
            .environment(sampleContainer)
            .modelContainer(sampleContainer.modelContainer)
    }
}
