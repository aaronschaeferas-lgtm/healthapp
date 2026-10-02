import XCTest
@testable import HealthMetricsApp

/// Planer-Phasen (Teil 13): Morgen · Tag · Abend · Nacht aus Weck- und Bettzeit, logischer Tag.
final class PlannerPhaseTests: XCTestCase {
    private let calendar = Calendar.current

    /// Tag im September 2026; 31 = 1. Oktober.
    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        let base = calendar.date(from: DateComponents(year: 2026, month: 9, day: 1, hour: hour, minute: minute))!
        return calendar.date(byAdding: .day, value: day - 1, to: base)!
    }

    private func phase(_ day: Int, _ hour: Int, _ minute: Int, wake: Int = 7 * 60, bed: Int = 22 * 60 + 50) -> PlannerPhaseInfo {
        PlannerPhaseCalculator.compute(now: date(day, hour, minute), wakeMinutes: wake, bedMinutes: bed, calendar: calendar)
    }

    func testPhasesWithStandardTimes() {
        XCTAssertEqual(phase(30, 7, 25).phase, .morning)
        XCTAssertEqual(phase(30, 14, 10).phase, .day)
        XCTAssertEqual(phase(30, 22, 5).phase, .evening)
        XCTAssertEqual(phase(30, 23, 20).phase, .night)
        XCTAssertEqual(phase(30, 5, 30).phase, .morning)
    }

    func testEarlyMorningBelongsToPreviousDay() {
        let info = phase(30, 3, 0)
        XCTAssertEqual(info.phase, .night)
        XCTAssertEqual(info.logicalDay, calendar.startOfDay(for: date(29, 12)))
        XCTAssertEqual(info.until, date(30, 5, 30))
    }

    func testBoundaries() {
        let info = phase(30, 14, 10)
        XCTAssertEqual(info.until, date(30, 19, 50))
        XCTAssertEqual(info.morningEnd, date(30, 12))
        XCTAssertEqual(info.bedtime, date(30, 22, 50))
    }

    func testBedtimeAfterMidnight() {
        let bed = 30
        XCTAssertEqual(phase(30, 23, 0, bed: bed).phase, .evening)
        let late = phase(31, 0, 40, bed: bed)
        XCTAssertEqual(late.phase, .night)
        // Rückblick um 00:20 gehört zum Vortag.
        let review = phase(31, 0, 20, bed: bed)
        XCTAssertEqual(review.phase, .evening)
        XCTAssertEqual(review.logicalDay, calendar.startOfDay(for: date(30, 12)))
    }

    func testLateWakeExtendsMorning() {
        let info = phase(30, 13, 0, wake: 10 * 60)
        XCTAssertEqual(info.phase, .morning)
        XCTAssertEqual(info.until, date(30, 14))
    }
}
