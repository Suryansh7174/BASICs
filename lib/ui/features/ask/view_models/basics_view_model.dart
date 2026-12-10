import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../data/repositories/local_state_store.dart';
import '../../../../data/repositories/offline_corpus.dart';
import '../../../../data/services/android_accessibility_bridge.dart';
import '../../../../data/services/android_chipset_bridge.dart';
import '../../../../data/services/android_intent_bridge.dart';
import '../../../../data/services/android_live_web_bridge.dart';
import '../../../../domain/engine/basics_router.dart';
import '../../../../domain/engine/semantic_intent_router.dart';
import '../../../../domain/models/chipset_models.dart';
import '../../../../domain/models/knowledge_doc.dart';
import '../../../../domain/models/local_stats.dart';
import '../../../../domain/models/personal_fact.dart';
import '../../../../domain/models/routing_outcome.dart';

/// Main ViewModel managing encrypted on-device facts, consent, query routing,
/// on-device LiteRT-LM chipset inference, Android entry points, and usage counts.
class BasicsViewModel extends ChangeNotifier {
  BasicsViewModel({
    LocalStateStore? store,
    AndroidIntentBridge? intentBridge,
    AndroidAccessibilityBridge? accessibilityBridge,
    AndroidChipsetBridge? chipsetBridge,
    AndroidLiveWebBridge? liveWebBridge,
    this.statusResetDelay = const Duration(milliseconds: 900),
  })  : _store = store ?? LocalStateStore(),
        _intentBridge = intentBridge ?? AndroidIntentBridge(),
        _accessibilityBridge =
            accessibilityBridge ?? AndroidAccessibilityBridge(),
        _chipsetBridge = chipsetBridge ?? AndroidChipsetBridge(),
        _liveWebBridge = liveWebBridge ?? AndroidLiveWebBridge(),
        _router = BasicsRouter();

  final LocalStateStore _store;
  final AndroidIntentBridge _intentBridge;
  final AndroidAccessibilityBridge _accessibilityBridge;
  final AndroidChipsetBridge _chipsetBridge;
  final AndroidLiveWebBridge _liveWebBridge;
  final BasicsRouter _router;
  final SemanticIntentRouter _intentRouter = SemanticIntentRouter();
  final Duration statusResetDelay;

  bool _isReady = false;
  bool _onboardingCompleted = false;
  bool _consentGranted = false;
  bool? _darkMode;
  bool _liveWebEnabled = true;
  bool _isWorking = false;
  String _statusLabel = 'Ready offline';
  Timer? _statusTimer;

  List<PersonalFact> _facts = <PersonalFact>[];
  LocalUsageCounts _usageCounts = LocalUsageCounts.initial();
  final List<RouterResponse> _history = <RouterResponse>[];
  IncomingTextPayload? _pendingExternalText;
  bool _pendingSwitchToAsk = false;
  String? _pendingRoute;
  AccessibilityFeatureState _accessibilityState =
      AccessibilityFeatureState.initial();

  ChipsetProfile _chipsetProfile = ChipsetProfile.unavailable();
  ModelCatalogState _modelCatalog = ModelCatalogState.empty();
  ModelDownloadProgress? _downloadProgress;
  bool _isLoadingModel = false;
  String? _modelActionMessage;
  String? _activeRequestId;
  bool _activeFromExternalIntent = false;
  final List<String> _activeToolsUsed = <String>[];

  bool get isReady => _isReady;
  bool get onboardingCompleted => _onboardingCompleted;
  bool get consentGranted => _consentGranted;
  bool get isWorking => _isWorking;
  String get statusLabel => _statusLabel;
  ThemeMode get themeMode {
    if (_darkMode == null) return ThemeMode.system;
    return _darkMode! ? ThemeMode.dark : ThemeMode.light;
  }
  bool get liveWebEnabled => _liveWebEnabled;
  List<PersonalFact> get personalFacts => List.unmodifiable(_facts);
  LocalUsageCounts get usageCounts => _usageCounts;
  List<RouterResponse> get history => List.unmodifiable(_history);
  List<KnowledgeDoc> get knowledgePack => OfflineCorpus.curatedPack;
  IncomingTextPayload? get pendingExternalText => _pendingExternalText;
  String? get pendingRoute => _pendingRoute;
  AccessibilityFeatureState get accessibilityState => _accessibilityState;
  ChipsetProfile get chipsetProfile => _chipsetProfile;
  ModelCatalogState get modelCatalog => _modelCatalog;
  ModelDownloadProgress? get downloadProgress => _downloadProgress;
  bool get isLoadingModel => _isLoadingModel;
  String? get modelActionMessage => _modelActionMessage;
  bool get isGeneratingOnChipset => _activeRequestId != null;

