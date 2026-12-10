import 'package:flutter/services.dart';

import '../../domain/models/chipset_models.dart';

class ChipsetEvent {
  const ChipsetEvent({
    required this.type,
    required this.raw,
  });

  final String type;
  final Map<dynamic, dynamic> raw;
}

class ModelLoadResult {
  const ModelLoadResult({
    required this.success,
    this.modelId,
    this.backendUsed,
    this.initSeconds = 0.0,
    this.fallbackNote,
    this.error,
  });

  final bool success;
  final String? modelId;
  final String? backendUsed;
  final double initSeconds;
  final String? fallbackNote;
  final String? error;
}

class ModelImportResult {
  const ModelImportResult({
    required this.imported,
    this.cancelled = false,
    this.modelId,
    this.displayName,
    this.error,
  });

  final bool imported;
  final bool cancelled;
  final String? modelId;
  final String? displayName;
  final String? error;
}

/// Flutter platform channel bridge to Android ChipsetProfiler, ModelManager,
/// and LiteRtInferenceManager (`com.google.ai.edge.litertlm`).
class AndroidChipsetBridge {
  static const MethodChannel _channel = MethodChannel('com.kvs.basics/chipset');

  void listenForEvents(void Function(ChipsetEvent event) onEvent) {
    try {
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'onChipsetEvent' && call.arguments is Map) {
          final map = call.arguments as Map<dynamic, dynamic>;
          onEvent(
            ChipsetEvent(
              type: map['type']?.toString() ?? '',
              raw: map,
            ),
          );
        }
      });
    } catch (_) {
      // Non-binding pure Dart test environments skip platform channel binding cleanly.
    }
  }

  Future<ChipsetProfile> getChipsetProfile() async {
    try {
      final raw = await _channel.invokeMethod<dynamic>('getChipsetProfile');
      if (raw is Map<dynamic, dynamic>) {
        return ChipsetProfile.fromMap(raw);
      }
    } catch (_) {}
    return ChipsetProfile.unavailable();
  }

  Future<ModelCatalogState> getModelCatalog() async {
    try {
      final raw = await _channel.invokeMethod<dynamic>('getModelCatalog');
      if (raw is Map<dynamic, dynamic>) {
        return ModelCatalogState.fromMap(raw);
      }
    } catch (_) {}
    return ModelCatalogState.empty();
  }

  Future<bool> downloadModel(String modelId) async {
    try {
      final res = await _channel.invokeMethod<bool>(
        'downloadModel',
        <String, dynamic>{'modelId': modelId},
      );
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> cancelDownload() async {
    try {
      await _channel.invokeMethod<bool>('cancelDownload');
    } catch (_) {}
  }

  Future<bool> restoreBundledModel() async {
    try {
      final res = await _channel.invokeMethod<bool>('restoreBundledModel');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<ModelImportResult> importLocalModel() async {
    try {
      final raw = await _channel.invokeMethod<dynamic>('importLocalModel');
      if (raw is Map<dynamic, dynamic>) {
        return ModelImportResult(
          imported: raw['imported'] as bool? ?? false,
          cancelled: raw['cancelled'] as bool? ?? false,
          modelId: raw['modelId']?.toString(),
          displayName: raw['displayName']?.toString(),
          error: raw['error']?.toString(),
        );
      }
    } catch (e) {
      return ModelImportResult(imported: false, error: e.toString());
    }
    return const ModelImportResult(imported: false);
  }

  Future<bool> deleteModel(String modelId) async {
    try {
      final res = await _channel.invokeMethod<bool>(
        'deleteModel',
        <String, dynamic>{'modelId': modelId},
      );
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> setActiveModel(String? modelId) async {
    try {
      await _channel.invokeMethod<bool>(
        'setActiveModel',
        <String, dynamic>{'modelId': modelId},
      );
    } catch (_) {}
  }

  Future<void> setPreferredBackend(String backend) async {
    try {
      await _channel.invokeMethod<bool>(
        'setPreferredBackend',
        <String, dynamic>{'backend': backend},
      );
    } catch (_) {}
  }

  Future<ModelLoadResult> loadModel(String modelId, {String? backend}) async {
    try {
      final raw = await _channel.invokeMethod<dynamic>(
        'loadModel',
        <String, dynamic>{
          'modelId': modelId,
          if (backend != null) 'backend': backend,
        },
      );
      if (raw is Map<dynamic, dynamic>) {
        return ModelLoadResult(
          success: raw['success'] as bool? ?? false,
          modelId: raw['modelId']?.toString(),
          backendUsed: raw['backendUsed']?.toString(),
          initSeconds: (raw['initSeconds'] as num?)?.toDouble() ?? 0.0,
          fallbackNote: raw['fallbackNote']?.toString(),
          error: raw['error']?.toString(),
        );
      }
    } catch (e) {
      return ModelLoadResult(success: false, error: e.toString());
    }
    return const ModelLoadResult(
      success: false,
      error: 'Chipset runtime unavailable on this platform.',
    );
  }

  Future<void> unloadModel() async {
    try {
      await _channel.invokeMethod<bool>('unloadModel');
    } catch (_) {}
  }

  Future<bool> generateReply({
    required String requestId,
    required String modelId,
    required String prompt,
    required String systemInstruction,
    String? backend,
    int maxOutputTokens = 512,
    double temperature = 0.25,
  }) async {
    try {
      final res = await _channel.invokeMethod<bool>(
        'generateReply',
        <String, dynamic>{
          'requestId': requestId,
          'modelId': modelId,
          'prompt': prompt,
          'systemInstruction': systemInstruction,
          'maxOutputTokens': maxOutputTokens,
          'temperature': temperature,
          if (backend != null) 'backend': backend,
        },
      );
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> cancelGeneration() async {
    try {
      await _channel.invokeMethod<bool>('cancelGeneration');
    } catch (_) {}
  }
}
