import 'dart:math' as math;
import 'dart:typed_data';

import '../models/knowledge_doc.dart';
import 'bpe_tokenizer.dart';
import 'vector_cache.dart';

/// Ranked retrieval match combining Okapi BM25 and semantic cosine similarity.
class RetrievalMatch {
  const RetrievalMatch({
    required this.doc,
    required this.bm25Score,
    required this.cosineScore,
    required this.hybridScore,
    this.matchedQueryTerms = 0,
    this.headerMatchCount = 0,
    this.effectiveQueryTermCount = 0,
  });

  final KnowledgeDoc doc;
  final double bm25Score;
  final double cosineScore;
  final double hybridScore;
  final int matchedQueryTerms;
  final int headerMatchCount;
  final int effectiveQueryTermCount;
}

class _IndexedDoc {
  const _IndexedDoc({
    required this.doc,
    required this.termFreqs,
    required this.headerStems,
    required this.length,
    required this.vector,
  });

  final KnowledgeDoc doc;
  final Map<String, int> termFreqs;
  final Set<String> headerStems;
  final int length;
  final Float64List vector;
}

/// On-device Okapi BM25 + Vector Hybrid Retriever with MobileRAG Selective
/// Content Reduction (SCR) via Maximal Marginal Relevance (MMR).
///
/// References:
/// - Robertson & Zaragoza (2009), Okapi BM25
/// - Park, Lee & Kim (2025), MobileRAG (`arXiv:2507.01079`)
class Bm25Retriever {
  Bm25Retriever({
    required BpeTokenizer tokenizer,
    required VectorCache vectorEmbedder,
    required List<KnowledgeDoc> documents,
    this.k1 = 1.5,
    this.b = 0.75,
  })  : _tokenizer = tokenizer,
        _embedder = vectorEmbedder {
    _buildIndex(documents);
  }

  /// Conversational, instruction, number, and tool-boilerplate stems ignored by
  /// corpus matching so incidental prose overlaps never hijack general queries.
  static const Set<String> _nonRetrievalStems = <String>{
    'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine',
    'ten', 'eleven', 'twelve', 'twenty', 'thirty', 'forty', 'fifty', 'hundred',
    'line', 'short', 'brief', 'explain', 'tell', 'give', 'show', 'writ', 'write',
    'compos', 'compose', 'call', 'run', 'execut', 'execute', 'invok', 'invoke',
    'use', 'tool', 'get', 'make', 'find', 'check', 'help', 'comput', 'compute',
    'calculat', 'calculate', 'divid', 'divide', 'multiply', 'multipli', 'time',
    'tim', 'plu', 'plus', 'minu', 'minus', 'poem', 'haiku', 'story', 'sentenc',
    'sentence', 'word', 'today', 'right', 'now', 'someth', 'something',
    'anyth', 'anything', 'someon', 'someone', 'answer', 'question', 'greet',
    'morn', 'morning', 'local',
  };

  final BpeTokenizer _tokenizer;
  final VectorCache _embedder;
  final double k1;
  final double b;

  final List<_IndexedDoc> _index = <_IndexedDoc>[];
  final Map<String, double> _idf = <String, double>{};
  double _avgDocLen = 1.0;

  int get documentCount => _index.length;

  void addDocument(KnowledgeDoc doc) {
    final allDocs = _index.map((e) => e.doc).toList()..add(doc);
    _buildIndex(allDocs);
  }

  List<String> _meaningfulStems(String text) {
    final analysis = _tokenizer.analyze(text);
    return analysis.contentTokens
        .map(_tokenizer.stem)
        .where((s) => !_nonRetrievalStems.contains(s))
        .toList();
  }

  void _buildIndex(List<KnowledgeDoc> documents) {
    _index.clear();
    _idf.clear();
    if (documents.isEmpty) {
      _avgDocLen = 1.0;
      return;
    }

    final docFreq = <String, int>{};
    var totalLen = 0;

    for (final doc in documents) {
      final stemmed = _meaningfulStems(doc.searchableText);
      final headerSource = '${doc.title} ${doc.category} ${doc.keywords.join(' ')}';
      final headerStems = _tokenizer
          .analyze(headerSource)
          .contentTokens
          .map(_tokenizer.stem)
          .toSet();
      final tf = <String, int>{};
      for (final term in stemmed) {
        tf[term] = (tf[term] ?? 0) + 1;
      }
      for (final uniqueTerm in tf.keys) {
        docFreq[uniqueTerm] = (docFreq[uniqueTerm] ?? 0) + 1;
      }
      totalLen += stemmed.length;
      _index.add(
        _IndexedDoc(
          doc: doc,
          termFreqs: tf,
          headerStems: headerStems,
          length: math.max(1, stemmed.length),
          vector: _embedder.embed(doc.searchableText),
        ),
      );
    }

    final n = documents.length;
    _avgDocLen = math.max(1.0, totalLen / n);
    for (final entry in docFreq.entries) {
      final df = entry.value;
      _idf[entry.key] = math.log(((n - df + 0.5) / (df + 0.5)) + 1.0);
    }
  }

