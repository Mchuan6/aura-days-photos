import Foundation
import UserNotifications

actor NotificationService {
    static let shared = NotificationService()
    private let center = UNUserNotificationCenter.current()

    func remove(_ id: UUID) {
        center.removePendingNotificationRequests(withIdentifiers: ["aura.\(id.uuidString)"])
        center.removeDeliveredNotifications(withIdentifiers: ["aura.\(id.uuidString)"])
    }

    func schedule(_ event: CountdownEvent, requestPermission: Bool = false) async throws -> Bool {
        remove(event.id)
        guard event.reminderEnabled == true else { return true }
        var settings = await center.notificationSettings()
        if settings.authorizationStatus == .notDetermined && requestPermission {
            _ = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            settings = await center.notificationSettings()
        }
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return false }
        var parts = Calendar.current.dateComponents([.year, .month, .day], from: event.effectiveTarget)
        parts.hour = event.reminderHour ?? 9
        parts.minute = event.reminderMinute ?? 0
        if event.kind == .anniversary { parts.year = nil }
        let repeating = event.kind == .anniversary
        if !repeating, let date = Calendar.current.date(from: parts), date <= Date() { return true }
        let content = UNMutableNotificationContent()
        content.title = "\(event.emoji) \(event.title)"
        content.body = "你期待的日子到了，留下一份今天的回忆吧。"
        content.sound = .default
        let request = UNNotificationRequest(identifier: "aura.\(event.id.uuidString)", content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: repeating))
        try await center.add(request)
        return true
    }
}
