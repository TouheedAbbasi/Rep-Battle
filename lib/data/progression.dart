import 'models.dart';

class DailyMissionDef {
  const DailyMissionDef({
    required this.id,
    required this.title,
    required this.description,
    required this.target,
    required this.rewardCoins,
    required this.rewardXp,
    required this.accentHex,
  });

  final String id;
  final String title;
  final String description;
  final int target;
  final int rewardCoins;
  final int rewardXp;
  final int accentHex;
}

const List<DailyMissionDef> kDailyMissions = <DailyMissionDef>[
  DailyMissionDef(
    id: 'reps_15',
    title: 'Rep Grinder',
    description: 'Complete 15 verified push-up reps today',
    target: 15,
    rewardCoins: 500,
    rewardXp: 150,
    accentHex: 0xFFCCFF00,
  ),
  DailyMissionDef(
    id: 'story_1',
    title: 'Boss Hunter',
    description: 'Defeat 1 bot mission in Story Mode',
    target: 1,
    rewardCoins: 750,
    rewardXp: 200,
    accentHex: 0xFFFACC15,
  ),
  DailyMissionDef(
    id: 'duel_1',
    title: 'Arena Gladiator',
    description: 'Finish 1 live 1v1 duel match',
    target: 1,
    rewardCoins: 1000,
    rewardXp: 250,
    accentHex: 0xFF38BDF8,
  ),
];

String utcDayKey([DateTime? now]) {
  final DateTime utc = (now ?? DateTime.now()).toUtc();
  final String y = utc.year.toString().padLeft(4, '0');
  final String m = utc.month.toString().padLeft(2, '0');
  final String d = utc.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

Duration durationUntilNextUtcReset([DateTime? now]) {
  final DateTime utc = (now ?? DateTime.now()).toUtc();
  final DateTime nextMidnight = DateTime.utc(utc.year, utc.month, utc.day + 1);
  final Duration diff = nextMidnight.difference(utc);
  return diff.isNegative ? Duration.zero : diff;
}

String formatUtcResetCountdown([DateTime? now]) {
  final Duration diff = durationUntilNextUtcReset(now);
  final int hours = diff.inHours;
  final int mins = diff.inMinutes % 60;
  return '${hours}h ${mins.toString().padLeft(2, '0')}m';
}

DailyMissionDef? getDailyMissionById(String id) {
  for (final DailyMissionDef m in kDailyMissions) {
    if (m.id == id) return m;
  }
  return null;
}

int missionProgressForProfile(PlayerProfile p, String missionId) {
  final bool isToday = p.dailyMissionDay == utcDayKey();
  if (!isToday) return 0;
  switch (missionId) {
    case 'reps_15':
      return p.dailyMissionReps;
    case 'story_1':
      return p.dailyMissionStory;
    case 'duel_1':
      return p.dailyMissionDuels;
    default:
      return 0;
  }
}

bool isMissionClaimedToday(PlayerProfile p, String missionId) {
  return p.dailyMissionDay == utcDayKey() && p.dailyMissionClaimed.contains(missionId);
}

int countClaimableMissions(PlayerProfile p) {
  int count = 0;
  for (final DailyMissionDef m in kDailyMissions) {
    if (!isMissionClaimedToday(p, m.id) && missionProgressForProfile(p, m.id) >= m.target) {
      count += 1;
    }
  }
  return count;
}

class TrophyRoadTier {
  const TrophyRoadTier({
    required this.id,
    required this.winsRequired,
    required this.trophiesRequired,
    required this.title,
    required this.rewardCoins,
    required this.rewardXp,
  });

  final String id;
  final int winsRequired;
  final int trophiesRequired;
  final String title;
  final int rewardCoins;
  final int rewardXp;
}

const String kSeasonLabel = 'Season I · Iron Ascent';
const int kTrophiesPerWin = 25;

const List<TrophyRoadTier> kTrophyRoadTiers = <TrophyRoadTier>[
  TrophyRoadTier(id: 'tr_1', winsRequired: 1, trophiesRequired: 25, title: 'Bronze Entry', rewardCoins: 1500, rewardXp: 150),
  TrophyRoadTier(id: 'tr_3', winsRequired: 3, trophiesRequired: 75, title: 'Street Contender', rewardCoins: 3500, rewardXp: 250),
  TrophyRoadTier(id: 'tr_5', winsRequired: 5, trophiesRequired: 125, title: 'Pit Brawler', rewardCoins: 7500, rewardXp: 400),
  TrophyRoadTier(id: 'tr_10', winsRequired: 10, trophiesRequired: 250, title: 'Arena Challenger', rewardCoins: 20000, rewardXp: 600),
  TrophyRoadTier(id: 'tr_15', winsRequired: 15, trophiesRequired: 375, title: 'Steel Veteran', rewardCoins: 40000, rewardXp: 900),
  TrophyRoadTier(id: 'tr_25', winsRequired: 25, trophiesRequired: 625, title: 'Ring Champion', rewardCoins: 80000, rewardXp: 1400),
  TrophyRoadTier(id: 'tr_40', winsRequired: 40, trophiesRequired: 1000, title: 'Titan Conqueror', rewardCoins: 150000, rewardXp: 2000),
  TrophyRoadTier(id: 'tr_60', winsRequired: 60, trophiesRequired: 1500, title: 'Season Sovereign', rewardCoins: 300000, rewardXp: 3000),
];

TrophyRoadTier? getTrophyTierById(String id) {
  for (final TrophyRoadTier t in kTrophyRoadTiers) {
    if (t.id == id) return t;
  }
  return null;
}

int countClaimableTrophies(PlayerProfile p) {
  int count = 0;
  for (final TrophyRoadTier tier in kTrophyRoadTiers) {
    if (p.wins >= tier.winsRequired && !p.claimedTrophyRoad.contains(tier.id)) {
      count += 1;
    }
  }
  return count;
}
