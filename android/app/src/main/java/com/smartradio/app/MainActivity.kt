package com.smartradio.app

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.media.AudioRecord
import android.media.MediaRecorder
import android.content.pm.PackageManager
import android.Manifest
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.compose.ui.platform.LocalContext
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlin.math.PI
import kotlin.math.sin

private val Ink = Color(0xFF0B1012)
private val Panel = Color(0xFF151D20)
private val Signal = Color(0xFFC8F169)
private val Muted = Color(0xFF91A0A5)

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent { SmartRadioScreen() }
    }
}

@Composable
private fun SmartRadioScreen() {
    var message by remember { mutableStateOf("TESTE SMART RADIO") }
    var status by remember { mutableStateOf("PRONTO PARA TRANSMITIR") }
    val scope = rememberCoroutineScope()
    val context = LocalContext.current

    MaterialTheme(colorScheme = darkColorScheme(
        background = Ink, surface = Panel, primary = Signal,
        onPrimary = Ink, onBackground = Color.White, onSurface = Color.White
    )) {
        Column(
            Modifier.fillMaxSize().background(Ink).padding(22.dp),
            verticalArrangement = Arrangement.spacedBy(18.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text("SMART RADIO", color = Signal, fontSize = 12.sp, fontWeight = FontWeight.Bold, letterSpacing = 3.sp)
                    Text("OFFLINE COMMUNICATION", color = Muted, fontSize = 10.sp, letterSpacing = 1.5.sp)
                }
                Surface(color = Color(0xFF253126), shape = RoundedCornerShape(30.dp)) {
                    Text("● LOCAL", color = Signal, modifier = Modifier.padding(horizontal = 12.dp, vertical = 7.dp), fontSize = 10.sp)
                }
            }

            Surface(color = Panel, shape = RoundedCornerShape(22.dp), modifier = Modifier.fillMaxWidth()) {
                Column(Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text("ACOUSTIC MODEM", color = Muted, fontSize = 10.sp, letterSpacing = 2.sp)
                    Text("BFSK · 1200 / 2200 Hz", color = Color.White, fontSize = 20.sp, fontWeight = FontWeight.SemiBold)
                    Text("48 kHz  /  50 bit/s nominal", color = Muted, fontSize = 12.sp)
                    LinearProgressIndicator(progress = { 1f }, modifier = Modifier.fillMaxWidth(), color = Signal, trackColor = Color(0xFF293337))
                }
            }

            Text("NOVA MENSAGEM", color = Signal, fontSize = 11.sp, letterSpacing = 2.sp)
            OutlinedTextField(
                value = message,
                onValueChange = { message = it },
                modifier = Modifier.fillMaxWidth().height(150.dp),
                placeholder = { Text("Escreva uma mensagem curta…", color = Muted) },
                colors = OutlinedTextFieldDefaults.colors(
                    focusedBorderColor = Signal, unfocusedBorderColor = Color(0xFF344247),
                    focusedTextColor = Color.White, unfocusedTextColor = Color.White
                )
            )
            Button(
                onClick = {
                    scope.launch(Dispatchers.IO) {
                        status = "GERANDO SINAL…"
                        runCatching { BfskModem().play(message) }
                            .onSuccess { status = "ÁUDIO ENVIADO · SEM CONFIRMAÇÃO DE RECEPÇÃO" }
                            .onFailure { status = "ERRO: ${it.message}" }
                    }
                },
                enabled = message.isNotBlank(),
                modifier = Modifier.fillMaxWidth().height(54.dp),
                colors = ButtonDefaults.buttonColors(containerColor = Signal, contentColor = Ink),
                shape = RoundedCornerShape(14.dp)
            ) { Text("TRANSMITIR ÁUDIO  ↗", fontWeight = FontWeight.Bold) }

            OutlinedButton(
                onClick = {
                    if (ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
                        ActivityCompat.requestPermissions(context as ComponentActivity, arrayOf(Manifest.permission.RECORD_AUDIO), 4101)
                        status = "PERMISSÃO DE MICROFONE SOLICITADA"
                    } else {
                        scope.launch(Dispatchers.IO) {
                            status = "ESCUTANDO POR ATÉ 12 SEGUNDOS…"
                            val result = runCatching { BfskReceiver().recordAndDecode() }
                            status = result.getOrNull()?.let { "MENSAGEM RECEBIDA: $it" }
                                ?: if (result.isFailure) "ERRO NA RECEPÇÃO: ${result.exceptionOrNull()?.message}" else "NENHUM PACOTE VÁLIDO DETECTADO"
                        }
                    }
                },
                modifier = Modifier.fillMaxWidth().height(52.dp),
                colors = ButtonDefaults.outlinedButtonColors(contentColor = Signal),
                border = androidx.compose.foundation.BorderStroke(1.dp, Signal),
                shape = RoundedCornerShape(14.dp)
            ) { Text("RECEBER PELO MICROFONE", fontWeight = FontWeight.Bold) }

            Surface(color = Panel, shape = RoundedCornerShape(14.dp), modifier = Modifier.fillMaxWidth()) {
                Column(Modifier.padding(14.dp)) {
                    Text("ESTADO DO SISTEMA", color = Muted, fontSize = 10.sp, letterSpacing = 2.sp)
                    Spacer(Modifier.height(6.dp))
                    Text(status, color = Signal, fontSize = 11.sp, fontWeight = FontWeight.Medium)
                }
            }
            Spacer(Modifier.weight(1f))
            Text("PROTÓTIPO 0.1  •  RECEPÇÃO AINDA NÃO IMPLEMENTADA", color = Muted, fontSize = 9.sp, letterSpacing = 1.sp)
        }
    }
}

