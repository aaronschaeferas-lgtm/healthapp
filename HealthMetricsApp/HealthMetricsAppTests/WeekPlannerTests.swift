import XCTest
@testable import HealthMetricsApp

/// Wochenplanung (Teil 10): Hilfsfunktionen, Antwort-Prüfung, Regelprüfung und Fallback-Planer.
final class WeekPlannerTests: XCTestCase {
    /// Montag, 5. Oktober 2026.
    private let monday = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 5))!

    private func day(_ offset: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: offset, to: monday)!
    }

    private func input(sessions: Int = 4, busy: [BusyDay]? = nil) -> WeekPlanInput {
        WeekPlanInput(
            weekStart: monday,
            sessionsPerWeek: sessions,
            targetWeightKg: 75,
            stepsPerDay: 10_000,
            averageSteps: 7_000,
            templates: [
                .init(name: "Push", type: .kraft, exerciseNames: ["Bankdrücken"]),
                .init(name: "Pull", type: .kraft, exerciseNames: ["Rudern"]),
                .init(name: "Beine + Bauch", type: .kraft, exerciseNames: ["Kniebeuge"]),
                .init(name: "Laufen", type: .laufen, exerciseNames: []),
            ],
            history: [],
            recoveryTrend: "flat",
            hrvTrend: "flat",
            stagnating: [],
            busy: busy,
            preferredTimes: [18 * 60...20 * 60, 7 * 60...8 * 60]
        )
    }

    private func session(_ offset: Int, start: Int, template: String, type: WorkoutType = .kraft,
                         intensity: WeekPlan.Session.Intensity = .hoch, minutes: Int = 60) -> WeekPlan.Session {
        WeekPlan.Session(date: day(offset), startMinutes: start, durationMin: minutes, type: type,
                         template: template, intensity: intensity, reason: "")
    }

    private func plan(_ sessions: [WeekPlan.Session]) -> WeekPlan {
        WeekPlan(weekStart: monday, headline: "", sessions: sessions, restDays: [], extras: [], rules: [], plannedLoad: [])
    }

    // MARK: Hilfen

    func testMinutesParsing() {
        XCTAssertEqual(WeekPlan.minutes("18:00"), 1080)
        XCTAssertEqual(WeekPlan.minutes("7:05"), 425)
        XCTAssertNil(WeekPlan.minutes("24:00"))
        XCTAssertNil(WeekPlan.minutes("abc"))
        XCTAssertEqual(WeekPlan.timeText(425), "07:05")
    }

    func testWeekStartIsMonday() {
        let wednesday = day(2).addingTimeInterval(15 * 3600)
        XCTAssertEqual(WeekPlan.weekStart(of: wednesday), monday)
        XCTAssertEqual(WeekPlan.weekdayShort(monday), "Mo")
        XCTAssertEqual(WeekPlan.weekdayShort(day(6)), "So")
    }

    func testFreeSlotKeepsBufferToMeetings() {
        let busy = BusyDay(date: monday, slots: [BusySlot(start: 17 * 60, end: 18 * 60 + 30, title: "Meeting")])
        let start = WeekPlanner.freeSlot(on: busy, duration: 60, buffer: 30, preferred: [18 * 60...20 * 60])
        XCTAssertEqual(start, 19 * 60)
    }

    // MARK: Antwort prüfen

    func testParseMovesOverlapsDropsInvalidAndCompletes() throws {
        let busy = (0..<7).map { offset in
            BusyDay(date: day(offset), slots: offset == 2 ? [BusySlot(start: 11 * 60 + 30, end: 13 * 60, title: "Termin")] : [])
        }
        let json = """
        {"headline": "Test", "sessions": [
          {"date": "2026-10-05", "start": "18:00", "durationMin": 60, "type": "kraft", "template": "Push", "intensity": "hoch", "reason": "r"},
          {"date": "2026-10-05", "start": "07:00", "durationMin": 30, "type": "laufen", "template": "Lauf", "intensity": "locker", "reason": "doppelt"},
          {"date": "2026-10-07", "start": "12:00", "durationMin": 40, "type": "laufen", "template": "Laufen", "intensity": "locker", "reason": "x"},
          {"date": "2026-11-01", "start": "18:00", "durationMin": 60, "type": "kraft", "template": "Pull", "intensity": "hoch", "reason": "außerhalb"}
        ], "rules": ["Regel"], "plannedLoad": [1, 2, 3, 4, 5, 6, 7]}
        """
        let result = try XCTUnwrap(WeekPlanner.parse(json, input: input(busy: busy)))
        XCTAssertEqual(result.headline, "Test")
        XCTAssertEqual(result.sessions.count, 2, "Doppelter Tag und Datum außerhalb der Woche fallen weg")
        let wednesday = try XCTUnwrap(result.sessions(on: day(2)).first)
        XCTAssertEqual(wednesday.startMinutes, 18 * 60, "Überschneidung wird in eine freie Lücke verschoben")
        XCTAssertEqual(result.restDays.count, 5)
        XCTAssertEqual(result.plannedLoad, [1, 2, 3, 4, 5, 6, 7])
        XCTAssertTrue(WeekPlanner.issues(result, input: input(busy: busy)).isEmpty)
    }

    func testParseRejectsGarbage() {
        XCTAssertNil(WeekPlanner.parse("kein json", input: input()))
        XCTAssertNil(WeekPlanner.parse("{\"sessions\": []}", input: input()))
    }

    // MARK: Regelprüfung

    func testIssuesFlagHardSessionsOnConsecutiveDays() {
        let push = session(0, start: 18 * 60, template: "Push")
        let pull = session(1, start: 18 * 60, template: "Pull")
        let issues = WeekPlanner.issues(plan([push, pull]), input: input())
        XCTAssertNil(issues[push.id])
        XCTAssertEqual(issues[pull.id], "Pull direkt nach Push – Erholung zu kurz")
    }

    func testIssuesFlagCalendarOverlap() {
        let busy = [BusyDay(date: monday, slots: [BusySlot(start: 18 * 60, end: 19 * 60, title: "Termin")])]
        let push = session(0, start: 18 * 60 + 30, template: "Push")
        let issues = WeekPlanner.issues(plan([push]), input: input(busy: busy))
        XCTAssertEqual(issues[push.id], "Überschneidet sich mit einem Termin")
    }

    func testEasySessionAfterHardDayIsFine() {
        let push = session(0, start: 18 * 60, template: "Push")
        let run = session(1, start: 7 * 60, template: "Laufen", type: .laufen, intensity: .locker, minutes: 40)
        XCTAssertTrue(WeekPlanner.issues(plan([push, run]), input: input()).isEmpty)
    }

    // MARK: Fallback

    func testFallbackMeetsGoalWithoutRuleViolations() {
        let result = WeekPlanner.fallback(input(sessions: 4), wish: nil)
        XCTAssertTrue(result.offline)
        XCTAssertEqual(result.activeSessions.count, 4)
        // Höchstens eine Einheit pro Tag, keine harten Tage hintereinander.
        let days = result.activeSessions.map { Calendar.current.startOfDay(for: $0.date) }
        XCTAssertEqual(Set(days).count, days.count)
        XCTAssertTrue(WeekPlanner.issues(result, input: input(sessions: 4)).isEmpty)
        XCTAssertEqual(result.plannedLoad.count, 7)
        XCTAssertEqual(result.restDays.count, 3)
    }

    func testFallbackOnlyUsesFreeDays() {
        // Alle Tage voll bis auf Mittwoch.
        let busy = (0..<7).map { offset in
            BusyDay(date: day(offset), slots: offset == 2 ? [] : [BusySlot(start: 6 * 60, end: 22 * 60, title: "Voll")])
        }
        let result = WeekPlanner.fallback(input(sessions: 4, busy: busy), wish: nil)
        XCTAssertEqual(result.activeSessions.count, 1)
        XCTAssertTrue(Calendar.current.isDate(result.activeSessions[0].date, inSameDayAs: day(2)))
    }

    func testFallbackShorterWish() {
        let result = WeekPlanner.fallback(input(sessions: 3), wish: .shorter)
        XCTAssertFalse(result.activeSessions.isEmpty)
        XCTAssertTrue(result.activeSessions.allSatisfy { $0.durationMin <= 45 })
    }

    // MARK: Belastung & Balance

    func testSessionLoad() {
        XCTAssertEqual(WeekPlanner.sessionLoad(session(0, start: 18 * 60, template: "Push")), 8, accuracy: 0.001)
        let run = session(1, start: 7 * 60, template: "Laufen", type: .laufen, intensity: .locker, minutes: 40)
        XCTAssertEqual(WeekPlanner.sessionLoad(run), 4, accuracy: 0.001)
    }

    func testAreasFromTemplateNames() {
        XCTAssertEqual(WeekPlanner.areas(template: "Push", exercises: []), [.chestShoulder])
        XCTAssertEqual(WeekPlanner.areas(template: "Beine + Bauch", exercises: []), [.legsCore])
        XCTAssertEqual(WeekPlanner.areas(template: "Ganzkörper", exercises: []).count, 3)
    }

    func testWorkoutTypeMapping() {
        XCTAssertEqual(WeekPlanner.workoutType("mobility"), .yoga)
        XCTAssertEqual(WeekPlanner.workoutType("Kraft"), .kraft)
        XCTAssertEqual(WeekPlanner.workoutType("unbekannt"), .sonst)
    }
}
