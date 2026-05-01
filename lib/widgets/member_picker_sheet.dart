import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../models/models.dart';
import '../providers/app_provider.dart';
import 'app_text_field.dart';
import 'avatar.dart';
import 'bottom_sheet_scaffold.dart';
import 'ghost_badge.dart';
import 'primary_button.dart';

/// Phone-number-driven member picker. Searches existing real users by phone;
/// if none match, lets the inviter create a ghost placeholder. Resolves with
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
  final _phoneCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  Timer? _debounce;
  bool _searching = false;
  bool _creating = false;
  // Phone string for which `_matches` is current. null = no search has
  // completed yet. Compared against the live phone field to know if the
  // ghost-add panel should show. Kept separate so we don't toggle
  // `_searched` off/on on every keystroke (caused the panel to flicker).
  String? _matchedPhone;
  List<AppUser> _matches = [];

  @override
  void initState() {
    super.initState();
    _phoneCtrl.addListener(_onPhoneChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _phoneCtrl.removeListener(_onPhoneChanged);
    _phoneCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  void _onPhoneChanged() {
    _debounce?.cancel();
    final phone = _phoneCtrl.text.trim();
    if (phone.length < 4) {
      // Only clear results when the field is actually below the search
      // threshold — don't blow away the panel mid-typing.
      if (_matchedPhone != null || _matches.isNotEmpty) {
        setState(() {
          _matches = [];
          _matchedPhone = null;
        });
      }
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), _runSearch);
  }

  Future<void> _runSearch() async {
    final phone = _phoneCtrl.text.trim();
    if (phone.isEmpty) return;
    setState(() => _searching = true);
    final results = await context
        .read<AppProvider>()
        .firestoreService
        .users
        .searchUsersByPhone(phone);
    if (!mounted) return;
    setState(() {
      _searching = false;
      _matchedPhone = phone;
      _matches = results
          .where((u) => !widget.excludeUids.contains(u.id))
          .toList();
    });
  }

  // Show the "add as ghost" panel only when the latest *completed* search
  // matches the current phone input AND found nothing. Mid-typing (when
  // _matchedPhone lags the field) we keep the previous UI state, which is
  // what removes the flicker.
  bool get _showGhostPanel {
    final phone = _phoneCtrl.text.trim();
    return _matchedPhone == phone && _matches.isEmpty && phone.length >= 4;
  }

  Future<void> _createGhost() async {
    final phone = _phoneCtrl.text.trim();
    final name = _nameCtrl.text.trim();
    if (phone.isEmpty || name.isEmpty) return;
    final me = context.read<AppProvider>().currentUser;
    if (me == null) return;

    setState(() => _creating = true);
    final ghost =
        await context.read<AppProvider>().firestoreService.ghosts.createGhost(
              name: name,
              phoneNumber: phone,
              createdByUid: me.id,
            );
    if (!mounted) return;
    Navigator.pop<Participant>(context, GhostParticipant(ghost));
  }

  @override
  Widget build(BuildContext context) {
    return BottomSheetScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.title, style: AppTheme.headingMedium),
          const SizedBox(height: 18),
          Text('PHONE NUMBER', style: AppTheme.sectionTitle),
          const SizedBox(height: 8),
          AppTextField(
            hint: '+1 415 555 0123',
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 4),
          // Status row beneath the field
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
                              Text(u.phoneNumber, style: AppTheme.labelSmall),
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
                    "They'll be auto-linked when they sign up with this phone.",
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
