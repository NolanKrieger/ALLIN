import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'dart:async';
import '../../widgets/friends/friends_list_dialog.dart';
import '../../models/friend.dart';
import '../../models/team.dart';
import '../../services/friends_service.dart';
import '../../services/team_service.dart';
import '../../services/user_preferences.dart';
import '../../services/user_service.dart';
import '../../services/auth_service.dart';
import '../../services/socket_service.dart';
import '../../utils/helpers.dart';
import '../game_screen.dart';
import '../private_game_waiting_screen.dart';
import '../quick_play_screen.dart';
import '../sit_and_go_screen.dart';
import '../tutorial_screen.dart';
import '../../widgets/home/private_game_dialog.dart';
import '../../widgets/team/member_stats_dialog.dart';
import '../../widgets/team/browse_teams_sheet.dart';
import '../../widgets/team/team_info_dialog.dart';
import '../../widgets/team/team_chat_widget.dart';
import '../../widgets/team/team_settings_dialog.dart';
import '../../widgets/team/team_create_dialog.dart';
import '../../widgets/team/team_leave_dialog.dart';
import '../../widgets/team/team_action_dialogs.dart';
import '../../widgets/team/team_invite_dialog.dart';
import '../../widgets/team/pending_invites_dialog.dart';
import 'home_play_modes_widget.dart';
import 'home_team_section_widget.dart';
import 'home_tournament_card.dart';

class HomeTab extends StatefulWidget {
  final VoidCallback? onNavigateToShop;
  final void Function(int tabIndex)? onNavigateToShopTab;

  const HomeTab({super.key, this.onNavigateToShop, this.onNavigateToShopTab});

  @override
  State<HomeTab> createState() => HomeTabState();
}

class HomeTabState extends State<HomeTab> {
  bool _clubExpanded = false;
  final FriendsService _friendsService = FriendsService();
  final TeamService _teamService = TeamService();
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();
  // ignore: unused_field
  List<Friend> _friends = [];
  // ignore: unused_field
  int _unreadNotifications = 0;
  int _pendingFriendRequests = 0;
  // ignore: unused_field
  int _chipBalance = 1000;
  Team? _userTeam;
  List<TeamInvite> _pendingInvites = [];
  Timer? _invitePoller;
  StreamSubscription? _friendsSub;
  StreamSubscription? _notificationsSub;
  StreamSubscription? _requestsSub;
  StreamSubscription? _teamSub;
  StreamSubscription? _authSub;
  StreamSubscription? _balanceSub;

  // Team chat controller
  final TextEditingController _chatController = TextEditingController();

  // Scroll controller for home tab
  final ScrollController _homeScrollController = ScrollController();
  final GlobalKey _teamSectionKey = GlobalKey();

  // Swipeable play card
  final PageController _playCardController = PageController(initialPage: 0);
  int _currentPlayMode = 0;
  bool _isProUser = false;
  bool _hasSyncedUserData = false; // Prevent multiple syncs

