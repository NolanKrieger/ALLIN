import 'dart:async';
import '../config/socket_config.dart';
import '../models/game_room.dart';
import '../models/client_game_state.dart';
import 'room_service.dart';
import 'game_action_service.dart';
import 'game_flow_service.dart';
import 'bot_service.dart';
import 'socket_service.dart';
import 'currency_service.dart';

// Re-export GamePhase for backward compatibility
export 'game_action_service.dart' show GamePhase;

/// Service for managing multiplayer poker games.
/// Routes through Socket.IO when SocketConfig.useSocketIO is true,
/// falls back to Firebase RTDB REST API when false.
class GameService {
  // Singleton so socket listeners set up in main.dart persist across all screens
  static final GameService _instance = GameService._internal();
  factory GameService() => _instance;
  GameService._internal();

  final RoomService _roomService = RoomService();
  final GameActionService _actionService = GameActionService();
  final GameFlowService _flowService = GameFlowService();
  final BotService _botService = BotService();
  final SocketService _socketService = SocketService();

  // Private card state for the toLegacyGameRoom bridge
  List<PlayingCard> _myCards = [];
  Map<String, List<PlayingCard>> _showdownCards = {};
  ClientGameState? _lastState;

  // Track stream subscriptions to prevent duplicate listeners on reconnect
  StreamSubscription? _cardsSub;
  StreamSubscription? _showdownSub;
  StreamSubscription? _stateSub;

  bool get _useSocket => SocketConfig.useSocketIO;

  /// Get current user ID
  String? get currentUserId => _roomService.currentUserId;

  /// Get current user display name
  String get currentUserName => _roomService.currentUserName;

  /// Initialize socket connection (call once after auth)
  void connectSocket({String? authToken, String? uid, String? displayName}) {
    if (_useSocket) {
      _socketService.connect(
        authToken: authToken,
        uid: uid,
        displayName: displayName,
      );

      // Cancel existing subscriptions before creating new ones to prevent
      // duplicate listeners that leak memory and cause double state updates
      _cardsSub?.cancel();
      _showdownSub?.cancel();
      _stateSub?.cancel();

      // Listen for private cards
      _cardsSub = _socketService.yourCardsStream.listen((cards) {
        _myCards = cards;
      });

      // Listen for showdown reveals
      _showdownSub = _socketService.showdownStream.listen((showdownList) {
        _showdownCards = {};
        for (final entry in showdownList) {
          _showdownCards[entry.uid] = entry.cards;
        }
      });

      // Track latest state
      _stateSub = _socketService.gameStateStream.listen((state) {
        if (state != null) {
          _lastState = state;
          // Clear showdown cards when a new hand starts (phase is not showdown)
          if (state.phase != 'showdown') {
            _showdownCards = {};
          }
        }
      });
    }
  }

  /// Disconnect socket
  void disconnectSocket() {
    if (_useSocket) {
      _cardsSub?.cancel();
      _showdownSub?.cancel();
      _stateSub?.cancel();
      _cardsSub = null;
      _showdownSub = null;
      _stateSub = null;
      _socketService.disconnect();
    }
  }

  // ============================================================================
  // ROOM MANAGEMENT
  // ============================================================================

  /// Create a new game room
  Future<GameRoom> createRoom({
    int bigBlind = 100,
    int startingChips = 1000,
    bool isPrivate = false,
    String gameType = 'cash',
    int maxPlayers = 6,
  }) async {
    if (_useSocket) {
      final result = await _socketService.createRoom(
        bigBlind: bigBlind,
        startingChips: startingChips,
        maxPlayers: maxPlayers,
        gameType: gameType,
        isPrivate: isPrivate,
      );
      if (result['success'] == false) {
        throw Exception(result['error'] ?? 'Failed to create room');
      }
      final roomId = result['roomId'] as String;
      // Return a minimal GameRoom - the real state comes via stream
      return GameRoom(
        id: roomId,
        hostId: currentUserId ?? '',
        players: [
          GamePlayer(
            uid: currentUserId ?? '',
            displayName: currentUserName,
            chips: startingChips,
          )
        ],
        bigBlind: bigBlind,
        smallBlind: bigBlind ~/ 2,
        createdAt: DateTime.now(),
        gameType: gameType,
        isPrivate: isPrivate,
        maxPlayers: maxPlayers,
      );
    }
    final success = await CurrencyService.spendChips(startingChips);
    if (!success) throw Exception('Insufficient chips');
    return _roomService.createRoom(
      bigBlind: bigBlind,
      startingChips: startingChips,
      isPrivate: isPrivate,
      gameType: gameType,
      maxPlayers: maxPlayers,
    );
  }

