import 'package:flutter/material.dart';
import '../models/playing_card.dart';
import '../services/user_preferences.dart';

/// Large card widget for the player's hand area.
class GameLargeCard extends StatelessWidget {
  final PlayingCard card;
  final bool isHighlighted;
  final bool isDimmed;
  final bool isGhost;

  const GameLargeCard({
    super.key,
    required this.card,
    this.isHighlighted = false,
    this.isDimmed = false,
    this.isGhost = false,
  });

  static const double width = 90.0;
  static const double height = 126.0;

  @override
  Widget build(BuildContext context) {
    final isRed = card.suit == '♥' || card.suit == '♦';

    if (isGhost) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.2), width: 2),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              card.rank,
              style: TextStyle(
                color: (isRed ? Colors.red.shade300 : Colors.white).withValues(alpha: 0.4),
                fontSize: 32,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              card.suit,
              style: TextStyle(
                color: (isRed ? Colors.red.shade300 : Colors.white).withValues(alpha: 0.4),
                fontSize: 34,
              ),
            ),
          ],
        ),
      );
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: isDimmed ? Colors.grey.shade300 : Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          if (isHighlighted) ...[
            BoxShadow(
              color: const Color(0xFFFFD700).withValues(alpha: 0.9),
              blurRadius: 16,
              spreadRadius: 4,
            ),
            BoxShadow(
              color: const Color(0xFFFFD700).withValues(alpha: 0.5),
              blurRadius: 30,
              spreadRadius: 8,
            ),
          ] else
            BoxShadow(
              color: Colors.black.withValues(alpha: isDimmed ? 0.1 : 0.4),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
        ],
        border: isHighlighted ? Border.all(color: const Color(0xFFFFD700), width: 3) : null,
      ),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 300),
        opacity: isDimmed ? 0.5 : 1.0,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              card.rank,
              style: TextStyle(
                color: isDimmed ? Colors.grey : (isRed ? Colors.red.shade700 : Colors.black),
                fontSize: 32,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              card.suit,
              style: TextStyle(
                color: isDimmed ? Colors.grey : (isRed ? Colors.red.shade700 : Colors.black),
                fontSize: 34,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Player's two hole cards displayed large.
class GamePlayerCardsLarge extends StatelessWidget {
  final List<PlayingCard> playerCards;
  final bool isDimmed;

  const GamePlayerCardsLarge({
    super.key,
    required this.playerCards,
    this.isDimmed = false,
  });

  @override
  Widget build(BuildContext context) {
    const cardWidth = 90.0;
    const overlap = 15.0;
    final totalWidth = playerCards.length > 1 ? (cardWidth * 2 - overlap) : cardWidth;

    return SizedBox(
      width: totalWidth,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (playerCards.isNotEmpty)
            GameLargeCard(card: playerCards[0], isDimmed: isDimmed),
          if (playerCards.length > 1)
            Positioned(
              left: cardWidth - overlap,
              child: GameLargeCard(card: playerCards[1], isDimmed: isDimmed),
            ),
        ],
      ),
    );
  }
}

/// Player's avatar displayed in the action area.
class GamePlayerAvatarLarge extends StatelessWidget {
  final bool isDealer;
  final bool isMyTurn;
  final int playerChips;
  final int playerBet;
  final String Function(int) formatChips;

  const GamePlayerAvatarLarge({
    super.key,
    required this.isDealer,
    required this.isMyTurn,
    required this.playerChips,
    required this.playerBet,
    required this.formatChips,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 100,
      height: 126,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.08),
            Colors.white.withValues(alpha: 0.02),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isMyTurn ? const Color(0xFF00D46A) : Colors.white.withValues(alpha: 0.1),
          width: isMyTurn ? 2 : 1,
        ),
        boxShadow: isMyTurn
            ? [
                BoxShadow(
                  color: const Color(0xFF00D46A).withValues(alpha: 0.3),
                  blurRadius: 16,
                  spreadRadius: 0,
                ),
              ]
            : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isMyTurn ? const Color(0xFF00D46A) : Colors.white.withValues(alpha: 0.1),
                  border: Border.all(
                    color: isMyTurn ? const Color(0xFF00D46A) : Colors.white.withValues(alpha: 0.2),
                    width: 2,
                  ),
                ),
                child: Center(
                  child: Text(
                    UserPreferences.avatar,
                    style: TextStyle(fontSize: 24, color: isMyTurn ? Colors.black : null),
                  ),
                ),
              ),
              if (isDealer)
                Positioned(
                  bottom: -4,
                  right: -4,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFF0A0A0A), width: 2),
                    ),
                    child: const Center(
                      child: Text('D', style: TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'YOU',
            style: TextStyle(
              color: isMyTurn ? const Color(0xFF00D46A) : Colors.white.withValues(alpha: 0.5),
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            formatChips(playerChips),
            style: TextStyle(color: Colors.yellow.shade500, fontSize: 14, fontWeight: FontWeight.w700),
          ),
          if (playerBet > 0)
            Text(
              '(${formatChips(playerBet)})',
              style: TextStyle(color: Colors.orange.shade400, fontSize: 10, fontWeight: FontWeight.w500),
            ),
        ],
      ),
    );
  }
}
