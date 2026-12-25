import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../data/models.dart';
import '../services/auth_service.dart';
import '../services/social_service.dart';
import '../services/sound_haptic_service.dart';
import '../widgets/fighter_cosmetics.dart';

class FriendsScreen extends ConsumerStatefulWidget {
  const FriendsScreen({super.key});

  @override
  ConsumerState<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends ConsumerState<FriendsScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<PlayerProfile> _results = const <PlayerProfile>[];
  bool _searching = false;
  String? _busyId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _runSearch(PlayerProfile me) async {
    ref.read(soundHapticProvider).tap();
    setState(() => _searching = true);
    try {
      final List<PlayerProfile> list = await ref
          .read(socialServiceProvider)
          .searchPlayersByName(query: _searchController.text, myUid: me.uid);
      if (!mounted) return;
      setState(() => _results = list);
    } on Object catch (e) {
      await ref.read(soundHapticProvider).error();
      _snack(e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _sendRequest(PlayerProfile me, PlayerProfile target) async {
    ref.read(soundHapticProvider).tap();
    setState(() => _busyId = target.uid);
    try {
      await ref.read(socialServiceProvider).sendFriendRequest(me: me, target: target);
      await ref.read(soundHapticProvider).rewardClaimed();
      _snack('Friend request sent to ${target.displayName}!');
    } on Object catch (e) {
      await ref.read(soundHapticProvider).error();
      _snack(e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _respond(String requestId, bool accept) async {
    ref.read(soundHapticProvider).tap();
    setState(() => _busyId = requestId);
    try {
      await ref.read(socialServiceProvider).respondToRequest(
            requestId: requestId,
            accept: accept,
          );
      if (accept) {
        await ref.read(soundHapticProvider).rewardClaimed();
      }
      _snack(accept ? 'Friend added!' : 'Request declined.');
    } on Object catch (e) {
      await ref.read(soundHapticProvider).error();
      _snack(e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _remove(String requestId) async {
    ref.read(soundHapticProvider).tap();
    setState(() => _busyId = requestId);
    try {
      await ref.read(socialServiceProvider).removeFriendRecord(requestId);
      _snack('Removed from list.');
    } on Object catch (e) {
      await ref.read(soundHapticProvider).error();
      _snack(e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: AppColors.surfaceElevated),
    );
  }

  @override
  Widget build(BuildContext context) {
    final PlayerProfile? me = ref.watch(playerProfileProvider).valueOrNull;
    if (me == null) {
      return const Scaffold(
        backgroundColor: AppColors.obsidian,
        body: Center(child: CircularProgressIndicator(color: AppColors.lime)),
      );
    }

    final AsyncValue<List<FriendRequestRecord>> reqAsync =
        ref.watch(friendsStreamProvider(me.uid));
    final List<FriendRequestRecord> allRecords =
        reqAsync.valueOrNull ?? const <FriendRequestRecord>[];
    final List<FriendRequestRecord> incoming = allRecords
        .where((FriendRequestRecord r) => r.status == 'pending' && r.toUid == me.uid)
        .toList(growable: false);
    final List<FriendRequestRecord> accepted = allRecords
        .where((FriendRequestRecord r) => r.status == 'accepted')
        .toList(growable: false);
    final Set<String> connectedUids = allRecords
        .where((FriendRequestRecord r) => r.status == 'pending' || r.status == 'accepted')
        .map((FriendRequestRecord r) => r.peerUid(me.uid))
        .toSet();

    return Scaffold(
      backgroundColor: AppColors.obsidian,
      appBar: AppBar(title: const Text('FRIENDS')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _runSearch(me),
                    decoration: InputDecoration(
                      hintText: 'Search athlete name...',
                      filled: true,
                      fillColor: AppColors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 52,
                  child: FilledButton(
                    onPressed: _searching ? null : () => _runSearch(me),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.lime,
                      foregroundColor: AppColors.obsidian,
                    ),
                    child: _searching
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('FIND', style: TextStyle(fontWeight: FontWeight.w900)),
                  ),
                ),
              ],
            ),
            if (_results.isNotEmpty) ...<Widget>[
              const SizedBox(height: 18),
              const Text(
                'SEARCH RESULTS',
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              ..._results.map((PlayerProfile p) {
                final bool already = connectedUids.contains(p.uid);
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: <Widget>[
                      FramedAvatar(
                        avatarKey: p.avatarKey,
                        frameId: p.equippedFrame,
                        photoUrl: p.photoUrl,
                        displayName: p.displayName,
                        size: 44,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Flexible(
                                  child: Text(
                                    p.displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                if (p.equippedBadge != 'none') ...<Widget>[
                                  const SizedBox(width: 6),
                                  CosmeticBadgeIcon(badgeId: p.equippedBadge, size: 18),
                                ],
                              ],
                            ),
                            Text(
                              '${p.rankTier} · ${p.wins}W',
                              style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      FilledButton(
                        onPressed: (already || _busyId == p.uid) ? null : () => _sendRequest(me, p),
                        style: FilledButton.styleFrom(
                          backgroundColor: already ? AppColors.surfaceElevated : AppColors.lime,
                          foregroundColor: already ? AppColors.textMuted : AppColors.obsidian,
                        ),
                        child: Text(already ? 'SENT' : 'ADD'),
                      ),
                    ],
                  ),
                );
              }),
            ],
            if (incoming.isNotEmpty) ...<Widget>[
              const SizedBox(height: 20),
              Text(
                'REQUESTS (${incoming.length})',
                style: const TextStyle(
                  color: AppColors.cyan,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              ...incoming.map((FriendRequestRecord r) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.cyan.withValues(alpha: 0.45)),
                  ),
                  child: Row(
                    children: <Widget>[
                      FramedAvatar(
                        avatarKey: r.fromAvatar,
                        frameId: r.fromFrame,
                        displayName: r.fromName,
                        size: 44,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              r.fromName,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '${r.fromRank} · ${r.fromWins}W',
                              style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: _busyId == r.id ? null : () => _respond(r.id, true),
                        icon: const Icon(Icons.check_circle_rounded, color: AppColors.lime),
                      ),
                      IconButton(
                        onPressed: _busyId == r.id ? null : () => _respond(r.id, false),
                        icon: const Icon(Icons.cancel_rounded, color: AppColors.magenta),
                      ),
                    ],
                  ),
                );
              }),
            ],
            const SizedBox(height: 20),
            Text(
              'YOUR FRIENDS (${accepted.length})',
              style: const TextStyle(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w800,
                fontSize: 12,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 8),
            if (accepted.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Text(
                  'Search athletes above to add friends and compete.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              )
            else
              ...accepted.map((FriendRequestRecord r) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: <Widget>[
                      FramedAvatar(
                        avatarKey: r.peerAvatar(me.uid),
                        frameId: r.peerFrame(me.uid),
                        displayName: r.peerName(me.uid),
                        size: 44,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              r.peerName(me.uid),
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '${r.peerRank(me.uid)} · ${r.peerWins(me.uid)}W',
                              style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove friend',
                        onPressed: _busyId == r.id ? null : () => _remove(r.id),
                        icon: const Icon(Icons.person_remove_rounded, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
