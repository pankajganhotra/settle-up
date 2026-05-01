import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';

class UsersService {
  final FirebaseFirestore _db;
  final _uuid = const Uuid();
  UsersService(this._db);

  CollectionReference get _users => _db.collection('users');

  Future<AppUser?> getUser(String userId) async {
    final doc = await _users.doc(userId).get();
    if (!doc.exists) return null;
    return AppUser.fromMap(doc.id, doc.data() as Map<String, dynamic>);
  }

  /// Search by phone, excluding ghost users. Used by add-friend / add-member flows.
  Future<List<AppUser>> searchUsersByPhone(String phoneNumber) async {
    final snap = await _users
        .where('phoneNumber', isEqualTo: phoneNumber.trim())
        .where('isGhost', isEqualTo: false)
        .limit(5)
        .get();
    return snap.docs
        .map((d) => AppUser.fromMap(d.id, d.data() as Map<String, dynamic>))
        .toList();
  }

  Future<List<AppUser>> getUsersByIds(List<String> ids) async {
    if (ids.isEmpty) return [];
    final chunks = <List<String>>[];
    for (var i = 0; i < ids.length; i += 30) {
      chunks.add(ids.sublist(i, i + 30 > ids.length ? ids.length : i + 30));
    }
    final users = <AppUser>[];
    for (final chunk in chunks) {
      final snap = await _users.where(FieldPath.documentId, whereIn: chunk).get();
      users.addAll(snap.docs.map(
          (d) => AppUser.fromMap(d.id, d.data() as Map<String, dynamic>)));
    }
    return users;
  }

  /// Create a ghost user — a placeholder for a non-registered participant.
  /// The ghost is owned by [createdByUid]; a Cloud Function rewrites references
  /// to the ghost's UID when a real user signs up with the same phone number.
  Future<AppUser> createGhost({
    required String name,
    required String phoneNumber,
    required String createdByUid,
  }) async {
    final id = _uuid.v4();
    final ghost = AppUser(
      id: id,
      name: name,
      phoneNumber: phoneNumber.trim(),
      createdAt: DateTime.now(),
      isGhost: true,
      createdByUid: createdByUid,
    );
    await _users.doc(id).set(ghost.toMap());
    return ghost;
  }

  /// Update a real user's own profile.
  Future<void> updateUser(
    String userId, {
    String? name,
    String? defaultCurrency,
    String? locale,
    Map<String, bool>? notificationPrefs,
  }) async {
    final patch = <String, dynamic>{};
    if (name != null) patch['name'] = name;
    if (defaultCurrency != null) patch['defaultCurrency'] = defaultCurrency;
    if (locale != null) patch['locale'] = locale;
    if (notificationPrefs != null) patch['notificationPrefs'] = notificationPrefs;
    if (patch.isEmpty) return;
    await _users.doc(userId).update(patch);
  }
}
