/// Device hardware capabilities inspected by [ChipsetProfiler] on Android.
class ChipsetProfile {
  const ChipsetProfile({
    required this.deviceLabel,
    required this.socLabel,
    required this.supportedAbis,
    required this.cpuCores,
    required this.totalRamMb,
    required this.availRamMb,
    required this.freeStorageMb,
    required this.isLowRamDevice,
    required this.isEmulator,
    required this.hasVulkan,
    required this.vulkanVersionLabel,
    required this.hasOpenCl,
    required this.hasNpuDispatchLib,
    required this.npuDetailLabel,
    required this.recommendedBackend,
    required this.recommendedMaxModelMb,
    required this.recommendedThreadCount,
  });

  factory ChipsetProfile.unavailable() => const ChipsetProfile(
        deviceLabel: 'Local device',
        socLabel: 'Non-Android test runtime',
        supportedAbis: <String>[],
        cpuCores: 4,
        totalRamMb: 4096,
        availRamMb: 2048,
        freeStorageMb: 4096,
        isLowRamDevice: false,
        isEmulator: false,
        hasVulkan: false,
        vulkanVersionLabel: 'Unavailable',
        hasOpenCl: false,
        hasNpuDispatchLib: false,
        npuDetailLabel: 'CPU path',
        recommendedBackend: 'cpu',
        recommendedMaxModelMb: 360,
        recommendedThreadCount: 3,
      );

  factory ChipsetProfile.fromMap(Map<dynamic, dynamic> map) {
    final abis = (map['supportedAbis'] as List<dynamic>? ?? const <dynamic>[])
        .map((e) => e.toString())
        .toList();
    return ChipsetProfile(
      deviceLabel: map['deviceLabel']?.toString() ?? 'Android Device',
      socLabel: map['socLabel']?.toString() ?? 'Unknown SoC',
      supportedAbis: abis,
      cpuCores: (map['cpuCores'] as num?)?.toInt() ?? 4,
      totalRamMb: (map['totalRamMb'] as num?)?.toInt() ?? 0,
      availRamMb: (map['availRamMb'] as num?)?.toInt() ?? 0,
      freeStorageMb: (map['freeStorageMb'] as num?)?.toInt() ?? 0,
      isLowRamDevice: map['isLowRamDevice'] as bool? ?? false,
      isEmulator: map['isEmulator'] as bool? ?? false,
      hasVulkan: map['hasVulkan'] as bool? ?? false,
      vulkanVersionLabel: map['vulkanVersionLabel']?.toString() ?? 'Not exposed',
      hasOpenCl: map['hasOpenCl'] as bool? ?? false,
      hasNpuDispatchLib: map['hasNpuDispatchLib'] as bool? ?? false,
      npuDetailLabel: map['npuDetailLabel']?.toString() ?? 'CPU fallback',
      recommendedBackend: map['recommendedBackend']?.toString() ?? 'cpu',
      recommendedMaxModelMb:
          (map['recommendedMaxModelMb'] as num?)?.toInt() ?? 360,
      recommendedThreadCount:
          (map['recommendedThreadCount'] as num?)?.toInt() ?? 3,
    );
  }

  final String deviceLabel;
  final String socLabel;
  final List<String> supportedAbis;
  final int cpuCores;
  final int totalRamMb;
  final int availRamMb;
  final int freeStorageMb;
  final bool isLowRamDevice;
  final bool isEmulator;
  final bool hasVulkan;
  final String vulkanVersionLabel;
  final bool hasOpenCl;
  final bool hasNpuDispatchLib;
  final String npuDetailLabel;
  final String recommendedBackend;
  final int recommendedMaxModelMb;
  final int recommendedThreadCount;

  String get totalRamFormatted =>
      '${(totalRamMb / 1024.0).toStringAsFixed(1)} GB RAM';
}

/// Curated or locally imported `.litertlm` model entry.
class LocalChipsetModel {
  const LocalChipsetModel({
    required this.id,
    required this.displayName,
    required this.family,
    required this.fileName,
    required this.expectedBytes,
    required this.installedBytes,
    required this.isInstalled,
    required this.isActive,
    required this.isLoaded,
    required this.isDownloading,
    required this.minRamMb,
    required this.license,
    required this.summary,
    required this.recommendedNote,
    this.isImported = false,
    this.hasBundledAsset = false,
    required this.supportedBackends,
    required this.maxContextTokens,
  });

