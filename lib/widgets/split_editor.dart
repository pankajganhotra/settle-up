import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/app_provider.dart';
import '../theme.dart';
import '../utils/split_calculator.dart';
import 'app_card.dart';
import 'avatar.dart';
import 'ghost_badge.dart';
import 'segment_control.dart';

/// Reusable split editor used by Add Expense step 2 and Edit Expense.
/// Owns its own controllers + selection state; emits a [SplitResult] on every
/// change via [onChanged]. Parent decides what to do with it (e.g. enable
/// save button).
///
/// `result.splits` is **always** the full per-consumer ledger summing to
/// [amount] — every participant who owes (including the editor's anchor
/// `payerId` when they consume part of the expense). `paidByShares` is the
/// per-payer ledger, also summing to amount; length 1 for single-payer,
/// length > 1 when the user has toggled additional payers.
class SplitEditor extends StatefulWidget {
  final double amount;
  final String payerId;
  final List<String> allNonPayerMemberIds;
  final SplitType initialSplitType;

  /// Empty = all non-payers selected.
  final Set<String> initialSelectedNonPayerIds;

  /// Per-userId raw values pre-populated when editing an existing expense.
  /// For exact: dollars. For percent: percentage points.
  final Map<String, double> initialRawValues;

  /// When editing a multi-payer expense, the per-payer amounts. The primary
  /// payer ([payerId]) MUST appear in this list; null/empty means single-payer.
  final List<SplitEntry>? initialPaidByShares;

  final void Function(
      SplitResult result, SplitType type, List<SplitEntry> paidByShares)
  onChanged;

  /// Optional CTA below the list (e.g. "Add member" in AddExpense).
  final Widget? trailing;

  const SplitEditor({
    super.key,
    required this.amount,
    required this.payerId,
    required this.allNonPayerMemberIds,
    required this.initialSplitType,
    required this.onChanged,
    this.initialSelectedNonPayerIds = const {},
    this.initialRawValues = const {},
    this.initialPaidByShares,
    this.trailing,
  });

  @override
  State<SplitEditor> createState() => _SplitEditorState();
}

class _SplitEditorState extends State<SplitEditor> {
  static const _splitTypes = ['Equally', 'Exact', 'Percent'];

  late SplitType _splitType;
  late Set<String> _selectedMemberIds;
  final Map<String, TextEditingController> _exactCtrls = {};
  final Map<String, TextEditingController> _percentCtrls = {};

  // ── Multi-payer state ────────────────────────────────────────────────
  /// All payer userIds. Primary payer ([widget.payerId]) is always present.
  /// Single-payer when length == 1; multi when 2+.
  late Set<String> _payerIds;
  /// Per-payer paid amount controller. Only populated when multi-payer mode
  /// is active (i.e. `_payerIds.length > 1`).
  final Map<String, TextEditingController> _paidCtrls = {};

  bool get _isMultiPayer => _payerIds.length > 1;

  @override
  void initState() {
    super.initState();
    _splitType = widget.initialSplitType;
    _selectedMemberIds = Set.of(widget.initialSelectedNonPayerIds);

    // Seed payer state from initialPaidByShares (edit mode) or default to
    // single-payer with the primary payer.
    final initialShares = widget.initialPaidByShares ?? const [];
    if (initialShares.length > 1) {
      _payerIds = {widget.payerId, ...initialShares.map((s) => s.userId)};
      for (final share in initialShares) {
        _paidCtrls[share.userId] = TextEditingController(
          text: share.amount.toStringAsFixed(2),
        )..addListener(_emit);
      }
    } else {
      _payerIds = {widget.payerId};
    }

    if (widget.initialRawValues.isNotEmpty) {
      final dest =
          _splitType == SplitType.exact ? _exactCtrls : _percentCtrls;
      for (final entry in widget.initialRawValues.entries) {
        dest[entry.key] = TextEditingController(
          text: entry.value.toStringAsFixed(2),
        )..addListener(_emit);
      }
    }
    // Defer initial emit so parent build is complete.
    WidgetsBinding.instance.addPostFrameCallback((_) => _emit());
  }

  @override
  void didUpdateWidget(covariant SplitEditor old) {
    super.didUpdateWidget(old);
    if (old.amount != widget.amount) _emit();
  }

