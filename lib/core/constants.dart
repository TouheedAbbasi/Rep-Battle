import 'package:flutter/material.dart';

/// Shared constants matching RepClub's Firestore rules and game economy.
abstract final class AppConstants {
  static const String appName = 'RepClub';
  static const String tagline = 'RISE. REP. RULE.';

  // Named Firestore Enterprise database (configured via google-services.json + databaseId).
  static const String firestoreDatabaseId = 'ai-studio-bab231c6-bce9-4244-b0c1-36fefff80528';

  static const int startingCoins = 1000;
  static const int emergencyRefillThreshold = 50;
  static const int emergencyRefillCoins = 250;
  static const int dailyBonusCooldownHours = 20;
  static const int dailyStreakWindowHours = 48;
  static const int luckySpinCooldownHours = 20;

  static const Duration heartbeatInterval = Duration(seconds: 3);
  static const Duration disconnectTimeout = Duration(seconds: 10);
  static const Duration minRepInterval = Duration(milliseconds: 500);

  static const double minTouchTarget = 48.0;
  static const double spacingUnit = 8.0;

  static String formatCoins(int amount) => AppColors.formatCoins(amount);
}

/// Semantic color palette (lime=me/CTA, magenta=opponent/danger, gold=currency, cyan=info).
abstract final class AppColors {
  static const Color obsidian = Color(0xFF100F0E);
  static const Color surface = Color(0xFF1A1816);
  static const Color surfaceElevated = Color(0xFF25221E);
  static const Color border = Color(0x26FFFFFF);

  static const Color lime = Color(0xFFF4B23E);
  static const Color magenta = Color(0xFFE5484D);
  static const Color gold = Color(0xFFD9BE84);
  static const Color cyan = Color(0xFF8FB3C2);

  static const Color textPrimary = Color(0xFFF3EFE6);
  static const Color textSecondary = Color(0xFFCBC4B6);
  static const Color textMuted = Color(0xFF968F82);

  static String formatCoins(int amount) {
    final int safe = amount < 0 ? 0 : amount;
    if (safe >= 1000000) {
      final double m = safe / 1000000;
      return '${m == m.roundToDouble() ? m.toStringAsFixed(0) : m.toStringAsFixed(1)}M';
    }
    if (safe >= 1000) {
      final double k = safe / 1000;
      return '${k == k.roundToDouble() ? k.toStringAsFixed(0) : k.toStringAsFixed(1)}K';
    }
    return safe.toString();
  }
}

/// Helper to keep text accessible and high contrast across widgets.
Color rarityColor(String rarity) {
  switch (rarity) {
    case 'Legend':
      return AppColors.gold;
    case 'Epic':
      return AppColors.magenta;
    case 'Rare':
      return AppColors.cyan;
    case 'Common':
      return AppColors.lime;
    default:
      return AppColors.textSecondary;
  }
}
