import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/firestore_db.dart';
import '../data/models.dart';
import 'auth_service.dart';
import 'economy_service.dart';

/// Single source of truth for RepClub matchmaking, room state machine, anti-cheat sync, and settlement.
class MatchService {
  MatchService(this._db);

  final FirebaseFirestore _db;
  static const String _codeChars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static final Random _rng = Random.secure();

  static const List<Map<String, String>> _botRoster = <Map<String, String>>[
    <String, String>{'name': 'Kairo AI', 'country': 'JP', 'avatar': 'rival'},
    <String, String>{'name': 'Atlas AI', 'country': 'US', 'avatar': 'rival'},
    <String, String>{'name': 'Vexx AI', 'country': 'GB', 'avatar': 'rival'},
    <String, String>{'name': 'Zed AI', 'country': 'KR', 'avatar': 'rival'},
    <String, String>{'name': 'Raza AI', 'country': 'PK', 'avatar': 'rival'},
    <String, String>{'name': 'Drago AI', 'country': 'DE', 'avatar': 'rival'},
  ];

  String _generateRoomCode() {
    return List<String>.generate(
      6,
      (_) => _codeChars[_rng.nextInt(_codeChars.length)],
    ).join();
  }

  String _generateMatchId() {
    final int ts = DateTime.now().millisecondsSinceEpoch;
    return 'RC_${ts.toRadixString(36)}_${_generateRoomCode()}';
  }

  String _sanitizeDisplayName(String? raw) {
    final String trimmed = (raw ?? 'Athlete').trim();
    if (trimmed.isEmpty) return 'Athlete';
    return trimmed.length > 32 ? trimmed.substring(0, 32) : trimmed;
  }

  Stream<MatchRoom?> watchMatch(String matchId) {
    return _db
        .collection('matches')
        .doc(matchId)
        .snapshots()
        .map((DocumentSnapshot<Map<String, dynamic>> doc) {
      if (!doc.exists) return null;
      return MatchRoom.fromDoc(doc);
    });
  }