  void _setTransientStatus(
    String activeLabel, {
    String settleLabel = 'Ready offline',
    bool working = true,
  }) {
    _statusTimer?.cancel();
    _isWorking = working;
    _statusLabel = activeLabel;
    notifyListeners();
    if (statusResetDelay > Duration.zero) {
      _statusTimer = Timer(statusResetDelay, () {
        _isWorking = false;
        _statusLabel = settleLabel;
        notifyListeners();
      });
    } else {
      _isWorking = false;
      _statusLabel = settleLabel;
    }
  }

  /// Surfaces short-lived local state while building/editing a template offline.
  void markWorkingDraft() {
    _setTransientStatus('Working locally · Building draft');
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    super.dispose();
  }

  Future<void> initialize() async {
    if (_isReady) return;
    final saved = await _store.load();
    _onboardingCompleted = saved.onboardingCompleted;
    _consentGranted = saved.consentGranted;
    _darkMode = saved.darkMode;
    _liveWebEnabled = saved.liveWebEnabled;
    _facts = List<PersonalFact>.from(saved.personalFacts);
    _usageCounts = saved.usageCounts;
    _router.setPersonalFacts(_facts);

    _intentBridge.listenForIncoming(
      _handleIncomingText,
      onOpenRoute: _handleIncomingRoute,
    );
    final initial = await _intentBridge.consumeInitialIntent();
    if (initial != null) {
      _handleIncomingText(initial);
    }
    final initialRoute = await _intentBridge.consumeInitialRoute();
    if (initialRoute != null) {
      _handleIncomingRoute(initialRoute);
    }
    _accessibilityState = await _accessibilityBridge.getState();

    _chipsetBridge.listenForEvents(_onChipsetEvent);
    _chipsetProfile = await _chipsetBridge.getChipsetProfile();
    _modelCatalog = await _chipsetBridge.getModelCatalog();

    _isReady = true;
    notifyListeners();
  }

  void _handleIncomingRoute(String route) {
    _pendingRoute = route;
    _onboardingCompleted = true;
    notifyListeners();
  }

  String? consumePendingRoute() {
    final next = _pendingRoute;
    _pendingRoute = null;
    return next;
  }

  bool consumePendingSwitchToAsk() {
    final v = _pendingSwitchToAsk;
    _pendingSwitchToAsk = false;
    return v;
  }

  Future<void> refreshAccessibilityState() async {
    _accessibilityState = await _accessibilityBridge.getState();
    notifyListeners();
  }

  Future<bool> grantAccessibilityConsentAndOpenSettings() async {
    _accessibilityState =
        await _accessibilityBridge.grantConsentAndPrepareNotifications();
    notifyListeners();
    return _accessibilityBridge.openAndroidAccessibilitySettings();
  }

  Future<void> openTurnOffAccessibilityInSettings() async {
    await _accessibilityBridge.openTurnOffInSettings();
  }

  Future<void> setAllowedAppEnabled(String packageId, bool enabled) async {
    _accessibilityState =
        await _accessibilityBridge.setPackageEnabled(packageId, enabled);
    notifyListeners();
  }

  Future<void> pauseAccessibilityOneHour() async {
    _accessibilityState = await _accessibilityBridge.pauseForOneHour();
    notifyListeners();
  }

  Future<void> pauseAccessibilityIndefinitely() async {
    _accessibilityState = await _accessibilityBridge.pauseIndefinitely();
    notifyListeners();
  }

  Future<void> resumeAccessibilitySuggestions() async {
    _accessibilityState = await _accessibilityBridge.resumeSuggestions();
    notifyListeners();
  }

  void _handleIncomingText(IncomingTextPayload payload) {
    _pendingExternalText = payload;
    _pendingSwitchToAsk = true;
    _onboardingCompleted = true; // Drop directly into Ask screen when shared/selected.
    final capsule = switch (payload.source) {
      'process_text' => 'Working locally · Selection',
      'accessibility_suggestion' => 'Working locally · Suggested draft',
      _ => 'Working locally · Shared text',
    };
    _setTransientStatus(capsule);
    submitQuery(
      payload.text,
      fromProcessText: payload.source == 'process_text',
      processTextReadOnly: payload.readOnly,
      fromExternalIntent: payload.source == 'process_text' ||
          payload.source == 'share_sheet',
    );
  }

  void clearPendingExternalText() {
    _pendingExternalText = null;
    notifyListeners();
  }

  Future<void> toggleDarkMode([bool? dark]) async {
    _darkMode = dark ?? !(_darkMode ?? false);
    notifyListeners();
    await _persist();
  }

  Future<void> toggleLiveWeb() async {
    _liveWebEnabled = !_liveWebEnabled;
    notifyListeners();
    await _persist();
  }

