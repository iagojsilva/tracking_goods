import Foundation
import SwiftData

// Independent of lists so deleting an imported item never erases its learned name.
@Model
final class ReceiptProductName {
    @Attribute(.unique) var code: String
    var name: String

    init(code: String, name: String) {
        self.code = code
        self.name = name
    }

    static func remember(code: String, name: String, in context: ModelContext) throws {
        let descriptor = FetchDescriptor<ReceiptProductName>(predicate: #Predicate { $0.code == code })
        if let saved = try context.fetch(descriptor).first {
            saved.name = name
        } else {
            context.insert(ReceiptProductName(code: code, name: name))
        }
    }
}
