import 'dart:convert';

import '../../domain/models/local_stats.dart';
import '../../domain/models/personal_fact.dart';
import 'platform_storage_web.dart'
    if (dart.library.io) 'platform_storage_io.dart' as platform_storage;

/// Persisted on-device snapshot for BASICs MVP.
class BasicsPersistedState {
  const BasicsPersistedState({
    required this.onboardingCompleted,
    required this.consentGranted,
    required this.personalFacts,
    required this.usageCounts,
    this.darkMode,
    this.liveWebEnabled = true,
  });

  factory BasicsPersistedState.initial() => BasicsPersistedState(
        onboardingCompleted: false,
        consentGranted: false,
        personalFacts: const <PersonalFact>[],
        usageCounts: LocalUsageCounts.initial(),
        darkMode: null,
        liveWebEnabled: true,
      );

  factory BasicsPersistedState.fromJson(Map<String, dynamic> json) {
    final rawFacts = (json['personalFacts'] as List<dynamic>?) ?? const [];
    return BasicsPersistedState(
      onboardingCompleted: json['onboardingCompleted'] as bool? ?? false,
      consentGranted: json['consentGranted'] as bool? ?? false,
      personalFacts: rawFacts
          .whereType<Map<String, dynamic>>()
          .map(PersonalFact.fromJson)
          .toList(),
      usageCounts: json['usageCounts'] is Map<String, dynamic>
          ? LocalUsageCounts.fromJson(
              json['usageCounts'] as Map<String, dynamic>,
            )
          : LocalUsageCounts.initial(),
      darkMode: json['darkMode'] as bool?,
      liveWebEnabled: json['liveWebEnabled'] as bool? ?? true,
    );
  }

  final bool onboardingCompleted;
  final bool consentGranted;
  final List<PersonalFact> personalFacts;
  final LocalUsageCounts usageCounts;
  final bool? darkMode;
  final bool liveWebEnabled;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'onboardingCompleted': onboardingCompleted,
        'consentGranted': consentGranted,
        'personalFacts': personalFacts.map((f) => f.toJson()).toList(),
        'usageCounts': usageCounts.toJson(),
        'darkMode': darkMode,
        'liveWebEnabled': liveWebEnabled,
      };
}

/// Encrypted Android Keystore-backed local repository (`basics_vault.enc`).
class LocalStateStore {
  Future<BasicsPersistedState> load() async {
    try {
      final raw = await platform_storage.readPersistedJson();
      if (raw == null || raw.trim().isEmpty) {
        return BasicsPersistedState.initial();
      }
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return BasicsPersistedState.fromJson(decoded);
      }
    } catch (_) {
      // Return clean state if data was reset or unreadable.
    }
    return BasicsPersistedState.initial();
  }

  Future<void> save(BasicsPersistedState state) async {
    try {
      await platform_storage.writePersistedJson(jsonEncode(state.toJson()));
    } catch (_) {
      // Avoid throwing uncaught storage exceptions in UI.
    }
  }

  Future<void> deleteAll() async {
    try {
      await platform_storage.deleteAllPersistedJson();
    } catch (_) {
      // Best-effort cleanup.
    }
  }
}
