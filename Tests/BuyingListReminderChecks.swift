// swiftc -parse-as-library Comprei/Model/BuyingList.swift Comprei/Model/BuyingListReminders.swift Tests/BuyingListReminderChecks.swift -o /tmp/buying-list-reminder-checks
import Foundation
import UserNotifications

@main
struct BuyingListReminderChecks {
    @MainActor
    static func main() {
        let deviceTimeZone = NSTimeZone.default
        NSTimeZone.default = TimeZone(identifier: "Asia/Tokyo")!
        defer { NSTimeZone.default = deviceTimeZone }
        precondition(BuyingListReminders.requests(for: []).isEmpty)
        let completed = BuyingList(name: "Concluída")
        completed.isManuallyCompleted = true
        precondition(BuyingListReminders.requests(for: [completed]).isEmpty)
        let open = BuyingList(name: "Mercado")
        let bought = BuyingItem(name: "Leite", position: 0)
        bought.setBought(true)
        open.items.append(bought)
        // Buying everything does not close the list or stop reminders.
        let requests = BuyingListReminders.requests(for: [open, completed])
        precondition(requests.count == 2)
        precondition(Set(requests.map(\.identifier)).count == 2)
        precondition(requests[0].content.body.contains("Mercado"))
        precondition(!requests[0].content.body.contains("Concluída"))
        for (request, hour) in zip(requests, [6, 18]) {
            let trigger = request.trigger as! UNCalendarNotificationTrigger
            precondition(trigger.repeats)
            precondition(trigger.dateComponents.hour == hour)
            precondition(trigger.dateComponents.minute == 0)
            precondition(trigger.dateComponents.timeZone?.identifier == "America/Sao_Paulo")
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
            let next = trigger.nextTriggerDate()!
            precondition(calendar.component(.hour, from: next) == hour)
            precondition(calendar.component(.minute, from: next) == 0)
        }
        open.name = "Feira"
        let renamed = BuyingListReminders.requests(for: [open])
        precondition(renamed.map(\.identifier) == requests.map(\.identifier))
        precondition(renamed[0].content.body.contains("Feira"))
        open.isManuallyCompleted = true
        precondition(BuyingListReminders.requests(for: [open, completed]).isEmpty)
        open.isManuallyCompleted = false
        precondition(BuyingListReminders.requests(for: [open, completed]).count == 2)
        let many = (1...10).map { BuyingList(name: "Lista \($0)") }
        let grouped = BuyingListReminders.requests(for: many)
        precondition(grouped.count == 2)
        precondition(grouped[0].content.title.contains("10"))
        precondition(grouped[0].content.body.contains("e mais 7"))
        print("PASS: empty/completed lists, manual completion, two daily Brasília triggers, stable identifiers, rename, reopen, grouped lists")
    }
}
