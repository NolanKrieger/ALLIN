import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../services/user_preferences.dart';
import '../../services/currency_service.dart';
import 'graph_painters.dart';

// ============================================================================
// DIALOGS
// ============================================================================

class StatisticsDialog extends StatefulWidget {
  const StatisticsDialog();

  @override
  State<StatisticsDialog> createState() => StatisticsDialogState();
}

class StatisticsDialogState extends State<StatisticsDialog> {
  bool _showEloGraph = false;
  String _graphTimeRange = '7D';
  StreamSubscription? _statsSub;

  @override
  void initState() {
    super.initState();
    _statsSub = UserPreferences.statsChanged.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _statsSub?.cancel();
    super.dispose();
  }

  String _getTimeRangeLabel() {
    switch (_graphTimeRange) {
      case '7D':
        return '7 Days';
      case '1M':
        return '1 Month';
      case '6M':
        return '6 Months';
      case '1Y':
        return '1 Year';
      case 'ALL':
        return 'All Time';
      default:
        return '7 Days';
    }
  }

  /// Normalize raw history values to 0-1 range for the graph painter
  List<double> _normalizeData(List<(DateTime, int)> history) {
    if (history.isEmpty) return [];
    if (history.length == 1) return [0.5];

    final values = history.map((e) => e.$2.toDouble()).toList();
    final minVal = values.reduce(min);
    final maxVal = values.reduce(max);
    final range = maxVal - minVal;

    if (range == 0) return List.filled(values.length, 0.5);

    // Add 10% padding so line doesn't touch top/bottom edges
    return values.map((v) => 0.05 + 0.9 * ((v - minVal) / range)).toList();
  }

  /// Get the active graph data (chip or elo) normalized for the painter
  List<double> _getGraphData() {
    final history = _showEloGraph
        ? UserPreferences.getEloHistory(_graphTimeRange)
        : UserPreferences.getChipHistory(_graphTimeRange);
    return _normalizeData(history);
  }

  /// Generate x-axis labels from actual history timestamps
  List<String> _getXAxisLabels() {
    final history = _showEloGraph
        ? UserPreferences.getEloHistory(_graphTimeRange)
        : UserPreferences.getChipHistory(_graphTimeRange);

    if (history.isEmpty) return _getFallbackLabels();

    // Pick up to 5 evenly-spaced labels from the data
    const maxLabels = 5;
    final count = history.length;
    if (count <= maxLabels) {
      return history.map((e) => _formatLabel(e.$1)).toList();
    }

    final labels = <String>[];
    for (int i = 0; i < maxLabels; i++) {
      final index = (i * (count - 1) / (maxLabels - 1)).round();
      labels.add(_formatLabel(history[index].$1));
    }
    return labels;
  }

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  String _formatLabel(DateTime dt) {
    switch (_graphTimeRange) {
      case '7D':
        return _weekdays[dt.weekday - 1];
      case '1M':
        return '${_months[dt.month - 1]} ${dt.day}';
      case '6M':
      case '1Y':
        return _months[dt.month - 1];
      case 'ALL':
        return '${_months[dt.month - 1]} ${dt.year % 100}';
      default:
        return _weekdays[dt.weekday - 1];
    }
  }