  /// Create a Sit & Go tournament room
  Future<GameRoom> createSitAndGoRoom({int startingChips = 10000, int bigBlind = 100}) async {
    if (_useSocket) {
      final result = await _socketService.createRoom(
        bigBlind: bigBlind,
        startingChips: startingChips,
        maxPlayers: 6,
        gameType: 'sitandgo',
      );
      final roomId = result['roomId'] as String;
      return GameRoom(
        id: roomId,
        hostId: currentUserId ?? '',
        players: [
          GamePlayer(uid: currentUserId ?? '', displayName: currentUserName, chips: startingChips, isReady: true)
        ],
        bigBlind: bigBlind,
        smallBlind: bigBlind ~/ 2,
        createdAt: DateTime.now(),
        gameType: 'sitandgo',
      );
    }
    final success = await CurrencyService.spendChips(startingChips);
    if (!success) throw Exception('Insufficient chips');
    return _roomService.createSitAndGoRoom(startingChips: startingChips, bigBlind: bigBlind);
  }

  /// Join an existing room
  /// Server validates and deducts buy-in (uses room's defaultChips, ignores client startingChips).
  Future<void> joinRoom(String roomId, {int? startingChips}) async {
    if (_useSocket) {
      final result = await _socketService.joinRoom(roomId, startingChips: startingChips);
      if (result['success'] == false) {
        throw Exception(result['error'] ?? 'Failed to join room');
      }
      return;
    }
    if (startingChips != null) {
      final success = await CurrencyService.spendChips(startingChips);
      if (!success) throw Exception('Insufficient chips');
    }
    return _roomService.joinRoom(roomId, startingChips: startingChips);
  }

  /// Leave a room
  Future<void> leaveRoom(String roomId) async {
    if (_useSocket) {
      _myCards = [];
      _showdownCards = {};
      await _socketService.leaveRoom(roomId);
      return;
    }
    return _roomService.leaveRoom(roomId);
  }

  /// Toggle ready status
  Future<void> toggleReady(String roomId) async {
    if (_useSocket) {
      _socketService.toggleReady(roomId);
      return;
    }
    return _roomService.toggleReady(roomId);
  }

  /// Update player chips (for buy-back/rebuy)
  Future<void> updatePlayerChips(String roomId, String playerId, int chips) =>
      _roomService.updatePlayerChips(roomId, playerId, chips);

  /// Send heartbeat to show player is active
  /// No-op when using Socket.IO (ping/pong handles presence)
  Future<void> sendHeartbeat(String roomId) async {
    if (_useSocket) return; // Socket.IO handles presence
    return _roomService.sendHeartbeat(roomId);
  }

  /// Remove inactive players from room
  /// No-op when using Socket.IO (server handles disconnect detection)
  Future<void> removeInactivePlayers(String roomId) async {
    if (_useSocket) return; // Server handles presence
    return _roomService.removeInactivePlayers(roomId);
  }

  /// Watch a room for real-time updates.
  /// Returns a stream that maps Socket.IO state to legacy GameRoom via the bridge.
  Stream<GameRoom?> watchRoom(String roomId) {
    if (_useSocket) {
      GameRoom? mapState(ClientGameState? state) {
        if (state == null) return null;
        return state.toLegacyGameRoom(
          myUid: currentUserId,
          myCards: _myCards,
          showdownCards: _showdownCards.isNotEmpty ? _showdownCards : null,
        );
      }

      final controller = StreamController<GameRoom?>();

      // Emit cached state immediately if available
      if (_lastState != null) {
        controller.add(mapState(_lastState));
      }

      // Request fresh state from server (in case we missed the broadcast)
      _socketService.requestState(roomId);

      // Forward live updates from game state
      final stateSub = _socketService.gameStateStream.listen(
        (state) => controller.add(mapState(state)),
        onError: (e) => controller.addError(e),
      );

      // Re-emit state when private cards arrive so the UI refreshes immediately
      final cardsSub = _socketService.yourCardsStream.listen((cards) {
        _myCards = cards;
        if (_lastState != null) {
          controller.add(mapState(_lastState));
        }
      });

      // Re-emit state when showdown cards arrive
      final showdownSub = _socketService.showdownStream.listen((showdownList) {
        _showdownCards = {};
        for (final entry in showdownList) {
          _showdownCards[entry.uid] = entry.cards;
        }
        if (_lastState != null) {
          controller.add(mapState(_lastState));
        }
      });

      controller.onCancel = () {
        stateSub.cancel();
        cardsSub.cancel();
        showdownSub.cancel();
      };

      return controller.stream;
    }
    return _roomService.watchRoom(roomId);
  }

