import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/app_provider.dart';
import '../theme.dart';
import '../utils/currencies.dart';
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
  final String currency;
  final String payerId;
  final List<String> allNonPayerMemberIds;
  final SplitType initialSplitType;

  /// Empty = all non-payers selected.
  final Set<String> initialSelectedNonPayerIds;

  /// Per-userId raw values pre-populated when editing an existing expense.
  /// For exact: dollars. For percent: percentage points.
  final Map<String, double> initialRawValues;

  /// When editing an existing expense, the per-payer amounts as stored. May
  /// contain any subset of group members (including or excluding [payerId] /
  /// "self"). Null/empty defaults the editor to "[payerId] is the sole payer".
  final List<SplitEntry>? initialPaidByShares;

  /// Whether `payerId` (i.e. "self") is initially included as a consumer in
  /// the Split With list. Defaults to true for new expenses; pass false when
  /// editing an existing expense whose split list omits self.
  final bool initialIncludesSelfAsConsumer;

  final void Function(
      SplitResult result, SplitType type, List<SplitEntry> paidByShares)
  onChanged;

  /// Optional CTA below the list (e.g. "Add member" in AddExpense).
  final Widget? trailing;

  const SplitEditor({
    super.key,
    required this.amount,
    this.currency = kDefaultCurrency,
    required this.payerId,
    required this.allNonPayerMemberIds,
    required this.initialSplitType,
    required this.onChanged,
    this.initialSelectedNonPayerIds = const {},
    this.initialRawValues = const {},
    this.initialPaidByShares,
    this.initialIncludesSelfAsConsumer = true,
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

  // ── Payer state ──────────────────────────────────────────────────────
  /// All payer userIds. May or may not contain [widget.payerId] (= "self").
  /// Empty → no payer picked (invalid). Length 1 → single payer (no per-payer
  /// controllers; payer pays full amount). Length 2+ → multi-payer with a
  /// controller per payer.
  late Set<String> _payerIds;

  /// Per-payer paid-amount controller. Only populated in multi-payer mode.
  final Map<String, TextEditingController> _paidCtrls = {};

  /// Whether self ([widget.payerId]) is included in the Split With list as
  /// a consumer. Independent of payer status — self can pay without
  /// consuming, or consume without paying.
  late bool _includesSelfAsConsumer;

  bool get _isMultiPayer => _payerIds.length > 1;
  String? get _solePayerId => _payerIds.length == 1 ? _payerIds.first : null;

  @override
  void initState() {
    super.initState();
    _splitType = widget.initialSplitType;
    _selectedMemberIds = Set.of(widget.initialSelectedNonPayerIds);
    _includesSelfAsConsumer = widget.initialIncludesSelfAsConsumer;

    // Seed payer state from initialPaidByShares (edit mode) or default to
    // self-as-sole-payer for new expenses.
    final initialShares = widget.initialPaidByShares ?? const [];
    if (initialShares.isEmpty) {
      _payerIds = {widget.payerId};
    } else if (initialShares.length == 1) {
      _payerIds = {initialShares.first.userId};
    } else {
      _payerIds = initialShares.map((s) => s.userId).toSet();
      for (final share in initialShares) {
        _paidCtrls[share.userId] = TextEditingController(
          text: share.amount.toStringAsFixed(2),
        )..addListener(_emit);
      }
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
  /// canonical order: self first (when included), then group members in order.
  List<String> _includedConsumerIds() {
    final selected = _selectedMemberIds.isEmpty
        ? widget.allNonPayerMemberIds
        : widget.allNonPayerMemberIds.where(_selectedMemberIds.contains).toList();
    return [
      if (_includesSelfAsConsumer) widget.payerId,
      ...selected,
    ];
  }

  /// Build the multi-payer paid-by ledger from controller values, in the
  /// canonical row order (self first when paying, then group members in order).
  List<SplitEntry> _currentPaidByShares() {
    final ordered = [
      if (_payerIds.contains(widget.payerId)) widget.payerId,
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
    if (_payerIds.isEmpty) {
      return (
        result: SplitResult(
          splits: const [],
          remaining: widget.amount,
          errorMessage: 'Pick at least one payer',
        ),
        paidByShares: const [],
      );
    }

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
                ? 'Paid amounts ${formatAmount(paidRemaining.abs(), widget.currency)} short'
                : 'Paid amounts ${formatAmount(paidRemaining.abs(), widget.currency)} over',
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

    // Single-payer. The sole payer may or may not be self.
    final solePayer = _solePayerId!;
    final paidByShares = [
      SplitEntry(userId: solePayer, amount: widget.amount),
    ];
    final consumers = _includedConsumerIds();

    if (consumers.isEmpty) {
      // Unallocated single-payer expense — payer logged it, no one consumes.
      return (
        result: const SplitResult(
          splits: [],
          remaining: 0,
          errorMessage: null,
        ),
        paidByShares: paidByShares,
      );
    }

    if (consumers.contains(solePayer)) {
      // Payer is also a consumer → use the optimized single-payer compute
      // which derives the payer's implicit share by subtraction.
      final res = SplitCalculator.compute(
        amount: widget.amount,
        type: _splitType,
        payerId: solePayer,
        includedUserIds: consumers,
        rawValues: _splitType == SplitType.equally ? const {} : _rawValues(),
      );
      if (!res.isValid) {
        return (result: res, paidByShares: paidByShares);
      }
      final nonPayerSum = res.splits.fold<double>(0, (s, e) => s + e.amount);
      final payerShare = widget.amount - nonPayerSum;
      final fullSplits = <SplitEntry>[
        if (payerShare.abs() > 0.005)
          SplitEntry(userId: solePayer, amount: payerShare),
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

    // Payer is NOT a consumer → the consumer list is the full ledger;
    // computeMulti gives us per-consumer entries that sum to amount.
    final res = SplitCalculator.computeMulti(
      amount: widget.amount,
      type: _splitType,
      participantIds: consumers,
      rawValues: _splitType == SplitType.equally ? const {} : _rawValues(),
    );
    return (result: res, paidByShares: paidByShares);
  }

  void _emit() {
    if (!mounted) return;
    setState(() {});
    final c = _compute();
    widget.onChanged(c.result, _splitType, c.paidByShares);
  }

  /// Toggle [memberId] in/out of the payers set. Anyone (including self) can
  /// be added or removed. When entering multi-payer mode (1 → 2 payers),
  /// pre-fill amount controllers by splitting the total equally between the
  /// two payers as a sensible starting point.
  void _togglePayer(String memberId) {
    setState(() {
      if (_payerIds.contains(memberId)) {
        _payerIds.remove(memberId);
        _paidCtrls.remove(memberId)?.dispose();
        if (_payerIds.length <= 1) {
          // Single-payer or zero-payer — drop all paid-by controllers.
          for (final c in _paidCtrls.values) {
            c.dispose();
          }
          _paidCtrls.clear();
        }
      } else {
        // Adding. If this lifts us into multi-payer mode and we have no
        // controllers yet, bootstrap them.
        final wasSingle = _payerIds.length == 1;
        final existingPayer = wasSingle ? _payerIds.first : null;
        _payerIds.add(memberId);
        if (wasSingle && existingPayer != null) {
          final half = widget.amount / 2;
          _paidCtrls[existingPayer] = TextEditingController(
            text: half.toStringAsFixed(2),
          )..addListener(_emit);
          _paidCtrls[memberId] = TextEditingController(
            text: half.toStringAsFixed(2),
          )..addListener(_emit);
        } else if (_payerIds.length > 1) {
          _paidCtrls.putIfAbsent(memberId,
              () => TextEditingController()..addListener(_emit));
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

                final selected = isPayer
                    ? _includesSelfAsConsumer
                    : (_selectedMemberIds.isEmpty ||
                        _selectedMemberIds.contains(memberId));
                final showAmount = _splitType == SplitType.equally;

                return Column(
                  children: [
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          if (isPayer) {
                            _includesSelfAsConsumer = !_includesSelfAsConsumer;
                          } else if (_selectedMemberIds.isEmpty) {
                            _selectedMemberIds = widget
                                .allNonPayerMemberIds
                                .toSet()
                              ..remove(memberId);
                          } else if (_selectedMemberIds.contains(memberId)) {
                            _selectedMemberIds.remove(memberId);
                          } else {
                            _selectedMemberIds.add(memberId);
                          }
                          if (!isPayer &&
                              _selectedMemberIds.length ==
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
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                UserAvatar(
                                    initials: initials,
                                    photoUrl: user?.photoUrl,
                                    size: 36),
                                if (user?.isGhost == true)
                                  const Positioned(
                                    top: -4,
                                    right: -4,
                                    child: GhostBadge(fontSize: 16),
                                  ),
                              ],
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(name,
                                  style: AppTheme.bodyLarge.copyWith(
                                    fontSize: 16,
                                    color: selected
                                        ? AppTheme.textPrimary
                                        : AppTheme.textMuted,
                                  ),
                                  overflow: TextOverflow.ellipsis),
                            ),
                            if (showAmount)
                              Text(
                                selected
                                    ? formatAmount(splitAmountFor(memberId), widget.currency)
                                    : formatAmount(perPersonEqually, widget.currency),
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
                                        _splitType == SplitType.percent ? '%' : currencySymbol(widget.currency),
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 8),
                                    hintStyle: AppTheme.bodyMedium
                                        .copyWith(color: AppTheme.textMuted),
                                  ),
                                ),
                              ),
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
                    onTap: () => _togglePayer(memberId),
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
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
                                  top: -4,
                                  right: -4,
                                  child: GhostBadge(fontSize: 16),
                                ),
                            ],
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(name,
                                style: AppTheme.bodyLarge.copyWith(
                                  fontSize: 16,
                                  color: selected
                                      ? AppTheme.textPrimary
                                      : AppTheme.textMuted,
                                ),
                                overflow: TextOverflow.ellipsis),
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
                                  prefixText: currencySymbol(widget.currency),
                                  contentPadding:
                                      const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 8),
                                  hintStyle: AppTheme.bodyMedium
                                      .copyWith(color: AppTheme.textMuted),
                                ),
                              ),
                            )
                          else if (!_isMultiPayer && _solePayerId == memberId)
                            Text(
                              formatAmount(widget.amount, widget.currency),
                              style: AppTheme.bodyMedium.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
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
                    ? '${formatAmount(remaining, widget.currency)} of payments left to assign'
                    : '${formatAmount(-remaining, widget.currency)} over',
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
        : formatAmount(remaining.abs(), widget.currency);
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