  /// Retrieves top [topK] documents ranked by saturating Okapi BM25 + Vector similarity.
  List<RetrievalMatch> retrieve(String query, {int topK = 3}) {
    if (_index.isEmpty) return const <RetrievalMatch>[];

    final queryTerms = _meaningfulStems(query).toSet().toList();
    if (queryTerms.isEmpty) return const <RetrievalMatch>[];

    final queryVec = _embedder.embed(query);
    final results = <RetrievalMatch>[];

    for (final item in _index) {
      var bm25 = 0.0;
      var matchedTerms = 0;
      var headerHits = 0;
      for (final term in queryTerms) {
        final tf = item.termFreqs[term] ?? 0;
        final inHeader = item.headerStems.contains(term);
        if (tf == 0 && !inHeader) continue;
        matchedTerms++;
        if (inHeader) headerHits++;
        if (tf > 0) {
          final idf = _idf[term] ?? 0.0;
          final denom = tf + k1 * (1.0 - b + b * (item.length / _avgDocLen));
          bm25 += idf * ((tf * (k1 + 1.0)) / denom);
        } else if (inHeader) {
          bm25 += _idf[term] ?? 1.2;
        }
      }

      final cosine = _embedder.cosineSimilarity(queryVec, item.vector).clamp(0.0, 1.0);
      // Monotonic BM25 saturation avoids self-normalizing weak single-word hits to 1.0.
      final satBm25 = bm25 / (bm25 + 1.5);
      final hybrid = 0.68 * satBm25 + 0.32 * cosine;
      if (bm25 > 0.05 && matchedTerms > 0) {
        results.add(
          RetrievalMatch(
            doc: item.doc,
            bm25Score: bm25,
            cosineScore: cosine,
            hybridScore: hybrid,
            matchedQueryTerms: matchedTerms,
            headerMatchCount: headerHits,
            effectiveQueryTermCount: queryTerms.length,
          ),
        );
      }
    }

    results.sort((a, b) => b.hybridScore.compareTo(a.hybridScore));
    return results.take(topK).toList();
  }

  /// MobileRAG Selective Content Reduction (SCR): selects up to [maxFacts]
  /// non-redundant atomic facts across [matches] using Maximal Marginal Relevance.
  List<String> selectCompressedFacts(
    String query,
    List<RetrievalMatch> matches, {
    int maxFacts = 4,
  }) {
    if (matches.isEmpty) return const <String>[];
    final qTokens = _tokenizer.analyze(query).contentTokens.map(_tokenizer.stem).toSet();

    final candidates = <({String fact, Set<String> tokens, double relevance})>[];
    for (var mIdx = 0; mIdx < matches.length; mIdx++) {
      final docWeight = 1.0 / (mIdx + 1);
      for (final fact in matches[mIdx].doc.keyFacts) {
        final fTokens = _tokenizer.analyze(fact).contentTokens.map(_tokenizer.stem).toSet();
        final overlap = qTokens.isEmpty
            ? 0.0
            : fTokens.intersection(qTokens).length / math.sqrt(math.max(1, fTokens.length));
        candidates.add((
          fact: fact,
          tokens: fTokens,
          relevance: overlap * 0.7 + matches[mIdx].hybridScore * 0.3 * docWeight,
        ));
      }
    }

    final selected = <({String fact, Set<String> tokens, double relevance})>[];
    while (selected.length < maxFacts && candidates.isNotEmpty) {
      var bestIdx = 0;
      var bestMmr = -1e9;
      for (var i = 0; i < candidates.length; i++) {
        final cand = candidates[i];
        var maxSim = 0.0;
        for (final chosen in selected) {
          final sim = _jaccard(cand.tokens, chosen.tokens);
          if (sim > maxSim) maxSim = sim;
        }
        final mmr = 0.75 * cand.relevance - 0.25 * maxSim;
        if (mmr > bestMmr) {
          bestMmr = mmr;
          bestIdx = i;
        }
      }
      selected.add(candidates.removeAt(bestIdx));
    }

    return selected.map((e) => e.fact).toList();
  }

  double _jaccard(Set<String> a, Set<String> b) {
    if (a.isEmpty || b.isEmpty) return 0.0;
    final inter = a.intersection(b).length;
    final union = a.union(b).length;
    return union == 0 ? 0.0 : inter / union;
  }
}
