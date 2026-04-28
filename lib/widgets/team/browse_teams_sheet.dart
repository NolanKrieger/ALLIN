import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/team.dart';
import '../../services/team_service.dart';
import '../../services/user_preferences.dart';
import '../../utils/helpers.dart';
import '../../widgets/common/skeleton_widgets.dart';

enum _BrowseSort { popular, newest, empty }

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
  Timer? _debounce;
  _BrowseSort _sort = _BrowseSort.popular;

  @override
  void initState() {
    super.initState();
    _loadTeams();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadTeams() async {
    setState(() => _isLoading = true);
    try {
      final teams = await widget.teamService.getAllTeams();
      if (mounted) {
        setState(() {
          _teams = _applySort(teams);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<Team> _applySort(List<Team> input) {
    final list = List<Team>.from(input);
    switch (_sort) {
      case _BrowseSort.popular:
        list.sort((a, b) => b.memberCount.compareTo(a.memberCount));
        break;
      case _BrowseSort.newest:
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
      case _BrowseSort.empty:
        list.sort((a, b) {
          final aSlots = a.maxMembers - a.memberCount;
          final bSlots = b.maxMembers - b.memberCount;
          return bSlots.compareTo(aSlots);
        });
        break;
    }
    return list;
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(query));
  }

  Future<void> _search(String query) async {
    if (query.trim().isEmpty) {
      _loadTeams();
      return;
    }
    setState(() => _isLoading = true);
    try {
      final teams = await widget.teamService.searchTeams(query.trim());
      if (mounted) {
        setState(() {
          _teams = _applySort(teams);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _setSort(_BrowseSort sort) {
    setState(() {
      _sort = sort;
      _teams = _applySort(_teams);
    });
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
        showFeedback(
          context,
          wasAlreadyMember
              ? 'Reconnected to ${team.name}!'
              : 'Joined ${team.name}!',
          type: FeedbackType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        showFeedback(context, 'Error: $e', type: FeedbackType.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canAfford = UserPreferences.chips >= TeamService.joinTeamCost;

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
          _buildHeader(canAfford),
          _buildSortBar(),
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
                    ? _buildEmpty()
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        itemCount: _teams.length,
                        itemBuilder: (ctx, index) => _TeamCard(
                          team: _teams[index],
                          onTap: () => _handleJoinTap(_teams[index]),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  void _handleJoinTap(Team team) {
    if (team.isFull) {
      showFeedback(context, 'This team is full', type: FeedbackType.warning);
    } else if (UserPreferences.chips < TeamService.joinTeamCost) {
      showFeedback(
        context,
        'Need ${TeamService.joinTeamCost} chips to join (you have ${UserPreferences.chips})',
        type: FeedbackType.warning,
      );
    } else {
      _joinTeam(team);
    }
  }

  Widget _buildHeader(bool canAfford) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
                child: const Icon(Icons.groups_rounded,
                    color: Colors.white, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Browse Teams',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold),
                    ),
                    Row(
                      children: [
                        Icon(Icons.savings_rounded,
                            size: 12,
                            color: canAfford
                                ? const Color(0xFF00D46A)
                                : const Color(0xFFEF4444)),
                        const SizedBox(width: 4),
                        Text(
                          'Join cost: 1,000 chips',
                          style: TextStyle(
                              color: canAfford
                                  ? Colors.white.withValues(alpha: 0.5)
                                  : const Color(0xFFEF4444)
                                      .withValues(alpha: 0.8),
                              fontSize: 13),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${_teams.length} teams',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6), fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _searchController,
            style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9), fontSize: 14),
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Search teams...',
              hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.25)),
              prefixIcon: Icon(Icons.search_rounded,
                  color: Colors.white.withValues(alpha: 0.35), size: 20),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: Icon(Icons.clear_rounded,
                          size: 18,
                          color: Colors.white.withValues(alpha: 0.5)),
                      onPressed: () {
                        _searchController.clear();
                        _loadTeams();
                      },
                    )
                  : null,
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.05),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide:
                    BorderSide(color: Colors.white.withValues(alpha: 0.06)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide:
                    BorderSide(color: Colors.white.withValues(alpha: 0.06)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide:
                    BorderSide(color: Colors.white.withValues(alpha: 0.15)),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSortBar() {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _SortPill(
            label: 'Popular',
            active: _sort == _BrowseSort.popular,
            onTap: () => _setSort(_BrowseSort.popular),
          ),
          const SizedBox(width: 8),
          _SortPill(
            label: 'Newest',
            active: _sort == _BrowseSort.newest,
            onTap: () => _setSort(_BrowseSort.newest),
          ),
          const SizedBox(width: 8),
          _SortPill(
            label: 'Open spots',
            active: _sort == _BrowseSort.empty,
            onTap: () => _setSort(_BrowseSort.empty),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search_off_rounded,
              color: Colors.white.withValues(alpha: 0.3), size: 48),
          const SizedBox(height: 12),
          Text('No teams found',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.5))),
        ],
      ),
    );
  }
}

class _SortPill extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _SortPill({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? Colors.white.withValues(alpha: 0.12)
              : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: active
                ? Colors.white.withValues(alpha: 0.25)
                : Colors.white.withValues(alpha: 0.06),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active
                ? Colors.white
                : Colors.white.withValues(alpha: 0.55),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _TeamCard extends StatelessWidget {
  final Team team;
  final VoidCallback onTap;
  const _TeamCard({required this.team, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final canJoin =
        !team.isFull && UserPreferences.chips >= TeamService.joinTeamCost;
    final accent = team.color;
    final emblemColor = TeamEmblem.getEmblemColor(team.emblemIndex);
    final captainMember = team.members.firstWhere(
      (m) => m.uid == team.captainId,
      orElse: () => TeamMember(
        uid: '',
        displayName: 'Captain',
        joinedAt: DateTime.now(),
      ),
    );
    final fillRatio = team.maxMembers > 0
        ? (team.memberCount / team.maxMembers).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      accent.withValues(alpha: 0.25),
                      accent.withValues(alpha: 0.05),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: accent.withValues(alpha: 0.3)),
                ),
                child: Center(
                  child: Text(
                    team.emblem,
                    style: TextStyle(fontSize: 26, color: emblemColor),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            team.name,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (!team.isOpen) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.lock_outline_rounded,
                                    size: 10,
                                    color:
                                        Colors.white.withValues(alpha: 0.6)),
                                const SizedBox(width: 3),
                                Text(
                                  'Invite',
                                  style: TextStyle(
                                    color:
                                        Colors.white.withValues(alpha: 0.7),
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Text('👑', style: TextStyle(fontSize: 11)),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            captainMember.displayName,
                            style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.5),
                                fontSize: 11),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              GestureDetector(
                onTap: onTap,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: canJoin
                        ? LinearGradient(
                            colors: [accent, accent.withValues(alpha: 0.75)],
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
                      color: canJoin
                          ? Colors.black
                          : Colors.white.withValues(alpha: 0.4),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (team.description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              team.description,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.5),
                fontSize: 12,
                height: 1.3,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.people_outline_rounded,
                  color: Colors.white.withValues(alpha: 0.4), size: 14),
              const SizedBox(width: 4),
              Text(
                '${team.memberCount}/${team.maxMembers}',
                style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.5), fontSize: 12),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: fillRatio,
                    minHeight: 3,
                    backgroundColor: Colors.white.withValues(alpha: 0.06),
                    valueColor: AlwaysStoppedAnimation(
                      fillRatio >= 0.9
                          ? const Color(0xFFEF4444)
                          : fillRatio >= 0.7
                              ? const Color(0xFFFFD700)
                              : accent,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
