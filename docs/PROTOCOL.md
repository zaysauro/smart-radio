# Initial acoustic frame (v0)

This is a bring-up format for testing sound generation and cross-platform parity. It is not yet a robust field modem.

## Parameters

- Modulation: binary FSK (BFSK).
- Sample rate: 48,000 samples/second.
- Mark / bit 1: 1,200 Hz.
- Space / bit 0: 2,200 Hz.
- Bit duration: 20 ms (960 samples per bit).
- Bit order: most-significant bit first within each byte.
- Amplitude: 0.22 peak, signed 16-bit PCM.

## Frame layout

1. 32 alternating preamble bits (1010...) for future timing acquisition.
2. 16-bit sync word 0xDDAA, MSB first.
3. 8-bit protocol version (0x01).
4. 8-bit message type (0x01 = UTF-8 text).
5. 16-bit payload length, unsigned big-endian.
6. Payload bytes (UTF-8).
7. 16-bit CRC-16/CCITT-FALSE over version through payload (poly 0x1021, init 0xFFFF, xorout 0x0000).

## Limitations

The transmitter emits one tone per bit. This simple encoder does not implement a receiver, symbol timing recovery, carrier/frequency offset correction, interleaving, forward error correction, or retransmission. It is suitable for controlled speaker-to-microphone proof of concept only. The frame and modulation may evolve before a stable v1 protocol is declared.
