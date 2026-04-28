import 'package:flutter/material.dart';
import '../models/playing_card.dart';
import '../models/bot.dart';
import '../services/hand_evaluator.dart';
import '../logic/hand_lifecycle.dart';
import '../logic/player_actions.dart';
import '../logic/bot_ai.dart';
import '../logic/betting_round.dart';
import '../logic/showdown_logic.dart';
import '../utils/formatters.dart' as fmt;
import '../utils/helpers.dart';
import '../services/user_preferences.dart';
import 'game_screen.dart';

/// Mixin containing all game state variables and game logic for the poker game.
/// Must be used on State<GameScreen> so it has access to setState, mounted, context, widget.
///
/// Delegates to extracted logic classes in lib/logic/ for testability.
mixin GameFlowLogicMixin on State<GameScreen> {
  // Game settings
  bool gameStarted = false;
  int numberOfBots = 1;
  String difficulty = 'Medium';

  // Blind level settings
  int selectedBlindIndex = 0;
  static const List<Map<String, dynamic>> blindLevels = [
    {'name': 'Micro', 'bigBlind': 100, 'minBuyIn': 5000, 'maxBuyIn': 10000},
    {'name': 'Low', 'bigBlind': 500, 'minBuyIn': 25000, 'maxBuyIn': 50000},
    {'name': 'Medium', 'bigBlind': 1000, 'minBuyIn': 50000, 'maxBuyIn': 100000},
    {'name': 'High', 'bigBlind': 5000, 'minBuyIn': 250000, 'maxBuyIn': 500000},
    {'name': 'VIP', 'bigBlind': 10000, 'minBuyIn': 500000, 'maxBuyIn': 1000000},
  ];
  int buyInAmount = 5000;

  // Game state
  int pot = 0;
  int playerChips = 0;
  int playerBet = 0;
  int playerTotalBetThisHand = 0;
  int currentBet = 0;
  int lastRaiseAmount = 0;
  int bigBlind = 100;
  bool isPlayerTurn = true;
  String gamePhase = 'preflop';
  int dealerPosition = 0;
  bool bbHasOption = true;
  bool playerHasActed = false;
  bool playerHasFolded = false;
  bool playerIsAllIn = false;
  int currentActorIndex = 0;

  // Cards
  List<PlayingCard> playerCards = [];
  List<PlayingCard> communityCards = [];
  List<PlayingCard> deck = [];

  // Bots
  List<Bot> bots = [];
  String winnerDescription = '';

  // Showdown animation
  bool showdownAnimationComplete = false;
  int? winningSeat;
  Map<int, EvaluatedHand> showdownHands = {};

  // Fold animation
  late AnimationController foldAnimationController;
  late Animation<Offset> foldSlideAnimation;
  late Animation<double> foldOpacityAnimation;
  bool isFolding = false;
  double dragOffset = 0.0;
  List<PlayingCard> foldedCards = [];

  void initFoldAnimation(TickerProvider vsync) {
    foldAnimationController = AnimationController(
      vsync: vsync,
      duration: const Duration(milliseconds: 400),
    );
    foldSlideAnimation = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(0, -2),
    ).animate(CurvedAnimation(parent: foldAnimationController, curve: Curves.easeInBack));
    foldOpacityAnimation = Tween<double>(
      begin: 1.0,
      end: 0.0,
    ).animate(CurvedAnimation(parent: foldAnimationController, curve: Curves.easeOut));
  }

  void disposeFoldAnimation() {
    foldAnimationController.dispose();
  }

  Future<void> animateFold() async {
    if (isFolding) return;
    setState(() => isFolding = true);
    await foldAnimationController.forward();
    playerAction('fold');
    foldAnimationController.reset();
    if (mounted) setState(() => isFolding = false);
  }

  void initializeBots() {
    final botChips = buyInAmount > 0 ? buyInAmount : blindLevels[selectedBlindIndex]['minBuyIn'] as int;
    bots = List.generate(
      numberOfBots,
      (index) => Bot(id: index, name: 'Bot ${index + 1}', chips: botChips),
    );
  }

  int getTotalPlayers() => 1 + bots.length;

  List<int> getActivePlayers() {
    List<int> active = [];
    if (!playerHasFolded) active.add(0);
    for (int i = 0; i < bots.length; i++) {
      if (bots[i].isActive) active.add(i + 1);
    }
    return active;
  }

  // ---------------------------------------------------------------------------
  // Core game flow — delegates to lib/logic/ classes
  // ---------------------------------------------------------------------------

  void startNewHand() {
    if (bots.isEmpty) initializeBots();

    setState(() {
      deck = HandLifecycle.createShuffledDeck();

      // Deal player cards
      playerCards = [deck.removeLast(), deck.removeLast()];
      playerBet = 0;
      playerTotalBetThisHand = 0;
      playerHasActed = false;
      playerHasFolded = false;
      playerIsAllIn = false;
      foldedCards = [];

      // Deal bot cards
      for (var bot in bots) {
        bot.reset();
        if (bot.chips > 0) {
          bot.cards = [deck.removeLast(), deck.removeLast()];
        }
      }

      communityCards = [];

      // Rotate dealer
      int nextDealer = (dealerPosition + 1) % getTotalPlayers();
      for (int i = 0; i < getTotalPlayers(); i++) {
        int seat = (nextDealer + i) % getTotalPlayers();
        if (seat == 0 && !playerHasFolded && playerChips > 0) {
          dealerPosition = seat;
          break;
        } else if (seat > 0 && seat - 1 < bots.length && bots[seat - 1].chips > 0) {
          dealerPosition = seat;
          break;
        }
      }

      // Post blinds via HandLifecycle
      final blindResult = HandLifecycle.postBlinds(
        dealerPosition: dealerPosition,
        totalPlayers: getTotalPlayers(),
        bigBlind: bigBlind,
        playerChips: playerChips,
        bots: bots,
      );

      pot = blindResult.pot;
      currentBet = blindResult.currentBet;
      playerBet = blindResult.playerBet;
      playerTotalBetThisHand = blindResult.playerTotalBetThisHand;
      playerChips = blindResult.playerChips;
      playerIsAllIn = blindResult.playerIsAllIn;

      lastRaiseAmount = bigBlind;
      gamePhase = 'preflop';
      winnerDescription = '';
      showdownAnimationComplete = false;
      winningSeat = null;
      showdownHands = {};
      bbHasOption = true;

      // First to act
      final totalPlayers = getTotalPlayers();
      int firstToAct;
      if (totalPlayers == 2) {
        firstToAct = blindResult.sbSeat;
      } else {
        firstToAct = (blindResult.bbSeat + 1) % totalPlayers;
      }

      currentActorIndex = firstToAct;
      isPlayerTurn = firstToAct == 0;

      if (!isPlayerTurn) {
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) _botTurn(currentActorIndex - 1);
        });
      }
    });
  }

  void dealCommunityCards() {
    setState(() {
      gamePhase = HandLifecycle.dealCommunityCards(
        gamePhase: gamePhase,
        communityCards: communityCards,
        deck: deck,
      );

      // Reset bets for new betting round
      currentBet = 0;
      playerBet = 0;
      playerHasActed = false;
      for (var bot in bots) {
        bot.currentBet = 0;
        bot.hasActed = false;
        bot.lastAction = null;
      }
      lastRaiseAmount = bigBlind;

      // Post-flop: first active player left of dealer acts first
      final totalPlayers = getTotalPlayers();
      int firstToAct = (dealerPosition + 1) % totalPlayers;

      for (int i = 0; i < totalPlayers; i++) {
        int seat = (firstToAct + i) % totalPlayers;
        if (seat == 0 && !playerHasFolded && playerChips >= 0) {
          currentActorIndex = 0;
          isPlayerTurn = true;
          break;
        } else if (seat > 0 && bots[seat - 1].isActive) {
          currentActorIndex = seat;
          isPlayerTurn = false;
          Future.delayed(const Duration(milliseconds: 500), () {
            if (mounted) _botTurn(seat - 1);
          });
          break;
        }
      }
    });
  }

  void playerAction(String action, {int? amount}) {
    if (!isPlayerTurn || playerHasFolded) return;

    setState(() {
      playerHasActed = true;

      if (action == 'fold') {
        foldedCards = List.from(playerCards);
        UserPreferences.recordFold();
      }

      final result = PlayerActions.processAction(
        action: action,
        amount: amount,
        playerChips: playerChips,
        playerBet: playerBet,
        playerTotalBetThisHand: playerTotalBetThisHand,
        pot: pot,
        currentBet: currentBet,
        lastRaiseAmount: lastRaiseAmount,
        bigBlind: bigBlind,
        bbHasOption: bbHasOption,
        bots: bots,
      );

      // Apply result
      if (result.playerHasFolded) playerHasFolded = true;
      playerIsAllIn = result.playerIsAllIn;
      playerChips = result.playerChips;
      playerBet = result.playerBet;
      playerTotalBetThisHand = result.playerTotalBetThisHand;
      pot = result.pot;
      currentBet = result.currentBet;
      lastRaiseAmount = result.lastRaiseAmount;
      bbHasOption = result.bbHasOption;

      if (result.shouldCheckForWinner) {
        _checkForWinner();
      } else if (result.shouldMoveToNext) {
        _moveToNextPlayer();
      }
    });
  }

  void _checkForWinner() {
    final activePlayers = getActivePlayers();
    if (activePlayers.length == 1) {
      _endHand(winnerSeat: activePlayers[0]);
    } else {
      _moveToNextPlayer();
    }
  }

  void _moveToNextPlayer() {
    final totalPlayers = getTotalPlayers();

    for (int i = 1; i <= totalPlayers; i++) {
      int nextSeat = (currentActorIndex + i) % totalPlayers;

      if (nextSeat == 0) {
        if (!playerHasFolded && !playerIsAllIn) {
          bool needsToAct = (!playerHasActed && playerChips > 0) || (playerBet < currentBet && playerChips > 0);
          if (needsToAct) {
            setState(() {
              currentActorIndex = 0;
              isPlayerTurn = true;
            });
            return;
          }
        }
      } else {
        final bot = bots[nextSeat - 1];
        if (bot.isActive && !bot.isAllIn) {
          bool needsToAct = (!bot.hasActed && bot.chips > 0) || (bot.currentBet < currentBet && bot.chips > 0);
          if (needsToAct) {
            setState(() {
              currentActorIndex = nextSeat;
              isPlayerTurn = false;
            });
            Future.delayed(const Duration(milliseconds: 500), () {
              if (mounted) _botTurn(nextSeat - 1);
            });
            return;
          }
        }
      }
    }

    _checkBettingRoundComplete();
  }

  void _botTurn(int botIndex) {
    if (botIndex < 0 || botIndex >= bots.length) return;
    final bot = bots[botIndex];
    if (bot.hasFolded || bot.isAllIn) {
      _moveToNextPlayer();
      return;
    }

    setState(() {
      isPlayerTurn = false;
      bot.lastAction = null;
    });

    final thinkTime = BotAI.getThinkTime(difficulty);

    Future.delayed(Duration(milliseconds: thinkTime), () {
      if (!mounted) return;

      final decision = BotAI.decide(
        bot: bot,
        currentBet: currentBet,
        bigBlind: bigBlind,
        lastRaiseAmount: lastRaiseAmount,
        difficulty: difficulty,
      );

      setState(() {
        bot.hasActed = true;

        switch (decision.action) {
          case 'fold':
            bot.lastAction = 'FOLD';
            bot.hasFolded = true;
            _checkForWinner();
            return;
          case 'check':
            bot.lastAction = 'CHECK';
            bbHasOption = false;
            break;
          case 'call':
            final callAmount = currentBet - bot.currentBet;
            int actualCall = callAmount > bot.chips ? bot.chips : callAmount;
            bot.lastAction = actualCall >= bot.chips ? 'ALL-IN' : 'CALL';
            bot.chips -= actualCall;
            bot.currentBet += actualCall;
            bot.totalBetThisHand += actualCall;
            pot += actualCall;
            bbHasOption = false;
            break;
          case 'allin':
            int actualCall = bot.chips;
            bot.lastAction = 'ALL-IN';
            bot.chips -= actualCall;
            bot.currentBet += actualCall;
            bot.totalBetThisHand += actualCall;
            pot += actualCall;
            bbHasOption = false;
            break;
          case 'raise':
            int totalBet = decision.raiseTotal ?? (currentBet + lastRaiseAmount);
            int addAmount = totalBet - bot.currentBet;
            int raiseBy = totalBet - currentBet;
            bot.chips -= addAmount;
            bot.currentBet = totalBet;
            bot.totalBetThisHand += addAmount;
            pot += addAmount;
            if (raiseBy >= lastRaiseAmount) lastRaiseAmount = raiseBy;
            currentBet = totalBet;
            bbHasOption = false;

            bool isFullRaise = raiseBy >= lastRaiseAmount;
            if (isFullRaise && raiseBy > 0) {
              if (!playerHasFolded && playerChips > 0 && !playerIsAllIn) {
                playerHasActed = false;
              }
              for (var otherBot in bots) {
                if (otherBot.id != bot.id && otherBot.isActive && !otherBot.isAllIn && otherBot.chips > 0) {
                  otherBot.hasActed = false;
                }
              }
            }

            bot.lastAction = bot.chips == 0 ? 'ALL-IN' : 'RAISE';
            break;
        }
        _moveToNextPlayer();
      });
    });
  }

  void _checkBettingRoundComplete() {
    final result = BettingRound.checkComplete(
      gamePhase: gamePhase,
      bbHasOption: bbHasOption,
      dealerPosition: dealerPosition,
      playerChips: playerChips,
      playerBet: playerBet,
      playerHasFolded: playerHasFolded,
      playerIsAllIn: playerIsAllIn,
      playerHasActed: playerHasActed,
      currentBet: currentBet,
      bots: bots,
    );

    switch (result.action) {
      case BettingRoundAction.endHand:
        if (result.winnerSeat != null) {
          _endHand(winnerSeat: result.winnerSeat!);
        }
        break;
      case BettingRoundAction.dealToShowdown:
        _dealToShowdown();
        break;
      case BettingRoundAction.waitForPlayer:
        bbHasOption = false;
        setState(() {
          currentActorIndex = 0;
          isPlayerTurn = true;
          playerHasActed = false;
        });
        break;
      case BettingRoundAction.waitForBot:
        bbHasOption = false;
        if (result.nextSeat != null) {
          bots[result.nextSeat! - 1].hasActed = false;
          currentActorIndex = result.nextSeat!;
          isPlayerTurn = false;
          Future.delayed(const Duration(milliseconds: 500), () {
            if (mounted) _botTurn(result.nextSeat! - 1);
          });
        }
        break;
      case BettingRoundAction.advancePhase:
        _advancePhase();
        break;
    }
  }

  void _dealToShowdown() async {
    final startingPhase = gamePhase;

    if (startingPhase == 'preflop') {
      setState(() {
        deck.removeLast();
        communityCards = [deck.removeLast(), deck.removeLast(), deck.removeLast()];
        gamePhase = 'flop';
      });
      await Future.delayed(const Duration(milliseconds: 1500));
      if (!mounted) return;
    }

    if (startingPhase == 'preflop' || startingPhase == 'flop') {
      setState(() {
        deck.removeLast();
        communityCards.add(deck.removeLast());
        gamePhase = 'turn';
      });
      await Future.delayed(const Duration(milliseconds: 1500));
      if (!mounted) return;
    }

    if (startingPhase == 'preflop' || startingPhase == 'flop' || startingPhase == 'turn') {
      setState(() {
        deck.removeLast();
        communityCards.add(deck.removeLast());
        gamePhase = 'river';
      });
      await Future.delayed(const Duration(milliseconds: 1500));
      if (!mounted) return;
    }

    _showdown();
  }

  void _advancePhase() {
    if (gamePhase == 'river') {
      _showdown();
    } else {
      dealCommunityCards();
    }
  }

  void _showdown() {
    // Fill in missing community cards
    while (communityCards.length < 5 && deck.isNotEmpty) {
      communityCards.add(deck.removeLast());
    }

    final result = ShowdownLogic.evaluate(
      communityCards: communityCards,
      playerCards: playerCards,
      playerHasFolded: playerHasFolded,
      playerTotalBetThisHand: playerTotalBetThisHand,
      bots: bots,
      pot: pot,
      dealerPosition: dealerPosition,
    );

    setState(() {
      gamePhase = 'showdown';
      showdownAnimationComplete = false;
      showdownHands = result.hands;
      winningSeat = result.winningSeat;
      winnerDescription = result.winnerDescription;
    });

    Future.delayed(const Duration(seconds: 1), () {
      if (mounted) setState(() => showdownAnimationComplete = true);
    });

    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) _distributeWinnings(result.winnings);
    });
  }

  void _distributeWinnings(Map<int, int> winnings) {
    setState(() {
      for (var entry in winnings.entries) {
        if (entry.key == 0) {
          playerChips += entry.value;
        } else {
          bots[entry.key - 1].chips += entry.value;
        }
      }
      pot = 0;
    });

    // Record stats when player wins at showdown
    final playerWinnings = winnings[0] ?? 0;
    if (playerWinnings > 0 && !playerHasFolded) {
      final handType = showdownHands[0]?.description ?? '';
      UserPreferences.recordHandWon(handType, playerWinnings);
      if (playerIsAllIn) UserPreferences.recordAllInWon();
    }

    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) _checkGameOver();
    });
  }

  void _endHand({required int winnerSeat}) {
    final wonPot = pot;
    setState(() {
      if (winnerSeat == 0) {
        playerChips += pot;
      } else {
        bots[winnerSeat - 1].chips += pot;
      }
      pot = 0;
    });

    // Record stats when player wins by making everyone fold
    if (winnerSeat == 0) {
      UserPreferences.recordHandWon('', wonPot); // No hand type for fold wins
      UserPreferences.recordBluffWin();
      if (playerIsAllIn) UserPreferences.recordAllInWon();
    }

    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) _checkGameOver();
    });
  }

  void _checkGameOver() {
    bots = bots.where((b) => b.chips > 0).toList();

    if (playerChips <= 0) {
      UserPreferences.recordGamePlayed(won: false);
      showBuyBackDialog();
      return;
    }

    if (bots.isEmpty) {
      UserPreferences.recordGamePlayed(won: true);
      setState(() => initializeBots());
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          showFeedback(context, 'New opponents joined the table!', type: FeedbackType.success);
          startNewHand();
        }
      });
      return;
    }

    startNewHand();
  }

  // ---------------------------------------------------------------------------
  // Dialogs — kept as instance methods since they need context
  // ---------------------------------------------------------------------------

  void showBuyBackDialog() {
    final minBuyIn = blindLevels[selectedBlindIndex]['minBuyIn'] as int;
    final maxBuyIn = blindLevels[selectedBlindIndex]['maxBuyIn'] as int;
    const canBuyBack = true;
    int selectedBuyIn = minBuyIn;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Column(
            children: [
              Text('\u{1F480}', style: TextStyle(fontSize: 48)),
              SizedBox(height: 8),
              Text('YOU BUSTED!', style: TextStyle(color: Colors.red, fontSize: 24, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF22C55E).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF22C55E).withValues(alpha: 0.3)),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.smart_toy_rounded, color: Color(0xFF22C55E), size: 24),
                    SizedBox(width: 8),
                    Text('Practice Mode', style: TextStyle(color: Color(0xFF22C55E), fontSize: 18, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (canBuyBack) ...[
                Text('Buy back in?', style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 16)),
                const SizedBox(height: 16),
                Text(formatChipsLong(selectedBuyIn), style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold)),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: const Color(0xFF00D46A),
                    inactiveTrackColor: Colors.white.withValues(alpha: 0.1),
                    thumbColor: const Color(0xFF00D46A),
                    overlayColor: const Color(0xFF00D46A).withValues(alpha: 0.2),
                  ),
                  child: Slider(
                    value: selectedBuyIn.toDouble(),
                    min: minBuyIn.toDouble(),
                    max: maxBuyIn.toDouble(),
                    onChanged: (value) => setDialogState(() => selectedBuyIn = value.toInt()),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(formatChipsLong(minBuyIn), style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12)),
                    Text(formatChipsLong(maxBuyIn), style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12)),
                  ],
                ),
              ] else ...[
                const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 48),
                const SizedBox(height: 8),
                Text(
                  'Not enough chips!\nNeed at least ${formatChipsLong(minBuyIn)} to continue.',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 14),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () { Navigator.pop(context); Navigator.pop(context); },
              child: const Text('Exit', style: TextStyle(color: Colors.white54)),
            ),
            if (!canBuyBack)
              ElevatedButton(
                onPressed: () { Navigator.pop(context); Navigator.pop(context); },
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6366F1)),
                child: const Text('Go to Shop', style: TextStyle(color: Colors.white)),
              ),
            if (canBuyBack)
              ElevatedButton(
                onPressed: () { Navigator.pop(context); _processBuyBack(selectedBuyIn); },
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00D46A)),
                child: const Text('Buy In', style: TextStyle(color: Colors.white)),
              ),
          ],
        ),
      ),
    );
  }

  void _processBuyBack(int amount) {
    setState(() => playerChips = amount);
    if (bots.isEmpty) initializeBots();
    startNewHand();
  }

  void showCashOutDialog() {
    final profit = playerChips - buyInAmount;
    final profitColor = profit >= 0 ? const Color(0xFF22C55E) : const Color(0xFFEF4444);
    final profitSign = profit >= 0 ? '+' : '';
    final bool hasPotContribution = playerBet > 0 || (gamePhase != 'preflop' && gamePhase != 'showdown' && pot > 0);
    final int potLoss = playerBet;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Cash Out', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.attach_money, color: Color(0xFFD4AF37), size: 48),
            const SizedBox(height: 16),
            Text(formatChipsLong(playerChips), style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('$profitSign${formatChipsLong(profit)} from buy-in', style: TextStyle(color: profitColor, fontSize: 14)),
            const SizedBox(height: 16),
            Text('Practice mode \u2014 your real balance is unaffected.', style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 14), textAlign: TextAlign.center),
            if (hasPotContribution) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber, color: Color(0xFFEF4444), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        potLoss > 0 ? 'You\'ll forfeit ${formatChipsLong(potLoss)} in the pot!' : 'Hand in progress - pot will be forfeited!',
                        style: const TextStyle(color: Color(0xFFEF4444), fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Keep Playing', style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            onPressed: () { Navigator.of(context).pop(); Navigator.of(context).pop(); },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00D46A)),
            child: const Text('Cash Out', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Formatting — delegates to lib/utils/formatters.dart
  // ---------------------------------------------------------------------------

  String formatChipsLong(int chips) => fmt.formatChipsLong(chips);
  String formatChips(int chips) => fmt.formatChipsShort(chips);
  String getShortHandName(HandRank rank) => fmt.getShortHandName(rank);
}
