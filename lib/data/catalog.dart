enum CosmeticCategory {
  avatar('ownedAvatars', 'avatarKey', 'challenger'),
  frame('ownedFrames', 'equippedFrame', 'default'),
  banner('ownedBanners', 'equippedBanner', 'default'),
  badge('ownedBadges', 'equippedBadge', 'none'),
  title('ownedTitles', 'equippedTitle', 'none'),
  emote('ownedEmotes', 'equippedEmote', 'none'),
  announcer('ownedAnnouncers', 'equippedAnnouncer', 'default');

  const CosmeticCategory(this.ownedField, this.equippedField, this.starterId);

  final String ownedField;
  final String equippedField;
  final String starterId;

  String get label => name[0].toUpperCase() + name.substring(1);
}

class CosmeticItem {
  const CosmeticItem({
    required this.id,
    required this.category,
    required this.name,
    required this.description,
    required this.price,
    required this.rarity,
    required this.accentHex,
    this.assetPath,
  });

  final String id;
  final CosmeticCategory category;
  final String name;
  final String description;
  final int price;
  final String rarity;
  final int accentHex;
  final String? assetPath;
}

/// Authoritative shop catalog synchronized with firestore.rules prices.
const List<CosmeticItem> kCosmeticCatalog = <CosmeticItem>[
  // Avatars (12 bundled photorealistic 3D portraits, prices match Web & firestore.rules)
  CosmeticItem(id: 'challenger', category: CosmeticCategory.avatar, name: 'Rookie Rep', description: 'Standard Challenger Avatar', price: 0, rarity: 'Starter', accentHex: 0xFFCCFF00, assetPath: 'assets/images/avatar_challenger.jpg'),
  CosmeticItem(id: 'rival', category: CosmeticCategory.avatar, name: 'Gym Bro', description: 'Hardcore Arena Rival', price: 0, rarity: 'Starter', accentHex: 0xFFFF2E93, assetPath: 'assets/images/avatar_rival.jpg'),
  CosmeticItem(id: 'hoodie_ghost', category: CosmeticCategory.avatar, name: 'Hoodie Ghost', description: 'Stealth Underground Fighter', price: 1000, rarity: 'Common', accentHex: 0xFF94A3B8, assetPath: 'assets/images/avatar_hoodie_ghost.jpg'),
  CosmeticItem(id: 'cyber_ninja', category: CosmeticCategory.avatar, name: 'Cyber Ninja', description: 'Futuristic Blade Master', price: 15000, rarity: 'Rare', accentHex: 0xFF22D3EE, assetPath: 'assets/images/avatar_cyber_ninja.jpg'),
  CosmeticItem(id: 'neon_samurai', category: CosmeticCategory.avatar, name: 'Neon Samurai', description: 'Electro Katana Warrior', price: 25000, rarity: 'Rare', accentHex: 0xFFCCFF00, assetPath: 'assets/images/avatar_neon_samurai.jpg'),
  CosmeticItem(id: 'flame_monk', category: CosmeticCategory.avatar, name: 'Flame Monk', description: 'Zen Fire Discipline', price: 60000, rarity: 'Rare', accentHex: 0xFFF97316, assetPath: 'assets/images/avatar_flame_monk.jpg'),
  CosmeticItem(id: 'shadow_boxer', category: CosmeticCategory.avatar, name: 'Shadow Boxer', description: 'Silent Ring Predator', price: 80000, rarity: 'Epic', accentHex: 0xFFA855F7, assetPath: 'assets/images/avatar_shadow_boxer.jpg'),
  CosmeticItem(id: 'iron_valkyrie', category: CosmeticCategory.avatar, name: 'Iron Valkyrie', description: 'Unyielding Shield Maiden', price: 120000, rarity: 'Epic', accentHex: 0xFFF43F5E, assetPath: 'assets/images/avatar_iron_valkyrie.jpg'),
  CosmeticItem(id: 'frost_queen', category: CosmeticCategory.avatar, name: 'Frost Queen', description: 'Glacial Sovereign', price: 200000, rarity: 'Epic', accentHex: 0xFF38BDF8, assetPath: 'assets/images/avatar_frost_queen.jpg'),
  CosmeticItem(id: 'mecha_titan', category: CosmeticCategory.avatar, name: 'Mecha Titan', description: 'Armored Combat Unit', price: 350000, rarity: 'Epic', accentHex: 0xFF38BDF8, assetPath: 'assets/images/avatar_mecha_titan.jpg'),
  CosmeticItem(id: 'golden_pharaoh', category: CosmeticCategory.avatar, name: 'Golden Pharaoh', description: 'Mythic Desert Monarch', price: 1000000, rarity: 'Legend', accentHex: 0xFFFACC15, assetPath: 'assets/images/avatar_golden_pharaoh.jpg'),
  CosmeticItem(id: 'void_reaper', category: CosmeticCategory.avatar, name: 'Void Reaper', description: 'End of All Timelines', price: 1500000, rarity: 'Legend', accentHex: 0xFFC084FC, assetPath: 'assets/images/avatar_void_reaper.jpg'),

  // Frames (with bundled photorealistic 3D overlays)
  CosmeticItem(id: 'default', category: CosmeticCategory.frame, name: 'Classic Volt', description: 'Standard Arena Ring', price: 0, rarity: 'Starter', accentHex: 0xFFCCFF00),
  CosmeticItem(id: 'cherry_blossom', category: CosmeticCategory.frame, name: 'Cherry Blossom', description: 'Spring Petal Glow', price: 800, rarity: 'Common', accentHex: 0xFFFB7185, assetPath: 'assets/images/frame_cherry_blossom.jpg'),
  CosmeticItem(id: 'emerald_pulse', category: CosmeticCategory.frame, name: 'Viper Pulse', description: 'Rotating Emerald Aura', price: 2500, rarity: 'Rare', accentHex: 0xFF10B981, assetPath: 'assets/images/frame_viper_pulse.jpg'),
  CosmeticItem(id: 'glitch_matrix', category: CosmeticCategory.frame, name: 'Glitch Matrix', description: 'Digital Distortion Ring', price: 12000, rarity: 'Rare', accentHex: 0xFF22D3EE, assetPath: 'assets/images/frame_glitch_matrix.jpg'),
  CosmeticItem(id: 'toxic_hazard', category: CosmeticCategory.frame, name: 'Toxic Hazard', description: 'Radioactive Bio Ring', price: 15000, rarity: 'Rare', accentHex: 0xFF84CC16, assetPath: 'assets/images/frame_toxic_hazard.jpg'),
  CosmeticItem(id: 'ice_crystal', category: CosmeticCategory.frame, name: 'Ice Crystal', description: 'Frozen Diamond Shard', price: 60000, rarity: 'Epic', accentHex: 0xFF38BDF8, assetPath: 'assets/images/frame_ice_crystal.jpg'),
  CosmeticItem(id: 'gold_crown', category: CosmeticCategory.frame, name: 'Royal Sovereign', description: 'Diamond Gold Halo', price: 100000, rarity: 'Rare', accentHex: 0xFFFACC15, assetPath: 'assets/images/frame_royal_sovereign.jpg'),
  CosmeticItem(id: 'aurora_borealis', category: CosmeticCategory.frame, name: 'Aurora Borealis', description: 'Northern Lights Halo', price: 180000, rarity: 'Epic', accentHex: 0xFF34D399, assetPath: 'assets/images/frame_aurora_borealis.jpg'),
  CosmeticItem(id: 'ember_blaze', category: CosmeticCategory.frame, name: 'Inferno Dragon', description: 'Molten Flame Aura', price: 350000, rarity: 'Epic', accentHex: 0xFFF97316, assetPath: 'assets/images/frame_inferno_dragon.jpg'),
  CosmeticItem(id: 'ice_cobalt', category: CosmeticCategory.frame, name: 'Thunder Storm', description: 'Electric Frost Sweep', price: 1000000, rarity: 'Epic', accentHex: 0xFF38BDF8, assetPath: 'assets/images/frame_thunder_storm.jpg'),
  CosmeticItem(id: 'black_hole', category: CosmeticCategory.frame, name: 'Black Hole', description: 'Event Horizon Ring', price: 2000000, rarity: 'Legend', accentHex: 0xFFC084FC, assetPath: 'assets/images/frame_black_hole.jpg'),
  CosmeticItem(id: 'legend_aura', category: CosmeticCategory.frame, name: 'Mythic Conqueror', description: 'Prismatic Champion Aura', price: 3500000, rarity: 'Legend', accentHex: 0xFFFDE047, assetPath: 'assets/images/frame_mythic_conqueror.jpg'),

  // Banners (with bundled high-res artwork)
  CosmeticItem(id: 'default', category: CosmeticCategory.banner, name: 'Arena Steel', description: 'Standard Calling Card', price: 0, rarity: 'Starter', accentHex: 0xFF64748B, assetPath: 'assets/images/banner_arena_steel.jpg'),
  CosmeticItem(id: 'midnight_dojo', category: CosmeticCategory.banner, name: 'Midnight Dojo', description: 'Quiet Night Training', price: 600, rarity: 'Common', accentHex: 0xFF64748B, assetPath: 'assets/images/banner_midnight_dojo.jpg'),
  CosmeticItem(id: 'arena_dusk', category: CosmeticCategory.banner, name: 'Volt Octagon', description: 'Underground Stadium', price: 5000, rarity: 'Rare', accentHex: 0xFFCCFF00, assetPath: 'assets/images/banner_volt_octagon.jpg'),
  CosmeticItem(id: 'rooftop_sunset', category: CosmeticCategory.banner, name: 'Rooftop Sunset', description: 'Golden Hour Workout', price: 7500, rarity: 'Rare', accentHex: 0xFFFB923C, assetPath: 'assets/images/banner_rooftop_sunset.jpg'),
  CosmeticItem(id: 'neon_tokyo', category: CosmeticCategory.banner, name: 'Neon Tokyo', description: 'Cyber Alleyway Lights', price: 18000, rarity: 'Rare', accentHex: 0xFF22D3EE, assetPath: 'assets/images/banner_neon_tokyo.jpg'),
  CosmeticItem(id: 'cyber_gym', category: CosmeticCategory.banner, name: 'Cyber Gym', description: 'Matrix Training Hall', price: 85000, rarity: 'Epic', accentHex: 0xFF10B981, assetPath: 'assets/images/banner_cyber_gym.jpg'),
  CosmeticItem(id: 'gold_surge', category: CosmeticCategory.banner, name: 'Dragon Inferno', description: 'Blazing Ember Beast', price: 150000, rarity: 'Rare', accentHex: 0xFFF97316, assetPath: 'assets/images/banner_inferno_dragon.jpg'),
  CosmeticItem(id: 'volcano_pit', category: CosmeticCategory.banner, name: 'Volcano Pit', description: 'Magma Chamber Duel', price: 160000, rarity: 'Epic', accentHex: 0xFFF97316, assetPath: 'assets/images/banner_volcano_pit.jpg'),
  CosmeticItem(id: 'crimson_pit', category: CosmeticCategory.banner, name: 'Crimson Phoenix', description: 'Grandmaster Wings', price: 500000, rarity: 'Epic', accentHex: 0xFFEF4444, assetPath: 'assets/images/banner_crimson_phoenix.jpg'),
  CosmeticItem(id: 'cobalt_steel', category: CosmeticCategory.banner, name: 'Thunder Samurai', description: 'Lightning Storm Aura', price: 1500000, rarity: 'Epic', accentHex: 0xFF38BDF8, assetPath: 'assets/images/banner_thunder_storm.jpg'),
  CosmeticItem(id: 'void_rift', category: CosmeticCategory.banner, name: 'Void Rift', description: 'Dimensional Collapse', price: 1800000, rarity: 'Legend', accentHex: 0xFFC084FC, assetPath: 'assets/images/banner_void_rift.jpg'),
  CosmeticItem(id: 'imperial_gold', category: CosmeticCategory.banner, name: 'Imperial Throne', description: 'Mythic Conqueror Crest', price: 5000000, rarity: 'Legend', accentHex: 0xFFFDE047, assetPath: 'assets/images/banner_imperial_throne.jpg'),

  // Badges (all 11 paid emblems synced with 3D Web artworks)
  CosmeticItem(id: 'none', category: CosmeticCategory.badge, name: 'No Badge', description: 'Clean Profile Tag', price: 0, rarity: 'Starter', accentHex: 0xFF64748B),
  CosmeticItem(id: 'first_blood', category: CosmeticCategory.badge, name: 'First Blood', description: 'Debut Arena Win', price: 500, rarity: 'Common', accentHex: 0xFF10B981, assetPath: 'assets/images/badge_first_blood.jpg'),
  CosmeticItem(id: 'volt_bolt', category: CosmeticCategory.badge, name: 'Volt Striker', description: 'Winged Thunder Crest', price: 1000, rarity: 'Rare', accentHex: 0xFFCCFF00, assetPath: 'assets/images/badge_volt_bolt.jpg'),
  CosmeticItem(id: 'club_100', category: CosmeticCategory.badge, name: '100 Club', description: 'Century Rep Milestone', price: 1200, rarity: 'Common', accentHex: 0xFF22D3EE, assetPath: 'assets/images/badge_club_100.jpg'),
  CosmeticItem(id: 'streak_master', category: CosmeticCategory.badge, name: 'Streak Master', description: '5-Win Unbroken Streak', price: 9000, rarity: 'Rare', accentHex: 0xFFFB923C, assetPath: 'assets/images/badge_streak_master.jpg'),
  CosmeticItem(id: 'form_surgeon', category: CosmeticCategory.badge, name: 'Form Surgeon', description: '95%+ Depth Accuracy', price: 22000, rarity: 'Rare', accentHex: 0xFF34D399, assetPath: 'assets/images/badge_form_surgeon.jpg'),
  CosmeticItem(id: 'iron_fist', category: CosmeticCategory.badge, name: 'Cyber Titan', description: 'Diamond Armor Shield', price: 75000, rarity: 'Rare', accentHex: 0xFF38BDF8, assetPath: 'assets/images/badge_iron_fist.jpg'),
  CosmeticItem(id: 'top_10', category: CosmeticCategory.badge, name: 'Top 10 Elite', description: 'Global Leaderboard Rank', price: 110000, rarity: 'Epic', accentHex: 0xFFFACC15, assetPath: 'assets/images/badge_top_10.jpg'),
  CosmeticItem(id: 'fire_king', category: CosmeticCategory.badge, name: 'Inferno Ace', description: 'Phoenix Flame Wings', price: 250000, rarity: 'Epic', accentHex: 0xFFF97316, assetPath: 'assets/images/badge_fire_king.jpg'),
  CosmeticItem(id: 'gold_crown', category: CosmeticCategory.badge, name: 'Conqueror King', description: 'Royal Crown Emblem', price: 750000, rarity: 'Epic', accentHex: 0xFFFACC15, assetPath: 'assets/images/badge_gold_crown.jpg'),
  CosmeticItem(id: 'season_legend', category: CosmeticCategory.badge, name: 'Season Legend', description: 'Ultimate Season Winner', price: 1200000, rarity: 'Legend', accentHex: 0xFFC084FC, assetPath: 'assets/images/badge_season_legend.jpg'),
  CosmeticItem(id: 'senpai_elite', category: CosmeticCategory.badge, name: 'Mythic Senpai', description: 'Grandmaster Wing Star', price: 2500000, rarity: 'Legend', accentHex: 0xFFFDE047, assetPath: 'assets/images/badge_senpai_elite.jpg'),

  // Titles
  CosmeticItem(id: 'none', category: CosmeticCategory.title, name: 'No Title', description: 'Clean Fighter Tag', price: 0, rarity: 'Starter', accentHex: 0xFF64748B),
  CosmeticItem(id: 'rep_rookie', category: CosmeticCategory.title, name: 'Rep Rookie', description: 'First Steps in Arena', price: 800, rarity: 'Common', accentHex: 0xFF94A3B8),
  CosmeticItem(id: 'beast_mode', category: CosmeticCategory.title, name: 'Beast Mode', description: 'Unstoppable Energy', price: 2500, rarity: 'Common', accentHex: 0xFFCCFF00),
  CosmeticItem(id: 'iron_lungs', category: CosmeticCategory.title, name: 'Iron Lungs', description: 'Endurance Machine', price: 10000, rarity: 'Rare', accentHex: 0xFF22D3EE),
  CosmeticItem(id: 'night_owl', category: CosmeticCategory.title, name: 'Night Owl', description: 'Late Night Grindset', price: 20000, rarity: 'Rare', accentHex: 0xFFA855F7),
  CosmeticItem(id: 'iron_rookie', category: CosmeticCategory.title, name: 'Iron Grinder', description: 'Unbroken Rep Discipline', price: 50000, rarity: 'Rare', accentHex: 0xFF38BDF8),
  CosmeticItem(id: 'undefeated', category: CosmeticCategory.title, name: 'Undefeated', description: 'Flawless Victory Record', price: 120000, rarity: 'Epic', accentHex: 0xFF34D399),
  CosmeticItem(id: 'form_surgeon', category: CosmeticCategory.title, name: 'Form Surgeon', description: 'Clinical Depth Mastery', price: 250000, rarity: 'Rare', accentHex: 0xFF10B981),
  CosmeticItem(id: 'streak_demon', category: CosmeticCategory.title, name: 'Streak Demon', description: 'Relentless Arena Hunter', price: 1000000, rarity: 'Epic', accentHex: 0xFFF97316),
  CosmeticItem(id: 'god_of_reps', category: CosmeticCategory.title, name: 'God of Reps', description: 'Supreme Athletic Deity', price: 4000000, rarity: 'Legend', accentHex: 0xFFFDE047),
  CosmeticItem(id: 'warlord', category: CosmeticCategory.title, name: 'Arena Warlord', description: 'High-Roller Conqueror', price: 5000000, rarity: 'Epic', accentHex: 0xFFEF4444),
  CosmeticItem(id: 'senpai_sovereign', category: CosmeticCategory.title, name: 'Senpai Sovereign', description: 'Apex Prestige Callsign', price: 15000000, rarity: 'Legend', accentHex: 0xFFFACC15),

  // Emotes
  CosmeticItem(id: 'none', category: CosmeticCategory.emote, name: 'Classic Salute', description: 'Standard Podium Finish', price: 0, rarity: 'Starter', accentHex: 0xFF64748B),
  CosmeticItem(id: 'gg_champ', category: CosmeticCategory.emote, name: 'GG Champ', description: 'Good Game Respect', price: 500, rarity: 'Common', accentHex: 0xFF10B981),
  CosmeticItem(id: 'fire_blaze', category: CosmeticCategory.emote, name: 'Fire Blaze', description: 'Hot Streak Energy', price: 1000, rarity: 'Common', accentHex: 0xFFFB923C),
  CosmeticItem(id: 'flex', category: CosmeticCategory.emote, name: 'Iron Flex', description: 'Heavyweight Podium Pose', price: 3500, rarity: 'Rare', accentHex: 0xFFCCFF00),
  CosmeticItem(id: 'sweat_drop', category: CosmeticCategory.emote, name: 'Sweat Drop', description: 'Intense Rep Struggle', price: 4500, rarity: 'Rare', accentHex: 0xFF38BDF8),
  CosmeticItem(id: 'crown_drop', category: CosmeticCategory.emote, name: 'Crown Drop', description: 'Flexing The Throne', price: 7000, rarity: 'Rare', accentHex: 0xFFFACC15),
  CosmeticItem(id: 'mic_drop', category: CosmeticCategory.emote, name: 'Mic Drop', description: 'Absolute Domination', price: 16000, rarity: 'Rare', accentHex: 0xFFA855F7),
  CosmeticItem(id: 'shocked_face', category: CosmeticCategory.emote, name: 'Shocked Face', description: 'Unbelievable Comeback', price: 55000, rarity: 'Epic', accentHex: 0xFFF43F5E),
  CosmeticItem(id: 'crown_bow', category: CosmeticCategory.emote, name: 'Royal Bow', description: 'Crowned Victor Flair', price: 150000, rarity: 'Rare', accentHex: 0xFFFACC15),
  CosmeticItem(id: 'lightning_strike', category: CosmeticCategory.emote, name: 'Volt Surge', description: 'Shockwave Victory Flash', price: 500000, rarity: 'Epic', accentHex: 0xFF38BDF8),
  CosmeticItem(id: 'victory_dance', category: CosmeticCategory.emote, name: 'Victory Dance', description: 'Championship Celebration', price: 1000000, rarity: 'Legend', accentHex: 0xFFCCFF00),
  CosmeticItem(id: 'dragon_roar', category: CosmeticCategory.emote, name: 'Dragon Roar', description: 'Mythic Inferno Slam', price: 2000000, rarity: 'Legend', accentHex: 0xFFF97316),

  // Announcer sound packs
  CosmeticItem(id: 'default', category: CosmeticCategory.announcer, name: 'Arena AI', description: 'Balanced Athletic Coach', price: 0, rarity: 'Starter', accentHex: 0xFFCCFF00),
  CosmeticItem(id: 'drill_sergeant', category: CosmeticCategory.announcer, name: 'Drill Sergeant', description: 'Bootcamp Grit Commands', price: 45000, rarity: 'Rare', accentHex: 0xFFEF4444),
  CosmeticItem(id: 'hype_caster', category: CosmeticCategory.announcer, name: 'Esports Caster', description: 'Broadcast Hype Energy', price: 200000, rarity: 'Epic', accentHex: 0xFF38BDF8),
  CosmeticItem(id: 'zen_master', category: CosmeticCategory.announcer, name: 'Sensei Focus', description: 'Calm Martial Precision', price: 750000, rarity: 'Legend', accentHex: 0xFFFACC15),
];

class ArenaTable {
  const ArenaTable({
    required this.stake,
    required this.name,
    required this.tier,
    required this.accentHex,
  });

  final int stake;
  final String name;
  final String tier;
  final int accentHex;

  int get pot => stake * 2;
}

const List<ArenaTable> kArenaTables = <ArenaTable>[
  ArenaTable(stake: 500, name: 'Rookie Alley', tier: 'Bronze', accentHex: 0xFFCD7F32),
  ArenaTable(stake: 2500, name: 'Street Gym', tier: 'Bronze Hall', accentHex: 0xFFD97706),
  ArenaTable(stake: 10000, name: 'Contender Pit', tier: 'Silver Club', accentHex: 0xFFCBD5E1),
  ArenaTable(stake: 50000, name: 'Iron Club', tier: 'Silver Arena', accentHex: 0xFF94A3B8),
  ArenaTable(stake: 250000, name: 'Champion Ring', tier: 'Gold Dome', accentHex: 0xFFFACC15),
  ArenaTable(stake: 1000000, name: 'Titan Arena', tier: 'Masters', accentHex: 0xFFF59E0B),
];
