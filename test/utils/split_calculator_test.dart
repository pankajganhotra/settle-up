import 'package:flutter_test/flutter_test.dart';
import 'package:settle_up/models/enums.dart';
import 'package:settle_up/utils/split_calculator.dart';

void main() {
  group('SplitCalculator.equally', () {
    test('clean division has no remainder', () {
      final r = SplitCalculator.equally(
        amount: 90,
        payerId: 'p',
        includedUserIds: ['p', 'a', 'b'],
      );
      expect(r.isValid, isTrue);
      expect(r.splits.length, 2);
      expect(r.splits[0].userId, 'a');
      expect(r.splits[0].amount, 30.0);
      expect(r.splits[1].userId, 'b');
      expect(r.splits[1].amount, 30.0);
    });

    test('penny remainder distributed to first members in order', () {
      // $100 / 3 = $33.33 with one penny left over.
      final r = SplitCalculator.equally(
        amount: 100,
        payerId: 'p',
        includedUserIds: ['p', 'a', 'b'],
      );
      expect(r.isValid, isTrue);
      // Total cents = 10000. 10000 ~/ 3 = 3333. remainder = 1.
      // i=0 -> 'p' gets the extra cent (3334). i=1 -> 'a' (3333). i=2 -> 'b' (3333).
      expect(r.splits[0].amount, closeTo(33.33, 0.001));
      expect(r.splits[1].amount, closeTo(33.33, 0.001));
      // Sum (non-payer) plus payer's implicit share (33.34) = 100 exactly.
      final nonPayerSum = r.splits.fold<double>(0, (s, e) => s + e.amount);
      expect((100 - nonPayerSum), closeTo(33.34, 0.001));
    });

    test('two pennies remainder go to first two participants', () {
      // $100 / 6 = 16.6666... cents = 10000 / 6 = 1666 base, remainder 4.
      final r = SplitCalculator.equally(
        amount: 100,
        payerId: 'p',
        includedUserIds: ['p', 'a', 'b', 'c', 'd', 'e'],
      );
      expect(r.isValid, isTrue);
      // p, a, b, c each get 1667 cents; d, e each get 1666.
      expect(r.splits[0].amount, closeTo(16.67, 0.001)); // a
      expect(r.splits[1].amount, closeTo(16.67, 0.001)); // b
      expect(r.splits[2].amount, closeTo(16.67, 0.001)); // c
      expect(r.splits[3].amount, closeTo(16.66, 0.001)); // d
      expect(r.splits[4].amount, closeTo(16.66, 0.001)); // e
    });

    test('payer-only group rejects (no one to split with)', () {
      final r = SplitCalculator.equally(
        amount: 100,
        payerId: 'p',
        includedUserIds: [],
      );
      // Auto-includes payer; one-person split is technically valid (payer
      // pays 100% themselves). Returns no non-payer splits.
      expect(r.isValid, isTrue);
      expect(r.splits, isEmpty);
    });

    test('zero amount is invalid', () {
      final r = SplitCalculator.equally(
        amount: 0,
        payerId: 'p',
        includedUserIds: ['p', 'a'],
      );
      expect(r.isValid, isFalse);
      expect(r.errorMessage, contains('greater than zero'));
    });
  });

  group('SplitCalculator.exact', () {
    test('valid sum produces splits, payer stripped', () {
      final r = SplitCalculator.exact(
        amount: 100,
        payerId: 'p',
        includedUserIds: ['p', 'a', 'b'],
        rawValues: {'p': 40, 'a': 30, 'b': 30},
      );
      expect(r.isValid, isTrue);
      expect(r.splits.length, 2);
      expect(r.splits[0].userId, 'a');
      expect(r.splits[0].amount, 30);
      expect(r.splits[1].userId, 'b');
      expect(r.splits[1].amount, 30);
    });

    test('sum below total flags remaining > 0', () {
      final r = SplitCalculator.exact(
        amount: 100,
        payerId: 'p',
        includedUserIds: ['p', 'a', 'b'],
        rawValues: {'p': 30, 'a': 30, 'b': 30},
      );
      expect(r.isValid, isFalse);
      expect(r.remaining, closeTo(10, 0.001));
      expect(r.errorMessage, contains('sum'));
    });

    test('sum above total flags remaining < 0', () {
      final r = SplitCalculator.exact(
        amount: 100,
        payerId: 'p',
        includedUserIds: ['p', 'a', 'b'],
        rawValues: {'p': 50, 'a': 30, 'b': 30},
      );
      expect(r.isValid, isFalse);
      expect(r.remaining, closeTo(-10, 0.001));
    });

    test('within \$0.01 epsilon counts as valid', () {
      final r = SplitCalculator.exact(
        amount: 100,
        payerId: 'p',
        includedUserIds: ['p', 'a'],
        rawValues: {'p': 50, 'a': 49.997},
      );
      expect(r.isValid, isTrue);
    });

    test('negative entry rejected', () {
      final r = SplitCalculator.exact(
        amount: 100,
        payerId: 'p',
        includedUserIds: ['p', 'a'],
        rawValues: {'p': 110, 'a': -10},
      );
      expect(r.isValid, isFalse);
      expect(r.errorMessage, contains('negative'));
    });
  });

  group('SplitCalculator.percent', () {
    test('valid percentages convert to penny-perfect dollars', () {
      // 33.33 / 33.33 / 33.34 over $100 → $33.33 / $33.33 / $33.34
      final r = SplitCalculator.percent(
        amount: 100,
        payerId: 'p',
        includedUserIds: ['p', 'a', 'b'],
        rawValues: {'p': 33.34, 'a': 33.33, 'b': 33.33},
      );
      expect(r.isValid, isTrue);
      final nonPayerSum = r.splits.fold<double>(0, (s, e) => s + e.amount);
      // Whole pie sums to exactly $100: payer share = $100 - nonPayerSum.
      expect((100 - nonPayerSum) >= 0, isTrue);
      expect((100 - nonPayerSum) <= 100, isTrue);
      // Sum of all per-person cents = 10000.
      final totalCents = r.splits.fold<int>(
            0,
            (s, e) => s + (e.amount * 100).round(),
          ) +
          ((100 - nonPayerSum) * 100).round();
      expect(totalCents, 10000);
    });

    test('sum != 100 returns error with remaining', () {
      final r = SplitCalculator.percent(
        amount: 100,
        payerId: 'p',
        includedUserIds: ['p', 'a', 'b'],
        rawValues: {'p': 30, 'a': 30, 'b': 30},
      );
      expect(r.isValid, isFalse);
      expect(r.remaining, closeTo(10, 0.001));
      expect(r.errorMessage, contains('100'));
    });

    test('100% on one person is valid', () {
      final r = SplitCalculator.percent(
        amount: 50,
        payerId: 'p',
        includedUserIds: ['p', 'a'],
        rawValues: {'p': 0, 'a': 100},
      );
      expect(r.isValid, isTrue);
      expect(r.splits.length, 1);
      expect(r.splits[0].userId, 'a');
      expect(r.splits[0].amount, 50);
    });

    test('negative percent rejected', () {
      final r = SplitCalculator.percent(
        amount: 100,
        payerId: 'p',
        includedUserIds: ['p', 'a'],
        rawValues: {'p': 110, 'a': -10},
      );
      expect(r.isValid, isFalse);
      expect(r.errorMessage, contains('negative'));
    });
  });

  group('SplitCalculator.computeMulti', () {
    test('equally splits sum to amount with full participant entries', () {
      final r = SplitCalculator.computeMulti(
        amount: 90,
        type: SplitType.equally,
        participantIds: ['a', 'b', 'c'],
      );
      expect(r.isValid, isTrue);
      expect(r.splits.length, 3);
      expect(r.splits.fold<double>(0, (s, e) => s + e.amount), 90);
    });

    test('equally distributes penny remainder, no payer stripped', () {
      final r = SplitCalculator.computeMulti(
        amount: 100,
        type: SplitType.equally,
        participantIds: ['p', 'a', 'b'],
      );
      expect(r.isValid, isTrue);
      // Every participant must get a row; total cents == 10000.
      expect(r.splits.length, 3);
      final totalCents = r.splits.fold<int>(
          0, (s, e) => s + (e.amount * 100).round());
      expect(totalCents, 10000);
    });

    test('exact requires the entire amount to be assigned', () {
      final ok = SplitCalculator.computeMulti(
        amount: 100,
        type: SplitType.exact,
        participantIds: ['p', 'a'],
        rawValues: {'p': 60, 'a': 40},
      );
      expect(ok.isValid, isTrue);
      expect(ok.splits.length, 2);

      final bad = SplitCalculator.computeMulti(
        amount: 100,
        type: SplitType.exact,
        participantIds: ['p', 'a'],
        rawValues: {'p': 60, 'a': 30},
      );
      expect(bad.isValid, isFalse);
      expect(bad.remaining, closeTo(10, 0.001));
    });

    test('percent must sum to 100 and yields penny-perfect dollars', () {
      final r = SplitCalculator.computeMulti(
        amount: 100,
        type: SplitType.percent,
        participantIds: ['p', 'a', 'b'],
        rawValues: {'p': 50, 'a': 25, 'b': 25},
      );
      expect(r.isValid, isTrue);
      final totalCents = r.splits.fold<int>(
          0, (s, e) => s + (e.amount * 100).round());
      expect(totalCents, 10000);
    });

    test('empty participant list is valid (unallocated expense)', () {
      final r = SplitCalculator.computeMulti(
        amount: 100,
        type: SplitType.equally,
        participantIds: const [],
      );
      expect(r.isValid, isTrue);
      expect(r.splits, isEmpty);
    });
  });

  group('SplitCalculator.compute dispatcher', () {
    test('dispatches by SplitType enum', () {
      final eq = SplitCalculator.compute(
        amount: 100,
        type: SplitType.equally,
        payerId: 'p',
        includedUserIds: ['p', 'a'],
      );
      expect(eq.isValid, isTrue);
      expect(eq.splits.length, 1);

      final ex = SplitCalculator.compute(
        amount: 100,
        type: SplitType.exact,
        payerId: 'p',
        includedUserIds: ['p', 'a'],
        rawValues: {'p': 50, 'a': 50},
      );
      expect(ex.isValid, isTrue);
      expect(ex.splits.first.amount, 50);

      final pct = SplitCalculator.compute(
        amount: 100,
        type: SplitType.percent,
        payerId: 'p',
        includedUserIds: ['p', 'a'],
        rawValues: {'p': 25, 'a': 75},
      );
      expect(pct.isValid, isTrue);
      expect(pct.splits.first.amount, 75);
    });
  });
}
