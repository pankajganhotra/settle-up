import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';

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

  Future<Settlement> recordSettlement({
    required String fromUserId,
    required String fromUserName,
    required String toUserId,
    required String toUserName,
    required double amount,
    required PaymentMethod method,
    String? groupId,
  }) async {
    final id = _uuid.v4();
    final settlement = Settlement(
      id: id,
      fromUserId: fromUserId,
      fromUserName: fromUserName,
      toUserId: toUserId,
      toUserName: toUserName,
      amount: amount,
      method: method,
      groupId: groupId,
      date: DateTime.now(),
    );

    final batch = _db.batch();
    final map = settlement.toMap();
    map['participantIds'] = [fromUserId, toUserId];
    batch.set(_settlements.doc(id), map);

    if (groupId != null) {
      batch.update(_groups.doc(groupId), {
        'settledAmount': FieldValue.increment(amount),
      });
    }

    await batch.commit();
    return settlement;
  }
}
