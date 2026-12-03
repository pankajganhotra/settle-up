import 'package:material_ui/material_ui.dart';
import '../theme.dart';

class SettleProgressBar extends StatelessWidget {
  final double value; // 0.0 – 1.0

  const SettleProgressBar({super.key, required this.value});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: LinearProgressIndicator(
        value: value,
        minHeight: 4,
        backgroundColor: const Color(0xFF222222),
        valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.accent),
      ),
    );
  }
}
