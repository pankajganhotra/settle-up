import 'package:cloud_firestore/cloud_firestore.dart';

class GhostUser {
  final String id;
  final String name;

  /// Dial prefix including the leading '+', e.g. '+91'. Empty string means
  /// the inviter didn't supply a country code (rare; only legacy ghosts).
  final String countryCode;

  /// National-format digits only (no spaces, no leading '+', no country code).
  final String phoneNumber;
  final String? photoUrl;
  final DateTime createdAt;
  final String? createdByUid;
  final String? claimedByUid;

  const GhostUser({
    required this.id,
    required this.name,
    required this.countryCode,
    required this.phoneNumber,
    this.photoUrl,
    required this.createdAt,
    this.createdByUid,
    this.claimedByUid,
  });

  /// E.164-formatted phone, e.g. '+919876543210'.
  String get e164 => '$countryCode$phoneNumber';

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
        countryCode: (m['countryCode'] as String?) ?? '',
        phoneNumber: (m['phoneNumber'] as String?) ?? '',
        photoUrl: m['photoUrl'] as String?,
        createdAt: (m['createdAt'] as Timestamp).toDate(),
        createdByUid: m['createdByUid'] as String?,
        claimedByUid: m['claimedByUid'] as String?,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'countryCode': countryCode,
        'phoneNumber': phoneNumber,
        'photoUrl': photoUrl,
        'createdAt': Timestamp.fromDate(createdAt),
        if (createdByUid != null) 'createdByUid': createdByUid,
        if (claimedByUid != null) 'claimedByUid': claimedByUid,
      };

  GhostUser copyWith({
    String? name,
    String? countryCode,
    String? phoneNumber,
    String? photoUrl,
    String? claimedByUid,
  }) =>
      GhostUser(
        id: id,
        name: name ?? this.name,
        countryCode: countryCode ?? this.countryCode,
        phoneNumber: phoneNumber ?? this.phoneNumber,
        photoUrl: photoUrl ?? this.photoUrl,
        createdAt: createdAt,
        createdByUid: createdByUid,
        claimedByUid: claimedByUid ?? this.claimedByUid,
      );
}
