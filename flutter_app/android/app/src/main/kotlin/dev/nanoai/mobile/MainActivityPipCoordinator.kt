package dev.nanoai.mobile

import android.app.Activity
import android.app.PictureInPictureParams
import android.content.pm.PackageManager
import android.os.Build
import android.util.Rational
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Coordina el modo Picture-in-Picture (PiP) nativo del navegador sobre `com.nanoai/browser_pip`.
 *
 * Responsabilidad única (SRP): unificar la comprobación de soporte PiP, la entrada a PiP
 * y la notificación de eventos de ciclo de vida (`pipModeChanged`, `onUserLeaveHint`).
 */
internal class MainActivityPipCoordinator(
    private val activity: Activity,
) {
    private var pipChannel: MethodChannel? = null

    /** Registra el canal `com.nanoai/browser_pip` sobre el [BinaryMessenger] activo. */
    fun register(messenger: BinaryMessenger) {
        val channel = MethodChannel(messenger, "com.nanoai/browser_pip")
        pipChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "enterSystemPip" -> result.success(enterSystemPip())
                "isPipSupported" -> result.success(isPipSupported())
                else -> result.notImplemented()
            }
        }
    }

    /** Indica si el dispositivo (API 26+) soporta Picture-in-Picture. */
    fun isPipSupported(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            activity.packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)

    private fun enterSystemPip(): Boolean {
        if (!isPipSupported() || Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return try {
            val builder = PictureInPictureParams.Builder()
                .setAspectRatio(Rational(16, 9))
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                builder.setAutoEnterEnabled(true)
            }
            activity.enterPictureInPictureMode(builder.build())
        } catch (_: Exception) {
            false
        }
    }

    /** Notifica a Flutter cuando Android entra o sale del modo PiP. */
    fun onPictureInPictureModeChanged(isInPip: Boolean) {
        pipChannel?.invokeMethod("pipModeChanged", isInPip)
    }

    /** Avisa a Flutter cuando el usuario abandona la Activity y PiP está disponible. */
    fun onUserLeaveHint() {
        if (isPipSupported()) {
            pipChannel?.invokeMethod("onUserLeaveHint", null)
        }
    }

    /** Limpia el handler del canal al destruir el engine o la Activity. */
    fun detach() {
        pipChannel?.setMethodCallHandler(null)
        pipChannel = null
    }
}
