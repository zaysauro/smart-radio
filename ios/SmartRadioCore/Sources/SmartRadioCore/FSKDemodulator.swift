import Foundation

/// First-generation synchronous BFSK receiver.
/// It searches for the alternating preamble, validates the sync word and CRC,
/// and returns UTF-8 text. This is intended for clean acoustic loopback tests;
/// it is not yet a timing/frequency-offset tolerant field modem.
public struct FSKDemodulator: Sendable {
    public let configuration: FSKConfiguration

    public init(configuration: FSKConfiguration = .init()) {
        self.configuration = configuration
    }

    public func demodulate(samples: [Float]) -> String? {
        guard configuration.sampleRate > 0, configuration.bitDuration > 0,
              configuration.markFrequency > 0, configuration.spaceFrequency > 0 else { return nil }
        let spb = Int((configuration.sampleRate * configuration.bitDuration).rounded())
        guard spb > 0, samples.count >= spb * 64 else { return nil }

        // Search all possible sample phases within one symbol.
        for offset in 0..<min(spb, samples.count) {
            var bits: [Bool] = []
            var cursor = offset
            while cursor + spb <= samples.count {
                bits.append(classify(samples[cursor..<(cursor + spb)]))
                cursor += spb
            }
            guard bits.count >= 64 else { continue }

            for start in 0...(bits.count - 64) {
                var preambleOK = true
                for i in 0..<32 where bits[start + i] != (i.isMultiple(of: 2)) {
                    preambleOK = false
                    break
                }
                guard preambleOK, readBits(bits, start + 32, 16) == 0xDDAA else { continue }
                let frameStart = start + 48
                guard frameStart + 48 <= bits.count else { continue }

                let version = readBits(bits, frameStart, 8)
                let type = readBits(bits, frameStart + 8, 8)
                let length = readBits(bits, frameStart + 16, 16)
                guard version == 1, type == 1 else { continue }
                let totalBits = frameStart + 32 + length * 8 + 16
                guard totalBits <= bits.count else { continue }

                var body: [UInt8] = [UInt8(version), UInt8(type), UInt8((length >> 8) & 0xff), UInt8(length & 0xff)]
                for byteIndex in 0..<length {
                    body.append(UInt8(readBits(bits, frameStart + 32 + byteIndex * 8, 8)))
                }
                let receivedCRC = UInt16(readBits(bits, frameStart + 32 + length * 8, 16))
                guard FSKModulator.crc16(body) == receivedCRC else { continue }
                return String(bytes: body.dropFirst(4), encoding: .utf8)
            }
        }
        return nil
    }

    private func classify(_ samples: ArraySlice<Float>) -> Bool {
        var markReal = 0.0, markImag = 0.0
        var spaceReal = 0.0, spaceImag = 0.0
        let count = Double(samples.count)
        for (i, sample) in samples.enumerated() {
            let t = Double(i) / configuration.sampleRate
            let m = 2 * Double.pi * configuration.markFrequency * t
            let s = 2 * Double.pi * configuration.spaceFrequency * t
            markReal += Double(sample) * cos(m); markImag += Double(sample) * sin(m)
            spaceReal += Double(sample) * cos(s); spaceImag += Double(sample) * sin(s)
        }
        let markPower = (markReal * markReal + markImag * markImag) / (count * count)
        let spacePower = (spaceReal * spaceReal + spaceImag * spaceImag) / (count * count)
        return markPower >= spacePower
    }

    private func readBits(_ bits: [Bool], _ start: Int, _ count: Int) -> Int {
        guard count > 0, start >= 0, start + count <= bits.count else { return -1 }
        var value = 0
        for index in start..<(start + count) { value = (value << 1) | (bits[index] ? 1 : 0) }
        return value
    }
}
