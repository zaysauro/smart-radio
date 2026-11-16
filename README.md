# SMART RADIO

**Offline-first digital radio messaging for iOS and Android.**

Smart Radio is an independent open-source project exploring phone-to-phone and phone-to-radio communication using acoustic digital modems. It is designed for situations where mobile data, Wi-Fi, and cellular infrastructure are unavailable.

> **Status: early prototype.** This repository currently contains the cross-platform foundations and a basic BFSK audio transmitter and first-generation synchronous receiver. The receiver is intended for clean, short-range acoustic tests and is not yet a robust field modem or a complete emergency communications system. GPS exchange, offline maps, image transfer, radio accessory integration, and multi-hop relaying remain planned work.

## Capabilities and direction

- Text messages encoded as sound and played through the device speaker.
- GPS position packets and offline maps (planned).
- Photo/file transfer using suitable robust digital modes (planned).
- Interoperability with external VHF/UHF radio equipment (planned).
- Optional station-to-station relaying where supported and lawful (planned).
- Local-first operation: no account, cloud service, or internet required for the radio path.

## Platforms

| Platform | Stack | Status |
|---|---|---|
| iOS | Swift, SwiftUI, AVFoundation | BFSK transmit + synchronous microphone receive prototype |
| Android | Kotlin, Jetpack Compose, AudioTrack, AudioRecord | BFSK transmit + synchronous microphone receive prototype |
| Protocol | Shared packet framing | Initial BFSK transmitter format |

## Repository structure

- ios/SmartRadioCore — Swift Package containing the initial waveform generator and tests.
- ios/SmartRadioApp — SwiftUI screen and AVFoundation playback prototype (add this source to an iOS app target and link the local Swift package).
- android/ — Android Studio project with a native Compose interface and audio transmitter.
- docs/ARCHITECTURE.md — system design and milestones.
- docs/PROTOCOL.md — initial acoustic packet specification.
- THIRD_PARTY_NOTICES.md — upstream acknowledgements and license notes.

## Build

### iOS core

Open ios/SmartRadioCore/Package.swift in Xcode 15+ or build with Swift 5.9+:

    cd ios/SmartRadioCore
    swift test

The Swift package is the reusable modem core. The SwiftUI app source is in ios/SmartRadioApp; create an iOS App target in Xcode, add that source file, and link the local SmartRadioCore package. A checked-in Xcode project and signed build are not included yet. Add `ios/SmartRadioApp/Info.plist` to the app target and ensure the microphone usage description is present.

### Android

Open the android/ directory in Android Studio with JDK 17 and Android SDK 35. The project targets Android 8.0 (API 26) and newer.

## Initial modem: BFSK

The first bring-up mode uses binary frequency-shift keying:

- Sample rate: 48 kHz mono PCM.
- Mark tone: 1,200 Hz.
- Space tone: 2,200 Hz.
- Bit duration: 20 ms (50 bit/s before framing overhead).
- UTF-8 text payload, a small header, and CRC-16/CCITT-FALSE.

This is deliberately a simple transmitter proof of concept. The current receiver searches symbol phase and validates the preamble, sync word, frame length, UTF-8 payload, and CRC. It is an initial synchronous decoder only: timing drift, frequency-offset tolerance, error correction, packet retransmission, and extensive tests under acoustic and radio-channel distortion are still required. Android records a short 12-second microphone window; iOS does the same using AVAudioEngine.

## Roadmap

- [x] Establish native iOS and Android project foundations.
- [x] Specify an initial interoperable packet frame and CRC.
- [x] Implement a basic BFSK waveform generator in Swift and Kotlin.
- [ ] Implement microphone capture and BFSK decoding on both platforms.
- [ ] Add shared golden test vectors and loopback tests.
- [ ] Add station identity, message history, and quality indicators.
- [ ] Add GPS position exchange and permission-aware location sharing.
- [ ] Add offline map packs and waypoint exchange.
- [ ] Add image/file transfer using a robust slower mode.
- [ ] Evaluate Rattlegram/COFDMTV as an optional higher-throughput modem.
- [ ] Add supported USB/Bluetooth radio accessory workflows.
- [ ] Validate interoperability with real phones, radios, and accessories.

## Open-source foundations

Smart Radio is an independent implementation informed by established radio and acoustic-modem projects. No third-party source files are copied into this initial prototype.

- [Rattlegram](https://github.com/aicodix/rattlegram) — open-source Android application for short text transmission over COFDMTV audio.
- [aicodix/modem](https://github.com/aicodix/modem), [aicodix/code](https://github.com/aicodix/code), and [aicodix/dsp](https://github.com/aicodix/dsp) — modem, coding, and DSP references released under 0BSD.
- [Fldigi](https://sourceforge.net/projects/fldigi/) — reference for digital amateur-radio modes.

See THIRD_PARTY_NOTICES.md. Upstream authors retain credit for their own work.

## Safety, privacy, and legal notes

- Smart Radio is not certified for distress or life-safety use. Do not rely on it as your only emergency communication method.
- Radio transmission is regulated. Users are responsible for lawful frequencies, power levels, equipment, and operating privileges. In Brazil, consult Anatel rules and applicable amateur-radio requirements before transmitting.
- The prototype does not provide end-to-end encryption. Do not transmit sensitive information.
- Microphone and location access must be explicitly granted. The intended design is local-first; no cloud service is required for acoustic communication.

## License

Original Smart Radio code is released under the MIT License. Third-party components retain their own licenses and notices.