  factory LocalChipsetModel.fromMap(Map<dynamic, dynamic> map) {
    final backends =
        (map['supportedBackends'] as List<dynamic>? ?? const <dynamic>[])
            .map((e) => e.toString())
            .toList();
    return LocalChipsetModel(
      id: map['id']?.toString() ?? '',
      displayName: map['displayName']?.toString() ?? '',
      family: map['family']?.toString() ?? '',
      fileName: map['fileName']?.toString() ?? '',
      expectedBytes: (map['expectedBytes'] as num?)?.toInt() ?? 0,
      installedBytes: (map['installedBytes'] as num?)?.toInt() ?? 0,
      isInstalled: map['isInstalled'] as bool? ?? false,
      isActive: map['isActive'] as bool? ?? false,
      isLoaded: map['isLoaded'] as bool? ?? false,
      isDownloading: map['isDownloading'] as bool? ?? false,
      minRamMb: (map['minRamMb'] as num?)?.toInt() ?? 2048,
      license: map['license']?.toString() ?? 'Apache-2.0',
      summary: map['summary']?.toString() ?? '',
      recommendedNote: map['recommendedNote']?.toString() ?? '',
      isImported: map['isImported'] as bool? ?? false,
      hasBundledAsset: map['hasBundledAsset'] as bool? ?? false,
      supportedBackends: backends,
      maxContextTokens: (map['maxContextTokens'] as num?)?.toInt() ?? 1024,
    );
  }

  final String id;
  final String displayName;
  final String family;
  final String fileName;
  final int expectedBytes;
  final int installedBytes;
  final bool isInstalled;
  final bool isActive;
  final bool isLoaded;
  final bool isDownloading;
  final int minRamMb;
  final String license;
  final String summary;
  final String recommendedNote;
  final bool isImported;
  final bool hasBundledAsset;
  final List<String> supportedBackends;
  final int maxContextTokens;

  int get sizeMb => ((expectedBytes > 0 ? expectedBytes : installedBytes) /
          (1024 * 1024))
      .round();

  bool fitsRam(int totalRamMb) => totalRamMb == 0 || totalRamMb >= minRamMb;
}

class ModelCatalogState {
  const ModelCatalogState({
    required this.activeModelId,
    required this.loadedModelId,
    required this.loadedBackend,
    required this.preferredBackend,
    required this.downloadingModelId,
    this.canRestoreBundled = false,
    required this.models,
  });

  factory ModelCatalogState.empty() => const ModelCatalogState(
        activeModelId: null,
        loadedModelId: null,
        loadedBackend: null,
        preferredBackend: 'auto',
        downloadingModelId: null,
        canRestoreBundled: false,
        models: <LocalChipsetModel>[],
      );

  factory ModelCatalogState.fromMap(Map<dynamic, dynamic> map) {
    final raw = (map['models'] as List<dynamic>? ?? const <dynamic>[]);
    return ModelCatalogState(
      activeModelId: map['activeModelId']?.toString(),
      loadedModelId: map['loadedModelId']?.toString(),
      loadedBackend: map['loadedBackend']?.toString(),
      preferredBackend: map['preferredBackend']?.toString() ?? 'auto',
      downloadingModelId: map['downloadingModelId']?.toString(),
      canRestoreBundled: map['canRestoreBundled'] as bool? ?? false,
      models: raw
          .whereType<Map<dynamic, dynamic>>()
          .map(LocalChipsetModel.fromMap)
          .toList(),
    );
  }

  final String? activeModelId;
  final String? loadedModelId;
  final String? loadedBackend;
  final String preferredBackend;
  final String? downloadingModelId;
  final bool canRestoreBundled;
  final List<LocalChipsetModel> models;

  LocalChipsetModel? get activeModel {
    if (activeModelId != null) {
      for (final m in models) {
        if (m.id == activeModelId && m.isInstalled) return m;
      }
    }
    for (final m in models) {
      if (m.isInstalled) return m;
    }
    return null;
  }

  bool get hasReadyModel => activeModel != null;
}

class ModelDownloadProgress {
  const ModelDownloadProgress({
    required this.modelId,
    required this.downloadedBytes,
    required this.totalBytes,
    required this.state,
    this.error,
  });

  final String modelId;
  final int downloadedBytes;
  final int totalBytes;
  final String state;
  final String? error;

  double get fraction =>
      totalBytes > 0 ? (downloadedBytes / totalBytes).clamp(0.0, 1.0) : 0.0;
}

/// Real on-device inference benchmark telemetry reported by LiteRT-LM.
class ChipsetBenchmarkTelemetry {
  const ChipsetBenchmarkTelemetry({
    required this.backendUsed,
    required this.elapsedSeconds,
    required this.ttftSeconds,
    required this.prefillTokens,
    required this.decodeTokens,
    required this.prefillTokPerSec,
    required this.decodeTokPerSec,
    required this.toolsUsed,
  });

  final String backendUsed;
  final double elapsedSeconds;
  final double ttftSeconds;
  final int prefillTokens;
  final int decodeTokens;
  final double prefillTokPerSec;
  final double decodeTokPerSec;
  final List<String> toolsUsed;

  String get summaryLine {
    final parts = <String>[backendUsed];
    if (decodeTokPerSec > 0.1) {
      parts.add('${decodeTokPerSec.toStringAsFixed(1)} tok/s');
    } else if (elapsedSeconds > 0) {
      parts.add('${elapsedSeconds.toStringAsFixed(1)}s');
    }
    if (toolsUsed.isNotEmpty) {
      parts.add('${toolsUsed.length} local tool${toolsUsed.length == 1 ? '' : 's'}');
    }
    return parts.join(', ');
  }
}
