package com.kvs.basics.basics_app

import android.app.ActivityManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.PowerManager
import android.os.StatFs
import java.io.File

/**
 * Device "Cookbook" hardware inspector adapted cleanly for Android phones.
 * Uses only public Android Build, ActivityManager, StatFs, and PackageManager
 * APIs plus vendor driver library checks—never fabricates unavailable NPU specs.
 */
object ChipsetProfiler {
    data class HardwareSummary(
        val deviceLabel: String,
        val socLabel: String,
        val supportedAbis: List<String>,
        val cpuCores: Int,
        val totalRamMb: Long,
        val availRamMb: Long,
        val freeStorageMb: Long,
        val isLowRamDevice: Boolean,
        val isEmulator: Boolean,
        val hasVulkan: Boolean,
        val vulkanVersionLabel: String,
        val hasOpenCl: Boolean,
        val hasNpuDispatchLib: Boolean,
        val npuDetailLabel: String,
        val recommendedBackend: String,
        val recommendedMaxModelMb: Int,
        val recommendedThreadCount: Int,
    ) {
        fun toMap(): Map<String, Any> = mapOf(
            "deviceLabel" to deviceLabel,
            "socLabel" to socLabel,
            "supportedAbis" to supportedAbis,
            "cpuCores" to cpuCores,
            "totalRamMb" to totalRamMb,
            "availRamMb" to availRamMb,
            "freeStorageMb" to freeStorageMb,
            "isLowRamDevice" to isLowRamDevice,
            "isEmulator" to isEmulator,
            "hasVulkan" to hasVulkan,
            "vulkanVersionLabel" to vulkanVersionLabel,
            "hasOpenCl" to hasOpenCl,
            "hasNpuDispatchLib" to hasNpuDispatchLib,
            "npuDetailLabel" to npuDetailLabel,
            "recommendedBackend" to recommendedBackend,
            "recommendedMaxModelMb" to recommendedMaxModelMb,
            "recommendedThreadCount" to recommendedThreadCount,
        )
    }

    fun inspect(context: Context): HardwareSummary {
        val am = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val memInfo = ActivityManager.MemoryInfo()
        am.getMemoryInfo(memInfo)

        val totalRamMb = memInfo.totalMem / (1024L * 1024L)
        val availRamMb = memInfo.availMem / (1024L * 1024L)
        val isLowRam = am.isLowRamDevice || totalRamMb <= 3072L

        val modelsDir = File(context.filesDir, "models").apply { mkdirs() }
        val stat = StatFs(modelsDir.absolutePath)
        val freeStorageMb = stat.availableBytes / (1024L * 1024L)

        val manufacturer = Build.MANUFACTURER.orEmpty().trim()
        val model = Build.MODEL.orEmpty().trim()
        val deviceLabel = if (model.startsWith(manufacturer, ignoreCase = true)) {
            model
        } else {
            "$manufacturer $model".trim()
        }.ifEmpty { "Android Device" }

        val isEmulator = Build.FINGERPRINT.contains("generic", ignoreCase = true) ||
            Build.FINGERPRINT.contains("emulator", ignoreCase = true) ||
            Build.HARDWARE.contains("ranchu", ignoreCase = true) ||
            Build.HARDWARE.contains("goldfish", ignoreCase = true) ||
            Build.MODEL.contains("sdk_gphone", ignoreCase = true)

        val socLabel = resolveSocLabel(isEmulator)
        val abis = Build.SUPPORTED_ABIS?.toList() ?: emptyList()
        val cores = Runtime.getRuntime().availableProcessors().coerceAtLeast(1)
        val thermalSevere = isThermallyConstrained(context)
        val recThreads = when {
            thermalSevere -> cores.coerceAtMost(2)
            cores >= 8 -> 4
            cores >= 4 -> 3
            else -> cores
        }

        val pm = context.packageManager
        val hasVulkan = pm.hasSystemFeature(PackageManager.FEATURE_VULKAN_HARDWARE_LEVEL)
        val vulkanVersion = if (hasVulkan && Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            val info = pm.systemAvailableFeatures.firstOrNull {
                it.name == PackageManager.FEATURE_VULKAN_HARDWARE_VERSION
            }
            if (info != null && info.version > 0) {
                val major = (info.version shr 22) and 0x3FF
                val minor = (info.version shr 12) and 0x3FF
                "Vulkan $major.$minor"
            } else {
                "Vulkan available"
            }
        } else {
            "Not exposed"
        }

        val hasOpenCl = detectOpenClSupport()

        val nativeLibDir = context.applicationInfo.nativeLibraryDir
        val hasBundledNpuDispatch = nativeLibDir != null && File(nativeLibDir).listFiles()
            ?.any { it.name.contains("LiteRtDispatch", ignoreCase = true) } == true

        val hasQualcommQnn = listOf(
            "/vendor/lib64/libQnnHtp.so",
            "/odm/lib64/libQnnHtp.so",
        ).any { File(it).exists() }

        val hasMediaTekApu = listOf(
            "/vendor/lib64/libneuron_adapter.so",
            "/vendor/lib64/libnir_neon_driver.so",
        ).any { File(it).exists() }

        val npuDetail = when {
            isEmulator -> "Emulator CPU environment (hardware NPU unavailable)"
            hasBundledNpuDispatch -> "Vendor LiteRT NPU dispatch library active"
            hasQualcommQnn -> "Qualcomm QNN hardware detected (SoC-compiled .litertlm dispatch needed)"
            hasMediaTekApu -> "MediaTek APU hardware detected (NeuroPilot .litertlm dispatch needed)"
            else -> "Using chipset GPU/CPU path"
        }

        val recommendedBackend = when {
            hasBundledNpuDispatch && !isEmulator -> "npu"
            hasOpenCl && !isEmulator -> "gpu"
            else -> "cpu"
        }

        val maxRecommendedMb = when {
            totalRamMb >= 7500L -> 1200
            totalRamMb >= 5500L -> 700
            totalRamMb >= 3500L -> 480
            totalRamMb >= 2500L -> 360
            else -> 260
        }

        return HardwareSummary(
            deviceLabel = deviceLabel,
            socLabel = socLabel,
            supportedAbis = abis,
            cpuCores = cores,
            totalRamMb = totalRamMb,
            availRamMb = availRamMb,
            freeStorageMb = freeStorageMb,
            isLowRamDevice = isLowRam,
            isEmulator = isEmulator,
            hasVulkan = hasVulkan,
            vulkanVersionLabel = vulkanVersion,
            hasOpenCl = hasOpenCl,
            hasNpuDispatchLib = hasBundledNpuDispatch,
            npuDetailLabel = npuDetail,
            recommendedBackend = recommendedBackend,
            recommendedMaxModelMb = maxRecommendedMb,
            recommendedThreadCount = recThreads,
        )
    }

