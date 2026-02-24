import 'dart:math';
import '../models/bot.dart';

/// Result of a bot AI decision.
class BotDecision {
  final String action; // 'fold', 'check', 'call', 'raise', 'allin'
  final int? raiseTotal; // Total bet if raising

  const BotDecision({required this.action, this.raiseTotal});
}

/// Pure AI logic for bot decision-making. No Flutter dependency.
class BotAI {
  /// Decide what action a bot should take.
  /// Returns a [BotDecision] indicating the chosen action.
  static BotDecision decide({
    required Bot bot,
    required int currentBet,
    required int bigBlind,
    required int lastRaiseAmount,
    required String difficulty,
  }) {
    final random = Random();
    final callAmount = currentBet - bot.currentBet;
    final canCheck = callAmount <= 0;

    int foldThreshold;
    int callThreshold;
    int raiseMultiplierMax;

    switch (difficulty) {
      case 'Easy':
        foldThreshold = 35;
        callThreshold = 80;
        raiseMultiplierMax = 3;
        break;
      case 'Hard':
        foldThreshold = 15;
        callThreshold = 50;
        raiseMultiplierMax = 6;
        break;
      default: // Medium
        foldThreshold = 25;
        callThreshold = 65;
        raiseMultiplierMax = 4;
    }

    final decision = random.nextInt(100);

    if (decision < foldThreshold && !canCheck) {
      return const BotDecision(action: 'fold');
    } else if (decision < callThreshold || canCheck) {
      if (callAmount > 0) {
        if (callAmount > bot.chips) {
          return const BotDecision(action: 'allin');
        }
        return const BotDecision(action: 'call');
      } else {
        return const BotDecision(action: 'check');
      }
    } else {
      // Raise
      int minRaise = currentBet + lastRaiseAmount;
      int raiseMultiplier = random.nextInt(raiseMultiplierMax) + 1;
      int totalBet = minRaise + (bigBlind * raiseMultiplier);
      if (totalBet > bot.chips + bot.currentBet) {
        totalBet = bot.chips + bot.currentBet;
      }
      if (bot.chips == 0 || totalBet <= currentBet) {
        return const BotDecision(action: 'call');
      }
      return BotDecision(action: 'raise', raiseTotal: totalBet);
    }
  }

  /// Get thinking delay in milliseconds based on difficulty.
  static int getThinkTime(String difficulty) {
    final random = Random();
    final baseTime = difficulty == 'Easy'
        ? 1500
        : difficulty == 'Medium'
            ? 1200
            : 900;
    return baseTime + random.nextInt(1000);
  }
}
