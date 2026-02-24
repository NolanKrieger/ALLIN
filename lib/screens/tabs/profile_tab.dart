import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'dart:async';
import '../../widgets/friends/add_friend_dialog.dart';
import '../../widgets/friends/friends_list_dialog.dart';
import '../../services/friends_service.dart';
import '../../services/user_preferences.dart';
import '../../services/user_service.dart';
import '../../services/auth_service.dart';
import '../../widgets/profile/achievement_widgets.dart';
import '../../widgets/profile/rank_tier.dart';
import '../../widgets/profile/settings_dialog.dart';
import '../../utils/responsive_utils.dart';
import '../../widgets/profile/statistics_dialog.dart';
import '../../widgets/profile/profile_dev_menu.dart' as dev_menu;
import '../../widgets/profile/profile_battle_pass_widget.dart' as battle_pass;
import '../../widgets/profile/profile_avatar_widget.dart' as avatar_widget;

class ProfileTab extends StatefulWidget {
  final VoidCallback? onChipsChanged;

  const ProfileTab({super.key, this.onChipsChanged});

  @override
  State<ProfileTab> createState() => ProfileTabState();
}

class ProfileTabState extends State<ProfileTab> {
  // ignore: unused_field, prefer_final_fields
  bool _achievementsExpanded = false;
  // ignore: unused_field, prefer_final_fields
  bool _statisticsExpanded = false;
  bool _referralExpanded = false;
  // ignore: unused_field, prefer_final_fields
  bool _straightPlusExpanded = false;
  // ignore: unused_field, prefer_final_fields
  bool _showEloGraph = false;
  final FriendsService _friendsService = FriendsService();
  StreamSubscription? _friendsSub;
  StreamSubscription? _authSub;
  String _displayUsername = '';
  String _selectedAvatar = '👤';

  @override
  void initState() {
    super.initState();
    _displayUsername = UserPreferences.username;
    _selectedAvatar = UserPreferences.avatar;
    _loadFriends();
    _friendsSub = _friendsService.friendsStream.listen((friends) {
      if (mounted) setState(() {}); // Rebuild on friends update
    });

    // On Windows, avoid auth state listeners due to Firebase threading bugs
    // Instead, rely on the initial username from UserPreferences
    if (defaultTargetPlatform != TargetPlatform.windows) {
      // Listen for auth state changes to refresh username
      _authSub = AuthService().authStateChanges.listen(
        (user) async {
          if (!mounted) return;
          // Use post frame callback to ensure we're on the UI thread
          WidgetsBinding.instance.addPostFrameCallback((_) async {
            if (!mounted) return;
            if (user != null) {
              // Sync data from Firestore when user changes
              try {
                await UserService().syncAllUserData();
                if (mounted) {
                  setState(() {
                    _displayUsername = UserPreferences.username;
                  });
                }
              } catch (e) {
                // Profile sync error
              }
            }
          });
        },
        onError: (e) {
          // Auth state listener error
        },
      );
    }
  }

  @override
  void dispose() {
    _friendsSub?.cancel();
    _authSub?.cancel();
    super.dispose();
  }

  Future<void> _loadFriends() async {
    await _friendsService.getAllFriends();
    if (mounted) setState(() {}); // Rebuild after loading
  }

  // ignore: unused_element
  void _showAddFriendDialog() {
    showDialog(context: context, builder: (context) => const AddFriendDialog());
  }

  // ignore: unused_element
  void _showFriendsListDialog() {
    showDialog(context: context, builder: (context) => const FriendsListDialog());
  }

  void _showDevMenu(BuildContext context) {
    dev_menu.showDevMenu(
      context,
      mounted: () => mounted,
      onChipsChanged: widget.onChipsChanged,
      onUsernameChanged: (username) => setState(() => _displayUsername = username),
      onStateChanged: () => setState(() {}),
    );
  }

