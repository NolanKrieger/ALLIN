import 'playing_card.dart';

/// Bot class to manage individual bot state in single-player games
class Bot {
  final int id;
  final String name;
  int chips;
  List<PlayingCard> cards;
  int currentBet;
  int totalBetThisHand;
  bool hasFolded;
  bool hasActed;
  String? lastAction;

  Bot({
    required this.id,
    required this.name,
    this.chips = 50000,
    List<PlayingCard>? cards,
    this.currentBet = 0,
    this.totalBetThisHand = 0,
    this.hasFolded = false,
    this.hasActed = false,
    this.lastAction,
  }) : cards = cards ?? [];

  void reset() {
    cards = [];
    currentBet = 0;
    totalBetThisHand = 0;
    hasFolded = false;
    hasActed = false;
    lastAction = null;
  }

  bool get isAllIn => chips == 0 && !hasFolded;
  bool get isActive => !hasFolded && chips >= 0;
}

/// Side pot structure for all-in situations
class SidePot {
  final int amount;
  final List<int> eligibleSeats;

  SidePot({required this.amount, required this.eligibleSeats});
}