  Future<void> restoreBundledChipsetModel() async {
    _modelActionMessage = 'Unpacking built-in Qwen3 0.6B INT4…';
    notifyListeners();
    final ok = await _chipsetBridge.restoreBundledModel();
    if (!ok) {
      _modelActionMessage = 'Built-in asset unavailable; tap Download instead.';
      notifyListeners();
    }
  }

  Future<void> skipOnboarding() async {
    _onboardingCompleted = true;
    notifyListeners();
    await _persist();
  }

  Future<void> reopenOnboarding() async {
    _onboardingCompleted = false;
    notifyListeners();
  }

  Future<void> grantConsentAndSaveProfile({
    String? name,
    String? birthday,
    String? city,
  }) async {
    _consentGranted = true;
    _onboardingCompleted = true;

    if (name != null && name.trim().isNotEmpty) {
      _upsertFactInternal('Name', name.trim());
    }
    if (birthday != null && birthday.trim().isNotEmpty) {
      _upsertFactInternal('Birthday', birthday.trim());
    }
    if (city != null && city.trim().isNotEmpty) {
      _upsertFactInternal('City', city.trim());
    }

    _setTransientStatus('Working locally · Encrypting vault');
    _router.setPersonalFacts(_facts);
    notifyListeners();
    await _persist();
  }

  Future<void> setConsentGranted(bool value) async {
    _consentGranted = value;
    notifyListeners();
    await _persist();
  }

  Future<void> refreshChipsetCatalog() async {
    _chipsetProfile = await _chipsetBridge.getChipsetProfile();
    _modelCatalog = await _chipsetBridge.getModelCatalog();
    notifyListeners();
  }

  Future<void> downloadChipsetModel(String modelId) async {
    _modelActionMessage = null;
    notifyListeners();
    await _chipsetBridge.downloadModel(modelId);
    await refreshChipsetCatalog();
  }

  Future<void> cancelChipsetDownload() async {
    await _chipsetBridge.cancelDownload();
    _downloadProgress = null;
    await refreshChipsetCatalog();
  }

  Future<void> importLocalChipsetModel() async {
    _modelActionMessage = null;
    notifyListeners();
    final res = await _chipsetBridge.importLocalModel();
    if (res.imported) {
      _modelActionMessage = 'Imported ${res.displayName ?? "model"} cleanly.';
    } else if (!res.cancelled && res.error != null) {
      _modelActionMessage = res.error;
    }
    await refreshChipsetCatalog();
  }

  Future<void> setActiveChipsetModel(String modelId) async {
    await _chipsetBridge.setActiveModel(modelId);
    _modelActionMessage = null;
    await refreshChipsetCatalog();
  }

  Future<void> setPreferredBackend(String backend) async {
    await _chipsetBridge.setPreferredBackend(backend);
    _modelActionMessage = null;
    await refreshChipsetCatalog();
  }

  Future<ModelLoadResult> loadActiveChipsetModel([String? overrideId]) async {
    final targetId = overrideId ?? _modelCatalog.activeModel?.id;
    if (targetId == null) {
      const err = ModelLoadResult(
        success: false,
        error: 'Download or import a .litertlm model first.',
      );
      _modelActionMessage = err.error;
      notifyListeners();
      return err;
    }
    _isLoadingModel = true;
    _modelActionMessage = null;
    _setTransientStatus('Working locally · Loading model', working: true);
    final res = await _chipsetBridge.loadModel(
      targetId,
      backend: _modelCatalog.preferredBackend,
    );
    _isLoadingModel = false;
    _modelActionMessage = res.success
        ? (res.fallbackNote ??
            'Loaded on ${res.backendUsed ?? "CPU"} in ${res.initSeconds.toStringAsFixed(1)}s.')
        : (res.error ?? 'Failed to load model.');
    _setTransientStatus('Ready offline', working: false);
    await refreshChipsetCatalog();
    return res;
  }

  Future<void> unloadChipsetModel() async {
    await _chipsetBridge.unloadModel();
    _modelActionMessage = 'Model unloaded from device memory.';
    await refreshChipsetCatalog();
  }

  Future<void> deleteChipsetModel(String modelId) async {
    await _chipsetBridge.deleteModel(modelId);
    _modelActionMessage = 'Model file removed from device.';
    await refreshChipsetCatalog();
  }

  Future<void> cancelActiveGeneration() async {
    if (_activeRequestId == null) return;
    await _chipsetBridge.cancelGeneration();
  }

