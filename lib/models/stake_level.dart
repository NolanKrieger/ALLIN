import 'package:flutter/material.dart';

// Stake level definition for Cash Games
class StakeLevel {
  final String name;
  final int smallBlind;
  final int bigBlind;
  final int minBuyIn;
  final int maxBuyIn;
  final Color color;

  const StakeLevel({
    required this.name,
    required this.smallBlind,
    required this.bigBlind,
    required this.minBuyIn,
    required this.maxBuyIn,
    required this.color,
  });

  String get blindsDisplay => '${_formatNumber(smallBlind)}/${_formatNumber(bigBlind)}';
  String get buyInDisplay => '${_formatNumber(minBuyIn)} - ${_formatNumber(maxBuyIn)}';

  static String _formatNumber(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(n % 1000000 == 0 ? 0 : 1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(n % 1000 == 0 ? 0 : 1)}K';
    return '$n';
  }
}

// Sit & Go buy-in level
class SitAndGoBuyIn {
  final String name;
  final int buyIn;
  final int prizePool;
  final Color color;

  const SitAndGoBuyIn({required this.name, required this.buyIn, required this.prizePool, required this.color});
}

// Stake levels for Cash Games
const List<StakeLevel> cashGameStakes = [
  StakeLevel(name: 'Micro', smallBlind: 10, bigBlind: 20, minBuyIn: 200, maxBuyIn: 2000, color: Color(0xFF4CAF50)),
  StakeLevel(name: 'Low', smallBlind: 25, bigBlind: 50, minBuyIn: 500, maxBuyIn: 5000, color: Color(0xFF2196F3)),
  StakeLevel(
    name: 'Medium',
    smallBlind: 100,
    bigBlind: 200,
    minBuyIn: 2000,
    maxBuyIn: 20000,
    color: Color(0xFF9C27B0),
  ),
  StakeLevel(
    name: 'High',
    smallBlind: 500,
    bigBlind: 1000,
    minBuyIn: 10000,
    maxBuyIn: 100000,
    color: Color(0xFFFF9800),
  ),
  StakeLevel(
    name: 'VIP',
    smallBlind: 2500,
    bigBlind: 5000,
    minBuyIn: 50000,
    maxBuyIn: 500000,
    color: Color(0xFFD4AF37),
  ),
];

// Sit & Go buy-in levels
const List<SitAndGoBuyIn> sitAndGoBuyIns = [
  SitAndGoBuyIn(name: 'Freeroll', buyIn: 0, prizePool: 1000, color: Color(0xFF4CAF50)),
  SitAndGoBuyIn(name: 'Bronze', buyIn: 100, prizePool: 500, color: Color(0xFFCD7F32)),
  SitAndGoBuyIn(name: 'Silver', buyIn: 500, prizePool: 2500, color: Color(0xFFC0C0C0)),
  SitAndGoBuyIn(name: 'Gold', buyIn: 2500, prizePool: 12500, color: Color(0xFFD4AF37)),
  SitAndGoBuyIn(name: 'Platinum', buyIn: 10000, prizePool: 50000, color: Color(0xFFE5E4E2)),
  SitAndGoBuyIn(name: 'Diamond', buyIn: 50000, prizePool: 250000, color: Color(0xFF00BCD4)),
  SitAndGoBuyIn(name: 'Champion', buyIn: 250000, prizePool: 1250000, color: Color(0xFFFF6B35)),
  SitAndGoBuyIn(name: 'Legend', buyIn: 1000000, prizePool: 5000000, color: Color(0xFF9C27B0)),
];
