import 'package:flutter/foundation.dart';
import '../models/playing_card.dart';
import '../models/bot.dart';
import '../services/hand_evaluator.dart';
import '../logic/hand_lifecycle.dart';
import '../logic/player_actions.dart';
import '../logic/bot_ai.dart';
import '../logic/betting_round.dart';
import '../logic/showdown_logic.dart';

/// ViewModel for the practice / single-player game (GameScreen).
///
/// Mirrors every piece of mutable state from [GameFlowLogicMixin] and
/// exposes methods for phase transitions, player actions, and bot turns.
///
/// Unlike the mixin, this class does **not** call `setState` -- it calls
/// `notifyListeners()`.  The widget layer should use
/// `AnimatedBuilder` / `ListenableBuilder` or a provider to rebuild.
class GameFlowViewModel extends ChangeNotifier {
  // ---------------------------------------------------------------------------
  // Game settings
  // ---------------------------------------------------------------------------
  bool _gameStarted = false;
  int _numberOfBots = 1;
  String _difficulty = 'Medium';
  int _selectedBlindIndex = 0;
  int _buyInAmount = 5000;

  bool get gameStarted => _gameStarted;
  int get numberOfBots => _numberOfBots;
  String get difficulty => _difficulty;
  int get selectedBlindIndex => _selectedBlindIndex;
  int get buyInAmount => _buyInAmount;

  static const List<Map<String, dynamic>> blindLevels = [
    {'name': 'Micro', 'bigBlind': 100, 'minBuyIn': 5000, 'maxBuyIn': 10000},
    {'name': 'Low', 'bigBlind': 500, 'minBuyIn': 25000, 'maxBuyIn': 50000},
    {
      'name': 'Medium',
      'bigBlind': 1000,
      'minBuyIn': 50000,
      'maxBuyIn': 100000
    },
    {
      'name': 'High',
      'bigBlind': 5000,
      'minBuyIn': 250000,
      'maxBuyIn': 500000
    },
    {
      'name': 'VIP',
      'bigBlind': 10000,
      'minBuyIn': 500000,
      'maxBuyIn': 1000000
    },
  ];

  // ---------------------------------------------------------------------------
  // Core game state
  // ---------------------------------------------------------------------------
  int _pot = 0;
  int _playerChips = 0;
  int _playerBet = 0;
  int _playerTotalBetThisHand = 0;
  int _currentBet = 0;
  int _lastRaiseAmount = 0;
  int _bigBlind = 100;
  bool _isPlayerTurn = true;
  String _gamePhase = 'preflop';
  int _dealerPosition = 0;
  bool _bbHasOption = true;
  bool _playerHasActed = false;
  bool _playerHasFolded = false;
  bool _playerIsAllIn = false;
  int _currentActorIndex = 0;

  int get pot => _pot;
  int get playerChips => _playerChips;
  int get playerBet => _playerBet;
  int get playerTotalBetThisHand => _playerTotalBetThisHand;
  int get currentBet => _currentBet;
  int get lastRaiseAmount => _lastRaiseAmount;
  int get bigBlind => _bigBlind;
  bool get isPlayerTurn => _isPlayerTurn;
  String get gamePhase => _gamePhase;
  int get dealerPosition => _dealerPosition;
  bool get bbHasOption => _bbHasOption;
  bool get playerHasActed => _playerHasActed;
  bool get playerHasFolded => _playerHasFolded;
  bool get playerIsAllIn => _playerIsAllIn;
  int get currentActorIndex => _currentActorIndex;

  // ---------------------------------------------------------------------------
  // Cards
  // ---------------------------------------------------------------------------
  List<PlayingCard> _playerCards = [];
  List<PlayingCard> _communityCards = [];
  List<PlayingCard> _deck = [];
  List<PlayingCard> _foldedCards = [];

  List<PlayingCard> get playerCards => List.unmodifiable(_playerCards);
  List<PlayingCard> get communityCards => List.unmodifiable(_communityCards);
  List<PlayingCard> get foldedCards => List.unmodifiable(_foldedCards);

  // ---------------------------------------------------------------------------
  // Bots
  // ---------------------------------------------------------------------------
  List<Bot> _bots = [];
  String _winnerDescription = '';

  List<Bot> get bots => List.unmodifiable(_bots);
  String get winnerDescription => _winnerDescription;

  // ---------------------------------------------------------------------------
  // Showdown animation
  // ---------------------------------------------------------------------------
  bool _showdownAnimationComplete = false;
  int? _winningSeat;
  Map<int, EvaluatedHand> _showdownHands = {};

