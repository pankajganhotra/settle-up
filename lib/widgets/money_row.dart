import 'package:material_ui/material_ui.dart';
import '../models/models.dart';
import '../palette.dart';
import '../theme.dart';
import '../utils/currencies.dart';
import 'avatar.dart';

/// Hairline list row: coin, name + sub line, direction + amount. Stacks under 200% text.
class MoneyRow extends StatelessWidget {
  final Widget leading;
  final String title;
  final String? sub;
  final double? balance; // >0 owed to you, <0 you owe, null = no amount
  final String currency;
  final Widget? trailing;
  final VoidCallback? onTap;
  const MoneyRow({super.key, required this.leading, required this.title, this.sub, this.balance, this.currency = 'INR', this.trailing, this.onTap});

  factory MoneyRow.friend(FriendBalance f, String currency, {String? sub, VoidCallback? onTap}) => MoneyRow(
        leading: UserAvatar(initials: f.user.initials, photoUrl: f.user.photoUrl, size: 44),
        title: f.user.name,
        sub: sub,
        balance: f.balance,
        currency: currency,
        onTap: onTap,
      );

  @override
  Widget build(BuildContext context) {
    final b = balance;
    final settled = b == null || b.abs() < 0.01;
    final col = settled ? context.suMuted : (b > 0 ? context.suOwed : context.suOwe);
    final amt = b == null
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(settled ? 'settled' : (b > 0 ? 'owes you' : 'you owe'), style: TextStyle(color: col, fontSize: 16, fontWeight: FontWeight.w600)),
              if (!settled)
                Text(formatAmount(b.abs(), currency),
                    style: TextStyle(color: col, fontSize: 18, fontWeight: FontWeight.w600, fontFeatures: const [FontFeature.tabularFigures()])),
            ],
          );
    final big = MediaQuery.textScalerOf(context).scale(16) > 22;
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.bodyLarge.copyWith(fontWeight: FontWeight.w600, fontSize: 18, color: context.suText)),
      if (sub != null) Text(sub!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.bodyMedium.copyWith(color: context.suMuted)),
      if (big && amt != null) Padding(padding: const EdgeInsets.only(top: 4), child: amt),
    ]);
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.suBorder))),
        child: Row(children: [
          leading,
          const SizedBox(width: 16),
          Expanded(child: text),
          if (!big && amt != null) ...[const SizedBox(width: 12), amt],
          if (trailing != null) trailing!,
        ]),
      ),
    );
  }
}
