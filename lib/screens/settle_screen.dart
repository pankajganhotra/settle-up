import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../theme.dart';
import '../../providers/app_provider.dart';
import '../../models/models.dart';
import '../../utils/currencies.dart';
import '../../widgets/common_widgets.dart';

class SettleScreen extends StatefulWidget {
  /// Normal mode: one side is the current user.
  final FriendBalance? friendBalance;
  /// Third-party mode: both parties are explicit (neither need be current user).
  final Participant? fromUser;
  final Participant? toUser;
  final double? debtAmount;
  final String? groupId;

  const SettleScreen({
    super.key,
    this.friendBalance,
    this.fromUser,
    this.toUser,
    this.debtAmount,
    this.groupId,
  }) : assert(
          friendBalance != null || (fromUser != null && toUser != null),
          'Provide either friendBalance or explicit fromUser+toUser',
        );

  bool get isThirdParty => fromUser != null && toUser != null;

  @override
  State<SettleScreen> createState() => _SettleScreenState();
}

class _SettleScreenState extends State<SettleScreen> {
  bool _done = false;
  bool _loading = false;
  double _settledAmount = 0;

  late final TextEditingController _amountCtrl;
  final _amountFocus = FocusNode();
  String? _amountError;

  double get _maxAmount =>
      widget.isThirdParty
          ? (widget.debtAmount ?? 0)
          : (widget.friendBalance?.balance.abs() ?? 0);

  String _ccy(BuildContext context) =>
      context.read<AppProvider>().defaultCurrency;
  String _sym(BuildContext context) => currencySymbol(_ccy(context));

  @override
  void initState() {
    super.initState();
    _amountCtrl = TextEditingController(
      text: _maxAmount > 0 ? _maxAmount.toStringAsFixed(2) : '',
    );
    _amountCtrl.addListener(_validateAmount);
  }

  @override
  void dispose() {
    _amountCtrl.removeListener(_validateAmount);
    _amountCtrl.dispose();
    _amountFocus.dispose();
    super.dispose();
  }

  void _validateAmount() {
    final parsed = double.tryParse(_amountCtrl.text);
    final ccy = context.read<AppProvider>().defaultCurrency;
    setState(() {
      if (parsed == null || parsed <= 0) {
        _amountError = 'Enter a valid amount';
      } else if (parsed > _maxAmount + 0.005) {
        _amountError = 'Cannot exceed ${formatAmount(_maxAmount, ccy)}';
      } else {
        _amountError = null;
      }
    });
  }

