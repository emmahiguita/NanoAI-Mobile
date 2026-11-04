package dev.nanoai.mobile.input

import android.annotation.SuppressLint
import android.content.Context
import android.view.View
import android.widget.LinearLayout

/**
 * QUÉ HACE: Vista orquestadora de Nano Keyboard optimizada para 100% de rapidez (120 FPS).
 * CÓMO SE CONECTA: Vincula las filas de teclas, toolbar y gestores de entrada con NanoInputMethodService.
 * POR QUÉ TOMA ESTAS DECISIONES: Usa NanoTypingBuffer en memoria, trackpad en espacio (NanoSpaceScrubber),
 * borrado swipe-left de palabra y auto-capitalización al inicio de frases (< 160 líneas).
 */
@SuppressLint("ViewConstructor")
internal class NanoKeyboardView(
    context: Context,
    private val service: NanoInputMethodService,
) : LinearLayout(context) {

    private val shiftController = NanoShiftController()
    private val typingBuffer = NanoTypingBuffer()
    private var currentMode = KeyboardMode.LETTERS
    private val density = context.resources.displayMetrics.density
    private val palette = NanoKeyboardTheme.getPalette(context)

    private val layoutManager = NanoKeyboardLayoutManager(context, density, palette)

    private val spaceScrubber = NanoSpaceScrubber(
        density = density,
        onSpacePress = { handleSpace() },
        onMoveCursor = { dir -> NanoInputConnectionHelper.moveCursor(service.currentInputConnection, dir) },
    )

    private val backspaceHandler = NanoBackspaceHandler(
        density = density,
        onEraseChar = {
            service.erase()
            typingBuffer.onBackspace()
            toolbar.updateSuggestions(emptyList())
        },
        onEraseWord = {
            NanoInputConnectionHelper.deleteWordBeforeCursor(service.currentInputConnection)
            typingBuffer.clear()
            updateSuggestionsForBuffer()
        },
        onUpdate = { updateSuggestionsForBuffer() },
    )

    private lateinit var toolbar: NanoKeyboardToolbar

    init {
        orientation = VERTICAL
        setBackgroundColor(palette.background)

        toolbar = NanoKeyboardToolbar(
            context, service, { handleSuggestion(it) },
            { service.startVoiceInput() }, { service.executeNanoAction(it) }
        )
        addView(toolbar)
        addView(View(context).apply {
            setBackgroundColor(palette.dividerColor)
            layoutParams = LayoutParams(LayoutParams.MATCH_PARENT, (0.8f * density).toInt().coerceAtLeast(1))
        })

        val keysBox = layoutManager.build(
            enterActionLabel = service.getEnterActionLabel(),
            onKeyPress = { handleKey(it) },
            onAltSelected = { typeAlt(it) },
            onBackspaceTouch = { v, e -> backspaceHandler.onTouch(v, e) },
            onSpaceTouch = { v, e -> spaceScrubber.onTouch(v, e) },
            onEmojiSelected = { service.type(it) },
            onBackToLetters = { switchMode(KeyboardMode.LETTERS) },
            onEmojiErase = { service.erase() }
        )
        addView(keysBox)
        setPadding(0, 0, 0, (8 * density).toInt())
    }

    private fun switchMode(newMode: KeyboardMode) {
        currentMode = newMode
        resetTypingState()
        layoutManager.switchMode(newMode)
    }

    private fun handleKey(model: KeyModel) {
        when (model.type) {
            KeyType.CHARACTER -> {
                val char = if (shiftController.isUppercaseActive) model.shiftedText else model.primaryText
                service.type(char)
                if (shiftController.onCharacterTyped()) layoutManager.updateShift(shiftController)
                typingBuffer.onCharacter(char)
                updateSuggestionsForBuffer()
            }
            KeyType.SHIFT -> {
                shiftController.toggleShift()
                layoutManager.updateShift(shiftController)
            }
            KeyType.SPACE -> handleSpace()
            KeyType.ENTER -> {
                typingBuffer.clear()
                service.performEnterAction()
                if (shiftController.setAutoShift(true)) layoutManager.updateShift(shiftController)
            }
            KeyType.MODE_TOGGLE -> switchMode(if (currentMode == KeyboardMode.LETTERS) KeyboardMode.SYMBOLS else KeyboardMode.LETTERS)
            KeyType.SECONDARY_MODE_TOGGLE -> switchMode(if (currentMode == KeyboardMode.SYMBOLS) KeyboardMode.MORE_SYMBOLS else KeyboardMode.SYMBOLS)
            KeyType.EMOJI -> switchMode(KeyboardMode.EMOJIS)
            KeyType.SWITCH_KEYBOARD -> service.chooseKeyboard()
            KeyType.PASTE -> service.pasteClipboard()
            KeyType.OWL_ACTION -> service.onOwlToolbarClicked()
            KeyType.BACKSPACE -> {
                service.erase()
                typingBuffer.onBackspace()
                updateSuggestionsForBuffer()
            }
        }
    }

    private fun handleSpace() {
        if (typingBuffer.onSpace()) {
            service.erase()
            service.type(". ")
            if (shiftController.setAutoShift(true)) layoutManager.updateShift(shiftController)
        } else {
            service.type(" ")
        }
        toolbar.updateSuggestions(emptyList())
    }

    private fun typeAlt(char: String) {
        service.type(char)
        typingBuffer.onCharacter(char)
        updateSuggestionsForBuffer()
    }

    private fun updateSuggestionsForBuffer() {
        val word = typingBuffer.word
        val list = if (word.length >= 2) NanoDictionaryEngine.getSuggestions(word) else emptyList()
        toolbar.updateSuggestions(list)
    }

    private fun handleSuggestion(word: String) {
        NanoInputConnectionHelper.replaceCurrentWord(service.currentInputConnection, word)
        resetTypingState()
    }

    fun updateEnterActionLabel() {
        layoutManager.updateEnterActionLabel(service.getEnterActionLabel())
    }

    fun resetTypingState() {
        typingBuffer.clear()
        toolbar.updateSuggestions(emptyList())
        updateEnterActionLabel()
        NanoKeyPopup.dismiss()
        if (shiftController.setAutoShift(true)) {
            layoutManager.updateShift(shiftController)
        }
    }

    override fun onDetachedFromWindow() {
        backspaceHandler.dispose()
        resetTypingState()
        super.onDetachedFromWindow()
    }

    companion object {
        fun create(service: NanoInputMethodService): View = NanoKeyboardView(service, service)
    }
}
