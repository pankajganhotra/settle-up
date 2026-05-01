import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../theme.dart';
import '../../providers/app_provider.dart';
import '../../models/models.dart';
import '../../widgets/common_widgets.dart';
import './expense/expense_detail_screen.dart';

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: Text('Activity', style: AppTheme.headingLarge),
              ),
            ),

            // Segment
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: SegmentControl(
                  options: const ['All', 'Expenses', 'Payments'],
                  selected: _tab,
                  onSelect: (i) => setState(() => _tab = i),
                ),
              ),
            ),

            // List
            if (provider.expenses.isEmpty)
              const SliverFillRemaining(
                child: EmptyState(
                  emoji: '📋',
                  title: 'No activity yet',
                  subtitle: 'Add expenses to see them here',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, i) {
                      if (_tab == 2) {
                        // Payments tab — show settlements
                        final settlements = provider.settlements;
                        if (i >= settlements.length) return null;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _SettlementCard(
                            settlement: settlements[i],
                            currentUserId: provider.currentUser!.id,
                          ),
                        );
                      }
                      // Expenses tab
                      if (i >= provider.expenses.length) return null;
                      final e = provider.expenses[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _ActivityCard(
                          expense: e,
                          userId: provider.currentUser!.id,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ExpenseDetailScreen(expense: e),
                            ),
                          ),
                        ),
                      );
                    },
                    childCount: _tab == 2
                        ? provider.settlements.length
                        : provider.expenses.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Activity card ─────────────────────────────────────────────
class _ActivityCard extends StatelessWidget {
  final Expense expense;
  final String userId;
  final VoidCallback onTap;

  const _ActivityCard({
    required this.expense,
    required this.userId,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.read<AppProvider>();
    final share = expense.shareFor(userId);
    final paidBy = expense.paidByLabel(
      currentUserId: userId,
      resolveName: (id) => provider.userById(id)?.name,
    );
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(12),
        ),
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
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      if (expense.groupName != null) ...[
                        GroupTag(label: expense.groupName!),
                        const SizedBox(width: 8),
                      ],
                      Text(
                        'Paid by $paidBy',
                        style: AppTheme.labelSmall,
                      ),
                      const Spacer(),
                      Text(
                        DateFormat('MMM d').format(expense.date),
                        style: AppTheme.labelSmall,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            AmountText(amount: share, fontSize: 15),
          ],
        ),
      ),
    );
  }
}

// ── Settlement card ───────────────────────────────────────────
class _SettlementCard extends StatelessWidget {
  final Settlement settlement;
  final String currentUserId;

  const _SettlementCard({
    required this.settlement,
    required this.currentUserId,
  });

  @override
  Widget build(BuildContext context) {
    final isSender = settlement.fromUserId == currentUserId;
    final otherName = isSender
        ? (settlement.toUserName ?? 'someone')
        : (settlement.fromUserName ?? 'someone');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 38, height: 38,
            decoration: BoxDecoration(
              color: isSender ? AppTheme.negativeBg : AppTheme.positiveBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isSender ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
              color: isSender ? AppTheme.negative : AppTheme.positive,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isSender ? 'You paid $otherName' : '$otherName paid you',
                  style: AppTheme.bodyLarge.copyWith(
                    fontSize: 14, fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${settlement.method.label} · ${DateFormat('MMM d').format(settlement.date)}',
                  style: AppTheme.labelSmall,
                ),
              ],
            ),
          ),
          Text(
            '\$${settlement.amount.toStringAsFixed(2)}',
            style: TextStyle(
              color: isSender ? AppTheme.negative : AppTheme.positive,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
        ],
      ),
    );
  }
}
