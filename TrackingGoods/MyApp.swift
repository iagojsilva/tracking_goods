import SwiftData
import SwiftUI

@main struct MyApp: App {
    let dataContainer = DataContainer(includeSample: false)

    var body: some Scene {
        WindowGroup {
            Main()
                .environment(dataContainer)
        }.modelContainer(dataContainer.modelContainer)
    }
}
