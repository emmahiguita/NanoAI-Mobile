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

    /** Configura el uso de audio y una cadencia ligeramente más pausada. */
    fun configure(tts: TextToSpeech) {
        tts.setAudioAttributes(
            AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ASSISTANT)
                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build()
        )
        tts.setPitch(1.0f)
        tts.setSpeechRate(0.96f)
    }

    /** Devuelve true para voz de red, false para local, o null si ninguna es utilizable. */
    fun select(tts: TextToSpeech, allowOnline: Boolean): Boolean? = runCatching {
        val voices = tts.voices.orEmpty()
            .filter {
                it.locale.language == "es" &&
                    TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in it.features.orEmpty()
            }
            .sortedWith(compareByDescending<Voice> { it.quality }
                .thenByDescending { it.locale.country == locale.country }
                .thenByDescending { it.locale.country != "ES" }
                .thenBy { it.latency })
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

    /** Evita probar una voz de red si Android ya detectó falta de internet. */
    private fun hasInternet(): Boolean {
        val manager = context.getSystemService(ConnectivityManager::class.java) ?: return false
        val active = manager.activeNetwork ?: return false
        return manager.getNetworkCapabilities(active)
            ?.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) == true
    }
}
