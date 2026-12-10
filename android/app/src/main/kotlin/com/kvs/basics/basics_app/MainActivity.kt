package com.kvs.basics.basics_app

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.provider.AlarmClock
import android.provider.CalendarContract
import android.provider.Settings
import androidx.core.app.ActivityCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        const val INTENT_CHANNEL = "com.kvs.basics/intents"
        const val ACCESSIBILITY_CHANNEL = "com.kvs.basics/accessibility"
        const val CHIPSET_CHANNEL = "com.kvs.basics/chipset"
        const val LIVE_WEB_CHANNEL = "com.kvs.basics/live_web"
        const val EXTRA_HANDOFF_SOURCE = "basics_handoff_source"
        const val EXTRA_OPEN_ROUTE = "basics_open_route"
        const val ROUTE_ACCESSIBILITY_SETTINGS = "accessibility_settings"
        private const val REQ_POST_NOTIFICATIONS = 9104
        private const val REQ_PICK_LITERTLM = 9105
    }

    private var intentChannel: MethodChannel? = null
    private var chipsetChannel: MethodChannel? = null
    private var pendingIncoming: Map<String, Any>? = null
    private var pendingOpenRoute: String? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingImportResult: MethodChannel.Result? = null

    private val modelManager: ModelManager by lazy {
        ModelManager(applicationContext) { event ->
            chipsetChannel?.invokeMethod("onChipsetEvent", event)
        }
    }
    private val liteRtManager: LiteRtInferenceManager by lazy {
        LiteRtInferenceManager(applicationContext) { event ->
            chipsetChannel?.invokeMethod("onChipsetEvent", event)
        }
    }
    private val liveWebManager: LiveWebManager by lazy {
        LiveWebManager(applicationContext)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleIncomingIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val payload = extractIncomingPayload(intent)
        if (payload != null) {
            pendingIncoming = payload
            intentChannel?.invokeMethod("onIncomingText", payload)
        }
        val route = intent.getStringExtra(EXTRA_OPEN_ROUTE)
        if (!route.isNullOrBlank()) {
            pendingOpenRoute = route
            intentChannel?.invokeMethod("onOpenRoute", route)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        VaultCryptoStore.registerChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            applicationContext
        )

        val intents = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, INTENT_CHANNEL)
        intentChannel = intents
        intents.setMethodCallHandler { call, result ->
            when (call.method) {
                "consumeInitialIntent" -> {
                    val payload = pendingIncoming
                    pendingIncoming = null
                    result.success(payload)
                }
                "consumeInitialRoute" -> {
                    val route = pendingOpenRoute
                    pendingOpenRoute = null
                    result.success(route)
                }
                "returnProcessTextResult" -> {
                    val text = call.argument<String>("text")
                    if (text == null) {
                        result.error("INVALID_ARG", "Missing text", null)
                    } else {
                        val res = Intent().apply {
                            putExtra(Intent.EXTRA_PROCESS_TEXT, text)
                        }
                        setResult(Activity.RESULT_OK, res)
                        result.success(true)
                        finish()
                    }
                }
                "shareTextExternally" -> {
                    val text = call.argument<String>("text")
                    if (text == null) {
                        result.error("INVALID_ARG", "Missing text", null)
                    } else {
                        val sendIntent = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, text)
                        }
                        val chooser = Intent.createChooser(sendIntent, "Send query using another app")
                        startActivity(chooser)
                        result.success(true)
                    }
                }
                "executeDeviceAction" -> {
                    val type = call.argument<String>("type") ?: ""
                    val title = call.argument<String>("title") ?: "BASICs"
                    try {
                        when (type) {
                            "set_timer" -> {
                                val secs = call.argument<Int>("seconds") ?: 60
                                val i = Intent(AlarmClock.ACTION_SET_TIMER).apply {
                                    putExtra(AlarmClock.EXTRA_LENGTH, secs)
                                    putExtra(AlarmClock.EXTRA_MESSAGE, title)
                                    putExtra(AlarmClock.EXTRA_SKIP_UI, false)
                                }
                                startActivity(i)
                                result.success(mapOf("ok" to true, "message" to "Opened Android Clock for timer."))
                            }
                            "set_alarm" -> {
                                val hour = call.argument<Int>("hour") ?: 7
                                val minute = call.argument<Int>("minute") ?: 0
                                val i = Intent(AlarmClock.ACTION_SET_ALARM).apply {
                                    putExtra(AlarmClock.EXTRA_HOUR, hour)
                                    putExtra(AlarmClock.EXTRA_MINUTES, minute)
                                    putExtra(AlarmClock.EXTRA_MESSAGE, title)
                                    putExtra(AlarmClock.EXTRA_SKIP_UI, false)
                                }
                                startActivity(i)
                                result.success(mapOf("ok" to true, "message" to "Opened Android Clock for alarm."))
                            }
                            "create_calendar_event" -> {
                                val i = Intent(Intent.ACTION_INSERT).apply {
                                    data = CalendarContract.Events.CONTENT_URI
                                    putExtra(CalendarContract.Events.TITLE, title)
                                }
                                startActivity(i)
                                result.success(mapOf("ok" to true, "message" to "Opened Calendar to review event."))
                            }
                            else -> result.success(mapOf("ok" to false, "message" to "Unsupported device action."))
                        }
                    } catch (e: Exception) {
                        result.success(mapOf("ok" to false, "message" to (e.message ?: "No Clock or Calendar app installed to handle this action.")))
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ACCESSIBILITY_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getAccessibilityState" -> result.success(buildStateMap())
                    "grantConsentAndPrepareNotifications" -> {
                        AccessibilityPrefsStore.setConsentGiven(this, true)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                            !AccessibilityNotificationHelper.hasNotificationPermission(this)
                        ) {
                            pendingPermissionResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                REQ_POST_NOTIFICATIONS
                            )
                        } else {
                            BasicsAccessibilityService.refreshIfRunning(this)
                            result.success(buildStateMap())
                        }
                    }
                    "openAndroidAccessibilitySettings" -> {
                        if (!AccessibilityPrefsStore.isConsentGiven(this)) {
                            result.error(
                                "CONSENT_REQUIRED",
                                "Affirmative consent must be recorded before opening settings.",
                                null
                            )
                        } else {
                            val settingsIntent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(settingsIntent)
                            result.success(true)
                        }
                    }
                    "openTurnOffInSettings" -> {
                        val settingsIntent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(settingsIntent)
                        result.success(true)
                    }
                    "setPackageEnabled" -> {
                        val pkg = call.argument<String>("packageId")
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        if (pkg.isNullOrBlank()) {
                            result.error("INVALID_ARG", "Missing packageId", null)
                        } else {
                            AccessibilityPrefsStore.setPackageEnabled(this, pkg, enabled)
                            BasicsAccessibilityService.refreshIfRunning(this)
                            result.success(buildStateMap())
                        }
                    }
                    "pauseForOneHour" -> {
                        AccessibilityPrefsStore.pauseForOneHour(this)
                        BasicsAccessibilityService.refreshIfRunning(this)
                        result.success(buildStateMap())
                    }
                    "pauseIndefinitely" -> {
                        AccessibilityPrefsStore.pauseIndefinitely(this)
                        BasicsAccessibilityService.refreshIfRunning(this)
                        result.success(buildStateMap())
                    }
                    "resumeSuggestions" -> {
                        AccessibilityPrefsStore.resume(this)
                        BasicsAccessibilityService.refreshIfRunning(this)
                        result.success(buildStateMap())
                    }
                    else -> result.notImplemented()
                }
            }

        val chipset = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHIPSET_CHANNEL)
        chipsetChannel = chipset
        modelManager.ensureBundledDefaultInstalled()
        chipset.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getChipsetProfile" -> {
                        result.success(ChipsetProfiler.inspect(this).toMap())
                    }
                    "getModelCatalog" -> {
                        result.success(
                            modelManager.getCatalogPayload(
                                liteRtManager.currentLoadedModelId(),
                                liteRtManager.currentLoadedBackend(),
                            )
                        )
                    }
                    "restoreBundledModel" -> {
                        result.success(modelManager.restoreBundledModel())
                    }
                    "downloadModel" -> {
                        val modelId = call.argument<String>("modelId")
                        if (modelId.isNullOrBlank()) {
                            result.error("INVALID_ARG", "Missing modelId", null)
                        } else {
                            modelManager.startDownload(modelId)
                            result.success(true)
                        }
                    }
                    "cancelDownload" -> {
                        modelManager.cancelDownload()
                        result.success(true)
                    }
                    "importLocalModel" -> {
                        if (pendingImportResult != null) {
                            result.error("BUSY", "File picker already open.", null)
                        } else {
                            pendingImportResult = result
                            val picker = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "*/*"
                            }
                            startActivityForResult(picker, REQ_PICK_LITERTLM)
                        }
                    }
                    "deleteModel" -> {
                        val modelId = call.argument<String>("modelId")
                        if (modelId.isNullOrBlank()) {
                            result.error("INVALID_ARG", "Missing modelId", null)
                        } else if (liteRtManager.currentLoadedModelId() == modelId) {
                            liteRtManager.unloadAsync {
                                result.success(modelManager.deleteModel(modelId))
                            }
                        } else {
                            result.success(modelManager.deleteModel(modelId))
                        }
                    }
                    "setActiveModel" -> {
                        val modelId = call.argument<String>("modelId")
                        ChipsetModelCatalog.setActiveModelId(this, modelId)
                        result.success(true)
                    }
                    "setPreferredBackend" -> {
                        val backend = call.argument<String>("backend") ?: "auto"
                        ChipsetModelCatalog.setPreferredBackend(this, backend)
                        result.success(true)
                    }
                    "loadModel" -> {
                        val modelId = call.argument<String>("modelId")
                        val backend = call.argument<String>("backend")
                            ?: ChipsetModelCatalog.getPreferredBackend(this)
                        if (modelId.isNullOrBlank()) {
                            result.error("INVALID_ARG", "Missing modelId", null)
                        } else {
                            liteRtManager.loadModelAsync(modelId, backend) { outcome ->
                                result.success(
                                    mapOf(
                                        "success" to outcome.success,
                                        "modelId" to outcome.modelId,
                                        "backendUsed" to outcome.backendUsed,
                                        "initSeconds" to outcome.initSeconds,
                                        "fallbackNote" to outcome.fallbackNote,
                                        "error" to outcome.errorMessage,
                                    )
                                )
                            }
                        }
                    }
                    "unloadModel" -> {
                        liteRtManager.unloadAsync {
                            result.success(true)
                        }
                    }
                    "generateReply" -> {
                        val requestId = call.argument<String>("requestId") ?: ""
                        val modelId = call.argument<String>("modelId")
                            ?: ChipsetModelCatalog.getActiveModelId(this)
                        val backend = call.argument<String>("backend")
                            ?: ChipsetModelCatalog.getPreferredBackend(this)
                        val prompt = call.argument<String>("prompt") ?: ""
                        val systemInstruction = call.argument<String>("systemInstruction") ?: ""
                        val maxTokens = call.argument<Int>("maxOutputTokens") ?: 512
                        val temperature = (call.argument<Number>("temperature"))?.toFloat() ?: 0.25f
                        if (requestId.isBlank() || modelId.isNullOrBlank() || prompt.isBlank()) {
                            result.error("INVALID_ARG", "Missing active model or prompt", null)
                        } else {
                            liteRtManager.generateAsync(
                                requestId = requestId,
                                modelId = modelId,
                                requestedBackend = backend,
                                userPrompt = prompt,
                                systemInstruction = systemInstruction,
                                maxOutputTokens = maxTokens,
                                temperature = temperature,
                            )
                            result.success(true)
                        }
                    }
                    "cancelGeneration" -> {
                        liteRtManager.cancelGeneration()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LIVE_WEB_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "lookup" -> {
                        val q = call.argument<String>("query") ?: ""
                        liveWebManager.lookupAsync(q) { payload ->
                            result.success(payload)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_PICK_LITERTLM) {
            val res = pendingImportResult
            pendingImportResult = null
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                res?.success(mapOf("imported" to false, "cancelled" to true))
                return
            }
            modelManager.importFromUri(data.data!!) { outcome ->
                outcome.fold(
                    onSuccess = { spec ->
                        res?.success(
                            mapOf(
                                "imported" to true,
                                "modelId" to spec.id,
                                "displayName" to spec.displayName,
                            )
                        )
                    },
                    onFailure = { err ->
                        res?.success(
                            mapOf(
                                "imported" to false,
                                "error" to (err.message ?: "Import failed"),
                            )
                        )
                    }
                )
            }
        }
    }

    override fun onDestroy() {
        liteRtManager.unloadAsync()
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_POST_NOTIFICATIONS) {
            val res = pendingPermissionResult
            pendingPermissionResult = null
            if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
                BasicsAccessibilityService.refreshIfRunning(this)
            }
            res?.success(buildStateMap())
        }
    }

    private fun handleIncomingIntent(incoming: Intent?) {
        pendingIncoming = extractIncomingPayload(incoming)
        val route = incoming?.getStringExtra(EXTRA_OPEN_ROUTE)
        if (!route.isNullOrBlank()) {
            pendingOpenRoute = route
        }
    }

    private fun buildStateMap(): Map<String, Any> {
        return mapOf(
            "serviceEnabledInSystem" to AccessibilityPrefsStore.isServiceEnabledInSystemSettings(this),
            "consentGiven" to AccessibilityPrefsStore.isConsentGiven(this),
            "isPausedNow" to AccessibilityPrefsStore.isPausedNow(this),
            "pausedIndefinitely" to AccessibilityPrefsStore.isPausedIndefinitely(this),
            "remainingPauseMinutes" to AccessibilityPrefsStore.remainingPauseMinutes(this),
            "notificationsPermitted" to AccessibilityNotificationHelper.hasNotificationPermission(this),
            "allowedApps" to AccessibilityPrefsStore.buildCatalogPayload(this),
        )
    }

    private fun extractIncomingPayload(incoming: Intent?): Map<String, Any>? {
        if (incoming == null) return null
        if (incoming.getStringExtra(EXTRA_HANDOFF_SOURCE) == "accessibility_suggestion") {
            val draft = PendingDraftHandoff.consumeDraft()?.trim()
            if (!draft.isNullOrEmpty()) {
                return mapOf(
                    "source" to "accessibility_suggestion",
                    "text" to draft,
                    "readOnly" to true
                )
            }
        }
        return when (incoming.action) {
            Intent.ACTION_PROCESS_TEXT -> {
                val selected = incoming.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT)?.toString()?.trim()
                if (selected.isNullOrEmpty()) return null
                val readOnly = incoming.getBooleanExtra(Intent.EXTRA_PROCESS_TEXT_READONLY, false)
                mapOf(
                    "source" to "process_text",
                    "text" to selected,
                    "readOnly" to readOnly
                )
            }
            Intent.ACTION_SEND -> {
                if (incoming.type != "text/plain") return null
                val shared = incoming.getStringExtra(Intent.EXTRA_TEXT)?.trim()
                if (shared.isNullOrEmpty()) return null
                mapOf(
                    "source" to "share_sheet",
                    "text" to shared,
                    "readOnly" to true
                )
            }
            else -> null
        }
    }
}