  bool get showdownAnimationComplete => _showdownAnimationComplete;
  int? get winningSeat => _winningSeat;
  Map<int, EvaluatedHand> get showdownHands =>
      Map.unmodifiable(_showdownHands);

  // ---------------------------------------------------------------------------
  // Fold animation state (simple booleans -- controllers stay in the widget)
  // ---------------------------------------------------------------------------
  bool _isFolding = false;
  double _dragOffset = 0.0;

  bool get isFolding => _isFolding;
  double get dragOffset => _dragOffset;

  // ---------------------------------------------------------------------------
  // Callback for requesting a delayed bot turn from the widget layer
  // (since the VM cannot use `Future.delayed` tied to `mounted`)
  // ---------------------------------------------------------------------------
  /// Set by the widget layer.  Called with the bot index when the VM needs
  /// the widget to schedule a delayed bot turn.
  void Function(int botIndex)? onScheduleBotTurn;

  /// Called by the widget layer when the game is over and the player busted.
  void Function()? onPlayerBusted;

  /// Called by the widget layer when bots are wiped and new ones should appear.
  void Function()? onAllBotsEliminated;

  // ---------------------------------------------------------------------------
  // Settings mutators
  // ---------------------------------------------------------------------------

  void setNumberOfBots(int n) {
    _numberOfBots = n;
    notifyListeners();
  }

  void setDifficulty(String d) {
    _difficulty = d;
    notifyListeners();
  }

  void setSelectedBlindIndex(int i) {
    _selectedBlindIndex = i;
    _bigBlind = blindLevels[i]['bigBlind'] as int;
    notifyListeners();
  }

  void setBuyInAmount(int amount) {
    _buyInAmount = amount;
    notifyListeners();
  }

  void setFolding(bool value) {
    _isFolding = value;
    notifyListeners();
  }

