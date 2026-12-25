import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../data/models.dart';
import '../data/story_campaign.dart';
import '../services/auth_service.dart';
import '../services/economy_service.dart';
import '../services/sound_haptic_service.dart';
import '../widgets/tactile_button.dart';
import '../widgets/skeleton_list.dart';

class StoryMapScreen extends ConsumerWidget {
  const StoryMapScreen({super.key, this.embedded = false});

  final bool embedded;

  void _openStageModal(BuildContext context, WidgetRef ref, PlayerProfile profile, StoryStage stage) {
    ref.read(soundHapticProvider).tap();
    final bool unlocked = stage.level <= profile.storyLevel + 1;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  stage.isBoss ? 'BOSS · ${stage.opponentName}' : 'STAGE ${stage.level} · ${stage.opponentName}',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: stage.isBoss ? AppColors.magenta : AppColors.lime,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  stage.chapterName.toUpperCase(),
                  style: const TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w700, fontSize: 12),
                ),
                const SizedBox(height: 12),
                Text(
                  '"${stage.trashTalk}"',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Target: ${stage.targetReps} reps  ·  Reward: +${AppConstants.formatCoins(stage.rewardCoins)} coins / +${stage.rewardXp} XP',
                  style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700, fontSize: 13),
                ),
                const SizedBox(height: 18),
                TactileButton(
                  label: unlocked ? 'START CHALLENGE' : 'LOCKED',
                  backgroundColor:
                      unlocked ? (stage.isBoss ? AppColors.magenta : AppColors.lime) : AppColors.surfaceElevated,
                  foregroundColor: unlocked && stage.isBoss ? Colors.white : AppColors.obsidian,
                  onPressed: unlocked
                      ? () async {
                          Navigator.of(sheetContext).pop();
                          try {
                            final int payout = await ref.read(economyServiceProvider).claimStoryStageResult(
                                  uid: profile.uid,
                                  stage: stage,
                                  stars: 3,
                                );
                            await ref.read(soundHapticProvider).rewardClaimed(isMajor: stage.isBoss);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  payout > 0
                                      ? 'Cleared ${stage.opponentName}! +${AppConstants.formatCoins(payout)} coins & mission progress!'
                                      : 'Stage ${stage.level} cleared & daily mission updated!',
                                ),
                              ),
                            );
                          } on Object catch (e) {
                            await ref.read(soundHapticProvider).error();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(e.toString().replaceFirst('Bad state: ', ''))),
                            );
                          }
                        }
                      : null,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, WidgetRef ref, PlayerProfile? profile) {
    if (profile == null) {
      return const SkeletonList();
    }

    final int clearedCount = profile.storyLevel.clamp(0, kStoryStages.length);
    final int totalStars = profile.storyStars.values.fold<int>(0, (int a, int b) => a + b);

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cyan.withValues(alpha: 0.4)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'STORY CAMPAIGN',
                      style: TextStyle(
                        color: AppColors.cyan,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$clearedCount/${kStoryStages.length} Stages Cleared',
                      style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900, fontSize: 15),
                    ),
                  ],
                ),
                Text(
                  '$totalStars/${kStoryStages.length * 3} ★',
                  style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w900, fontSize: 16),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: kStoryStages.length,
            itemBuilder: (_, int idx) {
              final StoryStage stage = kStoryStages[idx];
              final bool cleared = stage.level <= profile.storyLevel;
              final bool isCurrent = stage.level == profile.storyLevel + 1;
              final int stars = profile.storyStars[stage.level.toString()] ?? 0;
              final Color accent = stage.isBoss
                  ? AppColors.magenta
                  : (cleared ? AppColors.lime : (isCurrent ? AppColors.cyan : AppColors.textMuted));

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  onTap: () => _openStageModal(context, ref, profile, stage),
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isCurrent ? accent : accent.withValues(alpha: 0.35),
                        width: isCurrent ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        CircleAvatar(
                          backgroundColor: accent.withValues(alpha: 0.16),
                          child: Text(
                            '${stage.level}',
                            style: TextStyle(color: accent, fontWeight: FontWeight.w900),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                stage.isBoss ? 'BOSS: ${stage.opponentName}' : stage.opponentName,
                                style: TextStyle(
                                  color: stage.isBoss ? AppColors.magenta : AppColors.textPrimary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                '${stage.chapterName} · ${stage.targetReps} reps',
                                style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        if (cleared)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: List<Widget>.generate(
                              3,
                              (int i) => Icon(
                                i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
                                color: AppColors.gold,
                                size: 18,
                              ),
                            ),
                          )
                        else if (!isCurrent)
                          const Icon(Icons.lock_rounded, color: AppColors.textMuted, size: 18)
                        else
                          const Icon(Icons.play_arrow_rounded, color: AppColors.lime),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PlayerProfile? profile = ref.watch(playerProfileProvider).valueOrNull;
    final Widget body = _buildBody(context, ref, profile);

    if (embedded) {
      return body;
    }

    return Scaffold(
      backgroundColor: AppColors.obsidian,
      appBar: AppBar(title: const Text('STORY CAMPAIGN')),
      body: SafeArea(child: body),
    );
  }
}
