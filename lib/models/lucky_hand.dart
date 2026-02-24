/// Lucky hand types with their display info and bonus rewards
class LuckyHandType {
  final String name;
  final String emoji;
  final String description;
  final int bonusReward;

  const LuckyHandType({required this.name, required this.emoji, required this.description, required this.bonusReward});

  static const List<LuckyHandType> allHands = [
    LuckyHandType(name: 'High Card', emoji: '🃏', description: 'Win with just a high card', bonusReward: 500),
    LuckyHandType(name: 'One Pair', emoji: '👯', description: 'Win with a pair', bonusReward: 750),
    LuckyHandType(name: 'Two Pair', emoji: '✌️', description: 'Win with two pairs', bonusReward: 1000),
    LuckyHandType(name: 'Three of a Kind', emoji: '🎲', description: 'Win with trips', bonusReward: 1500),
    LuckyHandType(name: 'Straight', emoji: '📈', description: 'Win with a straight', bonusReward: 2000),
    LuckyHandType(name: 'Flush', emoji: '🎴', description: 'Win with a flush', bonusReward: 2500),
    LuckyHandType(name: 'Full House', emoji: '🏠', description: 'Win with a full house', bonusReward: 3000),
    LuckyHandType(name: 'Four of a Kind', emoji: '🎰', description: 'Win with quads', bonusReward: 5000),
    LuckyHandType(name: 'Straight Flush', emoji: '🔥', description: 'Win with a straight flush', bonusReward: 10000),
    LuckyHandType(name: 'Royal Flush', emoji: '👑', description: 'Win with a royal flush', bonusReward: 25000),
  ];
}
