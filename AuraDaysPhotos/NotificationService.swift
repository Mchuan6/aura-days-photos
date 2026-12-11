import Foundation
import UserNotifications

actor NotificationService {
    static let shared = NotificationService()
    private let center = UNUserNotificationCenter.current()

    private var generation = UUID()
    private var activeProfile = ""
    private var prefix: String { "aura.\(activeProfile)." }
    func selectProfile(_ profile: String) async {
        guard profile != activeProfile else { return }
        activeProfile = profile
        generation = UUID()
        let revision = generation
        let currentPrefix = prefix
        let pending = await center.pendingNotificationRequests()
        guard revision == generation else { return }
        center.removePendingNotificationRequests(withIdentifiers: pending.filter {
            $0.identifier.hasPrefix("aura.") && !$0.identifier.hasPrefix(currentPrefix)
        }.map(\.identifier))
        let delivered = await center.deliveredNotifications()
        guard revision == generation else { return }
        center.removeDeliveredNotifications(withIdentifiers: delivered.filter {
            $0.request.identifier.hasPrefix("aura.") && !$0.request.identifier.hasPrefix(currentPrefix)
        }.map { $0.request.identifier })
    }
    func remove(_ id: UUID) {
        let identifier = prefix + id.uuidString
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
    }

    func schedule(_ event: CountdownEvent, requestPermission: Bool = false) async throws -> Bool {
        let revision = generation
        let identifier = prefix + event.id.uuidString
        remove(event.id)
        guard event.reminderEnabled == true else { return true }
        var settings = await center.notificationSettings()
        if settings.authorizationStatus == .notDetermined && requestPermission {
            _ = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            settings = await center.notificationSettings()
        }
        guard revision == generation else { return false }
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
        let request = UNNotificationRequest(identifier: identifier, content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: repeating))
        try await center.add(request)
        guard revision == generation else {
            center.removePendingNotificationRequests(withIdentifiers: [identifier])
            return false
        }
        return true
    }
}
