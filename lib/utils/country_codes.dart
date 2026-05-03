/// A handful of common dial codes for the country picker. Add as needed.
class CountryCode {
  /// Dial prefix including the leading '+', e.g. '+91'.
  final String dialCode;
  final String name;

  /// Country flag emoji (looks fine in the picker; falls back to the iso
  /// code on platforms without flag support).
  final String flag;
  final String iso;

  const CountryCode({
    required this.dialCode,
    required this.name,
    required this.flag,
    required this.iso,
  });
}

const kCountryCodes = <CountryCode>[
  CountryCode(dialCode: '+1',  name: 'United States',         flag: '🇺🇸', iso: 'US'),
  CountryCode(dialCode: '+1',  name: 'Canada',                flag: '🇨🇦', iso: 'CA'),
  CountryCode(dialCode: '+44', name: 'United Kingdom',        flag: '🇬🇧', iso: 'GB'),
  CountryCode(dialCode: '+91', name: 'India',                 flag: '🇮🇳', iso: 'IN'),
  CountryCode(dialCode: '+61', name: 'Australia',             flag: '🇦🇺', iso: 'AU'),
  CountryCode(dialCode: '+49', name: 'Germany',               flag: '🇩🇪', iso: 'DE'),
  CountryCode(dialCode: '+33', name: 'France',                flag: '🇫🇷', iso: 'FR'),
  CountryCode(dialCode: '+81', name: 'Japan',                 flag: '🇯🇵', iso: 'JP'),
  CountryCode(dialCode: '+86', name: 'China',                 flag: '🇨🇳', iso: 'CN'),
  CountryCode(dialCode: '+65', name: 'Singapore',             flag: '🇸🇬', iso: 'SG'),
  CountryCode(dialCode: '+971', name: 'United Arab Emirates', flag: '🇦🇪', iso: 'AE'),
  CountryCode(dialCode: '+34', name: 'Spain',                 flag: '🇪🇸', iso: 'ES'),
  CountryCode(dialCode: '+39', name: 'Italy',                 flag: '🇮🇹', iso: 'IT'),
  CountryCode(dialCode: '+55', name: 'Brazil',                flag: '🇧🇷', iso: 'BR'),
  CountryCode(dialCode: '+52', name: 'Mexico',                flag: '🇲🇽', iso: 'MX'),
];

const String kDefaultDialCode = '+1';

/// Strip all non-digits from a phone-number string.
String digitsOnly(String s) => s.replaceAll(RegExp(r'[^0-9]'), '');

/// Parse an E.164 string into (dialCode, national digits). Tries the longest
/// known dial code first; falls back to ('+1', rest) on no match.
({String dialCode, String number}) parseE164(String e164) {
  final s = e164.trim();
  final clean = s.replaceAll(' ', '');
  if (!clean.startsWith('+')) {
    return (dialCode: kDefaultDialCode, number: digitsOnly(clean));
  }
  final codes = kCountryCodes.map((c) => c.dialCode).toSet().toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  for (final code in codes) {
    if (clean.startsWith(code)) {
      return (
        dialCode: code,
        number: digitsOnly(clean.substring(code.length)),
      );
    }
  }
  return (dialCode: kDefaultDialCode, number: digitsOnly(clean));
}

/// Compose E.164 from parts. Returns `'$dialCode$number'` with all digits-only
/// rules already enforced by the caller.
String e164Of(String dialCode, String phoneNumber) =>
    '$dialCode${digitsOnly(phoneNumber)}';