  void _onChipsetEvent(ChipsetEvent event) {
    switch (event.type) {
      case 'download_progress':
        final state = event.raw['state']?.toString() ?? '';
        final downloaded = (event.raw['downloadedBytes'] as num?)?.toInt() ?? 0;
        final total = (event.raw['totalBytes'] as num?)?.toInt() ?? 0;
        final err = event.raw['error']?.toString();
        final modelId = event.raw['modelId']?.toString() ?? '';
        if (state == 'downloading' ||
            state == 'verifying' ||
            state == 'extracting') {
          _downloadProgress = ModelDownloadProgress(
            modelId: modelId,
            downloadedBytes: downloaded,
            totalBytes: total,
            state: state,
          );
          if (state == 'extracting') {
            _statusLabel = 'Unpacking built-in model…';
            _isWorking = true;
          }
          notifyListeners();
        } else {
          _downloadProgress = null;
          _isWorking = false;
          _statusLabel = 'Ready offline';
          if (state == 'completed') {
            _modelActionMessage = 'Model ready locally.';
          } else if (state == 'cancelled') {
            _modelActionMessage = 'Download cancelled.';
          } else if (state == 'failed') {
            _modelActionMessage = err ?? 'Download failed.';
          }
          refreshChipsetCatalog();
        }
        break;

      case 'generation_status':
        final reqId = event.raw['requestId']?.toString();
        if (reqId == null || reqId != _activeRequestId) break;
        final status = event.raw['status']?.toString() ?? '';
        if (status.isNotEmpty) {
          _statusLabel = status;
          notifyListeners();
        }
        break;

      case 'generation_tool':
        final reqId = event.raw['requestId']?.toString();
        if (reqId == null || reqId != _activeRequestId) break;
        final toolName = event.raw['toolName']?.toString() ?? '';
        if (toolName.isNotEmpty && !_activeToolsUsed.contains(toolName)) {
          _activeToolsUsed.add(toolName);
          notifyListeners();
        }
        break;

      case 'generation_token':
        final reqId = event.raw['requestId']?.toString();
        if (reqId == null || reqId != _activeRequestId) break;
        final delta = event.raw['delta']?.toString() ?? '';
        final idx = _history.indexWhere((r) => r.id == reqId);
        if (idx >= 0 && delta.isNotEmpty) {
          final current = _history[idx];
          _history[idx] = current.copyWith(
            answerText: '${current.answerText}$delta',
          );
          notifyListeners();
        }
        break;

      case 'generation_done':
        final reqId = event.raw['requestId']?.toString();
        if (reqId == null || reqId != _activeRequestId) break;
        final idx = _history.indexWhere((r) => r.id == reqId);
        final cancelled = event.raw['cancelled'] as bool? ?? false;
        final finalText = event.raw['text']?.toString() ?? '';
        final backendUsed = event.raw['backendUsed']?.toString() ?? 'CPU';
        final rawTools =
            (event.raw['toolsUsed'] as List<dynamic>? ?? const <dynamic>[])
                .map((e) => e.toString())
                .toList();
        final telemetry = ChipsetBenchmarkTelemetry(
          backendUsed: backendUsed,
          elapsedSeconds:
              (event.raw['elapsedSeconds'] as num?)?.toDouble() ?? 0.0,
          ttftSeconds: (event.raw['ttftSec'] as num?)?.toDouble() ?? 0.0,
          prefillTokens: (event.raw['prefillTokens'] as num?)?.toInt() ?? 0,
          decodeTokens: (event.raw['decodeTokens'] as num?)?.toInt() ?? 0,
          prefillTokPerSec:
              (event.raw['prefillTokPerSec'] as num?)?.toDouble() ?? 0.0,
          decodeTokPerSec:
              (event.raw['decodeTokPerSec'] as num?)?.toDouble() ?? 0.0,
          toolsUsed: rawTools.isNotEmpty
              ? rawTools
              : List<String>.from(_activeToolsUsed),
        );
        if (idx >= 0) {
          final cur = _history[idx];
          final display = finalText.trim().isNotEmpty
              ? finalText.trim()
              : (cancelled
                  ? '${cur.answerText.trim()}\n[Stopped by user]'.trim()
                  : 'No output generated by the local model.');
          final nextOutcome = finalText.trim().isNotEmpty
              ? (cur.outcome == AnswerOutcome.liveWebAnswer
                  ? AnswerOutcome.liveWebAnswer
                  : AnswerOutcome.localModelAnswer)
              : AnswerOutcome.notAnswerableOffline;
          final notesPrefix = cur.outcome == AnswerOutcome.liveWebAnswer
              ? '${telemetry.summaryLine} (live public sources synthesized locally)'
              : '${telemetry.summaryLine} (processed offline on this device)';
          _history[idx] = cur.copyWith(
            outcome: nextOutcome,
            answerText: display,
            workingOrNotes: notesPrefix,
            telemetry: telemetry,
            isStreaming: false,
          );
          if (!cancelled && finalText.trim().isNotEmpty) {
            _usageCounts = _usageCounts.recordAnswer(
              fromExternalIntent: _activeFromExternalIntent,
            );
            _persist();
          }
        }
        _activeRequestId = null;
        _activeToolsUsed.clear();
        _isWorking = false;
        _setTransientStatus('Working locally · Chipset reply');
        refreshChipsetCatalog();
        break;

      case 'generation_error':
        final reqId = event.raw['requestId']?.toString();
        if (reqId == null || reqId != _activeRequestId) break;
        final err = event.raw['error']?.toString() ?? 'Chipset inference failed.';
        final idx = _history.indexWhere((r) => r.id == reqId);
        if (idx >= 0) {
          _history[idx] = _history[idx].copyWith(
            outcome: AnswerOutcome.notAnswerableOffline,
            answerText: 'Could not run this query on the local model: $err',
            workingOrNotes:
                'Check free device RAM in Chipset & Models, switch backend to CPU, or send via another app.',
            isStreaming: false,
          );
        }
        _activeRequestId = null;
        _activeToolsUsed.clear();
        _isWorking = false;
        _setTransientStatus('Ready offline', working: false);
        notifyListeners();
        break;
    }
  }

