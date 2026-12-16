import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../theme.dart';

class DateTimeLead extends StatelessWidget {
  final DateTime dateTime;
  const DateTimeLead(this.dateTime, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
      decoration: BoxDecoration(
        color: AppTheme.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            DateFormat('MMM d').format(dateTime),
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondary,
              letterSpacing: 0,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 3),
          Text(
            DateFormat('h:mm a').format(dateTime),
            style: const TextStyle(
              fontSize: 14,
              color: AppTheme.textMuted,
              letterSpacing: 0,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
