import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'theme.dart';
import 'providers/app_provider.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/verify_email_screen.dart';
import 'screens/shell_screen.dart';

class AppRouter extends StatelessWidget {
  const AppRouter({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppProvider>().appState;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: switch (state) {
        AppState.loading        => const SplashScreen(),
        AppState.unauthenticated => const LoginScreen(),
        AppState.needsVerification => const VerifyEmailScreen(),
        AppState.authenticated  => const ShellScreen(),
      },
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  static const _text = 'SettleUp';

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      duration: const Duration(milliseconds: 1800),
      vsync: this,
    )..forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Animation<double> _charAnim(int i) {
    final start = (i / _text.length) * 0.55;
    final end = start + 0.45;
    return CurvedAnimation(
      parent: _ctrl,
      curve: Interval(start, end, curve: Curves.easeOutBack),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(_text.length, (i) {
                final anim = _charAnim(i);
                return AnimatedBuilder(
                  animation: anim,
                  builder: (_, __) => Transform.translate(
                    offset: Offset(0, 28 * (1 - anim.value)),
                    child: Opacity(
                      opacity: anim.value.clamp(0.0, 1.0),
                      child: Text(
                        _text[i],
                        style: AppTheme.headingLarge.copyWith(
                          fontSize: 42,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.5,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 48),
            AnimatedBuilder(
              animation: _ctrl,
              builder: (_, __) {
                final opacity = ((_ctrl.value - 0.75) * 4).clamp(0.0, 1.0);
                return Opacity(
                  opacity: opacity,
                  child: const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.5,
                      valueColor: AlwaysStoppedAnimation(AppTheme.textMuted),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