  Future<RouterResponse> submitQuery(
    String rawQuery, {
    bool fromProcessText = false,
    bool processTextReadOnly = true,
    bool fromExternalIntent = false,
    bool forceChipsetModel = false,
    bool forceLiveWeb = false,
  }) async {
    _isWorking = true;
    _statusLabel = 'Working locally';
    notifyListeners();

    final trimmed = rawQuery.trim();
    final res = (forceChipsetModel || forceLiveWeb)
        ? RouterResponse(
            id: 'force_${DateTime.now().microsecondsSinceEpoch}',
            query: trimmed,
            outcome: AnswerOutcome.notAnswerableOffline,
            answerText: '',
            timestamp: DateTime.now(),
          )
        : _router.route(
            rawQuery,
            fromProcessText: fromProcessText,
            processTextReadOnly: processTextReadOnly,
          );

    if (!forceLiveWeb &&
        (res.outcome != AnswerOutcome.notAnswerableOffline || trimmed.isEmpty)) {
      _history.add(res);
      if (res.outcome != AnswerOutcome.notAnswerableOffline &&
          res.outcome != AnswerOutcome.personalVaultMissing &&
          trimmed.isNotEmpty) {
        _usageCounts = _usageCounts.recordAnswer(
          fromExternalIntent: fromExternalIntent,
        );
      }

      final phaseLabel = switch (res.outcome) {
        AnswerOutcome.personalVaultMatch => 'Working locally · Vault match',
        AnswerOutcome.personalVaultMissing => 'Working locally · Not saved',
        AnswerOutcome.deterministicUtility => 'Working locally · Calculated',
        AnswerOutcome.offlineKnowledgeMatch => 'Working locally · Pack match',
        AnswerOutcome.writingTemplateSuggested => 'Working locally · Template',
        AnswerOutcome.deviceActionSuggested => 'Working locally · Action ready',
        AnswerOutcome.localModelAnswer => 'Working locally · Chipset model',
        AnswerOutcome.liveWebAnswer => 'Working · Live web',
        AnswerOutcome.notAnswerableOffline => 'Working locally · No local match',
      };
      _setTransientStatus(phaseLabel);
      await _persist();
      return res;
    }

    // Tier 2: Check semantic intent router, optional live web lookup & local chipset model
    final activeModel = _modelCatalog.activeModel;
    final expandedFollowUp = _expandLiveWebFollowUp(trimmed);
    final effectiveQuery = expandedFollowUp ?? trimmed;
    final intent = _intentRouter.classify(effectiveQuery);
    final isArithmeticError = !forceLiveWeb &&
        res.answerText.startsWith('I could not evaluate that calculation');

    if (isArithmeticError) {
      _history.add(res);
      _setTransientStatus('Working locally, check syntax');
      return res;
    }

    final needsVerification =
        intent.routeClass == IntentRouteClass.realtimeOrExternal ||
        intent.routeClass == IntentRouteClass.verifiableFactual;
    final shouldCheckWeb = forceLiveWeb ||
        (_liveWebEnabled && !forceChipsetModel && needsVerification);

    var liveWebFailedReason = '';
    if (shouldCheckWeb) {
      _statusLabel = 'Checking live web…';
      notifyListeners();
      final webRes = await _liveWebBridge.lookup(effectiveQuery);
      if (webRes.success && webRes.summaryFacts.isNotEmpty) {
        if (activeModel != null) {
          if (_activeRequestId != null) {
            await _chipsetBridge.cancelGeneration();
          }
          final reqId = 'web_${DateTime.now().microsecondsSinceEpoch}';
          final placeholder = RouterResponse(
            id: reqId,
            query: trimmed,
            outcome: AnswerOutcome.liveWebAnswer,
            answerText: '',
            modelName: activeModel.displayName,
            webSources: webRes.sources,
            workingOrNotes:
                'Fetched ${webRes.category} live; summarizing on ${activeModel.displayName}…',
            timestamp: DateTime.now(),
            isStreaming: true,
            canReturnToProcessText: fromProcessText && !processTextReadOnly,
          );
          _history.add(placeholder);
          _activeRequestId = reqId;
          _activeFromExternalIntent = fromExternalIntent;
          _activeToolsUsed.clear();
          _statusLabel = 'Synthesizing live web…';
          notifyListeners();

          final webBlock =
              webRes.summaryFacts.map((f) => '- $f').join('\n');
          final systemPrompt =
              'You are BASICs, a concise phone assistant. Answer ONLY from these verified public facts fetched at ${webRes.fetchedAt}:\n$webBlock\nCopy dates, names, percentages, and numbers faithfully without LaTeX dollar signs or invented details. If a requested detail is not in the facts above, say what is missing.';
          final launched = await _chipsetBridge.generateReply(
            requestId: reqId,
            modelId: activeModel.id,
            backend: _modelCatalog.preferredBackend,
            prompt: effectiveQuery,
            systemInstruction: systemPrompt,
            maxOutputTokens: 320,
            temperature: 0.08,
          );
          if (!launched) {
            final idx = _history.indexWhere((r) => r.id == reqId);
            if (idx >= 0) {
              _history[idx] = placeholder.copyWith(
                answerText: webRes.summaryFacts.map((f) => '• $f').join('\n'),
                workingOrNotes:
                    '${webRes.category}, fetched live (${webRes.fetchedAt}) without external AI APIs.',
                isStreaming: false,
              );
            }
            _activeRequestId = null;
            _usageCounts = _usageCounts.recordAnswer(
              fromExternalIntent: fromExternalIntent,
            );
            _setTransientStatus('Live web ready');
            await _persist();
          }
          return placeholder;
        }

        final directWeb = RouterResponse(
          id: 'web_${DateTime.now().microsecondsSinceEpoch}',
          query: trimmed,
          outcome: AnswerOutcome.liveWebAnswer,
          answerText: webRes.summaryFacts.map((f) => '• $f').join('\n'),
          webSources: webRes.sources,
          workingOrNotes:
              '${webRes.category}, fetched live (${webRes.fetchedAt}) without remote AI APIs.',
          timestamp: DateTime.now(),
          canReturnToProcessText: fromProcessText && !processTextReadOnly,
          processTextReplacement: webRes.summaryFacts.first,
        );
        _history.add(directWeb);
        _usageCounts = _usageCounts.recordAnswer(
          fromExternalIntent: fromExternalIntent,
        );
        _setTransientStatus('Live web ready');
        await _persist();
        return directWeb;
      } else {
        liveWebFailedReason = webRes.error ?? 'Device offline or request timed out.';
        if (forceLiveWeb) {
          final offlineErr = RouterResponse(
            id: 'web_err_${DateTime.now().microsecondsSinceEpoch}',
            query: trimmed,
            outcome: AnswerOutcome.notAnswerableOffline,
            answerText:
                'Could not reach live public sources ($liveWebFailedReason).',
            workingOrNotes:
                'Check Wi-Fi or mobile data, or share this question with another app.',
            timestamp: DateTime.now(),
            canOfferChipsetFallback: false,
          );
          _history.add(offlineErr);
          _setTransientStatus('Live web unavailable');
          await _persist();
          return offlineErr;
        }
      }
    }

    if (activeModel != null &&
        (forceChipsetModel ||
            intent.routeClass == IntentRouteClass.localSlmSuitable)) {
      if (_activeRequestId != null) {
        await _chipsetBridge.cancelGeneration();
      }
      final reqId = 'slm_${DateTime.now().microsecondsSinceEpoch}';
      final rag = _router.retrieveGroundedContext(trimmed);
      final placeholder = RouterResponse(
        id: reqId,
        query: trimmed,
        outcome: AnswerOutcome.localModelAnswer,
        answerText: '',
        modelName: activeModel.displayName,
        workingOrNotes: rag != null
            ? 'Running locally on ${activeModel.displayName} with offline knowledge library…'
            : 'Running locally on ${activeModel.displayName}…',
        matchedSource: rag?.doc,
        timestamp: DateTime.now(),
        isStreaming: true,
        canReturnToProcessText: fromProcessText && !processTextReadOnly,
      );
      _history.add(placeholder);
      _activeRequestId = reqId;
      _activeFromExternalIntent = fromExternalIntent;
      _activeToolsUsed.clear();
      _statusLabel = 'Working locally · Chipset AI';
      notifyListeners();

      final ragBlock = rag == null
          ? ''
          : '\n\nVerified offline reference (${rag.doc.title}, ${rag.doc.publisher}):\n'
              '${rag.facts.map((f) => '- $f').join('\n')}\n'
              'Ground your explanation in these verified facts.';
      final recentBlock = _buildRecentConversationContext(excludeId: reqId);
      final systemPrompt =
          'You are BASICs, a concise offline phone assistant. '
          'Answer clearly in plain prose without LaTeX dollar signs or invented dates, statistics, or URLs. '
          'When calling tools (evaluate_math_or_units, get_local_datetime, lookup_saved_personal_fact), invoke them directly instead of describing tool names in your reply. '
          'If a question requires specific historical dates, biographies, or live data you are not certain about, say briefly that it needs Live Web verification instead of guessing.$ragBlock$recentBlock';
      final launched = await _chipsetBridge.generateReply(
        requestId: reqId,
        modelId: activeModel.id,
        backend: _modelCatalog.preferredBackend,
        prompt: trimmed,
        systemInstruction: systemPrompt,
        temperature: rag != null ? 0.12 : 0.25,
      );
      if (!launched) {
        final idx = _history.indexWhere((r) => r.id == reqId);
        if (idx >= 0) {
          _history[idx] = res;
        }
        _activeRequestId = null;
        _setTransientStatus('Chipset unavailable');
      }
      return placeholder;
    }

    // Honest non-answerable response: refuse ungrounded trivia/real-time fabrication instead of guessing
    final String fallbackAnswer;
    final String fallbackNotes;
    if (activeModel != null && needsVerification) {
      if (!_liveWebEnabled) {
        fallbackAnswer =
            'Offline verification is limited to your saved facts and ${knowledgePack.length}-topic library, so I will not guess specific facts or live updates for this.';
        fallbackNotes =
            'Turn on Live Web to verify from Wikipedia and public feeds without external AI APIs, or open another app.';
      } else {
        fallbackAnswer =
            'Live public sources could not be reached (${liveWebFailedReason.isEmpty ? "offline" : liveWebFailedReason}), and I will not guess unverifiable facts offline.';
        fallbackNotes =
            'Connect to Wi-Fi/mobile data and tap Search live web, or send to another app.';
      }
    } else if (activeModel != null) {
      fallbackAnswer =
          'This request requires live external data (${intent.matchedIntent}), which cannot be verified offline.';
      fallbackNotes = '${intent.reason} Share with another app or retry online.';
    } else {
      fallbackAnswer =
          'No match in your saved facts or the ${knowledgePack.length}-topic offline library, and no local model is active.';
      fallbackNotes =
          'Restore or select a model in the Models tab, or share this question with another app.';
    }

    final enrichedFallback = RouterResponse(
      id: res.id,
      query: trimmed,
      outcome: AnswerOutcome.notAnswerableOffline,
      answerText: fallbackAnswer,
      workingOrNotes: fallbackNotes,
      timestamp: res.timestamp,
      canOfferChipsetFallback: false,
    );
    _history.add(enrichedFallback);
    _setTransientStatus('Cannot verify offline');
    await _persist();
    return enrichedFallback;
  }

