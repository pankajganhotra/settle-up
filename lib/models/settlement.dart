import 'package:cloud_firestore/cloud_firestore.dart';
import 'enums.dart';

class Settlement {
  final String id;
  final String fromUserId;
  final String? fromUserName;
  final String toUserId;
  final String? toUserName;
  final double amount;
  final PaymentMethod method;
  final String? groupId;
  final DateTime date;

  const Settlement({
    required this.id,
    required this.fromUserId,
    this.fromUserName,
    required this.toUserId,
    this.toUserName,
    required this.amount,
    required this.method,
    this.groupId,
    required this.date,
  });

  factory Settlement.fromMap(String id, Map<String, dynamic> m) => Settlement(
        id: id,
        fromUserId: m['fromUserId'] as String,
        fromUserName: m['fromUserName'] as String?,
        toUserId: m['toUserId'] as String,
        toUserName: m['toUserName'] as String?,
        amount: (m['amount'] as num).toDouble(),
        method: PaymentMethod.values.firstWhere(
          (p) => p.name == (m['method'] as String? ?? 'cash'),
          orElse: () => PaymentMethod.cash,
        ),
        groupId: m['groupId'] as String?,
        date: (m['date'] as Timestamp).toDate(),
      );

  Map<String, dynamic> toMap() => {
        'fromUserId': fromUserId,
        'fromUserName': fromUserName,
        'toUserId': toUserId,
        'toUserName': toUserName,
        'amount': amount,
        'method': method.name,
        'groupId': groupId,
        'date': Timestamp.fromDate(date),
      };
}
