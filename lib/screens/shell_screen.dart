import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'home_screen.dart';
import 'groups/groups_screen.dart';
import 'friends/friends_screen.dart';
import 'activity_screen.dart';
import './expense/add_expense_screen.dart';
import '../theme.dart';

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
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: ShellScreen.tabIndex.value);
    ShellScreen.tabIndex.addListener(_syncPageFromTabIndex);
  }

  @override
  void dispose() {
    ShellScreen.tabIndex.removeListener(_syncPageFromTabIndex);
    _pageController.dispose();
    super.dispose();
  }

  // tabIndex changed externally (e.g. "See all" link) → animate page
  void _syncPageFromTabIndex() {
    final target = ShellScreen.tabIndex.value;
    if (_pageController.hasClients &&
        _pageController.page?.round() != target) {
      _pageController.animateToPage(
        target,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeInOut,
      );
    }
  }

  // Bottom nav tap
  void _onTap(int i) {
    HapticFeedback.lightImpact();
    ShellScreen.tabIndex.value = i;
  }

  // Swipe completed → sync tabIndex
  void _onPageChanged(int i) {
    if (ShellScreen.tabIndex.value != i) {
      HapticFeedback.selectionClick();
      ShellScreen.tabIndex.value = i;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: ShellScreen.tabIndex,
      builder: (context, index, _) {
        return Scaffold(
          backgroundColor: AppTheme.bg,
          body: PageView(
            controller: _pageController,
            onPageChanged: _onPageChanged,
            // Physics with a light spring feel
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            children: const [
              HomeScreen(),
              GroupsScreen(),
              FriendsScreen(),
              ActivityScreen(),
            ],
          ),
          floatingActionButton:
              _AddButton(onTap: () => _showAddExpense(context)),
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerDocked,
          bottomNavigationBar: _BottomNav(index: index, onTap: _onTap),
        );
      },
    );
  }

  void _showAddExpense(BuildContext context) {
    HapticFeedback.mediumImpact();
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const AddExpenseScreen(),
        transitionsBuilder: (_, anim, __, child) => SlideTransition(
          position: Tween(begin: const Offset(0, 1), end: Offset.zero)
              .animate(
                  CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
          child: child,
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  final VoidCallback onTap;
  const _AddButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 52,
        height: 52,
        decoration: const BoxDecoration(
          color: AppTheme.accent,
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.add, color: Color(0xFF111111), size: 26),
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;

  const _BottomNav({required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return BottomAppBar(
      color: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      notchMargin: 8,
      shape: const CircularNotchedRectangle(),
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          color: AppTheme.bg,
          boxShadow: AppTheme.navShadow,
          border: const Border(
            top: BorderSide(color: Color(0xFF1E1E1E), width: 1)),
        ),
        child: Row(
          children: [
            _NavItem(icon: Icons.home_outlined,         activeIcon: Icons.home_rounded,          label: 'Home',     active: index == 0, onTap: () => onTap(0)),
            _NavItem(icon: Icons.group_outlined,        activeIcon: Icons.group_rounded,         label: 'Groups',   active: index == 1, onTap: () => onTap(1)),
            const Spacer(),
            _NavItem(icon: Icons.people_outlined,       activeIcon: Icons.people_rounded,        label: 'Friends',  active: index == 2, onTap: () => onTap(2)),
            _NavItem(icon: Icons.receipt_long_outlined, activeIcon: Icons.receipt_long_rounded,  label: 'Activity', active: index == 3, onTap: () => onTap(3)),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              active ? activeIcon : icon,
              color: active ? AppTheme.textPrimary : AppTheme.textMuted,
              size: 22,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w500,
                color: active ? AppTheme.textPrimary : AppTheme.textMuted,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