  Future<void> saveOrUpdateFact({
    String? id,
    required String label,
    required String value,
  }) async {
    final cleanLabel = label.trim();
    final cleanValue = value.trim();
    if (cleanLabel.isEmpty || cleanValue.isEmpty) return;
    _consentGranted = true;

    if (id != null) {
      final idx = _facts.indexWhere((f) => f.id == id);
      if (idx >= 0) {
        _facts[idx] = _facts[idx].copyWith(
          label: cleanLabel,
          value: cleanValue,
          updatedAtIso: DateTime.now().toIso8601String(),
        );
      }
    } else {
      _upsertFactInternal(cleanLabel, cleanValue);
    }

    _router.setPersonalFacts(_facts);
    _setTransientStatus('Working locally · Saving vault');
    await _persist();
  }

  Future<void> deleteFact(String id) async {
    _facts.removeWhere((f) => f.id == id);
    _router.setPersonalFacts(_facts);
    _setTransientStatus('Working locally · Updating vault');
    await _persist();
  }

  Future<void> deleteAllLocalData() async {
    _facts = <PersonalFact>[];
    _history.clear();
    _usageCounts = LocalUsageCounts.initial();
    _consentGranted = false;
    _pendingExternalText = null;
    _activeRequestId = null;
    _activeToolsUsed.clear();
    _downloadProgress = null;
    _modelActionMessage = null;
    _router.setPersonalFacts(_facts);
    await _chipsetBridge.cancelGeneration();
    await _chipsetBridge.cancelDownload();
    await _chipsetBridge.unloadModel();
    await _store.deleteAll();
    _accessibilityState = await _accessibilityBridge.getState();
    _modelCatalog = await _chipsetBridge.getModelCatalog();
    _setTransientStatus('Working locally · Erased data');
  }

