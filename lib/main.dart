import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:provider/provider.dart';
import 'theme.dart';
import 'app_router.dart';
import 'providers/app_provider.dart';
import 'firebase_options.dart';
import 'widgets/web_frame.dart';

const _useEmulators = bool.fromEnvironment('USE_FIREBASE_EMULATORS');

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_useEmulators) {
    // Screenshot / e2e builds only: talk to local Firebase emulators.
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'fake-api-key',
        appId: '1:1234567890:web:e2e0000000000000',
        messagingSenderId: '1234567890',
        projectId: 'demo-settleup',
        authDomain: 'localhost',
      ),
    );
    await FirebaseAuth.instance.useAuthEmulator('localhost', 9099);
    FirebaseFirestore.instance.useFirestoreEmulator('localhost', 8190);
    await FirebaseAuth.instance.setSettings(appVerificationDisabledForTesting: true);
  } else if (kIsWeb) {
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
          builder: (_, child) => _BrightnessSync(child: WebFrame(child: child ?? const SizedBox.shrink())),
          home: const AppRouter(),
        ),
      ),
    );
  }
}

/// Feeds the active brightness to [AppTheme]'s colour getters and, when it flips,
/// rebuilds the whole tree once so widgets that read them pick up the change.
class _BrightnessSync extends StatefulWidget {
  const _BrightnessSync({required this.child});
  final Widget child;
  @override
  State<_BrightnessSync> createState() => _BrightnessSyncState();
}

class _BrightnessSyncState extends State<_BrightnessSync> {
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark != AppTheme.isDark) {
      AppTheme.isDark = dark;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        void mark(Element e) {
          e.markNeedsBuild();
          e.visitChildren(mark);
        }
        (context as Element).visitChildren(mark);
      });
    }
    return widget.child;
  }
}
