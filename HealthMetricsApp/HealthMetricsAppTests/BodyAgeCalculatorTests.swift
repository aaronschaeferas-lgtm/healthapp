import XCTest
@testable import HealthMetricsApp

/// AyriAge: Effekt-Kurven, Begrenzung auf ±0,6 Jahre und Altersnormen.
final class BodyAgeCalculatorTests: XCTestCase {
    private func effect(_ key: BodyAgeCalculator.FactorKey, _ value: Double, age: Double = 35) -> Double {
        BodyAgeCalculator.effect(key, value: value, age: age, sex: .male)
    }

    func testSleepDurationCurve() {
        XCTAssertEqual(effect(.duration, 7), 0, accuracy: 0.0001)
        XCTAssertEqual(effect(.duration, 8), -0.1, accuracy: 0.0001)
        XCTAssertEqual(effect(.duration, 5), 0.6, accuracy: 0.0001)
        // Zwischen Stützpunkten linear: 6,0 h liegt mittig zwischen 5,5 (0,6) und 6,5 (0,3).
        XCTAssertEqual(effect(.duration, 6), 0.45, accuracy: 0.0001)
    }

    func testEffectsAreClampedToMaxEffect() {
        XCTAssertEqual(effect(.vo2, 0), BodyAgeCalculator.maxEffect, accuracy: 0.0001)
        XCTAssertEqual(effect(.vo2, 200), -BodyAgeCalculator.maxEffect, accuracy: 0.0001)
    }

    func testVO2AtMedianIsNeutral() {
        let median = BodyAgeCalculator.vo2Median(age: 35, sex: .male)
        XCTAssertEqual(effect(.vo2, median), 0, accuracy: 0.0001)
        XCTAssertEqual(BodyAgeCalculator.vo2Median(age: 35, sex: .female), median - 6, accuracy: 0.0001)
    }

    func testHRVAtAgeNormIsNeutral() {
        let norm = BodyAgeCalculator.hrvNorm(age: 35)
        XCTAssertEqual(effect(.hrv, norm), 0, accuracy: 0.0001)
        XCTAssertLessThan(effect(.hrv, norm * 1.5), 0, "Höhere HRV als die Altersnorm macht jünger")
    }

    func testRestingHeartRate() {
        XCTAssertEqual(effect(.rhr, 60), 0, accuracy: 0.0001)
        XCTAssertGreaterThan(effect(.rhr, 70), 0)
        XCTAssertLessThan(effect(.rhr, 50), 0)
    }
}
