import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../services/auth_service.dart';
import 'home_screen.dart';
import 'login_screen.dart';
import '../widgets/brand_mark.dart';

/// Cinematic RepClub splash screen with progress bar, pro tips, and automatic routing.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  Timer? _routeTimer;
  bool _routed = false;

  @override
  void initState() {
    super.initState();
    _routeTimer = Timer(const Duration(milliseconds: 800), _routeNext);
  }

  void _routeNext() {
    if (!mounted || _routed) return;
    _routed = true;
    final User? user = ref.read(authServiceProvider).currentUser;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (_, _, _) => user != null ? const HomeScreen() : const LoginScreen(),
        transitionsBuilder: (_, Animation<double> anim, _, Widget child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _routeTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const BrandMark(),
            const SizedBox(height: 24),
            Text(AppConstants.appName.toUpperCase(), style: Theme.of(context).textTheme.displayLarge),
            const Text(
              AppConstants.tagline,
              style: TextStyle(color: AppColors.textMuted, letterSpacing: 4),
            ),
          ],
        ),
      ),
    );
  }
}
