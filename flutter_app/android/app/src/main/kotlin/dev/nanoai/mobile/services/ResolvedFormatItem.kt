package dev.nanoai.mobile.services

/**
 * QUÉ HACE: Modelo de formato multimedia individual resuelto para la hoja de Búho AI
 * (Video MP4, Audio MP3/M4A o Foto HD).
 *
 * CÓMO FUNCIONA: Expone [toMap] para serialización directa por MethodChannel hacia Flutter.
 *
 * POR QUÉ EXISTE: Separa el DTO compartido entre `NanoCliMediaExtractor`,
 * `NanoSocialApiExtractor`, `NanoSnaptubeSniffer` y `NanoMediaResolver` por SRP (< 200 líneas).
 */
data class ResolvedFormatItem(
    val url: String,
    val filename: String,
    val mimeType: String,
    val kind: String,
    val quality: String,
    val sizeBytes: Long? = null,
    val sourceService: String = "Web",
    val thumbnail: String? = null,
    val title: String? = null,
    val duration: String? = null,
) {
    fun toMap(): Map<String, Any?> = mapOf(
        "url" to url,
        "filename" to filename,
        "mimeType" to mimeType,
        "kind" to kind,
        "quality" to quality,
        "sizeBytes" to sizeBytes,
        "sourceService" to sourceService,
        "thumbnail" to thumbnail,
        "title" to title,
        "duration" to duration,
        "verified" to true,
    )
}