  /// Fetch a room by ID
  Future<GameRoom?> fetchRoom(String roomId) async {
    if (_useSocket) {
      // In socket mode, use the last cached state
      if (_lastState != null && _lastState!.id == roomId) {
        return _lastState!.toLegacyGameRoom(
          myUid: currentUserId,
          myCards: _myCards,
          showdownCards: _showdownCards.isNotEmpty ? _showdownCards : null,
        );
      }
      return null;
    }
    return _roomService.fetchRoom(roomId);
  }

  /// Fetch all available cash game rooms
  Future<List<GameRoom>> fetchAvailableCashRooms() async {
    if (_useSocket) return []; // Server handles matchmaking
    return _roomService.fetchAvailableCashRooms();
  }

  /// Fetch all available Sit & Go rooms
  Future<List<GameRoom>> fetchAvailableSitAndGoRooms() async {
    if (_useSocket) return []; // Server handles matchmaking
    return _roomService.fetchAvailableSitAndGoRoomsNow();
  }

  /// Fetch joinable rooms by blind level
  Future<List<GameRoom>> fetchJoinableRoomsByBlind(
    int bigBlind, {
    String gameType = 'cash',
    int? maxPlayers,
  }) async {
    if (_useSocket) return []; // Server handles matchmaking
    return _roomService.fetchJoinableRoomsByBlind(bigBlind, gameType: gameType, maxPlayers: maxPlayers);
  }

  /// Check if all rooms for a given blind level are full
  Future<bool> areAllRoomsFull(int bigBlind, String gameType) async {
    if (_useSocket) return false; // Server handles matchmaking
    return _roomService.areAllRoomsFull(bigBlind, gameType);
  }

  /// Cleanup stale/abandoned rooms
  /// No-op when using Socket.IO (server manages room lifecycle)
  Future<void> cleanupStaleRooms() async {
    if (_useSocket) return;
    return _roomService.cleanupStaleRooms();
  }

  /// Delete all game rooms (admin function)
  Future<void> deleteAllRooms() => _roomService.deleteAllRooms();

  /// Quick play matchmaking (server finds or creates a room)
  /// Server validates and deducts buy-in before matchmaking.
  Future<String> quickPlay({required int bigBlind, required int startingChips, bool fillBots = false}) async {
    if (_useSocket) {
      final result = await _socketService.quickPlay(
        bigBlind: bigBlind,
        startingChips: startingChips,
        fillBots: fillBots,
      );
      if (result['success'] == false) {
        throw Exception(result['error'] ?? 'Failed to join game');
      }
      return result['roomId'] as String;
    }
    throw Exception('Quick play via socket only');
  }

  /// Sit & Go matchmaking (server finds or creates a tournament room)
  /// Server validates and deducts buy-in before matchmaking.
  Future<String> joinSitAndGo({required int buyIn, required int startingChips, int? maxPlayers, bool fillBots = false}) async {
    if (_useSocket) {
      final result = await _socketService.sitAndGo(
        buyIn: buyIn,
        startingChips: startingChips,
        maxPlayers: maxPlayers,
        fillBots: fillBots,
      );
      if (result['success'] == false) {
        throw Exception(result['error'] ?? 'Failed to join tournament');
      }
      return result['roomId'] as String;
    }
    throw Exception('Sit & Go via socket only');
  }

  /// Leave all rooms the user is currently in
  Future<void> leaveAllRooms() async {
    if (_useSocket) {
      // Socket mode: the server tracks our room, just disconnect and reconnect
      // or rely on server-side cleanup on disconnect
      return;
    }
    return _roomService.leaveAllRooms();
  }

  // ============================================================================
  // GAME FLOW
  // ============================================================================

