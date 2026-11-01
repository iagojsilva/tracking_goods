// swiftc -parse-as-library Comprei/Model/BuyingList.swift Comprei/Model/ReceiptParser.swift Comprei/Model/ReceiptProductName.swift Tests/ReceiptImportChecks.swift -o /tmp/receipt-checks && /tmp/receipt-checks
import Foundation
import SwiftData

@main
struct ReceiptImportChecks {
    @MainActor static func main() throws {
        let parsed = ReceiptParser.parse(lines: [
            "ITEM COD. DESC. QTD. UN. VL.UNIT ST VL.ITEM",
            "001 0000000138215 MELANCIA S/ET VERM.KG",
            "2,636KG X 5,99 I1", "15,79",
            "002 07899985000333 CREPE PADERRI RECH.CHOC.SUN 150G",
            "1UN X 13,19 F1", "QTD. TOTAL DE ITENS 18", "VALOR TOTAL R$ 221,97"
        ])
        precondition(parsed.count == 2)
        precondition(parsed[0].code == "0000000138215")
        precondition(parsed[1].name == "CREPE PADERRI RECH.CHOC.SUN 150G")
        let inline = ReceiptParser.parse(lines: ["001 0000000138215 MELANCIA KG 2,636KG X 5,99 I1 15,79"])
        precondition(inline.first?.name == "MELANCIA KG")
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let schema = Schema([BuyingList.self, BuyingItem.self, ReceiptProductName.self])
        let config = ModelConfiguration(schema: schema, url: directory.appendingPathComponent("test.store"))
        do {
            let store = try ModelContainer(for: schema, configurations: [config])
            let context = ModelContext(store)
            let list = BuyingList(name: "Teste")
            context.insert(list)
            let item = BuyingItem(name: parsed[0].name, position: 0)
            item.receiptProductCode = parsed[0].code
            context.insert(item)
            list.items.append(item)
            try ReceiptProductName.remember(code: parsed[0].code, name: item.name, in: context)
            try context.save()
            item.name = "Melancia"
            try ReceiptProductName.remember(code: parsed[0].code, name: item.name, in: context)
            try context.save()
            context.delete(list)
            try context.save()
        }
        do {
            let store = try ModelContainer(for: schema, configurations: [config])
            let context = ModelContext(store)
            let names = try context.fetch(FetchDescriptor<ReceiptProductName>())
            precondition(names.count == 1 && names[0].name == "Melancia")
            precondition(names[0].code == parsed[0].code)
            let count = try context.fetchCount(FetchDescriptor<BuyingItem>())
            precondition(count == 0)
        }
        print("PASS: receipt parsing, leading-zero codes, edited name persistence after list deletion")
    }
}
