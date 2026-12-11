import XCTest
@testable import AuraCore

final class LibraryTests: XCTestCase {
    private func withLibrary(_ body: (UserDefaults, LibraryPersistence) throws -> Void) rethrows {
        let suite = "aura.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        try body(defaults, LibraryPersistence(defaults: defaults))
    }
    func testUpgradeMigratesExistingEventsPhotosAndCopy() throws {
        try withLibrary { defaults, library in
            let event = SampleData.coastalTrip
            let photo = SavedPhoto(filename: "old.jpg", title: "旧照片", eventID: event.id)
            defaults.set(try JSONEncoder().encode([event]), forKey: "aura.events.v1")
            defaults.set(try JSONEncoder().encode([photo]), forKey: "aura.photos.v2")
            defaults.set([event.id.uuidString: "旧文案"], forKey: "aura.copies.v2")
            let migrated = try library.load(profile: "guest")
            XCTAssertEqual(migrated.events, [event])
            XCTAssertEqual(migrated.photos, [photo])
            XCTAssertEqual(migrated.copies[event.id.uuidString], "旧文案")
            try library.save(migrated, profile: "guest")
            XCTAssertEqual(try library.load(profile: "guest"), migrated)
        }
    }
    func testFirstAccountClaimsGuestExactlyOnce() throws {
        try withLibrary { _, library in
            let event = SampleData.coastalTrip
            let guest = LibrarySnapshot(events: [event])
            try library.save(guest, profile: "guest")
            try library.claimGuestIfNeeded(for: "account-a")
            XCTAssertEqual(try library.load(profile: "account-a"), guest)
            XCTAssertTrue(try library.load(profile: "guest").events.isEmpty)
            try library.claimGuestIfNeeded(for: "account-b")
            XCTAssertTrue(try library.load(profile: "account-b").events.isEmpty)
            XCTAssertEqual(try library.load(profile: "account-a"), guest)
        }
    }
    func testNewGuestContentIsNotErasedAfterLaterLogin() throws {
        try withLibrary { _, library in
            try library.save(LibrarySnapshot(), profile: "guest")
            try library.claimGuestIfNeeded(for: "account-a")
            let guest = LibrarySnapshot(events: [SampleData.coastalTrip])
            try library.save(guest, profile: "guest")
            try library.claimGuestIfNeeded(for: "account-b")
            XCTAssertEqual(try library.load(profile: "guest"), guest)
            XCTAssertTrue(try library.load(profile: "account-b").events.isEmpty)
        }
    }
    func testInterruptedGuestTransferRecoversBeforeGuestCanRead() throws {
        try withLibrary { defaults, library in
            let guest = LibrarySnapshot(events: [SampleData.coastalTrip])
            try library.save(guest, profile: "guest")
            defaults.set(Data(#"{"owner":"account-a","finished":false}"#.utf8), forKey: "aura.guest.transfer.v5")
            XCTAssertTrue(try library.load(profile: "guest").events.isEmpty)
            XCTAssertEqual(try library.load(profile: "account-a"), guest)
            try library.claimGuestIfNeeded(for: "account-b")
            XCTAssertTrue(try library.load(profile: "account-b").events.isEmpty)
        }
    }
    func testImageInAnotherProfileCannotBeCollectedAsUnused() throws {
        try withLibrary { _, library in
            let photo = SavedPhoto(filename: "keep.jpg", title: "保留")
            try library.save(LibrarySnapshot(photos: [photo]), profile: "account-a")
            try library.save(LibrarySnapshot(), profile: "account-b")
            XCTAssertTrue(library.referencesImage("keep.jpg"))
            XCTAssertFalse(library.referencesImage("unused.jpg"))
        }
    }
    func testCapsuleAttachmentSurvivesRemovalFromGallery() throws {
        try withLibrary { _, library in
            let capsule = TimeCapsule(title: "照片信", letter: "给未来", unlockDate: Date().addingTimeInterval(600), photoFilename: "attached.jpg")
            let snapshot = LibrarySnapshot(play: PlayState(capsules: [capsule]))
            try library.save(snapshot, profile: "account-a")
            XCTAssertTrue(library.referencesImage("attached.jpg"))
            try library.save(LibrarySnapshot(), profile: "account-a")
            XCTAssertFalse(library.referencesImage("attached.jpg"))
        }
    }
    func testCorruptedProfileFailsWithoutReseedingAndKeepsRecoveryCopy() throws {
        try withLibrary { defaults, library in
            let corrupted = Data("broken-library".utf8)
            defaults.set(corrupted, forKey: "aura.library.v5.account-a")
            XCTAssertThrowsError(try library.load(profile: "account-a"))
            XCTAssertTrue(library.referencesImage("any.jpg"))
            try library.save(LibrarySnapshot(), profile: "account-a")
            XCTAssertEqual(defaults.data(forKey: "aura.library.v5.account-a.recovery"), corrupted)
        }
    }
    func testCapsulesAndDailyEntriesPersistWithProfile() throws {
        try withLibrary { _, library in
            var play = PlayState()
            play.record(mood: "🌷", note: "今天很开心")
            play.capsules = [TimeCapsule(title: "下周", letter: "给未来的信", unlockDate: Date().addingTimeInterval(600))]
            let snapshot = LibrarySnapshot(play: play)
            try library.save(snapshot, profile: "account-a")
            XCTAssertEqual(try library.load(profile: "account-a"), snapshot)
            XCTAssertTrue(try library.load(profile: "account-b").play.capsules.isEmpty)
        }
    }
}

final class PlayTests: XCTestCase {
    func testOneEntryPerDayUpdatesWithoutDuplicating() {
        var play = PlayState()
        let today = Date()
        play.record(mood: "🌤️", note: "早上", at: today)
        let id = play.entries[0].id
        play.record(mood: "🌷", note: "晚上", at: today)
        XCTAssertEqual(play.entries.count, 1)
        XCTAssertEqual(play.entries[0].id, id)
        XCTAssertEqual(play.entries[0].note, "晚上")
    }
    func testStreakUsesCalendarDaysAcrossDaylightSavingAndAllowsYesterday() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        func date(_ day: Int) -> Date { calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: 12))! }
        var play = PlayState()
        for day in 6...8 { play.record(mood: "🌿", note: "", at: date(day), calendar: calendar) }
        XCTAssertEqual(play.streak(at: date(8), calendar: calendar), 3)
        XCTAssertEqual(play.streak(at: date(9), calendar: calendar), 3)
        XCTAssertEqual(play.streak(at: date(10), calendar: calendar), 0)
    }
    func testCapsuleOnlyOpensAtOrAfterDeadline() throws {
        let deadline = Date().addingTimeInterval(600)
        let capsule = TimeCapsule(title: "未来", letter: "还没到时间", unlockDate: deadline)
        XCTAssertFalse(capsule.isUnlocked(at: deadline.addingTimeInterval(-1)))
        XCTAssertTrue(capsule.isUnlocked(at: deadline))
        XCTAssertEqual(try JSONDecoder().decode(TimeCapsule.self, from: JSONEncoder().encode(capsule)), capsule)
    }
}
