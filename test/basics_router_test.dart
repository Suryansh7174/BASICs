import 'package:basics_app/data/repositories/local_state_store.dart';
import 'package:basics_app/data/repositories/offline_corpus.dart';
import 'package:basics_app/data/services/android_intent_bridge.dart';
import 'package:basics_app/domain/engine/basics_router.dart';
import 'package:basics_app/domain/engine/device_action_parser.dart';
import 'package:basics_app/domain/engine/local_utilities.dart';
import 'package:basics_app/domain/engine/writing_templates.dart';
import 'package:basics_app/domain/models/local_stats.dart';
import 'package:basics_app/domain/models/personal_fact.dart';
import 'package:basics_app/domain/models/routing_outcome.dart';
import 'package:basics_app/ui/features/ask/view_models/basics_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeIntentBridge extends AndroidIntentBridge {
  IncomingTextPayload? initial;
  String? lastReturned;
  String? lastShared;

  @override
  Future<IncomingTextPayload?> consumeInitialIntent() async => initial;

  @override
  Future<bool> returnProcessTextResult(String text) async {
    lastReturned = text;
    return true;
  }

  @override
  Future<bool> shareTextExternally(String text) async {
    lastShared = text;
    return true;
  }
}

class _FakeStore extends LocalStateStore {
  BasicsPersistedState state = BasicsPersistedState.initial();
  bool wiped = false;

  @override
  Future<BasicsPersistedState> load() async => state;

  @override
  Future<void> save(BasicsPersistedState s) async {
    state = s;
  }

  @override
  Future<void> deleteAll() async {
    wiped = true;
    state = BasicsPersistedState.initial();
  }
}

