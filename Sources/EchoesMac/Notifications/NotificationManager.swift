import Foundation
import UserNotifications

public final class NotificationManager: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    public static let categoryIdentifier = "ECHOES_MIRRORED_NOTIFICATION"
    public static let dismissActionIdentifier = "ECHOES_DISMISS_ACTION"

    public var isAvailable: Bool {
        Bundle.main.bundleIdentifier != nil
    }

    private var onDismiss: (@Sendable (String) -> Void)?

    public func configure(onDismiss: @escaping @Sendable (String) -> Void) {
        self.onDismiss = onDismiss
        guard isAvailable else { return }

        let center = UNUserNotificationCenter.current()
        center.delegate = self

        let dismissAction = UNNotificationAction(
            identifier: Self.dismissActionIdentifier,
            title: "Dismiss",
            options: []
        )
        let category = UNNotificationCategory(
            identifier: Self.categoryIdentifier,
            actions: [dismissAction],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )
        center.setNotificationCategories([category])
    }

    public func requestAuthorization() {
        guard isAvailable else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    public func post(_ notification: MirroredNotification) {
        guard isAvailable else { return }

        let content = UNMutableNotificationContent()
        content.title = notification.title
        content.subtitle = notification.appName
        content.body = notification.body
        content.sound = .default
        content.categoryIdentifier = Self.categoryIdentifier
        content.userInfo = ["notification_key": notification.notificationKey]

        let request = UNNotificationRequest(
            identifier: notification.notificationKey,
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request) { _ in }
    }

    public func remove(notificationKey: String) {
        guard isAvailable else { return }
        let center = UNUserNotificationCenter.current()
        center.removeDeliveredNotifications(withIdentifiers: [notificationKey])
        center.removePendingNotificationRequests(withIdentifiers: [notificationKey])
    }

    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }

    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        if let key = userInfo["notification_key"] as? String {
            if response.actionIdentifier == Self.dismissActionIdentifier
                || response.actionIdentifier == UNNotificationDismissActionIdentifier
                || response.actionIdentifier == UNNotificationDefaultActionIdentifier
            {
                onDismiss?(key)
            }
        }
        completionHandler()
    }
}
