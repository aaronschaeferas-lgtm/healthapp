import XCTest
@testable import HealthMetricsApp

/// Teil 14b: Training nachtragen – Absicht erkennen und Text auswerten.
final class TrainingLogParserTests: XCTestCase {
    private let calendar = Calendar.current

    func testLooksLikeLog() {
        XCTAssertTrue(TrainingLogParser.looksLikeLog("Ich war gestern von 18 bis 19 Uhr laufen"))
        XCTAssertTrue(TrainingLogParser.looksLikeLog("Trag mir bitte Push ein"))
        XCTAssertTrue(TrainingLogParser.looksLikeLog("Heute 7:30–8:15 Krafttraining Beine"))
        XCTAssertFalse(TrainingLogParser.looksLikeLog("Wie war mein Schlaf?"))
        XCTAssertFalse(TrainingLogParser.looksLikeLog("Wann sollte ich heute trainieren?"))
    }

    func testParseLocally() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 10, day: 3, hour: 12))!
        let draft = TrainingLogParser.parseLocally("gestern von 18 bis 19:10 laufen, 8,5 km", now: now, templates: [])
        XCTAssertEqual(draft.type, .laufen)
        XCTAssertEqual(draft.distanceKm, 8.5)
        XCTAssertEqual(calendar.component(.day, from: draft.start), 2)
        XCTAssertEqual(calendar.component(.hour, from: draft.start), 18)
        XCTAssertEqual(draft.duration, 70 * 60, accuracy: 0.5)
    }

    func testParseLocallyTemplate() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 10, day: 3, hour: 20))!
        let push = WorkoutTemplate(name: "Push", type: .kraft, exerciseNames: ["Dips"])
        let draft = TrainingLogParser.parseLocally("Push 17:30-18:40", now: now, templates: [push])
        XCTAssertEqual(draft.type, .kraft)
        XCTAssertEqual(draft.name, "Push")
        XCTAssertEqual(draft.duration, 70 * 60, accuracy: 0.5)
    }

    func testParseJSON() throws {
        let json = """
        {"type":"kraft","name":"Push","start":"2026-10-02T18:00","end":"2026-10-02T19:10","distanceKm":null,"rpe":7,"note":"","exercises":[{"name":"Bankdrücken","sets":3,"reps":8,"kg":80},{"name":"Dips","sets":3,"reps":10,"kg":null}]}
        """
        let draft = try XCTUnwrap(TrainingLogParser.parse(json: json))
        XCTAssertEqual(draft.type, .kraft)
        XCTAssertEqual(draft.name, "Push")
        XCTAssertEqual(draft.rpe, 7)
        XCTAssertEqual(draft.duration, 70 * 60, accuracy: 0.5)
        XCTAssertEqual(draft.exercises.count, 2)
        XCTAssertEqual(draft.exercises.first?.kg, 80)
        XCTAssertNil(draft.exercises.last?.kg)
    }

    func testTimeHint() {
        XCTAssertTrue(TrainingLogParser.hasTimeHint("heute 10:10 push"))
        XCTAssertTrue(TrainingLogParser.hasTimeHint("45 minuten laufen"))
        XCTAssertFalse(TrainingLogParser.hasTimeHint("ich möchte ein training nachtragen"))
    }

    func testCorrectionLocally() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 10, day: 3, hour: 14))!
        let base = TrainingLogParser.parseLocally("heute 10:10 bis 12:10 push", now: now, templates: [])
        let corrected = TrainingLogParser.applyLocally("nein, 10:30 bis 12:00", to: base, now: now, templates: [])
        XCTAssertEqual(calendar.component(.minute, from: corrected.start), 30)
        XCTAssertEqual(corrected.duration, 90 * 60, accuracy: 0.5)
        XCTAssertEqual(corrected.type, .kraft)
    }

    func testDraftJSONRoundTrip() throws {
        let now = calendar.date(from: DateComponents(year: 2026, month: 10, day: 3, hour: 14))!
        var draft = TrainingLogParser.parseLocally("heute 10:10 bis 12:10 laufen 12 km", now: now, templates: [])
        draft.exercises = []
        let parsed = try XCTUnwrap(TrainingLogParser.parse(json: TrainingLogParser.json(draft), now: now))
        XCTAssertEqual(parsed.type, .laufen)
        XCTAssertEqual(parsed.distanceKm, 12)
        XCTAssertEqual(parsed.duration, draft.duration, accuracy: 0.5)
    }

    func testCoverage() {
        let start = Date(timeIntervalSince1970: 0)
        let dates = stride(from: 3600.0, through: 7200, by: 5).map { start.addingTimeInterval($0) }
        XCTAssertEqual(TrainingMath.coverage(dates, start: start, end: start.addingTimeInterval(7200)), 0.5, accuracy: 0.01)
    }
}
