import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/user_preferences.dart';
import '../../utils/responsive_utils.dart';

// ============================================================================
// ACHIEVEMENT CARD - TIERED SYSTEM
// ============================================================================

// Tier data for achievements
class TierInfo {
  final String name;
  final Color color;
  final List<Color> gradient;
  final IconData icon;
  final int requirement;

  const TierInfo(this.name, this.color, this.gradient, this.icon, this.requirement);
}

class AchievementData {
  final String id;
  final String title;
  final String description;
  final String category;
  final IconData icon;
  final List<int> tierRequirements; // Requirements for each tier
  final int currentProgress;
  final int currentTier; // 0 = none, 1 = bronze, 2 = silver, etc.

  const AchievementData({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.icon,
    required this.tierRequirements,
    this.currentProgress = 0,
    this.currentTier = 0,
  });
}

class AchievementCard extends StatelessWidget {
  final AchievementData data;

  const AchievementCard({required this.data, super.key});

  // Tier definitions with colors matching the image
  static const List<TierInfo> tiers = [
    TierInfo('Bronze', Color(0xFFE8A04E), [Color(0xFFE8A04E), Color(0xFFB06228)], Icons.military_tech_rounded, 0),
    TierInfo('Silver', Color(0xFFD8D8E8), [Color(0xFFD8D8E8), Color(0xFFA0A0B8)], Icons.military_tech_rounded, 1),
    TierInfo('Gold', Color(0xFFFFE23D), [Color(0xFFFFE23D), Color(0xFFEEC030)], Icons.military_tech_rounded, 2),
    TierInfo('Platinum', Color(0xFFE5E4E2), [Color(0xFFE5E4E2), Color(0xFFB8B8B8)], Icons.military_tech_rounded, 3),
    TierInfo('Diamond', Color(0xFFB9F2FF), [Color(0xFFB9F2FF), Color(0xFF00CED1)], Icons.diamond_rounded, 4),
    TierInfo('Champion', Color(0xFFFF6B6B), [Color(0xFFFF6B6B), Color(0xFFEE5253)], Icons.emoji_events_rounded, 5),
    TierInfo('Legend', Color(0xFFDA70D6), [Color(0xFFDA70D6), Color(0xFF9932CC)], Icons.auto_awesome_rounded, 6),
  ];

  TierInfo? get currentTierInfo => data.currentTier > 0 ? tiers[data.currentTier - 1] : null;
  TierInfo? get nextTierInfo => data.currentTier < 7 ? tiers[data.currentTier] : null;

  int get nextTierRequirement => data.currentTier < data.tierRequirements.length
      ? data.tierRequirements[data.currentTier]
      : data.tierRequirements.last;

  double get progressToNextTier {
    if (data.currentTier >= 7) return 1.0;
    final prevReq = data.currentTier > 0 ? data.tierRequirements[data.currentTier - 1] : 0;
    final nextReq = nextTierRequirement;
    if (nextReq <= prevReq) return 1.0;
    return ((data.currentProgress - prevReq) / (nextReq - prevReq)).clamp(0.0, 1.0);
  }

