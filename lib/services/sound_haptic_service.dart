import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vibration/vibration.dart';

/// Single source of truth for RepClub sound cues and haptic feedback.
class SoundHapticService {
  SoundHapticService() : _player = AudioPlayer() {
    _configure();
  }

  final AudioPlayer _player;
  bool _soundEnabled = true;
  bool _hapticsEnabled = true;

  bool get soundEnabled => _soundEnabled;
  bool get hapticsEnabled => _hapticsEnabled;

  void setSoundEnabled(bool enabled) {
    _soundEnabled = enabled;
  }

  void setHapticsEnabled(bool enabled) {
    _hapticsEnabled = enabled;
  }

  Future<void> _configure() async {
    try {
      await _player.setReleaseMode(ReleaseMode.stop);
      await _player.setVolume(0.8);
    } on Object {
      // Safe no-op on emulators without audio mixer.
    }
  }

  Future<void> tap() async {
    if (_soundEnabled) {
      await SystemSound.play(SystemSoundType.click);
    }
    if (_hapticsEnabled) {
      await HapticFeedback.lightImpact();
    }
  }

  Future<void> selection() async {
    if (_hapticsEnabled) {
      await HapticFeedback.selectionClick();
    }
  }

  Future<void> repCounted() async {
    if (_soundEnabled) {
      await SystemSound.play(SystemSoundType.click);
    }
    await _vibrate(durationMs: 35);
  }

  Future<void> milestone() async {
    if (_soundEnabled) {
      await SystemSound.play(SystemSoundType.click);
    }
    await _vibrate(durationMs: 75);
  }

  Future<void> rewardClaimed({bool isMajor = false}) async {
    if (_soundEnabled) {
      await SystemSound.play(SystemSoundType.click);
    }
    await _vibrate(durationMs: isMajor ? 140 : 65);
  }

  Future<void> countdownTick({bool isGo = false}) async {
    if (_soundEnabled) {
      await SystemSound.play(SystemSoundType.click);
    }
    await _vibrate(durationMs: isGo ? 110 : 50);
  }

  Future<void> purchaseSuccess({bool isLegendary = false}) async {
    if (_soundEnabled) {
      await SystemSound.play(SystemSoundType.click);
    }
    await _vibrate(durationMs: isLegendary ? 180 : 80);
  }

  Future<void> victory() async {
    if (_soundEnabled) {
      await SystemSound.play(SystemSoundType.click);
    }
    await _vibrate(durationMs: 140);
  }

  Future<void> error() async {
    if (_hapticsEnabled) {
      await HapticFeedback.heavyImpact();
    }
  }

  Future<void> _vibrate({required int durationMs}) async {
    if (!_hapticsEnabled) return;
    try {
      final bool hasVibrator = (await Vibration.hasVibrator()) ?? false;
      if (hasVibrator) {
        await Vibration.vibrate(duration: durationMs);
      } else {
        await HapticFeedback.mediumImpact();
      }
    } on Object {
      await HapticFeedback.mediumImpact();
    }
  }

  Future<void> dispose() async {
    try {
      await _player.dispose();
    } on Object {
      // Safe no-op during teardown.
    }
  }
}

final Provider<SoundHapticService> soundHapticProvider = Provider<SoundHapticService>((ref) {
  final SoundHapticService service = SoundHapticService();
  ref.onDispose(service.dispose);
  return service;
});
