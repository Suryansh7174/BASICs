package com.kvs.basics.basics_app

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/**
 * Curated catalog of verified open-weight (ungated Apache-2.0) `.litertlm`
 * models compatible with `litertlm-android`, plus SAF user-imported bundles.
 */
object ChipsetModelCatalog {
    const val BUNDLED_MODEL_ID = "qwen3_0.6b_nothink_int4"
    const val BUNDLED_ASSETS_DIR = "models"
    private const val PREFS_NAME = "basics_chipset_prefs"
    private const val KEY_ACTIVE_MODEL_ID = "active_model_id"
    private const val KEY_PREFERRED_BACKEND = "preferred_backend"
    private const val KEY_IMPORTED_MODELS = "imported_models_json"
    private const val KEY_BUNDLED_OPTED_OUT = "bundled_model_opted_out"

    data class CatalogModelSpec(
        val id: String,
        val displayName: String,
        val family: String,
        val fileName: String,
        val downloadUrl: String,
        val sizeBytes: Long,
        val minRamMb: Int,
        val license: String,
        val summary: String,
        val recommendedNote: String,
        val defaultMaxTokens: Int = 1024,
        val isImported: Boolean = false,
    )

    val curatedCatalog: List<CatalogModelSpec> = listOf(
        CatalogModelSpec(
            id = "qwen3_0.6b_nothink_int4",
            displayName = "Qwen3 0.6B INT4 (Direct)",
            family = "Qwen3",
            fileName = "qwen3_0.6b_nothink_q4_block32_ekv1280.litertlm",
            downloadUrl = "https://huggingface.co/litert-community/Qwen3-0.6B-int4/resolve/main/qwen3_0.6b_nothink_q4_block32_ekv1280.litertlm",
            sizeBytes = 347_251_840L,
            minRamMb = 2560,
            license = "Apache-2.0",
            summary = "Pre-installed direct-answer model for fast explanations, rewrites, and Live Web synthesis.",
            recommendedNote = "Pre-installed, 3 GB+ RAM",
        ),
        CatalogModelSpec(
            id = "smollm2_360m_instruct",
            displayName = "SmolLM2 360M Instruct",
            family = "SmolLM2",
            fileName = "SmolLM2_360M_instruct.litertlm",
            downloadUrl = "https://huggingface.co/litert-community/SmolLM2-360M-Instruct/resolve/main/SmolLM2_360M_instruct.litertlm",
            sizeBytes = 373_719_040L,
            minRamMb = 2048,
            license = "Apache-2.0",
            summary = "Ultra-light 360M model suited for quick definitions, rewrites, and constrained RAM.",
            recommendedNote = "Fits 2 GB+ budget devices",
        ),
        CatalogModelSpec(
            id = "granite_4_350m_q8",
            displayName = "Granite 4.0 350M Q8",
            family = "Granite 4.0",
            fileName = "granite-4.0-350m_q8_ekv1280.litertlm",
            downloadUrl = "https://huggingface.co/litert-community/granite-4.0-350m-litert-lm/resolve/main/granite-4.0-350m_q8_ekv1280.litertlm",
            sizeBytes = 468_209_584L,
            minRamMb = 3072,
            license = "Apache-2.0",
            summary = "8-bit quantized 350M IBM Granite model tuned for structured instructions and tool calls.",
            recommendedNote = "Strong instruction focus, 4 GB+ RAM",
        ),
        CatalogModelSpec(
            id = "qwen3.5_0.8b_mixed",
            displayName = "Qwen3.5 0.8B Mixed",
            family = "Qwen3.5",
            fileName = "Qwen3.5-0.8B_mixed48_h1024.litertlm",
            downloadUrl = "https://huggingface.co/litert-community/Qwen3.5-0.8B/resolve/main/Qwen3.5-0.8B_mixed48_h1024.litertlm",
            sizeBytes = 486_539_264L,
            minRamMb = 3584,
            license = "Apache-2.0",
            summary = "Stronger reasoning and writing polish in a 0.8B footprint.",
            recommendedNote = "Recommended for 4 GB–6 GB+ RAM",
        ),
        CatalogModelSpec(
            id = "qwen3_1.7b_int4",
            displayName = "Qwen3 1.7B Dynamic INT4",
            family = "Qwen3",
            fileName = "Qwen3-1.7B_dynamic_wi4b32_afp32.litertlm",
            downloadUrl = "https://huggingface.co/litert-community/Qwen3-1.7B/resolve/main/Qwen3-1.7B_dynamic_wi4b32_afp32.litertlm",
            sizeBytes = 977_184_032L,
            minRamMb = 4096,
            license = "Apache-2.0",
            summary = "Higher-capacity 1.7B open-weight Qwen3 for deeper local reasoning on 6 GB+ RAM phones.",
            recommendedNote = "High capacity, 6 GB+ RAM",
        ),
    )

