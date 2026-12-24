import 'package:material_ui/material_ui.dart';
import '../palette.dart';

class CapsuleDest {
  final IconData icon, selectedIcon;
  final String label;
  const CapsuleDest(this.icon, this.selectedIcon, this.label);
}

/// Floating pill nav (inset 16, height 68).
class CapsuleNavBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onIndex;
  final List<CapsuleDest> items;
  const CapsuleNavBar({super.key, required this.index, required this.onIndex, required this.items});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      height: 68,
      decoration: BoxDecoration(
        color: context.suChip,
        borderRadius: BorderRadius.circular(34),
        border: Border.all(color: context.suBorder),
      ),
      child: Row(children: [
        for (var i = 0; i < items.length; i++)
          Expanded(
            child: Semantics(
              button: true,
              selected: i == index,
              label: items[i].label,
              excludeSemantics: true,
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () => onIndex(i),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(i == index ? items[i].selectedIcon : items[i].icon, color: i == index ? cs.primary : context.suMuted, size: 26),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(items[i].label,
                        style: TextStyle(fontSize: 13, fontWeight: i == index ? FontWeight.w600 : FontWeight.w400, color: i == index ? cs.primary : context.suMuted)),
                  ),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}
