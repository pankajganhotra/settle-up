import 'package:material_ui/material_ui.dart';
import '../widgets/capsule_nav.dart';
import 'home_screen.dart';
import 'groups/groups_screen.dart';
import 'friends/friends_screen.dart';
import 'activity_screen.dart';

class ShellScreen extends StatelessWidget {
  const ShellScreen({super.key});

  /// Drives the nav selection. Public so deeper screens can switch tabs without a Navigator push.
  static final ValueNotifier<int> tabIndex = ValueNotifier<int>(0);

  static const int homeTab     = 0;
  static const int groupsTab   = 1;
  static const int friendsTab  = 2;
  static const int activityTab = 3;

  static const _tabs = [HomeScreen(), GroupsScreen(), FriendsScreen(), ActivityScreen()];

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: tabIndex,
      builder: (context, index, _) => Scaffold(
        body: IndexedStack(index: index, children: _tabs),
        bottomNavigationBar: SafeArea(
          child: CapsuleNavBar(
            index: index,
            onIndex: (i) => tabIndex.value = i,
            items: const [
              CapsuleDest(Icons.home_outlined, Icons.home_rounded, 'Home'),
              CapsuleDest(Icons.group_outlined, Icons.group_rounded, 'Groups'),
              CapsuleDest(Icons.people_outlined, Icons.people_rounded, 'Friends'),
              CapsuleDest(Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Activity'),
            ],
          ),
        ),
      ),
    );
  }
}
