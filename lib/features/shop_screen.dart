import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../data/catalog.dart';
import '../data/models.dart';
import '../services/auth_service.dart';
import '../services/economy_service.dart';
import '../services/sound_haptic_service.dart';
import '../widgets/fighter_cosmetics.dart';
import '../widgets/tactile_button.dart';
import '../widgets/skeleton_list.dart';

class ShopScreen extends ConsumerStatefulWidget {
  const ShopScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  ConsumerState<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends ConsumerState<ShopScreen> {
  CosmeticCategory _category = CosmeticCategory.frame;
  String _filter = 'All';

  bool _isOwned(PlayerProfile p, CosmeticItem item) {
    if (item.price == 0 || item.id == item.category.starterId) return true;
    switch (item.category) {
      case CosmeticCategory.avatar:
        return item.id == 'challenger' ||
            item.id == 'rival' ||
            item.id == p.avatarKey ||
            p.ownedAvatars.contains(item.id);
      case CosmeticCategory.frame:
        return p.ownedFrames.contains(item.id);
      case CosmeticCategory.banner:
        return p.ownedBanners.contains(item.id);
      case CosmeticCategory.badge:
        return p.ownedBadges.contains(item.id);
      case CosmeticCategory.title:
        return p.ownedTitles.contains(item.id);
      case CosmeticCategory.emote:
        return p.ownedEmotes.contains(item.id);
      case CosmeticCategory.announcer:
        return p.ownedAnnouncers.contains(item.id);
    }
  }

  bool _isEquipped(PlayerProfile p, CosmeticItem item) {
    switch (item.category) {
      case CosmeticCategory.avatar:
        return p.avatarKey == item.id;
      case CosmeticCategory.frame:
        return p.equippedFrame == item.id;
      case CosmeticCategory.banner:
        return p.equippedBanner == item.id;
      case CosmeticCategory.badge:
        return p.equippedBadge == item.id;
      case CosmeticCategory.title:
        return p.equippedTitle == item.id;
      case CosmeticCategory.emote:
        return p.equippedEmote == item.id;
      case CosmeticCategory.announcer:
        return p.equippedAnnouncer == item.id;
    }
  }

  void _openItemSheet(BuildContext context, PlayerProfile profile, CosmeticItem item) {
    ref.read(soundHapticProvider).tap();
    final bool owned = _isOwned(profile, item);
    final bool equipped = _isEquipped(profile, item);
    final bool canAfford = profile.coins >= item.price;
    final Color accent = Color(item.accentHex);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (item.category == CosmeticCategory.banner && item.assetPath != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Image.asset(item.assetPath!, fit: BoxFit.cover),
                    ),
                  )
                else if (item.category == CosmeticCategory.frame)
                  Center(
                    child: FramedAvatar(
                      avatarKey: profile.avatarKey,
                      frameId: item.id,
                      photoUrl: profile.photoUrl,
                      displayName: profile.displayName,
                      size: 96,
                    ),
                  )
                else if (item.category == CosmeticCategory.badge && item.assetPath != null)
                  Center(
                    child: CosmeticBadgeIcon(badgeId: item.id, size: 96),
                  )
                else
                  Center(
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: accent, width: 2.5),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: item.assetPath != null
                          ? Image.asset(item.assetPath!, fit: BoxFit.cover)
                          : Icon(Icons.auto_awesome_rounded, color: accent, size: 44),
                    ),
                  ),
                const SizedBox(height: 16),
                Text(
                  item.name,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  '${item.rarity.toUpperCase()} · ${item.category.label.toUpperCase()}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: rarityColor(item.rarity),
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  item.description,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 18),
                if (!owned && !canAfford) ...<Widget>[
                  LinearProgressIndicator(
                    value: (profile.coins / (item.price == 0 ? 1 : item.price)).clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: AppColors.surfaceElevated,
                    valueColor: const AlwaysStoppedAnimation<Color>(AppColors.gold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Need ${AppConstants.formatCoins(item.price - profile.coins)} more coins',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 14),
                ],
                TactileButton(
                  label: equipped
                      ? 'EQUIPPED'
                      : (owned ? 'EQUIP' : 'BUY FOR ${AppConstants.formatCoins(item.price)}'),
                  backgroundColor: equipped
                      ? AppColors.surfaceElevated
                      : (owned || canAfford ? AppColors.lime : AppColors.surfaceElevated),
                  foregroundColor: equipped
                      ? AppColors.lime
                      : (owned || canAfford ? AppColors.obsidian : AppColors.textMuted),
                  onPressed: (equipped || (!owned && !canAfford))
                      ? null
                      : () async {
                          Navigator.of(sheetContext).pop();
                          try {
                            final bool purchased = await ref
                                .read(economyServiceProvider)
                                .buyOrEquipCosmetic(uid: profile.uid, item: item);
                            await ref.read(soundHapticProvider).purchaseSuccess(
                                  isLegendary: purchased && item.rarity == 'Legend',
                                );
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  purchased
                                      ? 'Purchased & equipped ${item.name}!'
                                      : 'Equipped ${item.name}!',
                                ),
                              ),
                            );
                          } on Object catch (e) {
                            await ref.read(soundHapticProvider).error();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(e.toString().replaceFirst('Bad state: ', ''))),
                            );
                          }
                        },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, PlayerProfile? profile) {
    if (profile == null) {
      return const SkeletonList();
    }

    final List<CosmeticItem> items = kCosmeticCatalog.where((CosmeticItem item) {
      if (item.category != _category) return false;
      if (_filter == 'Owned') return _isOwned(profile, item);
      if (_filter == 'Affordable') {
        return !_isOwned(profile, item) && profile.coins >= item.price;
      }
      if (_filter == 'Rare+') {
        return item.rarity == 'Rare' || item.rarity == 'Epic' || item.rarity == 'Legend';
      }
      return true;
    }).toList();

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: FighterCallingCard(profile: profile),
        ),
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: CosmeticCategory.values.map((CosmeticCategory cat) {
              final bool selected = cat == _category;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text(cat.label),
                  selected: selected,
                  selectedColor: AppColors.lime,
                  backgroundColor: AppColors.surface,
                  labelStyle: TextStyle(
                    color: selected ? AppColors.obsidian : AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                  onSelected: (_) {
                    if (_category == cat) return;
                    ref.read(soundHapticProvider).selection();
                    setState(() => _category = cat);
                  },
                ),
              );
            }).toList(),
          ),
        ),
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: const <String>['All', 'Owned', 'Affordable', 'Rare+'].map((String f) {
              final bool selected = f == _filter;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FilterChip(
                  label: Text(f),
                  selected: selected,
                  onSelected: (_) {
                    if (_filter == f) return;
                    ref.read(soundHapticProvider).selection();
                    setState(() => _filter = f);
                  },
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.92,
            ),
            itemCount: items.length,
            itemBuilder: (_, int idx) {
              final CosmeticItem item = items[idx];
              final bool owned = _isOwned(profile, item);
              final bool equipped = _isEquipped(profile, item);
              final Color accent = Color(item.accentHex);
              return InkWell(
                onTap: () => _openItemSheet(context, profile, item),
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: equipped ? AppColors.lime : accent.withValues(alpha: 0.4),
                      width: equipped ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Align(
                        alignment: Alignment.topRight,
                        child: Text(
                          item.rarity.toUpperCase(),
                          style: TextStyle(
                            color: rarityColor(item.rarity),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (item.category == CosmeticCategory.banner && item.assetPath != null)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(
                                width: double.infinity,
                                child: Image.asset(item.assetPath!, fit: BoxFit.cover),
                              ),
                            ),
                          ),
                        )
                      else if (item.category == CosmeticCategory.frame)
                        FramedAvatar(
                          avatarKey: profile.avatarKey,
                          frameId: item.id,
                          photoUrl: profile.photoUrl,
                          displayName: profile.displayName,
                          size: 68,
                        )
                      else if (item.category == CosmeticCategory.badge && item.assetPath != null)
                        CosmeticBadgeIcon(badgeId: item.id, size: 68)
                      else if (item.assetPath != null)
                        Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: equipped ? AppColors.lime : accent,
                              width: equipped ? 2.5 : 1.5,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Image.asset(item.assetPath!, fit: BoxFit.cover),
                        )
                      else
                        CircleAvatar(
                          radius: 26,
                          backgroundColor: accent.withValues(alpha: 0.16),
                          child: Icon(
                            equipped ? Icons.check_circle_rounded : Icons.auto_awesome_rounded,
                            color: equipped ? AppColors.lime : accent,
                            size: 28,
                          ),
                        ),
                      Column(
                        children: <Widget>[
                          Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            equipped
                                ? 'EQUIPPED'
                                : (owned ? 'OWNED' : AppConstants.formatCoins(item.price)),
                            style: TextStyle(
                              color: equipped
                                  ? AppColors.lime
                                  : (owned ? AppColors.cyan : AppColors.gold),
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final PlayerProfile? profile = ref.watch(playerProfileProvider).valueOrNull;
    final Widget body = _buildBody(context, profile);

    if (widget.embedded) {
      return body;
    }

    return Scaffold(
      backgroundColor: AppColors.obsidian,
      appBar: AppBar(
        title: const Text('ARENA SHOP'),
        actions: <Widget>[
          if (profile != null)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(
                  '${AppConstants.formatCoins(profile.coins)} COINS',
                  style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w800),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(child: body),
    );
  }
}
