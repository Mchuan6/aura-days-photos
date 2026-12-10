import Foundation
import SwiftUI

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

    /// 剩余整天数（已过事件为负数，调用方按 kind 处理）
    var daysRemaining: Int {
        let start = Calendar.current.startOfDay(for: Date())
        let end = Calendar.current.startOfDay(for: targetDate)
        return Calendar.current.dateComponents([.day], from: start, to: end).day ?? 0
    }

    /// 已过天数（用于“在一起 1000 天 · 已过 128 天”这类）
    var daysElapsed: Int {
        let start = Calendar.current.startOfDay(for: startDate)
        let now = Calendar.current.startOfDay(for: Date())
        return max(0, Calendar.current.dateComponents([.day], from: start, to: now).day ?? 0)
    }

    /// 主数字：倒数日显示剩余天，已过类显示已过天
    var headlineDays: Int { kind == .elapsed ? daysElapsed : max(0, daysRemaining) }

    var progress: Double {
        let total = Calendar.current.dateComponents([.day], from: startDate, to: targetDate).day ?? 1
        guard total > 0 else { return 1 }
        return min(1, max(0, Double(daysElapsed) / Double(total)))
    }

    var targetText: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月d日"
        return f.string(from: targetDate)
    }
}

// MARK: - 照片 / 相册

struct MemoryPhoto: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var subtitle: String      // 例：离别车票 · T-45天
    var daysBeforeTarget: Int // T-45 中的 45
    var gradient: [String]    // 占位渐变的 Hex，正式版替换为真实照片
    var systemImage: String
    var tag: String = ""
}

struct PhotoCluster: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var emoji: String
    var count: Int
    var gradient: [String]
    var systemImage: String
    var height: Double
}

struct Milestone: Identifiable, Equatable {
    var id = UUID()
    var label: String   // T-90天
    var title: String   // 告别启程
    var state: MilestoneState
}

enum MilestoneState: Equatable {
    case done
    case current
    case upcoming
}

// MARK: - AI 文案

struct AICopy: Identifiable, Equatable {
    var id = UUID()
    var text: String
    var source: String // DeepSeek-R1 / GPT-4o / 本地示例
}

// MARK: - 示例数据
//
// 注意：示例日期按“今天 + N 天”生成，所以无论哪天打开，
// 首页 Hero 永远是 14 天、毕业 45 天、妈妈生日 8 天、考研 92 天，
// 和需求文档里的数字一致。正式使用时，在“+ 新建”里选真实日期即可，
// 巴黎示例对应的真实目标日是 2027-07-15。

enum SampleData {
    static func daysFromNow(_ n: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: n, to: Date()) ?? Date()
    }
    static func daysAgo(_ n: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: -n, to: Date()) ?? Date()
    }

    static var paris: CountdownEvent {
        CountdownEvent(
            title: "离开巴黎",
            emoji: "✈️",
            targetDate: daysFromNow(14),
            kind: .countdown,
            startDate: daysAgo(76),
            subtitle: "离别倒数",
            photoCount: 128,
            isPinned: true
        )
    }

    static var events: [CountdownEvent] {
        [
            paris,
            CountdownEvent(title: "毕业离别倒数", emoji: "🎓", targetDate: daysFromNow(45),
                           kind: .countdown, startDate: daysAgo(30), subtitle: "毕业季", photoCount: 86),
            CountdownEvent(title: "妈妈生日", emoji: "🎂", targetDate: daysFromNow(8),
                           kind: .countdown, startDate: daysAgo(20), subtitle: "家人", photoCount: 42),
            CountdownEvent(title: "在一起 1000天", emoji: "❤️", targetDate: daysFromNow(872),
                           kind: .elapsed, startDate: daysAgo(128), subtitle: "已过 128天", photoCount: 214),
            CountdownEvent(title: "考研倒计时", emoji: "🎯", targetDate: daysFromNow(92),
                           kind: .countdown, startDate: daysAgo(60), subtitle: "目标上岸", photoCount: 12),
        ]
    }

    /// 扑克牌相册：最上层在数组最后（zIndex 最高）
    static var deck: [MemoryPhoto] {
        [
            MemoryPhoto(title: "整理行囊", subtitle: "整理行囊 · T-10天", daysBeforeTarget: 10,
                        gradient: ["#E8DCC8", "#C9B8A3"], systemImage: "suitcase.fill", tag: "🧳"),
            MemoryPhoto(title: "塞纳河雨夜", subtitle: "塞纳河雨夜 · T-14天", daysBeforeTarget: 14,
                        gradient: ["#7C8DB5", "#3E4E73"], systemImage: "cloud.rain.fill", tag: "🗼"),
            MemoryPhoto(title: "最后的合影", subtitle: "最后的合影 · T-20天", daysBeforeTarget: 20,
                        gradient: ["#F2C9A0", "#D98E6A"], systemImage: "person.2.fill", tag: "👥"),
            MemoryPhoto(title: "离别车票", subtitle: "离别车票 · T-45天", daysBeforeTarget: 45,
                        gradient: ["#B7D3F2", "#7FA8D9"], systemImage: "ticket.fill", tag: "🎫"),
        ]
    }

    static var clusters: [PhotoCluster] {
        [
            PhotoCluster(title: "塞纳河黄昏", emoji: "🌆", count: 68, gradient: ["#F6B26B", "#E07A5F"], systemImage: "sunset.fill", height: 210),
            PhotoCluster(title: "街角咖啡 · T-30天", emoji: "☕", count: 41, gradient: ["#D9B48F", "#A67C52"], systemImage: "cup.and.saucer.fill", height: 160),
            PhotoCluster(title: "雨后巴黎", emoji: "🌧️", count: 57, gradient: ["#8EA6C1", "#5B7A99"], systemImage: "cloud.sun.rain.fill", height: 180),
            PhotoCluster(title: "车站送别", emoji: "🚆", count: 48, gradient: ["#9BB5CE", "#6C8EB0"], systemImage: "tram.fill", height: 200),
        ]
    }

    static func milestones(for event: CountdownEvent) -> [Milestone] {
        let d = event.daysRemaining
        return [
            Milestone(label: "T-90天", title: "告别启程", state: d <= 90 ? .done : .upcoming),
            Milestone(label: "T-30天", title: "整理回忆", state: d <= 30 ? .done : .upcoming),
            Milestone(label: "T-14天", title: "离别倒数", state: d <= 14 && d > 0 ? .current : (d <= 0 ? .done : .upcoming)),
            Milestone(label: "T-0天", title: "离别时刻", state: .upcoming),
        ]
    }

    /// 需求文档里的原版伤感文案：没联网 / 没填 Key 时的兜底，也是首屏默认。
    static let defaultCopy = """
    还有14天，我们就要跟巴黎说再见了。
    塞纳河畔的晚风吹过124个黄昏，最后都会变成相册里不说话的定格。
    时间最残忍的地方，不是让人走散，而是它在倒数着那些以后再也回不去的日子。
    相片记录过大雨和笑脸，却留不住即将列车到站的站台。
    14天后，下一次提起巴黎，就只能说‘那时候’了……
    """

    static let fallbackCopies: [String] = [
        defaultCopy,
        """
        倒数第14天，巴黎开始学着跟我们告别。
        咖啡还是热的，站台还是旧的，只是以后再也没有“明天一起去塞纳河边”这句话了。
        有些城市不是用来告别的，是用来在心里住一辈子的。
        """,
        """
        14天，说长不长，说短也不短。
        长到足够把每一条街再走一遍，短到连一句“舍不得”都来不及说完整。
        我们把黄昏存进相册，把不舍留在倒数里。
        """,
    ]
}
