import 'package:flutter/material.dart';
import '../models/playing_card.dart';
import '../services/hand_evaluator.dart';
import '../utils/responsive_utils.dart';
import '../widgets/common/animated_buttons.dart';
import 'game_card_widgets.dart';

/// Player action area with check/call/raise buttons, wait message, and swipeable fold.
class GamePlayerActionArea extends StatelessWidget {
  final bool playerHasFolded;
  final String gamePhase;
  final int playerChips;
  final bool isPlayerTurn;
  final int currentBet;
  final int playerBet;
  final int lastRaiseAmount;
  final int pot;
  final int dealerPosition;
  final List<PlayingCard> playerCards;
  final List<PlayingCard> foldedCards;
  final int? winningSeat;
  final bool showdownAnimationComplete;
  final Map<int, EvaluatedHand> showdownHands;
  final bool playerIsAllIn;
  final bool isFolding;
  final double dragOffset;
  final Animation<Offset> foldSlideAnimation;
  final Animation<double> foldOpacityAnimation;
  final String Function(int) formatChips;
  final void Function(String action, {int? amount}) onAction;
  final VoidCallback onShowRaiseSlider;
  final void Function(double) onDragUpdate;
  final VoidCallback onDragEnd;
  final VoidCallback onAnimateFold;

  const GamePlayerActionArea({
    super.key,
    required this.playerHasFolded,
    required this.gamePhase,
    required this.playerChips,
    required this.isPlayerTurn,
    required this.currentBet,
    required this.playerBet,
    required this.lastRaiseAmount,
    required this.pot,
    required this.dealerPosition,
    required this.playerCards,
    required this.foldedCards,
    required this.winningSeat,
    required this.showdownAnimationComplete,
    required this.showdownHands,
    required this.playerIsAllIn,
    required this.isFolding,
    required this.dragOffset,
    required this.foldSlideAnimation,
    required this.foldOpacityAnimation,
    required this.formatChips,
    required this.onAction,
    required this.onShowRaiseSlider,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onAnimateFold,
  });

  @override
  Widget build(BuildContext context) {
    if (playerHasFolded || gamePhase == 'showdown') {
      return _buildWaitMessage();
    }
    if (playerChips == 0) {
      return _buildWaitMessage(message: 'All In');
    }
    if (isPlayerTurn) {
      return _buildPlayerActionButtons();
    }
    return _buildPlayerAreaWithCards();
  }

