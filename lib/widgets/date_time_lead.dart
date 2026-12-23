import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../theme.dart';

/// Month over day, e.g. "Dec" / "22".
class DateTimeLead extends StatelessWidget {
  final DateTime dateTime;
  const DateTimeLead(this.dateTime, {super.key});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: 16, height: 1.25, color: AppTheme.textSecondary);
    return Container(
      constraints: const BoxConstraints(minWidth: 48),
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(DateFormat('MMM').format(dateTime), style: style),
          Text(DateFormat('d').format(dateTime), style: style.copyWith(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
