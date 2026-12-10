import 'package:flutter/services.dart';

/// Curated target application entry resolved via narrow manifest `<queries>`.
class AllowedTargetApp {
  const AllowedTargetApp({
    required this.packageId,
    required this.displayName,
    required this.compatibilityStatus,
    required this.isInstalled,
    required this.isSelected,
    this.installedVersion,
  });

  factory AllowedTargetApp.fromMap(Map<dynamic, dynamic> map) {
    return AllowedTargetApp(
      packageId: map['packageId']?.toString() ?? '',
      displayName: map['displayName']?.toString() ?? '',
      compatibilityStatus: map['compatibilityStatus']?.toString() ?? '',
      isInstalled: map['isInstalled'] as bool? ?? false,
      isSelected: map['isSelected'] as bool? ?? false,
      installedVersion: map['installedVersion']?.toString(),
    );
  }

  final String packageId;
  final String displayName;
  final String compatibilityStatus;
  final bool isInstalled;
  final bool isSelected;
  final String? installedVersion;

  AllowedTargetApp copyWith({bool? isSelected}) {
    return AllowedTargetApp(
      packageId: packageId,
      displayName: displayName,
      compatibilityStatus: compatibilityStatus,
      isInstalled: isInstalled,
      isSelected: isSelected ?? this.isSelected,
      installedVersion: installedVersion,
    );
  }
}

/// Current Android-side state for the optional AI-app suggestions feature.
class AccessibilityFeatureState {
  const AccessibilityFeatureState({
    required this.serviceEnabledInSystem,
    required this.consentGiven,
    required this.isPausedNow,
    required this.pausedIndefinitely,
    required this.remainingPauseMinutes,
    required this.notificationsPermitted,
    required this.allowedApps,
  });

  factory AccessibilityFeatureState.initial() =>
      const AccessibilityFeatureState(
        serviceEnabledInSystem: false,
        consentGiven: false,
        isPausedNow: false,
        pausedIndefinitely: false,
        remainingPauseMinutes: 0,
        notificationsPermitted: true,
        allowedApps: <AllowedTargetApp>[],
      );

  factory AccessibilityFeatureState.fromMap(Map<dynamic, dynamic> map) {
    final rawApps = (map['allowedApps'] as List<dynamic>?) ?? const <dynamic>[];
    return AccessibilityFeatureState(
      serviceEnabledInSystem: map['serviceEnabledInSystem'] as bool? ?? false,
      consentGiven: map['consentGiven'] as bool? ?? false,
      isPausedNow: map['isPausedNow'] as bool? ?? false,
      pausedIndefinitely: map['pausedIndefinitely'] as bool? ?? false,
      remainingPauseMinutes:
          (map['remainingPauseMinutes'] as num?)?.toInt() ?? 0,
      notificationsPermitted: map['notificationsPermitted'] as bool? ?? true,
      allowedApps: rawApps
          .whereType<Map<dynamic, dynamic>>()
          .map(AllowedTargetApp.fromMap)
          .toList(),
    );
  }

  final bool serviceEnabledInSystem;
  final bool consentGiven;
  final bool isPausedNow;
  final bool pausedIndefinitely;
  final int remainingPauseMinutes;
  final bool notificationsPermitted;
  final List<AllowedTargetApp> allowedApps;

  int get selectedCount => allowedApps.where((a) => a.isSelected).length;

  bool get isActivelyWatching =>
      serviceEnabledInSystem &&
      consentGiven &&
      !isPausedNow &&
      selectedCount > 0;

  String get summaryLabel {
    if (!serviceEnabledInSystem) return 'Off in Android settings';
    if (pausedIndefinitely) return 'Paused until resumed';
    if (isPausedNow) {
      return remainingPauseMinutes > 0
          ? 'Paused (~$remainingPauseMinutes min left)'
          : 'Paused for 1 hour';
    }
    if (selectedCount == 0) return 'Enabled — no AI apps selected';
    return 'Active · $selectedCount app${selectedCount == 1 ? '' : 's'} selected';
  }
}

/// Platform channel bridge to Android's opt-in AccessibilityService controls.
class AndroidAccessibilityBridge {
  static const MethodChannel _channel =
      MethodChannel('com.kvs.basics/accessibility');

  Future<AccessibilityFeatureState> getState() async {
    try {
      final raw =
          await _channel.invokeMethod<dynamic>('getAccessibilityState');
      if (raw is Map<dynamic, dynamic>) {
        return AccessibilityFeatureState.fromMap(raw);
      }
    } catch (_) {
      // Pure Dart / desktop environments return default-off state.
    }
    return AccessibilityFeatureState.initial();
  }

  Future<AccessibilityFeatureState> grantConsentAndPrepareNotifications() async {
    try {
      final raw = await _channel
          .invokeMethod<dynamic>('grantConsentAndPrepareNotifications');
      if (raw is Map<dynamic, dynamic>) {
        return AccessibilityFeatureState.fromMap(raw);
      }
    } catch (_) {}
    return AccessibilityFeatureState.initial();
  }

  Future<bool> openAndroidAccessibilitySettings() async {
    try {
      final res =
          await _channel.invokeMethod<bool>('openAndroidAccessibilitySettings');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openTurnOffInSettings() async {
    try {
      final res = await _channel.invokeMethod<bool>('openTurnOffInSettings');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<AccessibilityFeatureState> setPackageEnabled(
    String packageId,
    bool enabled,
  ) async {
    try {
      final raw = await _channel.invokeMethod<dynamic>(
        'setPackageEnabled',
        <String, dynamic>{'packageId': packageId, 'enabled': enabled},
      );
      if (raw is Map<dynamic, dynamic>) {
        return AccessibilityFeatureState.fromMap(raw);
      }
    } catch (_) {}
    return getState();
  }

  Future<AccessibilityFeatureState> pauseForOneHour() async {
    try {
      final raw = await _channel.invokeMethod<dynamic>('pauseForOneHour');
      if (raw is Map<dynamic, dynamic>) {
        return AccessibilityFeatureState.fromMap(raw);
      }
    } catch (_) {}
    return getState();
  }

  Future<AccessibilityFeatureState> pauseIndefinitely() async {
    try {
      final raw = await _channel.invokeMethod<dynamic>('pauseIndefinitely');
      if (raw is Map<dynamic, dynamic>) {
        return AccessibilityFeatureState.fromMap(raw);
      }
    } catch (_) {}
    return getState();
  }

  Future<AccessibilityFeatureState> resumeSuggestions() async {
    try {
      final raw = await _channel.invokeMethod<dynamic>('resumeSuggestions');
      if (raw is Map<dynamic, dynamic>) {
        return AccessibilityFeatureState.fromMap(raw);
      }
    } catch (_) {}
    return getState();
  }
}
