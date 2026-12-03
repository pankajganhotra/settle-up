import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../theme.dart';
import '../../providers/app_provider.dart';
import '../../models/models.dart';
import '../../utils/currencies.dart';
import '../../utils/split_calculator.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/currency_dropdown.dart';

class AddExpenseScreen extends StatefulWidget {
  final Group? preselectedGroup;
  const AddExpenseScreen({super.key, this.preselectedGroup});

  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends State<AddExpenseScreen> {
  int _step = 0; // 0 = amount+details, 1 = split
  bool _done = false;

  final _amountCtrl = TextEditingController();
  final _titleCtrl = TextEditingController();
  String _emoji = '💰';
  Group? _selectedGroup;
  String _currency = kDefaultCurrency;

  // Latest editor state, kept in sync via SplitEditor.onChanged.
  SplitResult? _splitResult;
  SplitType _splitType = SplitType.equally;
  // Per-payer ledger; length 1 for single-payer, > 1 when multiple people pay.
  List<SplitEntry> _paidByShares = const [];

  static const _emojis = ['💰', '🍜', '🏠', '✈️', '🚗', '🛒', '⚡', '🎉', '🎬', '⛽'];

  @override
  void initState() {
    super.initState();
    _selectedGroup = widget.preselectedGroup;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Default currency from the user's profile, once available.
    final userCcy = context.read<AppProvider>().currentUser?.defaultCurrency;
    if (userCcy != null && userCcy.isNotEmpty && _currency == kDefaultCurrency) {
      _currency = userCcy;
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _titleCtrl.dispose();
    super.dispose();
  }

  double get _amount => double.tryParse(_amountCtrl.text) ?? 0;

  Future<void> _submit() async {
    final provider = context.read<AppProvider>();
    final result = _splitResult;
    if (_selectedGroup == null || result == null || !result.isValid) return;

    await provider.addExpense(
      title: _titleCtrl.text.trim().isEmpty ? 'Expense' : _titleCtrl.text.trim(),
      emoji: _emoji,
      amount: _amount,
      group: _selectedGroup!,
      currency: _currency,
      paidByShares: _paidByShares,
      splits: result.splits,
      splitType: _splitType,
    );

    if (!mounted) return;
    setState(() => _done = true);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: _done ? _buildSuccess() : _buildForm(provider),
      ),
    );
  }

