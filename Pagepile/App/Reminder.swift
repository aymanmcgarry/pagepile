import Foundation
import UserNotifications

/// One quiet reminder a day, at the time the reader picks. Off until they turn it on.
enum Reminder {
    private static let id = "reading"

    /// True until iPhone has asked the reader about notifications.
    static func notAskedYet() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .notDetermined
    }

    /// False when the reader has since turned notifications off in iPhone Settings.
    static func isAllowed() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .authorized
    }

    /// Asks permission the first time. Returns false when the reader has said no.
    static func turnOn(hour: Int, minute: Int) async -> Bool {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return false }
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Time to read")
        content.body = String(localized: "Even a few pages count.")
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: hour, minute: minute), repeats: true)
        do {
            try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            return true
        } catch {
            return false
        }
    }

    static func turnOff() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }
}
