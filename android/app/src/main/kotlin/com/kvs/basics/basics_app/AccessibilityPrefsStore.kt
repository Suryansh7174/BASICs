package com.kvs.basics.basics_app

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import android.text.TextUtils

/**
 * Narrowly scoped settings & curated allow-list persistence for optional
 * AI-app suggestions. Stores ONLY user preferences and allowed package IDs;
 * NEVER persists draft prompts or suggestion history.
 */
object AccessibilityPrefsStore {
    private const val PREFS_NAME = "basics_accessibility_prefs"
    private const val KEY_CONSENT_GIVEN = "consent_given"
    private const val KEY_ENABLED_PACKAGES = "enabled_packages"
    private const val KEY_PAUSED_UNTIL_MS = "paused_until_ms"
    private const val KEY_PAUSED_INDEFINITELY = "paused_indefinitely"

    /** Inert sentinel ensures Android never dispatches events from all apps. */
    const val INERT_PACKAGE_SENTINEL = "com.kvs.basics.none_selected"

    data class ScopedTargetApp(
        val packageId: String,
        val displayName: String,
        val compatibilityStatus: String,
        val showOnlyIfInstalled: Boolean = false,
    )

    /**
     * Curated targets declared explicitly in AndroidManifest.xml `<queries>`.
     * Official Play Store package IDs are kept conservative and labelled
     * experimental unless empirically verified on real app installs.
     */
    val scopedCatalog: List<ScopedTargetApp> = listOf(
        ScopedTargetApp(
            packageId = "com.kvs.basics.fakeeditor",
            displayName = "BASICs Fake AI Editor (Test App)",
            compatibilityStatus = "Verified local test target",
            showOnlyIfInstalled = true,
        ),
        ScopedTargetApp(
            packageId = "com.openai.chatgpt",
            displayName = "ChatGPT",
            compatibilityStatus = "Experimental — untested on this install",
        ),
        ScopedTargetApp(
            packageId = "com.google.android.apps.bard",
            displayName = "Google Gemini",
            compatibilityStatus = "Experimental — untested on this install",
        ),
        ScopedTargetApp(
            packageId = "com.anthropic.claude",
            displayName = "Claude",
            compatibilityStatus = "Experimental — untested on this install",
        ),
        ScopedTargetApp(
            packageId = "ai.perplexity.app.android",
            displayName = "Perplexity",
            compatibilityStatus = "Experimental — untested on this install",
        ),
    )

    private fun prefs(context: Context) =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun isConsentGiven(context: Context): Boolean =
        prefs(context).getBoolean(KEY_CONSENT_GIVEN, false)

    fun setConsentGiven(context: Context, granted: Boolean) {
        prefs(context).edit().putBoolean(KEY_CONSENT_GIVEN, granted).apply()
    }

    fun getEnabledPackages(context: Context): Set<String> {
        val raw = prefs(context).getStringSet(KEY_ENABLED_PACKAGES, emptySet()) ?: emptySet()
        val knownIds = scopedCatalog.map { it.packageId }.toSet()
        return raw.filter { knownIds.contains(it) }.toSet()
    }

    fun setPackageEnabled(context: Context, packageId: String, enabled: Boolean) {
        if (scopedCatalog.none { it.packageId == packageId }) return
        val next = getEnabledPackages(context).toMutableSet()
        if (enabled) next.add(packageId) else next.remove(packageId)
        prefs(context).edit().putStringSet(KEY_ENABLED_PACKAGES, next).apply()
    }

    fun isPausedIndefinitely(context: Context): Boolean =
        prefs(context).getBoolean(KEY_PAUSED_INDEFINITELY, false)

    fun getPausedUntilMs(context: Context): Long =
        prefs(context).getLong(KEY_PAUSED_UNTIL_MS, 0L)

    fun isPausedNow(context: Context, nowMs: Long = System.currentTimeMillis()): Boolean {
        if (isPausedIndefinitely(context)) return true
        val until = getPausedUntilMs(context)
        return until > nowMs
    }

    fun remainingPauseMinutes(context: Context, nowMs: Long = System.currentTimeMillis()): Int {
        if (isPausedIndefinitely(context)) return -1
        val diff = getPausedUntilMs(context) - nowMs
        if (diff <= 0L) return 0
        return ((diff + 59_999L) / 60_000L).toInt()
    }

    fun pauseForOneHour(context: Context, nowMs: Long = System.currentTimeMillis()) {
        prefs(context).edit()
            .putBoolean(KEY_PAUSED_INDEFINITELY, false)
            .putLong(KEY_PAUSED_UNTIL_MS, nowMs + 3_600_000L)
            .apply()
    }

    fun pauseIndefinitely(context: Context) {
        prefs(context).edit()
            .putBoolean(KEY_PAUSED_INDEFINITELY, true)
            .putLong(KEY_PAUSED_UNTIL_MS, 0L)
            .apply()
    }

    fun resume(context: Context) {
        prefs(context).edit()
            .putBoolean(KEY_PAUSED_INDEFINITELY, false)
            .putLong(KEY_PAUSED_UNTIL_MS, 0L)
            .apply()
    }

    fun clearAll(context: Context) {
        prefs(context).edit().clear().apply()
    }

    fun activeWatchedPackagesOrSentinel(
        context: Context,
        nowMs: Long = System.currentTimeMillis(),
    ): Array<String> {
        if (!isConsentGiven(context) || isPausedNow(context, nowMs)) {
            return arrayOf(INERT_PACKAGE_SENTINEL)
        }
        val selected = getEnabledPackages(context)
        return if (selected.isEmpty()) {
            arrayOf(INERT_PACKAGE_SENTINEL)
        } else {
            selected.toTypedArray()
        }
    }

    fun isServiceEnabledInSystemSettings(context: Context): Boolean {
        val enabled = Settings.Secure.getString(
            context.contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
        ) ?: return false
        val target = ComponentName(context, BasicsAccessibilityService::class.java)
            .flattenToString()
        val splitter = TextUtils.SimpleStringSplitter(':')
        splitter.setString(enabled)
        while (splitter.hasNext()) {
            if (splitter.next().equals(target, ignoreCase = true)) {
                return true
            }
        }
        return false
    }

    /**
     * Checks installation state strictly for packages declared in `<queries>`
     * without scanning arbitrary apps on the phone.
     */
    fun buildCatalogPayload(context: Context): List<Map<String, Any?>> {
        val pm = context.packageManager
        val selected = getEnabledPackages(context)
        val out = mutableListOf<Map<String, Any?>>()

        for (entry in scopedCatalog) {
            var isInstalled = false
            var versionName: String? = null
            try {
                val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    pm.getPackageInfo(
                        entry.packageId,
                        PackageManager.PackageInfoFlags.of(0L)
                    )
                } else {
                    @Suppress("DEPRECATION")
                    pm.getPackageInfo(entry.packageId, 0)
                }
                isInstalled = true
                versionName = info.versionName
            } catch (_: Exception) {
                isInstalled = false
            }

            if (entry.showOnlyIfInstalled && !isInstalled) {
                continue
            }

            out.add(
                mapOf(
                    "packageId" to entry.packageId,
                    "displayName" to entry.displayName,
                    "compatibilityStatus" to entry.compatibilityStatus,
                    "isInstalled" to isInstalled,
                    "installedVersion" to versionName,
                    "isSelected" to selected.contains(entry.packageId),
                )
            )
        }
        return out
    }
}
