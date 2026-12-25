import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../data/catalog.dart';
import '../data/models.dart';
import '../data/progression.dart';
import '../services/auth_service.dart';
import '../services/economy_service.dart';
import '../services/match_service.dart';
import '../services/sound_haptic_service.dart';
import '../widgets/fighter_cosmetics.dart';
import '../widgets/hud_bar.dart';
import '../widgets/tactile_button.dart';
import 'friends_screen.dart';
import 'leaderboard_screen.dart';
import 'login_screen.dart';
import 'lucky_spin_screen.dart';
import 'match_history_screen.dart';
import 'match_lobby_screen.dart';
import 'missions_trophy_screen.dart';
import 'profile_settings_screen.dart';
import 'shop_screen.dart';
import 'story_map_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final PageController _pageController = PageController(viewportFraction: 0.88);
  int _tabIndex = 0;
  int _selectedArenaIndex = 0;
  DuelFormat _selectedFormat = DuelFormat.pushup60;
  bool _busy = false;
  bool _dismissedQuickGuide = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _selectTab(int nextIndex) {
    if (_tabIndex == nextIndex) return;
    ref.read(soundHapticProvider).selection();
    setState(() => _tabIndex = nextIndex);
  }

  Future<void> _startMatch(PlayerProfile profile, {required String mode}) async {
    final ArenaTable arena = kArenaTables[_selectedArenaIndex];
    if (profile.coins < arena.stake) {
      await ref.read(soundHapticProvider).error();
      _showSnack('Need ${AppConstants.formatCoins(arena.stake)} coins for ${arena.name}.');
      return;
    }
    ref.read(soundHapticProvider).tap();
    setState(() => _busy = true);
    try {
      final MatchService matchService = ref.read(matchServiceProvider);
      final String matchId = mode == 'random'
          ? await matchService.findOrCreateRandomMatch(
              player: profile,
              format: _selectedFormat,
              stake: arena.stake,
            )
          : await matchService.createMatchRoom(
              player: profile,
              mode: mode,
              format: _selectedFormat,
              stake: arena.stake,
            );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MatchLobbyScreen(matchId: matchId, myUid: profile.uid),
        ),
      );
    } on Object catch (e) {
      await ref.read(soundHapticProvider).error();
      _showSnack(e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _joinByCode(PlayerProfile profile) async {
    ref.read(soundHapticProvider).tap();
    final TextEditingController codeController = TextEditingController();
    final String? code = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Join Friend Room'),
          content: TextField(
            controller: codeController,
            textCapitalization: TextCapitalization.characters,
            maxLength: 6,
            decoration: const InputDecoration(
              hintText: '6-CHAR CODE',
              border: OutlineInputBorder(),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('CANCEL'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(codeController.text),
              child: const Text('JOIN'),
            ),
          ],
        );
      },
    );
    codeController.dispose();
    if (code == null || code.trim().length != 6) return;

    setState(() => _busy = true);
    try {
      final String matchId = await ref.read(matchServiceProvider).joinMatchByCode(
            player: profile,
            roomCode: code,
          );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MatchLobbyScreen(matchId: matchId, myUid: profile.uid),
        ),
      );
    } on Object catch (e) {
      await ref.read(soundHapticProvider).error();
      _showSnack(e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _claimDaily(PlayerProfile profile) async {
    if (_busy) return;
    ref.read(soundHapticProvider).tap();
    setState(() => _busy = true);
    try {
      final int reward = await ref.read(economyServiceProvider).claimDailyBonus(profile.uid);
      await ref.read(soundHapticProvider).rewardClaimed();
      _showSnack('Daily bonus claimed: +${AppConstants.formatCoins(reward)} coins!');
    } on Object catch (e) {
      await ref.read(soundHapticProvider).error();
      _showSnack(e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _claimRefill(PlayerProfile profile) async {
    ref.read(soundHapticProvider).tap();
    try {
      final int reward = await ref.read(economyServiceProvider).claimEmergencyRefill(profile.uid);
      await ref.read(soundHapticProvider).rewardClaimed();
      _showSnack('Emergency refill: +$reward coins!');
    } on Object catch (e) {
      await ref.read(soundHapticProvider).error();
      _showSnack(e.toString().replaceFirst('Bad state: ', ''));
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.surfaceElevated),
    );
  }

  Widget _buildPlayTab(PlayerProfile profile) {
    final DateTime? lastClaim = profile.lastDailyClaimAt?.toDate();
    final Duration? elapsed = lastClaim == null ? null : DateTime.now().difference(lastClaim);
    const Duration dailyCooldown = Duration(
      hours: AppConstants.dailyBonusCooldownHours,
      minutes: 1,
    );
    final bool dailyReady = elapsed == null || elapsed >= dailyCooldown;
    final Duration dailyLeft = dailyReady ? Duration.zero : dailyCooldown - elapsed;

    final int claimableMissions = countClaimableMissions(profile);
    final int claimableTrophies = countClaimableTrophies(profile);
    final int missionsDone = kDailyMissions
        .where((DailyMissionDef m) => isMissionClaimedToday(profile, m.id))
        .length;
    final int trophies = profile.wins * kTrophiesPerWin;
    final bool showQuickGuide = profile.wins == 0 && profile.storyLevel == 0 && !_dismissedQuickGuide;

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: 8),
          SizedBox(
            height: 192,
            child: PageView.builder(
              controller: _pageController,
              itemCount: kArenaTables.length,
              onPageChanged: (int idx) {
                ref.read(soundHapticProvider).selection();
                setState(() => _selectedArenaIndex = idx);
              },
              itemBuilder: (_, int idx) {
                final ArenaTable table = kArenaTables[idx];
                final Color accent = Color(table.accentHex);
                final bool selected = idx == _selectedArenaIndex;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: selected ? accent : AppColors.border,
                      width: selected ? 2.2 : 1,
                    ),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[
                        accent.withValues(alpha: 0.18),
                        AppColors.surface,
                      ],
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Text(
                            table.tier.toUpperCase(),
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.4,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            'POT ${AppConstants.formatCoins(table.pot)}',
                            style: const TextStyle(
                              color: AppColors.gold,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        table.name,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      Row(
                        children: <Widget>[
                          const Icon(Icons.monetization_on_rounded, color: AppColors.gold, size: 18),
                          const SizedBox(width: 6),
                          Text(
                            'Entry ${AppConstants.formatCoins(table.stake)}',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: DuelFormat.values.map((DuelFormat fmt) {
                final bool active = fmt == _selectedFormat;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(fmt.shortLabel),
                    selected: active,
                    selectedColor: AppColors.lime,
                    backgroundColor: AppColors.surface,
                    labelStyle: TextStyle(
                      color: active ? AppColors.obsidian : AppColors.textSecondary,
                      fontWeight: FontWeight.w800,
                    ),
                    onSelected: (_) {
                      if (_selectedFormat == fmt) return;
                      ref.read(soundHapticProvider).selection();
                      setState(() => _selectedFormat = fmt);
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          if (showQuickGuide) ...<Widget>[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                decoration: BoxDecoration(
                  color: AppColors.cyan.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.cyan.withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.camera_front_rounded, color: AppColors.cyan, size: 28),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'QUICK CAMERA SETUP',
                            style: TextStyle(
                              color: AppColors.cyan,
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                              letterSpacing: 1,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Prop phone 1.5–2m back in front light and hit 90° elbow bend on every push-up.',
                            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Dismiss guide',
                      onPressed: () {
                        ref.read(soundHapticProvider).tap();
                        setState(() => _dismissedQuickGuide = true);
                      },
                      icon: const Icon(Icons.close_rounded, color: AppColors.textMuted, size: 18),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TactileButton(
              label: 'PLAY 1v1 DUEL',
              icon: Icons.sports_mma_rounded,
              minHeight: 58,
              isLoading: _busy,
              onPressed: () => _startMatch(profile, mode: 'random'),
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: TactileButton(
                    label: 'HOST FRIEND',
                    backgroundColor: AppColors.surfaceElevated,
                    foregroundColor: AppColors.textPrimary,
                    onPressed: _busy ? null : () => _startMatch(profile, mode: 'friend'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TactileButton(
                    label: 'JOIN CODE',
                    backgroundColor: AppColors.surfaceElevated,
                    foregroundColor: AppColors.cyan,
                    onPressed: _busy ? null : () => _joinByCode(profile),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'REWARDS & QUESTS',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w800,
                fontSize: 12,
                letterSpacing: 1.2,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _RewardTile(
                    icon: Icons.card_giftcard_rounded,
                    title: 'Daily Bonus',
                    subtitle: dailyReady
                        ? 'Ready now'
                        : '${dailyLeft.inHours}h ${(dailyLeft.inMinutes % 60)}m',
                    accent: dailyReady ? AppColors.lime : AppColors.textMuted,
                    showBadge: dailyReady,
                    onTap: (_busy || !dailyReady) ? null : () => _claimDaily(profile),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _RewardTile(
                    icon: Icons.casino_rounded,
                    title: 'Lucky Spin',
                    subtitle: 'Up to 100K',
                    accent: AppColors.gold,
                    onTap: _openLuckySpin,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _RewardTile(
                    icon: Icons.checklist_rounded,
                    title: 'Missions ($missionsDone/3)',
                    subtitle: claimableMissions > 0 ? '$claimableMissions ready!' : '24h UTC objectives',
                    accent: AppColors.cyan,
                    showBadge: claimableMissions > 0,
                    onTap: () => _openMissionsTrophy(initialTab: 0),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _RewardTile(
                    icon: Icons.emoji_events_rounded,
                    title: 'Trophy Road',
                    subtitle: claimableTrophies > 0 ? '$claimableTrophies chest ready!' : '$trophies 🏆',
                    accent: AppColors.gold,
                    showBadge: claimableTrophies > 0,
                    onTap: () => _openMissionsTrophy(initialTab: 1),
                  ),
                ),
              ],
            ),
          ),
          if (profile.coins < AppConstants.emergencyRefillThreshold) ...<Widget>[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: OutlinedButton.icon(
                onPressed: () => _claimRefill(profile),
                icon: const Icon(Icons.local_gas_station_rounded, color: AppColors.lime),
                label: const Text('Claim +250 Emergency Coins'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRankTab() {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'GLOBAL RANKINGS',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _openFriends,
                icon: const Icon(Icons.group_add_rounded, color: AppColors.cyan, size: 18),
                label: const Text(
                  'SQUAD & FRIENDS',
                  style: TextStyle(color: AppColors.cyan, fontWeight: FontWeight.w800, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        const Expanded(child: LeaderboardScreen(embedded: true)),
      ],
    );
  }

  Widget _buildProfileTab(PlayerProfile profile) {
    final int claimableMissions = countClaimableMissions(profile);
    final int claimableTrophies = countClaimableTrophies(profile);
    final int missionsDone = kDailyMissions
        .where((DailyMissionDef m) => isMissionClaimedToday(profile, m.id))
        .length;
    final int trophies = profile.wins * kTrophiesPerWin;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          FighterCallingCard(
            profile: profile,
            onTapShop: () => _selectTab(2),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: <Widget>[
                _ProfileMenuTile(
                  icon: Icons.checklist_rounded,
                  accent: AppColors.cyan,
                  title: 'Daily Missions',
                  subtitle: '$missionsDone/3 claimed today',
                  badgeCount: claimableMissions,
                  onTap: () => _openMissionsTrophy(initialTab: 0),
                ),
                const Divider(height: 1, color: AppColors.border),
                _ProfileMenuTile(
                  icon: Icons.emoji_events_rounded,
                  accent: AppColors.gold,
                  title: kSeasonLabel,
                  subtitle: '$trophies 🏆 · ${profile.wins} 1v1 Wins',
                  badgeCount: claimableTrophies,
                  onTap: () => _openMissionsTrophy(initialTab: 1),
                ),
                const Divider(height: 1, color: AppColors.border),
                _ProfileMenuTile(
                  icon: Icons.history_rounded,
                  accent: AppColors.lime,
                  title: 'Match History',
                  subtitle: '${profile.wins}W · ${profile.losses}L · ${profile.ties}T',
                  onTap: _openMatchHistory,
                ),
                const Divider(height: 1, color: AppColors.border),
                _ProfileMenuTile(
                  icon: Icons.group_add_rounded,
                  accent: AppColors.cyan,
                  title: 'Friends & Squad',
                  subtitle: 'Add fighters & send room invites',
                  onTap: _openFriends,
                ),
                const Divider(height: 1, color: AppColors.border),
                _ProfileMenuTile(
                  icon: Icons.casino_rounded,
                  accent: AppColors.gold,
                  title: 'Daily Lucky Spin',
                  subtitle: 'Spin every 20h for up to 100K coins',
                  onTap: _openLuckySpin,
                ),
                const Divider(height: 1, color: AppColors.border),
                _ProfileMenuTile(
                  icon: Icons.tune_rounded,
                  accent: AppColors.magenta,
                  title: 'Settings, Haptics & Biometrics',
                  subtitle: 'Audio, tactile feedback, fighter name & account',
                  onTap: () => _openSettings(profile),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<PlayerProfile?> profileAsync = ref.watch(playerProfileProvider);

    return profileAsync.when(
      loading: () => const Scaffold(
        backgroundColor: AppColors.obsidian,
        body: Center(child: CircularProgressIndicator(color: AppColors.lime)),
      ),
      error: (_, _) => Scaffold(
        backgroundColor: AppColors.obsidian,
        body: Center(
          child: TactileButton(
            label: 'SIGN IN AGAIN',
            onPressed: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
              );
            },
          ),
        ),
      ),
      data: (PlayerProfile? profile) {
        if (profile == null) {
          return Scaffold(
            backgroundColor: AppColors.obsidian,
            body: Center(
              child: TactileButton(
                label: 'RETURN TO LOGIN',
                onPressed: () {
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
                  );
                },
              ),
            ),
          );
        }

        final int questAlerts = countClaimableMissions(profile) + countClaimableTrophies(profile);

        return Scaffold(
          backgroundColor: AppColors.obsidian,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  children: <Widget>[
                    HudBar(
                      profile: profile,
                      onProfileTap: () => _selectTab(4),
                      onShopTap: () => _selectTab(2),
                      onSettingsTap: () => _openSettings(profile),
                    ),
                    Expanded(
                      child: IndexedStack(
                        index: _tabIndex,
                        children: <Widget>[
                          _buildPlayTab(profile),
                          const StoryMapScreen(embedded: true),
                          const ShopScreen(embedded: true),
                          _buildRankTab(),
                          _buildProfileTab(profile),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tabIndex,
            backgroundColor: AppColors.surface,
            indicatorColor: AppColors.lime.withValues(alpha: 0.18),
            onDestinationSelected: _selectTab,
            destinations: <NavigationDestination>[
              const NavigationDestination(
                icon: Icon(Icons.sports_mma_outlined),
                selectedIcon: Icon(Icons.sports_mma_rounded, color: AppColors.lime),
                label: 'Play',
              ),
              const NavigationDestination(
                icon: Icon(Icons.map_outlined),
                selectedIcon: Icon(Icons.map_rounded, color: AppColors.lime),
                label: 'Story',
              ),
              const NavigationDestination(
                icon: Icon(Icons.storefront_outlined),
                selectedIcon: Icon(Icons.storefront_rounded, color: AppColors.lime),
                label: 'Shop',
              ),
              const NavigationDestination(
                icon: Icon(Icons.leaderboard_outlined),
                selectedIcon: Icon(Icons.leaderboard_rounded, color: AppColors.lime),
                label: 'Rank',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: questAlerts > 0,
                  backgroundColor: AppColors.magenta,
                  label: Text('$questAlerts'),
                  child: const Icon(Icons.person_outline_rounded),
                ),
                selectedIcon: Badge(
                  isLabelVisible: questAlerts > 0,
                  backgroundColor: AppColors.magenta,
                  label: Text('$questAlerts'),
                  child: const Icon(Icons.person_rounded, color: AppColors.lime),
                ),
                label: 'Profile',
              ),
            ],
          ),
        );
      },
    );
  }

  void _openLuckySpin() {
    ref.read(soundHapticProvider).tap();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const LuckySpinScreen()));
  }

  void _openMissionsTrophy({int initialTab = 0}) {
    ref.read(soundHapticProvider).tap();
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => MissionsTrophyScreen(initialTab: initialTab)),
    );
  }

  void _openMatchHistory() {
    ref.read(soundHapticProvider).tap();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MatchHistoryScreen()));
  }

  void _openFriends() {
    ref.read(soundHapticProvider).tap();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const FriendsScreen()));
  }

  void _openSettings(PlayerProfile profile) {
    ref.read(soundHapticProvider).tap();
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ProfileSettingsScreen(profile: profile)),
    );
  }
}

class _RewardTile extends StatelessWidget {
  const _RewardTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    this.showBadge = false,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final bool showBadge;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: showBadge ? accent : AppColors.border,
            width: showBadge ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: <Widget>[
            Badge(
              isLabelVisible: showBadge,
              backgroundColor: AppColors.magenta,
              smallSize: 8,
              child: CircleAvatar(
                radius: 18,
                backgroundColor: accent.withValues(alpha: 0.16),
                child: Icon(icon, color: accent, size: 19),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: showBadge ? accent : AppColors.textMuted,
                      fontWeight: showBadge ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileMenuTile extends StatelessWidget {
  const _ProfileMenuTile({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    this.badgeCount = 0,
    required this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final int badgeCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: accent.withValues(alpha: 0.16),
        child: Icon(icon, color: accent, size: 20),
      ),
      title: Text(
        title,
        style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800, fontSize: 14),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (badgeCount > 0)
            Container(
              margin: const EdgeInsets.only(right: 6),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.magenta,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$badgeCount',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 11),
              ),
            ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        ],
      ),
      onTap: onTap,
    );
  }
}
