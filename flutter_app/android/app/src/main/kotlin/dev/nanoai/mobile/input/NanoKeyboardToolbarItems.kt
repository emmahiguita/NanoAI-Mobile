package dev.nanoai.mobile.input

import android.content.Context
import android.view.Gravity
import android.view.View
import android.widget.HorizontalScrollView
import android.widget.LinearLayout
import android.widget.TextView

/**
 * QUÉ HACE:
 * Construye los botones, píldoras y la barra desplazable de acciones de IA
 * (`Nano Local`) para [NanoKeyboardToolbar].
 *
 * CÓMO FUNCIONA:
 * Crea vistas ligeras con el tema activo [NanoKeyboardTheme.Palette] y expone
 * las 7 acciones reales de [NanoLocalAssistant.Action] dentro de un
 * [HorizontalScrollView] sin barra de scroll visible.
 *
 * POR QUÉ:
 * Mantiene [NanoKeyboardToolbar] por debajo de 200 líneas (SRP) y evita dejar
 * acciones implementadas (`Tono formal`, `Traducir`, `Continuar`) ocultas.
 */
internal object NanoKeyboardToolbarItems {
    fun buildNanoLocalBar(
        context: Context,
        density: Float,
        palette: NanoKeyboardTheme.Palette,
        onAction: (NanoLocalAssistant.Action) -> Unit,
    ): LinearLayout {
        val actions = listOf(
            "Redactar" to NanoLocalAssistant.Action.DRAFT,
            "Ortografía" to NanoLocalAssistant.Action.CORRECT,
            "Mejorar" to NanoLocalAssistant.Action.IMPROVE,
            "Formal" to NanoLocalAssistant.Action.FORMAL_TONE,
            "Resumir" to NanoLocalAssistant.Action.SUMMARIZE,
            "Traducir" to NanoLocalAssistant.Action.TRANSLATE,
            "Continuar" to NanoLocalAssistant.Action.CONTINUE,
        )
        return LinearLayout(context).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            visibility = View.GONE
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.MATCH_PARENT,
            )
            addView(HorizontalScrollView(context).apply {
                isHorizontalScrollBarEnabled = false
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    LinearLayout.LayoutParams.MATCH_PARENT,
                )
                addView(LinearLayout(context).apply {
                    orientation = LinearLayout.HORIZONTAL
                    gravity = Gravity.CENTER_VERTICAL
                    for ((label, action) in actions) {
                        addView(createPill(context, label, density, palette) { onAction(action) })
                    }
                })
            })
        }
    }

    fun createPill(
        context: Context,
        label: String,
        density: Float,
        palette: NanoKeyboardTheme.Palette,
        onClick: () -> Unit,
    ): View = TextView(context).apply {
        text = label
        textSize = 11.5f
        setTextColor(palette.textPrimary)
        gravity = Gravity.CENTER
        val padH = (6 * density).toInt()
        setPadding(padH, 0, padH, 0)
        layoutParams = LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.WRAP_CONTENT,
            (28 * density).toInt(),
        ).apply {
            val m = (3 * density).toInt()
            setMargins(m, 0, m, 0)
        }
        background = NanoKeyboardTheme.keyDrawable(
            palette.keySpecialBackground,
            palette.keyBorder,
            5f,
            density,
        )
        setOnClickListener { onClick() }
    }

    fun createQuickIcon(
        context: Context,
        icon: String,
        density: Float,
        palette: NanoKeyboardTheme.Palette,
        onClick: () -> Unit,
    ): View = TextView(context).apply {
        text = icon
        textSize = 14f
        gravity = Gravity.CENTER
        val size = (30 * density).toInt()
        layoutParams = LinearLayout.LayoutParams(size, size).apply {
            leftMargin = (4 * density).toInt()
        }
        setTextColor(palette.textPrimary)
        setOnClickListener { onClick() }
    }
}
