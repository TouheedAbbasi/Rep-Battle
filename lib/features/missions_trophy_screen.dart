import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../data/models.dart';
import '../data/progression.dart';
import '../services/auth_service.dart';
import '../services/economy_service.dart';
import '../services/sound_haptic_service.dart';
import '../widgets/tactile_button.dart';
import '../widgets/skeleton_list.dart';
import '../widgets/rewarded_ad_button.dart';

class MissionsTrophyScreen extends ConsumerStatefulWidget {
  const MissionsTrophyScreen({
    super.key,
    this.initialTab = 0,
  });

  final int initialTab;

  @override
  ConsumerState<MissionsTrophyScreen> createState() => _MissionsTrophyScreenState();
}

class _MissionsTrophyScreenState extends ConsumerState<MissionsTrophyScreen> {
  late int _tabIndex;
  String? _claimingId;
  Timer? _utcTimer;
  String _countdownText = formatUtcResetCountdown();

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTab.clamp(0, 1);
    _utcTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) {
        setState(() => _countdownText = formatUtcResetCountdown());
      }
    });
  }

  @override
  void dispose() {
    _utcTimer?.cancel();
    super.dispose();
  }

  Future<void> _claimMission(PlayerProfile profile, DailyMissionDef def) async {
    if (_claimingId != null) return;
    setState(() => _claimingId = def.id);
    try {
      final int coins = await ref.read(economyServiceProvider).claimDailyMissionReward(profile.uid, def.id);
      await ref.read(soundHapticProvider).rewardClaimed(isMajor: def.rewardCoins >= 1000);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${def.title} claimed! +${AppConstants.formatCoins(coins)} coins & +${def.rewardXp} XP'),
          backgroundColor: AppColors.surfaceElevated,
        ),
      );
    } on Object catch (e) {
      await ref.read(soundHapticProvider).error();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Bad state: ', '')),
          backgroundColor: AppColors.surfaceElevated,
        ),
      );
    } finally {
      if (mounted) setState(() => _claimingId = null);
    }
  }

  Future<void> _claimTrophy(PlayerProfile profile, TrophyRoadTier tier) async {
    if (_claimingId != null) return;
    setState(() => _claimingId = tier.id);
    try {
      final int coins = await ref.read(economyServiceProvider).claimTrophyRoadReward(profile.uid, tier.id);
      await ref.read(soundHapticProvider).rewardClaimed(isMajor: tier.rewardCoins >= 20000);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${tier.title} unlocked! +${AppConstants.formatCoins(coins)} coins & +${tier.rewardXp} XP'),
          backgroundColor: AppColors.surfaceElevated,
        ),
      );
    } on Object catch (e) {
      await ref.read(soundHapticProvider).error();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Bad state: ', '')),
          backgroundColor: AppColors.surfaceElevated,
        ),
      );
    } finally {
      if (mounted) setState(() => _claimingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final PlayerProfile? profile = ref.watch(playerProfileProvider).valueOrNull;
    final int claimableMissions = profile == null ? 0 : countClaimableMissions(profile);
    final int claimableTrophies = profile == null ? 0 : countClaimableTrophies(profile);

    return Scaffold(
      backgroundColor: AppColors.obsidian,
      appBar: AppBar(title: const Text('MISSIONS & TROPHIES')),
      body: profile == null
          ? const SkeletonList()
          : SafeArea(
              child: Column(
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: RewardedAdButton(uid: profile.uid),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: _SegmentButton(
                              label: claimableMissions > 0
                                  ? 'DAILY MISSIONS ($claimableMissions)'
                                  : 'DAILY MISSIONS',
                              selected: _tabIndex == 0,
                              accent: AppColors.lime,
                              onTap: () {
                                ref.read(soundHapticProvider).selection();
                                setState(() => _tabIndex = 0);
                              },
                            ),
                          ),
                          Expanded(
                            child: _SegmentButton(
                              label: claimableTrophies > 0
                                  ? 'TROPHY ROAD ($claimableTrophies)'
                                  : 'TROPHY ROAD',
                              selected: _tabIndex == 1,
                              accent: AppColors.gold,
                              onTap: () {
                                ref.read(soundHapticProvider).selection();
                                setState(() => _tabIndex = 1);
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: _tabIndex == 0
                        ? _buildMissionsTab(profile)
                        : _buildTrophyRoadTab(profile),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildMissionsTab(PlayerProfile profile) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.cyan.withValues(alpha: 0.35)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              const Row(
                children: <Widget>[
                  Icon(Icons.bolt_rounded, color: AppColors.lime, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'Daily Reset (UTC)',
                    style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              Text(
                _countdownText,
                style: const TextStyle(
                  color: AppColors.cyan,
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (final DailyMissionDef def in kDailyMissions) ...<Widget>[
          _MissionCard(
            def: def,
            progress: missionProgressForProfile(profile, def.id),
            claimed: isMissionClaimedToday(profile, def.id),
            claiming: _claimingId == def.id,
            onClaim: () => _claimMission(profile, def),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _buildTrophyRoadTab(PlayerProfile profile) {
    final int trophies = profile.wins * kTrophiesPerWin;
    final int claimedCount = profile.claimedTrophyRoad.length;
    final int maxTrophies = kTrophyRoadTiers.last.trophiesRequired;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  const Text(
                    kSeasonLabel,
                    style: TextStyle(
                      color: AppColors.gold,
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    '$trophies 🏆',
                    style: const TextStyle(
                      color: AppColors.lime,
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${profile.wins} Duel Wins · +$kTrophiesPerWin 🏆 per win · $claimedCount/${kTrophyRoadTiers.length} rewards claimed',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: (trophies / maxTrophies).clamp(0.02, 1.0),
                  minHeight: 8,
                  backgroundColor: AppColors.surfaceElevated,
                  valueColor: const AlwaysStoppedAnimation<Color>(AppColors.gold),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (int i = 0; i < kTrophyRoadTiers.length; i++) ...<Widget>[
          Builder(
            builder: (_) {
              final TrophyRoadTier tier = kTrophyRoadTiers[i];
              final bool unlocked = profile.wins >= tier.winsRequired;
              final bool claimed = profile.claimedTrophyRoad.contains(tier.id);
              final bool isNext = !unlocked && (i == 0 || profile.wins >= kTrophyRoadTiers[i - 1].winsRequired);
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: claimed
                          ? AppColors.lime.withValues(alpha: 0.35)
                          : (unlocked
                              ? AppColors.gold
                              : (isNext ? AppColors.cyan : AppColors.border)),
                      width: (unlocked && !claimed) || isNext ? 2 : 1,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: (claimed
                                  ? AppColors.lime
                                  : (unlocked ? AppColors.gold : AppColors.surfaceElevated))
                              .withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Icon(
                              claimed
                                  ? Icons.check_circle_rounded
                                  : (unlocked ? Icons.emoji_events_rounded : Icons.lock_outline_rounded),
                              color: claimed
                                  ? AppColors.lime
                                  : (unlocked ? AppColors.gold : AppColors.textMuted),
                              size: 20,
                            ),
                            Text(
                              '${tier.trophiesRequired}',
                              style: TextStyle(
                                color: unlocked ? AppColors.textPrimary : AppColors.textMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              isNext ? '${tier.title} · NEXT' : tier.title,
                              style: TextStyle(
                                color: isNext ? AppColors.cyan : AppColors.textPrimary,
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${tier.winsRequired} Wins · +${AppConstants.formatCoins(tier.rewardCoins)} Coins · +${tier.rewardXp} XP',
                              style: const TextStyle(color: AppColors.gold, fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (claimed)
                        const Text(
                          'CLAIMED',
                          style: TextStyle(color: AppColors.lime, fontWeight: FontWeight.w900, fontSize: 12),
                        )
                      else if (unlocked)
                        SizedBox(
                          width: 92,
                          child: TactileButton(
                            label: 'CLAIM',
                            minHeight: 42,
                            backgroundColor: AppColors.gold,
                            foregroundColor: AppColors.obsidian,
                            isLoading: _claimingId == tier.id,
                            onPressed: () => _claimTrophy(profile, tier),
                          ),
                        )
                      else
                        Text(
                          '${(tier.winsRequired - profile.wins).clamp(0, 99)}W',
                          style: const TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w800),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? accent : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: selected ? AppColors.obsidian : AppColors.textSecondary,
            fontWeight: FontWeight.w900,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

class _MissionCard extends StatelessWidget {
  const _MissionCard({
    required this.def,
    required this.progress,
    required this.claimed,
    required this.claiming,
    required this.onClaim,
  });

  final DailyMissionDef def;
  final int progress;
  final bool claimed;
  final bool claiming;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    final Color accent = Color(def.accentHex);
    final int clamped = progress.clamp(0, def.target);
    final bool ready = !claimed && clamped >= def.target;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: claimed
              ? AppColors.lime.withValues(alpha: 0.35)
              : (ready ? accent : AppColors.border),
          width: ready ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      def.title,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      def.description,
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Text(
                '$clamped/${def.target}',
                style: TextStyle(
                  color: ready || claimed ? accent : AppColors.textSecondary,
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (clamped / def.target).clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: AppColors.surfaceElevated,
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                '+${AppConstants.formatCoins(def.rewardCoins)} Coins · +${def.rewardXp} XP',
                style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w800, fontSize: 13),
              ),
              if (claimed)
                const Text(
                  'CLAIMED',
                  style: TextStyle(color: AppColors.lime, fontWeight: FontWeight.w900, fontSize: 12),
                )
              else
                SizedBox(
                  width: 110,
                  child: TactileButton(
                    label: ready ? 'CLAIM' : 'IN PROGRESS',
                    minHeight: 40,
                    backgroundColor: ready ? accent : AppColors.surfaceElevated,
                    foregroundColor: ready ? AppColors.obsidian : AppColors.textMuted,
                    isLoading: claiming,
                    onPressed: ready ? onClaim : null,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
