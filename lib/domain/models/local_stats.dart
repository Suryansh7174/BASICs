/// Factual local-only event counts (no inferred water/energy/token savings).
class LocalUsageCounts {
  const LocalUsageCounts({
    required this.totalLocalAnswers,
    required this.weeklyTimestampsIso,
    required this.fromSharedOrSelectedCount,
  });

  factory LocalUsageCounts.initial() => const LocalUsageCounts(
        totalLocalAnswers: 0,
        weeklyTimestampsIso: <String>[],
        fromSharedOrSelectedCount: 0,
      );

  factory LocalUsageCounts.fromJson(Map<String, dynamic> json) {
    final raw = (json['weeklyTimestampsIso'] as List<dynamic>?) ?? const [];
    return LocalUsageCounts(
      totalLocalAnswers: (json['totalLocalAnswers'] as num?)?.toInt() ?? 0,
      weeklyTimestampsIso: raw.map((e) => e.toString()).toList(),
      fromSharedOrSelectedCount:
          (json['fromSharedOrSelectedCount'] as num?)?.toInt() ?? 0,
    );
  }

  final int totalLocalAnswers;
  final List<String> weeklyTimestampsIso;
  final int fromSharedOrSelectedCount;

  /// Actual local answers recorded during the current local calendar day.
  int answersToday([DateTime? now]) {
    final target = (now ?? DateTime.now()).toLocal();
    var count = 0;
    for (final iso in weeklyTimestampsIso) {
      final parsed = DateTime.tryParse(iso)?.toLocal();
      if (parsed != null &&
          parsed.year == target.year &&
          parsed.month == target.month &&
          parsed.day == target.day) {
        count++;
      }
    }
    return count;
  }

  /// Actual local answers recorded during the trailing 7 days.
  int answersThisWeek([DateTime? now]) {
    final cutoff = (now ?? DateTime.now()).subtract(const Duration(days: 7));
    var count = 0;
    for (final iso in weeklyTimestampsIso) {
      final parsed = DateTime.tryParse(iso);
      if (parsed != null && !parsed.isBefore(cutoff)) {
        count++;
      }
    }
    return count;
  }

  LocalUsageCounts recordAnswer({
    bool fromExternalIntent = false,
    DateTime? now,
  }) {
    final timestamp = (now ?? DateTime.now()).toIso8601String();
    final cutoff = (now ?? DateTime.now()).subtract(const Duration(days: 7));
    final pruned = <String>[
      for (final iso in weeklyTimestampsIso)
        if ((DateTime.tryParse(iso)?.isBefore(cutoff) ?? true) == false) iso,
      timestamp,
    ];
    return LocalUsageCounts(
      totalLocalAnswers: totalLocalAnswers + 1,
      weeklyTimestampsIso: pruned,
      fromSharedOrSelectedCount:
          fromSharedOrSelectedCount + (fromExternalIntent ? 1 : 0),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'totalLocalAnswers': totalLocalAnswers,
        'weeklyTimestampsIso': weeklyTimestampsIso,
        'fromSharedOrSelectedCount': fromSharedOrSelectedCount,
      };
}