  /// Start a game in the specified room
  Future<void> startGame(String roomId, {bool skipReadyCheck = false}) async {
    if (_useSocket) {
      await _socketService.startGame(roomId);
      return;
    }
    if (!skipReadyCheck) {
      final room = await _roomService.fetchRoom(roomId);
      if (room == null) throw Exception('Room not found');
      if (!room.players.every((p) => p.isReady || _botService.isBot(p.uid))) {
        throw Exception('Not all players are ready');
      }
    }
    await _flowService.startGame(roomId);
  }

  /// Start game for solo play (with bots)
  Future<void> startGameSolo(String roomId) async {
    if (_useSocket) {
      await _socketService.addBots(roomId);
      await _socketService.startGame(roomId);
      return;
    }
    final room = await _roomService.fetchRoom(roomId);
    if (room == null) throw Exception('Room not found');
    await _botService.fillRoomWithBots(roomId);
    await _flowService.startGame(roomId);
  }

  /// Start game from waiting phase
  Future<void> startGameFromWaiting(String roomId) async {
    if (_useSocket) {
      await _socketService.startGame(roomId);
      return;
    }
    final room = await _roomService.fetchRoom(roomId);
    if (room == null) throw Exception('Room not found');
    if (room.status != RoomStatus.waiting && room.phase != 'waiting_for_players') {
      throw Exception('Game not in waiting state');
    }
    await _flowService.startGame(roomId);
  }

  /// Start a new hand after showdown
  Future<void> newHand(String roomId) async {
    if (_useSocket) {
      _myCards = [];
      _showdownCards = {};
      await _socketService.newHand(roomId);
      return;
    }
    return _flowService.newHand(roomId);
  }

  /// Handle turn timeout (auto-fold)
  /// No-op when using Socket.IO (server enforces timeouts)
  Future<void> handleTurnTimeout(String roomId) async {
    if (_useSocket) return; // Server handles timeouts
    return _flowService.handleTurnTimeout(roomId);
  }

  /// Update turn start time
  Future<void> updateTurnStartTime(String roomId) async {
    if (_useSocket) return; // Server manages turn timing
    return _flowService.updateTurnStartTime(roomId);
  }

  /// Update game status
  Future<void> updateGameStatus(String roomId, String status) =>
      _flowService.updateGameStatus(roomId, status);

  /// Update tournament blind state
  Future<void> updateTournamentState(
    String roomId, {
    required int currentBlindLevel,
    required int smallBlind,
    required int bigBlind,
    required DateTime lastBlindIncreaseTime,
  }) =>
      _flowService.updateTournamentState(
        roomId,
        currentBlindLevel: currentBlindLevel,
        smallBlind: smallBlind,
        bigBlind: bigBlind,
        lastBlindIncreaseTime: lastBlindIncreaseTime,
      );

  // ============================================================================
  // PLAYER ACTIONS
  // ============================================================================

  /// Player action (fold, check, call, raise, allin)
  Future<void> playerAction(String roomId, String action, {int? raiseAmount}) async {
    if (_useSocket) {
      await _socketService.playerAction(roomId, action, raiseAmount: raiseAmount);
      return;
    }
    return _actionService.playerAction(roomId, action, raiseAmount: raiseAmount);
  }

  /// Bot action (for host controlling bots)
  /// No-op when using Socket.IO (server handles bots)
  Future<void> botAction(String roomId, String botId, String action, {int? raiseAmount}) async {
    if (_useSocket) return; // Server handles bots
    return _actionService.botAction(roomId, botId, action, raiseAmount: raiseAmount);
  }

  // ============================================================================
  // BOT MANAGEMENT
  // ============================================================================

  /// Check if a player ID belongs to a bot
  bool isBot(String playerId) => _botService.isBot(playerId);

  /// Add bots to fill a room
  Future<void> fillRoomWithBots(String roomId) async {
    if (_useSocket) {
      await _socketService.addBots(roomId);
      return;
    }
    return _botService.fillRoomWithBots(roomId);
  }

  /// Add a specific number of bots to a room
  Future<void> addBotsToRoom(String roomId, int numberOfBots) async {
    if (_useSocket) {
      await _socketService.addBots(roomId, count: numberOfBots);
      return;
    }
    return _botService.addBotsToRoom(roomId, numberOfBots);
  }
}
