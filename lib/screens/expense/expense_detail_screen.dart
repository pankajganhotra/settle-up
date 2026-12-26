import 'package:tvc_core/tvc_core.dart' show TvcFeedback;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../../theme.dart';
import '../../../providers/app_provider.dart';
import '../../../models/models.dart';
import '../../../utils/currencies.dart';
import '../../../widgets/common_widgets.dart';
import '../settle_screen.dart';

class ExpenseDetailScreen extends StatelessWidget {
  final Expense expense;
  const ExpenseDetailScreen({super.key, required this.expense});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final userId = provider.currentUser!.id;
    final myShare = expense.shareFor(userId);
    final consumers = expense.splits;
    final payers = expense.paidByShares;
    final perPerson =
        consumers.isEmpty ? 0.0 : expense.amount / consumers.length;
    final paidBy = 'Paid by ${expense.paidByLabel(
      currentUserId: userId,
      resolveName: (id) => provider.userById(id)?.name,
    )}';

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // ── App bar ──────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Icon(Icons.arrow_back_ios_new_rounded,
                          color: AppTheme.textSecondary, size: 20),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => _confirmDelete(context, provider),
                      child: Icon(Icons.delete_outline_rounded,
                          color: AppTheme.textMuted, size: 22),
                    ),
                  ],
                ),
              ),
            ),

            // ── Hero ─────────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                child: Column(
                  children: [
                    ExpenseIcon(emoji: expense.emoji, size: 56),
                    const SizedBox(height: 14),
                    Text(expense.title, style: AppTheme.headingLarge.copyWith(fontSize: 22)),
                    const SizedBox(height: 8),
                    Text(
                      formatAmount(expense.amount, expense.currency),
                      style: AppTheme.displayLarge.copyWith(
                        color: AppTheme.textPrimary, fontSize: 36,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$paidBy · ${DateFormat('MMMM d, y').format(expense.date)}',
                      style: AppTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),

            // ── Summary card ──────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                child: AppCard(
                  child: Column(
                    children: [
                      _DetailRow(
                        label: 'Your share',
                        value: AmountText(amount: myShare, fontSize: 16),
                      ),
                      const Divider(height: 20),
                      _DetailRow(
                        label: 'Per person',
                        value: Text(formatAmount(perPerson, expense.currency),
                            style: AppTheme.bodyLarge.copyWith(
                              fontSize: 16, fontWeight: FontWeight.w600,
                              color: AppTheme.textSecondary,
                            )),
                      ),
                      const Divider(height: 20),
                      _DetailRow(
                        label: 'Group',
                        value: expense.groupName != null
                            ? GroupTag(label: expense.groupName!)
                            : Text('—', style: AppTheme.bodyMedium),
                      ),
                      const Divider(height: 20),
                      _DetailRow(
                        label: 'Split type',
                        value: Text(
                          expense.splitType.name[0].toUpperCase() +
                              expense.splitType.name.substring(1),
                          style: AppTheme.bodyLarge.copyWith(
                            fontSize: 16, fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ── Split with ───────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                child: SectionHeader(title: 'Split with'),
              ),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  child: Column(
                    children: List.generate(consumers.length, (i) {
                      final split = consumers[i];
                      final user = provider.userById(split.userId);
                      final initials = user?.initials ??
                          split.userId.substring(0, 2).toUpperCase();
                      final name = user?.name ?? split.userId;
                      final isMe = split.userId == userId;

                      return Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Row(
                              children: [
                                UserAvatar(
                                    initials: initials,
                                    photoUrl: user?.photoUrl,
                                    size: 34),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    isMe ? 'You' : name,
                                    style: AppTheme.bodyLarge.copyWith(fontSize: 16),
                                  ),
                                ),
                                Text(
                                  formatAmount(split.amount, expense.currency),
                                  style: AppTheme.bodyMedium.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (i < consumers.length - 1)
                            const Divider(height: 1),
                        ],
                      );
                    }),
                  ),
                ),
              ),
            ),

            // ── Paid by (multi-payer only) ───────────────
            if (expense.isMultiPayer) ...[
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, 24, 20, 12),
                  child: SectionHeader(title: 'Paid by'),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: AppCard(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 4),
                    child: Column(
                      children: List.generate(payers.length, (i) {
                        final p = payers[i];
                        final user = provider.userById(p.userId);
                        final initials = user?.initials ??
                            p.userId.substring(0, 2).toUpperCase();
                        final isMe = p.userId == userId;
                        return Column(
                          children: [
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 12),
                              child: Row(
                                children: [
                                  UserAvatar(
                                      initials: initials,
                                      photoUrl: user?.photoUrl,
                                      size: 34),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      isMe
                                          ? 'You'
                                          : (user?.name ?? p.userId),
                                      style: AppTheme.bodyLarge
                                          .copyWith(fontSize: 16),
                                    ),
                                  ),
                                  Text(
                                    formatAmount(p.amount, expense.currency),
                                    style: AppTheme.bodyMedium.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.positive,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (i < payers.length - 1)
                              const Divider(height: 1),
                          ],
                        );
                      }),
                    ),
                  ),
                ),
              ),
            ],

            // ── Settle CTA ───────────────────────────────
            if (myShare < 0)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
                  child: PrimaryButton(
                    label: 'Settle this expense',
                    onTap: () {
                      // For multi-payer expenses, settle with the first payer
                      // (typically the one who created the expense).
                      final payerId = expense.paidByShares.first.userId;
                      final payer = provider.friendBalances
                          .where((fb) => fb.user.id == payerId)
                          .firstOrNull;
                      if (payer != null) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SettleScreen(friendBalance: payer),
                          ),
                        );
                      }
                    },
                  ),
                ),
              )
            else
              const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, AppProvider provider) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: Text('Delete expense?', style: AppTheme.headingMedium.copyWith(fontSize: 18)),
        content: Text('This cannot be undone.', style: AppTheme.bodyMedium),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel', style: AppTheme.bodyMedium),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Delete',
                style: AppTheme.bodyMedium.copyWith(color: AppTheme.negative)),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      try {
        await provider.firestoreService.softDeleteExpense(expense);
      } catch (e) {
        if (context.mounted) TvcFeedback.failed(context, e, action: 'delete the expense');
        return;
      }
      if (!context.mounted) return;
      TvcFeedback.done(context, 'Expense deleted', onUndo: () => provider.restoreExpense(expense));
      Navigator.pop(context);
    }
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final Widget value;
  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(label, style: AppTheme.bodyMedium),
        const Spacer(),
        value,
      ],
    );
  }
}
