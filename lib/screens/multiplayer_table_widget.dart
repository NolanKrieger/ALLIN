import 'package:flutter/material.dart';
import '../models/game_room.dart';
import '../widgets/game/game_utils.dart';
import '../widgets/game/player_row_widgets.dart';

// ============================================================================
// PLAYERS ROW
// ============================================================================

/// The row of player/opponent avatars at the top of the game table.
class MultiplayerPlayersRow extends StatelessWidget {
  final GameRoom room;
  final List<GamePlayer> opponents;
  final GamePlayer currentPlayer;
  final String? currentUserId;
  final double remainingSeconds;
  final bool showdownAnimationComplete;
  final void Function(GamePlayer player) onPlayerTap;
  final VoidCallback? onInviteTap;

  const MultiplayerPlayersRow({
    super.key,
    required this.room,
    required this.opponents,
    required this.currentPlayer,
    required this.currentUserId,
    required this.remainingSeconds,
    required this.showdownAnimationComplete,
    required this.onPlayerTap,
    this.onInviteTap,
  });

  @override
  Widget build(BuildContext context) {
    final isShowdown = room.phase == 'showdown';
    final isSitAndGo = room.gameType.contains('sitandgo');
    final totalPlayers = opponents.length + 1; // Include current player count

    // Include player in row when we have 6+ total players (like practice mode)
    final includePlayerInRow = isSitAndGo && totalPlayers > 5;

    // Build all participants when including player in row
    final allParticipants = <GamePlayer>[];
    if (includePlayerInRow) {
      // Rebuild the list in seat order with current player included
      for (final player in room.players) {
        allParticipants.add(player);
      }
    }

    final displayList = includePlayerInRow ? allParticipants : opponents;
    final shouldCenterActivePlayer = displayList.length >= 4 && isSitAndGo;
    const maxVisible = 5;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      height: isShowdown ? 170 : 110, // Match GameScreen heights
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // For Sit and Go with many participants, center on active player with sliding animation
          if (shouldCenterActivePlayer) {
            // Find the index of the current turn player in display list
            int activeIndex = displayList.indexWhere((p) => p.uid == room.currentTurnPlayerId);

            // If current turn player not found, find the next player who will act
            if (activeIndex == -1) {
              final allPlayers = room.players;
              final currentTurnIdx = allPlayers.indexWhere((p) => p.uid == room.currentTurnPlayerId);

              if (currentTurnIdx != -1) {
                // Find this player in display list
                activeIndex = displayList.indexWhere((p) => p.uid == allPlayers[currentTurnIdx].uid);
              }

              if (activeIndex == -1) {
                // Find the next non-folded player in turn order
                for (int i = 0; i < allPlayers.length; i++) {
                  final player = allPlayers[i];
                  if (!player.hasFolded) {
                    activeIndex = displayList.indexWhere((p) => p.uid == player.uid);
                    if (activeIndex != -1) break;
                  }
                }
              }

              // Fallback to middle if we still can't find one
              if (activeIndex == -1) {
                activeIndex = displayList.length ~/ 2;
              }
            }

            final totalParticipants = displayList.length;

            // Calculate the offset to center the active player
            // Active player should be at position 2 (middle of 5 visible slots: 0,1,2,3,4)
            const centerSlot = maxVisible ~/ 2; // = 2

            // Calculate where each participant should be positioned
            // The active player goes to centerSlot, others are relative to that
            final availableWidth = constraints.maxWidth;
            const avatarWidth = 80.0;
            const avatarMargin = 8.0;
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
                    key: ValueKey(displayList[visibleIndices[slot]].uid),
                    builder: (context) {
                      final participantIndex = visibleIndices[slot];
                      final participant = displayList[participantIndex];
                      final isCurrentPlayer = participant.uid == currentUserId;
                      final isTheirTurn = room.currentTurnPlayerId == participant.uid;

                      // Calculate x position for this slot
                      final xPos = rowStartX + (slot * slotWidth);

                      return AnimatedPositioned(
                        key: ValueKey('pos_${participant.uid}'),
                        duration: const Duration(milliseconds: 400),
                        curve: Curves.easeOutCubic,
                        left: xPos,
                        top: 0,
                        bottom: 0,
                        child: ParticipantAvatar(
                          player: participant,
                          room: room,
                          isCurrentPlayer: isCurrentPlayer,
                          isTheirTurn: isTheirTurn,
                          remainingSeconds: remainingSeconds,
                          showdownAnimationComplete: showdownAnimationComplete,
                          onTap: () => onPlayerTap(participant),
                        ),
                      );
                    },
                  ),
              ],
            );
          }

          // Default behavior for smaller games - always show 5 slots
          const totalSlots = 5;

          final row = Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: List.generate(totalSlots, (index) {
              if (index < displayList.length) {
                final player = displayList[index];
                final isCurrentPlayer = player.uid == currentUserId;
                final isTheirTurn = room.currentTurnPlayerId == player.uid;
                return ParticipantAvatar(
                  player: player,
                  room: room,
                  isCurrentPlayer: isCurrentPlayer,
                  isTheirTurn: isTheirTurn,
                  remainingSeconds: remainingSeconds,
                  showdownAnimationComplete: showdownAnimationComplete,
                  onTap: () => onPlayerTap(player),
                );
              } else {
                // Empty slot - show "+" invite button
                return _EmptyPlayerSlot(onTap: onInviteTap);
              }
            }),
          );

          return Center(child: row);
        },
      ),
    );
  }
}

