import 'package:flutter/material.dart';
import '../../models/team.dart';
import '../../widgets/common/animated_buttons.dart';

class _InvitesBanner extends StatelessWidget {
  final int count;
  final VoidCallback onTap;
  const _InvitesBanner({required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AnimatedTapButton(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              const Color(0xFFFFD700).withValues(alpha: 0.18),
              const Color(0xFFFFD700).withValues(alpha: 0.08),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFFFFD700).withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFD700).withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.mail_rounded,
                color: Color(0xFFFFD700),
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    count == 1
                        ? 'You have a team invite!'
                        : 'You have $count team invites!',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Tap to review',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.65),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: Colors.white.withValues(alpha: 0.6),
            ),
          ],
        ),
      ),
    );
  }
}

class HomeTeamSection extends StatelessWidget {
  final Team? userTeam;
  final bool clubExpanded;
  final GlobalKey teamSectionKey;
  final VoidCallback onToggleExpanded;
  final VoidCallback onShowTeamInfo;
  final VoidCallback onCreateTeam;
  final VoidCallback onBrowseTeams;
  final Widget? teamChatDropdown;
  final int pendingInviteCount;
  final VoidCallback? onShowInvites;

  const HomeTeamSection({
    super.key,
    required this.userTeam,
    required this.clubExpanded,
    required this.teamSectionKey,
    required this.onToggleExpanded,
    required this.onShowTeamInfo,
    required this.onCreateTeam,
    required this.onBrowseTeams,
    this.teamChatDropdown,
    this.pendingInviteCount = 0,
    this.onShowInvites,
  });

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      key: teamSectionKey,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedTapButton(
              onTap: onToggleExpanded,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: userTeam != null
                      ? (userTeam!.color).withValues(alpha: 0.08)
                      : Colors.white.withValues(alpha: 0.03),
                  borderRadius: clubExpanded
                      ? const BorderRadius.vertical(top: Radius.circular(14))
                      : BorderRadius.circular(14),
                  border: Border.all(
                    color: userTeam != null
                        ? (userTeam!.color).withValues(alpha: 0.2)
                        : Colors.white.withValues(alpha: 0.06),
                  ),
                ),
                child: Row(
                  children: [
                    if (userTeam != null) ...[
                      GestureDetector(
                        onTap: onShowTeamInfo,
                        behavior: HitTestBehavior.opaque,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: (userTeam!.color).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: (userTeam!.color).withValues(alpha: 0.5),
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: (userTeam!.color).withValues(alpha: 0.2),
                                    blurRadius: 8,
                                    spreadRadius: 0,
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Text(
                                  userTeam!.emblem,
                                  style: TextStyle(
                                    fontSize: 20,
                                    color: TeamEmblem.getEmblemColor(userTeam!.emblemIndex),
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              right: -4,
                              bottom: -4,
                              child: Container(
                                width: 16,
                                height: 16,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1A1A1A),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: userTeam!.color,
                                    width: 1.5,
                                  ),
                                ),
                                child: Icon(
                                  Icons.info_outline_rounded,
                                  size: 10,
                                  color: userTeam!.color,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Icon(Icons.groups_rounded,
                              color: Colors.white.withValues(alpha: 0.6),
                              size: 24),
                          if (pendingInviteCount > 0)
                            Positioned(
                              right: -6,
                              top: -4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 5, vertical: 2),
                                decoration: const BoxDecoration(
                                  color: Color(0xFFFFD700),
                                  borderRadius:
                                      BorderRadius.all(Radius.circular(8)),
                                ),
                                constraints: const BoxConstraints(
                                    minWidth: 16, minHeight: 16),
                                child: Text(
                                  pendingInviteCount > 9
                                      ? '9+'
                                      : '$pendingInviteCount',
                                  style: const TextStyle(
                                    color: Color(0xFF0A0A0A),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            userTeam?.name ?? 'Teams',
                            style:
                                const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w500),
                          ),
                          if (userTeam != null) ...[
                            Row(
                              children: [
                                Text(
                                  '${userTeam!.memberCount} members',
                                  style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: userTeam!.color,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${(userTeam!.memberCount * 0.3).round()} online',
                                  style: TextStyle(color: userTeam!.color, fontSize: 12),
                                ),
                              ],
                            ),
                          ] else ...[
                            Text(
                              'Join or create a team',
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Icon(
                      clubExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                      color: Colors.white.withValues(alpha: 0.3),
                      size: 24,
                    ),
                  ],
                ),
              ),
            ),
            // Team dropdown (when user has a team)
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              alignment: Alignment.topCenter,
              child: clubExpanded && userTeam != null
                  ? Container(
                      decoration: BoxDecoration(
                        color: (userTeam!.color).withValues(alpha: 0.04),
                        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
                        border: Border.all(color: (userTeam!.color).withValues(alpha: 0.2)),
                      ),
                      child: teamChatDropdown,
                    )
                  : const SizedBox.shrink(),
            ),
            // No team state dropdown
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              alignment: Alignment.topCenter,
              child: clubExpanded && userTeam == null
                  ? Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.02),
                        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                      ),
                      child: Column(
                        children: [
                          if (pendingInviteCount > 0 && onShowInvites != null) ...[
                            _InvitesBanner(
                              count: pendingInviteCount,
                              onTap: onShowInvites!,
                            ),
                            const SizedBox(height: 16),
                          ],
                          Icon(Icons.groups_outlined, color: Colors.white.withValues(alpha: 0.3), size: 40),
                          const SizedBox(height: 12),
                          const Text(
                            'No Team Yet',
                            style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w500),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Join a team to compete and earn rewards',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 13),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: onCreateTeam,
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                  child: Column(
                                    children: [
                                      Text('Create',
                                          style: TextStyle(color: Colors.white.withValues(alpha: 0.7))),
                                      Text('1M chips',
                                          style: TextStyle(
                                              color: Colors.white.withValues(alpha: 0.4), fontSize: 10)),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: FilledButton(
                                  onPressed: onBrowseTeams,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.white.withValues(alpha: 0.1),
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                  child: const Column(
                                    children: [
                                      Text('Browse', style: TextStyle(color: Colors.white)),
                                      Text('1K to join', style: TextStyle(color: Colors.white70, fontSize: 10)),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
