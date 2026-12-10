package com.kvs.basics.basics_app

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityWindowInfo
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference

/**
 * Optional, user-controlled pre-send suggestion service.
 *
 * Privacy boundaries enforced here:
 * - When paused or allow-list is empty, configures Android packageNames to an
 *   inert sentinel so zero cross-app events arrive.
 * - When active, ignores all view/text events from non-allow-listed packages
 *   immediately before inspecting any node or text, and clears/hides on any
 *   window switch away from an allow-listed package.
 * - Evaluates only the currently focused editable non-password field strictly in
 *   RAM via the shared Dart BasicsRouter entrypoint.
 */
class BasicsAccessibilityService : AccessibilityService() {
    companion object {
        private const val DRAFT_EVALUATOR_CHANNEL = "com.kvs.basics/draft_evaluator"
        private const val DEBOUNCE_MS = 350L

        @Volatile
        private var activeInstance: WeakReference<BasicsAccessibilityService>? = null

        fun refreshIfRunning(context: Context) {
            val instance = activeInstance?.get() ?: return
            instance.syncConfigAndNotification()
        }
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var pendingRunnable: Runnable? = null
    private var overlay: AccessibilitySuggestionOverlay? = null

    private var evalEngine: FlutterEngine? = null
    private var draftChannel: MethodChannel? = null
    private var engineReady = false
    private var waitingDraftAfterReady: String? = null

    private var activePackage: String? = null
    private var candidateDraftInMemory: String? = null
    private var dismissedDraftInSession: String? = null

    override fun onServiceConnected() {
        super.onServiceConnected()
        activeInstance = WeakReference(this)

        val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        overlay = AccessibilitySuggestionOverlay(
            context = this,
            windowManager = wm,
            onAnswerWithBasics = { handleAnswerWithBasics() },
            onContinueInApp = { handleContinueOrDismiss(suppressCurrentDraft = true) },
            onDismiss = { handleContinueOrDismiss(suppressCurrentDraft = true) },
        )
        syncConfigAndNotification()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return

        val consent = AccessibilityPrefsStore.isConsentGiven(this)
        val paused = AccessibilityPrefsStore.isPausedNow(this)
        val allowList = AccessibilityPrefsStore.getEnabledPackages(this)
        if (!consent || paused || allowList.isEmpty()) {
            clearDraftAndHideOverlay()
            return
        }

        val eventPkg = event.packageName?.toString()
        when (event.eventType) {
            AccessibilityEvent.TYPE_WINDOWS_CHANGED -> {
                val previousPkg = activePackage
                val activeAllowListedPkg = activeAllowListedAppPackage(allowList)
                if (activeAllowListedPkg == null) {
                    activePackage = null
                    dismissedDraftInSession = null
                    clearDraftAndHideOverlay()
                } else {
                    activePackage = activeAllowListedPkg
                    if (previousPkg == null) {
                        inspectFocusedEditor(null, allowList, consent, paused)
                    }
                }
            }

            AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED -> {
                if (eventPkg == null) return
                if (eventPkg == packageName) {
                    val cls = event.className?.toString() ?: ""
                    if (cls.contains("MainActivity")) {
                        activePackage = null
                        dismissedDraftInSession = null
                        clearDraftAndHideOverlay()
                    }
                    return
                }
                if (!allowList.contains(eventPkg)) {
                    activePackage = null
                    dismissedDraftInSession = null
                    clearDraftAndHideOverlay()
                    return
                }
                activePackage = eventPkg
                ensureEvaluatorEngine()
                inspectFocusedEditor(event, allowList, consent, paused)
            }

            AccessibilityEvent.TYPE_VIEW_FOCUSED,
            AccessibilityEvent.TYPE_VIEW_TEXT_CHANGED -> {
                if (eventPkg == null || !allowList.contains(eventPkg)) {
                    // Immediately discard non-selected packages without reading nodes or text.
                    return
                }
                activePackage = eventPkg
                inspectFocusedEditor(event, allowList, consent, paused)
            }
        }
    }

    override fun onInterrupt() {
        clearDraftAndHideOverlay()
    }

    override fun onUnbind(intent: Intent?): Boolean {
        teardownAll()
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
        teardownAll()
        super.onDestroy()
    }

    private fun activeAllowListedAppPackage(allowList: Set<String>): String? {
        val currentWindows = windows ?: return activePackage
        for (win in currentWindows) {
            if (win.type == AccessibilityWindowInfo.TYPE_APPLICATION &&
                (win.isFocused || win.isActive)
            ) {
                val root = win.root
                val pkg = root?.packageName?.toString()
                if (root != null && Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                    @Suppress("DEPRECATION")
                    root.recycle()
                }
                if (pkg != null && allowList.contains(pkg)) {
                    return pkg
                }
            }
        }
        return null
    }

    private fun syncConfigAndNotification() {
        val consent = AccessibilityPrefsStore.isConsentGiven(this)
        val isPaused = AccessibilityPrefsStore.isPausedNow(this)
        val hasTargets = AccessibilityPrefsStore.getEnabledPackages(this).isNotEmpty()
        val activelyWatching = consent && !isPaused && hasTargets

        val current = serviceInfo ?: AccessibilityServiceInfo()
        current.eventTypes =
            AccessibilityEvent.TYPE_VIEW_FOCUSED or
                AccessibilityEvent.TYPE_VIEW_TEXT_CHANGED or
                AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED or
                AccessibilityEvent.TYPE_WINDOWS_CHANGED
        current.feedbackType = AccessibilityServiceInfo.FEEDBACK_GENERIC
        current.flags = AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS
        current.notificationTimeout = 150L
        // Null packageNames only when active so Android delivers window transitions on app exit;
        // otherwise locked to inert sentinel so zero events arrive while off or paused.
        current.packageNames = if (activelyWatching) {
            null
        } else {
            arrayOf(AccessibilityPrefsStore.INERT_PACKAGE_SENTINEL)
        }
        serviceInfo = current

        if (!activelyWatching) {
            activePackage = null
            clearDraftAndHideOverlay()
            dismissedDraftInSession = null
            destroyEvaluatorEngine()
        } else if (activeAllowListedAppPackage(AccessibilityPrefsStore.getEnabledPackages(this)) != null) {
            inspectFocusedEditor(
                event = null,
                allowList = AccessibilityPrefsStore.getEnabledPackages(this),
                consentGiven = consent,
                isPaused = isPaused,
            )
        }
        AccessibilityNotificationHelper.showOrUpdate(this)
    }

    private fun inspectFocusedEditor(
        event: AccessibilityEvent?,
        allowList: Set<String>,
        consentGiven: Boolean,
        isPaused: Boolean,
    ) {
        val focusedNode = resolveFocusedEditableNode(event)
        if (focusedNode == null) {
            clearDraftAndHideOverlay()
            return
        }

        try {
            val focusedPkg = focusedNode.packageName?.toString() ?: event?.packageName?.toString()
            if (focusedPkg == null || !allowList.contains(focusedPkg)) {
                dismissedDraftInSession = null
                clearDraftAndHideOverlay()
                return
            }
            val showingHint = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                focusedNode.isShowingHintText
            val hintText = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                focusedNode.hintText?.toString()
            } else {
                null
            }
            var rawText = if (showingHint) null else focusedNode.text?.toString()
            if (!showingHint &&
                rawText.isNullOrBlank() &&
                event?.eventType == AccessibilityEvent.TYPE_VIEW_TEXT_CHANGED &&
                focusedNode.isEditable &&
                focusedNode.isFocused &&
                !focusedNode.isPassword
            ) {
                // Compose BasicTextField may lag node.text by one frame during text events.
                val eventJoined = event.text?.joinToString("")?.takeIf { it.isNotBlank() }
                if (eventJoined != null) {
                    rawText = eventJoined
                }
            }
            if (rawText != null && !hintText.isNullOrBlank() && rawText == hintText) {
                rawText = null
            }
            val safeDraft = AccessibilityDraftGuard.extractSafeDraft(
                packageName = focusedPkg,
                allowList = allowList,
                consentGiven = consentGiven,
                isPaused = isPaused,
                isEditable = focusedNode.isEditable,
                isFocused = focusedNode.isFocused,
                isPasswordNode = focusedNode.isPassword,
                inputType = focusedNode.inputType,
                rawText = rawText,
            )

            if (safeDraft == null) {
                dismissedDraftInSession = null
                clearDraftAndHideOverlay()
                return
            }

            if (safeDraft == dismissedDraftInSession) {
                return
            }

            if (safeDraft == candidateDraftInMemory && overlay?.isShowing() == true) {
                return
            }

            if (safeDraft != candidateDraftInMemory) {
                overlay?.hide()
            }
            scheduleDebouncedEvaluation(safeDraft)
        } finally {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                @Suppress("DEPRECATION")
                focusedNode.recycle()
            }
        }
    }

    private fun resolveFocusedEditableNode(event: AccessibilityEvent?): AccessibilityNodeInfo? {
        val eventSource = event?.source
        if (eventSource != null && eventSource.isEditable && eventSource.isFocused) {
            return eventSource
        }
        val focusInput = findFocus(AccessibilityNodeInfo.FOCUS_INPUT)
        if (focusInput != null && focusInput.isEditable) {
            recycleIfLegacy(eventSource)
            return focusInput
        }
        if (eventSource != null) {
            recycleIfLegacy(focusInput)
            return eventSource
        }
        return focusInput
    }

    private fun recycleIfLegacy(node: AccessibilityNodeInfo?) {
        if (node != null && Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            @Suppress("DEPRECATION")
            node.recycle()
        }
    }

    private fun scheduleDebouncedEvaluation(draft: String) {
        pendingRunnable?.let { mainHandler.removeCallbacks(it) }
        val task = Runnable {
            if (AccessibilityPrefsStore.isPausedNow(this) ||
                !AccessibilityPrefsStore.isConsentGiven(this)
            ) {
                clearDraftAndHideOverlay()
                return@Runnable
            }
            evaluateDraftInMemory(draft)
        }
        pendingRunnable = task
        mainHandler.postDelayed(task, DEBOUNCE_MS)
    }

    private fun ensureEvaluatorEngine() {
        if (evalEngine != null) return
        val loader = FlutterInjector.instance().flutterLoader()
        if (!loader.initialized()) {
            loader.startInitialization(applicationContext)
        }
        loader.ensureInitializationComplete(applicationContext, null)

        val engine = FlutterEngine(applicationContext)
        VaultCryptoStore.registerChannel(engine.dartExecutor.binaryMessenger, applicationContext)

        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, DRAFT_EVALUATOR_CHANNEL)
        channel.setMethodCallHandler { call, result ->
            if (call.method == "engineReady") {
                engineReady = true
                result.success(true)
                val queued = waitingDraftAfterReady
                waitingDraftAfterReady = null
                if (queued != null) {
                    evaluateDraftInMemory(queued)
                }
            } else {
                result.notImplemented()
            }
        }

        val bundlePath = loader.findAppBundlePath()
        val entrypoint = DartExecutor.DartEntrypoint(bundlePath, "basicsBackgroundRouterMain")
        engine.dartExecutor.executeDartEntrypoint(entrypoint)

        evalEngine = engine
        draftChannel = channel
    }

    private fun evaluateDraftInMemory(draft: String) {
        ensureEvaluatorEngine()
        val channel = draftChannel
        if (!engineReady || channel == null) {
            waitingDraftAfterReady = draft
            return
        }

        channel.invokeMethod(
            "evaluateDraft",
            mapOf(
                "draft" to draft,
                "chipsetModelReady" to ChipsetModelCatalog.hasAnyInstalledActiveModel(this),
            ),
            object : MethodChannel.Result {
                override fun success(res: Any?) {
                    val allowList = AccessibilityPrefsStore.getEnabledPackages(this@BasicsAccessibilityService)
                    val stillInTarget = activeAllowListedAppPackage(allowList) != null
                    if (AccessibilityPrefsStore.isPausedNow(this@BasicsAccessibilityService) ||
                        !stillInTarget
                    ) {
                        clearDraftAndHideOverlay()
                        return
                    }
                    val map = res as? Map<*, *>
                    val matched = map?.get("matched") as? Boolean ?: false
                    val routeLabel = map?.get("routeLabel") as? String
                    if (matched && !routeLabel.isNullOrBlank()) {
                        candidateDraftInMemory = draft
                        overlay?.show(routeLabel)
                    } else {
                        candidateDraftInMemory = null
                        overlay?.hide()
                    }
                }

                override fun error(code: String, msg: String?, details: Any?) {
                    clearDraftAndHideOverlay()
                }

                override fun notImplemented() {
                    clearDraftAndHideOverlay()
                }
            }
        )
    }

    private fun handleAnswerWithBasics() {
        val draft = candidateDraftInMemory
        clearDraftAndHideOverlay()
        if (draft.isNullOrBlank()) return

        PendingDraftHandoff.setDraft(draft)
        val launch = Intent(this, MainActivity::class.java).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
            putExtra(MainActivity.EXTRA_HANDOFF_SOURCE, "accessibility_suggestion")
        }
        startActivity(launch)
    }

    private fun handleContinueOrDismiss(suppressCurrentDraft: Boolean) {
        if (suppressCurrentDraft) {
            dismissedDraftInSession = candidateDraftInMemory
        }
        PendingDraftHandoff.clear()
        clearDraftAndHideOverlay()
    }

    private fun clearDraftAndHideOverlay() {
        pendingRunnable?.let { mainHandler.removeCallbacks(it) }
        pendingRunnable = null
        waitingDraftAfterReady = null
        candidateDraftInMemory = null
        overlay?.hide()
    }

    private fun destroyEvaluatorEngine() {
        engineReady = false
        waitingDraftAfterReady = null
        draftChannel?.setMethodCallHandler(null)
        draftChannel = null
        evalEngine?.destroy()
        evalEngine = null
    }

    private fun teardownAll() {
        activeInstance = null
        PendingDraftHandoff.clear()
        clearDraftAndHideOverlay()
        destroyEvaluatorEngine()
        AccessibilityNotificationHelper.cancel(this)
    }
}
