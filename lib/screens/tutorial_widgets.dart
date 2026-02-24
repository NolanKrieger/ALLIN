import 'package:flutter/material.dart';
import '../services/user_preferences.dart';
import '../widgets/common/animated_buttons.dart';
import 'tutorial_data.dart';

// ─── Bot Row (matches GameTableWidget._buildParticipantAvatar) ───

class TutorialBotRow extends StatelessWidget {
  final int bot1Chips;
  final int bot2Chips;
  final String bot1Action;
  final String bot2Action;
  final List<TutorialCard>? bot1Cards;
  final List<TutorialCard>? bot2Cards;
  final int dealerBot; // 1 or 2

  const TutorialBotRow({
    super.key,
    required this.bot1Chips,
    required this.bot2Chips,
    required this.bot1Action,
    required this.bot2Action,
    this.bot1Cards,
    this.bot2Cards,
    this.dealerBot = 1,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      height: 110,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final bots = [
            _BotData('B1', bot1Chips, bot1Action, bot1Cards, dealerBot == 1),
            _BotData('B2', bot2Chips, bot2Action, bot2Cards, dealerBot == 2),
          ];

          const avatarWidth = 68.0;
          final totalWidth = bots.length * (avatarWidth + 4);
          final startX = (constraints.maxWidth - totalWidth) / 2;

          return Stack(
            children: [
              for (int i = 0; i < bots.length; i++)
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeOutCubic,
                  left: startX + (i * (avatarWidth + 4)),
                  top: 0,
                  bottom: 0,
                  child: _buildBotAvatar(bots[i]),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBotAvatar(_BotData bot) {
    final hasFolded = bot.action.contains('FOLD');
    final isTurn = bot.action.isEmpty && !hasFolded; // simplified turn indicator

    // Border color: white when it's their turn
    Color? borderColor;
    if (isTurn) {
      borderColor = Colors.white.withValues(alpha: 0.9);
    }

    String getAvatar(String name) {
      return name == 'B1' ? '🤖' : '🦊';
    }

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: 1.0,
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
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: hasFolded
                        ? Colors.grey.shade800
                        : Colors.white.withValues(alpha: 0.1),
                    border: borderColor != null
                        ? Border.all(color: borderColor, width: 3)
                        : null,
                    boxShadow: hasFolded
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
                      getAvatar(bot.name),
                      style: TextStyle(
                        fontSize: 20,
                        color: hasFolded ? Colors.grey : null,
                      ),
                    ),
                  ),
                ),
                // Dealer badge
                if (bot.isDealer)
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
                        child: Text(
                          'D',
                          style: TextStyle(
                            color: Colors.black,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            // Name
            Text(
              bot.name,
              style: TextStyle(
                color: hasFolded ? Colors.grey : Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            // Chips (yellow like game)
            Text(
              formatTutorialChips(bot.chips),
              style: TextStyle(
                color: hasFolded ? Colors.grey : Colors.yellow.shade500,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
            // Action badge (tutorial-specific)
            if (bot.action.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 2),
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: hasFolded
                      ? Colors.red.withValues(alpha: 0.3)
                      : const Color(0xFF00D46A).withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  bot.action,
                  style: TextStyle(
                    color: hasFolded
                        ? Colors.red.shade300
                        : const Color(0xFF00D46A),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BotData {
  final String name;
  final int chips;
  final String action;
  final List<TutorialCard>? cards;
  final bool isDealer;

  _BotData(this.name, this.chips, this.action, this.cards, this.isDealer);
}

// ─── Community Cards (matches GameTableWidget.buildCommunityCardsWithPot) ───

class TutorialCommunityCards extends StatelessWidget {
  final List<TutorialCard> visibleCards;
  final bool highlightCards;
  final int pot;

  const TutorialCommunityCards({
    super.key,
    required this.visibleCards,
    required this.highlightCards,
    required this.pot,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Cards row with spaceBetween (like game)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (int i = 0; i < 5; i++)
                i < visibleCards.length
                    ? _buildCommunityCard(visibleCards[i],
                        isHighlighted: highlightCards)
                    : _buildEmptyCardSlot(),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Pot below cards (centered, like game)
        Text(
          formatTutorialChips(pot),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildCommunityCard(TutorialCard card,
      {bool isHighlighted = false}) {
    final isRed = card.isRed;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: 58,
      height: 82,
      decoration: BoxDecoration(
        color: Colors.white,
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
              color: Colors.black.withValues(alpha: 0.3),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
        ],
        border: isHighlighted
            ? Border.all(color: const Color(0xFFFFD700), width: 3)
            : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            card.rank,
            style: TextStyle(
              color: isRed ? Colors.red.shade700 : Colors.black,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            card.suit,
            style: TextStyle(
              color: isRed ? Colors.red.shade700 : Colors.black,
              fontSize: 26,
            ),
          ),
        ],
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
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
    );
  }
}

// ─── Player Area (matches GamePlayerActionArea + GamePlayerAvatarLarge + GameLargeCard) ───

class TutorialPlayerArea extends StatelessWidget {
  final TutorialLesson currentLesson;
  final TutorialStep currentStep;
  final bool showPlayerCards;
  final bool lessonComplete;
  final int playerChips;
  final int currentBet;
  final int playerBet;
  final VoidCallback onNextStep;
  final VoidCallback onNextLesson;
  final VoidCallback onReplayLesson;
  final void Function(String action) onPlayerAction;
  final bool isLastLesson;

  const TutorialPlayerArea({
    super.key,
    required this.currentLesson,
    required this.currentStep,
    required this.showPlayerCards,
    required this.lessonComplete,
    required this.playerChips,
    required this.currentBet,
    required this.playerBet,
    required this.onNextStep,
    required this.onNextLesson,
    required this.onReplayLesson,
    required this.onPlayerAction,
    required this.isLastLesson,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40),
      child: Column(
        children: [
          if (!lessonComplete) _buildActionButtonsRow(),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Player cards (overlapping stack like game)
              if (showPlayerCards)
                _buildPlayerCardsStack()
              else
                SizedBox(
                  width: 165,
                  height: 126,
                  child: Stack(
                    children: [
                      _buildCardBack(),
                      Positioned(
                        left: 75,
                        child: _buildCardBack(),
                      ),
                    ],
                  ),
                ),
              const Spacer(),
              _buildPlayerAvatar(),
            ],
          ),
          const SizedBox(height: 16),
          if (lessonComplete) _buildLessonCompleteButtons(),
        ],
      ),
    );
  }

  Widget _buildPlayerCardsStack() {
    final cards = currentLesson.playerCards;
    const cardWidth = 90.0;
    const overlap = 15.0;
    final totalWidth =
        cards.length > 1 ? (cardWidth * 2 - overlap) : cardWidth;

    return SizedBox(
      width: totalWidth,
      height: 126,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (cards.isNotEmpty)
            _buildLargeCard(cards[0],
                isHighlighted: currentStep.highlightCards),
          if (cards.length > 1)
            Positioned(
              left: cardWidth - overlap,
              child: _buildLargeCard(cards[1],
                  isHighlighted: currentStep.highlightCards),
            ),
        ],
      ),
    );
  }

  /// Large player card (matches GameLargeCard: 90x126, 12px radius, bold shadows)
  Widget _buildLargeCard(TutorialCard card, {bool isHighlighted = false}) {
    final isRed = card.isRed;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: 90,
      height: 126,
      decoration: BoxDecoration(
        color: Colors.white,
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
              color: Colors.black.withValues(alpha: 0.4),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
        ],
        border: isHighlighted
            ? Border.all(color: const Color(0xFFFFD700), width: 3)
            : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            card.rank,
            style: TextStyle(
              color: isRed ? Colors.red.shade700 : Colors.black,
              fontSize: 32,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            card.suit,
            style: TextStyle(
              color: isRed ? Colors.red.shade700 : Colors.black,
              fontSize: 34,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardBack() {
    return Container(
      width: 90,
      height: 126,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2A2A3E), Color(0xFF1A1A2E)],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
    );
  }

  /// Player avatar (matches GamePlayerAvatarLarge exactly)
  Widget _buildPlayerAvatar() {
    final isMyTurn = currentStep.requiredAction != null;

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
          color: isMyTurn
              ? const Color(0xFF00D46A)
              : Colors.white.withValues(alpha: 0.1),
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
                  color: isMyTurn
                      ? const Color(0xFF00D46A)
                      : Colors.white.withValues(alpha: 0.1),
                  border: Border.all(
                    color: isMyTurn
                        ? const Color(0xFF00D46A)
                        : Colors.white.withValues(alpha: 0.2),
                    width: 2,
                  ),
                ),
                child: Center(
                  child: Text(
                    UserPreferences.avatar,
                    style: TextStyle(
                        fontSize: 24,
                        color: isMyTurn ? Colors.black : null),
                  ),
                ),
              ),
              // Dealer badge (20x20 like game)
              Positioned(
                bottom: -4,
                right: -4,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: const Color(0xFF0A0A0A), width: 2),
                  ),
                  child: const Center(
                    child: Text(
                      'D',
                      style: TextStyle(
                        color: Colors.black,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'YOU',
            style: TextStyle(
              color: isMyTurn
                  ? const Color(0xFF00D46A)
                  : Colors.white.withValues(alpha: 0.5),
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 2),
          // Yellow chip text (matches game)
          Text(
            formatTutorialChips(playerChips),
            style: TextStyle(
              color: Colors.yellow.shade500,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          // Orange current bet
          if (playerBet > 0)
            Text(
              '(${formatTutorialChips(playerBet)})',
              style: TextStyle(
                color: Colors.orange.shade400,
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
            ),
        ],
      ),
    );
  }

  /// Action buttons (match game: transparent+white border for check/call, white bg for raise)
  Widget _buildActionButtonsRow() {
    final step = currentStep;
    final isActionStep = step.requiredAction != null;

    if (!isActionStep) {
      return const SizedBox.shrink();
    }

    // Fold action — show Fold + Check/Call row
    if (step.requiredAction == 'fold') {
      final canCheck = currentBet <= playerBet;
      return Row(
        children: [
          // Check / Call (dimmed, not the right action)
          Expanded(
            child: AnimatedGameButton(
              onTap: () => onPlayerAction(canCheck ? 'check' : 'call'),
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: Colors.white.withValues(alpha: 0.15)),
              ),
              child: Center(
                child: Text(
                  canCheck ? 'Check' : 'Call',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.3),
                      fontSize: 16),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Fold button
          Expanded(
            child: AnimatedGameButton(
              onTap: () => onPlayerAction('fold'),
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Center(
                child: Text(
                  'Fold',
                  style: TextStyle(
                    color: Colors.black,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    final canCheck = currentBet <= playerBet;

    return Row(
      children: [
        // Check / Call button (transparent bg, white border — matches game)
        Expanded(
          child: AnimatedGameButton(
            onTap: () => onPlayerAction(canCheck ? 'check' : 'call'),
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border:
                  Border.all(color: Colors.white.withValues(alpha: 0.3)),
            ),
            child: Center(
              child: Text(
                canCheck ? 'Check' : 'Call',
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        // Raise / All-In button (white bg, black text — matches game)
        Expanded(
          child: AnimatedGameButton(
            onTap: () => onPlayerAction(
                step.requiredAction == 'allin' ? 'allin' : 'raise'),
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                step.requiredAction == 'allin' ? 'All In' : 'Raise',
                style: const TextStyle(
                  color: Colors.black,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLessonCompleteButtons() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: onReplayLesson,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Replay'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: ElevatedButton(
            onPressed: onNextLesson,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00D46A),
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(
              isLastLesson ? 'Finish Tutorial' : 'Next Lesson',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Lion Guide (unchanged, tutorial-only overlay) ───

class TutorialLionGuide extends StatelessWidget {
  final TutorialStep currentStep;
  final bool waitingForAction;
  final bool lessonComplete;
  final Animation<double> bubbleAnimation;
  final VoidCallback? onTap;

  const TutorialLionGuide({
    super.key,
    required this.currentStep,
    required this.waitingForAction,
    required this.lessonComplete,
    required this.bubbleAnimation,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isTappable = !waitingForAction && !lessonComplete;

    return GestureDetector(
      onTap: isTappable ? onTap : null,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: ScaleTransition(
          scale: bubbleAnimation,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFD4AF37),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: const Center(
                    child: Text('🦁', style: TextStyle(fontSize: 24))),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          currentStep.lionMessage,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            height: 1.3,
                          ),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (currentStep.requiredAction != null)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF00D46A)
                                  .withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Your turn!',
                              style: TextStyle(
                                color: Color(0xFF00D46A),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        )
                      else if (!lessonComplete)
                        const Padding(
                          padding: EdgeInsets.only(left: 8),
                          child: Icon(
                            Icons.chevron_right,
                            size: 20,
                            color: Color(0xFFD4AF37),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Shared helpers ───

String formatTutorialChips(int chips) {
  if (chips >= 1000000) {
    return '${(chips / 1000000).toStringAsFixed(1)}M';
  } else if (chips >= 1000) {
    return '${(chips / 1000).toStringAsFixed(1)}K';
  }
  return chips.toString();
}
