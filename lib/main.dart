import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'theme.dart';
import 'app_router.dart';
import 'providers/app_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Diagnostic logs include user ids/names; keep them out of release logcat.
  if (kReleaseMode) debugPrint = (String? message, {int? wrapWidth}) {};
  await Firebase.initializeApp();
  runApp(const SettleUpApp());
}

class SettleUpApp extends StatelessWidget {
  const SettleUpApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppProvider(),
      child: Consumer<AppProvider>(
        builder: (_, provider, __) => MaterialApp(
          title: 'SettleUp',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: provider.themeMode,
          home: const AppRouter(),
        ),
      ),
    );
  }
}
