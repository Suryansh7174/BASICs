import 'dart:math' as math;
import 'dart:typed_data';

import 'bpe_tokenizer.dart';

/// Cached semantic entry storing the original prompt, L2-normalized embedding,
/// and cached local answer.
class SemanticCacheEntry {
  const SemanticCacheEntry({
    required this.query,
    required this.response,
    required this.vector,
    required this.matchedDocTitles,
    required this.hitCount,
  });

  final String query;
  final String response;
  final Float64List vector;
  final List<String> matchedDocTitles;
  final int hitCount;

  SemanticCacheEntry incrementHits() => SemanticCacheEntry(
        query: query,
        response: response,
        vector: vector,
        matchedDocTitles: matchedDocTitles,
        hitCount: hitCount + 1,
      );
}

/// Result of querying the semantic cache.
class CacheLookupResult {
  const CacheLookupResult({
    required this.bestSimilarity,
    this.matchedEntry,
  });

  final double bestSimilarity;
  final SemanticCacheEntry? matchedEntry;

  bool get isHit => matchedEntry != null;
}

/// On-device vectorization and cosine-similarity semantic cache.
///
/// Inspired by `zilliztech/GPTCache` and Weinberger et al. (2009) signed
/// feature hashing across word unigrams, word bigrams, and char 3-grams.
class VectorCache {
  VectorCache({
    required BpeTokenizer tokenizer,
    this.dimension = 512,
    this.maxEntries = 200,
  }) : _tokenizer = tokenizer;

  final BpeTokenizer _tokenizer;
  final int dimension;
  final int maxEntries;
  final List<SemanticCacheEntry> _entries = <SemanticCacheEntry>[];

  List<SemanticCacheEntry> get entries => List.unmodifiable(_entries);

  static const Map<String, String> _conceptClusters = <String, String>{
    'ai': 'ai_model',
    'llm': 'ai_model',
    'gpt': 'ai_model',
    'chatgpt': 'ai_model',
    'gemini': 'ai_model',
    'claude': 'ai_model',
    'chatbot': 'ai_model',
    'model': 'ai_model',
    'server': 'server_infra',
    'datacenter': 'server_infra',
    'cluster': 'server_infra',
    'cloud': 'server_infra',
    'gpu': 'server_infra',
    'water': 'cooling_water',
    'h2o': 'cooling_water',
    'cool': 'cooling_water',
    'coolant': 'cooling_water',
    'evapor': 'cooling_water',
    'thirst': 'cooling_water',
    'wast': 'resource_usage',
    'consum': 'resource_usage',
    'spend': 'resource_usage',
    'burn': 'resource_usage',
    'drain': 'resource_usage',
    'prompt': 'query_unit',
    'query': 'query_unit',
    'question': 'query_unit',
    'token': 'query_unit',
    'energy': 'electric_power',
    'power': 'electric_power',
    'electr': 'electric_power',
    'watt': 'electric_power',
  };

  /// Encodes [text] into an L2-normalized fixed-length dense vector.
  Float64List embed(String text) {
    final vec = Float64List(dimension);
    final analysis = _tokenizer.analyze(text);
    final stems = analysis.contentTokens.map(_tokenizer.stem).toList();
    final uniqueConcepts = <String>{};

    // 1. Word unigrams & canonical domain concept expansion
    for (final term in stems) {
      _accumulateFeature(vec, 'u:$term', 1.0);
      final concept = _conceptClusters[term];
      if (concept != null) {
        uniqueConcepts.add(concept);
      }
    }
    for (final concept in uniqueConcepts) {
      _accumulateFeature(vec, 'k:$concept', 3.2);
    }

    // 2. Word bigrams (phrase & intent coupling)
    for (var i = 0; i + 1 < stems.length; i++) {
      _accumulateFeature(vec, 'b:${stems[i]}_${stems[i + 1]}', 0.35);
    }

    // 3. Intra-word character trigrams (morphological & typo resilience)
    for (final term in stems) {
      if (term.length < 3) continue;
      for (var i = 0; i + 3 <= term.length; i++) {
        _accumulateFeature(vec, 'c:${term.substring(i, i + 3)}', 0.15);
      }
    }

    // L2 normalize so dot product equals exact cosine similarity.
    var normSq = 0.0;
    for (var i = 0; i < dimension; i++) {
      normSq += vec[i] * vec[i];
    }
    if (normSq > 1e-12) {
      final invNorm = 1.0 / math.sqrt(normSq);
      for (var i = 0; i < dimension; i++) {
        vec[i] *= invNorm;
      }
    }
    return vec;
  }

  /// Computes exact cosine similarity between two L2-normalized vectors.
  double cosineSimilarity(Float64List a, Float64List b) {
    var dot = 0.0;
    final n = math.min(a.length, b.length);
    for (var i = 0; i < n; i++) {
      dot += a[i] * b[i];
    }
    return dot.clamp(-1.0, 1.0);
  }

  /// Finds the closest cached query exceeding [threshold] (in `[0.5, 0.99]`).
  CacheLookupResult lookup(String query, {required double threshold}) {
    if (_entries.isEmpty) {
      return const CacheLookupResult(bestSimilarity: 0.0);
    }
    final qVec = embed(query);
    var bestScore = 0.0;
    var bestIdx = -1;

    for (var i = 0; i < _entries.length; i++) {
      final sim = cosineSimilarity(qVec, _entries[i].vector);
      if (sim > bestScore) {
        bestScore = sim;
        bestIdx = i;
      }
    }

    if (bestIdx >= 0 && bestScore >= threshold) {
      final updated = _entries.removeAt(bestIdx).incrementHits();
      _entries.add(updated); // Refresh LRU position.
      return CacheLookupResult(
        bestSimilarity: bestScore,
        matchedEntry: updated,
      );
    }

    return CacheLookupResult(bestSimilarity: bestScore);
  }

  /// Stores a validated response in the semantic cache with LRU eviction.
  void put({
    required String query,
    required String response,
    required List<String> matchedDocTitles,
  }) {
    final normalized = query.trim();
    if (normalized.isEmpty) return;

    final qVec = embed(normalized);
    // Avoid duplicating near-identical keys.
    for (var i = 0; i < _entries.length; i++) {
      if (_entries[i].query.toLowerCase() == normalized.toLowerCase()) {
        _entries.removeAt(i);
        break;
      }
    }

    if (_entries.length >= maxEntries) {
      _entries.removeAt(0);
    }

    _entries.add(
      SemanticCacheEntry(
        query: normalized,
        response: response,
        vector: qVec,
        matchedDocTitles: matchedDocTitles,
        hitCount: 0,
      ),
    );
  }

  void clear() => _entries.clear();

  void _accumulateFeature(Float64List vec, String feature, double weight) {
    final h1 = _fnv1a32(feature);
    final idx = h1 % dimension;
    final sign = ((h1 >> 16) & 1) == 0 ? 1.0 : -1.0;
    vec[idx] += sign * weight;
  }

  /// Deterministic FNV-1a 32-bit string hash (identical across Dart VM & Web JS).
  int _fnv1a32(String s) {
    var hash = 0x811c9dc5;
    for (var i = 0; i < s.length; i++) {
      hash ^= s.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash;
  }
}
