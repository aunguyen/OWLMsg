import AppKit
import UserNotifications

/// Thin wrapper over `UNUserNotificationCenter` for raising native toasts from
/// the web Notification bridge, and focusing the window when one is clicked.
final class NotificationManager: NSObject, UNUserNotificationCenterDelegate {
    private let center = UNUserNotificationCenter.current()

    /// Called when the user clicks a notification (to bring the window forward).
    var onActivated: (() -> Void)?

    func requestAuthorization() {
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if let error {
                NSLog("OWLMsg notification auth error: \(error.localizedDescription)")
            } else {
                NSLog("OWLMsg notifications granted: \(granted)")
            }
        }
    }

    func post(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title.isEmpty ? AppConfig.displayName : title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil // deliver immediately
        )
        center.add(request) { error in
            if let error {
                NSLog("OWLMsg notification post error: \(error.localizedDescription)")
            }
        }
    }

    // Show banners even while OWLMsg is frontmost.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    // Clicking a notification brings OWLMsg to the front.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        DispatchQueue.main.async { [weak self] in
            self?.onActivated?()
            completionHandler()
        }
    }
}
