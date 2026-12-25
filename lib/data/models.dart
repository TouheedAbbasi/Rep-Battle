import 'package:cloud_firestore/cloud_firestore.dart';

/// Supported duel formats synchronized with firestore.rules max-rep caps.
enum DuelFormat {
  pushup60('pushup_60', '60 SEC', '60s Classic', 60, 0, 120),
  pushupBlitz30('pushup_blitz30', '30 SEC', '30s Blitz', 30, 0, 60),
  pushupRace25('pushup_race25', '25 REPS', 'Race to 25', 90, 25, 25),
  plank45('plank_45', 'PLANK', '45s Plank', 45, 0, 45);

  const DuelFormat(
    this.id,
    this.shortLabel,
    this.label,
    this.durationSec,
    this.targetReps,
    this.maxReps,
  );

  final String id;
  final String shortLabel;
  final String label;
  final int durationSec;
  final int targetReps;
  final int maxReps;

  static DuelFormat fromId(String? value) {
    for (final DuelFormat f in DuelFormat.values) {
      if (f.id == value) return f;
    }
    return DuelFormat.pushup60;
  }
}

/// Strict match room state machine synchronized with firestore.rules.
enum MatchStatus {
  waiting,
  lobby,
  bothReady,
  countdown,
  live,
  finished,
  settled,
  cancelled;

  String get firestoreValue {
    switch (this) {
      case MatchStatus.bothReady:
        return 'both_ready';
      default:
        return name;
    }
  }

  static MatchStatus fromString(String? value) {
    switch (value) {
      case 'lobby':
        return MatchStatus.lobby;
      case 'both_ready':
        return MatchStatus.bothReady;
      case 'countdown':
        return MatchStatus.countdown;
      case 'live':
        return MatchStatus.live;
      case 'finished':
        return MatchStatus.finished;
      case 'settled':
        return MatchStatus.settled;
      case 'cancelled':
        return MatchStatus.cancelled;
      default:
        return MatchStatus.waiting;
    }
  }
}

class PlayerProfile {
  const PlayerProfile({
    required this.uid,
    required this.displayName,
    required this.coins,
    required this.wins,
    required this.losses,
    required this.ties,
    required this.totalPushups,
    required this.best60sSet,
    required this.winStreak,
    required this.bestStreak,
    required this.rankTier,
    required this.xp,
    required this.storyLevel,
    required this.storyStars,
    required this.claimedStoryChests,
    required this.ownedFrames,
    required this.ownedBanners,
    required this.ownedBadges,
    required this.ownedTitles,
    required this.ownedEmotes,
    required this.ownedAnnouncers,
    required this.equippedFrame,
    required this.equippedBanner,
    required this.equippedBadge,
    required this.equippedTitle,
    required this.equippedEmote,
    required this.equippedAnnouncer,
    required this.age,
    required this.heightCm,
    required this.weightKg,
    this.avatarKey = 'challenger',
    this.ownedAvatars = const <String>['challenger', 'rival'],
    this.photoUrl = '',
    this.countryCode = '',
    this.lastDailyClaimAt,
    this.dailyLoginStreak = 0,
    this.lastSpinAt,
    this.spinsTotal = 0,
    this.dailyMissionDay = '',
    this.dailyMissionReps = 0,
    this.dailyMissionStory = 0,
    this.dailyMissionDuels = 0,
    this.dailyMissionClaimed = const <String>[],
    this.claimedTrophyRoad = const <String>[],
  });

  final String uid;
  final String displayName;
  final String avatarKey;
  final List<String> ownedAvatars;
  final String photoUrl;
  final String countryCode;
  final int coins;
  final int wins;
  final int losses;
  final int ties;
  final int totalPushups;
  final int best60sSet;
  final int winStreak;
  final int bestStreak;
  final String rankTier;
  final int xp;
  final int storyLevel;
  final Map<String, int> storyStars;
  final List<String> claimedStoryChests;
  final List<String> ownedFrames;
  final List<String> ownedBanners;
  final List<String> ownedBadges;
  final List<String> ownedTitles;
  final List<String> ownedEmotes;
  final List<String> ownedAnnouncers;
  final String equippedFrame;
  final String equippedBanner;
  final String equippedBadge;
  final String equippedTitle;
  final String equippedEmote;
  final String equippedAnnouncer;
  final int age;
  final int heightCm;
  final int weightKg;
  final Timestamp? lastDailyClaimAt;
  final int dailyLoginStreak;
  final Timestamp? lastSpinAt;
  final int spinsTotal;
  final String dailyMissionDay;
  final int dailyMissionReps;
  final int dailyMissionStory;
  final int dailyMissionDuels;
  final List<String> dailyMissionClaimed;
  final List<String> claimedTrophyRoad;

  int get level => (xp ~/ 500) + 1;
  double get levelProgress => (xp % 500) / 500.0;

