import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'theme.dart';
import 'app_router.dart';
import 'providers/app_provider.dart';

const _useEmulators = bool.fromEnvironment('USE_FIREBASE_EMULATORS');

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_useEmulators) {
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
    await FirebaseAuth.instance
        .setSettings(appVerificationDisabledForTesting: true);
  } else {
    await Firebase.initializeApp();
  }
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
