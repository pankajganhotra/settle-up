import 'package:tvc_core/tvc_core.dart' show TvcFeedback;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:settle_up/theme.dart';
import 'package:settle_up/providers/app_provider.dart';
import 'package:settle_up/models/models.dart';
import 'package:settle_up/utils/split_calculator.dart';
import 'package:settle_up/widgets/common_widgets.dart';
import 'package:settle_up/widgets/currency_dropdown.dart';

class EditExpenseScreen extends StatefulWidget {
  final Expense expense;
  const EditExpenseScreen({super.key, required this.expense});

  @override
  State<EditExpenseScreen> createState() => _EditExpenseScreenState();
}

class _EditExpenseScreenState extends State<EditExpenseScreen> {
  late final TextEditingController _amountCtrl;
  late final TextEditingController _titleCtrl;
  late String _emoji;
  late SplitType _splitType;
  late String _currency;

  SplitResult? _splitResult;
  // Mirrors editor's onChanged third arg. Always non-empty after first emit.
  List<SplitEntry> _paidByShares = const [];

  static const _emojis = [
    '💰',
    '🍜',
    '🏠',
    '✈️',
    '🚗',
    '🛒',
    '⚡',
    '🎉',
    '🎬',
    '⛽'
  ];

  @override
  void initState() {
    super.initState();
    _amountCtrl =
        TextEditingController(text: widget.expense.amount.toStringAsFixed(2));
    _titleCtrl = TextEditingController(text: widget.expense.title);
    _emoji = widget.expense.emoji;
    _splitType = widget.expense.splitType;
    _currency = widget.expense.currency;
    _paidByShares = widget.expense.paidByShares;
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _titleCtrl.dispose();
    super.dispose();
  }

  double get _amount => double.tryParse(_amountCtrl.text) ?? 0;

  /// Build the initial raw values map for SplitEditor, including the payer.
  /// For Exact: dollar amounts. For Percent: percentages relative to total.
  /// For Equally: empty (the editor auto-computes). `splits` is the full
  /// per-consumer ledger so every participant gets a row.
  Map<String, double> _initialRawValuesFor(SplitType type, Expense e) {
    if (type == SplitType.equally) return const {};
    final consumers = e.splits;
    if (type == SplitType.exact) {
      return {for (final c in consumers) c.userId: c.amount};
    }
    if (e.amount <= 0) return const {};
    return {
      for (final c in consumers) c.userId: c.amount / e.amount * 100,
    };
  }