  @override
  void dispose() {
    for (final c in _exactCtrls.values) {
      c.dispose();
    }
    for (final c in _percentCtrls.values) {
      c.dispose();
    }
    for (final c in _paidCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _ctrlFor(String userId) {
    final map =
        _splitType == SplitType.exact ? _exactCtrls : _percentCtrls;
    return map.putIfAbsent(
      userId,
      () => TextEditingController()..addListener(_emit),
    );
  }

  Map<String, double> _rawValues() {
    final src =
        _splitType == SplitType.exact ? _exactCtrls : _percentCtrls;
    return {
      for (final entry in src.entries)
        entry.key: double.tryParse(entry.value.text) ?? 0,
    };
  }

  /// Consumers in the "split with" list (the SPLIT WITH section), in the
  /// canonical order: primary payer first, then group members in order.
  List<String> _includedConsumerIds() {
    final selected = _selectedMemberIds.isEmpty
        ? widget.allNonPayerMemberIds
        : widget.allNonPayerMemberIds.where(_selectedMemberIds.contains).toList();
    return [widget.payerId, ...selected];
  }

  /// Build the multi-payer paid-by ledger from controller values.
  List<SplitEntry> _currentPaidByShares() {
    final ordered = [
      widget.payerId,
      ...widget.allNonPayerMemberIds.where(_payerIds.contains),
    ];
    return [
      for (final id in ordered)
        SplitEntry(
          userId: id,
          amount: double.tryParse(_paidCtrls[id]?.text ?? '') ?? 0,
        ),
    ];
  }

  ({SplitResult result, List<SplitEntry> paidByShares}) _compute() {
    if (_isMultiPayer) {
      final shares = _currentPaidByShares();
      final paidSum = shares.fold<double>(0, (s, e) => s + e.amount);
      final paidRemaining = widget.amount - paidSum;

      // Validate paid sum first — if it doesn't match amount, surface that
      // error in the SplitResult so the parent's "save" gating still works.
      if (widget.amount > 0 && paidRemaining.abs() > 0.005) {
        return (
          result: SplitResult(
            splits: const [],
            remaining: paidRemaining,
            errorMessage: paidRemaining > 0
                ? 'Paid amounts \$${paidRemaining.abs().toStringAsFixed(2)} short'
                : 'Paid amounts \$${paidRemaining.abs().toStringAsFixed(2)} over',
          ),
          paidByShares: shares,
        );
      }

      final consumers = _includedConsumerIds();
      final res = SplitCalculator.computeMulti(
        amount: widget.amount,
        type: _splitType,
        participantIds: consumers,
        rawValues:
            _splitType == SplitType.equally ? const {} : _rawValues(),
      );
      return (result: res, paidByShares: shares);
    }

    // Single-payer. SplitCalculator returns non-payer entries only; expand
    // here to a full per-consumer ledger so the model stays uniform.
    final res = SplitCalculator.compute(
      amount: widget.amount,
      type: _splitType,
      payerId: widget.payerId,
      includedUserIds: _includedConsumerIds(),
      rawValues: _splitType == SplitType.equally ? const {} : _rawValues(),
    );
    final paidByShares = [
      SplitEntry(userId: widget.payerId, amount: widget.amount),
    ];
    if (!res.isValid) {
      return (result: res, paidByShares: paidByShares);
    }
    final nonPayerSum = res.splits.fold<double>(0, (s, e) => s + e.amount);
    final payerShare = widget.amount - nonPayerSum;
    final fullSplits = <SplitEntry>[
      if (payerShare.abs() > 0.005)
        SplitEntry(userId: widget.payerId, amount: payerShare),
      ...res.splits,
    ];
    return (
      result: SplitResult(
        splits: fullSplits,
        remaining: 0,
        errorMessage: null,
      ),
      paidByShares: paidByShares,
    );
  }

  void _emit() {
    if (!mounted) return;
    setState(() {});
    final c = _compute();
    widget.onChanged(c.result, _splitType, c.paidByShares);
  }

  /// Toggle [memberId] in/out of the payers set. When entering multi-payer
  /// mode (transition from 1 to 2), pre-fill amount controllers by splitting
  /// the total equally between the two payers — gives a sensible starting
  /// point that the user can edit.
  void _togglePayer(String memberId) {
    if (memberId == widget.payerId) return; // primary is locked-on
    setState(() {
      if (_payerIds.contains(memberId)) {
        _payerIds.remove(memberId);
        _paidCtrls.remove(memberId)?.dispose();
        if (_payerIds.length == 1) {
          // Back to single-payer — drop all paid-by controllers.
          for (final c in _paidCtrls.values) {
            c.dispose();
          }
          _paidCtrls.clear();
        }
      } else {
        _payerIds.add(memberId);
        // Bootstrap controllers when transitioning from single -> multi.
        if (_paidCtrls.isEmpty) {
          final half = widget.amount / 2;
          _paidCtrls[widget.payerId] = TextEditingController(
            text: half.toStringAsFixed(2),
          )..addListener(_emit);
          _paidCtrls[memberId] = TextEditingController(
            text: half.toStringAsFixed(2),
          )..addListener(_emit);
        } else {
          _paidCtrls[memberId] = TextEditingController()..addListener(_emit);
        }
      }
    });
    _emit();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final me = widget.payerId;
    final allRows = <String>[me, ...widget.allNonPayerMemberIds];
    final computed = _compute();
    final result = computed.result;
    final perPersonEqually =
        allRows.isEmpty ? 0.0 : widget.amount / allRows.length;

    double splitAmountFor(String userId) {
      if (_splitType == SplitType.equally) {
        return result.splits
            .firstWhere((s) => s.userId == userId,
                orElse: () => const SplitEntry(userId: '', amount: 0))
            .amount;
      }
      return double.tryParse(_ctrlFor(userId).text) ?? 0;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildPaidBySection(provider, allRows),
        const SizedBox(height: 24),

        Text('SPLIT TYPE', style: AppTheme.sectionTitle),
        const SizedBox(height: 10),
        SegmentControl(
          options: _splitTypes,
          selected: SplitType.values.indexOf(_splitType),
          onSelect: (i) {
            setState(() => _splitType = SplitType.values[i]);
            _emit();
          },
        ),
        const SizedBox(height: 24),

        Text('SPLIT WITH', style: AppTheme.sectionTitle),
        const SizedBox(height: 10),

        if (widget.allNonPayerMemberIds.isEmpty)
          Text('No other members in this group', style: AppTheme.bodyMedium)
        else
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(
              children: List.generate(allRows.length, (i) {
                final memberId = allRows[i];
                final isPayer = memberId == me;
                final user = provider.userById(memberId);
                final name = isPayer ? 'You' : (user?.name ?? memberId);
                final initials = user?.initials ??
                    memberId.substring(0, 2).toUpperCase();

                final selected = isPayer ||
                    _selectedMemberIds.isEmpty ||
                    _selectedMemberIds.contains(memberId);
                final showAmount = _splitType == SplitType.equally;

                return Column(
                  children: [
                    GestureDetector(
                      onTap: isPayer
                          ? null
                          : () {
                              setState(() {
                                if (_selectedMemberIds.isEmpty) {
                                  _selectedMemberIds = widget
                                      .allNonPayerMemberIds
                                      .toSet()
                                    ..remove(memberId);
                                } else if (_selectedMemberIds.contains(memberId)) {
                                  _selectedMemberIds.remove(memberId);
                                } else {
                                  _selectedMemberIds.add(memberId);
                                }
                                if (_selectedMemberIds.length ==
                                    widget.allNonPayerMemberIds.length) {
                                  _selectedMemberIds = {};
                                }
                              });
                              _emit();
                            },
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Row(
                          children: [
                            UserAvatar(
                                initials: initials,
                                photoUrl: user?.photoUrl,
                                size: 36),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Row(
                                children: [
                                  Flexible(
                                    child: Text(name,
                                        style: AppTheme.bodyLarge.copyWith(
                                          fontSize: 14,
                                          color: selected
                                              ? AppTheme.textPrimary
                                              : AppTheme.textMuted,
                                        ),
                                        overflow: TextOverflow.ellipsis),
                                  ),
                                  if (user?.isGhost == true) ...[
                                    const SizedBox(width: 8),
                                    const GhostBadge(),
                                  ],
                                ],
                              ),
                            ),
                            if (showAmount)
                              Text(
                                selected
                                    ? '\$${splitAmountFor(memberId).toStringAsFixed(2)}'
                                    : '\$${perPersonEqually.toStringAsFixed(2)}',
                                style: AppTheme.bodyMedium.copyWith(
                                  fontWeight: FontWeight.w500,
                                  color: selected
                                      ? AppTheme.textPrimary
                                      : AppTheme.textMuted,
                                ),
                              )
                            else if (selected)
                              SizedBox(
                                width: 80,
                                child: TextField(
                                  controller: _ctrlFor(memberId),
                                  style: AppTheme.bodyMedium,
                                  textAlign: TextAlign.right,
                                  keyboardType: const TextInputType.numberWithOptions(
                                      decimal: true),
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(
                                        RegExp(r'^\d*\.?\d{0,2}'))
                                  ],
                                  decoration: InputDecoration(
                                    hintText: _splitType == SplitType.percent
                                        ? '25'
                                        : '0',
                                    suffixText:
                                        _splitType == SplitType.percent ? '%' : '\$',
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 8),
                                    hintStyle: AppTheme.bodyMedium
                                        .copyWith(color: AppTheme.textMuted),
                                  ),
                                ),
                              ),
                            if (!isPayer) ...[
                              const SizedBox(width: 12),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                width: 20, height: 20,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: selected ? AppTheme.accent : AppTheme.border,
                                    width: 2,
                                  ),
                                  color: selected ? AppTheme.accent : Colors.transparent,
                                ),
                                child: selected
                                    ? const Icon(Icons.check,
                                        size: 12, color: Color(0xFF111111))
                                    : null,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (i < allRows.length - 1) const Divider(height: 1),
                  ],
                );
              }),
            ),
          ),

        if (widget.trailing != null) ...[
          const SizedBox(height: 12),
          widget.trailing!,
        ],

        if (_splitType != SplitType.equally) _buildRemainingHint(result),
      ],
    );
  }

  Widget _buildPaidBySection(AppProvider provider, List<String> allRows) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('PAID BY', style: AppTheme.sectionTitle),
            const Spacer(),
            if (_isMultiPayer)
              Text(
                '${_payerIds.length} payers',
                style: AppTheme.labelSmall,
              ),
          ],
        ),
        const SizedBox(height: 10),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(
            children: List.generate(allRows.length, (i) {
              final memberId = allRows[i];
              final isPrimary = memberId == widget.payerId;
              final user = provider.userById(memberId);
              final name = isPrimary ? 'You' : (user?.name ?? memberId);
              final initials = user?.initials ??
                  memberId.substring(0, 2).toUpperCase();
              final selected = _payerIds.contains(memberId);

              return Column(
                children: [
                  GestureDetector(
                    onTap: isPrimary ? null : () => _togglePayer(memberId),
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        children: [
                          UserAvatar(
                              initials: initials,
                              photoUrl: user?.photoUrl,
                              size: 36),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Row(
                              children: [
                                Flexible(
                                  child: Text(name,
                                      style: AppTheme.bodyLarge.copyWith(
                                        fontSize: 14,
                                        color: selected
                                            ? AppTheme.textPrimary
                                            : AppTheme.textMuted,
                                      ),
                                      overflow: TextOverflow.ellipsis),
                                ),
                                if (user?.isGhost == true) ...[
                                  const SizedBox(width: 8),
                                  const GhostBadge(),
                                ],
                              ],
                            ),
                          ),
                          if (_isMultiPayer && selected)
                            SizedBox(
                              width: 90,
                              child: TextField(
                                controller: _paidCtrls[memberId],
                                style: AppTheme.bodyMedium,
                                textAlign: TextAlign.right,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                      RegExp(r'^\d*\.?\d{0,2}')),
                                ],
                                decoration: InputDecoration(
                                  hintText: '0',
                                  prefixText: '\$',
                                  contentPadding:
                                      const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 8),
                                  hintStyle: AppTheme.bodyMedium
                                      .copyWith(color: AppTheme.textMuted),
                                ),
                              ),
                            )
                          else if (!_isMultiPayer && isPrimary)
                            Text(
                              '\$${widget.amount.toStringAsFixed(2)}',
                              style: AppTheme.bodyMedium.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          if (!isPrimary) ...[
                            const SizedBox(width: 12),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: selected
                                      ? AppTheme.accent
                                      : AppTheme.border,
                                  width: 2,
                                ),
                                color: selected
                                    ? AppTheme.accent
                                    : Colors.transparent,
                              ),
                              child: selected
                                  ? const Icon(Icons.check,
                                      size: 12,
                                      color: Color(0xFF111111))
                                  : null,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (i < allRows.length - 1) const Divider(height: 1),
                ],
              );
            }),
          ),
        ),
        if (_isMultiPayer) _buildPaidRemainingHint(),
      ],
    );
  }

  Widget _buildPaidRemainingHint() {
    final paidSum = _currentPaidByShares()
        .fold<double>(0, (s, e) => s + e.amount);
    final remaining = widget.amount - paidSum;
    final ok = remaining.abs() <= 0.005;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(
            ok ? Icons.check_circle_rounded : Icons.info_outline_rounded,
            size: 14,
            color: ok ? AppTheme.positive : AppTheme.negative,
          ),
          const SizedBox(width: 6),
          Text(
            ok
                ? 'Paid amounts add up'
                : remaining > 0
                    ? '\$${remaining.toStringAsFixed(2)} of payments left to assign'
                    : '\$${(-remaining).toStringAsFixed(2)} over',
            style: AppTheme.labelSmall.copyWith(
              color: ok ? AppTheme.positive : AppTheme.negative,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRemainingHint(SplitResult result) {
    if (result.isValid) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Row(
          children: [
            const Icon(Icons.check_circle_rounded,
                size: 16, color: AppTheme.positive),
            const SizedBox(width: 6),
            Text('All set',
                style: AppTheme.bodyMedium.copyWith(color: AppTheme.positive)),
          ],
        ),
      );
    }
    final isPercent = _splitType == SplitType.percent;
    final remaining = result.remaining;
    final formatted = isPercent
        ? '${remaining.abs().toStringAsFixed(2)}%'
        : '\$${remaining.abs().toStringAsFixed(2)}';
    final label = remaining > 0
        ? '$formatted left to assign'
        : '$formatted over';
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded,
              size: 16, color: AppTheme.negative),
          const SizedBox(width: 6),
          Text(label,
              style: AppTheme.bodyMedium.copyWith(color: AppTheme.negative)),
        ],
      ),
    );
  }
}
