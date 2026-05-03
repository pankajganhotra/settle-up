import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';

/// Reads & writes for real users only. Ghosts live in their own collection;
/// see [GhostUsersService].
class UsersService {
  final FirebaseFirestore _db;
  UsersService(this._db);

  CollectionReference get _users => _db.collection('users');

  Future<AppUser?> getUser(String userId) async {
    final doc = await _users.doc(userId).get();
    if (!doc.exists) return null;
    return AppUser.fromMap(doc.id, doc.data() as Map<String, dynamic>);
  }

  /// Search real users by phone. Used by add-friend / add-member flows.
  /// [countryCode] is the dial prefix including '+' (e.g. '+91');
  /// [phoneNumber] is national digits only.
  Future<List<AppUser>> searchUsersByPhone({
    required String countryCode,
    required String phoneNumber,
  }) async {
    final snap = await _users
        .where('countryCode', isEqualTo: countryCode)
        .where('phoneNumber', isEqualTo: phoneNumber)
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
