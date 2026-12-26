import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/models.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import 'package:tvc_core/tvc_core.dart' show tvcFriendlyError;
import '../utils/money.dart';

/// [needsVerification]: signed in with email + password but the address isn't
/// verified yet. The app stays on the verify screen until it is.
enum AppState { loading, unauthenticated, needsVerification, authenticated }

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
  List<GhostUser> _myGhosts = [];
  String? _error;
  bool _isLoading = false;
  ThemeMode _themeMode = ThemeMode.system;
  String _defaultCurrency = 'INR';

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
  ThemeMode get themeMode      => _themeMode;
  String get defaultCurrency   => _defaultCurrency;

  FirestoreService get firestoreService => _firestoreService;

  void toggleTheme() {
    _themeMode = _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
  }

  void setDefaultCurrency(String code) {
    _defaultCurrency = code;
    notifyListeners();
  }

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

  // ── Per-group balance helpers ─────────────────────────────
  /// Net balance for the current user within a single group.
  /// Positive = others owe you (you paid more than your share).
  /// Negative = you owe others.
  ///
  /// Derived from the simplified (min-cash-flow) debt set so the per-group net
  /// matches what the user sees in the group's "Who owes whom" rows. Falls
  /// back to the raw split/settlement sum when the user has no simplified
  /// edges (e.g. perfectly even share within a 2-person group).
  double userNetBalanceInGroup(String groupId) {
    if (_currentUser == null) return 0;
    final uid = _currentUser!.id;
    final simplified = simplifyGroupDebts(groupId);
    var balance = 0.0;
    for (final d in simplified) {
      if (d.creditorId == uid) balance += d.amount;
      if (d.debtorId == uid) balance -= d.amount;
    }
    return roundMoney(balance);
  }

  /// Pairwise debts within [groupId] derived from locally-cached expenses and
  /// group-scoped settlements. Returns only one entry per pair (positive
  /// direction: debtorId owes creditorId).
  List<GroupDebt> groupRawDebts(String groupId) {
    final matrix = <String, Map<String, double>>{};

    void adjust(String from, String to, double delta) {
      (matrix[from] ??= {})[to] = ((matrix[from]?[to]) ?? 0) + delta;
      (matrix[to] ??= {})[from] = ((matrix[to]?[from]) ?? 0) - delta;
    }

    for (final e in _expenses.where((e) => e.groupId == groupId)) {
      if (e.amount <= 0) continue;
      for (final payer in e.paidByShares) {
        final prop = payer.amount / e.amount;
        for (final consumer in e.splits) {
          if (consumer.userId == payer.userId) continue;
          adjust(consumer.userId, payer.userId, consumer.amount * prop);
        }
      }
    }

    for (final s in _settlements.where((s) => s.groupId == groupId)) {
      adjust(s.fromUserId, s.toUserId, -s.amount);
    }

    final debts = <GroupDebt>[];
    final seen = <String>{};
    for (final from in matrix.keys) {
      for (final to in (matrix[from] ?? {}).keys) {
        final amount = (matrix[from]?[to]) ?? 0;
        if (amount > 0.005 && !seen.contains('$from|$to')) {
          seen.add('$from|$to');
          seen.add('$to|$from');
          debts.add(GroupDebt(
              debtorId: from, creditorId: to, amount: roundMoney(amount)));
        }
      }
    }

    debts.sort((a, b) => b.amount.compareTo(a.amount));
    return debts;
  }

  /// Min-cash-flow simplification of group debts.
  /// Minimises transaction count while preserving all net balances.
  List<GroupDebt> simplifyGroupDebts(String groupId) {
    final raw = groupRawDebts(groupId);
    if (raw.isEmpty) return [];

    final net = <String, double>{};
    for (final d in raw) {
      net[d.debtorId] = (net[d.debtorId] ?? 0) - d.amount;
      net[d.creditorId] = (net[d.creditorId] ?? 0) + d.amount;
    }

    final creditors = net.entries.where((e) => e.value > 0.005).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final debtors = net.entries.where((e) => e.value < -0.005).toList()
      ..sort((a, b) => a.value.compareTo(b.value));

    final simplified = <GroupDebt>[];
    var ci = 0;
    var di = 0;
    var cBal = creditors.isEmpty ? 0.0 : creditors[0].value;
    var dBal = debtors.isEmpty ? 0.0 : debtors[0].value.abs();

    while (ci < creditors.length && di < debtors.length) {
      final transfer = dBal < cBal ? dBal : cBal;
      simplified.add(GroupDebt(
        debtorId: debtors[di].key,
        creditorId: creditors[ci].key,
        amount: roundMoney(transfer),
      ));
      cBal -= transfer;
      dBal -= transfer;
      if (cBal < 0.005) {
        ci++;
        if (ci < creditors.length) cBal = creditors[ci].value;
      }
      if (dBal < 0.005) {
        di++;
        if (di < debtors.length) dBal = debtors[di].value.abs();
      }
    }

    return simplified;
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
    if (!firebaseUser.emailVerified) {
      _appState = AppState.needsVerification;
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
      await _claimMyGhosts();
      // Sync default currency from user profile on first load.
      if (_currentUser != null) {
        _defaultCurrency = _currentUser!.defaultCurrency;
      }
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

  /// Marks ghosts created for my verified email as mine. Group members then
  /// hand their data over the next time they open the app.
  Future<void> _claimMyGhosts() async {
    final me = _currentUser;
    if (me == null || me.email.isEmpty) return;
    try {
      final n = await _firestoreService.ghostClaims.claimForMe(uid: me.id, email: me.email);
      if (n > 0) debugPrint('[AppProvider] claimed $n ghost(s)');
    } catch (e) {
      debugPrint('[AppProvider] claim failed: $e'); // retried next launch
    }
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
        _error = tvcFriendlyError(e, action: 'load your groups');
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
    _handOverClaimed(ghosts);
    return {...foundReal, ...foundGhost};
  }

  /// Ghost ids already swapped for their real user this session.
  final Set<String> _handedOver = {};

  /// A ghost someone has claimed still sits in groups/expenses we can see;
  /// swap in the real uid so they get access (see GhostClaimService).
  void _handOverClaimed(Iterable<GhostUser> ghosts) {
    final me = _currentUser?.id;
    if (me == null) return;
    for (final g in ghosts) {
      final realUid = g.claimedByUid;
      if (realUid == null || realUid == me || !_handedOver.add(g.id)) continue;
      _firestoreService.ghostClaims
          .handOver(myUid: me, ghostId: g.id, realUid: realUid)
          .catchError((Object e) => debugPrint('[AppProvider] hand-over ${g.id}: $e'));
    }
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
        _recomputeBalancesFromLocal();
        notifyListeners();
      },
      onError: (e) {
        debugPrint('[AppProvider] expenses stream error: $e');
        _error = tvcFriendlyError(e, action: 'load your expenses');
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
        _recomputeBalancesFromLocal();
        notifyListeners();
      },
      onError: (e) {
        debugPrint('[AppProvider] settlements stream error: $e');
        _error = tvcFriendlyError(e, action: 'load your settlements');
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
        _handOverClaimed(ghosts);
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
    _recomputeBalancesFromLocal();
    notifyListeners();
    // Populate participant cache for any IDs not yet resolved.
    final newIds = _balances.keys
        .where((id) => !_participantCache.containsKey(id) && id != _currentUser?.id)
        .toList();
    if (newIds.isNotEmpty) {
      final resolved = await _resolveParticipants(newIds);
      _participantCache = {..._participantCache, ...resolved};
      notifyListeners();
    }
  }

  void _recomputeBalancesFromLocal() {
    if (_currentUser == null) return;
    final uid = _currentUser!.id;
    final map = <String, double>{};
    for (final e in _expenses) {
      if (e.isDeleted || e.amount <= 0) continue;
      for (final payer in e.paidByShares) {
        final prop = payer.amount / e.amount;
        for (final consumer in e.splits) {
          if (consumer.userId == payer.userId) continue;
          final contribution = consumer.amount * prop;
          if (payer.userId == uid) {
            map[consumer.userId] = (map[consumer.userId] ?? 0) + contribution;
          } else if (consumer.userId == uid) {
            map[payer.userId] = (map[payer.userId] ?? 0) - contribution;
          }
        }
      }
    }
    for (final s in _settlements) {
      if (s.fromUserId == uid) {
        map[s.toUserId] = (map[s.toUserId] ?? 0) + s.amount;
      } else if (s.toUserId == uid) {
        map[s.fromUserId] = (map[s.fromUserId] ?? 0) - s.amount;
      }
    }
    _balances = map;
  }

  // ── Auth actions ─────────────────────────────────────────
  /// Runs [action] with the shared loading/error handling. Returns false and
  /// sets [error] on failure.
  Future<bool> _authAction(Future<void> Function() action) async {
    _setLoading(true);
    _error = null;
    try {
      await action();
      return true;
    } catch (e) {
      _error = _friendlyError(e);
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Returns false when the user cancels the Google sheet or it fails; check
  /// [error] to tell the two apart.
  Future<bool> signInWithGoogle() async {
    var completed = false;
    final ok = await _authAction(() async {
      completed = await _authService.signInWithGoogle();
    });
    return ok && completed;
  }

  /// Optional profile phone (display only; ghosts are claimed by verified email).
  Future<void> setPhoneNumber(String phone) async {
    final user = _currentUser;
    if (user == null) return;
    final cleaned = phone.trim();
    await _firestoreService.users.updateUser(user.id, phoneNumber: cleaned);
    _currentUser = user.copyWith(phoneNumber: cleaned);
    notifyListeners();
  }

  Future<bool> signUpWithEmail({required String name, required String email, required String password}) =>
      _authAction(() => _authService.signUpWithEmail(name: name, email: email, password: password));

  Future<bool> signInWithEmail({required String email, required String password}) =>
      _authAction(() => _authService.signInWithEmail(email: email, password: password));

  Future<bool> sendPasswordReset(String email) =>
      _authAction(() => _authService.sendPasswordReset(email));

  Future<bool> resendVerification() => _authAction(_authService.resendVerification);

  /// Called from the verify screen after the user clicks the link.
  Future<bool> checkEmailVerified() async {
    var verified = false;
    final ok = await _authAction(() async {
      verified = await _authService.reloadVerified();
    });
    if (ok && verified) {
      final uid = _authService.currentUser?.uid;
      if (uid != null) await _initForUser(uid);
    }
    return ok && verified;
  }

  String? get pendingVerificationEmail => _authService.currentUser?.email;

  Future<void> signOut() async {
    await _authService.signOut();
    _clearSession();
  }

  Future<void> deleteAccount() async {
    await _authService.deleteAccount();
    _clearSession();
  }

  void _clearSession() {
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
  // [fromUser] is the debtor (the one paying), [toUser] is the creditor.
  // The current signed-in user is recorded as the actor; they may differ
  // from the payer in the 3rd-party recording flow.
  Future<void> settleUp({
    required Participant fromUser,
    required Participant toUser,
    required double amount,
    String? groupId,
  }) async {
    final me = _currentUser?.id;
    if (me == null) return;
    _setLoading(true);
    try {
      debugPrint('[settleUp] from=${fromUser.id}(${fromUser.name}) '
          'to=${toUser.id}(${toUser.name}) amount=$amount by=$me');
      await _firestoreService.recordSettlement(
        fromUserId: fromUser.id,
        fromUserName: fromUser.name,
        toUserId: toUser.id,
        toUserName: toUser.name,
        amount: amount,
        recordedBy: me,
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

  Future<void> deleteSettlement(Settlement settlement) async {
    _setLoading(true);
    try {
      await _firestoreService.settlements.deleteSettlement(settlement);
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
        'invalid-email'          => 'Enter a valid email address.',
        'invalid-credential' || 'wrong-password' || 'user-not-found'
                                 => 'Wrong email or password.',
        'email-already-in-use'   => 'An account already exists for this email. Sign in instead.',
        'account-exists-with-different-credential'
                                 => 'This email already uses another sign-in method. Try Google or your password.',
        'weak-password'          => 'Use at least 6 characters for your password.',
        'user-disabled'          => 'This account has been disabled.',
        'network-request-failed' => 'No internet connection.',
        'too-many-requests'      => 'Too many attempts. Please try again later.',
        _ => e.message ?? 'Authentication failed.',
      };
    }
    return e.toString();
  }
}
