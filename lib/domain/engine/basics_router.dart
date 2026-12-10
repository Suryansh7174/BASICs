import '../../data/repositories/offline_corpus.dart';
import '../models/knowledge_doc.dart';
import '../models/personal_fact.dart';
import '../models/routing_outcome.dart';
import 'bm25_retriever.dart';
import 'bpe_tokenizer.dart';
import 'device_action_parser.dart';
import 'local_utilities.dart';
import 'vector_cache.dart';
import 'writing_templates.dart';

/// Transparent, calm, local-first router for BASICs.
///
/// Outcomes are strictly grounded in:
/// 1. User-saved personal facts (on-device vault only; never guessed)
/// 2. Deterministic local utilities (clock, unit conversions, AST arithmetic)
/// 3. Bounded, user-confirmed phone automations (timer, alarm, calendar, vault save)
/// 4. Clearly labelled bounded fill-in writing templates + coaching tips
/// 5. Curated, source-labelled offline knowledge pack with strict relevance checks
/// 6. Honest fallback when offline verification is unavailable
class BasicsRouter {
  BasicsRouter({
    List<KnowledgeDoc>? corpus,
    List<PersonalFact>? initialFacts,
  })  : _tokenizer = BpeTokenizer(),
        _utilities = LocalUtilities(),
        _facts = List<PersonalFact>.from(initialFacts ?? const <PersonalFact>[]) {
    _embedder = VectorCache(tokenizer: _tokenizer);
    _retriever = Bm25Retriever(
      tokenizer: _tokenizer,
      vectorEmbedder: _embedder,
      documents: corpus ?? OfflineCorpus.curatedPack,
    );
  }

  final BpeTokenizer _tokenizer;
  final LocalUtilities _utilities;
  late final VectorCache _embedder;
  late final Bm25Retriever _retriever;
  List<PersonalFact> _facts;

  static const double _minBm25Threshold = 1.60;
  static const double _minHybridThreshold = 0.38;

  void setPersonalFacts(List<PersonalFact> facts) {
    _facts = List<PersonalFact>.from(facts);
  }

  /// Returns grounded facts from verified offline library docs for Tier 2 RAG,
  /// only when lexical + header overlap passes precision thresholds.
  ({KnowledgeDoc doc, List<String> facts})? retrieveGroundedContext(
    String query,
  ) {
    final matches = _retriever.retrieve(query, topK: 2);
    if (matches.isEmpty) return null;
    final top = matches.first;
    final isStrong = top.bm25Score >= _minBm25Threshold &&
        top.hybridScore >= _minHybridThreshold &&
        top.headerMatchCount >= 1 &&
        (top.matchedQueryTerms >= 2 || top.effectiveQueryTermCount == 1);
    if (!isStrong) return null;
    final facts = _retriever.selectCompressedFacts(query, [top], maxFacts: 3);
    if (facts.isEmpty) return null;
    return (doc: top.doc, facts: facts);
  }

