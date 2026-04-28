import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import '../models/game_room.dart';
import 'hand_evaluator.dart';
import 'pot_service.dart';
import 'room_service.dart';
import 'user_preferences.dart';

/// Validate an HTTP response and throw on failure
void _validateResponse(http.Response response, String context) {
  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw Exception('Firebase $context failed (${response.statusCode}): ${response.body}');
  }
}

/// Game phases for Texas Hold'em
enum GamePhase {
  preflop,
  flop,
  turn,
  river,
  showdown,
  waitingForPlayers;

  static GamePhase fromString(String? value) {
    switch (value) {
      case 'preflop':
        return GamePhase.preflop;
      case 'flop':
        return GamePhase.flop;
      case 'turn':
        return GamePhase.turn;
      case 'river':
        return GamePhase.river;
      case 'showdown':
        return GamePhase.showdown;
      case 'waiting_for_players':
        return GamePhase.waitingForPlayers;
      default:
        return GamePhase.preflop;
    }
  }

  String toDbString() {
    switch (this) {
      case GamePhase.waitingForPlayers:
        return 'waiting_for_players';
      default:
        return name;
    }
  }
}

/// Service for handling player and bot actions in poker games
class GameActionService {
  final RoomService _roomService = RoomService();

  // Lazy-initialize to avoid accessing Firebase on Windows
  FirebaseAuth? _auth;
  FirebaseAuth get _authInstance {
    _auth ??= FirebaseAuth.instance;
    return _auth!;
  }

  static bool get _isWindows => !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  /// Per-room action lock to prevent concurrent action processing
  final Map<String, Completer<void>> _roomLocks = {};

  /// Acquire a lock for a room, waiting if another action is in progress
  Future<void> _acquireLock(String roomId) async {
    while (_roomLocks.containsKey(roomId) && !_roomLocks[roomId]!.isCompleted) {
      await _roomLocks[roomId]!.future;
    }
    _roomLocks[roomId] = Completer<void>();
  }

  /// Release the lock for a room
  void _releaseLock(String roomId) {
    _roomLocks[roomId]?.complete();
    _roomLocks.remove(roomId);
  }

  String? get currentUserId => _isWindows ? UserPreferences.cachedUid : _authInstance.currentUser?.uid;

  Future<String?> _getAuthToken() async {
    if (_isWindows) return null;
    return await _authInstance.currentUser?.getIdToken();
  }

  /// Check if a player is a bot
  bool isBot(String playerId) {
    return playerId.startsWith('bot_');
  }

  /// Merge players who joined mid-hand into the updated players list
  /// This prevents race conditions where new players are overwritten
  List<GamePlayer> _mergeNewPlayers(List<GamePlayer> updatedPlayers, List<GamePlayer> currentPlayers) {
    final updatedUids = updatedPlayers.map((p) => p.uid).toSet();
    final newPlayers = currentPlayers.where((p) => !updatedUids.contains(p.uid)).toList();

    return [...updatedPlayers, ...newPlayers];
  }

  /// Player action (fold, check, call, raise, allin)
  Future<void> playerAction(String roomId, String action, {int? raiseAmount}) async {
    await _acquireLock(roomId);
    try {
      await _playerActionInternal(roomId, action, raiseAmount: raiseAmount);
    } finally {
      _releaseLock(roomId);
    }
  }

