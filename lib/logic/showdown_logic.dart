import '../models/playing_card.dart';
import '../models/bot.dart';
import '../services/hand_evaluator.dart';

/// Side pot representation.
class SidePot {
  final int amount;
  final List<int> eligibleSeats;

  const SidePot({required this.amount, required this.eligibleSeats});
}

/// Result of a showdown evaluation.
class ShowdownResult {
  final Map<int, EvaluatedHand> hands;
  final Map<int, int> winnings;
  final String winnerDescription;
  final int? winningSeat;

  const ShowdownResult({
    required this.hands,
    required this.winnings,
    required this.winnerDescription,
    required this.winningSeat,
  });
}

/// Pure showdown logic. No Flutter dependency.
class ShowdownLogic {
  /// Evaluate all hands and distribute winnings.
  static ShowdownResult evaluate({
    required List<PlayingCard> communityCards,
    required List<PlayingCard> playerCards,
    required bool playerHasFolded,
    required int playerTotalBetThisHand,
    required List<Bot> bots,
    required int pot,
    required int dealerPosition,
  }) {
    final activePlayers = _getActivePlayers(playerHasFolded, bots);
    Map<int, EvaluatedHand> hands = {};

    for (int seat in activePlayers) {
      if (seat == 0) {
        if (playerCards.length >= 2) {
          hands[0] = HandEvaluator.evaluateBestHand(playerCards, communityCards);
        }
      } else {
        final bot = bots[seat - 1];
        if (bot.cards.length >= 2) {
          hands[seat] = HandEvaluator.evaluateBestHand(bot.cards, communityCards);
        }
      }
    }

    List<SidePot> sidePots = calculateSidePots(
      playerHasFolded: playerHasFolded,
      playerTotalBetThisHand: playerTotalBetThisHand,
      bots: bots,
      pot: pot,
    );

    Map<int, int> winnings = {};
    final totalPlayers = 1 + bots.length;

    for (var sidePot in sidePots) {
      EvaluatedHand? bestHand;
      List<int> potWinners = [];

      for (int seat in sidePot.eligibleSeats) {
        if (hands.containsKey(seat)) {
          if (bestHand == null || hands[seat]!.compareTo(bestHand) > 0) {
            bestHand = hands[seat];
            potWinners = [seat];
          } else if (hands[seat]!.compareTo(bestHand) == 0) {
            potWinners.add(seat);
          }
        }
      }

      if (potWinners.isNotEmpty) {
        int share = sidePot.amount ~/ potWinners.length;
        int oddChips = sidePot.amount % potWinners.length;
        int oddChipRecipient = _getClosestToDealer(potWinners, dealerPosition, totalPlayers);

        for (int seat in potWinners) {
          int amount = share + (seat == oddChipRecipient ? oddChips : 0);
          winnings[seat] = (winnings[seat] ?? 0) + amount;
        }
      }
    }

    // Build winner description
    EvaluatedHand? overallBest;
    List<int> overallWinners = [];
    for (var entry in hands.entries) {
      if (overallBest == null || entry.value.compareTo(overallBest) > 0) {
        overallBest = entry.value;
        overallWinners = [entry.key];
      } else if (entry.value.compareTo(overallBest) == 0) {
        overallWinners.add(entry.key);
      }
    }

    String winnerDesc = '';
    if (overallWinners.length == 1) {
      final winner = overallWinners[0];
      if (winner == 0) {
        winnerDesc = 'You win with ${getShortHandName(overallBest!.rank)}';
      } else {
        winnerDesc = '${bots[winner - 1].name} wins with ${getShortHandName(overallBest!.rank)}';
      }
    } else if (overallWinners.isNotEmpty) {
      winnerDesc = 'Split pot! ${overallWinners.length} players tie with ${getShortHandName(overallBest!.rank)}';
    }

    return ShowdownResult(
      hands: hands,
      winnings: winnings,
      winnerDescription: winnerDesc,
      winningSeat: overallWinners.isNotEmpty ? overallWinners[0] : null,
    );
  }

