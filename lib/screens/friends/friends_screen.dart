import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../theme.dart';
import '../../../providers/app_provider.dart';
import '../../../models/models.dart';
import '../../../widgets/common_widgets.dart';
import '../../../utils/currencies.dart';
import '../settle_screen.dart';

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    // Source = non-zero balances ∪ ghosts I created. Ghosts I created with a
    // zero balance are surfaced in their own section so newly-invited
    // placeholders don't disappear until they share an expense.
    final all = provider.friends;

    final filtered = switch (_filter) {
      'Owed to you' => all.where((f) => f.owesYou).toList(),
      'You owe'     => all.where((f) => !f.owesYou && !f.isSettled).toList(),
      'Settled'     => all.where((f) => f.isSettled).toList(),
      _             => all,
    };

    final realFriends =
        filtered.where((f) => !f.user.isGhost).toList(growable: false);
    final ghostFriends =
        filtered.where((f) => f.user.isGhost).toList(growable: false);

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
                    Text('Friends', style: AppTheme.headingLarge),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => _showAddFriend(context),
                      child: Container(
                        width: 34, height: 34,
                        decoration: BoxDecoration(
                          color: AppTheme.surface, shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.person_add_outlined,
                            color: AppTheme.textSecondary, size: 18),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Filter chips
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(left: 20, bottom: 18),
                child: FilterChipRow(
                  options: const ['All', 'Owed to you', 'You owe', 'Settled'],
                  selected: _filter,
                  onSelect: (v) => setState(() => _filter = v),
                ),
              ),
            ),

            if (filtered.isEmpty)
              const SliverFillRemaining(
                child: EmptyState(
                  emoji: '🤝',
                  title: 'No friends yet',
                  subtitle: 'Add friends to start splitting expenses',
                ),
              )
            else ...[
              if (realFriends.isNotEmpty) ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  sliver: const SliverToBoxAdapter(
                    child: SectionHeader(title: 'Friends'),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                      20, 0, 20, ghostFriends.isEmpty ? 100 : 24),
                  sliver: SliverToBoxAdapter(
                    child: AppCard(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      child: Column(
                        children: List.generate(realFriends.length, (i) {
                          final fb = realFriends[i];
                          return Column(
                            children: [
                              _FriendRow(
                                friendBalance: fb,
                                onTap: () => _showFriendDetail(context, fb),
                              ),
                              if (i < realFriends.length - 1)
                                const Divider(height: 1),
                            ],
                          );
                        }),
                      ),
                    ),
                  ),
                ),
              ],
              if (ghostFriends.isNotEmpty) ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  sliver: const SliverToBoxAdapter(
                    child: SectionHeader(title: 'Ghosts'),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
                  sliver: SliverToBoxAdapter(
                    child: AppCard(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      child: Column(
                        children: List.generate(ghostFriends.length, (i) {
                          final fb = ghostFriends[i];
                          return Column(
                            children: [
                              _GhostFriendRow(
                                friendBalance: fb,
                                onTap: () => _showFriendDetail(context, fb),
                              ),
                              if (i < ghostFriends.length - 1)
                                const Divider(height: 1),
                            ],
                          );
                        }),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _showAddFriend(BuildContext context) async {
    final provider = context.read<AppProvider>();
    final knownIds = provider.friends.map((f) => f.user.id).toSet();
    if (provider.currentUser != null) knownIds.add(provider.currentUser!.id);
    final picked = await showMemberPicker(
      context,
      excludeUids: knownIds,
      title: 'Add friend',
    );
    if (picked == null || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          picked.isGhost
              ? '${picked.name} added as a placeholder. Split an expense to track balances.'
              : '${picked.name} found. Split an expense to track balances.',
          style: AppTheme.bodyMedium,
        ),
        backgroundColor: AppTheme.surface,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _showFriendDetail(BuildContext context, FriendBalance fb) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _FriendDetailSheet(friendBalance: fb),
    );
  }
}

// ── Friend row ────────────────────────────────────────────────
class _FriendRow extends StatelessWidget {
  final FriendBalance friendBalance;
  final VoidCallback onTap;

  const _FriendRow({required this.friendBalance, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final fb = friendBalance;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            UserAvatar(initials: fb.user.initials, photoUrl: fb.user.photoUrl, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(fb.user.name,
                        style: AppTheme.bodyLarge.copyWith(
                          fontSize: 14, fontWeight: FontWeight.w500,
                        ),
                        overflow: TextOverflow.ellipsis),
                  ),
                  if (fb.user.isGhost) ...[
                    const SizedBox(width: 8),
                    const GhostBadge(),
                  ],
                ],
              ),
            ),
            if (!fb.isSettled) ...[
              BalanceBadge(balance: fb.balance),
              const SizedBox(width: 8),
              AmountText(amount: fb.balance.abs(), fontSize: 14, showSign: false),
            ] else
              BalanceBadge(balance: 0),
          ],
        ),
      ),
    );
  }
}

