import XCTest
@testable import HealthMetricsApp

/// Teil 14: Rechenhilfen der Trainingsaufzeichnung.
final class TrainingMathTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_700_000_000)

    func testKeytelMale() {
        // (-55,0969 + 0,6309·150 + 0,1988·80 + 0,2017·30) / 4,184 ≈ 14,70 kcal/min
        let kcal = TrainingMath.keytelKcalPerMinute(heartRate: 150, weightKg: 80, age: 30, sex: .male)
        XCTAssertEqual(kcal, 14.70, accuracy: 0.05)
    }

    func testKeytelFemale() {
        // (-20,4022 + 0,4472·140 − 0,1263·60 + 0,074·35) / 4,184 ≈ 8,90 kcal/min
        let kcal = TrainingMath.keytelKcalPerMinute(heartRate: 140, weightKg: 60, age: 35, sex: .female)
        XCTAssertEqual(kcal, 8.90, accuracy: 0.05)
    }

    func testCaloriesSkipGaps() {
        let points = [
            HRPoint(t: start, bpm: 150),
            HRPoint(t: start.addingTimeInterval(60), bpm: 150),  // Lücke 60 s → zählt nicht
            HRPoint(t: start.addingTimeInterval(65), bpm: 150),  // 5 s
        ]
        let kcal = TrainingMath.calories(points, weightKg: 80, age: 30, sex: .male)
        XCTAssertEqual(kcal, 14.70 * 5 / 60, accuracy: 0.05)
    }

    func testZones() {
        XCTAssertNil(TrainingMath.zoneIndex(bpm: 90, maxHeartRate: 200))
        XCTAssertEqual(TrainingMath.zoneIndex(bpm: 100, maxHeartRate: 200), 0)
        XCTAssertEqual(TrainingMath.zoneIndex(bpm: 150, maxHeartRate: 200), 2) // 75 % → Zone 3
        XCTAssertEqual(TrainingMath.zoneIndex(bpm: 195, maxHeartRate: 200), 4)
        XCTAssertEqual(TrainingMath.zoneLower(2, maxHeartRate: 200), 140)
    }

    func testZoneDurations() {
        let points = (0...10).map { HRPoint(t: start.addingTimeInterval(Double($0)), bpm: 150) }
        let durations = TrainingMath.zoneDurations(points, maxHeartRate: 200)
        XCTAssertEqual(durations[2], 10, accuracy: 0.001)
        XCTAssertEqual(durations.reduce(0, +), 10, accuracy: 0.001)
    }

    func testIntervalState() {
        let first = TrainingMath.intervalState(activeSeconds: 10, work: 40, rest: 20, rounds: 8)
        XCTAssertEqual(first, .init(round: 1, rounds: 8, isWork: true, remaining: 30, finished: false))
        let rest = TrainingMath.intervalState(activeSeconds: 45, work: 40, rest: 20, rounds: 8)
        XCTAssertFalse(rest.isWork)
        XCTAssertEqual(rest.remaining, 15)
        let second = TrainingMath.intervalState(activeSeconds: 61, work: 40, rest: 20, rounds: 8)
        XCTAssertEqual(second.round, 2)
        XCTAssertTrue(second.isWork)
        // Ende nach der letzten Arbeitsphase: 8 × 60 − 20 = 460 s.
        XCTAssertTrue(TrainingMath.intervalState(activeSeconds: 460, work: 40, rest: 20, rounds: 8).finished)
        XCTAssertFalse(TrainingMath.intervalState(activeSeconds: 459, work: 40, rest: 20, rounds: 8).finished)
    }

    func testFormatting() {
        XCTAssertEqual(TrainingMath.clock(1421), "23:41")
        XCTAssertEqual(TrainingMath.clock(3723), "1:02:03")
        XCTAssertEqual(TrainingMath.pace(338), "5:38")
        XCTAssertEqual(TrainingMath.pace(nil), "–:––")
        XCTAssertEqual(TrainingMath.decimal(4.123, 2), "4,12")
        XCTAssertEqual(TrainingMath.kgText(62.5), "62,5")
        XCTAssertEqual(TrainingMath.kgText(60), "60")
        XCTAssertEqual(TrainingMath.spokenPace(344), "5 Minuten 44")
    }

    func testSummaryTitle() {
        XCTAssertEqual(TrainingMath.summaryTitle(type: .laufen, strong: true, zoneDurations: []), "Starker Lauf.")
        XCTAssertEqual(TrainingMath.summaryTitle(type: .kraft, strong: true, zoneDurations: []), "Starke Einheit.")
        XCTAssertEqual(TrainingMath.summaryTitle(type: .rad, strong: false, zoneDurations: [600, 300, 60, 0, 0]), "Lockere Einheit.")
        XCTAssertEqual(TrainingMath.summaryTitle(type: .rad, strong: false, zoneDurations: [60, 60, 600, 300, 0]), "Gute Einheit.")
    }

    func testRecovered() {
        XCTAssertTrue(TrainingMath.isRecovered(current: 121, peak: 156, maxHeartRate: 190))
        XCTAssertFalse(TrainingMath.isRecovered(current: 140, peak: 156, maxHeartRate: 190))
        XCTAssertTrue(TrainingMath.isRecovered(current: 110, peak: nil, maxHeartRate: 190))
    }

    func testActiveTimeWithPauses() {
        var workout = ActiveWorkout(type: .laufen, name: "", templateID: nil, startedAt: start)
        workout.pauses = [WorkoutPause(start: start.addingTimeInterval(60), end: start.addingTimeInterval(90))]
        XCTAssertEqual(workout.activeTime(at: start.addingTimeInterval(120)), 90, accuracy: 0.001)
        workout.pauses.append(WorkoutPause(start: start.addingTimeInterval(150)))
        XCTAssertTrue(workout.isPaused)
        XCTAssertEqual(workout.activeTime(at: start.addingTimeInterval(200)), 120, accuracy: 0.001)
    }

    func testBestEfforts() {
        var workout = ActiveWorkout(type: .laufen, name: "", templateID: nil, startedAt: start)
        workout.endedAt = start.addingTimeInterval(1800)
        workout.splits = [360, 350, 340, 330, 320, 345].enumerated().map { index, seconds in
            WorkoutSplit(index: index + 1, meters: 1000, seconds: seconds, avgBPM: nil, elevation: nil, endedAt: start)
        }
        let stats = WorkoutSummaryStats(workout: workout, maxHeartRate: 190, profile: .default, weightKg: 75)
        XCTAssertEqual(stats.bestEfforts[1], 320)
        XCTAssertEqual(stats.bestEfforts[5], 1685)
        XCTAssertNil(stats.bestEfforts[10])
        XCTAssertEqual(stats.fastestSplitIndex, 5)
    }

    func testCardioPrefsDefaults() {
        XCTAssertEqual(CardioPrefs.defaults(for: .hiit).goal.kind, .intervals)
        XCTAssertEqual(CardioPrefs.defaults(for: .laufen).mode, .outdoor)
        XCTAssertEqual(CardioPrefs.defaults(for: .schwimmen).mode, .pool)
        XCTAssertEqual(CardioPrefs.defaults(for: .yoga).announcements, .off)
    }
}
