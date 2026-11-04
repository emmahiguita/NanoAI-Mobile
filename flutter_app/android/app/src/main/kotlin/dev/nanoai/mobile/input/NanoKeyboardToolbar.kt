package dev.nanoai.mobile.input

import android.content.Context
import android.graphics.Typeface
import android.view.Gravity
import android.view.View
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import dev.nanoai.mobile.R

/**
 * QUÉ HACE: Barra superior inteligente con Búho Nano, predicciones en tiempo real y herramientas.
 * CÓMO SE CONECTA: Integrada en NanoKeyboardView; vincula las acciones de voz, IA y sugerencias.
 * POR QUÉ TOMA ESTAS DECISIONES: Preasigna en memoria los tres modos (Sugerencias, Herramientas,
 * Nano Local) para alternar por visibilidad sin invocar removeAllViews() ni crear basura GC (< 180 líneas).
 */
internal class NanoKeyboardToolbar(
    context: Context,
    private val service: NanoInputMethodService,
    private val onSuggestionSelected: (String) -> Unit,
    private val onVoiceRequested: () -> Unit,
    private val onNanoActionRequested: (NanoLocalAssistant.Action) -> Unit,
) : LinearLayout(context) {

    enum class BarMode { SUGGESTIONS, TOOLS, NANO_LOCAL }

    private var currentMode = BarMode.SUGGESTIONS
    private lateinit var centerContainer: LinearLayout
    private lateinit var suggestionsContainer: LinearLayout
    private lateinit var toolsContainer: LinearLayout
    private lateinit var nanoLocalContainer: LinearLayout
    private lateinit var statusView: TextView
    private val suggestionPills = ArrayList<TextView>(3)
    private lateinit var owlFaceView: ImageView

    init {
        orientation = HORIZONTAL
        gravity = Gravity.CENTER_VERTICAL
        val density = context.resources.displayMetrics.density
        val padH = (8 * density).toInt()
        setPadding(padH, 0, padH, 0)
        val palette = NanoKeyboardTheme.getPalette(context)
        setBackgroundColor(palette.toolbarBackground)
        buildViews(density, palette)
    }

    private fun buildViews(density: Float, palette: NanoKeyboardTheme.Palette) {

        // 1. Rostro oficial del Búho Nano
        val owlSize = (28 * density).toInt()
        owlFaceView = ImageView(context).apply {
            setImageResource(R.drawable.nano_owl_idle)
            layoutParams = LayoutParams(owlSize, owlSize).apply { rightMargin = (8 * density).toInt() }
            contentDescription = "Asistente Nano Local"
            setOnClickListener {
                switchBarMode(if (currentMode == BarMode.NANO_LOCAL) BarMode.SUGGESTIONS else BarMode.NANO_LOCAL)
            }
        }
        addView(owlFaceView)

        // 2. Contenedor central persistente
        centerContainer = LinearLayout(context).apply {
            orientation = HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            layoutParams = LayoutParams(0, LayoutParams.MATCH_PARENT, 1.0f)
        }
        addView(centerContainer)

        buildSuggestionsBar(density, palette)
        buildToolsBar(density, palette)
        buildNanoLocalBar(density, palette)

        centerContainer.addView(suggestionsContainer)
        centerContainer.addView(toolsContainer)
        centerContainer.addView(nanoLocalContainer)

        // 3. Botones rápidos de la derecha: Micrófono y Menú de herramientas
        addView(createQuickIcon("🎤", density, palette) { onVoiceRequested() })
        addView(createQuickIcon("⋮", density, palette) {
            switchBarMode(if (currentMode == BarMode.TOOLS) BarMode.SUGGESTIONS else BarMode.TOOLS)
        })
    }

    private fun buildSuggestionsBar(density: Float, palette: NanoKeyboardTheme.Palette) {
        suggestionsContainer = LinearLayout(context).apply {
            orientation = HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            layoutParams = LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT)
        }
        statusView = TextView(context).apply {
            text = "Nano AI"
            textSize = 12f
            setTextColor(palette.textSecondary)
            typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
            gravity = Gravity.CENTER_VERTICAL
        }
        suggestionsContainer.addView(statusView)

        for (i in 0 until 3) {
            val pill = TextView(context).apply {
                textSize = 13.5f
                setTextColor(palette.textPrimary)
                gravity = Gravity.CENTER
                visibility = GONE
                layoutParams = LayoutParams(0, (30 * density).toInt(), 1.0f).apply {
                    val m = (3 * density).toInt()
                    setMargins(m, 0, m, 0)
                }
                background = NanoKeyboardTheme.keyDrawable(palette.keyBackground, palette.keyBorder, 6f, density)
            }
            suggestionPills.add(pill)
            suggestionsContainer.addView(pill)
        }
    }

    private fun buildToolsBar(density: Float, palette: NanoKeyboardTheme.Palette) {
        toolsContainer = LinearLayout(context).apply {
            orientation = HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            visibility = GONE
            layoutParams = LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT)
            addView(createPill("📋 Pegar", density, palette) { service.pasteClipboard() })
            addView(createPill("⌨️ Teclados", density, palette) { service.chooseKeyboard() })
            addView(createPill("⚙️ Ajustes", density, palette) { NanoInputStatus.openKeyboardSettings(context) })
        }
    }

    /** Acciones en una fila desplazable para conservar el ancho del teclado. */
    private fun buildNanoLocalBar(density: Float, palette: NanoKeyboardTheme.Palette) {
        val actions = listOf(
            "Redactar" to NanoLocalAssistant.Action.DRAFT,
            "Ortografía" to NanoLocalAssistant.Action.CORRECT,
            "Mejorar" to NanoLocalAssistant.Action.IMPROVE,
            "Resumir" to NanoLocalAssistant.Action.SUMMARIZE,
        )
        nanoLocalContainer = LinearLayout(context).apply {
            orientation = HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            visibility = GONE
            layoutParams = LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT)
            addView(android.widget.HorizontalScrollView(context).apply {
                isHorizontalScrollBarEnabled = false
                layoutParams = LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT)
                addView(LinearLayout(context).apply {
                    orientation = HORIZONTAL
                    gravity = Gravity.CENTER_VERTICAL
                    for ((label, action) in actions) {
                        addView(createPill(label, density, palette) { onNanoActionRequested(action) })
                    }
                })
            })
        }
    }

    private fun switchBarMode(newMode: BarMode) {
        currentMode = newMode
        suggestionsContainer.visibility = if (newMode == BarMode.SUGGESTIONS) VISIBLE else GONE
        toolsContainer.visibility = if (newMode == BarMode.TOOLS) VISIBLE else GONE
        nanoLocalContainer.visibility = if (newMode == BarMode.NANO_LOCAL) VISIBLE else GONE
    }

    fun updateSuggestions(newSuggestions: List<String>) {
        if (currentMode != BarMode.SUGGESTIONS) return

        if (newSuggestions.isEmpty()) {
            statusView.visibility = VISIBLE
            for (i in 0 until 3) suggestionPills[i].visibility = GONE
        } else {
            statusView.visibility = GONE
            for (i in 0 until 3) {
                if (i < newSuggestions.size) {
                    val word = newSuggestions[i]
                    suggestionPills[i].text = word
                    suggestionPills[i].setOnClickListener { onSuggestionSelected(word) }
                    suggestionPills[i].visibility = VISIBLE
                } else {
                    suggestionPills[i].visibility = GONE
                }
            }
        }
    }

    private fun createPill(label: String, density: Float, palette: NanoKeyboardTheme.Palette, onClick: () -> Unit): View =
        TextView(context).apply {
            text = label
            textSize = 11.5f
            setTextColor(palette.textPrimary)
            gravity = Gravity.CENTER
            val padH = (6 * density).toInt()
            setPadding(padH, 0, padH, 0)
            layoutParams = LayoutParams(LayoutParams.WRAP_CONTENT, (28 * density).toInt()).apply {
                val m = (3 * density).toInt()
                setMargins(m, 0, m, 0)
            }
            background = NanoKeyboardTheme.keyDrawable(palette.keySpecialBackground, palette.keyBorder, 5f, density)
            setOnClickListener { onClick() }
        }

    private fun createQuickIcon(icon: String, density: Float, palette: NanoKeyboardTheme.Palette, onClick: () -> Unit): View =
        TextView(context).apply {
            text = icon
            textSize = 14f
            gravity = Gravity.CENTER
            val size = (30 * density).toInt()
            layoutParams = LayoutParams(size, size).apply { leftMargin = (4 * density).toInt() }
            setTextColor(palette.textPrimary)
            setOnClickListener { onClick() }
        }
}
