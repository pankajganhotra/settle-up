import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tvc_core/tvc_core.dart';
import '../../models/models.dart';
import '../../providers/app_provider.dart';
import '../../utils/currencies.dart';
import '../../utils/split_calculator.dart';
import '../../widgets/currency_dropdown.dart';
import '../../widgets/member_picker_sheet.dart';
import '../../widgets/split_editor.dart';

/// Add expense as a three-step sheet (amount, split, confirm). Saving plays the success haptic.
Future<void> showAddExpenseSheet(BuildContext context, {Group? preselectedGroup}) {
  final provider = context.read<AppProvider>();
  final draft = _ExpenseDraft(preselectedGroup);
  final ccy = provider.currentUser?.defaultCurrency;
  if (ccy != null && ccy.isNotEmpty) draft.currency = ccy;
  if (draft.group == null && provider.groups.length == 1) draft.group = provider.groups.first;
  Widget live(Widget Function(BuildContext) b) =>
      ListenableBuilder(listenable: draft, builder: (c, _) => b(c));
  return TvcPagedSheet.show(context, pages: [
    TvcSheetPage(
      title: 'Add expense',
      primaryLabel: 'Next',
      onPrimary: () async {
        if (draft.step1Valid) return true;
        draft.showErrors = true;
        draft.refresh();
        if (draft.amount <= 0) draft.amountFocus.requestFocus();
        return false;
      },
      child: live((c) => _AmountStep(draft: draft)),
    ),
    TvcSheetPage(
      title: 'Split',
      primaryLabel: 'Next',
      onPrimary: () async {
        if (draft.splitResult?.isValid ?? false) return true;
        TvcFeedback.done(context, 'The split does not add up to the total yet. Check the amounts.');
        return false;
      },
      child: live((c) => _SplitStep(draft: draft)),
    ),
    TvcSheetPage(
      title: 'Confirm',
      primaryLabel: 'Add expense',
      onPrimary: () async {
        try {
          await draft.save(context.read<AppProvider>());
          if (context.mounted) TvcFeedback.done(context, 'Expense added');
          return true;
        } catch (e) {
          if (context.mounted) {
            TvcFeedback.failed(context, e, action: 'save the expense');
          }
          return false;
        }
      },
      child: live((c) => _ConfirmStep(draft: draft)),
    ),
  ]);
}

class _ExpenseDraft extends ChangeNotifier {
  _ExpenseDraft(this.group);
  Group? group;
  final amountCtrl = TextEditingController();
  final titleCtrl = TextEditingController();
  final amountFocus = FocusNode();
  bool showErrors = false;
  String? get amountError => !showErrors || amount > 0 ? null : (amountCtrl.text.trim().isEmpty ? 'Enter an amount' : 'Enter an amount above 0, like 250');
  String? get groupError => !showErrors || group != null ? null : 'Pick a group';
  String emoji = '💰';
  String currency = kDefaultCurrency;
  SplitResult? splitResult;
  SplitType splitType = SplitType.equally;
  List<SplitEntry> paidByShares = const [];

  double get amount => double.tryParse(amountCtrl.text) ?? 0;
  bool get step1Valid => amount > 0 && group != null;

  void refresh() => notifyListeners();

  void update(VoidCallback f) {
    f();
    notifyListeners();
  }

  Future<void> save(AppProvider provider) async {
    final r = splitResult;
    if (group == null || r == null || !r.isValid) throw StateError('Split is not valid');
    await provider.addExpense(
      title: titleCtrl.text.trim().isEmpty ? 'Expense' : titleCtrl.text.trim(),
      emoji: emoji,
      amount: amount,
      group: group!,
      currency: currency,
      paidByShares: paidByShares,
      splits: r.splits,
      splitType: splitType,
    );
  }
}

const _emojis = ['💰', '🍜', '🏠', '✈️', '🚗', '🛒', '⚡', '🎉', '🎬', '⛽'];

