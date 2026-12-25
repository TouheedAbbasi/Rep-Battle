import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/constants.dart';
import '../core/firestore_db.dart';
import '../data/models.dart';

/// Single source of truth for Firebase Auth, Google Sign-In, and player profile lifecycle.
class AuthService {
  AuthService({
    required FirebaseAuth auth,
    required FirebaseFirestore db,
    GoogleSignIn? googleSignIn,
  })  : _auth = auth,
        _db = db,
        _googleSignIn = googleSignIn ?? GoogleSignIn(scopes: const <String>['email']);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final GoogleSignIn _googleSignIn;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Stream<PlayerProfile?> watchPlayerProfile(String uid) {
    return _db
        .collection('players')
        .doc(uid)
        .snapshots()
        .map((DocumentSnapshot<Map<String, dynamic>> doc) {
      if (!doc.exists) return null;
      return PlayerProfile.fromDoc(doc);
    });
  }

  Future<UserCredential?> signInWithGoogle() async {
    final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
    if (googleUser == null) return null;

    final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
    final OAuthCredential credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    final UserCredential userCred = await _auth.signInWithCredential(credential);
    final User? user = userCred.user;
    if (user != null) {
      await ensurePlayerProfile(user);
    }
    return userCred;
  }

  static const Set<String> _allowedAvatars = <String>{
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

  static const Set<String> _allowedRanks = <String>{
    'Rookie',
    'Contender',
    'Challenger',
    'Champion',
    'Legend',
  };

  static const Set<String> _allowedPlayerKeys = <String>{
    'uid',
    'displayName',
    'avatarKey',
    'photoUrl',
    'countryCode',
    'bio',
    'age',
    'heightCm',
    'weightKg',
    'coins',
    'wins',
    'losses',
    'ties',
    'totalPushups',
    'best60sSet',
    'winStreak',
    'bestStreak',
    'rankTier',
    'lastDailyClaimAt',
    'dailyLoginStreak',
    'xp',
    'xpMultiplier',
    'lastAdRewardAt',
    'adRewardsClaimed',
    'lastSpinAt',
    'spinsTotal',
    'storyLevel',
    'storyStars',
    'claimedStoryChests',
    'dailyMissionDay',
    'dailyMissionReps',
    'dailyMissionStory',
    'dailyMissionDuels',
    'dailyMissionClaimed',
    'claimedAchievements',
    'claimedTrophyRoad',
    'squadId',
    'squadTag',
    'ownedAvatars',
    'ownedFrames',
    'ownedBanners',
    'ownedBadges',
    'ownedTitles',
    'ownedEmotes',
    'ownedAnnouncers',
    'equippedFrame',
    'equippedBanner',
    'equippedBadge',
    'equippedTitle',
    'equippedEmote',
    'equippedAnnouncer',
    'lastMatchId',
    'createdAt',
    'updatedAt',
  };

  static String safeAvatarKey(Object? raw) {
    if (raw is String && _allowedAvatars.contains(raw)) return raw;
    return 'challenger';
  }

  static String safeRankTier(Object? raw, int wins) {
    if (raw is String && _allowedRanks.contains(raw)) return raw;
    if (wins >= 25) return 'Legend';
    if (wins >= 15) return 'Champion';
    if (wins >= 8) return 'Challenger';
    if (wins >= 3) return 'Contender';
    return 'Rookie';
  }

  static String safeCountryCode(Object? raw) {
    if (raw is String) {
      final String upper = raw.trim().toUpperCase();
      if (RegExp(r'^[A-Z]{2}$').hasMatch(upper)) return upper;
    }
    return '';
  }

  static String safePhotoUrl(Object? raw) {
    if (raw is! String || raw.isEmpty || raw.length > 45000) return '';
    if (raw.startsWith('https://')) return raw;
    if (RegExp(r'^data:image/(jpeg|jpg|png|webp);base64,[A-Za-z0-9+/=]+$').hasMatch(raw)) {
      return raw;
    }
    return '';
  }

  static List<String> _safeCosmeticList(Object? raw, List<String> fallback) {
    if (raw is! List || raw.length > 25) return fallback;
    final List<String> items = raw.whereType<String>().toList();
    if (items.length != raw.length || items.any((String s) => s.length > 64)) return fallback;
    return items;
  }

  static bool _isValidCosmeticList(Object? raw) {
    if (raw is! List || raw.length > 25) return false;
    return raw.every((Object? item) => item is String && item.length <= 64);
  }

  static bool _isIntInRange(Object? raw, int minVal, int maxVal) {
    return raw is int && raw >= minVal && raw <= maxVal;
  }

  static bool _isValidOptInt(Object? raw, int minVal, int maxVal) {
    return raw == null || _isIntInRange(raw, minVal, maxVal);
  }

  static bool _isValidStoryStarsMap(Object? raw) {
    if (raw is! Map || raw.length > 18) return false;
    return raw.keys.every((Object? k) {
      if (k is! String) return false;
      return RegExp(r'^([1-9]|1[0-8])$').hasMatch(k);
    });
  }

  static String _safeEquipped(Object? raw, List<String> owned, String fallback) {
    if (raw is String && raw.length <= 40 && (raw == fallback || owned.contains(raw))) {
      return raw;
    }
    return fallback;
  }

  static bool _valuesEqual(Object? a, Object? b) {
    if (identical(a, b)) return true;
    if (a is Timestamp && b is Timestamp) {
      return a.seconds == b.seconds && a.nanoseconds == b.nanoseconds;
    }
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (int i = 0; i < a.length; i++) {
        if (!_valuesEqual(a[i], b[i])) return false;
      }
      return true;
    }
    if (a is Map && b is Map) {
      if (a.length != b.length) return false;
      for (final Object? key in a.keys) {
        if (!b.containsKey(key) || !_valuesEqual(a[key], b[key])) return false;
      }
      return true;
    }
    return a == b;
  }

