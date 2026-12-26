import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tvc_core/tvc_core.dart';
import 'package:settle_up/utils/currencies.dart';
import '../../../theme.dart';
import '../../../providers/app_provider.dart';
import '../../../models/models.dart';
import '../../../widgets/common_widgets.dart';
import 'group_detail_screen.dart';

class GroupsScreen extends StatelessWidget {
  const GroupsScreen({super.key});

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
                child: Row(
                  children: [
                    Text('Groups', style: AppTheme.headingLarge),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => _showCreateGroup(context),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppTheme.surface,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.add,
                            color: AppTheme.textSecondary, size: 18),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (provider.groups.isEmpty)
              const SliverFillRemaining(
                child: EmptyState(
                  emoji: '👥',
                  title: 'No groups yet',
                  subtitle:
                      'Create a group for trips, apartments, or anything else',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, i) {
                      final group = provider.groups[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _GroupCard(
                          group: group,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => GroupDetailScreen(group: group),
                            ),
                          ),
                        ),
                      );
                    },
                    childCount: provider.groups.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showCreateGroup(BuildContext context) => showCreateGroupSheet(context);
}

void showCreateGroupSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _CreateGroupSheet(),
  );
}

// ── Group card ────────────────────────────────────────────────
class _GroupCard extends StatelessWidget {
  final Group group;
  final VoidCallback onTap;

  const _GroupCard({required this.group, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final userBalance = provider.userNetBalanceInGroup(group.id);
    final isSettled = userBalance.abs() < 0.01;
    final debts = provider.simplifyGroupDebts(group.id);
    final settledPct = debts.isEmpty ? 1.0 : group.settledPercent;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Row(
              children: [
                // Group icon
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceAlt,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child:
                      Text(group.emoji, style: const TextStyle(fontSize: 22)),
                ),
                const SizedBox(width: 12),

                // Name + members
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(group.name,
                          style: AppTheme.bodyLarge
                              .copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 3),
                      Text('${group.memberCount} members',
                          style: AppTheme.labelSmall),
                    ],
                  ),
                ),

                // User-specific balance (not group total)
                if (isSettled)
                  Text('Settled up',
                      style: AppTheme.labelSmall
                          .copyWith(color: AppTheme.textMuted))
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        userBalance > 0 ? 'You are owed' : 'You owe',
                        style: AppTheme.labelSmall.copyWith(
                          color: userBalance > 0
                              ? AppTheme.positive
                              : AppTheme.negative,
                        ),
                      ),
                      const SizedBox(height: 2),
                      // Pass signed value so AmountText colors correctly:
                      // positive (owed to you) → green; negative (you owe) → red
                      AmountText(
                          amount: userBalance, fontSize: 16, showSign: false),
                    ],
                  ),
              ],
            ),

            const SizedBox(height: 14),

            // Progress bar: debt-aware (same logic as group detail)
            SettleProgressBar(value: settledPct),
            const SizedBox(height: 6),
            Row(
              children: [
                Text('Settled ${(settledPct * 100).round()}%',
                    style: AppTheme.labelSmall),
                const Spacer(),
                Text(
                    '${formatAmount(group.settledPercent * group.totalAmount, provider.defaultCurrency)} of ${formatAmount(group.totalAmount, provider.defaultCurrency)}',
                    style: AppTheme.labelSmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Create group sheet ────────────────────────────────────────
class _CreateGroupSheet extends StatefulWidget {
  const _CreateGroupSheet();

  @override
  State<_CreateGroupSheet> createState() => _CreateGroupSheetState();
}

class _CreateGroupSheetState extends State<_CreateGroupSheet> {
  final _nameCtrl = TextEditingController();
  final _nameFocus = FocusNode();
  String? _nameError;
  String _emoji = '👥';
  bool _loading = false;

  static const _emojis = [
    '👥',
    '✈️',
    '🏠',
    '🚗',
    '🍜',
    '🎉',
    '⛺',
    '🏖️',
    '🎓',
    '💼'
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_nameCtrl.text.trim().isEmpty) {
      setState(() => _nameError = 'Give the group a name, like Tokyo Trip');
      _nameFocus.requestFocus();
      return;
    }
    setState(() => _loading = true);
    final provider = context.read<AppProvider>();
    final g = await provider.createGroup(
      name: _nameCtrl.text.trim(),
      emoji: _emoji,
      memberIds: [],
    );
    if (!mounted) return;
    if (g == null) {
      provider.clearError();
      setState(() => _loading = false);
      TvcFeedback.failed(context, null, action: 'create the group');
      return;
    }
    TvcFeedback.done(context, 'Group created');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 36,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Handle
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 20),

          Text('New Group', style: AppTheme.headingMedium),
          const SizedBox(height: 20),

          // Emoji picker
          Text('ICON', style: AppTheme.sectionTitle),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _emojis.map((e) {
              final sel = e == _emoji;
              return GestureDetector(
                onTap: () => setState(() => _emoji = e),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: sel
                        ? AppTheme.accent.withValues(alpha: 0.15)
                        : AppTheme.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: sel ? AppTheme.accent : Colors.transparent,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(e, style: const TextStyle(fontSize: 20)),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 20),
          Text('NAME', style: AppTheme.sectionTitle),
          const SizedBox(height: 10),
          AppTextField(
            hint: 'e.g. Tokyo Trip',
            controller: _nameCtrl,
            focusNode: _nameFocus,
            errorText: _nameError,
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
          ),
          const SizedBox(height: 24),

          PrimaryButton(
              label: 'Create Group', onTap: _create, loading: _loading),
        ],
      ),
    );
  }
}
