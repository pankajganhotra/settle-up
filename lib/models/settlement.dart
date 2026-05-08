import 'package:cloud_firestore/cloud_firestore.dart';

class Settlement {
  final String id;
  final String fromUserId;
  final String? fromUserName;
  final String toUserId;
  final String? toUserName;
  final double amount;
  final String? groupId;
  final DateTime date;

  /// Auth uid of the user who recorded this settlement — may differ from the
  /// payer (3rd-party recording flow). Used for read/delete rule checks and
  /// to surface the settlement in the recorder's activity feed.
  final String? createdBy;

  const Settlement({
    required this.id,
    required this.fromUserId,
    this.fromUserName,
    required this.toUserId,
    this.toUserName,
    required this.amount,
    this.groupId,
    required this.date,
    this.createdBy,
  });

  factory Settlement.fromMap(String id, Map<String, dynamic> m) => Settlement(
        id: id,
        fromUserId: m['fromUserId'] as String,
        fromUserName: m['fromUserName'] as String?,
        toUserId: m['toUserId'] as String,
        toUserName: m['toUserName'] as String?,
        amount: (m['amount'] as num).toDouble(),
        groupId: m['groupId'] as String?,
        date: (m['date'] as Timestamp).toDate(),
        createdBy: m['createdBy'] as String?,
      );

  Map<String, dynamic> toMap() => {
        'fromUserId': fromUserId,
        'fromUserName': fromUserName,
        'toUserId': toUserId,
        'toUserName': toUserName,
        'amount': amount,
        'groupId': groupId,
        'date': Timestamp.fromDate(date),
        if (createdBy != null) 'createdBy': createdBy,
      };
}
