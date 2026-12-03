import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:provider/provider.dart';
import 'theme.dart';
import 'app_router.dart';
import 'providers/app_provider.dart';
import 'firebase_options.dart';
import 'widgets/web_frame.dart';
import 'intro_pages.dart';
import 'package:tvc_core/tvc_core.dart' show TvcOnboardingGate;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: 100 * 1024 * 1024,
    );
  } else {
    await Firebase.initializeApp();
  }
  // Diagnostic logs include user ids/names; keep them out of release logcat.
  if (kReleaseMode) debugPrint = (String? message, {int? wrapWidth}) {};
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
          builder: (_, child) => WebFrame(child: child ?? const SizedBox.shrink()),
          home: const TvcOnboardingGate(pages: introPages, child: AppRouter()),
        ),
      ),
    );
  }
}
