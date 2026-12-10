import 'package:basics_app/domain/engine/bpe_tokenizer.dart';
import 'package:basics_app/domain/engine/math_solver.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BpeTokenizer extreme cases', () {
    final tokenizer = BpeTokenizer();

    test('handles empty and whitespace-only input cleanly', () {
      final res = tokenizer.analyze('   \n\t  ');
      expect(res.normalizedWords, isEmpty);
      expect(res.subwordPieces, isEmpty);
      expect(res.shannonEntropy, equals(0.0));
    });

    test('splits camelCase and morphological affixes', () {
      final res = tokenizer.analyze('hydroElectric microPlastic vaporization');
      expect(res.normalizedWords, contains('hydro'));
      expect(res.normalizedWords, contains('electric'));
      expect(res.subwordPieces, contains('micro'));
      expect(res.subwordPieces, contains('##ization'));
      expect(res.shannonEntropy, greaterThan(2.5));
    });

    test('handles Unicode, symbols, and long 2,000-char stress input without crashing', () {
      final longInput = List.filled(200, 'sustainability💧123! ').join();
      final res = tokenizer.analyze(longInput);
      expect(res.normalizedWords.length, equals(400));
      expect(res.estimatedCloudOutputTokens, lessThanOrEqualTo(650));
    });
  });

  group('MathSolver recursive-descent AST extreme cases', () {
    final solver = MathSolver();

    test('evaluates natural language arithmetic and precedence accurately', () {
      expect(solver.tryEvaluate('what is 2 + 3 * 4?')?.formattedValue, equals('14'));
      expect(solver.tryEvaluate('calculate (12 + 8) ^ 2 / 5')?.formattedValue, equals('80'));
      expect(solver.tryEvaluate('2^3^2')?.formattedValue, equals('512')); // right-associative
      expect(solver.tryEvaluate('sqrt(144) + abs(-7)')?.formattedValue, equals('19'));
      expect(solver.tryEvaluate('what is 15% of 840')?.formattedValue, equals('126'));
    });

    test('rejects division/modulo by zero, unmatched parens, and overflow safely', () {
      expect(solver.tryEvaluate('10 / 0'), isNull);
      expect(solver.tryEvaluate('10 % 0'), isNull);
      expect(solver.tryEvaluate('sqrt(-9)'), isNull);
      expect(solver.tryEvaluate('(5 + 3'), isNull);
      expect(solver.tryEvaluate('5 + 3)'), isNull);
      expect(solver.tryEvaluate('10 ^ 5000'), isNull); // Infinity rejected
    });

    test('rejects excessive nesting without stack overflow', () {
      final deep = '${'(' * 100}1${')' * 100}';
      expect(solver.tryEvaluate(deep), isNull);
    });

    test('does not hijack non-math STEM sentences containing numbers', () {
      expect(solver.tryEvaluate('India Viksit Bharat 2047 vision'), isNull);
      expect(solver.tryEvaluate('explain class 10 reflection'), isNull);
    });
  });
}
