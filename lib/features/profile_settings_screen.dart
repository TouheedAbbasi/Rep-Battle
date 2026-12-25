import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../data/models.dart';
import '../services/auth_service.dart';
import '../services/sound_haptic_service.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/fighter_cosmetics.dart';
import '../widgets/tactile_button.dart';
import 'login_screen.dart';

class ProfileSettingsScreen extends ConsumerStatefulWidget {
  const ProfileSettingsScreen({
    super.key,
    required this.profile,
  });

  final PlayerProfile profile;

  @override
  ConsumerState<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends ConsumerState<ProfileSettingsScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _ageController;
  late final TextEditingController _heightController;
  late final TextEditingController _weightController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.profile.displayName);
    _ageController = TextEditingController(text: widget.profile.age > 0 ? '${widget.profile.age}' : '');
    _heightController = TextEditingController(
      text: widget.profile.heightCm > 0 ? '${widget.profile.heightCm}' : '',
    );
    _weightController = TextEditingController(
      text: widget.profile.weightKg > 0 ? '${widget.profile.weightKg}' : '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  Future<void> _saveBiometrics() async {
    ref.read(soundHapticProvider).tap();
    setState(() => _saving = true);
    try {
      await ref.read(authServiceProvider).updateBiometrics(
            uid: widget.profile.uid,
            displayName: _nameController.text,
            age: int.tryParse(_ageController.text) ?? 0,
            heightCm: int.tryParse(_heightController.text) ?? 0,
            weightKg: int.tryParse(_weightController.text) ?? 0,
          );
      await ref.read(soundHapticProvider).rewardClaimed();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fighter profile saved.')),
      );
    } on Object catch (e) {
      await ref.read(soundHapticProvider).error();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Save failed: ${e.runtimeType}')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _logout() async {
    final bool confirm = await ConfirmDialog.show(
      context,
      title: 'Leave the arena?',
      message: 'You will be signed out and removed from any matchmaking queue.',
      confirmLabel: 'LOG OUT',
    );
    if (!confirm || !mounted) return;
    await ref.read(authServiceProvider).signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  Future<void> _switchAccount() async {
    final bool confirm = await ConfirmDialog.show(
      context,
      title: 'Switch account?',
      message: 'Sign out of this fighter profile and pick another Google account.',
      confirmLabel: 'SWITCH',
    );
    if (!confirm || !mounted) return;
    await ref.read(authServiceProvider).switchAccount();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  Future<void> _deleteAccount() async {
    final bool confirm = await ConfirmDialog.show(
      context,
      title: 'Delete account permanently?',
      message: 'All coins, cosmetics, story progress, and stats will be permanently erased.',
      confirmLabel: 'DELETE ACCOUNT',
      isDestructive: true,
    );
    if (!confirm || !mounted) return;
    try {
      await ref.read(authServiceProvider).deleteAccount();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    } on Object catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Please re-login before deleting account (${e.runtimeType}).')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final PlayerProfile liveProfile = ref.watch(playerProfileProvider).valueOrNull ?? widget.profile;
    final SoundHapticService audio = ref.read(soundHapticProvider);

    return Scaffold(
      backgroundColor: AppColors.obsidian,
      appBar: AppBar(title: const Text('SETTINGS & BIOMETRICS')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  FighterCallingCard(profile: liveProfile),
                  const SizedBox(height: 22),
                  Text('AUDIO & HAPTICS', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 10),
                  Card(
                    child: Column(
                      children: <Widget>[
                        SwitchListTile(
                          secondary: Icon(
                            audio.soundEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                            color: audio.soundEnabled ? AppColors.lime : AppColors.textMuted,
                          ),
                          title: const Text('Arena Sound Effects'),
                          subtitle: const Text('Rep tones, countdowns, and claim audio'),
                          activeThumbColor: AppColors.lime,
                          value: audio.soundEnabled,
                          onChanged: (bool val) {
                            setState(() => audio.setSoundEnabled(val));
                            audio.tap();
                          },
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        SwitchListTile(
                          secondary: Icon(
                            Icons.vibration_rounded,
                            color: audio.hapticsEnabled ? AppColors.gold : AppColors.textMuted,
                          ),
                          title: const Text('Haptic Feedback'),
                          subtitle: const Text('Tactile pulses on reps, milestones, and claims'),
                          activeThumbColor: AppColors.gold,
                          value: audio.hapticsEnabled,
                          onChanged: (bool val) {
                            setState(() => audio.setHapticsEnabled(val));
                            if (val) {
                              audio.milestone();
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text('FIGHTER BIOMETRICS', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _nameController,
                    maxLength: 32,
                    decoration: const InputDecoration(labelText: 'Fighter Name', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: _ageController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Age', border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _heightController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Height (cm)', border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _weightController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Weight (kg)', border: OutlineInputBorder()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TactileButton(
                    label: 'SAVE BIOMETRICS',
                    isLoading: _saving,
                    onPressed: _saveBiometrics,
                  ),
                  const SizedBox(height: 28),
                  Text('ACCOUNT', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  Card(
                    child: Column(
                      children: <Widget>[
                        ListTile(
                          leading: const Icon(Icons.logout_rounded, color: AppColors.lime),
                          title: const Text('Log Out'),
                          subtitle: const Text('Leave the arena safely'),
                          onTap: _logout,
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        ListTile(
                          leading: const Icon(Icons.switch_account_rounded, color: AppColors.cyan),
                          title: const Text('Switch Account'),
                          subtitle: const Text('Sign in with a different Google account'),
                          onTap: _switchAccount,
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        ListTile(
                          leading: const Icon(Icons.delete_forever_rounded, color: AppColors.magenta),
                          title: const Text('Delete Account', style: TextStyle(color: AppColors.magenta)),
                          subtitle: const Text('Permanently remove profile and stats'),
                          onTap: _deleteAccount,
                        ),
                      ],
                    ),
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
