/// Blind level configuration for Quick Play
class BlindLevels {
  /// All available blind levels
  static const List<BlindLevel> all = [
    BlindLevel(small: 5, big: 10, buyIn: 500),
    BlindLevel(small: 10, big: 20, buyIn: 1000),
    BlindLevel(small: 25, big: 50, buyIn: 2500),
    BlindLevel(small: 50, big: 100, buyIn: 5000),
    BlindLevel(small: 100, big: 200, buyIn: 10000),
    BlindLevel(small: 250, big: 500, buyIn: 25000),
    BlindLevel(small: 500, big: 1000, buyIn: 50000),
    BlindLevel(small: 1000, big: 2000, buyIn: 100000),
    BlindLevel(small: 2500, big: 5000, buyIn: 250000),
    BlindLevel(small: 5000, big: 10000, buyIn: 500000),
  ];

  /// Get the highest blind level a player can afford
  static int getHighestAffordableIndex(int chipBalance) {
    for (int i = all.length - 1; i >= 0; i--) {
      if (chipBalance >= all[i].buyIn) {
        return i;
      }
    }
    return 0;
  }

  /// Check if player can afford a specific level
  static bool canAfford(int index, int chipBalance) {
    if (index < 0 || index >= all.length) return false;
    return chipBalance >= all[index].buyIn;
  }
}

/// Single blind level configuration
class BlindLevel {
  final int small;
  final int big;
  final int buyIn;

  const BlindLevel({
    required this.small,
    required this.big,
    required this.buyIn,
  });

  String get label => '${_formatShort(small)}/${_formatShort(big)}';
  String get buyInLabel => _formatShort(buyIn);

  static String _formatShort(int amount) {
    if (amount >= 1000000) {
      return '${(amount / 1000000).toStringAsFixed(0)}M';
    }
    if (amount >= 1000) {
      final k = amount / 1000;
      return k % 1 == 0 ? '${k.toInt()}K' : '${k.toStringAsFixed(1)}K';
    }
    return amount.toString();
  }
}
