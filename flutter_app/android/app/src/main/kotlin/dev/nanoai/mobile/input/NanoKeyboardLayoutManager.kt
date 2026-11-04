package dev.nanoai.mobile.input

import android.content.Context
import android.view.MotionEvent
import android.view.View
import android.widget.LinearLayout
import android.widget.TextView

/**
 * QUÉ HACE: Administra y conmuta los contenedores visuales de modos del teclado (letras, símbolos, emojis).
 * CÓMO SE CONECTA: Instanciado y coordinado por NanoKeyboardView.
 * POR QUÉ TOMA ESTAS DECISIONES: Desacopla la orquestación visual de los listeners de entrada,
 * garantizando que tanto NanoKeyboardView como este archivo permanezcan < 200 líneas (< 110 líneas).
 */
internal class NanoKeyboardLayoutManager(
    private val context: Context,
    private val density: Float,
    private val palette: NanoKeyboardTheme.Palette,
) {
    private val letterKeyViews = ArrayList<Pair<TextView, KeyModel>>()
    private val enterKeyViews = ArrayList<TextView>()
    private var shiftKeyView: TextView? = null

    lateinit var lettersContainer: LinearLayout
        private set
    lateinit var symbolsContainer: LinearLayout
        private set
    lateinit var moreSymbolsContainer: LinearLayout
        private set
    lateinit var emojiView: NanoEmojiView
        private set

    fun build(
        enterActionLabel: String,
        onKeyPress: (KeyModel) -> Unit,
        onAltSelected: (String) -> Unit,
        onBackspaceTouch: (View, MotionEvent) -> Boolean,
        onSpaceTouch: (View, MotionEvent) -> Boolean,
        onEmojiSelected: (String) -> Unit,
        onBackToLetters: () -> Unit,
        onEmojiErase: () -> Unit,
    ): LinearLayout {
        val keysBox = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            val pad = (3 * density).toInt()
            setPadding(pad, (4 * density).toInt(), pad, (4 * density).toInt())
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            )
        }

        val lRes = NanoKeyboardRowsBuilder.buildModeContainer(
            context, KeyboardMode.LETTERS, density, palette, enterActionLabel,
            onKeyPress, onAltSelected, onBackspaceTouch, onSpaceTouch
        )
        lettersContainer = lRes.container
        letterKeyViews.addAll(lRes.letterKeys)
        enterKeyViews.addAll(lRes.enterKeys)
        shiftKeyView = lRes.shiftKey

        val sRes = NanoKeyboardRowsBuilder.buildModeContainer(
            context, KeyboardMode.SYMBOLS, density, palette, enterActionLabel,
            onKeyPress, onAltSelected, onBackspaceTouch, onSpaceTouch
        )
        symbolsContainer = sRes.container.apply { visibility = View.GONE }
        enterKeyViews.addAll(sRes.enterKeys)

        val mRes = NanoKeyboardRowsBuilder.buildModeContainer(
            context, KeyboardMode.MORE_SYMBOLS, density, palette, enterActionLabel,
            onKeyPress, onAltSelected, onBackspaceTouch, onSpaceTouch
        )
        moreSymbolsContainer = mRes.container.apply { visibility = View.GONE }
        enterKeyViews.addAll(mRes.enterKeys)

        emojiView = NanoEmojiView(
            context, onEmojiSelected, onBackToLetters, onEmojiErase
        ).apply { visibility = View.GONE }

        keysBox.addView(lettersContainer)
        keysBox.addView(symbolsContainer)
        keysBox.addView(moreSymbolsContainer)
        keysBox.addView(emojiView)

        return keysBox
    }

    fun switchMode(mode: KeyboardMode) {
        lettersContainer.visibility = if (mode == KeyboardMode.LETTERS) View.VISIBLE else View.GONE
        symbolsContainer.visibility = if (mode == KeyboardMode.SYMBOLS) View.VISIBLE else View.GONE
        moreSymbolsContainer.visibility = if (mode == KeyboardMode.MORE_SYMBOLS) View.VISIBLE else View.GONE
        emojiView.visibility = if (mode == KeyboardMode.EMOJIS) View.VISIBLE else View.GONE
    }

    fun updateShift(shiftController: NanoShiftController) {
        shiftController.updateViews(letterKeyViews, shiftKeyView)
    }

    fun updateEnterActionLabel(label: String) {
        for (i in 0 until enterKeyViews.size) {
            if (enterKeyViews[i].text != label) enterKeyViews[i].text = label
        }
    }
}
