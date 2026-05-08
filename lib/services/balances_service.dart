import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../utils/money.dart';

class BalancesService {
  final FirebaseFirestore _db;
  BalancesService(this._db);

  CollectionReference get _expenses => _db.collection('expenses');
  CollectionReference get _settlements => _db.collection('settlements');

  /// Returns a map of userId → net balance relative to [currentUserId].
  /// Positive = they owe you; Negative = you owe them.
  ///
  /// Multi-payer model: an expense with multiple payers is treated as a
  /// proportional ledger — each payer effectively covered (`payerAmount /
  /// total`) of every consumer's share. Pairwise contribution between payer
  /// P and consumer S is `S.amount * P.amount / total`. Single-payer expenses
  /// reduce to the original "payer covers everyone" math (P.amount == total).
  Future<Map<String, double>> computeBalances(String currentUserId) async {
    final Map<String, double> balances = {};

    final expSnap = await _expenses
        .where('participantIds', arrayContains: currentUserId)
        .get();
    for (final doc in expSnap.docs) {
      final e = Expense.fromMap(doc.id, doc.data() as Map<String, dynamic>);
      if (e.isDeleted) continue;
      if (e.amount <= 0) continue;
      final payers = e.paidByShares;
      final consumers = e.splits;
      for (final payer in payers) {
        final pProportion = payer.amount / e.amount;
        for (final consumer in consumers) {
          if (consumer.userId == payer.userId) continue;
          final contribution = consumer.amount * pProportion;
          if (payer.userId == currentUserId) {
            balances[consumer.userId] =
                (balances[consumer.userId] ?? 0) + contribution;
          } else if (consumer.userId == currentUserId) {
            balances[payer.userId] =
                (balances[payer.userId] ?? 0) - contribution;
          }
        }
      }
    }

    final settleSnap = await _settlements
        .where('participantIds', arrayContains: currentUserId)
        .get();
    for (final doc in settleSnap.docs) {
      final s = Settlement.fromMap(doc.id, doc.data() as Map<String, dynamic>);
      if (s.fromUserId == currentUserId) {
        // I paid toUser → reduces my debt (balances[to] was negative, now less so)
        debugPrint('[computeBalances] I(${currentUserId.substring(0,6)}) paid '
            '${s.toUserId.substring(0,6)} \$${s.amount} → balances[to] += ${s.amount}');
        balances[s.toUserId] = (balances[s.toUserId] ?? 0) + s.amount;
      } else if (s.toUserId == currentUserId) {
        // fromUser paid me → reduces their debt (balances[from] was positive, now less so)
        debugPrint('[computeBalances] ${s.fromUserId.substring(0,6)} paid '
            'me(${currentUserId.substring(0,6)}) \$${s.amount} → balances[from] -= ${s.amount}');
        balances[s.fromUserId] = (balances[s.fromUserId] ?? 0) - s.amount;
      }
    }

    // Round at the end so cents don't drift due to float arithmetic.
    return balances.map((k, v) => MapEntry(k, roundMoney(v)));
  }
}
