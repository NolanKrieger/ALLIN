import 'dart:async';
import 'package:flutter/foundation.dart';
import '../services/auth_service.dart';
import '../services/user_service.dart';
import '../services/user_preferences.dart';

/// App-level provider that wraps AuthService + UserPreferences.
///
/// Listens to Firebase auth state changes and exposes the current user's
/// identity (uid, username, avatar, pro status) via simple getters.
/// Screens and widgets can depend on this single provider instead of
/// independently subscribing to auth streams.
class UserSessionProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();

  StreamSubscription? _authSub;

  // ---------------------------------------------------------------------------
  // State
  // ---------------------------------------------------------------------------
  String? _uid;
  String _username = '';
  String _avatar = '';
  bool _isProUser = false;
  bool _isLoggedIn = false;
  bool _hasSynced = false;

  // ---------------------------------------------------------------------------
  // Getters
  // ---------------------------------------------------------------------------
  String? get uid => _uid;
  String get username => _username;
  String get avatar => _avatar;
  bool get isProUser => _isProUser;
  bool get isLoggedIn => _isLoggedIn;

  /// Expose the underlying AuthService for screens that still need it.
  AuthService get authService => _authService;
  UserService get userService => _userService;

  // ---------------------------------------------------------------------------
  // Initialization
  // ---------------------------------------------------------------------------
  UserSessionProvider() {
    _readLocalState();
    _listenToAuth();
  }

  /// Read locally cached values immediately (synchronous).
  void _readLocalState() {
    _uid = UserPreferences.cachedUid;
    _username = UserPreferences.username;
    _avatar = UserPreferences.avatar;
    _isProUser = UserPreferences.hasProPass;

    // On Windows, Firebase SDK is disabled so currentUser is always null.
    // Determine login state from cached credentials instead.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      _isLoggedIn = UserPreferences.hasSetUsername && _uid != null && _uid!.isNotEmpty;
    } else {
      _isLoggedIn = _authService.isLoggedIn;
    }
  }

  /// Subscribe to Firebase auth state changes (skipped on Windows).
  void _listenToAuth() {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) return;

    _authSub = _authService.authStateChanges.listen(
      (user) {
        _isLoggedIn = user != null;
        _uid = user?.uid;

        if (user != null && !_hasSynced) {
          syncUserData();
        }

        notifyListeners();
      },
      onError: (_) {
        // Suppress auth stream errors
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Public methods
  // ---------------------------------------------------------------------------

  /// Sync all user data from Firestore into local preferences and refresh
  /// the provider's cached values.  Returns `true` when the user still
  /// needs a username (caller should navigate to setup screen).
  Future<bool> syncUserData() async {
    if (_hasSynced) return false;
    _hasSynced = true;

    try {
      await _userService.syncAllUserData();
      final needsSetup = await _userService.needsUsernameSetup();

      // Re-read local state after sync
      _uid = UserPreferences.cachedUid;
      _username = UserPreferences.username;
      _avatar = UserPreferences.avatar;
      _isProUser = UserPreferences.hasProPass;
      notifyListeners();

      return needsSetup;
    } catch (_) {
      _hasSynced = false; // Allow retry on failure
      return false;
    }
  }

  /// Force-refresh local cached values (e.g. after editing profile).
  void refresh() {
    _readLocalState();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Cleanup
  // ---------------------------------------------------------------------------
  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}
