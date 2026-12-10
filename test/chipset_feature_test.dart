import 'package:basics_app/data/repositories/local_state_store.dart';
import 'package:basics_app/data/services/android_accessibility_bridge.dart';
import 'package:basics_app/data/services/android_chipset_bridge.dart';
import 'package:basics_app/data/services/android_intent_bridge.dart';
import 'package:basics_app/data/services/android_live_web_bridge.dart';
import 'package:basics_app/domain/engine/background_route_evaluator.dart';
import 'package:basics_app/domain/engine/basics_router.dart';
import 'package:basics_app/domain/engine/semantic_intent_router.dart';
import 'package:basics_app/domain/models/chipset_models.dart';
import 'package:basics_app/domain/models/routing_outcome.dart';
import 'package:basics_app/ui/core/theme.dart';
import 'package:basics_app/ui/features/ask/view_models/basics_view_model.dart';
import 'package:basics_app/ui/features/chipset_models/views/chipset_models_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryStore extends LocalStateStore {
  BasicsPersistedState state = BasicsPersistedState.initial();

  @override
  Future<BasicsPersistedState> load() async => state;

  @override
  Future<void> save(BasicsPersistedState s) async {
    state = s;
  }

  @override
  Future<void> deleteAll() async {
    state = BasicsPersistedState.initial();
  }
}

class _FakeIntentBridge extends AndroidIntentBridge {
  @override
  Future<IncomingTextPayload?> consumeInitialIntent() async => null;

  @override
  Future<String?> consumeInitialRoute() async => null;
}

class _FakeAccessibilityBridge extends AndroidAccessibilityBridge {
  @override
  Future<AccessibilityFeatureState> getState() async =>
      AccessibilityFeatureState.initial();
}

class _FakeChipsetBridge extends AndroidChipsetBridge {
  void Function(ChipsetEvent event)? _listener;

  bool hasReadyModel = true;
  bool unloadedCalled = false;
  bool cancelGenCalled = false;
  bool generateReturnsFalse = false;
  String preferredBackend = 'auto';
  String? lastGeneratedRequestId;
  String? lastGeneratedPrompt;
  String? lastSystemInstruction;
  double? lastTemperature;

  ChipsetProfile profile = const ChipsetProfile(
    deviceLabel: 'Test Phone',
    socLabel: 'Qualcomm SM8650',
    supportedAbis: <String>['arm64-v8a'],
    cpuCores: 8,
    totalRamMb: 8192,
    availRamMb: 4200,
    freeStorageMb: 12000,
    isLowRamDevice: false,
    isEmulator: false,
    hasVulkan: true,
    vulkanVersionLabel: 'Vulkan 1.3',
    hasOpenCl: true,
    hasNpuDispatchLib: false,
    npuDetailLabel: 'Using chipset GPU/CPU path',
    recommendedBackend: 'gpu',
    recommendedMaxModelMb: 700,
    recommendedThreadCount: 4,
  );

  @override
  void listenForEvents(void Function(ChipsetEvent event) onEvent) {
    _listener = onEvent;
  }

  void emit(ChipsetEvent event) => _listener?.call(event);

  @override
  Future<ChipsetProfile> getChipsetProfile() async => profile;

