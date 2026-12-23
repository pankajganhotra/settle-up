import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../theme.dart';
import '../utils/currencies.dart';

class AmountText extends StatelessWidget {
  final double amount;
  final double fontSize;
  final FontWeight fontWeight;
  final bool showSign;

  /// Optional explicit currency override. When null, resolves to the user's
  /// app-wide default currency via [AppProvider.defaultCurrency].
  final String? currency;

  const AmountText({
    super.key,
    required this.amount,
    this.fontSize = 14,
    this.fontWeight = FontWeight.w700,
    this.showSign = true,
    this.currency,
  });

  @override
  Widget build(BuildContext context) {
    final ccy = currency ?? context.watch<AppProvider>().defaultCurrency;
    final isPos = amount >= 0;
    final sign = showSign ? (isPos ? '+' : '-') : '';
    return Text(
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      '$sign${formatAmount(amount.abs(), ccy)}',
      style: TextStyle(
        color: amount.abs() < 0.01
            ? AppTheme.textMuted
            : isPos
                ? AppTheme.positive
                : AppTheme.negative,
        fontSize: fontSize,
        fontWeight: fontWeight,
        letterSpacing: -0.3,
      ),
    );
  }
}
