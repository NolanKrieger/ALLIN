/// Lucky hand types with their display info and percentage-based bonus rewards
class LuckyHandType {
  final String name;
  final String emoji;
  final String description;
  final double bonusPercent; // Percentage of current chips (e.g. 0.01 = 1%)

  const LuckyHandType({
    required this.name,
    required this.emoji,
    required this.description,
    required this.bonusPercent,
  });

  /// Calculate the chip bonus based on current chip balance
  int calculateBonus(int currentChips) {
    return (currentChips * bonusPercent).round().clamp(1, 999999999);
  }

  /// Display-friendly percentage string (e.g. "+5%")
  String get percentDisplay => bonusPercent >= 1.0
      ? '+${(bonusPercent * 100).round()}%'
      : '+${(bonusPercent * 100).toStringAsFixed(0)}%';

  static const List<LuckyHandType> allHands = [
    LuckyHandType(name: 'High Card', emoji: '\u{1F0CF}', description: 'Win with just a high card', bonusPercent: 0.01),
    LuckyHandType(name: 'One Pair', emoji: '\u{1F46F}', description: 'Win with a pair', bonusPercent: 0.02),
    LuckyHandType(name: 'Two Pair', emoji: '\u270C\uFE0F', description: 'Win with two pairs', bonusPercent: 0.03),
    LuckyHandType(name: 'Three of a Kind', emoji: '\u{1F3B2}', description: 'Win with trips', bonusPercent: 0.05),
    LuckyHandType(name: 'Straight', emoji: '\u{1F4C8}', description: 'Win with a straight', bonusPercent: 0.07),
    LuckyHandType(name: 'Flush', emoji: '\u{1F3B4}', description: 'Win with a flush', bonusPercent: 0.10),
    LuckyHandType(name: 'Full House', emoji: '\u{1F3E0}', description: 'Win with a full house', bonusPercent: 0.15),
    LuckyHandType(name: 'Four of a Kind', emoji: '\u{1F3B0}', description: 'Win with quads', bonusPercent: 0.25),
    LuckyHandType(name: 'Straight Flush', emoji: '\u{1F525}', description: 'Win with a straight flush', bonusPercent: 1.0),
    LuckyHandType(name: 'Royal Flush', emoji: '\u{1F451}', description: 'Win with a royal flush', bonusPercent: 5.0),
  ];
}
