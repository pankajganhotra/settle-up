import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../../theme.dart';
import '../../../providers/app_provider.dart';
import '../../../models/models.dart';
import '../../../widgets/common_widgets.dart';
import '../expense/add_expense_screen.dart';
import '../settle_screen.dart';
import '../expense/expense_detail_screen.dart';
import 'edit_group_screen.dart';

class GroupDetailScreen extends StatelessWidget {
  final Group group;
  const GroupDetailScreen({super.key, required this.group});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    // Filter the provider's already-subscribed expense list by group rather
    // than opening a separate `expensesForGroup` stream — avoids a redundant
    // Firestore subscription and the rules-vs-query mismatch that an
    // unfiltered group query would hit (read rule requires the requester's
    // uid in `participantIds`).
    final expenses = provider.expenses
        .where((e) => e.groupId == group.id)
        .toList(growable: false);

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: Builder(
          builder: (context) {
            return CustomScrollView(
              slivers: [
                // ── App bar ──────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: const Icon(Icons.arrow_back_ios_new_rounded,
                              color: AppTheme.textSecondary, size: 20),
                        ),
                        const Spacer(),
                        GestureDetector(
                          onTap: () => _showOptions(context),
                          child: const Icon(Icons.more_horiz_rounded,
                              color: AppTheme.textSecondary, size: 24),
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Hero ─────────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                    child: Column(
                      children: [
                        Container(
                          width: 64, height: 64,
                          decoration: BoxDecoration(
                            color: AppTheme.surface,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          alignment: Alignment.center,
                          child: Text(group.emoji,
                              style: const TextStyle(fontSize: 30)),
                        ),
                        const SizedBox(height: 12),
                        Text(group.name, style: AppTheme.headingLarge),
                        const SizedBox(height: 4),
                        Text(
                          '${group.memberCount} members · \$${group.totalAmount.toStringAsFixed(0)} spent',
                          style: AppTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Balance summary ───────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                    child: SettleCard(
                      child: Column(
                        children: [
                          Text('YOUR BALANCE', style: AppTheme.sectionTitle),
                          const SizedBox(height: 8),
                          AmountText(
                            amount: group.totalAmount - group.settledAmount,
                            fontSize: 32,
                          ),
                          const SizedBox(height: 14),
                          SettleProgressBar(value: group.settledPercent),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('${(group.settledPercent * 100).round()}% settled',
                                  style: AppTheme.labelSmall),
                              Text('\$${group.settledAmount.toStringAsFixed(0)} of \$${group.totalAmount.toStringAsFixed(0)}',
                                  style: AppTheme.labelSmall),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // ── Members ───────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                    child: SectionHeader(
                      title: 'Members',
                      action: 'Add',
                      onAction: () => _addMember(context, group),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 72,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      itemCount: group.memberIds.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 14),
                      itemBuilder: (context, i) {
                        final memberId = group.memberIds[i];
                        final user = provider.userById(memberId);
                        final initials = user?.initials ?? memberId.substring(0, 2).toUpperCase();
                        return Column(
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                UserAvatar(
                                  initials: initials,
                                  photoUrl: user?.photoUrl,
                                  size: 40,
                                ),
                                if (user?.isGhost == true)
                                  const Positioned(
                                    bottom: -4,
                                    right: -4,
                                    child: GhostBadge(fontSize: 8),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              user?.name.split(' ').first ?? '...',
                              style: AppTheme.labelSmall,
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),

                // ── Expenses ──────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                    child: SectionHeader(
                      title: 'Expenses',
                      action: '+ Add',
                      onAction: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AddExpenseScreen(preselectedGroup: group),
                        ),
                      ),
                    ),
                  ),
                ),

                if (expenses.isEmpty)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: EmptyState(
                        emoji: '🧾',
                        title: 'No expenses',
                        subtitle: 'Add the first expense for this group',
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    sliver: SliverToBoxAdapter(
                      child: AppCard(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                        child: Column(
                          children: List.generate(expenses.length, (i) {
                            final e = expenses[i];
                            final userId = provider.currentUser!.id;
                            return Column(
                              children: [
                                GestureDetector(
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ExpenseDetailScreen(expense: e),
                                    ),
                                  ),
                                  behavior: HitTestBehavior.opaque,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 13),
                                    child: Row(
                                      children: [
                                        ExpenseIcon(emoji: e.emoji),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(e.title,
                                                  style: AppTheme.bodyLarge.copyWith(
                                                    fontSize: 14, fontWeight: FontWeight.w500,
                                                  )),
                                              const SizedBox(height: 3),
                                              Text(
                                                'Paid by ${e.paidByLabel(
                                                  currentUserId: userId,
                                                  resolveName: (id) =>
                                                      provider.userById(id)?.name,
                                                )} · ${DateFormat('MMM d').format(e.date)}',
                                                style: AppTheme.labelSmall,
                                              ),
                                            ],
                                          ),
                                        ),
                                        AmountText(amount: e.shareFor(userId)),
                                      ],
                                    ),
                                  ),
                                ),
                                if (i < expenses.length - 1) const Divider(height: 1),
                              ],
                            );
                          }),
                        ),
                      ),
                    ),
                  ),

                // ── Settle button ─────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
                    child: PrimaryButton(
                      label: 'Settle Up Group',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SettleScreen(groupId: group.id),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _showOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => BottomSheetScaffold(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _OptionTile(
              icon: Icons.person_add_outlined,
              label: 'Add member',
              onTap: () {
                Navigator.pop(sheetContext);
                _addMember(context, group);
              },
            ),
            _OptionTile(
              icon: Icons.edit_outlined,
              label: 'Edit group',
              onTap: () {
                Navigator.pop(sheetContext);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => EditGroupScreen(group: group),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addMember(BuildContext context, Group group) async {
    final picked = await showMemberPicker(
      context,
      excludeUids: group.memberIds.toSet(),
      title: 'Add to ${group.name}',
    );
    if (picked == null) return;
    if (!context.mounted) return;
    final provider = context.read<AppProvider>();
    try {
      await provider.firestoreService.groups.addMemberToGroup(group.id, picked.id);
      await provider.refreshBalances();
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to add: $e')),
      );
    }
  }
}

class _OptionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _OptionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: AppTheme.textSecondary, size: 22),
      title: Text(label, style: AppTheme.bodyLarge.copyWith(color: AppTheme.textSecondary)),
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
    );
  }
}
