import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../theme.dart';
import '../../providers/app_provider.dart';
import '../../models/models.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/expense_slidable.dart';
import '../../utils/currencies.dart';
import './expense/expense_detail_screen.dart';

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  int _tab = 0;

  List<Object> _mergeAndSort(
      List<Expense> expenses, List<Settlement> settlements) {
    final items = <Object>[...expenses, ...settlements];
    items.sort((a, b) {
      final da = a is Expense ? a.createdAt : (a as Settlement).date;
      final db = b is Expense ? b.createdAt : (b as Settlement).date;
      return db.compareTo(da);
    });
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();

    final List<Object> items;
    final bool isEmpty;

    switch (_tab) {
      case 1:
        items = provider.expenses.cast<Object>();
        isEmpty = provider.expenses.isEmpty;
      case 2:
        items = provider.settlements.cast<Object>();
        isEmpty = provider.settlements.isEmpty;
      default:
        items = _mergeAndSort(provider.expenses, provider.settlements);
        isEmpty = provider.expenses.isEmpty && provider.settlements.isEmpty;
    }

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
            if (isEmpty)
              SliverFillRemaining(
                child: EmptyState(
                  emoji: _tab == 2 ? '💸' : '📋',
                  title: _tab == 2 ? 'No payments yet' : 'No activity yet',
                  subtitle: _tab == 2
                      ? 'Settle a balance to see payments here'
                      : 'Add expenses to see them here',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, i) {
                      if (i >= items.length) return null;
                      final item = items[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: item is Settlement
                            ? _SettlementCard(
                                settlement: item,
                                currentUserId: provider.currentUser!.id,
                              )
                            : ExpenseSlidable(
                                expense: item as Expense,
                                child: _ActivityCard(
                                  expense: item,
                                  userId: provider.currentUser!.id,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          ExpenseDetailScreen(expense: item),
                                    ),
                                  ),
                                ),
                              ),
                      );
                    },
                    childCount: items.length,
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            DateTimeLead(expense.createdAt),
            const SizedBox(width: 10),
            ExpenseIcon(emoji: expense.emoji),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    expense.title,
                    style: AppTheme.bodyLarge.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (expense.groupName != null) ...[
                        GroupTag(label: expense.groupName!),
                        const SizedBox(width: 6),
                      ],
                      Flexible(
                        child: Text(
                          'Paid by $paidBy',
                          style: AppTheme.labelSmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          DateTimeLead(settlement.date),
          const SizedBox(width: 10),
          Container(
            width: 38,
            height: 38,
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
                  style: AppTheme.bodyLarge.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  'Marked as paid',
                  style: AppTheme.labelSmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            formatAmount(settlement.amount, context.watch<AppProvider>().defaultCurrency),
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