  factory PlayerProfile.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> d = doc.data() ?? <String, dynamic>{};
    final Map<String, int> parsedStars = <String, int>{};
    final Object? rawStars = d['storyStars'];
    if (rawStars is Map) {
      rawStars.forEach((Object? key, Object? value) {
        if (key is String && value is int) {
          parsedStars[key] = value;
        }
      });
    }
    return PlayerProfile(
      uid: (d['uid'] as String?) ?? doc.id,
      displayName: (d['displayName'] as String?) ?? 'Athlete',
      avatarKey: (d['avatarKey'] as String?) ?? 'challenger',
      ownedAvatars: _stringList(d['ownedAvatars'], const <String>['challenger', 'rival']),
      photoUrl: (d['photoUrl'] as String?) ?? '',
      countryCode: (d['countryCode'] as String?) ?? '',
      coins: (d['coins'] as num?)?.toInt() ?? 0,
      wins: (d['wins'] as num?)?.toInt() ?? 0,
      losses: (d['losses'] as num?)?.toInt() ?? 0,
      ties: (d['ties'] as num?)?.toInt() ?? 0,
      totalPushups: (d['totalPushups'] as num?)?.toInt() ?? 0,
      best60sSet: (d['best60sSet'] as num?)?.toInt() ?? 0,
      winStreak: (d['winStreak'] as num?)?.toInt() ?? 0,
      bestStreak: (d['bestStreak'] as num?)?.toInt() ?? 0,
      rankTier: (d['rankTier'] as String?) ?? 'Rookie',
      xp: (d['xp'] as num?)?.toInt() ?? 0,
      storyLevel: (d['storyLevel'] as num?)?.toInt() ?? 0,
      storyStars: parsedStars,
      claimedStoryChests: _stringList(d['claimedStoryChests'], const <String>[]),
      ownedFrames: _stringList(d['ownedFrames'], const <String>['default']),
      ownedBanners: _stringList(d['ownedBanners'], const <String>['default']),
      ownedBadges: _stringList(d['ownedBadges'], const <String>['none']),
      ownedTitles: _stringList(d['ownedTitles'], const <String>['none']),
      ownedEmotes: _stringList(d['ownedEmotes'], const <String>['none']),
      ownedAnnouncers: _stringList(d['ownedAnnouncers'], const <String>['default']),
      equippedFrame: (d['equippedFrame'] as String?) ?? 'default',
      equippedBanner: (d['equippedBanner'] as String?) ?? 'default',
      equippedBadge: (d['equippedBadge'] as String?) ?? 'none',
      equippedTitle: (d['equippedTitle'] as String?) ?? 'none',
      equippedEmote: (d['equippedEmote'] as String?) ?? 'none',
      equippedAnnouncer: (d['equippedAnnouncer'] as String?) ?? 'default',
      age: (d['age'] as num?)?.toInt() ?? 0,
      heightCm: (d['heightCm'] as num?)?.toInt() ?? 0,
      weightKg: (d['weightKg'] as num?)?.toInt() ?? 0,
      lastDailyClaimAt: d['lastDailyClaimAt'] as Timestamp?,
      dailyLoginStreak: (d['dailyLoginStreak'] as num?)?.toInt() ?? 0,
      lastSpinAt: d['lastSpinAt'] as Timestamp?,
      spinsTotal: (d['spinsTotal'] as num?)?.toInt() ?? 0,
      dailyMissionDay: (d['dailyMissionDay'] as String?) ?? '',
      dailyMissionReps: (d['dailyMissionReps'] as num?)?.toInt() ?? 0,
      dailyMissionStory: (d['dailyMissionStory'] as num?)?.toInt() ?? 0,
      dailyMissionDuels: (d['dailyMissionDuels'] as num?)?.toInt() ?? 0,
      dailyMissionClaimed: _stringList(d['dailyMissionClaimed'], const <String>[]),
      claimedTrophyRoad: _stringList(d['claimedTrophyRoad'], const <String>[]),
    );
  }

  static List<String> _stringList(Object? raw, List<String> fallback) {
    if (raw is List) {
      return raw.whereType<String>().toList(growable: false);
    }
    return fallback;
  }
}

class MatchRoom {
  const MatchRoom({
    required this.id,
    required this.roomCode,
    required this.mode,
    required this.duelFormat,
    required this.stake,
    required this.pot,
    required this.status,
    required this.settled,
    required this.hostUid,
    required this.hostName,
    required this.hostReady,
    required this.hostReps,
    required this.hostForm,
    required this.hostPaid,
    required this.hostClaimed,
    required this.guestUid,
    required this.guestName,
    required this.guestReady,
    required this.guestReps,
    required this.guestForm,
    required this.guestPaid,
    required this.guestClaimed,
    required this.winnerUid,
    required this.isBotMatch,
    this.hostLastSeen,
    this.guestLastSeen,
    this.endsAt,
    this.forfeitUid = '',
    this.botTargetReps = 0,
  });

