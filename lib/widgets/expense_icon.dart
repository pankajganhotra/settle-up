import 'package:material_ui/material_ui.dart';
import '../theme.dart';

class ExpenseIcon extends StatelessWidget {
  final String emoji;
  final double size;

  const ExpenseIcon({super.key, required this.emoji, this.size = 38});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppTheme.surfaceAlt,
        borderRadius: BorderRadius.circular(size * 0.27),
      ),
      alignment: Alignment.center,
      child: Text(emoji, style: TextStyle(fontSize: size * 0.45)),
    );
  }
}
