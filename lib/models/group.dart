import 'package:cloud_firestore/cloud_firestore.dart';

class Group {
  final String id;
  final String name;
  final String emoji;
  final List<String> memberIds;
  final String createdBy;
  final DateTime createdAt;
  final double totalAmount;
  final double settledAmount;
  final String defaultCurrency;
  final bool archived;
  final String? inviteCode;

  const Group({
    required this.id,
    required this.name,
    required this.emoji,
    required this.memberIds,
    required this.createdBy,
    required this.createdAt,
    this.totalAmount = 0,
    this.settledAmount = 0,
    this.defaultCurrency = 'USD',
    this.archived = false,
    this.inviteCode,
  });

  int get memberCount => memberIds.length;
  double get settledPercent =>
      totalAmount == 0 ? 1.0 : (settledAmount / totalAmount).clamp(0.0, 1.0);

  factory Group.fromMap(String id, Map<String, dynamic> m) => Group(
        id: id,
        name: m['name'] as String,
        emoji: m['emoji'] as String? ?? '👥',
        memberIds: List<String>.from(m['memberIds'] as List),
        createdBy: m['createdBy'] as String,
        createdAt: (m['createdAt'] as Timestamp).toDate(),
        totalAmount: (m['totalAmount'] as num?)?.toDouble() ?? 0,
        settledAmount: (m['settledAmount'] as num?)?.toDouble() ?? 0,
        defaultCurrency: (m['defaultCurrency'] as String?) ?? 'USD',
        archived: (m['archived'] as bool?) ?? false,
        inviteCode: m['inviteCode'] as String?,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'emoji': emoji,
        'memberIds': memberIds,
        'createdBy': createdBy,
        'createdAt': Timestamp.fromDate(createdAt),
        'totalAmount': totalAmount,
        'settledAmount': settledAmount,
        'defaultCurrency': defaultCurrency,
        'archived': archived,
        if (inviteCode != null) 'inviteCode': inviteCode,
      };

  Group copyWith({
    String? name,
    String? emoji,
    List<String>? memberIds,
    double? totalAmount,
    double? settledAmount,
    String? defaultCurrency,
    bool? archived,
    String? inviteCode,
  }) =>
      Group(
        id: id,
        name: name ?? this.name,
        emoji: emoji ?? this.emoji,
        memberIds: memberIds ?? this.memberIds,
        createdBy: createdBy,
        createdAt: createdAt,
        totalAmount: totalAmount ?? this.totalAmount,
        settledAmount: settledAmount ?? this.settledAmount,
        defaultCurrency: defaultCurrency ?? this.defaultCurrency,
        archived: archived ?? this.archived,
        inviteCode: inviteCode ?? this.inviteCode,
      );
}
