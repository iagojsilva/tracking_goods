import SwiftData
import SwiftUI
import UIKit
import UserNotifications

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}

@main struct CompreiApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    let dataContainer = DataContainer(includeSample: false)

    var body: some Scene {
        WindowGroup {
            Main()
                .environment(dataContainer)
        }.modelContainer(dataContainer.modelContainer)
    }
}