class _AmountStep extends StatelessWidget {
  final _ExpenseDraft draft;
  const _AmountStep({required this.draft});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
            decoration: BoxDecoration(color: cs.surfaceContainerLow, borderRadius: BorderRadius.circular(16)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CurrencyDropdown(value: draft.currency, onChanged: (v) => draft.update(() => draft.currency = v)),
                const SizedBox(width: 8),
                IntrinsicWidth(
                  child: TextField(
                    controller: draft.amountCtrl,
                    focusNode: draft.amountFocus,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}'))],
                    style: text.displayMedium?.copyWith(fontWeight: FontWeight.w700),
                    decoration: const InputDecoration(
                      hintText: '0.00',
                      border: InputBorder.none,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                    ),
                    textAlign: TextAlign.center,
                    onChanged: (_) => draft.refresh(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              InkWell(
                onTap: () => _pickEmoji(context),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: cs.outlineVariant),
                  ),
                  alignment: Alignment.center,
                  child: Semantics(label: 'Choose icon', child: Text(draft.emoji, style: const TextStyle(fontSize: 24))),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: draft.titleCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(hintText: "What's this for?"),
                ),
              ),
            ],
          ),
          if (draft.amountError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(draft.amountError!, style: text.bodyMedium?.copyWith(color: cs.error)),
            ),
          const SizedBox(height: 16),
          Text('Group', style: text.titleSmall),
          const SizedBox(height: 8),
          if (draft.groupError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(draft.groupError!, style: text.bodyMedium?.copyWith(color: cs.error)),
            ),
          if (provider.groups.isEmpty)
            Text('No groups yet. Create one first.', style: text.bodyMedium)
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final g in provider.groups)
                  ChoiceChip(
                    label: Text('${g.emoji} ${g.name}'),
                    selected: draft.group?.id == g.id,
                    onSelected: (_) => draft.update(() => draft.group = g),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  void _pickEmoji(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (c) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final e in _emojis)
              InkWell(
                onTap: () {
                  draft.update(() => draft.emoji = e);
                  Navigator.pop(c);
                },
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(width: 56, height: 56, child: Center(child: Text(e, style: const TextStyle(fontSize: 26)))),
              ),
          ],
        ),
      ),
    );
  }
}

class _SplitStep extends StatelessWidget {
  final _ExpenseDraft draft;
  const _SplitStep({required this.draft});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final g = draft.group;
    if (g == null) return const SizedBox.shrink();
    final live = provider.groups.firstWhere((x) => x.id == g.id, orElse: () => g);
    final me = provider.currentUser!.id;
    final others = live.memberIds.where((id) => id != me).toList(growable: false);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: SplitEditor(
        key: ValueKey('${live.id}-${draft.amount.toStringAsFixed(2)}-${draft.currency}'),
        amount: draft.amount,
        currency: draft.currency,
        payerId: me,
        allNonPayerMemberIds: others,
        initialSplitType: draft.splitType,
        onChanged: (result, type, paid) {
          draft.splitResult = result;
          draft.splitType = type;
          draft.paidByShares = paid;
        },
        trailing: TextButton.icon(
          onPressed: () => _addMember(context, live),
          icon: const Icon(Icons.person_add_outlined, size: 18),
          label: const Text('Add member'),
        ),
      ),
    );
  }

  Future<void> _addMember(BuildContext context, Group group) async {
    final picked = await showMemberPicker(context, excludeUids: group.memberIds.toSet(), title: 'Add to ${group.name}');
    if (picked == null || !context.mounted) return;
    final provider = context.read<AppProvider>();
    provider.cacheParticipant(picked);
    try {
      await provider.firestoreService.groups.addMemberToGroup(group.id, picked.id);
      await provider.refreshBalances();
    } catch (e) {
      if (!context.mounted) return;
      TvcFeedback.failed(context, e, action: 'add that person');
    }
  }
}

class _ConfirmStep extends StatelessWidget {
  final _ExpenseDraft draft;
  const _ConfirmStep({required this.draft});

  @override
  Widget build(BuildContext context) {
    final provider = context.read<AppProvider>();
    final text = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final title = draft.titleCtrl.text.trim().isEmpty ? 'Expense' : draft.titleCtrl.text.trim();
    final splits = draft.splitResult?.splits ?? const <SplitEntry>[];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${draft.emoji} $title', style: text.titleLarge),
          const SizedBox(height: 4),
          Text(formatAmount(draft.amount, draft.currency),
              style: text.displaySmall?.copyWith(fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()])),
          const SizedBox(height: 4),
          Text('in ${draft.group?.name ?? ''}', style: text.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 16),
          for (final s in splits)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(child: Text(provider.userById(s.userId)?.name ?? 'Member', style: text.bodyLarge)),
                  Text(formatAmount(s.amount, draft.currency), style: text.bodyLarge),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