  final String id;
  final String roomCode;
  final String mode;
  final DuelFormat duelFormat;
  final int stake;
  final int pot;
  final MatchStatus status;
  final bool settled;
  final String hostUid;
  final String hostName;
  final bool hostReady;
  final int hostReps;
  final int hostForm;
  final bool hostPaid;
  final bool hostClaimed;
  final Timestamp? hostLastSeen;
  final String guestUid;
  final String guestName;
  final bool guestReady;
  final int guestReps;
  final int guestForm;
  final bool guestPaid;
  final bool guestClaimed;
  final Timestamp? guestLastSeen;
  final String winnerUid;
  final bool isBotMatch;
  final Timestamp? endsAt;
  final String forfeitUid;
  final int botTargetReps;

  factory MatchRoom.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> d = doc.data() ?? <String, dynamic>{};
    return MatchRoom(
      id: doc.id,
      roomCode: (d['roomCode'] as String?) ?? '',
      mode: (d['mode'] as String?) ?? 'random',
      duelFormat: DuelFormat.fromId(d['duelFormat'] as String?),
      stake: (d['stake'] as num?)?.toInt() ?? 500,
      pot: (d['pot'] as num?)?.toInt() ?? 500,
      status: MatchStatus.fromString(d['status'] as String?),
      settled: (d['settled'] as bool?) ?? false,
      hostUid: (d['hostUid'] as String?) ?? '',
      hostName: (d['hostName'] as String?) ?? 'Host',
      hostReady: (d['hostReady'] as bool?) ?? false,
      hostReps: (d['hostReps'] as num?)?.toInt() ?? 0,
      hostForm: (d['hostForm'] as num?)?.toInt() ?? 100,
      hostPaid: (d['hostPaid'] as bool?) ?? false,
      hostClaimed: (d['hostClaimed'] as bool?) ?? false,
      hostLastSeen: d['hostLastSeen'] as Timestamp?,
      guestUid: (d['guestUid'] as String?) ?? '',
      guestName: (d['guestName'] as String?) ?? '',
      guestReady: (d['guestReady'] as bool?) ?? false,
      guestReps: (d['guestReps'] as num?)?.toInt() ?? 0,
      guestForm: (d['guestForm'] as num?)?.toInt() ?? 100,
      guestPaid: (d['guestPaid'] as bool?) ?? false,
      guestClaimed: (d['guestClaimed'] as bool?) ?? false,
      guestLastSeen: d['guestLastSeen'] as Timestamp?,
      winnerUid: (d['winnerUid'] as String?) ?? '',
      isBotMatch: (d['isBotMatch'] as bool?) ?? false,
      endsAt: d['endsAt'] as Timestamp?,
      forfeitUid: (d['forfeitUid'] as String?) ?? '',
      botTargetReps: (d['botTargetReps'] as num?)?.toInt() ?? 0,
    );
  }
}

class MatchSettlementResult {
  const MatchSettlementResult({
    required this.outcome,
    required this.coinDelta,
    required this.xpEarned,
  });

  final String outcome;
  final int coinDelta;
  final int xpEarned;
}

class MatchHistoryEntry {
  const MatchHistoryEntry({
    required this.id,
    required this.matchId,
    required this.opponentName,
    required this.opponentCountry,
    required this.duelFormat,
    required this.isBot,
    required this.myReps,
    required this.oppReps,
    required this.myForm,
    required this.stake,
    required this.pot,
    required this.outcome,
    required this.coinDelta,
    required this.xpEarned,
    this.createdAt,
  });

  final String id;
  final String matchId;
  final String opponentName;
  final String opponentCountry;
  final DuelFormat duelFormat;
  final bool isBot;
  final int myReps;
  final int oppReps;
  final int myForm;
  final int stake;
  final int pot;
  final String outcome;
  final int coinDelta;
  final int xpEarned;
  final Timestamp? createdAt;

  int get netCoinDelta {
    if (outcome == 'WIN') return pot;
    if (outcome == 'TIE') return stake;
    return -stake;
  }

  factory MatchHistoryEntry.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> d = doc.data() ?? <String, dynamic>{};
    return MatchHistoryEntry(
      id: doc.id,
      matchId: (d['matchId'] as String?) ?? doc.id,
      opponentName: (d['opponentName'] as String?) ?? 'Rival',
      opponentCountry: (d['opponentCountry'] as String?) ?? '',
      duelFormat: DuelFormat.fromId(d['duelFormat'] as String?),
      isBot: (d['isBot'] as bool?) ?? false,
      myReps: (d['myReps'] as num?)?.toInt() ?? 0,
      oppReps: (d['oppReps'] as num?)?.toInt() ?? 0,
      myForm: (d['myForm'] as num?)?.toInt() ?? 100,
      stake: (d['stake'] as num?)?.toInt() ?? 500,
      pot: (d['pot'] as num?)?.toInt() ?? 1000,
      outcome: (d['outcome'] as String?) ?? 'WIN',
      coinDelta: (d['coinDelta'] as num?)?.toInt() ?? 0,
      xpEarned: (d['xpEarned'] as num?)?.toInt() ?? 0,
      createdAt: d['createdAt'] as Timestamp?,
    );
  }
}
