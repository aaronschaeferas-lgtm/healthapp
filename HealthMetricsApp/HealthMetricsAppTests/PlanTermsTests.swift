import XCTest
@testable import HealthMetricsApp

/// Steigerungen aus dem Plan-Text und ihre Abschnitte in Cardio-Live.
final class PlanTermsTests: XCTestCase {
    func testStridesFromPlanText() {
        XCTAssertEqual(PlanTerms.stridePlan(in: "Locker 5 km · Zone 2 · mit 4 Steigerungen"), CardioStrides(count: 4, seconds: 20, easySeconds: 60))
        XCTAssertEqual(PlanTerms.stridePlan(in: "Zone 2 · mit 3 kurzen Steigerungen")?.count, 3)
        XCTAssertEqual(PlanTerms.stridePlan(in: "6 Steigerungen à 15 s, 45 s locker"), CardioStrides(count: 6, seconds: 15, easySeconds: 45))
        XCTAssertEqual(PlanTerms.stridePlan(in: "5 × 15 s Steigerungen"), CardioStrides(count: 5, seconds: 15, easySeconds: 60))
        XCTAssertNil(PlanTerms.stridePlan(in: "Zone 2 · ca. 6:20 /km"))
    }

    func testStridePhases() {
        let plan = CardioStrides(count: 2, seconds: 20, easySeconds: 60)
        XCTAssertEqual(PlanTerms.stridePhase(elapsed: -10, plan: plan), .leadIn(remaining: 10))
        XCTAssertEqual(PlanTerms.stridePhase(elapsed: 6, plan: plan), .stride(number: 1, remaining: 14))
        XCTAssertEqual(PlanTerms.stridePhase(elapsed: 35, plan: plan), .easy(next: 2, remaining: 45))
        XCTAssertEqual(PlanTerms.stridePhase(elapsed: 85, plan: plan), .stride(number: 2, remaining: 15))
        XCTAssertEqual(PlanTerms.stridePhase(elapsed: 100, plan: plan), .done)
    }

    func testTermsInText() {
        let ids = PlanTerms.terms(in: "Locker 5 km · Zone 2 · mit 4 Steigerungen").map(\.id)
        XCTAssertEqual(ids, ["strides", "zone2"])
    }
}
