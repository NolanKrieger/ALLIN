import 'package:flutter/material.dart';

/// A stateful widget that displays stats graph card with Elo chart,
/// time range selector, mini stat cards, and hand bars.
class ProfileStatsGraphWidget extends StatefulWidget {
  const ProfileStatsGraphWidget({super.key});

  @override
  State<ProfileStatsGraphWidget> createState() => _ProfileStatsGraphWidgetState();
}

class _ProfileStatsGraphWidgetState extends State<ProfileStatsGraphWidget> {
  String _graphTimeRange = '7D';

  @override
  Widget build(BuildContext context) {
    // This widget is currently unused as a standalone widget,
    // but the helper methods below are available for composition.
    return const SizedBox.shrink();
  }

  // ignore: unused_element
  Widget _buildHeroStatCard(String value, String label, IconData icon, Color color, String trend) {
    final isPositive = trend.startsWith('+');
    final hasTrend = trend.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: 0.15),
            color.withValues(alpha: 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: color, size: 16),
              if (hasTrend)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    color: isPositive
                        ? const Color(0xFF10B981).withValues(alpha: 0.2)
                        : const Color(0xFFEF4444).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    trend,
                    style: TextStyle(
                      color: isPositive ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // ignore: unused_element
  Widget _buildTimeRangeSelector() {
    return PopupMenuButton<String>(
      onSelected: (value) => setState(() => _graphTimeRange = value),
      offset: const Offset(0, 36),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      color: const Color(0xFF1E1E1E),
      itemBuilder: (context) => [
        _buildTimeMenuItem('7D', 'Last 7 Days'),
        _buildTimeMenuItem('1M', 'Last Month'),
        _buildTimeMenuItem('6M', 'Last 6 Months'),
        _buildTimeMenuItem('1Y', 'Last Year'),
        _buildTimeMenuItem('ALL', 'All Time'),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _getTimeRangeLabel(_graphTimeRange),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.keyboard_arrow_down, color: Colors.white.withValues(alpha: 0.5), size: 16),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<String> _buildTimeMenuItem(String value, String label) {
    final isSelected = _graphTimeRange == value;
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          if (isSelected) const Icon(Icons.check, color: Color(0xFF6366F1), size: 16) else const SizedBox(width: 16),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: isSelected ? const Color(0xFF6366F1) : Colors.white.withValues(alpha: 0.8),
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  String _getTimeRangeLabel(String value) {
    switch (value) {
      case '7D':
        return 'Last 7 Days';
      case '1M':
        return 'Last Month';
      case '6M':
        return 'Last 6 Months';
      case '1Y':
        return 'Last Year';
      case 'ALL':
        return 'All Time';
      default:
        return 'Last 7 Days';
    }
  }

  // ignore: unused_element
  List<String> _getXAxisLabels() {
    switch (_graphTimeRange) {
      case '7D':
        return ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      case '1M':
        return ['Week 1', 'Week 2', 'Week 3', 'Week 4'];
      case '6M':
        return ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun'];
      case '1Y':
        return ['J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'];
      case 'ALL':
        return ['2023', '2024', '2025'];
      default:
        return ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    }
  }

  // ignore: unused_element
  Widget _buildLegendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.5),
            fontSize: 10,
          ),
        ),
      ],
    );
  }

  // ignore: unused_element
  Widget _buildMiniStatCard(IconData icon, String label, String value, Color accentColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.05),
            Colors.white.withValues(alpha: 0.02),
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Icon(icon, color: accentColor, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.4),
                    fontSize: 9,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    color: accentColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Builds a hand bar showing hand distribution statistics.
Widget buildHandBar(String hand, double percentage, String count, Color color) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              hand,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              count,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.4),
                fontSize: 10,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Stack(
          children: [
            Container(
              height: 6,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            FractionallySizedBox(
              widthFactor: percentage,
              child: Container(
                height: 6,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color, color.withValues(alpha: 0.7)],
                  ),
                  borderRadius: BorderRadius.circular(3),
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.4),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

/// Build hand bar from actual stats data.
// ignore: unused_element
Widget buildHandBarFromStats(String hand, int count, int total, Color color) {
  final percentage = total > 0 ? (count / total).clamp(0.0, 1.0) : 0.0;
  return buildHandBar(hand, percentage, '$count', color);
}

// ignore: unused_element
Widget buildDetailStat(String label, String value) {
  return Column(
    children: [
      Text(
        value,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        label,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.4),
          fontSize: 10,
        ),
        textAlign: TextAlign.center,
      ),
    ],
  );
}