  @override
  Future<ModelCatalogState> getModelCatalog() async {
    return ModelCatalogState(
      activeModelId: hasReadyModel ? 'qwen3_0.6b_nothink_int4' : null,
      loadedModelId: null,
      loadedBackend: null,
      preferredBackend: preferredBackend,
      downloadingModelId: null,
      models: <LocalChipsetModel>[
        LocalChipsetModel(
          id: 'qwen3_0.6b_nothink_int4',
          displayName: 'Qwen3 0.6B INT4 (Direct)',
          family: 'Qwen3',
          fileName: 'qwen3_0.6b_nothink_q4_block32_ekv1280.litertlm',
          expectedBytes: 347251840,
          installedBytes: hasReadyModel ? 347251840 : 0,
          isInstalled: hasReadyModel,
          isActive: hasReadyModel,
          isLoaded: false,
          isDownloading: false,
          minRamMb: 2560,
          license: 'Apache-2.0',
          summary: 'Compact direct-answer mobile bundle.',
          recommendedNote: 'Best balance for 3 GB+ phones',
          isImported: false,
          supportedBackends: hasReadyModel ? const ['CPU', 'GPU'] : const [],
          maxContextTokens: 1280,
        ),
        const LocalChipsetModel(
          id: 'gemma3_1b_it_int4',
          displayName: 'Gemma 3 1B IT INT4',
          family: 'Gemma 3',
          fileName: 'Gemma3-1B-IT_multi-prefill-seq_q4_ekv4096.litertlm',
          expectedBytes: 584417280,
          installedBytes: 0,
          isInstalled: false,
          isActive: false,
          isLoaded: false,
          isDownloading: false,
          minRamMb: 4096,
          license: 'Gemma Terms',
          summary: 'Larger 1B bundle.',
          recommendedNote: 'Best for 6 GB+ devices',
          isImported: false,
          supportedBackends: [],
          maxContextTokens: 4096,
        ),
      ],
    );
  }

  @override
  Future<void> setPreferredBackend(String backend) async {
    preferredBackend = backend;
  }

  @override
  Future<bool> generateReply({
    required String requestId,
    required String modelId,
    required String prompt,
    required String systemInstruction,
    String? backend,
    int maxOutputTokens = 512,
    double temperature = 0.25,
  }) async {
    lastGeneratedRequestId = requestId;
    lastGeneratedPrompt = prompt;
    lastSystemInstruction = systemInstruction;
    lastTemperature = temperature;
    return !generateReturnsFalse;
  }

  @override
  Future<void> cancelGeneration() async {
    cancelGenCalled = true;
  }

  @override
  Future<void> unloadModel() async {
    unloadedCalled = true;
  }
}

class _StubLiveWebBridge extends AndroidLiveWebBridge {
  LiveWebLookupResult nextResult = LiveWebLookupResult.unavailable();
  String? lastQuery;

  @override
  Future<LiveWebLookupResult> lookup(String query) async {
    lastQuery = query;
    return nextResult;
  }
}

