import '../models/bot.dart';

/// Result of a player action, returned to the mixin to apply via setState.
class PlayerActionResult {
  final bool playerHasFolded;
  final bool playerIsAllIn;
  final int playerChips;
  final int playerBet;
  final int playerTotalBetThisHand;
  final int pot;
  final int currentBet;
  final int lastRaiseAmount;
  final bool bbHasOption;
  final bool shouldCheckForWinner;
  final bool shouldMoveToNext;

  const PlayerActionResult({
    required this.playerHasFolded,
    required this.playerIsAllIn,
    required this.playerChips,
    required this.playerBet,
    required this.playerTotalBetThisHand,
    required this.pot,
    required this.currentBet,
    required this.lastRaiseAmount,
    required this.bbHasOption,
    required this.shouldCheckForWinner,
    required this.shouldMoveToNext,
  });
}

/// Pure logic for processing player actions. No Flutter dependency.
class PlayerActions {
  /// Process a player action and return the result.
  /// Does NOT call setState — the caller is responsible for that.
  static PlayerActionResult processAction({
    required String action,
    int? amount,
    required int playerChips,
    required int playerBet,
    required int playerTotalBetThisHand,
    required int pot,
    required int currentBet,
    required int lastRaiseAmount,
    required int bigBlind,
    required bool bbHasOption,
    required List<Bot> bots,
  }) {
    bool playerHasFolded = false;
    bool playerIsAllIn = false;
    bool shouldCheckForWinner = false;
    bool shouldMoveToNext = false;

    int newPlayerChips = playerChips;
    int newPlayerBet = playerBet;
    int newPlayerTotalBet = playerTotalBetThisHand;
    int newPot = pot;
    int newCurrentBet = currentBet;
    int newLastRaise = lastRaiseAmount;
    bool newBbOption = bbHasOption;

    switch (action) {
      case 'fold':
        playerHasFolded = true;
        shouldCheckForWinner = true;
        break;
      case 'check':
        if (currentBet <= playerBet) {
          newBbOption = false;
          shouldMoveToNext = true;
        }
        break;
      case 'call':
        int callAmount = currentBet - playerBet;
        if (callAmount >= newPlayerChips) {
          callAmount = newPlayerChips;
          playerIsAllIn = true;
        }
        newPlayerChips -= callAmount;
        newPlayerBet += callAmount;
        newPlayerTotalBet += callAmount;
        newPot += callAmount;
        shouldMoveToNext = true;
        break;
      case 'raise':
        int totalBet = amount ?? (currentBet + lastRaiseAmount);
        int minRaise = currentBet + lastRaiseAmount;
        if (totalBet < minRaise && totalBet < newPlayerChips + playerBet) {
          totalBet = minRaise;
        }
        int raiseBy = totalBet - currentBet;
        int addAmount = totalBet - playerBet;
        if (addAmount >= newPlayerChips) {
          addAmount = newPlayerChips;
          totalBet = playerBet + addAmount;
          raiseBy = totalBet - currentBet;
          playerIsAllIn = true;
        }
        newPlayerChips -= addAmount;
        newPlayerBet = totalBet;
        newPlayerTotalBet += addAmount;
        newPot += addAmount;
        newLastRaise = raiseBy > 0 ? raiseBy : bigBlind;
        newCurrentBet = totalBet;
        newBbOption = false;
        // Reset all other players' acted flags
        for (var bot in bots) {
          if (bot.isActive && !bot.isAllIn && bot.chips > 0) {
            bot.hasActed = false;
          }
        }
        shouldMoveToNext = true;
        break;
      case 'allin':
        int allInAmount = newPlayerChips;
        int newTotalBet = playerBet + allInAmount;
        newPot += allInAmount;
        newPlayerBet = newTotalBet;
        newPlayerTotalBet += allInAmount;
        newPlayerChips = 0;
        playerIsAllIn = true;
        if (newTotalBet > currentBet) {
          int raiseBy = newTotalBet - currentBet;
          bool isFullRaise = raiseBy >= lastRaiseAmount;
          if (isFullRaise) {
            newLastRaise = raiseBy;
            for (var bot in bots) {
              if (bot.isActive && !bot.isAllIn && bot.chips > 0) {
                bot.hasActed = false;
              }
            }
          }
          newCurrentBet = newTotalBet;
          newBbOption = false;
        }
        shouldMoveToNext = true;
        break;
    }

    return PlayerActionResult(
      playerHasFolded: playerHasFolded,
      playerIsAllIn: playerIsAllIn,
      playerChips: newPlayerChips,
      playerBet: newPlayerBet,
      playerTotalBetThisHand: newPlayerTotalBet,
      pot: newPot,
      currentBet: newCurrentBet,
      lastRaiseAmount: newLastRaise,
      bbHasOption: newBbOption,
      shouldCheckForWinner: shouldCheckForWinner,
      shouldMoveToNext: shouldMoveToNext,
    );
  }
}
