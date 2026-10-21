import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../models/models.dart';
import '../utils/email.dart';

/// Sign-in is Google or email + password only. Email accounts must verify
/// their address before they can use the app (enforced again in
/// firestore.rules), so every signed-in user has a verified email that ghosts
/// can be claimed against.
class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// OAuth "web client" of the Firebase project (client_type 3 in
  /// google-services.json). Google Sign-In needs it to mint an ID token that
  /// Firebase Auth accepts. Not a secret.
  static const _serverClientId =
      '732778224705-11u0riuqo1cb1dtknefmm8fihdjqgg9h.apps.googleusercontent.com';

  bool _googleReady = false;
  String? _pendingName;

  // ── Stream ───────────────────────────────────────────────
  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  /// Google accounts are always verified; email/password ones only after the
  /// user clicks the link we send.
  bool get isVerified => _auth.currentUser?.emailVerified ?? false;

  // ── Google ───────────────────────────────────────────────
  /// Returns false if the user closed the Google sheet.
  Future<bool> signInWithGoogle() async {
    if (kIsWeb) {
      await _auth.signInWithPopup(GoogleAuthProvider());
      return true;
    }
    final google = GoogleSignIn.instance;
    if (!_googleReady) {
      await google.initialize(serverClientId: _serverClientId);
      _googleReady = true;
    }
    try {
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) throw StateError('Google did not return an ID token');
      await _auth.signInWithCredential(GoogleAuthProvider.credential(idToken: idToken));
      return true;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return false;
      rethrow;
    }
  }

  // ── Email + password ─────────────────────────────────────
  Future<void> signUpWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    _pendingName = name.trim();
    final cred = await _auth.createUserWithEmailAndPassword(
      email: normalizeEmail(email),
      password: password,
    );
    await cred.user!.updateDisplayName(_pendingName);
    await cred.user!.sendEmailVerification();
  }

  Future<void> signInWithEmail({required String email, required String password}) =>
      _auth.signInWithEmailAndPassword(email: normalizeEmail(email), password: password);

  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: normalizeEmail(email));

  Future<void> resendVerification() async {
    await _auth.currentUser?.sendEmailVerification();
  }

  /// Re-reads the Firebase user and refreshes the ID token so a just-clicked
  /// verification link is visible to the app and to Firestore rules.
  Future<bool> reloadVerified() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    await user.reload();
    final fresh = _auth.currentUser;
    if (fresh?.emailVerified ?? false) {
      await fresh!.getIdToken(true);
      return true;
    }
    return false;
  }

  Future<void> signOut() async {
    _pendingName = null;
    if (!kIsWeb && _googleReady) {
      await GoogleSignIn.instance.signOut();
    }
    await _auth.signOut();
  }

  /// Deletes the Firebase Auth account. The `onAuthUserDeleted` Cloud Function
  /// removes the `users/{uid}` profile. Throws [FirebaseAuthException] with
  /// code `requires-recent-login` if the session is too old.
  Future<void> deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) return;
    await user.delete();
    _pendingName = null;
  }

  // ── Profile ──────────────────────────────────────────────
  Future<AppUser> _fetchOrCreateUser(User firebaseUser) async {
    final doc = await _db.collection('users').doc(firebaseUser.uid).get();
    if (doc.exists) {
      return AppUser.fromMap(doc.id, doc.data()!);
    }
    final email = normalizeEmail(firebaseUser.email ?? '');
    final name = [_pendingName, firebaseUser.displayName, email.split('@').first]
        .firstWhere((n) => n != null && n.trim().isNotEmpty, orElse: () => 'User')!
        .trim();
    final appUser = AppUser(
      id: firebaseUser.uid,
      name: name,
      email: email,
      photoUrl: firebaseUser.photoURL,
      createdAt: DateTime.now(),
    );
    await _db.collection('users').doc(appUser.id).set(appUser.toMap());
    return appUser;
  }

  Future<AppUser?> fetchCurrentAppUser() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    final doc = await _db.collection('users').doc(user.uid).get();
    if (!doc.exists) return null;
    return AppUser.fromMap(doc.id, doc.data()!);
  }

  /// Reads the current verified user's profile, creating it on first sign-in,
  /// then asks the server to swap in any ghosts created for their email.
  Future<AppUser> ensureAppUser() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('ensureAppUser called with no signed-in user');
    }
    final result = await _fetchOrCreateUser(user);
    _pendingName = null;
    await claimGhosts();
    return result;
  }

  /// Idempotent; the function reads the verified email from Firebase Auth,
  /// never from the client. Failures are non-fatal (next launch retries).
  Future<int> claimGhosts() async {
    try {
      final res = await FirebaseFunctions.instance.httpsCallable('claimGhosts').call();
      return (res.data as Map?)?['claimed'] as int? ?? 0;
    } catch (e) {
      debugPrint('claimGhosts failed: $e');
      return 0;
    }
  }
}
