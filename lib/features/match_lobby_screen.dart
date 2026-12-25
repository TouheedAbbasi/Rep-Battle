import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../data/models.dart';
import '../services/auth_service.dart';
import '../services/match_service.dart';
import '../services/sound_haptic_service.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/tactile_button.dart';
import 'battle_arena_screen.dart';
import '../widgets/skeleton_list.dart';

class MatchLobbyScreen extends ConsumerStatefulWidget {
  const MatchLobbyScreen({
    super.key,
    required this.matchId,
    required this.myUid,
  });

  final String matchId;
  final String myUid;

  @override
  ConsumerState<MatchLobbyScreen> createState() => _MatchLobbyScreenState();
}

class _MatchLobbyScreenState extends ConsumerState<MatchLobbyScreen> {
  StreamSubscription<MatchRoom?>? _matchSub;
  Timer? _heartbeatTimer;
  Timer? _botWaitTimer;
  Timer? _botRetryTimer;
  Timer? _bothReadyGuardTimer;
  DateTime? _botDeadline;
  int _botWaitSec = 20;
  bool _botInFlight = false;
  int _botRetryCount = 0;

  MatchRoom? _room;
  bool _navigatedToArena = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final MatchService matchService = ref.read(matchServiceProvider);
    _matchSub = matchService.watchMatch(widget.matchId).listen(_onMatchUpdate);
    _heartbeatTimer = Timer.periodic(AppConstants.heartbeatInterval, (_) {
      final MatchRoom? current = _room;
      if (current == null) return;
      if (current.status == MatchStatus.waiting ||
          current.status == MatchStatus.lobby ||
          current.status == MatchStatus.bothReady) {
        matchService.sendHeartbeat(
          matchId: widget.matchId,
          uid: widget.myUid,
          isHost: current.hostUid == widget.myUid,
        );
      }
    });
  }

  void _ensureBotTimer(MatchRoom room) {
    final bool shouldWaitForBot = room.status == MatchStatus.waiting &&
        room.mode == 'random' &&
        room.hostUid == widget.myUid &&
        room.guestUid.isEmpty;

    if (!shouldWaitForBot) {
      _botWaitTimer?.cancel();
      _botWaitTimer = null;
      _botRetryTimer?.cancel();
      _botRetryTimer = null;
      _botDeadline = null;
      return;
    }

    if (_botWaitTimer != null) return;
    _botDeadline = DateTime.now().add(const Duration(seconds: 20));
    _botWaitSec = 20;
    _botRetryCount = 0;

    _botWaitTimer = Timer.periodic(const Duration(milliseconds: 250), (Timer t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      final DateTime? deadline = _botDeadline;
      if (deadline == null) {
        t.cancel();
        return;
      }
      final int remainingMs = deadline.difference(DateTime.now()).inMilliseconds;
      final int nextSec = (remainingMs / 1000).ceil().clamp(0, 20);
      if (nextSec != _botWaitSec) {
        setState(() => _botWaitSec = nextSec);
      }
      if (remainingMs <= 0) {
        t.cancel();
        _botWaitTimer = null;
        _summonBotNow();
      }
    });
  }

  void _ensureBothReadyGuard(MatchRoom room) {
    final bool shouldGuard =
        room.status == MatchStatus.bothReady && room.hostUid == widget.myUid;
    if (!shouldGuard) {
      _bothReadyGuardTimer?.cancel();
      _bothReadyGuardTimer = null;
      return;
    }
    if (_bothReadyGuardTimer != null) return;
    _bothReadyGuardTimer = Timer.periodic(const Duration(milliseconds: 1200), (Timer t) {
      if (!mounted || _navigatedToArena) {
        t.cancel();
        return;
      }
      ref.read(matchServiceProvider).startCountdown(widget.matchId);
    });
  }

  Future<void> _summonBotNow() async {
    final MatchRoom? current = _room;
    final PlayerProfile? profile = ref.read(playerProfileProvider).valueOrNull;
    if (!mounted || _botInFlight || current == null || profile == null) return;
    if (current.status != MatchStatus.waiting || current.guestUid.isNotEmpty) return;

    setState(() => _botInFlight = true);
    try {
      final MatchService matchService = ref.read(matchServiceProvider);
      final bool attached = await matchService.attachAiBotToMatch(
        matchId: widget.matchId,
        player: profile,
      );
      if (attached) {
        _botWaitTimer?.cancel();
        _botWaitTimer = null;
        await ref.read(soundHapticProvider).rewardClaimed();
        await matchService.startCountdown(widget.matchId);
      } else if (_botRetryCount < 3 && mounted) {
        _botRetryCount += 1;
        _botRetryTimer?.cancel();
        _botRetryTimer = Timer(const Duration(milliseconds: 1500), _summonBotNow);
      }
    } finally {
      if (mounted) setState(() => _botInFlight = false);
    }
  }

  void _onMatchUpdate(MatchRoom? room) {
    if (!mounted || room == null) return;
    setState(() => _room = room);
    _ensureBotTimer(room);
    _ensureBothReadyGuard(room);

    if (room.status == MatchStatus.bothReady && room.hostUid == widget.myUid) {
      ref.read(matchServiceProvider).startCountdown(widget.matchId);
    }

    if ((room.status == MatchStatus.countdown || room.status == MatchStatus.live) &&
        !_navigatedToArena) {
      _navigatedToArena = true;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => BattleArenaScreen(matchId: widget.matchId, myUid: widget.myUid),
        ),
      );
    }

    if (room.status == MatchStatus.cancelled) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _confirmCancel() async {
    final bool leave = await ConfirmDialog.show(
      context,
      title: 'Leave the arena?',
      message: 'Cancelling now will refund your entry stake and remove you from matchmaking.',
      confirmLabel: 'LEAVE & REFUND',
      isDestructive: true,
    );
    if (!leave || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(matchServiceProvider).cancelAndRefundMatch(
            matchId: widget.matchId,
            uid: widget.myUid,
          );
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _botWaitTimer?.cancel();
    _botRetryTimer?.cancel();
    _bothReadyGuardTimer?.cancel();
    _heartbeatTimer?.cancel();
    _matchSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MatchRoom? room = _room;
    final bool isHost = room?.hostUid == widget.myUid;
    final bool myReady = room == null ? false : (isHost ? room.hostReady : room.guestReady);
    final bool hasOpponent = room != null && room.guestUid.isNotEmpty;
    final bool isWaitingRandomHost =
        room != null && room.status == MatchStatus.waiting && room.mode == 'random' && isHost && !hasOpponent;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) _confirmCancel();
      },
      child: Scaffold(
        backgroundColor: AppColors.obsidian,
        appBar: AppBar(
          title: const Text('ARENA LOBBY'),
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            onPressed: _confirmCancel,
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: room == null
                  ? const SkeletonList()
                  : Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: AppColors.lime.withValues(alpha: 0.4)),
                            ),
                            child: Column(
                              children: <Widget>[
                                const Text(
                                  'ROOM CODE',
                                  style: TextStyle(
                                    color: AppColors.textMuted,
                                    letterSpacing: 2,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  room.roomCode,
                                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                                        color: AppColors.lime,
                                        letterSpacing: 6,
                                      ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${room.duelFormat.label} · POT ${AppConstants.formatCoins(room.pot)}',
                                  style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 28),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: _FighterCard(
                                  name: room.hostName,
                                  ready: room.hostReady,
                                  accent: AppColors.lime,
                                ),
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 10),
                                child: Text(
                                  'VS',
                                  style: TextStyle(
                                    color: AppColors.gold,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 22,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: _FighterCard(
                                  name: hasOpponent ? room.guestName : 'Waiting...',
                                  ready: room.guestReady,
                                  accent: AppColors.magenta,
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          if (hasOpponent && room.status == MatchStatus.lobby)
                            TactileButton(
                              label: myReady ? 'UNREADY' : 'READY UP',
                              backgroundColor: myReady ? AppColors.surfaceElevated : AppColors.lime,
                              foregroundColor: myReady ? AppColors.textPrimary : AppColors.obsidian,
                              onPressed: () {
                                ref.read(soundHapticProvider).tap();
                                ref.read(matchServiceProvider).toggleReady(
                                      matchId: widget.matchId,
                                      uid: widget.myUid,
                                      ready: !myReady,
                                    );
                              },
                            )
                          else if (isWaitingRandomHost) ...<Widget>[
                            Text(
                              _botInFlight
                                  ? 'Locking scaled AI rival into the arena...'
                                  : _botWaitSec > 0
                                      ? 'Searching live opponent... Scaled AI rival joins in ${_botWaitSec}s'
                                      : 'Summoning scaled AI rival...',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: AppColors.cyan, fontWeight: FontWeight.w700),
                            ),
                            if (_botWaitSec <= 17) ...<Widget>[
                              const SizedBox(height: 12),
                              TactileButton(
                                label: _botInFlight ? 'MATCHING AI...' : 'FIGHT AI RIVAL NOW',
                                icon: Icons.smart_toy_rounded,
                                backgroundColor: AppColors.cyan,
                                foregroundColor: AppColors.obsidian,
                                isLoading: _botInFlight,
                                onPressed: _summonBotNow,
                              ),
                            ],
                          ] else
                            const Text(
                              'Waiting for opponent to join...',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                            ),
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: _busy ? null : _confirmCancel,
                            child: const Text(
                              'Cancel & Refund Stake',
                              style: TextStyle(color: AppColors.magenta, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FighterCard extends StatelessWidget {
  const _FighterCard({
    required this.name,
    required this.ready,
    required this.accent,
  });

  final String name;
  final bool ready;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ready ? accent : AppColors.border, width: ready ? 2 : 1),
      ),
      child: Column(
        children: <Widget>[
          Icon(Icons.person_rounded, color: accent, size: 36),
          const SizedBox(height: 8),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            ready ? 'READY' : 'NOT READY',
            style: TextStyle(
              color: ready ? accent : AppColors.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
