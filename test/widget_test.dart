import 'package:basics_app/data/repositories/local_state_store.dart';
import 'package:basics_app/data/repositories/offline_corpus.dart';
import 'package:basics_app/data/services/android_accessibility_bridge.dart';
import 'package:basics_app/data/services/android_chipset_bridge.dart';
import 'package:basics_app/data/services/android_intent_bridge.dart';
import 'package:basics_app/data/services/android_live_web_bridge.dart';
import 'package:basics_app/domain/models/chipset_models.dart';
import 'package:basics_app/main.dart';
import 'package:basics_app/ui/features/ask/view_models/basics_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryStore extends LocalStateStore {
  BasicsPersistedState _state = BasicsPersistedState.initial();

  @override
  Future<BasicsPersistedState> load() async => _state;

  @override
  Future<void> save(BasicsPersistedState state) async {
    _state = state;
  }

  @override
  Future<void> deleteAll() async {
    _state = BasicsPersistedState.initial();
  }
}

class _StubIntentBridge extends AndroidIntentBridge {
  @override
  Future<IncomingTextPayload?> consumeInitialIntent() async => null;

  @override
  Future<String?> consumeInitialRoute() async => null;

  @override
  Future<bool> shareTextExternally(String text) async => true;
}

class _StubAccessibilityBridge extends AndroidAccessibilityBridge {
  @override
  Future<AccessibilityFeatureState> getState() async =>
      AccessibilityFeatureState.initial();
}