  /// Fallback labels when there's no history data yet
  List<String> _getFallbackLabels() {
    final now = DateTime.now();
    switch (_graphTimeRange) {
      case '7D':
        return List.generate(7, (i) {
          final day = now.subtract(Duration(days: 6 - i));
          return ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][day.weekday - 1];
        });
      case '1M':
        return ['Week 1', 'Week 2', 'Week 3', 'Week 4'];
      case '6M':
        return List.generate(6, (i) {
          final month = DateTime(now.year, now.month - 5 + i);
          return _months[month.month - 1];
        });
      case '1Y':
        return ['Q1', 'Q2', 'Q3', 'Q4'];
      case 'ALL':
        return ['Start', 'Now'];
      default:
        return ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    }
  }

  Widget _buildTimeRangeSelector() {
    return PopupMenuButton<String>(
      onSelected: (value) {
        setState(() {
          _graphTimeRange = value;
        });
      },
      offset: const Offset(0, 30),
      color: const Color(0xFF1E1E1E),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _getTimeRangeLabel(),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.8),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.keyboard_arrow_down, size: 14, color: Colors.white.withValues(alpha: 0.5)),
          ],
        ),
      ),
      itemBuilder: (context) => [
        _buildTimeRangeOption('7D', '7 Days'),
        _buildTimeRangeOption('1M', '1 Month'),
        _buildTimeRangeOption('6M', '6 Months'),
        _buildTimeRangeOption('1Y', '1 Year'),
        _buildTimeRangeOption('ALL', 'All Time'),
      ],
    );
  }

  PopupMenuItem<String> _buildTimeRangeOption(String value, String label) {
    final isSelected = _graphTimeRange == value;
    return PopupMenuItem<String>(
      value: value,
      height: 36,
      child: Row(
        children: [
          Icon(
            isSelected ? Icons.check_circle : Icons.circle_outlined,
            size: 16,
            color: isSelected ? const Color(0xFF00D46A) : Colors.white.withValues(alpha: 0.3),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.7),
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroStatCard(String value, String label, IconData icon, Color color, String suffix) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 10),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildMiniStatCard(IconData icon, String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 10)),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailStat(String label, String value) {
    return Column(
      children: [
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 10)),
      ],
    );
  }

  Widget _buildHandBarFromStats(String hand, int count, int total, Color color) {
    final percentage = total > 0 ? (count / total * 100) : 0.0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 90,
            child: Text(
              hand,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 10),
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                Container(
                  height: 8,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                FractionallySizedBox(
                  widthFactor: (percentage / 100).clamp(0.0, 1.0),
                  child: Container(
                    height: 8,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [color.withValues(alpha: 0.8), color],
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 30,
            child: Text(
              '$count',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 10),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final graphData = _getGraphData();
    final xLabels = _getXAxisLabels();

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 700),
        decoration: BoxDecoration(
          color: const Color(0xFF141414),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.06))),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Center(child: Icon(Icons.analytics_rounded, color: Colors.white, size: 22)),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Statistics',
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Icon(Icons.close_rounded, color: Colors.white.withValues(alpha: 0.5), size: 24),
                  ),
                ],
              ),
            ),
            // Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    // Hero Stats Row
                    Row(
                      children: [
                        Expanded(
                            child: _buildHeroStatCard(CurrencyService.formatChips(UserPreferences.gamesPlayed),
                                'Total Games', Icons.sports_esports, const Color(0xFF6366F1), '')),
                        const SizedBox(width: 8),
                        Expanded(
                            child: _buildHeroStatCard(CurrencyService.formatChips(UserPreferences.gamesWon), 'Wins',
                                Icons.emoji_events, const Color(0xFF10B981), '')),
                        const SizedBox(width: 8),
                        Expanded(
                            child: _buildHeroStatCard('${UserPreferences.winRate.toStringAsFixed(1)}%', 'Win Rate',
                                Icons.trending_up, const Color(0xFFFFBB00), '')),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Quick Stats
                    Row(
                      children: [
                        Expanded(
                            child: _buildMiniStatCard(Icons.local_fire_department, 'Best Streak',
                                '${UserPreferences.bestWinStreak}', const Color(0xFFFF6B35))),
                        const SizedBox(width: 8),
                        Expanded(
                            child: _buildMiniStatCard(Icons.monetization_on, 'Biggest Pot',
                                CurrencyService.formatChips(UserPreferences.biggestPot), const Color(0xFFFFBB00))),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Graph Card with Toggle & Time Range
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.03),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Graph Header with Toggle & Time Range
                          Row(
                            children: [
                              // Chips/Elo Toggle
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    GestureDetector(
                                      onTap: () => setState(() => _showEloGraph = false),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: !_showEloGraph
                                              ? const Color(0xFF00D46A).withValues(alpha: 0.2)
                                              : Colors.transparent,
                                          borderRadius: BorderRadius.circular(6),
                                          border: !_showEloGraph
                                              ? Border.all(color: const Color(0xFF00D46A).withValues(alpha: 0.5))
                                              : null,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.monetization_on,
                                                size: 14,
                                                color: !_showEloGraph
                                                    ? const Color(0xFF00D46A)
                                                    : Colors.white.withValues(alpha: 0.4)),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Chips',
                                              style: TextStyle(
                                                color: !_showEloGraph
                                                    ? const Color(0xFF00D46A)
                                                    : Colors.white.withValues(alpha: 0.4),
                                                fontSize: 11,
                                                fontWeight: !_showEloGraph ? FontWeight.w600 : FontWeight.w400,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () => setState(() => _showEloGraph = true),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: _showEloGraph
                                              ? const Color(0xFF6366F1).withValues(alpha: 0.2)
                                              : Colors.transparent,
                                          borderRadius: BorderRadius.circular(6),
                                          border: _showEloGraph
                                              ? Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.5))
                                              : null,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.show_chart,
                                                size: 14,
                                                color: _showEloGraph
                                                    ? const Color(0xFF6366F1)
                                                    : Colors.white.withValues(alpha: 0.4)),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Elo',
                                              style: TextStyle(
                                                color: _showEloGraph
                                                    ? const Color(0xFF6366F1)
                                                    : Colors.white.withValues(alpha: 0.4),
                                                fontSize: 11,
                                                fontWeight: _showEloGraph ? FontWeight.w600 : FontWeight.w400,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Spacer(),
                              // Time Range Selector
                              _buildTimeRangeSelector(),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Graph Title with change indicator
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _showEloGraph ? 'Elo Progress' : 'Chip Balance',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.7),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: (_showEloGraph ? const Color(0xFF6366F1) : const Color(0xFF10B981))
                                      .withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.arrow_upward,
                                      size: 10,
                                      color: _showEloGraph ? const Color(0xFF6366F1) : const Color(0xFF10B981),
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      _showEloGraph
                                          ? '${UserPreferences.eloRating} ELO'
                                          : '+${CurrencyService.formatChips(UserPreferences.totalChipsWon)}',
                                      style: TextStyle(
                                        color: _showEloGraph ? const Color(0xFF6366F1) : const Color(0xFF10B981),
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          // The Graph
                          SizedBox(
                            height: 100,
                            child: CustomPaint(
                              size: const Size(double.infinity, 100),
                              painter: _showEloGraph
                                  ? EloGraphPainter(data: graphData)
                                  : AdvancedChipGraphPainter(data: graphData),
                            ),
                          ),
                          const SizedBox(height: 8),
                          // X-axis labels
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: xLabels
                                .map((label) => Text(
                                      label,
                                      style: TextStyle(
                                        color: Colors.white.withValues(alpha: 0.3),
                                        fontSize: 10,
                                      ),
                                    ))
                                .toList(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Detailed Stats
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.03),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Game Stats',
                              style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.7),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600)),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                  child: _buildDetailStat(
                                      'Hands Played', CurrencyService.formatChips(UserPreferences.handsPlayed))),
                              Expanded(
                                  child: _buildDetailStat(
                                      'Hands Won', CurrencyService.formatChips(UserPreferences.handsWon))),
                              Expanded(
                                  child: _buildDetailStat(
                                      'All-Ins Won', CurrencyService.formatChips(UserPreferences.allInsWon))),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(child: _buildDetailStat('Win Streak', '${UserPreferences.currentWinStreak}')),
                              Expanded(child: _buildDetailStat('Sit & Go Wins', '${UserPreferences.sitAndGoWins}')),
                              Expanded(child: _buildDetailStat('Daily Claims', '${UserPreferences.dailyBonusClaims}')),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Hand Stats
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.03),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Winning Hands',
                                  style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.7),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF6366F1).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text('${UserPreferences.handsWon} total',
                                    style: const TextStyle(
                                        color: Color(0xFF6366F1), fontSize: 10, fontWeight: FontWeight.w600)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _buildHandBarFromStats('High Card', UserPreferences.highCards, UserPreferences.handsWon,
                              const Color(0xFF64748B)),
                          _buildHandBarFromStats(
                              'One Pair', UserPreferences.onePairs, UserPreferences.handsWon, const Color(0xFF3B82F6)),
                          _buildHandBarFromStats(
                              'Two Pair', UserPreferences.twoPairs, UserPreferences.handsWon, const Color(0xFF8B5CF6)),
                          _buildHandBarFromStats('Three of a Kind', UserPreferences.threeOfKinds,
                              UserPreferences.handsWon, const Color(0xFFEC4899)),
                          _buildHandBarFromStats(
                              'Straight', UserPreferences.straights, UserPreferences.handsWon, const Color(0xFFFFBB00)),
                          _buildHandBarFromStats(
                              'Flush', UserPreferences.flushes, UserPreferences.handsWon, const Color(0xFF22C55E)),
                          _buildHandBarFromStats('Full House', UserPreferences.fullHouses, UserPreferences.handsWon,
                              const Color(0xFF3B82F6)),
                          _buildHandBarFromStats('Four of a Kind', UserPreferences.fourOfKinds,
                              UserPreferences.handsWon, const Color(0xFF8B5CF6)),
                          _buildHandBarFromStats('Straight Flush', UserPreferences.straightFlushes,
                              UserPreferences.handsWon, const Color(0xFFEC4899)),
                          _buildHandBarFromStats('Royal Flush', UserPreferences.royalFlushes, UserPreferences.handsWon,
                              const Color(0xFFFFD700)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
