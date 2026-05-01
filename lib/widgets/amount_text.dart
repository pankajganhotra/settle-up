import 'package:flutter/material.dart';
import '../theme.dart';

class AmountText extends StatelessWidget {
  final double amount;
  final double fontSize;
  final FontWeight fontWeight;
  final bool showSign;

  const AmountText({
    super.key,
    required this.amount,
    this.fontSize = 14,
    this.fontWeight = FontWeight.w700,
    this.showSign = true,
  });

  @override
  Widget build(BuildContext context) {
    final isPos = amount >= 0;
    final sign = showSign ? (isPos ? '+' : '-') : '';
    return Text(
      '$sign\$${amount.abs().toStringAsFixed(2)}',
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
