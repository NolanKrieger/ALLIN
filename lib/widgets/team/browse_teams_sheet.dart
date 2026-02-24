import 'package:flutter/material.dart';
import '../../models/team.dart';
import '../../services/team_service.dart';
import '../../services/user_preferences.dart';
import '../../utils/helpers.dart';
import '../../widgets/common/skeleton_widgets.dart';

class BrowseTeamsSheet extends StatefulWidget {
  final TeamService teamService;
  final Future<void> Function() onJoin;

  const BrowseTeamsSheet({super.key, required this.teamService, required this.onJoin});

  @override
  State<BrowseTeamsSheet> createState() => BrowseTeamsSheetState();
}

class BrowseTeamsSheetState extends State<BrowseTeamsSheet> {
  final TextEditingController _searchController = TextEditingController();
  List<Team> _teams = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTeams();
  }

  Future<void> _loadTeams() async {
    setState(() => _isLoading = true);
    try {
      final teams = await widget.teamService.getAllTeams();
      if (mounted) {
        setState(() {
          _teams = teams;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _search(String query) async {
    if (query.isEmpty) {
      _loadTeams();
      return;
    }
    setState(() => _isLoading = true);
    try {
      final teams = await widget.teamService.searchTeams(query);
      if (mounted) {
        setState(() {
          _teams = teams;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _joinTeam(Team team) async {
    try {
      final userId = widget.teamService.currentUserId;
      final wasAlreadyMember = userId != null && team.isMember(userId);
      await widget.teamService.joinTeam(team.id);
      if (mounted) {
        Navigator.pop(context);
      }
      await widget.onJoin();
      if (mounted) {
        showFeedback(context, wasAlreadyMember ? 'Reconnected to ${team.name}!' : 'Joined ${team.name}!', type: FeedbackType.success);
      }
    } catch (e) {
      if (mounted) {
        showFeedback(context, 'Error: $e', type: FeedbackType.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.8,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0F0F0F),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Handle bar
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF3B82F6), Color(0xFF2563EB)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.groups_rounded, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Browse Teams',
                            style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            'Join cost: 1,000 chips',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${_teams.length} teams',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                // Search bar
                TextField(
                  controller: _searchController,
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 14),
                  onChanged: _search,
                  decoration: InputDecoration(
                    hintText: 'Search teams...',
                    hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.25)),
                    prefixIcon: Icon(Icons.search_rounded, color: Colors.white.withValues(alpha: 0.35), size: 20),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.05),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
              ],
            ),
          ),
          // Teams list
          Expanded(
            child: _isLoading
                ? const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        SkeletonCard(height: 84),
                        SkeletonCard(height: 84),
                        SkeletonCard(height: 84),
                        SkeletonCard(height: 84),
                        SkeletonCard(height: 84),
                      ],
                    ),
                  )
                : _teams.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.search_off_rounded, color: Colors.white.withValues(alpha: 0.3), size: 48),
                            const SizedBox(height: 12),
                            Text('No teams found', style: TextStyle(color: Colors.white.withValues(alpha: 0.5))),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        itemCount: _teams.length,
                        itemBuilder: (ctx, index) {
                          final team = _teams[index];
                          final canJoin = !team.isFull && UserPreferences.chips >= TeamService.joinTeamCost;
                          return Container(
                            margin: const EdgeInsets.symmetric(vertical: 6),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.03),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        const Color(0xFF00D46A).withValues(alpha: 0.2),
                                        const Color(0xFF00D46A).withValues(alpha: 0.05),
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Center(child: Text(team.emblem, style: const TextStyle(fontSize: 26))),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        team.name,
                                        style: const TextStyle(
                                            color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          Icon(Icons.people_outline_rounded,
                                              color: Colors.white.withValues(alpha: 0.4), size: 14),
                                          const SizedBox(width: 4),
                                          Text(
                                            '${team.memberCount}/${team.maxMembers}',
                                            style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12),
                                          ),
                                          if (team.description.isNotEmpty) ...[
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Text(
                                                team.description,
                                                style:
                                                    TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 11),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                GestureDetector(
                                  onTap: () {
                                    if (team.isFull) {
                                      showFeedback(context, 'This team is full', type: FeedbackType.warning);
                                    } else if (UserPreferences.chips < TeamService.joinTeamCost) {
                                      showFeedback(context, 'Need ${TeamService.joinTeamCost} chips to join (you have ${UserPreferences.chips})', type: FeedbackType.warning);
                                    } else {
                                      _joinTeam(team);
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                                    decoration: BoxDecoration(
                                      gradient: canJoin
                                          ? const LinearGradient(
                                              colors: [Color(0xFF00D46A), Color(0xFF00A855)],
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                            )
                                          : null,
                                      color: canJoin ? null : Colors.white.withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      team.isFull ? 'Full' : 'Join',
                                      style: TextStyle(
                                        color: canJoin ? Colors.black : Colors.white.withValues(alpha: 0.4),
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
