import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:startapp_sdk/startapp.dart';

import '../core/app_logger.dart';
import '../services/economy_service.dart';
import 'tactile_button.dart';

/// Set to false only for the build you give to real users.
const bool adTestMode = true;

/// Loads a Start.io rewarded video on tap and pays coins when it is watched fully.
class RewardedAdButton extends ConsumerStatefulWidget {
  const RewardedAdButton({super.key, required this.uid});

  final String uid;

  @override
  ConsumerState<RewardedAdButton> createState() => _RewardedAdButtonState();
}

class _RewardedAdButtonState extends ConsumerState<RewardedAdButton> {
  final StartAppSdk _sdk = StartAppSdk();
  StartAppRewardedVideoAd? _ad;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _sdk.setTestAdsEnabled(adTestMode);
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _finish() {
    _ad?.dispose();
    _ad = null;
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _watch() async {
    setState(() => _busy = true);
    final EconomyService economy = ref.read(economyServiceProvider);
    try {
      final StartAppRewardedVideoAd ad = await _sdk.loadRewardedVideoAd(
        onAdNotDisplayed: _finish,
        onAdHidden: _finish,
        onVideoCompleted: () async {
          try {
            final int coins = await economy.claimAdReward(widget.uid);
            _say('+$coins coins added');
          } on Object catch (e) {
            logEvent('error', 'ad_reward_failed', e);
            _say(e.toString().replaceFirst('Bad state: ', ''));
          }
        },
      );
      if (!mounted) {
        ad.dispose();
        return;
      }
      _ad = ad;
      if (!await ad.show()) _finish();
    } on Object catch (e) {
      logEvent('error', 'ad_load_failed', e);
      _say('No ad available right now. Try again later.');
      _finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    return TactileButton(
      label: 'WATCH AD  +${EconomyService.adRewardCoins} COINS',
      icon: Icons.play_circle_fill_rounded,
      isLoading: _busy,
      onPressed: _watch,
    );
  }
}
