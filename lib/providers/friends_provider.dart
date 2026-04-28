import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/friend.dart';
import '../services/friends_service.dart';
import '../services/user_preferences.dart';

/// App-level provider that wraps FriendsService streams.
///
/// Provides a single source of truth for the user's friends list and
/// pending friend request count.  Widgets can listen to this provider
/// instead of independently subscribing to multiple FriendsService streams.
class FriendsProvider extends ChangeNotifier {
  final FriendsService _friendsService = FriendsService();

  StreamSubscription? _friendsSub;
  StreamSubscription? _requestsSub;

  // ---------------------------------------------------------------------------
  // State
  // ---------------------------------------------------------------------------
  List<Friend> _friends = [];
  int _requestCount = 0;

  // ---------------------------------------------------------------------------
  // Getters
  // ---------------------------------------------------------------------------
  List<Friend> get friends => List.unmodifiable(_friends);
  int get friendCount => _friends.length;
  int get requestCount => _requestCount;

  /// Expose the underlying service for screens that need direct access
  /// (e.g. sending requests, searching users).
  FriendsService get friendsService => _friendsService;

  // ---------------------------------------------------------------------------
  // Initialization
  // ---------------------------------------------------------------------------
  FriendsProvider() {
    _friendsService.initialize();
    _listenToStreams();
  }

  void _listenToStreams() {
    _friendsSub = _friendsService.friendsStream.listen((friends) {
      _friends = friends;
      UserPreferences.updateFriendsCount(friends.length);
      notifyListeners();
    });

    _requestsSub = _friendsService.friendRequestsStream.listen((requests) {
      _requestCount = requests.length;
      notifyListeners();
    });
  }

  // ---------------------------------------------------------------------------
  // Public methods
  // ---------------------------------------------------------------------------

  /// Force-refresh friends data from the server.
  Future<void> refreshFriends() async {
    final friends = await _friendsService.getAllFriends();
    final requestCount = await _friendsService.getPendingFriendRequestCount();

    _friends = friends;
    _requestCount = requestCount;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Cleanup
  // ---------------------------------------------------------------------------
  @override
  void dispose() {
    _friendsSub?.cancel();
    _requestsSub?.cancel();
    super.dispose();
  }
}