  Future<void> _settle() async {
    _validateAmount();
    final parsed = double.tryParse(_amountCtrl.text);
    if (parsed == null || parsed <= 0 || _amountError != null) return;

    final provider = context.read<AppProvider>();

    final Participant fromUser;
    final Participant toUser;

    if (widget.isThirdParty) {
      fromUser = widget.fromUser!;
      toUser = widget.toUser!;
    } else {
      if (widget.friendBalance == null) return;
      final currentUser = provider.currentUser;
      if (currentUser == null) return;
      final me = RealParticipant(currentUser);
      final friend = widget.friendBalance!.user;
      final isOwing = widget.friendBalance!.balance < 0;
      fromUser = isOwing ? me : friend;
      toUser = isOwing ? friend : me;
    }

    setState(() => _loading = true);
    _settledAmount = parsed;
    await provider.settleUp(
      fromUser: fromUser,
      toUser: toUser,
      amount: parsed,
      groupId: widget.groupId,
    );
    if (mounted) {
      setState(() {
        _loading = false;
        _done = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: _done ? _buildSuccess() : _buildForm(),
      ),
    );
  }

  Widget _buildSuccess() {
    final isThirdParty = widget.isThirdParty;
    final ccy = _ccy(context);
    final fromName =
        isThirdParty ? widget.fromUser!.name.split(' ').first : 'You';
    final toName = isThirdParty
        ? widget.toUser!.name.split(' ').first
        : (widget.friendBalance?.user.name.split(' ').first ?? 'them');
    final isOwing = !isThirdParty && (widget.friendBalance?.balance ?? 0) < 0;

    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: AppTheme.positiveBg,
              shape: BoxShape.circle,
              border: Border.all(
                  color: AppTheme.positive.withValues(alpha: 0.25), width: 1.5),
            ),
            child: const Icon(Icons.check_rounded,
                color: AppTheme.positive, size: 40),
          ),
          const SizedBox(height: 20),
          Text('Payment recorded!', style: AppTheme.headingMedium),
          const SizedBox(height: 8),
          Text(
            isThirdParty
                ? '${formatAmount(_settledAmount, ccy)} from $fromName to $toName'
                : '${formatAmount(_settledAmount, ccy)} ${isOwing ? 'sent to $toName' : 'recorded from $toName'}',
            style: AppTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.border),
            ),
            child: Column(
              children: [
                _ReceiptRow(
                    label: 'Amount',
                    value: formatAmount(_settledAmount, ccy)),
                const Divider(height: 20),
                _ReceiptRow(
                    label: 'From',
                    value: widget.isThirdParty
                        ? widget.fromUser!.name
                        : (isOwing
                            ? 'You'
                            : (widget.friendBalance?.user.name ?? '—'))),
                const Divider(height: 20),
                _ReceiptRow(
                    label: 'To',
                    value: widget.isThirdParty
                        ? widget.toUser!.name
                        : (isOwing
                            ? (widget.friendBalance?.user.name ?? '—')
                            : 'You')),
                const Divider(height: 20),
                _ReceiptRow(label: 'Status', value: 'Paid'),
              ],
            ),
          ),
          const SizedBox(height: 32),
          PrimaryButton(label: 'Done', onTap: () => Navigator.pop(context)),
        ],
      ),
    );
  }

  Widget _buildForm() {
    final isThirdParty = widget.isThirdParty;
    final fb = widget.friendBalance;
    final isOwing = !isThirdParty && (fb?.balance ?? 0) < 0;
    final ccy = _ccy(context);
    final sym = _sym(context);

    if (!isThirdParty && fb == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('No balance selected', style: AppTheme.headingMedium),
              const SizedBox(height: 12),
              Text('Go back and select a balance to settle.',
                  style: AppTheme.bodyMedium, textAlign: TextAlign.center),
              const SizedBox(height: 24),
              PrimaryButton(
                  label: 'Go back', onTap: () => Navigator.pop(context)),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        // Header
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Row(
            children: [
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: const Icon(Icons.arrow_back_ios_new_rounded,
                    color: AppTheme.textSecondary, size: 20),
              ),
              const Spacer(),
              Text('Settle Up',
                  style:
                      AppTheme.bodyLarge.copyWith(fontWeight: FontWeight.w600)),
              const Spacer(),
              const SizedBox(width: 36),
            ],
          ),
        ),

        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 8),

                // Who
                if (isThirdParty) ...[
                  _ThirdPartyWhoRow(
                    fromUser: widget.fromUser!,
                    toUser: widget.toUser!,
                    amount: _maxAmount,
                    currency: ccy,
                  ),
                ] else ...[
                  Row(
                    children: [
                      UserAvatar(
                        initials: fb!.user.initials,
                        photoUrl: fb.user.photoUrl,
                        size: 52,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(fb.user.name,
                                style: AppTheme.bodyLarge.copyWith(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                )),
                            const SizedBox(height: 3),
                            Text(isOwing ? 'You owe' : 'Owes you',
                                style: AppTheme.bodyMedium),
                          ],
                        ),
                      ),
                      Text(
                        formatAmount(_maxAmount, ccy),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.8,
                          color:
                              isOwing ? AppTheme.negative : AppTheme.positive,
                        ),
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: 24),

                // Amount input
                Text('AMOUNT', style: AppTheme.sectionTitle),
                const SizedBox(height: 10),
                Container(
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _amountError != null
                          ? AppTheme.negative
                          : AppTheme.border,
                    ),
                  ),
                  child: Row(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 14),
                        child: Text(sym,
                            style: AppTheme.bodyLarge.copyWith(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textSecondary,
                            )),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _amountCtrl,
                          focusNode: _amountFocus,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                                RegExp(r'^\d*\.?\d{0,2}')),
                          ],
                          style: AppTheme.bodyLarge.copyWith(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 14),
                            hintText: '0.00',
                            hintStyle: AppTheme.bodyLarge.copyWith(
                              fontSize: 20,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          _amountCtrl.text = _maxAmount.toStringAsFixed(2);
                          _amountFocus.unfocus();
                        },
                        child: Container(
                          margin: const EdgeInsets.only(right: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceAlt,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text('Full',
                              style: AppTheme.labelSmall
                                  .copyWith(color: AppTheme.textSecondary)),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_amountError != null) ...[
                  const SizedBox(height: 6),
                  Text(_amountError!,
                      style: AppTheme.labelSmall
                          .copyWith(color: AppTheme.negative)),
                ],

                const SizedBox(height: 32),

                PrimaryButton(
                  label: 'Mark as paid · ${sym}${_amountCtrl.text.isNotEmpty ? _amountCtrl.text : '0.00'}',
                  onTap: _amountError == null ? _settle : null,
                  loading: _loading,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ── Third-party who row ───────────────────────────────────────
class _ThirdPartyWhoRow extends StatelessWidget {
  final Participant fromUser;
  final Participant toUser;
  final double amount;
  final String currency;

  const _ThirdPartyWhoRow({
    required this.fromUser,
    required this.toUser,
    required this.amount,
    required this.currency,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [
          _PartyChip(user: fromUser, label: 'From'),
          Expanded(
            child: Column(
              children: [
                const Icon(Icons.arrow_forward_rounded,
                    color: AppTheme.textMuted, size: 18),
                Text(formatAmount(amount, currency),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textSecondary,
                      letterSpacing: -0.3,
                    )),
              ],
            ),
          ),
          _PartyChip(user: toUser, label: 'To'),
        ],
      ),
    );
  }
}

class _PartyChip extends StatelessWidget {
  final Participant user;
  final String label;
  const _PartyChip({required this.user, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: AppTheme.labelSmall),
        const SizedBox(height: 6),
        UserAvatar(initials: user.initials, photoUrl: user.photoUrl, size: 40),
        const SizedBox(height: 4),
        Text(user.name.split(' ').first,
            style: AppTheme.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  final String label;
  final String value;
  const _ReceiptRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(label, style: AppTheme.bodyMedium),
        const Spacer(),
        Text(value,
            style: AppTheme.bodyLarge.copyWith(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            )),
      ],
    );
  }
}
