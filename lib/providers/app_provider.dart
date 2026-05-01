import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/models.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';

enum AppState { loading, unauthenticated, authenticated }

class AppProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();

  AppState _appState = AppState.loading;
  AppUser? _currentUser;
  List<Group> _groups = [];
  List<Expense> _expenses = [];
  List<Settlement> _settlements = [];
  Map<String, double> _balances = {};
  Map<String, AppUser> _userCache = {};
  String? _error;
  bool _isLoading = false;

  StreamSubscription<List<Group>>? _groupsSub;
  StreamSubscription<List<Expense>>? _expensesSub;
  StreamSubscription<List<Settlement>>? _settlementsSub;

  // ── Getters ──────────────────────────────────────────────
  AppState get appState        => _appState;
  AppUser? get currentUser     => _currentUser;
  List<Group> get groups       => _groups;
  List<Expense> get expenses   => _expenses;
  List<Settlement> get settlements => _settlements;
  Map<String, double> get balances => _balances;
  String? get error            => _error;
  bool get isLoading           => _isLoading;

  FirestoreService get firestoreService => _firestoreService;

  double get totalOwedToMe => _balances.values
      .where((b) => b > 0).fold(0.0, (s, b) => s + b);
  double get totalIOwe => _balances.values
      .where((b) => b < 0).fold(0.0, (s, b) => s + b);
  double get netBalance => totalOwedToMe + totalIOwe;

  List<FriendBalance> get friendBalances {
    return _balances.entries
        .where((e) => e.value.abs() > 0.01)
        .map((e) {
          final user = _userCache[e.key];
          if (user == null) return null;
          return FriendBalance(user: user, balance: e.value);
        })
        .whereType<FriendBalance>()
        .toList()
      ..sort((a, b) => b.balance.abs().compareTo(a.balance.abs()));
  }

  // ── Init ─────────────────────────────────────────────────
  AppProvider() {
    _authService.authStateChanges.listen(_onAuthStateChanged);
  }

  Future<void> _onAuthStateChanged(User? firebaseUser) async {
    debugPrint('[AppProvider] authStateChanges → ${firebaseUser?.uid ?? 'null'}');
    if (firebaseUser == null) {
      await _cancelSubscriptions();
      _appState = AppState.unauthenticated;
      _currentUser = null;
      _groups = [];
      _expenses = [];
      _balances = {};
      _userCache = {};
      notifyListeners();
      return;
    }
    await _initForUser(firebaseUser.uid);
  }

  Future<void> _initForUser(String userId) async {
    debugPrint('[AppProvider] _initForUser start: $userId');
    _appState = AppState.loading;
    notifyListeners();
    try {
      _currentUser = await _authService.ensureAppUser();
      debugPrint('[AppProvider] ensured AppUser: ${_currentUser?.id}');
      await _cancelSubscriptions();
      _loadGroups();
      _loadExpenses();
      _loadSettlements();
      await _loadBalances();
      _appState = AppState.authenticated;
      debugPrint('[AppProvider] _initForUser complete → authenticated');
    } catch (e, st) {
      debugPrint('[AppProvider] _initForUser FAILED: $e\n$st');
      _error = e.toString();
      _appState = AppState.unauthenticated;
    }
    notifyListeners();
  }

  Future<void> _cancelSubscriptions() async {
    await _groupsSub?.cancel();
    await _expensesSub?.cancel();
    await _settlementsSub?.cancel();
    _groupsSub = null;
    _expensesSub = null;
    _settlementsSub = null;
  }

  // ── Data loading ─────────────────────────────────────────
  void _loadGroups() {
    if (_currentUser == null) return;
    _groupsSub = _firestoreService.groupsForUser(_currentUser!.id).listen(
      (groups) {
        _groups = groups;
        notifyListeners();
        // Ghost members have no balance row, so balance-driven cache fills
        // miss them. Fan out across every group's memberIds and pull anything
        // we don't already have so userById resolves their profile.
        _ensureMembersCached(groups);
      },
      onError: (e) {
        debugPrint('[AppProvider] groups stream error: $e');
        _error = 'Failed to load groups: $e';
        notifyListeners();
      },
    );
  }

  Future<void> _ensureMembersCached(List<Group> groups) async {
    final wanted = <String>{};
    for (final g in groups) {
      for (final id in g.memberIds) {
        if (id == _currentUser?.id) continue;
        if (!_userCache.containsKey(id)) wanted.add(id);
      }
    }
    if (wanted.isEmpty) return;
    final fetched = await _firestoreService.getUsersByIds(wanted.toList());
    if (fetched.isEmpty) return;
    _userCache = {..._userCache, for (final u in fetched) u.id: u};
    notifyListeners();
  }

  /// Insert/replace a user in the local cache without a Firestore round-trip.
  /// Used right after MemberPickerSheet returns a freshly-created ghost so
  /// the new member renders before the next balance refresh runs.
  void cacheUser(AppUser user) {
    _userCache = {..._userCache, user.id: user};
    notifyListeners();
  }

  void _loadExpenses() {
    if (_currentUser == null) return;
    _expensesSub = _firestoreService.expensesForUser(_currentUser!.id).listen(
      (expenses) {
        _expenses = expenses;
        notifyListeners();
      },
      onError: (e) {
        debugPrint('[AppProvider] expenses stream error: $e');
        _error = 'Failed to load expenses: $e';
        notifyListeners();
      },
    );
  }

  void _loadSettlements() {
    if (_currentUser == null) return;
    _settlementsSub =
        _firestoreService.settlementsForUser(_currentUser!.id).listen(
      (settlements) {
        _settlements = settlements;
        notifyListeners();
      },
      onError: (e) {
        debugPrint('[AppProvider] settlements stream error: $e');
        _error = 'Failed to load settlements: $e';
        notifyListeners();
      },
    );
  }

  Future<void> _loadBalances() async {
    if (_currentUser == null) return;
    _balances = await _firestoreService.computeBalances(_currentUser!.id);
    // Pre-fetch user profiles for balance display
    final userIds = _balances.keys.toList();
    final users = await _firestoreService.getUsersByIds(userIds);
    _userCache = {for (final u in users) u.id: u};
    notifyListeners();
  }

  Future<void> refreshBalances() async {
    await _loadBalances();
  }

  // ── Auth actions ─────────────────────────────────────────
  Future<bool> sendOtp(String phoneNumber) async {
    _setLoading(true);
    _error = null;
    try {
      await _authService.sendOtp(phoneNumber);
      return true;
    } catch (e) {
      _error = _friendlyError(e);
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> verifyOtp(String smsCode, {String? name}) async {
    _setLoading(true);
    _error = null;
    try {
      await _authService.verifyOtp(smsCode, name: name);
      // _onAuthStateChanged will fire and run _initForUser.
      return true;
    } catch (e) {
      _error = _friendlyError(e);
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> signOut() async {
    await _authService.signOut();
    _groups = [];
    _expenses = [];
    _balances = {};
    _userCache = {};
    _appState = AppState.unauthenticated;
    notifyListeners();
  }

  // ── Expense actions ───────────────────────────────────────
  Future<void> addExpense({
    required String title,
    required String emoji,
    required double amount,
    required Group group,
    required List<SplitEntry> paidByShares,
    required List<SplitEntry> splits,
    required SplitType splitType,
    DateTime? date,
  }) async {
    if (_currentUser == null) return;
    _setLoading(true);
    try {
      await _firestoreService.addExpense(
        title: title,
        emoji: emoji,
        amount: amount,
        groupId: group.id,
        groupName: group.name,
        paidByShares: paidByShares,
        splits: splits,
        splitType: splitType,
        date: date,
      );
      await refreshBalances();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    } finally {
      _setLoading(false);
    }
  }

  Future<void> updateExpense({
    required Expense original,
    required String title,
    required String emoji,
    required double amount,
    required List<SplitEntry> paidByShares,
    required List<SplitEntry> splits,
    required SplitType splitType,
    DateTime? date,
  }) async {
    if (_currentUser == null) return;
    _setLoading(true);
    try {
      await _firestoreService.updateExpense(
        original: original,
        title: title,
        emoji: emoji,
        amount: amount,
        paidByShares: paidByShares,
        splits: splits,
        splitType: splitType,
        date: date,
      );
      await refreshBalances();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    } finally {
      _setLoading(false);
    }
  }

  Future<void> softDeleteExpense(Expense expense) async {
    await _firestoreService.softDeleteExpense(expense);
    await refreshBalances();
  }

  Future<void> restoreExpense(Expense expense) async {
    await _firestoreService.restoreExpense(expense);
    await refreshBalances();
  }

  // ── Settlement actions ────────────────────────────────────
  Future<void> settleUp({
    required AppUser toUser,
    required double amount,
    required PaymentMethod method,
    String? groupId,
  }) async {
    if (_currentUser == null) return;
    _setLoading(true);
    try {
      await _firestoreService.recordSettlement(
        fromUserId: _currentUser!.id,
        fromUserName: _currentUser!.name,
        toUserId: toUser.id,
        toUserName: toUser.name,
        amount: amount,
        method: method,
        groupId: groupId,
      );
      await refreshBalances();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    } finally {
      _setLoading(false);
    }
  }

  // ── Group actions ─────────────────────────────────────────
  Future<Group?> createGroup({
    required String name,
    required String emoji,
    required List<String> memberIds,
  }) async {
    if (_currentUser == null) return null;
    _setLoading(true);
    try {
      final group = await _firestoreService.createGroup(
        name: name,
        emoji: emoji,
        createdBy: _currentUser!.id,
        memberIds: memberIds,
      );
      return group;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return null;
    } finally {
      _setLoading(false);
    }
  }

  // ── Helpers ───────────────────────────────────────────────
  AppUser? userById(String id) => id == _currentUser?.id ? _currentUser : _userCache[id];

  void clearError() { _error = null; notifyListeners(); }

  void _setLoading(bool v) { _isLoading = v; notifyListeners(); }

  String _friendlyError(dynamic e) {
    if (e is FirebaseAuthException) {
      return switch (e.code) {
        'invalid-phone-number'   => 'Enter a valid phone number, including country code.',
        'invalid-verification-code' => 'That code is incorrect. Try again.',
        'session-expired'        => 'Code expired. Request a new one.',
        'too-many-requests'      => 'Too many attempts. Please try again later.',
        'quota-exceeded'         => 'SMS quota exceeded. Please try again later.',
        _ => e.message ?? 'Authentication failed.',
      };
    }
    return e.toString();
  }
}
