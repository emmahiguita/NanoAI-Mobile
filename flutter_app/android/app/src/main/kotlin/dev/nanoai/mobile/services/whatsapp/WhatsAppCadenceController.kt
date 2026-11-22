package dev.nanoai.mobile.services.whatsapp

import kotlin.random.Random

/**
 * QUÉ HACE: Genera intervalos orgánicos y adaptativos para envíos masivos de WhatsApp.
 * CÓMO FUNCIONA:
 * 1. Aplica jitter pseudo-aleatorio en texto, multimedia y respuestas silenciosas (RemoteInput).
 * 2. Incrementa el intervalo en lotes grandes (>= 25) e inserta enfriamientos cada 25 contactos.
 */
internal object WhatsAppCadenceController {
    private const val BATCH_SIZE = 25
    private const val COOLDOWN_MIN_MS = 10_000L
    private const val COOLDOWN_MAX_MS = 18_000L

    fun nextTextHopMs(index: Int): Long {
        if (index > 0 && index % BATCH_SIZE == 0) {
            return Random.nextLong(COOLDOWN_MIN_MS, COOLDOWN_MAX_MS)
        }
        return if (index >= BATCH_SIZE) {
            Random.nextLong(2_600L, 4_600L)
        } else {
            Random.nextLong(1_600L, 2_900L)
        }
    }

    fun nextMediaHopMs(index: Int): Long {
        if (index > 0 && index % BATCH_SIZE == 0) {
            return Random.nextLong(COOLDOWN_MIN_MS, COOLDOWN_MAX_MS)
        }
        return if (index >= BATCH_SIZE) {
            Random.nextLong(2_400L, 4_200L)
        } else {
            Random.nextLong(1_400L, 2_600L)
        }
    }

    fun nextSilentHopMs(index: Int): Long {
        if (index > 0 && index % BATCH_SIZE == 0) {
            return Random.nextLong(8_000L, 12_000L)
        }
        return Random.nextLong(900L, 1_800L)
    }
}
