/// Emails are stored lower-cased and trimmed so lookups and ghost claims match
/// regardless of how someone typed them.
String normalizeEmail(String email) => email.trim().toLowerCase();

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

bool isValidEmail(String email) => _emailPattern.hasMatch(email.trim());