  Future<void> _playerActionInternal(String roomId, String action, {int? raiseAmount}) async {
    final userId = currentUserId;
    if (userId == null) return;

    final room = await _roomService.fetchRoom(roomId);
    if (room == null) return;

    if (room.currentTurnPlayerId != userId) {
      throw Exception('Not your turn');
    }

    final playerIndex = room.players.indexWhere((p) => p.uid == userId);
    if (playerIndex == -1) return;

    final player = room.players[playerIndex];
    var updatedPlayers = List<GamePlayer>.from(room.players);
    var pot = room.pot;
    var currentBet = room.currentBet;
    var lastRaiseAmount = room.lastRaiseAmount;

    updatedPlayers[playerIndex] = player.copyWith(hasActed: true);

    String lastActionLabel = action.toUpperCase();

    switch (action) {
      case 'fold':
        updatedPlayers[playerIndex] = updatedPlayers[playerIndex].copyWith(hasFolded: true, lastAction: 'FOLD');
        break;

      case 'check':
        if (currentBet > player.currentBet) {
          throw Exception('Cannot check - must call or raise');
        }
        updatedPlayers[playerIndex] = updatedPlayers[playerIndex].copyWith(lastAction: 'CHECK');
        break;

      case 'call':
        var callAmount = currentBet - player.currentBet;
        if (callAmount > player.chips) {
          callAmount = player.chips;
          lastActionLabel = 'ALL-IN';
        } else {
          lastActionLabel = 'CALL';
        }
        updatedPlayers[playerIndex] = updatedPlayers[playerIndex].copyWith(
          chips: player.chips - callAmount,
          currentBet: player.currentBet + callAmount,
          totalContributed: player.totalContributed + callAmount,
          lastAction: lastActionLabel,
        );
        pot += callAmount;
        break;

      case 'raise':
        final totalBet = raiseAmount ?? (currentBet + lastRaiseAmount);
        final raiseBy = totalBet - currentBet;
        final addAmount = totalBet - player.currentBet;

        // Only enforce minimum raise if the player is NOT going all-in.
        // A player going all-in (addAmount == player.chips) is always allowed
        // even if the raise is below the minimum.
        if (raiseBy < lastRaiseAmount && addAmount < player.chips) {
          throw Exception('Raise must be at least $lastRaiseAmount');
        }

        if (addAmount > player.chips) {
          throw Exception('Not enough chips');
        }

        if (addAmount == player.chips) {
          lastActionLabel = 'ALL-IN';
        } else {
          lastActionLabel = 'RAISE';
        }

        updatedPlayers[playerIndex] = updatedPlayers[playerIndex].copyWith(
          chips: player.chips - addAmount,
          currentBet: totalBet,
          totalContributed: player.totalContributed + addAmount,
          lastAction: lastActionLabel,
        );
        pot += addAmount;
        lastRaiseAmount = raiseBy;
        currentBet = totalBet;

        updatedPlayers = updatedPlayers.map((p) {
          if (p.uid != userId && !p.hasFolded) {
            return p.copyWith(hasActed: false);
          }
          return p;
        }).toList();
        break;

      case 'allin':
        final allInAmount = player.chips;
        final newTotalBet = player.currentBet + allInAmount;

        pot += allInAmount;
        updatedPlayers[playerIndex] = updatedPlayers[playerIndex].copyWith(
          currentBet: newTotalBet,
          chips: 0,
          totalContributed: player.totalContributed + allInAmount,
          lastAction: 'ALL-IN',
        );

        if (newTotalBet > currentBet) {
          final raiseBy = newTotalBet - currentBet;
          final isFullRaise = raiseBy >= lastRaiseAmount;

          // Update lastRaiseAmount only for full raises
          if (isFullRaise) {
            lastRaiseAmount = raiseBy;
          }

          // ALWAYS reset hasActed for other players when all-in increases the bet
          // They need a chance to respond (call/fold/raise) regardless of raise size
          updatedPlayers = updatedPlayers.map((p) {
            if (p.uid != userId && !p.hasFolded && p.chips > 0) {
              return p.copyWith(hasActed: false);
            }
            return p;
          }).toList();

          currentBet = newTotalBet;
        }

        break;
    }

    final currentPlayerIdx = updatedPlayers.indexWhere((p) => p.uid == userId);
    if (currentPlayerIdx != -1) {
      updatedPlayers[currentPlayerIdx] = updatedPlayers[currentPlayerIdx].copyWith(hasActed: true);
    }

    await _processPostAction(
      roomId: roomId,
      room: room,
      updatedPlayers: updatedPlayers,
      pot: pot,
      currentBet: currentBet,
      lastRaiseAmount: lastRaiseAmount,
      playerIndex: playerIndex,
      action: action,
    );
  }

  /// Bot action - executes an action on behalf of a bot player
  Future<void> botAction(String roomId, String botId, String action, {int? raiseAmount}) async {
    await _acquireLock(roomId);
    try {
      await _botActionInternal(roomId, botId, action, raiseAmount: raiseAmount);
    } finally {
      _releaseLock(roomId);
    }
  }