  void setDragOffset(double value) {
    _dragOffset = value;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  int _getTotalPlayers() => 1 + _bots.length;

  List<int> _getActivePlayers() {
    final active = <int>[];
    if (!_playerHasFolded) active.add(0);
    for (int i = 0; i < _bots.length; i++) {
      if (_bots[i].isActive) active.add(i + 1);
    }
    return active;
  }

  // ---------------------------------------------------------------------------
  // Game flow
  // ---------------------------------------------------------------------------

  void initializeBots() {
    final botChips = _buyInAmount > 0
        ? _buyInAmount
        : blindLevels[_selectedBlindIndex]['minBuyIn'] as int;
    _bots = List.generate(
      _numberOfBots,
      (index) => Bot(id: index, name: 'Bot ${index + 1}', chips: botChips),
    );
  }

  /// Mark the game as started and set initial player chips.
  void startGame() {
    _gameStarted = true;
    _playerChips = _buyInAmount > 0
        ? _buyInAmount
        : blindLevels[_selectedBlindIndex]['minBuyIn'] as int;
    notifyListeners();
  }

  /// Deal a new hand.
  void startNewHand() {
    if (_bots.isEmpty) initializeBots();

    _deck = HandLifecycle.createShuffledDeck();

    // Deal player cards
    _playerCards = [_deck.removeLast(), _deck.removeLast()];
    _playerBet = 0;
    _playerTotalBetThisHand = 0;
    _playerHasActed = false;
    _playerHasFolded = false;
    _playerIsAllIn = false;
    _foldedCards = [];

    // Deal bot cards
    for (var bot in _bots) {
      bot.reset();
      if (bot.chips > 0) {
        bot.cards = [_deck.removeLast(), _deck.removeLast()];
      }
    }

    _communityCards = [];

    // Rotate dealer
    final totalPlayers = _getTotalPlayers();
    int nextDealer = (_dealerPosition + 1) % totalPlayers;
    for (int i = 0; i < totalPlayers; i++) {
      int seat = (nextDealer + i) % totalPlayers;
      if (seat == 0 && !_playerHasFolded && _playerChips > 0) {
        _dealerPosition = seat;
        break;
      } else if (seat > 0 &&
          seat - 1 < _bots.length &&
          _bots[seat - 1].chips > 0) {
        _dealerPosition = seat;
        break;
      }
    }

    // Post blinds
    final blindResult = HandLifecycle.postBlinds(
      dealerPosition: _dealerPosition,
      totalPlayers: totalPlayers,
      bigBlind: _bigBlind,
      playerChips: _playerChips,
      bots: _bots,
    );

    _pot = blindResult.pot;
    _currentBet = blindResult.currentBet;
    _playerBet = blindResult.playerBet;
    _playerTotalBetThisHand = blindResult.playerTotalBetThisHand;
    _playerChips = blindResult.playerChips;
    _playerIsAllIn = blindResult.playerIsAllIn;

    _lastRaiseAmount = _bigBlind;
    _gamePhase = 'preflop';
    _winnerDescription = '';
    _showdownAnimationComplete = false;
    _winningSeat = null;
    _showdownHands = {};
    _bbHasOption = true;

    // First to act
    int firstToAct;
    if (totalPlayers == 2) {
      firstToAct = blindResult.sbSeat;
    } else {
      firstToAct = (blindResult.bbSeat + 1) % totalPlayers;
    }

    _currentActorIndex = firstToAct;
    _isPlayerTurn = firstToAct == 0;

    notifyListeners();

    if (!_isPlayerTurn) {
      onScheduleBotTurn?.call(_currentActorIndex - 1);
    }
  }

  /// Deal community cards for the next street.
  void dealCommunityCards() {
    _gamePhase = HandLifecycle.dealCommunityCards(
      gamePhase: _gamePhase,
      communityCards: _communityCards,
      deck: _deck,
    );

    // Reset bets for new betting round
    _currentBet = 0;
    _playerBet = 0;
    _playerHasActed = false;
    for (var bot in _bots) {
      bot.currentBet = 0;
      bot.hasActed = false;
      bot.lastAction = null;
    }
    _lastRaiseAmount = _bigBlind;

    // Post-flop: first active player left of dealer acts first
    final totalPlayers = _getTotalPlayers();
    int firstToAct = (_dealerPosition + 1) % totalPlayers;

    for (int i = 0; i < totalPlayers; i++) {
      int seat = (firstToAct + i) % totalPlayers;
      if (seat == 0 && !_playerHasFolded && _playerChips >= 0) {
        _currentActorIndex = 0;
        _isPlayerTurn = true;
        break;
      } else if (seat > 0 && _bots[seat - 1].isActive) {
        _currentActorIndex = seat;
        _isPlayerTurn = false;
        notifyListeners();
        onScheduleBotTurn?.call(seat - 1);
        return;
      }
    }

    notifyListeners();
  }

  /// Process a player action (fold, check, call, raise, allin).
  void playerAction(String action, {int? amount}) {
    if (!_isPlayerTurn || _playerHasFolded) return;

    _playerHasActed = true;

    if (action == 'fold') {
      _foldedCards = List.from(_playerCards);
    }

    final result = PlayerActions.processAction(
      action: action,
      amount: amount,
      playerChips: _playerChips,
      playerBet: _playerBet,
      playerTotalBetThisHand: _playerTotalBetThisHand,
      pot: _pot,
      currentBet: _currentBet,
      lastRaiseAmount: _lastRaiseAmount,
      bigBlind: _bigBlind,
      bbHasOption: _bbHasOption,
      bots: _bots,
    );

    if (result.playerHasFolded) _playerHasFolded = true;
    _playerIsAllIn = result.playerIsAllIn;
    _playerChips = result.playerChips;
    _playerBet = result.playerBet;
    _playerTotalBetThisHand = result.playerTotalBetThisHand;
    _pot = result.pot;
    _currentBet = result.currentBet;
    _lastRaiseAmount = result.lastRaiseAmount;
    _bbHasOption = result.bbHasOption;

    notifyListeners();

    if (result.shouldCheckForWinner) {
      _checkForWinner();
    } else if (result.shouldMoveToNext) {
      _moveToNextPlayer();
    }
  }

  /// Execute a bot's turn.  Called by the widget layer after a delay.
  void executeBotTurn(int botIndex) {
    if (botIndex < 0 || botIndex >= _bots.length) return;
    final bot = _bots[botIndex];
    if (bot.hasFolded || bot.isAllIn) {
      _moveToNextPlayer();
      return;
    }

    _isPlayerTurn = false;
    bot.lastAction = null;
    notifyListeners();

    final decision = BotAI.decide(
      bot: bot,
      currentBet: _currentBet,
      bigBlind: _bigBlind,
      lastRaiseAmount: _lastRaiseAmount,
      difficulty: _difficulty,
    );

    bot.hasActed = true;

    switch (decision.action) {
      case 'fold':
        bot.lastAction = 'FOLD';
        bot.hasFolded = true;
        notifyListeners();
        _checkForWinner();
        return;
      case 'check':
        bot.lastAction = 'CHECK';
        _bbHasOption = false;
        break;
      case 'call':
        final callAmount = _currentBet - bot.currentBet;
        int actualCall = callAmount > bot.chips ? bot.chips : callAmount;
        bot.lastAction = actualCall >= bot.chips ? 'ALL-IN' : 'CALL';
        bot.chips -= actualCall;
        bot.currentBet += actualCall;
        bot.totalBetThisHand += actualCall;
        _pot += actualCall;
        _bbHasOption = false;
        break;
      case 'allin':
        int actualCall = bot.chips;
        bot.lastAction = 'ALL-IN';
        bot.chips -= actualCall;
        bot.currentBet += actualCall;
        bot.totalBetThisHand += actualCall;
        _pot += actualCall;
        _bbHasOption = false;
        break;
      case 'raise':
        int totalBet =
            decision.raiseTotal ?? (_currentBet + _lastRaiseAmount);
        int addAmount = totalBet - bot.currentBet;
        int raiseBy = totalBet - _currentBet;
        bot.chips -= addAmount;
        bot.currentBet = totalBet;
        bot.totalBetThisHand += addAmount;
        _pot += addAmount;
        if (raiseBy >= _lastRaiseAmount) _lastRaiseAmount = raiseBy;
        _currentBet = totalBet;
        _bbHasOption = false;

        bool isFullRaise = raiseBy >= _lastRaiseAmount;
        if (isFullRaise && raiseBy > 0) {
          if (!_playerHasFolded && _playerChips > 0 && !_playerIsAllIn) {
            _playerHasActed = false;
          }
          for (var otherBot in _bots) {
            if (otherBot.id != bot.id &&
                otherBot.isActive &&
                !otherBot.isAllIn &&
                otherBot.chips > 0) {
              otherBot.hasActed = false;
            }
          }
        }
        bot.lastAction = bot.chips == 0 ? 'ALL-IN' : 'RAISE';
        break;
    }

    notifyListeners();
    _moveToNextPlayer();
  }

  /// Get the think time for the current difficulty level (ms).
  int getBotThinkTime() => BotAI.getThinkTime(_difficulty);

  // ---------------------------------------------------------------------------
  // Internal game flow
  // ---------------------------------------------------------------------------

  void _checkForWinner() {
    final activePlayers = _getActivePlayers();
    if (activePlayers.length == 1) {
      _endHand(winnerSeat: activePlayers[0]);
    } else {
      _moveToNextPlayer();
    }
  }

  void _moveToNextPlayer() {
    final totalPlayers = _getTotalPlayers();

    for (int i = 1; i <= totalPlayers; i++) {
      int nextSeat = (_currentActorIndex + i) % totalPlayers;

      if (nextSeat == 0) {
        if (!_playerHasFolded && !_playerIsAllIn) {
          bool needsToAct = (!_playerHasActed && _playerChips > 0) ||
              (_playerBet < _currentBet && _playerChips > 0);
          if (needsToAct) {
            _currentActorIndex = 0;
            _isPlayerTurn = true;
            notifyListeners();
            return;
          }
        }
      } else {
        final bot = _bots[nextSeat - 1];
        if (bot.isActive && !bot.isAllIn) {
          bool needsToAct = (!bot.hasActed && bot.chips > 0) ||
              (bot.currentBet < _currentBet && bot.chips > 0);
          if (needsToAct) {
            _currentActorIndex = nextSeat;
            _isPlayerTurn = false;
            notifyListeners();
            onScheduleBotTurn?.call(nextSeat - 1);
            return;
          }
        }
      }
    }

    _checkBettingRoundComplete();
  }

  void _checkBettingRoundComplete() {
    final result = BettingRound.checkComplete(
      gamePhase: _gamePhase,
      bbHasOption: _bbHasOption,
      dealerPosition: _dealerPosition,
      playerChips: _playerChips,
      playerBet: _playerBet,
      playerHasFolded: _playerHasFolded,
      playerIsAllIn: _playerIsAllIn,
      playerHasActed: _playerHasActed,
      currentBet: _currentBet,
      bots: _bots,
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
        _bbHasOption = false;
        _currentActorIndex = 0;
        _isPlayerTurn = true;
        _playerHasActed = false;
        notifyListeners();
        break;
      case BettingRoundAction.waitForBot:
        _bbHasOption = false;
        if (result.nextSeat != null) {
          _bots[result.nextSeat! - 1].hasActed = false;
          _currentActorIndex = result.nextSeat!;
          _isPlayerTurn = false;
          notifyListeners();
          onScheduleBotTurn?.call(result.nextSeat! - 1);
        }
        break;
      case BettingRoundAction.advancePhase:
        _advancePhase();
        break;
    }
  }

  Future<void> _dealToShowdown() async {
    final startingPhase = _gamePhase;

    if (startingPhase == 'preflop') {
      _deck.removeLast();
      _communityCards = [
        _deck.removeLast(),
        _deck.removeLast(),
        _deck.removeLast()
      ];
      _gamePhase = 'flop';
      notifyListeners();
      await Future.delayed(const Duration(milliseconds: 1500));
    }

    if (startingPhase == 'preflop' || startingPhase == 'flop') {
      _deck.removeLast();
      _communityCards.add(_deck.removeLast());
      _gamePhase = 'turn';
      notifyListeners();
      await Future.delayed(const Duration(milliseconds: 1500));
    }

    if (startingPhase == 'preflop' ||
        startingPhase == 'flop' ||
        startingPhase == 'turn') {
      _deck.removeLast();
      _communityCards.add(_deck.removeLast());
      _gamePhase = 'river';
      notifyListeners();
      await Future.delayed(const Duration(milliseconds: 1500));
    }

    _showdown();
  }

  void _advancePhase() {
    if (_gamePhase == 'river') {
      _showdown();
    } else {
      dealCommunityCards();
    }
  }

  void _showdown() {
    // Fill in missing community cards
    while (_communityCards.length < 5 && _deck.isNotEmpty) {
      _communityCards.add(_deck.removeLast());
    }

    final result = ShowdownLogic.evaluate(
      communityCards: _communityCards,
      playerCards: _playerCards,
      playerHasFolded: _playerHasFolded,
      playerTotalBetThisHand: _playerTotalBetThisHand,
      bots: _bots,
      pot: _pot,
      dealerPosition: _dealerPosition,
    );

    _gamePhase = 'showdown';
    _showdownAnimationComplete = false;
    _showdownHands = result.hands;
    _winningSeat = result.winningSeat;
    _winnerDescription = result.winnerDescription;
    notifyListeners();

    // The widget layer should handle the delayed animation completion
    // by calling completeShowdownAnimation() after 1 second and
    // distributeWinnings() after 3 seconds.
    Future.delayed(const Duration(seconds: 1), () {
      _showdownAnimationComplete = true;
      notifyListeners();
    });

    Future.delayed(const Duration(seconds: 3), () {
      _distributeWinnings(result.winnings);
    });
  }

  void _distributeWinnings(Map<int, int> winnings) {
    for (var entry in winnings.entries) {
      if (entry.key == 0) {
        _playerChips += entry.value;
      } else {
        _bots[entry.key - 1].chips += entry.value;
      }
    }
    _pot = 0;
    notifyListeners();

    Future.delayed(const Duration(seconds: 2), () {
      _checkGameOver();
    });
  }

  void _endHand({required int winnerSeat}) {
    if (winnerSeat == 0) {
      _playerChips += _pot;
    } else {
      _bots[winnerSeat - 1].chips += _pot;
    }
    _pot = 0;
    notifyListeners();

    Future.delayed(const Duration(seconds: 2), () {
      _checkGameOver();
    });
  }

  void _checkGameOver() {
    _bots = _bots.where((b) => b.chips > 0).toList();

    if (_playerChips <= 0) {
      notifyListeners();
      onPlayerBusted?.call();
      return;
    }

    if (_bots.isEmpty) {
      initializeBots();
      notifyListeners();
      onAllBotsEliminated?.call();
      return;
    }

    startNewHand();
  }

  // ---------------------------------------------------------------------------
  // Buy-back
  // ---------------------------------------------------------------------------

  /// Process a buy-back after the player busted.
  void processBuyBack(int amount) {
    _playerChips = amount;
    notifyListeners();
    if (_bots.isEmpty) initializeBots();
    startNewHand();
  }

  // ---------------------------------------------------------------------------
  // Cleanup
  // ---------------------------------------------------------------------------
  @override
  void dispose() {
    onScheduleBotTurn = null;
    onPlayerBusted = null;
    onAllBotsEliminated = null;
    super.dispose();
  }
}
