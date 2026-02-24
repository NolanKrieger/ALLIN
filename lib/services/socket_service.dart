import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../config/socket_config.dart';
import '../models/game_room.dart';
import '../models/client_game_state.dart';
import 'user_preferences.dart';

/// Singleton Socket.IO connection manager.
/// Emits events and exposes broadcast streams for game state, cards, showdown, etc.
class SocketService {
  static final SocketService _instance = SocketService._internal();
  factory SocketService() => _instance;
  SocketService._internal();

  io.Socket? _socket;

  // Stream controllers
  final _gameStateController = StreamController<ClientGameState?>.broadcast();
  final _yourCardsController = StreamController<List<PlayingCard>>.broadcast();
  final _showdownController = StreamController<List<ShowdownPlayerCards>>.broadcast();
  final _errorController = StreamController<String>.broadcast();
  final _connectedController = StreamController<bool>.broadcast();
  final _balanceController = StreamController<int>.broadcast();
  final _sngResultsController = StreamController<Map<String, dynamic>>.broadcast();

  /// Stream of game state updates (filtered, no deck/opponent cards)
  Stream<ClientGameState?> get gameStateStream => _gameStateController.stream;

  /// Stream of your private hole cards
  Stream<List<PlayingCard>> get yourCardsStream => _yourCardsController.stream;

  /// Stream of showdown card reveals
  Stream<List<ShowdownPlayerCards>> get showdownStream => _showdownController.stream;

  /// Stream of error messages
  Stream<String> get errorStream => _errorController.stream;

  /// Stream of connection status
  Stream<bool> get connectedStream => _connectedController.stream;

  /// Stream of balance updates from server
  Stream<int> get balanceStream => _balanceController.stream;

  /// Stream of SNG results (ELO changes, placements)
  Stream<Map<String, dynamic>> get sngResultsStream => _sngResultsController.stream;

  bool get isConnected => _socket?.connected ?? false;

  /// Connect to the Socket.IO server.
  /// [authToken] - Firebase ID token (mobile/web) or null for dev mode.
  /// [uid] - User ID (for dev mode or Windows).
  /// [displayName] - User display name.
  void connect({
    String? authToken,
    String? uid,
    String? displayName,
  }) {
    if (_socket != null && _socket!.connected) return;

    final authData = <String, dynamic>{};
    if (authToken != null) {
      authData['token'] = authToken;
    }
    if (uid != null) authData['uid'] = uid;
    if (displayName != null) authData['displayName'] = displayName;

    _socket = io.io(
      SocketConfig.serverUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth(authData)
          .enableAutoConnect()
          .enableReconnection()
          .build(),
    );

    _socket!.onConnect((_) {
      debugPrint('[SocketService] Connected');
      _connectedController.add(true);
    });

    _socket!.onDisconnect((_) {
      debugPrint('[SocketService] Disconnected');
      _connectedController.add(false);
    });

    _socket!.onConnectError((data) {
      debugPrint('[SocketService] Connection error: $data');
      _errorController.add('Connection failed: $data');
    });

    // Game state updates
    _socket!.on('game:state', (data) {
      try {
        final state = ClientGameState.fromJson(Map<String, dynamic>.from(data as Map));
        _gameStateController.add(state);
      } catch (e) {
        debugPrint('[SocketService] Error parsing game state: $e');
      }
    });

    // Private cards
    _socket!.on('game:your_cards', (data) {
      try {
        final cards = (data as List)
            .map((c) => PlayingCard.fromJson(Map<String, dynamic>.from(c as Map)))
            .toList();
        _yourCardsController.add(cards);
      } catch (e) {
        debugPrint('[SocketService] Error parsing cards: $e');
      }
    });

    // Showdown card reveal
    _socket!.on('game:showdown', (data) {
      try {
        final showdownCards = (data as List).map((entry) {
          final map = Map<String, dynamic>.from(entry as Map);
          return ShowdownPlayerCards(
            uid: map['uid'] as String,
            cards: (map['cards'] as List)
                .map((c) => PlayingCard.fromJson(Map<String, dynamic>.from(c as Map)))
                .toList(),
          );
        }).toList();
        _showdownController.add(showdownCards);
      } catch (e) {
        debugPrint('[SocketService] Error parsing showdown: $e');
      }
    });

    // Balance updates from server
    _socket!.on('balance:update', (data) {
      try {
        final map = Map<String, dynamic>.from(data as Map);
        final balance = (map['balance'] as num).toInt();
        if (balance >= 0) {
          _balanceController.add(balance);
          UserPreferences.setChips(balance);
        }
        // Negative balance (e.g. -1) means server has no real tracking (dev mode) — ignore
      } catch (e) {
        debugPrint('[SocketService] Error parsing balance update: $e');
      }
    });

    // SNG tournament results (ELO changes)
    _socket!.on('sng:results', (data) {
      try {
        final map = Map<String, dynamic>.from(data as Map);
        _sngResultsController.add(map);
      } catch (e) {
        debugPrint('[SocketService] Error parsing sng:results: $e');
      }
    });

    _socket!.connect();
  }

  /// Disconnect from the server.
  void disconnect() {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
  }

  /// Emit an event with optional data and callback.
  void emit(String event, [dynamic data, Function? ack]) {
    if (_socket == null || !_socket!.connected) {
      debugPrint('[SocketService] Not connected, cannot emit $event');
      return;
    }
    if (ack != null) {
      _socket!.emitWithAck(event, data, ack: ack);
    } else {
      _socket!.emit(event, data);
    }
  }

