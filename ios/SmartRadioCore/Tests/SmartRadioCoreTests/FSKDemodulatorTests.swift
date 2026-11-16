import XCTest
@testable import SmartRadioCore

final class FSKDemodulatorTests: XCTestCase {
    func testModulatorRoundTripsTextThroughDemodulator() throws {
        let modem = FSKModulator()
        let receiver = FSKDemodulator()
        let message = "SMART RADIO — teste 123"
        let samples = try modem.modulate(text: message)
        XCTAssertEqual(receiver.demodulate(samples: samples), message)
    }

    func testReceiverRejectsNoiseWithoutValidFrame() {
        let receiver = FSKDemodulator()
        let noise = (0..<100_000).map { _ in Float.random(in: -0.2...0.2) }
        XCTAssertNil(receiver.demodulate(samples: noise))
    }
}
