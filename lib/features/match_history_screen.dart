import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../data/models.dart';
import '../services/auth_service.dart';
import '../services/match_service.dart';
import '../widgets/skeleton_list.dart';

class MatchHistoryScreen extends ConsumerWidget {
  const MatchHistoryScreen({super.key});

  String _relativeTime(Timestamp? ts) {
    if (ts == null) return 'Recent';
    final Duration diff = DateTime.now().difference(ts.toDate());
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PlayerProfile? profile = ref.watch(playerProfileProvider).valueOrNull;

    return Scaffold(
      backgroundColor: AppColors.obsidian,
      appBar: AppBar(title: const Text('MATCH HISTORY')),
      body: profile == null
          ? const SkeletonList()
          : SafeArea(
              child: StreamBuilder<List<MatchHistoryEntry>>(
                stream: ref.watch(matchServiceProvider).watchMatchHistory(profile.uid),
                builder: (BuildContext context, AsyncSnapshot<List<MatchHistoryEntry>> snapshot) {
                  final int total = profile.wins + profile.losses + profile.ties;
                  final int winRate = total > 0 ? ((profile.wins / total) * 100).round() : 0;

                  return Column(
                    children: <Widget>[
                      Container(
                        margin: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: <Widget>[
                            _RecordStat(label: 'WINS', value: '${profile.wins}', color: AppColors.lime),
                            _RecordStat(label: 'LOSSES', value: '${profile.losses}', color: AppColors.magenta),
                            _RecordStat(label: 'TIES', value: '${profile.ties}', color: AppColors.gold),
                            _RecordStat(label: 'WIN %', value: '$winRate%', color: AppColors.cyan),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Builder(
                          builder: (_) {
                            if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                              return const SkeletonList();
                            }
                            if (snapshot.hasError) {
                              return Center(
                                child: Text(
                                  'Unable to load match history.',
                                  style: const TextStyle(color: AppColors.textSecondary),
                                ),
                              );
                            }
                            final List<MatchHistoryEntry> entries = snapshot.data ?? const <MatchHistoryEntry>[];
                            if (entries.isEmpty) {
                              return Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: const <Widget>[
                                      Icon(Icons.history_rounded, color: AppColors.cyan, size: 48),
                                      SizedBox(height: 12),
                                      Text(
                                        'No 1v1 duels recorded yet',
                                        style: TextStyle(
                                          color: AppColors.textPrimary,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 16,
                                        ),
                                      ),
                                      SizedBox(height: 6),
                                      Text(
                                        'Finish a live or AI rival duel to view full match telemetry here.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }

                            return ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                              itemCount: entries.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 10),
                              itemBuilder: (_, int idx) {
                                final MatchHistoryEntry item = entries[idx];
                                final bool isWin = item.outcome == 'WIN';
                                final bool isTie = item.outcome == 'TIE';
                                final Color outcomeColor = isWin
                                    ? AppColors.lime
                                    : (isTie ? AppColors.gold : AppColors.magenta);
                                final int net = item.netCoinDelta;
                                final String suffix = item.duelFormat == DuelFormat.plank45 ? 's' : ' reps';

                                return Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: outcomeColor.withValues(alpha: 0.3)),
                                  ),
                                  child: Row(
                                    children: <Widget>[
                                      Container(
                                        width: 48,
                                        height: 48,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: outcomeColor.withValues(alpha: 0.16),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          item.outcome,
                                          style: TextStyle(
                                            color: outcomeColor,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 12,
                                          ),
                                        ),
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
                                                    'vs ${item.opponentName}',
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      color: AppColors.textPrimary,
                                                      fontWeight: FontWeight.w800,
                                                      fontSize: 14,
                                                    ),
                                                  ),
                                                ),
                                                if (item.isBot) ...<Widget>[
                                                  const SizedBox(width: 6),
                                                  const Icon(Icons.smart_toy_rounded, color: AppColors.cyan, size: 15),
                                                ],
                                              ],
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              '${item.duelFormat.shortLabel} · ${item.myReps}–${item.oppReps}$suffix · ${item.myForm}% · ${_relativeTime(item.createdAt)}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: <Widget>[
                                          Text(
                                            net > 0
                                                ? '+${AppConstants.formatCoins(net)}'
                                                : (net < 0 ? '-${AppConstants.formatCoins(net.abs())}' : '0'),
                                            style: TextStyle(
                                              color: net > 0
                                                  ? AppColors.gold
                                                  : (net == 0 ? AppColors.textSecondary : AppColors.magenta),
                                              fontWeight: FontWeight.w900,
                                              fontSize: 14,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '+${item.xpEarned} XP',
                                            style: const TextStyle(
                                              color: AppColors.lime,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
    );
  }
}

class _RecordStat extends StatelessWidget {
  const _RecordStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: <Widget>[
          Text(
            value,
            style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 18),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w700, fontSize: 10),
          ),
        ],
      ),
    );
  }
}