  Future<void> _botActionInternal(String roomId, String botId, String action, {int? raiseAmount}) async {
    final userId = currentUserId;
    if (userId == null) return;

    final room = await _roomService.fetchRoom(roomId);
    if (room == null) return;

    if (room.hostId != userId) {
      throw Exception('Only the host can control bots');
    }

    if (room.currentTurnPlayerId != botId) {
      throw Exception('Not this bot\'s turn');
    }

    if (!isBot(botId)) {
      throw Exception('Not a bot player');
    }

    final playerIndex = room.players.indexWhere((p) => p.uid == botId);
    if (playerIndex == -1) return;

    final player = room.players[playerIndex];
    var updatedPlayers = List<GamePlayer>.from(room.players);
    var pot = room.pot;
    var currentBet = room.currentBet;
    var lastRaiseAmount = room.lastRaiseAmount;

    updatedPlayers[playerIndex] = player.copyWith(hasActed: true);

    String lastActionLabel = action.toUpperCase();

    switch (action) {
      case 'fold':
        updatedPlayers[playerIndex] = updatedPlayers[playerIndex].copyWith(hasFolded: true, lastAction: 'FOLD');
        break;

      case 'check':
        if (currentBet > player.currentBet) {
          // Bot sent 'check' but there's an outstanding bet — this indicates a bot AI bug.
          // Convert to call to keep the game going, but log for debugging.
          debugPrint('[BotAI Warning] Bot $botId sent "check" with outstanding bet '
              '(currentBet=$currentBet, playerBet=${player.currentBet}). Converting to call.');
          var callAmount = currentBet - player.currentBet;
          if (callAmount > player.chips) {
            callAmount = player.chips;
            lastActionLabel = 'ALL-IN';
          } else {
            lastActionLabel = 'CALL';
          }
          updatedPlayers[playerIndex] = updatedPlayers[playerIndex].copyWith(
            chips: player.chips - callAmount,
            currentBet: player.currentBet + callAmount,
            totalContributed: player.totalContributed + callAmount,
            lastAction: lastActionLabel,
          );
          pot += callAmount;
        } else {
          updatedPlayers[playerIndex] = updatedPlayers[playerIndex].copyWith(lastAction: 'CHECK');
        }
        break;

      case 'call':
        var callAmount = currentBet - player.currentBet;
        if (callAmount > player.chips) {
          callAmount = player.chips;
          lastActionLabel = 'ALL-IN';
        } else {
          lastActionLabel = 'CALL';
        }
        updatedPlayers[playerIndex] = updatedPlayers[playerIndex].copyWith(
          chips: player.chips - callAmount,
          currentBet: player.currentBet + callAmount,
          totalContributed: player.totalContributed + callAmount,
          lastAction: lastActionLabel,
        );
        pot += callAmount;
        break;

      case 'raise':
        final totalBet = raiseAmount ?? (currentBet + lastRaiseAmount);
        final raiseBy = totalBet - currentBet;
        final addAmount = totalBet - player.currentBet;

        if (addAmount > player.chips) {
          final allInAmount = player.chips;
          final newTotalBet = player.currentBet + allInAmount;
          pot += allInAmount;
          updatedPlayers[playerIndex] = updatedPlayers[playerIndex].copyWith(
            currentBet: newTotalBet,
            chips: 0,
            totalContributed: player.totalContributed + allInAmount,
            lastAction: 'ALL-IN',
          );
          if (newTotalBet > currentBet) {
            final raiseBy = newTotalBet - currentBet;
            final isFullRaise = raiseBy >= lastRaiseAmount;

            if (isFullRaise) {
              lastRaiseAmount = raiseBy;
            }

            // ALWAYS reset hasActed when all-in increases the bet
            // Other players need a chance to respond regardless of raise size
            updatedPlayers = updatedPlayers.map((p) {
              if (p.uid != botId && !p.hasFolded && p.chips > 0) {
                return p.copyWith(hasActed: false);
              }
              return p;
            }).toList();
            currentBet = newTotalBet;
          }
        } else {
          if (addAmount == player.chips) {
            lastActionLabel = 'ALL-IN';
          } else {
            lastActionLabel = 'RAISE';
          }
          updatedPlayers[playerIndex] = updatedPlayers[playerIndex].copyWith(
            chips: player.chips - addAmount,
            currentBet: totalBet,
            totalContributed: player.totalContributed + addAmount,
            lastAction: lastActionLabel,
          );
          pot += addAmount;
          lastRaiseAmount = raiseBy > 0 ? raiseBy : lastRaiseAmount;
          currentBet = totalBet;

          updatedPlayers = updatedPlayers.map((p) {
            if (p.uid != botId && !p.hasFolded) {
              return p.copyWith(hasActed: false);
            }
            return p;
          }).toList();
        }
        break;
    }

    await _processPostAction(
      roomId: roomId,
      room: room,
      updatedPlayers: updatedPlayers,
      pot: pot,
      currentBet: currentBet,
      lastRaiseAmount: lastRaiseAmount,
      playerIndex: playerIndex,
      action: action,
      actorId: botId,
    );
  }

