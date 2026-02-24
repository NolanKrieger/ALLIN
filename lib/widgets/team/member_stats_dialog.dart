import 'package:flutter/material.dart';
import '../../models/team.dart';
import '../../services/user_preferences.dart';
import '../../services/user_service.dart';
import '../../widgets/common/skeleton_widgets.dart';

/// Dialog to show detailed member stats
class MemberStatsDialog extends StatefulWidget {
  final TeamMember member;
  final bool isMe;
  final Color teamColor;
  final UserService userService;

  const MemberStatsDialog({
    super.key,
    required this.member,
    required this.isMe,
    required this.teamColor,
    required this.userService,
  });

  @override
  State<MemberStatsDialog> createState() => _MemberStatsDialogState();
}

class _MemberStatsDialogState extends State<MemberStatsDialog> {
  Map<String, dynamic>? _stats;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    if (widget.isMe) {
      // Use local stats for current user
      setState(() {
        _stats = {
          'gamesPlayed': UserPreferences.gamesPlayed,
          'gamesWon': UserPreferences.gamesWon,
          'handsPlayed': UserPreferences.handsPlayed,
          'handsWon': UserPreferences.handsWon,
          'totalChipsWon': UserPreferences.totalChipsWon,
          'biggestPot': UserPreferences.biggestPot,
          'allInsWon': UserPreferences.allInsWon,
          'sitAndGoWins': UserPreferences.sitAndGoWins,
          'bestWinStreak': UserPreferences.bestWinStreak,
          'royalFlushes': UserPreferences.royalFlushes,
          'straightFlushes': UserPreferences.straightFlushes,
          'fourOfKinds': UserPreferences.fourOfKinds,
          'fullHouses': UserPreferences.fullHouses,
          'flushes': UserPreferences.flushes,
          'straights': UserPreferences.straights,
          'chips': UserPreferences.chips,
        };
        _isLoading = false;
      });
    } else {
      // Fetch stats from Firestore for other users
      final stats = await widget.userService.getUserStatsById(widget.member.uid);
      if (mounted) {
        setState(() {
          _stats = stats;
          _isLoading = false;
        });
      }
    }
  }

  String _formatNumber(int value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}M';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}K';
    }
    return value.toString();
  }

  String _formatDate(DateTime date) {
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 380,
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFF161616),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: widget.teamColor.withValues(alpha: 0.3), width: 1.5),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    widget.teamColor.withValues(alpha: 0.15),
                    widget.teamColor.withValues(alpha: 0.05),
                  ],
                ),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      // Avatar
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              widget.teamColor,
                              widget.teamColor.withValues(alpha: 0.6),
                            ],
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            widget.member.displayName.isNotEmpty ? widget.member.displayName[0].toUpperCase() : '?',
                            style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Name and role
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    widget.member.displayName,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (widget.member.rankIcon.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  Text(widget.member.rankIcon, style: const TextStyle(fontSize: 16)),
                                ],
                                if (widget.isMe) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: widget.teamColor.withValues(alpha: 0.3),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'You',
                                      style: TextStyle(
                                        color: widget.teamColor,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: widget.member.rank == 'captain'
                                    ? const Color(0xFFD4AF37).withValues(alpha: 0.2)
                                    : widget.member.rank == 'officer'
                                        ? const Color(0xFF3B82F6).withValues(alpha: 0.2)
                                        : Colors.white.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                widget.member.rankDisplayName,
                                style: TextStyle(
                                  color: widget.member.rank == 'captain'
                                      ? const Color(0xFFD4AF37)
                                      : widget.member.rank == 'officer'
                                          ? const Color(0xFF3B82F6)
                                          : Colors.white.withValues(alpha: 0.6),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Close button
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(Icons.close_rounded, color: Colors.white.withValues(alpha: 0.6), size: 20),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Joined date
                  Row(
                    children: [
                      Icon(Icons.calendar_today_rounded, color: Colors.white.withValues(alpha: 0.4), size: 14),
                      const SizedBox(width: 6),
                      Text(
                        'Joined ${_formatDate(widget.member.joinedAt)}',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Stats content
            Flexible(
              child: _isLoading
                  ? Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Row(
                            children: const [
                              Expanded(child: SkeletonBox(width: double.infinity, height: 80)),
                              SizedBox(width: 10),
                              Expanded(child: SkeletonBox(width: double.infinity, height: 80)),
                            ],
                          ),
                          const SizedBox(height: 10),
                          const SkeletonBox(width: double.infinity, height: 60, borderRadius: 14),
                          const SizedBox(height: 16),
                          const SkeletonText(width: 120),
                          const SizedBox(height: 10),
                          Row(
                            children: const [
                              Expanded(child: SkeletonBox(width: double.infinity, height: 80)),
                              SizedBox(width: 10),
                              Expanded(child: SkeletonBox(width: double.infinity, height: 80)),
                            ],
                          ),
                        ],
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Primary stats row
                          Row(
                            children: [
                              Expanded(
                                child: _buildStatCard(
                                  icon: Icons.emoji_events_rounded,
                                  iconColor: const Color(0xFFD4AF37),
                                  value: _formatNumber(_stats?['gamesWon'] ?? 0),
                                  label: 'Games Won',
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _buildStatCard(
                                  icon: Icons.sports_esports_rounded,
                                  iconColor: const Color(0xFF3B82F6),
                                  value: _formatNumber(_stats?['gamesPlayed'] ?? 0),
                                  label: 'Games Played',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          // Win rate
                          _buildWideStatCard(
                            icon: Icons.trending_up_rounded,
                            iconColor: const Color(0xFF10B981),
                            value: _calculateWinRate(),
                            label: 'Win Rate',
                          ),
                          const SizedBox(height: 16),
                          // Section: Chips & Earnings
                          _buildSectionHeader('Chips & Earnings'),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _buildStatCard(
                                  icon: Icons.account_balance_wallet_rounded,
                                  iconColor: const Color(0xFF22C55E),
                                  value: _formatNumber(_stats?['totalChipsWon'] ?? 0),
                                  label: 'Total Won',
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _buildStatCard(
                                  icon: Icons.local_fire_department_rounded,
                                  iconColor: const Color(0xFFEF4444),
                                  value: _formatNumber(_stats?['biggestPot'] ?? 0),
                                  label: 'Biggest Pot',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _buildStatCard(
                                  icon: Icons.casino_rounded,
                                  iconColor: const Color(0xFFF59E0B),
                                  value: _formatNumber(_stats?['allInsWon'] ?? 0),
                                  label: 'All-Ins Won',
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _buildStatCard(
                                  icon: Icons.military_tech_rounded,
                                  iconColor: const Color(0xFF8B5CF6),
                                  value: _formatNumber(_stats?['sitAndGoWins'] ?? 0),
                                  label: 'Sit & Go Wins',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          // Section: Hands & Streaks
                          _buildSectionHeader('Hands & Streaks'),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _buildStatCard(
                                  icon: Icons.style_rounded,
                                  iconColor: const Color(0xFF06B6D4),
                                  value: _formatNumber(_stats?['handsPlayed'] ?? 0),
                                  label: 'Hands Played',
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _buildStatCard(
                                  icon: Icons.whatshot_rounded,
                                  iconColor: const Color(0xFFEC4899),
                                  value: _formatNumber(_stats?['bestWinStreak'] ?? 0),
                                  label: 'Best Streak',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          // Section: Premium Hands
                          _buildSectionHeader('Premium Hands'),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _buildMiniStatChip('👑', _stats?['royalFlushes'] ?? 0, 'Royal Flush'),
                              _buildMiniStatChip('🔥', _stats?['straightFlushes'] ?? 0, 'Str. Flush'),
                              _buildMiniStatChip('🎰', _stats?['fourOfKinds'] ?? 0, 'Four of a Kind'),
                              _buildMiniStatChip('🏠', _stats?['fullHouses'] ?? 0, 'Full House'),
                              _buildMiniStatChip('🎴', _stats?['flushes'] ?? 0, 'Flush'),
                              _buildMiniStatChip('📈', _stats?['straights'] ?? 0, 'Straight'),
                            ],
                          ),
                          const SizedBox(height: 16),
                          // Team contribution
                          _buildWideStatCard(
                            icon: Icons.groups_rounded,
                            iconColor: widget.teamColor,
                            value: _formatNumber(widget.member.totalWinnings),
                            label: 'Team Contribution (Chips)',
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

  String _calculateWinRate() {
    final gamesPlayed = _stats?['gamesPlayed'] ?? 0;
    final gamesWon = _stats?['gamesWon'] ?? 0;
    if (gamesPlayed == 0) return '0%';
    final rate = (gamesWon / gamesPlayed * 100);
    return '${rate.toStringAsFixed(1)}%';
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.6),
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required Color iconColor,
    required String value,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: iconColor, size: 16),
              ),
              const Spacer(),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildWideStatCard({
    required IconData icon,
    required Color iconColor,
    required String value,
    required String label,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: iconColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: iconColor.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
              ),
              Text(
                label,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMiniStatChip(String emoji, int count, String tooltip) {
    return Tooltip(
      message: tooltip,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 14)),
            const SizedBox(width: 6),
            Text(
              count.toString(),
              style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