    private fun resolveSocLabel(isEmulator: Boolean): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val mfg = Build.SOC_MANUFACTURER.orEmpty().trim()
            val mod = Build.SOC_MODEL.orEmpty().trim()
            val combined = "$mfg $mod".trim()
            if (combined.isNotEmpty() && !combined.equals("unknown", ignoreCase = true)) {
                return if (isEmulator) "$combined (Emulator)" else combined
            }
        }
        val hw = Build.HARDWARE.orEmpty().trim()
        val board = Build.BOARD.orEmpty().trim()
        val fallback = listOf(hw, board).filter { it.isNotEmpty() && it != "unknown" }
            .distinct()
            .joinToString(" / ")
        return fallback.ifEmpty { "Unknown ARM64/x86_64 SoC" }
    }

    private fun detectOpenClSupport(): Boolean {
        val candidatePaths = listOf(
            "/vendor/lib64/libOpenCL.so",
            "/system/vendor/lib64/libOpenCL.so",
            "/vendor/lib64/libOpenCL_adreno.so",
            "/vendor/lib64/egl/libGLES_mali.so",
            "/vendor/lib64/libOpenCL-pixel.so",
        )
        if (candidatePaths.any { File(it).exists() }) return true

        val publicLibFiles = listOf(
            "/vendor/etc/public.libraries.txt",
            "/vendor/etc/public.libraries-qti.txt",
            "/system/etc/public.libraries.txt",
        )
        for (path in publicLibFiles) {
            try {
                val f = File(path)
                if (f.isFile && f.canRead()) {
                    val content = f.readText()
                    if (content.contains("libOpenCL", ignoreCase = true) ||
                        content.contains("libGLES_mali", ignoreCase = true)
                    ) {
                        return true
                    }
                }
            } catch (_: Throwable) {
            }
        }

        return try {
            System.loadLibrary("OpenCL")
            true
        } catch (_: Throwable) {
            false
        }
    }

    private fun isThermallyConstrained(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return false
        return try {
            val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
            val status = pm?.currentThermalStatus ?: PowerManager.THERMAL_STATUS_NONE
            status >= PowerManager.THERMAL_STATUS_SEVERE
        } catch (_: Throwable) {
            false
        }
    }
}
