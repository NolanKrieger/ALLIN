import '../models/bot.dart';

/// Determines whether a betting round is complete and what to do next.
enum BettingRoundAction {
  waitForPlayer,
  waitForBot,
  advancePhase,
  dealToShowdown,
  endHand,
}

class BettingRoundResult {
  final BettingRoundAction action;
  final int? winnerSeat;
  final int? nextSeat; // For bot turns
  final int? bbSeat; // For BB option

  const BettingRoundResult({
    required this.action,
    this.winnerSeat,
    this.nextSeat,
    this.bbSeat,
  });
}

/// Pure logic for betting round flow. No Flutter dependency.
class BettingRound {
  /// Check if the betting round is complete, returning what action to take next.
  static BettingRoundResult checkComplete({
    required String gamePhase,
    required bool bbHasOption,
    required int dealerPosition,
    required int playerChips,
    required int playerBet,
    required bool playerHasFolded,
    required bool playerIsAllIn,
    required bool playerHasActed,
    required int currentBet,
    required List<Bot> bots,
  }) {
    final activePlayers = _getActivePlayers(playerHasFolded, bots);
    final totalPlayers = 1 + bots.length;

    if (activePlayers.length <= 1) {
      if (activePlayers.isNotEmpty) {
        return BettingRoundResult(
          action: BettingRoundAction.endHand,
          winnerSeat: activePlayers[0],
        );
      }
      return const BettingRoundResult(action: BettingRoundAction.endHand, winnerSeat: 0);
    }

    // Check if everyone is all-in or has matched
    bool allMatched = true;
    int playersCanAct = 0;

    for (int seat in activePlayers) {
      if (seat == 0) {
        if (playerChips > 0 && !playerIsAllIn) playersCanAct++;
        if (playerChips > 0 && !playerIsAllIn) {
          if (playerBet < currentBet) {
            allMatched = false;
          } else if (!playerHasActed) {
            allMatched = false;
          }
        }
      } else {
        final bot = bots[seat - 1];
        if (bot.chips > 0 && !bot.isAllIn) playersCanAct++;
        if (bot.chips > 0 && !bot.isAllIn) {
          if (bot.currentBet < currentBet) {
            allMatched = false;
          } else if (!bot.hasActed) {
            allMatched = false;
          }
        }
      }
    }

    // If everyone is all-in (no one can act), go to showdown
    if (playersCanAct == 0) {
      return const BettingRoundResult(action: BettingRoundAction.dealToShowdown);
    }

    if (allMatched) {
      // Special case: preflop BB option
      if (gamePhase == 'preflop' && bbHasOption) {
        int bbSeat = totalPlayers == 2
            ? (dealerPosition + 1) % totalPlayers
            : (dealerPosition + 2) % totalPlayers;

        if (bbSeat == 0 && !playerHasFolded && !playerIsAllIn && playerChips > 0) {
          return BettingRoundResult(
            action: BettingRoundAction.waitForPlayer,
            bbSeat: bbSeat,
          );
        } else if (bbSeat > 0 &&
            bots[bbSeat - 1].isActive &&
            !bots[bbSeat - 1].isAllIn &&
            bots[bbSeat - 1].chips > 0) {
          return BettingRoundResult(
            action: BettingRoundAction.waitForBot,
            nextSeat: bbSeat,
            bbSeat: bbSeat,
          );
        }
      }

      return const BettingRoundResult(action: BettingRoundAction.advancePhase);
    }

    // Betting is not yet complete — let moveToNextPlayer handle it
    return const BettingRoundResult(action: BettingRoundAction.advancePhase);
  }

  static List<int> _getActivePlayers(bool playerHasFolded, List<Bot> bots) {
    List<int> active = [];
    if (!playerHasFolded) active.add(0);
    for (int i = 0; i < bots.length; i++) {
      if (bots[i].isActive) active.add(i + 1);
    }
    return active;
  }
}
