//
//  DataContainer.swift
//  comprei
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

    // Siri and the UI share one container and main context in this process.
    // Using the same schema/configuration also opens the same store on a cold launch.
    private static let persistentStore: Result<ModelContainer, Error> = Result {
        try makeModelContainer(inMemory: false)
    }

    static func persistentModelContainer() throws -> ModelContainer {
        try persistentStore.get()
    }
    
    var context: ModelContext {
        modelContainer.mainContext
    }
    
    private static func makeModelContainer(inMemory: Bool) throws -> ModelContainer {
        let schema = Schema([
            Product.self,
            BuyingList.self,
            BuyingItem.self,
            ReceiptProductName.self
        ])
        
        let modelConfiguration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: inMemory,
        )

        return try ModelContainer(for: schema, configurations: [modelConfiguration])
    }

    init(includeSample: Bool) {
        
        do {
            modelContainer = try includeSample
                ? Self.makeModelContainer(inMemory: true)
                : Self.persistentModelContainer()
            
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
