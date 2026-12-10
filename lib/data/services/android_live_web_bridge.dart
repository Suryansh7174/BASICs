import 'package:flutter/services.dart';

class LiveWebSource {
  const LiveWebSource({
    required this.title,
    required this.publisher,
    required this.url,
    required this.publishedAt,
  });

  factory LiveWebSource.fromMap(Map<dynamic, dynamic> map) {
    return LiveWebSource(
      title: map['title']?.toString() ?? '',
      publisher: map['publisher']?.toString() ?? 'Web source',
      url: map['url']?.toString() ?? '',
      publishedAt: map['publishedAt']?.toString() ?? '',
    );
  }

  final String title;
  final String publisher;
  final String url;
  final String publishedAt;
}

class LiveWebLookupResult {
  const LiveWebLookupResult({
    required this.success,
    this.category = '',
    this.summaryFacts = const <String>[],
    this.sources = const <LiveWebSource>[],
    this.fetchedAt = '',
    this.error,
  });

  factory LiveWebLookupResult.unavailable([String? message]) =>
      LiveWebLookupResult(
        success: false,
        error: message ?? 'Live web lookup unavailable.',
      );

  factory LiveWebLookupResult.fromMap(Map<dynamic, dynamic> map) {
    final facts = (map['summaryFacts'] as List<dynamic>? ?? const <dynamic>[])
        .map((e) => e.toString())
        .where((s) => s.trim().isNotEmpty)
        .toList();
    final sources = (map['sources'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map<dynamic, dynamic>>()
        .map(LiveWebSource.fromMap)
        .toList();
    return LiveWebLookupResult(
      success: map['success'] as bool? ?? false,
      category: map['category']?.toString() ?? 'Live web',
      summaryFacts: facts,
      sources: sources,
      fetchedAt: map['fetchedAt']?.toString() ?? '',
      error: map['error']?.toString(),
    );
  }

  final bool success;
  final String category;
  final List<String> summaryFacts;
  final List<LiveWebSource> sources;
  final String fetchedAt;
  final String? error;
}

/// Platform channel bridge to Android's keyless [LiveWebManager].
class AndroidLiveWebBridge {
  static const MethodChannel _channel = MethodChannel('com.kvs.basics/live_web');

  Future<LiveWebLookupResult> lookup(String query) async {
    try {
      final raw = await _channel.invokeMethod<dynamic>(
        'lookup',
        <String, dynamic>{'query': query},
      );
      if (raw is Map<dynamic, dynamic>) {
        return LiveWebLookupResult.fromMap(raw);
      }
    } catch (_) {
      // Non-Android / unit-test hosts return unavailable cleanly.
    }
    return LiveWebLookupResult.unavailable();
  }
}