class _StubChipsetBridge extends AndroidChipsetBridge {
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

class _StubLiveWebBridge extends AndroidLiveWebBridge {
  @override
  Future<LiveWebLookupResult> lookup(String query) async =>
      LiveWebLookupResult.unavailable();
}

void main() {
  Future<void> pumpApp(
    WidgetTester tester,
    BasicsViewModel vm, {
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(BasicsApp(viewModel: vm));
    await tester.pumpAndSettle();
  }

  testWidgets('Onboarding -> Status capsule -> Ask -> Saved facts -> Settings & Delete all', (tester) async {
    final vm = BasicsViewModel(
      store: _MemoryStore(),
      intentBridge: _StubIntentBridge(),
      accessibilityBridge: _StubAccessibilityBridge(),
      chipsetBridge: _StubChipsetBridge(),
      liveWebBridge: _StubLiveWebBridge(),
      statusResetDelay: Duration.zero,
    );
    addTearDown(vm.dispose);
    await pumpApp(tester, vm);

    // 1. Short skippable onboarding
    expect(find.text('Ask inside BASICs'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    // Status capsule renders in idle state and opens factual local detail sheet
    expect(find.text('Ready offline'), findsOneWidget);
    await tester.tap(find.text('Ready offline'));
    await tester.pumpAndSettle();
    expect(find.text('Local runtime status'), findsOneWidget);
    expect(find.text('Answered locally today'), findsOneWidget);
    await tester.tap(find.byTooltip('Close status details'));
    await tester.pumpAndSettle();

    // 2. Ask tab: missing personal fact -> honest response without guessing
    await tester.tap(find.text('My saved name'));
    await tester.pumpAndSettle();
    expect(find.text('Not saved on device'), findsOneWidget);
    expect(find.text('Save in Saved facts'), findsOneWidget);

    // 3. Saved facts -> consent & save Name
    await tester.tap(find.text('Saved facts'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Name'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Meera');
    await tester.tap(find.text('Save on device'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Consent & Save'));
    await tester.pumpAndSettle();
    expect(find.text('Meera'), findsOneWidget);

    // 4. Ask again -> answered from on-device vault
    await tester.tap(find.text('Ask'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'What name did I save?');
    await tester.tap(find.widgetWithText(FilledButton, 'Ask'));
    await tester.pumpAndSettle();
    expect(find.text('Saved vault'), findsOneWidget);
    expect(find.textContaining('Meera'), findsOneWidget);

    // 5. Honest fallback offers user-controlled external handoff
    await tester.enterText(find.byType(TextField), 'latest planetary mission news 2030');
    await tester.tap(find.widgetWithText(FilledButton, 'Ask'));
    await tester.pumpAndSettle();
    expect(find.text('Open in another app'), findsOneWidget);

    // 6. Settings & Sources displays measured today/week counts, dark mode, and honest curated topic library
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Answered locally today'), findsOneWidget);
    expect(find.textContaining('AI tokens remaining'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Dark Forest Theme'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Dark Forest Theme'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark Forest Theme'));
    await tester.pumpAndSettle();
    expect(vm.themeMode, equals(ThemeMode.dark));
    final expectedLibraryHeading =
        'Offline Knowledge Library (${OfflineCorpus.curatedPack.length} curated topics)';
    await tester.scrollUntilVisible(
      find.textContaining(expectedLibraryHeading),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.textContaining(expectedLibraryHeading),
      findsOneWidget,
    );

    // 7. Delete all local data wipes saved facts
    await tester.tap(find.text('Saved facts'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Delete all local data'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Delete all local data'));
    await tester.tap(find.text('Delete all local data'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete all'));
    await tester.pumpAndSettle();
    expect(find.text('Your saved items (0)'), findsOneWidget);
  });

  testWidgets('Phone 360x740 @ 1.3x text scale, landscape, & Tablet 1024x768 render with zero overflow', (tester) async {
    final vm = BasicsViewModel(
      store: _MemoryStore(),
      intentBridge: _StubIntentBridge(),
      accessibilityBridge: _StubAccessibilityBridge(),
      chipsetBridge: _StubChipsetBridge(),
      liveWebBridge: _StubLiveWebBridge(),
      statusResetDelay: Duration.zero,
    );
    addTearDown(vm.dispose);
    await vm.skipOnboarding();

    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(() => tester.platformDispatcher.clearTextScaleFactorTestValue());
    await pumpApp(tester, vm, size: const Size(360, 740));

    await tester.enterText(find.byType(TextField), "What is Ohm's law?");
    await tester.tap(find.widgetWithText(FilledButton, 'Ask'));
    await tester.pumpAndSettle();
    expect(find.textContaining('NCERT Class 10 Science'), findsOneWidget);

    // Open bounded template sheet cleanly and verify expanded templates + coaching tip at 1.3x scale
    await tester.tap(find.byTooltip('Open writing templates'));
    await tester.pumpAndSettle();
    expect(find.text('Local Writing Templates'), findsOneWidget);
    expect(find.text('Job / Internship Email'), findsOneWidget);
    await tester.ensureVisible(find.text('Job / Internship Email'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Job / Internship Email'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Writing tip:'), findsOneWidget);
    expect(find.textContaining('Concise cover email'), findsOneWidget);
    await tester.drag(
      find.textContaining('Concise cover email'),
      const Offset(0, -340),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Subject: Application for'), findsOneWidget);
    await tester.tap(find.byTooltip('Close templates'));
    await tester.pumpAndSettle();

    // Device action proposal card renders cleanly at 360x740 @ 1.3x without overflow
    await tester.enterText(find.byType(TextField), 'set a timer for 10 minutes');
    await tester.tap(find.widgetWithText(FilledButton, 'Ask'));
    await tester.pumpAndSettle();
    expect(find.text('Open Clock & set 10 min timer'), findsOneWidget);

    // Landscape phone viewport renders without overflow
    await pumpApp(tester, vm, size: const Size(740, 360));
    expect(find.text('Ask'), findsAtLeastNWidgets(1));

    // Tablet wide shell shows NavigationRail & Settings & Sources label
    await pumpApp(tester, vm, size: const Size(1024, 768));
    expect(find.text('Settings & Sources'), findsOneWidget);
  });

  testWidgets('Dark Forest follows system brightness by default and allows manual override', (tester) async {
    final store = _MemoryStore();
    final vm = BasicsViewModel(
      store: store,
      intentBridge: _StubIntentBridge(),
      accessibilityBridge: _StubAccessibilityBridge(),
      chipsetBridge: _StubChipsetBridge(),
      liveWebBridge: _StubLiveWebBridge(),
      statusResetDelay: Duration.zero,
    );
    addTearDown(vm.dispose);
    await vm.skipOnboarding();
    expect(vm.themeMode, equals(ThemeMode.system));

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(
      () => tester.platformDispatcher.clearPlatformBrightnessTestValue(),
    );
    await pumpApp(tester, vm, size: const Size(412, 915));
    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
      equals(Brightness.dark),
    );

    // Settings reflects active Dark Forest state & allows manual override to light
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Dark Forest Theme'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Dark Forest Theme'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark Forest Theme'));
    await tester.pumpAndSettle();
    expect(vm.themeMode, equals(ThemeMode.light));
    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
      equals(Brightness.light),
    );

    // JSON persistence round-trips null (system), true (dark), and false (light)
    expect(
      BasicsPersistedState.fromJson(
        BasicsPersistedState.initial().toJson(),
      ).darkMode,
      isNull,
    );
    expect(
      BasicsPersistedState.fromJson(const <String, dynamic>{'darkMode': true})
          .darkMode,
      isTrue,
    );
    expect(
      BasicsPersistedState.fromJson(const <String, dynamic>{'darkMode': false})
          .darkMode,
      isFalse,
    );
  });
}
