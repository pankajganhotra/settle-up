import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';
import 'balances_service.dart';
import 'expenses_service.dart';
import 'ghost_users_service.dart';
import 'groups_service.dart';
import 'settlements_service.dart';
import 'users_service.dart';

/// Thin facade over per-entity services. Existing call sites keep working;
/// new code should depend on specific services directly.
class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  late final UsersService users = UsersService(_db);
  late final GhostUsersService ghosts = GhostUsersService(_db);
  late final GroupsService groups = GroupsService(_db);
  late final ExpensesService expenses = ExpensesService(_db);
  late final SettlementsService settlements = SettlementsService(_db);
  late final BalancesService balancesService = BalancesService(_db);

  // ── Users ────────────────────────────────────────────────
  Future<AppUser?> getUser(String userId) => users.getUser(userId);
  Future<List<AppUser>> searchUsersByPhone({
    required String countryCode,
    required String phoneNumber,
  }) =>
      users.searchUsersByPhone(
        countryCode: countryCode,
        phoneNumber: phoneNumber,
      );
  Future<List<AppUser>> getUsersByIds(List<String> ids) =>
      users.getUsersByIds(ids);

  // ── Groups ───────────────────────────────────────────────
  Stream<List<Group>> groupsForUser(String userId) =>
      groups.groupsForUser(userId);
  Future<Group> createGroup({
    required String name,
    required String emoji,
    required String createdBy,
    required List<String> memberIds,
  }) =>
      groups.createGroup(
        name: name,
        emoji: emoji,
        createdBy: createdBy,
        memberIds: memberIds,
      );
  Future<void> deleteGroup(String groupId) => groups.deleteGroup(groupId);
  Future<void> addMemberToGroup(String groupId, String userId) =>
      groups.addMemberToGroup(groupId, userId);

  // ── Expenses ─────────────────────────────────────────────
  Stream<List<Expense>> expensesForUser(String userId) =>
      expenses.expensesForUser(userId);
  Stream<List<Expense>> expensesForGroup(String groupId) =>
      expenses.expensesForGroup(groupId);
  Future<Expense> addExpense({
    required String title,
    required String emoji,
    required double amount,
    required String groupId,
    required String groupName,
    required String currency,
    required String createdBy,
    required List<SplitEntry> paidByShares,
    required List<SplitEntry> splits,
    required SplitType splitType,
    DateTime? date,
  }) =>
      expenses.addExpense(
        title: title,
        emoji: emoji,
        amount: amount,
        groupId: groupId,
        groupName: groupName,
        currency: currency,
        createdBy: createdBy,
        paidByShares: paidByShares,
        splits: splits,
        splitType: splitType,
        date: date,
      );
  Future<Expense> updateExpense({
    required Expense original,
    required String title,
    required String emoji,
    required double amount,
    required String currency,
    required List<SplitEntry> paidByShares,
    required List<SplitEntry> splits,
    required SplitType splitType,
    DateTime? date,
  }) =>
      expenses.updateExpense(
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
  Future<void> softDeleteExpense(Expense expense) =>
      expenses.softDeleteExpense(expense);
  Future<void> restoreExpense(Expense expense) =>
      expenses.restoreExpense(expense);

  // ── Balances ─────────────────────────────────────────────
  Future<Map<String, double>> computeBalances(String currentUserId) =>
      balancesService.computeBalances(currentUserId);

  // ── Settlements ──────────────────────────────────────────
  Stream<List<Settlement>> settlementsForUser(String userId) =>
      settlements.settlementsForUser(userId);
  Future<Settlement> recordSettlement({
    required String fromUserId,
    required String fromUserName,
    required String toUserId,
    required String toUserName,
    required double amount,
    required PaymentMethod method,
    String? groupId,
  }) =>
      settlements.recordSettlement(
        fromUserId: fromUserId,
        fromUserName: fromUserName,
        toUserId: toUserId,
        toUserName: toUserName,
        amount: amount,
        method: method,
        groupId: groupId,
      );
}
