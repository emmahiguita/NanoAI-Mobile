// NanoQuickAssistTileService.kt — Mosaico de Ajustes Rápidos de Android para invocar a Nano.
// QUÉ HACE: Expone un botón "Nano AI" en la barra de notificaciones/ajustes rápidos de Android
//           para abrir el Chat de voz de Nano en 1 toque desde cualquier aplicación.
// CÓMO FUNCIONA: Al tocar el mosaico lanza [MainActivity] con [Intent.ACTION_ASSIST], usando
//                `PendingIntent` en Android 14+ (API 34) y `Intent` en API 26–33.
// POR QUÉ EXISTE: Ofrece acceso instantáneo estilo Siri/Gemini con 0% CPU en reposo (< 60 líneas).
package dev.nanoai.mobile.services

import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import dev.nanoai.mobile.MainActivity

class NanoQuickAssistTileService : TileService() {

    override fun onStartListening() {
        super.onStartListening()
        qsTile?.apply {
            state = Tile.STATE_ACTIVE
            label = "Nano AI"
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                subtitle = "Voz rápida"
            }
            updateTile()
        }
    }

    override fun onClick() {
        super.onClick()
        val intent = Intent(this, MainActivity::class.java).apply {
            action = Intent.ACTION_ASSIST
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val pi = PendingIntent.getActivity(
                this,
                REQUEST_CODE_ASSIST,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            startActivityAndCollapse(pi)
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(intent)
        }
    }

    private companion object {
        const val REQUEST_CODE_ASSIST = 4105
    }
}
