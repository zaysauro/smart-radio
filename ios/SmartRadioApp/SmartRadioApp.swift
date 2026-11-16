import SwiftUI
import AVFoundation
import SmartRadioCore

@main
struct SmartRadioApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}

@MainActor
final class RadioTransmitter: ObservableObject {
    @Published var status = "READY TO TRANSMIT"
    private var player: AVAudioPlayer?

    func transmit(_ message: String) {
        do {
            status = "ENCODING SIGNAL…"
            let samples = try FSKModulator().modulate(text: message)
            let data = Self.makeWAV(samples: samples, sampleRate: 48_000)
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            player = try AVAudioPlayer(data: data)
            player?.prepareToPlay()
            guard player?.play() == true else {
                status = "AUDIO PLAYBACK FAILED"
                return
            }
            status = "AUDIO SENT · DELIVERY NOT CONFIRMED"
        } catch {
            status = "ERROR: " + error.localizedDescription
        }
    }

    private static func makeWAV(samples: [Float], sampleRate: UInt32) -> Data {
        var pcm = Data()
        for sample in samples {
            var value = Int16(max(-1, min(1, sample)) * Float(Int16.max)).littleEndian
            withUnsafeBytes(of: &value) { pcm.append(contentsOf: $0) }
        }

        var wav = Data()
        func append<T: FixedWidthInteger>(_ value: T) {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { wav.append(contentsOf: $0) }
        }
        wav.append(contentsOf: Array("RIFF".utf8))
        append(UInt32(36 + pcm.count))
        wav.append(contentsOf: Array("WAVEfmt ".utf8))
        append(UInt32(16))
        append(UInt16(1))
        append(UInt16(1))
        append(sampleRate)
        append(sampleRate * 2)
        append(UInt16(2))
        append(UInt16(16))
        wav.append(contentsOf: Array("data".utf8))
        append(UInt32(pcm.count))
        wav.append(pcm)
        return wav
    }
}

struct ContentView: View {
    @StateObject private var transmitter = RadioTransmitter()
    @State private var message = "SMART RADIO TEST"

    private let background = Color(red: 0.035, green: 0.055, blue: 0.065)
    private let panel = Color(red: 0.085, green: 0.115, blue: 0.125)
    private let signal = Color(red: 0.78, green: 0.95, blue: 0.40)
    private let muted = Color(red: 0.56, green: 0.64, blue: 0.67)

    var body: some View {
        ZStack {
            background.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 22) {
                HStack {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("SMART RADIO")
                            .font(.system(size: 13, weight: .black, design: .rounded))
                            .tracking(3)
                            .foregroundStyle(signal)
                        Text("OFFLINE COMMUNICATION")
                            .font(.system(size: 9, weight: .medium, design: .monospaced))
                            .tracking(1.5)
                            .foregroundStyle(muted)
                    }
                    Spacer()
                    Text("● LOCAL")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(signal)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(signal.opacity(0.12), in: Capsule())
                }

                VStack(alignment: .leading, spacing: 9) {
                    Text("ACOUSTIC MODEM")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(2)
                        .foregroundStyle(muted)
                    Text("BFSK · 1200 / 2200 Hz")
                        .font(.system(size: 21, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("48 kHz  /  50 bit/s nominal")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(muted)
                    Capsule().fill(Color.white.opacity(0.08)).frame(height: 4)
                        .overlay(alignment: .leading) {
                            Capsule().fill(signal).frame(width: 92, height: 4)
                        }
                }
                .padding(18)
                .background(panel, in: RoundedRectangle(cornerRadius: 20))

                Text("NEW MESSAGE")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(signal)

                TextEditor(text: $message)
                    .scrollContentBackground(.hidden)
                    .foregroundStyle(.white)
                    .padding(10)
                    .frame(minHeight: 130)
                    .background(panel, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(alignment: .topLeading) {
                        if message.isEmpty {
                            Text("Write a short message…")
                                .foregroundStyle(muted)
                                .padding(.horizontal, 15)
                                .padding(.vertical, 18)
                                .allowsHitTesting(false)
                        }
                    }

                Button {
                    transmitter.transmit(message)
                } label: {
                    HStack {
                        Spacer()
                        Text("TRANSMIT AUDIO")
                            .font(.system(size: 12, weight: .black, design: .rounded))
                            .tracking(1.5)
                        Image(systemName: "arrow.up.right")
                        Spacer()
                    }
                    .foregroundStyle(background)
                    .padding(.vertical, 17)
                    .background(signal, in: RoundedRectangle(cornerRadius: 14))
                }
                .disabled(message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                VStack(alignment: .leading, spacing: 7) {
                    Text("SYSTEM STATUS")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .tracking(2)
                        .foregroundStyle(muted)
                    Text(transmitter.status)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(signal)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(15)
                .background(panel, in: RoundedRectangle(cornerRadius: 14))

                Spacer(minLength: 8)
                Text("PROTOTYPE 0.1  ·  RECEIVER NOT IMPLEMENTED")
                    .font(.system(size: 8, weight: .medium, design: .monospaced))
                    .tracking(1)
                    .foregroundStyle(muted)
            }
            .padding(22)
        }
    }
}
