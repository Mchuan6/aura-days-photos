import XCTest
@testable import AuraCore

final class EventTests: XCTestCase {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return value
    }
    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    func testCalendarDaysAcrossDaylightSaving() {
        // 23 hours apart but one calendar day; 25 hours apart is also one day.
        XCTAssertEqual(EventDates.days(from: date(2026, 3, 8), to: date(2026, 3, 9), calendar: calendar), 1)
        XCTAssertEqual(EventDates.days(from: date(2026, 11, 1), to: date(2026, 11, 2), calendar: calendar), 1)
        XCTAssertEqual(EventDates.days(from: date(2026, 12, 11, 23), to: date(2026, 12, 12, 1), calendar: calendar), 1)
    }

    func testPastDatesKeepTheirSign() {
        XCTAssertEqual(EventDates.days(from: date(2026, 12, 11), to: date(2026, 12, 3), calendar: calendar), -8)
        XCTAssertEqual(EventDates.days(from: date(2026, 12, 11, 9), to: date(2026, 12, 11, 23), calendar: calendar), 0)
    }

    func testAnnualAnniversaryIncludesToday() {
        let value = EventDates.target(date: date(2000, 12, 11), kind: .anniversary, now: date(2026, 12, 11, 23), calendar: calendar)
        XCTAssertEqual(value, date(2026, 12, 11))
    }

    func testAnnualAnniversaryRollsToNextYear() {
        let value = EventDates.target(date: date(2000, 12, 10), kind: .anniversary, now: date(2026, 12, 11), calendar: calendar)
        XCTAssertEqual(value, date(2027, 12, 10))
    }

    func testLeapDayUsesMarchFirstInNonLeapYear() {
        let value = EventDates.target(date: date(2024, 2, 29), kind: .anniversary, now: date(2025, 1, 1), calendar: calendar)
        XCTAssertEqual(value, date(2025, 3, 1))
        let leap = EventDates.target(date: date(2024, 2, 29), kind: .anniversary, now: date(2028, 1, 1), calendar: calendar)
        XCTAssertEqual(leap, date(2028, 2, 29))
    }

    func testOrdinaryTargetIsNeverShifted() {
        for kind in [CountdownKind.countdown, .elapsed] {
            XCTAssertEqual(EventDates.target(date: date(2020, 1, 1), kind: kind, now: date(2026, 12, 11), calendar: calendar), date(2020, 1, 1))
        }
    }

    func testV1EventsDecodeWithoutNewFields() throws {
        let event = CountdownEvent(title: "原有生日", emoji: "🎂", targetDate: date(2027, 1, 1), startDate: date(2026, 1, 1))
        let data = try JSONEncoder().encode(event)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        for key in ["reminderEnabled", "reminderHour", "reminderMinute", "isSample"] { json.removeValue(forKey: key) }
        let decoded = try JSONDecoder().decode(CountdownEvent.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(decoded.id, event.id)
        XCTAssertEqual(decoded.title, event.title)
        XCTAssertNil(decoded.reminderEnabled)
    }

    func testEmptyEventListStaysEmptyAfterSerialization() throws {
        let decoded = try EventPersistence.load(JSONEncoder().encode([CountdownEvent]()))
        XCTAssertTrue(decoded.isEmpty)
    }

    func testSeedsOnlyWhenNoSavedDataExists() throws {
        let events = try EventPersistence.load(nil)
        XCTAssertEqual(events.count, 5)
        XCTAssertTrue(events.allSatisfy { $0.isSample == true })
        XCTAssertThrowsError(try EventPersistence.load(Data("corrupt".utf8)))
    }

    func testImportMergesWithoutOverwritingAndDisablesExternalReferences() {
        var existing = SampleData.events[0]
        existing.isPinned = true
        var duplicate = existing
        duplicate.title = "不应覆盖"
        var incoming = SampleData.events[1]
        incoming.backgroundImageName = "external-file.jpg"
        incoming.isPinned = true
        incoming.reminderEnabled = true
        let merged = EventPersistence.merge([duplicate, incoming, incoming], into: [existing])
        XCTAssertEqual(merged.count, 2)
        XCTAssertEqual(merged[0], existing)
        XCTAssertNil(merged[1].backgroundImageName)
        XCTAssertEqual(merged[1].reminderEnabled, false)
        XCTAssertFalse(merged[1].isPinned)
    }

    func testElapsedAndOverdueHeadlines() {
        let now = Date()
        let past = Calendar.current.date(byAdding: .day, value: -12, to: now)!
        let elapsed = CountdownEvent(title: "相遇", emoji: "❤️", targetDate: past, kind: .elapsed, startDate: past)
        XCTAssertEqual(elapsed.headlineDays, 12)
        XCTAssertEqual(elapsed.statusLabel, "已经走过")
        let overdue = CountdownEvent(title: "旅行", emoji: "✈️", targetDate: past, startDate: past)
        XCTAssertEqual(overdue.headlineDays, 12)
        XCTAssertEqual(overdue.statusLabel, "已经过去")
    }

    func testCopiesFollowEventInsteadOfHardcodedParis() {
        let event = CountdownEvent(title: "小猫生日", emoji: "🐾", targetDate: Date(), startDate: Date())
        let copy = SampleData.localCopy(for: event)
        XCTAssertTrue(copy.contains("小猫生日"))
        XCTAssertTrue(copy.contains("就是今天"))
        XCTAssertFalse(copy.contains("巴黎"))
        XCTAssertNotEqual(copy, SampleData.localCopy(for: event, variant: 1))
    }

    func testBackupAndPhotoMetadataRoundTrip() throws {
        let event = SampleData.events[0]
        let backup = try JSONDecoder().decode(EventArchive.self, from: JSONEncoder().encode(EventArchive(events: [event])))
        XCTAssertEqual(backup.version, 2)
        XCTAssertEqual(backup.events, [event])
        let photo = SavedPhoto(filename: "local.jpg", title: "黄昏", eventID: event.id, isFavorite: true)
        let photoCopy = try JSONDecoder().decode(SavedPhoto.self, from: JSONEncoder().encode(photo))
        XCTAssertEqual(photoCopy, photo)
    }
}
