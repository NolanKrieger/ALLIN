import 'package:flutter/material.dart';

// ============================================================================
// ELO → RANK MAPPING
// ============================================================================

/// Maps an ELO rating to a named rank with tier subdivision.
///
/// Rank thresholds:
///   Bronze   :    0 – 799
///   Silver   :  800 – 999
///   Gold     : 1000 – 1199
///   Platinum : 1200 – 1399
///   Diamond  : 1400 – 1599
///   Champion : 1600 – 1899
///   Legend   : 1900+
class EloRank {
  final String name;       // e.g. "Gold"
  final String division;   // e.g. "II"
  final String display;    // e.g. "Gold II"
  final int floor;         // Lower bound of this rank
  final int ceiling;       // Upper bound of this rank (exclusive)
  final double progress;   // 0.0–1.0 progress within rank
  final Color color;

  const EloRank._({
    required this.name,
    required this.division,
    required this.display,
    required this.floor,
    required this.ceiling,
    required this.progress,
    required this.color,
  });

  /// All rank names in order
  static const List<String> rankNames = [
    'Bronze', 'Silver', 'Gold', 'Platinum', 'Diamond', 'Champion', 'Legend',
  ];

  /// Color associated with each rank name
  static Color colorFor(String rank) {
    switch (rank) {
      case 'Bronze':
        return const Color(0xFFE8A04E);
      case 'Silver':
        return const Color(0xFFD8D8E8);
      case 'Gold':
        return const Color(0xFFFFE23D);
      case 'Platinum':
        return const Color(0xFF00CED1);
      case 'Diamond':
        return const Color(0xFF00BFFF);
      case 'Champion':
        return const Color(0xFFFF6347);
      case 'Legend':
        return const Color(0xFFFF69B4);
      default:
        return Colors.white;
    }
  }

  /// Icon for a given rank name
  static IconData iconFor(String rank) {
    switch (rank) {
      case 'Bronze':
      case 'Silver':
      case 'Gold':
        return Icons.military_tech;
      case 'Platinum':
        return Icons.workspace_premium;
      case 'Diamond':
        return Icons.diamond;
      case 'Champion':
        return Icons.emoji_events;
      case 'Legend':
        return Icons.whatshot;
      default:
        return Icons.military_tech;
    }
  }

  /// Derive rank from an ELO rating
  factory EloRank.fromElo(int elo) {
    // Clamp to 0 minimum
    final e = elo.clamp(0, 99999);

    String name;
    int floor;
    int ceiling;

    // Thresholds match server RankedBrackets and ranked_bracket.dart
    if (e < 1000) {
      name = 'Bronze';
      floor = 0;
      ceiling = 1000;
    } else if (e < 1300) {
      name = 'Silver';
      floor = 1000;
      ceiling = 1300;
    } else if (e < 1600) {
      name = 'Gold';
      floor = 1300;
      ceiling = 1600;
    } else if (e < 1900) {
      name = 'Platinum';
      floor = 1600;
      ceiling = 1900;
    } else if (e < 2200) {
      name = 'Diamond';
      floor = 1900;
      ceiling = 2200;
    } else if (e < 2500) {
      name = 'Champion';
      floor = 2200;
      ceiling = 2500;
    } else {
      name = 'Legend';
      floor = 2500;
      ceiling = 3000; // Visual cap for progress bar
    }

    // Sub-division within the rank (III → II → I)
    final range = ceiling - floor;
    final offset = e - floor;
    final third = range / 3;
    String division;
    if (offset < third) {
      division = 'III';
    } else if (offset < third * 2) {
      division = 'II';
    } else {
      division = 'I';
    }

    final progress = (offset / range).clamp(0.0, 1.0);

    return EloRank._(
      name: name,
      division: division,
      display: '$name $division',
      floor: floor,
      ceiling: ceiling,
      progress: progress,
      color: colorFor(name),
    );
  }
}

// ============================================================================
// RANK TIER WIDGET
// ============================================================================

class RankTier extends StatelessWidget {
  final String name;
  final Color color;
  final bool isActive;

  const RankTier({super.key, required this.name, required this.color, required this.isActive});

  IconData _getIconForRank() => EloRank.iconFor(name);

  @override
  Widget build(BuildContext context) {
    final rankColor = EloRank.colorFor(name);
    return Column(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: isActive ? Colors.white.withValues(alpha: 0.1) : Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(6),
            border: isActive ? Border.all(color: rankColor.withValues(alpha: 0.5), width: 1.5) : null,
          ),
          child: Center(
            child: Icon(
              _getIconForRank(),
              size: 14,
              color: isActive ? rankColor : rankColor.withValues(alpha: 0.3),
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          name,
          style: TextStyle(
            color: isActive ? rankColor : Colors.white.withValues(alpha: 0.25),
            fontSize: 10,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