  Stream<List<MatchHistoryEntry>> watchMatchHistory(String uid, {int limit = 25}) {
    return _db
        .collection('players')
        .doc(uid)
        .collection('history')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (QuerySnapshot<Map<String, dynamic>> snap) =>
              snap.docs.map(MatchHistoryEntry.fromDoc).toList(growable: false),
        );
  }

  /// Queries open random waiting rooms matching stake + format; falls back to creating a room.
  Future<String> findOrCreateRandomMatch({
    required PlayerProfile player,
    required DuelFormat format,
    required int stake,
  }) async {
    try {
      final QuerySnapshot<Map<String, dynamic>> snap = await _db
          .collection('matches')
          .where('status', isEqualTo: 'waiting')
          .limit(25)
          .get().timeout(const Duration(seconds: 10));

      for (final QueryDocumentSnapshot<Map<String, dynamic>> candidate in snap.docs) {
        final Map<String, dynamic> d = candidate.data();
        final String candFormat = (d['duelFormat'] as String?) ?? 'pushup_60';
        final int candStake = (d['stake'] as num?)?.toInt() ?? 0;
        final String candHost = (d['hostUid'] as String?) ?? '';
        final String candGuest = (d['guestUid'] as String?) ?? '';
        final String candMode = (d['mode'] as String?) ?? 'random';

        if (candMode == 'random' &&
            candFormat == format.id &&
            candStake == stake &&
            candHost != player.uid &&
            candGuest.isEmpty) {
          try {
            return await _joinSpecificMatch(player: player, matchId: candidate.id);
          } on Object {
            // Another fighter claimed this room first; try next candidate.
          }
        }
      }
    } on FirebaseException catch (e) {
      if (e.code != 'unavailable' &&
          e.code != 'failed-precondition' &&
          e.code != 'permission-denied') {
        rethrow;
      }
    }

    return createMatchRoom(
      player: player,
      mode: 'random',
      format: format,
      stake: stake,
    );
  }

  Future<String> createMatchRoom({
    required PlayerProfile player,
    required String mode,
    required DuelFormat format,
    required int stake,
    int attempt = 0,
  }) async {
    final String roomCode = _generateRoomCode();
    final String matchId = mode == 'friend' ? roomCode : _generateMatchId();
    final DocumentReference<Map<String, dynamic>> matchRef = _db.collection('matches').doc(matchId);
    final DocumentReference<Map<String, dynamic>> playerRef =
        _db.collection('players').doc(player.uid);
    final DocumentReference<Map<String, dynamic>> queueRef =
        _db.collection('matchmakingQueue').doc(player.uid);
    final DocumentReference<Map<String, dynamic>> ledgerRef =
        playerRef.collection('coinLedger').doc('stake_$matchId');

    try {
      await _db.runTransaction((Transaction tx) async {
        final DocumentSnapshot<Map<String, dynamic>> existingMatch = await tx.get(matchRef);
        if (existingMatch.exists) {
          throw StateError('Room code collision, please retry.');
        }

        final DocumentSnapshot<Map<String, dynamic>> playerSnap = await tx.get(playerRef);
        if (!playerSnap.exists) throw StateError('Player profile missing.');
        final Map<String, dynamic> pData = playerSnap.data()!;

        final int coins = (pData['coins'] as num?)?.toInt() ?? 0;
        if (coins < stake) throw StateError('Insufficient coins for this arena.');

        final int wins = (pData['wins'] as num?)?.toInt() ?? 0;
        final String cleanName = _sanitizeDisplayName(pData['displayName'] as String?);
        final String cleanAvatar = AuthService.safeAvatarKey(pData['avatarKey']);
        final String cleanPhoto = AuthService.safePhotoUrl(pData['photoUrl']);
        final String cleanCountry = AuthService.safeCountryCode(pData['countryCode']);
        final String cleanRank = AuthService.safeRankTier(pData['rankTier'], wins);
        final int nextCoins = coins - stake;

        tx.set(matchRef, <String, dynamic>{
          'mode': mode,
          'duelFormat': format.id,
          'durationSec': format.durationSec,
          'targetReps': format.targetReps,
          'roomCode': roomCode,
          'stake': stake,
          'pot': stake,
          'status': MatchStatus.waiting.firestoreValue,
          'settled': false,
          'hostUid': player.uid,
          'hostName': cleanName,
          'hostAvatar': cleanAvatar,
          'hostPhoto': cleanPhoto,
          'hostCountry': cleanCountry,
          'hostRank': cleanRank,
          'hostReady': false,
          'hostReps': 0,
          'hostForm': 100,
          'hostCombo': 0,
          'hostPaid': true,
          'hostClaimed': false,
          'hostLastSeen': FieldValue.serverTimestamp(),
          'hostLastRepAt': null,
          'guestUid': '',
          'guestName': '',
          'guestAvatar': '',
          'guestPhoto': '',
          'guestCountry': '',
          'guestRank': '',
          'guestReady': false,
          'guestReps': 0,
          'guestForm': 100,
          'guestCombo': 0,
          'guestPaid': false,
          'guestClaimed': false,
          'guestLastSeen': null,
          'guestLastRepAt': null,
          'rematchMatchId': '',
          'forfeitUid': '',
          'winnerUid': '',
          'countdownStartedAt': null,
          'startedAt': null,
          'endsAt': null,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        tx.update(playerRef, <String, dynamic>{
          'coins': nextCoins,
          'lastMatchId': matchId,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        tx.set(ledgerRef, <String, dynamic>{
          'delta': -stake,
          'balanceAfter': nextCoins,
          'reason': 'match_stake',
          'refId': matchId,
          'createdAt': FieldValue.serverTimestamp(),
        });

        if (mode == 'random') {
          tx.set(queueRef, <String, dynamic>{
            'uid': player.uid,
            'displayName': cleanName,
            'stake': stake,
            'duelFormat': format.id,
            'rankTier': cleanRank,
            'status': 'searching',
            'matchId': matchId,
            'joinedAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      });

      return matchId;
    } on FirebaseException catch (e) {
      if (attempt < 1 && e.code == 'permission-denied') {
        await removeFromQueue(player.uid);
        await AuthService.repairPlayerProfileOnDb(
          _db,
          player.uid,
          fallbackName: player.displayName,
          fallbackPhoto: player.photoUrl,
          force: true,
        );
        return createMatchRoom(
          player: player,
          mode: mode,
          format: format,
          stake: stake,
          attempt: attempt + 1,
        );
      }
      if (attempt < 1 && (e.code == 'aborted' || e.code == 'unavailable')) {
        return createMatchRoom(
          player: player,
          mode: mode,
          format: format,
          stake: stake,
          attempt: attempt + 1,
        );
      }
      rethrow;
    } on StateError catch (e) {
      if (attempt < 1 && e.message.contains('collision')) {
        return createMatchRoom(
          player: player,
          mode: mode,
          format: format,
          stake: stake,
          attempt: attempt + 1,
        );
      }
      rethrow;
    }
  }

  Future<String> _joinSpecificMatch({
    required PlayerProfile player,
    required String matchId,
    int attempt = 0,
  }) async {
    final DocumentReference<Map<String, dynamic>> matchRef = _db.collection('matches').doc(matchId);
    final DocumentReference<Map<String, dynamic>> playerRef =
        _db.collection('players').doc(player.uid);
    final DocumentReference<Map<String, dynamic>> ledgerRef =
        playerRef.collection('coinLedger').doc('stake_$matchId');

    try {
      await _db.runTransaction((Transaction tx) async {
        final DocumentSnapshot<Map<String, dynamic>> matchSnap = await tx.get(matchRef);
        final DocumentSnapshot<Map<String, dynamic>> playerSnap = await tx.get(playerRef);
        if (!matchSnap.exists) throw StateError('Match no longer exists.');
        if (!playerSnap.exists) throw StateError('Player profile missing.');

        final Map<String, dynamic> m = matchSnap.data()!;
        final Map<String, dynamic> pData = playerSnap.data()!;

        if (m['status'] != 'waiting' || (m['guestUid'] as String? ?? '').isNotEmpty) {
          throw StateError('This room is already full.');
        }
        if (m['hostUid'] == player.uid) {
          throw StateError('Cannot join your own room.');
        }

        final int stake = (m['stake'] as num?)?.toInt() ?? 500;
        final int coins = (pData['coins'] as num?)?.toInt() ?? 0;
        if (coins < stake) {
          throw StateError('Insufficient coins for this arena.');
        }

        final int wins = (pData['wins'] as num?)?.toInt() ?? 0;
        final String cleanName = _sanitizeDisplayName(pData['displayName'] as String?);
        final String cleanAvatar = AuthService.safeAvatarKey(pData['avatarKey']);
        final String cleanPhoto = AuthService.safePhotoUrl(pData['photoUrl']);
        final String cleanCountry = AuthService.safeCountryCode(pData['countryCode']);
        final String cleanRank = AuthService.safeRankTier(pData['rankTier'], wins);
        final int nextCoins = coins - stake;

        tx.update(matchRef, <String, dynamic>{
          'guestUid': player.uid,
          'guestName': cleanName,
          'guestAvatar': cleanAvatar,
          'guestPhoto': cleanPhoto,
          'guestCountry': cleanCountry,
          'guestRank': cleanRank,
          'guestPaid': true,
          'guestReady': false,
          'guestLastSeen': FieldValue.serverTimestamp(),
          'pot': stake * 2,
          'status': MatchStatus.lobby.firestoreValue,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        tx.update(playerRef, <String, dynamic>{
          'coins': nextCoins,
          'lastMatchId': matchId,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        tx.set(ledgerRef, <String, dynamic>{
          'delta': -stake,
          'balanceAfter': nextCoins,
          'reason': 'match_stake',
          'refId': matchId,
          'createdAt': FieldValue.serverTimestamp(),
        });
      });

      return matchId;
    } on FirebaseException catch (e) {
      if (attempt < 1 && e.code == 'permission-denied') {
        await AuthService.repairPlayerProfileOnDb(
          _db,
          player.uid,
          fallbackName: player.displayName,
          fallbackPhoto: player.photoUrl,
          force: true,
        );
        return _joinSpecificMatch(
          player: player,
          matchId: matchId,
          attempt: attempt + 1,
        );
      }
      rethrow;
    }
  }

  Future<String> joinMatchByCode({
    required PlayerProfile player,
    required String roomCode,
  }) async {
    final String normalized = roomCode.trim().toUpperCase();
    if (normalized.length != 6) {
      throw StateError('Enter a valid 6-character room code.');
    }

    final DocumentSnapshot<Map<String, dynamic>> directSnap =
        await _db.collection('matches').doc(normalized).get().timeout(const Duration(seconds: 10));
    if (directSnap.exists && directSnap.data()?['status'] == 'waiting') {
      return _joinSpecificMatch(player: player, matchId: directSnap.id);
    }

    final QuerySnapshot<Map<String, dynamic>> query = await _db
        .collection('matches')
        .where('roomCode', isEqualTo: normalized)
        .where('status', isEqualTo: 'waiting')
        .limit(1)
        .get().timeout(const Duration(seconds: 10));

    if (query.docs.isEmpty) {
      throw StateError('No open arena found for code $normalized.');
    }

    return _joinSpecificMatch(player: player, matchId: query.docs.first.id);
  }

  /// Attaches a scaled AI rival when random matchmaking waits 20s without a human player.
  Future<bool> attachAiBotToMatch({
    required String matchId,
    required PlayerProfile player,
    int attempt = 0,
  }) async {
    final DocumentReference<Map<String, dynamic>> matchRef = _db.collection('matches').doc(matchId);
    final DocumentReference<Map<String, dynamic>> queueRef =
        _db.collection('matchmakingQueue').doc(player.uid);

    try {
      return await _db.runTransaction<bool>((Transaction tx) async {
        final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(matchRef);
        if (!snap.exists) return false;
        final Map<String, dynamic> m = snap.data()!;
        if (m['status'] == 'both_ready' &&
            m['isBotMatch'] == true &&
            m['guestUid'] == 'BOT_AI') {
          return true;
        }
        if (m['status'] != 'waiting' ||
            m['mode'] != 'random' ||
            (m['guestUid'] as String? ?? '').isNotEmpty ||
            m['hostUid'] != player.uid) {
          return false;
        }

        final int stake = (m['stake'] as num?)?.toInt() ?? 500;
        final String fmtId = (m['duelFormat'] as String?) ?? 'pushup_60';
        final Map<String, String> pick = _botRoster[_rng.nextInt(_botRoster.length)];

        final int playerBase = player.best60sSet > 0 ? player.best60sSet : 20;
        final int stakeFloor = stake >= 1000000
            ? 44
            : stake >= 250000
                ? 36
                : stake >= 50000
                    ? 28
                    : stake >= 10000
                        ? 22
                        : 16;
        final int variance = _rng.nextInt(7) - 3;
        int target = max(playerBase, stakeFloor) + variance;
        target = target.clamp(12, 75);

        if (fmtId == 'pushup_blitz30') {
          target = (target * 0.55).round().clamp(10, 42);
        } else if (fmtId == 'pushup_race25') {
          target = 25;
        } else if (fmtId == 'plank_45') {
          final int plankBonus = stake >= 250000 ? 8 : (stake >= 10000 ? 4 : 0);
          target = (34 + plankBonus + (_rng.nextInt(5) - 2)).clamp(30, 45);
        }
        target = target.clamp(8, 85);

        final String botRank = stake >= 2500000
            ? 'Legend'
            : stake >= 250000
                ? 'Champion'
                : stake >= 50000
                    ? 'Challenger'
                    : stake >= 2500
                        ? 'Contender'
                        : 'Rookie';

        tx.update(matchRef, <String, dynamic>{
          'guestUid': 'BOT_AI',
          'guestName': pick['name']!,
          'guestAvatar': pick['avatar']!,
          'guestPhoto': '',
          'guestCountry': pick['country']!,
          'guestRank': botRank,
          'guestPaid': true,
          'guestReady': true,
          'hostReady': true,
          'isBotMatch': true,
          'botTargetReps': target,
          'pot': stake * 2,
          'status': MatchStatus.bothReady.firestoreValue,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.delete(queueRef);
        return true;
      });
    } on FirebaseException catch (e) {
      if (attempt < 1 && e.code == 'permission-denied') {
        await removeFromQueue(player.uid);
        return attachAiBotToMatch(
          matchId: matchId,
          player: player,
          attempt: attempt + 1,
        );
      }
      return false;
    }
  }

  Future<void> toggleReady({
    required String matchId,
    required String uid,
    required bool ready,
  }) async {
    final DocumentReference<Map<String, dynamic>> matchRef = _db.collection('matches').doc(matchId);
    await _db.runTransaction((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(matchRef);
      if (!snap.exists) return;
      final Map<String, dynamic> m = snap.data()!;
      if (m['status'] != 'lobby') return;

      final bool isHost = m['hostUid'] == uid;
      final bool oppReady = isHost ? (m['guestReady'] == true) : (m['hostReady'] == true);
      final String nextStatus = (ready && oppReady) ? 'both_ready' : 'lobby';

      tx.update(matchRef, <String, dynamic>{
        isHost ? 'hostReady' : 'guestReady': ready,
        isHost ? 'hostLastSeen' : 'guestLastSeen': FieldValue.serverTimestamp(),
        'status': nextStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> startCountdown(String matchId) async {
    final DocumentReference<Map<String, dynamic>> matchRef = _db.collection('matches').doc(matchId);
    await _db.runTransaction((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(matchRef);
      if (!snap.exists) return;
      final Map<String, dynamic> m = snap.data()!;
      if (m['status'] != 'both_ready' ||
          (m['guestUid'] as String? ?? '').isEmpty ||
          m['hostReady'] != true ||
          m['guestReady'] != true) {
        return;
      }
      tx.update(matchRef, <String, dynamic>{
        'status': MatchStatus.countdown.firestoreValue,
        'countdownStartedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> startLiveBattle({
    required String matchId,
    required DuelFormat format,
  }) async {
    final DocumentReference<Map<String, dynamic>> matchRef = _db.collection('matches').doc(matchId);
    await _db.runTransaction((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(matchRef);
      if (!snap.exists) return;
      final Map<String, dynamic> m = snap.data()!;
      if (m['status'] != 'countdown') return;

      final Timestamp endsAt = Timestamp.fromDate(
        DateTime.now().add(Duration(seconds: format.durationSec)),
      );
      tx.update(matchRef, <String, dynamic>{
        'status': MatchStatus.live.firestoreValue,
        'startedAt': FieldValue.serverTimestamp(),
        'endsAt': endsAt,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> sendHeartbeat({
    required String matchId,
    required String uid,
    required bool isHost,
  }) async {
    await _db.collection('matches').doc(matchId).update(<String, dynamic>{
      isHost ? 'hostLastSeen' : 'guestLastSeen': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Anti-cheat live rep sync (+1 strictly, >=500ms server interval, format cap, form 0-100).
  Future<bool> syncLiveRep({
    required String matchId,
    required bool isHost,
    required int nextReps,
    required int formScore,
    required int combo,
  }) async {
    final int safeForm = formScore.clamp(0, 100);
    final int safeCombo = combo.clamp(0, 500);
    final DocumentReference<Map<String, dynamic>> matchRef = _db.collection('matches').doc(matchId);
    try {
      return await _db.runTransaction<bool>((Transaction tx) async {
        final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(matchRef);
        if (!snap.exists) return false;
        final Map<String, dynamic> m = snap.data()!;
        if (m['status'] != 'live') return false;

        final DuelFormat fmt = DuelFormat.fromId(m['duelFormat'] as String?);
        final int currentReps =
            ((isHost ? m['hostReps'] : m['guestReps']) as num?)?.toInt() ?? 0;
        if (currentReps >= fmt.maxReps) return false;

        final Timestamp? lastRepAt =
            (isHost ? m['hostLastRepAt'] : m['guestLastRepAt']) as Timestamp?;
        if (lastRepAt != null &&
            DateTime.now().difference(lastRepAt.toDate()).inMilliseconds < 500) {
          return false;
        }

        tx.update(matchRef, <String, dynamic>{
          isHost ? 'hostReps' : 'guestReps': currentReps + 1,
          isHost ? 'hostForm' : 'guestForm': safeForm,
          isHost ? 'hostCombo' : 'guestCombo': safeCombo,
          isHost ? 'hostLastRepAt' : 'guestLastRepAt': FieldValue.serverTimestamp(),
          isHost ? 'hostLastSeen' : 'guestLastSeen': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        return true;
      });
    } on FirebaseException {
      return false;
    }
  }

  /// Syncs simulated AI rival reps (+1 strictly, >=500ms server interval, Action 8b).
  Future<bool> syncBotRepTelemetry({
    required String matchId,
    required int formScore,
    required int combo,
  }) async {
    final int safeForm = formScore.clamp(0, 100);
    final int safeCombo = combo.clamp(0, 500);
    final DocumentReference<Map<String, dynamic>> matchRef = _db.collection('matches').doc(matchId);
    try {
      return await _db.runTransaction<bool>((Transaction tx) async {
        final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(matchRef);
        if (!snap.exists) return false;
        final Map<String, dynamic> m = snap.data()!;
        if (m['status'] != 'live' || m['isBotMatch'] != true || m['guestUid'] != 'BOT_AI') {
          return false;
        }

        final DuelFormat fmt = DuelFormat.fromId(m['duelFormat'] as String?);
        final int guestReps = (m['guestReps'] as num?)?.toInt() ?? 0;
        if (guestReps >= fmt.maxReps) return false;

        final Timestamp? lastRepAt = m['guestLastRepAt'] as Timestamp?;
        if (lastRepAt != null &&
            DateTime.now().difference(lastRepAt.toDate()).inMilliseconds < 500) {
          return false;
        }

        tx.update(matchRef, <String, dynamic>{
          'guestReps': guestReps + 1,
          'guestForm': safeForm,
          'guestCombo': safeCombo,
          'guestLastRepAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        return true;
      });
    } on FirebaseException {
      return false;
    }
  }

  Future<void> cancelAndRefundMatch({
    required String matchId,
    required String uid,
    int attempt = 0,
  }) async {
    await removeFromQueue(uid);
    final DocumentReference<Map<String, dynamic>> matchRef = _db.collection('matches').doc(matchId);
    final DocumentReference<Map<String, dynamic>> playerRef = _db.collection('players').doc(uid);
    final DocumentReference<Map<String, dynamic>> ledgerRef =
        playerRef.collection('coinLedger').doc('refund_$matchId');

    try {
      await _db.runTransaction((Transaction tx) async {
        final DocumentSnapshot<Map<String, dynamic>> matchSnap = await tx.get(matchRef);
        final DocumentSnapshot<Map<String, dynamic>> playerSnap = await tx.get(playerRef);
        if (!matchSnap.exists || !playerSnap.exists) return;

        final Map<String, dynamic> m = matchSnap.data()!;
        final String status = (m['status'] as String?) ?? '';
        if (status != 'waiting' &&
            status != 'lobby' &&
            status != 'both_ready' &&
            status != 'cancelled') {
          return;
        }

        final bool isHost = m['hostUid'] == uid;
        final bool paid = isHost ? (m['hostPaid'] == true) : (m['guestPaid'] == true);
        final bool claimed = isHost ? (m['hostClaimed'] == true) : (m['guestClaimed'] == true);
        if (!paid || claimed) return;

        final int stake = (m['stake'] as num?)?.toInt() ?? 0;
        final int coins = (playerSnap.data()!['coins'] as num?)?.toInt() ?? 0;
        final int nextCoins = coins + stake;

        if (status == 'cancelled') {
          tx.update(matchRef, <String, dynamic>{
            isHost ? 'hostClaimed' : 'guestClaimed': true,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        } else {
          tx.update(matchRef, <String, dynamic>{
            'status': MatchStatus.cancelled.firestoreValue,
            isHost ? 'hostClaimed' : 'guestClaimed': true,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        tx.update(playerRef, <String, dynamic>{
          'coins': nextCoins,
          'lastMatchId': matchId,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        tx.set(ledgerRef, <String, dynamic>{
          'delta': stake,
          'balanceAfter': nextCoins,
          'reason': 'match_refund',
          'refId': matchId,
          'createdAt': FieldValue.serverTimestamp(),
        });
      });
    } on FirebaseException catch (e) {
      if (attempt < 1 && e.code == 'permission-denied') {
        await AuthService.repairPlayerProfileOnDb(_db, uid, force: true);
        return cancelAndRefundMatch(
          matchId: matchId,
          uid: uid,
          attempt: attempt + 1,
        );
      }
      rethrow;
    }
  }

  Future<void> claimDisconnectForfeit({
    required String matchId,
    required String myUid,
    required String oppUid,
  }) async {
    await _db.collection('matches').doc(matchId).update(<String, dynamic>{
      'status': MatchStatus.finished.firestoreValue,
      'winnerUid': myUid,
      'forfeitUid': oppUid,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<MatchSettlementResult> finishAndClaimMatch({
    required String matchId,
    required String uid,
    int attempt = 0,
  }) async {
    final DocumentReference<Map<String, dynamic>> matchRef = _db.collection('matches').doc(matchId);
    final DocumentReference<Map<String, dynamic>> playerRef = _db.collection('players').doc(uid);
    final DocumentReference<Map<String, dynamic>> historyRef =
        playerRef.collection('history').doc(matchId);
    final DocumentReference<Map<String, dynamic>> ledgerRef =
        playerRef.collection('coinLedger').doc('settle_$matchId');

    try {
      return await _db.runTransaction<MatchSettlementResult>((Transaction tx) async {
        final DocumentSnapshot<Map<String, dynamic>> matchSnap = await tx.get(matchRef);
        final DocumentSnapshot<Map<String, dynamic>> playerSnap = await tx.get(playerRef);
        if (!matchSnap.exists || !playerSnap.exists) {
          throw StateError('Match or profile not found.');
        }

        final Map<String, dynamic> m = matchSnap.data()!;
        final Map<String, dynamic> p = playerSnap.data()!;
        final bool isHost = m['hostUid'] == uid;
        final bool alreadyClaimed = isHost ? (m['hostClaimed'] == true) : (m['guestClaimed'] == true);

        final int myReps = ((isHost ? m['hostReps'] : m['guestReps']) as num?)?.toInt() ?? 0;
        final int oppReps = ((isHost ? m['guestReps'] : m['hostReps']) as num?)?.toInt() ?? 0;
        final int myForm = ((isHost ? m['hostForm'] : m['guestForm']) as num?)?.toInt() ?? 100;
        final int stake = (m['stake'] as num?)?.toInt() ?? 500;
        final int pot = (m['pot'] as num?)?.toInt() ?? stake * 2;
        final String forfeitUid = (m['forfeitUid'] as String?) ?? '';

        String winnerUid = (m['winnerUid'] as String?) ?? '';
        if (forfeitUid.isEmpty) {
          final int hostReps = (m['hostReps'] as num?)?.toInt() ?? 0;
          final int guestReps = (m['guestReps'] as num?)?.toInt() ?? 0;
          if (hostReps > guestReps) {
            winnerUid = m['hostUid'] as String;
          } else if (guestReps > hostReps) {
            winnerUid = m['guestUid'] as String;
          } else {
            winnerUid = 'TIE';
          }
        }

        final bool isWin = winnerUid == uid;
        final bool isTie = winnerUid == 'TIE';
        final String outcome = isWin ? 'WIN' : (isTie ? 'TIE' : 'LOSS');
        final int payout = isWin ? pot : (isTie ? stake : 0);
        final int xpEarned = isWin ? 120 : (isTie ? 60 : 35);

        if (alreadyClaimed) {
          return MatchSettlementResult(outcome: outcome, coinDelta: payout, xpEarned: xpEarned);
        }

        final bool oppDone = isHost
            ? (m['guestClaimed'] == true || m['isBotMatch'] == true || m['guestUid'] == 'BOT_AI')
            : (m['hostClaimed'] == true);

        final int prevCoins = (p['coins'] as num?)?.toInt() ?? 0;
        final int prevWins = (p['wins'] as num?)?.toInt() ?? 0;
        final int prevLosses = (p['losses'] as num?)?.toInt() ?? 0;
        final int prevTies = (p['ties'] as num?)?.toInt() ?? 0;
        final int prevTotalPushups = (p['totalPushups'] as num?)?.toInt() ?? 0;
        final int prevWinStreak = (p['winStreak'] as num?)?.toInt() ?? 0;
        final int prevBestStreak = (p['bestStreak'] as num?)?.toInt() ?? 0;
        final int prevBest60 = (p['best60sSet'] as num?)?.toInt() ?? 0;
        final int prevXp = (p['xp'] as num?)?.toInt() ?? 0;

        final int nextCoins = prevCoins + payout;
        final int nextWins = prevWins + (isWin ? 1 : 0);
        final int nextWinStreak = isWin ? (prevWinStreak + 1) : (isTie ? prevWinStreak : 0);
        final String nextRank = AuthService.safeRankTier(p['rankTier'], nextWins);
        final String rawOppName = (m[isHost ? 'guestName' : 'hostName'] as String?) ?? 'Rival';
        final String safeOppName = _sanitizeDisplayName(rawOppName);
        final String oppCountry =
            AuthService.safeCountryCode(m[isHost ? 'guestCountry' : 'hostCountry']);

        tx.update(matchRef, <String, dynamic>{
          'status': oppDone ? MatchStatus.settled.firestoreValue : MatchStatus.finished.firestoreValue,
          'settled': oppDone,
          'winnerUid': winnerUid,
          isHost ? 'hostClaimed' : 'guestClaimed': true,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        final Map<String, dynamic> missionPatch = EconomyService.buildDailyMissionIncrement(
          p,
          repsDelta: myReps,
          duelDelta: 1,
        );

        final Map<String, dynamic> playerUpdate = <String, dynamic>{
          'coins': nextCoins,
          if (isWin) 'wins': nextWins,
          if (!isWin && !isTie) 'losses': prevLosses + 1,
          if (isTie) 'ties': prevTies + 1,
          if (myReps > 0) 'totalPushups': prevTotalPushups + myReps,
          if (myReps > prevBest60) 'best60sSet': myReps,
          'winStreak': nextWinStreak,
          if (nextWinStreak > prevBestStreak) 'bestStreak': nextWinStreak,
          'rankTier': nextRank,
          'xp': prevXp + xpEarned,
          'lastMatchId': matchId,
          ...missionPatch,
          'updatedAt': FieldValue.serverTimestamp(),
        };

        tx.update(playerRef, playerUpdate);

        tx.set(historyRef, <String, dynamic>{
          'matchId': matchId,
          'opponentName': safeOppName,
          'opponentCountry': oppCountry,
          'duelFormat': (m['duelFormat'] as String?) ?? 'pushup_60',
          'isBot': m['isBotMatch'] == true,
          'myReps': myReps,
          'oppReps': oppReps,
          'myForm': myForm,
          'stake': stake,
          'pot': pot,
          'outcome': outcome,
          'coinDelta': payout,
          'xpEarned': xpEarned,
          'createdAt': FieldValue.serverTimestamp(),
        });

        if (payout > 0) {
          tx.set(ledgerRef, <String, dynamic>{
            'delta': payout,
            'balanceAfter': nextCoins,
            'reason': isWin ? 'match_win' : 'match_tie',
            'refId': matchId,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }

        return MatchSettlementResult(outcome: outcome, coinDelta: payout, xpEarned: xpEarned);
      });
    } on FirebaseException catch (e) {
      if (attempt < 1 && e.code == 'permission-denied') {
        await AuthService.repairPlayerProfileOnDb(_db, uid, force: true);
        return finishAndClaimMatch(
          matchId: matchId,
          uid: uid,
          attempt: attempt + 1,
        );
      }
      rethrow;
    }
  }

  Future<void> removeFromQueue(String uid) async {
    try {
      await _db.collection('matchmakingQueue').doc(uid).delete();
    } on Object {
      // Queue entry may already be gone.
    }
  }
}

final Provider<MatchService> matchServiceProvider = Provider<MatchService>((ref) {
  return MatchService(ref.watch(firestoreProvider));
});
