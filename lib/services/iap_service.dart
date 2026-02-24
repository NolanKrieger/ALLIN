/// Product IDs - must match App Store Connect / Play Console exactly.
/// IAP service implementation is pending App Store Connect configuration.
class IAPProducts {
  // Chip Packs
  static const String chips100k = 'com.allin.chips_100k'; // $0.99  -> 100K chips
  static const String chips1m = 'com.allin.chips_1m'; // $4.99  -> 1M chips + 100K bonus
  static const String chips4m = 'com.allin.chips_4m'; // $9.99  -> 4M chips + 400K bonus (BEST)
  static const String chips12m = 'com.allin.chips_12m'; // $19.99 -> 12M chips + 1.2M bonus
  static const String chips40m = 'com.allin.chips_40m'; // $49.99 -> 40M chips + 4M bonus
  static const String chips120m = 'com.allin.chips_120m'; // $99.99 -> 120M chips + 12M bonus

  // Gem Packs
  static const String gems80 = 'com.allin.gems_80'; // $0.99  -> 80 gems
  static const String gems500 = 'com.allin.gems_500'; // $4.99  -> 500 gems + 50 bonus
  static const String gems1200 = 'com.allin.gems_1200'; // $9.99  -> 1200 gems + 120 bonus (BEST)
  static const String gems3000 = 'com.allin.gems_3000'; // $19.99 -> 3000 gems + 300 bonus
  static const String gems8000 = 'com.allin.gems_8000'; // $49.99 -> 8000 gems + 800 bonus
  static const String gems20000 = 'com.allin.gems_20000'; // $99.99 -> 20000 gems + 2000 bonus

  // Special Offers
  static const String starterPack = 'com.allin.starter_pack'; // $2.99 -> 1M chips + 200 gems
  static const String proPack = 'com.allin.pro_pack'; // $5.99 -> 5M chips + 500 gems + exclusive items

  // Subscriptions / Non-consumables
  static const String proPass = 'com.allin.pro_pass'; // $4.99 -> Pro Pass (non-consumable)

  /// All consumable product IDs
  static const List<String> consumables = [
    chips100k,
    chips1m,
    chips4m,
    chips12m,
    chips40m,
    chips120m,
    gems80,
    gems500,
    gems1200,
    gems3000,
    gems8000,
    gems20000,
    starterPack,
    proPack,
  ];

  /// All non-consumable product IDs
  static const List<String> nonConsumables = [
    proPass,
  ];

  /// All product IDs
  static List<String> get all => [...consumables, ...nonConsumables];

  /// Get reward for a product
  static Map<String, int> getReward(String productId) {
    switch (productId) {
      // Chips
      case chips100k:
        return {'chips': 100000};
      case chips1m:
        return {'chips': 1100000}; // 1M + 100K bonus
      case chips4m:
        return {'chips': 4400000}; // 4M + 400K bonus
      case chips12m:
        return {'chips': 13200000}; // 12M + 1.2M bonus
      case chips40m:
        return {'chips': 44000000}; // 40M + 4M bonus
      case chips120m:
        return {'chips': 132000000}; // 120M + 12M bonus

      // Gems
      case gems80:
        return {'gems': 80};
      case gems500:
        return {'gems': 550}; // 500 + 50 bonus
      case gems1200:
        return {'gems': 1320}; // 1200 + 120 bonus
      case gems3000:
        return {'gems': 3300}; // 3000 + 300 bonus
      case gems8000:
        return {'gems': 8800}; // 8000 + 800 bonus
      case gems20000:
        return {'gems': 22000}; // 20000 + 2000 bonus

      // Special packs
      case starterPack:
        return {'chips': 1000000, 'gems': 200};
      case proPack:
        return {'chips': 5000000, 'gems': 500};

      // Non-consumables return empty (handled separately)
      default:
        return {};
    }
  }
}
