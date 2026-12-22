import 'package:intl/intl.dart';

/// Curated list of currencies the app supports for expense entry.
class CurrencyOption {
  final String code; // ISO 4217 — e.g. 'INR'
  final String symbol; // Display glyph — e.g. '₹', '$', '€'
  final String name; // Human-readable

  const CurrencyOption({
    required this.code,
    required this.symbol,
    required this.name,
  });
}

const kCurrencies = <CurrencyOption>[
  CurrencyOption(code: 'INR', symbol: '₹',  name: 'Indian Rupee'),
  CurrencyOption(code: 'USD', symbol: r'$',  name: 'US Dollar'),
  CurrencyOption(code: 'EUR', symbol: '€',  name: 'Euro'),
  CurrencyOption(code: 'GBP', symbol: '£',  name: 'British Pound'),
  CurrencyOption(code: 'JPY', symbol: '¥',  name: 'Japanese Yen'),
  CurrencyOption(code: 'CAD', symbol: r'C$', name: 'Canadian Dollar'),
  CurrencyOption(code: 'AUD', symbol: r'A$', name: 'Australian Dollar'),
  CurrencyOption(code: 'CHF', symbol: 'Fr', name: 'Swiss Franc'),
  CurrencyOption(code: 'CNY', symbol: '¥',  name: 'Chinese Yuan'),
  CurrencyOption(code: 'SGD', symbol: r'S$', name: 'Singapore Dollar'),
];

const String kDefaultCurrency = 'INR';

String currencySymbol(String code) {
  for (final c in kCurrencies) {
    if (c.code == code) return c.symbol;
  }
  return code;
}

String _grouped(double amount, String currency) {
  // INR uses lakh/crore grouping (1,23,456.00); others use 1,234,567.00.
  final f = NumberFormat(currency == 'INR' ? '#,##,##0.00' : '#,##0.00', 'en_US');
  return f.format(amount);
}

String formatAmount(double amount, String currency) {
  return '${currencySymbol(currency)}${_grouped(amount, currency)}';
}

String formatAmountSigned(double amount, String currency) {
  final sign = amount > 0.005 ? '+' : amount < -0.005 ? '-' : '';
  return '$sign${currencySymbol(currency)}${_grouped(amount.abs(), currency)}';
}
