import Foundation
import SwiftUI
import Combine
import Security

@MainActor
final class AuraStore: ObservableObject {
    @Published private(set) var events: [CountdownEvent] = []
    @Published private(set) var photos: [SavedPhoto] = []
    @Published private(set) var copies: [String: String] = [:]
    @Published var isGeneratingCopy = false
    @Published var searchText = ""
    @Published var notice: String?
    @Published private(set) var apiConnected = false
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        do {
            events = try EventPersistence.load(defaults.data(forKey: "aura.events.v1"))
            if defaults.data(forKey: "aura.events.v1") == nil { saveEvents() }
        } catch {
            defaults.set(defaults.data(forKey: "aura.events.v1"), forKey: "aura.events.recovery")
            notice = "倒数日数据读取失败。已保留原始数据副本，请勿卸载 App。"
        }
        if let data = defaults.data(forKey: "aura.photos.v2") {
            do { photos = try JSONDecoder().decode([SavedPhoto].self, from: data) }
            catch {
                defaults.set(data, forKey: "aura.photos.recovery")
                notice = "相册索引读取失败，原始照片仍保留在本机。"
            }
        }
        copies = defaults.dictionary(forKey: "aura.copies.v2") as? [String: String] ?? [:]
        refreshAPIStatus()
    }

    var pinned: CountdownEvent? { events.first(where: { $0.isPinned }) ?? events.first }
    func photoCount(for id: UUID) -> Int { photos.filter { $0.eventID == id }.count }
    func copy(for event: CountdownEvent) -> String { copies[event.id.uuidString] ?? SampleData.localCopy(for: event) }
    func refreshAPIStatus() {
        apiConnected = !KeychainStore.shared.read("deepseek_api_key").isEmpty || !KeychainStore.shared.read("openai_api_key").isEmpty
    }

    func saveEvent(_ event: CountdownEvent) {
        var value = event
        let previous = events.first(where: { $0.id == event.id })
        let previousBackground = previous?.backgroundImageName
        if let previous, previous.title != value.title || previous.targetDate != value.targetDate || previous.kind != value.kind {
            copies.removeValue(forKey: value.id.uuidString)
            defaults.set(copies, forKey: "aura.copies.v2")
        }
        if value.isPinned { for i in events.indices { events[i].isPinned = false } }
        value.title = value.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if let index = events.firstIndex(where: { $0.id == value.id }) { events[index] = value }
        else { events.append(value) }
        saveEvents()
        removeImageIfUnused(previousBackground)
        Haptics.success()
    }

    func deleteEvent(_ event: CountdownEvent) async {
        await NotificationService.shared.remove(event.id)
        events.removeAll { $0.id == event.id }
        // Keep photos; remove only their relationship to the deleted event.
        for i in photos.indices where photos[i].eventID == event.id { photos[i].eventID = nil }
        copies.removeValue(forKey: event.id.uuidString)
        defaults.set(copies, forKey: "aura.copies.v2")
        saveEvents(); savePhotos()
        removeImageIfUnused(event.backgroundImageName)
    }

    func removeSamples() async {
        for event in events.filter({ $0.isSample == true }) { await deleteEvent(event) }
    }

    func pin(_ event: CountdownEvent) {
        for i in events.indices { events[i].isPinned = events[i].id == event.id }
        saveEvents(); Haptics.tap()
    }

    func addPhoto(filename: String, eventID: UUID? = nil) {
        photos.insert(SavedPhoto(filename: filename, title: "时光片段 \(photos.count + 1)", eventID: eventID), at: 0)
        savePhotos()
    }
    func updatePhoto(_ photo: SavedPhoto) {
        guard let i = photos.firstIndex(where: { $0.id == photo.id }) else { return }
        photos[i] = photo; savePhotos()
    }
    func deletePhoto(_ photo: SavedPhoto) {
        photos.removeAll { $0.id == photo.id }; savePhotos(); removeImageIfUnused(photo.filename)
    }
    private func removeImageIfUnused(_ name: String?) {
        guard let name, !photos.contains(where: { $0.filename == name }), !events.contains(where: { $0.backgroundImageName == name }) else { return }
        ImageStore.remove(named: name)
    }

    func regenerateCopy(for event: CountdownEvent, mood: String = "") async {
        guard !isGeneratingCopy else { return }
        isGeneratingCopy = true
        defer { isGeneratingCopy = false }
        let text: String
        do {
            var value = event
            value.photoCount = photoCount(for: event.id)
            text = try await AIService.shared.generateSentimentalCopy(for: value, mood: mood)
        } catch {
            text = SampleData.localCopy(for: event, variant: Int.random(in: 1...100))
            if apiConnected { notice = "AI 暂时不可用，已为你切换为本地文案。" }
        }
        guard events.contains(where: { $0.id == event.id }) else { return }
        copies[event.id.uuidString] = text
        defaults.set(copies, forKey: "aura.copies.v2")
    }

    func exportEvents() throws -> URL {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Aura-Days-Backup.json")
        try encoder.encode(EventArchive(events: events)).write(to: url, options: .atomic)
        return url
    }
    func importEvents(from url: URL) throws {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let data = try Data(contentsOf: url)
        guard data.count < 10_000_000 else { throw CocoaError(.fileReadTooLarge) }
        let archive = try JSONDecoder().decode(EventArchive.self, from: data)
        guard archive.version == 2 else { throw CocoaError(.coderReadCorrupt) }
        events = EventPersistence.merge(archive.events, into: events)
        saveEvents()
    }
    func rescheduleReminders() async {
        objectWillChange.send()
        for event in events where event.reminderEnabled == true {
            do { _ = try await NotificationService.shared.schedule(event) }
            catch { notice = "有提醒未能更新，请到事件编辑页重新保存。" }
        }
    }
    private func saveEvents() {
        do { defaults.set(try JSONEncoder().encode(events), forKey: "aura.events.v1") }
        catch { notice = "倒数日保存失败，请重试。" }
    }
    private func savePhotos() {
        do { defaults.set(try JSONEncoder().encode(photos), forKey: "aura.photos.v2") }
        catch { notice = "照片索引保存失败，请重试。" }
    }
}

// MARK: - Keychain：API Key 只进系统钥匙串，不进 UserDefaults / 代码 / 日志

struct KeychainStore {
    static let shared = KeychainStore()
    private init() {}

    @discardableResult
    func save(_ value: String, for key: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecAttrService as String: "com.chuan.auradays"
        ]
        let data = Data(value.utf8)
        let updated = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if updated == errSecSuccess { return true }
        guard updated == errSecItemNotFound else { return false }
        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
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
