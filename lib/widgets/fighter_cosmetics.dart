import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../data/catalog.dart';
import '../data/models.dart';

CosmeticItem? resolveCosmeticItem(CosmeticCategory category, String? id) {
  if (id == null || id.isEmpty) return null;
  for (final CosmeticItem item in kCosmeticCatalog) {
    if (item.category == category && item.id == id) {
      return item;
    }
  }
  return null;
}

/// Renders a fighter's equipped 3D esports badge crest with glowing border accent.
class CosmeticBadgeIcon extends StatelessWidget {
  const CosmeticBadgeIcon({
    super.key,
    required this.badgeId,
    this.size = 28,
  });

  final String? badgeId;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (badgeId == null || badgeId!.isEmpty || badgeId == 'none') {
      return const SizedBox.shrink();
    }
    final CosmeticItem? item = resolveCosmeticItem(CosmeticCategory.badge, badgeId);
    if (item == null || item.assetPath == null) {
      return const SizedBox.shrink();
    }
    final Color accent = Color(item.accentHex);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.obsidian,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: accent.withValues(alpha: 0.7), width: 1.3),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: accent.withValues(alpha: 0.35),
            blurRadius: 8,
            spreadRadius: 0.5,
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        item.assetPath!,
        fit: BoxFit.cover,
      ),
    );
  }
}

/// Renders a fighter avatar with their equipped 3D frame accent & level/rank glow.
class FramedAvatar extends StatelessWidget {
  const FramedAvatar({
    super.key,
    required this.avatarKey,
    this.frameId = 'default',
    this.photoUrl = '',
    this.displayName = 'R',
    this.size = 56,
  });

  final String avatarKey;
  final String frameId;
  final String photoUrl;
  final String displayName;
  final double size;

  @override
  Widget build(BuildContext context) {
    final CosmeticItem? avatarItem = resolveCosmeticItem(CosmeticCategory.avatar, avatarKey) ??
        resolveCosmeticItem(CosmeticCategory.avatar, 'challenger');
    final CosmeticItem? frameItem = resolveCosmeticItem(CosmeticCategory.frame, frameId);
    final Color frameAccent = Color(frameItem?.accentHex ?? 0xFFCCFF00);
    final String initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'R';

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size >= 56 ? 3 : 2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            frameAccent,
            frameAccent.withValues(alpha: 0.35),
            AppColors.obsidian,
          ],
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: frameAccent.withValues(alpha: 0.38),
            blurRadius: size >= 56 ? 14 : 8,
          ),
        ],
      ),
      child: ClipOval(
        child: Container(
          color: AppColors.surfaceElevated,
          child: avatarItem?.assetPath != null
              ? Image.asset(avatarItem!.assetPath!, fit: BoxFit.cover)
              : (photoUrl.isNotEmpty
                  ? Image.network(
                      photoUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Center(
                        child: Text(
                          initial,
                          style: TextStyle(
                            color: AppColors.lime,
                            fontWeight: FontWeight.w900,
                            fontSize: size * 0.36,
                          ),
                        ),
                      ),
                    )
                  : Center(
                      child: Text(
                        initial,
                        style: TextStyle(
                          color: AppColors.lime,
                          fontWeight: FontWeight.w900,
                          fontSize: size * 0.36,
                        ),
                      ),
                    )),
        ),
      ),
    );
  }
}

/// Full fighter Calling Card displaying equipped Banner, Framed Avatar, 3D Badge, and Title.
class FighterCallingCard extends StatelessWidget {
  const FighterCallingCard({
    super.key,
    required this.profile,
    this.onTapShop,
  });

  final PlayerProfile profile;
  final VoidCallback? onTapShop;

  @override
  Widget build(BuildContext context) {
    final CosmeticItem? banner = resolveCosmeticItem(CosmeticCategory.banner, profile.equippedBanner);
    final CosmeticItem? titleItem = resolveCosmeticItem(CosmeticCategory.title, profile.equippedTitle);
    final Color bannerAccent = Color(banner?.accentHex ?? 0xFFCCFF00);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: bannerAccent.withValues(alpha: 0.45)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: <Widget>[
          if (banner?.assetPath != null)
            Positioned.fill(
              child: Opacity(
                opacity: 0.34,
                child: Image.asset(banner!.assetPath!, fit: BoxFit.cover),
              ),
            ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    AppColors.obsidian.withValues(alpha: 0.35),
                    AppColors.obsidian.withValues(alpha: 0.9),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    FramedAvatar(
                      avatarKey: profile.avatarKey,
                      frameId: profile.equippedFrame,
                      photoUrl: profile.photoUrl,
                      displayName: profile.displayName,
                      size: 64,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Flexible(
                                child: Text(
                                  profile.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 18,
                                  ),
                                ),
                              ),
                              if (profile.equippedBadge != 'none') ...<Widget>[
                                const SizedBox(width: 8),
                                CosmeticBadgeIcon(badgeId: profile.equippedBadge, size: 28),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            titleItem != null && titleItem.id != 'none'
                                ? '${titleItem.name.toUpperCase()} · LVL ${profile.level} ${profile.rankTier.toUpperCase()}'
                                : 'LVL ${profile.level} · ${profile.rankTier.toUpperCase()}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: titleItem != null && titleItem.id != 'none'
                                  ? Color(titleItem.accentHex)
                                  : AppColors.lime,
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: profile.levelProgress.clamp(0.05, 1.0),
                              minHeight: 5,
                              backgroundColor: AppColors.surfaceElevated,
                              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.lime),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    _StatCell(label: 'WINS', value: '${profile.wins}', color: AppColors.lime),
                    _StatCell(label: 'STREAK', value: '${profile.winStreak}', color: AppColors.gold),
                    _StatCell(label: 'REPS', value: '${profile.totalPushups}', color: AppColors.cyan),
                    if (onTapShop != null)
                      TextButton.icon(
                        onPressed: onTapShop,
                        icon: const Icon(Icons.auto_awesome_rounded, size: 15, color: AppColors.lime),
                        label: const Text(
                          'CUSTOMIZE',
                          style: TextStyle(color: AppColors.lime, fontWeight: FontWeight.w800, fontSize: 11),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 10, fontWeight: FontWeight.w700),
          ),
          Text(
            value,
            style: TextStyle(color: color, fontSize: 15, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }
}