  Future<bool> returnProcessTextReplacement(String text) {
    _setTransientStatus('Working locally · Returning text');
    return _intentBridge.returnProcessTextResult(text);
  }

  Future<bool> shareToExternalApp(String text) async {
    final launched = await _intentBridge.shareTextExternally(text);
    if (!launched) {
      await Clipboard.setData(ClipboardData(text: text));
    }
    return launched;
  }

  Future<({bool ok, String message})> executeDeviceAction(
    DeviceActionProposal action,
  ) async {
    switch (action.type) {
      case DeviceActionType.savePersonalFact:
        final lbl = action.factLabel;
        final val = action.factValue;
        if (lbl == null || val == null || lbl.isEmpty || val.isEmpty) {
          return (ok: false, message: 'Missing personal fact label or value.');
        }
        await saveOrUpdateFact(label: lbl, value: val);
        return (ok: true, message: 'Saved "$lbl: $val" in encrypted vault.');
      case DeviceActionType.setTimer:
        return _intentBridge.executeDeviceAction(
          type: 'set_timer',
          seconds: action.seconds,
          title: action.title,
        );
      case DeviceActionType.setAlarm:
        return _intentBridge.executeDeviceAction(
          type: 'set_alarm',
          hour: action.hour,
          minute: action.minute,
          title: action.title,
        );
      case DeviceActionType.createCalendarEvent:
        return _intentBridge.executeDeviceAction(
          type: 'create_calendar_event',
          title: action.title,
        );
    }
  }

