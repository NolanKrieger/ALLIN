import 'package:flutter/material.dart';
import '../models/playing_card.dart';
import '../services/hand_evaluator.dart';
import '../services/user_preferences.dart';
import '../widgets/common/animated_buttons.dart';

/// Data class for participant information passed to the table widget.
class Participant {
  final String name;
  final int chips;
  final int currentBet;
  final bool hasFolded;
  final bool isCurrentTurn;
  final bool isPlayer;
  final bool isDealer;
  final List<PlayingCard> cards;
  final int seatIndex;

  Participant({
    required this.name,
    required this.chips,
    required this.currentBet,
    required this.hasFolded,
    required this.isCurrentTurn,
    required this.isPlayer,
    required this.isDealer,
    this.cards = const [],
    this.seatIndex = 0,
  });
}

/// StatelessWidget that displays the game table: top bar, players row,
/// community cards, and pot display.
class GameTableWidget extends StatelessWidget {
  final String gamePhase;
  final int pot;
  final int currentActorIndex;
  final int dealerPosition;
  final List<PlayingCard> communityCards;
  final String winnerDescription;
  final bool showdownAnimationComplete;
  final int? winningSeat;
  final Map<int, EvaluatedHand> showdownHands;
  final List<Participant> allParticipants;
  final bool gameStarted;
  final int playerChips;
  final VoidCallback onBackPressed;
  final String Function(int) formatChips;
  final String Function(HandRank) getShortHandName;