  /// Emit with a Future-based callback (returns the server response).
  /// Times out after 10 seconds to prevent hanging forever.
  Future<Map<String, dynamic>> emitAsync(String event, [dynamic data]) {
    final completer = Completer<Map<String, dynamic>>();

    if (_socket == null || !_socket!.connected) {
      completer.completeError(Exception('Not connected'));
      return completer.future;
    }

    // Timeout after 10 seconds
    final timer = Timer(const Duration(seconds: 10), () {
      if (!completer.isCompleted) {
        completer.completeError(Exception('Server timeout'));
      }
    });

    _socket!.emitWithAck(event, data, ack: (dynamic response) {
      timer.cancel();
      if (!completer.isCompleted) {
        if (response is Map) {
          completer.complete(Map<String, dynamic>.from(response));
        } else {
          completer.complete({'success': true});
        }
      }
    });

    return completer.future;
  }

  // ============================================================================
  // CONVENIENCE METHODS (typed wrappers around emit)
  // ============================================================================

  /// Create a room
  Future<Map<String, dynamic>> createRoom({
    int bigBlind = 100,
    int startingChips = 1000,
    int maxPlayers = 6,
    String gameType = 'cash',
    bool isPrivate = false,
    int? avatarIndex,
  }) {
    return emitAsync('room:create', {
      'bigBlind': bigBlind,
      'startingChips': startingChips,
      'maxPlayers': maxPlayers,
      'gameType': gameType,
      'isPrivate': isPrivate,
      'avatarIndex': avatarIndex ?? UserPreferences.avatarIndex,
    });
  }

  /// Join a room
  Future<Map<String, dynamic>> joinRoom(String roomId, {int? startingChips, int? avatarIndex}) {
    return emitAsync('room:join', {
      'roomId': roomId,
      'startingChips': startingChips,
      'avatarIndex': avatarIndex ?? UserPreferences.avatarIndex,
    });
  }

  /// Join a private room by PIN
  Future<Map<String, dynamic>> joinPrivateRoom(String pin, {int? startingChips, int? avatarIndex}) {
    return emitAsync('room:join_private', {
      'pin': pin,
      'startingChips': startingChips,
      'avatarIndex': avatarIndex ?? UserPreferences.avatarIndex,
    });
  }

  /// Leave a room
  Future<Map<String, dynamic>> leaveRoom(String roomId) {
    return emitAsync('room:leave', {'roomId': roomId});
  }

  /// Toggle ready status
  void toggleReady(String roomId) {
    emit('room:ready', {'roomId': roomId});
  }

  /// Start game
  Future<Map<String, dynamic>> startGame(String roomId) {
    return emitAsync('room:start', {'roomId': roomId});
  }

  /// Add bots to a room
  Future<Map<String, dynamic>> addBots(String roomId, {int? count}) {
    return emitAsync('room:add_bots', {'roomId': roomId, 'count': count});
  }

  /// Send a game action
  Future<Map<String, dynamic>> playerAction(String roomId, String action, {int? raiseAmount}) {
    return emitAsync('game:action', {
      'roomId': roomId,
      'action': action,
      'raiseAmount': raiseAmount,
    });
  }

  /// Request new hand
  Future<Map<String, dynamic>> newHand(String roomId) {
    return emitAsync('game:new_hand', {'roomId': roomId});
  }

  /// Quick play matchmaking
  Future<Map<String, dynamic>> quickPlay({required int bigBlind, required int startingChips, int? avatarIndex}) {
    return emitAsync('lobby:quickplay', {
      'bigBlind': bigBlind,
      'startingChips': startingChips,
      'avatarIndex': avatarIndex ?? UserPreferences.avatarIndex,
    });
  }

  /// Sit & Go matchmaking
  Future<Map<String, dynamic>> sitAndGo({
    required int buyIn,
    required int startingChips,
    int? maxPlayers,
    int? avatarIndex,
  }) {
    return emitAsync('lobby:sitandgo', {
      'buyIn': buyIn,
      'startingChips': startingChips,
      'maxPlayers': maxPlayers,
      'avatarIndex': avatarIndex ?? UserPreferences.avatarIndex,
    });
  }

  /// List available rooms
  Future<Map<String, dynamic>> listRooms({String gameType = 'cash'}) {
    return emitAsync('lobby:list', {'gameType': gameType});
  }

  /// Request current room state (for when the client missed the initial broadcast)
  void requestState(String roomId) {
    emit('room:request_state', {'roomId': roomId});
  }

  /// Request current chip balance from the server
  void requestBalance() {
    emit('balance:get');
  }

  /// Rebuy (buy back in after busting)
  Future<Map<String, dynamic>> rebuy(String roomId, int amount) {
    return emitAsync('room:rebuy', {'roomId': roomId, 'amount': amount});
  }

  /// Dispose all resources
  void dispose() {
    disconnect();
    _gameStateController.close();
    _yourCardsController.close();
    _showdownController.close();
    _errorController.close();
    _connectedController.close();
    _balanceController.close();
    _sngResultsController.close();
  }
}

/// Represents showdown card data for a player
class ShowdownPlayerCards {
  final String uid;
  final List<PlayingCard> cards;

  ShowdownPlayerCards({required this.uid, required this.cards});
}
