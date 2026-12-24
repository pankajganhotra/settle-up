import 'dart:ui' show FontFeature;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tvc_core/tvc_core.dart';
import '../../theme.dart';
import '../../palette.dart';
import '../../providers/app_provider.dart';
import '../../models/models.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/settle_circle.dart';
import '../../widgets/stage_card.dart';
import '../../widgets/money_row.dart';
import '../../widgets/expense_slidable.dart';
import '../../utils/currencies.dart';
import 'settle_screen.dart';
import './expense/expense_detail_screen.dart';
import 'shell_screen.dart';
import 'settings_screen.dart';
import 'expense/add_expense_sheet.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final user = provider.currentUser;

    final cur = provider.defaultCurrency;
    final net = provider.netBalance;
    final friends = [...provider.friendBalances]..sort((a, b) => b.balance.abs().compareTo(a.balance.abs()));
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final heroScale = scale > 1.35 ? 1.35 / scale : 1.0; // hero amount caps at 1.35x
    final iOwe = provider.totalIOwe.abs();
    final status = iOwe < 0.005
        ? 'You owe nobody right now'
        : 'You owe ${formatAmount(iOwe, cur)} across ${friends.where((f) => f.balance < -0.005).length} ${friends.where((f) => f.balance < -0.005).length == 1 ? 'person' : 'people'}';
    const onStage = Color(0xFFDDE5FF);

    return Scaffold(
      backgroundColor: context.suBg,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: provider.refreshBalances,
          color: AppTheme.accent,
          backgroundColor: context.suCard,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Hi, ${user?.name.split(' ').first ?? 'Friend'}',
                          style: AppTheme.headingLarge.copyWith(color: context.suText, fontSize: 28),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Settings',
                        iconSize: 26,
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
                        icon: Icon(Icons.settings_outlined, color: context.suText),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: StageCard(
                  child: Column(
                    children: [
                      if (friends.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Column(children: [
                            UserAvatar(initials: user?.initials ?? '?', size: 64),
                            const SizedBox(height: 12),
                            const Text('Add your first expense to start a circle',
                                textAlign: TextAlign.center, style: TextStyle(color: onStage, fontSize: 16)),
                          ]),
                        )
                      else
                        SettleCircle(friends: friends, currency: cur, myInitials: user?.initials ?? '?'),
                      const SizedBox(height: 4),
                      Text(
                        net > 0.005 ? 'Overall, you are owed' : net < -0.005 ? 'Overall, you owe' : 'You are all settled up',
                        style: const TextStyle(color: onStage, fontSize: 18),
                      ),
                      MediaQuery(
                        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale * heroScale)),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            formatAmount(net.abs(), cur),
                            style: AppTheme.displayLarge.copyWith(
                              color: Colors.white,
                              fontSize: 52,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(status, textAlign: TextAlign.center, style: const TextStyle(color: onStage, fontSize: 16)),
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        alignment: WrapAlignment.center,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF13256B)),
                              onPressed: () {
                                TvcHaptics.play(TvcHaptic.medium);
                                showAddExpenseSheet(context);
                              },
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Add expense', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                            ),
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 52),
                              side: const BorderSide(color: Color(0x99FFFFFF)),
                            ),
                            onPressed: () => ShellScreen.tabIndex.value = ShellScreen.friendsTab,
                            icon: const Icon(Icons.swap_horiz_rounded),
                            label: const Text('Settle up', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              if (friends.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 28, 24, 4),
                    child: SectionHeader(
                      title: 'People',
                      action: 'See all',
                      onAction: () => ShellScreen.tabIndex.value = ShellScreen.friendsTab,
                    ),
                  ),
                ),
                SliverList.builder(
                  itemCount: friends.take(5).length,
                  itemBuilder: (context, i) {
                    final fb = friends[i];
                    return MoneyRow.friend(
                      fb,
                      cur,
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SettleScreen(friendBalance: fb))),
                    );
                  },
                ),
              ],

              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 4),
                  child: SectionHeader(
                    title: 'Recent',
                    action: 'See all',
                    onAction: () => ShellScreen.tabIndex.value = ShellScreen.activityTab,
                  ),
                ),
              ),

              Builder(builder: (context) {
                final userId = provider.currentUser!.id;
                final recentItems = _mergeAndSort(provider.expenses, provider.settlements).take(5).toList();
                if (recentItems.isEmpty) {
                  return const SliverToBoxAdapter(
                    child: EmptyState(emoji: '🧾', title: 'No activity yet', subtitle: 'Tap Add expense to start'),
                  );
                }
                return SliverList.builder(
                  itemCount: recentItems.length,
                  itemBuilder: (context, i) {
                    final item = recentItems[i];
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.suBorder))),
                      child: item is Settlement
                          ? _SettlementRow(settlement: item, currentUserId: userId)
                          : ExpenseSlidable(
                              expense: item as Expense,
                              child: Container(
                                color: context.suBg,
                                child: _ExpenseRow(
                                  expense: item,
                                  userId: userId,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => ExpenseDetailScreen(expense: item)),
                                  ),
                                ),
                              ),
                            ),
                    );
                  },
                );
              }),

              const SliverToBoxAdapter(child: SizedBox(height: 24)),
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
        child: LedgerRow.expense(expense, share: share, groupName: expense.groupName),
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
      child: LedgerRow.settlement(settlement, isSender: isSender, title: isSender ? 'You paid $otherName' : '$otherName paid you'),
    );
  }
}
