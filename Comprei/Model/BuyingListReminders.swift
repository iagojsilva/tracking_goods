import Foundation
import SwiftData
import UserNotifications

@MainActor
final class BuyingListReminders {
    static let shared = BuyingListReminders()
    static let identifiers = ["buying-lists.morning", "buying-lists.evening"]
    private var pendingUpdate: Task<Void, Error>?

    // Serialize updates so an older permission/scheduling response cannot restore stale reminders.
    func refresh(in context: ModelContext, requestPermission: Bool) async throws {
        let previous = pendingUpdate
        let update = Task { @MainActor in
            _ = await previous?.result
            try await self.update(in: context, requestPermission: requestPermission)
        }
        pendingUpdate = update
        try await update.value
    }

    private func update(in context: ModelContext, requestPermission: Bool) async throws {
        let center = UNUserNotificationCenter.current()
        let lists = try context.fetch(FetchDescriptor<BuyingList>())
        guard lists.contains(where: { !$0.isDone }) else {
            center.removePendingNotificationRequests(withIdentifiers: Self.identifiers)
            center.removeDeliveredNotifications(withIdentifiers: Self.identifiers)
            return
        }

        var settings = await center.notificationSettings()
        if settings.authorizationStatus == .notDetermined, requestPermission {
            _ = try await center.requestAuthorization(options: [.alert, .sound])
            settings = await center.notificationSettings()
        }
        guard [.authorized, .provisional].contains(settings.authorizationStatus) else {
            center.removePendingNotificationRequests(withIdentifiers: Self.identifiers)
            return
        }

        // Re-fetch after the permission prompt: lists may have changed while it was open.
        let currentLists = try context.fetch(FetchDescriptor<BuyingList>())
        let requests = Self.requests(for: currentLists)
        if requests.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: Self.identifiers)
            center.removeDeliveredNotifications(withIdentifiers: Self.identifiers)
        } else {
            for request in requests { try await center.add(request) }
        }
    }

    static func requests(for lists: [BuyingList]) -> [UNNotificationRequest] {
        let openLists = lists.filter { !$0.isDone }.sorted {
            if $0.createdAt == $1.createdAt { return $0.id.uuidString < $1.id.uuidString }
            return $0.createdAt < $1.createdAt
        }
        guard !openLists.isEmpty else { return [] }
        let content = UNMutableNotificationContent()
        content.title = openLists.count == 1 ? "Você tem uma lista de compras aberta" : "Você tem \(openLists.count) listas de compras abertas"
        let names = openLists.prefix(3).map(\.name).joined(separator: ", ")
        content.body = openLists.count > 3
            ? "\(names) e mais \(openLists.count - 3). Abra o comprei para conferir suas compras."
            : "\(names). Abra o comprei para conferir suas compras."
        content.sound = .default
        content.threadIdentifier = "buying-lists"

        // Pin the schedule to Brasília time, even when the device is abroad.
        let timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return zip(identifiers, [6, 18]).map { identifier, hour in
            var date = DateComponents()
            date.calendar = calendar
            date.timeZone = timeZone
            date.hour = hour
            date.minute = 0
            date.second = 0
            return UNNotificationRequest(
                identifier: identifier,
                content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: date, repeats: true)
            )
        }
    }
}
