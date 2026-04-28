import 'package:flutter/material.dart';
import 'game_utils.dart';

/// Results screen shown when a SNG tournament ends for the current player.
/// Handles both victory (1st place) and elimination (2nd, 3rd, etc).
class SngResultsScreen extends StatelessWidget {
  final bool isWinner;
  final int placement;
  final int playerCount;
  final int? eloDelta;
  final int? newElo;
  final int handsPlayed;
  final int peakChips;
  final Duration duration;
  final int buyIn;
  final int? chipBonus;   // Bracket chip bonus (ranked mode only)
  final bool isRanked;    // Whether this was a ranked game

  const SngResultsScreen({
    super.key,
    required this.isWinner,
    required this.placement,
    required this.playerCount,
    this.eloDelta,
    this.newElo,
    required this.handsPlayed,
    required this.peakChips,
    required this.duration,
    required this.buyIn,
    this.chipBonus,
    this.isRanked = false,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildPlacementIcon(),
                const SizedBox(height: 24),
                _buildHeading(),
                const SizedBox(height: 8),
                _buildPlacementLabel(),
                const SizedBox(height: 20),
                _buildEloBadge(),
                if (chipBonus != null && chipBonus! > 0) ...[
                  const SizedBox(height: 12),
                  _buildChipBonusBadge(),
                ],
                const SizedBox(height: 28),
                _buildStatsCard(),
                const SizedBox(height: 32),
                _buildLeaveButton(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- Placement Icon ---

  Widget _buildPlacementIcon() {
    final IconData icon;
    final List<Color> gradient;
    final Color glowColor;

    if (isWinner) {
      icon = Icons.emoji_events;
      gradient = const [Color(0xFFFFD700), Color(0xFFD4AF37)];
      glowColor = const Color(0xFFFFD700);
    } else if (placement == 2) {
      icon = Icons.workspace_premium;
      gradient = const [Color(0xFFC0C0C0), Color(0xFF8A8A8A)];
      glowColor = const Color(0xFFC0C0C0);
    } else {
      icon = Icons.remove_circle_outline;
      gradient = const [Color(0xFFEF4444), Color(0xFFB91C1C)];
      glowColor = const Color(0xFFEF4444);
    }

    return Container(
      width: 110,
      height: 110,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: glowColor.withValues(alpha: 0.35),
            blurRadius: 28,
            spreadRadius: 8,
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: 56),
    );
  }

  // --- Heading ---

  Widget _buildHeading() {
    final String text;
    final Color color;

    if (isWinner) {
      text = 'VICTORY!';
      color = const Color(0xFFFFD700);
    } else {
      text = 'ELIMINATED';
      color = const Color(0xFFEF4444);
    }

    return Text(
      text,
      style: TextStyle(
        color: color,
        fontSize: 34,
        fontWeight: FontWeight.w800,
        letterSpacing: 2,
      ),
    );
  }

  // --- Placement Label ---

  Widget _buildPlacementLabel() {
    final suffix = _ordinalSuffix(placement);
    return Text(
      '$placement$suffix Place',
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.7),
        fontSize: 17,
        fontWeight: FontWeight.w500,
        letterSpacing: 2,
      ),
    );
  }

  // --- ELO Badge ---

  Widget _buildEloBadge() {
    // ELO data available from server
    if (eloDelta != null) {
      final isPositive = eloDelta! >= 0;
      final deltaText = isPositive ? '+$eloDelta' : '$eloDelta';
      final badgeColor = isPositive ? const Color(0xFF22C55E) : const Color(0xFFEF4444);
      final iconData = isPositive ? Icons.arrow_upward : Icons.arrow_downward;

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: badgeColor.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: badgeColor.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(iconData, color: badgeColor, size: 20),
            const SizedBox(width: 8),
            Text(
              deltaText,
              style: TextStyle(
                color: badgeColor,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (newElo != null) ...[
              const SizedBox(width: 12),
              Text(
                'ELO $newElo',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      );
    }

    // Waiting for server to calculate ELO
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            'Calculating ELO...',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // --- Chip Bonus Badge (ranked only) ---

  Widget _buildChipBonusBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF22C55E).withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF22C55E).withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.monetization_on, color: Color(0xFF22C55E), size: 20),
          const SizedBox(width: 8),
          Text(
            '+${chipBonus!} chips',
            style: const TextStyle(
              color: Color(0xFF22C55E),
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  // --- Stats Card ---

  Widget _buildStatsCard() {
    final durationStr = _formatDuration(duration);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.1),
        ),
      ),
      child: Column(
        children: [
          Text(
            'GAME STATS',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  icon: Icons.timer_outlined,
                  label: 'Duration',
                  value: durationStr,
                ),
              ),
              Expanded(
                child: _StatTile(
                  icon: Icons.style,
                  label: 'Hands',
                  value: '$handsPlayed',
                ),
              ),
              Expanded(
                child: _StatTile(
                  icon: Icons.trending_up,
                  label: 'Peak Chips',
                  value: formatChips(peakChips),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  icon: Icons.attach_money,
                  label: 'Buy-in',
                  value: buyIn == 0 ? 'FREE' : formatChips(buyIn),
                ),
              ),
              Expanded(
                child: _StatTile(
                  icon: Icons.people,
                  label: 'Players',
                  value: '$playerCount',
                ),
              ),
              Expanded(
                child: _StatTile(
                  icon: Icons.leaderboard,
                  label: 'Placement',
                  value: '$placement/$playerCount',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- Leave Button ---

  Widget _buildLeaveButton(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.pop(context),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFEF4444), Color(0xFFDC2626)],
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Center(
          child: Text(
            'BACK TO LOBBY',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              letterSpacing: 1,
            ),
          ),
        ),
      ),
    );
  }

  // --- Helpers ---

  String _ordinalSuffix(int n) {
    if (n >= 11 && n <= 13) return 'th';
    switch (n % 10) {
      case 1:
        return 'st';
      case 2:
        return 'nd';
      case 3:
        return 'rd';
      default:
        return 'th';
    }
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    if (minutes > 0) {
      return '${minutes}m ${seconds}s';
    }
    return '${seconds}s';
  }
}

// --- Stat Tile Widget ---

class _StatTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: Colors.white.withValues(alpha: 0.4), size: 18),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.4),
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
