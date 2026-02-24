import 'dart:math';
import '../models/playing_card.dart';
import '../models/bot.dart';

/// Handles deck creation, dealing cards, and starting new hands.
class HandLifecycle {
  /// Create a standard 52-card deck.
  static List<PlayingCard> createDeck() {
    List<PlayingCard> newDeck = [];
    for (var suit in ['♠', '♥', '♣', '♦']) {
      for (var rank in [
        'A', '2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K'
      ]) {
        newDeck.add(PlayingCard(rank: rank, suit: suit));
      }
    }
    return newDeck;
  }

  /// Create, shuffle, and return a new deck.
  static List<PlayingCard> createShuffledDeck() {
    final deck = createDeck();
    deck.shuffle(Random());
    return deck;
  }

  /// Deal community cards based on the current game phase.
  /// Returns the new phase name.
  static String dealCommunityCards({
    required String gamePhase,
    required List<PlayingCard> communityCards,
    required List<PlayingCard> deck,
  }) {
    // Safety check: ensure we have enough cards in deck
    if (deck.length < 2) {
      return 'river'; // skip to showdown
    }

    if (gamePhase == 'preflop') {
      if (deck.length >= 4) {
        deck.removeLast(); // Burn
        communityCards.addAll([
          deck.removeLast(),
          deck.removeLast(),
          deck.removeLast(),
        ]);
      }
      return 'flop';
    } else if (gamePhase == 'flop') {
      if (deck.length >= 2) {
        deck.removeLast(); // Burn
        communityCards.add(deck.removeLast());
      }
      return 'turn';
    } else if (gamePhase == 'turn') {
      if (deck.length >= 2) {
        deck.removeLast(); // Burn
        communityCards.add(deck.removeLast());
      }
      return 'river';
    }
    return gamePhase;
  }

  /// Post blinds and return pot amount. Modifies player/bot state in place.
  static PostBlindsResult postBlinds({
    required int dealerPosition,
    required int totalPlayers,
    required int bigBlind,
    required int playerChips,
    required List<Bot> bots,
  }) {
    final smallBlind = bigBlind ~/ 2;
    int pot = 0;
    int playerBet = 0;
    int playerTotalBetThisHand = 0;
    bool playerIsAllIn = false;
    int newPlayerChips = playerChips;

    // In heads-up (2 players): dealer = SB, other = BB
    // In 3+ players: dealer, then SB, then BB
    int sbSeat, bbSeat;
    if (totalPlayers == 2) {
      sbSeat = dealerPosition;
      bbSeat = (dealerPosition + 1) % totalPlayers;
    } else {
      sbSeat = (dealerPosition + 1) % totalPlayers;
      bbSeat = (dealerPosition + 2) % totalPlayers;
    }

    // Post small blind
    if (sbSeat == 0) {
      int sb = smallBlind > newPlayerChips ? newPlayerChips : smallBlind;
      playerBet = sb;
      playerTotalBetThisHand = sb;
      newPlayerChips -= sb;
      pot = sb;
      if (newPlayerChips == 0) playerIsAllIn = true;
    } else {
      final bot = bots[sbSeat - 1];
      int sb = smallBlind > bot.chips ? bot.chips : smallBlind;
      bot.currentBet = sb;
      bot.totalBetThisHand = sb;
      bot.chips -= sb;
      pot = sb;
    }

    // Post big blind
    int currentBet;
    if (bbSeat == 0) {
      int bb = bigBlind > newPlayerChips ? newPlayerChips : bigBlind;
      playerBet = bb;
      playerTotalBetThisHand = bb;
      newPlayerChips -= bb;
      pot += bb;
      currentBet = bb;
      if (newPlayerChips == 0) playerIsAllIn = true;
    } else {
      final bot = bots[bbSeat - 1];
      int bb = bigBlind > bot.chips ? bot.chips : bigBlind;
      bot.currentBet = bb;
      bot.totalBetThisHand = bb;
      bot.chips -= bb;
      pot += bb;
      currentBet = bb;
    }

    // Ensure currentBet is at least the big blind
    if (currentBet < bigBlind) currentBet = bigBlind;

    return PostBlindsResult(
      pot: pot,
      currentBet: currentBet,
      playerBet: playerBet,
      playerTotalBetThisHand: playerTotalBetThisHand,
      playerChips: newPlayerChips,
      playerIsAllIn: playerIsAllIn,
      sbSeat: sbSeat,
      bbSeat: bbSeat,
    );
  }
}

class PostBlindsResult {
  final int pot;
  final int currentBet;
  final int playerBet;
  final int playerTotalBetThisHand;
  final int playerChips;
  final bool playerIsAllIn;
  final int sbSeat;
  final int bbSeat;

  const PostBlindsResult({
    required this.pot,
    required this.currentBet,
    required this.playerBet,
    required this.playerTotalBetThisHand,
    required this.playerChips,
    required this.playerIsAllIn,
    required this.sbSeat,
    required this.bbSeat,
  });
}
