import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:async';
import '../config/socket_config.dart';
import '../models/game_room.dart';
import '../services/game_service.dart';
import '../services/hand_evaluator.dart';
import '../widgets/common/mobile_wrapper.dart';
import '../widgets/common/animated_buttons.dart';
import 'multiplayer_table_widget.dart';
import 'multiplayer_player_area_widget.dart';
import 'multiplayer_actions_widget.dart';
import 'multiplayer_dialogs.dart';
import 'multiplayer_turn_timer.dart';
import 'multiplayer_room_handler.dart';
import 'multiplayer_showdown_handler.dart';
import '../widgets/friends/friends_list_dialog.dart';
import '../widgets/game/tournament_victory_screen.dart';
import '../widgets/game/tournament_hud.dart';
import '../services/socket_service.dart';
import '../services/tournament_service.dart';
import '../services/user_preferences.dart';

class MultiplayerGameScreen extends StatefulWidget {
  final String roomId;
  final bool autoStart;
  final int requiredPlayers;
  final bool allowRebuy;
  final int bigBlind;
  final int minBuyIn;
  final int maxBuyIn;

  const MultiplayerGameScreen({
    super.key,
    required this.roomId,
    this.autoStart = false,
    this.requiredPlayers = 2,
    this.allowRebuy = false,
    this.bigBlind = 100,
    this.minBuyIn = 5000,
    this.maxBuyIn = 10000,
  });

  @override
  State<MultiplayerGameScreen> createState() => _MultiplayerGameScreenState();
}

