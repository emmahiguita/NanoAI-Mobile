package dev.nanoai.mobile.services

/**
 * QUÉ HACE: Define el contrato del servidor X11 ([XServerBackend]) y los descriptores
 * de transporte/display ([XTransport], [XDisplayEndpoint]) usados por el escritorio Linux.
 *
 * CÓMO FUNCIONA: Expone ciclo de vida suspendible (`start`, `awaitReady`, `stop`),
 * consulta de geometría efectiva, puerto RFB y verificación de proceso vivo sin
 * realizar sondas TCP que disparen el anti-brute-force de TigerVNC.
 *
 * POR QUÉ EXISTE: Separa la interfaz pública del backend X11 de su implementación
 * concreta [InternalXvncBackend] para cumplir DIP y mantener cada archivo `< 200` líneas.
 */
enum class XTransport {
    TCP, UNIX
}

data class XDisplayEndpoint(
    val display: Int,
    val host: String?,
    val transport: XTransport,
)

interface XServerBackend {
    /** Inicia el servidor X con el entorno Linux y la geometría solicitada (`0` = 1280x720). */
    suspend fun start(
        env: Map<String, String> = emptyMap(),
        width: Int = 0,
        height: Int = 0,
    ): Boolean

    /** Espera activamente a que el servidor reporte estar listo sin sondas TCP. */
    suspend fun awaitReady(): Boolean

    /** Detiene el servidor X y espera de forma acotada a que libere el puerto RFB. */
    suspend fun stop()

    /** Retorna la configuración actual del display X11. */
    fun getEndpoint(): XDisplayEndpoint

    /** Geometría efectiva del framebuffer tras el último arranque (`0` si no inició). */
    val fbWidth: Int get() = 0
    val fbHeight: Int get() = 0

    /** Puerto RFB asociado al display (`5900 + display`). */
    val rfbPort: Int get() = 5900 + getEndpoint().display

    /** Último error de arranque o readiness (`null` si el intento fue limpio). */
    val lastError: String?

    /** Verifica si el proceso X11 sigue vivo consultando al worker padre sin tocar sockets. */
    fun isAlive(): Boolean
}
