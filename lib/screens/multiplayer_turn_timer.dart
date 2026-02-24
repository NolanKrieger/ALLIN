import '../config/socket_config.dart';
import '../models/game_room.dart';

/// Result of updating the turn timer, returned to the caller so it can
/// apply the necessary side-effects (setState, starting/cancelling Timers, etc.)
class TurnTimerUpdate {
  /// The freshly calculated remaining seconds.
  final double remainingSeconds;

  /// Whether the caller should start a new periodic Timer for the local
  /// countdown (only true when it is "my turn" and the timer has not yet started).
  final bool shouldStartTimer;

  /// Whether the caller should cancel any existing periodic Timer
  /// (turn changed, phase became showdown, etc.).
  final bool shouldCancelTimer;

  /// Whether the host should auto-fold the current player (opponent timed out).
  final bool shouldHostAutoFold;

  const TurnTimerUpdate({
    required this.remainingSeconds,
    this.shouldStartTimer = false,
    this.shouldCancelTimer = false,
    this.shouldHostAutoFold = false,
  });
}

/// Pure-logic helper for multiplayer turn timer calculations.
/// Contains no widget/state references -- the screen feeds in the current
/// state values and acts on the returned [TurnTimerUpdate].
class MultiplayerTurnTimer {
  const MultiplayerTurnTimer._();

  /// Calculate remaining seconds for any player's turn based on server timestamp.
  /// Returns negative values to allow host grace-period detection.
  static double calculateRemainingSeconds(GameRoom room) {
    if (room.turnStartTime == null) return room.turnTimeLimit.toDouble();
    final turnStart = DateTime.fromMillisecondsSinceEpoch(room.turnStartTime!);
    final elapsed = DateTime.now().difference(turnStart).inMilliseconds / 1000.0;
    return room.turnTimeLimit - elapsed;
  }

  /// Evaluate the room state and return a [TurnTimerUpdate] describing what the
  /// caller should do.
  ///
  /// Parameters mirror the mutable state that previously lived inside
  /// `_MultiplayerGameScreenState._updateTurnTimer()`.
  static TurnTimerUpdate evaluate({
    required GameRoom room,
    required String? currentUserId,
    required String? lastTurnPlayerId,
    required bool hasAutoFolded,
    required bool timerStarted,
  }) {
    final currentTurnId = room.currentTurnPlayerId;
    final isHost = room.hostId == currentUserId;
    final isMyTurn = currentTurnId == currentUserId;

    bool shouldCancelTimer = false;
    bool shouldStartTimer = false;
    bool shouldHostAutoFold = false;

    // Detect turn change
    bool turnChanged = currentTurnId != lastTurnPlayerId;
    if (turnChanged) {
      shouldCancelTimer = true;
    }

    // Calculate remaining time from server timestamp
    final remainingSeconds = calculateRemainingSeconds(room);

    // HOST SAFETY NET: auto-fold opponent after 3-second grace period
    if (!SocketConfig.useSocketIO &&
        isHost &&
        !isMyTurn &&
        currentTurnId != null &&
        !hasAutoFolded) {
      if (remainingSeconds <= -3.0 &&
          room.status == 'playing' &&
          room.phase != 'showdown') {
        shouldHostAutoFold = true;
      }
    }

    // Cancel timer when it is NOT my turn
    if (!isMyTurn) {
      shouldCancelTimer = true;
    }

    // Start timer only once per turn AND only if it is my turn
    if (!timerStarted &&
        isMyTurn &&
        room.turnStartTime != null &&
        room.status == 'playing' &&
        room.phase != 'showdown') {
      shouldStartTimer = true;
    }

    // Stop timer if phase became showdown
    if (room.phase == 'showdown') {
      shouldCancelTimer = true;
    }

    return TurnTimerUpdate(
      remainingSeconds: remainingSeconds,
      shouldStartTimer: shouldStartTimer,
      shouldCancelTimer: shouldCancelTimer,
      shouldHostAutoFold: shouldHostAutoFold,
    );
  }
}
