import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../utils/email.dart';

/// Links ghosts to real accounts without Cloud Functions (the project is on
/// the free Spark plan). Two steps, both checked by firestore.rules:
///
/// 1. [claimForMe]: the person signs in with a verified email and marks every
///    unclaimed ghost created for that email as theirs (`claimedByUid`).
/// 2. [handOver]: anyone who can already see the ghost's groups, expenses and
///    settlements (usually the ghost's creator) swaps the ghost id for the
///    real uid when they next open the app. Rules only accept the swap when
///    the ghost really was claimed by that uid.
class GhostClaimService {
  final FirebaseFirestore _db;
  GhostClaimService(this._db);

  /// Returns how many ghosts were claimed.
  Future<int> claimForMe({required String uid, required String email}) async {
    final normalized = normalizeEmail(email);
    if (normalized.isEmpty) return 0;
    final snap = await _db.collection('ghosts').where('email', isEqualTo: normalized).get();
    var claimed = 0;
    for (final doc in snap.docs) {
      if (doc.data()['claimedByUid'] != null) continue;
      await doc.reference.update({'claimedByUid': uid});
      claimed++;
    }
    return claimed;
  }

  /// Rewrites [ghostId] to [realUid] in every doc the signed-in user [myUid]
  /// can see. Safe to call repeatedly; docs already swapped are skipped.
  Future<void> handOver({
    required String myUid,
    required String ghostId,
    required String realUid,
  }) async {
    String swap(Object? id) => id == ghostId ? realUid : id as String;
    List<String> swapIds(Object? ids) => {...((ids as List?) ?? const []).map(swap)}.toList();
    List<Map<String, dynamic>> swapShares(Object? shares) => ((shares as List?) ?? const [])
        .map((s) => {...(s as Map<String, dynamic>), 'userId': swap(s['userId'])})
        .toList();

    Future<void> rewrite(
      Query<Map<String, dynamic>> mine,
      String field,
      Map<String, dynamic> Function(Map<String, dynamic>) patch,
    ) async {
      final snap = await mine.get();
      for (final doc in snap.docs) {
        final ids = (doc.data()[field] as List?) ?? const [];
        if (!ids.contains(ghostId)) continue;
        try {
          await doc.reference.update({...patch(doc.data()), 'claimedGhostId': ghostId});
        } catch (e) {
          // Another member may have swapped it first; harmless.
          debugPrint('[GhostClaim] ${doc.reference.path}: $e');
        }
      }
    }

    await rewrite(
      _db.collection('groups').where('memberIds', arrayContains: myUid),
      'memberIds',
      (d) => {'memberIds': swapIds(d['memberIds'])},
    );
    await rewrite(
      _db.collection('expenses').where('participantIds', arrayContains: myUid),
      'participantIds',
      (d) {
        final paidByShares = swapShares(d['paidByShares']);
        return {
          'participantIds': swapIds(d['participantIds']),
          'splits': swapShares(d['splits']),
          'paidByShares': paidByShares,
          'paidByIds': {...paidByShares.map((s) => s['userId'] as String)}.toList(),
        };
      },
    );
    await rewrite(
      _db.collection('settlements').where('participantIds', arrayContains: myUid),
      'participantIds',
      (d) => {
        'participantIds': swapIds(d['participantIds']),
        'fromUserId': swap(d['fromUserId']),
        'toUserId': swap(d['toUserId']),
      },
    );
    await rewrite(
      _db.collection('recurringTemplates').where('createdBy', isEqualTo: myUid),
      'participantIds',
      (d) => {
        'participantIds': swapIds(d['participantIds']),
        'splits': swapShares(d['splits']),
      },
    );
  }
}
