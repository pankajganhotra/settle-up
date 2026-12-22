import 'package:flutter_test/flutter_test.dart';
import 'package:settle_up/utils/currencies.dart';

void main() {
  test('INR uses symbol and lakh grouping', () {
    expect(formatAmount(35310, 'INR'), '₹35,310.00');
    expect(formatAmount(123456.5, 'INR'), '₹1,23,456.50');
  });
  test('other currencies use thousands grouping', () {
    expect(formatAmount(1234567, 'USD'), r'$1,234,567.00');
    expect(formatAmountSigned(-35310, 'INR'), '-₹35,310.00');
  });
}
