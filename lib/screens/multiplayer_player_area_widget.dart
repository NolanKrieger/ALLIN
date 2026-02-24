import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import '../models/game_room.dart';
import '../services/user_preferences.dart';
import '../widgets/game/game_utils.dart';
import '../widgets/common/animated_buttons.dart';
import 'multiplayer_table_widget.dart';

// ============================================================================
// SWIPEABLE PLAYER AREA (when it's the player's turn)
// ============================================================================

/// The bottom player area with swipeable cards and action buttons.
/// Shown when it's the current player's turn.
class MultiplayerSwipeablePlayerArea extends StatefulWidget {
  final GamePlayer player;
  final GameRoom room;
  final bool isProcessingAction;
  final VoidCallback onCheckOrCall;
  final VoidCallback onRaise;
  final Future<void> Function(List<PlayingCard> cards) onFold;

  const MultiplayerSwipeablePlayerArea({
    super.key,
    required this.player,
    required this.room,
    required this.isProcessingAction,
    required this.onCheckOrCall,
    required this.onRaise,
    required this.onFold,
  });

  @override
  State<MultiplayerSwipeablePlayerArea> createState() => _MultiplayerSwipeablePlayerAreaState();
}

class _MultiplayerSwipeablePlayerAreaState extends State<MultiplayerSwipeablePlayerArea>
    with TickerProviderStateMixin {
  double _dragOffset = 0.0;

  /// Smoothly animate drag offset back to zero
  void _animateDragReset() {
    if (!mounted) {
      _dragOffset = 0;
      return;
    }
    // Use a simple animated reset
    const duration = Duration(milliseconds: 200);
    final startOffset = _dragOffset;

    // Create a simple animation using a ticker
    late final AnimationController resetController;
    resetController = AnimationController(
      vsync: this,
      duration: duration,
    )
      ..addListener(() {
        if (mounted) {
          setState(() {
            _dragOffset = startOffset * (1 - resetController.value);
          });
        } else {
          resetController.dispose();
        }
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed || status == AnimationStatus.dismissed) {
          resetController.dispose();
        }
      })
      ..forward();
  }

  @override
  Widget build(BuildContext context) {
    final player = widget.player;
    final room = widget.room;
    final callAmount = room.currentBet - player.currentBet;
    final canCheck = room.currentBet == player.currentBet;
    // Player can only raise if they have more chips than needed to call
    // If opponent's bet >= player's total chips, they can only call (all-in) or fold
    final canRaise = player.chips > callAmount;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40),
      child: Column(
        children: [
          // Action buttons row
          Row(
            children: [
              Expanded(
                child: AnimatedGameButton(
                  onTap: widget.isProcessingAction ? null : widget.onCheckOrCall,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                  ),
                  child: Center(
                    child: Text(
                      canCheck ? 'Check' : (callAmount >= player.chips ? 'All-In' : 'Call ${formatChips(callAmount)}'),
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w500),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AnimatedGameButton(
                  onTap: (!canRaise || widget.isProcessingAction) ? null : widget.onRaise,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    gradient: canRaise
                        ? const LinearGradient(
                            colors: [Color(0xFF00D46A), Color(0xFF00A855)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          )
                        : null,
                    color: canRaise ? null : Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Text(
                      'Raise',
                      style: TextStyle(
                        color: canRaise ? Colors.white : Colors.white.withValues(alpha: 0.3),
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Cards area with swipe to fold (no text)
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Swipeable cards with fold animation - fixed width
              // Using Listener for universal mouse + touch support
              SizedBox(
                width: 165, // Fixed width for 2 overlapping large cards
                child: MouseRegion(
                  cursor: SystemMouseCursors.grab,
                  child: GestureDetector(
                    // Enable all pointer kinds for drag (including mouse)
                    supportedDevices: const {
                      PointerDeviceKind.touch,
                      PointerDeviceKind.mouse,
                      PointerDeviceKind.trackpad,
                      PointerDeviceKind.stylus,
                    },
                    onVerticalDragUpdate: (details) {
                      // Don't allow drag if processing action
                      if (widget.isProcessingAction) return;
                      setState(() {
                        _dragOffset += details.delta.dy;
                        // Clamp to only allow upward drag (max -150)
                        _dragOffset = _dragOffset.clamp(-150.0, 0.0);
                      });
                    },
                    onVerticalDragEnd: (details) async {
                      // Prevent multiple fold actions
                      if (widget.isProcessingAction) {
                        setState(() => _dragOffset = 0);
                        return;
                      }

                      // Lower threshold for easier fold trigger
                      // Also detect fast swipes even if distance is small
                      final velocity = details.primaryVelocity ?? 0;
                      if (_dragOffset < -60 || velocity < -400) {
                        setState(() => _dragOffset = 0);
                        // Delegate fold animation to parent
                        widget.onFold(player.cards);
                      } else {
                        // Animate back to original position
                        _animateDragReset();
                      }
                    },
                    onVerticalDragCancel: () {
                      _animateDragReset();
                    },
                    child: Transform.translate(
                            offset: Offset(0, _dragOffset * 0.5),
                            child: Opacity(
                              opacity: (1.0 + _dragOffset / 200).clamp(0.3, 1.0),
                              child: buildPlayerCardsLarge(player),
                            ),
                          ),
                  ),
                ),
              ),
              const Spacer(),
              MultiplayerPlayerAvatarLarge(player: player, room: room),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// FOLDING ANIMATION
// ============================================================================

/// Widget shown during fold animation - cards flying away.
class MultiplayerFoldingAnimation extends StatelessWidget {
  final GamePlayer player;
  final GameRoom room;
  final Animation<Offset> foldSlideAnimation;
  final Animation<double> foldOpacityAnimation;

  const MultiplayerFoldingAnimation({
    super.key,
    required this.player,
    required this.room,
    required this.foldSlideAnimation,
    required this.foldOpacityAnimation,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          // "Folding..." message
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.red.withValues(alpha: 0.4)),
            ),
            child: const Center(
              child: Text(
                'Folding...',
                style: TextStyle(
                  color: Colors.red,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Animated cards flying away
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              SlideTransition(
                position: foldSlideAnimation,
                child: FadeTransition(
                  opacity: foldOpacityAnimation,
                  child: SizedBox(
                    width: 120, // 70 * 2 - 20 overlap
                    height: 98,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        if (player.cards.isNotEmpty) buildMinimalCard(player.cards[0], isHoleCard: true),
                        if (player.cards.length > 1)
                          Positioned(
                            left: 50, // 70 - 20 overlap
                            child: buildMinimalCard(player.cards[1], isHoleCard: true),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const Spacer(),
              MultiplayerPlayerAvatarLarge(player: player, room: room),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// PLAYER AREA WITH CARDS (when it's NOT the player's turn)
// ============================================================================

/// Shows disabled action buttons while waiting (when it's not the player's turn).
class MultiplayerPlayerAreaWithCards extends StatelessWidget {
  final GamePlayer player;
  final GameRoom room;

  const MultiplayerPlayerAreaWithCards({
    super.key,
    required this.player,
    required this.room,
  });

  @override
  Widget build(BuildContext context) {
    // Show disabled action buttons while waiting (identical to game_screen.dart)
    final callAmount = room.currentBet - player.currentBet;
    final canCheck = callAmount <= 0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40),
      child: Column(
        children: [
          // Disabled action buttons (grayed out while opponent acts)
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  child: Center(
                    child: Text(
                      canCheck ? 'Check' : (callAmount >= player.chips ? 'All-In' : 'Call ${formatChips(callAmount)}'),
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.25), fontSize: 16),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Text(
                      'Raise',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.25), fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              buildPlayerCardsLarge(player),
              const Spacer(),
              MultiplayerPlayerAvatarLarge(player: player, room: room),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// WAIT MESSAGE (folded, showdown, waiting for players, etc.)
// ============================================================================

/// Shows a wait/status message with the player's cards and avatar.
class MultiplayerWaitMessage extends StatelessWidget {
  final GameRoom room;
  final GamePlayer player;
  final bool showdownAnimationComplete;
  final List<PlayingCard> foldedCards;
  final bool Function(PlayingCard card, GameRoom room) isCardInWinningHand;

  const MultiplayerWaitMessage({
    super.key,
    required this.room,
    required this.player,
    required this.showdownAnimationComplete,
    required this.foldedCards,
    required this.isCardInWinningHand,
  });

  @override
  Widget build(BuildContext context) {
    String message = 'Wait for the next hand';
    bool showSpinner = false;

    final isShowdown = room.phase == 'showdown';
    final isPlayerWinner = room.winnerId == player.uid;
    final isPlayerLoser = isShowdown && showdownAnimationComplete && !isPlayerWinner && !player.hasFolded;

    // Priority 1: Not enough players to start - show waiting message
    if (room.status == 'waiting' && room.players.length < 2) {
      message = 'Waiting for opponent...';
      showSpinner = true;
    } else if (room.status == 'waiting') {
      // Waiting status but have 2+ players - game should start soon
      message = 'Starting game...';
      showSpinner = true;
    } else if (room.phase == 'waiting_for_players') {
      message = 'Waiting for players...';
      showSpinner = true;
    } else if (isShowdown) {
      // During showdown, show simple status (matching game_screen.dart)
      message = isPlayerWinner ? 'You win!' : 'Showdown';
    } else if (player.hasFolded) {
      message = 'You folded';
    } else if (room.status == 'finished') {
      message = room.winnerId == player.uid ? 'You won!' : 'Hand complete';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          // Message bar - with winner highlight matching game_screen.dart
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
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (showSpinner) ...[
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Text(
                  message,
                  style: TextStyle(
                    color: isShowdown && showdownAnimationComplete && isPlayerWinner
                        ? const Color(0xFFFFD700)
                        : Colors.white.withValues(alpha: 0.6),
                    fontSize: 16,
                    fontWeight: isPlayerWinner ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Bottom area: cards and player info (matching game_screen.dart layout)
          AnimatedOpacity(
            duration: const Duration(milliseconds: 150),
            opacity: isPlayerLoser ? 0.5 : 1.0,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Player's cards - using large cards like game_screen.dart during showdown
                if (isShowdown && player.cards.isNotEmpty)
                  SizedBox(
                    width: 165, // 90 * 2 - 15 overlap (large cards)
                    height: 126,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        buildLargeCard(
                          player.cards[0],
                          isHighlighted: showdownAnimationComplete &&
                              isPlayerWinner &&
                              !player.hasFolded &&
                              isCardInWinningHand(player.cards[0], room),
                          isDimmed: isPlayerLoser || player.hasFolded,
                        ),
                        Positioned(
                          left: 75, // 90 - 15 overlap
                          child: buildLargeCard(
                            player.cards.length > 1 ? player.cards[1] : player.cards[0],
                            isHighlighted: showdownAnimationComplete &&
                                isPlayerWinner &&
                                !player.hasFolded &&
                                player.cards.length > 1 &&
                                isCardInWinningHand(player.cards[1], room),
                            isDimmed: isPlayerLoser || player.hasFolded,
                          ),
                        ),
                      ],
                    ),
                  )
                else if (player.hasFolded && foldedCards.isNotEmpty)
                  // Show ghost outline of folded cards (like game_screen.dart)
                  SizedBox(
                    width: foldedCards.length > 1 ? 165 : 90, // 90 * 2 - 15 overlap
                    height: 126,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        buildLargeCard(foldedCards[0], isGhost: true),
                        if (foldedCards.length > 1)
                          Positioned(
                            left: 75, // 90 - 15 overlap
                            child: buildLargeCard(foldedCards[1], isGhost: true),
                          ),
                      ],
                    ),
                  )
                else
                  buildPlayerCardsLarge(player),
                const Spacer(),
                // Player info
                MultiplayerPlayerAvatarLarge(player: player, room: room),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// PLAYER AVATAR LARGE (bottom right)
// ============================================================================

/// Build player avatar for bottom right - matches GameScreen's _buildPlayerAvatarLarge.
class MultiplayerPlayerAvatarLarge extends StatelessWidget {
  final GamePlayer player;
  final GameRoom? room;

  const MultiplayerPlayerAvatarLarge({
    super.key,
    required this.player,
    this.room,
  });

  @override
  Widget build(BuildContext context) {
    final playerAvatar = UserPreferences.avatar;
    final isMyTurn = room != null && room!.currentTurnPlayerId == player.uid && room!.phase != 'showdown';
    final isDealer = room != null &&
        room!.players.isNotEmpty &&
        room!.dealerIndex < room!.players.length &&
        player.uid == room!.players[room!.dealerIndex].uid;

    // Timer values for smooth animation via TweenAnimationBuilder
    double timerProgress = 0.0;
    int timerDurationMs = 0;
    if (isMyTurn && room!.turnStartTime != null) {
      final turnStart = DateTime.fromMillisecondsSinceEpoch(room!.turnStartTime!);
      final elapsed = DateTime.now().difference(turnStart).inMilliseconds / 1000.0;
      final remaining = (room!.turnTimeLimit - elapsed).clamp(0.0, room!.turnTimeLimit.toDouble());
      timerProgress = (remaining / room!.turnTimeLimit).clamp(0.0, 1.0);
      timerDurationMs = (remaining * 1000).toInt().clamp(0, room!.turnTimeLimit * 1000);
    }

    // Simplified player avatar matching game_screen.dart (no stats panel)
    return Container(
      width: 100,
      height: 126, // Match the large card height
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
          // Avatar circle with timer ring
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              // Timer ring when it's my turn (smooth 60fps animation)
              if (isMyTurn && room!.status == 'playing' && room!.turnStartTime != null)
                TweenAnimationBuilder<double>(
                  key: ValueKey(room!.turnStartTime),
                  tween: Tween(begin: timerProgress, end: 0.0),
                  duration: Duration(milliseconds: timerDurationMs),
                  curve: Curves.linear,
                  builder: (context, value, _) => SizedBox(
                    width: 58,
                    height: 58,
                    child: CircularProgressIndicator(
                      value: value.clamp(0.0, 1.0),
                      strokeWidth: 3,
                      backgroundColor: Colors.white.withValues(alpha: 0.1),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        value <= 0.3 ? Colors.red : const Color(0xFF00D46A),
                      ),
                    ),
                  ),
                ),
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
                    playerAvatar,
                    style: TextStyle(
                      fontSize: 24,
                      color: isMyTurn ? Colors.black : null,
                    ),
                  ),
                ),
              ),
              // Dealer badge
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
                      border: Border.all(
                        color: const Color(0xFF0A0A0A),
                        width: 2,
                      ),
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
          // Player label - show username instead of "YOU"
          Text(
            player.displayName.length > 8 ? '${player.displayName.substring(0, 8)}...' : player.displayName,
            style: TextStyle(
              color: isMyTurn ? const Color(0xFF00D46A) : Colors.white.withValues(alpha: 0.7),
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 2),
          // Chips amount
          Text(
            formatChips(player.chips),
            style: TextStyle(
              color: Colors.yellow.shade500,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          // Current bet if any
          if (player.currentBet > 0)
            Text(
              '(${formatChips(player.currentBet)})',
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
}
