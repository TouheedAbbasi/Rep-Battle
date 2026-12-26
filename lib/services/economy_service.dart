import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../core/firestore_db.dart';
import '../data/catalog.dart';
import '../data/progression.dart';
import '../data/story_campaign.dart';
import 'auth_service.dart';

/// Single source of truth for atomic Firestore coin, shop, and story transactions.
class EconomyService {
  EconomyService(this._db);

  final FirebaseFirestore _db;

  Future<T> _runWithPlayerRecovery<T>(
    String uid,
    Future<T> Function() action,
  ) async {
    try {
      return await action();
    } on FirebaseException catch (e) {
      if (e.code != 'permission-denied') rethrow;
      await AuthService.repairPlayerProfileOnDb(_db, uid, force: true);
      return action();
    }
  }

  static int _streakCoinsForDay(int day) {
    if (day >= 7) return 5000;
    switch (day) {
      case 6:
        return 3000;
      case 5:
        return 2000;
      case 4:
        return 1500;
      case 3:
        return 1000;
      case 2:
        return 750;
      default:
        return 500;
    }
  }

  static int _streakXpForDay(int day) {
    if (day >= 7) return 300;
    switch (day) {
      case 6:
        return 225;
      case 5:
        return 200;
      case 4:
        return 175;
      case 3:
        return 150;
      case 2:
        return 125;
      default:
        return 100;
    }
  }

  static double _streakMultForDay(int day) {
    if (day >= 7) return 2.5;
    switch (day) {
      case 6:
        return 2.25;
      case 5:
        return 2.0;
      case 4:
        return 1.75;
      case 3:
        return 1.5;
      case 2:
        return 1.25;
      default:
        return 1.0;
    }
  }

