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
  Map<String, Participant> _participantCache = {};
  /// Ghosts the current user has created (placeholder participants the user
  /// added but who haven't been split with yet). Used so the friends list
  /// surfaces zero-balance ghosts in addition to anyone with an open balance.
  List<GhostUser> _myGhosts = [];
  String? _error;
  bool _isLoading = false;

  StreamSubscription<List<Group>>? _groupsSub;
  StreamSubscription<List<Expense>>? _expensesSub;
  StreamSubscription<List<Settlement>>? _settlementsSub;
  StreamSubscription<List<GhostUser>>? _myGhostsSub;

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
          final participant = _participantCache[e.key];
          if (participant == null) return null;
          return FriendBalance(user: participant, balance: e.value);
        })
        .whereType<FriendBalance>()
        .toList()
      ..sort((a, b) => b.balance.abs().compareTo(a.balance.abs()));
  }

  /// Union of [friendBalances] and zero-balance ghosts the current user has
  /// created — the source of truth for the Friends tab. Ghosts the user
  /// created surface immediately so newly-invited placeholders don't disappear
  /// until the first split. Sorted by absolute balance descending; zero-
  /// balance entries land at the end in insertion (creation) order.
  List<FriendBalance> get friends {
    final byId = <String, FriendBalance>{};
    for (final fb in friendBalances) {
      byId[fb.user.id] = fb;
    }
    for (final g in _myGhosts) {
      if (g.id == _currentUser?.id) continue;
      byId.putIfAbsent(
        g.id,
        () => FriendBalance(user: GhostParticipant(g), balance: 0),
      );
    }
    final out = byId.values.toList()
      ..sort((a, b) => b.balance.abs().compareTo(a.balance.abs()));
    return out;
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
      _participantCache = {};
      _myGhosts = [];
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
      _loadMyGhosts();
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
    await _myGhostsSub?.cancel();
    _groupsSub = null;
    _expensesSub = null;
    _settlementsSub = null;
    _myGhostsSub = null;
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
        if (!_participantCache.containsKey(id)) wanted.add(id);
      }
    }
    if (wanted.isEmpty) return;
    final next = await _resolveParticipants(wanted.toList());
    if (next.isEmpty) return;
    _participantCache = {..._participantCache, ...next};
    notifyListeners();
  }

  /// Resolve a list of IDs to participants by checking real users first,
  /// falling back to ghosts for any unmatched IDs.
  Future<Map<String, Participant>> _resolveParticipants(
      List<String> ids) async {
    if (ids.isEmpty) return {};
    final users = await _firestoreService.users.getUsersByIds(ids);
    final foundReal = {for (final u in users) u.id: RealParticipant(u)};
    final missing = ids.where((id) => !foundReal.containsKey(id)).toList();
    final ghosts = missing.isEmpty
        ? const <GhostUser>[]
        : await _firestoreService.ghosts.getGhostsByIds(missing);
    final foundGhost = {for (final g in ghosts) g.id: GhostParticipant(g)};
    return {...foundReal, ...foundGhost};
  }

  /// Insert/replace a participant in the local cache without a Firestore
  /// round-trip. Used right after MemberPickerSheet returns a freshly-created
  /// ghost so the new member renders before the next balance refresh runs.
  void cacheParticipant(Participant p) {
    _participantCache = {..._participantCache, p.id: p};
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

  void _loadMyGhosts() {
    if (_currentUser == null) return;
    _myGhostsSub =
        _firestoreService.ghosts.ghostsCreatedBy(_currentUser!.id).listen(
      (ghosts) {
        _myGhosts = ghosts;
        // Seed the participant cache so userById resolves names for ghosts
        // even when they have no balance yet.
        final additions = {
          for (final g in ghosts)
            if (!_participantCache.containsKey(g.id))
              g.id: GhostParticipant(g),
        };
        if (additions.isNotEmpty) {
          _participantCache = {..._participantCache, ...additions};
        }
        notifyListeners();
      },
      onError: (e) {
        debugPrint('[AppProvider] my-ghosts stream error: $e');
      },
    );
  }

  Future<void> _loadBalances() async {
    if (_currentUser == null) return;
    _balances = await _firestoreService.computeBalances(_currentUser!.id);
    // Pre-fetch participant profiles (real + ghost) for balance display.
    final ids = _balances.keys.toList();
    final resolved = await _resolveParticipants(ids);
    // Merge instead of replace so previously-cached members survive.
    _participantCache = {..._participantCache, ...resolved};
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
    _participantCache = {};
    _myGhosts = [];
    _appState = AppState.unauthenticated;
    notifyListeners();
  }

  // ── Expense actions ───────────────────────────────────────
  Future<void> addExpense({
    required String title,
    required String emoji,
    required double amount,
    required Group group,
    required String currency,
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
        currency: currency,
        createdBy: _currentUser!.id,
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
    required String currency,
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
        currency: currency,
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
    required Participant toUser,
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
  Participant? userById(String id) {
    if (id == _currentUser?.id && _currentUser != null) {
      return RealParticipant(_currentUser!);
    }
    return _participantCache[id];
  }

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
