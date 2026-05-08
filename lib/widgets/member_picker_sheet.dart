import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../models/models.dart';
import '../providers/app_provider.dart';
import '../utils/country_codes.dart';
import 'app_text_field.dart';
import 'avatar.dart';
import 'bottom_sheet_scaffold.dart';
import 'country_code_picker.dart';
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
  String _dialCode = kDefaultDialCode;
  Timer? _debounce;
  bool _searching = false;
  bool _creating = false;

  /// "<dialCode>-<digits>" key for which `_matches` is current.
  /// null = no search has completed yet.
  String? _matchedKey;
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

  String get _digits => digitsOnly(_phoneCtrl.text);
  String get _liveKey => '$_dialCode-$_digits';

  void _onPhoneChanged() {
    _debounce?.cancel();
    if (_digits.length < 4) {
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
    final digits = _digits;
    final dial = _dialCode;
    if (digits.isEmpty) return;
    setState(() => _searching = true);
    final results = await context
        .read<AppProvider>()
        .firestoreService
        .users
        .searchUsersByPhone(countryCode: dial, phoneNumber: digits);
    if (!mounted) return;
    setState(() {
      _searching = false;
      _matchedKey = '$dial-$digits';
      _matches = results
          .where((u) => !widget.excludeUids.contains(u.id))
          .toList();
    });
  }

  bool get _showGhostPanel =>
      _matchedKey == _liveKey && _matches.isEmpty && _digits.length >= 4;

  Future<void> _createGhost() async {
    final digits = _digits;
    final name = _nameCtrl.text.trim();
    if (digits.isEmpty || name.isEmpty) return;
    final me = context.read<AppProvider>().currentUser;
    if (me == null) return;

    setState(() => _creating = true);
    final ghost = await context
        .read<AppProvider>()
        .firestoreService
        .ghosts
        .createGhost(
          name: name,
          countryCode: _dialCode,
          phoneNumber: digits,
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
                              child: GhostBadge(fontSize: 8),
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

          Text('ADD BY PHONE', style: AppTheme.sectionTitle),
          const SizedBox(height: 8),
          Row(
            children: [
              CountryCodePicker(
                dialCode: _dialCode,
                onChanged: (v) {
                  setState(() => _dialCode = v);
                  _onPhoneChanged();
                },
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppTextField(
                  hint: '415 555 0123',
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]')),
                  ],
                ),
              ),
            ],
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
                              Text(u.e164, style: AppTheme.labelSmall),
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
