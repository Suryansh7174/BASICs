@file:OptIn(ExperimentalApi::class)

package com.kvs.basics.basics_app

import android.app.ActivityManager
import android.content.Context
import android.os.Handler
import android.os.Looper
import com.google.ai.edge.litertlm.Backend
import com.google.ai.edge.litertlm.BackendType
import com.google.ai.edge.litertlm.Content
import com.google.ai.edge.litertlm.Contents
import com.google.ai.edge.litertlm.Conversation
import com.google.ai.edge.litertlm.ConversationConfig
import com.google.ai.edge.litertlm.Engine
import com.google.ai.edge.litertlm.EngineConfig
import com.google.ai.edge.litertlm.ExperimentalApi
import com.google.ai.edge.litertlm.ExperimentalFlags
import com.google.ai.edge.litertlm.LogSeverity
import com.google.ai.edge.litertlm.Message
import com.google.ai.edge.litertlm.MessageCallback
import com.google.ai.edge.litertlm.Modality
import com.google.ai.edge.litertlm.ModelInfo
import com.google.ai.edge.litertlm.SamplerConfig
import com.google.ai.edge.litertlm.ThinkingConfig
import java.io.File
import java.util.Collections
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Manages on-device `.litertlm` engine initialization, hardware backend
 * fallback (NPU / GPU -> CPU), streaming generation, and local deterministic
 * OpenApiTool execution via Google AI Edge LiteRT-LM.
 */
