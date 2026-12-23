import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../models/models.dart';
import '../theme.dart';
import 'amount_text.dart';
import 'date_time_lead.dart';
import 'expense_icon.dart';
import 'group_tag.dart';

/// One expense or payment in a list. The amount sits under the title, so names keep the full width
/// on small phones; at large text sizes the date and icon move above the text.
class LedgerRow extends StatelessWidget {
  final DateTime date;
  final Widget icon;
  final String title;
  final String? note;
  final String? groupName;
  final Widget amount;

  const LedgerRow({
    super.key,
    required this.date,
    required this.icon,
    required this.title,
    required this.amount,
    this.note,
    this.groupName,
  });

  LedgerRow.expense(Expense e, {super.key, required double share, this.note, this.groupName})
      : date = e.createdAt,
        icon = ExpenseIcon(emoji: e.emoji, size: 40),
        title = e.title,
        amount = AmountText(amount: share, fontSize: 16);

  LedgerRow.settlement(Settlement s, {super.key, required bool isSender, required this.title})
      : date = s.date,
        icon = _SettlementIcon(isSender: isSender),
        note = 'Marked as paid',
        groupName = null,
        amount = AmountText(amount: isSender ? -s.amount : s.amount, fontSize: 16, showSign: false);

  @override
  Widget build(BuildContext context) {
    final lead = [DateTimeLead(date), const SizedBox(width: 12), icon];
    final time = DateFormat('h:mm a').format(date).replaceAll(' ', '\u00a0'); // keep "3:05 PM" together
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTheme.bodyLarge.copyWith(fontSize: 16, fontWeight: FontWeight.w500),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        Text(
          note == null ? time : '$note · $time',
          style: AppTheme.labelSmall,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              FittedBox(fit: BoxFit.scaleDown, child: amount),
              if (groupName != null) GroupTag(label: groupName!),
            ],
          ),
        ),
      ],
    );
    if (MediaQuery.textScalerOf(context).scale(16) > 22) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Row(children: lead), const SizedBox(height: 10), body],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [...lead, const SizedBox(width: 12), Expanded(child: body)],
    );
  }
}

class _SettlementIcon extends StatelessWidget {
  final bool isSender;
  const _SettlementIcon({required this.isSender});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: isSender ? AppTheme.negativeBg : AppTheme.positiveBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        isSender ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
        color: isSender ? AppTheme.negative : AppTheme.positive,
        size: 18,
      ),
    );
  }
}
