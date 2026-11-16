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
