import 'package:material_ui/material_ui.dart';
import '../theme.dart';
import '../palette.dart';

class SectionHeader extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;

  const SectionHeader({super.key, required this.title, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Text(title, style: AppTheme.headingMedium.copyWith(fontSize: 22, fontWeight: FontWeight.w600, color: context.suText)),
          const Spacer(),
          if (action != null)
            GestureDetector(
              onTap: onAction,
              child: Text(action!, style: AppTheme.bodyMedium.copyWith(fontSize: 16, color: AppTheme.accent, fontWeight: FontWeight.w600)),
            ),
        ],
      ),
    );
  }
}
