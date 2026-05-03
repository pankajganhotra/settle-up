import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';

/// Reads & writes for ghost users (placeholder participants who haven't
/// signed up yet). Stored in the `ghosts/` collection — kept separate from
/// real users so the type system can distinguish them at every boundary.
class GhostUsersService {
  final FirebaseFirestore _db;
  final _uuid = const Uuid();
  GhostUsersService(this._db);

  CollectionReference get _ghosts => _db.collection('ghosts');

  Future<GhostUser?> getGhost(String id) async {
    final doc = await _ghosts.doc(id).get();
    if (!doc.exists) return null;
    return GhostUser.fromMap(doc.id, doc.data() as Map<String, dynamic>);
  }

  /// Bulk fetch by ID. Chunks at 30 to respect Firestore's whereIn limit.
  Future<List<GhostUser>> getGhostsByIds(List<String> ids) async {
    if (ids.isEmpty) return [];
    final out = <GhostUser>[];
    for (var i = 0; i < ids.length; i += 30) {
      final chunk = ids.sublist(i, i + 30 > ids.length ? ids.length : i + 30);
      final snap =
          await _ghosts.where(FieldPath.documentId, whereIn: chunk).get();
      out.addAll(snap.docs.map(
          (d) => GhostUser.fromMap(d.id, d.data() as Map<String, dynamic>)));
    }
    return out;
  }

  /// All ghosts created by [uid] (used by friends list to surface unclaimed
  /// placeholders the current user has invited but not yet split with).
  Stream<List<GhostUser>> ghostsCreatedBy(String uid) {
    return _ghosts
        .where('createdByUid', isEqualTo: uid)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) =>
                GhostUser.fromMap(d.id, d.data() as Map<String, dynamic>))
            .toList());
  }

  /// Create a ghost owned by [createdByUid]. The Cloud Function rewrites
  /// references to the ghost when a real user signs up with the same phone.
  Future<GhostUser> createGhost({
    required String name,
    required String countryCode,
    required String phoneNumber,
    required String createdByUid,
  }) async {
    final id = _uuid.v4();
    final ghost = GhostUser(
      id: id,
      name: name,
      countryCode: countryCode,
      phoneNumber: phoneNumber.trim(),
      createdAt: DateTime.now(),
      createdByUid: createdByUid,
    );
    await _ghosts.doc(id).set(ghost.toMap());
    return ghost;
  }
}