void main() {
  group('LocalUtilities (date/time, units, arithmetic)', () {
    final utils = LocalUtilities();

    test('resolves local date/time at explicit midnight boundary', () {
      final fixed = DateTime(2026, 12, 6, 0, 5);
      final timeRes = utils.tryResolve('what time is it?', now: fixed);
      expect(timeRes?.returnableValue, equals('00:05'));
      expect(timeRes?.answerText, contains('Sunday, 6 December 2026'));

      final dateRes = utils.tryResolve("what is today's date", now: fixed);
      expect(dateRes?.returnableValue, equals('Sunday, 6 December 2026'));
    });

    test('converts explicit units accurately and rejects incompatible units', () {
      final km = utils.tryResolve('convert 15 km to m');
      expect(km?.returnableValue, equals('15000 m'));

      final miles = utils.tryResolve('5 miles to km');
      expect(miles?.returnableValue, contains('8.046'));

      final gb = utils.tryResolve('2 GB to MB');
      expect(gb?.returnableValue, equals('2048 MB'));

      final temp = utils.tryResolve('100 C to F');
      expect(temp?.returnableValue, equals('212 °F'));

      expect(utils.tryResolve('10 kg to km'), isNull);
    });

    test('resolves countdown days, word counts, and coin/dice helpers locally', () {
      final fixed = DateTime(2026, 12, 8, 9, 0);
      final countdown = utils.tryResolve('days until 2026-12-25', now: fixed);
      expect(countdown?.returnableValue, equals('17 days'));

      final wc = utils.tryResolve('word count: one two three four');
      expect(wc?.returnableValue, equals('4 words'));

      final coin = utils.tryResolve('flip a coin');
      expect(coin?.returnableValue, anyOf('Heads', 'Tails'));
    });
  });

  group('BasicsRouter transparent local routing', () {
    test('handles empty input calmly', () {
      final router = BasicsRouter();
      final res = router.route('   ');
      expect(res.outcome, equals(AnswerOutcome.notAnswerableOffline));
    });

    test('returns saved personal facts and never guesses unsaved facts', () {
      final router = BasicsRouter(
        initialFacts: [
          const PersonalFact(
            id: 'f1',
            label: 'Name',
            value: 'Ananya',
            updatedAtIso: '2026-12-06T10:00:00',
          ),
        ],
      );

      final nameRes = router.route('What name did I save?');
      expect(nameRes.outcome, equals(AnswerOutcome.personalVaultMatch));
      expect(nameRes.answerText, contains('Ananya'));
      expect(nameRes.answerText, isNot(contains('stupid')));

      final bdayRes = router.route('When is my birthday?');
      expect(bdayRes.outcome, equals(AnswerOutcome.personalVaultMissing));
      expect(bdayRes.suggestedFactLabel, equals('Birthday'));
    });

    test('retrieves curated knowledge with explicit source and declines unknown topics', () {
      final router = BasicsRouter();

      final ohm = router.route("What is Ohm's law?");
      expect(ohm.outcome, equals(AnswerOutcome.offlineKnowledgeMatch));
      expect(ohm.matchedSource?.publisher, contains('NCERT'));
      expect(ohm.answerText, contains('V = I × R'));

      final unknown = router.route('who won the 2032 olympics archery gold');
      expect(unknown.outcome, equals(AnswerOutcome.notAnswerableOffline));
      expect(unknown.matchedSource, isNull);

      final waterQuery = router.route('how much water does ai data center use');
      expect(waterQuery.outcome, equals(AnswerOutcome.offlineKnowledgeMatch));
      expect(waterQuery.matchedSource?.id, equals('ai_water_studies'));

      // Precision regressions: incidental prose/filler words must never hijack general/SLM prompts
      for (final generalPrompt in const <String>[
        'Why is Mars red Explain in two short sentences',
        'Calculate twenty four divided by six',
        'Compute 17 times 9 and tell me one ocean animal',
        'Run get_local_datetime tool and write a morning haiku',
        'Execute get_local_datetime',
        'Use lookup_saved_personal_fact tool to check Name',
        'Write a three line poem about ocean breeze',
      ]) {
        final miss = router.route(generalPrompt);
        expect(
          miss.outcome,
          equals(AnswerOutcome.notAnswerableOffline),
          reason: 'Unexpectedly hijacked by offline corpus: "$generalPrompt" -> ${miss.matchedSource?.title}',
        );
      }

      // Expanded curated library checks (all docs carry verifiable source metadata & answer core queries)
      expect(OfflineCorpus.curatedPack.length, greaterThanOrEqualTo(28));
      for (final doc in OfflineCorpus.curatedPack) {
        expect(doc.publisher.trim(), isNotEmpty);
        expect(doc.sourceUrlOrId, startsWith('https://'));
        expect(doc.updatedDate.trim(), isNotEmpty);
        expect(doc.license.trim(), isNotEmpty);
        expect(doc.keyFacts.length, greaterThanOrEqualTo(2));
      }

      final dna = router.route('How does DNA differ from RNA?');
      expect(dna.outcome, equals(AnswerOutcome.offlineKnowledgeMatch));
      expect(dna.matchedSource?.id, equals('bio_dna_basics'));

      final lightSpeed = router.route('What is the speed of light in vacuum?');
      expect(lightSpeed.outcome, equals(AnswerOutcome.offlineKnowledgeMatch));
      expect(lightSpeed.answerText, contains('299,792,458'));
    });

    test('parses bounded device actions (timer, alarm, calendar, remember fact)', () {
      final timer = DeviceActionParser.tryParse('set a timer for 10 minutes');
      expect(timer?.type, equals(DeviceActionType.setTimer));
      expect(timer?.seconds, equals(600));

      final alarm = DeviceActionParser.tryParse('set an alarm for 6:30 pm');
      expect(alarm?.type, equals(DeviceActionType.setAlarm));
      expect(alarm?.hour, equals(18));
      expect(alarm?.minute, equals(30));

      final cal = DeviceActionParser.tryParse('add calendar event Physics revision');
      expect(cal?.type, equals(DeviceActionType.createCalendarEvent));
      expect(cal?.title, equals('Physics revision'));

      final remember = DeviceActionParser.tryParse('remember my blood group is O+');
      expect(remember?.type, equals(DeviceActionType.savePersonalFact));
      expect(remember?.factLabel, equals('Blood group'));
      expect(remember?.factValue, equals('O+'));
    });

    test('supports writable vs read-only ACTION_PROCESS_TEXT flags', () {
      final router = BasicsRouter();
      final writable = router.route(
        '25 * 4',
        fromProcessText: true,
        processTextReadOnly: false,
      );
      expect(writable.canReturnToProcessText, isTrue);
      expect(writable.processTextReplacement, equals('100'));

      final readOnly = router.route(
        '25 * 4',
        fromProcessText: true,
        processTextReadOnly: true,
      );
      expect(readOnly.canReturnToProcessText, isFalse);
    });
  });

  group('LocalWritingTemplates & ViewModel lifecycle', () {
    test('renders expanded email and letter templates with coaching tips cleanly', () {
      expect(LocalWritingTemplates.all.length, greaterThanOrEqualTo(12));
      for (final tmpl in LocalWritingTemplates.all) {
        expect(tmpl.coachingTip.trim(), isNotEmpty);
        final out = tmpl.render(
          recipient: 'Mrs. Sharma',
          sender: 'Rohan',
          reason: 'fever',
          detail: '7 Dec 2026',
        );
        expect(out, contains('Mrs. Sharma'));
        expect(out, contains('Rohan'));
        expect(out, contains('fever'));
      }
      expect(LocalWritingTemplates.detectTemplateIntent('job application'), equals('job_application'));
      expect(LocalWritingTemplates.detectTemplateIntent('deadline extension'), equals('deadline_extension'));
      expect(LocalWritingTemplates.detectTemplateIntent('resignation letter'), equals('resignation_notice'));
      expect(LocalWritingTemplates.detectTemplateIntent('write a formal email to my professor'), equals('formal_request'));
    });

    test('tracks factual today/7-day counts, status capsule state, incoming intents, and deletes all local data', () async {
      final store = _FakeStore();
      final bridge = _FakeIntentBridge()
        ..initial = const IncomingTextPayload(
          source: 'share_sheet',
          text: 'convert 2 kg to g',
          readOnly: true,
        );

      final vm = BasicsViewModel(
        store: store,
        intentBridge: bridge,
        statusResetDelay: Duration.zero,
      );
      expect(vm.statusLabel, equals('Ready offline'));
      await vm.initialize();

      expect(vm.history.length, equals(1));
      expect(vm.history.first.answerText, contains('2000 g'));
      expect(vm.usageCounts.totalLocalAnswers, equals(1));
      expect(vm.usageCounts.answersToday(), equals(1));
      expect(vm.usageCounts.fromSharedOrSelectedCount, equals(1));
      expect(vm.isWorking, isFalse);

      final yesterday = DateTime(2026, 12, 5, 22, 0);
      final today = DateTime(2026, 12, 6, 9, 30);
      final counts = LocalUsageCounts.initial()
          .recordAnswer(now: yesterday)
          .recordAnswer(now: today);
      expect(counts.answersToday(today), equals(1));
      expect(counts.answersThisWeek(today), equals(2));

      await vm.grantConsentAndSaveProfile(name: 'Kavya', city: 'Jaipur');
      expect(vm.personalFacts.length, equals(2));

      await vm.deleteAllLocalData();
      expect(store.wiped, isTrue);
      expect(vm.personalFacts, isEmpty);
      expect(vm.usageCounts.totalLocalAnswers, equals(0));
      expect(vm.usageCounts.answersToday(), equals(0));
      vm.dispose();
    });
  });
}
