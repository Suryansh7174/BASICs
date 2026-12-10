package com.kvs.basics.basics_app

import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import android.provider.OpenableColumns
import com.google.ai.edge.litertlm.Modality
import com.google.ai.edge.litertlm.ModelInfo
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Manages open-weight `.litertlm` downloads, offline SAF local imports, storage
 * accounting, and ModelInfo metadata inspection. Never reads user prompts.
 */
class ModelManager(
    private val context: Context,
    private val onEvent: (Map<String, Any?>) -> Unit,
) {
    private val appContext = context.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())
    private val ioExecutor = Executors.newSingleThreadExecutor()

    @Volatile
    private var activeDownloadId: String? = null
    private val cancelRequested = AtomicBoolean(false)
    private val bundledExtractInFlight = AtomicBoolean(false)

    private fun hasBundledAsset(modelId: String): Boolean {
        val spec = ChipsetModelCatalog.findSpec(appContext, modelId) ?: return false
        return try {
            appContext.assets.list(ChipsetModelCatalog.BUNDLED_ASSETS_DIR)
                ?.contains(spec.fileName) == true
        } catch (_: Exception) {
            false
        }
    }

    fun ensureBundledDefaultInstalled(forceRestore: Boolean = false) {
        if (!forceRestore && ChipsetModelCatalog.isBundledOptedOut(appContext)) return
        val spec = ChipsetModelCatalog.findSpec(appContext, ChipsetModelCatalog.BUNDLED_MODEL_ID)
            ?: return
        if (!hasBundledAsset(spec.id)) return

        val existing = ChipsetModelCatalog.resolveInstalledFile(appContext, spec.id)
        if (existing != null && inspectFileSafely(existing).valid) {
            if (ChipsetModelCatalog.getActiveModelId(appContext).isNullOrBlank()) {
                ChipsetModelCatalog.setActiveModelId(appContext, spec.id)
            }
            return
        }
        if (!bundledExtractInFlight.compareAndSet(false, true)) return
        if (forceRestore) {
            ChipsetModelCatalog.setBundledOptedOut(appContext, false)
        }

        val modelsDir = ChipsetModelCatalog.modelsDir(appContext)
        val freeBytes = StatFs(modelsDir.absolutePath).availableBytes
        if (freeBytes < spec.sizeBytes + (80L * 1024L * 1024L)) {
            bundledExtractInFlight.set(false)
            return
        }

        activeDownloadId = spec.id
        emitDownloadState(spec.id, 0L, spec.sizeBytes, "extracting", null)
        ioExecutor.execute {
            val destFile = File(modelsDir, spec.fileName)
            val partFile = File(modelsDir, "${spec.fileName}.bundled_part")
            try {
                appContext.assets.open("${ChipsetModelCatalog.BUNDLED_ASSETS_DIR}/${spec.fileName}").use { input ->
                    FileOutputStream(partFile, false).use { output ->
                        val buf = ByteArray(256 * 1024)
                        var copied = 0L
                        var lastEmitAt = 0L
                        while (true) {
                            val read = input.read(buf)
                            if (read == -1) break
                            output.write(buf, 0, read)
                            copied += read
                            val now = System.currentTimeMillis()
                            if (now - lastEmitAt >= 200L) {
                                lastEmitAt = now
                                emitDownloadState(spec.id, copied, spec.sizeBytes, "extracting", null)
                            }
                        }
                        output.flush()
                    }
                }
                emitDownloadState(spec.id, partFile.length(), spec.sizeBytes, "verifying", null)
                val inspection = inspectFileSafely(partFile)
                if (!inspection.valid) {
                    partFile.delete()
                    throw IllegalStateException(inspection.errorMessage ?: "Invalid bundled .litertlm file")
                }
                if (destFile.exists()) destFile.delete()
                if (!partFile.renameTo(destFile)) {
                    partFile.copyTo(destFile, overwrite = true)
                    partFile.delete()
                }
                ChipsetModelCatalog.setActiveModelId(appContext, spec.id)
                activeDownloadId = null
                bundledExtractInFlight.set(false)
                emitDownloadState(spec.id, destFile.length(), destFile.length(), "completed", null)
            } catch (e: Exception) {
                partFile.delete()
                activeDownloadId = null
                bundledExtractInFlight.set(false)
                emitDownloadState(spec.id, 0L, spec.sizeBytes, "failed", e.message ?: "Could not unpack built-in model.")
            }
        }
    }

    fun restoreBundledModel(): Boolean {
        if (!hasBundledAsset(ChipsetModelCatalog.BUNDLED_MODEL_ID)) return false
        ensureBundledDefaultInstalled(forceRestore = true)
        return true
    }

    data class InspectedMetadata(
        val valid: Boolean,
        val supportedBackends: List<String>,
        val maxContextTokens: Int,
        val npuBrand: String,
        val socName: String,
        val errorMessage: String? = null,
    )

    fun inspectFileSafely(file: File): InspectedMetadata {
        if (!file.exists() || file.length() < 1024L) {
            return InspectedMetadata(
                valid = false,
                supportedBackends = emptyList(),
                maxContextTokens = 0,
                npuBrand = "UNKNOWN",
                socName = "",
                errorMessage = "Model file missing or incomplete.",
            )
        }
        return try {
            ModelInfo.from(file.absolutePath).use { info ->
                val backends = info.supportedBackends(Modality.TEXT).map { it.name }
                InspectedMetadata(
                    valid = true,
                    supportedBackends = backends,
                    maxContextTokens = info.maxContextTokens(),
                    npuBrand = info.npuBrand(Modality.TEXT).name,
                    socName = info.socName(Modality.TEXT) ?: "",
                )
            }
        } catch (t: Throwable) {
            InspectedMetadata(
                valid = false,
                supportedBackends = emptyList(),
                maxContextTokens = 0,
                npuBrand = "UNKNOWN",
                socName = "",
                errorMessage = t.message ?: "Unrecognized .litertlm bundle",
            )
        }
    }

    fun getCatalogPayload(loadedModelId: String?, loadedBackend: String?): Map<String, Any?> {
        val activeId = ChipsetModelCatalog.getActiveModelId(appContext)
        val preferredBackend = ChipsetModelCatalog.getPreferredBackend(appContext)
        val items = ChipsetModelCatalog.allSpecs(appContext).map { spec ->
            val file = ChipsetModelCatalog.resolveInstalledFile(appContext, spec.id)
            val meta = if (file != null) inspectFileSafely(file) else null
            mapOf(
                "id" to spec.id,
                "displayName" to spec.displayName,
                "family" to spec.family,
                "fileName" to spec.fileName,
                "downloadUrl" to spec.downloadUrl,
                "expectedBytes" to spec.sizeBytes,
                "installedBytes" to (file?.length() ?: 0L),
                "isInstalled" to (file != null && meta?.valid == true),
                "isActive" to (spec.id == activeId),
                "isLoaded" to (spec.id == loadedModelId),
                "isDownloading" to (spec.id == activeDownloadId),
                "minRamMb" to spec.minRamMb,
                "license" to spec.license,
                "summary" to spec.summary,
                "recommendedNote" to spec.recommendedNote,
                "isImported" to spec.isImported,
                "hasBundledAsset" to hasBundledAsset(spec.id),
                "supportedBackends" to (meta?.supportedBackends ?: emptyList<String>()),
                "maxContextTokens" to (meta?.maxContextTokens ?: spec.defaultMaxTokens),
                "npuBrand" to (meta?.npuBrand ?: "UNKNOWN"),
                "socName" to (meta?.socName ?: ""),
            )
        }
        val canRestoreBundled = hasBundledAsset(ChipsetModelCatalog.BUNDLED_MODEL_ID) &&
            ChipsetModelCatalog.resolveInstalledFile(appContext, ChipsetModelCatalog.BUNDLED_MODEL_ID) == null
        return mapOf(
            "activeModelId" to activeId,
            "loadedModelId" to loadedModelId,
            "loadedBackend" to loadedBackend,
            "preferredBackend" to preferredBackend,
            "downloadingModelId" to activeDownloadId,
            "canRestoreBundled" to canRestoreBundled,
            "models" to items,
        )
    }

    fun startDownload(modelId: String) {
        val spec = ChipsetModelCatalog.findSpec(appContext, modelId)
        if (spec == null || spec.downloadUrl.isBlank()) {
            emitDownloadState(modelId, 0L, 0L, "failed", "Model download URL unavailable.")
            return
        }
        if (activeDownloadId != null) {
            emitDownloadState(modelId, 0L, spec.sizeBytes, "failed", "Another download is already running.")
            return
        }

        val modelsDir = ChipsetModelCatalog.modelsDir(appContext)
        val freeBytes = StatFs(modelsDir.absolutePath).availableBytes
        val neededWithMargin = spec.sizeBytes + (120L * 1024L * 1024L)
        if (freeBytes < neededWithMargin) {
            val needMb = neededWithMargin / (1024L * 1024L)
            val haveMb = freeBytes / (1024L * 1024L)
            emitDownloadState(
                modelId,
                0L,
                spec.sizeBytes,
                "failed",
                "Need ~$needMb MB free storage (only $haveMb MB available).",
            )
            return
        }

        activeDownloadId = modelId
        cancelRequested.set(false)
        emitDownloadState(modelId, 0L, spec.sizeBytes, "downloading", null)

        ioExecutor.execute {
            val destFile = File(modelsDir, spec.fileName)
            val partFile = File(modelsDir, "${spec.fileName}.part")
            var conn: HttpURLConnection? = null
            try {
                conn = openFollowingRedirects(spec.downloadUrl, maxRedirects = 8)
                val code = conn.responseCode
                if (code !in 200..299) {
                    throw IllegalStateException("HTTP $code while fetching ${spec.fileName}")
                }
                val contentLength = conn.contentLengthLong.let {
                    if (it > 0L) it else spec.sizeBytes
                }

                conn.inputStream.use { input ->
                    FileOutputStream(partFile, false).use { output ->
                        val buf = ByteArray(64 * 1024)
                        var downloaded = 0L
                        var lastEmitAt = 0L
                        while (true) {
                            if (cancelRequested.get()) {
                                throw InterruptedException("Cancelled by user")
                            }
                            val read = input.read(buf)
                            if (read == -1) break
                            output.write(buf, 0, read)
                            downloaded += read
                            val now = System.currentTimeMillis()
                            if (now - lastEmitAt >= 200L) {
                                lastEmitAt = now
                                emitDownloadState(modelId, downloaded, contentLength, "downloading", null)
                            }
                        }
                        output.flush()
                    }
                }

                if (cancelRequested.get()) {
                    partFile.delete()
                    emitDownloadState(modelId, 0L, contentLength, "cancelled", null)
                    return@execute
                }

                emitDownloadState(modelId, partFile.length(), contentLength, "verifying", null)
                val inspection = inspectFileSafely(partFile)
                if (!inspection.valid) {
                    partFile.delete()
                    throw IllegalStateException(
                        inspection.errorMessage ?: "Downloaded file is not a valid .litertlm model."
                    )
                }

                if (destFile.exists()) destFile.delete()
                if (!partFile.renameTo(destFile)) {
                    partFile.copyTo(destFile, overwrite = true)
                    partFile.delete()
                }
                ChipsetModelCatalog.setActiveModelId(appContext, spec.id)
                activeDownloadId = null
                emitDownloadState(modelId, destFile.length(), destFile.length(), "completed", null)
            } catch (_: InterruptedException) {
                partFile.delete()
                activeDownloadId = null
                emitDownloadState(modelId, 0L, spec.sizeBytes, "cancelled", null)
            } catch (e: Exception) {
                partFile.delete()
                activeDownloadId = null
                emitDownloadState(
                    modelId,
                    0L,
                    spec.sizeBytes,
                    "failed",
                    e.message ?: "Download failed. Check Wi-Fi and try again.",
                )
            } finally {
                conn?.disconnect()
            }
        }
    }

    fun cancelDownload() {
        cancelRequested.set(true)
    }

    fun importFromUri(uri: Uri, onResult: (Result<ChipsetModelCatalog.CatalogModelSpec>) -> Unit) {
        ioExecutor.execute {
            val modelsDir = ChipsetModelCatalog.modelsDir(appContext)
            var displayName = resolveDisplayName(uri) ?: "imported_model.litertlm"
            if (!displayName.endsWith(".litertlm", ignoreCase = true)) {
                mainHandler.post {
                    onResult(Result.failure(IllegalArgumentException("Choose a .litertlm model file.")))
                }
                return@execute
            }

            val safeName = displayName.replace(Regex("[^A-Za-z0-9._-]"), "_")
            val curatedMatch = ChipsetModelCatalog.curatedCatalog.firstOrNull {
                it.fileName.equals(safeName, ignoreCase = true)
            }
            val destFile = File(modelsDir, curatedMatch?.fileName ?: safeName)
            val partFile = File(modelsDir, "$safeName.import_part")
            try {
                appContext.contentResolver.openInputStream(uri)?.use { input ->
                    FileOutputStream(partFile, false).use { out ->
                        input.copyTo(out, bufferSize = 64 * 1024)
                        out.flush()
                    }
                } ?: throw IllegalStateException("Cannot read selected file.")

                val inspected = inspectFileSafely(partFile)
                if (!inspected.valid) {
                    partFile.delete()
                    throw IllegalStateException(
                        inspected.errorMessage ?: "Selected file is not a valid LiteRT-LM model."
                    )
                }

                if (destFile.exists()) destFile.delete()
                if (!partFile.renameTo(destFile)) {
                    partFile.copyTo(destFile, overwrite = true)
                    partFile.delete()
                }

                val spec = if (curatedMatch != null) {
                    ChipsetModelCatalog.setActiveModelId(appContext, curatedMatch.id)
                    curatedMatch
                } else {
                    val specId = "imported_${safeName.lowercase()}"
                    val imported = ChipsetModelCatalog.CatalogModelSpec(
                        id = specId,
                        displayName = displayName.removeSuffix(".litertlm"),
                        family = "Custom .litertlm",
                        fileName = safeName,
                        downloadUrl = "",
                        sizeBytes = destFile.length(),
                        minRamMb = 2048,
                        license = "User imported",
                        summary = "Imported from local storage.",
                        recommendedNote = "Local sideloaded LiteRT-LM bundle",
                        defaultMaxTokens = inspected.maxContextTokens.coerceAtLeast(1024),
                        isImported = true,
                    )
                    ChipsetModelCatalog.addImportedModel(appContext, imported)
                    ChipsetModelCatalog.setActiveModelId(appContext, imported.id)
                    imported
                }
                mainHandler.post { onResult(Result.success(spec)) }
            } catch (e: Exception) {
                partFile.delete()
                mainHandler.post { onResult(Result.failure(e)) }
            }
        }
    }

    fun deleteModel(modelId: String): Boolean {
        val spec = ChipsetModelCatalog.findSpec(appContext, modelId) ?: return false
        val file = File(ChipsetModelCatalog.modelsDir(appContext), spec.fileName)
        if (file.exists()) {
            file.delete()
        }
        if (modelId == ChipsetModelCatalog.BUNDLED_MODEL_ID) {
            ChipsetModelCatalog.setBundledOptedOut(appContext, true)
        }
        if (spec.isImported) {
            ChipsetModelCatalog.removeImportedModel(appContext, modelId)
        }
        if (ChipsetModelCatalog.getActiveModelId(appContext) == modelId) {
            val nextInstalled = ChipsetModelCatalog.allSpecs(appContext).firstOrNull {
                ChipsetModelCatalog.resolveInstalledFile(appContext, it.id) != null
            }
            ChipsetModelCatalog.setActiveModelId(appContext, nextInstalled?.id)
        }
        return true
    }

    private fun openFollowingRedirects(startUrl: String, maxRedirects: Int): HttpURLConnection {
        var currentUrl = startUrl
        repeat(maxRedirects) {
            val conn = (URL(currentUrl).openConnection() as HttpURLConnection).apply {
                instanceFollowRedirects = false
                connectTimeout = 20_000
                readTimeout = 30_000
                requestMethod = "GET"
                setRequestProperty("User-Agent", "BASICs-Android/1.0")
            }
            val code = conn.responseCode
            if (code in listOf(301, 302, 303, 307, 308)) {
                val loc = conn.getHeaderField("Location")
                conn.disconnect()
                if (loc.isNullOrBlank()) {
                    throw IllegalStateException("Redirect without Location header")
                }
                currentUrl = URL(URL(currentUrl), loc).toString()
            } else {
                return conn
            }
        }
        throw IllegalStateException("Too many redirects while downloading model")
    }

    private fun resolveDisplayName(uri: Uri): String? {
        appContext.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0) return cursor.getString(idx)
                }
            }
        return uri.lastPathSegment?.substringAfterLast('/')
    }

    private fun emitDownloadState(
        modelId: String,
        downloadedBytes: Long,
        totalBytes: Long,
        state: String,
        error: String?,
    ) {
        val payload = mapOf(
            "type" to "download_progress",
            "modelId" to modelId,
            "downloadedBytes" to downloadedBytes,
            "totalBytes" to totalBytes,
            "state" to state,
            "error" to error,
        )
        mainHandler.post { onEvent(payload) }
    }
}
