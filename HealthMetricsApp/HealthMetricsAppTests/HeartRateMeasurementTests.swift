import XCTest
@testable import HealthMetricsApp

/// Live-Puls: Auslesen der Bluetooth-Charakteristik "Heart Rate Measurement" (0x2A37).
final class HeartRateMeasurementTests: XCTestCase {
    func testEightBitValue() {
        XCTAssertEqual(HeartRateMeasurement.bpm(from: Data([0x00, 142])), 142)
    }

    func testSixteenBitValue() {
        XCTAssertEqual(HeartRateMeasurement.bpm(from: Data([0x01, 0x9A, 0x00])), 154)
    }

    func testRRIntervalsAreIgnored() {
        // Flags: 8 Bit + RR-Intervalle vorhanden.
        XCTAssertEqual(HeartRateMeasurement.bpm(from: Data([0x10, 128, 0x00, 0x02])), 128)
    }

    func testNoSkinContact() {
        // Kontakt wird gemeldet (Bit 2), aber nicht erkannt (Bit 1 = 0).
        XCTAssertNil(HeartRateMeasurement.bpm(from: Data([0x04, 90])))
        XCTAssertEqual(HeartRateMeasurement.bpm(from: Data([0x06, 90])), 90)
    }

    func testInvalidData() {
        XCTAssertNil(HeartRateMeasurement.bpm(from: Data()))
        XCTAssertNil(HeartRateMeasurement.bpm(from: Data([0x01, 0x80])))
        XCTAssertNil(HeartRateMeasurement.bpm(from: Data([0x00, 0])))
    }
}
