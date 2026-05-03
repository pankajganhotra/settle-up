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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AddExpenseScreen(preselectedGroup: group),
          ),
        ),
        backgroundColor: AppTheme.accent,
        foregroundColor: const Color(0xFF111111),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add expense'),
      ),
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
                      action: 'Manage',
                      onAction: () => _showMembersSheet(context, group),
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
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(20, 24, 20, 12),
                    // FAB handles add; section header is title-only.
                    child: SectionHeader(title: 'Expenses'),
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
              icon: Icons.group_outlined,
              label: 'Manage members',
              onTap: () {
                Navigator.pop(sheetContext);
                _showMembersSheet(context, group);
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

  /// Manage-members sheet: lists each member with a contextual action
  /// (owner removes others; non-owners can leave; owner sees nothing for self).
  /// Adding a new member reuses the existing picker (real-by-phone or ghost).
  Future<void> _showMembersSheet(BuildContext context, Group g) async {
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return Consumer<AppProvider>(
          builder: (sheetContext, provider, _) {
            // Re-resolve the live group on every rebuild so the sheet reflects
            // adds/removes without reopening.
            final live = provider.groups
                .firstWhere((x) => x.id == g.id, orElse: () => g);
            final me = provider.currentUser?.id;
            final isOwner = me != null && me == live.createdBy;

            return BottomSheetScaffold(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Members of ${live.name}',
                      style: AppTheme.headingMedium),
                  const SizedBox(height: 16),
                  ...live.memberIds.map((uid) {
                    final user = provider.userById(uid);
                    final initials = user?.initials ??
                        uid.substring(0, 2).toUpperCase();
                    final isSelf = uid == me;
                    final isOwnerRow = uid == live.createdBy;

                    String? actionLabel;
                    if (isSelf && !isOwner) {
                      actionLabel = 'Leave';
                    } else if (isOwner && !isSelf) {
                      actionLabel = 'Remove';
                    }

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              UserAvatar(
                                  initials: initials,
                                  photoUrl: user?.photoUrl,
                                  size: 36),
                              if (user?.isGhost == true)
                                const Positioned(
                                  bottom: -3,
                                  right: -3,
                                  child: GhostBadge(fontSize: 8),
                                ),
                            ],
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isSelf
                                      ? 'You'
                                      : (user?.name ?? uid),
                                  style: AppTheme.bodyLarge
                                      .copyWith(fontSize: 14),
                                ),
                                if (isOwnerRow)
                                  Text('Owner', style: AppTheme.labelSmall),
                              ],
                            ),
                          ),
                          if (actionLabel != null)
                            TextButton(
                              onPressed: () => _removeMember(
                                  sheetContext, live, uid,
                                  isSelf: isSelf),
                              style: TextButton.styleFrom(
                                foregroundColor: AppTheme.negative,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10),
                                minimumSize: const Size(0, 32),
                                tapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text(actionLabel),
                            ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 16),
                  TextButton.icon(
                    onPressed: () => _addMember(sheetContext, live),
                    icon: const Icon(Icons.person_add_outlined,
                        size: 18, color: AppTheme.accent),
                    label: Text('Add member',
                        style: AppTheme.bodyMedium
                            .copyWith(color: AppTheme.accent)),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      alignment: Alignment.centerLeft,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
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

  /// Confirm + remove. When [isSelf] the action is framed as "Leave"; when
  /// removing someone else, blocks if the user has a non-zero net balance with
  /// them (per provider.balances) so accidental removals can't strand debt.
  Future<void> _removeMember(
    BuildContext context,
    Group group,
    String uid, {
    required bool isSelf,
  }) async {
    final provider = context.read<AppProvider>();

    if (!isSelf) {
      final bal = provider.balances[uid] ?? 0;
      if (bal.abs() > 0.01) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Settle their balance first.')),
        );
        return;
      }
    }

    final name = isSelf
        ? 'yourself'
        : (provider.userById(uid)?.name ?? 'this member');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(isSelf ? 'Leave group?' : 'Remove member?'),
        content: Text(isSelf
            ? 'You will no longer see this group or its expenses.'
            : 'Remove $name from ${group.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.negative),
            child: Text(isSelf ? 'Leave' : 'Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!context.mounted) return;

    try {
      await provider.firestoreService.groups
          .removeMemberFromGroup(group.id, uid);
      await provider.refreshBalances();
      if (isSelf && context.mounted) {
        // Self left — close the sheet AND pop back out of the group screen.
        Navigator.pop(context); // sheet
        Navigator.pop(context); // group detail
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to remove: $e')),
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
