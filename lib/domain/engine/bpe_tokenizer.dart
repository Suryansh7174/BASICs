import 'dart:math' as math;

/// Result of subword-inspired tokenization and lexical statistics for a query.
class TokenAnalysis {
  const TokenAnalysis({
    required this.normalizedWords,
    required this.contentTokens,
    required this.subwordPieces,
    required this.shannonEntropy,
    required this.estimatedCloudInputTokens,
    required this.estimatedCloudOutputTokens,
  });

  final List<String> normalizedWords;
  final List<String> contentTokens;
  final List<String> subwordPieces;
  final double shannonEntropy;
  final int estimatedCloudInputTokens;
  final int estimatedCloudOutputTokens;
}

/// Deterministic BPE-inspired subword tokenizer and Shannon entropy analyzer.
///
/// Reference: Philip Gage (1994), "A New Algorithm for Data Compression" (BPE);
/// Claude Shannon (1948), Information Entropy.
class BpeTokenizer {
  static const Set<String> _stopWords = <String>{
    'a', 'an', 'the', 'is', 'are', 'was', 'were', 'am', 'be', 'been', 'being',
    'to', 'of', 'in', 'on', 'at', 'by', 'for', 'with', 'about', 'as', 'into',
    'like', 'through', 'after', 'over', 'between', 'out', 'against', 'during',
    'without', 'before', 'under', 'around', 'among', 'and', 'but', 'or', 'nor',
    'so', 'yet', 'that', 'this', 'these', 'those', 'it', 'its', 'they', 'them',
    'please', 'plz', 'pls', 'hey', 'bro', 'dude', 'sir', 'can', 'could',
    'would', 'should', 'will', 'shall', 'do', 'does', 'did', 'have', 'has',
    'had', 'me', 'my', 'your', 'you', 'i', 'we', 'us', 'our', 'how', 'what',
    'much', 'many', 'why', 'when', 'where', 'who', 'which', 'there', 'here',
    'from', 'very', 'just', 'some', 'more', 'most', 'other', 'such', 'only',
    'same', 'than', 'too', 'also', 's',
  };

  static const List<String> _prefixes = <String>[
    'micro', 'hydro', 'multi', 'super', 'inter', 'trans', 'under', 'anti',
    'non', 'pre', 'sub', 're', 'un', 'de',
  ];

  static const List<String> _suffixes = <String>[
    'ization', 'ation', 'ingly', 'edly', 'ment', 'ness', 'able', 'ible',
    'tion', 'sion', 'ence', 'ance', 'ity', 'ing', 'ous', 'ive', 'ize', 'ise',
    'est', 'er', 'ly', 'ed', 'es', 's',
  ];

  /// Tokenizes [text] into words, filtered content tokens, BPE-like subwords,
  /// and information-theoretic entropy.
  TokenAnalysis analyze(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return const TokenAnalysis(
        normalizedWords: <String>[],
        contentTokens: <String>[],
        subwordPieces: <String>[],
        shannonEntropy: 0.0,
        estimatedCloudInputTokens: 0,
        estimatedCloudOutputTokens: 0,
      );
    }

    // Normalize curly apostrophes and split camelCase boundaries cleanly.
    final normalizedInput = trimmed.replaceAll('\u2019', "'");
    final decameled = normalizedInput.replaceAllMapped(
      RegExp(r'([a-z])([A-Z])'),
      (m) => '${m.group(1)} ${m.group(2)}',
    );

    final rawMatches = RegExp(r"[a-zA-Z0-9]+(?:'[a-zA-Z]+)?")
        .allMatches(decameled.toLowerCase())
        .map((m) => _stripPossessive(m.group(0)!))
        .where((w) => w.isNotEmpty)
        .toList();

    final content = <String>[];
    final subwords = <String>[];

    for (final word in rawMatches) {
      if (!_stopWords.contains(word) && word.length > 1) {
        content.add(word);
      }
      subwords.addAll(_segmentMorphological(word));
    }

    final entropy = _computeCharacterEntropy(trimmed);
    // Typical system+chat wrapper adds ~45 overhead tokens on cloud endpoints.
    final estIn = subwords.length + 45;
    // Cloud LLMs average verbose responses (~180-320 output tokens even for short prompts).
    final estOut = (140 + subwords.length * 6).clamp(140, 650);

    return TokenAnalysis(
      normalizedWords: rawMatches,
      contentTokens: content.isEmpty ? rawMatches : content,
      subwordPieces: subwords,
      shannonEntropy: entropy,
      estimatedCloudInputTokens: estIn,
      estimatedCloudOutputTokens: estOut,
    );
  }

  String _stripPossessive(String token) {
    if (token.endsWith("'s") && token.length > 2) {
      return token.substring(0, token.length - 2);
    }
    if (token.endsWith("'") && token.length > 1) {
      return token.substring(0, token.length - 1);
    }
    return token;
  }

  /// Light stem normalization used to align inflections in BM25 & cache lookup.
  String stem(String token) {
    var w = _stripPossessive(token.replaceAll('\u2019', "'").toLowerCase());
    if (w.length <= 3) return w;
    for (final suffix in const ['ations', 'ation', 'ments', 'ment', 'ness', 'ing', 'ies', 'es', 'ed', 'ly', 's']) {
      if (w.endsWith(suffix) && w.length - suffix.length >= 3) {
        if (suffix == 'ies') {
          return '${w.substring(0, w.length - 3)}y';
        }
        return w.substring(0, w.length - suffix.length);
      }
    }
    return w;
  }

  List<String> _segmentMorphological(String word) {
    if (word.length <= 4) return <String>[word];
    final pieces = <String>[];
    var core = word;

    for (final prefix in _prefixes) {
      if (core.startsWith(prefix) && core.length - prefix.length >= 3) {
        pieces.add(prefix);
        core = core.substring(prefix.length);
        break;
      }
    }

    String? matchedSuffix;
    for (final suffix in _suffixes) {
      if (core.endsWith(suffix) && core.length - suffix.length >= 3) {
        matchedSuffix = suffix;
        core = core.substring(0, core.length - suffix.length);
        break;
      }
    }

    pieces.add(core);
    if (matchedSuffix != null) {
      pieces.add('##$matchedSuffix');
    }
    return pieces;
  }

  double _computeCharacterEntropy(String input) {
    final counts = <int, int>{};
    for (final code in input.codeUnits) {
      counts[code] = (counts[code] ?? 0) + 1;
    }
    final len = input.codeUnits.length;
    if (len == 0) return 0.0;
    var entropy = 0.0;
    for (final count in counts.values) {
      final p = count / len;
      entropy -= p * (math.log(p) / math.ln2);
    }
    return entropy;
  }
}
