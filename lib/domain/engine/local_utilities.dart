import 'dart:math' as math;

import 'math_solver.dart';

/// Result of resolving a deterministic local utility (time, date, conversion, math).
class UtilityResolution {
  const UtilityResolution({
    required this.answerText,
    required this.workingText,
    required this.returnableValue,
  });

  final String answerText;
  final String workingText;
  final String returnableValue;
}

/// Deterministic local utilities for date/time, explicit unit conversions,
/// text/day counters, coin/dice helpers, and arithmetic via [MathSolver].
class LocalUtilities {
  LocalUtilities({MathSolver? mathSolver})
      : _mathSolver = mathSolver ?? MathSolver();

  final MathSolver _mathSolver;
  static final math.Random _rng = math.Random();

  static const List<String> _weekdays = <String>[
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
  ];

  static const List<String> _months = <String>[
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  /// Attempts to resolve [input] cleanly on-device. Returns `null` if [input]
  /// is not a supported deterministic utility.
  UtilityResolution? tryResolve(String input, {DateTime? now}) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;
    final lower = trimmed.toLowerCase();

    // 1. Local Date / Time / Day of week
    final current = now ?? DateTime.now();
    final isTimeQuery = RegExp(
      r'\b(what\s+time\s+is\s+it|current\s+time|time\s+now)\b',
    ).hasMatch(lower);
    final isDateQuery = RegExp(
      r'\b(what\s+is\s+today.?s\s+date|today.?s\s+date|current\s+date|what\s+date\s+is\s+it)\b',
    ).hasMatch(lower);
    final isDayQuery = RegExp(
      r'\b(what\s+day\s+is\s+(it|today)|day\s+of\s+(the\s+)?week)\b',
    ).hasMatch(lower);

    if (isTimeQuery || isDateQuery || isDayQuery) {
      final hh = current.hour.toString().padLeft(2, '0');
      final mm = current.minute.toString().padLeft(2, '0');
      final weekday = _weekdays[current.weekday - 1];
      final month = _months[current.month - 1];
      final dateStr = '$weekday, ${current.day} $month ${current.year}';

      if (isTimeQuery && !isDateQuery) {
        return UtilityResolution(
          answerText: 'Current device time is $hh:$mm ($dateStr).',
          workingText: 'Read from the device system clock (no remote service called).',
          returnableValue: '$hh:$mm',
        );
      }
      if (isDayQuery && !isDateQuery) {
        return UtilityResolution(
          answerText: 'Today is $weekday ($dateStr).',
          workingText: 'Read from the device system calendar.',
          returnableValue: weekday,
        );
      }
      return UtilityResolution(
        answerText: 'Today is $dateStr.',
        workingText: 'Read from the device system calendar (local time $hh:$mm).',
        returnableValue: dateStr,
      );
    }

    // 1b. Countdown / days until ISO or YYYY date
    final daysUntilMatch = RegExp(
      r'\b(?:how\s+many\s+)?days\s+(?:until|to|left\s+(?:until|for))\s+(\d{4}-\d{2}-\d{2})\b',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (daysUntilMatch != null) {
      final target = DateTime.tryParse(daysUntilMatch.group(1)!);
      if (target != null) {
        final todayDate = DateTime(current.year, current.month, current.day);
        final diffDays = target.difference(todayDate).inDays;
        final label = diffDays >= 0
            ? '$diffDays day${diffDays == 1 ? '' : 's'} remaining until ${daysUntilMatch.group(1)}.'
            : '${diffDays.abs()} day${diffDays.abs() == 1 ? '' : 's'} ago (${daysUntilMatch.group(1)}).';
        return UtilityResolution(
          answerText: label,
          workingText: 'Computed locally from device calendar date.',
          returnableValue: '$diffDays days',
        );
      }
    }

    // 1c. Word & character counter ("word count: ..." / "count words in ...")
    final wcMatch = RegExp(
      r'^(?:word\s+count\s*:\s*|count\s+words\s+(?:in\s+)?:?\s*)(.+)$',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(trimmed);
    if (wcMatch != null) {
      final sample = wcMatch.group(1)!.trim();
      final words = sample.isEmpty
          ? 0
          : sample.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
      final chars = sample.length;
      return UtilityResolution(
        answerText: '$words word${words == 1 ? '' : 's'}, $chars character${chars == 1 ? '' : 's'}.',
        workingText: 'Counted locally on device without calling external servers.',
        returnableValue: '$words words',
      );
    }

    // 1d. Simple random coin toss / dice roll
    if (RegExp(r'^(?:flip|toss)\s+(?:a\s+)?coin\??$').hasMatch(lower)) {
      final face = _rng.nextBool() ? 'Heads' : 'Tails';
      return UtilityResolution(
        answerText: 'Coin toss: $face',
        workingText: 'Generated locally on device.',
        returnableValue: face,
      );
    }
    if (RegExp(r'^roll\s+(?:a\s+)?dic?e\??$').hasMatch(lower)) {
      final roll = _rng.nextInt(6) + 1;
      return UtilityResolution(
        answerText: 'Dice roll: $roll',
        workingText: 'Generated locally (1–6) on device.',
        returnableValue: '$roll',
      );
    }

    // 2. Explicit Unit Conversion ("convert 15 km to m", "100 C in F")
    final unitMatch = RegExp(
      r'(?:convert\s+)?(-?\d+(?:\.\d+)?)\s*(km|kilometers?|m|meters?|cm|centimeters?|mi|miles?|ft|feet|foot|kg|kilograms?|g|grams?|lbs?|pounds?|l|liters?|litres?|ml|milliliters?|millilitres?|c|celsius|f|fahrenheit|hours?|hrs?|minutes?|mins?|gb|mb|kb)\s+(?:to|in|into)\s+(km|kilometers?|m|meters?|cm|centimeters?|mi|miles?|ft|feet|foot|kg|kilograms?|g|grams?|lbs?|pounds?|l|liters?|litres?|ml|milliliters?|millilitres?|c|celsius|f|fahrenheit|hours?|hrs?|minutes?|mins?|gb|mb|kb)\b',
      caseSensitive: false,
    ).firstMatch(trimmed);

    if (unitMatch != null) {
      final value = double.tryParse(unitMatch.group(1)!);
      final from = _normalizeUnit(unitMatch.group(2)!);
      final to = _normalizeUnit(unitMatch.group(3)!);
      if (value != null && from != null && to != null) {
        final converted = _convertUnit(value, from, to);
        if (converted != null) {
          return UtilityResolution(
            answerText: '${_fmt(value)} $from = ${_fmt(converted.value)} $to',
            workingText: converted.working,
            returnableValue: '${_fmt(converted.value)} $to',
          );
        }
      }
    }

    // 3. Deterministic AST Arithmetic via MathSolver
    final mathRes = _mathSolver.tryEvaluate(trimmed);
    if (mathRes != null) {
      return UtilityResolution(
        answerText: 'Result: ${mathRes.formattedValue}',
        workingText: 'Parsed expression: ${mathRes.expression} = ${mathRes.formattedValue}',
        returnableValue: mathRes.formattedValue,
      );
    }

    return null;
  }

  static String? _normalizeUnit(String raw) {
    final u = raw.toLowerCase();
    if (u == 'km' || u.startsWith('kilometer')) return 'km';
    if (u == 'm' || u.startsWith('meter')) return 'm';
    if (u == 'cm' || u.startsWith('centimeter')) return 'cm';
    if (u == 'mi' || u.startsWith('mile')) return 'mi';
    if (u == 'ft' || u == 'feet' || u == 'foot') return 'ft';
    if (u == 'kg' || u.startsWith('kilogram')) return 'kg';
    if (u == 'g' || u.startsWith('gram')) return 'g';
    if (u == 'lb' || u == 'lbs' || u.startsWith('pound')) return 'lb';
    if (u == 'l' || u.startsWith('liter') || u.startsWith('litre')) return 'L';
    if (u == 'ml' || u.startsWith('milliliter') || u.startsWith('millilitre')) return 'mL';
    if (u == 'c' || u == 'celsius') return '°C';
    if (u == 'f' || u == 'fahrenheit') return '°F';
    if (u.startsWith('hour') || u.startsWith('hr')) return 'hours';
    if (u.startsWith('minute') || u.startsWith('min')) return 'minutes';
    if (u == 'gb') return 'GB';
    if (u == 'mb') return 'MB';
    if (u == 'kb') return 'KB';
    return null;
  }

  static ({double value, String working})? _convertUnit(
    double v,
    String from,
    String to,
  ) {
    if (from == to) {
      return (value: v, working: 'Same unit: ${_fmt(v)} $from');
    }
    const lengthFactors = <String, double>{
      'km': 1000.0,
      'm': 1.0,
      'cm': 0.01,
      'mi': 1609.344,
      'ft': 0.3048,
    };
    const massFactors = <String, double>{'kg': 1000.0, 'g': 1.0, 'lb': 453.59237};
    const volumeFactors = <String, double>{'L': 1000.0, 'mL': 1.0};
    const timeFactors = <String, double>{'hours': 60.0, 'minutes': 1.0};
    const dataFactors = <String, double>{
      'GB': 1048576.0,
      'MB': 1024.0,
      'KB': 1.0,
    };

    for (final table in [lengthFactors, massFactors, volumeFactors, timeFactors, dataFactors]) {
      if (table.containsKey(from) && table.containsKey(to)) {
        final ratio = table[from]! / table[to]!;
        final out = v * ratio;
        return (
          value: out,
          working: 'Conversion: ${_fmt(v)} $from × ${_fmt(ratio)} = ${_fmt(out)} $to',
        );
      }
    }

    if (from == '°C' && to == '°F') {
      final out = (v * 9.0 / 5.0) + 32.0;
      return (
        value: out,
        working: 'Formula: (${_fmt(v)} × 9/5) + 32 = ${_fmt(out)} °F',
      );
    }
    if (from == '°F' && to == '°C') {
      final out = (v - 32.0) * 5.0 / 9.0;
      return (
        value: out,
        working: 'Formula: (${_fmt(v)} - 32) × 5/9 = ${_fmt(out)} °C',
      );
    }
    return null;
  }

  static String _fmt(double v) {
    if ((v - v.roundToDouble()).abs() < 1e-9 && v.abs() < 1e15) {
      return v.round().toString();
    }
    return v.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '');
  }
}
