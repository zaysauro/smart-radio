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
final class RadioReceiver: ObservableObject {
    @Published var status = "READY TO RECEIVE"
    @Published var receivedMessage: String?
    private let engine = AVAudioEngine()
    private var captured: [Float] = []
    private let captureQueue = DispatchQueue(label: "smart-radio.capture")
    private var isCapturing = false

    func startReceiving() {
        AVAudioSession.sharedInstance().requestRecordPermission { [weak self] granted in
            DispatchQueue.main.async {
                guard let self else { return }
                guard granted else { self.status = "MICROPHONE PERMISSION DENIED"; return }
                self.beginCapture()
            }
        }
    }

    private func beginCapture() {
        guard !isCapturing else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
            try session.setPreferredSampleRate(48_000)
            try session.setActive(true)
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.channelCount > 0 else { status = "NO MICROPHONE INPUT"; return }
            captureQueue.sync { captured.removeAll(keepingCapacity: true) }
            input.installTap(onBus: 0, bufferSize: 4096, format: format) { [weak self] buffer, _ in
                guard let channel = buffer.floatChannelData?[0] else { return }
                let values = Array(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)))
                self?.captureQueue.async { self?.captured.append(contentsOf: values) }
            }
            try engine.start()
            isCapturing = true
            status = "LISTENING · PLAY THE MESSAGE ON ANOTHER DEVICE"
            DispatchQueue.main.asyncAfter(deadline: .now() + 12) { [weak self] in self?.finishCapture() }
        } catch {
            status = "MICROPHONE ERROR: " + error.localizedDescription
        }
    }

    private func finishCapture() {
        guard isCapturing else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        isCapturing = false
        captureQueue.async { [weak self] in
            guard let self else { return }
            let decoded = FSKDemodulator().demodulate(samples: self.captured)
            DispatchQueue.main.async {
                if let decoded {
                    self.receivedMessage = decoded
                    self.status = "VALID PACKET · CRC OK"
                } else {
                    self.status = "NO VALID PACKET · TRY AGAIN CLOSER TO THE SPEAKER"
                }
            }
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
    @StateObject private var receiver = RadioReceiver()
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

                Button {
                    receiver.startReceiving()
                } label: {
                    HStack {
                        Spacer()
                        Image(systemName: "waveform")
                        Text("RECEIVE FROM MICROPHONE")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .tracking(1)
                        Spacer()
                    }
                    .foregroundStyle(signal)
                    .padding(.vertical, 15)
                    .background(panel, in: RoundedRectangle(cornerRadius: 14))
                }

                if let received = receiver.receivedMessage {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("RECEIVED MESSAGE · CRC VALID")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(signal)
                        Text(received).foregroundStyle(.white).textSelection(.enabled)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(panel, in: RoundedRectangle(cornerRadius: 14))
                }

                VStack(alignment: .leading, spacing: 7) {
                    Text("SYSTEM STATUS")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .tracking(2)
                        .foregroundStyle(muted)
                    Text(receiver.status == "READY TO RECEIVE" ? transmitter.status : receiver.status)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(signal)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(15)
                .background(panel, in: RoundedRectangle(cornerRadius: 14))

                Spacer(minLength: 8)
                Text("PROTOTYPE 0.2  ·  SYNCHRONOUS BFSK RECEIVE")
                    .font(.system(size: 8, weight: .medium, design: .monospaced))
                    .tracking(1)
                    .foregroundStyle(muted)
            }
            .padding(22)
        }
    }
}
