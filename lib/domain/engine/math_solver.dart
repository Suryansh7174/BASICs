import 'dart:math' as math;

/// Result of deterministic mathematical expression parsing.
class MathEvalResult {
  const MathEvalResult({
    required this.expression,
    required this.formattedValue,
    required this.numericValue,
  });

  final String expression;
  final String formattedValue;
  final double numericValue;
}

/// Deterministic recursive-descent parser for arithmetic, exponents,
/// percentages (`20% of 500`), and basic functions (`sqrt`, `abs`).
///
/// Ensures arithmetic queries never touch neural compute or server water.
class MathSolver {
  static const int _maxDepth = 64;

  /// Attempts to extract and evaluate a pure arithmetic expression from [input].
  /// Returns `null` if [input] is not safely resolvable as a math calculation.
  MathEvalResult? tryEvaluate(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;

    // Handle natural language percentage phrasing: "what is 15% of 840?"
    final percentOfMatch = RegExp(
      r'(-?\d+(?:\.\d+)?)\s*%\s*of\s*(-?\d+(?:\.\d+)?)',
      caseSensitive: false,
    ).firstMatch(trimmed);

    if (percentOfMatch != null) {
      final pct = double.tryParse(percentOfMatch.group(1)!);
      final base = double.tryParse(percentOfMatch.group(2)!);
      if (pct != null && base != null) {
        final value = (pct / 100.0) * base;
        if (value.isFinite) {
          return MathEvalResult(
            expression: '$pct% of $base',
            formattedValue: _formatNumber(value),
            numericValue: value,
          );
        }
      }
    }

    // Reject clear non-math sentences that happen to contain digits (e.g., "India 2047 vision", "class 10 science").
    var candidate = trimmed
        .replaceAll(RegExp(r'^(what is|whats|what\x27s|calculate|compute|evaluate|solve|find)\s+', caseSensitive: false), '')
        .replaceAll(RegExp(r'[?=]+$'), '')
        .trim();

    // Must contain at least one arithmetic operator or math function call.
    final hasOperatorOrFunc = RegExp(r'[+\-*/^%]|sqrt\s*\(|abs\s*\(', caseSensitive: false).hasMatch(candidate);
    if (!hasOperatorOrFunc) return null;

    // Strip whitespace and verify only safe mathematical symbols/functions remain.
    final sanitized = candidate
        .replaceAll(RegExp(r'\s+'), '')
        .replaceAll('×', '*')
        .replaceAll('÷', '/');

    final tokens = _tokenize(sanitized);
    if (tokens == null || tokens.isEmpty) return null;

    try {
      final parser = _Parser(tokens);
      final value = parser.parseExpression(0);
      if (!parser.isAtEnd || !value.isFinite) return null;
      return MathEvalResult(
        expression: candidate,
        formattedValue: _formatNumber(value),
        numericValue: value,
      );
    } catch (_) {
      return null;
    }
  }

  List<_Tok>? _tokenize(String s) {
    final out = <_Tok>[];
    var i = 0;
    while (i < s.length) {
      final ch = s[i];
      if (_isDigit(ch) || ch == '.') {
        final start = i;
        var dotCount = 0;
        while (i < s.length && (_isDigit(s[i]) || s[i] == '.')) {
          if (s[i] == '.') dotCount++;
          if (dotCount > 1) return null;
          i++;
        }
        final numVal = double.tryParse(s.substring(start, i));
        if (numVal == null) return null;
        out.add(_Tok(_TokType.number, number: numVal));
        continue;
      }

      if (_isAlpha(ch)) {
        final start = i;
        while (i < s.length && _isAlpha(s[i])) {
          i++;
        }
        final ident = s.substring(start, i).toLowerCase();
        if (ident == 'pi') {
          out.add(_Tok(_TokType.number, number: math.pi));
        } else if (ident == 'e') {
          out.add(_Tok(_TokType.number, number: math.e));
        } else if (ident == 'sqrt' || ident == 'abs') {
          out.add(_Tok(_TokType.func, text: ident));
        } else {
          return null;
        }
        continue;
      }

      if ('+-*/^%()'.contains(ch)) {
        out.add(_Tok(_TokType.op, text: ch));
        i++;
        continue;
      }

      return null;
    }
    return out;
  }

  static bool _isDigit(String ch) => ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57;
  static bool _isAlpha(String ch) {
    final c = ch.codeUnitAt(0);
    return (c >= 65 && c <= 90) || (c >= 97 && c <= 122);
  }

  static String _formatNumber(double val) {
    if ((val - val.roundToDouble()).abs() < 1e-10 && val.abs() < 1e15) {
      return val.round().toString();
    }
    final fixed = val.toStringAsFixed(6);
    return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
  }
}

enum _TokType { number, op, func }

class _Tok {
  const _Tok(this.type, {this.number, this.text});
  final _TokType type;
  final double? number;
  final String? text;
}

class _Parser {
  _Parser(this.tokens);

  final List<_Tok> tokens;
  int pos = 0;

  bool get isAtEnd => pos >= tokens.length;

  _Tok get current => tokens[pos];

  double parseExpression(int depth) {
    if (depth > MathSolver._maxDepth) {
      throw const FormatException('Expression too deeply nested');
    }
    var left = parseTerm(depth + 1);
    while (!isAtEnd && (current.text == '+' || current.text == '-')) {
      final op = current.text!;
      pos++;
      final right = parseTerm(depth + 1);
      left = op == '+' ? left + right : left - right;
    }
    return left;
  }

  double parseTerm(int depth) {
    var left = parsePower(depth + 1);
    while (!isAtEnd &&
        (current.text == '*' || current.text == '/' || current.text == '%')) {
      final op = current.text!;
      pos++;
      final right = parsePower(depth + 1);
      if (op == '*') {
        left *= right;
      } else if (op == '/') {
        if (right == 0) throw const FormatException('Division by zero');
        left /= right;
      } else {
        if (right == 0) throw const FormatException('Modulo by zero');
        left %= right;
      }
    }
    return left;
  }

  double parsePower(int depth) {
    final base = parseUnary(depth + 1);
    if (!isAtEnd && current.text == '^') {
      pos++;
      final exponent = parsePower(depth + 1);
      return math.pow(base, exponent).toDouble();
    }
    return base;
  }

  double parseUnary(int depth) {
    if (!isAtEnd && (current.text == '+' || current.text == '-')) {
      final op = current.text!;
      pos++;
      final val = parseUnary(depth + 1);
      return op == '-' ? -val : val;
    }
    return parsePrimary(depth + 1);
  }

  double parsePrimary(int depth) {
    if (isAtEnd) throw const FormatException('Unexpected end of expression');
    final tok = current;

    if (tok.type == _TokType.number) {
      pos++;
      return tok.number!;
    }

    if (tok.type == _TokType.func) {
      final fn = tok.text!;
      pos++;
      if (isAtEnd || current.text != '(') {
        throw const FormatException('Expected ( after function');
      }
      pos++;
      final arg = parseExpression(depth + 1);
      if (isAtEnd || current.text != ')') {
        throw const FormatException('Expected )');
      }
      pos++;
      if (fn == 'sqrt') {
        if (arg < 0) throw const FormatException('Negative sqrt');
        return math.sqrt(arg);
      }
      return arg.abs();
    }

    if (tok.text == '(') {
      pos++;
      final val = parseExpression(depth + 1);
      if (isAtEnd || current.text != ')') {
        throw const FormatException('Mismatched parenthesis');
      }
      pos++;
      return val;
    }

    throw const FormatException('Unexpected token');
  }
}
