import '../../data/services/android_live_web_bridge.dart';
import 'chipset_models.dart';
import 'knowledge_doc.dart';

/// Transparent local routing outcome for an explicit user query.
enum AnswerOutcome {
  personalVaultMatch,
  personalVaultMissing,
  deterministicUtility,
  offlineKnowledgeMatch,
  writingTemplateSuggested,
  deviceActionSuggested,
  localModelAnswer,
  liveWebAnswer,
  notAnswerableOffline,
}

extension AnswerOutcomeLabel on AnswerOutcome {
  String get badgeLabel {
    switch (this) {
      case AnswerOutcome.personalVaultMatch:
        return 'Saved vault';
      case AnswerOutcome.personalVaultMissing:
        return 'Not saved on device';
      case AnswerOutcome.deterministicUtility:
        return 'Local utility';
      case AnswerOutcome.offlineKnowledgeMatch:
        return 'Verified offline pack';
      case AnswerOutcome.writingTemplateSuggested:
        return 'Writing guide';
      case AnswerOutcome.deviceActionSuggested:
        return 'On-device action';
      case AnswerOutcome.localModelAnswer:
        return 'On-device AI';
      case AnswerOutcome.liveWebAnswer:
        return 'Live Web + Local AI';
      case AnswerOutcome.notAnswerableOffline:
        return 'Cannot verify offline';
    }
  }
}

enum DeviceActionType {
  setTimer,
  setAlarm,
  createCalendarEvent,
  savePersonalFact,
}

/// Bounded, user-confirmed phone action prepared deterministically on-device.
class DeviceActionProposal {
  const DeviceActionProposal({
    required this.type,
    required this.buttonLabel,
    required this.summary,
    this.seconds,
    this.hour,
    this.minute,
    this.title,
    this.factLabel,
    this.factValue,
  });

  final DeviceActionType type;
  final String buttonLabel;
  final String summary;
  final int? seconds;
  final int? hour;
  final int? minute;
  final String? title;
  final String? factLabel;
  final String? factValue;
}

/// Complete, non-fabricated response object returned by [BasicsRouter],
/// local chipset model inference, or live public web + local synthesis.
class RouterResponse {
  const RouterResponse({
    required this.id,
    required this.query,
    required this.outcome,
    required this.answerText,
    required this.timestamp,
    this.workingOrNotes,
    this.matchedSource,
    this.webSources = const <LiveWebSource>[],
    this.suggestedFactLabel,
    this.suggestedTemplateId,
    this.deviceAction,
    this.canReturnToProcessText = false,
    this.processTextReplacement,
    this.modelName,
    this.telemetry,
    this.isStreaming = false,
    this.canOfferChipsetFallback = false,
  });

  final String id;
  final String query;
  final AnswerOutcome outcome;
  final String answerText;
  final DateTime timestamp;
  final String? workingOrNotes;
  final KnowledgeDoc? matchedSource;
  final List<LiveWebSource> webSources;
  final String? suggestedFactLabel;
  final String? suggestedTemplateId;
  final DeviceActionProposal? deviceAction;
  final bool canReturnToProcessText;
  final String? processTextReplacement;
  final String? modelName;
  final ChipsetBenchmarkTelemetry? telemetry;
  final bool isStreaming;
  final bool canOfferChipsetFallback;

  RouterResponse copyWith({
    AnswerOutcome? outcome,
    String? answerText,
    String? workingOrNotes,
    List<LiveWebSource>? webSources,
    DeviceActionProposal? deviceAction,
    String? modelName,
    ChipsetBenchmarkTelemetry? telemetry,
    bool? isStreaming,
    bool? canOfferChipsetFallback,
    bool? canReturnToProcessText,
    String? processTextReplacement,
  }) {
    return RouterResponse(
      id: id,
      query: query,
      outcome: outcome ?? this.outcome,
      answerText: answerText ?? this.answerText,
      timestamp: timestamp,
      workingOrNotes: workingOrNotes ?? this.workingOrNotes,
      matchedSource: matchedSource,
      webSources: webSources ?? this.webSources,
      suggestedFactLabel: suggestedFactLabel,
      suggestedTemplateId: suggestedTemplateId,
      deviceAction: deviceAction ?? this.deviceAction,
      canReturnToProcessText:
          canReturnToProcessText ?? this.canReturnToProcessText,
      processTextReplacement:
          processTextReplacement ?? this.processTextReplacement,
      modelName: modelName ?? this.modelName,
      telemetry: telemetry ?? this.telemetry,
      isStreaming: isStreaming ?? this.isStreaming,
      canOfferChipsetFallback:
          canOfferChipsetFallback ?? this.canOfferChipsetFallback,
    );
  }
}
