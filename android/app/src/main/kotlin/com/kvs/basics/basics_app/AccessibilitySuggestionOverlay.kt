package com.kvs.basics.basics_app

import android.content.Context
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

/**
 * Small, non-blocking TYPE_ACCESSIBILITY_OVERLAY banner owned by
 * BasicsAccessibilityService. Clearly branded as BASICs, positioned safely near
 * the top edge below system bars (never blocking bottom chat Send buttons), and
 * never displays user prompt text.
 */
class AccessibilitySuggestionOverlay(
    private val context: Context,
    private val windowManager: WindowManager,
    private val onAnswerWithBasics: () -> Unit,
    private val onContinueInApp: () -> Unit,
    private val onDismiss: () -> Unit,
) {
    private var rootView: View? = null

    fun isShowing(): Boolean = rootView != null

    fun show(routeLabel: String) {
        hide()

        val dark = (context.resources.configuration.uiMode and
            Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES

        val bgColor = if (dark) Color.parseColor("#20362B") else Color.parseColor("#FAF6EB")
        val borderColor = if (dark) Color.parseColor("#476C58") else Color.parseColor("#2A4638")
        val titleColor = if (dark) Color.parseColor("#F2EBD8") else Color.parseColor("#2A4638")
        val bodyColor = if (dark) Color.parseColor("#D8D0BB") else Color.parseColor("#3A5748")
        val primaryBtnBg = if (dark) Color.parseColor("#F2EBD8") else Color.parseColor("#2A4638")
        val primaryBtnFg = if (dark) Color.parseColor("#182920") else Color.parseColor("#F2EBD8")
        val subtleBtnBg = if (dark) Color.parseColor("#2A4638") else Color.parseColor("#E7DFCB")

        val container = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(14), dp(12), dp(14), dp(12))
            background = GradientDrawable().apply {
                setColor(bgColor)
                cornerRadius = dp(12).toFloat()
                setStroke(dp(2), borderColor)
            }
            elevation = dp(6).toFloat()
        }

        val headerRow = LinearLayout(context).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }

        val titleView = TextView(context).apply {
            text = "BASICs can try this locally"
            setTextColor(titleColor)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = Typeface.DEFAULT_BOLD
            layoutParams = LinearLayout.LayoutParams(
                0,
                LinearLayout.LayoutParams.WRAP_CONTENT,
                1f
            )
        }

        val routePill = TextView(context).apply {
            text = routeLabel
            setTextColor(titleColor)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
            typeface = Typeface.DEFAULT_BOLD
            setPadding(dp(8), dp(3), dp(8), dp(3))
            background = GradientDrawable().apply {
                setColor(subtleBtnBg)
                cornerRadius = dp(6).toFloat()
            }
        }

        headerRow.addView(titleView)
        headerRow.addView(routePill)
        container.addView(headerRow)

        val subtitleView = TextView(context).apply {
            text = "BASICs may be able to answer this on your phone."
            setTextColor(bodyColor)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            setPadding(0, dp(4), 0, dp(10))
        }
        container.addView(subtitleView)

        val primaryBtn = buildActionButton(
            label = "Answer with BASICs",
            bgColor = primaryBtnBg,
            fgColor = primaryBtnFg,
            strokeColor = primaryBtnBg
        ) { onAnswerWithBasics() }

        container.addView(
            primaryBtn,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { bottomMargin = dp(6) }
        )

        val secondaryRow = LinearLayout(context).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }

        val continueBtn = buildActionButton(
            label = "Continue in this app",
            bgColor = Color.TRANSPARENT,
            fgColor = titleColor,
            strokeColor = borderColor
        ) { onContinueInApp() }

        val dismissBtn = buildActionButton(
            label = "Dismiss",
            bgColor = Color.TRANSPARENT,
            fgColor = bodyColor,
            strokeColor = borderColor
        ) { onDismiss() }

        secondaryRow.addView(
            continueBtn,
            LinearLayout.LayoutParams(
                0,
                LinearLayout.LayoutParams.WRAP_CONTENT,
                1.3f
            ).apply { marginEnd = dp(6) }
        )
        secondaryRow.addView(
            dismissBtn,
            LinearLayout.LayoutParams(
                0,
                LinearLayout.LayoutParams.WRAP_CONTENT,
                0.7f
            )
        )
        container.addView(secondaryRow)

        val displayWidth = context.resources.displayMetrics.widthPixels
        val maxPanelWidth = (displayWidth - dp(24)).coerceAtMost(dp(440))
        val statusBarRes = context.resources.getIdentifier("status_bar_height", "dimen", "android")
        val statusBarPx = if (statusBarRes > 0) {
            context.resources.getDimensionPixelSize(statusBarRes)
        } else {
            dp(28)
        }

        val lp = WindowManager.LayoutParams(
            maxPanelWidth,
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
            y = statusBarPx + dp(10)
        }

        try {
            windowManager.addView(container, lp)
            rootView = container
        } catch (_: Exception) {
            // Safe fallback: if OEM/window state blocks overlay, skip showing suggestion.
            rootView = null
        }
    }

    fun hide() {
        val current = rootView ?: return
        rootView = null
        try {
            windowManager.removeViewImmediate(current)
        } catch (_: Exception) {
            // View already detached cleanly.
        }
    }

    private fun buildActionButton(
        label: String,
        bgColor: Int,
        fgColor: Int,
        strokeColor: Int,
        onClick: () -> Unit,
    ): Button {
        return Button(context).apply {
            text = label
            isAllCaps = false
            setTextColor(fgColor)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
            minHeight = dp(48)
            minimumHeight = dp(48)
            minWidth = dp(48)
            setPadding(dp(10), dp(6), dp(10), dp(6))
            background = GradientDrawable().apply {
                setColor(bgColor)
                cornerRadius = dp(8).toFloat()
                setStroke(dp(1), strokeColor)
            }
            setOnClickListener { onClick() }
        }
    }

    private fun dp(value: Int): Int {
        return TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            value.toFloat(),
            context.resources.displayMetrics
        ).toInt()
    }
}
