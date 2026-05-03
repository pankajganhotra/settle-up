import 'package:flutter/material.dart';
import '../theme.dart';
import '../utils/country_codes.dart';

/// Compact dial-code picker. Shows flag + dial (e.g. "🇮🇳 +91") and opens a
/// scrollable list of countries on tap. Sized to sit next to a phone-number
/// TextField.
class CountryCodePicker extends StatelessWidget {
  final String dialCode;
  final ValueChanged<String> onChanged;

  const CountryCodePicker({
    super.key,
    required this.dialCode,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final selected = kCountryCodes.firstWhere(
      (c) => c.dialCode == dialCode,
      orElse: () => kCountryCodes.first,
    );
    return InkWell(
      onTap: () => _showSheet(context),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(selected.flag, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 6),
            Text(
              selected.dialCode,
              style: AppTheme.bodyMedium.copyWith(
                color: AppTheme.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.expand_more,
                size: 16, color: AppTheme.textSecondary),
          ],
        ),
      ),
    );
  }

  void _showSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheet) => Container(
        decoration: const BoxDecoration(
          color: Color(0xFF181818),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(sheet).size.height * 0.6,
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('Country', style: AppTheme.headingMedium),
            const SizedBox(height: 12),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: kCountryCodes.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final c = kCountryCodes[i];
                  final isSelected = c.dialCode == dialCode;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Text(c.flag, style: const TextStyle(fontSize: 22)),
                    title: Text(c.name, style: AppTheme.bodyLarge),
                    trailing: Text(
                      c.dialCode,
                      style: AppTheme.bodyMedium.copyWith(
                        color: isSelected
                            ? AppTheme.accent
                            : AppTheme.textSecondary,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                    onTap: () {
                      onChanged(c.dialCode);
                      Navigator.pop(sheet);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
