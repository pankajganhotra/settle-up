import 'package:material_ui/material_ui.dart';
import '../theme.dart';
import '../utils/currencies.dart';

/// Compact currency-symbol button used inside the amount-input chrome.
/// Tap opens a sheet listing the curated supported currencies.
class CurrencyDropdown extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const CurrencyDropdown({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _showSheet(context),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              currencySymbol(value),
              style: AppTheme.headingMedium.copyWith(
                fontSize: 22,
                color: AppTheme.textPrimary,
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
          color: Color(0xFF202020),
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
            Text('Currency', style: AppTheme.headingMedium),
            const SizedBox(height: 12),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: kCurrencies.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final c = kCurrencies[i];
                  final selected = c.code == value;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: SizedBox(
                      width: 36,
                      child: Text(
                        c.symbol,
                        style: AppTheme.headingMedium.copyWith(fontSize: 20),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    title: Text(c.name, style: AppTheme.bodyLarge),
                    trailing: Text(
                      c.code,
                      style: AppTheme.bodyMedium.copyWith(
                        color: selected
                            ? AppTheme.accent
                            : AppTheme.textSecondary,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                    onTap: () {
                      onChanged(c.code);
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