  // 20 Tiered Achievements
  static const List<AchievementData> _achievements = [
    // Hands Category
    AchievementData(
      id: 'hands_won',
      title: 'Hand Winner',
      description: 'Win poker hands',
      category: 'hands',
      icon: Icons.style_rounded,
      tierRequirements: [10, 50, 150, 500, 1500, 5000, 15000],
    ),
    AchievementData(
      id: 'flush',
      title: 'Flush Master',
      description: 'Hit flushes',
      category: 'hands',
      icon: Icons.water_drop_rounded,
      tierRequirements: [1, 5, 15, 50, 150, 500, 1500],
    ),
    AchievementData(
      id: 'straight',
      title: 'Straight Shooter',
      description: 'Hit straights',
      category: 'hands',
      icon: Icons.linear_scale_rounded,
      tierRequirements: [1, 5, 15, 50, 150, 500, 1500],
    ),
    AchievementData(
      id: 'full_house',
      title: 'Full House',
      description: 'Hit full houses',
      category: 'hands',
      icon: Icons.home_rounded,
      tierRequirements: [1, 3, 10, 30, 100, 300, 1000],
    ),

    // Wins Category
    AchievementData(
      id: 'games_won',
      title: 'Winner',
      description: 'Win games',
      category: 'wins',
      icon: Icons.emoji_events_rounded,
      tierRequirements: [1, 10, 50, 150, 500, 1500, 5000],
    ),
    AchievementData(
      id: 'win_streak',
      title: 'Hot Streak',
      description: 'Win hands in a row',
      category: 'wins',
      icon: Icons.local_fire_department_rounded,
      tierRequirements: [3, 5, 7, 10, 15, 20, 30],
    ),
    AchievementData(
      id: 'tournaments',
      title: 'Tournament Pro',
      description: 'Win Sit & Go tournaments',
      category: 'wins',
      icon: Icons.workspace_premium_rounded,
      tierRequirements: [1, 5, 15, 50, 150, 500, 1500],
    ),
    AchievementData(
      id: 'all_in',
      title: 'All In Master',
      description: 'Win all-in hands',
      category: 'wins',
      icon: Icons.casino_rounded,
      tierRequirements: [5, 25, 75, 250, 750, 2500, 7500],
    ),

    // Chips Category
    AchievementData(
      id: 'chip_earner',
      title: 'Chip Collector',
      description: 'Earn chips total',
      category: 'chips',
      icon: Icons.paid_rounded,
      tierRequirements: [10000, 100000, 1000000, 10000000, 100000000, 500000000, 1000000000],
    ),
    AchievementData(
      id: 'big_pot',
      title: 'Big Winner',
      description: 'Win chips in a single hand',
      category: 'chips',
      icon: Icons.monetization_on_rounded,
      tierRequirements: [5000, 25000, 100000, 500000, 2000000, 10000000, 50000000],
    ),
    AchievementData(
      id: 'daily_bonus',
      title: 'Daily Devotee',
      description: 'Claim daily bonuses',
      category: 'chips',
      icon: Icons.calendar_today_rounded,
      tierRequirements: [7, 30, 90, 180, 365, 730, 1095],
    ),
    AchievementData(
      id: 'wheel_spin',
      title: 'Lucky Spinner',
      description: 'Spin the wheel',
      category: 'chips',
      icon: Icons.refresh_rounded,
      tierRequirements: [10, 50, 150, 500, 1500, 5000, 15000],
    ),

    // Social Category
    AchievementData(
      id: 'friends',
      title: 'Social Butterfly',
      description: 'Add friends',
      category: 'social',
      icon: Icons.people_rounded,
      tierRequirements: [1, 5, 15, 30, 50, 100, 200],
    ),
    AchievementData(
      id: 'multiplayer',
      title: 'Table Regular',
      description: 'Play multiplayer games',
      category: 'social',
      icon: Icons.groups_rounded,
      tierRequirements: [10, 50, 150, 500, 1500, 5000, 15000],
    ),
    AchievementData(
      id: 'team',
      title: 'Team Player',
      description: 'Earn team XP',
      category: 'social',
      icon: Icons.shield_rounded,
      tierRequirements: [100, 500, 2000, 10000, 50000, 200000, 1000000],
    ),
    AchievementData(
      id: 'gifter',
      title: 'Generous',
      description: 'Send gifts',
      category: 'social',
      icon: Icons.card_giftcard_rounded,
      tierRequirements: [1, 5, 15, 50, 150, 500, 1500],
    ),

    // Skills Category
    AchievementData(
      id: 'bluffer',
      title: 'Bluff Master',
      description: 'Win with bluffs',
      category: 'skills',
      icon: Icons.theater_comedy_rounded,
      tierRequirements: [5, 25, 75, 250, 750, 2500, 7500],
    ),
    AchievementData(
      id: 'folder',
      title: 'Discipline',
      description: 'Fold hands',
      category: 'skills',
      icon: Icons.pan_tool_rounded,
      tierRequirements: [50, 250, 750, 2500, 7500, 25000, 75000],
    ),

    // Special Category
    AchievementData(
      id: 'level',
      title: 'Leveler',
      description: 'Reach levels',
      category: 'special',
      icon: Icons.arrow_upward_rounded,
      tierRequirements: [5, 15, 30, 50, 75, 100, 150],
    ),
    AchievementData(
      id: 'play_time',
      title: 'Veteran',
      description: 'Play hours',
      category: 'special',
      icon: Icons.access_time_rounded,
      tierRequirements: [1, 10, 50, 150, 500, 1500, 5000],
    ),
  ];

