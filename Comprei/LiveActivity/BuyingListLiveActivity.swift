import ActivityKit
import Foundation
import SwiftData
import UIKit

@MainActor
enum BuyingListLiveActivity {
    static var visibleListID: UUID?
    private static var pendingUpdate: Task<Void, Never>?
    private static var foregroundCandidateID: String?

    static func didEnterBackground() {
        foregroundCandidateID = nil
    }

    static func didBecomeActive(in context: ModelContext) async {
        // Permission prompts and Control Center can briefly make the scene inactive too.
        let candidate = foregroundCandidateID
        foregroundCandidateID = nil
        if let candidate,
           let activity = Activity<BuyingListActivityAttributes>.activities.first(where: { $0.id == candidate }) {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        await refresh(in: context)
    }

    static func state(
        for list: BuyingList, page requestedPage: Int = 0, error: String? = nil,
        previous: BuyingListActivitySnapshot? = nil
    ) -> BuyingListActivityAttributes.ContentState {
        BuyingListActivitySnapshot(
            name: list.name,
            allItems: list.orderedItems.map { .init(id: $0.id, name: $0.name, isBought: $0.isBought) },
            page: requestedPage, error: error, previous: previous
        )
    }

    // Called on the foreground-to-inactive transition; ActivityKit cannot start from background.
    static func startVisibleList(in context: ModelContext) {
        guard UIApplication.shared.applicationState != .background,
              ActivityAuthorizationInfo().areActivitiesEnabled,
              let id = visibleListID else { return }
        do {
            let lists = try context.fetch(FetchDescriptor<BuyingList>())
            guard let list = lists.first(where: { $0.id == id && !$0.isDone && !$0.isDeleted }) else { return }
            let activities = Activity<BuyingListActivityAttributes>.activities
            let existing = activities.first { $0.attributes.listID == id && ($0.activityState == .active || $0.activityState == .stale) }
            if existing == nil {
                let activity = try Activity.request(
                    attributes: BuyingListActivityAttributes(listID: id),
                    content: ActivityContent(state: state(for: list), staleDate: nil), pushType: nil
                )
                foregroundCandidateID = activity.id
            }
            // Keep only the currently viewed list on the Lock Screen.
            Task {
                for activity in activities where activity.id != existing?.id {
                    await activity.end(nil, dismissalPolicy: .immediate)
                }
                await refresh(in: context)
            }
        } catch {
            print("Could not start shopping Live Activity: \(error)")
        }
    }

    static func refresh(in context: ModelContext) async {
        let previous = pendingUpdate
        let update = Task { @MainActor in
            await previous?.value
            await updateActivities(in: context)
        }
        pendingUpdate = update
        await update.value
    }

    private static func updateActivities(in context: ModelContext) async {
        do {
            let lists = try context.fetch(FetchDescriptor<BuyingList>())
            for activity in Activity<BuyingListActivityAttributes>.activities {
                guard let list = lists.first(where: { $0.id == activity.attributes.listID && !$0.isDone && !$0.isDeleted }) else {
                    await activity.end(nil, dismissalPolicy: .immediate)
                    continue
                }
                await activity.update(ActivityContent(
                    state: state(for: list, page: activity.content.state.page, previous: activity.content.state), staleDate: nil
                ))
            }
        } catch {
            print("Could not refresh shopping Live Activity: \(error)")
        }
    }

    static func perform(listID: String, itemID: String, action: BuyingListItemActions.Action) async {
        guard let listID = UUID(uuidString: listID), let itemID = UUID(uuidString: itemID) else { return }
        do {
            let context = try DataContainer.persistentModelContainer().mainContext
            try BuyingListItemActions.apply(action, listID: listID, itemID: itemID, in: context)
            await refresh(in: context)
        } catch {
            if let container = try? DataContainer.persistentModelContainer() {
                await refresh(in: container.mainContext)
            }
            await showError(for: listID, message: "Não foi possível alterar o item. Abra a lista e tente novamente.")
        }
    }

    static func showPage(listID: String, page: Int) async {
        guard let listID = UUID(uuidString: listID) else { return }
        do {
            let context = try DataContainer.persistentModelContainer().mainContext
            let lists = try context.fetch(FetchDescriptor<BuyingList>())
            guard let list = lists.first(where: { $0.id == listID && !$0.isDone }) else {
                await refresh(in: context)
                return
            }
            for activity in Activity<BuyingListActivityAttributes>.activities where activity.attributes.listID == listID {
                await activity.update(ActivityContent(state: state(for: list, page: page), staleDate: nil))
            }
        } catch {
            await showError(for: listID, message: "Não foi possível carregar os itens. Abra a lista e tente novamente.")
        }
    }

    private static func showError(for id: UUID, message: String) async {
        for activity in Activity<BuyingListActivityAttributes>.activities where activity.attributes.listID == id {
            var state = activity.content.state
            state.errorMessage = message
            await activity.update(ActivityContent(state: state, staleDate: nil))
        }
    }
}
