import 'package:material_ui/material_ui.dart';
import '../theme.dart';

class BalanceBadge extends StatelessWidget {
  final double balance;

  const BalanceBadge({super.key, required this.balance});

  @override
  Widget build(BuildContext context) {
    if (balance.abs() < 0.01) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: AppTheme.textMuted.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text('Settled', style: AppTheme.labelSmall.copyWith(color: AppTheme.textMuted)),
      );
    }
    final isPos = balance > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: isPos ? AppTheme.positiveBg : AppTheme.negativeBg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        isPos ? 'owes you' : 'you owe',
        style: AppTheme.labelSmall.copyWith(
          color: isPos ? AppTheme.positive : AppTheme.negative,
        ),
      ),
    );
  }
}