    private fun prefs(context: Context) =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun modelsDir(context: Context): File =
        File(context.applicationContext.filesDir, "models").apply { mkdirs() }

    fun getActiveModelId(context: Context): String? =
        prefs(context).getString(KEY_ACTIVE_MODEL_ID, null)?.takeIf { it.isNotBlank() }

    fun setActiveModelId(context: Context, modelId: String?) {
        prefs(context).edit().putString(KEY_ACTIVE_MODEL_ID, modelId).apply()
    }

    fun getPreferredBackend(context: Context): String =
        prefs(context).getString(KEY_PREFERRED_BACKEND, "auto") ?: "auto"

    fun setPreferredBackend(context: Context, backend: String) {
        val clean = when (backend.lowercase()) {
            "cpu", "gpu", "npu", "auto" -> backend.lowercase()
            else -> "auto"
        }
        prefs(context).edit().putString(KEY_PREFERRED_BACKEND, clean).apply()
    }

    fun getImportedModels(context: Context): List<CatalogModelSpec> {
        val raw = prefs(context).getString(KEY_IMPORTED_MODELS, null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw)
            buildList {
                for (i in 0 until arr.length()) {
                    val obj = arr.optJSONObject(i) ?: continue
                    val id = obj.optString("id")
                    val fileName = obj.optString("fileName")
                    if (id.isNotBlank() && fileName.isNotBlank()) {
                        add(
                            CatalogModelSpec(
                                id = id,
                                displayName = obj.optString("displayName", fileName),
                                family = "Custom .litertlm",
                                fileName = fileName,
                                downloadUrl = "",
                                sizeBytes = obj.optLong("sizeBytes", 0L),
                                minRamMb = 2048,
                                license = "User imported",
                                summary = "Imported directly from device storage without internet.",
                                recommendedNote = "Local sideloaded LiteRT-LM bundle",
                                isImported = true,
                            )
                        )
                    }
                }
            }
        } catch (_: Exception) {
            emptyList()
        }
    }

    fun addImportedModel(context: Context, spec: CatalogModelSpec) {
        val existing = getImportedModels(context).filterNot { it.id == spec.id } + spec
        saveImportedModels(context, existing)
    }

    fun removeImportedModel(context: Context, modelId: String) {
        val remaining = getImportedModels(context).filterNot { it.id == modelId }
        saveImportedModels(context, remaining)
    }

    private fun saveImportedModels(context: Context, list: List<CatalogModelSpec>) {
        val arr = JSONArray()
        for (item in list) {
            arr.put(
                JSONObject().apply {
                    put("id", item.id)
                    put("displayName", item.displayName)
                    put("fileName", item.fileName)
                    put("sizeBytes", item.sizeBytes)
                }
            )
        }
        prefs(context).edit().putString(KEY_IMPORTED_MODELS, arr.toString()).apply()
    }

    fun allSpecs(context: Context): List<CatalogModelSpec> =
        curatedCatalog + getImportedModels(context)

    fun findSpec(context: Context, modelId: String): CatalogModelSpec? =
        allSpecs(context).firstOrNull { it.id == modelId }

    fun resolveInstalledFile(context: Context, modelId: String): File? {
        val spec = findSpec(context, modelId) ?: return null
        val file = File(modelsDir(context), spec.fileName)
        return if (file.exists() && file.length() > 1024L) file else null
    }

    fun hasAnyInstalledActiveModel(context: Context): Boolean {
        val activeId = getActiveModelId(context)
        if (activeId != null && resolveInstalledFile(context, activeId) != null) {
            return true
        }
        return allSpecs(context).any { resolveInstalledFile(context, it.id) != null }
    }

    fun isBundledOptedOut(context: Context): Boolean =
        prefs(context).getBoolean(KEY_BUNDLED_OPTED_OUT, false)

    fun setBundledOptedOut(context: Context, optedOut: Boolean) {
        prefs(context).edit().putBoolean(KEY_BUNDLED_OPTED_OUT, optedOut).apply()
    }

    fun deleteAllModelsAndPrefs(context: Context) {
        val dir = modelsDir(context)
        dir.listFiles()?.forEach { it.delete() }
        prefs(context).edit().clear().putBoolean(KEY_BUNDLED_OPTED_OUT, true).apply()
    }
}
