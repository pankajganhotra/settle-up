import 'package:material_ui/material_ui.dart';
import '../palette.dart';

/// Inset rounded hero panel (margin 12, radius 36). One of only two rounded containers in the app.
class StageCard extends StatelessWidget {
  final Widget child;
  const StageCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 12),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(36),
          gradient: RadialGradient(center: const Alignment(0, -.6), radius: 1.1, colors: context.suStage),
        ),
        child: child,
      );
}
