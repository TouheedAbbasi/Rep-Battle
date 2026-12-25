import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/firestore_db.dart';
import '../data/models.dart';

enum LeaderboardSort {
  wins('wins', 'WINS'),
  totalPushups('totalPushups', 'TOTAL REPS'),
  best60sSet('best60sSet', 'BEST 60S');

  const LeaderboardSort(this.field, this.label);

  final String field;
  final String label;
}

class FriendRequestRecord {
  const FriendRequestRecord({
    required this.id,
    required this.users,
    required this.fromUid,
    required this.fromName,
    required this.fromAvatar,
    required this.fromFrame,
    required this.fromCountry,
    required this.fromRank,
    required this.fromWins,
    required this.toUid,
    required this.toName,
    required this.toAvatar,
    required this.toFrame,
    required this.toCountry,
    required this.toRank,
    required this.toWins,
    required this.status,
  });

  final String id;
  final List<String> users;
  final String fromUid;
  final String fromName;
  final String fromAvatar;
  final String fromFrame;
  final String fromCountry;
  final String fromRank;
  final int fromWins;
  final String toUid;
  final String toName;
  final String toAvatar;
  final String toFrame;
  final String toCountry;
  final String toRank;
  final int toWins;
  final String status;

  factory FriendRequestRecord.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> d = doc.data() ?? <String, dynamic>{};
    final Object? rawUsers = d['users'];
    final List<String> users = rawUsers is List
        ? rawUsers.whereType<String>().toList(growable: false)
        : const <String>[];
    return FriendRequestRecord(
      id: doc.id,
      users: users,
      fromUid: (d['fromUid'] as String?) ?? '',
      fromName: (d['fromName'] as String?) ?? 'Athlete',
      fromAvatar: (d['fromAvatar'] as String?) ?? 'challenger',
      fromFrame: (d['fromFrame'] as String?) ?? 'default',
      fromCountry: (d['fromCountry'] as String?) ?? '',
      fromRank: (d['fromRank'] as String?) ?? 'Rookie',
      fromWins: (d['fromWins'] as int?) ?? 0,
      toUid: (d['toUid'] as String?) ?? '',
      toName: (d['toName'] as String?) ?? 'Athlete',
      toAvatar: (d['toAvatar'] as String?) ?? 'challenger',
      toFrame: (d['toFrame'] as String?) ?? 'default',
      toCountry: (d['toCountry'] as String?) ?? '',
      toRank: (d['toRank'] as String?) ?? 'Rookie',
      toWins: (d['toWins'] as int?) ?? 0,
      status: (d['status'] as String?) ?? 'pending',
    );
  }

  String peerUid(String myUid) => fromUid == myUid ? toUid : fromUid;
  String peerName(String myUid) => fromUid == myUid ? toName : fromName;
  String peerAvatar(String myUid) => fromUid == myUid ? toAvatar : fromAvatar;
  String peerFrame(String myUid) => fromUid == myUid ? toFrame : fromFrame;
  String peerRank(String myUid) => fromUid == myUid ? toRank : fromRank;
  int peerWins(String myUid) => fromUid == myUid ? toWins : fromWins;
}

/// Firestore queries & mutations for Leaderboard and Friends synchronized with firestore.rules.
class SocialService {
  SocialService(this._db);

  final FirebaseFirestore _db;

  static const Set<String> _validAvatars = <String>{
    'challenger',
    'rival',
    'hoodie_ghost',
    'cyber_ninja',
    'neon_samurai',
    'iron_valkyrie',
    'shadow_boxer',
    'mecha_titan',
    'flame_monk',
    'frost_queen',
    'golden_pharaoh',
    'void_reaper',
  };

  static String _safeAvatar(String value) =>
      _validAvatars.contains(value) ? value : 'challenger';

  static String _pairRequestId(String uidA, String uidB) {
    final List<String> pair = <String>[uidA, uidB]..sort();
    return '${pair[0]}_${pair[1]}';
  }

