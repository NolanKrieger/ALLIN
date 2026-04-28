import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import '../models/game_room.dart';
import 'hand_evaluator.dart';
import 'pot_service.dart';
import 'room_service.dart'; // Also imports RoomStatus
import 'user_preferences.dart';

/// Validate an HTTP response and throw on failure
void _validateFlowResponse(http.Response response, String context) {
  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw Exception('Firebase $context failed (${response.statusCode}): ${response.body}');
  }
}

/// Service for handling game flow - starting games, dealing cards, new hands
class GameFlowService {
  final RoomService _roomService = RoomService();

  // Lazy-initialize to avoid accessing Firebase on Windows
  FirebaseAuth? _auth;
  FirebaseAuth get _authInstance {
    _auth ??= FirebaseAuth.instance;
    return _auth!;
  }

  static bool get _isWindows => !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  String? get currentUserId => _isWindows ? UserPreferences.cachedUid : _authInstance.currentUser?.uid;

  Future<String?> _getAuthToken() async {
    if (_isWindows) return null;
    return await _authInstance.currentUser?.getIdToken();
  }

  /// Create and shuffle a standard 52-card deck
  List<String> _createShuffledDeck() {
    final ranks = ['2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K', 'A'];
    final suits = ['♠', '♥', '♦', '♣'];
    final deck = <String>[];

    for (final suit in suits) {
      for (final rank in ranks) {
        deck.add('$rank|$suit');
      }
    }

    deck.shuffle(Random());
    return deck;
  }

  /// Start a game in the specified room
  Future<void> startGame(String roomId) async {
    final token = await _getAuthToken();
    final room = await _roomService.fetchRoom(roomId);
    if (room == null) return;

    // CRITICAL: Guard against starting a game that's already in progress
    // This prevents race conditions where startGame is called multiple times
    if (room.status == RoomStatus.playing && room.phase != 'waiting_for_players') {
      return;
    }

    final deck = _createShuffledDeck();
    final numPlayers = room.players.length;

    // Deal cards sequentially to avoid issues with map ordering
    final updatedPlayers = <GamePlayer>[];
    for (final player in room.players) {
      final card1Str = deck.removeLast().split('|');
      final card2Str = deck.removeLast().split('|');
      final cards = [
        PlayingCard(rank: card1Str[0], suit: card1Str[1]),
        PlayingCard(rank: card2Str[0], suit: card2Str[1]),
      ];

      updatedPlayers.add(player.copyWith(
        cards: cards,
        hasFolded: false,
        hasActed: false,
        currentBet: 0,
        totalContributed: 0,
        lastAction: null,
      ));
    }

    final dealerIndex = Random().nextInt(numPlayers);

    final isHeadsUp = numPlayers == 2;
    final sbIndex = isHeadsUp ? dealerIndex : (dealerIndex + 1) % numPlayers;
    final bbIndex = isHeadsUp ? (dealerIndex + 1) % numPlayers : (dealerIndex + 2) % numPlayers;

    final smallBlind = room.smallBlind;
    final bigBlind = room.bigBlind;

    var sbPlayer = updatedPlayers[sbIndex];
    final sbAmount = sbPlayer.chips >= smallBlind ? smallBlind : sbPlayer.chips;
    updatedPlayers[sbIndex] = sbPlayer.copyWith(
      chips: sbPlayer.chips - sbAmount,
      currentBet: sbAmount,
      totalContributed: sbAmount,
    );

    var bbPlayer = updatedPlayers[bbIndex];
    final bbAmount = bbPlayer.chips >= bigBlind ? bigBlind : bbPlayer.chips;
    updatedPlayers[bbIndex] = bbPlayer.copyWith(
      chips: bbPlayer.chips - bbAmount,
      currentBet: bbAmount,
      totalContributed: bbAmount,
    );

    final pot = sbAmount + bbAmount;
    int firstToAct;
    if (isHeadsUp) {
      firstToAct = dealerIndex;
    } else {
      firstToAct = (dealerIndex + 3) % numPlayers;
    }

    final resp = await http.patch(
      Uri.parse('${RoomService.databaseUrl}/game_rooms/$roomId.json?auth=$token'),
      body: jsonEncode({
        'status': 'playing',
        'phase': 'preflop',
        'players': updatedPlayers.map((p) => p.toJson()).toList(),
        'deck': deck,
        'communityCards': [],
        'pot': pot,
        'currentBet': bigBlind,
        'dealerIndex': dealerIndex,
        'currentTurnPlayerId': updatedPlayers[firstToAct].uid,
        'turnStartTime': DateTime.now().millisecondsSinceEpoch,
        'lastRaiseAmount': bigBlind,
        'smallBlindIndex': sbIndex,
        'bigBlindIndex': bbIndex,
        'bbHasOption': true,
        'isAllInRunout': false,
        'winnerId': null,
        'winnerIds': null,
        'winningHandName': null,
      }),
    );
    _validateFlowResponse(resp, 'start game');
  }

