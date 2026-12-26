import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tvc_core/tvc_core.dart';
import '../../theme.dart';
import '../../models/models.dart';
import '../../providers/app_provider.dart';
import '../../widgets/common_widgets.dart';

class EditGroupScreen extends StatefulWidget {
  final Group group;
  const EditGroupScreen({super.key, required this.group});

  @override
  State<EditGroupScreen> createState() => _EditGroupScreenState();
}

class _EditGroupScreenState extends State<EditGroupScreen> {
  final _nameFocus = FocusNode();
  final _ccyFocus = FocusNode();
  String? _nameError, _ccyError;
  static const _emojis = [
    '👥', '🎉', '✈️', '🏠', '🚗', '🍜', '🏝', '🎬', '⛷', '🏖'
  ];

  late String _emoji;
  late TextEditingController _nameCtrl;
  late TextEditingController _ccyCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _emoji = widget.group.emoji;
    _nameCtrl = TextEditingController(text: widget.group.name);
    _ccyCtrl = TextEditingController(text: widget.group.defaultCurrency);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _nameFocus.dispose();
    _ccyFocus.dispose();
    _ccyCtrl.dispose();
    super.dispose();
  }

  // Latest snapshot from the provider stream — keeps the member list live as
  // adds/removes commit.
  Group _liveGroup(AppProvider provider) =>
      provider.groups.firstWhere(
        (g) => g.id == widget.group.id,
        orElse: () => widget.group,
      );

  bool _isOwner(AppProvider provider) =>
      provider.currentUser?.id == widget.group.createdBy;

  Future<void> _save() async {
    final group = widget.group;
    final name = _nameCtrl.text.trim();
    final ccy = _ccyCtrl.text.trim().toUpperCase();
    if (name.isEmpty) {
      setState(() => _nameError = 'Give the group a name');
      _nameFocus.requestFocus();
      return;
    }
    if (ccy.length != 3) {
      setState(() => _ccyError = 'Use a 3-letter code, like INR');
      _ccyFocus.requestFocus();
      return;
    }

    final patch = <String, dynamic>{};
    if (name != group.name) patch['name'] = name;
    if (_emoji != group.emoji) patch['emoji'] = _emoji;
    if (ccy != group.defaultCurrency) patch['defaultCurrency'] = ccy;
    if (patch.isEmpty) {
      Navigator.pop(context);
      return;
    }

    setState(() => _saving = true);
    try {
      await context.read<AppProvider>().firestoreService.groups.updateGroup(
            group.id,
            name: patch['name'] as String?,
            emoji: patch['emoji'] as String?,
            defaultCurrency: patch['defaultCurrency'] as String?,
          );
      if (!mounted) return;
      TvcFeedback.done(context, 'Group saved');
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      TvcFeedback.failed(context, e, action: 'save your changes');
      setState(() => _saving = false);
    }
  }

  Future<void> _addMember() async {
    final live = _liveGroup(context.read<AppProvider>());
    final picked = await showMemberPicker(
      context,
      excludeUids: live.memberIds.toSet(),
      title: 'Add to ${live.name}',
    );
    if (picked == null) return;
    if (!mounted) return;
    final provider = context.read<AppProvider>();
    // Seed the cache immediately — a ghost has no balance row, so
    // refreshBalances alone won't put them in `userById`.
    provider.cacheParticipant(picked);
    try {
      await provider.firestoreService.groups
          .addMemberToGroup(live.id, picked.id);
      await provider.refreshBalances();
    } catch (e) {
      if (!mounted) return;
      TvcFeedback.failed(context, e, action: 'add that person');
    }
  }

  Future<void> _removeMember(Participant member) async {
    final ok = await showConfirmSheet(
      context,
      title: 'Remove ${member.name}?',
      body: 'They will be removed from this group. '
          'Existing expenses still reference them.',
      confirmLabel: 'Remove',
    );
    if (!ok) return;
    if (!mounted) return;
    final provider = context.read<AppProvider>();
    try {
      await provider.firestoreService.groups
          .removeMemberFromGroup(widget.group.id, member.id);
      await provider.refreshBalances();
    } catch (e) {
      if (!mounted) return;
      TvcFeedback.failed(context, e, action: 'remove that person');
    }
  }

  Future<void> _archive() async {
    final ok = await showConfirmSheet(
      context,
      title: 'Archive ${widget.group.name}?',
      body: 'It will disappear from your group list but its history is kept.',
      confirmLabel: 'Archive',
      destructive: false,
    );
    if (!ok) return;
    if (!mounted) return;
    final provider = context.read<AppProvider>();
    await provider.firestoreService.groups.archiveGroup(widget.group.id);
    if (!mounted) return;
    Navigator.pop(context); // edit screen
    Navigator.pop(context); // group detail
  }

  Future<void> _delete() async {
    final ok = await showConfirmSheet(
      context,
      title: 'Delete ${widget.group.name}?',
      body: 'All expenses in this group will also be deleted. '
          'This cannot be undone.',
      confirmLabel: 'Delete',
    );
    if (!ok) return;
    if (!mounted) return;
    final provider = context.read<AppProvider>();
    try {
      await provider.firestoreService.groups.deleteGroup(widget.group.id);
      if (!mounted) return;
      TvcFeedback.done(context, 'Group deleted');
      Navigator.pop(context); // edit screen
      Navigator.pop(context); // group detail
    } catch (e) {
      if (!mounted) return;
      TvcFeedback.failed(context, e, action: 'delete that');
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final live = _liveGroup(provider);
    final isOwner = _isOwner(provider);
    final me = provider.currentUser;

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Text('Cancel', style: AppTheme.bodyMedium),
                  ),
                  const Spacer(),
                  Text('Edit Group',
                      style: AppTheme.bodyLarge
                          .copyWith(fontWeight: FontWeight.w600)),
                  const Spacer(),
                  GestureDetector(
                    onTap: _saving ? null : _save,
                    child: Text(
                      _saving ? 'Saving…' : 'Save',
                      style: AppTheme.bodyMedium
                          .copyWith(color: AppTheme.textPrimary, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ICON', style: AppTheme.sectionTitle),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10, runSpacing: 10,
                      children: _emojis.map((e) {
                        final sel = e == _emoji;
                        return GestureDetector(
                          onTap: () => setState(() => _emoji = e),
                          child: Container(
                            width: 50, height: 50,
                            decoration: BoxDecoration(
                              color: sel
                                  ? AppTheme.accent.withOpacity(0.15)
                                  : AppTheme.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: sel ? AppTheme.accent : AppTheme.border,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(e, style: const TextStyle(fontSize: 22)),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),

                    Text('NAME', style: AppTheme.sectionTitle),
                    const SizedBox(height: 10),
                    AppTextField(
                      hint: 'Group name',
                      controller: _nameCtrl,
                      focusNode: _nameFocus,
                      errorText: _nameError,
                      onChanged: (_) => setState(() => _nameError = null),
                    ),
                    const SizedBox(height: 24),

                    Text('DEFAULT CURRENCY', style: AppTheme.sectionTitle),
                    const SizedBox(height: 10),
                    AppTextField(
                      hint: 'USD',
                      controller: _ccyCtrl,
                      focusNode: _ccyFocus,
                      errorText: _ccyError,
                      onChanged: (_) => setState(() => _ccyError = null),
                    ),
                    const SizedBox(height: 24),

                    Row(
                      children: [
                        Text('MEMBERS', style: AppTheme.sectionTitle),
                        const Spacer(),
                        GestureDetector(
                          onTap: _addMember,
                          child: Text('+ Add',
                              style: AppTheme.bodyMedium.copyWith(
                                color: AppTheme.textPrimary,
                                fontWeight: FontWeight.w600,
                              )),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    AppCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      child: Column(
                        children: List.generate(live.memberIds.length, (i) {
                          final memberId = live.memberIds[i];
                          final user = provider.userById(memberId);
                          final isMe = memberId == me?.id;
                          final isGroupOwner = memberId == live.createdBy;
                          final canRemove = isOwner && !isGroupOwner && !isMe;
                          return Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                child: Row(
                                  children: [
                                    UserAvatar(
                                      initials: user?.initials ??
                                          memberId.substring(0, 2).toUpperCase(),
                                      photoUrl: user?.photoUrl,
                                      size: 36,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              isMe
                                                  ? '${user?.name ?? 'You'} (you)'
                                                  : user?.name ?? '...',
                                              style: AppTheme.bodyLarge
                                                  .copyWith(fontSize: 16),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          if (user?.isGhost == true) ...[
                                            const SizedBox(width: 8),
                                            const GhostBadge(),
                                          ],
                                          if (isGroupOwner) ...[
                                            const SizedBox(width: 8),
                                            Text('owner',
                                                style: AppTheme.labelSmall),
                                          ],
                                        ],
                                      ),
                                    ),
                                    if (canRemove)
                                      GestureDetector(
                                        onTap: user == null
                                            ? null
                                            : () => _removeMember(user),
                                        child: Text('Remove',
                                            style: AppTheme.labelSmall.copyWith(
                                              color: AppTheme.negative,
                                              fontWeight: FontWeight.w600,
                                            )),
                                      ),
                                  ],
                                ),
                              ),
                              if (i < live.memberIds.length - 1)
                                const Divider(height: 1),
                            ],
                          );
                        }),
                      ),
                    ),

                    if (isOwner) ...[
                      const SizedBox(height: 32),
                      const Divider(height: 1),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: OutlinedButton(
                          onPressed: _archive,
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: AppTheme.border),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          child: Text('Archive group',
                              style: AppTheme.bodyMedium
                                  .copyWith(color: AppTheme.textPrimary)),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: OutlinedButton(
                          onPressed: _delete,
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                                color: AppTheme.negative.withOpacity(0.5)),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          child: Text('Delete group',
                              style: AppTheme.bodyMedium
                                  .copyWith(color: AppTheme.negative)),
                        ),
                      ),
                    ],
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
