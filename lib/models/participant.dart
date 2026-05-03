import 'app_user.dart';
import 'ghost_user.dart';

/// Unified view over a real [AppUser] or a placeholder [GhostUser]. Used by
/// any UI that just needs to render a person (name, avatar, balance row)
/// without caring whether they've signed up yet.
sealed class Participant {
  String get id;
  String get name;
  String? get photoUrl;
  String get initials;
  String get countryCode;
  String get phoneNumber;
  String get e164;
  bool get isGhost;
}

class RealParticipant extends Participant {
  final AppUser user;
  RealParticipant(this.user);

  @override
  String get id => user.id;
  @override
  String get name => user.name;
  @override
  String? get photoUrl => user.photoUrl;
  @override
  String get initials => user.initials;
  @override
  String get countryCode => user.countryCode;
  @override
  String get phoneNumber => user.phoneNumber;
  @override
  String get e164 => user.e164;
  @override
  bool get isGhost => false;
}

class GhostParticipant extends Participant {
  final GhostUser ghost;
  GhostParticipant(this.ghost);

  @override
  String get id => ghost.id;
  @override
  String get name => ghost.name;
  @override
  String? get photoUrl => ghost.photoUrl;
  @override
  String get initials => ghost.initials;
  @override
  String get countryCode => ghost.countryCode;
  @override
  String get phoneNumber => ghost.phoneNumber;
  @override
  String get e164 => ghost.e164;
  @override
  bool get isGhost => true;

  String? get createdByUid => ghost.createdByUid;
  String? get claimedByUid => ghost.claimedByUid;
  bool get isClaimed => ghost.isClaimed;
}
