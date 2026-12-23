import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tvc_core/tvc_core.dart';
import '../../theme.dart';
import '../../palette.dart';
import '../../providers/app_provider.dart';
import '../../models/models.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/expense_slidable.dart';
import '../../utils/currencies.dart';
import 'settle_screen.dart';
import './expense/expense_detail_screen.dart';
import 'owed_breakdown_screen.dart';
import 'shell_screen.dart';
import 'settings_screen.dart';
import 'expense/add_expense_sheet.dart';
import 'groups/groups_screen.dart' show showCreateGroupSheet;

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final user = provider.currentUser;

    return Scaffold(
      backgroundColor: context.suBg,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: provider.refreshBalances,
          color: AppTheme.accent,
          backgroundColor: context.suCard,
          child: CustomScrollView(
            slivers: [
              // ── Header ──────────────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _greeting(),
                              style: AppTheme.labelSmall.copyWith(color: context.suMuted).copyWith(fontSize: 16),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              user?.name.split(' ').first ?? 'Friend',
                              style: AppTheme.headingLarge.copyWith(color: context.suText),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const SettingsScreen(),
                          ),
                        ),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: context.suCard,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.settings_outlined,
                            color: context.suMuted,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ── Hero balance card ────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SettleCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TvcHeroNumber(
                          caption: provider.netBalance > 0.005
                              ? 'Overall, you are owed'
                              : provider.netBalance < -0.005
                                  ? 'Overall, you owe'
                                  : 'You are all settled up',
                          value: formatAmount(provider.netBalance.abs(), provider.defaultCurrency),
                          deltaPositive: provider.netBalance > 0.005
                              ? true
                              : provider.netBalance < -0.005
                                  ? false
                                  : null,
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _MiniBalanceTile(
                                label: 'Owed to you',
                                amount: provider.totalOwedToMe,
                                color: AppTheme.positiveBg,
                                textColor: AppTheme.positive,
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const OwedBreakdownScreen(
                                      direction: BreakdownDirection.owedToMe,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _MiniBalanceTile(
                                label: 'You owe',
                                amount: provider.totalIOwe.abs(),
                                color: AppTheme.negativeBg,
                                textColor: AppTheme.negative,
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const OwedBreakdownScreen(
                                      direction: BreakdownDirection.iOwe,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // ── Quick actions ────────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _QuickAction(
                        icon: Icons.add_rounded,
                        label: 'Add expense',
                        onTap: () => showAddExpenseSheet(context),
                      ),
                      _QuickAction(
                        icon: Icons.handshake_outlined,
                        label: 'Settle up',
                        onTap: () => ShellScreen.tabIndex.value = 2,
                      ),
                      _QuickAction(
                        icon: Icons.group_add_outlined,
                        label: 'New group',
                        onTap: () => showCreateGroupSheet(context),
                      ),
                    ],
                  ),
                ),
              ),

              // ── Settle up quick row ──────────────────────
              if (provider.friendBalances.isNotEmpty) ...[
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(20, 24, 20, 12),
                    child: SectionHeader(title: 'Settle Up'),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 132 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6),
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      itemCount: provider.friendBalances.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (context, i) {
                        final fb = provider.friendBalances[i];
                        return _QuickSettleCard(
                          friendBalance: fb,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => SettleScreen(friendBalance: fb),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],

              // ── Recent expenses ──────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                  child: SectionHeader(
                    title: 'Recent',
                    action: 'See all',
                    onAction: () =>
                        ShellScreen.tabIndex.value = ShellScreen.activityTab,
                  ),
                ),
              ),

              Builder(builder: (context) {
                final userId = provider.currentUser!.id;
                final recentItems = _mergeAndSort(
                  provider.expenses,
                  provider.settlements,
                ).take(5).toList();
                if (recentItems.isEmpty) {
                  return const SliverToBoxAdapter(
                    child: EmptyState(
                      emoji: '🧾',
                      title: 'No activity yet',
                      subtitle: 'Tap + to add your first expense',
                    ),
                  );
                }
                return SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: AppCard(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 4),
                      child: Column(
                        children: [
                          for (final item in recentItems)
                            if (item is Settlement)
                              _SettlementRow(settlement: item, currentUserId: userId)
                            else
                              ExpenseSlidable(
                                expense: item as Expense,
                                child: Container(
                                  color: context.suCard,
                                  child: _ExpenseRow(
                                    expense: item,
                                    userId: userId,
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => ExpenseDetailScreen(expense: item),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ),
                  ),
                );
              }),

              const SliverToBoxAdapter(child: SizedBox(height: 100)),
            ],
          ),
        ),
      ),
    );
  }
}