class LiteRtInferenceManager(
    private val context: Context,
    private val onEvent: (Map<String, Any?>) -> Unit,
) {
    private val appContext = context.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())
    private val executor = Executors.newSingleThreadExecutor()

    @Volatile
    private var activeEngine: Engine? = null

    @Volatile
    private var loadedModelId: String? = null

    @Volatile
    private var loadedBackendLabel: String? = null

    @Volatile
    private var activeConversation: Conversation? = null

    private val generationCancelled = AtomicBoolean(false)

    data class LoadOutcome(
        val success: Boolean,
        val modelId: String?,
        val backendUsed: String?,
        val initSeconds: Double,
        val fallbackNote: String? = null,
        val errorMessage: String? = null,
    )

    fun currentLoadedModelId(): String? = loadedModelId

    fun currentLoadedBackend(): String? = loadedBackendLabel

    fun loadModelAsync(
        modelId: String,
        requestedBackend: String,
        onComplete: (LoadOutcome) -> Unit,
    ) {
        executor.execute {
            val outcome = loadModelBlocking(modelId, requestedBackend)
            mainHandler.post { onComplete(outcome) }
        }
    }

    fun unloadAsync(onDone: (() -> Unit)? = null) {
        executor.execute {
            closeResourcesBlocking()
            mainHandler.post { onDone?.invoke() }
        }
    }

    fun generateAsync(
        requestId: String,
        modelId: String,
        requestedBackend: String,
        userPrompt: String,
        systemInstruction: String,
        maxOutputTokens: Int = 512,
        temperature: Float = 0.25f,
    ) {
        executor.execute {
            generationCancelled.set(false)
            val engine = ensureEngineReady(modelId, requestedBackend, requestId) ?: return@execute
            val executedTools = Collections.synchronizedList(mutableListOf<String>())
            val registry = LocalToolRegistry(appContext) { toolName ->
                executedTools.add(toolName)
                emitEvent(
                    mapOf(
                        "type" to "generation_tool",
                        "requestId" to requestId,
                        "toolName" to toolName,
                    )
                )
            }

            var conversation: Conversation? = null
            try {
                ExperimentalFlags.enableBenchmark = true
                val clampedTemp = temperature.coerceIn(0.05f, 0.8f).toDouble()
                val convConfig = ConversationConfig(
                    systemInstruction = Contents.of(systemInstruction),
                    tools = registry.buildToolProviders(),
                    samplerConfig = SamplerConfig(
                        topK = if (clampedTemp <= 0.15) 16 else 32,
                        topP = if (clampedTemp <= 0.15) 0.85 else 0.90,
                        temperature = clampedTemp,
                        seed = 42,
                    ),
                    automaticToolCalling = true,
                    maxOutputToken = maxOutputTokens,
                    thinkingConfig = ThinkingConfig(
                        enableThinking = false,
                        thinkingTokenBudget = 0,
                    ),
                )
                conversation = engine.createConversation(convConfig)
                activeConversation = conversation

                val latch = CountDownLatch(1)
                val fullText = StringBuilder()
                var asyncError: Throwable? = null
                val startNs = System.nanoTime()

                conversation.sendMessageAsync(
                    userPrompt,
                    object : MessageCallback {
                        override fun onMessage(message: Message) {
                            if (generationCancelled.get()) return
                            val chunk = message.contents.contents
                                .filterIsInstance<Content.Text>()
                                .joinToString("") { it.text }
                            if (chunk.isNotEmpty()) {
                                fullText.append(chunk)
                                emitEvent(
                                    mapOf(
                                        "type" to "generation_token",
                                        "requestId" to requestId,
                                        "delta" to chunk,
                                    )
                                )
                            }
                        }

                        override fun onDone() {
                            latch.countDown()
                        }

                        override fun onError(throwable: Throwable) {
                            asyncError = throwable
                            latch.countDown()
                        }
                    }
                )

                latch.await()
                val elapsedSec = (System.nanoTime() - startNs) / 1_000_000_000.0
                val bench = try {
                    conversation.getBenchmarkInfo()
                } catch (_: Throwable) {
                    null
                }

                if (generationCancelled.get()) {
                    emitEvent(
                        mapOf(
                            "type" to "generation_done",
                            "requestId" to requestId,
                            "cancelled" to true,
                            "text" to fullText.toString().trim(),
                            "backendUsed" to (loadedBackendLabel ?: "CPU"),
                            "toolsUsed" to executedTools.distinct(),
                            "elapsedSeconds" to elapsedSec,
                        )
                    )
                    return@execute
                }

                val err = asyncError
                if (err != null) {
                    throw err
                }

                val cleanedText = stripResidualThinkTags(fullText.toString()).trim()
                emitEvent(
                    mapOf(
                        "type" to "generation_done",
                        "requestId" to requestId,
                        "cancelled" to false,
                        "text" to cleanedText,
                        "backendUsed" to (loadedBackendLabel ?: "CPU"),
                        "toolsUsed" to executedTools.distinct(),
                        "elapsedSeconds" to elapsedSec,
                        "initTimeSec" to (bench?.initTimeInSecond ?: 0.0),
                        "ttftSec" to (bench?.timeToFirstTokenInSecond ?: 0.0),
                        "prefillTokens" to (bench?.lastPrefillTokenCount ?: 0),
                        "decodeTokens" to (bench?.lastDecodeTokenCount ?: 0),
                        "prefillTokPerSec" to (bench?.lastPrefillTokensPerSecond ?: 0.0),
                        "decodeTokPerSec" to (bench?.lastDecodeTokensPerSecond ?: 0.0),
                    )
                )
            } catch (t: Throwable) {
                emitEvent(
                    mapOf(
                        "type" to "generation_error",
                        "requestId" to requestId,
                        "error" to (t.message ?: "Local chipset inference failed."),
                    )
                )
            } finally {
                activeConversation = null
                try {
                    conversation?.close()
                } catch (_: Throwable) {
                }
            }
        }
    }

    fun cancelGeneration() {
        generationCancelled.set(true)
        try {
            activeConversation?.cancelProcess()
        } catch (_: Throwable) {
        }
    }

    private fun ensureEngineReady(
        modelId: String,
        requestedBackend: String,
        requestId: String,
    ): Engine? {
        val current = activeEngine
        val normalizedReq = requestedBackend.lowercase()
        val matchesBackend = when (normalizedReq) {
            "auto" -> loadedBackendLabel != null
            "cpu" -> loadedBackendLabel?.startsWith("CPU") == true
            "gpu" -> loadedBackendLabel?.startsWith("GPU") == true
            "npu" -> loadedBackendLabel?.startsWith("NPU") == true
            else -> true
        }
        if (current != null && current.isInitialized() && loadedModelId == modelId && matchesBackend) {
            return current
        }

        emitEvent(
            mapOf(
                "type" to "generation_status",
                "requestId" to requestId,
                "status" to "Loading chipset model…",
            )
        )
        val outcome = loadModelBlocking(modelId, normalizedReq)
        if (!outcome.success || activeEngine == null) {
            emitEvent(
                mapOf(
                    "type" to "generation_error",
                    "requestId" to requestId,
                    "error" to (outcome.errorMessage ?: "Could not initialize local model."),
                )
            )
            return null
        }
        return activeEngine
    }

    private fun loadModelBlocking(modelId: String, requestedBackend: String): LoadOutcome {
        closeResourcesBlocking()
        val modelFile: File = ChipsetModelCatalog.resolveInstalledFile(appContext, modelId)
            ?: return LoadOutcome(
                success = false,
                modelId = null,
                backendUsed = null,
                initSeconds = 0.0,
                errorMessage = "Model is not downloaded or imported on this device yet.",
            )

        try {
            ExperimentalFlags.enableBenchmark = true
            Engine.setNativeMinLogSeverity(LogSeverity.ERROR)
        } catch (_: Throwable) {
        }

        val hardware = ChipsetProfiler.inspect(appContext)
        val am = appContext.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
        val memInfo = ActivityManager.MemoryInfo()
        am?.getMemoryInfo(memInfo)
        val isLargeBundle = modelFile.length() > 650_000_000L
        if (memInfo.lowMemory || (isLargeBundle && hardware.availRamMb < 260L)) {
            val availMb = hardware.availRamMb
            return LoadOutcome(
                success = false,
                modelId = null,
                backendUsed = null,
                initSeconds = 0.0,
                errorMessage = "Insufficient free memory (${availMb} MB available) to load ${modelFile.name} safely. Close background apps or pick Qwen3 0.6B.",
            )
        }
        val modelMeta = try {
            ModelInfo.from(modelFile.absolutePath).use { info ->
                Pair(info.supportedBackends(Modality.TEXT), info.maxContextTokens())
            }
        } catch (t: Throwable) {
            return LoadOutcome(
                success = false,
                modelId = null,
                backendUsed = null,
                initSeconds = 0.0,
                errorMessage = "Model verification failed: ${t.message ?: "invalid bundle"}",
            )
        }

        val supportedBackends = modelMeta.first
        val maxTokens = modelMeta.second.coerceIn(512, 1280)
        val threadCount = hardware.recommendedThreadCount
        val cacheDir = appContext.cacheDir.absolutePath

        val plan = buildBackendAttemptPlan(
            requestedBackend = requestedBackend.lowercase(),
            hardware = hardware,
            supportedBackends = supportedBackends,
            threadCount = threadCount,
        )

        var lastFailure: String? = null
        val t0 = System.nanoTime()
        for ((index, candidate) in plan.withIndex()) {
            var candidateEngine: Engine? = null
            try {
                val config = EngineConfig(
                    modelPath = modelFile.absolutePath,
                    backend = candidate.backend,
                    maxNumTokens = maxTokens,
                    cacheDir = cacheDir,
                )
                candidateEngine = Engine(config)
                candidateEngine.initialize()
                activeEngine = candidateEngine
                loadedModelId = modelId
                loadedBackendLabel = candidate.label
                ChipsetModelCatalog.setActiveModelId(appContext, modelId)
                val initSec = (System.nanoTime() - t0) / 1_000_000_000.0
                val fallbackMsg = if (index > 0) {
                    "Fell back to ${candidate.label} (${lastFailure ?: "accelerator unavailable"})."
                } else {
                    null
                }
                return LoadOutcome(
                    success = true,
                    modelId = modelId,
                    backendUsed = candidate.label,
                    initSeconds = initSec,
                    fallbackNote = fallbackMsg,
                )
            } catch (t: Throwable) {
                lastFailure = t.message ?: t.javaClass.simpleName
                try {
                    candidateEngine?.close()
                } catch (_: Throwable) {
                }
                if (requestedBackend.lowercase() != "auto") {
                    return LoadOutcome(
                        success = false,
                        modelId = null,
                        backendUsed = null,
                        initSeconds = 0.0,
                        errorMessage = "${candidate.label} failed: $lastFailure",
                    )
                }
            }
        }

        return LoadOutcome(
            success = false,
            modelId = null,
            backendUsed = null,
            initSeconds = 0.0,
            errorMessage = lastFailure ?: "Failed to initialize LiteRT-LM runtime.",
        )
    }

    private data class BackendCandidate(val label: String, val backend: Backend)

    private fun buildBackendAttemptPlan(
        requestedBackend: String,
        hardware: ChipsetProfiler.HardwareSummary,
        supportedBackends: List<BackendType>,
        threadCount: Int,
    ): List<BackendCandidate> {
        val npuCandidate = BackendCandidate(
            label = "NPU",
            backend = Backend.NPU(appContext.applicationInfo.nativeLibraryDir),
        )
        val gpuCandidate = BackendCandidate(
            label = "GPU (OpenCL)",
            backend = Backend.GPU(),
        )
        val cpuCandidate = BackendCandidate(
            label = "CPU ($threadCount threads)",
            backend = Backend.CPU(threadCount = threadCount),
        )

        return when (requestedBackend) {
            "npu" -> listOf(npuCandidate)
            "gpu" -> listOf(gpuCandidate)
            "cpu" -> listOf(cpuCandidate)
            else -> buildList {
                if (!hardware.isEmulator &&
                    hardware.hasNpuDispatchLib &&
                    supportedBackends.contains(BackendType.NPU)
                ) {
                    add(npuCandidate)
                }
                if (!hardware.isEmulator &&
                    (hardware.hasOpenCl || hardware.hasVulkan) &&
                    supportedBackends.contains(BackendType.GPU)
                ) {
                    add(gpuCandidate)
                }
                add(cpuCandidate)
            }
        }
    }

    private fun closeResourcesBlocking() {
        try {
            activeConversation?.close()
        } catch (_: Throwable) {
        }
        activeConversation = null

        try {
            activeEngine?.close()
        } catch (_: Throwable) {
        }
        activeEngine = null
        loadedModelId = null
        loadedBackendLabel = null
    }

    private fun stripResidualThinkTags(raw: String): String =
        raw.replace(Regex("<think>[\\s\\S]*?</think>\\s*", RegexOption.IGNORE_CASE), "")

    private fun emitEvent(payload: Map<String, Any?>) {
        mainHandler.post { onEvent(payload) }
    }
}