  Future<List<PlayerProfile>> fetchLeaderboard({
    required LeaderboardSort sort,
    int limitCount = 50,
  }) async {
    final QuerySnapshot<Map<String, dynamic>> snap = await _db
        .collection('players')
        .orderBy(sort.field, descending: true)
        .limit(limitCount)
        .get().timeout(const Duration(seconds: 10));
    return snap.docs.map(PlayerProfile.fromDoc).toList(growable: false);
  }

  Future<List<PlayerProfile>> searchPlayersByName({
    required String query,
    required String myUid,
  }) async {
    final String cleaned = query.trim().toLowerCase();
    final QuerySnapshot<Map<String, dynamic>> snap = await _db
        .collection('players')
        .orderBy('wins', descending: true)
        .limit(40)
        .get().timeout(const Duration(seconds: 10));

    return snap.docs
        .map(PlayerProfile.fromDoc)
        .where((PlayerProfile p) {
          if (p.uid == myUid) return false;
          if (cleaned.isEmpty) return true;
          return p.displayName.toLowerCase().contains(cleaned) ||
              p.uid.toLowerCase().contains(cleaned);
        })
        .toList(growable: false);
  }

  Stream<List<FriendRequestRecord>> watchFriendRequests(String myUid) {
    return _db
        .collection('friendRequests')
        .where('users', arrayContains: myUid)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snap) {
      return snap.docs.map(FriendRequestRecord.fromDoc).toList(growable: false);
    });
  }

  Future<void> sendFriendRequest({
    required PlayerProfile me,
    required PlayerProfile target,
  }) async {
    if (me.uid == target.uid) {
      throw StateError('You cannot add yourself.');
    }
    final String reqId = _pairRequestId(me.uid, target.uid);
    final DocumentReference<Map<String, dynamic>> ref =
        _db.collection('friendRequests').doc(reqId);

    final DocumentSnapshot<Map<String, dynamic>> existing = await ref.get().timeout(const Duration(seconds: 10));
    if (existing.exists) {
      final String status = (existing.data()?['status'] as String?) ?? 'pending';
      if (status == 'accepted') {
        throw StateError('Already friends!');
      }
      if (status == 'pending') {
        throw StateError('Friend request already pending.');
      }
      // Allow re-sending after a previous decline by clearing old record first.
      await ref.delete();
    }

    final List<String> users = <String>[me.uid, target.uid]..sort();
    final String myName =
        me.displayName.trim().isEmpty ? 'Athlete' : me.displayName.trim();
    final String theirName =
        target.displayName.trim().isEmpty ? 'Athlete' : target.displayName.trim();

    await ref.set(<String, dynamic>{
      'users': users,
      'fromUid': me.uid,
      'fromName': myName.length > 32 ? myName.substring(0, 32) : myName,
      'fromAvatar': _safeAvatar(me.avatarKey),
      'fromFrame': me.equippedFrame.length > 40 ? 'default' : me.equippedFrame,
      'fromCountry': me.countryCode.length == 2 ? me.countryCode.toUpperCase() : '',
      'fromRank': me.rankTier,
      'fromWins': me.wins,
      'toUid': target.uid,
      'toName': theirName.length > 32 ? theirName.substring(0, 32) : theirName,
      'toAvatar': _safeAvatar(target.avatarKey),
      'toFrame': target.equippedFrame.length > 40 ? 'default' : target.equippedFrame,
      'toCountry': target.countryCode.length == 2 ? target.countryCode.toUpperCase() : '',
      'toRank': target.rankTier,
      'toWins': target.wins,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> respondToRequest({
    required String requestId,
    required bool accept,
  }) async {
    await _db.collection('friendRequests').doc(requestId).update(<String, dynamic>{
      'status': accept ? 'accepted' : 'declined',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> removeFriendRecord(String requestId) async {
    await _db.collection('friendRequests').doc(requestId).delete();
  }
}

final Provider<SocialService> socialServiceProvider = Provider<SocialService>((ref) {
  return SocialService(ref.watch(firestoreProvider));
});

final StreamProviderFamily<List<FriendRequestRecord>, String> friendsStreamProvider =
    StreamProvider.family<List<FriendRequestRecord>, String>(
  (ref, String uid) => ref.watch(socialServiceProvider).watchFriendRequests(uid),
);
