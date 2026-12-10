import 'dart:convert';

import 'package:basics_app/data/repositories/local_state_store.dart';
import 'package:basics_app/data/services/android_accessibility_bridge.dart';
import 'package:basics_app/data/services/android_chipset_bridge.dart';
import 'package:basics_app/data/services/android_intent_bridge.dart';
import 'package:basics_app/domain/models/chipset_models.dart';
import 'package:basics_app/domain/engine/background_route_evaluator.dart';
import 'package:basics_app/domain/engine/basics_router.dart';
import 'package:basics_app/domain/engine/sensitive_draft_filter.dart';
import 'package:basics_app/domain/models/personal_fact.dart';
import 'package:basics_app/ui/core/theme.dart';
import 'package:basics_app/ui/features/ask/view_models/basics_view_model.dart';
import 'package:basics_app/ui/features/settings_sources/views/accessibility_settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryStore extends LocalStateStore {
  BasicsPersistedState state = BasicsPersistedState.initial();
  bool deleted = false;

  @override
  Future<BasicsPersistedState> load() async => state;

  @override
  Future<void> save(BasicsPersistedState s) async {
    state = s;
  }

  @override
  Future<void> deleteAll() async {
    deleted = true;
    state = BasicsPersistedState.initial();
  }
}

class _FakeIntentBridge extends AndroidIntentBridge {
  @override
  Future<IncomingTextPayload?> consumeInitialIntent() async => null;

  @override
  Future<String?> consumeInitialRoute() async => null;
}

class _FakeChipsetBridge extends AndroidChipsetBridge {
  @override
  void listenForEvents(void Function(ChipsetEvent event) onEvent) {}

  @override
  Future<ChipsetProfile> getChipsetProfile() async =>
      ChipsetProfile.unavailable();

  @override
  Future<ModelCatalogState> getModelCatalog() async =>
      ModelCatalogState.empty();

  @override
  Future<void> cancelGeneration() async {}

  @override
  Future<void> cancelDownload() async {}

  @override
  Future<void> unloadModel() async {}
}

class _FakeAccessibilityBridge extends AndroidAccessibilityBridge {
  AccessibilityFeatureState current = const AccessibilityFeatureState(
    serviceEnabledInSystem: false,
    consentGiven: false,
    isPausedNow: false,
    pausedIndefinitely: false,
    remainingPauseMinutes: 0,
    notificationsPermitted: true,
    allowedApps: <AllowedTargetApp>[
      AllowedTargetApp(
        packageId: 'com.kvs.basics.fakeeditor',
        displayName: 'BASICs Fake AI Editor (Test App)',
        compatibilityStatus: 'Verified local test target',
        isInstalled: true,
        installedVersion: '1.0',
        isSelected: false,
      ),
      AllowedTargetApp(
        packageId: 'com.openai.chatgpt',
        displayName: 'ChatGPT',
        compatibilityStatus: 'Experimental — untested on this install',
        isInstalled: false,
        isSelected: false,
      ),
    ],
  );

  bool openedSettings = false;
  bool openedTurnOff = false;

  @override
  Future<AccessibilityFeatureState> getState() async => current;

  @override
  Future<AccessibilityFeatureState> grantConsentAndPrepareNotifications() async {
    current = AccessibilityFeatureState(
      serviceEnabledInSystem: current.serviceEnabledInSystem,
      consentGiven: true,
      isPausedNow: current.isPausedNow,
      pausedIndefinitely: current.pausedIndefinitely,
      remainingPauseMinutes: current.remainingPauseMinutes,
      notificationsPermitted: true,
      allowedApps: current.allowedApps,
    );
    return current;
  }

  @override
  Future<bool> openAndroidAccessibilitySettings() async {
    if (!current.consentGiven) return false;
    openedSettings = true;
    return true;
  }

  @override
  Future<bool> openTurnOffInSettings() async {
    openedTurnOff = true;
    return true;
  }

  @override
  Future<AccessibilityFeatureState> setPackageEnabled(
    String packageId,
    bool enabled,
  ) async {
    current = AccessibilityFeatureState(
      serviceEnabledInSystem: current.serviceEnabledInSystem,
      consentGiven: current.consentGiven,
      isPausedNow: current.isPausedNow,
      pausedIndefinitely: current.pausedIndefinitely,
      remainingPauseMinutes: current.remainingPauseMinutes,
      notificationsPermitted: current.notificationsPermitted,
      allowedApps: current.allowedApps
          .map((a) => a.packageId == packageId ? a.copyWith(isSelected: enabled) : a)
          .toList(),
    );
    return current;
  }

