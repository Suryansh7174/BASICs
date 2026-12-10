package com.kvs.basics.basics_app

import android.text.InputType

/**
 * Pure filtering rules for accessibility draft extraction.
 * Kept free of Android View/Window dependencies so behavior can be directly
 * unit-tested on JVM alongside Android instrumentation/emulator runs.
 */
object AccessibilityDraftGuard {
    private val sensitiveSubstringPattern = Regex(
        """(password|passcode|passphrase|private[_ -]?key|api[_ -]?key|auth[_ -]?token|totp)""",
        RegexOption.IGNORE_CASE
    )
    private val sensitiveWordPattern = Regex(
        """\b(pin|otp|one[- ]?time\s*(?:code|password|pin)?|cvv|cvc|2fa|secret|bearer)\b""",
        RegexOption.IGNORE_CASE
    )
    private val keyTokenPattern = Regex(
        """\b(sk-[A-Za-z0-9]{12,}|AIza[A-Za-z0-9_-]{12,}|ghp_[A-Za-z0-9]{12,}|xox[baprs]-[A-Za-z0-9-]{10,})\b"""
    )
    private val isolatedAuthCodePattern = Regex("""^\d{4,8}$""")
    private val paymentDigitsPattern = Regex("""^(?:\d[ -]?){13,19}$""")

    fun isPasswordInputType(inputType: Int): Boolean {
        if (inputType == 0) return false
        val klass = inputType and InputType.TYPE_MASK_CLASS
        val variation = inputType and InputType.TYPE_MASK_VARIATION
        return when (klass) {
            InputType.TYPE_CLASS_TEXT ->
                variation == InputType.TYPE_TEXT_VARIATION_PASSWORD ||
                    variation == InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD ||
                    variation == InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD
            InputType.TYPE_CLASS_NUMBER ->
                variation == InputType.TYPE_NUMBER_VARIATION_PASSWORD
            else -> false
        }
    }

    fun looksSensitiveText(raw: String): Boolean {
        val text = raw.trim()
        if (text.isEmpty()) return false
        if (isolatedAuthCodePattern.matches(text)) return true
        if (paymentDigitsPattern.matches(text)) return true
        if (keyTokenPattern.containsMatchIn(text)) return true
        if (sensitiveSubstringPattern.containsMatchIn(text)) return true
        if (sensitiveWordPattern.containsMatchIn(text)) return true
        return false
    }

    /**
     * Returns trimmed text if and only if all package, consent, pause, focus,
     * password-flag, inputType, length, and secret heuristics pass.
     */
    fun extractSafeDraft(
        packageName: String?,
        allowList: Set<String>,
        consentGiven: Boolean,
        isPaused: Boolean,
        isEditable: Boolean,
        isFocused: Boolean,
        isPasswordNode: Boolean,
        inputType: Int,
        rawText: String?,
    ): String? {
        if (!consentGiven || isPaused) return null
        if (packageName.isNullOrBlank() || !allowList.contains(packageName)) return null
        if (!isEditable || !isFocused || isPasswordNode) return null
        if (isPasswordInputType(inputType)) return null

        val trimmed = rawText?.trim() ?: return null
        if (trimmed.length < 2 || trimmed.length > 1200) return null
        if (looksSensitiveText(trimmed)) return null
        return trimmed
    }
}