// ── Ghost friend row ──────────────────────────────────────────
/// Variant of [_FriendRow] for ghost (placeholder) friends. Shows a small
/// "Invite" affordance instead of a balance badge so the user is nudged
/// to convert the placeholder into a real signed-up friend.
class _GhostFriendRow extends StatelessWidget {
  final FriendBalance friendBalance;
  final VoidCallback onTap;

  const _GhostFriendRow({required this.friendBalance, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final fb = friendBalance;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            UserAvatar(
                initials: fb.user.initials,
                photoUrl: fb.user.photoUrl,
                size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(fb.user.name,
                            style: AppTheme.bodyLarge.copyWith(
                                fontSize: 14, fontWeight: FontWeight.w500),
                            overflow: TextOverflow.ellipsis),
                      ),
                      const SizedBox(width: 8),
                      const GhostBadge(),
                    ],
                  ),
                  if (!fb.isSettled) ...[
                    const SizedBox(height: 2),
                    Text(
                      fb.owesYou
                          ? 'Owes you ${formatAmount(fb.balance.abs(), context.read<AppProvider>().defaultCurrency)}'
                          : 'You owe ${formatAmount(fb.balance.abs(), context.read<AppProvider>().defaultCurrency)}',
                      style: AppTheme.labelSmall,
                    ),
                  ],
                ],
              ),
            ),
            Text(
              'Invite',
              style: AppTheme.bodyMedium.copyWith(
                color: AppTheme.accent,
                fontWeight: FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Friend detail sheet ───────────────────────────────────────
class _FriendDetailSheet extends StatelessWidget {
  final FriendBalance friendBalance;
  const _FriendDetailSheet({required this.friendBalance});

  @override
  Widget build(BuildContext context) {
    final fb = friendBalance;
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF181818),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              width: 36, height: 4,
              decoration: BoxDecoration(
                color: AppTheme.border, borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 24),

          UserAvatar(initials: fb.user.initials, photoUrl: fb.user.photoUrl, size: 56),
          const SizedBox(height: 12),
          Text(fb.user.name, style: AppTheme.headingMedium),
          const SizedBox(height: 4),
          Text(fb.user.email, style: AppTheme.bodyMedium),
          const SizedBox(height: 20),

          // Balance
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fb.isSettled
                            ? 'All settled up'
                            : fb.owesYou
                                ? '${fb.user.name.split(' ').first} owes you'
                                : 'You owe ${fb.user.name.split(' ').first}',
                        style: AppTheme.bodyMedium,
                      ),
                      const SizedBox(height: 4),
                      AmountText(amount: fb.balance, fontSize: 24),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          if (!fb.isSettled)
            PrimaryButton(
              label: fb.owesYou ? 'Record payment' : 'Settle up',
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => SettleScreen(friendBalance: fb)),
                );
              },
            ),
        ],
      ),
    );
  }
}

