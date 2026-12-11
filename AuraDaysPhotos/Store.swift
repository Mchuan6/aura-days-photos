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
    @Published private(set) var play = PlayState()
    @Published private(set) var activeProfile = "guest"
    private var profileAvailable = true
    private let library: LibraryPersistence
    private var dataRevision = UUID()
    private var copyOperation = UUID()

    init(defaults: UserDefaults = .standard) {
        library = LibraryPersistence(defaults: defaults)
        do {
            apply(try library.load(profile: "guest"))
            try library.save(snapshot, profile: "guest")
        } catch { profileAvailable = false; notice = "本机资料读取失败，已保留原始数据，请勿卸载 App。" }
        refreshAPIStatus()
    }
    private var snapshot: LibrarySnapshot { LibrarySnapshot(events: events, photos: photos, copies: copies, play: play) }
    private func apply(_ value: LibrarySnapshot) {
        events = value.events
        photos = value.photos
        copies = value.copies
        play = value.play
        searchText = ""
    }
    func switchProfile(to profile: String) {
        guard profile != activeProfile else { return }
        do {
            try library.claimGuestIfNeeded(for: profile)
            let value = try library.load(profile: profile)
            dataRevision = UUID()
            copyOperation = UUID()
            isGeneratingCopy = false
            activeProfile = profile
            apply(value)
            refreshAPIStatus()
            profileAvailable = true
        } catch {
            activeProfile = profile
            dataRevision = UUID()
            apply(LibrarySnapshot())
            profileAvailable = false
            notice = "无法打开这个账号的本机资料，原始数据已保留。"
        }
    }
    func recordToday(mood: String, note: String) {
        play.record(mood: mood, note: String(note.prefix(500)))
        persist()
        Haptics.success()
    }
    func addCapsule(_ capsule: TimeCapsule) {
        play.capsules.insert(capsule, at: 0)
        persist()
        Haptics.success()
    }
    func deleteCapsule(_ id: UUID) {
        let filename = play.capsules.first(where: { $0.id == id })?.photoFilename
        play.capsules.removeAll { $0.id == id }
        persist()
        removeImageIfUnused(filename)
    }

    var pinned: CountdownEvent? { events.first(where: { $0.isPinned }) ?? events.first }
    func photoCount(for id: UUID) -> Int { photos.filter { $0.eventID == id }.count }
    func copy(for event: CountdownEvent) -> String { copies[event.id.uuidString] ?? SampleData.localCopy(for: event) }
    func refreshAPIStatus() {
        apiConnected = !KeychainStore.shared.readAPI("deepseek_api_key", profile: activeProfile).isEmpty || !KeychainStore.shared.readAPI("openai_api_key", profile: activeProfile).isEmpty
    }

    func saveEvent(_ event: CountdownEvent) {
        var value = event
        let previous = events.first(where: { $0.id == event.id })
        let previousBackground = previous?.backgroundImageName
        if let previous, previous.title != value.title || previous.targetDate != value.targetDate || previous.kind != value.kind {
            copies.removeValue(forKey: value.id.uuidString)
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
        guard let name, !library.referencesImage(name) else { return }
        ImageStore.remove(named: name)
    }

    func regenerateCopy(for event: CountdownEvent, mood: String = "") async {
        guard !isGeneratingCopy else { return }
        let revision = dataRevision
        let operation = UUID()
        copyOperation = operation
        isGeneratingCopy = true
        defer { if copyOperation == operation { isGeneratingCopy = false } }
        let text: String
        do {
            var value = event
            value.photoCount = photoCount(for: event.id)
            text = try await AIService.shared.generateSentimentalCopy(for: value, mood: mood, profile: activeProfile)
        } catch {
            text = SampleData.localCopy(for: event, variant: Int.random(in: 1...100))
            if revision == dataRevision && apiConnected { notice = "AI 暂时不可用，已为你切换为本地文案。" }
        }
        guard revision == dataRevision, events.contains(where: { $0.id == event.id }) else { return }
        copies[event.id.uuidString] = text
        persist()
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
        let revision = dataRevision
        objectWillChange.send()
        await NotificationService.shared.selectProfile(activeProfile)
        guard revision == dataRevision else { return }
        for event in events where event.reminderEnabled == true {
            guard revision == dataRevision else { return }
            do { _ = try await NotificationService.shared.schedule(event) }
            catch { notice = "有提醒未能更新，请到事件编辑页重新保存。" }
        }
    }
    private func saveEvents() { persist() }
    private func savePhotos() { persist() }
    private func persist() {
        guard profileAvailable else { notice = "资料读取失败，暂时无法保存，请重新打开 App 后重试。"; return }
        do { try library.save(snapshot, profile: activeProfile) }
        catch { notice = "保存失败，请检查本机存储空间并重试。" }
    }

}

// MARK: - Keychain：API Key 只进系统钥匙串，不进 UserDefaults / 代码 / 日志

struct KeychainStore {
    static let shared = KeychainStore()
    private init() {}

    func readAPI(_ key: String, profile: String) -> String { read(apiKey(key, profile: profile)) }
    @discardableResult
    func saveAPI(_ value: String, for key: String, profile: String) -> Bool { save(value, for: apiKey(key, profile: profile)) }
    @discardableResult
    func deleteAPI(_ key: String, profile: String) -> Bool { delete(apiKey(key, profile: profile)) }
    private func apiKey(_ key: String, profile: String) -> String { profile == "guest" ? key : "aura.api.\(profile).\(key)" }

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

    @discardableResult
    func delete(_ key: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecAttrService as String: "com.chuan.auradays",
        ]
        let result = SecItemDelete(query as CFDictionary)
        return result == errSecSuccess || result == errSecItemNotFound
    }
}
