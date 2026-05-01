import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'theme.dart';
import 'providers/app_provider.dart';
import 'screens/auth/login_screen.dart';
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
        AppState.authenticated  => const ShellScreen(),
      },
    );
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('SettleUp', style: AppTheme.headingLarge.copyWith(fontSize: 32)),
            const SizedBox(height: 32),
            const SizedBox(
              width: 24, height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation(AppTheme.textMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
