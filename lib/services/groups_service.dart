import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';

class GroupsService {
  final FirebaseFirestore _db;
  final _uuid = const Uuid();
  GroupsService(this._db);

  CollectionReference get _groups => _db.collection('groups');
  CollectionReference get _expenses => _db.collection('expenses');

  Stream<List<Group>> groupsForUser(String userId) {
    return _groups
        .where('memberIds', arrayContains: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => Group.fromMap(d.id, d.data() as Map<String, dynamic>))
            .where((g) => !g.archived)
            .toList());
  }

  Future<Group> createGroup({
    required String name,
    required String emoji,
    required String createdBy,
    required List<String> memberIds,
    String defaultCurrency = 'USD',
  }) async {
    final id = _uuid.v4();
    final group = Group(
      id: id,
      name: name,
      emoji: emoji,
      memberIds: [createdBy, ...memberIds.where((m) => m != createdBy)],
      createdBy: createdBy,
      createdAt: DateTime.now(),
      defaultCurrency: defaultCurrency,
    );
    await _groups.doc(id).set(group.toMap());
    return group;
  }

  /// Owner-only: cascading delete.
  Future<void> deleteGroup(String groupId) async {
    final batch = _db.batch();
    batch.delete(_groups.doc(groupId));
    final expenses = await _expenses.where('groupId', isEqualTo: groupId).get();
    for (final doc in expenses.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  Future<void> addMemberToGroup(String groupId, String userId) async {
    await _groups.doc(groupId).update({
      'memberIds': FieldValue.arrayUnion([userId]),
    });
  }

  /// Removes [userId] from [groupId]. Per `firestore.rules`, allowed when:
  ///   - the caller is the group's `createdBy` (owner can remove anyone), OR
  ///   - the caller is removing themselves (self-leave; owner can't leave —
  ///     they must transfer or delete the group instead).
  /// Caller-side flows must enforce balance settlement before invoking.
  Future<void> removeMemberFromGroup(String groupId, String userId) async {
    await _groups.doc(groupId).update({
      'memberIds': FieldValue.arrayRemove([userId]),
    });
  }

  /// Edit name / emoji / default currency. Any member may call (per Q4-2);
  /// rules enforce that no member is removed in this path.
  Future<void> updateGroup(
    String groupId, {
    String? name,
    String? emoji,
    String? defaultCurrency,
  }) async {
    final patch = <String, dynamic>{};
    if (name != null) patch['name'] = name;
    if (emoji != null) patch['emoji'] = emoji;
    if (defaultCurrency != null) patch['defaultCurrency'] = defaultCurrency;
    if (patch.isEmpty) return;
    await _groups.doc(groupId).update(patch);
  }

  /// Owner-only.
  Future<void> archiveGroup(String groupId, {bool archived = true}) async {
    await _groups.doc(groupId).update({'archived': archived});
  }
}
