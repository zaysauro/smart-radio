# Architecture

## Design goals

1. Offline-first: no account, cloud server, or internet is required for the core radio path.
2. Native applications: SwiftUI/AVFoundation on Apple platforms; Kotlin/Compose/AudioTrack on Android.
3. Interoperable wire format: both platforms must generate identical frames and audio parameters.
4. Replaceable modem layer: BFSK is the bring-up mode; robust modes such as COFDMTV/OFDM can be added behind the same interface.
5. Explicit safety boundaries: no claims of emergency-service certification or guaranteed delivery.

## Layers

- Presentation: compose messages, show station status, history, GPS/map views.
- Application services: message queue, station identity, permissions, location snapshots.
- Packet protocol: version, message type, sequence, payload length, payload, CRC.
- Modem: encode packets into audio and decode captured samples.
- Audio I/O: microphone capture and speaker/external accessory playback.
- Hardware adapters: documented USB audio interfaces, supported Bluetooth accessories, and radio PTT control only through compatible hardware.

## Initial milestone

Current code implements a basic BFSK waveform generator and packet encoder. Receiver, synchronization, full UI, location exchange, and radio accessory integrations are not complete.

## Cross-platform parity

Any framing or modulation change must be reflected in Swift and Kotlin. Add shared golden test vectors before changing the wire format. Keep sample rate, tone frequencies, bit order, preamble, sync word, and CRC parameters identical.


## Audio receive prototype (v0.2)

Both native clients now include a first-generation microphone receive path:

1. Capture mono PCM audio at the protocol's 48 kHz sample rate.
2. Search symbol phase across one 20 ms bit interval.
3. Classify each symbol as 1,200 Hz (mark) or 2,200 Hz (space).
4. Require the 32-bit alternating preamble and 16-bit 0xDDAA sync word.
5. Parse version, message type and payload length.
6. Validate CRC-16/CCITT-FALSE before presenting decoded UTF-8 text.

This synchronous decoder is a bring-up milestone, not a robust modem. It does not yet implement symbol-clock recovery, adaptive thresholds, carrier/frequency-offset estimation, FEC, interleaving, packet acknowledgements, or retransmission. The Android receiver captures a fixed 12-second window; the iOS receiver uses a 12-second AVAudioEngine capture window. Device input sample-rate conversion and noisy-channel behavior require real-device validation.