  Future<int> _runDailyBonusTx(
    String uid, {
    int? streakOverride,
  }) async {
    final DocumentReference<Map<String, dynamic>> playerRef = _db.collection('players').doc(uid);
    final String ledgerId = 'daily_${DateTime.now().millisecondsSinceEpoch}';
    final DocumentReference<Map<String, dynamic>> ledgerRef =
        playerRef.collection('coinLedger').doc(ledgerId);

    return _db.runTransaction<int>((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(playerRef);
      if (!snap.exists) throw StateError('Player profile not found.');
      final Map<String, dynamic> d = snap.data()!;

      final Timestamp? lastClaim = d['lastDailyClaimAt'] as Timestamp?;
      final DateTime now = DateTime.now();
      int nextStreak = streakOverride ?? 1;

      if (streakOverride == null && lastClaim != null) {
        final Duration elapsed = now.difference(lastClaim.toDate());
        if (elapsed.inSeconds < AppConstants.dailyBonusCooldownHours * 3600 + 60) {
          throw StateError('Daily bonus is on cooldown.');
        }
        if (elapsed.inSeconds <= AppConstants.dailyStreakWindowHours * 3600 - 60) {
          final int currentStreak = (d['dailyLoginStreak'] as num?)?.toInt() ?? 0;
          nextStreak = currentStreak < 1 ? 1 : currentStreak + 1;
        }
      }

      final int coins = (d['coins'] as num?)?.toInt() ?? 0;
      final int xp = (d['xp'] as num?)?.toInt() ?? 0;
      final int rewardCoins = _streakCoinsForDay(nextStreak);
      final int rewardXp = _streakXpForDay(nextStreak);
      final double mult = _streakMultForDay(nextStreak);
      final int nextCoins = coins + rewardCoins;

      tx.update(playerRef, <String, dynamic>{
        'coins': nextCoins,
        'lastDailyClaimAt': FieldValue.serverTimestamp(),
        'dailyLoginStreak': nextStreak,
        'xp': xp + rewardXp,
        'xpMultiplier': mult,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      tx.set(ledgerRef, <String, dynamic>{
        'delta': rewardCoins,
        'balanceAfter': nextCoins,
        'reason': 'daily_bonus',
        'refId': 'day_$nextStreak',
        'createdAt': FieldValue.serverTimestamp(),
      });

      return rewardCoins;
    });
  }

  Future<int> claimDailyBonus(String uid) async {
    try {
      return await _runDailyBonusTx(uid);
    } on FirebaseException catch (e) {
      if (e.code != 'permission-denied') rethrow;

      try {
        final bool repaired = await AuthService.repairPlayerProfileOnDb(_db, uid, force: true);
        if (repaired) {
          return await _runDailyBonusTx(uid);
        }
      } on StateError {
        rethrow;
      } on FirebaseException {
        // Fall through to 48h window clock-skew check.
      }

      final DocumentSnapshot<Map<String, dynamic>> snap =
          await _db.collection('players').doc(uid).get();
      if (!snap.exists) rethrow;

      final Map<String, dynamic> d = snap.data()!;
      final Timestamp? lastClaim = d['lastDailyClaimAt'] as Timestamp?;
      if (lastClaim == null) rethrow;

      final Duration elapsed = DateTime.now().difference(lastClaim.toDate());
      final int currentStreak = (d['dailyLoginStreak'] as num?)?.toInt() ?? 0;
      final bool withinWindow =
          elapsed.inSeconds <= AppConstants.dailyStreakWindowHours * 3600 - 60;
      final int primaryStreak = withinWindow ? (currentStreak < 1 ? 1 : currentStreak + 1) : 1;
      final int altStreak = primaryStreak == 1 ? (currentStreak < 1 ? 1 : currentStreak + 1) : 1;

      if (altStreak != primaryStreak) {
        try {
          return await _runDailyBonusTx(uid, streakOverride: altStreak);
        } on FirebaseException catch (retryErr) {
          if (retryErr.code == 'permission-denied' && elapsed.inHours < 24) {
            throw StateError('Daily bonus is on cooldown.');
          }
          rethrow;
        }
      }

      if (elapsed.inHours < 24) {
        throw StateError('Daily bonus is on cooldown.');
      }
      rethrow;
    }
  }

  Future<int> claimEmergencyRefill(String uid) async {
    return _runWithPlayerRecovery<int>(uid, () async {
      final DocumentReference<Map<String, dynamic>> playerRef = _db.collection('players').doc(uid);
      final String ledgerId = 'refill_${DateTime.now().millisecondsSinceEpoch}';
      final DocumentReference<Map<String, dynamic>> ledgerRef =
          playerRef.collection('coinLedger').doc(ledgerId);

      return _db.runTransaction<int>((Transaction tx) async {
        final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(playerRef);
        if (!snap.exists) throw StateError('Player profile not found.');
        final int coins = (snap.data()!['coins'] as num?)?.toInt() ?? 0;
        if (coins >= AppConstants.emergencyRefillThreshold) {
          throw StateError('Refill is only available below 50 coins.');
        }
        final int nextCoins = coins + AppConstants.emergencyRefillCoins;
        tx.update(playerRef, <String, dynamic>{
          'coins': nextCoins,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.set(ledgerRef, <String, dynamic>{
          'delta': AppConstants.emergencyRefillCoins,
          'balanceAfter': nextCoins,
          'reason': 'emergency_refill',
          'refId': ledgerId,
          'createdAt': FieldValue.serverTimestamp(),
        });
        return AppConstants.emergencyRefillCoins;
      });
    });
  }

  /// Atomically purchases & equips a cosmetic item, or equips it if already owned.
  Future<bool> buyOrEquipCosmetic({
    required String uid,
    required CosmeticItem item,
  }) async {
    return _runWithPlayerRecovery<bool>(uid, () async {
      final DocumentReference<Map<String, dynamic>> playerRef = _db.collection('players').doc(uid);

      final String ledgerId =
          'shop_${item.category.name}_${item.id}_${DateTime.now().millisecondsSinceEpoch}';
      final DocumentReference<Map<String, dynamic>> ledgerRef =
          playerRef.collection('coinLedger').doc(ledgerId);

      return _db.runTransaction<bool>((Transaction tx) async {
        final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(playerRef);
        if (!snap.exists) throw StateError('Player profile not found.');
        final Map<String, dynamic> d = snap.data()!;

        final String ownedField = item.category.ownedField;
        final String equippedField = item.category.equippedField;
        final List<String> fallbackOwned = item.category == CosmeticCategory.avatar
            ? const <String>['challenger', 'rival']
            : <String>[item.category.starterId];
        final List<String> owned = ((d[ownedField] as List<dynamic>?) ?? fallbackOwned)
            .whereType<String>()
            .toList();

        final bool isStarterAvatar =
            item.category == CosmeticCategory.avatar && (item.id == 'challenger' || item.id == 'rival');
        final bool alreadyOwned =
            isStarterAvatar || item.id == item.category.starterId || owned.contains(item.id);
        if (alreadyOwned) {
          tx.update(playerRef, <String, dynamic>{
            equippedField: item.id,
            'updatedAt': FieldValue.serverTimestamp(),
          });
          return false; // Equipped, no purchase performed.
        }

        final int coins = (d['coins'] as num?)?.toInt() ?? 0;
        if (coins < item.price) {
          throw StateError('Not enough coins.');
        }

        final int nextCoins = coins - item.price;
        final List<String> nextOwned = <String>[...owned, item.id];

        tx.update(playerRef, <String, dynamic>{
          'coins': nextCoins,
          ownedField: nextOwned,
          equippedField: item.id,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        tx.set(ledgerRef, <String, dynamic>{
          'delta': -item.price,
          'balanceAfter': nextCoins,
          'reason': 'shop_purchase',
          'refId': '${item.category.name}:${item.id}',
          'createdAt': FieldValue.serverTimestamp(),
        });

        return true; // Purchased & equipped.
      });
    });
  }

  Future<int> claimStoryStageResult({
    required String uid,
    required StoryStage stage,
    required int stars,
  }) async {
    return _runWithPlayerRecovery<int>(uid, () async {
      final int safeStars = stars.clamp(1, 3);
      final DocumentReference<Map<String, dynamic>> playerRef = _db.collection('players').doc(uid);
      final String ledgerId = 'story_${stage.level}_${DateTime.now().millisecondsSinceEpoch}';
      final DocumentReference<Map<String, dynamic>> ledgerRef =
          playerRef.collection('coinLedger').doc(ledgerId);

      return _db.runTransaction<int>((Transaction tx) async {
        final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(playerRef);
        if (!snap.exists) throw StateError('Player profile not found.');
        final Map<String, dynamic> d = snap.data()!;

        final int currentLevel = (d['storyLevel'] as num?)?.toInt() ?? 0;
        final Map<String, int> prevStars = <String, int>{};
        final Object? rawStars = d['storyStars'];
        if (rawStars is Map) {
          rawStars.forEach((Object? k, Object? v) {
            if (k is String && v is num) prevStars[k] = v.toInt();
          });
        }

        final String key = stage.level.toString();
        final int existingStar = prevStars[key] ?? 0;
        final Map<String, int> nextStars = Map<String, int>.from(prevStars)
          ..[key] = safeStars > existingStar ? safeStars : existingStar;

        final Map<String, dynamic> missionPatch = buildDailyMissionIncrement(
          d,
          repsDelta: stage.targetReps,
          storyDelta: 1,
        );

        if (stage.level == currentLevel + 1) {
          final int coins = (d['coins'] as num?)?.toInt() ?? 0;
          final int xp = (d['xp'] as num?)?.toInt() ?? 0;
          final int nextCoins = coins + stage.rewardCoins;
          tx.update(playerRef, <String, dynamic>{
            'coins': nextCoins,
            'xp': xp + stage.rewardXp,
            'storyLevel': stage.level,
            'storyStars': nextStars,
            ...missionPatch,
            'updatedAt': FieldValue.serverTimestamp(),
          });
          tx.set(ledgerRef, <String, dynamic>{
            'delta': stage.rewardCoins,
            'balanceAfter': nextCoins,
            'reason': 'story_stage',
            'refId': 'level_${stage.level}',
            'createdAt': FieldValue.serverTimestamp(),
          });
          return stage.rewardCoins;
        }

        if (stage.level <= currentLevel) {
          tx.update(playerRef, <String, dynamic>{
            'storyStars': nextStars,
            ...missionPatch,
            'updatedAt': FieldValue.serverTimestamp(),
          });
          return 0;
        }

        throw StateError('Previous stage must be cleared first.');
      });
    });
  }

  /// Builds minimal daily mission update keys complying strictly with firestore.rules isValidMissionProgressUpdate.
  static Map<String, dynamic> buildDailyMissionIncrement(
    Map<String, dynamic> prev, {
    int repsDelta = 0,
    int storyDelta = 0,
    int duelDelta = 0,
  }) {
    final String today = utcDayKey();
    final String prevDay = (prev['dailyMissionDay'] as String?) ?? '';
    final int safeReps = repsDelta.clamp(0, 500);
    final int safeStory = storyDelta.clamp(0, 1);
    final int safeDuels = duelDelta.clamp(0, 1);

    if (prevDay != today) {
      return <String, dynamic>{
        'dailyMissionDay': today,
        'dailyMissionReps': safeReps,
        'dailyMissionStory': safeStory,
        'dailyMissionDuels': safeDuels,
        'dailyMissionClaimed': <String>[],
      };
    }

    final int prevReps = (prev['dailyMissionReps'] as num?)?.toInt() ?? 0;
    final int prevStory = (prev['dailyMissionStory'] as num?)?.toInt() ?? 0;
    final int prevDuels = (prev['dailyMissionDuels'] as num?)?.toInt() ?? 0;

    return <String, dynamic>{
      'dailyMissionDay': today,
      if (safeReps > 0) 'dailyMissionReps': prevReps + safeReps,
      if (safeStory > 0) 'dailyMissionStory': prevStory + safeStory,
      if (safeDuels > 0) 'dailyMissionDuels': prevDuels + safeDuels,
    };
  }

  Future<int> claimDailyMissionReward(String uid, String missionId) async {
    final DailyMissionDef? def = getDailyMissionById(missionId);
    if (def == null) {
      throw StateError('Unknown daily mission.');
    }

    return _runWithPlayerRecovery<int>(uid, () async {
      final DocumentReference<Map<String, dynamic>> playerRef = _db.collection('players').doc(uid);
      final String today = utcDayKey();
      final String ledgerId = 'mission_${today}_${missionId}_${DateTime.now().millisecondsSinceEpoch}';
      final DocumentReference<Map<String, dynamic>> ledgerRef =
          playerRef.collection('coinLedger').doc(ledgerId);

      return _db.runTransaction<int>((Transaction tx) async {
        final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(playerRef);
        if (!snap.exists) throw StateError('Player profile not found.');
        final Map<String, dynamic> d = snap.data()!;

        if ((d['dailyMissionDay'] as String?) != today) {
          throw StateError('Mission progress has reset for a new UTC day.');
        }

        final List<String> claimed = ((d['dailyMissionClaimed'] as List<dynamic>?) ?? <dynamic>[])
            .whereType<String>()
            .toList();
        if (claimed.contains(missionId)) {
          throw StateError('Mission reward already claimed today.');
        }

        final int progress = missionId == 'reps_15'
            ? ((d['dailyMissionReps'] as num?)?.toInt() ?? 0)
            : missionId == 'story_1'
                ? ((d['dailyMissionStory'] as num?)?.toInt() ?? 0)
                : ((d['dailyMissionDuels'] as num?)?.toInt() ?? 0);

        if (progress < def.target) {
          throw StateError('Complete the mission objective first.');
        }

        final int prevCoins = (d['coins'] as num?)?.toInt() ?? 0;
        final int prevXp = (d['xp'] as num?)?.toInt() ?? 0;
        final int nextCoins = prevCoins + def.rewardCoins;

        tx.update(playerRef, <String, dynamic>{
          'coins': nextCoins,
          'xp': prevXp + def.rewardXp,
          'dailyMissionClaimed': <String>[...claimed, missionId],
          'updatedAt': FieldValue.serverTimestamp(),
        });

        tx.set(ledgerRef, <String, dynamic>{
          'delta': def.rewardCoins,
          'balanceAfter': nextCoins,
          'reason': 'daily_mission',
          'refId': missionId,
          'createdAt': FieldValue.serverTimestamp(),
        });

        return def.rewardCoins;
      });
    });
  }

  Future<int> claimTrophyRoadReward(String uid, String tierId) async {
    final TrophyRoadTier? tier = getTrophyTierById(tierId);
    if (tier == null) {
      throw StateError('Unknown trophy road tier.');
    }

    return _runWithPlayerRecovery<int>(uid, () async {
      final DocumentReference<Map<String, dynamic>> playerRef = _db.collection('players').doc(uid);
      final String ledgerId = 'trophy_${tierId}_${DateTime.now().millisecondsSinceEpoch}';
      final DocumentReference<Map<String, dynamic>> ledgerRef =
          playerRef.collection('coinLedger').doc(ledgerId);

      return _db.runTransaction<int>((Transaction tx) async {
        final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(playerRef);
        if (!snap.exists) throw StateError('Player profile not found.');
        final Map<String, dynamic> d = snap.data()!;

        final int wins = (d['wins'] as num?)?.toInt() ?? 0;
        if (wins < tier.winsRequired) {
          throw StateError('Win ${tier.winsRequired} duels to unlock this milestone.');
        }

        final List<String> claimed = ((d['claimedTrophyRoad'] as List<dynamic>?) ?? <dynamic>[])
            .whereType<String>()
            .toList();
        if (claimed.contains(tierId)) {
          throw StateError('Trophy milestone already claimed.');
        }

        final int prevCoins = (d['coins'] as num?)?.toInt() ?? 0;
        final int prevXp = (d['xp'] as num?)?.toInt() ?? 0;
        final int nextCoins = prevCoins + tier.rewardCoins;

        tx.update(playerRef, <String, dynamic>{
          'coins': nextCoins,
          'xp': prevXp + tier.rewardXp,
          'claimedTrophyRoad': <String>[...claimed, tierId],
          'updatedAt': FieldValue.serverTimestamp(),
        });

        tx.set(ledgerRef, <String, dynamic>{
          'delta': tier.rewardCoins,
          'balanceAfter': nextCoins,
          'reason': 'trophy_road',
          'refId': tierId,
          'createdAt': FieldValue.serverTimestamp(),
        });

        return tier.rewardCoins;
      });
    });
  }

  static const int adRewardCoins = 200;
  static const Duration adCooldown = Duration(minutes: 10);

  /// Pays coins after a fully watched rewarded ad, at most once per cooldown.
  Future<int> claimAdReward(String uid) async {
    return _runWithPlayerRecovery<int>(uid, () async {
      final DocumentReference<Map<String, dynamic>> playerRef = _db.collection('players').doc(uid);
      final DocumentReference<Map<String, dynamic>> ledgerRef =
          playerRef.collection('coinLedger').doc('ad_${DateTime.now().millisecondsSinceEpoch}');

      return _db.runTransaction<int>((Transaction tx) async {
        final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(playerRef);
        if (!snap.exists) throw StateError('Player profile not found.');
        final Map<String, dynamic> d = snap.data()!;

        final Object? last = d['lastAdRewardAt'];
        if (last is Timestamp && DateTime.now().difference(last.toDate()) < adCooldown) {
          throw StateError('Next ad reward unlocks in a few minutes.');
        }

        final int nextCoins = ((d['coins'] as num?)?.toInt() ?? 0) + adRewardCoins;
        final int claimed = (d['adRewardsClaimed'] as num?)?.toInt() ?? 0;

        tx.update(playerRef, <String, dynamic>{
          'coins': nextCoins,
          'lastAdRewardAt': FieldValue.serverTimestamp(),
          'adRewardsClaimed': claimed + 1,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.set(ledgerRef, <String, dynamic>{
          'delta': adRewardCoins,
          'balanceAfter': nextCoins,
          'reason': 'rewarded_ad',
          'refId': 'startio',
          'createdAt': FieldValue.serverTimestamp(),
        });

        return adRewardCoins;
      });
    });
  }

  static const List<int> luckySpinWedges = <int>[
    500,
    1000,
    2500,
    5000,
    10000,
    25000,
    50000,
    100000,
  ];

  Future<int> _runLuckySpinTx(String uid, int wedgeCoins) async {
    final DocumentReference<Map<String, dynamic>> playerRef = _db.collection('players').doc(uid);
    final String ledgerId = 'spin_${DateTime.now().millisecondsSinceEpoch}';
    final DocumentReference<Map<String, dynamic>> ledgerRef =
        playerRef.collection('coinLedger').doc(ledgerId);

    return _db.runTransaction<int>((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(playerRef);
      if (!snap.exists) throw StateError('Player profile not found.');
      final Map<String, dynamic> d = snap.data()!;

      final Timestamp? lastSpin = d['lastSpinAt'] as Timestamp?;
      if (lastSpin != null) {
        final Duration elapsed = DateTime.now().difference(lastSpin.toDate());
        if (elapsed.inSeconds < AppConstants.luckySpinCooldownHours * 3600 + 60) {
          throw StateError('Daily Lucky Spin already used today.');
        }
      }

      final int coins = (d['coins'] as num?)?.toInt() ?? 0;
      final int spinsTotal = (d['spinsTotal'] as num?)?.toInt() ?? 0;
      final int nextCoins = coins + wedgeCoins;
      final int nextSpins = spinsTotal + 1;

      tx.update(playerRef, <String, dynamic>{
        'coins': nextCoins,
        'lastSpinAt': FieldValue.serverTimestamp(),
        'spinsTotal': nextSpins,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      tx.set(ledgerRef, <String, dynamic>{
        'delta': wedgeCoins,
        'balanceAfter': nextCoins,
        'reason': 'lucky_spin',
        'refId': 'spin_$nextSpins',
        'createdAt': FieldValue.serverTimestamp(),
      });

      return wedgeCoins;
    });
  }

  /// Atomically claims the Daily Lucky Spin wheel reward (20h server cooldown).
  Future<int> claimDailyLuckySpin(String uid, int wedgeCoins) async {
    if (!luckySpinWedges.contains(wedgeCoins)) {
      throw StateError('Invalid spin reward.');
    }
    return _runWithPlayerRecovery<int>(uid, () => _runLuckySpinTx(uid, wedgeCoins));
  }
}

final Provider<EconomyService> economyServiceProvider = Provider<EconomyService>((ref) {
  return EconomyService(ref.watch(firestoreProvider));
});
