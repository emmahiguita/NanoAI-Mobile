package dev.nanoai.mobile.services.whatsapp

import android.app.ActivityOptions
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Rect
import android.os.Build
import android.os.Bundle

/** Separa flags del Intent y opciones de lanzamiento. ActivityOptions se pasa
 * a startActivity(intent, options), nunca mediante putExtras del Intent. */
interface WindowStrategy {
    fun applyToIntent(intent: Intent, context: Context)
    fun launchOptions(context: Context): Bundle? = null
}

/** Solicita límites públicos de Android solo cuando el sistema lo soporta explícitamente. */
class AndroidFreeformStrategy : WindowStrategy {
    override fun applyToIntent(intent: Intent, context: Context) {
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    }

    override fun launchOptions(context: Context): Bundle? {
        val dm = context.resources.displayMetrics
        val width = (dm.widthPixels * .85f).toInt()
        val height = (dm.heightPixels * .75f).toInt()
        val left = (dm.widthPixels - width) / 2
        val top = (dm.heightPixels - height) / 2
        return ActivityOptions.makeBasic().apply {
            launchBounds = Rect(left, top, left + width, top + height)
        }.toBundle()
    }
}

/** Apertura normal a pantalla completa estándar y probada. */
class FullscreenOverlayStrategy : WindowStrategy {
    override fun applyToIntent(intent: Intent, context: Context) {
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
    }
}

/** Resuelve la mejor estrategia de ventana. Por defecto usa apertura normal a pantalla completa. */
object WindowStrategySelector {
    fun supportsFloating(context: Context): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.N &&
            context.packageManager.hasSystemFeature(PackageManager.FEATURE_FREEFORM_WINDOW_MANAGEMENT)

    fun resolveBest(context: Context, preferFloating: Boolean = false): WindowStrategy =
        if (preferFloating && supportsFloating(context)) AndroidFreeformStrategy()
        else FullscreenOverlayStrategy()
}
