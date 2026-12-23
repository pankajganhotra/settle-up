import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../theme.dart';

class DateTimeLead extends StatelessWidget {
  final DateTime dateTime;
  const DateTimeLead(this.dateTime, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 64),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            DateFormat('MMM d').format(dateTime),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondary,
              letterSpacing: 0,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            softWrap: false,
          ),
          const SizedBox(height: 3),
          Text(
            DateFormat('h:mm a').format(dateTime),
            style: TextStyle(
              fontSize: 13,
              color: AppTheme.textMuted,
              letterSpacing: 0,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            softWrap: false,
          ),
        ],
      ),
    );
  }
}