  /// Process the state after an action (check for winners, advance phase, etc.)
  Future<void> _processPostAction({
    required String roomId,
    required GameRoom room,
    required List<GamePlayer> updatedPlayers,
    required int pot,
    required int currentBet,
    required int lastRaiseAmount,
    required int playerIndex,
    required String action,
    String? actorId,
  }) async {
    final token = await _getAuthToken();

    // Re-fetch room to get any new players who joined mid-hand
    final currentRoom = await _roomService.fetchRoom(roomId);
    if (currentRoom != null) {
      updatedPlayers = _mergeNewPlayers(updatedPlayers, currentRoom.players);
    }

    // Check if hand is over (only one player left)
    final activePlayers = updatedPlayers.where((p) => !p.hasFolded).toList();
    if (activePlayers.length == 1) {
      final winnerIndex = updatedPlayers.indexWhere((p) => !p.hasFolded);
      updatedPlayers[winnerIndex] = updatedPlayers[winnerIndex].copyWith(
        chips: updatedPlayers[winnerIndex].chips + pot,
      );

      final resp = await http.patch(
        Uri.parse('${RoomService.databaseUrl}/game_rooms/$roomId.json?auth=$token'),
        body: jsonEncode({
          'players': updatedPlayers.map((p) => p.toJson()).toList(),
          'pot': 0,
          'status': 'finished',
          'phase': 'showdown',
          'winnerId': updatedPlayers[winnerIndex].uid,
        }),
      );
      _validateResponse(resp, 'update winner');
      return;
    }

    // Find next player who can act (not folded, has chips)
    var nextPlayerIndex = (playerIndex + 1) % updatedPlayers.length;
    int loopCount = 0;
    while ((updatedPlayers[nextPlayerIndex].hasFolded || updatedPlayers[nextPlayerIndex].chips == 0) &&
        loopCount < updatedPlayers.length) {
      nextPlayerIndex = (nextPlayerIndex + 1) % updatedPlayers.length;
      loopCount++;
    }

    // If the loop wrapped all the way around back to the acting player,
    // no other player can act — trigger end-of-hand via showdown
    if (nextPlayerIndex == playerIndex || loopCount >= updatedPlayers.length) {
      await _dealToShowdown(roomId, room, updatedPlayers, pot);
      return;
    }

    // Check BB option
    final currentPhase = GamePhase.fromString(room.phase);
    var bbOptionUsed = true;

    if (currentPhase == GamePhase.preflop) {
      bbOptionUsed = !room.bbHasOption;
      if (room.bbHasOption) {
        final numPlayers = updatedPlayers.length;
        final isHeadsUp = numPlayers == 2;
        final bbIndex = isHeadsUp ? (room.dealerIndex + 1) % numPlayers : (room.dealerIndex + 2) % numPlayers;

        if (updatedPlayers[playerIndex].uid == updatedPlayers[bbIndex].uid) {
          bbOptionUsed = true;
        } else if (action == 'raise' || action == 'allin') {
          bbOptionUsed = true;
        }
      }
    }

    // Players who can still make betting decisions (not folded, have chips)
    final playersWhoCanAct = updatedPlayers.where((p) => !p.hasFolded && p.chips > 0).toList();

    // Check if we should deal to showdown (run out the board)
    // This happens ONLY when:
    // 1. All active players have acted in this round, AND
    // 2. Either everyone is all-in, OR only one player has chips and all bets are matched
    //
    // Key poker rule: A player going all-in does NOT skip other players' turns.
    // Other players must still get a chance to call/fold/raise.

    // First, check if any player still needs to respond to the current bet
    // A player needs to respond if:
    // - They haven't acted yet in this round, OR
    // - Their current bet is less than the table's current bet
    final playersNeedingToRespond = playersWhoCanAct.where((p) => !p.hasActed || p.currentBet < currentBet).toList();

    // Only consider all-in showdown if NO players need to respond
    if (playersNeedingToRespond.isEmpty && activePlayers.length >= 2) {
      // Now check if we should run out the board:
      // - No one can bet anymore (0 or 1 players have chips)
      if (playersWhoCanAct.length <= 1) {
        await _dealToShowdown(roomId, room, updatedPlayers, pot);
        return;
      }
    }

    // Check if betting round is complete
    final allPlayersActed = playersWhoCanAct.every((p) => p.hasActed);
    final allBetsEqual = playersWhoCanAct.every((p) => p.currentBet == currentBet);
    final isPreflop = currentPhase == GamePhase.preflop;
    final bettingComplete = allPlayersActed && allBetsEqual && (isPreflop ? bbOptionUsed : true);

    if (bettingComplete) {
      // Brief delay for UI animation between betting round and next phase
      await Future.delayed(const Duration(milliseconds: 800));

      // Re-fetch room to guard against stale state (e.g. phase already advanced)
      final freshRoom = await _roomService.fetchRoom(roomId);
      if (freshRoom == null) return;
      final freshPhase = GamePhase.fromString(freshRoom.phase);
      if (freshPhase != currentPhase) return; // Phase already advanced by another client

      // Use fresh player list merged with our updates to avoid overwriting
      // changes made by other clients during the 800ms delay
      updatedPlayers = _mergeNewPlayers(updatedPlayers, freshRoom.players);

      await _advancePhase(roomId, room, updatedPlayers, pot);
    } else {
      final resp = await http.patch(
        Uri.parse('${RoomService.databaseUrl}/game_rooms/$roomId.json?auth=$token'),
        body: jsonEncode({
          'players': updatedPlayers.map((p) => p.toJson()).toList(),
          'pot': pot,
          'currentBet': currentBet,
          'lastRaiseAmount': lastRaiseAmount,
          'currentTurnPlayerId': updatedPlayers[nextPlayerIndex].uid,
          'turnStartTime': DateTime.now().millisecondsSinceEpoch,
          'bbHasOption': !bbOptionUsed,
        }),
      );
      _validateResponse(resp, 'update turn');
    }
  }

