import '../models/enums.dart';
import '../models/split_entry.dart';

/// Result of a split computation. The [splits] list never includes the payer —
/// the payer's share is implicit (`amount - sum(splits)`) per the existing
/// expense-storage convention.
class SplitResult {
  /// Non-payer split entries. Empty when the inputs are invalid.
  final List<SplitEntry> splits;

  /// For [SplitType.equally] / [SplitType.exact] this is the un-allocated
  /// dollar amount (target = 0). For [SplitType.percent] it is un-allocated
  /// percentage points (target = 0). Useful for live UI feedback.
  final double remaining;

  /// Null when the splits are valid and ready to save.
  final String? errorMessage;

  const SplitResult({
    required this.splits,
    required this.remaining,
    required this.errorMessage,
  });

  bool get isValid => errorMessage == null;
}

/// Pure split-calculation helpers. No I/O, no Flutter — fully unit-tested.
class SplitCalculator {
  static const _epsilon = 0.005;

  /// Equal split between [payerId] and the entries in [includedUserIds].
  /// Penny remainder is distributed deterministically: the first
  /// `cents % N` participants (in the supplied order) each get one extra
  /// cent. Returns only non-payer entries.
  static SplitResult equally({
    required double amount,
    required String payerId,
    required List<String> includedUserIds,
  }) {
    final ids = _withPayer(includedUserIds, payerId);
    if (amount <= 0) {
      return const SplitResult(
        splits: [],
        remaining: 0,
        errorMessage: 'Amount must be greater than zero',
      );
    }
    if (ids.isEmpty) {
      return const SplitResult(
        splits: [],
        remaining: 0,
        errorMessage: 'Pick at least one person to split with',
      );
    }

    final cents = (amount * 100).round();
    final n = ids.length;
    final base = cents ~/ n;
    final remainder = cents - base * n;

    final splits = <SplitEntry>[];
    for (var i = 0; i < n; i++) {
      final id = ids[i];
      if (id == payerId) continue;
      final perPersonCents = base + (i < remainder ? 1 : 0);
      splits.add(SplitEntry(userId: id, amount: perPersonCents / 100));
    }
    return SplitResult(splits: splits, remaining: 0, errorMessage: null);
  }

  /// Exact split: [rawValues] maps userId → dollar amount entered by the user
  /// (one entry per included member, including the payer). Sum must equal
  /// [amount] within $0.01.
  static SplitResult exact({
    required double amount,
    required String payerId,
    required List<String> includedUserIds,
    required Map<String, double> rawValues,
  }) {
    final ids = _withPayer(includedUserIds, payerId);
    if (amount <= 0) {
      return const SplitResult(
        splits: [],
        remaining: 0,
        errorMessage: 'Amount must be greater than zero',
      );
    }
    if (ids.isEmpty) {
      return const SplitResult(
        splits: [],
        remaining: 0,
        errorMessage: 'Pick at least one person to split with',
      );
    }

    var sum = 0.0;
    for (final id in ids) {
      final v = rawValues[id] ?? 0;
      if (v < 0) {
        return SplitResult(
          splits: const [],
          remaining: amount - sum,
          errorMessage: 'Amounts cannot be negative',
        );
      }
      sum += v;
    }

    final remaining = amount - sum;
    final entries = <SplitEntry>[
      for (final id in ids)
        if (id != payerId)
          SplitEntry(userId: id, amount: rawValues[id] ?? 0),
    ];

    if (remaining.abs() > _epsilon) {
      return SplitResult(
        splits: entries,
        remaining: remaining,
        errorMessage: 'Splits must sum to \$${amount.toStringAsFixed(2)}',
      );
    }
    return SplitResult(splits: entries, remaining: 0, errorMessage: null);
  }

  /// Percent split: [rawValues] maps userId → percentage (0..100) for every
  /// included member, including the payer. Sum must equal 100 within 0.01.
  /// Dollars are computed from percentages with penny-perfect rounding.
  static SplitResult percent({
    required double amount,
    required String payerId,
    required List<String> includedUserIds,
    required Map<String, double> rawValues,
  }) {
    final ids = _withPayer(includedUserIds, payerId);
    if (amount <= 0) {
      return const SplitResult(
        splits: [],
        remaining: 0,
        errorMessage: 'Amount must be greater than zero',
      );
    }
    if (ids.isEmpty) {
      return const SplitResult(
        splits: [],
        remaining: 0,
        errorMessage: 'Pick at least one person to split with',
      );
    }

    var sum = 0.0;
    for (final id in ids) {
      final v = rawValues[id] ?? 0;
      if (v < 0) {
        return SplitResult(
          splits: const [],
          remaining: 100 - sum,
          errorMessage: 'Percentages cannot be negative',
        );
      }
      sum += v;
    }

    final remainingPct = 100 - sum;
    if (remainingPct.abs() > _epsilon) {
      return SplitResult(
        splits: const [],
        remaining: remainingPct,
        errorMessage: 'Percentages must sum to 100%',
      );
    }

    // Convert to dollars with penny correction: rounding each percent
    // independently can leave the cents short or long by a few — fix by
    // adjusting the largest contributors (in input order) one penny at a time.
    final cents = (amount * 100).round();
    final perCents = <String, int>{};
    var assignedCents = 0;
    for (final id in ids) {
      final c = ((rawValues[id] ?? 0) * cents / 100).round();
      perCents[id] = c;
      assignedCents += c;
    }

    var diff = cents - assignedCents;
    if (diff != 0) {
      final ranked = ids.toList()
        ..sort((a, b) => (rawValues[b] ?? 0).compareTo(rawValues[a] ?? 0));
      var i = 0;
      while (diff != 0) {
        final id = ranked[i % ranked.length];
        perCents[id] = (perCents[id] ?? 0) + diff.sign;
        diff -= diff.sign;
        i++;
      }
    }

    final entries = <SplitEntry>[
      for (final id in ids)
        if (id != payerId)
          SplitEntry(userId: id, amount: (perCents[id] ?? 0) / 100),
    ];
    return SplitResult(splits: entries, remaining: 0, errorMessage: null);
  }