  /// Start a new hand after showdown
  Future<void> newHand(String roomId) async {
    final token = await _getAuthToken();
    final room = await _roomService.fetchRoom(roomId);
    if (room == null) return;

    // CRITICAL: Only start new hand from showdown phase
    // This prevents race conditions where newHand is called multiple times
    if (room.phase != 'showdown' && room.status != RoomStatus.finished) {
      return;
    }

    // Remove eliminated players (keep all players with chips > 0)
    var players = room.players.where((p) => p.chips > 0).toList();

    if (players.length < 2) {
      final resp = await http.patch(
        Uri.parse('${RoomService.databaseUrl}/game_rooms/$roomId.json?auth=$token'),
        body: jsonEncode({
          'status': 'finished',
          'phase': 'showdown',
        }),
      );
      _validateFlowResponse(resp, 'finish game (< 2 players)');
      return;
    }

    final deck = _createShuffledDeck();
    final numPlayers = players.length;

    // Fix dealer rotation: Use UID-based tracking to handle eliminated players correctly.
    // Walk forward from the old dealer position (in the original player list) and find
    // the first player who is still in the new list. That player becomes the new dealer.
    final oldDealerIdx = room.dealerIndex.clamp(0, room.players.length - 1);
    int newDealerIndex = 0;
    for (int i = 1; i <= room.players.length; i++) {
      final candidateIdx = (oldDealerIdx + i) % room.players.length;
      final candidateUid = room.players[candidateIdx].uid;
      final newIdx = players.indexWhere((p) => p.uid == candidateUid);
      if (newIdx != -1) {
        newDealerIndex = newIdx;
        break;
      }
    }

    final isHeadsUp = numPlayers == 2;
    final sbIndex = isHeadsUp ? newDealerIndex : (newDealerIndex + 1) % numPlayers;
    final bbIndex = isHeadsUp ? (newDealerIndex + 1) % numPlayers : (newDealerIndex + 2) % numPlayers;

    var sbPlayer = players[sbIndex];
    final smallBlindAmount = sbPlayer.chips >= room.smallBlind ? room.smallBlind : sbPlayer.chips;
    players[sbIndex] = sbPlayer.copyWith(
      chips: sbPlayer.chips - smallBlindAmount,
      currentBet: smallBlindAmount,
      totalContributed: smallBlindAmount,
    );

    var bbPlayer = players[bbIndex];
    final bigBlindAmount = bbPlayer.chips >= room.bigBlind ? room.bigBlind : bbPlayer.chips;
    players[bbIndex] = bbPlayer.copyWith(
      chips: bbPlayer.chips - bigBlindAmount,
      currentBet: bigBlindAmount,
      totalContributed: bigBlindAmount,
    );

    var pot = smallBlindAmount + bigBlindAmount;

    // Reset players and deal new cards - use for loop for consistent ordering
    final updatedPlayers = <GamePlayer>[];
    for (var i = 0; i < players.length; i++) {
      final player = players[i];

      final card1Str = deck.removeLast().split('|');
      final card2Str = deck.removeLast().split('|');
      final newCards = [
        PlayingCard(rank: card1Str[0], suit: card1Str[1]),
        PlayingCard(rank: card2Str[0], suit: card2Str[1]),
      ];

      var resetPlayer = player.copyWith(
        hasFolded: false,
        hasActed: false,
        cards: newCards,
        lastAction: null,
      );

      if (i != sbIndex && i != bbIndex) {
        resetPlayer = resetPlayer.copyWith(
          currentBet: 0,
          totalContributed: 0,
        );
      }

      updatedPlayers.add(resetPlayer);
    }

    int firstToAct;
    if (isHeadsUp) {
      firstToAct = newDealerIndex;
    } else {
      firstToAct = (newDealerIndex + 3) % numPlayers;
    }

    final newHandResp = await http.patch(
      Uri.parse('${RoomService.databaseUrl}/game_rooms/$roomId.json?auth=$token'),
      body: jsonEncode({
        'status': 'playing',
        'phase': 'preflop',
        'players': updatedPlayers.map((p) => p.toJson()).toList(),
        'deck': deck,
        'communityCards': [],
        'pot': pot,
        'currentBet': room.bigBlind,
        'dealerIndex': newDealerIndex,
        'currentTurnPlayerId': updatedPlayers[firstToAct].uid,
        'turnStartTime': DateTime.now().millisecondsSinceEpoch,
        'lastRaiseAmount': room.bigBlind,
        'smallBlindIndex': sbIndex,
        'bigBlindIndex': bbIndex,
        'winnerId': null,
        'winnerIds': null,
        'winningHandName': null,
        'bbHasOption': true,
        'isAllInRunout': false,
      }),
    );
    _validateFlowResponse(newHandResp, 'new hand');
  }