  /// Deal remaining cards and go to showdown with animations
  /// Cards are dealt one phase at a time with delays for visual effect
  Future<void> _dealToShowdown(String roomId, GameRoom room, List<GamePlayer> players, int pot) async {
    final token = await _getAuthToken();
    var deck = List<String>.from(room.deck);
    var communityCards = List<PlayingCard>.from(room.communityCards);
    var currentPhase = GamePhase.fromString(room.phase);

    // Safety check: ensure deck has enough cards
    if (deck.length < 8 && currentPhase == GamePhase.preflop) {
      return;
    }

    // Reset player states for runout (no betting, just dealing)
    var updatedPlayers = players
        .map((p) => p.copyWith(
              currentBet: 0,
              hasActed: true,
              lastAction: p.chips == 0 && !p.hasFolded ? 'ALL-IN' : p.lastAction,
            ))
        .toList();

    // Deal cards phase by phase with delays for animation
    // Phase 1: Deal flop if needed
    if (currentPhase == GamePhase.preflop && deck.length >= 4) {
      deck.removeLast(); // burn
      for (var i = 0; i < 3; i++) {
        final card = deck.removeLast().split('|');
        communityCards.add(PlayingCard(rank: card[0], suit: card[1]));
      }

      // Update to flop phase
      await http.patch(
        Uri.parse('${RoomService.databaseUrl}/game_rooms/$roomId.json?auth=$token'),
        body: jsonEncode({
          'communityCards': communityCards.map((c) => c.toJson()).toList(),
          'deck': deck,
          'phase': GamePhase.flop.toDbString(),
          'players': updatedPlayers.map((p) => p.toJson()).toList(),
          'isAllInRunout': true,
        }),
      );

      // Wait for animation
      await Future.delayed(const Duration(milliseconds: 1000));
      currentPhase = GamePhase.flop;
    }

    // Phase 2: Deal turn if needed
    if (currentPhase == GamePhase.flop && deck.length >= 2) {
      deck.removeLast(); // burn
      final turnCard = deck.removeLast().split('|');
      communityCards.add(PlayingCard(rank: turnCard[0], suit: turnCard[1]));

      // Update to turn phase
      await http.patch(
        Uri.parse('${RoomService.databaseUrl}/game_rooms/$roomId.json?auth=$token'),
        body: jsonEncode({
          'communityCards': communityCards.map((c) => c.toJson()).toList(),
          'deck': deck,
          'phase': GamePhase.turn.toDbString(),
          'isAllInRunout': true,
        }),
      );

      // Wait for animation
      await Future.delayed(const Duration(milliseconds: 1000));
      currentPhase = GamePhase.turn;
    }

    // Phase 3: Deal river if needed
    if (currentPhase == GamePhase.turn && deck.length >= 2) {
      deck.removeLast(); // burn
      final riverCard = deck.removeLast().split('|');
      communityCards.add(PlayingCard(rank: riverCard[0], suit: riverCard[1]));

      // Update to river phase
      await http.patch(
        Uri.parse('${RoomService.databaseUrl}/game_rooms/$roomId.json?auth=$token'),
        body: jsonEncode({
          'communityCards': communityCards.map((c) => c.toJson()).toList(),
          'deck': deck,
          'phase': GamePhase.river.toDbString(),
          'isAllInRunout': true,
        }),
      );

      // Wait for animation
      await Future.delayed(const Duration(milliseconds: 1000));
    }

    // Final phase: Showdown with winner determination
    // PotService.distributePots already calls HandEvaluator.determineWinners internally,
    // so we derive winner info from the chip differences to avoid redundant (and potentially
    // inconsistent) evaluation.
    final activePlayers = players.where((p) => !p.hasFolded).toList();
    final finalPlayers = PotService.distributePots(players, communityCards, pot);

    // Determine winners by comparing chip counts before/after distribution
    final winnerUids = <String>[];
    for (final active in activePlayers) {
      final after = finalPlayers.firstWhere((p) => p.uid == active.uid);
      if (after.chips > active.chips) {
        winnerUids.add(active.uid);
      }
    }
    // Fallback: if no chip difference detected (e.g., split pot returns same),
    // use hand evaluator as backup
    if (winnerUids.isEmpty && activePlayers.isNotEmpty) {
      final winnerIndices = HandEvaluator.determineWinners(activePlayers, communityCards);
      if (winnerIndices.isEmpty) winnerIndices.add(0);
      winnerUids.addAll(winnerIndices.map((i) => activePlayers[i].uid));
    }

    final firstWinnerUid = winnerUids.first;
    final firstWinner = activePlayers.firstWhere((p) => p.uid == firstWinnerUid);
    final winningHand = HandEvaluator.evaluateBestHand(firstWinner.cards, communityCards);

    final showdownResp = await http.patch(
      Uri.parse('${RoomService.databaseUrl}/game_rooms/$roomId.json?auth=$token'),
      body: jsonEncode({
        'players': finalPlayers.map((p) => p.toJson()).toList(),
        'communityCards': communityCards.map((c) => c.toJson()).toList(),
        'deck': deck,
        'phase': GamePhase.showdown.toDbString(),
        'pot': 0,
        'currentBet': 0,
        'lastRaiseAmount': 0,
        'status': 'finished',
        'winnerId': winnerUids.first,
        'winnerIds': winnerUids,
        'winningHandName': winningHand.description,
        'isAllInRunout': false,
      }),
    );
    _validateResponse(showdownResp, 'showdown');
  }

