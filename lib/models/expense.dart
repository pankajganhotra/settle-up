import 'package:cloud_firestore/cloud_firestore.dart';
import 'enums.dart';
import 'split_entry.dart';

/// Expense ledger. Two parallel lists, both summing to
/// [amount]: [paidByShares] (who paid how much) and [splits] (who consumed
/// how much). Single-payer expenses have `paidByShares.length == 1`;
/// multi-payer expenses have length > 1.
class Expense {
  final String id;
  final String title;
  final String emoji;
  final double amount;
  final String? groupId;
  final String? groupName;

  /// ISO 4217 currency code, e.g. 'USD'. Defaults to the app's default
  /// currency when not specified at creation time.
  final String currency;

  /// Auth uid of the user who created this expense. Drives Firestore
  /// rule-checks for create/update so a user may log an expense on someone
  /// else's behalf without being a payer or consumer.
  final String createdBy;

  /// Per-payer ledger. Always non-empty; sums to [amount].
  final List<SplitEntry> paidByShares;

  /// Per-consumer ledger. Always covers every participant; sums to [amount].
  final List<SplitEntry> splits;

  final SplitType splitType;
  final DateTime date;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final DateTime? deletedAt;

  Expense({
    required this.id,
    required this.title,
    required this.emoji,
    required this.amount,
    this.groupId,
    this.groupName,
    this.currency = 'INR',
    required this.createdBy,
    required this.paidByShares,
    required this.splits,
    this.splitType = SplitType.equally,
    required this.date,
    required this.createdAt,
    this.updatedAt,
    this.deletedAt,
  }) : assert(paidByShares.isNotEmpty, 'paidByShares must be non-empty');

  bool get isDeleted => deletedAt != null;

  bool get isMultiPayer => paidByShares.length > 1;

  /// Denormalised onto the Firestore doc as `paidByIds` for indexable queries
  /// and security-rule ownership checks.
  List<String> get paidByIds =>
      paidByShares.map((s) => s.userId).toSet().toList();

  double paidAmountFor(String userId) => paidByShares
      .where((p) => p.userId == userId)
      .fold(0.0, (s, p) => s + p.amount);

  double owedAmountFor(String userId) =>
      splits.where((c) => c.userId == userId).fold(0.0, (s, c) => s + c.amount);

  /// Net for [userId] (positive = others owe them for this expense,
  /// negative = they owe). Paid minus consumed.
  double shareFor(String userId) =>
      paidAmountFor(userId) - owedAmountFor(userId);

  /// Compact "Paid by …" label. Returns names only (no "Paid by" prefix) so
  /// callers can concat as they see fit. [resolveName] should look up the
  /// display name for a userId across both real and ghost users.
  String paidByLabel({
    required String currentUserId,
    required String? Function(String userId) resolveName,
  }) {
    if (paidByShares.length == 1) {
      final p = paidByShares.single;
      if (p.userId == currentUserId) return 'You';
      return resolveName(p.userId) ?? 'someone';
    }
    final names = paidByShares
        .map((p) =>
            p.userId == currentUserId ? 'You' : (resolveName(p.userId) ?? '…'))
        .toList();
    if (names.length == 2) return '${names[0]} & ${names[1]}';
    return '${names.first} & ${names.length - 1} others';
  }

  factory Expense.fromMap(String id, Map<String, dynamic> m) => Expense(
        id: id,
        title: (m['title'] as String?) ?? '',
        emoji: (m['emoji'] as String?) ?? '💰',
        amount: (m['amount'] as num?)?.toDouble() ?? 0,
        groupId: (m['groupId'] as String?) ?? '',
        groupName: m['groupName'] as String?,
        currency: (m['currency'] as String?) ?? 'INR',
        createdBy: (m['createdBy'] as String?) ?? '',
        paidByShares: (m['paidByShares'] as List?)
                ?.map((e) => SplitEntry.fromMap(
                      Map<String, dynamic>.from(e as Map),
                    ))
                .toList() ??
            [],
        splits: (m['splits'] as List?)
                ?.map((e) => SplitEntry.fromMap(
                      Map<String, dynamic>.from(e as Map),
                    ))
                .toList() ??
            [],
        splitType: SplitType.values.firstWhere(
          (t) => t.name == (m['splitType'] as String? ?? 'equally'),
          orElse: () => SplitType.equally,
        ),
        date: (m['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
        createdAt: (m['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
        updatedAt: (m['updatedAt'] as Timestamp?)?.toDate(),
        deletedAt: (m['deletedAt'] as Timestamp?)?.toDate(),
      );

  Map<String, dynamic> toMap() => {
        'title': title,
        'emoji': emoji,
        'amount': amount,
        'groupId': groupId,
        'groupName': groupName,
        'currency': currency,
        'createdBy': createdBy,
        'paidByShares': paidByShares.map((s) => s.toMap()).toList(),
        'paidByIds': paidByIds,
        'splits': splits.map((s) => s.toMap()).toList(),
        'splitType': splitType.name,
        'date': Timestamp.fromDate(date),
        'createdAt': Timestamp.fromDate(createdAt),
        if (updatedAt != null) 'updatedAt': Timestamp.fromDate(updatedAt!),
        if (deletedAt != null) 'deletedAt': Timestamp.fromDate(deletedAt!),
      };

  Expense copyWith({
    String? title,
    String? emoji,
    double? amount,
    String? groupId,
    String? groupName,
    String? currency,
    List<SplitEntry>? paidByShares,
    List<SplitEntry>? splits,
    SplitType? splitType,
    DateTime? date,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) =>
      Expense(
        id: id,
        title: title ?? this.title,
        emoji: emoji ?? this.emoji,
        amount: amount ?? this.amount,
        groupId: groupId ?? this.groupId,
        groupName: groupName ?? this.groupName,
        currency: currency ?? this.currency,
        createdBy: createdBy,
        paidByShares: paidByShares ?? this.paidByShares,
        splits: splits ?? this.splits,
        splitType: splitType ?? this.splitType,
        date: date ?? this.date,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
      );
}
