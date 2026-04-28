import 'package:flutter/material.dart';
import '../widgets/common/mobile_wrapper.dart';
import '../services/user_preferences.dart';
import 'game_flow_logic.dart';
import 'game_setup_widget.dart';
import 'game_table_widget.dart';
import 'game_player_area_widget.dart';
import 'game_raise_dialog.dart';

class GameScreen extends StatefulWidget {
  final String gameMode;

  const GameScreen({
    super.key,
    required this.gameMode,
  });

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin, GameFlowLogicMixin {
  DateTime? _sessionStart;

  @override
  void initState() {
    super.initState();
    initFoldAnimation(this);
    _sessionStart = DateTime.now();
  }

  @override
  void dispose() {
    // Record play time for this session
    if (_sessionStart != null) {
      final minutes = DateTime.now().difference(_sessionStart!).inMinutes;
      if (minutes > 0) UserPreferences.addPlayTimeMinutes(minutes);
    }
    disposeFoldAnimation();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Show setup screen until user taps Play
    if (!gameStarted) {
      return GameSetupWidget(
        selectedBlindIndex: selectedBlindIndex,
        numberOfBots: numberOfBots,
        difficulty: difficulty,
        buyInAmount: buyInAmount,
        onBlindIndexChanged: (index) => setState(() => selectedBlindIndex = index),
        onNumberOfBotsChanged: (count) => setState(() => numberOfBots = count),
        onDifficultyChanged: (diff) => setState(() => difficulty = diff),
        onBuyInAmountChanged: (amount) => setState(() => buyInAmount = amount),
        onPlay: () {
          final selectedLevel = GameFlowLogicMixin.blindLevels[selectedBlindIndex];
          setState(() {
            gameStarted = true;
            buyInAmount = 100000;
            playerChips = 100000;
            bigBlind = selectedLevel['bigBlind'] as int;
          });
          startNewHand();
        },
        formatChipsLong: formatChipsLong,
      );
    }

    // Build participant list for table widget
    final totalBots = bots.length;
    final includePlayerInRow = totalBots > 5;
    final allParticipants = <Participant>[];

    if (includePlayerInRow) {
      allParticipants.add(Participant(
        name: 'You',
        chips: playerChips,
        currentBet: playerBet,
        hasFolded: playerHasFolded,
        isCurrentTurn: currentActorIndex == 0 && gamePhase != 'showdown',
        isPlayer: true,
        isDealer: dealerPosition == 0,
        cards: playerCards,
        seatIndex: 0,
      ));
    }

    allParticipants.addAll(List.generate(
        bots.length,
        (i) => Participant(
              name: bots[i].name,
              chips: bots[i].chips,
              currentBet: bots[i].currentBet,
              hasFolded: bots[i].hasFolded,
              isCurrentTurn: currentActorIndex == i + 1 && gamePhase != 'showdown',
              isPlayer: false,
              isDealer: dealerPosition == i + 1,
              cards: bots[i].cards,
              seatIndex: i + 1,
            )));

    final tableWidget = GameTableWidget(
      gamePhase: gamePhase,
      pot: pot,
      currentActorIndex: currentActorIndex,
      dealerPosition: dealerPosition,
      communityCards: communityCards,
      winnerDescription: winnerDescription,
      showdownAnimationComplete: showdownAnimationComplete,
      winningSeat: winningSeat,
      showdownHands: showdownHands,
      allParticipants: allParticipants,
      gameStarted: gameStarted,
      playerChips: playerChips,
      onBackPressed: () {
        if (gameStarted && playerChips > 0) {
          showCashOutDialog();
        } else {
          Navigator.pop(context);
        }
      },
      formatChips: formatChips,
      getShortHandName: getShortHandName,
    );

    return MobileWrapper(
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              tableWidget,
              const Spacer(flex: 2),
              tableWidget.buildCommunityCardsWithPot(),
              const Spacer(flex: 3),
              GamePlayerActionArea(
                playerHasFolded: playerHasFolded,
                gamePhase: gamePhase,
                playerChips: playerChips,
                isPlayerTurn: isPlayerTurn,
                currentBet: currentBet,
                playerBet: playerBet,
                lastRaiseAmount: lastRaiseAmount,
                pot: pot,
                dealerPosition: dealerPosition,
                playerCards: playerCards,
                foldedCards: foldedCards,
                winningSeat: winningSeat,
                showdownAnimationComplete: showdownAnimationComplete,
                showdownHands: showdownHands,
                playerIsAllIn: playerIsAllIn,
                isFolding: isFolding,
                dragOffset: dragOffset,
                foldSlideAnimation: foldSlideAnimation,
                foldOpacityAnimation: foldOpacityAnimation,
                formatChips: formatChips,
                onAction: (action, {int? amount}) => playerAction(action, amount: amount),
                onShowRaiseSlider: () {
                  final minRaise = currentBet + lastRaiseAmount;
                  showPracticeRaiseDialog(
                    context: context,
                    minRaise: minRaise,
                    maxRaise: playerChips + playerBet,
                    pot: pot,
                    currentBet: currentBet,
                    formatChips: formatChips,
                    onAction: (action, {int? amount}) => playerAction(action, amount: amount),
                  );
                },
                onDragUpdate: (dy) {
                  setState(() {
                    dragOffset += dy;
                    if (dragOffset > 0) dragOffset = 0;
                  });
                },
                onDragEnd: () {
                  if (dragOffset < -80) {
                    animateFold();
                  }
                  setState(() => dragOffset = 0);
                },
                onAnimateFold: animateFold,
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
