package com.smartradio.app

import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin

/**
 * Synchronous BFSK decoder matching the v1 Smart Radio packet format.
 * Designed for clean acoustic loopback; not yet resilient to clock drift,
 * strong frequency offset, multipath or noisy radio channels.
 */
internal class BfskDecoder(
    private val sampleRate: Int = 48_000,
    private val markHz: Double = 1_200.0,
    private val spaceHz: Double = 2_200.0,
    private val bitDuration: Double = 0.020
) {
    private val samplesPerBit = (sampleRate * bitDuration).toInt()

    fun decode(samples: ShortArray): String? {
        if (samplesPerBit <= 0 || samples.size < samplesPerBit * 64) return null
        val pcm = FloatArray(samples.size) { samples[it] / 32768f }
        for (offset in 0 until minOf(samplesPerBit, pcm.size)) {
            val bits = ArrayList<Boolean>()
            var cursor = offset
            while (cursor + samplesPerBit <= pcm.size) {
                bits += classify(pcm, cursor)
                cursor += samplesPerBit
            }
            if (bits.size < 64) continue
            for (start in 0..(bits.size - 64)) {
                if ((0 until 32).any { bits[start + it] != (it % 2 == 0) }) continue
                if (readBits(bits, start + 32, 16) != 0xDDAA) continue
                val frame = start + 48
                if (frame + 48 > bits.size) continue
                val version = readBits(bits, frame, 8)
                val type = readBits(bits, frame + 8, 8)
                val length = readBits(bits, frame + 16, 16)
                if (version != 1 || type != 1 || length < 0) continue
                val end = frame + 32 + length * 8 + 16
                if (end > bits.size) continue
                val body = ArrayList<Int>(length + 4)
                body += version
                body += type
                body += (length ushr 8) and 0xff
                body += length and 0xff
                repeat(length) { i -> body += readBits(bits, frame + 32 + i * 8, 8) }
                val receivedCrc = readBits(bits, frame + 32 + length * 8, 16)
                if (crc16(body) != receivedCrc) continue
                return runCatching {
                    String(ByteArray(length) { body[it + 4].toByte() }, Charsets.UTF_8)
                }.getOrNull()
            }
        }
        return null
    }

    private fun classify(samples: FloatArray, start: Int): Boolean {
        var mr = 0.0; var mi = 0.0; var sr = 0.0; var si = 0.0
        for (i in 0 until samplesPerBit) {
            val t = i.toDouble() / sampleRate
            val m = 2.0 * PI * markHz * t
            val s = 2.0 * PI * spaceHz * t
            val value = samples[start + i].toDouble()
            mr += value * cos(m); mi += value * sin(m)
            sr += value * cos(s); si += value * sin(s)
        }
        return mr * mr + mi * mi >= sr * sr + si * si
    }

    private fun readBits(bits: List<Boolean>, start: Int, count: Int): Int {
        if (start < 0 || count <= 0 || start + count > bits.size) return -1
        var value = 0
        for (i in start until start + count) value = (value shl 1) or if (bits[i]) 1 else 0
        return value
    }

    private fun crc16(bytes: List<Int>): Int {
        var crc = 0xffff
        bytes.forEach { byte ->
            crc = crc xor ((byte and 0xff) shl 8)
            repeat(8) {
                crc = if ((crc and 0x8000) != 0) ((crc shl 1) xor 0x1021) and 0xffff
                      else (crc shl 1) and 0xffff
            }
        }
        return crc
    }
}