  @override
  Future<AccessibilityFeatureState> pauseForOneHour() async {
    current = AccessibilityFeatureState(
      serviceEnabledInSystem: current.serviceEnabledInSystem,
      consentGiven: current.consentGiven,
      isPausedNow: true,
      pausedIndefinitely: false,
      remainingPauseMinutes: 60,
      notificationsPermitted: current.notificationsPermitted,
      allowedApps: current.allowedApps,
    );
    return current;
  }

  @override
  Future<AccessibilityFeatureState> pauseIndefinitely() async {
    current = AccessibilityFeatureState(
      serviceEnabledInSystem: current.serviceEnabledInSystem,
      consentGiven: current.consentGiven,
      isPausedNow: true,
      pausedIndefinitely: true,
      remainingPauseMinutes: -1,
      notificationsPermitted: current.notificationsPermitted,
      allowedApps: current.allowedApps,
    );
    return current;
  }

  @override
  Future<AccessibilityFeatureState> resumeSuggestions() async {
    current = AccessibilityFeatureState(
      serviceEnabledInSystem: current.serviceEnabledInSystem,
      consentGiven: current.consentGiven,
      isPausedNow: false,
      pausedIndefinitely: false,
      remainingPauseMinutes: 0,
      notificationsPermitted: current.notificationsPermitted,
      allowedApps: current.allowedApps,
    );
    return current;
  }
}

