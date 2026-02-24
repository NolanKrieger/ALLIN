import 'dart:async';
import 'package:flutter/foundation.dart';
import '../services/socket_service.dart';
import '../services/user_preferences.dart';

/// App-level provider that wraps the SocketService balance stream.
///
/// Provides a single source of truth for the user's chip balance.
/// Widgets can listen to this provider instead of independently subscribing
/// to `SocketService().balanceStream`.
class BalanceProvider extends ChangeNotifier {
  final SocketService _socketService = SocketService();

  StreamSubscription? _balanceSub;

  // ---------------------------------------------------------------------------
  // State
  // ---------------------------------------------------------------------------
  int _chips = 0;

  // ---------------------------------------------------------------------------
  // Getters
  // ---------------------------------------------------------------------------
  int get chips => _chips;

  // ---------------------------------------------------------------------------
  // Initialization
  // ---------------------------------------------------------------------------
  BalanceProvider() {
    _chips = UserPreferences.chips;
    _listenToBalance();
  }

  void _listenToBalance() {
    _balanceSub = _socketService.balanceStream.listen((balance) {
      _chips = balance;
      notifyListeners();
    });
  }

  // ---------------------------------------------------------------------------
  // Public methods
  // ---------------------------------------------------------------------------

  /// Request a fresh balance from the server.
  void requestBalance() {
    _socketService.requestBalance();
  }

  /// Re-read the local balance from UserPreferences.
  /// Useful after local mutations (dev menu, spin wheel, etc.).
  void refreshLocal() {
    _chips = UserPreferences.chips;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Cleanup
  // ---------------------------------------------------------------------------
  @override
  void dispose() {
    _balanceSub?.cancel();
    super.dispose();
  }
}
