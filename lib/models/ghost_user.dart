import 'package:cloud_firestore/cloud_firestore.dart';

class GhostUser {
  final String id;
  final String name;

  /// Lower-cased email the inviter entered, or '' for a name-only placeholder.
  /// When someone signs in with this verified address the ghost is claimed
  /// (see functions/src/claim_ghosts.ts).
  final String email;
  final String? photoUrl;
  final DateTime createdAt;
  final String? createdByUid;
  final String? claimedByUid;

  const GhostUser({
    required this.id,
    required this.name,
    required this.email,
    this.photoUrl,
    required this.createdAt,
    this.createdByUid,
    this.claimedByUid,
  });

  bool get isClaimed => claimedByUid != null;

  String get initials {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    if (name.length >= 2) return name.substring(0, 2).toUpperCase();
    return name.toUpperCase();
  }

  factory GhostUser.fromMap(String id, Map<String, dynamic> m) => GhostUser(
        id: id,
        name: m['name'] as String,
        email: (m['email'] as String?) ?? '',
        photoUrl: m['photoUrl'] as String?,
        createdAt: (m['createdAt'] as Timestamp).toDate(),
        createdByUid: m['createdByUid'] as String?,
        claimedByUid: m['claimedByUid'] as String?,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'email': email,
        'photoUrl': photoUrl,
        'createdAt': Timestamp.fromDate(createdAt),
        if (createdByUid != null) 'createdByUid': createdByUid,
        if (claimedByUid != null) 'claimedByUid': claimedByUid,
      };

  GhostUser copyWith({
    String? name,
    String? email,
    String? photoUrl,
    String? claimedByUid,
  }) =>
      GhostUser(
        id: id,
        name: name ?? this.name,
        email: email ?? this.email,
        photoUrl: photoUrl ?? this.photoUrl,
        createdAt: createdAt,
        createdByUid: createdByUid,
        claimedByUid: claimedByUid ?? this.claimedByUid,
      );
}
