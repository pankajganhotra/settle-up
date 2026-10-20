import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';
import '../utils/country_codes.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  String? _verificationId;
  ConfirmationResult? _webConfirmation;
  String? _pendingName;

  // ── Stream ───────────────────────────────────────────────
  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  // ── Phone / OTP ──────────────────────────────────────────
  Future<void> sendOtp(String phoneNumber) async {
    if (kIsWeb) {
      _webConfirmation = await _auth.signInWithPhoneNumber(phoneNumber);
      return;
    }

    final completer = Completer<void>();
    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      verificationCompleted: (PhoneAuthCredential cred) async {
        try {
          await _auth.signInWithCredential(cred);
        } catch (_) {
          // Auto-retrieval may race with manual entry; ignore.
        }
      },
      verificationFailed: (FirebaseAuthException e) {
        if (!completer.isCompleted) completer.completeError(e);
      },
      codeSent: (String verificationId, int? _) {
        _verificationId = verificationId;
        if (!completer.isCompleted) completer.complete();
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        _verificationId = verificationId;
      },
    );
    return completer.future;
  }

  Future<AppUser> verifyOtp(String smsCode, {String? name}) async {
    // Stash the name so the authStateChanges-driven init in AppProvider
    // can use it when creating a brand-new user document.
    _pendingName = name;
    UserCredential userCred;
    if (kIsWeb) {
      if (_webConfirmation == null) {
        throw StateError('No verification in progress');
      }
      userCred = await _webConfirmation!.confirm(smsCode);
    } else {
      if (_verificationId == null) {
        throw StateError('No verification in progress');
      }
      final cred = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: smsCode,
      );
      userCred = await _auth.signInWithCredential(cred);
    }
    return _fetchOrCreateUser(userCred.user!, name: name);
  }

  Future<void> signOut() async {
    _verificationId = null;
    _webConfirmation = null;
    _pendingName = null;
    await _auth.signOut();
  }

  /// Deletes the Firebase Auth account. The `onAuthUserDeleted` Cloud Function
  /// removes the `users/{uid}` profile. Throws [FirebaseAuthException] with
  /// code `requires-recent-login` if the session is too old.
  Future<void> deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) return;
    await user.delete();
    _verificationId = null;
    _webConfirmation = null;
    _pendingName = null;
  }

  // ── Helpers ──────────────────────────────────────────────
  Future<AppUser> _fetchOrCreateUser(User firebaseUser, {String? name}) async {
    final doc = await _db.collection('users').doc(firebaseUser.uid).get();
    if (doc.exists) {
      return AppUser.fromMap(doc.id, doc.data()!);
    }
    final trimmed = name?.trim();
    final parsed = parseE164(firebaseUser.phoneNumber ?? '');
    final appUser = AppUser(
      id: firebaseUser.uid,
      name: (trimmed != null && trimmed.isNotEmpty) ? trimmed : 'User',
      countryCode: parsed.dialCode,
      phoneNumber: parsed.number,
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

  /// Reads the current Firebase user's profile, creating it on first sign-in.
  /// Used by the auth-state listener so a freshly verified user can race-safely
  /// finish initialization without depending on whoever called verifyOtp.
  Future<AppUser> ensureAppUser() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('ensureAppUser called with no signed-in user');
    }
    final name = _pendingName;
    final result = await _fetchOrCreateUser(user, name: name);
    _pendingName = null;
    return result;
  }
}
