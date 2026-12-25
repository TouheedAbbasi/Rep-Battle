import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../data/models.dart';
import 'fighter_cosmetics.dart';

/// Persistent mobile top HUD showing framed avatar, equipped 3D badge, coin balance, and settings gear.
class HudBar extends StatelessWidget {
  const HudBar({
    super.key,
    required this.profile,
    required this.onProfileTap,
    required this.onShopTap,
    required this.onSettingsTap,
  });

  final PlayerProfile profile;
  final VoidCallback onProfileTap;
  final VoidCallback onShopTap;
  final VoidCallback onSettingsTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: <Widget>[
          Expanded(
            child: InkWell(
              onTap: onProfileTap,
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: <Widget>[
                    FramedAvatar(
                      avatarKey: profile.avatarKey,
                      frameId: profile.equippedFrame,
                      photoUrl: profile.photoUrl,
                      displayName: profile.displayName,
                      size: 44,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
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
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                              if (profile.equippedBadge != 'none') ...<Widget>[
                                const SizedBox(width: 6),
                                CosmeticBadgeIcon(badgeId: profile.equippedBadge, size: 18),
                              ],
                            ],
                          ),
                          Text(
                            'LVL ${profile.level} · ${profile.rankTier}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          InkWell(
            onTap: onShopTap,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(Icons.monetization_on_rounded, color: AppColors.gold, size: 18),
                  const SizedBox(width: 6),
                  Text(
                    AppColors.formatCoins(profile.coins),
                    style: const TextStyle(
                      color: AppColors.gold,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.add_circle_rounded, color: AppColors.lime, size: 16),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            onPressed: onSettingsTap,
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_rounded, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
