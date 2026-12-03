import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/app_provider.dart';
import '../theme.dart';

/// Wraps an expense row with a swipe-right-to-reveal Delete action. The action
/// only renders when the current user is allowed to delete the expense
/// (creator or one of the payers — matching the Firestore rule). Falls back
/// to the plain child otherwise.
class ExpenseSlidable extends StatelessWidget {
  final Expense expense;
  final Widget child;

  const ExpenseSlidable({
    super.key,
    required this.expense,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.read<AppProvider>();
    final me = provider.currentUser?.id;
    final canDelete = me != null &&
        (expense.createdBy == me || expense.paidByIds.contains(me));

    if (!canDelete) return child;

    return Slidable(
      key: ValueKey('exp-${expense.id}'),
      endActionPane: ActionPane(
        motion: const DrawerMotion(),
        extentRatio: 0.22,
        children: [
          SlidableAction(
            onPressed: (_) => _confirmAndDelete(context),
            backgroundColor: AppTheme.negative.withValues(alpha: 0.15),
            foregroundColor: AppTheme.negative,
            icon: Icons.delete_outline_rounded,
            label: 'Delete',
            borderRadius: BorderRadius.zero,
          ),
        ],
      ),
      child: child,
    );
  }

  Future<void> _confirmAndDelete(BuildContext context) async {
    HapticFeedback.mediumImpact();
    final messenger = ScaffoldMessenger.of(context);
    final provider = context.read<AppProvider>();
    await provider.softDeleteExpense(expense);
    if (!context.mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text('"${expense.title}" deleted'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => provider.restoreExpense(expense),
        ),
        duration: const Duration(seconds: 5),
      ),
    );
  }
}
