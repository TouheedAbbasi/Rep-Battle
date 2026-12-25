import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../data/models.dart';
import '../services/auth_service.dart';
import '../services/economy_service.dart';
import '../services/sound_haptic_service.dart';
import '../widgets/tactile_button.dart';

class LuckySpinScreen extends ConsumerStatefulWidget {
  const LuckySpinScreen({super.key});

  @override
  ConsumerState<LuckySpinScreen> createState() => _LuckySpinScreenState();
}

class _LuckySpinScreenState extends ConsumerState<LuckySpinScreen> {
  static const List<int> _weights = <int>[24, 22, 18, 15, 10, 6, 4, 2];
  static const List<Color> _wedgeColors = <Color>[
    Color(0xFF221F1B),
    Color(0xFF221F1B),
    Color(0xFF221F1B),
    Color(0xFF221F1B),
    Color(0xFF221F1B),
    Color(0xFF221F1B),
    Color(0xFF221F1B),
    AppColors.gold,
  ];

  double _turns = 0.0;
  bool _claiming = false;
  bool _spinning = false;
  int? _wonCoins;
  String? _errorText;
  DateTime? _localClaimedAt;
  Timer? _clockTimer;
  Timer? _settleTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _settleTimer?.cancel();
    super.dispose();
  }

  int _pickWedgeIndex() {
    final int total = _weights.reduce((int a, int b) => a + b);
    int roll = math.Random().nextInt(total);
    for (int i = 0; i < _weights.length; i++) {
      roll -= _weights[i];
      if (roll < 0) return i;
    }
    return 0;
  }

  Duration _remainingCooldown(PlayerProfile? profile) {
    DateTime? last = profile?.lastSpinAt?.toDate();
    if (_localClaimedAt != null && (last == null || _localClaimedAt!.isAfter(last))) {
      last = _localClaimedAt;
    }
    if (last == null) return Duration.zero;
    final DateTime unlockAt =
        last.add(const Duration(hours: AppConstants.luckySpinCooldownHours, seconds: 15));
    final Duration diff = unlockAt.difference(_now);
    return diff.isNegative ? Duration.zero : diff;
  }

  String _formatDuration(Duration d) {
    final String h = d.inHours.toString().padLeft(2, '0');
    final String m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final String s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  Future<void> _handleSpin(PlayerProfile profile) async {
    if (_claiming || _spinning || _remainingCooldown(profile) > Duration.zero) {
      return;
    }
    ref.read(soundHapticProvider).tap();
    setState(() {
      _claiming = true;
      _errorText = null;
      _wonCoins = null;
    });

    final int idx = _pickWedgeIndex();
    final int prize = EconomyService.luckySpinWedges[idx];
    const int count = 8;
    final double targetCenterFrac = (idx + 0.5) / count;
    final double targetMod = (1.0 - targetCenterFrac) % 1.0;
    final double currentMod = _turns % 1.0;
    final double delta = (targetMod - currentMod + 1.0) % 1.0;
    final double nextTurns = _turns + 5.0 + delta;

    // Commit reward atomically FIRST so closing the screen cannot permit repeat spins.
    try {
      final int reward =
          await ref.read(economyServiceProvider).claimDailyLuckySpin(profile.uid, prize);
      if (!mounted) return;
      final DateTime now = DateTime.now();
      setState(() {
        _localClaimedAt = now;
        _now = now;
        _claiming = false;
        _spinning = true;
        _turns = nextTurns;
      });
      _settleTimer?.cancel();
      _settleTimer = Timer(const Duration(milliseconds: 3600), () {
        if (!mounted) return;
        setState(() {
          _spinning = false;
          _wonCoins = reward;
        });
        ref.read(soundHapticProvider).rewardClaimed(isMajor: reward >= 25000);
      });
    } on Object catch (e) {
      await ref.read(soundHapticProvider).error();
      if (!mounted) return;
      final String msg = e.toString().replaceFirst('Bad state: ', '');
      if (msg.toLowerCase().contains('already used')) {
        setState(() => _localClaimedAt = DateTime.now());
      }
      setState(() {
        _claiming = false;
        _spinning = false;
        _errorText = msg;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final PlayerProfile? profile = ref.watch(playerProfileProvider).valueOrNull;
    final Duration cooldown = _remainingCooldown(profile);
    final bool canSpin = profile != null && cooldown == Duration.zero && !_claiming && !_spinning;

    return Scaffold(
      backgroundColor: AppColors.obsidian,
      appBar: AppBar(title: const Text('LUCKY SPIN')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Text(
                    'DAILY BONUS WHEEL',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.gold,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Win 500 up to 100K Coins every 20 hours',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 24),
                  Center(
                    child: SizedBox(
                      width: 280,
                      height: 296,
                      child: Stack(
                        alignment: Alignment.center,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: AnimatedRotation(
                              turns: _turns,
                              duration: const Duration(milliseconds: 3500),
                              curve: Curves.easeOutCubic,
                              child: CustomPaint(
                                size: const Size(272, 272),
                                painter: _WheelPainter(
                                  prizes: EconomyService.luckySpinWedges,
                                  colors: _wedgeColors,
                                ),
                              ),
                            ),
                          ),
                          const Positioned(
                            top: 0,
                            child: Icon(
                              Icons.arrow_drop_down_rounded,
                              size: 46,
                              color: AppColors.lime,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (_errorText != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: AppColors.magenta.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.magenta.withValues(alpha: 0.5)),
                      ),
                      child: Text(
                        _errorText!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600),
                      ),
                    ),
                  if (_wonCoins != null)
                    Container(
                      padding: const EdgeInsets.all(14),
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: AppColors.lime.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.lime),
                      ),
                      child: Text(
                        'Reward Credited: +${AppConstants.formatCoins(_wonCoins!)} Coins',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.gold,
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                        ),
                      ),
                    )
                  else if (cooldown > Duration.zero && !_spinning)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Text(
                        'Next free spin in ${_formatDuration(cooldown)}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  TactileButton(
                    label: _claiming
                        ? 'LOCKING SPIN...'
                        : _spinning
                            ? 'SPINNING...'
                            : canSpin
                                ? 'SPIN FREE'
                                : 'COME BACK SOON',
                    backgroundColor: canSpin ? AppColors.gold : AppColors.surfaceElevated,
                    foregroundColor: canSpin ? AppColors.obsidian : AppColors.textMuted,
                    minHeight: 56,
                    onPressed: canSpin ? () => _handleSpin(profile) : null,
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

class _WheelPainter extends CustomPainter {
  const _WheelPainter({
    required this.prizes,
    required this.colors,
  });

  final List<int> prizes;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = size.width / 2 - 4;
    final Rect rect = Rect.fromCircle(center: center, radius: radius);
    final double sweep = (2 * math.pi) / prizes.length;

    for (int i = 0; i < prizes.length; i++) {
      final double start = -math.pi / 2 + i * sweep;
      final Paint paint = Paint()
        ..color = colors[i % colors.length]
        ..style = PaintingStyle.fill;
      canvas.drawArc(rect, start, sweep, true, paint);

      final Paint stroke = Paint()
        ..color = const Color(0xFF221F1B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6;
      canvas.drawArc(rect, start, sweep, true, stroke);

      final double mid = start + sweep / 2;
      final Offset labelPos = Offset(
        center.dx + math.cos(mid) * radius * 0.65,
        center.dy + math.sin(mid) * radius * 0.65,
      );
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: AppConstants.formatCoins(prizes[i]),
          style: TextStyle(
            color: i == prizes.length - 1 ? AppColors.obsidian : AppColors.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(labelPos.dx, labelPos.dy);
      canvas.rotate(mid + math.pi / 2);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = AppColors.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5,
    );

    canvas.drawCircle(center, 26, Paint()..color = AppColors.obsidian);
    canvas.drawCircle(
      center,
      26,
      Paint()
        ..color = AppColors.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    final TextPainter hubText = TextPainter(
      text: const TextSpan(
        text: 'SPIN',
        style: TextStyle(
          color: AppColors.lime,
          fontSize: 11,
          fontWeight: FontWeight.w900,
          letterSpacing: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    hubText.paint(
      canvas,
      Offset(center.dx - hubText.width / 2, center.dy - hubText.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant _WheelPainter oldDelegate) => false;
}
