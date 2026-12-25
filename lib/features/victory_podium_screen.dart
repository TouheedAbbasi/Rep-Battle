import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../data/models.dart';
import '../services/sound_haptic_service.dart';
import '../widgets/tactile_button.dart';
import 'home_screen.dart';

class VictoryPodiumScreen extends ConsumerStatefulWidget {
  const VictoryPodiumScreen({
    super.key,
    required this.result,
    required this.myReps,
  });

  final MatchSettlementResult result;
  final int myReps;

  @override
  ConsumerState<VictoryPodiumScreen> createState() => _VictoryPodiumScreenState();
}

class _VictoryPodiumScreenState extends ConsumerState<VictoryPodiumScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.result.outcome == 'WIN') {
      ref.read(soundHapticProvider).victory();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isWin = widget.result.outcome == 'WIN';
    final bool isTie = widget.result.outcome == 'TIE';
    final Color accent = isWin ? AppColors.lime : (isTie ? AppColors.cyan : AppColors.magenta);
    final String headline = isWin ? 'VICTORY' : (isTie ? 'DRAW' : 'DEFEAT');

    return Scaffold(
      backgroundColor: AppColors.obsidian,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Spacer(),
                  Icon(
                    isWin ? Icons.emoji_events_rounded : (isTie ? Icons.handshake_rounded : Icons.fitness_center_rounded),
                    color: accent,
                    size: 76,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    headline,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                          color: accent,
                          fontSize: 42,
                        ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: accent.withValues(alpha: 0.45)),
                    ),
                    child: Column(
                      children: <Widget>[
                        _ResultRow(label: 'REPS COMPLETED', value: '${widget.myReps}', color: AppColors.textPrimary),
                        const Divider(height: 24, color: AppColors.border),
                        _ResultRow(
                          label: 'COINS PAYOUT',
                          value: '+${AppConstants.formatCoins(widget.result.coinDelta)}',
                          color: AppColors.gold,
                        ),
                        const Divider(height: 24, color: AppColors.border),
                        _ResultRow(
                          label: 'XP EARNED',
                          value: '+${widget.result.xpEarned} XP',
                          color: AppColors.cyan,
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  TactileButton(
                    label: 'BACK TO ARENA HUB',
                    onPressed: () {
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
                        (_) => false,
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w700, fontSize: 13),
        ),
        Text(
          value,
          style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 20),
        ),
      ],
    );
  }
}