  const GameTableWidget({
    super.key,
    required this.gamePhase,
    required this.pot,
    required this.currentActorIndex,
    required this.dealerPosition,
    required this.communityCards,
    required this.winnerDescription,
    required this.showdownAnimationComplete,
    required this.winningSeat,
    required this.showdownHands,
    required this.allParticipants,
    required this.gameStarted,
    required this.playerChips,
    required this.onBackPressed,
    required this.formatChips,
    required this.getShortHandName,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Top bar
        _buildTopBar(context),

        // Players row
        _buildPlayersRow(),
      ],
    );
  }

  /// Build the community cards with pot display (used separately in the main layout)
  Widget buildCommunityCardsWithPot() {
    final isShowdown = gamePhase == 'showdown' && showdownAnimationComplete;
    final winnerHand = winningSeat != null ? showdownHands[winningSeat] : null;

    return Column(
      children: [
        // Winner text that fades in during showdown
        AnimatedOpacity(
          duration: const Duration(milliseconds: 500),
          opacity: isShowdown && winnerDescription.isNotEmpty ? 1.0 : 0.0,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              winnerDescription,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.6),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < 5; i++)
                () {
                  if (i >= communityCards.length) {
                    return _buildEmptyCardSlot();
                  }
                  final card = communityCards[i];
                  final isHighlighted = isShowdown && winnerHand != null && winnerHand.isCardInWinningHand(card);
                  final isDimmed = isShowdown && winnerHand != null && !winnerHand.isCardInWinningHand(card);
                  return _buildMinimalCard(card, isHighlighted: isHighlighted, isDimmed: isDimmed);
                }(),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Pot amount below cards
        Text(
          formatChips(pot),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          AnimatedPressButton(
            onTap: onBackPressed,
            child: const Icon(Icons.arrow_back, color: Colors.white, size: 24),
          ),
          const Spacer(),
          // Online/AI indicator
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: const Color(0xFF22C55E).withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.smart_toy, color: Color(0xFF22C55E), size: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayersRow() {
    final isShowdown = gamePhase == 'showdown';
    final totalParticipants = allParticipants.length;
    // Enable centering and sliding only when there are more participants than visible slots
    // This prevents duplicate keys and only shows the carousel when needed (6+ bots)
    const maxVisible = 5;
    // Include player in row when we have > 5 bots (total participants > 5 after adding player)
    final includePlayerInRow = totalParticipants > 5;
    final shouldCenterOnActive = totalParticipants > maxVisible;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      height: isShowdown ? 170 : 110,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Use Stack-based sliding animation for centering on active player
          if (shouldCenterOnActive) {
            // Find current actor index in allParticipants list
            int activeIndex;
            if (includePlayerInRow) {
              activeIndex = currentActorIndex;
            } else {
              activeIndex = currentActorIndex > 0 ? currentActorIndex - 1 : 0;
            }

            // Clamp activeIndex to valid range
            if (activeIndex < 0) activeIndex = 0;
            if (activeIndex >= totalParticipants) activeIndex = totalParticipants - 1;

            const centerSlot = maxVisible ~/ 2; // = 2 (middle of 5 slots)
            final availableWidth = constraints.maxWidth;
            const avatarWidth = 72.0;
            const avatarMargin = 4.0;
            const slotWidth = avatarWidth + avatarMargin;
            final rowWidth = maxVisible * slotWidth;
            final rowStartX = (availableWidth - rowWidth) / 2;

            // Build visible slots with circular wrapping
            // E.g., if activeIndex=0 and total=7, show: 5, 6, 0, 1, 2
            final visibleIndices = <int>[];
            for (int slot = 0; slot < maxVisible; slot++) {
              final offset = slot - centerSlot; // -2, -1, 0, 1, 2
              final idx = (activeIndex + offset + totalParticipants) % totalParticipants;
              visibleIndices.add(idx);
            }

            return Stack(
              clipBehavior: Clip.none,
              children: [
                for (int slot = 0; slot < visibleIndices.length; slot++)
                  Builder(
                    key: ValueKey(allParticipants[visibleIndices[slot]].seatIndex),
                    builder: (context) {
                      final participantIndex = visibleIndices[slot];
                      final participant = allParticipants[participantIndex];

                      // Calculate x position for this slot
                      final xPos = rowStartX + (slot * slotWidth);

                      return AnimatedPositioned(
                        key: ValueKey('pos_${participant.seatIndex}'),
                        duration: const Duration(milliseconds: 400),
                        curve: Curves.easeOutCubic,
                        left: xPos,
                        top: 0,
                        bottom: 0,
                        child: _buildParticipantAvatar(participant),
                      );
                    },
                  ),
              ],
            );
          }

          // Default behavior for smaller games - simple row
          final availableWidth = constraints.maxWidth;
          const avatarWidth = 68.0;
          final totalWidth = allParticipants.length * (avatarWidth + 4);
          final startX = (availableWidth - totalWidth) / 2;

          return Stack(
            children: [
              for (int i = 0; i < allParticipants.length; i++)
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeOutCubic,
                  left: startX + (i * (avatarWidth + 4)),
                  top: 0,
                  bottom: 0,
                  child: _buildParticipantAvatar(allParticipants[i]),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildParticipantAvatar(Participant p) {
    final isShowdown = gamePhase == 'showdown';
    final isWinner = winningSeat == p.seatIndex;
    final isLoser = isShowdown && showdownAnimationComplete && !isWinner && !p.hasFolded;
    final participantHand = showdownHands[p.seatIndex];

    // Avatar emoji based on name - use user's selected avatar for "You"
    String getAvatar(String name) {
      if (name == 'You') return UserPreferences.avatar;
      final avatars = ['🤖', '🦊', '🐸', '🦁', '🐼', '🐮', '🐧'];
      final index = int.tryParse(name.replaceAll(RegExp(r'[^0-9]'), '')) ?? 1;
      return avatars[(index - 1) % avatars.length];
    }

    // Border color: primary color if winner at showdown, white if their turn
    Color? borderColor;
    if (isShowdown && showdownAnimationComplete && isWinner) {
      borderColor = const Color(0xFF6366F1); // Primary color for winner
    } else if (p.isCurrentTurn) {
      borderColor = Colors.white.withValues(alpha: 0.9);
    }

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: isLoser ? 0.5 : 1.0,
      child: Container(
        width: 68,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                // Winner glow ring
                if (isShowdown && showdownAnimationComplete && isWinner)
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF6366F1).withValues(alpha: 0.6),
                          blurRadius: 12,
                          spreadRadius: 3,
                        ),
                      ],
                    ),
                  ),
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: p.hasFolded ? Colors.grey.shade800 : Colors.white.withValues(alpha: 0.1),
                    border: borderColor != null ? Border.all(color: borderColor, width: 3) : null,
                    boxShadow: p.hasFolded
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.6),
                              blurRadius: 8,
                              spreadRadius: 2,
                            ),
                          ]
                        : null,
                  ),
                  child: Center(
                    child: Text(
                      getAvatar(p.name),
                      style: TextStyle(
                        fontSize: 20,
                        color: p.hasFolded ? Colors.grey : null,
                      ),
                    ),
                  ),
                ),
                // Dealer badge
                if (p.isDealer)
                  Positioned(
                    bottom: -2,
                    right: -2,
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Text('D',
                            style: TextStyle(
                              color: Colors.black,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            )),
                      ),
                    ),
                  ),
                // Winner badge
                if (isShowdown && showdownAnimationComplete && isWinner)
                  Positioned(
                    top: -4,
                    left: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFD700),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text('WIN',
                          style: TextStyle(
                            color: Colors.black,
                            fontSize: 7,
                            fontWeight: FontWeight.bold,
                          )),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            // Name
            Text(
              p.name,
              style: TextStyle(
                color: p.hasFolded ? Colors.grey : Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            // Chips amount
            Text(
              formatChips(p.chips),
              style: TextStyle(
                color: p.hasFolded ? Colors.grey : Colors.white70,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
            // Current bet on separate line
            if (p.currentBet > 0)
              Text(
                '(${formatChips(p.currentBet)})',
                style: TextStyle(
                  color: p.hasFolded ? Colors.grey.withValues(alpha: 0.6) : Colors.orange.shade400,
                  fontSize: 9,
                  fontWeight: FontWeight.w500,
                ),
              ),
            // Show hole cards during showdown
            if (isShowdown && !p.hasFolded && p.cards.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildMiniCard(
                      p.cards[0],
                      isHighlighted: showdownAnimationComplete &&
                          isWinner &&
                          participantHand != null &&
                          participantHand.isCardInWinningHand(p.cards[0]),
                      isDimmed: isLoser,
                    ),
                    const SizedBox(width: 2),
                    if (p.cards.length > 1)
                      _buildMiniCard(
                        p.cards[1],
                        isHighlighted: showdownAnimationComplete &&
                            isWinner &&
                            participantHand != null &&
                            participantHand.isCardInWinningHand(p.cards[1]),
                        isDimmed: isLoser,
                      ),
                  ],
                ),
              ),
            // Show hand name during showdown
            if (isShowdown && showdownAnimationComplete && !p.hasFolded && participantHand != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  getShortHandName(participantHand.rank),
                  style: TextStyle(
                    color: isWinner ? const Color(0xFFFFD700) : Colors.white.withValues(alpha: 0.7),
                    fontSize: 9,
                    fontWeight: isWinner ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Build a mini card for showdown display
  Widget _buildMiniCard(PlayingCard card, {bool isHighlighted = false, bool isDimmed = false}) {
    const width = 28.0;
    const height = 38.0;
    final isRed = card.suit == '♥' || card.suit == '♦';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: isDimmed ? Colors.grey.shade300 : Colors.white,
        borderRadius: BorderRadius.circular(4),
        boxShadow: [
          if (isHighlighted) ...[
            BoxShadow(
              color: const Color(0xFFFFD700).withValues(alpha: 0.9),
              blurRadius: 10,
              spreadRadius: 2,
            ),
            BoxShadow(
              color: const Color(0xFFFFD700).withValues(alpha: 0.5),
              blurRadius: 16,
              spreadRadius: 4,
            ),
          ] else
            BoxShadow(
              color: Colors.black.withValues(alpha: isDimmed ? 0.1 : 0.3),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
        ],
        border: isHighlighted ? Border.all(color: const Color(0xFFFFD700), width: 2) : null,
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
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              card.suit,
              style: TextStyle(
                color: isDimmed ? Colors.grey : (isRed ? Colors.red.shade700 : Colors.black),
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMinimalCard(PlayingCard card,
      {bool isLarge = false, bool isHighlighted = false, bool isDimmed = false}) {
    final width = isLarge ? 70.0 : 58.0;
    final height = isLarge ? 98.0 : 82.0;
    final isRed = card.suit == '♥' || card.suit == '♦';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: isDimmed ? Colors.grey.shade300 : Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          if (isHighlighted) ...[
            BoxShadow(
              color: const Color(0xFFFFD700).withValues(alpha: 0.9),
              blurRadius: 16,
              spreadRadius: 3,
            ),
            BoxShadow(
              color: const Color(0xFFFFD700).withValues(alpha: 0.5),
              blurRadius: 25,
              spreadRadius: 6,
            ),
          ] else
            BoxShadow(
              color: Colors.black.withValues(alpha: isDimmed ? 0.1 : 0.3),
              blurRadius: 8,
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
                fontSize: isLarge ? 24 : 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              card.suit,
              style: TextStyle(
                color: isDimmed ? Colors.grey : (isRed ? Colors.red.shade700 : Colors.black),
                fontSize: isLarge ? 26 : 26,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyCardSlot() {
    return Container(
      width: 58,
      height: 82,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
    );
  }
}
