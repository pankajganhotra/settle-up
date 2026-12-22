import 'package:material_ui/material_ui.dart';
import '../palette.dart';

class SettleCard extends StatelessWidget {
  final Widget child;

  const SettleCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.suCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.suBorder),
      ),
      padding: const EdgeInsets.all(20),
      child: child,
    );
  }
}