  /// Advance to next betting phase
  Future<void> _advancePhase(
    String roomId,
    GameRoom room,
    List<GamePlayer> players,
    int pot,
  ) async {
    final token = await _getAuthToken();
    final deck = List<String>.from(room.deck);
    final communityCards = List<PlayingCard>.from(room.communityCards);
    final currentPhase = GamePhase.fromString(room.phase);
    GamePhase nextPhase;

    // Re-fetch room to get any new players who joined mid-hand
    final currentRoom = await _roomService.fetchRoom(roomId);
    if (currentRoom != null) {
      players = _mergeNewPlayers(players, currentRoom.players);
    }

    var updatedPlayers = players.map((p) => p.copyWith(currentBet: 0, hasActed: false, lastAction: null)).toList();

    try {
      switch (currentPhase) {
        case GamePhase.preflop:
          // Need 1 burn + 3 flop cards = 4 cards minimum
          if (deck.length < 4) {
            return;
          }
          deck.removeLast(); // burn
          for (var i = 0; i < 3; i++) {
            final card = deck.removeLast().split('|');
            communityCards.add(PlayingCard(rank: card[0], suit: card[1]));
          }
          nextPhase = GamePhase.flop;
          break;
        case GamePhase.flop:
          // Need 1 burn + 1 turn card = 2 cards minimum
          if (deck.length < 2) {
            return;
          }
          deck.removeLast(); // burn
          final card = deck.removeLast().split('|');
          communityCards.add(PlayingCard(rank: card[0], suit: card[1]));
          nextPhase = GamePhase.turn;
          break;
        case GamePhase.turn:
          // Need 1 burn + 1 river card = 2 cards minimum
          if (deck.length < 2) {
            return;
          }
          deck.removeLast(); // burn
          final cardStr = deck.removeLast().split('|');
          communityCards.add(PlayingCard(rank: cardStr[0], suit: cardStr[1]));
          nextPhase = GamePhase.river;
          break;
        case GamePhase.river:
          nextPhase = GamePhase.showdown;
          final activePlayers = updatedPlayers.where((p) => !p.hasFolded).toList();
          final finalPlayers = PotService.distributePots(updatedPlayers, communityCards, pot);

          final winnerIndices = HandEvaluator.determineWinners(activePlayers, communityCards);
          if (winnerIndices.isEmpty) winnerIndices.add(0);
          final firstWinner = activePlayers[winnerIndices.first];
          final winningHand = HandEvaluator.evaluateBestHand(firstWinner.cards, communityCards);
          final winnerUids = winnerIndices.map((i) => activePlayers[i].uid).toList();

          final riverResp = await http.patch(
            Uri.parse('${RoomService.databaseUrl}/game_rooms/$roomId.json?auth=$token'),
            body: jsonEncode({
              'players': finalPlayers.map((p) => p.toJson()).toList(),
              'communityCards': communityCards.map((c) => c.toJson()).toList(),
              'deck': deck,
              'phase': nextPhase.toDbString(),
              'pot': 0,
              'currentBet': 0,
              'lastRaiseAmount': 0,
              'status': 'finished',
              'winnerId': winnerUids.first,
              'winnerIds': winnerUids,
              'winningHandName': winningHand.description,
            }),
          );
          _validateResponse(riverResp, 'river showdown');
          return;
        default:
          nextPhase = currentPhase;
      }
    } catch (e) {
      return;
    }

    final firstToActIdx = _getFirstToActIndex(room.copyWith(phase: nextPhase.toDbString()), updatedPlayers);

    final phaseResp = await http.patch(
      Uri.parse('${RoomService.databaseUrl}/game_rooms/$roomId.json?auth=$token'),
      body: jsonEncode({
        'players': updatedPlayers.map((p) => p.toJson()).toList(),
        'communityCards': communityCards.map((c) => c.toJson()).toList(),
        'deck': deck,
        'phase': nextPhase.toDbString(),
        'pot': pot,
        'currentBet': 0,
        'lastRaiseAmount': room.bigBlind,
        'currentTurnPlayerId': updatedPlayers[firstToActIdx].uid,
        'turnStartTime': DateTime.now().millisecondsSinceEpoch,
        'bbHasOption': false,
      }),
    );
    _validateResponse(phaseResp, 'advance phase');
  }

  int _getFirstToActIndex(GameRoom room, List<GamePlayer> players) {
    final numPlayers = players.length;
    final isHeadsUp = numPlayers == 2;
    final currentPhase = GamePhase.fromString(room.phase);

    int startIdx;
    if (currentPhase == GamePhase.preflop) {
      startIdx = isHeadsUp ? room.dealerIndex : (room.dealerIndex + 3) % numPlayers;
    } else {
      startIdx = (room.dealerIndex + 1) % numPlayers;
    }

    // Find first player who can act (not folded AND has chips)
    int firstToAct = startIdx;
    int loopCount = 0;
    while ((players[firstToAct].hasFolded || players[firstToAct].chips == 0) && loopCount < numPlayers) {
      firstToAct = (firstToAct + 1) % numPlayers;
      loopCount++;
    }

    // If everyone is all-in or folded (looped all the way around),
    // fall back to first non-folded player regardless of chip count
    if (loopCount >= numPlayers) {
      firstToAct = startIdx;
      loopCount = 0;
      while (players[firstToAct].hasFolded && loopCount < numPlayers) {
        firstToAct = (firstToAct + 1) % numPlayers;
        loopCount++;
      }
    }

    return firstToAct;
  }
}