  RouterResponse route(
    String rawQuery, {
    bool fromProcessText = false,
    bool processTextReadOnly = true,
    DateTime? now,
  }) {
    final query = rawQuery.trim();
    final id = 'r_${DateTime.now().microsecondsSinceEpoch}';
    final ts = now ?? DateTime.now();

    if (query.isEmpty) {
      return RouterResponse(
        id: id,
        query: '',
        outcome: AnswerOutcome.notAnswerableOffline,
        answerText:
            'Enter a question, calculation, date/time check, or select text from another app to ask BASICs locally.',
        timestamp: ts,
      );
    }

    // 1. Bounded user-confirmed device actions ("remember my ...", timer, alarm, calendar)
    final action = DeviceActionParser.tryParse(query);
    if (action != null) {
      return RouterResponse(
        id: id,
        query: query,
        outcome: AnswerOutcome.deviceActionSuggested,
        answerText: action.summary,
        workingOrNotes:
            'Prepared deterministically on your phone. Tap below to review and run.',
        deviceAction: action,
        timestamp: ts,
      );
    }

    // 2. Personal vault lookup (strictly from saved facts; never guessed)
    final personalIntent = _detectPersonalFactIntent(query);
    if (personalIntent != null) {
      final matched = _findSavedFact(personalIntent.lookupTerms);
      if (matched != null && matched.value.trim().isNotEmpty) {
        return RouterResponse(
          id: id,
          query: query,
          outcome: AnswerOutcome.personalVaultMatch,
          answerText:
              'Saved on your device:\n\n${matched.label}: ${matched.value}',
          workingOrNotes:
              'Retrieved from your encrypted vault (updated ${matched.updatedAtIso.split('T').first}). No remote AI service was called.',
          timestamp: ts,
          canReturnToProcessText: fromProcessText && !processTextReadOnly,
          processTextReplacement: matched.value,
        );
      }
      return RouterResponse(
        id: id,
        query: query,
        outcome: AnswerOutcome.personalVaultMissing,
        answerText:
            'That detail (${personalIntent.displayLabel}) is not saved on this device yet. I will not guess personal information.',
        workingOrNotes:
            'You can save "${personalIntent.displayLabel}" in the Saved facts tab if you want BASICs to answer this locally next time.',
        suggestedFactLabel: personalIntent.displayLabel,
        timestamp: ts,
      );
    }

    // 3. Deterministic local utilities (clock, unit conversions, AST math)
    final util = _utilities.tryResolve(query, now: ts);
    if (util != null) {
      return RouterResponse(
        id: id,
        query: query,
        outcome: AnswerOutcome.deterministicUtility,
        answerText: util.answerText,
        workingOrNotes:
            '${util.workingText}\nNo remote AI request was made for this answer.',
        timestamp: ts,
        canReturnToProcessText: fromProcessText && !processTextReadOnly,
        processTextReplacement: util.returnableValue,
      );
    }

    if (_looksLikeInvalidArithmetic(query)) {
      return RouterResponse(
        id: id,
        query: query,
        outcome: AnswerOutcome.notAnswerableOffline,
        answerText:
            'I could not evaluate that calculation cleanly (check for division by zero, unmatched brackets, or missing operators).',
        workingOrNotes:
            'Supported arithmetic: +, -, *, /, ^, %, sqrt(...), abs(...), and "% of", plus unit conversions like "15 km to m".',
        timestamp: ts,
      );
    }

    // 4. Bounded local writing templates + practical coaching
    final templateId = LocalWritingTemplates.detectTemplateIntent(query);
    if (templateId != null) {
      final tmpl = LocalWritingTemplates.all.firstWhere(
        (t) => t.id == templateId,
        orElse: () => LocalWritingTemplates.all.first,
      );
      return RouterResponse(
        id: id,
        query: query,
        outcome: AnswerOutcome.writingTemplateSuggested,
        answerText:
            'Writing guide ready: "${tmpl.title}".\nTip: ${tmpl.coachingTip}',
        workingOrNotes:
            'Fill in the fields and edit the draft yourself in Templates rather than delegating everyday writing to cloud servers.',
        suggestedTemplateId: tmpl.id,
        timestamp: ts,
      );
    }

    // 5. Offline knowledge lookup with validated threshold and header alignment check
    final matches = _retriever.retrieve(query, topK: 2);

    if (matches.isNotEmpty) {
      final top = matches.first;
      final isMultiTermOrExactTopic =
          top.matchedQueryTerms >= 2 || top.effectiveQueryTermCount == 1;

      if (top.bm25Score >= _minBm25Threshold &&
          top.hybridScore >= _minHybridThreshold &&
          top.headerMatchCount >= 1 &&
          isMultiTermOrExactTopic) {
        final facts = _retriever.selectCompressedFacts(query, [top], maxFacts: 3);
        final body = facts.map((f) => '• $f').join('\n');
        final freshnessNote = top.doc.mayBeTimeSensitive
            ? '\nNote: Policy/measurement details may change over time—verify the linked source for updates after ${top.doc.updatedDate}.'
            : '';

        return RouterResponse(
          id: id,
          query: query,
          outcome: AnswerOutcome.offlineKnowledgeMatch,
          answerText: '$body$freshnessNote',
          workingOrNotes:
              'Matched from the installed offline knowledge library (no remote AI request was made).',
          matchedSource: top.doc,
          timestamp: ts,
          canReturnToProcessText: fromProcessText && !processTextReadOnly,
          processTextReplacement: facts.first,
        );
      }
    }

    // 6. Honest fallback with user-chosen next steps
    return RouterResponse(
      id: id,
      query: query,
      outcome: AnswerOutcome.notAnswerableOffline,
      answerText:
          'I cannot answer that reliably from the facts and offline knowledge library stored on this device.',
      workingOrNotes:
          'You can rephrase with simpler keywords, open a writing template, or share this question with another app.',
      timestamp: ts,
    );
  }

  ({String displayLabel, List<String> lookupTerms})? _detectPersonalFactIntent(
    String query,
  ) {
    final lower = query.toLowerCase();

    if (RegExp(r'\b(my\s+name|who\s+am\s+i|name\s+did\s+i\s+save)\b').hasMatch(lower)) {
      return (displayLabel: 'Name', lookupTerms: const ['name', 'my name']);
    }
    if (RegExp(r'\b(my\s+(birthday|bday|dob|birth\s*date)|when\s+was\s+i\s+born)\b').hasMatch(lower)) {
      return (displayLabel: 'Birthday', lookupTerms: const ['birthday', 'dob', 'birth']);
    }
    if (RegExp(r'\b(my\s+city|where\s+do\s+i\s+live|my\s+hometown)\b').hasMatch(lower)) {
      return (displayLabel: 'City', lookupTerms: const ['city', 'hometown', 'location']);
    }

    final customMatch = RegExp(
      r'\b(?:what\s+is|whats|what\x27s|tell\s+me|find)\s+my\s+([a-z0-9 ]{2,30})\b',
    ).firstMatch(lower);
    if (customMatch != null) {
      final rawLabel = customMatch.group(1)!.trim();
      final cleanLabel = rawLabel[0].toUpperCase() + rawLabel.substring(1);
      return (displayLabel: cleanLabel, lookupTerms: <String>[rawLabel]);
    }

    return null;
  }

  PersonalFact? _findSavedFact(List<String> terms) {
    for (final fact in _facts) {
      final labelLower = fact.label.trim().toLowerCase();
      for (final term in terms) {
        if (labelLower == term ||
            labelLower.contains(term) ||
            term.contains(labelLower)) {
          return fact;
        }
      }
    }
    return null;
  }

  bool _looksLikeInvalidArithmetic(String query) {
    final trimmed = query.trim();
    return RegExp(r'[+\-*/^%]\s*0\b|\(\s*[^)]*$|^[^(]*\)\s*$')
            .hasMatch(trimmed) &&
        RegExp(r'\d').hasMatch(trimmed) &&
        !RegExp(r'[a-zA-Z]{4,}').hasMatch(trimmed);
  }
}
