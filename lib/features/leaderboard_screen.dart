import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../data/models.dart';
import '../services/auth_service.dart';
import '../services/social_service.dart';
import '../services/sound_haptic_service.dart';
import '../widgets/fighter_cosmetics.dart';
import 'friends_screen.dart';
import '../widgets/skeleton_list.dart';

class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  LeaderboardSort _sort = LeaderboardSort.wins;
  List<PlayerProfile> _players = const <PlayerProfile>[];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<PlayerProfile> list =
          await ref.read(socialServiceProvider).fetchLeaderboard(sort: _sort);
      if (!mounted) return;
      setState(() => _players = list);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _metricValue(PlayerProfile p) {
    switch (_sort) {
      case LeaderboardSort.wins:
        return '${p.wins} W';
      case LeaderboardSort.totalPushups:
        return '${p.totalPushups} REPS';
      case LeaderboardSort.best60sSet:
        return '${p.best60sSet} BEST';
    }
  }

  @override
  Widget build(BuildContext context) {
    final PlayerProfile? me = ref.watch(playerProfileProvider).valueOrNull;

    final Widget content = Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: LeaderboardSort.values.map((LeaderboardSort s) {
              final bool selected = s == _sort;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(s.label, overflow: TextOverflow.ellipsis),
                    selected: selected,
                    selectedColor: AppColors.lime,
                    backgroundColor: AppColors.surface,
                    labelStyle: TextStyle(
                      color: selected ? AppColors.obsidian : AppColors.textSecondary,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                    onSelected: (_) {
                      if (_sort == s) return;
                      ref.read(soundHapticProvider).selection();
                      setState(() => _sort = s);
                      _load();
                    },
                  ),
                ),
              );
            }).toList(),
          ),
        ),
            Expanded(
              child: _loading
                  ? const SkeletonList()
                  : _error != null
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(_error!, style: const TextStyle(color: AppColors.textSecondary)),
                              const SizedBox(height: 12),
                              FilledButton(onPressed: _load, child: const Text('RETRY')),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          color: AppColors.lime,
                          onRefresh: _load,
                          child: ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: _players.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (_, int idx) {
                              final PlayerProfile p = _players[idx];
                              final bool isMe = me?.uid == p.uid;
                              final Color rankColor = idx == 0
                                  ? AppColors.gold
                                  : idx == 1
                                      ? const Color(0xFFCBD5E1)
                                      : idx == 2
                                          ? const Color(0xFFCD7F32)
                                          : AppColors.textMuted;
                              return Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isMe
                                      ? AppColors.lime.withValues(alpha: 0.12)
                                      : AppColors.surface,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isMe ? AppColors.lime : AppColors.border,
                                  ),
                                ),
                                child: Row(
                                  children: <Widget>[
                                    SizedBox(
                                      width: 30,
                                      child: Text(
                                        '#${idx + 1}',
                                        style: TextStyle(
                                          color: rankColor,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                    FramedAvatar(
                                      avatarKey: p.avatarKey,
                                      frameId: p.equippedFrame,
                                      photoUrl: p.photoUrl,
                                      displayName: p.displayName,
                                      size: 46,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Row(
                                            children: <Widget>[
                                              Flexible(
                                                child: Text(
                                                  p.displayName,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: AppColors.textPrimary,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ),
                                              if (p.equippedBadge != 'none') ...<Widget>[
                                                const SizedBox(width: 6),
                                                CosmeticBadgeIcon(badgeId: p.equippedBadge, size: 18),
                                              ],
                                            ],
                                          ),
                                          Text(
                                            '${p.rankTier} · ${p.wins}W / ${p.losses}L',
                                            style: const TextStyle(
                                              color: AppColors.textMuted,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      _metricValue(p),
                                      style: const TextStyle(
                                        color: AppColors.gold,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
            ),
          ],
        );

    if (widget.embedded) {
      return content;
    }

    return Scaffold(
      backgroundColor: AppColors.obsidian,
      appBar: AppBar(
        title: const Text('LEADERBOARD'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Friends',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const FriendsScreen()),
              );
            },
            icon: const Icon(Icons.group_add_rounded, color: AppColors.lime),
          ),
        ],
      ),
      body: SafeArea(child: content),
    );
  }
}
