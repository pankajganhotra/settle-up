import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../theme.dart';
import '../../providers/app_provider.dart';
import '../../models/models.dart';
import '../../widgets/common_widgets.dart';
import 'settle_screen.dart';
import './expense/expense_detail_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final user = provider.currentUser;

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: provider.refreshBalances,
          color: AppTheme.accent,
          backgroundColor: AppTheme.surface,
          child: CustomScrollView(
            slivers: [
              // ── Header ──────────────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Good morning,',
                                style: AppTheme.labelSmall.copyWith(fontSize: 12)),
                            const SizedBox(height: 3),
                            Text(user?.name.split(' ').first ?? 'Friend',
                                style: AppTheme.headingLarge),
                          ],
                        ),
                      ),
                      _NotifButton(onTap: () {}),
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
                        Text('NET BALANCE', style: AppTheme.sectionTitle),
                        const SizedBox(height: 12),
                        Text(
                          '${provider.netBalance > 0.005 ? '+' : provider.netBalance < -0.005 ? '-' : ''}\$${provider.netBalance.abs().toStringAsFixed(2)}',
                          style: AppTheme.displayLarge.copyWith(
                            color: provider.netBalance > 0.005
                                ? AppTheme.positive
                                : provider.netBalance < -0.005
                                    ? AppTheme.negative
                                    : AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _MiniBalanceTile(
                                label: 'OWED TO YOU',
                                amount: provider.totalOwedToMe,
                                color: AppTheme.positiveBg,
                                textColor: AppTheme.positive,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _MiniBalanceTile(
                                label: 'YOU OWE',
                                amount: provider.totalIOwe.abs(),
                                color: AppTheme.negativeBg,
                                textColor: AppTheme.negative,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // ── Settle up quick row ──────────────────────
              if (provider.friendBalances.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                    child: SectionHeader(title: 'Settle Up'),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 110,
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
                    onAction: () {},
                  ),
                ),
              ),

              if (provider.expenses.isEmpty)
                const SliverToBoxAdapter(
                  child: EmptyState(
                    emoji: '🧾',
                    title: 'No expenses yet',
                    subtitle: 'Tap + to add your first expense',
                  ),
                )
              else
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: AppCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      child: Column(
                        children: List.generate(
                          provider.expenses.take(5).length,
                          (i) {
                            final e = provider.expenses[i];
                            final userId = provider.currentUser!.id;
                            return Column(
                              children: [
                                _ExpenseRow(
                                  expense: e,
                                  userId: userId,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ExpenseDetailScreen(expense: e),
                                    ),
                                  ),
                                ),
                                if (i < provider.expenses.take(5).length - 1)
                                  const Divider(height: 1),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),

              const SliverToBoxAdapter(child: SizedBox(height: 100)),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Sub-widgets ───────────────────────────────────────────────

class _NotifButton extends StatelessWidget {
  final VoidCallback onTap;
  const _NotifButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppTheme.surface,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.notifications_none_rounded,
                color: AppTheme.textSecondary, size: 20),
          ),
          Positioned(
            top: 1,
            right: 1,
            child: Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: AppTheme.accent,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniBalanceTile extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;
  final Color textColor;

  const _MiniBalanceTile({
    required this.label,
    required this.amount,
    required this.color,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTheme.labelSmall.copyWith(fontSize: 10)),
          const SizedBox(height: 4),
          Text(
            '\$${amount.toStringAsFixed(2)}',
            style: TextStyle(
              color: textColor,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
        ],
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
        width: 120,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            UserAvatar(initials: friendBalance.user.initials, size: 32),
            const SizedBox(height: 8),
            Text(
              friendBalance.user.name.split(' ').first,
              style: AppTheme.bodyMedium.copyWith(fontSize: 12, color: AppTheme.textSecondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            AmountText(amount: friendBalance.balance, fontSize: 13),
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
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            ExpenseIcon(emoji: expense.emoji),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(expense.title,
                      style: AppTheme.bodyLarge.copyWith(
                        fontSize: 14, fontWeight: FontWeight.w500,
                      )),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (expense.groupName != null) ...[
                        GroupTag(label: expense.groupName!),
                        const SizedBox(width: 8),
                      ],
                      Text(
                        DateFormat('MMM d').format(expense.date),
                        style: AppTheme.labelSmall,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            AmountText(amount: share),
          ],
        ),
      ),
    );
  }
}
