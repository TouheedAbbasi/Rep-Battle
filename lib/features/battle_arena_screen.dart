import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../data/models.dart';
import '../services/match_service.dart';
import '../services/pose_detection_service.dart';
import '../services/sound_haptic_service.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/tug_of_war_bar.dart';
import 'victory_podium_screen.dart';

class BattleArenaScreen extends ConsumerStatefulWidget {
  const BattleArenaScreen({
    super.key,
    required this.matchId,
    required this.myUid,
  });

  final String matchId;
  final String myUid;

  @override
  ConsumerState<BattleArenaScreen> createState() => _BattleArenaScreenState();
}

class _BattleArenaScreenState extends ConsumerState<BattleArenaScreen> {
  final PoseDetectionService _poseService = PoseDetectionService();
  CameraController? _cameraController;
  StreamSubscription<MatchRoom?>? _matchSub;
  Timer? _heartbeatTimer;
  Timer? _countdownTimer;
  Timer? _botRepTimer;

  MatchRoom? _room;
  int _countdownValue = 3;
  int _myReps = 0;
  int _myForm = 100;
  int _combo = 0;
  int _lastSyncedReps = 0;
  int _botSyncedReps = 0;
  bool _botSyncInFlight = false;
  DateTime? _liveStartedAt;
  DateTime _lastRepSyncAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _isSettling = false;
  bool _cameraReady = false;

  @override
  void initState() {
    super.initState();
    _initCamera();
    _matchSub = ref.read(matchServiceProvider).watchMatch(widget.matchId).listen(_onMatchUpdate);
    _heartbeatTimer = Timer.periodic(AppConstants.heartbeatInterval, (_) => _tickHeartbeatAndWatch());
    _startLocalCountdown();
  }

  Future<void> _initCamera() async {
    try {
      final List<CameraDescription> cameras = await availableCameras();
      if (cameras.isEmpty) return;
      final CameraDescription front = cameras.firstWhere(
        (CameraDescription c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final CameraController controller = CameraController(
        front,
        ResolutionPreset.low,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );
      await controller.initialize();
      await controller.startImageStream((CameraImage image) {
        _processFrame(image, front.sensorOrientation);
      });
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _cameraController = controller;
        _cameraReady = true;
      });
    } on Object {
      // Allows manual fallback tap if camera permission is denied in emulator.
    }
  }