  Widget _buildWaitMessage({String? message}) {
    String displayMessage = message ?? (playerHasFolded ? 'You folded' : 'Hand complete');
    final isShowdown = gamePhase == 'showdown';
    final isPlayerWinner = winningSeat == 0;
    final isPlayerLoser = isShowdown && showdownAnimationComplete && !isPlayerWinner && !playerHasFolded;
    final playerHand = showdownHands[0];

    if (isShowdown) {
      displayMessage = isPlayerWinner ? 'You win!' : 'Showdown';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              color: isShowdown && showdownAnimationComplete && isPlayerWinner
                  ? const Color(0xFFFFD700).withValues(alpha: 0.1)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isShowdown && showdownAnimationComplete && isPlayerWinner
                    ? const Color(0xFFFFD700).withValues(alpha: 0.5)
                    : Colors.white.withValues(alpha: 0.2),
              ),
            ),
            child: Center(
              child: Text(
                displayMessage,
                style: TextStyle(
                  color: isShowdown && showdownAnimationComplete && isPlayerWinner
                      ? const Color(0xFFFFD700)
                      : Colors.white.withValues(alpha: 0.6),
                  fontSize: 16,
                  fontWeight: isPlayerWinner ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          AnimatedOpacity(
            duration: const Duration(milliseconds: 300),
            opacity: isPlayerLoser ? 0.5 : 1.0,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (isShowdown && playerCards.isNotEmpty)
                  SizedBox(
                    width: 165,
                    height: 126,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        GameLargeCard(
                          card: playerCards[0],
                          isHighlighted: showdownAnimationComplete && isPlayerWinner && !playerHasFolded && playerHand != null && playerHand.isCardInWinningHand(playerCards[0]),
                          isDimmed: isPlayerLoser || playerHasFolded,
                        ),
                        Positioned(
                          left: 75,
                          child: GameLargeCard(
                            card: playerCards.length > 1 ? playerCards[1] : playerCards[0],
                            isHighlighted: showdownAnimationComplete && isPlayerWinner && !playerHasFolded && playerHand != null && playerCards.length > 1 && playerHand.isCardInWinningHand(playerCards[1]),
                            isDimmed: isPlayerLoser || playerHasFolded,
                          ),
                        ),
                      ],
                    ),
                  )
                else if (playerHasFolded && foldedCards.isNotEmpty)
                  SizedBox(
                    width: foldedCards.length > 1 ? 165 : 90,
                    height: 126,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        GameLargeCard(card: foldedCards[0], isGhost: true),
                        if (foldedCards.length > 1)
                          Positioned(left: 75, child: GameLargeCard(card: foldedCards[1], isGhost: true)),
                      ],
                    ),
                  )
                else
                  GamePlayerCardsLarge(playerCards: playerCards),
                const Spacer(),
                GamePlayerAvatarLarge(
                  isDealer: dealerPosition == 0,
                  isMyTurn: isPlayerTurn && gamePhase != 'showdown',
                  playerChips: playerChips,
                  playerBet: playerBet,
                  formatChips: formatChips,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerActionButtons() {
    final callAmount = currentBet - playerBet;
    final canCheck = callAmount <= 0;
    final canRaise = playerChips > callAmount;

    return Builder(
      builder: (context) => Padding(
      padding: EdgeInsets.symmetric(horizontal: ResponsiveUtils.actionPadding(context)),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: AnimatedGameButton(
                  onTap: () => onAction(canCheck ? 'check' : (callAmount >= playerChips ? 'allin' : 'call')),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                  ),
                  child: Center(
                    child: Text(
                      canCheck ? 'Check' : (callAmount >= playerChips ? 'All-In' : 'Call ${formatChips(callAmount)}'),
                      style: const TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AnimatedGameButton(
                  onTap: canRaise ? onShowRaiseSlider : null,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: canRaise ? Colors.white : Colors.grey.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Text(
                      'Raise',
                      style: TextStyle(
                        color: canRaise ? Colors.black : Colors.black.withValues(alpha: 0.3),
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Fold button
          GestureDetector(
            onTap: onAnimateFold,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
              ),
              child: Center(
                child: Text(
                  'Fold',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              GestureDetector(
                onVerticalDragUpdate: (details) => onDragUpdate(details.delta.dy),
                onVerticalDragEnd: (_) => onDragEnd(),
                child: isFolding
                    ? SlideTransition(
                        position: foldSlideAnimation,
                        child: FadeTransition(
                          opacity: foldOpacityAnimation,
                          child: GamePlayerCardsLarge(playerCards: playerCards),
                        ),
                      )
                    : Transform.translate(
                        offset: Offset(0, dragOffset * 0.5),
                        child: Opacity(
                          opacity: (1.0 + dragOffset / 200).clamp(0.3, 1.0),
                          child: GamePlayerCardsLarge(playerCards: playerCards),
                        ),
                      ),
              ),
              const Spacer(),
              GamePlayerAvatarLarge(
                isDealer: dealerPosition == 0,
                isMyTurn: true,
                playerChips: playerChips,
                playerBet: playerBet,
                formatChips: formatChips,
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildPlayerAreaWithCards() {
    final callAmount = currentBet - playerBet;
    final canCheck = callAmount <= 0;

    return Builder(
      builder: (context) => Padding(
      padding: EdgeInsets.symmetric(horizontal: ResponsiveUtils.actionPadding(context)),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                  ),
                  child: Center(
                    child: Text(
                      canCheck ? 'Check' : (callAmount >= playerChips ? 'All-In' : 'Call ${formatChips(callAmount)}'),
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 16),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Text('Raise', style: TextStyle(color: Colors.black.withValues(alpha: 0.4), fontSize: 16, fontWeight: FontWeight.w600)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              GamePlayerCardsLarge(playerCards: playerCards),
              const Spacer(),
              GamePlayerAvatarLarge(
                isDealer: dealerPosition == 0,
                isMyTurn: false,
                playerChips: playerChips,
                playerBet: playerBet,
                formatChips: formatChips,
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }
}
