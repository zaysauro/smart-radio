import Foundation

public struct FSKConfiguration: Sendable {
    public var sampleRate: Double
    public var markFrequency: Double
    public var spaceFrequency: Double
    public var bitDuration: Double
    public var amplitude: Double

    public init(sampleRate: Double = 48_000,
                markFrequency: Double = 1_200,
                spaceFrequency: Double = 2_200,
                bitDuration: Double = 0.020,
                amplitude: Double = 0.22) {
        self.sampleRate = sampleRate
        self.markFrequency = markFrequency
        self.spaceFrequency = spaceFrequency
        self.bitDuration = bitDuration
        self.amplitude = amplitude
    }
}

public enum SmartRadioModemError: Error {
    case payloadTooLarge
    case invalidConfiguration
}

public struct FSKModulator: Sendable {
    public let configuration: FSKConfiguration

    public init(configuration: FSKConfiguration = .init()) {
        self.configuration = configuration
    }

    /// Encodes UTF-8 text into the v0 packet format and returns mono Float32 PCM.
    public func modulate(text: String) throws -> [Float] {
        let payload = Array(text.utf8)
        guard payload.count <= Int(UInt16.max) else {
            throw SmartRadioModemError.payloadTooLarge
        }
        guard configuration.sampleRate > 0,
              configuration.bitDuration > 0,
              configuration.markFrequency > 0,
              configuration.spaceFrequency > 0,
              configuration.amplitude > 0,
              configuration.amplitude <= 1 else {
            throw SmartRadioModemError.invalidConfiguration
        }

        var body: [UInt8] = [0x01, 0x01]
        body += [UInt8((payload.count >> 8) & 0xff), UInt8(payload.count & 0xff)]
        body += payload
        let crc = Self.crc16(body)
        body += [UInt8((crc >> 8) & 0xff), UInt8(crc & 0xff)]

        var bits: [Bool] = []
        for index in 0..<32 { bits.append(index.isMultiple(of: 2)) }
        Self.appendBits(0xDDAA, count: 16, to: &bits)
        for byte in body { Self.appendBits(UInt16(byte), count: 8, to: &bits) }

        let samplesPerBit = Int((configuration.sampleRate * configuration.bitDuration).rounded())
        var samples = [Float]()
        samples.reserveCapacity(bits.count * samplesPerBit)
        var phase = 0.0

        for bit in bits {
            let frequency = bit ? configuration.markFrequency : configuration.spaceFrequency
            let phaseStep = 2.0 * Double.pi * frequency / configuration.sampleRate
            for _ in 0..<samplesPerBit {
                samples.append(Float(sin(phase) * configuration.amplitude))
                phase += phaseStep
                if phase >= 2.0 * Double.pi { phase -= 2.0 * Double.pi }
            }
        }
        return samples
    }

    public static func crc16(_ bytes: [UInt8]) -> UInt16 {
        var crc: UInt16 = 0xffff
        for byte in bytes {
            crc ^= UInt16(byte) << 8
            for _ in 0..<8 {
                crc = (crc & 0x8000) != 0 ? (crc << 1) ^ 0x1021 : crc << 1
            }
        }
        return crc
    }

    private static func appendBits(_ value: UInt16, count: Int, to bits: inout [Bool]) {
        guard count > 0 else { return }
        for shift in (0..<count).reversed() {
            bits.append(((value >> shift) & 1) == 1)
        }
    }
}