/// Empty player slot showing a "+" sign to invite friends.
class _EmptyPlayerSlot extends StatelessWidget {
  final VoidCallback? onTap;

  const _EmptyPlayerSlot({this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 68,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.15),
                  width: 1.5,
                ),
              ),
              child: Center(
                child: Icon(
                  Icons.add,
                  color: Colors.white.withValues(alpha: 0.4),
                  size: 22,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// COMMUNITY CARDS WITH POT
// ============================================================================

/// Community cards display with pot amount below.
class MultiplayerCommunityCards extends StatefulWidget {
  final GameRoom room;
  final bool showdownAnimationComplete;
  final bool Function(PlayingCard card, GameRoom room) isCardInWinningHand;

  const MultiplayerCommunityCards({
    super.key,
    required this.room,
    required this.showdownAnimationComplete,
    required this.isCardInWinningHand,
  });

  @override
  State<MultiplayerCommunityCards> createState() => _MultiplayerCommunityCardsState();
}

class _MultiplayerCommunityCardsState extends State<MultiplayerCommunityCards> {
  // Community card animation tracking
  int _lastCommunityCardCount = 0;
  final List<int> _animatedCardIndices = [];

  @override
  Widget build(BuildContext context) {
    final room = widget.room;
    final isShowdown = room.phase == 'showdown' && widget.showdownAnimationComplete;

    // Track new cards and trigger animations
    final currentCardCount = room.communityCards.length;
    if (currentCardCount > _lastCommunityCardCount) {
      // New cards dealt - animate them
      for (int i = _lastCommunityCardCount; i < currentCardCount; i++) {
        if (!_animatedCardIndices.contains(i)) {
          _animatedCardIndices.add(i);
        }
      }
      _lastCommunityCardCount = currentCardCount;
    } else if (currentCardCount < _lastCommunityCardCount) {
      // New hand started - reset animation tracking
      _lastCommunityCardCount = currentCardCount;
      _animatedCardIndices.clear();
    }

    return Column(
      children: [
        // Winner text that fades in during showdown (matching game_screen.dart)
        AnimatedOpacity(
          duration: const Duration(milliseconds: 500),
          opacity: isShowdown && room.winningHandName != null ? 1.0 : 0.0,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              room.winningHandName ?? '',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.6),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        // Community Cards Row - using spaceBetween like game_screen.dart
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < 5; i++)
                () {
                  final card = i < room.communityCards.length ? room.communityCards[i] : null;
                  final isHighlighted = isShowdown && card != null && widget.isCardInWinningHand(card, room);
                  final isDimmed = isShowdown && card != null && !widget.isCardInWinningHand(card, room);
                  final isNewCard = _animatedCardIndices.contains(i);

                  if (card == null) {
                    return buildEmptyCardSlot();
                  }

                  // Animate new cards with a flip effect
                  if (isNewCard) {
                    return TweenAnimationBuilder<double>(
                      duration: Duration(milliseconds: 300 + (i * 100)), // Stagger animation
                      tween: Tween(begin: 0.0, end: 1.0),
                      builder: (context, value, child) {
                        return Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, 0.001)
                            ..rotateY((1 - value) * 3.14159 / 2), // Flip from side
                          child: Opacity(
                            opacity: value,
                            child: Transform.scale(
                              scale: 0.8 + (0.2 * value), // Scale up slightly
                              child: buildMinimalCard(
                                card,
                                isHighlighted: isHighlighted,
                                isDimmed: isDimmed,
                              ),
                            ),
                          ),
                        );
                      },
                      onEnd: () {
                        // Remove from animated list after animation completes
                        if (mounted) {
                          setState(() {
                            _animatedCardIndices.remove(i);
                          });
                        }
                      },
                    );
                  }

                  return buildMinimalCard(
                    card,
                    isHighlighted: isHighlighted,
                    isDimmed: isDimmed,
                  );
                }(),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // Pot amount below cards - styled like the app's premium look
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                formatChips(room.pot),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// CARD BUILDING HELPERS (shared across multiplayer widgets)
// ============================================================================

/// Empty card slot matching game_screen.dart style
Widget buildEmptyCardSlot() {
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

/// Build a minimal card (community card size or hole card size)
Widget buildMinimalCard(PlayingCard? card,
    {bool isEmpty = false,
    bool isHoleCard = false,
    bool isHighlighted = false,
    bool isDimmed = false,
    bool isGhost = false}) {
  // Match game_screen.dart sizes exactly: 58x82 for community cards, 70x98 for hole cards
  final width = isHoleCard ? 70.0 : 58.0;
  final height = isHoleCard ? 98.0 : 82.0;

  if (isEmpty || card == null) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15), width: 2),
      ),
    );
  }

  final isRed = card.suit == '\u2665' || card.suit == '\u2666';

  // Ghost card style for folded cards (identical to game_screen.dart)
  if (isGhost) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2), width: 2),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            card.rank,
            style: TextStyle(
              color: (isRed ? Colors.red.shade300 : Colors.white).withValues(alpha: 0.4),
              fontSize: isHoleCard ? 24 : 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            card.suit,
            style: TextStyle(
              color: (isRed ? Colors.red.shade300 : Colors.white).withValues(alpha: 0.4),
              fontSize: isHoleCard ? 26 : 26,
            ),
          ),
        ],
      ),
    );
  }

  // Identical to game_screen.dart _buildMinimalCard
  return AnimatedContainer(
    duration: const Duration(milliseconds: 150),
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
      duration: const Duration(milliseconds: 150),
      opacity: isDimmed ? 0.5 : 1.0,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            card.rank,
            style: TextStyle(
              color: isDimmed ? Colors.grey : (isRed ? Colors.red.shade700 : Colors.black),
              fontSize: isHoleCard ? 24 : 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            card.suit,
            style: TextStyle(
              color: isDimmed ? Colors.grey : (isRed ? Colors.red.shade700 : Colors.black),
              fontSize: isHoleCard ? 26 : 26,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Build a card back (face-down card)
Widget buildCardBack({double width = 56, double height = 78}) {
  return Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFFE57373), Color(0xFFEF5350)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: Colors.white, width: 2),
    ),
    child: Center(
      child: Icon(
        Icons.radio_button_checked,
        color: Colors.white.withValues(alpha: 0.6),
        size: 28,
      ),
    ),
  );
}

