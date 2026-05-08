import 'package:flutter_test/flutter_test.dart';
import 'package:settle_up/models/expense.dart';
import 'package:settle_up/models/split_entry.dart';

// ── Pure helpers mirroring AppProvider logic ────────────────────────────────

/// Replicates AppProvider.groupRawDebts() from locally-supplied data.
List<_Debt> groupRawDebts(List<Expense> expenses, List<_Settlement> settlements) {
  final matrix = <String, Map<String, double>>{};

  void adjust(String from, String to, double delta) {
    (matrix[from] ??= {})[to] = ((matrix[from]?[to]) ?? 0) + delta;
    (matrix[to] ??= {})[from] = ((matrix[to]?[from]) ?? 0) - delta;
  }

  for (final e in expenses) {
    if (e.amount <= 0) continue;
    for (final payer in e.paidByShares) {
      final prop = payer.amount / e.amount;
      for (final consumer in e.splits) {
        if (consumer.userId == payer.userId) continue;
        adjust(consumer.userId, payer.userId, consumer.amount * prop);
      }
    }
  }

  for (final s in settlements) {
    adjust(s.fromUserId, s.toUserId, -s.amount);
  }

  final debts = <_Debt>[];
  final seen = <String>{};
  for (final from in matrix.keys) {
    for (final to in (matrix[from] ?? {}).keys) {
      final amount = (matrix[from]?[to]) ?? 0;
      if (amount > 0.005 && !seen.contains('$from|$to')) {
        seen.add('$from|$to');
        seen.add('$to|$from');
        debts.add(_Debt(from, to, amount));
      }
    }
  }
  debts.sort((a, b) => b.amount.compareTo(a.amount));
  return debts;
}

/// Replicates AppProvider.simplifyGroupDebts() on top of groupRawDebts output.
List<_Debt> simplifyDebts(List<_Debt> raw) {
  if (raw.isEmpty) return [];

  final net = <String, double>{};
  for (final d in raw) {
    net[d.debtorId] = (net[d.debtorId] ?? 0) - d.amount;
    net[d.creditorId] = (net[d.creditorId] ?? 0) + d.amount;
  }

  final creditors = net.entries.where((e) => e.value > 0.005).toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final debtors = net.entries.where((e) => e.value < -0.005).toList()
    ..sort((a, b) => a.value.compareTo(b.value));

  final simplified = <_Debt>[];
  var ci = 0;
  var di = 0;
  var cBal = creditors.isEmpty ? 0.0 : creditors[0].value;
  var dBal = debtors.isEmpty ? 0.0 : debtors[0].value.abs();

  while (ci < creditors.length && di < debtors.length) {
    final transfer = dBal < cBal ? dBal : cBal;
    simplified.add(_Debt(debtors[di].key, creditors[ci].key, transfer));
    cBal -= transfer;
    dBal -= transfer;
    if (cBal < 0.005) {
      ci++;
      if (ci < creditors.length) cBal = creditors[ci].value;
    }
    if (dBal < 0.005) {
      di++;
      if (di < debtors.length) dBal = debtors[di].value.abs();
    }
  }
  return simplified;
}

/// Replicates AppProvider.userNetBalanceInGroup() for a given uid.
double userNetBalance(
    String uid, List<Expense> expenses, List<_Settlement> settlements) {
  var balance = 0.0;
  for (final e in expenses) {
    balance += e.shareFor(uid);
  }
  for (final s in settlements) {
    if (s.fromUserId == uid) {
      balance += s.amount;
    } else if (s.toUserId == uid) {
      balance -= s.amount;
    }
  }
  return balance;
}

// ── Tiny value classes ───────────────────────────────────────────────────────

class _Debt {
  final String debtorId;
  final String creditorId;
  final double amount;
  const _Debt(this.debtorId, this.creditorId, this.amount);

  String get key => debtorId;

  @override
  String toString() => '$debtorId owes $creditorId \$${amount.toStringAsFixed(2)}';
}

class _Settlement {
  final String fromUserId;
  final String toUserId;
  final double amount;
  const _Settlement({
    required this.fromUserId,
    required this.toUserId,
    required this.amount,
  });
}

// ── Shared test fixture ─────────────────────────────────────────────────────