  // Achievement category chip builder
  // ignore: unused_element
  Widget _buildCategoryChip(String label, IconData icon, bool isSelected) {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            // TODO: Filter achievements by category
          },
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              gradient: isSelected
                  ? const LinearGradient(
                      colors: [Color(0xFFFFD700), Color(0xFFFF8C00)],
                    )
                  : null,
              color: isSelected ? null : Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(18),
              border: isSelected ? null : Border.all(color: Colors.white.withValues(alpha: 0.1)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 14,
                  color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.5),
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.6),
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Rarity badge builder for legend
  // ignore: unused_element
  Widget _buildRarityBadge(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.5),
                blurRadius: 4,
              ),
            ],
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 10,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  // Tier icon builder for achievement tiers
  // ignore: unused_element
  Widget _buildTierIcon(String tier, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Center(
            child: _getTierMedalIcon(tier, color, 22),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          tier,
          style: TextStyle(
            color: color,
            fontSize: 9,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  // Get medal icon with tier-appropriate styling
  Widget _getTierMedalIcon(String tier, Color color, double size) {
    IconData iconData;
    List<Color> gradientColors;

    switch (tier.toLowerCase()) {
      case 'bronze':
        iconData = Icons.military_tech_rounded;
        gradientColors = [const Color(0xFFCD7F32), const Color(0xFF8B4513)];
        break;
      case 'silver':
        iconData = Icons.military_tech_rounded;
        gradientColors = [const Color(0xFFC0C0C0), const Color(0xFF808080)];
        break;
      case 'gold':
        iconData = Icons.military_tech_rounded;
        gradientColors = [const Color(0xFFFFD700), const Color(0xFFDAA520)];
        break;
      case 'platinum':
        iconData = Icons.military_tech_rounded;
        gradientColors = [const Color(0xFFE5E4E2), const Color(0xFFB8B8B8)];
        break;
      case 'diamond':
        iconData = Icons.diamond_rounded;
        gradientColors = [const Color(0xFFB9F2FF), const Color(0xFF00CED1)];
        break;
      case 'champion':
        iconData = Icons.emoji_events_rounded;
        gradientColors = [const Color(0xFFFF6B6B), const Color(0xFFEE5253)];
        break;
      case 'legend':
        iconData = Icons.auto_awesome_rounded;
        gradientColors = [const Color(0xFFDA70D6), const Color(0xFF9932CC)];
        break;
      default:
        iconData = Icons.military_tech_rounded;
        gradientColors = [color, color.withValues(alpha: 0.7)];
    }

    return ShaderMask(
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: gradientColors,
      ).createShader(bounds),
      child: Icon(
        iconData,
        size: size,
        color: Colors.white,
      ),
    );
  }

  Future<void> _onRefresh() async {
    await _loadFriends();
    if (defaultTargetPlatform != TargetPlatform.windows) {
      try {
        await UserService().syncAllUserData();
        if (mounted) {
          setState(() {
            _displayUsername = UserPreferences.username;
            _selectedAvatar = UserPreferences.avatar;
          });
        }
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _onRefresh,
        color: const Color(0xFFD4AF37),
        child: CustomScrollView(
        slivers: [
          // Profile Header - Minimalist
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Profile',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Row(
                    children: [
                      // Dev Button
                      GestureDetector(
                        onTap: () => _showDevMenu(context),
                        child: Container(
                          width: 36,
                          height: 36,
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Center(
                            child: Icon(Icons.bug_report, color: Colors.white.withValues(alpha: 0.4), size: 18),
                          ),
                        ),
                      ),
                      // Settings Button
                      GestureDetector(
                        onTap: () => _showSettings(context),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(Icons.settings_outlined, color: Colors.white.withValues(alpha: 0.5), size: 18),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Profile Card
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              child: Column(
                children: [
                  GestureDetector(
                    onTap: () => _showAvatarPicker(context),
                    child: Stack(
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E1E1E),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.08), width: 1),
                          ),
                          child: Center(child: Text(_selectedAvatar, style: const TextStyle(fontSize: 32))),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: const Color(0xFF3B82F6),
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0xFF0A0A0A), width: 2),
                            ),
                            child: const Icon(Icons.edit, color: Colors.white, size: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _displayUsername,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Builder(builder: (context) {
                    final rank = EloRank.fromElo(UserPreferences.eloRating);
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: rank.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: rank.color.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.military_tech, color: rank.color, size: 16),
                          const SizedBox(width: 6),
                          Text(
                            '${rank.display}  •  ${UserPreferences.eloRating} ELO',
                            style: TextStyle(
                              color: rank.color,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),

          // Ranked Season Card
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Builder(builder: (context) {
                final elo = UserPreferences.eloRating;
                final rank = EloRank.fromElo(elo);
                final gamesPlayed = UserPreferences.sngGamesPlayed;

                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: rank.color.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Center(child: Icon(Icons.emoji_events, color: rank.color, size: 20)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Ranked',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.9),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '$gamesPlayed games played',
                                  style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                rank.display,
                                style: TextStyle(
                                  color: rank.color,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$elo ELO',
                                style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 11),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Rank tiers - highlight current + all below
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: EloRank.rankNames.map((name) {
                          final isAtOrBelow = EloRank.rankNames.indexOf(name) <= EloRank.rankNames.indexOf(rank.name);
                          return RankTier(
                            name: name,
                            color: EloRank.colorFor(name),
                            isActive: isAtOrBelow,
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      // Progress bar within current rank
                      LayoutBuilder(builder: (context, constraints) {
                        return Stack(
                          children: [
                            Container(
                              height: 4,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            Container(
                              height: 4,
                              width: constraints.maxWidth * rank.progress,
                              decoration: BoxDecoration(
                                color: rank.color,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ],
                        );
                      }),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${rank.floor} ELO',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 10),
                          ),
                          Text(
                            'Next: ${rank.ceiling} ELO',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 10),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),

          // Statistics & Achievements Row
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                children: [
                  // Statistics Button
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _showStatisticsPopup(context),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.03),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Center(child: Icon(Icons.analytics_rounded, color: Colors.white, size: 20)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Statistics',
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.9),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    'Performance & Analytics',
                                    style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 10),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.chevron_right_rounded, color: Colors.white.withValues(alpha: 0.3), size: 20),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Achievements Button
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _showAchievementsPopup(context),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.03),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFB800).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Center(
                                  child: Icon(Icons.emoji_events_rounded, color: Color(0xFFFFB800), size: 20)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Achievements',
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.9),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    '0 / 20',
                                    style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 10),
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.chevron_right_rounded, color: Colors.white.withValues(alpha: 0.3), size: 20),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Pro Pass Section
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: () => _showBattlePassDialog(context),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A1A1A),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF7C3AED).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Center(
                                    child: Icon(Icons.workspace_premium, color: Color(0xFF7C3AED), size: 24)),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Text(
                                          'Pro Pass',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: UserPreferences.hasProPass
                                                ? const Color(0xFF22C55E).withValues(alpha: 0.15)
                                                : Colors.white.withValues(alpha: 0.08),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            UserPreferences.hasProPass ? 'ACTIVE' : 'FREE',
                                            style: TextStyle(
                                              color: UserPreferences.hasProPass
                                                  ? const Color(0xFF22C55E)
                                                  : Colors.white.withValues(alpha: 0.5),
                                              fontSize: 9,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      UserPreferences.hasProPass ? 'Exclusive rewards unlocked' : 'Tap to view rewards',
                                      style: TextStyle(
                                        color: Colors.white.withValues(alpha: 0.5),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right,
                                color: Colors.white.withValues(alpha: 0.3),
                                size: 22,
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          // Tier Progress
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.03),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          width: 32,
                                          height: 32,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF7C3AED).withValues(alpha: 0.2),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Center(
                                            child: Text(
                                              '${UserPreferences.proPassTier}',
                                              style: const TextStyle(
                                                color: Color(0xFF7C3AED),
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Tier ${UserPreferences.proPassTier}',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            Text(
                                              '${UserPreferences.proPassXp} / ${UserPreferences.xpForTier(UserPreferences.proPassTier)} XP',
                                              style: TextStyle(
                                                color: Colors.white.withValues(alpha: 0.4),
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    Text(
                                      '28d left',
                                      style: TextStyle(
                                        color: Colors.white.withValues(alpha: 0.4),
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(3),
                                  child: LinearProgressIndicator(
                                    value: UserPreferences.xpForTier(UserPreferences.proPassTier) > 0
                                        ? (UserPreferences.proPassXp /
                                                UserPreferences.xpForTier(UserPreferences.proPassTier))
                                            .clamp(0.0, 1.0)
                                        : 0.0,
                                    backgroundColor: Colors.white.withValues(alpha: 0.08),
                                    valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF7C3AED)),
                                    minHeight: 4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!UserPreferences.hasProPass) ...[
                            const SizedBox(height: 12),
                            GestureDetector(
                              onTap: () => _showPremiumPassDialog(context),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF7C3AED).withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: const Color(0xFF7C3AED).withValues(alpha: 0.25)),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.bolt, color: Color(0xFF7C3AED), size: 18),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Upgrade to Pro',
                                        style: TextStyle(
                                          color: Colors.white.withValues(alpha: 0.9),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        const Icon(Icons.diamond, color: Color(0xFF00D4FF), size: 14),
                                        const SizedBox(width: 4),
                                        const Text(
                                          '400',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Referral Section - Minimalist
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: () => setState(() => _referralExpanded = !_referralExpanded),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.03),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Center(child: Text('🎁', style: TextStyle(fontSize: 18))),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Invite Friends',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.9),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Earn rewards for referrals',
                                  style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          AnimatedRotation(
                            turns: _referralExpanded ? 0.5 : 0,
                            duration: const Duration(milliseconds: 200),
                            child: Icon(
                              Icons.keyboard_arrow_down,
                              color: Colors.white.withValues(alpha: 0.4),
                              size: 22,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_referralExpanded) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.03),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Your Referral Code',
                                style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 11),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  '0 invited',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.5),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'ALLIN-ABC123',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.8),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                GestureDetector(
                                  onTap: () {},
                                  child: Icon(Icons.copy, color: Colors.white.withValues(alpha: 0.4), size: 18),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Rewards per friend',
                            style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              Column(
                                children: [
                                  const Icon(Icons.paid, color: Color(0xFFFFD700), size: 26),
                                  const SizedBox(height: 4),
                                  const Text(
                                    '5,000',
                                    style: TextStyle(
                                      color: Color(0xFFD4AF37),
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    'Chips',
                                    style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 11),
                                  ),
                                ],
                              ),
                              Container(width: 1, height: 40, color: Colors.white.withValues(alpha: 0.1)),
                              Column(
                                children: [
                                  const Icon(Icons.diamond, color: Color(0xFF00D4FF), size: 26),
                                  const SizedBox(height: 4),
                                  const Text(
                                    '50',
                                    style: TextStyle(
                                      color: Color(0xFF2196F3),
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    'Gems',
                                    style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 11),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () {},
                              icon: const Icon(Icons.share, size: 18),
                              label: const Text('Share Invite Link'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF4CAF50),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Bottom Spacing
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ),
      ),
    );
  }

  void _showBattlePassDialog(BuildContext context) {
    battle_pass.showBattlePassDialog(
      context,
      mounted: () => mounted,
      onStateChanged: () => setState(() {}),
      onChipsChanged: widget.onChipsChanged,
    );
  }

  void _showPremiumPassDialog(BuildContext context) {
    battle_pass.showPremiumPassDialog(
      context,
      mounted: () => mounted,
      onStateChanged: () => setState(() {}),
      onChipsChanged: widget.onChipsChanged,
    );
  }

  void _showAvatarPicker(BuildContext context) {
    avatar_widget.showAvatarPicker(
      context,
      mounted: () => mounted,
      onAvatarSelected: (avatar) => setState(() => _selectedAvatar = avatar),
    );
  }

  void _showStatisticsPopup(BuildContext context) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.85),
      builder: (context) => const StatisticsDialog(),
    );
  }

  void _showAchievementsPopup(BuildContext context) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.85),
      builder: (context) => Dialog(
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
                                    value: 0.0,
                                    backgroundColor: Colors.white.withValues(alpha: 0.08),
                                    valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFFB800)),
                                    minHeight: 3,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text('0 / 20',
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
                  itemCount: 20,
                  itemBuilder: (context, index) => AchievementCard.fromIndex(index),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void _showSettings(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Container(
          width: ResponsiveUtils.dialogWidth(context, maxWidth: 340),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Settings',
                    style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close, color: Colors.white.withValues(alpha: 0.5)),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SettingsItem(icon: Icons.volume_up, title: 'Sound', hasToggle: true),
              const VibrationToggleItem(),
              SettingsItem(icon: Icons.notifications, title: 'Notifications', hasToggle: true),
              const Divider(color: Colors.white12, height: 24),
              SettingsItem(icon: Icons.help_outline, title: 'Help & Support'),
              SettingsItem(icon: Icons.info_outline, title: 'About'),
            ],
          ),
        ),
      ),
    );
  }
}
