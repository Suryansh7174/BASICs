import 'package:flutter/services.dart';

import '../../data/repositories/local_state_store.dart';
import '../models/routing_outcome.dart';
import 'basics_router.dart';
import 'semantic_intent_router.dart';
import 'sensitive_draft_filter.dart';

/// Conservative in-memory result returned to BasicsAccessibilityService.
/// Contains NO draft text, NO personal fact values, and NO answer prose.
class DraftRouteAssessment {
  const DraftRouteAssessment._({
    required this.matched,
    this.routeLabel,
  });

  const DraftRouteAssessment.none() : this._(matched: false);

  const DraftRouteAssessment.match(String label)
      : this._(matched: true, routeLabel: label);

  final bool matched;
  final String? routeLabel;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'matched': matched,
        'routeLabel': routeLabel,
      };
}

/// Uses the single existing [BasicsRouter] to determine whether an in-memory
/// draft fits an answerable local BASICs route without persisting anything.
class BackgroundRouteEvaluator {
  static const MethodChannel _channel =
      MethodChannel('com.kvs.basics/draft_evaluator');

  static final SemanticIntentRouter _intentRouter = SemanticIntentRouter();

  static DraftRouteAssessment evaluate(
    BasicsRouter router,
    String rawDraft, {
    bool chipsetModelReady = false,
  }) {
    final trimmed = rawDraft.trim();
    if (trimmed.length < 2 || trimmed.length > 1200) {
      return const DraftRouteAssessment.none();
    }
    if (SensitiveDraftFilter.isSensitiveText(trimmed)) {
      return const DraftRouteAssessment.none();
    }

    final response = router.route(trimmed);
    switch (response.outcome) {
      case AnswerOutcome.personalVaultMatch:
        return const DraftRouteAssessment.match('Saved personal fact');
      case AnswerOutcome.deterministicUtility:
        return DraftRouteAssessment.match(_utilityCategoryLabel(trimmed));
      case AnswerOutcome.deviceActionSuggested:
        return const DraftRouteAssessment.match('On-device action');
      case AnswerOutcome.offlineKnowledgeMatch:
        final category = response.matchedSource?.category ?? 'Reference';
        return DraftRouteAssessment.match('Offline pack · $category');
      case AnswerOutcome.writingTemplateSuggested:
        return const DraftRouteAssessment.match('Local writing template');
      case AnswerOutcome.localModelAnswer:
        return const DraftRouteAssessment.match('Chipset AI · Local');
      case AnswerOutcome.liveWebAnswer:
      case AnswerOutcome.personalVaultMissing:
      case AnswerOutcome.notAnswerableOffline:
        if (chipsetModelReady) {
          final classification = _intentRouter.classify(trimmed);
          final hasPromptIntent = RegExp(
            r'\b(what|why|how|when|where|explain|define|summarize|rewrite|draft|translate|help|list|difference|compare|solve|calculate|describe|tell me)\b',
            caseSensitive: false,
          ).hasMatch(trimmed);
          final wordCount = trimmed.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
          // Strictly withhold Chipset AI suggestions for verifiable trivia & live queries
          // so BASICs never invites offline hallucinations in other apps.
          if (classification.routeClass == IntentRouteClass.localSlmSuitable &&
              (classification.localScore >= 0.14 ||
                  (hasPromptIntent && wordCount >= 2 && trimmed.length >= 10))) {
            return const DraftRouteAssessment.match('Chipset AI · Local');
          }
        }
        return const DraftRouteAssessment.none();
    }
  }

  static String _utilityCategoryLabel(String query) {
    final lower = query.toLowerCase();
    if (RegExp(r'\b(time|date|day)\b').hasMatch(lower)) {
      return 'Date or time';
    }
    if (RegExp(r'\b(to|in|into)\b').hasMatch(lower) &&
        RegExp(r'\d').hasMatch(lower)) {
      return 'Unit conversion';
    }
    return 'Date or calculation';
  }

  /// Registers the background engine channel invoked by BasicsAccessibilityService.
  static void registerChannel({LocalStateStore? store}) {
    final stateStore = store ?? LocalStateStore();
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'evaluateDraft') {
        String draft = '';
        var chipsetReady = false;
        final args = call.arguments;
        if (args is Map<dynamic, dynamic>) {
          draft = args['draft']?.toString() ?? '';
          chipsetReady = args['chipsetModelReady'] as bool? ?? false;
        } else {
          draft = args?.toString() ?? '';
        }
        final saved = await stateStore.load();
        final router = BasicsRouter(initialFacts: saved.personalFacts);
        return evaluate(router, draft, chipsetModelReady: chipsetReady).toMap();
      }
      return null;
    });
    _channel.invokeMethod<bool>('engineReady').catchError((_) => false);
  }
}
