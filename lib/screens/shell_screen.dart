import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';
import 'home_screen.dart';
import 'groups/groups_screen.dart';
import 'friends/friends_screen.dart';
import 'activity_screen.dart';
import './expense/add_expense_screen.dart';

class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key});

  /// Drives the bottom-nav selection. Public so screens stacked deeper than
  /// the shell (e.g. HomeScreen's "See all" → Activity) can switch tabs
  /// without a Navigator push that would cover the shell chrome.
  static final ValueNotifier<int> tabIndex = ValueNotifier<int>(0);

  static const int homeTab     = 0;
  static const int groupsTab   = 1;
  static const int friendsTab  = 2;
  static const int activityTab = 3;

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: ShellScreen.tabIndex,
      builder: (context, index, _) => TvcAppShell(
        index: index,
        onIndex: (i) => ShellScreen.tabIndex.value = i,
        destinations: const [
          TvcDestination(icon: Icons.home_outlined, selectedIcon: Icons.home_rounded, label: 'Home'),
          TvcDestination(icon: Icons.group_outlined, selectedIcon: Icons.group_rounded, label: 'Groups'),
          TvcDestination(icon: Icons.people_outlined, selectedIcon: Icons.people_rounded, label: 'Friends'),
          TvcDestination(icon: Icons.receipt_long_outlined, selectedIcon: Icons.receipt_long_rounded, label: 'Activity'),
        ],
        tabs: const [HomeScreen(), GroupsScreen(), FriendsScreen(), ActivityScreen()],
        centre: TvcCentreAction(
          icon: Icons.add_rounded,
          tooltip: 'Add expense',
          onPressed: () {
            TvcHaptics.play(TvcHaptic.medium);
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AddExpenseScreen(), fullscreenDialog: true));
          },
        ),
      ),
    );
  }
}
