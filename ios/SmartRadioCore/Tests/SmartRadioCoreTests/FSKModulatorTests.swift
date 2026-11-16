import XCTest
@testable import SmartRadioCore

final class FSKModulatorTests: XCTestCase {
    func testCRC16CCITTFalseCheckValue() {
        XCTAssertEqual(FSKModulator.crc16(Array("123456789".utf8)), 0x29B1)
    }

    func testModulatorProducesFiniteAudioSamples() throws {
        let samples = try FSKModulator().modulate(text: "HELLO")
        XCTAssertFalse(samples.isEmpty)
        XCTAssertTrue(samples.allSatisfy { $0.isFinite && abs($0) <= 0.22 })
    }

    func testEmptyMessageIsSupported() throws {
        XCTAssertFalse(try FSKModulator().modulate(text: "").isEmpty)
    }
}
