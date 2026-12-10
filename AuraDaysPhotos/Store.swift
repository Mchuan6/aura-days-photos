import Foundation
import SwiftUI
import Combine
import Security // Keychain（SecItem* / kSecClass 等）必须显式引入，否则编译报找不到符号

/// 全 App 唯一数据源：倒数日 + 文案 + API 状态，全部本地持久化。
/// 照片本身不进 UserDefaults：自定义背景图存 Documents，模型只记文件名。
@MainActor
final class AuraStore: ObservableObject {
    @Published var events: [CountdownEvent] = SampleData.events
    @Published var aiCopy: AICopy = AICopy(text: SampleData.defaultCopy, source: "本地示例")
    @Published var isGeneratingCopy = false
    @Published var searchText = ""

    /// 已填任一 Key 即视为“已连接”（状态点变绿）
    var apiConnected: Bool {
        !KeychainStore.shared.read("deepseek_api_key").isEmpty
            || !KeychainStore.shared.read("openai_api_key").isEmpty
    }

    private let eventsKey = "aura.events.v1"
    private let copyKey = "aura.copy.v1"

    init() {
        load()
    }

    var pinned: CountdownEvent? { events.first(where: { $0.isPinned }) ?? events.first }
    var upcoming: [CountdownEvent] {
        let q = searchText.trimmingCharacters(in: .whitespaces)
        let base = events.filter { $0.id != pinned?.id }
        guard !q.isEmpty else { return base }
        return base.filter { $0.title.localizedCaseInsensitiveContains(q) || $0.subtitle.localizedCaseInsensitiveContains(q) }
    }

    func addEvent(_ event: CountdownEvent) {
        events.append(event)
        save()
    }

    func deleteEvent(_ event: CountdownEvent) {
        events.removeAll { $0.id == event.id }
        save()
    }

    func pin(_ event: CountdownEvent) {
        for i in events.indices { events[i].isPinned = (events[i].id == event.id) }
        save()
    }

    func updateBackground(for eventID: UUID, imageName: String?) {
        guard let i = events.firstIndex(where: { $0.id == eventID }) else { return }
        events[i].backgroundImageName = imageName
        save()
    }

    /// 换一篇文案：优先调 DeepSeek-R1 / GPT-4o，没 Key 或失败时用本地兜底轮换，绝不卡住。
    func regenerateCopy(for event: CountdownEvent, mood: String = "") async {
        isGeneratingCopy = true
        defer { isGeneratingCopy = false }
        if let text = try? await AIService.shared.generateSentimentalCopy(for: event, mood: mood) {
            aiCopy = AICopy(text: text, source: await AIService.shared.modelUsed())
        } else {
            let pool = SampleData.fallbackCopies.filter { $0 != aiCopy.text }
            aiCopy = AICopy(text: pool.randomElement() ?? SampleData.defaultCopy, source: "本地示例")
        }
        save()
    }

    // MARK: - 持久化

    private func save() {
        if let data = try? JSONEncoder().encode(events) {
            UserDefaults.standard.set(data, forKey: eventsKey)
        }
        UserDefaults.standard.set(aiCopy.text, forKey: copyKey)
    }

    private func load() {
        if let data = UserDefaults.standard.data(forKey: eventsKey),
           let decoded = try? JSONDecoder().decode([CountdownEvent].self, from: data),
           !decoded.isEmpty {
            events = decoded
        }
        if let text = UserDefaults.standard.string(forKey: copyKey), !text.isEmpty {
            aiCopy = AICopy(text: text, source: "本地示例")
        }
    }
}

// MARK: - Keychain：API Key 只进系统钥匙串，不进 UserDefaults / 代码 / 日志

struct KeychainStore {
    static let shared = KeychainStore()
    private init() {}

    func save(_ value: String, for key: String) {
        guard let data = value.data(using: .utf8) else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecAttrService as String: "com.chuan.auradays",
        ]
        SecItemDelete(query as CFDictionary)
        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlocked
        SecItemAdd(item as CFDictionary, nil)
    }

    func read(_ key: String) -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecAttrService as String: "com.chuan.auradays",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let value = String(data: data, encoding: .utf8) else { return "" }
        return value
    }

    func delete(_ key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecAttrService as String: "com.chuan.auradays",
        ]
        SecItemDelete(query as CFDictionary)
    }
}