  Future<void> clearHistoryView() async {
    if (_activeRequestId != null) {
      _activeRequestId = null;
      _activeToolsUsed.clear();
      _isWorking = false;
      _statusLabel = 'Ready offline';
      await _chipsetBridge.cancelGeneration();
    }
    _history.clear();
    notifyListeners();
  }

  String? _expandLiveWebFollowUp(String query) {
    final completed = _history
        .where((r) => !r.isStreaming && r.answerText.trim().isNotEmpty)
        .toList();
    if (completed.isEmpty) return null;
    final last = completed.last;
    if (last.outcome != AnswerOutcome.liveWebAnswer) return null;

    final followUp = RegExp(
      r'^(?:and\s+)?(?:what|how)\s+about\s+(?:in\s+)?(.+?)\??$',
      caseSensitive: false,
    ).firstMatch(query);
    if (followUp == null) return null;
    final target = followUp.group(1)!.trim();
    if (target.isEmpty) return null;

    final prevLower = last.query.toLowerCase();
    if (RegExp(r'\b(weather|forecast|temperature|rain)\b').hasMatch(prevLower)) {
      return 'weather in $target';
    }
    if (RegExp(r'\b(stock|share|price|bitcoin|crypto)\b').hasMatch(prevLower)) {
      return 'stock price $target';
    }
    if (RegExp(r'\b(news|headlines)\b').hasMatch(prevLower)) {
      return 'latest news $target';
    }
    return null;
  }

  String _buildRecentConversationContext({required String excludeId}) {
    final turns = _history
        .where(
          (r) =>
              r.id != excludeId &&
              !r.isStreaming &&
              r.query.trim().isNotEmpty &&
              r.answerText.trim().isNotEmpty &&
              r.outcome != AnswerOutcome.notAnswerableOffline,
        )
        .toList();
    if (turns.isEmpty) return '';
    final tail = turns.length > 3 ? turns.sublist(turns.length - 3) : turns;
    final buf = StringBuffer('\n\nRecent conversation context:\n');
    for (final t in tail) {
      final q = t.query.trim().length > 140
          ? '${t.query.trim().substring(0, 140)}…'
          : t.query.trim();
      final a = t.answerText.trim().length > 220
          ? '${t.answerText.trim().substring(0, 220)}…'
          : t.answerText.trim();
      buf.writeln('User: $q');
      buf.writeln('Assistant: $a');
    }
    return buf.toString();
  }

  void _upsertFactInternal(String label, String value) {
    final nowIso = DateTime.now().toIso8601String();
    final existingIdx = _facts.indexWhere(
      (f) => f.label.trim().toLowerCase() == label.trim().toLowerCase(),
    );
    if (existingIdx >= 0) {
      _facts[existingIdx] = _facts[existingIdx].copyWith(
        value: value,
        updatedAtIso: nowIso,
      );
    } else {
      _facts.add(
        PersonalFact(
          id: 'fact_${DateTime.now().microsecondsSinceEpoch}_${_facts.length}',
          label: label,
          value: value,
          updatedAtIso: nowIso,
        ),
      );
    }
  }

  Future<void> _persist() async {
    await _store.save(
      BasicsPersistedState(
        onboardingCompleted: _onboardingCompleted,
        consentGranted: _consentGranted,
        personalFacts: _facts,
        usageCounts: _usageCounts,
        darkMode: _darkMode,
        liveWebEnabled: _liveWebEnabled,
      ),
    );
  }
}
