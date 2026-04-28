// --- Ranked Mode Bracket Definitions (Client) ---

import 'package:flutter/material.dart';

class RankedBracket {
  final String name;
  final int minElo;
  final int maxElo; // Use a very large number for top tier (no Infinity in Dart)
  final int chipBonus;
  final Color color;
  final IconData icon;

  const RankedBracket({
    required this.name,
    required this.minElo,
    required this.maxElo,
    required this.chipBonus,
    required this.color,
    required this.icon,
  });
}

const rankedBrackets = [
  RankedBracket(
    name: 'Bronze',
    minElo: 0,
    maxElo: 999,
    chipBonus: 50,
    color: Color(0xFFE8A04E),
    icon: Icons.shield_outlined,
  ),
  RankedBracket(
    name: 'Silver',
    minElo: 1000,
    maxElo: 1299,
    chipBonus: 100,
    color: Color(0xFFD8D8E8),
    icon: Icons.shield,
  ),
  RankedBracket(
    name: 'Gold',
    minElo: 1300,
    maxElo: 1599,
    chipBonus: 250,
    color: Color(0xFFFFE23D),
    icon: Icons.military_tech,
  ),
  RankedBracket(
    name: 'Platinum',
    minElo: 1600,
    maxElo: 1899,
    chipBonus: 500,
    color: Color(0xFF00BCD4),
    icon: Icons.military_tech_rounded,
  ),
  RankedBracket(
    name: 'Diamond',
    minElo: 1900,
    maxElo: 2199,
    chipBonus: 1000,
    color: Color(0xFF7C4DFF),
    icon: Icons.diamond,
  ),
  RankedBracket(
    name: 'Champion',
    minElo: 2200,
    maxElo: 2499,
    chipBonus: 2000,
    color: Color(0xFFFF6D00),
    icon: Icons.emoji_events,
  ),
  RankedBracket(
    name: 'Legend',
    minElo: 2500,
    maxElo: 999999,
    chipBonus: 5000,
    color: Color(0xFFFF1744),
    icon: Icons.whatshot,
  ),
];

RankedBracket getBracketForElo(int elo) {
  for (final bracket in rankedBrackets) {
    if (elo >= bracket.minElo && elo <= bracket.maxElo) {
      return bracket;
    }
  }
  return rankedBrackets.first;
}