private class BfskModem {
    private val sampleRate = 48_000
    private val samplesPerBit = 960
    private val markHz = 1_200.0
    private val spaceHz = 2_200.0

    fun play(text: String) {
        val payload = text.toByteArray(Charsets.UTF_8)
        require(payload.size <= 65_535) { "Mensagem muito grande" }
        val body = mutableListOf<Byte>()
        body += 1.toByte()
        body += 1.toByte()
        body += (payload.size ushr 8).toByte()
        body += payload.size.toByte()
        body.addAll(payload.toList())
        val crc = crc16(body)
        body += (crc ushr 8).toByte()
        body += crc.toByte()

        val bits = mutableListOf<Boolean>()
        repeat(32) { bits += it % 2 == 0 }
        appendBits(0xDDAA, 16, bits)
        body.forEach { appendBits(it.toUByte().toInt(), 8, bits) }

        val pcm = ShortArray(bits.size * samplesPerBit)
        var phase = 0.0
        var cursor = 0
        bits.forEach { bit ->
            val frequency = if (bit) markHz else spaceHz
            val step = 2.0 * PI * frequency / sampleRate
            repeat(samplesPerBit) {
                pcm[cursor++] = (sin(phase) * 7_200).toInt().toShort()
                phase += step
                if (phase >= 2.0 * PI) phase -= 2.0 * PI
            }
        }

        val minBuffer = AudioTrack.getMinBufferSize(sampleRate, AudioFormat.CHANNEL_OUT_MONO, AudioFormat.ENCODING_PCM_16BIT)
        val track = AudioTrack.Builder()
            .setAudioAttributes(AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build())
            .setAudioFormat(AudioFormat.Builder()
                .setSampleRate(sampleRate)
                .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                .setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build())
            .setBufferSizeInBytes(maxOf(minBuffer, pcm.size * 2))
            .setTransferMode(AudioTrack.MODE_STATIC)
            .build()
        try {
            track.write(pcm, 0, pcm.size)
            track.play()
            while (track.playbackHeadPosition < pcm.size && track.playState == AudioTrack.PLAYSTATE_PLAYING) {
                Thread.sleep(20)
            }
        } finally {
            track.stop()
            track.release()
        }
    }

    private fun appendBits(value: Int, count: Int, output: MutableList<Boolean>) {
        for (shift in count - 1 downTo 0) output += ((value ushr shift) and 1) == 1
    }

    private fun crc16(bytes: List<Byte>): Int {
        var crc = 0xFFFF
        bytes.forEach { byte ->
            crc = crc xor ((byte.toInt() and 0xFF) shl 8)
            repeat(8) {
                crc = if ((crc and 0x8000) != 0) ((crc shl 1) xor 0x1021) and 0xFFFF
                      else (crc shl 1) and 0xFFFF
            }
        }
        return crc
    }
}
