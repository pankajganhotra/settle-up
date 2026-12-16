import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:provider/provider.dart';
import '../../../theme.dart';
import '../../../providers/app_provider.dart';
import '../../../models/models.dart';
import '../../../widgets/common_widgets.dart';
import '../../../widgets/currency_dropdown.dart';
import '../../../widgets/expense_slidable.dart';
import '../../../utils/currencies.dart';
import '../expense/add_expense_screen.dart';
import '../settle_screen.dart';
import '../expense/expense_detail_screen.dart';
import 'edit_group_screen.dart';

class GroupDetailScreen extends StatefulWidget {
  final Group group;
  const GroupDetailScreen({super.key, required this.group});

  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends State<GroupDetailScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fabCtrl;

  @override
  void initState() {
    super.initState();
    _fabCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    )..forward();
  }

  @override
  void dispose() {
    _fabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();

    final group = provider.groups.firstWhere(
      (g) => g.id == widget.group.id,
      orElse: () => widget.group,
    );

    final expenses = provider.expenses
        .where((e) => e.groupId == group.id)
        .toList(growable: false);

    final groupSettlements = provider.settlements
        .where((s) => s.groupId == group.id)
        .toList(growable: false);

    final groupActivity = <Object>[...expenses, ...groupSettlements]
      ..sort((a, b) {
        final da = a is Expense ? a.createdAt : (a as Settlement).date;
        final db = b is Expense ? b.createdAt : (b as Settlement).date;
        return db.compareTo(da);
      });

    final currentUserId = provider.currentUser!.id;
    final userBalance = provider.userNetBalanceInGroup(group.id);
    final debts = provider.simplifyGroupDebts(group.id);
    final settledPct = debts.isEmpty ? 1.0 : group.settledPercent;

    return Scaffold(
      backgroundColor: AppTheme.bg,
      floatingActionButton: ScaleTransition(
        scale: CurvedAnimation(parent: _fabCtrl, curve: Curves.easeOutBack),
        child: FloatingActionButton.extended(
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
      ),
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
                      child: const Icon(Icons.arrow_back_ios_new_rounded,
                          color: AppTheme.textSecondary, size: 20),
                    ),
                    const Spacer(),
                    // Currency chip
                    _CurrencyChip(group: group),
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTap: () => _showOptions(context, group, debts),
                      child: const Icon(Icons.more_horiz_rounded,
                          color: AppTheme.textSecondary, size: 24),
                    ),
                  ],
                ),
              ),
            ),

            // ── Hero ─────────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Column(
                  children: [
                    Container(
                      width: 60, height: 60,
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: AppTheme.paperShadow,
                      ),
                      alignment: Alignment.center,
                      child: Text(group.emoji,
                          style: const TextStyle(fontSize: 28)),
                    ),
                    const SizedBox(height: 10),
                    Text(group.name, style: AppTheme.headingLarge),
                    const SizedBox(height: 4),
                    Text(
                      '${group.memberCount} members · ${formatAmount(group.totalAmount, provider.defaultCurrency)} spent',
                      style: AppTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),

            // ── Your balance card ─────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: AppTheme.paperShadow,
                  ),
                  child: Column(
                    children: [
                      Text('YOUR BALANCE', style: AppTheme.sectionTitle),
                      const SizedBox(height: 8),
                      if (userBalance.abs() < 0.01)
                        Text('All settled up',
                            style: AppTheme.bodyMedium
                                .copyWith(color: AppTheme.textMuted))
                      else ...[
                        Text(
                          userBalance > 0 ? 'You are owed' : 'You owe',
                          style: AppTheme.labelSmall.copyWith(
                            color: userBalance > 0
                                ? AppTheme.positive
                                : AppTheme.negative,
                          ),
                        ),
                        const SizedBox(height: 4),
                        AmountText(
                          amount: userBalance,
                          fontSize: 32,
                          showSign: false,
                        ),
                      ],
                      const SizedBox(height: 12),
                      SettleProgressBar(value: settledPct),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('${(settledPct * 100).round()}% settled',
                              style: AppTheme.labelSmall),
                          Text(
                              '${formatAmount(group.settledAmount, provider.defaultCurrency)} of ${formatAmount(group.totalAmount, provider.defaultCurrency)}',
                              style: AppTheme.labelSmall),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ── Members ───────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
                child: SectionHeader(
                  title: 'Members',
                  action: 'Manage',
                  onAction: () => _showMembersSheet(context, group),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 70,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: group.memberIds.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                  itemBuilder: (context, i) {
                    final memberId = group.memberIds[i];
                    final user = provider.userById(memberId);
                    final initials = user?.initials ??
                        memberId.substring(0, 2).toUpperCase();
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
                                top: -4,
                                right: -4,
                                child: GhostBadge(fontSize: 14),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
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

            // ── Balances ──────────────────────────────────
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 10),
                child: SectionHeader(title: 'BALANCES'),
              ),
            ),

            if (debts.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: EmptyState(
                    emoji: '✅',
                    title: 'All settled up',
                    subtitle: 'No outstanding balances in this group',
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverToBoxAdapter(
                  child: AppCard(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 4),
                    child: Column(
                      children: List.generate(debts.length, (i) {
                        final debt = debts[i];
                        final debtor = provider.userById(debt.debtorId);
                        final creditor = provider.userById(debt.creditorId);
                        final debtorName = debt.debtorId == currentUserId
                            ? 'You'
                            : (debtor?.name.split(' ').first ?? '…');
                        final creditorName = debt.creditorId == currentUserId
                            ? 'you'
                            : (creditor?.name.split(' ').first ?? '…');
                        final isCurrentUserInvolved =
                            debt.debtorId == currentUserId ||
                                debt.creditorId == currentUserId;

                        FriendBalance? settleFb;
                        Participant? thirdPartyFrom, thirdPartyTo;
                        if (debt.debtorId == currentUserId && creditor != null) {
                          settleFb = FriendBalance(
                              user: creditor, balance: -debt.amount);
                        } else if (debt.creditorId == currentUserId &&
                            debtor != null) {
                          settleFb = FriendBalance(
                              user: debtor, balance: debt.amount);
                        } else if (debtor != null && creditor != null) {
                          thirdPartyFrom = debtor;
                          thirdPartyTo = creditor;
                        }

                        final buttonLabel = debt.debtorId == currentUserId
                            ? 'Settle'
                            : 'Record';

                        void openSettle() {
                          if (settleFb != null) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => SettleScreen(
                                  friendBalance: settleFb,
                                  groupId: group.id,
                                ),
                              ),
                            );
                          } else if (thirdPartyFrom != null &&
                              thirdPartyTo != null) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => SettleScreen(
                                  fromUser: thirdPartyFrom,
                                  toUser: thirdPartyTo,
                                  debtAmount: debt.amount,
                                  groupId: group.id,
                                ),
                              ),
                            );
                          }
                        }

                        return Column(
                          children: [
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 10),
                              child: Row(
                                children: [
                                  UserAvatar(
                                    initials: debtor?.initials ??
                                        debt.debtorId
                                            .substring(0, 2)
                                            .toUpperCase(),
                                    photoUrl: debtor?.photoUrl,
                                    size: 32,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: RichText(
                                      text: TextSpan(
                                        style: AppTheme.bodyLarge
                                            .copyWith(fontSize: 14),
                                        children: [
                                          TextSpan(
                                            text: debtorName,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w600),
                                          ),
                                          const TextSpan(text: ' owes '),
                                          TextSpan(
                                            text: creditorName,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w600),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    formatAmount(debt.amount, provider.defaultCurrency),
                                    style: TextStyle(
                                      color: isCurrentUserInvolved
                                          ? (debt.debtorId == currentUserId
                                              ? AppTheme.negative
                                              : AppTheme.positive)
                                          : AppTheme.textSecondary,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  GestureDetector(
                                    onTap: openSettle,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppTheme.accent
                                            .withValues(alpha: 0.12),
                                        borderRadius:
                                            BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        buttonLabel,
                                        style: AppTheme.labelSmall.copyWith(
                                          color: AppTheme.textPrimary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (i < debts.length - 1) const Divider(height: 1),
                          ],
                        );
                      }),
                    ),
                  ),
                ),
              ),

            // ── Activity ──────────────────────────────────
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 10),
                child: SectionHeader(title: 'Activity'),
              ),
            ),

            if (groupActivity.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: EmptyState(
                    emoji: '🧾',
                    title: 'No activity',
                    subtitle: 'Add the first expense for this group',
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverToBoxAdapter(
                  child: AppCard(
                    padding: EdgeInsets.zero,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Column(
                        children: List.generate(groupActivity.length, (i) {
                          final item = groupActivity[i];
                          Widget row;
                          if (item is Settlement) {
                            row = _buildSettlementRow(
                              context,
                              item,
                              currentUserId,
                              group,
                              isLast: i == groupActivity.length - 1,
                            );
                          } else {
                            final e = item as Expense;
                            row = _buildExpenseRow(
                              context,
                              e,
                              currentUserId,
                              isLast: i == groupActivity.length - 1,
                            );
                          }
                          return row;
                        }),
                      ),
                    ),
                  ),
                ),
              ),

            const SliverToBoxAdapter(child: SizedBox(height: 120)),
          ],
        ),
      ),
    );
  }

  Widget _buildSettlementRow(
    BuildContext context,
    Settlement item,
    String currentUserId,
    Group group, {
    required bool isLast,
  }) {
    final isSender = item.fromUserId == currentUserId;
    final fromName = item.fromUserName ?? 'someone';
    final toName = item.toUserName ?? 'someone';
    final isParticipant =
        item.fromUserId == currentUserId || item.toUserId == currentUserId;

    final inner = Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          DateTimeLead(item.date),
          const SizedBox(width: 10),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: isSender ? AppTheme.negativeBg : AppTheme.positiveBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isSender
                  ? Icons.arrow_upward_rounded
                  : Icons.arrow_downward_rounded,
              color: isSender ? AppTheme.negative : AppTheme.positive,
              size: 17,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$fromName → $toName',
                  style: AppTheme.bodyLarge.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text('Marked as paid', style: AppTheme.labelSmall),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatAmount(item.amount, context.read<AppProvider>().defaultCurrency),
            style: TextStyle(
              color: isSender ? AppTheme.negative : AppTheme.positive,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
        ],
      ),
    );

    return Column(
      children: [
        if (isParticipant)
          Slidable(
            key: ValueKey(item.id),
            endActionPane: ActionPane(
              motion: const DrawerMotion(),
              extentRatio: 0.22,
              children: [
                SlidableAction(
                  onPressed: (_) => _deleteSettlement(context, item),
                  backgroundColor: AppTheme.negative.withValues(alpha: 0.15),
                  foregroundColor: AppTheme.negative,
                  icon: Icons.delete_outline_rounded,
                  label: 'Void',
                  borderRadius: BorderRadius.zero,
                ),
              ],
            ),
            child: inner,
          )
        else
          inner,
        if (!isLast)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: Divider(height: 1),
          ),
      ],
    );
  }

  Widget _buildExpenseRow(
    BuildContext context,
    Expense e,
    String currentUserId, {
    required bool isLast,
  }) {
    final row = GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ExpenseDetailScreen(expense: e),
        ),
      ),
      behavior: HitTestBehavior.opaque,
      child: Container(
        color: AppTheme.surface,
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            DateTimeLead(e.createdAt),
            const SizedBox(width: 10),
            ExpenseIcon(emoji: e.emoji),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    e.title,
                    style: AppTheme.bodyLarge.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Paid by ${e.paidByLabel(
                      currentUserId: currentUserId,
                      resolveName: (id) =>
                          context.read<AppProvider>().userById(id)?.name,
                    )}',
                    style: AppTheme.labelSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            AmountText(amount: e.shareFor(currentUserId)),
          ],
        ),
      ),
    );

    return Column(
      children: [
        ExpenseSlidable(expense: e, child: row),
        if (!isLast)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: Divider(height: 1),
          ),
      ],
    );
  }

  Future<void> _deleteSettlement(
      BuildContext context, Settlement settlement) async {
    HapticFeedback.mediumImpact();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: Text('Void settlement?', style: AppTheme.headingMedium),
        content: Text(
          'This will reverse the ${formatAmount(settlement.amount, context.read<AppProvider>().defaultCurrency)} payment record and reopen the balance.',
          style: AppTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel',
                style: AppTheme.bodyMedium
                    .copyWith(color: AppTheme.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Void',
                style: AppTheme.bodyMedium.copyWith(color: AppTheme.negative)),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await context.read<AppProvider>().deleteSettlement(settlement);
    }
  }

  void _showOptions(BuildContext context, Group group, List<GroupDebt> debts) {
    final provider = context.read<AppProvider>();
    final me = provider.currentUser?.id;
    final isMember = me != null && group.memberIds.contains(me);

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
            if (isMember) ...[
              const Divider(height: 20),
              _OptionTile(
                icon: Icons.delete_outline_rounded,
                label: debts.isEmpty
                    ? 'Delete group'
                    : 'Delete group (settle balances first)',
                color: debts.isEmpty
                    ? AppTheme.negative
                    : AppTheme.textMuted,
                onTap: () {
                  Navigator.pop(sheetContext);
                  if (debts.isNotEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Settle all balances before deleting.')),
                    );
                    return;
                  }
                  _deleteGroup(context, group);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _deleteGroup(BuildContext context, Group group) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: Text('Delete group?', style: AppTheme.headingMedium),
        content: Text(
          'This will permanently delete "${group.name}" and all its expenses.',
          style: AppTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel',
                style: AppTheme.bodyMedium
                    .copyWith(color: AppTheme.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Delete',
                style: AppTheme.bodyMedium.copyWith(color: AppTheme.negative)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!context.mounted) return;
    try {
      await context.read<AppProvider>().firestoreService.deleteGroup(group.id);
      if (context.mounted) Navigator.pop(context);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete: $e')),
      );
    }
  }

  Future<void> _showMembersSheet(BuildContext context, Group g) async {
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return Consumer<AppProvider>(
          builder: (sheetContext, provider, _) {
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
                    final initials =
                        user?.initials ?? uid.substring(0, 2).toUpperCase();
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
                                  top: -3,
                                  right: -3,
                                  child: GhostBadge(fontSize: 14),
                                ),
                            ],
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isSelf ? 'You' : (user?.name ?? uid),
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
      await provider.firestoreService.groups
          .addMemberToGroup(group.id, picked.id);
      await provider.refreshBalances();
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to add: $e')),
      );
    }
  }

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

// ── Currency chip in the app bar ──────────────────────────────
class _CurrencyChip extends StatelessWidget {
  final Group group;
  const _CurrencyChip({required this.group});

  @override
  Widget build(BuildContext context) {
    return CurrencyDropdown(
      value: group.defaultCurrency,
      onChanged: (code) async {
        await context.read<AppProvider>().firestoreService.groups
            .updateGroup(group.id, defaultCurrency: code);
      },
    );
  }
}

class _OptionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  final VoidCallback onTap;

  const _OptionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppTheme.textSecondary;
    return ListTile(
      leading: Icon(icon, color: c, size: 22),
      title: Text(label, style: AppTheme.bodyLarge.copyWith(color: c)),
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
    );
  }
}