  Future<void> _save() async {
    final provider = context.read<AppProvider>();
    final result = _splitResult;
    if (_amount <= 0) {
      TvcFeedback.done(context, 'Enter an amount above 0, like 250');
      return;
    }
    if (result == null || !result.isValid) {
      TvcFeedback.done(context, 'The split does not add up to the total yet. Check the amounts.');
      return;
    }

    try {
      await provider.updateExpense(
        original: widget.expense,
        title:
            _titleCtrl.text.trim().isEmpty ? 'Expense' : _titleCtrl.text.trim(),
        emoji: _emoji,
        amount: _amount,
        currency: _currency,
        paidByShares: _paidByShares,
        splits: result.splits,
        splitType: _splitType,
      );
    } catch (e) {
      if (mounted) TvcFeedback.failed(context, e, action: 'save the expense');
      return;
    }
    if (!mounted) return;
    TvcFeedback.done(context, 'Expense saved');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final me = provider.currentUser?.id;
    final expense = widget.expense;

    final canEdit = me != null &&
        (me == expense.createdBy || expense.paidByIds.contains(me));
    if (!canEdit) {
      // Defensive: caller should only push this for the creator or a payer.
      return Scaffold(
        backgroundColor: AppTheme.bg,
        body: Center(
          child: Text('Only the creator or a payer can edit this expense.',
              style: AppTheme.bodyMedium),
        ),
      );
    }

    final liveGroup =
        provider.groups.where((g) => g.id == expense.groupId).firstOrNull;
    final allNonPayers = (liveGroup?.memberIds ?? [me])
        .where((id) => id != me)
        .toList(growable: false);

    final canSave = (_splitResult?.isValid ?? false) && _amount > 0;

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Text('Cancel', style: AppTheme.bodyMedium),
                  ),
                  const Spacer(),
                  Text('Edit Expense',
                      style: AppTheme.bodyLarge
                          .copyWith(fontWeight: FontWeight.w600)),
                  const Spacer(),
                  GestureDetector(
                    onTap: provider.isLoading ? null : _save,
                    child: Text(
                      'Save',
                      style: AppTheme.bodyMedium.copyWith(
                        color: canSave ? AppTheme.accent : AppTheme.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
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
                    Text('AMOUNT', style: AppTheme.sectionTitle),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceAlt,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          CurrencyDropdown(
                            value: _currency,
                            onChanged: (v) => setState(() => _currency = v),
                          ),
                          const SizedBox(width: 8),
                          IntrinsicWidth(
                            child: TextField(
                              controller: _amountCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                    RegExp(r'^\d+\.?\d{0,2}'))
                              ],
                              style:
                                  AppTheme.displayLarge.copyWith(fontSize: 48),
                              decoration: InputDecoration(
                                hintText: '0.00',
                                border: InputBorder.none,
                                filled: false,
                                contentPadding: EdgeInsets.zero,
                                hintStyle: TextStyle(
                                    color: AppTheme.textMuted,
                                    fontSize: 48,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -2),
                              ),
                              textAlign: TextAlign.center,
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text('DESCRIPTION', style: AppTheme.sectionTitle),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        GestureDetector(
                          onTap: _showEmojiPicker,
                          child: Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              color: AppTheme.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.border),
                            ),
                            alignment: Alignment.center,
                            child: Text(_emoji,
                                style: const TextStyle(fontSize: 22)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: AppTextField(
                              hint: "What's this for?", controller: _titleCtrl),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    SplitEditor(
                      // Re-key on splitType + amount so internal controllers
                      // reset cleanly when the user changes either.
                      key: ValueKey(
                          '${_splitType.name}-${_amount.toStringAsFixed(2)}'),
                      amount: _amount,
                      currency: _currency,
                      payerId: me,
                      allNonPayerMemberIds: allNonPayers,
                      initialSplitType: _splitType,
                      initialRawValues:
                          _initialRawValuesFor(_splitType, expense),
                      initialSelectedNonPayerIds:
                          _initialSelectedNonPayers(allNonPayers, expense),
                      initialPaidByShares: expense.paidByShares,
                      initialIncludesSelfAsConsumer:
                          expense.splits.any((s) => s.userId == me),
                      onChanged: (result, type, paidByShares) {
                        _splitResult = result;
                        _splitType = type;
                        _paidByShares = paidByShares;
                        if (mounted) setState(() {});
                      },
                    ),
                    const SizedBox(height: 24),
                    PrimaryButton(
                      label: 'Save changes',
                      onTap: _save,
                      loading: provider.isLoading,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Empty = all non-payers selected. If the original split covered every
  /// non-payer in the current group, return empty so the editor's "all"
  /// shortcut applies. Otherwise return the explicit set of consumer userIds
  /// among the editor's non-payer members (the editor anchors on `me` and
  /// always includes them).
  Set<String> _initialSelectedNonPayers(List<String> allNonPayers, Expense e) {
    final allowed = allNonPayers.toSet();
    final selected = e.splits
        .map((c) => c.userId)
        .where(allowed.contains)
        .toSet();
    if (selected.length == allNonPayers.length) return const {};
    return selected;
  }

  void _showEmojiPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
                child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                        color: AppTheme.border,
                        borderRadius: BorderRadius.circular(4)))),
            const SizedBox(height: 20),
            Text('Choose icon', style: AppTheme.headingMedium),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _emojis
                  .map((e) => GestureDetector(
                        onTap: () {
                          setState(() => _emoji = e);
                          Navigator.pop(context);
                        },
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: e == _emoji
                                ? AppTheme.accent.withOpacity(0.15)
                                : AppTheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: e == _emoji
                                    ? AppTheme.accent
                                    : Colors.transparent),
                          ),
                          alignment: Alignment.center,
                          child: Text(e, style: const TextStyle(fontSize: 24)),
                        ),
                      ))
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}