  /// Handle auto-fold for timed out players
  Future<void> handleTurnTimeout(String roomId) async {
    final token = await _getAuthToken();
    final room = await _roomService.fetchRoom(roomId);
    if (room == null || room.status != RoomStatus.playing) return;

    final currentPlayerId = room.currentTurnPlayerId;
    if (currentPlayerId == null) return;

    final playerIndex = room.players.indexWhere((p) => p.uid == currentPlayerId);
    if (playerIndex == -1) {
      // Player was already removed (e.g., by removeInactivePlayers).
      // Find next active player and advance the turn to prevent stuck games.
      final playersWhoCanAct = room.players.where((p) => !p.hasFolded && p.chips > 0).toList();
      if (playersWhoCanAct.isNotEmpty) {
        final r = await http.patch(
          Uri.parse('${RoomService.databaseUrl}/game_rooms/$roomId.json?auth=$token'),
          body: jsonEncode({
            'currentTurnPlayerId': playersWhoCanAct.first.uid,
            'turnStartTime': DateTime.now().millisecondsSinceEpoch,
          }),
        );
        _validateFlowResponse(r, 'advance turn after player removal');
      }
      return;
    }

    final player = room.players[playerIndex];
    final updatedPlayers = List<GamePlayer>.from(room.players);

    // Check if the timed-out player already acted (stale timeout) BEFORE folding
    if (player.hasActed) {
      return;
    }

    updatedPlayers[playerIndex] = player.copyWith(hasFolded: true, hasActed: true, lastAction: 'FOLD');

    final activePlayers = updatedPlayers.where((p) => !p.hasFolded).toList();

    if (activePlayers.length == 1) {
      final winner = activePlayers.first;
      final winnerIdx = updatedPlayers.indexWhere((p) => p.uid == winner.uid);
      updatedPlayers[winnerIdx] = winner.copyWith(chips: winner.chips + room.pot);

      final r = await http.patch(
        Uri.parse('${RoomService.databaseUrl}/game_rooms/$roomId.json?auth=$token'),
        body: jsonEncode({
          'players': updatedPlayers.map((p) => p.toJson()).toList(),
          'pot': 0,
          'status': 'finished',
          'phase': 'showdown',
          'winnerId': winner.uid,
        }),
      );
      _validateFlowResponse(r, 'timeout winner');
      return;
    }

    var nextPlayerIndex = (playerIndex + 1) % updatedPlayers.length;
    int loopCount = 0;
    while ((updatedPlayers[nextPlayerIndex].hasFolded || updatedPlayers[nextPlayerIndex].chips == 0) &&
        loopCount < updatedPlayers.length) {
      nextPlayerIndex = (nextPlayerIndex + 1) % updatedPlayers.length;
      loopCount++;
    }

    // Check if betting round is now complete after folding this player
    final playersWhoCanAct = updatedPlayers.where((p) => !p.hasFolded && p.chips > 0).toList();
    final allPlayersActed = playersWhoCanAct.every((p) => p.hasActed);
    final allBetsEqual = playersWhoCanAct.every((p) => p.currentBet == room.currentBet);

    if (allPlayersActed && allBetsEqual) {
      // Betting round complete - advance phase
      await _advancePhaseAfterTimeout(roomId, room, updatedPlayers, room.pot);
      return;
    }

    final r = await http.patch(
      Uri.parse('${RoomService.databaseUrl}/game_rooms/$roomId.json?auth=$token'),
      body: jsonEncode({
        'players': updatedPlayers.map((p) => p.toJson()).toList(),
        'currentTurnPlayerId': updatedPlayers[nextPlayerIndex].uid,
        'turnStartTime': DateTime.now().millisecondsSinceEpoch,
      }),
    );
    _validateFlowResponse(r, 'timeout next turn');
  }

