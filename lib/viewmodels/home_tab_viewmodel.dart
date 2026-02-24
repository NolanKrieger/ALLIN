import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/friend.dart';
import '../models/team.dart';
import '../services/friends_service.dart';
import '../services/team_service.dart';
import '../services/auth_service.dart';
import '../services/user_service.dart';
import '../services/socket_service.dart';
import '../services/user_preferences.dart';

/// ViewModel for HomeTab.
///
/// Owns all six stream subscriptions (friends, notifications, requests, team,
/// auth, balance) that were previously managed via setState calls inside
/// HomeTabState.  Screens should listen to this ChangeNotifier instead of
/// managing subscriptions themselves.
class HomeTabViewModel extends ChangeNotifier {
  // ---------------------------------------------------------------------------
  // Services
  // ---------------------------------------------------------------------------
  final FriendsService _friendsService = FriendsService();
  final TeamService _teamService = TeamService();
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();
  final SocketService _socketService = SocketService();

  // ---------------------------------------------------------------------------
  // Subscriptions
  // ---------------------------------------------------------------------------
  StreamSubscription? _friendsSub;
  StreamSubscription? _notificationsSub;
  StreamSubscription? _requestsSub;
  StreamSubscription? _teamSub;
  StreamSubscription? _authSub;
  StreamSubscription? _balanceSub;

  // ---------------------------------------------------------------------------
  // State
  // ---------------------------------------------------------------------------
  List<Friend> _friends = [];
  int _unreadNotifications = 0;
  int _pendingFriendRequests = 0;
  int _chipBalance = 1000;
  Team? _userTeam;
  bool _isProUser = false;
  bool _clubExpanded = false;
  int _currentPlayMode = 0;
  bool _hasSyncedUserData = false;

  // ---------------------------------------------------------------------------
  // Public getters (immutable)
  // ---------------------------------------------------------------------------
  List<Friend> get friends => List.unmodifiable(_friends);
  int get unreadNotifications => _unreadNotifications;
  int get pendingFriendRequests => _pendingFriendRequests;
  int get chipBalance => _chipBalance;
  Team? get userTeam => _userTeam;
  bool get isProUser => _isProUser;
  bool get clubExpanded => _clubExpanded;
  int get currentPlayMode => _currentPlayMode;
  bool get hasSyncedUserData => _hasSyncedUserData;

  // Expose services for widgets that still need direct access (e.g. dialogs)
  FriendsService get friendsService => _friendsService;
  TeamService get teamService => _teamService;
  AuthService get authService => _authService;
  UserService get userService => _userService;

  // ---------------------------------------------------------------------------
  // Initialization
  // ---------------------------------------------------------------------------
  HomeTabViewModel() {
    _isProUser = UserPreferences.hasProPass;
    _chipBalance = UserPreferences.chips;
    _friendsService.initialize();
    _startListening();
  }

  void _startListening() {
    // Friends stream
    _friendsSub = _friendsService.friendsStream.listen((friends) {
      _friends = friends;
      notifyListeners();
    });

    // Notifications stream
    _notificationsSub =
        _friendsService.notificationsStream.listen((notifications) {
      _unreadNotifications = notifications.where((n) => !n.isRead).length;
      notifyListeners();
    });

    // Friend requests stream
    _requestsSub = _friendsService.friendRequestsStream.listen((requests) {
      _pendingFriendRequests = requests.length;
      notifyListeners();
    });

    // Balance stream from socket server
    _balanceSub = _socketService.balanceStream.listen((balance) {
      _chipBalance = balance;
      notifyListeners();
    });

    // Auth state (skip on Windows where Firebase is disabled)
    if (defaultTargetPlatform != TargetPlatform.windows) {
      _authSub = _authService.authStateChanges.listen(
        (user) {
          if (user != null) {
            if (_userTeam == null) {
              loadUserTeam();
            }
            if (!_hasSyncedUserData) {
              syncUserData();
            }
          }
        },
        onError: (_) {
          // Auth state listener error - suppress
        },
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Public methods
  // ---------------------------------------------------------------------------

  /// Fetch friends list, unread notification count, and pending requests.
  Future<void> loadFriendsData() async {
    final friends = await _friendsService.getAllFriends();
    final unreadCount = await _friendsService.getUnreadNotificationCount();
    final requestCount = await _friendsService.getPendingFriendRequestCount();

    _friends = friends;
    _unreadNotifications = unreadCount;
    _pendingFriendRequests = requestCount;
    notifyListeners();
  }

  /// Request a fresh chip balance from the server and read local value.
  void loadChipBalance() {
    _socketService.requestBalance();
    _chipBalance = UserPreferences.chips;
    notifyListeners();
  }

  /// Fetch the user's team and start watching for updates.
  Future<void> loadUserTeam() async {
    try {
      final team = await _teamService.getUserTeam();

      // Always cancel old subscription first
      _teamSub?.cancel();
      _teamSub = null;

      _userTeam = team;
      notifyListeners();

      if (team != null) {
        _teamSub = _teamService.watchTeam(team.id).listen(
          (updatedTeam) {
            if (updatedTeam != null) {
              _userTeam = updatedTeam;
              notifyListeners();
            }
          },
          onError: (_) {
            // Ignore stream errors (network issues, etc.)
          },
        );
      }
    } catch (e) {
      debugPrint('[HomeTabViewModel] loadUserTeam error: $e');
    }
  }

  /// Sync user data from Firestore.  Returns true when the user needs
  /// username setup (so the screen can navigate to the setup screen).
  Future<bool> syncUserData() async {
    if (_hasSyncedUserData) return false;
    _hasSyncedUserData = true;

    try {
      await _userService.syncAllUserData();
      final needsSetup = await _userService.needsUsernameSetup();

      if (needsSetup) {
        return true; // caller should navigate to username setup
      }

      // Reload balance and pro status after sync
      loadChipBalance();
      _isProUser = UserPreferences.hasProPass;
      notifyListeners();
      return false;
    } catch (e) {
      // If sync fails, continue with local data
      return false;
    }
  }

  /// Toggle the club/team section expanded state.
  void toggleClubExpanded() {
    _clubExpanded = !_clubExpanded;
    notifyListeners();
  }

  /// Set the current play mode page index.
  void setCurrentPlayMode(int index) {
    _currentPlayMode = index;
    notifyListeners();
  }

  /// Re-read local balance and pro pass status (called after shop purchases, etc.).
  void refreshChips() {
    _chipBalance = UserPreferences.chips;
    _isProUser = UserPreferences.hasProPass;
    notifyListeners();
  }

  /// Clear the team (e.g. after leaving/disbanding).
  void clearTeam() {
    _teamSub?.cancel();
    _teamSub = null;
    _userTeam = null;
    notifyListeners();
  }

  /// Full refresh (pull-to-refresh).
  Future<void> onRefresh() async {
    loadChipBalance();
    await Future.wait([
      loadFriendsData(),
      loadUserTeam(),
    ]);
  }

  // ---------------------------------------------------------------------------
  // Cleanup
  // ---------------------------------------------------------------------------
  @override
  void dispose() {
    _friendsSub?.cancel();
    _notificationsSub?.cancel();
    _requestsSub?.cancel();
    _teamSub?.cancel();
    _authSub?.cancel();
    _balanceSub?.cancel();
    super.dispose();
  }
}
