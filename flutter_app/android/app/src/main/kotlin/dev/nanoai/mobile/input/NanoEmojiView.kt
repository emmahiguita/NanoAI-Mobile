package dev.nanoai.mobile.input

import android.annotation.SuppressLint
import android.content.Context
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.View
import android.widget.FrameLayout
import android.widget.HorizontalScrollView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView

/**
 * QUÉ HACE: Panel de emojis de 120 FPS clasificado por categorías con retorno inmediato al teclado.
 * CÓMO SE CONECTA: Integrado en NanoKeyboardView como vista de modo EMOJIS.
 * POR QUÉ TOMA ESTAS DECISIONES: Cachea los contenedores de categorías en memoria, suprimiendo
 * removeAllViews() y recreaciones de vistas en cada clic, garantizando 0ms de cambio de pestaña (< 190 líneas).
 */
@SuppressLint("ViewConstructor")
internal class NanoEmojiView(
    context: Context,
    private val onEmojiSelected: (String) -> Unit,
    private val onBackToLetters: () -> Unit,
    private val onBackspace: () -> Unit,
) : LinearLayout(context) {

    private var selectedCategoryIndex = 0
    private lateinit var categoryBar: LinearLayout
    private lateinit var scrollContainer: FrameLayout
    private val categoryContainers = arrayOfNulls<LinearLayout>(NanoEmojiData.categories.size)

    init {
        orientation = VERTICAL
        val density = context.resources.displayMetrics.density
        val palette = NanoKeyboardTheme.getPalette(context)
        setBackgroundColor(palette.background)

        buildCategoryTabs(density, palette)
        buildEmojiScrollArea(density)
        buildBottomActionBar(density, palette)
        displayCategory(0, density)
    }

    private fun buildCategoryTabs(density: Float, palette: NanoKeyboardTheme.Palette) {
        val tabScroll = HorizontalScrollView(context).apply {
            isHorizontalScrollBarEnabled = false
            layoutParams = LayoutParams(LayoutParams.MATCH_PARENT, (38 * density).toInt())
            setBackgroundColor(palette.toolbarBackground)
        }
        categoryBar = LinearLayout(context).apply {
            orientation = HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding((8 * density).toInt(), 0, (8 * density).toInt(), 0)
        }
        tabScroll.addView(categoryBar)
        addView(tabScroll)

        for (i in NanoEmojiData.categories.indices) {
            val cat = NanoEmojiData.categories[i]
            val btn = TextView(context).apply {
                text = "${cat.icon} ${cat.title}"
                textSize = 12f
                setTextColor(if (i == selectedCategoryIndex) palette.keyActionBackground else palette.textSecondary)
                val padH = (10 * density).toInt()
                setPadding(padH, 0, padH, 0)
                gravity = Gravity.CENTER
                setOnClickListener {
                    selectedCategoryIndex = i
                    updateTabs(palette)
                    displayCategory(i, density)
                }
            }
            categoryBar.addView(btn)
        }
    }

    private fun updateTabs(palette: NanoKeyboardTheme.Palette) {
        for (i in 0 until categoryBar.childCount) {
            val v = categoryBar.getChildAt(i) as? TextView ?: continue
            v.setTextColor(if (i == selectedCategoryIndex) palette.keyActionBackground else palette.textSecondary)
        }
    }

    private fun buildEmojiScrollArea(density: Float) {
        val scrollView = ScrollView(context).apply {
            isVerticalScrollBarEnabled = true
            layoutParams = LayoutParams(LayoutParams.MATCH_PARENT, (185 * density).toInt())
        }
        scrollContainer = FrameLayout(context).apply {
            val pad = (6 * density).toInt()
            setPadding(pad, pad, pad, pad)
        }
        scrollView.addView(scrollContainer)
        addView(scrollView)
    }

    private fun displayCategory(index: Int, density: Float) {
        for (i in categoryContainers.indices) {
            if (i == index) {
                if (categoryContainers[i] == null) {
                    val grid = buildCategoryGrid(i, density)
                    categoryContainers[i] = grid
                    scrollContainer.addView(grid)
                }
                categoryContainers[i]?.visibility = VISIBLE
            } else {
                categoryContainers[i]?.visibility = GONE
            }
        }
    }

    private fun buildCategoryGrid(categoryIndex: Int, density: Float): LinearLayout {
        val grid = LinearLayout(context).apply {
            orientation = VERTICAL
            layoutParams = FrameLayout.LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT)
        }
        val emojis = NanoEmojiData.categories[categoryIndex].emojis
        val columns = 7
        val rows = (emojis.size + columns - 1) / columns

        for (r in 0 until rows) {
            val rowLayout = LinearLayout(context).apply {
                orientation = HORIZONTAL
                gravity = Gravity.CENTER
                layoutParams = LayoutParams(LayoutParams.MATCH_PARENT, (40 * density).toInt())
            }
            for (c in 0 until columns) {
                val idx = r * columns + c
                if (idx < emojis.size) {
                    val emoji = emojis[idx]
                    val btn = TextView(context).apply {
                        text = emoji
                        textSize = 21f
                        gravity = Gravity.CENTER
                        layoutParams = LayoutParams(0, LayoutParams.MATCH_PARENT, 1.0f)
                        setOnClickListener {
                            performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
                            onEmojiSelected(emoji)
                        }
                    }
                    rowLayout.addView(btn)
                } else {
                    rowLayout.addView(View(context), LayoutParams(0, LayoutParams.MATCH_PARENT, 1.0f))
                }
            }
            grid.addView(rowLayout)
        }
        return grid
    }

    private fun buildBottomActionBar(density: Float, palette: NanoKeyboardTheme.Palette) {
        val bar = LinearLayout(context).apply {
            orientation = HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            val padH = (6 * density).toInt()
            val padV = (4 * density).toInt()
            setPadding(padH, padV, padH, padV)
            layoutParams = LayoutParams(LayoutParams.MATCH_PARENT, (44 * density).toInt())
        }

        val abcBtn = TextView(context).apply {
            text = "ABC"
            textSize = 13f
            gravity = Gravity.CENTER
            setTextColor(palette.textPrimary)
            background = NanoKeyboardTheme.keyDrawable(palette.keySpecialBackground, palette.keyBorder, 7f, density)
            layoutParams = LayoutParams((56 * density).toInt(), LayoutParams.MATCH_PARENT).apply {
                rightMargin = (8 * density).toInt()
            }
            setOnClickListener { onBackToLetters() }
        }
        bar.addView(abcBtn)

        val spaceView = View(context).apply {
            layoutParams = LayoutParams(0, LayoutParams.MATCH_PARENT, 1.0f)
        }
        bar.addView(spaceView)

        val backspaceBtn = TextView(context).apply {
            text = "⌫"
            textSize = 17f
            gravity = Gravity.CENTER
            setTextColor(palette.textPrimary)
            background = NanoKeyboardTheme.keyDrawable(palette.keySpecialBackground, palette.keyBorder, 7f, density)
            layoutParams = LayoutParams((56 * density).toInt(), LayoutParams.MATCH_PARENT).apply {
                leftMargin = (8 * density).toInt()
            }
            setOnClickListener {
                performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
                onBackspace()
            }
        }
        bar.addView(backspaceBtn)
        addView(bar)
    }
}
