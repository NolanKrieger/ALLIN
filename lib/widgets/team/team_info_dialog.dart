import 'package:flutter/material.dart';
import '../../models/team.dart';

/// Team Info Dialog matching app's visual style
class TeamInfoDialog extends StatelessWidget {
  final Team team;
  final bool isCaptain;
  final Color teamColor;
  final String currentUserId;
  final VoidCallback onClose;
  final VoidCallback onInvite;
  final VoidCallback onSettings;
  final VoidCallback onLeave;
  final Function(TeamMember) onMemberTap;
  final Function(TeamMember) onMemberKick;

  const TeamInfoDialog({
    super.key,
    required this.team,
    required this.isCaptain,
    required this.teamColor,
    required this.currentUserId,
    required this.onClose,
    required this.onInvite,
    required this.onSettings,
    required this.onLeave,
    required this.onMemberTap,
    required this.onMemberKick,
  });

  String _formatNumber(int number) {
    if (number >= 1000000) {
      return '${(number / 1000000).toStringAsFixed(1)}M';
    } else if (number >= 1000) {
      return '${(number / 1000).toStringAsFixed(1)}K';
    }
    return number.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.8,
          maxWidth: 400,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFF161616),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1), width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.5),
              blurRadius: 30,
              offset: const Offset(0, 15),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            _buildHeader(context),
            // Team info card
            _buildTeamInfoCard(),
            // Members header
            _buildMembersHeader(),
            // Members list
            Flexible(child: _buildMembersList()),
            // Bottom padding
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            teamColor.withValues(alpha: 0.15),
            teamColor.withValues(alpha: 0.05),
          ],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
        ),
      ),
      child: Row(
        children: [
          const Spacer(),
          const Text(
            'TEAM',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: 2,
            ),
          ),
          const Spacer(),
          GestureDetector(
            onTap: onClose,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.close_rounded, color: Colors.white54, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeamInfoCard() {
    final avgWinnings = team.memberCount > 0
        ? team.totalWinnings ~/ team.memberCount
        : 0;
    final founded = _formatFounded(team.createdAt);

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: teamColor.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: teamColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: teamColor.withValues(alpha: 0.3)),
                ),
                child: Center(
                  child: Text(
                    team.emblem,
                    style: TextStyle(
                      fontSize: 28,
                      color: TeamEmblem.getEmblemColor(team.emblemIndex),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      team.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (team.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        team.description,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.5),
                          fontSize: 12,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFD4AF37).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('🏆', style: TextStyle(fontSize: 14)),
                    const SizedBox(width: 4),
                    Text(
                      _formatNumber(team.totalWinnings),
                      style: const TextStyle(
                        color: Color(0xFFD4AF37),
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildStatItem(
                    'Members', '${team.memberCount}/${team.maxMembers}'),
                Container(
                    width: 1,
                    height: 28,
                    color: Colors.white.withValues(alpha: 0.08)),
                _buildStatItem('Type', team.isOpen ? 'Open' : 'Invite Only'),
                Container(
                    width: 1,
                    height: 28,
                    color: Colors.white.withValues(alpha: 0.08)),
                _buildStatItem('Avg', _formatNumber(avgWinnings)),
                Container(
                    width: 1,
                    height: 28,
                    color: Colors.white.withValues(alpha: 0.08)),
                _buildStatItem('Founded', founded),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatFounded(DateTime createdAt) {
    if (createdAt.millisecondsSinceEpoch <= 0) return '—';
    final days = DateTime.now().difference(createdAt).inDays;
    if (days <= 0) return 'Today';
    if (days < 7) return '${days}d';
    if (days < 30) return '${(days / 7).floor()}w';
    if (days < 365) return '${(days / 30).floor()}mo';
    return '${(days / 365).floor()}y';
  }

  Widget _buildStatItem(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.4),
            fontSize: 10,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildMembersHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        border: Border(
          top: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
        ),
      ),
      child: Row(
        children: [
          Text(
            '${team.memberCount}/${team.maxMembers}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            'Members',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 12,
            ),
          ),
          const Spacer(),
          // Settings button (if captain)
          if (isCaptain)
            GestureDetector(
              onTap: onSettings,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(Icons.settings_rounded, color: Colors.white.withValues(alpha: 0.5), size: 20),
              ),
            ),
          if (isCaptain) const SizedBox(width: 8),
          // Invite button (if officer+)
          if (team.isOfficer(currentUserId))
            GestureDetector(
              onTap: onInvite,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF00D46A), Color(0xFF00A855)],
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'Invite',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          const SizedBox(width: 8),
          // Leave/Disband button
          GestureDetector(
            onTap: onLeave,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
              ),
              child: Text(
                isCaptain && team.memberCount == 1 ? 'Disband' : 'Leave',
                style: const TextStyle(
                  color: Color(0xFFEF4444),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMembersList() {
    final sortedByWinnings = List.of(team.members)
      ..sort((a, b) => b.totalWinnings.compareTo(a.totalWinnings));
    final topContributorUid = sortedByWinnings.isNotEmpty &&
            sortedByWinnings.first.totalWinnings > 0
        ? sortedByWinnings.first.uid
        : null;
    final winningsRanks = <String, int>{};
    for (var i = 0; i < sortedByWinnings.length; i++) {
      final m = sortedByWinnings[i];
      if (m.totalWinnings > 0) winningsRanks[m.uid] = i + 1;
    }

    return ListView.builder(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: team.sortedMembers.length,
      itemBuilder: (context, index) {
        final member = team.sortedMembers[index];
        final isMe = member.uid == currentUserId;
        final canKick = isCaptain && !isMe;
        final isTopContributor = member.uid == topContributorUid;
        final winningsRank = winningsRanks[member.uid];

        return GestureDetector(
          onTap: () => onMemberTap(member),
          onLongPress: canKick ? () => onMemberKick(member) : null,
          child: Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isMe
                  ? teamColor.withValues(alpha: 0.08)
                  : Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isTopContributor
                    ? const Color(0xFFD4AF37).withValues(alpha: 0.4)
                    : isMe
                        ? teamColor.withValues(alpha: 0.25)
                        : Colors.white.withValues(alpha: 0.05),
              ),
            ),
            child: Row(
              children: [
                _buildRankBadge(winningsRank),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              member.displayName,
                              style: TextStyle(
                                color: isMe ? teamColor : Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (member.rankIcon.isNotEmpty) ...[
                            const SizedBox(width: 5),
                            Text(member.rankIcon,
                                style: const TextStyle(fontSize: 12)),
                          ],
                          if (isTopContributor) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: const Color(0xFFD4AF37)
                                    .withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'TOP',
                                style: TextStyle(
                                  color: Color(0xFFD4AF37),
                                  fontSize: 8,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        member.rankDisplayName,
                        style: TextStyle(
                          color: member.rank == 'captain'
                              ? const Color(0xFFD4AF37)
                              : member.rank == 'officer'
                                  ? const Color(0xFF3B82F6)
                                  : Colors.white.withValues(alpha: 0.35),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  children: [
                    Text(
                      _formatNumber(member.totalWinnings),
                      style: TextStyle(
                        color: member.totalWinnings > 0
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.3),
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Text('🏆', style: TextStyle(fontSize: 14)),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildRankBadge(int? winningsRank) {
    if (winningsRank == null) {
      return Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Center(
          child: Text(
            '—',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.25),
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      );
    }

    Color bg;
    Color fg;
    String label;
    switch (winningsRank) {
      case 1:
        bg = const Color(0xFFD4AF37).withValues(alpha: 0.2);
        fg = const Color(0xFFD4AF37);
        label = '1';
        break;
      case 2:
        bg = const Color(0xFFC0C0C0).withValues(alpha: 0.18);
        fg = const Color(0xFFE2E2E2);
        label = '2';
        break;
      case 3:
        bg = const Color(0xFFCD7F32).withValues(alpha: 0.2);
        fg = const Color(0xFFCD7F32);
        label = '3';
        break;
      default:
        bg = Colors.white.withValues(alpha: 0.05);
        fg = Colors.white.withValues(alpha: 0.4);
        label = '$winningsRank';
    }

    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Center(
        child: Text(
          label,
          style: TextStyle(
            color: fg,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