void main() {
  group('SensitiveDraftFilter & BackgroundRouteEvaluator (uses single BasicsRouter)', () {
    test('rejects passwords, OTPs, payment numbers, and API keys immediately', () {
      expect(SensitiveDraftFilter.isSensitiveText('myPassword123'), isTrue);
      expect(SensitiveDraftFilter.isSensitiveText('use otp 482910'), isTrue);
      expect(SensitiveDraftFilter.isSensitiveText('482910'), isTrue);
      expect(SensitiveDraftFilter.isSensitiveText('4532 1122 3344 5566'), isTrue);
      expect(SensitiveDraftFilter.isSensitiveText('sk-proj1234567890abcdef'), isTrue);
      expect(SensitiveDraftFilter.isSensitiveText('AIzaSyA1234567890abcdef'), isTrue);
      expect(SensitiveDraftFilter.isSensitiveText('what is 25 * 4?'), isFalse);
      expect(SensitiveDraftFilter.isSensitiveText("What is Ohm's law?"), isFalse);
    });

    test('matches only answerable local routes without returning raw draft or fake certainty', () {
      final routerWithoutFacts = BasicsRouter();
      expect(
        BackgroundRouteEvaluator.evaluate(routerWithoutFacts, 'What name did I save?').matched,
        isFalse,
      );

      final routerWithFacts = BasicsRouter(
        initialFacts: const [
          PersonalFact(
            id: 'f1',
            label: 'Name',
            value: 'Rhea',
            updatedAtIso: '2026-12-06T10:00:00',
          ),
        ],
      );
      final nameMatch = BackgroundRouteEvaluator.evaluate(routerWithFacts, 'What name did I save?');
      expect(nameMatch.matched, isTrue);
      expect(nameMatch.routeLabel, equals('Saved personal fact'));
      expect(jsonEncode(nameMatch.toMap()), isNot(contains('Rhea')));

      final mathMatch = BackgroundRouteEvaluator.evaluate(routerWithoutFacts, '25 * 4');
      expect(mathMatch.matched, isTrue);
      expect(mathMatch.routeLabel, equals('Date or calculation'));
      expect(jsonEncode(mathMatch.toMap()), isNot(contains('25 * 4')));

      final unitMatch = BackgroundRouteEvaluator.evaluate(routerWithoutFacts, '15 km to m');
      expect(unitMatch.matched, isTrue);
      expect(unitMatch.routeLabel, equals('Unit conversion'));

      final packMatch = BackgroundRouteEvaluator.evaluate(routerWithoutFacts, "What is Ohm's law?");
      expect(packMatch.matched, isTrue);
      expect(packMatch.routeLabel, contains('Physics'));

      final tmplMatch = BackgroundRouteEvaluator.evaluate(routerWithoutFacts, 'leave application');
      expect(tmplMatch.matched, isTrue);
      expect(tmplMatch.routeLabel, equals('Local writing template'));

      final unsupported = BackgroundRouteEvaluator.evaluate(
        routerWithoutFacts,
        'who won the 2032 olympics archery gold',
      );
      expect(unsupported.matched, isFalse);

      final secretInPrompt = BackgroundRouteEvaluator.evaluate(
        routerWithoutFacts,
        'calculate my otp 482910 + 1',
      );
      expect(secretInPrompt.matched, isFalse);
    });
  });

  group('Privacy & Opt-In ViewModel behavior', () {
    test('defaults off, blocks persistence of synthetic prompts, and never counts unaccepted suggestions', () async {
      final store = _InMemoryStore();
      final a11y = _FakeAccessibilityBridge();
      final vm = BasicsViewModel(
        store: store,
        intentBridge: _FakeIntentBridge(),
        accessibilityBridge: a11y,
        chipsetBridge: _FakeChipsetBridge(),
        statusResetDelay: Duration.zero,
      );
      addTearDown(vm.dispose);
      await vm.initialize();

      expect(vm.accessibilityState.serviceEnabledInSystem, isFalse);
      expect(vm.accessibilityState.consentGiven, isFalse);
      expect(vm.accessibilityState.selectedCount, equals(0));

      // Background evaluation of a synthetic canary must leave persisted storage & counts completely untouched
      const syntheticCanary = 'SYNTHETIC_CANARY_PROMPT_99142_25*4';
      BackgroundRouteEvaluator.evaluate(BasicsRouter(), syntheticCanary);
      expect(vm.usageCounts.totalLocalAnswers, equals(0));
      expect(jsonEncode(store.state.toJson()), isNot(contains('SYNTHETIC_CANARY_PROMPT_99142')));

      // Even if an unsupported draft is evaluated via BasicsRouter, no answer is counted and no draft persisted
      await vm.submitQuery('SYNTHETIC_UNSUPPORTED_88172');
      expect(vm.usageCounts.totalLocalAnswers, equals(0));
      expect(jsonEncode(store.state.toJson()), isNot(contains('SYNTHETIC_UNSUPPORTED_88172')));

      // Allow-list, pause, and resume controls update cleanly
      await vm.setAllowedAppEnabled('com.kvs.basics.fakeeditor', true);
      expect(vm.accessibilityState.selectedCount, equals(1));
      await vm.pauseAccessibilityOneHour();
      expect(vm.accessibilityState.isPausedNow, isTrue);
      await vm.resumeAccessibilitySuggestions();
      expect(vm.accessibilityState.isPausedNow, isFalse);
    });
  });

  group('Disclosure, Consent & AccessibilitySettingsScreen UI', () {
    testWidgets('requires affirmative unchecked consent before opening Android settings; supports pause/apps/dark mode/360px@1.3x', (tester) async {
      final store = _InMemoryStore();
      final a11y = _FakeAccessibilityBridge();
      final vm = BasicsViewModel(
        store: store,
        intentBridge: _FakeIntentBridge(),
        accessibilityBridge: a11y,
        chipsetBridge: _FakeChipsetBridge(),
        statusResetDelay: Duration.zero,
      );
      addTearDown(vm.dispose);
      await vm.initialize();

      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: buildBasicsTheme(Brightness.dark),
          home: AccessibilitySettingsScreen(viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();

      // Default unchecked disclosure, no pre-checked consent
      await tester.scrollUntilVisible(
        find.byType(CheckboxListTile),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byType(CheckboxListTile));
      final checkbox = tester.widget<CheckboxListTile>(find.byType(CheckboxListTile));
      expect(checkbox.value, isFalse);
      expect(a11y.openedSettings, isFalse);

      // Tapping Review & Turn On shows prominent dialog with affirmative button disabled initially
      await tester.scrollUntilVisible(
        find.text('Review & Turn On'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Review & Turn On'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review & Turn On'));
      await tester.pumpAndSettle();
      expect(find.text('I understand — continue'), findsOneWidget);
      final continueBtn = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'I understand — continue'),
      );
      expect(continueBtn.onPressed, isNull);

      // Checking affirmative box enables I understand — continue and opens Android settings
      final dialogCheckbox = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(CheckboxListTile),
      );
      await tester.ensureVisible(dialogCheckbox);
      await tester.pumpAndSettle();
      await tester.tap(dialogCheckbox);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('I understand — continue'));
      await tester.tap(find.text('I understand — continue'));
      await tester.pumpAndSettle();
      expect(vm.accessibilityState.consentGiven, isTrue);
      expect(a11y.openedSettings, isTrue);

      // Simulate service enabled in system -> Pause/Turn off controls render cleanly
      a11y.current = AccessibilityFeatureState(
        serviceEnabledInSystem: true,
        consentGiven: true,
        isPausedNow: false,
        pausedIndefinitely: false,
        remainingPauseMinutes: 0,
        notificationsPermitted: true,
        allowedApps: a11y.current.allowedApps,
      );
      await vm.refreshAccessibilityState();
      await tester.pumpAndSettle();
      expect(find.text('Pause for 1 hour'), findsOneWidget);
      expect(find.text('Turn off in Android settings'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('BASICs Fake AI Editor (Test App)'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('BASICs Fake AI Editor (Test App)'), findsOneWidget);
    });
  });
}