/// Build large card identical to GameScreen's _buildLargeCard
Widget buildLargeCard(PlayingCard card, {bool isHighlighted = false, bool isDimmed = false, bool isGhost = false}) {
  const width = 90.0;
  const height = 126.0;
  final isRed = card.suit == '\u2665' || card.suit == '\u2666';

  // Ghost card style for folded cards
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
    duration: const Duration(milliseconds: 150),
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
      duration: const Duration(milliseconds: 150),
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

/// Build large player cards for bottom area
Widget buildPlayerCardsLarge(GamePlayer player) {
  const cardWidth = 90.0;
  const cardHeight = 126.0;
  const overlap = 15.0;
  const totalWidth = cardWidth * 2 - overlap;

  // If player has no cards yet or phase is waiting, show card backs
  if (player.cards.isEmpty || player.cards.length < 2) {
    return SizedBox(
      width: totalWidth,
      height: cardHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          buildCardBack(width: cardWidth, height: cardHeight),
          Positioned(
            left: cardWidth - overlap,
            child: buildCardBack(width: cardWidth, height: cardHeight),
          ),
        ],
      ),
    );
  }

  return SizedBox(
    width: totalWidth,
    height: cardHeight,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        buildLargeCard(player.cards[0]),
        Positioned(
          left: cardWidth - overlap,
          child: buildLargeCard(player.cards[1]),
        ),
      ],
    ),
  );
}
