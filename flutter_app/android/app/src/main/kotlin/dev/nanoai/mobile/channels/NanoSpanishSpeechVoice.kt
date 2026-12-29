package dev.nanoai.mobile.channels

import android.content.Context
import android.media.AudioAttributes
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.speech.tts.TextToSpeech
import android.speech.tts.Voice
import java.util.Locale

/** Selecciona una voz de Android según calidad, español y permiso de uso en línea. */
internal class NanoSpanishSpeechVoice(private val context: Context) {
    private val locale = Locale.getDefault().takeIf { it.language == "es" }
        ?: Locale.forLanguageTag("es-CO")

    /** Usa audio multimedia HD (evita perfil de llamada 16 kHz) y prosodia cálida natural. */
    fun configure(tts: TextToSpeech) {
        tts.setAudioAttributes(
            AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build()
        )
        tts.setPitch(0.98f)
        tts.setSpeechRate(0.98f)
    }

    /** Devuelve true para voz de red, false para local, o null si ninguna es utilizable. */
    fun select(tts: TextToSpeech, allowOnline: Boolean): Boolean? = runCatching {
        val voices = tts.voices.orEmpty()
            .filter {
                it.locale.language == "es" &&
                    TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in it.features.orEmpty()
            }
            .sortedWith(
                compareByDescending<Voice> { _isNeuralVoice(it) }
                    .thenByDescending { it.quality }
                    .thenByDescending { it.locale.country == locale.country }
                    .thenByDescending { it.locale.country != "ES" }
                    .thenBy { it.latency }
            )
        val local = voices.filterNot { it.isNetworkConnectionRequired }
        val online = if (allowOnline && hasInternet()) {
            val minimumQuality = local.firstOrNull()?.quality ?: Voice.QUALITY_NORMAL
            voices.filter { it.isNetworkConnectionRequired && it.quality >= minimumQuality }
        } else {
            emptyList()
        }
        for (voice in online + local) {
            if (tts.voice?.name == voice.name || tts.setVoice(voice) == TextToSpeech.SUCCESS) {
                return@runCatching voice.isNetworkConnectionRequired
            }
        }
        tts.language = locale
        val fallback = tts.voice
        if (fallback?.locale?.language == "es" && !fallback.isNetworkConnectionRequired) false
        else null
    }.getOrNull()

    private fun _isNeuralVoice(voice: Voice): Boolean {
        val low = voice.name.lowercase()
        return voice.quality >= Voice.QUALITY_HIGH &&
            (low.contains("network") ||
                low.contains("wavenet") ||
                low.contains("neural") ||
                low.contains("studio") ||
                low.contains("hd") ||
                low.contains("-x-"))
    }

    /** Evita probar una voz de red si no hay transporte con acceso a internet (incluye datos móviles). */
    private fun hasInternet(): Boolean {
        val manager = context.getSystemService(ConnectivityManager::class.java) ?: return false
        val active = manager.activeNetwork ?: return false
        val caps = manager.getNetworkCapabilities(active) ?: return false
        return caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) ||
            caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
    }
}
