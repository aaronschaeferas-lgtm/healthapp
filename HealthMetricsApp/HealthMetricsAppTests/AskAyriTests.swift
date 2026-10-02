import XCTest
@testable import HealthMetricsApp

/// Frag AyriAI: Teil-Text beim Streaming und Lesen der fertigen Antwort.
@MainActor
final class AskAyriTests: XCTestCase {
    func testPartialTextWhileStreaming() {
        XCTAssertNil(AskAyriModel.partialText(in: "{\"te"))
        XCTAssertEqual(AskAyriModel.partialText(in: "{\"text\": \"Am Dienstag lag deine"), "Am Dienstag lag deine")
        XCTAssertEqual(AskAyriModel.partialText(in: "{\"text\":\"Fertig.\", \"chart\": {"), "Fertig.")
    }

    func testPartialTextEscapes() {
        XCTAssertEqual(AskAyriModel.partialText(in: "{\"text\": \"Zeile\\nzwei \\\"zitiert\\\""), "Zeile\nzwei \"zitiert\"")
        XCTAssertEqual(AskAyriModel.partialText(in: "{\"text\": \"Gr\\u00fc\\u00df"), "Grüß")
        // Unvollständiges \u-Zeichen am Ende wird (noch) weggelassen.
        XCTAssertEqual(AskAyriModel.partialText(in: "{\"text\": \"Gr\\u00f"), "Gr")
    }

    func testParseAnswer() throws {
        let raw = """
        {"text": "Erholung **48 %**.", "chart": {"type": "bars", "metric": "recovery", "range": "7d", "highlight": ["2026-09-29"]},
         "causes": [{"icon": "moon", "text": "Spät ins Bett"}], "closing": "Früher schlafen.", "sources": ["Schlaf"], "followups": ["Warum?"]}
        """
        let answer = try XCTUnwrap(AskAyriModel.parse(raw))
        XCTAssertEqual(answer.text, "Erholung **48 %**.")
        XCTAssertEqual(answer.chart?.kind, .bars)
        XCTAssertEqual(answer.chart?.days, 7)
        XCTAssertEqual(answer.causes.first?.icon, "moon")
        XCTAssertEqual(answer.followups, ["Warum?"])
        XCTAssertNil(AskAyriModel.parse("kein json"))
    }
}
