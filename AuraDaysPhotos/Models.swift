import Foundation

// MARK: - 倒数日

enum CountdownKind: String, Codable, CaseIterable {
    case countdown   // 倒数：还没到
    case elapsed     // 已过：纪念日进行中
    case anniversary // 纪念日

    var label: String {
        switch self {
        case .countdown: return "倒数"
        case .elapsed: return "已过"
        case .anniversary: return "纪念"
        }
    }
}

struct CountdownEvent: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var emoji: String
    var targetDate: Date
    var kind: CountdownKind = .countdown
    /// 0…1：用于 Hero 进度条。开始日到目标日的进度。
    var startDate: Date
    var subtitle: String = ""
    var photoCount: Int = 0
    /// 自定义背景图（本地文件名，存在 Documents；为空时用渐变占位）
    var backgroundImageName: String? = nil
    var isPinned: Bool = false

    // Optional additions preserve decoding of v1 events.
    var reminderEnabled: Bool? = nil
    var reminderHour: Int? = nil
    var reminderMinute: Int? = nil
    var isSample: Bool? = nil

    var effectiveTarget: Date { EventDates.target(date: targetDate, kind: kind, now: Date()) }
    var daysRemaining: Int { EventDates.days(from: Date(), to: effectiveTarget) }
    var daysElapsed: Int { max(0, EventDates.days(from: startDate, to: Date())) }
    var headlineDays: Int { kind == .elapsed ? daysElapsed : abs(daysRemaining) }
    var statusLabel: String {
        if kind == .elapsed { return "已经走过" }
        if daysRemaining == 0 { return "就是今天" }
        return daysRemaining < 0 ? "已经过去" : "距离那一天"
    }
    var progress: Double {
        let total = EventDates.days(from: startDate, to: effectiveTarget)
        guard total > 0 else { return 1 }
        return min(1, max(0, Double(daysElapsed) / Double(total)))
    }
    var targetText: String { (kind == .elapsed ? startDate : effectiveTarget).formatted(.dateTime.year().month().day().locale(Locale(identifier: "zh_CN"))) }
}

enum EventDates {
    static func days(from start: Date, to end: Date, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: end)).day ?? 0
    }
    static func target(date: Date, kind: CountdownKind, now: Date, calendar: Calendar = .current) -> Date {
        guard kind == .anniversary else { return date }
        let parts = calendar.dateComponents([.month, .day], from: date)
        let today = calendar.startOfDay(for: now)
        // .nextTime maps a leap-day anniversary to the next valid day in a non-leap year.
        let beforeToday = calendar.date(byAdding: .second, value: -1, to: today) ?? today
        return calendar.nextDate(after: beforeToday, matching: parts, matchingPolicy: .nextTime) ?? date
    }

}

// Seeded only on first launch and persisted immediately. Never reset on subsequent launches.
enum SampleData {
    static func daysFromNow(_ n: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: n, to: Date()) ?? Date()
    }
    static func daysAgo(_ n: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: -n, to: Date()) ?? Date()
    }

    static var coastalTrip: CountdownEvent {
        CountdownEvent(
            title: "海边旅行",
            emoji: "✈️",
            targetDate: daysFromNow(14),
            kind: .countdown,
            startDate: daysAgo(76),
            subtitle: "等海风吹过站台，我们就出发。",
            photoCount: 0,
            isPinned: true, isSample: true
        )
    }

    static var events: [CountdownEvent] {
        [
            coastalTrip,
            CountdownEvent(title: "毕业典礼", emoji: "🎓", targetDate: daysFromNow(45),
                           kind: .countdown, startDate: daysAgo(30), subtitle: "毕业季", photoCount: 0, isSample: true),
            CountdownEvent(title: "妈妈生日", emoji: "🎂", targetDate: daysFromNow(8),
                           kind: .countdown, startDate: daysAgo(20), subtitle: "家人", photoCount: 0, isSample: true),
            CountdownEvent(title: "在一起的日子", emoji: "❤️", targetDate: daysAgo(128),
                           kind: .elapsed, startDate: daysAgo(128), subtitle: "每一天，都值得珍惜", photoCount: 0, isSample: true),
            CountdownEvent(title: "考研倒计时", emoji: "🎯", targetDate: daysFromNow(92),
                           kind: .countdown, startDate: daysAgo(60), subtitle: "目标上岸", photoCount: 0, isSample: true),
        ]
    }

    static func localCopy(for event: CountdownEvent, variant: Int = 0) -> String {
        let opening = event.daysRemaining == 0 && event.kind != .elapsed
            ? "「\(event.title)」，就是今天。"
            : "「\(event.title)」，\(event.statusLabel) \(event.headlineDays) 天。"
        let endings = [
            "把平凡日子里的小小心动，一张一张收好。未来回看时，你会记得此刻认真生活的自己。",
            "时间往前走，回忆慢慢长。留一张照片，写下一句话，让今天成为值得收藏的一页。",
            "不急着抵达，也别忘了沿途的风景。每一个被你珍惜的日子，都有自己的光。"
        ]
        return opening + "\n" + endings[abs(variant % endings.count)]
    }
}

struct SavedPhoto: Identifiable, Codable, Equatable {
    var id = UUID()
    var filename: String
    var title: String
    var createdAt = Date()
    var eventID: UUID?
    var isFavorite = false
}

struct EventArchive: Codable {
    var version = 2
    var events: [CountdownEvent]
}

/// Keeps first-launch seeding separate from an intentionally empty saved list.
enum EventPersistence {
    static func load(_ data: Data?) throws -> [CountdownEvent] {
        guard let data else { return SampleData.events }
        return try JSONDecoder().decode([CountdownEvent].self, from: data)
    }
    static func merge(_ incoming: [CountdownEvent], into existing: [CountdownEvent]) -> [CountdownEvent] {
        var result = existing
        var ids = Set(existing.map(\.id))
        for var event in incoming where ids.insert(event.id).inserted {
            event.backgroundImageName = nil
            event.reminderEnabled = false
            event.isPinned = false
            result.append(event)
        }
        return result
    }
}
