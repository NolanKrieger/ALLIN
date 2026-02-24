import '../models/game_room.dart';
import '../services/hand_evaluator.dart';

/// Result from evaluating a showdown phase transition.
class ShowdownUpdate {
  /// Whether the phase just transitioned into showdown.
  final bool enteredShowdown;

  /// The evaluated winning hand (non-null when [enteredShowdown] is true and
  /// we were able to evaluate the winner's cards).
  final EvaluatedHand? winningHand;

  /// Updated value for `_lastShowdownPhase`.
  final String? lastShowdownPhase;

  const ShowdownUpdate({
    this.enteredShowdown = false,
    this.winningHand,
    this.lastShowdownPhase,
  });
}

/// Pure-logic helper for showdown animation state.
/// Contains no widget/state references.
class MultiplayerShowdownHandler {
  const MultiplayerShowdownHandler._();

  /// Evaluate whether the room just entered (or left) the showdown phase and
  /// return a [ShowdownUpdate] describing the state change.
  ///
  /// [lastShowdownPhase] - the caller's cached value of the previous phase.
  static ShowdownUpdate evaluate({
    required GameRoom room,
    required String? lastShowdownPhase,
  }) {
    if (room.phase == 'showdown' && lastShowdownPhase != 'showdown') {
      // Just entered showdown
      EvaluatedHand? winningHand;

      if (room.winnerId != null) {
        final winner = room.players.firstWhere(
          (p) => p.uid == room.winnerId,
          orElse: () => room.players.first,
        );
        if (winner.cards.isNotEmpty && room.communityCards.length >= 3) {
          winningHand =
              HandEvaluator.evaluateBestHand(winner.cards, room.communityCards);
        }
      }

      return ShowdownUpdate(
        enteredShowdown: true,
        winningHand: winningHand,
        lastShowdownPhase: 'showdown',
      );
    } else if (room.phase != 'showdown') {
      return ShowdownUpdate(
        enteredShowdown: false,
        lastShowdownPhase: room.phase,
      );
    }

    // Already in showdown, no transition
    return ShowdownUpdate(
      enteredShowdown: false,
      lastShowdownPhase: lastShowdownPhase,
    );
  }

  /// Check if a card is part of the winning hand during showdown.
  static bool isCardInWinningHand({
    required PlayingCard card,
    required bool showdownAnimationComplete,
    required EvaluatedHand? winningHand,
  }) {
    if (!showdownAnimationComplete || winningHand == null) return false;
    return winningHand.isCardInWinningHand(card);
  }
}
