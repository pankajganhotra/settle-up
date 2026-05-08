import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import '../utils/money.dart';

class SettlementsService {
  final FirebaseFirestore _db;
  final _uuid = const Uuid();
  SettlementsService(this._db);

  CollectionReference get _settlements => _db.collection('settlements');
  CollectionReference get _groups => _db.collection('groups');

  Stream<List<Settlement>> settlementsForUser(String userId) {
    return _settlements
        .where('participantIds', arrayContains: userId)
        .orderBy('date', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => Settlement.fromMap(d.id, d.data() as Map<String, dynamic>))
            .toList());
  }

  /// Records a settlement (payment) between [fromUserId] and [toUserId].
  /// [recordedBy] is the actor's uid — usually equals [fromUserId] but in the
  /// 3rd-party recording flow it's a different user (a group member logging
  /// the payment on someone else's behalf). The actor is included in
  /// `participantIds` so the settlement appears in their activity and can be
  /// undone later.
  Future<Settlement> recordSettlement({
    required String fromUserId,
    required String fromUserName,
    required String toUserId,
    required String toUserName,
    required double amount,
    required String recordedBy,
    String? groupId,
  }) async {
    final id = _uuid.v4();
    final rounded = roundMoney(amount);
    final settlement = Settlement(
      id: id,
      fromUserId: fromUserId,
      fromUserName: fromUserName,
      toUserId: toUserId,
      toUserName: toUserName,
      amount: rounded,
      groupId: groupId,
      date: DateTime.now(),
      createdBy: recordedBy,
    );

    final batch = _db.batch();
    final map = settlement.toMap();
    final participantIds = <String>{fromUserId, toUserId, recordedBy}.toList();
    map['participantIds'] = participantIds;
    batch.set(_settlements.doc(id), map);

    if (groupId != null) {
      batch.update(_groups.doc(groupId), {
        'settledAmount': FieldValue.increment(rounded),
      });
    }

    await batch.commit();
    return settlement;
  }

  Future<void> deleteSettlement(Settlement settlement) async {
    final batch = _db.batch();
    batch.delete(_settlements.doc(settlement.id));
    if (settlement.groupId != null) {
      batch.update(_groups.doc(settlement.groupId!), {
        'settledAmount': FieldValue.increment(-settlement.amount),
      });
    }
    await batch.commit();
  }
}
