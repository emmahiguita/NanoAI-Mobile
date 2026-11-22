package dev.nanoai.mobile.mnn

import android.util.Log

fun interface MnnTokenCallback {
    fun onToken(token: String)
}

/**
 * Motor MNN-LLM deprecado a favor de LiteRT-LM (0.17.1) y llama.cpp.
 * Mantiene la firma para compatibilidad sin cargar librerías nativas de 35MB ni compilar MNN C++.
 */
internal object MnnNative {
    fun load(modelPath: String): Boolean {
        Log.w("MnnNative", "MNN está deprecado. Usa LiteRT-LM o llama.cpp.")
        return false
    }

    fun prepareGeneration() {}
    fun resetConversation() {}
    fun generate(
        system: String,
        history: String,
        prompt: String,
        maxTokens: Int,
        temperature: Double,
        topP: Double,
        callback: MnnTokenCallback,
    ): String = ""

    fun cancel() {}
    fun unload(): Boolean = true
}