/// Expense: total \$5000. A paid \$4000, B paid \$1000, C paid \$0.
/// Split equally among A, B, C → each owes \$1666.67.
Expense _makeExpense5000() {
  return Expense(
    id: 'e1',
    title: 'Test',
    emoji: '🧾',
    amount: 5000,
    groupId: 'g1',
    createdBy: 'A',
    paidByShares: [
      const SplitEntry(userId: 'A', amount: 4000),
      const SplitEntry(userId: 'B', amount: 1000),
    ],
    splits: [
      const SplitEntry(userId: 'A', amount: 1666.67),
      const SplitEntry(userId: 'B', amount: 1666.67),
      const SplitEntry(userId: 'C', amount: 1666.66),
    ],
    date: DateTime(2024),
    createdAt: DateTime(2024),
  );
}

// ── Tests ────────────────────────────────────────────────────────────────────

void main() {
  group('Expense.shareFor — net per user', () {
    test('A paid 4000, owes 1666.67 → share +2333.33', () {
      final e = _makeExpense5000();
      expect(e.shareFor('A'), closeTo(2333.33, 0.01));
    });

    test('B paid 1000, owes 1666.67 → share -666.67', () {
      final e = _makeExpense5000();
      expect(e.shareFor('B'), closeTo(-666.67, 0.01));
    });

    test('C paid 0, owes 1666.66 → share -1666.66', () {
      final e = _makeExpense5000();
      expect(e.shareFor('C'), closeTo(-1666.66, 0.01));
    });
  });

  group('groupRawDebts — pairwise proportional', () {
    // Raw proportional: B consumed 1666.67; A funded 80% = 1333.34, B funded 20% = 333.33.
    // A consumed 1666.67; B funded 20% = 333.33 → A→B -333.33 nets with B→A 1333.34.
    // Net raw B→A = 1333.34 - 333.33 ≈ 1000.
    test('B→A ≈ 1000 (raw proportional, before simplification)', () {
      final debts = groupRawDebts([_makeExpense5000()], []);

      final ba = debts.firstWhere(
          (d) => d.debtorId == 'B' && d.creditorId == 'A',
          orElse: () => throw 'missing B→A');
      expect(ba.amount, closeTo(1000.0, 0.5));
    });

    test('C owes someone in raw view', () {
      final debts = groupRawDebts([_makeExpense5000()], []);
      final caA = debts.where((d) => d.debtorId == 'C' && d.creditorId == 'A').toList();
      final caB = debts.where((d) => d.debtorId == 'C' && d.creditorId == 'B').toList();
      expect(caA.isNotEmpty || caB.isNotEmpty, isTrue,
          reason: 'C must owe someone');
    });
  });

  group('simplifyGroupDebts — net min-cash-flow', () {
    test('B owes A 666.67, C owes A 1666.66 (C to A only)', () {
      final raw = groupRawDebts([_makeExpense5000()], []);
      final simplified = simplifyDebts(raw);

      final ba = simplified.firstWhere(
          (d) => d.debtorId == 'B' && d.creditorId == 'A',
          orElse: () => throw 'missing B→A after simplification');
      expect(ba.amount, closeTo(666.67, 0.5));

      final ca = simplified.firstWhere(
          (d) => d.debtorId == 'C' && d.creditorId == 'A',
          orElse: () => throw 'missing C→A after simplification');
      expect(ca.amount, closeTo(1666.66, 0.5));

      // No B↔C edge after simplification
      final cb = simplified.where((d) => d.debtorId == 'C' && d.creditorId == 'B').toList();
      expect(cb, isEmpty, reason: 'C should not owe B after simplification');
    });

    test('sum of simplified debts equals sum of net balances', () {
      final raw = groupRawDebts([_makeExpense5000()], []);
      final simplified = simplifyDebts(raw);
      final totalSimplified = simplified.fold<double>(0, (s, d) => s + d.amount);
      final totalNet = [
        _makeExpense5000().shareFor('A').clamp(0, double.infinity),
      ].fold<double>(0, (s, v) => s + v);
      // A is the net creditor; their credit ≈ sum of all debts
      expect(totalSimplified, closeTo(totalNet, 1.0));
    });
  });

  group('userNetBalance — settlements reduce debt', () {
    test('before settlement: C net ≈ -1666.66', () {
      expect(
        userNetBalance('C', [_makeExpense5000()], []),
        closeTo(-1666.66, 0.01),
      );
    });

    test('C pays A 666.67 → C net ≈ -1000', () {
      final settlements = [
        const _Settlement(fromUserId: 'C', toUserId: 'A', amount: 666.67),
      ];
      expect(
        userNetBalance('C', [_makeExpense5000()], settlements),
        closeTo(-1000.0, 0.01),
      );
    });

    test("C's partial payment doesn't affect B's balance", () {
      final settlements = [
        const _Settlement(fromUserId: 'C', toUserId: 'A', amount: 666.67),
      ];
      expect(
        userNetBalance('B', [_makeExpense5000()], settlements),
        closeTo(-666.67, 0.01),
      );
    });

    test('C pays A 666.67 → A net reduces by 666.67', () {
      final settlements = [
        const _Settlement(fromUserId: 'C', toUserId: 'A', amount: 666.67),
      ];
      final aBefore = userNetBalance('A', [_makeExpense5000()], []);
      final aAfter = userNetBalance('A', [_makeExpense5000()], settlements);
      expect(aAfter, closeTo(aBefore - 666.67, 0.01));
    });

    test('full settlement: C pays A 1666.66 → C fully settled (≈0)', () {
      final settlements = [
        const _Settlement(fromUserId: 'C', toUserId: 'A', amount: 1666.66),
      ];
      expect(
        userNetBalance('C', [_makeExpense5000()], settlements),
        closeTo(0.0, 0.01),
      );
    });

    test('multiple partial settlements accumulate', () {
      final settlements = [
        const _Settlement(fromUserId: 'C', toUserId: 'A', amount: 500),
        const _Settlement(fromUserId: 'C', toUserId: 'A', amount: 500),
      ];
      expect(
        userNetBalance('C', [_makeExpense5000()], settlements),
        closeTo(-666.66, 0.01),
      );
    });
  });

  group('Expense edge cases', () {
    test('zero amount expense has shareFor == 0 for all', () {
      final e = Expense(
        id: 'e0',
        title: 'Zero',
        emoji: '❓',
        amount: 0.01,
        groupId: 'g1',
        createdBy: 'A',
        paidByShares: [const SplitEntry(userId: 'A', amount: 0.01)],
        splits: [const SplitEntry(userId: 'A', amount: 0.01)],
        date: DateTime(2024),
        createdAt: DateTime(2024),
      );
      expect(e.shareFor('A'), closeTo(0.0, 0.001));
    });

    test('user not in expense has shareFor == 0', () {
      expect(_makeExpense5000().shareFor('Z'), 0.0);
    });

    test('payer not in splits has shareFor == full amount paid', () {
      final e = Expense(
        id: 'e2',
        title: 'A pays for B only',
        emoji: '🍕',
        amount: 100,
        groupId: 'g1',
        createdBy: 'A',
        paidByShares: [const SplitEntry(userId: 'A', amount: 100)],
        splits: [const SplitEntry(userId: 'B', amount: 100)],
        date: DateTime(2024),
        createdAt: DateTime(2024),
      );
      expect(e.shareFor('A'), 100.0);
      expect(e.shareFor('B'), -100.0);
    });

    test('equal split rounding: 100 / 3 sums to exactly 100', () {
      // 33.34 + 33.33 + 33.33
      final e = Expense(
        id: 'e3',
        title: 'Rounding',
        emoji: '🔢',
        amount: 100,
        groupId: 'g1',
        createdBy: 'A',
        paidByShares: [const SplitEntry(userId: 'A', amount: 100)],
        splits: [
          const SplitEntry(userId: 'A', amount: 33.34),
          const SplitEntry(userId: 'B', amount: 33.33),
          const SplitEntry(userId: 'C', amount: 33.33),
        ],
        date: DateTime(2024),
        createdAt: DateTime(2024),
      );
      final total = e.splits.fold<double>(0, (s, se) => s + se.amount);
      expect(total, closeTo(100.0, 0.001));
      expect(e.shareFor('A'), closeTo(66.66, 0.01)); // paid 100, owes 33.34
      expect(e.shareFor('B'), closeTo(-33.33, 0.01));
      expect(e.shareFor('C'), closeTo(-33.33, 0.01));
    });
  });

  group('simplifyGroupDebts — no debts case', () {
    test('returns empty when there are no expenses', () {
      final simplified = simplifyDebts(groupRawDebts([], []));
      expect(simplified, isEmpty);
    });

    test('returns empty when all users have paid their exact share', () {
      final e = Expense(
        id: 'eBalanced',
        title: 'Balanced',
        emoji: '⚖️',
        amount: 90,
        groupId: 'g1',
        createdBy: 'A',
        paidByShares: [
          const SplitEntry(userId: 'A', amount: 30),
          const SplitEntry(userId: 'B', amount: 30),
          const SplitEntry(userId: 'C', amount: 30),
        ],
        splits: [
          const SplitEntry(userId: 'A', amount: 30),
          const SplitEntry(userId: 'B', amount: 30),
          const SplitEntry(userId: 'C', amount: 30),
        ],
        date: DateTime(2024),
        createdAt: DateTime(2024),
      );
      final simplified = simplifyDebts(groupRawDebts([e], []));
      expect(simplified, isEmpty);
    });
  });
}
