class SplitEntry {
  final String userId;
  final double amount;

  const SplitEntry({required this.userId, required this.amount});

  factory SplitEntry.fromMap(Map<String, dynamic> m) =>
      SplitEntry(userId: m['userId'] as String, amount: (m['amount'] as num).toDouble());

  Map<String, dynamic> toMap() => {'userId': userId, 'amount': amount};
}