  /// Advance phase after a timeout fold completes a betting round
  Future<void> _advancePhaseAfterTimeout(
    String roomId,
    GameRoom room,
    List<GamePlayer> players,
    int pot,
  ) async {
    final token = await _getAuthToken();
    final deck = List<String>.from(room.deck);
    final communityCards = List<PlayingCard>.from(room.communityCards);
    final phase = room.phase;
    final activePlayers = players.where((p) => !p.hasFolded).toList();
    final playersWhoCanAct = players.where((p) => !p.hasFolded && p.chips > 0).toList();

    // Reset players for next phase
    var updatedPlayers = players.map((p) => p.copyWith(currentBet: 0, hasActed: false, lastAction: null)).toList();

    if (phase == 'river' || (playersWhoCanAct.length <= 1 && activePlayers.length >= 2)) {
      // Go to showdown - evaluate hands and distribute pot
      // First deal any remaining community cards
      if (communityCards.length < 5 && playersWhoCanAct.length <= 1) {
        // Deal remaining cards for all-in showdown
        while (communityCards.length < 3 && deck.length >= 4) {
          deck.removeLast(); // burn
          for (var i = 0; i < 3; i++) {
            final card = deck.removeLast().split('|');
            communityCards.add(PlayingCard(rank: card[0], suit: card[1]));
          }
        }
        while (communityCards.length < 5 && deck.length >= 2) {
          deck.removeLast(); // burn
          final card = deck.removeLast().split('|');
          communityCards.add(PlayingCard(rank: card[0], suit: card[1]));
        }
      }

      final finalPlayers = PotService.distributePots(players, communityCards, pot);
      final winnerIndices = HandEvaluator.determineWinners(activePlayers, communityCards);
      if (winnerIndices.isEmpty && activePlayers.isNotEmpty) winnerIndices.add(0);

      String? winningHandName;
      List<String> winnerUids = [];
      if (winnerIndices.isNotEmpty) {
        final firstWinner = activePlayers[winnerIndices.first];
        final winningHand = HandEvaluator.evaluateBestHand(firstWinner.cards, communityCards);
        winningHandName = winningHand.description;
        winnerUids = winnerIndices.map((i) => activePlayers[i].uid).toList();
      }

      final r = await http.patch(
        Uri.parse('${RoomService.databaseUrl}/game_rooms/$roomId.json?auth=$token'),
        body: jsonEncode({
          'players': finalPlayers.map((p) => p.toJson()).toList(),
          'communityCards': communityCards.map((c) => c.toJson()).toList(),
          'deck': deck,
          'pot': 0,
          'currentBet': 0,
          'status': 'finished',
          'phase': 'showdown',
          'winnerId': winnerUids.isNotEmpty ? winnerUids.first : null,
          'winnerIds': winnerUids,
          'winningHandName': winningHandName,
        }),
      );
      _validateFlowResponse(r, 'timeout showdown');
      return;
    }

    // Advance to next phase (flop/turn/river)
    String nextPhase = phase;
    if (phase == 'preflop' && deck.length >= 4) {
      deck.removeLast(); // burn
      for (var i = 0; i < 3; i++) {
        final card = deck.removeLast().split('|');
        communityCards.add(PlayingCard(rank: card[0], suit: card[1]));
      }
      nextPhase = 'flop';
    } else if (phase == 'flop' && deck.length >= 2) {
      deck.removeLast(); // burn
      final card = deck.removeLast().split('|');
      communityCards.add(PlayingCard(rank: card[0], suit: card[1]));
      nextPhase = 'turn';
    } else if (phase == 'turn' && deck.length >= 2) {
      deck.removeLast(); // burn
      final card = deck.removeLast().split('|');
      communityCards.add(PlayingCard(rank: card[0], suit: card[1]));
      nextPhase = 'river';
    }

    // Find first to act post-flop (left of dealer)
    final numP = updatedPlayers.length;
    var firstToAct = (room.dealerIndex + 1) % numP;
    int loop2 = 0;
    while ((updatedPlayers[firstToAct].hasFolded || updatedPlayers[firstToAct].chips == 0) && loop2 < numP) {
      firstToAct = (firstToAct + 1) % numP;
      loop2++;
    }

    final r = await http.patch(
      Uri.parse('${RoomService.databaseUrl}/game_rooms/$roomId.json?auth=$token'),
      body: jsonEncode({
        'players': updatedPlayers.map((p) => p.toJson()).toList(),
        'communityCards': communityCards.map((c) => c.toJson()).toList(),
        'deck': deck,
        'phase': nextPhase,
        'pot': pot,
        'currentBet': 0,
        'lastRaiseAmount': room.bigBlind,
        'currentTurnPlayerId': updatedPlayers[firstToAct].uid,
        'turnStartTime': DateTime.now().millisecondsSinceEpoch,
        'bbHasOption': false,
      }),
    );
    _validateFlowResponse(r, 'timeout advance phase');
  }