  Widget _buildSuccess() {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80, height: 80,
            decoration: BoxDecoration(
              color: AppTheme.positiveBg,
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.positive.withOpacity(0.3)),
            ),
            child: const Icon(Icons.check_rounded,
                color: AppTheme.positive, size: 36),
          ),
          const SizedBox(height: 20),
          Text('Expense added!', style: AppTheme.headingMedium),
          const SizedBox(height: 8),
          Text(
            'Split ${formatAmount(_amount, _currency)} for "${_titleCtrl.text.isEmpty ? 'Expense' : _titleCtrl.text}" added successfully.',
            style: AppTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          PrimaryButton(label: 'Done', onTap: () => Navigator.pop(context)),
        ],
      ),
    );
  }

  Widget _buildForm(AppProvider provider) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Row(
            children: [
              GestureDetector(
                onTap: () => _step == 0
                    ? Navigator.pop(context)
                    : setState(() => _step = 0),
                child: Text(
                  _step == 0 ? 'Cancel' : '← Back',
                  style: AppTheme.bodyMedium,
                ),
              ),
              const Spacer(),
              Text('Add Expense',
                  style: AppTheme.bodyLarge.copyWith(fontWeight: FontWeight.w600)),
              const Spacer(),
              const SizedBox(width: 60),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  height: 3,
                  decoration: BoxDecoration(
                    color: AppTheme.accent,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Container(
                  height: 3,
                  decoration: BoxDecoration(
                    color: _step >= 1 ? AppTheme.accent : AppTheme.surface,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: _step == 0 ? _buildStep1(provider) : _buildStep2(provider),
          ),
        ),
      ],
    );
  }

  Widget _buildStep1(AppProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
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
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}'))
                  ],
                  style: AppTheme.displayLarge.copyWith(fontSize: 48),
                  decoration: const InputDecoration(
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
                width: 50, height: 50,
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.border),
                ),
                alignment: Alignment.center,
                child: Text(_emoji, style: const TextStyle(fontSize: 22)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppTextField(hint: "What's this for?", controller: _titleCtrl),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text('GROUP', style: AppTheme.sectionTitle),
        const SizedBox(height: 10),
        if (provider.groups.isEmpty)
          Text('No groups yet — create one first', style: AppTheme.bodyMedium)
        else
          Wrap(
            spacing: 8, runSpacing: 8,
            children: provider.groups.map((g) {
              final sel = _selectedGroup?.id == g.id;
              return GestureDetector(
                onTap: () => setState(() => _selectedGroup = g),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: sel ? AppTheme.accent : AppTheme.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: sel ? AppTheme.accent : AppTheme.border),
                  ),
                  child: Text(
                    '${g.emoji} ${g.name}',
                    style: TextStyle(
                      color: sel ? const Color(0xFF111111) : AppTheme.textSecondary,
                      fontSize: 13, fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        const SizedBox(height: 32),
        PrimaryButton(
          label: 'Next →',
          onTap: (_amountCtrl.text.isNotEmpty && _selectedGroup != null && _amount > 0)
              ? () => setState(() => _step = 1)
              : null,
        ),
      ],
    );
  }

  Widget _buildStep2(AppProvider provider) {
    final liveGroup = _selectedGroup == null
        ? null
        : provider.groups.firstWhere(
            (g) => g.id == _selectedGroup!.id,
            orElse: () => _selectedGroup!,
          );
    if (liveGroup == null) return const SizedBox.shrink();

    final me = provider.currentUser!.id;
    final allNonPayers = liveGroup.memberIds
        .where((id) => id != me)
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        SplitEditor(
          // Re-key on group + amount so the editor resets controllers if
          // the user backs out and changes the amount or group.
          key: ValueKey('${liveGroup.id}-${_amount.toStringAsFixed(2)}'),
          amount: _amount,
          payerId: me,
          allNonPayerMemberIds: allNonPayers,
          initialSplitType: _splitType,
          onChanged: (result, type, paidByShares) {
            _splitResult = result;
            _splitType = type;
            _paidByShares = paidByShares;
            // Rebuild the parent so the Save button reflects validity.
            if (mounted) setState(() {});
          },
          trailing: TextButton.icon(
            onPressed: () => _addMemberToGroup(liveGroup),
            icon: const Icon(Icons.person_add_outlined,
                size: 16, color: AppTheme.textSecondary),
            label: Text('Add member',
                style: AppTheme.bodyMedium
                    .copyWith(color: AppTheme.textSecondary)),
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              alignment: Alignment.centerLeft,
            ),
          ),
        ),
        const SizedBox(height: 20),
        PrimaryButton(
          label: 'Add Expense',
          onTap: (_splitResult?.isValid ?? false) ? _submit : null,
          loading: provider.isLoading,
        ),
      ],
    );
  }

  Future<void> _addMemberToGroup(Group group) async {
    final picked = await showMemberPicker(
      context,
      excludeUids: group.memberIds.toSet(),
      title: 'Add to ${group.name}',
    );
    if (picked == null || !mounted) return;
    final provider = context.read<AppProvider>();
    // Seed the cache immediately so the ghost shows up in the split editor
    // before refreshBalances completes (and even though they have no balance).
    provider.cacheParticipant(picked);
    try {
      await provider.firestoreService.groups
          .addMemberToGroup(group.id, picked.id);
      await provider.refreshBalances();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to add: $e')),
      );
    }
  }

  void _showEmojiPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: const BoxDecoration(
          color: Color(0xFF181818),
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
              spacing: 10, runSpacing: 10,
              children: _emojis
                  .map((e) => GestureDetector(
                        onTap: () {
                          setState(() => _emoji = e);
                          Navigator.pop(context);
                        },
                        child: Container(
                          width: 52, height: 52,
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
