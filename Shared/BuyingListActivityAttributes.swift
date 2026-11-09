import ActivityKit
import Foundation

nonisolated struct BuyingListActivityAttributes: ActivityAttributes {
    typealias ContentState = BuyingListActivitySnapshot

    var listID: UUID

    static func url(for listID: UUID, addItem: Bool = false) -> URL {
        var components = URLComponents()
        components.scheme = "comprei"
        components.host = "buying-list"
        components.path = "/\(listID.uuidString)"
        if addItem { components.queryItems = [URLQueryItem(name: "add", value: "true")] }
        return components.url!
    }
}
