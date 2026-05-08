import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import '../utils/money.dart';

class ExpensesService {
  final FirebaseFirestore _db;
  final _uuid = const Uuid();
  ExpensesService(this._db);

  CollectionReference get _expenses => _db.collection('expenses');
  CollectionReference get _groups => _db.collection('groups');

  // Filter soft-deleted client-side: combining `array-contains` with
  // `deletedAt == null` would require a composite index for every variant.
  List<Expense> _liveOnly(QuerySnapshot snap) => snap.docs
      .map((d) => Expense.fromMap(d.id, d.data() as Map<String, dynamic>))
      .where((e) => !e.isDeleted)
      .toList();

  Stream<List<Expense>> expensesForUser(String userId) {
    return _expenses
        .where('participantIds', arrayContains: userId)
        .orderBy('date', descending: true)
        .snapshots()
        .map(_liveOnly);
  }

  Future<Expense> addExpense({
    required String title,
    required String emoji,
    required double amount,
    required String groupId,
    required String groupName,
    required String currency,
    required String createdBy,
    required List<SplitEntry> paidByShares,
    required List<SplitEntry> splits,
    required SplitType splitType,
    DateTime? date,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now();
    final roundedAmount = roundMoney(amount);
    final roundedPaid = paidByShares
        .map((s) => SplitEntry(userId: s.userId, amount: roundMoney(s.amount)))
        .toList();
    final roundedSplits = splits
        .map((s) => SplitEntry(userId: s.userId, amount: roundMoney(s.amount)))
        .toList();
    final participantIds = {
      createdBy,
      ...roundedPaid.map((s) => s.userId),
      ...roundedSplits.map((s) => s.userId),
    }.toList();

    final expense = Expense(
      id: id,
      title: title,
      emoji: emoji,
      amount: roundedAmount,
      groupId: groupId,
      groupName: groupName,
      currency: currency,
      createdBy: createdBy,
      paidByShares: roundedPaid,
      splits: roundedSplits,
      splitType: splitType,
      date: date ?? now,
      createdAt: now,
    );

    final batch = _db.batch();
    final expenseMap = expense.toMap();
    expenseMap['participantIds'] = participantIds;
    batch.set(_expenses.doc(id), expenseMap);

    batch.update(_groups.doc(groupId), {
      'totalAmount': FieldValue.increment(roundedAmount),
    });

    await batch.commit();
    return expense;
  }

  /// Updates a non-deleted expense in place. Caller must be one of the original
  /// payers (security rule enforces via `paidByIds`). Recomputes participantIds
  /// from paidByShares + splits and adjusts the group's totalAmount by the delta.
  Future<Expense> updateExpense({
    required Expense original,
    required String title,
    required String emoji,
    required double amount,
    required String currency,
    required List<SplitEntry> paidByShares,
    required List<SplitEntry> splits,
    required SplitType splitType,
    DateTime? date,
  }) async {
    final now = DateTime.now();
    final roundedAmount = roundMoney(amount);
    final roundedPaid = paidByShares
        .map((s) => SplitEntry(userId: s.userId, amount: roundMoney(s.amount)))
        .toList();
    final roundedSplits = splits
        .map((s) => SplitEntry(userId: s.userId, amount: roundMoney(s.amount)))
        .toList();
    final participantIds = {
      original.createdBy,
      ...roundedPaid.map((s) => s.userId),
      ...roundedSplits.map((s) => s.userId),
    }.toList();
    final delta = roundMoney(roundedAmount - original.amount);

    final updated = original.copyWith(
      title: title,
      emoji: emoji,
      amount: roundedAmount,
      currency: currency,
      paidByShares: roundedPaid,
      splits: roundedSplits,
      splitType: splitType,
      date: date ?? original.date,
      updatedAt: now,
    );

    final patch = updated.toMap();
    patch['participantIds'] = participantIds;

    final batch = _db.batch();
    batch.update(_expenses.doc(original.id), patch);
    if (delta.abs() > 0.001) {
      batch.update(_groups.doc(original.groupId), {
        'totalAmount': FieldValue.increment(delta),
      });
    }
    await batch.commit();
    return updated;
  }

  /// Soft-delete: sets `deletedAt` and decrements the group's totalAmount.
  /// The expense stays in Firestore for the 30-day undo window before
  /// `purgeDeleted` removes it.
  Future<void> softDeleteExpense(Expense expense) async {
    final batch = _db.batch();
    batch.update(_expenses.doc(expense.id), {
      'deletedAt': Timestamp.fromDate(DateTime.now()),
    });
    batch.update(_groups.doc(expense.groupId), {
      'totalAmount': FieldValue.increment(-expense.amount),
    });
    await batch.commit();
  }

  /// Reverse of [softDeleteExpense] — used by the 5s undo SnackBar.
  Future<void> restoreExpense(Expense expense) async {
    final batch = _db.batch();
    batch.update(_expenses.doc(expense.id), {
      'deletedAt': FieldValue.delete(),
    });
    batch.update(_groups.doc(expense.groupId), {
      'totalAmount': FieldValue.increment(expense.amount),
    });
    await batch.commit();
  }
}
