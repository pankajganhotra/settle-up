import 'package:material_ui/material_ui.dart';
import '../theme.dart';
import 'bottom_sheet_scaffold.dart';

/// Destructive-action confirmation sheet. Resolves to `true` when the user
/// confirms, `false` (or null) on cancel.
///
/// Use via [showConfirmSheet], which returns `Future<bool>`.
class ConfirmSheet extends StatelessWidget {
  final String title;
  final String? body;
  final String confirmLabel;
  final String cancelLabel;
  final bool destructive;

  const ConfirmSheet({
    super.key,
    required this.title,
    this.body,
    this.confirmLabel = 'Confirm',
    this.cancelLabel = 'Cancel',
    this.destructive = true,
  });

  @override
  Widget build(BuildContext context) {
    final btnColor = destructive ? AppTheme.negative : AppTheme.accent;
    return BottomSheetScaffold(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: AppTheme.headingMedium, textAlign: TextAlign.center),
          if (body != null) ...[
            const SizedBox(height: 10),
            Text(body!, style: AppTheme.bodyMedium, textAlign: TextAlign.center),
          ],
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: btnColor,
                foregroundColor: const Color(0xFF111111),
              ),
              onPressed: () => Navigator.pop(context, true),
              child: Text(confirmLabel),
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(cancelLabel,
                style: AppTheme.bodyMedium.copyWith(color: AppTheme.textSecondary)),
          ),
        ],
      ),
    );
  }
}

Future<bool> showConfirmSheet(
  BuildContext context, {
  required String title,
  String? body,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
  bool destructive = true,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (_) => ConfirmSheet(
      title: title,
      body: body,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      destructive: destructive,
    ),
  );
  return result ?? false;
}