  void _startLocalCountdown() {
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (Timer t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_countdownValue > 1) {
        ref.read(soundHapticProvider).countdownTick();
        setState(() => _countdownValue -= 1);
      } else {
        t.cancel();
        ref.read(soundHapticProvider).countdownTick(isGo: true);
        setState(() => _countdownValue = 0);
        final MatchRoom? room = _room;
        if (room != null && room.status == MatchStatus.countdown && room.hostUid == widget.myUid) {
          ref.read(matchServiceProvider).startLiveBattle(
                matchId: widget.matchId,
                format: room.duelFormat,
              );
        }
      }
    });
  }

  Future<void> _processFrame(CameraImage image, int sensorOrientation) async {
    final MatchRoom? room = _room;
    if (room == null || room.status != MatchStatus.live) return;

    final PoseRepUpdate? update = await _poseService.processCameraImage(
      image: image,
      sensorOrientation: sensorOrientation,
    );
    if (update == null || !update.repJustCompleted || !mounted) return;
    await _registerRep(formScore: update.formScore);
  }

  Future<void> _registerRep({required int formScore}) async {
    final MatchRoom? room = _room;
    if (room == null || room.status != MatchStatus.live) return;
    final DateTime now = DateTime.now();
    if (now.difference(_lastRepSyncAt).inMilliseconds < 550) return;

    final int maxReps = room.duelFormat.maxReps;
    if (_myReps >= maxReps) return;

    _lastRepSyncAt = now;
    _myReps += 1;
    _myForm = formScore;
    _combo += 1;
    if (_myReps % 5 == 0) {
      await ref.read(soundHapticProvider).milestone();
    } else {
      await ref.read(soundHapticProvider).repCounted();
    }

    if (mounted) setState(() {});

    final bool isHost = room.hostUid == widget.myUid;
    if (_myReps > _lastSyncedReps) {
      _lastSyncedReps = _myReps;
      try {
        await ref.read(matchServiceProvider).syncLiveRep(
              matchId: widget.matchId,
              isHost: isHost,
              nextReps: _myReps,
              formScore: _myForm,
              combo: _combo,
            );
      } on Object {
        // Retry naturally on next completed rep.
      }
    }

    if (room.duelFormat.targetReps > 0 && _myReps >= room.duelFormat.targetReps) {
      await _settleAndExit();
    }
  }

  void _onMatchUpdate(MatchRoom? room) {
    if (!mounted || room == null) return;
    setState(() {
      _room = room;
      if (room.guestReps > _botSyncedReps) {
        _botSyncedReps = room.guestReps;
      }
      if (room.status == MatchStatus.live && _liveStartedAt == null) {
        _liveStartedAt = DateTime.now();
      }
    });

    _ensureBotTicker(room);

    if (room.status == MatchStatus.finished || room.status == MatchStatus.settled) {
      _settleAndExit();
    }
  }

  void _ensureBotTicker(MatchRoom room) {
    final bool shouldTick = room.status == MatchStatus.live &&
        room.isBotMatch &&
        room.guestUid == 'BOT_AI' &&
        room.hostUid == widget.myUid &&
        !_isSettling;

    if (!shouldTick) {
      _botRepTimer?.cancel();
      _botRepTimer = null;
      return;
    }

    if (_botRepTimer != null) return;
    _botRepTimer = Timer.periodic(const Duration(milliseconds: 650), (_) async {
      final MatchRoom? current = _room;
      if (!mounted || current == null || current.status != MatchStatus.live || _isSettling) {
        return;
      }
      if (_botSyncInFlight) return;
      final int target = current.botTargetReps > 0 ? current.botTargetReps : 18;
      final int durationSec = current.duelFormat.durationSec;
      final int currentBotReps =
          _botSyncedReps > current.guestReps ? _botSyncedReps : current.guestReps;
      if (currentBotReps >= target) return;

      final DateTime started = _liveStartedAt ?? DateTime.now();
      final double elapsedSec = DateTime.now().difference(started).inMilliseconds / 1000.0;
      final double progress = (elapsedSec / durationSec).clamp(0.0, 1.0);
      final int expectedReps = (target * progress).floor().clamp(0, target);
      if (currentBotReps >= expectedReps) return;

      _botSyncInFlight = true;
      try {
        final bool ok = await ref.read(matchServiceProvider).syncBotRepTelemetry(
              matchId: widget.matchId,
              formScore: 91 + ((currentBotReps * 3) % 8),
              combo: currentBotReps + 1,
            );
        if (ok && mounted) {
          _botSyncedReps = currentBotReps + 1;
          if (current.duelFormat.targetReps > 0 && _botSyncedReps >= current.duelFormat.targetReps) {
            await _settleAndExit();
          }
        }
      } finally {
        _botSyncInFlight = false;
      }
    });
  }

  Future<void> _tickHeartbeatAndWatch() async {
    final MatchRoom? room = _room;
    if (room == null || _isSettling) return;
    if (room.status != MatchStatus.live && room.status != MatchStatus.countdown) return;

    final bool isHost = room.hostUid == widget.myUid;
    final MatchService service = ref.read(matchServiceProvider);
    try {
      await service.sendHeartbeat(matchId: widget.matchId, uid: widget.myUid, isHost: isHost);
    } on Object {
      // Transient offline hiccup.
    }

    if (room.status == MatchStatus.live && !room.isBotMatch && room.guestUid != 'BOT_AI') {
      final oppLastSeen = isHost ? room.guestLastSeen : room.hostLastSeen;
      if (oppLastSeen != null &&
          DateTime.now().difference(oppLastSeen.toDate()) >= AppConstants.disconnectTimeout) {
        try {
          await service.claimDisconnectForfeit(
            matchId: widget.matchId,
            myUid: widget.myUid,
            oppUid: isHost ? room.guestUid : room.hostUid,
          );
        } on Object {
          // Rule check may wait a moment for server clock alignment.
        }
      }
    }

    if (room.status == MatchStatus.live &&
        room.endsAt != null &&
        DateTime.now().isAfter(room.endsAt!.toDate())) {
      await _settleAndExit();
    }
  }

  Future<void> _settleAndExit() async {
    if (_isSettling) return;
    _isSettling = true;
    _botRepTimer?.cancel();
    _botRepTimer = null;

    for (int attempt = 0; attempt < 4; attempt++) {
      try {
        final MatchSettlementResult result = await ref.read(matchServiceProvider).finishAndClaimMatch(
              matchId: widget.matchId,
              uid: widget.myUid,
            );
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => VictoryPodiumScreen(result: result, myReps: _myReps),
          ),
        );
        return;
      } on Object {
        if (attempt < 3) {
          await Future<void>.delayed(const Duration(milliseconds: 900));
        }
      }
    }
    if (mounted) {
      _isSettling = false;
    }
  }

  Future<void> _confirmForfeitLeave() async {
    final bool leave = await ConfirmDialog.show(
      context,
      title: 'Leave the arena?',
      message: 'Leaving a live battle counts as a forfeit.',
      confirmLabel: 'FORFEIT & LEAVE',
      isDestructive: true,
    );
    if (leave && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _botRepTimer?.cancel();
    _countdownTimer?.cancel();
    _heartbeatTimer?.cancel();
    _matchSub?.cancel();
    _cameraController?.dispose();
    _poseService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MatchRoom? room = _room;
    final bool isHost = room?.hostUid == widget.myUid;
    final int oppReps = room == null ? 0 : (isHost ? room.guestReps : room.hostReps);
    final String oppName = room == null ? 'Rival' : (isHost ? room.guestName : room.hostName);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) _confirmForfeitLeave();
      },
      child: Scaffold(
        backgroundColor: AppColors.obsidian,
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (_cameraReady && _cameraController != null)
              CameraPreview(_cameraController!)
            else
              Container(
                color: AppColors.surface,
                alignment: Alignment.center,
                child: const Text(
                  'Pose Camera Ready',
                  style: TextStyle(color: AppColors.textMuted),
                ),
              ),
            Container(color: Colors.black.withValues(alpha: 0.45)),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white),
                          onPressed: _confirmForfeitLeave,
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.surface.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'FORM $_myForm%',
                            style: const TextStyle(color: AppColors.lime, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TugOfWarBar(
                      myReps: _myReps,
                      oppReps: oppReps,
                      myLabel: 'YOU',
                      oppLabel: oppName.isEmpty ? 'RIVAL' : oppName,
                    ),
                    const Spacer(),
                    if (_countdownValue > 0)
                      Text(
                        '$_countdownValue',
                        style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                              fontSize: 96,
                              color: AppColors.lime,
                            ),
                      )
                    else
                      Column(
                        children: <Widget>[
                          Text(
                            '$_myReps',
                            style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                                  fontSize: 82,
                                  color: Colors.white,
                                ),
                          ),
                          const Text(
                            'REPS TRACKED',
                            style: TextStyle(
                              color: AppColors.lime,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2,
                            ),
                          ),
                        ],
                      ),
                    const Spacer(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
