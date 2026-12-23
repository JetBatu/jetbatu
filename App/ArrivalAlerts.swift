import Foundation

#if canImport(UserNotifications)
    import UserNotifications
#endif

enum ArrivalAlerts {
    static let requestIdentifier = "jetbatu.arrival"

    static var isSupported: Bool {
        #if canImport(UserNotifications)
            true
        #else
            false
        #endif
    }

    static func requestAuthorization() async -> Bool {
        #if canImport(UserNotifications)
            await withCheckedContinuation { continuation in
                UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) {
                    granted, _ in
                    continuation.resume(returning: granted)
                }
            }
        #else
            false
        #endif
    }

    static func scheduleArrival(at date: Date, title: String, body: String) {
        #if canImport(UserNotifications)
            let interval = date.timeIntervalSinceNow
            guard interval > 1 else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
            let request = UNNotificationRequest(
                identifier: requestIdentifier,
                content: content,
                trigger: trigger
            )
            UNUserNotificationCenter.current().add(request) { _ in }
        #endif
    }

    static func cancelArrival() {
        #if canImport(UserNotifications)
            UNUserNotificationCenter.current()
                .removePendingNotificationRequests(withIdentifiers: [requestIdentifier])
        #endif
    }
}