  factory AchievementCard.fromIndex(int index) {
    final baseData = _achievements[index];
    // Get real progress from UserPreferences
    final progress = UserPreferences.getAchievementProgress(baseData.id);
    // Calculate current tier based on progress
    int tier = 0;
    for (int i = 0; i < baseData.tierRequirements.length; i++) {
      if (progress >= baseData.tierRequirements[i]) {
        tier = i + 1;
      } else {
        break;
      }
    }
    // Create new data with real progress
    final dataWithProgress = AchievementData(
      id: baseData.id,
      title: baseData.title,
      description: baseData.description,
      category: baseData.category,
      icon: baseData.icon,
      tierRequirements: baseData.tierRequirements,
      currentProgress: progress,
      currentTier: tier,
    );
    return AchievementCard(data: dataWithProgress);
  }

  /// Count how many achievements have at least bronze tier unlocked.
  static int get unlockedCount {
    int count = 0;
    for (final a in _achievements) {
      final progress = UserPreferences.getAchievementProgress(a.id);
      if (a.tierRequirements.isNotEmpty && progress >= a.tierRequirements[0]) {
        count++;
      }
    }
    return count;
  }

  static int get totalCount => _achievements.length;

  void _showAchievementDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: ResponsiveUtils.dialogWidth(context, maxWidth: 320),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF1A1A2E), Color(0xFF0F0F1A)],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: currentTierInfo?.color.withValues(alpha: 0.5) ?? Colors.white.withValues(alpha: 0.1),
              width: 2,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header with category
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      (currentTierInfo?.color ?? Colors.white).withValues(alpha: 0.2),
                      (currentTierInfo?.color ?? Colors.white).withValues(alpha: 0.05),
                    ],
                  ),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(18),
                    topRight: Radius.circular(18),
                  ),
                ),
                child: Column(
                  children: [
                    Icon(data.icon, color: Colors.white.withValues(alpha: 0.6), size: 16),
                    const SizedBox(height: 4),
                    Text(
                      data.category.toUpperCase(),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.5),
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 2,
                      ),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    // Achievement icon
                    Container(
                      width: 70,
                      height: 70,
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          colors: currentTierInfo != null
                              ? [
                                  currentTierInfo!.color.withValues(alpha: 0.3),
                                  currentTierInfo!.color.withValues(alpha: 0.1)
                                ]
                              : [Colors.white.withValues(alpha: 0.1), Colors.white.withValues(alpha: 0.03)],
                        ),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: currentTierInfo?.color ?? Colors.white.withValues(alpha: 0.15),
                          width: 2,
                        ),
                      ),
                      child: Center(
                        child: Icon(
                          data.icon,
                          size: 32,
                          color: currentTierInfo?.color ?? Colors.white.withValues(alpha: 0.3),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Title
                    Text(
                      data.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      data.description,
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),

                    // Tier progress row
                    SizedBox(
                      height: 56,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: List.generate(7, (i) {
                          final tier = tiers[i];
                          final isUnlocked = data.currentTier > i;
                          final isCurrent = data.currentTier == i + 1;
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: isUnlocked || isCurrent
                                      ? tier.color.withValues(alpha: 0.2)
                                      : Colors.white.withValues(alpha: 0.03),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isUnlocked || isCurrent
                                        ? tier.color.withValues(alpha: 0.5)
                                        : Colors.white.withValues(alpha: 0.08),
                                    width: isCurrent ? 2 : 1,
                                  ),
                                  boxShadow: isCurrent
                                      ? [
                                          BoxShadow(color: tier.color.withValues(alpha: 0.4), blurRadius: 8),
                                        ]
                                      : null,
                                ),
                                child: Center(
                                  child: _buildTierMedalIcon(tier, isUnlocked || isCurrent, 18),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                tier.name.substring(0, 1),
                                style: TextStyle(
                                  color: isUnlocked || isCurrent ? tier.color : Colors.white.withValues(alpha: 0.3),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          );
                        }),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Progress info
                    if (data.currentTier < 7) ...[
                      Text(
                        'Progress to ${nextTierInfo?.name ?? "Max"}',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 11),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: progressToNextTier,
                                backgroundColor: Colors.white.withValues(alpha: 0.1),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  nextTierInfo?.color ?? Colors.white,
                                ),
                                minHeight: 8,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '${data.currentProgress} / $nextTierRequirement',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.6),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ] else
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: tiers[6].gradient),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'MAX TIER REACHED',
                          style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                      ),
                  ],
                ),
              ),

              // Close button
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.06))),
                ),
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.only(
                        bottomLeft: Radius.circular(18),
                        bottomRight: Radius.circular(18),
                      ),
                    ),
                  ),
                  child: Text(
                    'CLOSE',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTierMedalIcon(TierInfo tier, bool isActive, double size) {
    return ShaderMask(
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isActive ? tier.gradient : [Colors.white.withValues(alpha: 0.2), Colors.white.withValues(alpha: 0.1)],
      ).createShader(bounds),
      child: Icon(tier.icon, size: size, color: Colors.white),
    );
  }

  @override
  Widget build(BuildContext context) {
    final displayTier = currentTierInfo;
    final displayColor = displayTier?.color ?? Colors.white.withValues(alpha: 0.3);

    return GestureDetector(
      onTap: () => _showAchievementDialog(context),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: displayTier != null ? displayColor.withValues(alpha: 0.08) : const Color(0xFF1A1A1A),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: displayTier != null ? displayColor.withValues(alpha: 0.25) : Colors.white.withValues(alpha: 0.06),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Current tier indicator
            if (displayTier != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                margin: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(
                  color: displayColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  displayTier.name.toUpperCase(),
                  style: TextStyle(
                    color: displayColor,
                    fontSize: 7,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              )
            else
              const SizedBox(height: 14),

            // Icon
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color:
                    displayTier != null ? displayColor.withValues(alpha: 0.12) : Colors.white.withValues(alpha: 0.04),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Icon(
                  data.icon,
                  size: 18,
                  color: displayTier != null ? displayColor : Colors.white.withValues(alpha: 0.25),
                ),
              ),
            ),
            const SizedBox(height: 6),

            // Title
            Text(
              data.title,
              style: TextStyle(
                color: displayTier != null ? Colors.white.withValues(alpha: 0.9) : Colors.white.withValues(alpha: 0.5),
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),

            // Progress bar to next tier
            if (data.currentTier < 7) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: progressToNextTier,
                  backgroundColor: Colors.white.withValues(alpha: 0.06),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    nextTierInfo?.color ?? Colors.white.withValues(alpha: 0.3),
                  ),
                  minHeight: 3,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '${data.currentProgress}/$nextTierRequirement',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.35),
                  fontSize: 10,
                ),
              ),
            ] else
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle, color: displayColor, size: 10),
                  const SizedBox(width: 2),
                  Text(
                    'MAX',
                    style: TextStyle(color: displayColor, fontSize: 10, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// ACHIEVEMENTS DIALOG - listens for stat changes
// ============================================================================

class AchievementsDialog extends StatefulWidget {
  const AchievementsDialog({super.key});

  @override
  State<AchievementsDialog> createState() => _AchievementsDialogState();
}

class _AchievementsDialogState extends State<AchievementsDialog> {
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

  @override
  Widget build(BuildContext context) {
    final unlocked = AchievementCard.unlockedCount;
    final total = AchievementCard.totalCount;
    final progress = total > 0 ? unlocked / total : 0.0;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 650),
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
                      color: const Color(0xFFFFB800).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Center(child: Icon(Icons.emoji_events_rounded, color: Color(0xFFFFB800), size: 22)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Achievements',
                          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(2),
                                child: LinearProgressIndicator(
                                  value: progress,
                                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                                  valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFFB800)),
                                  minHeight: 3,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text('$unlocked / $total',
                                style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 11)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Icon(Icons.close_rounded, color: Colors.white.withValues(alpha: 0.5), size: 24),
                  ),
                ],
              ),
            ),
            // Grid
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(14),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.75,
                ),
                itemCount: total,
                itemBuilder: (context, index) => AchievementCard.fromIndex(index),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
