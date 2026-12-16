import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../models/models.dart';
import '../providers/app_provider.dart';
import '../utils/email.dart';
import 'app_text_field.dart';
import 'avatar.dart';
import 'bottom_sheet_scaffold.dart';
import 'ghost_badge.dart';
import 'primary_button.dart';

/// Email-driven member picker. Searches existing real users by email;
/// if none match, lets the inviter create a ghost placeholder for that email. Resolves with
/// the picked [Participant] — either a real user or a newly-created ghost —
/// or null on cancel.
///
/// Use via [showMemberPicker].
class MemberPickerSheet extends StatefulWidget {
  /// Existing member UIDs to filter out of search results (already in group).
  final Set<String> excludeUids;
  final String title;

  const MemberPickerSheet({
    super.key,
    this.excludeUids = const {},
    this.title = 'Add member',
  });

  @override
  State<MemberPickerSheet> createState() => _MemberPickerSheetState();
}

class _MemberPickerSheetState extends State<MemberPickerSheet> {
  final _emailCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  Timer? _debounce;
  bool _searching = false;
  bool _creating = false;

  /// Normalized email for which `_matches` is current.
  /// null = no search has completed yet.
  String? _matchedKey;
  List<AppUser> _matches = [];

  @override
  void initState() {
    super.initState();
    _emailCtrl.addListener(_onEmailChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _emailCtrl.removeListener(_onEmailChanged);
    _emailCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  String get _email => normalizeEmail(_emailCtrl.text);

  void _onEmailChanged() {
    _debounce?.cancel();
    if (!isValidEmail(_email)) {
      if (_matchedKey != null || _matches.isNotEmpty) {
        setState(() {
          _matches = [];
          _matchedKey = null;
        });
      }
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), _runSearch);
  }

  Future<void> _runSearch() async {
    final email = _email;
    if (!isValidEmail(email)) return;
    setState(() => _searching = true);
    final results = await context
        .read<AppProvider>()
        .firestoreService
        .users
        .searchUsersByEmail(email);
    if (!mounted) return;
    setState(() {
      _searching = false;
      _matchedKey = email;
      if (_nameCtrl.text.isEmpty) _nameCtrl.text = email.split('@').first;
      _matches = results
          .where((u) => !widget.excludeUids.contains(u.id))
          .toList();
    });
  }

  bool get _showGhostPanel =>
      _matchedKey == _email && _matches.isEmpty && isValidEmail(_email);

  Future<void> _createGhost() async {
    final email = _email;
    final name = _nameCtrl.text.trim();
    if (!isValidEmail(email) || name.isEmpty) return;
    final me = context.read<AppProvider>().currentUser;
    if (me == null) return;

    setState(() => _creating = true);
    final ghost = await context
        .read<AppProvider>()
        .firestoreService
        .ghosts
        .createGhost(
          name: name,
          email: email,
          createdByUid: me.id,
        );
    if (!mounted) return;
    Navigator.pop<Participant>(context, GhostParticipant(ghost));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final existingFriends = provider.friends
        .where((fb) => !widget.excludeUids.contains(fb.user.id))
        .toList();

    return BottomSheetScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.title, style: AppTheme.headingMedium),
          const SizedBox(height: 18),

          // ── Existing friends / ghosts ──────────────────────────────────
          if (existingFriends.isNotEmpty) ...[
            Text('CONTACTS', style: AppTheme.sectionTitle),
            const SizedBox(height: 6),
            ...existingFriends.map((fb) {
              final u = fb.user;
              final isGhost = u.isGhost;
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.pop<Participant>(context, u),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          UserAvatar(
                              initials: u.initials,
                              photoUrl: u.photoUrl,
                              size: 36),
                          if (isGhost)
                            const Positioned(
                              top: -4,
                              right: -4,
                              child: GhostBadge(fontSize: 14),
                            ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(u.name,
                            style: AppTheme.bodyLarge.copyWith(fontSize: 14)),
                      ),
                      if (isGhost)
                        Text('placeholder',
                            style: AppTheme.labelSmall
                                .copyWith(color: AppTheme.textMuted))
                      else
                        Text('friend',
                            style: AppTheme.labelSmall
                                .copyWith(color: AppTheme.positive)),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 14),
          ],

          Text('ADD BY EMAIL', style: AppTheme.sectionTitle),
          const SizedBox(height: 8),
          AppTextField(
            hint: 'friend@example.com',
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 18,
            child: _searching
                ? Row(children: [
                    const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                            strokeWidth: 1.5,
                            valueColor:
                                AlwaysStoppedAnimation(AppTheme.textMuted))),
                    const SizedBox(width: 8),
                    Text('Searching…', style: AppTheme.labelSmall),
                  ])
                : const SizedBox.shrink(),
          ),
          if (_matches.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('MATCHES', style: AppTheme.sectionTitle),
            const SizedBox(height: 6),
            ..._matches.map((u) => InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () =>
                      Navigator.pop<Participant>(context, RealParticipant(u)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        UserAvatar(initials: u.initials, photoUrl: u.photoUrl, size: 36),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(u.name,
                                  style: AppTheme.bodyLarge.copyWith(fontSize: 14)),
                              const SizedBox(height: 2),
                              Text(u.email, style: AppTheme.labelSmall),
                            ],
                          ),
                        ),
                        Text('on SettleUp',
                            style: AppTheme.labelSmall.copyWith(color: AppTheme.positive)),
                      ],
                    ),
                  ),
                )),
          ],
          if (_showGhostPanel) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Text('Add as placeholder',
                        style: AppTheme.bodyLarge
                            .copyWith(fontSize: 14, fontWeight: FontWeight.w600)),
                    const SizedBox(width: 8),
                    const GhostBadge(),
                  ]),
                  const SizedBox(height: 4),
                  Text(
                    "They'll be linked automatically when they sign in with this email.",
                    style: AppTheme.labelSmall,
                  ),
                  const SizedBox(height: 12),
                  AppTextField(hint: 'Name', controller: _nameCtrl),
                  const SizedBox(height: 12),
                  PrimaryButton(
                    label: 'Add as ghost',
                    onTap: _createGhost,
                    loading: _creating,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

Future<Participant?> showMemberPicker(
  BuildContext context, {
  Set<String> excludeUids = const {},
  String title = 'Add member',
}) async {
  return showModalBottomSheet<Participant>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => MemberPickerSheet(excludeUids: excludeUids, title: title),
  );
}