String _greeting() {
  final hour = DateTime.now().hour;
  if (hour < 12) return 'Good morning,';
  if (hour < 17) return 'Good afternoon,';
  return 'Good evening,';
}

List<Object> _mergeAndSort(List<Expense> expenses, List<Settlement> settlements) {
  final items = <Object>[...expenses, ...settlements];
  items.sort((a, b) {
    final da = a is Expense ? a.createdAt : (a as Settlement).date;
    final db = b is Expense ? b.createdAt : (b as Settlement).date;
    return db.compareTo(da);
  });
  return items;
}

// ── Sub-widgets ───────────────────────────────────────────────

class _MiniBalanceTile extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;
  final Color textColor;
  final VoidCallback? onTap;

  const _MiniBalanceTile({
    required this.label,
    required this.amount,
    required this.color,
    required this.textColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(10);
    return Material(
      color: color,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppTheme.labelSmall.copyWith(color: context.suMuted).copyWith(fontSize: 16)),
              const SizedBox(height: 4),
              Text(
                formatAmount(amount, context.watch<AppProvider>().defaultCurrency),
                style: TextStyle(
                  color: textColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickSettleCard extends StatelessWidget {
  final FriendBalance friendBalance;
  final VoidCallback onTap;

  const _QuickSettleCard({required this.friendBalance, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 148,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.suCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.suBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            UserAvatar(initials: friendBalance.user.initials, size: 40),
            const SizedBox(height: 10),
            Text(
              friendBalance.user.name.split(' ').first,
              style: AppTheme.bodyMedium.copyWith(fontSize: 16, color: context.suMuted),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: AmountText(amount: friendBalance.balance, fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExpenseRow extends StatelessWidget {
  final Expense expense;
  final String userId;
  final VoidCallback onTap;

  const _ExpenseRow({
    required this.expense,
    required this.userId,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final share = expense.shareFor(userId);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            DateTimeLead(expense.createdAt),
            const SizedBox(width: 12),
            ExpenseIcon(emoji: expense.emoji),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    expense.title,
                    style: AppTheme.bodyLarge.copyWith(color: context.suText).copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (expense.groupName != null) ...[
                    const SizedBox(height: 3),
                    GroupTag(label: expense.groupName!),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            AmountText(amount: share),
          ],
        ),
      ),
    );
  }
}

class _SettlementRow extends StatelessWidget {
  final Settlement settlement;
  final String currentUserId;

  const _SettlementRow({
    required this.settlement,
    required this.currentUserId,
  });

  @override
  Widget build(BuildContext context) {
    final isSender = settlement.fromUserId == currentUserId;
    final otherName = isSender
        ? (settlement.toUserName ?? 'someone')
        : (settlement.fromUserName ?? 'someone');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          DateTimeLead(settlement.date),
          const SizedBox(width: 12),
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isSender ? AppTheme.negativeBg : AppTheme.positiveBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isSender
                  ? Icons.arrow_upward_rounded
                  : Icons.arrow_downward_rounded,
              color: isSender ? AppTheme.negative : AppTheme.positive,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isSender ? 'You paid $otherName' : '$otherName paid you',
                  style: AppTheme.bodyLarge.copyWith(color: context.suText)
                      .copyWith(fontSize: 16, fontWeight: FontWeight.w500),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text('Marked as paid', style: AppTheme.labelSmall.copyWith(color: context.suMuted)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            maxLines: 1,
            softWrap: false,
            formatAmount(settlement.amount, context.watch<AppProvider>().defaultCurrency),
            style: TextStyle(
              color: isSender ? AppTheme.negative : AppTheme.positive,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
        ],
      ),
    );
  }
}


class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _QuickAction({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: () {
          TvcHaptics.play(TvcHaptic.selection);
          onTap();
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: cs.primaryContainer, shape: BoxShape.circle),
                child: Icon(icon, color: cs.onPrimaryContainer),
              ),
              const SizedBox(height: 6),
              Text(label, style: AppTheme.labelSmall.copyWith(color: context.suMuted, fontSize: 16)),
            ],
          ),
        ),
      ),
    );
  }
}
