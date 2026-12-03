import 'package:material_ui/material_ui.dart';
import '../theme.dart';

class GroupTag extends StatelessWidget {
  final String label;

  const GroupTag({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFF222222),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label, style: AppTheme.labelSmall.copyWith(fontSize: 10)),
    );
  }
}
