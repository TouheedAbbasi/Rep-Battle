import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../services/auth_service.dart';
import '../services/sound_haptic_service.dart';
import '../widgets/tactile_button.dart';
import 'home_screen.dart';
import '../widgets/brand_mark.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  bool _loading = false;
  String? _error;

  Future<void> _handleGoogleSignIn() async {
    ref.read(soundHapticProvider).tap();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final UserCredential? cred = await ref.read(authServiceProvider).signInWithGoogle();
      if (!mounted) return;
      if (cred != null) {
        await ref.read(soundHapticProvider).rewardClaimed();
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
        );
      }
    } on Object catch (e) {
      await ref.read(soundHapticProvider).error();
      if (!mounted) return;
      setState(() => _error = 'Sign-in failed. Please try again. (${e.runtimeType})');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.obsidian,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Spacer(),
                  const Center(child: BrandMark(size: 80)),
                  const SizedBox(height: 18),
                  Text(
                    AppConstants.appName.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                          fontSize: 40,
                          letterSpacing: 1.8,
                        ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    AppConstants.tagline,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.lime,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 3,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Live one-on-one push-up duels. Your camera counts every clean rep.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary, height: 1.45, fontSize: 14),
                  ),
                  const SizedBox(height: 22),
                  const Row(
                    children: <Widget>[
                      Expanded(
                        child: _QuickCueItem(
                          icon: Icons.camera_alt_rounded,
                          label: '1.5m Frame',
                          accent: AppColors.cyan,
                        ),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: _QuickCueItem(
                          icon: Icons.accessibility_new_rounded,
                          label: '90° Depth',
                          accent: AppColors.lime,
                        ),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: _QuickCueItem(
                          icon: Icons.sports_mma_rounded,
                          label: '1v1 or Story',
                          accent: AppColors.gold,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  if (_error != null) ...<Widget>[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.magenta.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.magenta.withValues(alpha: 0.5)),
                      ),
                      child: Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.textPrimary, fontSize: 13),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  TactileButton(
                    label: 'CONTINUE WITH GOOGLE',
                    icon: Icons.login_rounded,
                    isLoading: _loading,
                    onPressed: _handleGoogleSignIn,
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Camera frames stay strictly on your device during battles.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12),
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

class _QuickCueItem extends StatelessWidget {
  const _QuickCueItem({
    required this.icon,
    required this.label,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: <Widget>[
          Icon(icon, color: accent, size: 22),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