  /// Dispatcher matching the [SplitType] enum.
  static SplitResult compute({
    required double amount,
    required SplitType type,
    required String payerId,
    required List<String> includedUserIds,
    Map<String, double> rawValues = const {},
  }) =>
      switch (type) {
        SplitType.equally => equally(
            amount: amount,
            payerId: payerId,
            includedUserIds: includedUserIds,
          ),
        SplitType.exact => exact(
            amount: amount,
            payerId: payerId,
            includedUserIds: includedUserIds,
            rawValues: rawValues,
          ),
        SplitType.percent => percent(
            amount: amount,
            payerId: payerId,
            includedUserIds: includedUserIds,
            rawValues: rawValues,
          ),
      };

  /// Multi-payer dispatcher. Returns splits for **every** participant in
  /// [participantIds] (sums to [amount]); no payer is stripped because in
  /// multi-payer expenses there is no single "implicit" payer share.
  static SplitResult computeMulti({
    required double amount,
    required SplitType type,
    required List<String> participantIds,
    Map<String, double> rawValues = const {},
  }) {
    if (amount <= 0) {
      return const SplitResult(
        splits: [],
        remaining: 0,
        errorMessage: 'Amount must be greater than zero',
      );
    }
    if (participantIds.isEmpty) {
      // No consumers = unallocated expense. Valid: payer logged it but no
      // one owes anything. Balances are unaffected.
      return const SplitResult(
        splits: [],
        remaining: 0,
        errorMessage: null,
      );
    }
    return switch (type) {
      SplitType.equally => _equallyAll(
          amount: amount, participantIds: participantIds),
      SplitType.exact => _exactAll(
          amount: amount,
          participantIds: participantIds,
          rawValues: rawValues),
      SplitType.percent => _percentAll(
          amount: amount,
          participantIds: participantIds,
          rawValues: rawValues),
    };
  }

  static SplitResult _equallyAll({
    required double amount,
    required List<String> participantIds,
  }) {
    final cents = (amount * 100).round();
    final n = participantIds.length;
    final base = cents ~/ n;
    final remainder = cents - base * n;
    final splits = <SplitEntry>[];
    for (var i = 0; i < n; i++) {
      final c = base + (i < remainder ? 1 : 0);
      splits.add(SplitEntry(userId: participantIds[i], amount: c / 100));
    }
    return SplitResult(splits: splits, remaining: 0, errorMessage: null);
  }

  static SplitResult _exactAll({
    required double amount,
    required List<String> participantIds,
    required Map<String, double> rawValues,
  }) {
    var sum = 0.0;
    for (final id in participantIds) {
      final v = rawValues[id] ?? 0;
      if (v < 0) {
        return SplitResult(
          splits: const [],
          remaining: amount - sum,
          errorMessage: 'Amounts cannot be negative',
        );
      }
      sum += v;
    }
    final remaining = amount - sum;
    final entries = [
      for (final id in participantIds)
        SplitEntry(userId: id, amount: rawValues[id] ?? 0),
    ];
    if (remaining.abs() > _epsilon) {
      return SplitResult(
        splits: entries,
        remaining: remaining,
        errorMessage: 'Splits must sum to \$${amount.toStringAsFixed(2)}',
      );
    }
    return SplitResult(splits: entries, remaining: 0, errorMessage: null);
  }

  static SplitResult _percentAll({
    required double amount,
    required List<String> participantIds,
    required Map<String, double> rawValues,
  }) {
    var sum = 0.0;
    for (final id in participantIds) {
      final v = rawValues[id] ?? 0;
      if (v < 0) {
        return SplitResult(
          splits: const [],
          remaining: 100 - sum,
          errorMessage: 'Percentages cannot be negative',
        );
      }
      sum += v;
    }
    final remainingPct = 100 - sum;
    if (remainingPct.abs() > _epsilon) {
      return SplitResult(
        splits: const [],
        remaining: remainingPct,
        errorMessage: 'Percentages must sum to 100%',
      );
    }
    final cents = (amount * 100).round();
    final perCents = <String, int>{};
    var assignedCents = 0;
    for (final id in participantIds) {
      final c = ((rawValues[id] ?? 0) * cents / 100).round();
      perCents[id] = c;
      assignedCents += c;
    }
    var diff = cents - assignedCents;
    if (diff != 0) {
      final ranked = participantIds.toList()
        ..sort((a, b) => (rawValues[b] ?? 0).compareTo(rawValues[a] ?? 0));
      var i = 0;
      while (diff != 0) {
        final id = ranked[i % ranked.length];
        perCents[id] = (perCents[id] ?? 0) + diff.sign;
        diff -= diff.sign;
        i++;
      }
    }
    final entries = [
      for (final id in participantIds)
        SplitEntry(userId: id, amount: (perCents[id] ?? 0) / 100),
    ];
    return SplitResult(splits: entries, remaining: 0, errorMessage: null);
  }

  static List<String> _withPayer(List<String> ids, String payerId) {
    if (ids.contains(payerId)) return ids;
    return [payerId, ...ids];
  }
}