  @override
  void initState() {
    super.initState();
    _isProUser = UserPreferences.hasProPass;
    _friendsService.initialize();
    _loadFriendsData();
    _loadChipBalance();
    _loadUserTeam();
    _loadPendingInvites();
    // Poll for new invites periodically (Firestore realtime works too,
    // but polling covers Windows HTTP path uniformly).
    _invitePoller = Timer.periodic(
      const Duration(seconds: 60),
      (_) => _loadPendingInvites(),
    );

    // On Windows, skip Firestore sync entirely (Firebase is disabled).
    // On other platforms, listen to auth state and sync from Firestore.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      // No-op: use local data only
    } else {
      // Listen to auth state changes to reload team when user is confirmed
      // Wrapped with try-catch for Windows desktop Firebase threading issues
      _authSub = _authService.authStateChanges.listen(
        (user) {
          if (!mounted) return;
          // Use post frame callback to ensure we're on the UI thread
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            if (user != null) {
              if (_userTeam == null) {
                _loadUserTeam();
              }
              // Sync user data only once per session
              if (!_hasSyncedUserData) {
                _syncUserDataFromFirestore();
              }
            }
          });
        },
        onError: (e) {
          // Auth state listener error
        },
      );
    }

    _friendsSub = _friendsService.friendsStream.listen((friends) {
      if (mounted) setState(() => _friends = friends);
    });

    _notificationsSub = _friendsService.notificationsStream.listen((notifications) {
      if (mounted) {
        setState(() => _unreadNotifications = notifications.where((n) => !n.isRead).length);
      }
    });

    _requestsSub = _friendsService.friendRequestsStream.listen((requests) {
      if (mounted) setState(() => _pendingFriendRequests = requests.length);
    });

    // Listen for chip balance updates from the socket server
    _balanceSub = SocketService().balanceStream.listen((balance) {
      if (mounted) setState(() {});
    });
  }

  /// Sync all user data from Firestore - redirect to setup if no username
  Future<void> _syncUserDataFromFirestore() async {
    if (_hasSyncedUserData) return; // Already synced this session
    _hasSyncedUserData = true;

    try {
      await _userService.syncAllUserData();
      final needsSetup = await _userService.needsUsernameSetup();

      if (mounted && needsSetup) {
        // User doesn't have a username set in Firestore, redirect to setup
        Navigator.of(context).pushReplacementNamed('/username-setup');
      } else if (mounted) {
        // Trigger rebuild to show updated data including Pro Pass state
        _loadChipBalance();
        setState(() {
          _isProUser = UserPreferences.hasProPass;
        });
      }
    } catch (e) {
      // If sync fails, continue with local data
    }
  }

  Future<void> _loadPendingInvites() async {
    try {
      final invites = await _teamService.getPendingInvites();
      if (mounted) setState(() => _pendingInvites = invites);
    } catch (_) {
      // Silently ignore — not critical
    }
  }

  void _showPendingInvites() {
    if (_pendingInvites.isEmpty) return;
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.85),
      builder: (_) => PendingInvitesDialog(
        teamService: _teamService,
        initialInvites: List.of(_pendingInvites),
        onChanged: () async {
          await _loadPendingInvites();
          await _loadUserTeam();
          _loadChipBalance();
        },
      ),
    );
  }

  Future<void> _loadUserTeam() async {
    try {
      final team = await _teamService.getUserTeam();
      if (mounted) {
        // Always cancel old subscription first
        _teamSub?.cancel();
        _teamSub = null;

        setState(() => _userTeam = team);

        if (team != null) {
          // Watch for team updates (new members, chat, etc.)
          _teamSub = _teamService.watchTeam(team.id).listen(
            (updatedTeam) {
              if (mounted && updatedTeam != null) {
                setState(() => _userTeam = updatedTeam);
              }
            },
            onError: (_) {
              // Ignore stream errors (network issues, etc.)
            },
          );
        }
      }
    } catch (e) {
      debugPrint('[HomeTab] _loadUserTeam error: $e');
    }
  }

  void _loadChipBalance() {
    // Request fresh balance from server (responds via balance:update → UserPreferences)
    SocketService().requestBalance();
    setState(() => _chipBalance = UserPreferences.chips);
  }

  // Public method to refresh chips and pro status from other widgets
  void refreshChips() {
    if (mounted) {
      // Just re-read local balance — don't call requestBalance() here
      // because the server (in dev mode) returns a fixed value that
      // overwrites local chip changes from dev menu, wheels, etc.
      setState(() {
        _chipBalance = UserPreferences.chips;
        _isProUser = UserPreferences.hasProPass;
      });
    }
  }

  void _showCreateTeamDialog() {
    showCreateTeamDialog(
      context: context,
      teamService: _teamService,
      onTeamCreated: () async {
        await _loadUserTeam();
        _loadChipBalance();
      },
    );
  }

  void _showBrowseTeamsDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => BrowseTeamsSheet(
        teamService: _teamService,
        onJoin: () async {
          await _loadUserTeam();
          _loadChipBalance();
        },
      ),
    );
  }

  Widget _buildTeamChatDropdown() {
    return TeamChatDropdown(
      team: _userTeam!,
      teamService: _teamService,
      chatController: _chatController,
    );
  }

  void _showMemberProfile(TeamMember member) {
    final isMe = member.uid == _teamService.currentUserId;

    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.85),
      builder: (context) => MemberStatsDialog(
        member: member,
        isMe: isMe,
        teamColor: _userTeam?.color ?? const Color(0xFF00D46A),
        userService: _userService,
      ),
    );
  }

  // ignore: unused_element

  void _showTeamInfoPopup() {
    if (_userTeam == null) return;
    final isCaptain = _userTeam!.isCaptain(_teamService.currentUserId ?? '');
    final teamColor = _userTeam!.color;

    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.9),
      builder: (context) => TeamInfoDialog(
        team: _userTeam!,
        isCaptain: isCaptain,
        teamColor: teamColor,
        currentUserId: _teamService.currentUserId ?? '',
        onClose: () => Navigator.pop(context),
        onInvite: () {
          Navigator.pop(context);
          _showInviteFriendsPopup();
        },
        onSettings: () {
          Navigator.pop(context);
          _showTeamSettingsPopup();
        },
        onLeave: () {
          Navigator.pop(context);
          if (isCaptain && _userTeam!.memberCount == 1) {
            _confirmDisbandTeam();
          } else {
            _confirmLeaveTeam();
          }
        },
        onMemberTap: (member) {
          Navigator.pop(context);
          _showMemberProfile(member);
        },
        onMemberKick: (member) {
          Navigator.pop(context);
          _confirmKickMember(member);
        },
      ),
    );
  }

  Future<void> _confirmLeaveTeam() async {
    if (_userTeam == null) return;
    await confirmLeaveTeam(
      context: context,
      team: _userTeam!,
      teamService: _teamService,
      onLeftTeam: () {
        _teamSub?.cancel();
        _teamSub = null;
        setState(() => _userTeam = null);
      },
      onShowTeamInfo: _showTeamInfoPopup,
      teamSub: _teamSub,
    );
  }

  Future<void> _confirmDisbandTeam() async {
    if (_userTeam == null) return;
    await confirmDisbandTeam(
      context: context,
      team: _userTeam!,
      teamService: _teamService,
      onDisbanded: () {
        setState(() => _userTeam = null);
      },
    );
  }

  Future<void> _confirmKickMember(TeamMember member) async {
    if (_userTeam == null) return;
    await confirmKickMember(
      context: context,
      team: _userTeam!,
      member: member,
      teamService: _teamService,
      onKicked: () => _loadUserTeam(),
    );
  }

  void _showTeamSettingsPopup() {
    if (_userTeam == null) return;
    showTeamSettingsDialog(
      context: context,
      team: _userTeam!,
      teamService: _teamService,
      onTeamReloaded: () => _loadUserTeam(),
    );
  }

  void _showInviteFriendsPopup() {
    if (_userTeam == null) return;
    showInviteFriendsPopup(
      context: context,
      team: _userTeam!,
      teamService: _teamService,
      friendsService: _friendsService,
    );
  }

  @override
  void dispose() {
    _friendsSub?.cancel();
    _notificationsSub?.cancel();
    _requestsSub?.cancel();
    _teamSub?.cancel();
    _authSub?.cancel();
    _balanceSub?.cancel();
    _invitePoller?.cancel();
    _playCardController.dispose();
    _chatController.dispose();
    _homeScrollController.dispose();
    super.dispose();
  }

  Future<void> _loadFriendsData() async {
    final friends = await _friendsService.getAllFriends();
    final unreadCount = await _friendsService.getUnreadNotificationCount();
    final requestCount = await _friendsService.getPendingFriendRequestCount();

    if (mounted) {
      setState(() {
        _friends = friends;
        _unreadNotifications = unreadCount;
        _pendingFriendRequests = requestCount;
      });
    }
  }

  void _showFriendsListDialog() {
    showDialog(context: context, builder: (context) => const FriendsListDialog());
  }

  Future<void> _onRefresh() async {
    _loadChipBalance();
    await Future.wait([
      _loadFriendsData(),
      _loadUserTeam(),
      _loadPendingInvites(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _onRefresh,
        color: const Color(0xFFD4AF37),
        child: CustomScrollView(
        controller: _homeScrollController,
        slivers: [
          // Header - Balance and Notification
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Balance display - tappable to go to shop currency tab
                  GestureDetector(
                    onTap: () => widget.onNavigateToShopTab?.call(1), // 1 = Currency tab
                    child: Text(
                      '\$${UserPreferences.chips.toString().replaceAllMapped(
                            RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
                            (Match m) => '${m[1]},',
                          )}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 48,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -1,
                      ),
                    ),
                  ),
                  // Friends button
                  GestureDetector(
                    onTap: _showFriendsListDialog,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Stack(
                        children: [
                          Icon(
                            Icons.people_rounded,
                            color: Colors.white.withValues(alpha: 0.7),
                            size: 24,
                          ),
                          if (_pendingFriendRequests > 0)
                            Positioned(
                              right: -2,
                              top: -2,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                  color: Color(0xFFFF4444),
                                  shape: BoxShape.circle,
                                ),
                                constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                                child: Text(
                                  _pendingFriendRequests > 9 ? '9+' : _pendingFriendRequests.toString(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ALL IN Logo
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('♠', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 24)),
                      const SizedBox(width: 8),
                      const Text('♥', style: TextStyle(color: Colors.red, fontSize: 24)),
                      const SizedBox(width: 8),
                      Text('♣', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 24)),
                      const SizedBox(width: 8),
                      Text('♦', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 24)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'ALL IN',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.w300,
                      letterSpacing: 8,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Swipeable Play Card
          SliverToBoxAdapter(
            child: HomePlayModesSection(
              playCardController: _playCardController,
              currentPlayMode: _currentPlayMode,
              isProUser: _isProUser,
              onPageChanged: (index) => setState(() => _currentPlayMode = index),
              buildPlayModeCardByIndex: _buildPlayModeCardByIndex,
            ),
          ),

          // Teams Section
          HomeTeamSection(
            userTeam: _userTeam,
            clubExpanded: _clubExpanded,
            teamSectionKey: _teamSectionKey,
            pendingInviteCount: _pendingInvites.length,
            onShowInvites: _showPendingInvites,
            onToggleExpanded: () {
              if (_userTeam != null) {
                final wasExpanded = _clubExpanded;
                setState(() => _clubExpanded = !_clubExpanded);
                if (!wasExpanded) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    final context = _teamSectionKey.currentContext;
                    if (context != null) {
                      final renderObject = context.findRenderObject();
                      if (renderObject != null) {
                        final scrollableState = Scrollable.of(context);
                        if (scrollableState.context.findRenderObject() != null) {
                          Scrollable.ensureVisible(
                            context,
                            alignment: 0.3,
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOutCubic,
                          );
                        }
                      }
                    }
                  });
                }
              } else {
                setState(() => _clubExpanded = !_clubExpanded);
              }
            },
            onShowTeamInfo: _showTeamInfoPopup,
            onCreateTeam: _showCreateTeamDialog,
            onBrowseTeams: _showBrowseTeamsDialog,
            teamChatDropdown: _userTeam != null ? _buildTeamChatDropdown() : null,
          ),

          // Tournaments Preview Card
          const SliverToBoxAdapter(child: HomeTournamentCard()),

          // Tutorial Button
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const TutorialScreen()),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.school_rounded, color: Colors.white.withValues(alpha: 0.6), size: 24),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Tutorial',
                              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w500),
                            ),
                            Text(
                              'Learn how to play',
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: Colors.white.withValues(alpha: 0.3), size: 24),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Bottom spacing
          const SliverToBoxAdapter(child: SizedBox(height: 30)),
        ],
      ),
      ),
    );
  }

  Widget _buildPlayModeCardByIndex(int index) {
    switch (index) {
      case 0:
        return PlayModeCard(
          title: 'Play Now',
          subtitle: 'Jump into a game',
          icon: Icons.play_arrow_rounded,
          gradient: const [Color(0xFF3B82F6), Color(0xFF2563EB)],
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const QuickPlayScreen())),
        );
      case 1:
        return PlayModeCard(
          title: 'Sit & Go',
          subtitle: 'Starts when full',
          icon: Icons.groups_rounded,
          gradient: const [Color(0xFFEF4444), Color(0xFFDC2626)],
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SitAndGoScreen())),
        );
      case 2:
        return PlayModeCard(
          title: 'Practice',
          subtitle: 'Play vs bots',
          icon: Icons.smart_toy_rounded,
          gradient: const [Color(0xFF22C55E), Color(0xFF16A34A)],
          onTap: () =>
              Navigator.push(context, MaterialPageRoute(builder: (_) => const GameScreen(gameMode: 'Practice'))),
        );
      case 3:
      default:
        return PlayModeCard(
          title: 'Private Games',
          subtitle: 'Play with friends',
          icon: _isProUser ? Icons.lock_open_rounded : Icons.lock_rounded,
          gradient:
              _isProUser ? const [Color(0xFF8B5CF6), Color(0xFF7C3AED)] : const [Color(0xFF6B7280), Color(0xFF4B5563)],
          isLocked: !_isProUser,
          onTap: () {
            if (_isProUser) {
              showPrivateGameDialog(
                context,
                onNavigateToWaitingScreen: (roomId, roomPin, isHost) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PrivateGameWaitingScreen(
                        roomId: roomId,
                        roomPin: roomPin,
                        isHost: isHost,
                      ),
                    ),
                  );
                },
              );
            } else {
              showFeedback(context, 'Upgrade to Premium to unlock Private Games', type: FeedbackType.info);
            }
          },
        );
    }
  }
}
