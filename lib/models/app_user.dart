import 'package:cloud_firestore/cloud_firestore.dart';

class AppUser {
  final String id;
  final String name;

  /// Dial prefix including the leading '+', e.g. '+91'.
  final String countryCode;

  /// National-format digits only (no spaces, no leading '+', no country code).
  final String phoneNumber;
  final String? photoUrl;
  final DateTime createdAt;
  final String defaultCurrency;
  final String? locale;
  final List<String> fcmTokens;
  final Map<String, bool> notificationPrefs;

  static const Map<String, bool> defaultNotificationPrefs = {
    'newExpense': true,
    'settled': true,
    'addedToGroup': true,
  };

  const AppUser({
    required this.id,
    required this.name,
    required this.countryCode,
    required this.phoneNumber,
    this.photoUrl,
    required this.createdAt,
    this.defaultCurrency = 'INR',
    this.locale,
    this.fcmTokens = const [],
    this.notificationPrefs = defaultNotificationPrefs,
  });

  /// E.164-formatted phone, e.g. '+919876543210'. Used for Firebase Auth and
  /// any cross-collection matching (ghost claim).
  String get e164 => '$countryCode$phoneNumber';

  String get initials {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    if (name.length >= 2) return name.substring(0, 2).toUpperCase();
    return name.toUpperCase();
  }

  factory AppUser.fromMap(String id, Map<String, dynamic> m) => AppUser(
        id: id,
        name: m['name'] as String,
        countryCode: (m['countryCode'] as String?) ?? '',
        phoneNumber: (m['phoneNumber'] as String?) ?? '',
        photoUrl: m['photoUrl'] as String?,
        createdAt: (m['createdAt'] as Timestamp).toDate(),
        defaultCurrency: (m['defaultCurrency'] as String?) ?? 'USD',
        locale: m['locale'] as String?,
        fcmTokens: (m['fcmTokens'] as List?)?.cast<String>() ?? const [],
        notificationPrefs: (m['notificationPrefs'] as Map?)
                ?.map((k, v) => MapEntry(k as String, v as bool)) ??
            defaultNotificationPrefs,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'countryCode': countryCode,
        'phoneNumber': phoneNumber,
        'photoUrl': photoUrl,
        'createdAt': Timestamp.fromDate(createdAt),
        'defaultCurrency': defaultCurrency,
        if (locale != null) 'locale': locale,
        'fcmTokens': fcmTokens,
        'notificationPrefs': notificationPrefs,
      };

  AppUser copyWith({
    String? name,
    String? countryCode,
    String? phoneNumber,
    String? photoUrl,
    String? defaultCurrency,
    String? locale,
    List<String>? fcmTokens,
    Map<String, bool>? notificationPrefs,
  }) =>
      AppUser(
        id: id,
        name: name ?? this.name,
        countryCode: countryCode ?? this.countryCode,
        phoneNumber: phoneNumber ?? this.phoneNumber,
        photoUrl: photoUrl ?? this.photoUrl,
        createdAt: createdAt,
        defaultCurrency: defaultCurrency ?? this.defaultCurrency,
        locale: locale ?? this.locale,
        fcmTokens: fcmTokens ?? this.fcmTokens,
        notificationPrefs: notificationPrefs ?? this.notificationPrefs,
      );
}