  /// Calculate side pots from all players' contributions.
  /// Includes folded players' contributions to the pot total (their chips are
  /// in the pot even though they folded), but only non-folded players are
  /// eligible to win each side pot.
  static List<SidePot> calculateSidePots({
    required bool playerHasFolded,
    required int playerTotalBetThisHand,
    required List<Bot> bots,
    required int pot,
  }) {
    // Collect ALL contributions (including folded players) for correct pot totals
    List<Map<String, dynamic>> allContributions = [];

    allContributions.add({
      'seat': 0,
      'amount': playerTotalBetThisHand,
      'folded': playerHasFolded,
    });

    for (int i = 0; i < bots.length; i++) {
      allContributions.add({
        'seat': i + 1,
        'amount': bots[i].totalBetThisHand,
        'folded': bots[i].hasFolded,
      });
    }

    // Filter out players who contributed nothing
    allContributions = allContributions.where((c) => (c['amount'] as int) > 0).toList();

    if (allContributions.isEmpty) {
      return [SidePot(amount: pot, eligibleSeats: [0])];
    }

    allContributions.sort((a, b) => (a['amount'] as int).compareTo(b['amount'] as int));

    List<SidePot> sidePots = [];
    int previousLevel = 0;

    for (int i = 0; i < allContributions.length; i++) {
      int currentLevel = allContributions[i]['amount'] as int;
      if (currentLevel > previousLevel) {
        int potContribution = currentLevel - previousLevel;
        // Count ALL players at this level for the pot amount (including folded)
        int playersAtThisLevel = allContributions.length - i;
        int potAmount = potContribution * playersAtThisLevel;
        // Only non-folded players are eligible to WIN the pot
        List<int> eligible = allContributions
            .skip(i)
            .where((c) => !(c['folded'] as bool))
            .map((c) => c['seat'] as int)
            .toList();
        if (eligible.isNotEmpty) {
          sidePots.add(SidePot(amount: potAmount, eligibleSeats: eligible));
        } else {
          // All eligible players folded at this level - chips go to lowest-level pot
          // that has eligible players (handled by adding to previous pot if possible)
          if (sidePots.isNotEmpty) {
            final lastPot = sidePots.removeLast();
            sidePots.add(SidePot(
              amount: lastPot.amount + potAmount,
              eligibleSeats: lastPot.eligibleSeats,
            ));
          }
        }
        previousLevel = currentLevel;
      }
    }

    return sidePots;
  }

  static int _getClosestToDealer(List<int> seats, int dealerPosition, int totalPlayers) {
    for (int i = 1; i <= totalPlayers; i++) {
      int seat = (dealerPosition + i) % totalPlayers;
      if (seats.contains(seat)) return seat;
    }
    return seats.first;
  }

  static List<int> _getActivePlayers(bool playerHasFolded, List<Bot> bots) {
    List<int> active = [];
    if (!playerHasFolded) active.add(0);
    for (int i = 0; i < bots.length; i++) {
      if (bots[i].isActive) active.add(i + 1);
    }
    return active;
  }

  /// Get short hand name for display.
  static String getShortHandName(HandRank rank) {
    switch (rank) {
      case HandRank.royalFlush:
        return 'Royal Flush';
      case HandRank.straightFlush:
        return 'Str. Flush';
      case HandRank.fourOfAKind:
        return 'Quads';
      case HandRank.fullHouse:
        return 'Full House';
      case HandRank.flush:
        return 'Flush';
      case HandRank.straight:
        return 'Straight';
      case HandRank.threeOfAKind:
        return 'Trips';
      case HandRank.twoPair:
        return 'Two Pair';
      case HandRank.onePair:
        return 'Pair';
      case HandRank.highCard:
        return 'High Card';
    }
  }
}
