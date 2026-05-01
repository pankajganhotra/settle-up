enum SplitType { equally, exact, percent }

enum PaymentMethod { bankTransfer, debitCard, cash }

extension PaymentMethodLabel on PaymentMethod {
  String get label => switch (this) {
        PaymentMethod.bankTransfer => 'Bank Transfer',
        PaymentMethod.debitCard => 'Debit Card',
        PaymentMethod.cash => 'Cash',
      };
  String get subtitle => switch (this) {
        PaymentMethod.bankTransfer => '1–2 business days',
        PaymentMethod.debitCard => 'Instant',
        PaymentMethod.cash => 'Mark as paid',
      };
}
