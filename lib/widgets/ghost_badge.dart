import 'package:material_ui/material_ui.dart';
import '../theme.dart';

/// Small pill rendered next to ghost (placeholder) users.
/// A ghost is a `users/{uid}` doc with `isGhost: true` — created by an
/// inviter on behalf of someone who hasn't signed up yet.
class GhostBadge extends StatelessWidget {
  final double fontSize;
  const GhostBadge({super.key, this.fontSize = 9});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.border),
      ),
      child: Text(
        '📲 ghost',
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
          color: AppTheme.textMuted,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}
