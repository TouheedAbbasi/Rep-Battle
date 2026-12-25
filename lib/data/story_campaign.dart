class StoryStage {
  const StoryStage({
    required this.level,
    required this.chapterId,
    required this.chapterName,
    required this.opponentName,
    required this.isBoss,
    required this.targetReps,
    required this.rewardCoins,
    required this.rewardXp,
    required this.trashTalk,
  });

  final int level;
  final String chapterId;
  final String chapterName;
  final String opponentName;
  final bool isBoss;
  final int targetReps;
  final int rewardCoins;
  final int rewardXp;
  final String trashTalk;
}

const List<StoryStage> kStoryStages = <StoryStage>[
  StoryStage(level: 1, chapterId: 'ch1', chapterName: 'Rookie Alley', opponentName: 'Brick', isBoss: false, targetReps: 10, rewardCoins: 300, rewardXp: 90, trashTalk: 'Welcome to the concrete.'),
  StoryStage(level: 2, chapterId: 'ch1', chapterName: 'Rookie Alley', opponentName: 'Kip', isBoss: false, targetReps: 14, rewardCoins: 600, rewardXp: 120, trashTalk: 'Keep your elbows tucked.'),
  StoryStage(level: 3, chapterId: 'ch1', chapterName: 'Rookie Alley', opponentName: 'IRON JAW', isBoss: true, targetReps: 18, rewardCoins: 1000, rewardXp: 160, trashTalk: 'Nobody leaves my alley standing!'),

  StoryStage(level: 4, chapterId: 'ch2', chapterName: 'Street Gym', opponentName: 'Jax', isBoss: false, targetReps: 20, rewardCoins: 1800, rewardXp: 210, trashTalk: 'Fast hands win rounds.'),
  StoryStage(level: 5, chapterId: 'ch2', chapterName: 'Street Gym', opponentName: 'Mira', isBoss: false, targetReps: 23, rewardCoins: 3000, rewardXp: 270, trashTalk: 'Form never lies.'),
  StoryStage(level: 6, chapterId: 'ch2', chapterName: 'Street Gym', opponentName: 'VOLT VIPER', isBoss: true, targetReps: 27, rewardCoins: 5000, rewardXp: 340, trashTalk: 'Match my pace if you can!'),

  StoryStage(level: 7, chapterId: 'ch3', chapterName: 'Contender Pit', opponentName: 'Raza', isBoss: false, targetReps: 30, rewardCoins: 8000, rewardXp: 420, trashTalk: 'No rest in the pit.'),
  StoryStage(level: 8, chapterId: 'ch3', chapterName: 'Contender Pit', opponentName: 'Sora', isBoss: false, targetReps: 33, rewardCoins: 12500, rewardXp: 520, trashTalk: 'Breathe and break.'),
  StoryStage(level: 9, chapterId: 'ch3', chapterName: 'Contender Pit', opponentName: 'CRUSHER REX', isBoss: true, targetReps: 37, rewardCoins: 20000, rewardXp: 640, trashTalk: 'My last 15 seconds are pure rage.'),

  StoryStage(level: 10, chapterId: 'ch4', chapterName: 'Iron Club', opponentName: 'Kairo', isBoss: false, targetReps: 40, rewardCoins: 32000, rewardXp: 780, trashTalk: 'Heavy reps only.'),
  StoryStage(level: 11, chapterId: 'ch4', chapterName: 'Iron Club', opponentName: 'Vexx', isBoss: false, targetReps: 44, rewardCoins: 50000, rewardXp: 950, trashTalk: 'Cold precision.'),
  StoryStage(level: 12, chapterId: 'ch4', chapterName: 'Iron Club', opponentName: 'FORGE TITAN', isBoss: true, targetReps: 48, rewardCoins: 100000, rewardXp: 1200, trashTalk: 'Built in steel, unbeaten in sweat.'),

  StoryStage(level: 13, chapterId: 'ch5', chapterName: 'Champion Ring', opponentName: 'Nox', isBoss: false, targetReps: 52, rewardCoins: 150000, rewardXp: 1450, trashTalk: 'Lights are bright up here.'),
  StoryStage(level: 14, chapterId: 'ch5', chapterName: 'Champion Ring', opponentName: 'Zed', isBoss: false, targetReps: 56, rewardCoins: 225000, rewardXp: 1750, trashTalk: 'Every rep counts.'),
  StoryStage(level: 15, chapterId: 'ch5', chapterName: 'Champion Ring', opponentName: 'SOVEREIGN', isBoss: true, targetReps: 60, rewardCoins: 350000, rewardXp: 2100, trashTalk: 'Bow to the golden ring.'),

  StoryStage(level: 16, chapterId: 'ch6', chapterName: 'Titan Arena', opponentName: 'Atlas', isBoss: false, targetReps: 65, rewardCoins: 500000, rewardXp: 2500, trashTalk: 'Almost at the summit.'),
  StoryStage(level: 17, chapterId: 'ch6', chapterName: 'Titan Arena', opponentName: 'Nova', isBoss: false, targetReps: 70, rewardCoins: 750000, rewardXp: 3000, trashTalk: 'Show me perfection.'),
  StoryStage(level: 18, chapterId: 'ch6', chapterName: 'Titan Arena', opponentName: 'OMEGA PRIME', isBoss: true, targetReps: 75, rewardCoins: 1250000, rewardXp: 3800, trashTalk: 'Final floor. Rise, rep, or fall!'),
];