  /// Self-heals drifted/legacy /players/{uid} documents via Action 0 in firestore.rules.
  static Future<bool> repairPlayerProfileOnDb(
    FirebaseFirestore db,
    String uid, {
    String? fallbackName,
    String? fallbackPhoto,
    bool force = false,
  }) async {
    final DocumentReference<Map<String, dynamic>> playerRef = db.collection('players').doc(uid);
    return db.runTransaction<bool>((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(playerRef);
      if (!snap.exists) return false;
      final Map<String, dynamic> d = snap.data() ?? <String, dynamic>{};

      final bool hasMissingReq = !d.containsKey('uid') ||
          !d.containsKey('displayName') ||
          !d.containsKey('avatarKey') ||
          !d.containsKey('coins') ||
          !d.containsKey('wins') ||
          !d.containsKey('losses') ||
          !d.containsKey('ties') ||
          !d.containsKey('totalPushups') ||
          !d.containsKey('best60sSet') ||
          !d.containsKey('winStreak') ||
          !d.containsKey('bestStreak') ||
          !d.containsKey('rankTier') ||
          !d.containsKey('lastDailyClaimAt') ||
          !d.containsKey('lastMatchId') ||
          d['createdAt'] is! Timestamp ||
          d['updatedAt'] is! Timestamp;
      final bool hasExtra = d.keys.any((String k) => !_allowedPlayerKeys.contains(k));

      final List<String> checkAvatars =
          _isValidCosmeticList(d['ownedAvatars']) ? List<String>.from(d['ownedAvatars'] as List) : <String>['challenger', 'rival'];
      final List<String> checkFrames =
          _isValidCosmeticList(d['ownedFrames']) ? List<String>.from(d['ownedFrames'] as List) : <String>['default'];
      final List<String> checkBanners =
          _isValidCosmeticList(d['ownedBanners']) ? List<String>.from(d['ownedBanners'] as List) : <String>['default'];
      final List<String> checkBadges =
          _isValidCosmeticList(d['ownedBadges']) ? List<String>.from(d['ownedBadges'] as List) : <String>['none'];
      final List<String> checkTitles =
          _isValidCosmeticList(d['ownedTitles']) ? List<String>.from(d['ownedTitles'] as List) : <String>['none'];
      final List<String> checkEmotes =
          _isValidCosmeticList(d['ownedEmotes']) ? List<String>.from(d['ownedEmotes'] as List) : <String>['none'];
      final List<String> checkAnnouncers =
          _isValidCosmeticList(d['ownedAnnouncers']) ? List<String>.from(d['ownedAnnouncers'] as List) : <String>['default'];

      final bool hasInvalidTypes = d['uid'] != uid ||
          d['displayName'] is! String ||
          (d['displayName'] as String).isEmpty ||
          (d['displayName'] as String).length > 32 ||
          d['avatarKey'] is! String ||
          !_allowedAvatars.contains(d['avatarKey']) ||
          (d['avatarKey'] != 'challenger' &&
              d['avatarKey'] != 'rival' &&
              !checkAvatars.contains(d['avatarKey'])) ||
          (d['photoUrl'] != null && safePhotoUrl(d['photoUrl']) != d['photoUrl']) ||
          (d['countryCode'] != null &&
              (d['countryCode'] is! String ||
                  ((d['countryCode'] as String).isNotEmpty &&
                      !RegExp(r'^[A-Z]{2}$').hasMatch(d['countryCode'] as String)))) ||
          (d['bio'] != null && (d['bio'] is! String || (d['bio'] as String).length > 100)) ||
          !_isIntInRange(d['coins'], 0, 1000000000) ||
          !_isIntInRange(d['wins'], 0, 1000000) ||
          !_isIntInRange(d['losses'], 0, 1000000) ||
          !_isIntInRange(d['ties'], 0, 1000000) ||
          !_isIntInRange(d['totalPushups'], 0, 100000000) ||
          !_isIntInRange(d['best60sSet'], 0, 500) ||
          !_isIntInRange(d['winStreak'], 0, 100000) ||
          !_isIntInRange(d['bestStreak'], 0, 100000) ||
          d['rankTier'] is! String ||
          !_allowedRanks.contains(d['rankTier']) ||
          (d['lastDailyClaimAt'] != null && d['lastDailyClaimAt'] is! Timestamp) ||
          (d['lastAdRewardAt'] != null && d['lastAdRewardAt'] is! Timestamp) ||
          (d['lastSpinAt'] != null && d['lastSpinAt'] is! Timestamp) ||
          d['lastMatchId'] is! String ||
          (d['lastMatchId'] as String).length > 128 ||
          !_isValidOptInt(d['age'], 0, 120) ||
          !_isValidOptInt(d['heightCm'], 0, 260) ||
          !_isValidOptInt(d['weightKg'], 0, 300) ||
          !_isValidOptInt(d['dailyLoginStreak'], 0, 36500) ||
          !_isValidOptInt(d['xp'], 0, 1000000000) ||
          (d['xpMultiplier'] != null &&
              (d['xpMultiplier'] is! num ||
                  (d['xpMultiplier'] as num) < 1.0 ||
                  (d['xpMultiplier'] as num) > 5.0)) ||
          !_isValidOptInt(d['adRewardsClaimed'], 0, 1000000) ||
          !_isValidOptInt(d['spinsTotal'], 0, 1000000) ||
          !_isValidOptInt(d['storyLevel'], 0, 50) ||
          (d['storyStars'] != null && !_isValidStoryStarsMap(d['storyStars'])) ||
          (d['claimedStoryChests'] != null &&
              (d['claimedStoryChests'] is! List ||
                  (d['claimedStoryChests'] as List).length > 6 ||
                  (d['claimedStoryChests'] as List)
                      .any((Object? x) => x is! String || !RegExp(r'^ch[1-6]$').hasMatch(x)))) ||
          (d['dailyMissionDay'] != null &&
              (d['dailyMissionDay'] is! String ||
                  ((d['dailyMissionDay'] as String).isNotEmpty &&
                      !RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$')
                          .hasMatch(d['dailyMissionDay'] as String)))) ||
          !_isValidOptInt(d['dailyMissionReps'], 0, 50000) ||
          !_isValidOptInt(d['dailyMissionStory'], 0, 500) ||
          !_isValidOptInt(d['dailyMissionDuels'], 0, 500) ||
          (d['dailyMissionClaimed'] != null &&
              (d['dailyMissionClaimed'] is! List ||
                  (d['dailyMissionClaimed'] as List).length > 3 ||
                  (d['dailyMissionClaimed'] as List).any((Object? x) =>
                      x != 'reps_15' && x != 'story_1' && x != 'duel_1'))) ||
          (d['squadId'] != null &&
              (d['squadId'] is! String || (d['squadId'] as String).length > 64)) ||
          (d['squadTag'] != null &&
              (d['squadTag'] is! String || (d['squadTag'] as String).length > 8)) ||
          (d['claimedAchievements'] != null && !_isValidCosmeticList(d['claimedAchievements'])) ||
          (d['claimedTrophyRoad'] != null && !_isValidCosmeticList(d['claimedTrophyRoad'])) ||
          (d['ownedAvatars'] != null && !_isValidCosmeticList(d['ownedAvatars'])) ||
          (d['ownedFrames'] != null && !_isValidCosmeticList(d['ownedFrames'])) ||
          (d['ownedBanners'] != null && !_isValidCosmeticList(d['ownedBanners'])) ||
          (d['ownedBadges'] != null && !_isValidCosmeticList(d['ownedBadges'])) ||
          (d['ownedTitles'] != null && !_isValidCosmeticList(d['ownedTitles'])) ||
          (d['ownedEmotes'] != null && !_isValidCosmeticList(d['ownedEmotes'])) ||
          (d['ownedAnnouncers'] != null && !_isValidCosmeticList(d['ownedAnnouncers'])) ||
          (d['equippedFrame'] != null &&
              (d['equippedFrame'] is! String ||
                  (d['equippedFrame'] != 'default' && !checkFrames.contains(d['equippedFrame'])))) ||
          (d['equippedBanner'] != null &&
              (d['equippedBanner'] is! String ||
                  (d['equippedBanner'] != 'default' &&
                      !checkBanners.contains(d['equippedBanner'])))) ||
          (d['equippedBadge'] != null &&
              (d['equippedBadge'] is! String ||
                  (d['equippedBadge'] != 'none' && !checkBadges.contains(d['equippedBadge'])))) ||
          (d['equippedTitle'] != null &&
              (d['equippedTitle'] is! String ||
                  (d['equippedTitle'] != 'none' && !checkTitles.contains(d['equippedTitle'])))) ||
          (d['equippedEmote'] != null &&
              (d['equippedEmote'] is! String ||
                  (d['equippedEmote'] != 'none' && !checkEmotes.contains(d['equippedEmote'])))) ||
          (d['equippedAnnouncer'] != null &&
              (d['equippedAnnouncer'] is! String ||
                  (d['equippedAnnouncer'] != 'default' &&
                      !checkAnnouncers.contains(d['equippedAnnouncer']))));

      if (!force && !hasMissingReq && !hasExtra && !hasInvalidTypes) {
        return false;
      }

      int clampInt(Object? v, int minVal, int maxVal, int fallback) {
        if (v is num) {
          final int i = v.toInt();
          if (i >= minVal && i <= maxVal) return i;
        }
        return fallback;
      }

      final int wins = clampInt(d['wins'], 0, 1000000, 0);
      final List<String> ownedAvatars =
          _safeCosmeticList(d['ownedAvatars'], <String>['challenger', 'rival']);
      final List<String> ownedFrames = _safeCosmeticList(d['ownedFrames'], <String>['default']);
      final List<String> ownedBanners = _safeCosmeticList(d['ownedBanners'], <String>['default']);
      final List<String> ownedBadges = _safeCosmeticList(d['ownedBadges'], <String>['none']);
      final List<String> ownedTitles = _safeCosmeticList(d['ownedTitles'], <String>['none']);
      final List<String> ownedEmotes = _safeCosmeticList(d['ownedEmotes'], <String>['none']);
      final List<String> ownedAnnouncers =
          _safeCosmeticList(d['ownedAnnouncers'], <String>['default']);

      final String rawAvatar = safeAvatarKey(d['avatarKey']);
      final String avatarKey =
          (rawAvatar == 'challenger' || rawAvatar == 'rival' || ownedAvatars.contains(rawAvatar))
              ? rawAvatar
              : 'challenger';

      final String rawName = ((d['displayName'] as String?) ?? fallbackName ?? 'Athlete').trim();
      final String safeName = rawName.isEmpty
          ? 'Athlete'
          : (rawName.length > 32 ? rawName.substring(0, 32) : rawName);

      final String rawMatchId = (d['lastMatchId'] as String?) ?? '';
      final String safeMatchId = RegExp(r'^[a-zA-Z0-9_\-]{0,128}$').hasMatch(rawMatchId)
          ? rawMatchId
          : '';

      final String rawBio = (d['bio'] as String?) ?? '';
      final String safeBio = rawBio.length > 100 ? rawBio.substring(0, 100) : rawBio;

      final String rawMissionDay = (d['dailyMissionDay'] as String?) ?? '';
      final String safeMissionDay =
          RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$').hasMatch(rawMissionDay) ? rawMissionDay : '';

      final List<String> claimedChests = (d['claimedStoryChests'] is List)
          ? (d['claimedStoryChests'] as List)
              .whereType<String>()
              .where((String c) => const <String>{'ch1', 'ch2', 'ch3', 'ch4', 'ch5', 'ch6'}.contains(c))
              .take(6)
              .toList()
          : <String>[];

      final List<String> dailyMissionClaimed = (d['dailyMissionClaimed'] is List)
          ? (d['dailyMissionClaimed'] as List)
              .whereType<String>()
              .where((String m) => const <String>{'reps_15', 'story_1', 'duel_1'}.contains(m))
              .take(3)
              .toList()
          : <String>[];

      final Map<String, int> storyStars = <String, int>{};
      if (d['storyStars'] is Map) {
        (d['storyStars'] as Map).forEach((Object? k, Object? v) {
          if (k is String && v is num) {
            final int? lvl = int.tryParse(k);
            final int stars = v.toInt();
            if (lvl != null && lvl >= 1 && lvl <= 18 && stars >= 1 && stars <= 3) {
              storyStars[k] = stars;
            }
          }
        });
      }

      final double rawMult =
          (d['xpMultiplier'] is num) ? (d['xpMultiplier'] as num).toDouble() : 1.0;
      final double safeMult = (rawMult >= 1.0 && rawMult <= 5.0) ? rawMult : 1.0;

      final String rawSquadId = (d['squadId'] as String?) ?? '';
      final String squadId = rawSquadId.length <= 64 ? rawSquadId : '';
      final String rawSquadTag = (d['squadTag'] as String?) ?? '';
      final String squadTag = rawSquadTag.length <= 8 ? rawSquadTag : '';

      final List<String> claimedAchievements = (d['claimedAchievements'] is List &&
              (d['claimedAchievements'] as List).length <= 25)
          ? (d['claimedAchievements'] as List).whereType<String>().toList()
          : <String>[];
      final List<String> claimedTrophyRoad = (d['claimedTrophyRoad'] is List &&
              (d['claimedTrophyRoad'] as List).length <= 25)
          ? (d['claimedTrophyRoad'] as List).whereType<String>().toList()
          : <String>[];

      final Map<String, dynamic> repairedDoc = <String, dynamic>{
        'uid': uid,
        'displayName': safeName,
        'avatarKey': avatarKey,
        'photoUrl': safePhotoUrl(d['photoUrl'] ?? fallbackPhoto ?? ''),
        'countryCode': safeCountryCode(d['countryCode']),
        'bio': safeBio,
        'age': clampInt(d['age'], 0, 120, 0),
        'heightCm': clampInt(d['heightCm'], 0, 260, 0),
        'weightKg': clampInt(d['weightKg'], 0, 300, 0),
        'coins': clampInt(d['coins'], 0, 1000000000, 0),
        'wins': wins,
        'losses': clampInt(d['losses'], 0, 1000000, 0),
        'ties': clampInt(d['ties'], 0, 1000000, 0),
        'totalPushups': clampInt(d['totalPushups'], 0, 100000000, 0),
        'best60sSet': clampInt(d['best60sSet'], 0, 500, 0),
        'winStreak': clampInt(d['winStreak'], 0, 100000, 0),
        'bestStreak': clampInt(d['bestStreak'], 0, 100000, 0),
        'rankTier': safeRankTier(d['rankTier'], wins),
        'lastDailyClaimAt': d['lastDailyClaimAt'] is Timestamp ? d['lastDailyClaimAt'] : null,
        'dailyLoginStreak': clampInt(d['dailyLoginStreak'], 0, 36500, 0),
        'xp': clampInt(d['xp'], 0, 1000000000, 0),
        'xpMultiplier': safeMult,
        'lastAdRewardAt': d['lastAdRewardAt'] is Timestamp ? d['lastAdRewardAt'] : null,
        'adRewardsClaimed': clampInt(d['adRewardsClaimed'], 0, 1000000, 0),
        'lastSpinAt': d['lastSpinAt'] is Timestamp ? d['lastSpinAt'] : null,
        'spinsTotal': clampInt(d['spinsTotal'], 0, 1000000, 0),
        'storyLevel': clampInt(d['storyLevel'], 0, 50, 0),
        'storyStars': storyStars,
        'claimedStoryChests': claimedChests,
        'dailyMissionDay': safeMissionDay,
        'dailyMissionReps': clampInt(d['dailyMissionReps'], 0, 50000, 0),
        'dailyMissionStory': clampInt(d['dailyMissionStory'], 0, 500, 0),
        'dailyMissionDuels': clampInt(d['dailyMissionDuels'], 0, 500, 0),
        'dailyMissionClaimed': dailyMissionClaimed,
        'claimedAchievements': claimedAchievements,
        'claimedTrophyRoad': claimedTrophyRoad,
        'squadId': squadId,
        'squadTag': squadTag,
        'ownedAvatars': ownedAvatars,
        'ownedFrames': ownedFrames,
        'ownedBanners': ownedBanners,
        'ownedBadges': ownedBadges,
        'ownedTitles': ownedTitles,
        'ownedEmotes': ownedEmotes,
        'ownedAnnouncers': ownedAnnouncers,
        'equippedFrame': _safeEquipped(d['equippedFrame'], ownedFrames, 'default'),
        'equippedBanner': _safeEquipped(d['equippedBanner'], ownedBanners, 'default'),
        'equippedBadge': _safeEquipped(d['equippedBadge'], ownedBadges, 'none'),
        'equippedTitle': _safeEquipped(d['equippedTitle'], ownedTitles, 'none'),
        'equippedEmote': _safeEquipped(d['equippedEmote'], ownedEmotes, 'none'),
        'equippedAnnouncer': _safeEquipped(d['equippedAnnouncer'], ownedAnnouncers, 'default'),
        'lastMatchId': safeMatchId,
        'createdAt':
            d['createdAt'] is Timestamp ? d['createdAt'] : FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (hasExtra) {
        tx.set(playerRef, repairedDoc);
        return true;
      }

      final Map<String, dynamic> patch = <String, dynamic>{};
      for (final MapEntry<String, dynamic> entry in repairedDoc.entries) {
        final String k = entry.key;
        if (k == 'updatedAt') continue;
        if (k == 'createdAt') {
          if (d['createdAt'] is! Timestamp) {
            patch['createdAt'] = entry.value;
          }
          continue;
        }
        if (!d.containsKey(k) || !_valuesEqual(d[k], entry.value)) {
          patch[k] = entry.value;
        }
      }
      if (patch.isEmpty) {
        return false;
      }
      patch['updatedAt'] = FieldValue.serverTimestamp();
      tx.update(playerRef, patch);
      return true;
    });
  }

  /// Creates private /users/{uid} + public /players/{uid} + welcome coinLedger entry once.
  Future<void> ensurePlayerProfile(User user) async {
    final DocumentReference<Map<String, dynamic>> userRef = _db.collection('users').doc(user.uid);
    final DocumentReference<Map<String, dynamic>> playerRef = _db.collection('players').doc(user.uid);
    final DocumentReference<Map<String, dynamic>> ledgerRef =
        playerRef.collection('coinLedger').doc('welcome_${user.uid}');

    bool playerAlreadyExists = false;
    await _db.runTransaction((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> userSnap = await tx.get(userRef);
      final DocumentSnapshot<Map<String, dynamic>> playerSnap = await tx.get(playerRef);
      playerAlreadyExists = playerSnap.exists;

      if (!userSnap.exists) {
        final String email = (user.email != null && user.email!.length >= 3)
            ? user.email!
            : 'athlete@repclub.app';
        tx.set(userRef, <String, dynamic>{
          'uid': user.uid,
          'email': email,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      if (!playerSnap.exists) {
        final String rawName = (user.displayName ?? 'Athlete').trim();
        final String safeName = rawName.isEmpty
            ? 'Athlete'
            : (rawName.length > 24 ? rawName.substring(0, 24) : rawName);
        final String photoUrl = (user.photoURL != null && user.photoURL!.startsWith('https://'))
            ? user.photoURL!
            : '';

        tx.set(playerRef, <String, dynamic>{
          'uid': user.uid,
          'displayName': safeName,
          'avatarKey': 'challenger',
          'photoUrl': photoUrl,
          'countryCode': '',
          'bio': '',
          'age': 0,
          'heightCm': 0,
          'weightKg': 0,
          'coins': AppConstants.startingCoins,
          'wins': 0,
          'losses': 0,
          'ties': 0,
          'totalPushups': 0,
          'best60sSet': 0,
          'winStreak': 0,
          'bestStreak': 0,
          'rankTier': 'Rookie',
          'lastDailyClaimAt': null,
          'dailyLoginStreak': 0,
          'xp': 0,
          'xpMultiplier': 1,
          'lastAdRewardAt': null,
          'adRewardsClaimed': 0,
          'lastSpinAt': null,
          'spinsTotal': 0,
          'storyLevel': 0,
          'storyStars': <String, int>{},
          'claimedStoryChests': <String>[],
          'dailyMissionDay': '',
          'dailyMissionReps': 0,
          'dailyMissionStory': 0,
          'dailyMissionDuels': 0,
          'dailyMissionClaimed': <String>[],
          'claimedAchievements': <String>[],
          'claimedTrophyRoad': <String>[],
          'squadId': '',
          'squadTag': '',
          'ownedAvatars': <String>['challenger', 'rival'],
          'ownedFrames': <String>['default'],
          'ownedBanners': <String>['default'],
          'ownedBadges': <String>['none'],
          'ownedTitles': <String>['none'],
          'ownedEmotes': <String>['none'],
          'ownedAnnouncers': <String>['default'],
          'equippedFrame': 'default',
          'equippedBanner': 'default',
          'equippedBadge': 'none',
          'equippedTitle': 'none',
          'equippedEmote': 'none',
          'equippedAnnouncer': 'default',
          'lastMatchId': '',
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        tx.set(ledgerRef, <String, dynamic>{
          'delta': AppConstants.startingCoins,
          'balanceAfter': AppConstants.startingCoins,
          'reason': 'welcome_bonus',
          'refId': user.uid,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    });

    if (playerAlreadyExists) {
      try {
        await repairPlayerProfileOnDb(
          _db,
          user.uid,
          fallbackName: user.displayName,
          fallbackPhoto: user.photoURL,
        );
      } on Object {
        // Non-blocking: mutation handlers also invoke repair on permission-denied.
      }
    }
  }

  Future<void> updateBiometrics({
    required String uid,
    required String displayName,
    required int age,
    required int heightCm,
    required int weightKg,
  }) async {
    final String safeName = displayName.trim().isEmpty
        ? 'Athlete'
        : (displayName.trim().length > 32 ? displayName.trim().substring(0, 32) : displayName.trim());
    Future<void> performUpdate() {
      return _db.collection('players').doc(uid).update(<String, dynamic>{
        'displayName': safeName,
        'age': age.clamp(0, 120),
        'heightCm': heightCm.clamp(0, 260),
        'weightKg': weightKg.clamp(0, 300),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    try {
      await performUpdate();
    } on FirebaseException catch (e) {
      if (e.code != 'permission-denied') rethrow;
      await repairPlayerProfileOnDb(
        _db,
        uid,
        fallbackName: safeName,
        force: true,
      );
      await performUpdate();
    }
  }

  Future<void> signOut() async {
    final User? user = _auth.currentUser;
    if (user != null) {
      await _cleanupQueue(user.uid);
    }
    try {
      await _googleSignIn.signOut();
    } on Object {
      // Proceed to Firebase sign-out even if Google cache was already cleared.
    }
    await _auth.signOut();
  }

  Future<void> switchAccount() async {
    final User? user = _auth.currentUser;
    if (user != null) {
      await _cleanupQueue(user.uid);
    }
    try {
      await _googleSignIn.disconnect();
    } on Object {
      try {
        await _googleSignIn.signOut();
      } on Object {
        // Safe fallback.
      }
    }
    await _auth.signOut();
  }

  Future<void> deleteAccount() async {
    final User? user = _auth.currentUser;
    if (user == null) return;
    final String uid = user.uid;
    await _cleanupQueue(uid);

    final WriteBatch batch = _db.batch();
    batch.delete(_db.collection('players').doc(uid));
    batch.delete(_db.collection('users').doc(uid));
    await batch.commit();

    try {
      await _googleSignIn.disconnect();
    } on Object {
      // Ignore if not linked to Google session cache.
    }
    await user.delete();
  }

  Future<void> _cleanupQueue(String uid) async {
    try {
      await _db.collection('matchmakingQueue').doc(uid).delete();
    } on Object {
      // Queue entry may not exist.
    }
  }
}

final Provider<FirebaseAuth> firebaseAuthProvider = Provider<FirebaseAuth>(
  (ref) => FirebaseAuth.instance,
);

final Provider<AuthService> authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(
    auth: ref.watch(firebaseAuthProvider),
    db: ref.watch(firestoreProvider),
  );
});

final StreamProvider<User?> authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authServiceProvider).authStateChanges();
});

final StreamProvider<PlayerProfile?> playerProfileProvider = StreamProvider<PlayerProfile?>((ref) {
  final User? user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) {
    return Stream<PlayerProfile?>.value(null);
  }
  return ref.watch(authServiceProvider).watchPlayerProfile(user.uid);
});
