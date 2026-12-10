import 'dart:math' as math;

import 'bpe_tokenizer.dart';

enum IntentRouteClass {
  /// Suitable for an on-device 0.35B–1B quantized SLM + local tools (reasoning, rewrites, concepts).
  localSlmSuitable,

  /// Specific historical, biographical, statistical, or geographic trivia requiring verification
  /// via Live Web (Wikipedia) rather than ungrounded 0.6B offline guessing.
  verifiableFactual,

  /// Requires live real-time web state (news, weather, sports scores, stocks, crypto, FX).
  realtimeOrExternal,
}

class IntentClassification {
  const IntentClassification({
    required this.routeClass,
    required this.localScore,
    required this.externalScore,
    required this.matchedIntent,
    required this.reason,
  });

  final IntentRouteClass routeClass;
  final double localScore;
  final double externalScore;
  final String matchedIntent;
  final String reason;
}

/// Lightweight CPU static-centroid intent classifier inspired by `Model2Vec`
/// and `semantic-router` patterns. Separates concept/writing prompts from
/// verifiable trivia (to prevent small-model hallucinations) and live-web queries.
class SemanticIntentRouter {
  SemanticIntentRouter({BpeTokenizer? tokenizer})
      : _tokenizer = tokenizer ?? BpeTokenizer() {
    _buildCentroids();
  }

  static const int _dim = 256;
  final BpeTokenizer _tokenizer;
  final Map<String, List<double>> _localCentroids = <String, List<double>>{};
  late final List<double> _externalCentroid;

  static const Map<String, List<String>> _localAnchors = <String, List<String>>{
    'Plain explanation': <String>[
      'explain simply how does photosynthesis work in plants',
      'what is the difference between speed and velocity',
      'why is the sky blue simple explanation for student',
      'define osmosis mitosis newton law gravity',
      'how does a battery or capacitor work briefly',
      'why does ice float on water simple explanation',
      'why do magnets attract iron filings physics',
      'what causes rain and clouds water cycle',
    ],
    'Writing & rewrite': <String>[
      'rewrite this message politely and shorter',
      'summarize these notes into three clear bullet points',
      'fix grammar and punctuation in this short paragraph',
      'draft a quick polite thank you note or email',
      'make this text clearer and easier to read',
      'give me five simple ideas or headlines for a poster',
    ],
    'Study & everyday help': <String>[
      'help me study formulas for class physics chemistry math',
      'give a quick step by step method to solve quadratic equations',
      'what are good study habits or exam checklist tips',
      'translate this short phrase or explain an english idiom',
      'simple recipe or quick packing list for a school trip',
    ],
  };

  static const List<String> _externalAnchors = <String>[
    'who won the cricket football match score yesterday tonight',
    'what is the live stock price bitcoin nifty exchange rate right now',
    'latest breaking news headlines today live updates',
    'weather forecast rain temperature tomorrow in my city',
    'search the web for latest 2026 release announcements',
    'who is the current CEO or prime minister elected latest',
    'debug my entire 2000 line kubernetes microservice deployment',
  ];

  static final RegExp _realtimeSignals = RegExp(
    r'\b(today.?s?\s+(?:news|headlines|weather|score|scores)|(?:latest|breaking)\s+(?:\w+\s+)*news|news\s+today|live\s+(?:\w+\s+)*(?:score|scores|price|updates|match)|(?:current|today.?s?|live)\s+(?:\w+\s+)*(?:price|weather|rate)|weather(?:\s+(?:in|for|at|today|tomorrow))?|forecast|rain\s+(?:today|tomorrow)|cricket\s+scores?|ipl\s+(?:score|match|today)|bitcoin|btc(?:\s+price)?|ethereum|eth(?:\s+price)?|solana|nifty\s*(?:50)?|sensex|nasdaq|dow\s+jones|aapl|tsla|nvda|msft|googl|stock(?:\s+price)?|share\s+price|exchange\s+rate|gold\s+price|silver\s+price|(?:usd|eur|gbp|jpy)\s+(?:to|in|vs)\s+(?:inr|usd|eur|gbp)|right\s+now\s+online|browse\s+the\s+web|search\s+(?:google|the\s+web|online)|who\s+won|current\s+(?:president|prime\s+minister|ceo|chief\s+minister))\b',
    caseSensitive: false,
  );