  /// Update turn start time
  Future<void> updateTurnStartTime(String roomId) async {
    final token = await _getAuthToken();
    await http.patch(
      Uri.parse('${RoomService.databaseUrl}/game_rooms/$roomId.json?auth=$token'),
      body: jsonEncode({
        'turnStartTime': DateTime.now().millisecondsSinceEpoch,
      }),
    );
  }

  /// Update game status
  Future<void> updateGameStatus(String roomId, String status) async {
    final token = await _getAuthToken();
    await http.patch(
      Uri.parse('${RoomService.databaseUrl}/game_rooms/$roomId.json?auth=$token'),
      body: jsonEncode({'status': status}),
    );
  }

  /// Update tournament state
  Future<void> updateTournamentState(
    String roomId, {
    required int currentBlindLevel,
    required int smallBlind,
    required int bigBlind,
    required DateTime lastBlindIncreaseTime,
  }) async {
    final token = await _getAuthToken();
    await http.patch(
      Uri.parse('${RoomService.databaseUrl}/game_rooms/$roomId.json?auth=$token'),
      body: jsonEncode({
        'currentBlindLevel': currentBlindLevel,
        'smallBlind': smallBlind,
        'bigBlind': bigBlind,
        'lastBlindIncreaseTime': lastBlindIncreaseTime.millisecondsSinceEpoch,
      }),
    );
  }
}
