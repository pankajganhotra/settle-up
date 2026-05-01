import 'app_user.dart';

class FriendBalance {
  final AppUser user;
  final double balance;

  const FriendBalance({required this.user, required this.balance});

  bool get isSettled => balance.abs() < 0.01;
  bool get owesYou => balance > 0.01;
}
