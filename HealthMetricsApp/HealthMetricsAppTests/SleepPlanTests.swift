import XCTest
@testable import HealthMetricsApp

/// Schlafplan: Bettzeit = Weckzeit − Schlafbedarf, feste Weckzeit aus den Einstellungen (Teil 11).
final class SleepPlanTests: XCTestCase {
    private var savedWake: Any?

    override func setUp() {
        super.setUp()
        // Echte Einstellung sichern – die Tests laufen in der App und dürfen sie nicht verändern.
        savedWake = UserDefaults.standard.object(forKey: AppSettings.wakeMinutesKey)
        UserDefaults.standard.removeObject(forKey: AppSettings.wakeMinutesKey)
    }

    override func tearDown() {
        if let savedWake {
            UserDefaults.standard.set(savedWake, forKey: AppSettings.wakeMinutesKey)
        } else {
            UserDefaults.standard.removeObject(forKey: AppSettings.wakeMinutesKey)
        }
        super.tearDown()
    }

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: day, hour: hour, minute: minute))!
    }

    private func plan(now: Date) -> SleepPlan {
        SleepPlan.make(profile: .default, sleepHistory: [], strainHistory: [], now: now)
    }

    func testBedtimeIsWakeMinusNeedWithoutHistory() {
        let result = plan(now: date(5, 21))
        // Ohne Daten: Wecker 07:00 am nächsten Morgen, Bedarf = Grundbedarf 8 h.
        XCTAssertEqual(result.wake, date(6, 7))
        XCTAssertEqual(result.need, 8 * 3600)
        XCTAssertEqual(result.bedtime, date(5, 23))
        XCTAssertEqual(result.windDown, date(5, 22, 30))
    }

    func testAfterMidnightWakeIsSameDay() {
        XCTAssertEqual(plan(now: date(6, 1)).wake, date(6, 7))
    }

    func testFixedWakeTimeFromSettings() {
        UserDefaults.standard.set(6 * 60 + 30, forKey: AppSettings.wakeMinutesKey)
        let result = plan(now: date(5, 21))
        XCTAssertEqual(result.wake, date(6, 6, 30))
        XCTAssertEqual(result.bedtime, date(5, 22, 30))
    }

    func testAutomaticWakeWhenSettingNegative() {
        UserDefaults.standard.set(-1, forKey: AppSettings.wakeMinutesKey)
        XCTAssertNil(AppSettings.wakeMinutes)
        XCTAssertEqual(plan(now: date(5, 21)).wake, date(6, 7))
    }

    func testStrainBonusAndDebtCarryLimits() {
        XCTAssertEqual(SleepScoreCalculator.strainBonus(strain: nil), 0)
        XCTAssertEqual(SleepScoreCalculator.strainBonus(strain: 21), 30 * 60, accuracy: 0.001)
        XCTAssertEqual(SleepScoreCalculator.strainBonus(strain: 40), 30 * 60, accuracy: 0.001)
        XCTAssertEqual(SleepScoreCalculator.debtCarry(trailingSleepDebt: 4 * 3600), 45 * 60, accuracy: 0.001)
    }

    func testEveningWindow() {
        XCTAssertTrue(SleepPlan.isEvening(date(5, 20)))
        XCTAssertTrue(SleepPlan.isEvening(date(6, 3, 59)))
        XCTAssertFalse(SleepPlan.isEvening(date(6, 4)))
        XCTAssertFalse(SleepPlan.isEvening(date(5, 19, 59)))
    }
}
