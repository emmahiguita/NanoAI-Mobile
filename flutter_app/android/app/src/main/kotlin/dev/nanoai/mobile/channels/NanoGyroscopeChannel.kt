package dev.nanoai.mobile.channels

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Handler
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel

/**
 * Canal de eventos nativo del giroscopio/gravedad para el seguimiento 3D del búho Nano.
 *
 * Usa [Sensor.TYPE_GRAVITY] (fusión hardware giroscopio + acelerómetro sin ruido) con
 * respaldo a [Sensor.TYPE_ACCELEROMETER] a tasa [SensorManager.SENSOR_DELAY_UI], y se
 * desconecta por completo en cuanto Flutter deja de escuchar (ahorro de batería).
 */
internal class NanoGyroscopeChannel(
    context: Context,
    private val mainHandler: Handler,
) : EventChannel.StreamHandler, SensorEventListener {

    companion object {
        const val CHANNEL_NAME = "com.nanoai/owl_gyroscope"
        private const val GRAVITY_NORM = 9.80665f
    }

    private val sensorManager =
        context.applicationContext.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
    private val sensor: Sensor? =
        sensorManager?.getDefaultSensor(Sensor.TYPE_GRAVITY)
            ?: sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)

    private var eventSink: EventChannel.EventSink? = null
    private var registered = false

    fun register(messenger: BinaryMessenger) {
        EventChannel(messenger, CHANNEL_NAME).setStreamHandler(this)
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
        val mgr = sensorManager
        val s = sensor
        if (mgr == null || s == null || events == null) return
        if (!registered) {
            registered = mgr.registerListener(this, s, SensorManager.SENSOR_DELAY_UI)
        }
    }

    override fun onCancel(arguments: Any?) {
        stopListening()
    }

    override fun onSensorChanged(event: SensorEvent) {
        val sink = eventSink ?: return
        if (event.values.size < 2) return
        // Invierte X para que inclinar a la derecha sea +X y hacia adelante/atrás sea ±Y.
        val nx = (-event.values[0] / GRAVITY_NORM).coerceIn(-1f, 1f).toDouble()
        val ny = (event.values[1] / GRAVITY_NORM).coerceIn(-1f, 1f).toDouble()
        mainHandler.post {
            eventSink?.success(doubleArrayOf(nx, ny))
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    fun close() = stopListening()

    private fun stopListening() {
        if (registered) {
            sensorManager?.unregisterListener(this)
            registered = false
        }
        eventSink = null
    }
}
