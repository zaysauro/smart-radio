package com.smartradio.app

import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder

/** Captures a short microphone window and attempts to decode one v1 BFSK packet. */
internal class BfskReceiver {
    fun recordAndDecode(): String? {
        val sampleRate = 48_000
        val minBuffer = AudioRecord.getMinBufferSize(
            sampleRate, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT
        )
        require(minBuffer > 0) { "Microfone indisponível neste dispositivo" }
        val record = AudioRecord(
            MediaRecorder.AudioSource.MIC,
            sampleRate,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
            maxOf(minBuffer, sampleRate * 2)
        )
        require(record.state == AudioRecord.STATE_INITIALIZED) { "Não foi possível iniciar o microfone" }
        val captured = ShortArray(sampleRate * 12)
        var total = 0
        try {
            record.startRecording()
            while (total < captured.size) {
                val count = record.read(captured, total, captured.size - total)
                if (count < 0) throw IllegalStateException("Falha na captura de áudio: $count")
                if (count == 0) break
                total += count
            }
        } finally {
            if (record.recordingState == AudioRecord.RECORDSTATE_RECORDING) record.stop()
            record.release()
        }
        if (total == 0) return null
        return BfskDecoder().decode(captured.copyOf(total))
    }
}
