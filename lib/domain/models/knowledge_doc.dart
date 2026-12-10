/// A reviewed, source-labelled public reference entry in the offline knowledge pack.
class KnowledgeDoc {
  const KnowledgeDoc({
    required this.id,
    required this.title,
    required this.category,
    required this.publisher,
    required this.sourceUrlOrId,
    required this.updatedDate,
    required this.license,
    required this.keywords,
    required this.keyFacts,
    this.mayBeTimeSensitive = false,
  });

  final String id;
  final String title;
  final String category;
  final String publisher;
  final String sourceUrlOrId;
  final String updatedDate;
  final String license;
  final List<String> keywords;
  final List<String> keyFacts;
  final bool mayBeTimeSensitive;

  /// Full searchable text combining title, category, keywords, and curated facts.
  String get searchableText =>
      '$title $category ${keywords.join(' ')} ${keyFacts.join(' ')}';
}
