package dev.nanoai.mobile.input

import android.os.SystemClock
import android.widget.TextView

/**
 * QUÉ HACE: Gestiona el estado y ciclo de mayúsculas (Shift / CapsLock / Auto-Shift) de Nano Keyboard.
 * CÓMO SE CONECTA: NanoKeyboardView delega las pulsaciones de Shift y el consumo de mayúsculas aquí.
 * POR QUÉ TOMA ESTAS DECISIONES: Evita relayouts innecesarios verificando el texto antes de reasignarlo,
 * soporta auto-capitalización al inicio de oración y CapsLock permanente (< 95 líneas).
 */
internal class NanoShiftController {

    var isShifted = false
        private set

    var isCapsLock = false
        private set

    private var lastShiftPressTime = 0L

    val isUppercaseActive: Boolean
        get() = isShifted || isCapsLock

    /**
     * Alterna entre minúsculas, mayúscula temporal y bloqueo de mayúsculas (doble toque < 500ms).
     */
    fun toggleShift() {
        val now = SystemClock.uptimeMillis()
        if (now - lastShiftPressTime < 500 && isShifted) {
            isCapsLock = true
            isShifted = false
        } else if (isCapsLock) {
            isCapsLock = false
            isShifted = false
        } else {
            isShifted = !isShifted
        }
        lastShiftPressTime = now
    }

    /**
     * Activa o desactiva mayúscula automática (ej. al inicio de campo o tras punto).
     * Devuelve true si el estado cambió para disparar la actualización visual.
     */
    fun setAutoShift(enabled: Boolean): Boolean {
        if (!isCapsLock && isShifted != enabled) {
            isShifted = enabled
            return true
        }
        return false
    }

    /**
     * Consume la mayúscula temporal tras escribir un carácter si no hay bloqueo permanente.
     * Devuelve true si el estado cambió y se deben actualizar las teclas.
     */
    fun onCharacterTyped(): Boolean {
        if (isShifted && !isCapsLock) {
            isShifted = false
            return true
        }
        return false
    }

    /**
     * Actualiza el texto de las teclas alfabéticas solo cuando cambia el glifo real,
     * suprimiendo pasadas de medición y layout redundantes en el hilo de UI.
     */
    fun updateViews(
        letterKeyViews: List<Pair<TextView, KeyModel>>,
        shiftKeyView: TextView?,
    ) {
        val active = isUppercaseActive
        for (i in 0 until letterKeyViews.size) {
            val (v, m) = letterKeyViews[i]
            val target = if (active) m.shiftedText else m.primaryText
            if (v.text != target) {
                v.text = target
            }
        }
        val shiftSymbol = if (isCapsLock) "⇪" else if (active) "⬆" else "⇧"
        if (shiftKeyView?.text != shiftSymbol) {
            shiftKeyView?.text = shiftSymbol
        }
    }
}