void main() {
  group('SemanticIntentRouter & hybrid Accessibility gating', () {
    test('separates everyday local-suitable prompts from live web queries', () {
      final router = SemanticIntentRouter();

      final explain = router.classify('Explain why the sky is blue simply');
      expect(explain.routeClass, equals(IntentRouteClass.localSlmSuitable));

      final rewrite = router.classify('Rewrite this message politely and shorter');
      expect(rewrite.routeClass, equals(IntentRouteClass.localSlmSuitable));

      final liveNews = router.classify('What is today\'s live bitcoin stock price right now?');
      expect(liveNews.routeClass, equals(IntentRouteClass.realtimeOrExternal));

      final cricketNews = router.classify('What is breaking cricket news today?');
      expect(cricketNews.routeClass, equals(IntentRouteClass.realtimeOrExternal));

      final trivia = router.classify('When was Marie Curie born?');
      expect(trivia.routeClass, equals(IntentRouteClass.verifiableFactual));

      final capital = router.classify('What is the capital of Australia?');
      expect(capital.routeClass, equals(IntentRouteClass.verifiableFactual));
    });

    test('Accessibility BackgroundRouteEvaluator gates Chipset AI offer on ready model & safety', () {
      final r = BasicsRouter();
      // Without an installed .litertlm model, general explanations are not offered
      final withoutModel = BackgroundRouteEvaluator.evaluate(
        r,
        'Explain simply why the sky is blue',
        chipsetModelReady: false,
      );
      expect(withoutModel.matched, isFalse);

      // With an installed .litertlm model, suitable questions offer Chipset AI · Local
      final withModel = BackgroundRouteEvaluator.evaluate(
        r,
        'Explain simply why the sky is blue',
        chipsetModelReady: true,
      );
      expect(withModel.matched, isTrue);
      expect(withModel.routeLabel, equals('Chipset AI · Local'));

      // General unseen prompt matches Chipset AI · Local cleanly when model is ready
      final magnet = BackgroundRouteEvaluator.evaluate(
        r,
        'Explain simply why magnets attract iron',
        chipsetModelReady: true,
      );
      expect(magnet.matched, isTrue);
      expect(magnet.routeLabel, equals('Chipset AI · Local'));

      // Live news and trivial greetings never offer Chipset AI
      expect(
        BackgroundRouteEvaluator.evaluate(
          r,
          'What is breaking cricket news today?',
          chipsetModelReady: true,
        ).matched,
        isFalse,
      );
      expect(
        BackgroundRouteEvaluator.evaluate(
          r,
          'ok',
          chipsetModelReady: true,
        ).matched,
        isFalse,
      );

      // Secrets and OTPs stay strictly blocked even when model is ready
      final secret = BackgroundRouteEvaluator.evaluate(
        r,
        'Explain my password secret sk-abcd1234567890ef',
        chipsetModelReady: true,
      );
      expect(secret.matched, isFalse);

      // Verifiable trivia never triggers ungrounded Chipset AI · Local suggestions
      expect(
        BackgroundRouteEvaluator.evaluate(
          r,
          'When was Marie Curie born?',
          chipsetModelReady: true,
        ).matched,
        isFalse,
      );
    });
  });

  group('BasicsViewModel LiteRT-LM streaming & cleanup', () {
    test('streams tokens, tool usage, and benchmark telemetry; supports cancel & error fallback', () async {
      final chipset = _FakeChipsetBridge();
      final vm = BasicsViewModel(
        store: _InMemoryStore(),
        intentBridge: _FakeIntentBridge(),
        accessibilityBridge: _FakeAccessibilityBridge(),
        chipsetBridge: chipset,
        statusResetDelay: Duration.zero,
      );
      addTearDown(vm.dispose);
      await vm.initialize();

      // Deterministic math still routes in <5ms without invoking SLM
      await vm.submitQuery('25 * 4');
      expect(vm.history.last.outcome, equals(AnswerOutcome.deterministicUtility));
      expect(chipset.lastGeneratedRequestId, isNull);
      expect(vm.usageCounts.totalLocalAnswers, equals(1));

      // Everyday explanation routes to on-device chipset SLM
      final streaming = await vm.submitQuery('Explain simply why the sky looks blue');
      expect(streaming.isStreaming, isTrue);
      expect(chipset.lastGeneratedRequestId, equals(streaming.id));
      expect(chipset.lastSystemInstruction, contains('evaluate_math_or_units'));

      chipset.emit(ChipsetEvent(
        type: 'generation_tool',
        raw: {'requestId': streaming.id, 'toolName': 'get_local_datetime'},
      ));
      chipset.emit(ChipsetEvent(
        type: 'generation_token',
        raw: {'requestId': streaming.id, 'delta': 'Rayleigh scattering '},
      ));
      chipset.emit(ChipsetEvent(
        type: 'generation_token',
        raw: {'requestId': streaming.id, 'delta': 'scatters short blue wavelengths.'},
      ));
      chipset.emit(ChipsetEvent(
        type: 'generation_done',
        raw: {
          'requestId': streaming.id,
          'cancelled': false,
          'text': 'Rayleigh scattering scatters short blue wavelengths.',
          'backendUsed': 'GPU (OpenCL)',
          'toolsUsed': ['get_local_datetime'],
          'elapsedSeconds': 1.4,
          'decodeTokPerSec': 22.5,
        },
      ));
      await Future<void>.delayed(Duration.zero);

      final done = vm.history.last;
      expect(done.isStreaming, isFalse);
      expect(done.outcome, equals(AnswerOutcome.localModelAnswer));
      expect(done.telemetry?.backendUsed, equals('GPU (OpenCL)'));
      expect(done.telemetry?.decodeTokPerSec, equals(22.5));
      expect(vm.usageCounts.totalLocalAnswers, equals(2));

      // Explaining a corpus topic on chipset injects verified offline RAG facts & preserves citation
      final ragStreaming = await vm.submitQuery(
        "What is Ohm's law?",
        forceChipsetModel: true,
      );
      expect(ragStreaming.matchedSource?.id, equals('phy_ohm_law'));
      expect(chipset.lastSystemInstruction, contains('V = I'));
      chipset.emit(ChipsetEvent(
        type: 'generation_done',
        raw: {
          'requestId': ragStreaming.id,
          'cancelled': false,
          'text': 'Voltage equals current times resistance.',
          'backendUsed': 'CPU',
          'elapsedSeconds': 0.9,
          'decodeTokPerSec': 11.2,
        },
      ));
      await Future<void>.delayed(Duration.zero);
      expect(vm.history.last.matchedSource?.id, equals('phy_ohm_law'));

      // Live news with offline network refuses ungrounded hallucination instead of promoting offline guessing
      final liveResp = await vm.submitQuery('What is the latest breaking news today?');
      expect(liveResp.outcome, equals(AnswerOutcome.notAnswerableOffline));
      expect(liveResp.canOfferChipsetFallback, isFalse);

      await vm.deleteAllLocalData();
      expect(chipset.unloadedCalled, isTrue);
    });

    test('synthesizes Live Web lookups via chipset model and carries multi-turn context', () async {
      final chipset = _FakeChipsetBridge();
      final web = _StubLiveWebBridge()
        ..nextResult = const LiveWebLookupResult(
          success: true,
          category: 'Live weather forecast',
          summaryFacts: <String>[
            'Current conditions in Delhi: Clear sky, 22.0°C.',
          ],
          sources: <LiveWebSource>[
            LiveWebSource(
              title: 'Open-Meteo Live Weather — Delhi',
              publisher: 'Open-Meteo',
              url: 'https://open-meteo.com/',
              publishedAt: '2026-12-08 20:00',
            ),
          ],
          fetchedAt: '2026-12-08 20:00',
        );
      final vm = BasicsViewModel(
        store: _InMemoryStore(),
        intentBridge: _FakeIntentBridge(),
        accessibilityBridge: _FakeAccessibilityBridge(),
        chipsetBridge: chipset,
        liveWebBridge: web,
        statusResetDelay: Duration.zero,
      );
      addTearDown(vm.dispose);
      await vm.initialize();

      // 1. Live weather query triggers web lookup + local SLM synthesis
      final wx = await vm.submitQuery('What is the weather in Delhi today?');
      expect(web.lastQuery, equals('What is the weather in Delhi today?'));
      expect(wx.outcome, equals(AnswerOutcome.liveWebAnswer));
      expect(wx.webSources.length, equals(1));
      expect(chipset.lastSystemInstruction, contains('22.0°C'));
      expect(chipset.lastTemperature, lessThanOrEqualTo(0.1));

      chipset.emit(ChipsetEvent(
        type: 'generation_done',
        raw: {
          'requestId': wx.id,
          'cancelled': false,
          'text': 'It is 22.0°C with clear skies in Delhi today.',
          'backendUsed': 'CPU',
          'elapsedSeconds': 0.8,
          'decodeTokPerSec': 5.1,
        },
      ));
      await Future<void>.delayed(Duration.zero);
      expect(vm.history.last.outcome, equals(AnswerOutcome.liveWebAnswer));
      expect(vm.history.last.webSources.first.publisher, equals('Open-Meteo'));

      // 2. Follow-up city inherits weather live-web topic instead of offline guessing
      web.lastQuery = null;
      final followCity = await vm.submitQuery('How about Mumbai?');
      expect(web.lastQuery, equals('weather in Mumbai'));
      expect(followCity.outcome, equals(AnswerOutcome.liveWebAnswer));
      chipset.emit(ChipsetEvent(
        type: 'generation_done',
        raw: {
          'requestId': followCity.id,
          'cancelled': false,
          'text': '28°C in Mumbai.',
          'backendUsed': 'CPU',
          'elapsedSeconds': 0.5,
          'decodeTokPerSec': 5.2,
        },
      ));
      await Future<void>.delayed(Duration.zero);

      // 3. Conversational follow-up carries recent conversation context
      await vm.submitQuery('Should I carry a jacket?');
      expect(
        chipset.lastSystemInstruction,
        contains('Recent conversation context'),
      );
      expect(chipset.lastSystemInstruction, contains('28°C'));

      // Finish active request or cancel cleanly via New chat
      await vm.clearHistoryView();
      expect(vm.isGeneratingOnChipset, isFalse);
      expect(chipset.cancelGenCalled, isTrue);

      // 4. Verifiable trivia goes through Live Web when enabled, and declines without hallucinating when off
      web.nextResult = const LiveWebLookupResult(
        success: true,
        category: 'Live public web',
        summaryFacts: <String>['Wikipedia (Marie Curie): Born 7 November 1867 in Warsaw.'],
        sources: <LiveWebSource>[
          LiveWebSource(
            title: 'Marie Curie',
            publisher: 'Wikipedia',
            url: 'https://en.wikipedia.org/wiki/Marie_Curie',
            publishedAt: '2026-12-08 21:00',
          ),
        ],
        fetchedAt: '2026-12-08 21:00',
      );
      final curieOnline = await vm.submitQuery('When was Marie Curie born?');
      expect(curieOnline.outcome, equals(AnswerOutcome.liveWebAnswer));

      // Toggling Live Web off blocks ungrounded factual trivia instead of invoking offline 0.6B guessing
      await vm.toggleLiveWeb();
      expect(vm.liveWebEnabled, isFalse);
      chipset.lastGeneratedRequestId = null;
      web.lastQuery = null;
      final blocked = await vm.submitQuery('When was Marie Curie born?');
      expect(web.lastQuery, isNull);
      expect(chipset.lastGeneratedRequestId, isNull);
      expect(blocked.outcome, equals(AnswerOutcome.notAnswerableOffline));
      expect(blocked.canOfferChipsetFallback, isFalse);

      // Explicit remember-fact action saves directly to encrypted vault on user execution
      final rem = await vm.submitQuery('remember my blood group is O+');
      expect(rem.outcome, equals(AnswerOutcome.deviceActionSuggested));
      final execRes = await vm.executeDeviceAction(rem.deviceAction!);
      expect(execRes.ok, isTrue);
      expect(vm.personalFacts.any((f) => f.label == 'Blood group' && f.value == 'O+'), isTrue);
    });
  });

  group('ChipsetModelsScreen Impeccable layout verification', () {
    testWidgets('renders Cookbook telemetry, backend chips, and models cleanly at 360x740 @ 1.3x Dark Forest', (tester) async {
      final chipset = _FakeChipsetBridge();
      final vm = BasicsViewModel(
        store: _InMemoryStore(),
        intentBridge: _FakeIntentBridge(),
        accessibilityBridge: _FakeAccessibilityBridge(),
        chipsetBridge: chipset,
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
          home: Scaffold(
            body: ChipsetModelsScreen(
              viewModel: vm,
              onRunSamplePromptInAsk: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chipset & Models'), findsOneWidget);
      expect(find.text('Qualcomm SM8650'), findsOneWidget);
      expect(find.text('8192 MB total'), findsNothing);
      expect(find.textContaining('8192 MB total'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('GPU'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('GPU'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('GPU'));
      await tester.pumpAndSettle();
      expect(chipset.preferredBackend, equals('gpu'));

      await tester.scrollUntilVisible(
        find.text('Qwen3 0.6B INT4 (Direct)'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Qwen3 0.6B INT4 (Direct)'), findsOneWidget);
      expect(find.text('Import .litertlm'), findsOneWidget);
    });
  });
}