class _MultiplayerGameScreenState extends State<MultiplayerGameScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final GameService _gameService = GameService();
  final TextEditingController _chatController = TextEditingController();
  bool _isLoading = false;
  bool _hasAutoStarted = false;
  bool _hasTriggeredNewHand = false;
  bool _showingBuyBackDialog = false; // Track if buy-back dialog is open

  // Room connection tracking - prevent premature "Room not found" errors
  int _nullRoomCount = 0;
  static const int _maxNullRetries = 10; // Allow up to 5 seconds of null responses (10 * 500ms)
  bool _roomVerified = false; // True once we've successfully received room data

  // Heartbeat timer for presence detection
  Timer? _heartbeatTimer;

  // Fold animation (kept for the parent-level folding animation widget)
  late AnimationController _foldAnimationController;
  late Animation<Offset> _foldSlideAnimation;
  late Animation<double> _foldOpacityAnimation;
  bool _isFolding = false;
  List<PlayingCard> _foldedCards = []; // Store cards when folded to show ghost outline

  // Turn timer
  Timer? _turnTimer;
  double _remainingSeconds = 10.0;
  String? _lastTurnPlayerId;
  bool _hasAutoFolded = false;
  bool _timerStarted = false;
  GameRoom? _currentRoom; // Store latest room state for timer checks

  // Action debouncing
  bool _isProcessingAction = false;
  DateTime? _lastActionTime;

  // Guard against redundant timer scheduling (Bug #11)
  String? _lastTimerUpdateTurnId;

  // Showdown animation
  bool _showdownAnimationComplete = false;
  String? _lastShowdownPhase;
  EvaluatedHand? _winningHand;

  // Tournament victory (sit-and-go over)
  bool _showTournamentVictory = false;
  bool _tournamentVictoryTriggered = false;

  // SNG results from server (ELO changes)
  StreamSubscription? _sngResultsSub;
  Map<String, dynamic>? _sngResults;

  // Tournament event subscriptions
  StreamSubscription? _tournamentMovedSub;
  StreamSubscription? _tournamentFinishedSub;
  Map<String, dynamic>? _tournamentResults;

  // Per-game stats tracking (tracked directly from room stream)
  int _totalPlayersAtStart = 0;
  int _handsPlayedInGame = 0;
  int _peakChips = 0;
  int _lastSeenDealerIndex = -1;
  DateTime? _gameStartTime;
  int? _cachedElimPlacement; // Locked on first elimination so it doesn't shift
  int _eloAtGameStart = 0; // Snapshot to detect server-side ELO updates

  // Room leave guard
  bool _hasLeftRoom = false; // Guard against double leaveRoom calls

  // Cache the stream to prevent flickering on rebuild
  late final Stream<GameRoom?> _roomStream;

  @override
  void initState() {
    super.initState();
    // Register for app lifecycle events
    WidgetsBinding.instance.addObserver(this);

    // Snapshot ELO at game start to detect server-side updates
    _eloAtGameStart = UserPreferences.eloRating;

    // Cache the stream once - prevents recreation on every build which causes flickering
    _roomStream = _gameService.watchRoom(widget.roomId);

    _foldAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _foldSlideAnimation = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(0, -1.5),
    ).animate(CurvedAnimation(
      parent: _foldAnimationController,
      curve: Curves.easeOutCubic,
    ));
    _foldOpacityAnimation = Tween<double>(
      begin: 1.0,
      end: 0.0,
    ).animate(CurvedAnimation(
      parent: _foldAnimationController,
      curve: const Interval(0.5, 1.0, curve: Curves.easeOut),
    ));

    // Listen for SNG/Ranked results (ELO changes + achievement tracking)
    final socketService = SocketService();
    _sngResultsSub = socketService.sngResultsStream.listen((data) {
      if (mounted) {
        setState(() => _sngResults = data);
        // Cache ELO locally and track achievements
        final currentUid = _gameService.currentUserId;
        if (currentUid != null && data['placements'] != null) {
          final placements = data['placements'] as List<dynamic>;
          for (final p in placements) {
            final placement = p as Map<String, dynamic>;
            if (placement['uid'] == currentUid) {
              if (placement['eloDelta'] != null) {
                final newElo = (placement['newElo'] as num?)?.toInt() ?? 1000;
                UserPreferences.setEloRating(newElo);
              }
              // Credit chip bonus locally for UI (server already credited Firestore)
              final chipBonus = (placement['chipBonus'] as num?)?.toInt() ?? 0;
              if (chipBonus > 0) {
                UserPreferences.setChips(UserPreferences.chips + chipBonus);
              }
              // Record game and SNG/Ranked win if 1st place
              final place = (placement['place'] as num?)?.toInt();
              UserPreferences.recordGamePlayed(won: place == 1);
              UserPreferences.recordMultiplayerGame();
              if (place == 1) UserPreferences.recordSitAndGoWin();
              break;
            }
          }
        }
      }
    });

    // Tournament: switch tables when the server rebalances us
    final tournamentService = TournamentService();
    _tournamentMovedSub = tournamentService.movedStream.listen((data) {
      if (!mounted) return;
      final newRoomId = data['roomId'] as String?;
      if (newRoomId == null || newRoomId == widget.roomId) return;
      _hasLeftRoom = true; // suppress leave-on-dispose for the old table
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => MultiplayerGameScreen(roomId: newRoomId),
        ),
      );
    });

    // Tournament: store final results for the post-game screen
    _tournamentFinishedSub = tournamentService.finishedStream.listen((data) {
      if (!mounted) return;
      setState(() => _tournamentResults = data);
      final currentUid = _gameService.currentUserId;
      if (currentUid == null) return;
      final placements = data['placements'] as List<dynamic>? ?? [];
      for (final raw in placements) {
        final p = Map<String, dynamic>.from(raw as Map);
        if (p['uid'] == currentUid) {
          final newElo = (p['newElo'] as num?)?.toInt();
          if (newElo != null) UserPreferences.setEloRating(newElo);
          final prize = (p['prizeAwarded'] as num?)?.toInt() ?? 0;
          if (prize > 0) {
            UserPreferences.setChips(UserPreferences.chips + prize);
          }
          final place = (p['place'] as num?)?.toInt();
          UserPreferences.recordGamePlayed(won: place == 1);
          UserPreferences.recordMultiplayerGame();
          if (place == 1) UserPreferences.recordSitAndGoWin();
          break;
        }
      }
    });

    // Start heartbeat to show we're active (only needed for Firebase RTDB mode)
    if (!SocketConfig.useSocketIO) {
      _startHeartbeat();
    }
  }

  @override
  void dispose() {
    // Record play time for this multiplayer session
    if (_gameStartTime != null) {
      final minutes = DateTime.now().difference(_gameStartTime!).inMinutes;
      if (minutes > 0) UserPreferences.addPlayTimeMinutes(minutes);
    }
    // Stop observing app lifecycle
    WidgetsBinding.instance.removeObserver(this);
    _heartbeatTimer?.cancel();
    _turnTimer?.cancel();
    _sngResultsSub?.cancel();
    _tournamentMovedSub?.cancel();
    _tournamentFinishedSub?.cancel();
    _foldAnimationController.dispose();
    _chatController.dispose();
    // Leave room when disposed — server credits chips on room:leave
    if (!_hasLeftRoom) {
      _hasLeftRoom = true;
      _gameService.leaveRoom(widget.roomId);
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached || state == AppLifecycleState.hidden) {
      // On web, switching tabs/windows fires 'hidden' - DON'T leave the room.
      // The heartbeat timeout (10s) handles true disconnects on web instead.
      // On mobile, this correctly handles app close/background.
      if (!kIsWeb) {
        // Server credits chips on room:leave
        if (!_hasLeftRoom) {
          _hasLeftRoom = true;
          _gameService.leaveRoom(widget.roomId);
        }
      }
    } else if (state == AppLifecycleState.resumed) {
      // App is back - rejoin the room if we left on background
      if (_hasLeftRoom && !kIsWeb) {
        _hasLeftRoom = false;
        _gameService.joinRoom(widget.roomId).catchError((_) {
          // Rejoin failed (room closed, etc.) - navigate back
          if (mounted) Navigator.pop(context);
        });
      }
      // Restart heartbeat (only in Firebase RTDB mode)
      if (!SocketConfig.useSocketIO) {
        _startHeartbeat();
      }
    }
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    // Send heartbeat immediately
    _gameService.sendHeartbeat(widget.roomId);
    // Then every 3 seconds (reduced from 5s for faster presence detection)
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) {
        _gameService.sendHeartbeat(widget.roomId);
        // Check for inactive players every heartbeat (any player can trigger this now)
        _gameService.removeInactivePlayers(widget.roomId);
      }
    });
  }

  /// Start or update the turn timer based on room state.
  /// Delegates calculation to [MultiplayerTurnTimer] and applies side-effects.
  void _updateTurnTimer(GameRoom room) {
    // CRITICAL: Store latest room state so timer can check fresh data
    _currentRoom = room;

    final update = MultiplayerTurnTimer.evaluate(
      room: room,
      currentUserId: _gameService.currentUserId,
      lastTurnPlayerId: _lastTurnPlayerId,
      hasAutoFolded: _hasAutoFolded,
      timerStarted: _timerStarted,
    );

    // Reset auto-fold flag when it's a new turn
    final currentTurnId = room.currentTurnPlayerId;
    if (currentTurnId != _lastTurnPlayerId) {
      _hasAutoFolded = false;
      _lastTurnPlayerId = currentTurnId;
      _timerStarted = false;

      // Cancel existing timer immediately
      _turnTimer?.cancel();
      _turnTimer = null;
    }

    // Always update remaining seconds from server timestamp
    _remainingSeconds = update.remainingSeconds;

    // HOST SAFETY NET: auto-fold opponent after grace period
    if (update.shouldHostAutoFold) {
      _hasAutoFolded = true;
      _gameService.handleTurnTimeout(widget.roomId);
    }

    // When it's NOT my turn, cancel timer (timer rings use TweenAnimationBuilder for smooth 60fps animation)
    final isMyTurn = currentTurnId == _gameService.currentUserId;
    if (!isMyTurn) {
      _turnTimer?.cancel();
      _turnTimer = null;
      _timerStarted = false;
      return;
    }

    // Start timer only once per turn AND only if it's my turn
    if (update.shouldStartTimer && !_timerStarted) {
      _timerStarted = true;

      // Start new timer (200ms for smooth animation with less battery drain)
      _turnTimer = Timer.periodic(const Duration(milliseconds: 200), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }

        final freshRoom = _currentRoom;
        if (freshRoom == null) {
          timer.cancel();
          return;
        }

        final currentlyMyTurn = freshRoom.currentTurnPlayerId == _gameService.currentUserId;

        if (!currentlyMyTurn) {
          timer.cancel();
          _turnTimer = null;
          _timerStarted = false;
          return;
        }

        setState(() {
          _remainingSeconds -= 0.2;
        });

        // Auto-fold when time runs out (only in Firebase RTDB mode; server handles it in socket mode)
        if (!SocketConfig.useSocketIO && _remainingSeconds <= 0 && currentlyMyTurn && !_hasAutoFolded && freshRoom.status == 'playing') {
          timer.cancel();
          _turnTimer = null;
          _timerStarted = false;
          _hasAutoFolded = true;
          _gameService.playerAction(widget.roomId, 'fold');
        }
      });
    }

    // Stop timer if phase changes to showdown
    if (room.phase == 'showdown' && _turnTimer != null) {
      _turnTimer?.cancel();
      _turnTimer = null;
      _timerStarted = false;
    }
  }

  /// Animate cards flying away then trigger fold action
  Future<void> _animateFold(List<PlayingCard> cards) async {
    if (_isFolding) return;

    // Save the cards before folding so we can show ghost outline
    setState(() {
      _isFolding = true;
      _foldedCards = List.from(cards);
    });

    try {
      await _foldAnimationController.forward();
    } catch (_) {
      // Controller was disposed during animation - bail out
      return;
    }
    if (!mounted) return;

    await _gameService.playerAction(widget.roomId, 'fold');
    UserPreferences.recordFold();

    // Reset animation for next hand (guard against disposal during network call)
    if (!mounted) return;
    _foldAnimationController.reset();
    setState(() => _isFolding = false);
  }

  /// Start a new hand after the current one finishes.
  /// Delegates to [MultiplayerRoomHandler].
  Future<void> _triggerNewHand(GameRoom room, {bool forceStart = false}) async {
    await MultiplayerRoomHandler.triggerNewHand(
      room: room,
      gameService: _gameService,
      roomId: widget.roomId,
      hasTriggeredNewHand: _hasTriggeredNewHand,
      isLoading: _isLoading,
      isMounted: () => mounted,
      setHasTriggeredNewHand: (v) => _hasTriggeredNewHand = v,
      resetShowdownState: () {
        _showdownAnimationComplete = false;
        _lastShowdownPhase = null;
        _winningHand = null;
        _foldedCards = [];
        _showTournamentVictory = false;
        _tournamentVictoryTriggered = false;
        _sngResults = null;
      },
      setHasAutoStarted: (v) => _hasAutoStarted = v,
      forceStart: forceStart,
    );
  }

  /// Handle showdown animation -- delegates to [MultiplayerShowdownHandler].
  /// Called from addPostFrameCallback, safe to call setState here.
  void _handleShowdownAnimation(GameRoom room) {
    final update = MultiplayerShowdownHandler.evaluate(
      room: room,
      lastShowdownPhase: _lastShowdownPhase,
    );

    if (update.lastShowdownPhase != _lastShowdownPhase || update.enteredShowdown) {
      setState(() {
        _lastShowdownPhase = update.lastShowdownPhase;

        if (update.enteredShowdown) {
          _showdownAnimationComplete = false;
          _winningHand = update.winningHand;
        }
      });

      if (update.enteredShowdown) {
        // Track hand win if current player won at showdown
        final currentUid = _gameService.currentUserId;
        if (currentUid != null && room.winnerId == currentUid) {
          UserPreferences.recordHandWon(room.winningHandName ?? '', room.pot);
          // Check if player was all-in
          final me = room.players.cast<GamePlayer?>().firstWhere(
            (p) => p?.uid == currentUid,
            orElse: () => null,
          );
          if (me != null && me.chips == 0 && me.totalContributed > 0) {
            UserPreferences.recordAllInWon();
          }
        }

        // Start the animation delay
        Future.delayed(const Duration(seconds: 1), () {
          if (mounted) {
            setState(() => _showdownAnimationComplete = true);
          }
        });
      }
    }
  }

  /// Check if a card is part of the winning hand during showdown.
  /// Delegates to [MultiplayerShowdownHandler].
  bool _isCardInWinningHand(PlayingCard card, GameRoom room) {
    return MultiplayerShowdownHandler.isCardInWinningHand(
      card: card,
      showdownAnimationComplete: _showdownAnimationComplete,
      winningHand: _winningHand,
    );
  }

  /// Attempt auto-start -- delegates to [MultiplayerRoomHandler].
  Future<void> _tryAutoStart(GameRoom room) async {
    await MultiplayerRoomHandler.tryAutoStart(
      room: room,
      gameService: _gameService,
      requiredPlayers: widget.requiredPlayers,
      hasAutoStarted: _hasAutoStarted,
      isLoading: _isLoading,
      isMounted: () => mounted,
      setLoading: (v) => setState(() => _isLoading = v),
      setHasAutoStarted: (v) => _hasAutoStarted = v,
      roomId: widget.roomId,
    );
  }

  /// Show buy-back dialog -- delegates to [MultiplayerRoomHandler].
  void _handleShowBuyBackDialog() {
    MultiplayerRoomHandler.handleShowBuyBackDialog(
      context: context,
      minBuyIn: widget.minBuyIn,
      maxBuyIn: widget.maxBuyIn,
      roomId: widget.roomId,
      showingBuyBackDialog: _showingBuyBackDialog,
      setShowingBuyBackDialog: (v) => _showingBuyBackDialog = v,
      onBuyBack: (amount) => _processBuyBack(amount),
    );
  }

  /// Process buy-back -- delegates to [MultiplayerRoomHandler].
  Future<void> _processBuyBack(int amount) async {
    await MultiplayerRoomHandler.processBuyBack(
      amount: amount,
      roomId: widget.roomId,
      isMounted: () => mounted,
      getContext: () => context,
      setShowingBuyBackDialog: (v) => _showingBuyBackDialog = v,
      setHasTriggeredNewHand: (v) => _hasTriggeredNewHand = v,
    );
  }

  /// Extract ELO delta and new ELO from SNG results for a given player
  Map<String, int>? _extractEloData(String? uid) {
    if (_sngResults == null || uid == null) return null;
    final placements = _sngResults!['placements'] as List<dynamic>?;
    if (placements == null) return null;
    for (final p in placements) {
      final placement = p as Map<String, dynamic>;
      if (placement['uid'] == uid && placement['eloDelta'] != null) {
        return {
          'eloDelta': (placement['eloDelta'] as num).toInt(),
          'newElo': (placement['newElo'] as num?)?.toInt() ?? UserPreferences.eloRating,
        };
      }
    }
    return null;
  }

  /// Extract chip bonus from SNG/Ranked results for a given player
  int? _extractChipBonus(String? uid) {
    if (_sngResults == null || uid == null) return null;
    final placements = _sngResults!['placements'] as List<dynamic>?;
    if (placements == null) return null;
    for (final p in placements) {
      final placement = p as Map<String, dynamic>;
      if (placement['uid'] == uid && placement['chipBonus'] != null) {
        return (placement['chipBonus'] as num).toInt();
      }
    }
    return null;
  }

  // Ranked mode removed — SNG now handles bracket bonuses directly
  bool get _isRankedGame => false;

  /// Extract placement number from SNG results for a given player
  int? _extractPlacement(String? uid) {
    if (_sngResults == null || uid == null) return null;
    final placements = _sngResults!['placements'] as List<dynamic>?;
    if (placements == null) return null;
    for (final p in placements) {
      final placement = p as Map<String, dynamic>;
      if (placement['uid'] == uid && placement['place'] != null) {
        return (placement['place'] as num).toInt();
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return MobileWrapper(
      child: StreamBuilder<GameRoom?>(
        stream: _roomStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              backgroundColor: Colors.black,
              body: Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            );
          }

          final room = snapshot.data;

          // Track null responses to avoid premature "Room not found" errors
          // This handles race conditions where room data hasn't propagated yet
          if (room == null) {
            _nullRoomCount++;

            // If we've previously verified the room exists, or we're still within retry window, show loading
            if (_roomVerified || _nullRoomCount < _maxNullRetries) {
              return Scaffold(
                backgroundColor: Colors.black,
                body: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const CircularProgressIndicator(color: Colors.white),
                      const SizedBox(height: 16),
                      Text(
                        _roomVerified ? 'Reconnecting...' : 'Connecting to room...',
                        style: const TextStyle(color: Colors.white70, fontSize: 14),
                      ),
                    ],
                  ),
                ),
              );
            }

            // Only show "Room not found" after exhausting retries
            return Scaffold(
              backgroundColor: Colors.black,
              body: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 64,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Room not found',
                      style: TextStyle(color: Colors.white, fontSize: 18),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'The room may have been closed',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Back to Lobby'),
                    ),
                  ],
                ),
              ),
            );
          }

          // Room found! Reset null counter and mark as verified
          _nullRoomCount = 0;
          _roomVerified = true;

          // Capture initial player count and game start time
          if (_totalPlayersAtStart == 0 && room.status == 'playing' && room.players.isNotEmpty) {
            _totalPlayersAtStart = room.players.length;
            _gameStartTime ??= DateTime.now();
          }

          // Track per-game stats from room state
          if (room.status == 'playing') {
            // Count hands by tracking dealer index changes on preflop
            if (room.phase == 'preflop' && room.dealerIndex != _lastSeenDealerIndex) {
              _lastSeenDealerIndex = room.dealerIndex;
              _handsPlayedInGame++;
            }
            // Track peak chips for current player
            final me = room.players.cast<GamePlayer?>().firstWhere(
              (p) => p?.uid == _gameService.currentUserId,
              orElse: () => null,
            );
            if (me != null && me.chips > _peakChips) {
              _peakChips = me.chips;
            }
          }

          // Auto-start the game immediately (skip waiting room)
          // Also handle when 2nd player joins a 'waiting_for_players' room
          if (room.status == 'waiting' ||
              (room.status == 'playing' && room.phase == 'waiting_for_players' && room.players.length >= 2)) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _tryAutoStart(room);
            });
          }

          // Check for when only 1 player has chips remaining
          final playersWithChips = room.players.where((p) => p.chips > 0).toList();
          final currentPlayerId = _gameService.currentUserId;

          // Find current player in the room
          GamePlayer? currentPlayer = room.players.cast<GamePlayer?>().firstWhere(
                (p) => p?.uid == currentPlayerId,
                orElse: () => null,
              );

          // If player was removed from room (0 chips and got filtered out in newHand),
          // they need to buy back - create a placeholder for the check
          final playerWasRemoved = currentPlayer == null && currentPlayerId != null;

          // Check if current player is out of chips and show buy-back dialog (for quick play)
          // Also guard against showing during fold animation
          if (widget.allowRebuy && room.status == 'finished' && !_isFolding) {
            final playerHasNoChips = playerWasRemoved || (currentPlayer != null && currentPlayer.chips <= 0);
            if (playerHasNoChips && !_showingBuyBackDialog) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && !_showingBuyBackDialog && !_isFolding) {
                  _handleShowBuyBackDialog();
                }
              });
            }
          }

          // When game is finished and rebuy is allowed:
          // - If only 1 player has chips, wait for the busted player to decide
          // - Show the waiting screen for the player who still has chips
          // - But if BOTH players now have chips (opponent bought back), trigger new hand
          if (widget.allowRebuy && room.status == 'finished') {
            // Check if BOTH players have chips now (opponent bought back)
            if (playersWithChips.length >= 2) {
              // Both players have chips - trigger new hand immediately
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _triggerNewHand(room, forceStart: true);
              });
            } else if (playersWithChips.length == 1) {
              // Only 1 player has chips - show waiting screen
              final amITheWinner = playersWithChips.first.uid == currentPlayerId;
              if (amITheWinner) {
                return WaitingForBuyBackScreen(
                  room: room,
                  lastPlayerWithChips: playersWithChips.first,
                  currentUserId: currentPlayerId,
                );
              }
            }
          }

          // Auto-start new hand after game finishes (if 2+ players still have chips)
          // Note: This is for non-rebuy games - rebuy games handle this above
          if (!widget.allowRebuy && room.status == 'finished' && playersWithChips.length >= 2) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _triggerNewHand(room);
            });
          }

          // Tournament over: elimination game finished with 0-1 players having chips
          // (Skipped for MTT tables — TournamentService manages end-of-tournament state)
          if (room.tournamentId == null &&
              !widget.allowRebuy && room.status == 'finished' && playersWithChips.length <= 1) {
            if (!_tournamentVictoryTriggered) {
              _tournamentVictoryTriggered = true;
              // Delay so players can see the final showdown hand
              Future.delayed(const Duration(seconds: 4), () {
                if (mounted) {
                  setState(() => _showTournamentVictory = true);
                }
              });
            }

            if (_showTournamentVictory) {
              // Only show results here for players still in the room (winner + last eliminated).
              // Players eliminated earlier (removed from room.players) are handled by
              // _buildGameTable's elimination path which has their correct cached placement.
              final isStillInRoom = currentPlayer != null;
              if (isStillInRoom) {
                final isMe = playersWithChips.isNotEmpty && playersWithChips.first.uid == currentPlayerId;
                final eloData = _extractEloData(currentPlayerId);
                final myPlacement = _extractPlacement(currentPlayerId);
                final gameDuration = _gameStartTime != null
                    ? DateTime.now().difference(_gameStartTime!)
                    : Duration.zero;
                // Last eliminated = total players, winner = 1
                final totalPlayers = _totalPlayersAtStart > 0 ? _totalPlayersAtStart : room.maxPlayers;
                final fallbackPlacement = isMe ? 1 : 2;

                return SngResultsScreen(
                  isWinner: isMe,
                  placement: myPlacement ?? fallbackPlacement,
                  playerCount: totalPlayers,
                  eloDelta: eloData?['eloDelta'],
                  newElo: eloData?['newElo'],
                  handsPlayed: _handsPlayedInGame,
                  peakChips: _peakChips,
                  duration: gameDuration,
                  buyIn: room.bigBlind,
                  chipBonus: _extractChipBonus(currentPlayerId),
                  isRanked: _isRankedGame,
                );
              }
              // Else: fall through to _buildGameTable which handles eliminated players
            }
          }

          // Always keep room state fresh for timer callbacks
          _currentRoom = room;

          // Update turn timer (guarded to avoid redundant scheduling)
          if (room.status == 'playing' && room.phase != 'showdown') {
            final turnId = room.currentTurnPlayerId;
            if (turnId != _lastTimerUpdateTurnId || turnId == _gameService.currentUserId) {
              _lastTimerUpdateTurnId = turnId;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _updateTurnTimer(room);
              });
            }
          } else if (room.phase == 'showdown' || room.status != 'playing') {
            // Cancel any running timer when entering showdown or game ends
            if (_turnTimer != null) {
              _turnTimer?.cancel();
              _turnTimer = null;
              _timerStarted = false;
            }
          }

          // Handle showdown animation via post-frame callback (not inside build)
          if (room.phase == 'showdown') {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _handleShowdownAnimation(room);
            });
          }

          // Always show the game table - no waiting room
          return _buildGameTable(room);
        },
      ),
    );
  }

  // ============================================================================
  // GAME TABLE
  // ============================================================================

  Widget _buildTournamentResults(GameRoom room) {
    final placements = (_tournamentResults!['placements'] as List<dynamic>? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final currentUid = _gameService.currentUserId;
    final mine = placements.cast<Map<String, dynamic>?>().firstWhere(
          (p) => p?['uid'] == currentUid,
          orElse: () => null,
        );
    final place = (mine?['place'] as num?)?.toInt() ?? placements.length;
    final isWinner = place == 1;
    final eloDelta = (mine?['eloDelta'] as num?)?.toInt();
    final newElo = (mine?['newElo'] as num?)?.toInt();
    final prize = (mine?['prizeAwarded'] as num?)?.toInt() ?? 0;
    final duration = _gameStartTime != null
        ? DateTime.now().difference(_gameStartTime!)
        : Duration.zero;
    return SngResultsScreen(
      isWinner: isWinner,
      placement: place,
      playerCount: placements.length,
      eloDelta: eloDelta,
      newElo: newElo,
      handsPlayed: _handsPlayedInGame,
      peakChips: _peakChips,
      duration: duration,
      buyIn: room.bigBlind,
      chipBonus: prize > 0 ? prize : null,
      isRanked: false,
    );
  }

  Widget _buildGameTable(GameRoom room) {
    // Tournament finished — render results once we have placements
    if (_tournamentResults != null && room.tournamentId != null) {
      return _buildTournamentResults(room);
    }

    final currentPlayerOrNull = room.players.cast<GamePlayer?>().firstWhere(
      (p) => p?.uid == _gameService.currentUserId,
      orElse: () => null,
    );

    // If current user is not in the room, show spectator/removed state
    if (currentPlayerOrNull == null) {
      // Elimination (SNG/Ranked): show results screen instead of generic message
      if (room.isElimination && !widget.allowRebuy) {
        // Lock placement on first elimination so it doesn't shift as more players leave
        _cachedElimPlacement ??= _extractPlacement(_gameService.currentUserId)
            ?? (room.players.length + 1);

        // Try sng:results first, then check if server updated ELO directly
        var eloData = _extractEloData(_gameService.currentUserId);
        if (eloData == null) {
          final currentElo = UserPreferences.eloRating;
          if (currentElo != _eloAtGameStart) {
            // Server updated ELO via a different path (e.g. database sync)
            eloData = {
              'eloDelta': currentElo - _eloAtGameStart,
              'newElo': currentElo,
            };
          }
        }

        final gameDuration = _gameStartTime != null
            ? DateTime.now().difference(_gameStartTime!)
            : Duration.zero;

        return SngResultsScreen(
          isWinner: false,
          placement: _cachedElimPlacement!,
          playerCount: _totalPlayersAtStart > 0 ? _totalPlayersAtStart : room.maxPlayers,
          eloDelta: eloData?['eloDelta'],
          newElo: eloData?['newElo'],
          handsPlayed: _handsPlayedInGame,
          peakChips: _peakChips,
          duration: gameDuration,
          buyIn: room.bigBlind,
          chipBonus: _extractChipBonus(_gameService.currentUserId),
          isRanked: _isRankedGame,
        );
      }

      return Scaffold(
        backgroundColor: const Color(0xFF0A0A0A),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.visibility, color: Colors.white54, size: 48),
              const SizedBox(height: 16),
              const Text(
                'You are no longer in this game',
                style: TextStyle(color: Colors.white, fontSize: 18),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Back to Lobby'),
              ),
            ],
          ),
        ),
      );
    }

    final currentPlayer = currentPlayerOrNull;
    final opponents = room.players.where((p) => p.uid != _gameService.currentUserId).toList();
    final isMyTurn = room.currentTurnPlayerId == _gameService.currentUserId;
    final isWaitingForPlayers = room.phase == 'waiting_for_players';

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar - Back button and online indicator
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  AnimatedPressButton(
                    onTap: () => showLeaveConfirmation(
                      context: context,
                      room: room,
                      currentUserId: _gameService.currentUserId,
                      onSaveChipsAndLeave: () async {
                        // Server credits chips on room:leave
                        if (!_hasLeftRoom) {
                          _hasLeftRoom = true;
                          await _gameService.leaveRoom(widget.roomId);
                        }
                      },
                    ),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                    ),
                  ),
                  const Spacer(),
                ],
              ),
            ),

            // Tournament HUD (only for tournament tables)
            if (room.tournamentId != null)
              TournamentHud(
                tournamentId: room.tournamentId!,
                myUid: _gameService.currentUserId,
              ),

            // Players Row
            MultiplayerPlayersRow(
              room: room,
              opponents: opponents,
              currentPlayer: currentPlayer,
              currentUserId: _gameService.currentUserId,
              remainingSeconds: _remainingSeconds,
              showdownAnimationComplete: _showdownAnimationComplete,
              onPlayerTap: (player) => showPlayerProfile(
                context: context,
                player: player,
              ),
              onInviteTap: () {
                showDialog(
                  context: context,
                  builder: (context) => FriendsListDialog(
                    roomCode: widget.roomId,
                    gameType: room.gameType,
                    stakeName: '${room.bigBlind ~/ 2}/${room.bigBlind}',
                  ),
                );
              },
            ),

            const Spacer(flex: 2),

            // Community Cards with Pot
            MultiplayerCommunityCards(
              room: room,
              showdownAnimationComplete: _showdownAnimationComplete,
              isCardInWinningHand: _isCardInWinningHand,
            ),

            const Spacer(flex: 3),

            // Action Bar / Wait Message
            // Show fold animation if folding, otherwise check normal conditions
            if (_isFolding)
              MultiplayerFoldingAnimation(
                player: currentPlayer,
                room: room,
                foldSlideAnimation: _foldSlideAnimation,
                foldOpacityAnimation: _foldOpacityAnimation,
              )
            else if (isWaitingForPlayers || room.status != 'playing' || currentPlayer.hasFolded)
              MultiplayerWaitMessage(
                room: room,
                player: currentPlayer,
                showdownAnimationComplete: _showdownAnimationComplete,
                foldedCards: _foldedCards,
                isCardInWinningHand: _isCardInWinningHand,
              )
            else if (isMyTurn)
              MultiplayerSwipeablePlayerArea(
                player: currentPlayer,
                room: room,
                isProcessingAction: _isProcessingAction,
                onCheckOrCall: () async {
                  // Debounce: prevent rapid button presses
                  final now = DateTime.now();
                  if (_lastActionTime != null && now.difference(_lastActionTime!).inMilliseconds < 200) {
                    return;
                  }

                  setState(() {
                    _isProcessingAction = true;
                    _lastActionTime = now;
                  });

                  try {
                    final canCheck = room.currentBet == currentPlayer.currentBet;
                    await _gameService.playerAction(widget.roomId, canCheck ? 'check' : 'call');
                  } finally {
                    // Reset after action completes
                    if (mounted) {
                      setState(() => _isProcessingAction = false);
                    }
                  }
                },
                onRaise: () {
                  showRaiseDialog(
                    context: context,
                    room: room,
                    player: currentPlayer,
                    onRaiseConfirmed: (raiseAmount) async {
                      // Add delay for smoother transition
                      await Future.delayed(const Duration(milliseconds: 100));
                      if (!mounted) return;
                      setState(() => _isProcessingAction = true);
                      await Future.delayed(const Duration(milliseconds: 150));
                      await _gameService.playerAction(
                        widget.roomId,
                        'raise',
                        raiseAmount: raiseAmount,
                      );
                      await Future.delayed(const Duration(milliseconds: 200));
                      if (mounted) {
                        setState(() => _isProcessingAction = false);
                      }
                    },
                  );
                },
                onFold: (cards) async {
                  setState(() => _isProcessingAction = true);
                  await _animateFold(cards);
                  await Future.delayed(const Duration(milliseconds: 350));
                  if (mounted) {
                    setState(() => _isProcessingAction = false);
                  }
                },
              )
            else
              MultiplayerPlayerAreaWithCards(
                player: currentPlayer,
                room: room,
              ),

            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
