import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../providers/app_provider.dart';
import '../models/models.dart';
import '../widgets/common_widgets.dart';
import 'settle_screen.dart';

enum BreakdownDirection { owedToMe, iOwe }

/// Per-friend breakdown of one side of the user's net balance: either who
/// owes the user money, or who the user owes. Sorted by absolute amount,
/// largest first. Reachable from the home-screen "Owed to you" / "You owe"
/// tiles.
class OwedBreakdownScreen extends StatelessWidget {
  final BreakdownDirection direction;
  const OwedBreakdownScreen({super.key, required this.direction});

  bool _matches(FriendBalance fb) => switch (direction) {
        BreakdownDirection.owedToMe => fb.balance > 0.005,
        BreakdownDirection.iOwe => fb.balance < -0.005,
      };

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final rows = provider.friendBalances.where(_matches).toList();
    final total = rows.fold<double>(0, (s, fb) => s + fb.balance.abs());

    final isOwedToMe = direction == BreakdownDirection.owedToMe;
    final title = isOwedToMe ? 'Owed to you' : 'You owe';
    final accent = isOwedToMe ? AppTheme.positive : AppTheme.negative;

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: const Icon(Icons.arrow_back_ios_new_rounded,
                        color: AppTheme.textSecondary, size: 20),
                  ),
                  const Spacer(),
                  Text(title,
                      style: AppTheme.bodyLarge
                          .copyWith(fontWeight: FontWeight.w600)),
                  const Spacer(),
                  const SizedBox(width: 20),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
              child: Column(
                children: [
                  Text(title.toUpperCase(), style: AppTheme.sectionTitle),
                  const SizedBox(height: 6),
                  Text(
                    '\$${total.toStringAsFixed(2)}',
                    style: AppTheme.displayLarge.copyWith(color: accent),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    rows.isEmpty
                        ? 'Nothing to show'
                        : '${rows.length} ${rows.length == 1 ? 'friend' : 'friends'}',
                    style: AppTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            Expanded(
              child: rows.isEmpty
                  ? EmptyState(
                      emoji: isOwedToMe ? '✨' : '🎉',
                      title:
                          isOwedToMe ? 'No one owes you' : "You're all clear",
                      subtitle: isOwedToMe
                          ? "You're not waiting on anyone right now."
                          : 'You don\'t owe anyone money.',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                      itemCount: rows.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, i) {
                        final fb = rows[i];
                        return _BreakdownRow(
                          friendBalance: fb,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  SettleScreen(friendBalance: fb),
                            ),
                          ),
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

class _BreakdownRow extends StatelessWidget {
  final FriendBalance friendBalance;
  final VoidCallback onTap;

  const _BreakdownRow({required this.friendBalance, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final fb = friendBalance;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            UserAvatar(
                initials: fb.user.initials,
                photoUrl: fb.user.photoUrl,
                size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      fb.user.name,
                      style: AppTheme.bodyLarge.copyWith(
                        fontSize: 14, fontWeight: FontWeight.w500,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (fb.user.isGhost) ...[
                    const SizedBox(width: 8),
                    const GhostBadge(),
                  ],
                ],
              ),
            ),
            AmountText(amount: fb.balance.abs(), fontSize: 14, showSign: false),
          ],
        ),
      ),
    );
  }
}