  /// Specific encyclopedic/biographical/statistical queries where tiny offline LLMs
  /// (e.g. 0.6B) frequently hallucinate exact years, capitals, counts, or names.
  static final RegExp _verifiableFactSignals = RegExp(
    r'\b(when\s+was\s+.+\s+(?:born|founded|built|discovered|invented|signed|established)|where\s+was\s+.+\s+born|who\s+(?:was|is)\s+(?:the\s+)?(?:founder|inventor|author|president|prime\s+minister|king|queen|ceo)\s+of|who\s+(?:invented|discovered|wrote|painted|directed|composed|won|founded)|what\s+year\s+(?:was|did)|in\s+which\s+year|what\s+is\s+the\s+(?:capital|population|currency|area|height|length|depth|gdp|atomic\s+number)\s+of|how\s+(?:tall|high|long|deep|old|many\s+(?:people|countries|states|districts|goals|medals))\s+(?:is|was|are|were|did)|when\s+did\s+world\s+war)\b',
    caseSensitive: false,
  );

  void _buildCentroids() {
    for (final entry in _localAnchors.entries) {
      _localCentroids[entry.key] = _averageCentroid(entry.value);
    }
    _externalCentroid = _averageCentroid(_externalAnchors);
  }

  IntentClassification classify(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return const IntentClassification(
        routeClass: IntentRouteClass.realtimeOrExternal,
        localScore: 0,
        externalScore: 0,
        matchedIntent: 'Empty',
        reason: 'Prompt is empty.',
      );
    }

    if (_realtimeSignals.hasMatch(trimmed)) {
      return const IntentClassification(
        routeClass: IntentRouteClass.realtimeOrExternal,
        localScore: 0.15,
        externalScore: 0.92,
        matchedIntent: 'Live or web lookup',
        reason: 'Asks for live/real-time information verified via web feeds.',
      );
    }

    if (_verifiableFactSignals.hasMatch(trimmed)) {
      return const IntentClassification(
        routeClass: IntentRouteClass.verifiableFactual,
        localScore: 0.20,
        externalScore: 0.78,
        matchedIntent: 'Verified factual lookup',
        reason:
            'Specific dates, names, capitals, or statistics require Wikipedia/live verification or offline pack grounding to prevent small-model guessing.',
      );
    }

    final qVec = _embed(trimmed);
    var bestIntent = 'Plain explanation';
    var bestLocal = 0.0;
    for (final entry in _localCentroids.entries) {
      final sim = _dot(qVec, entry.value);
      if (sim > bestLocal) {
        bestLocal = sim;
        bestIntent = entry.key;
      }
    }

    final externalSim = _dot(qVec, _externalCentroid);
    final isExternal = externalSim > 0.34 && externalSim > (bestLocal + 0.08);

    if (isExternal) {
      return IntentClassification(
        routeClass: IntentRouteClass.realtimeOrExternal,
        localScore: bestLocal,
        externalScore: externalSim,
        matchedIntent: 'Live or frontier AI',
        reason: 'Looks like a live or external-web query.',
      );
    }

    return IntentClassification(
      routeClass: IntentRouteClass.localSlmSuitable,
      localScore: bestLocal,
      externalScore: externalSim,
      matchedIntent: bestIntent,
      reason: 'Fits compact offline chipset inference.',
    );
  }

  List<double> _averageCentroid(List<String> utterances) {
    final acc = List<double>.filled(_dim, 0.0);
    for (final u in utterances) {
      final v = _embed(u);
      for (var i = 0; i < _dim; i++) {
        acc[i] += v[i];
      }
    }
    return _l2Normalize(acc);
  }

  List<double> _embed(String text) {
    final vec = List<double>.filled(_dim, 0.0);
    final analysis = _tokenizer.analyze(text);

    void addFeature(String feat, double weight) {
      var h = 2166136261;
      for (var i = 0; i < feat.length; i++) {
        h ^= feat.codeUnitAt(i);
        h = (h * 16777619) & 0x7fffffff;
      }
      final idx = h % _dim;
      final sign = ((h >> 8) & 1) == 0 ? 1.0 : -1.0;
      vec[idx] += sign * weight;
    }

    for (final token in analysis.contentTokens) {
      final stem = _tokenizer.stem(token);
      addFeature('w:$stem', 1.5);
      if (stem.length >= 4) {
        for (var i = 0; i <= stem.length - 3; i++) {
          addFeature('c3:${stem.substring(i, i + 3)}', 0.45);
        }
      }
    }
    for (var i = 0; i < analysis.normalizedWords.length - 1; i++) {
      addFeature(
        'bg:${analysis.normalizedWords[i]}_${analysis.normalizedWords[i + 1]}',
        1.0,
      );
    }

    return _l2Normalize(vec);
  }

  static List<double> _l2Normalize(List<double> raw) {
    var sumSq = 0.0;
    for (final v in raw) {
      sumSq += v * v;
    }
    if (sumSq <= 1e-12) return raw;
    final norm = math.sqrt(sumSq);
    for (var i = 0; i < raw.length; i++) {
      raw[i] /= norm;
    }
    return raw;
  }

  static double _dot(List<double> a, List<double> b) {
    var acc = 0.0;
    for (var i = 0; i < _dim; i++) {
      acc += a[i] * b[i];
    }
    return acc;
  }
}
