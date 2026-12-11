import Foundation

struct DailyEntry: Identifiable, Codable, Equatable {
    var id = UUID()
    var date: Date
    var mood: String
    var note: String
}

struct TimeCapsule: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var letter: String
    var unlockDate: Date
    var createdAt = Date()
    var photoID: UUID?
    var photoFilename: String? = nil
    func isUnlocked(at date: Date = Date()) -> Bool { date >= unlockDate }
}

struct PlayState: Codable, Equatable {
    var entries: [DailyEntry] = []
    var capsules: [TimeCapsule] = []
    func streak(at date: Date = Date(), calendar: Calendar = .current) -> Int {
        let days = Set(entries.map { calendar.startOfDay(for: $0.date) })
        var day = calendar.startOfDay(for: date)
        if !days.contains(day) { day = calendar.date(byAdding: .day, value: -1, to: day) ?? day }
        var count = 0
        while days.contains(day) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }
    mutating func record(mood: String, note: String, at date: Date = Date(), calendar: Calendar = .current) {
        if let index = entries.firstIndex(where: { calendar.isDate($0.date, inSameDayAs: date) }) {
            entries[index].mood = mood
            entries[index].note = note
        } else { entries.insert(DailyEntry(date: date, mood: mood, note: note), at: 0) }
    }
}

struct LibrarySnapshot: Codable, Equatable {
    var events: [CountdownEvent] = []
    var photos: [SavedPhoto] = []
    var copies: [String: String] = [:]
    var play = PlayState()
}

/// Each device profile is one encoded record. Existing v1/v2 data migrates into the guest profile.
final class LibraryPersistence {
    private let defaults: UserDefaults
    private let prefix = "aura.library.v5."
    init(defaults: UserDefaults = .standard) { self.defaults = defaults }
    private struct GuestTransfer: Codable { var owner: String; var finished: Bool }
    private let transferKey = "aura.guest.transfer.v5"
    func load(profile: String) throws -> LibrarySnapshot {
        try recoverTransfer()
        return try read(profile: profile)
    }
    private func read(profile: String) throws -> LibrarySnapshot {
        if let data = defaults.data(forKey: prefix + profile) {
            return try JSONDecoder().decode(LibrarySnapshot.self, from: data)
        }
        guard profile == "guest" else { return LibrarySnapshot() }
        let events = try EventPersistence.load(defaults.data(forKey: "aura.events.v1"))
        let photos: [SavedPhoto]
        if let data = defaults.data(forKey: "aura.photos.v2") { photos = try JSONDecoder().decode([SavedPhoto].self, from: data) }
        else { photos = [] }
        let copies = defaults.dictionary(forKey: "aura.copies.v2") as? [String: String] ?? [:]
        return LibrarySnapshot(events: events, photos: photos, copies: copies)
    }
    func save(_ library: LibrarySnapshot, profile: String) throws {
        let key = prefix + profile
        let data = try JSONEncoder().encode(library)
        if let existing = defaults.data(forKey: key), (try? JSONDecoder().decode(LibrarySnapshot.self, from: existing)) == nil {
            defaults.set(existing, forKey: key + ".recovery")
        }
        defaults.set(data, forKey: key)
    }
    func claimGuestIfNeeded(for profile: String) throws {
        try recoverTransfer()
        guard profile != "guest", defaults.data(forKey: prefix + profile) == nil,
              defaults.data(forKey: transferKey) == nil else { return }
        defaults.set(try JSONEncoder().encode(GuestTransfer(owner: profile, finished: false)), forKey: transferKey)
        try recoverTransfer()
    }
    private func recoverTransfer() throws {
        guard let data = defaults.data(forKey: transferKey) else { return }
        var transfer = try JSONDecoder().decode(GuestTransfer.self, from: data)
        guard !transfer.finished else { return }
        if defaults.data(forKey: prefix + transfer.owner) == nil {
            try save(read(profile: "guest"), profile: transfer.owner)
        }
        try save(LibrarySnapshot(), profile: "guest")
        transfer.finished = true
        defaults.set(try JSONEncoder().encode(transfer), forKey: transferKey)
    }
    func referencesImage(_ name: String) -> Bool {
        for (key, object) in defaults.dictionaryRepresentation() where key.hasPrefix(prefix) {
            guard let data = object as? Data else { continue }
            guard let library = try? JSONDecoder().decode(LibrarySnapshot.self, from: data) else { return true }
            if library.photos.contains(where: { $0.filename == name }) || library.events.contains(where: { $0.backgroundImageName == name }) || library.play.capsules.contains(where: { $0.photoFilename == name }) { return true }
        }
        return false
    }
}
