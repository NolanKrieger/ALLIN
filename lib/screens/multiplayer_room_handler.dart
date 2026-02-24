import 'package:flutter/material.dart';
import '../models/game_room.dart';
import '../services/game_service.dart';
import '../services/socket_service.dart';
import 'multiplayer_dialogs.dart';

/// Handles room-level lifecycle operations: auto-start, new hand, buy-back.
/// This is a plain Dart helper class with no widget inheritance.
class MultiplayerRoomHandler {
  const MultiplayerRoomHandler._();

  /// Attempt auto-start when conditions are met.
  ///
  /// Returns a record indicating whether the auto-start was attempted and
  /// whether loading state should be toggled.
  ///
  /// The caller is responsible for managing the `_hasAutoStarted` and
  /// `_isLoading` flags based on the result.
  static Future<void> tryAutoStart({
    required GameRoom room,
    required GameService gameService,
    required int requiredPlayers,
    required bool hasAutoStarted,
    required bool isLoading,
    required bool Function() isMounted,
    required void Function(bool loading) setLoading,
    required void Function(bool value) setHasAutoStarted,
    required String roomId,
  }) async {
    if (hasAutoStarted || isLoading) return;

    final isHost = room.hostId == gameService.currentUserId;

    // Case 1: Room is waiting and doesn't have enough players yet
    if (room.status == 'waiting' && room.players.length < requiredPlayers) {
      return;
    }

    // Case 2: Room is in 'waiting' status with required players -- HOST starts the game
    if (room.status == 'waiting' && room.players.length >= requiredPlayers) {
      if (isHost) {
        setHasAutoStarted(true);
        setLoading(true);
        try {
          await gameService.startGame(roomId, skipReadyCheck: true);
        } catch (_) {
          setHasAutoStarted(false);
        }
        if (isMounted()) setLoading(false);
      }
      return;
    }

    // Case 3: Room is 'playing' but in 'waiting_for_players' phase
    if (room.status == 'playing' &&
        room.phase == 'waiting_for_players' &&
        room.players.length >= 2 &&
        isHost) {
      setHasAutoStarted(true);
      setLoading(true);
      try {
        await gameService.startGameFromWaiting(roomId);
      } catch (_) {
        setHasAutoStarted(false);
      }
      if (isMounted()) setLoading(false);
    }
  }

  /// Start a new hand after the current one finishes.
  ///
  /// [forceStart] -- when true any player can trigger (for buy-back scenarios).
  static Future<void> triggerNewHand({
    required GameRoom room,
    required GameService gameService,
    required String roomId,
    required bool hasTriggeredNewHand,
    required bool isLoading,
    required bool Function() isMounted,
    required void Function(bool value) setHasTriggeredNewHand,
    required void Function() resetShowdownState,
    required void Function(bool value) setHasAutoStarted,
    bool forceStart = false,
  }) async {
    if (hasTriggeredNewHand || isLoading) return;

    if (!forceStart) {
      final isHost = room.hostId == gameService.currentUserId;
      if (!isHost) return;
    }

    setHasTriggeredNewHand(true);

    // Wait 3 seconds to show the result
    await Future.delayed(const Duration(seconds: 3));

    if (!isMounted()) return;

    try {
      await gameService.newHand(roomId);
      setHasAutoStarted(false);
      resetShowdownState();
    } catch (_) {
      // Failed to start new hand
    }

    if (isMounted()) {
      setHasTriggeredNewHand(false);
    }
  }

  /// Show the buy-back dialog and handle the user's choice.
  static void handleShowBuyBackDialog({
    required BuildContext context,
    required int minBuyIn,
    required int maxBuyIn,
    required String roomId,
    required bool showingBuyBackDialog,
    required void Function(bool value) setShowingBuyBackDialog,
    required void Function(int amount) onBuyBack,
  }) {
    if (showingBuyBackDialog) return;
    setShowingBuyBackDialog(true);

    showBuyBackDialog(
      context: context,
      minBuyIn: minBuyIn,
      maxBuyIn: maxBuyIn,
      onExit: () {
        setShowingBuyBackDialog(false);
        Navigator.pop(context);
      },
      onBuyBack: (amount) {
        setShowingBuyBackDialog(false);
        onBuyBack(amount);
      },
    );
  }

  /// Process a buy-back (rebuy) request via the socket service.
  static Future<void> processBuyBack({
    required int amount,
    required String roomId,
    required bool Function() isMounted,
    required BuildContext Function() getContext,
    required void Function(bool value) setShowingBuyBackDialog,
    required void Function(bool value) setHasTriggeredNewHand,
  }) async {
    try {
      final result = await SocketService().rebuy(roomId, amount);
      if (result['success'] == true) {
        setShowingBuyBackDialog(false);
        setHasTriggeredNewHand(false);
      } else {
        if (isMounted()) {
          ScaffoldMessenger.of(getContext()).showSnackBar(
            SnackBar(
              content:
                  Text(result['error']?.toString() ?? 'Failed to buy back'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (isMounted()) {
        ScaffoldMessenger.of(getContext()).showSnackBar(
          SnackBar(
            content: Text('Failed to buy back: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}
