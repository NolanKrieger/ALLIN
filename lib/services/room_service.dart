import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import '../config/firebase_config.dart';
import '../models/game_room.dart';
import 'user_preferences.dart';
import 'currency_service.dart';

/// Room status constants for consistency
class RoomStatus {
  static const String waiting = 'waiting';
  static const String playing = 'playing';
  static const String finished = 'finished';
}

/// Service for managing game rooms - creation, joining, leaving, fetching
class RoomService {
  static const String databaseUrl = FirebaseConfig.databaseUrl;

  // Lazy-initialize to avoid accessing Firebase on Windows before it's ready
  FirebaseAuth? _auth;
  FirebaseAuth get _authInstance {
    _auth ??= FirebaseAuth.instance;
    return _auth!;
  }

  static bool get _isWindows => !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  /// Standard headers for JSON requests
  static const Map<String, String> _jsonHeaders = {
    'Content-Type': 'application/json',
  };

  /// Get current user ID
  String? get currentUserId => _isWindows ? UserPreferences.cachedUid : _authInstance.currentUser?.uid;

  // Cached username to avoid repeated regex checks
  String? _cachedUserName;
  String? _cachedUserId;

  /// Get current user display name
  /// Priority: 1) Saved username in preferences, 2) Firebase displayName, 3) Email prefix, 4) Consistent random fallback
  String get currentUserName {
    // Return cached value if user hasn't changed
    if (_cachedUserName != null && _cachedUserId == currentUserId) {
      return _cachedUserName!;
    }

    String result;

    // First check UserPreferences - this is where the app actually stores the username
    final hasSetUsername = UserPreferences.hasSetUsername;
    final savedUsername = UserPreferences.username;

    // Check if we have a valid saved username (either flag is set OR username doesn't look random)
    // Random names follow pattern: AdjectiveNoun## (e.g., "LuckyShark42")
    final looksLikeSavedUsername =
        savedUsername.isNotEmpty && !RegExp(r'^[A-Z][a-z]+[A-Z][a-z]+\d{1,2}$').hasMatch(savedUsername);

    if (hasSetUsername || looksLikeSavedUsername) {
      result = savedUsername;
    } else {
      // Fall back to Firebase Auth info
      final user = _isWindows ? null : _authInstance.currentUser;
      if (user != null && user.displayName != null && user.displayName!.isNotEmpty) {
        result = user.displayName!;
      } else if (user != null && user.email != null && user.email!.isNotEmpty) {
        result = user.email!.split('@').first;
      } else if (savedUsername.isNotEmpty) {
        result = savedUsername;
      } else {
        // Generate a guaranteed non-empty fallback
        result = 'Player${currentUserId?.substring(0, 4) ?? Random().nextInt(9999).toString().padLeft(4, '0')}';
      }
    }

    // Cache the result
    _cachedUserName = result;
    _cachedUserId = currentUserId;
    return result;
  }

  /// Clear username cache (call when username changes)
  void clearUsernameCache() {
    _cachedUserName = null;
    _cachedUserId = null;
  }

  /// Get auth token for authenticated requests
  Future<String?> getAuthToken() async {
    if (_isWindows) return null;
    return await _authInstance.currentUser?.getIdToken();
  }

  /// Generate a unique room ID
  String generateRoomId() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random();
    return List.generate(6, (_) => chars[random.nextInt(chars.length)]).join();
  }

  /// Generate a 4-digit PIN for private rooms
  String generateRoomPin() {
    final random = Random();
    return List.generate(4, (_) => random.nextInt(10).toString()).join();
  }

  // ============================================================================
  // ROOM CRUD
  // ============================================================================

  /// Create a private game room with a 4-digit PIN
  Future<Map<String, String>> createPrivateRoom({
    int bigBlind = 100,
    int startingChips = 10000,
    int maxPlayers = 8,
  }) async {
    final userId = currentUserId;
    if (userId == null) throw Exception('Must be logged in to create a room');

    final token = await getAuthToken();
    final roomPin = generateRoomPin();
    final roomId = 'PRIV_$roomPin'; // Use PIN as part of room ID for easy lookup

    final room = GameRoom(
      id: roomId,
      hostId: userId,
      players: [
        GamePlayer(
          uid: userId,
          displayName: currentUserName,
          chips: startingChips,
          lastActiveAt: DateTime.now(),
          avatarIndex: UserPreferences.avatarIndex,
        )
      ],
      bigBlind: bigBlind,
      smallBlind: bigBlind ~/ 2,
      createdAt: DateTime.now(),
      isPrivate: true,
      gameType: 'private',
      maxPlayers: maxPlayers,
    );

    final response = await http.put(
      Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'),
      headers: _jsonHeaders,
      body: jsonEncode({
        ...room.toJson(),
        'lastActivityAt': DateTime.now().millisecondsSinceEpoch,
        'defaultChips': startingChips,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to create room: ${response.body}');
    }

    return {'roomId': roomId, 'roomPin': roomPin};
  }

  /// Join a private room by PIN
  Future<String> joinPrivateRoom(String pin, {int startingChips = 10000}) async {
    final userId = currentUserId;
    if (userId == null) throw Exception('Must be logged in to join a room');

    final roomId = 'PRIV_$pin';
    final token = await getAuthToken();

    // Check if room exists
    final response = await http.get(Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'));

    if (response.statusCode != 200) {
      throw Exception('Failed to find room');
    }

    final roomData = jsonDecode(response.body);
    if (roomData == null) {
      throw Exception('Room not found. Check the PIN and try again.');
    }

    final room = GameRoom.fromJson(roomData, roomId);

    // Check if room is full
    if (room.players.length >= room.maxPlayers) {
      throw Exception('Room is full');
    }

    // Check if game already started
    if (room.status != RoomStatus.waiting) {
      throw Exception('Game has already started');
    }

    // Check if already in room
    if (room.players.any((p) => p.uid == userId)) {
      return roomId; // Already in room, just return
    }

    // Add player to room
    final newPlayer = GamePlayer(
      uid: userId,
      displayName: currentUserName,
      chips: startingChips,
      lastActiveAt: DateTime.now(),
    );

    final updatedPlayers = [...room.players, newPlayer];

    final patchResponse = await http.patch(
      Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'),
      headers: _jsonHeaders,
      body: jsonEncode({
        'players': updatedPlayers.map((p) => p.toJson()).toList(),
        'lastActivityAt': DateTime.now().millisecondsSinceEpoch,
      }),
    );

    if (patchResponse.statusCode != 200) {
      throw Exception('Failed to join room');
    }

    return roomId;
  }

  /// Create a new game room
  Future<GameRoom> createRoom({
    int bigBlind = 100,
    int startingChips = 1000,
    bool isPrivate = false,
    String gameType = 'cash',
    int maxPlayers = 6,
  }) async {
    final userId = currentUserId;
    if (userId == null) throw Exception('Must be logged in to create a room');

    final token = await getAuthToken();
    final roomId = generateRoomId();

    final room = GameRoom(
      id: roomId,
      hostId: userId,
      players: [
        GamePlayer(
          uid: userId,
          displayName: currentUserName,
          chips: startingChips,
          lastActiveAt: DateTime.now(),
          avatarIndex: UserPreferences.avatarIndex,
        )
      ],
      bigBlind: bigBlind,
      smallBlind: bigBlind ~/ 2,
      createdAt: DateTime.now(),
      isPrivate: isPrivate,
      gameType: gameType,
      maxPlayers: maxPlayers,
    );

    final response = await http.put(
      Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'),
      headers: _jsonHeaders,
      body: jsonEncode({
        ...room.toJson(),
        'lastActivityAt': DateTime.now().millisecondsSinceEpoch,
        'defaultChips': startingChips,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to create room: ${response.body}');
    }

    return room;
  }

  /// Create a Sit & Go tournament room
  Future<GameRoom> createSitAndGoRoom({int startingChips = 10000, int bigBlind = 100}) async {
    final userId = currentUserId;
    if (userId == null) throw Exception('Must be logged in to create a room');

    final token = await getAuthToken();
    final roomId = generateRoomId();

    final room = GameRoom(
      id: roomId,
      hostId: userId,
      players: [
        GamePlayer(
          uid: userId,
          displayName: currentUserName,
          chips: startingChips,
          lastActiveAt: DateTime.now(),
          isReady: true,
          avatarIndex: UserPreferences.avatarIndex,
        )
      ],
      maxPlayers: 6,
      bigBlind: bigBlind,
      smallBlind: bigBlind ~/ 2,
      createdAt: DateTime.now(),
      gameType: 'sitandgo',
    );

    final response = await http.put(
      Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'),
      headers: _jsonHeaders,
      body: jsonEncode({
        ...room.toJson(),
        'lastActivityAt': DateTime.now().millisecondsSinceEpoch,
        'defaultChips': startingChips,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to create room: ${response.body}');
    }

    return room;
  }

  /// Join an existing room with retry logic to handle race conditions
  Future<void> joinRoom(String roomId, {int? startingChips}) async {
    final userId = currentUserId;
    if (userId == null) throw Exception('Must be logged in to join a room');

    final token = await getAuthToken();

    // Retry up to 5 times to handle race conditions where multiple players
    // try to join simultaneously and overwrite each other's updates
    const maxRetries = 5;
    for (int attempt = 0; attempt < maxRetries; attempt++) {
      final response = await http.get(Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'));

      if (response.statusCode != 200 || response.body == 'null') {
        throw Exception('Room not found');
      }

      final roomData = jsonDecode(response.body) as Map<String, dynamic>;
      final room = GameRoom.fromJson(roomData, roomId);

      if (room.isFull) throw Exception('Room is full');

      bool isJoinable;
      if (room.gameType == 'quickplay') {
        isJoinable = room.status == RoomStatus.waiting || room.status == RoomStatus.playing;
      } else {
        isJoinable = room.status == RoomStatus.waiting ||
            (room.status == RoomStatus.playing && room.phase == 'waiting_for_players');
      }
      if (!isJoinable) throw Exception('Game already in progress');

      // Check if player is already in the room
      final existingPlayerIndex = room.players.indexWhere((p) => p.uid == userId);
      if (existingPlayerIndex != -1) {
        // If room is in 'waiting' status, reset player's stale state
        if (room.status == RoomStatus.waiting) {
          final existingPlayer = room.players[existingPlayerIndex];
          final resetPlayer = existingPlayer.copyWith(
            hasFolded: false,
            hasActed: false,
            currentBet: 0,
            totalContributed: 0,
            cards: [],
            lastAction: null,
            lastActiveAt: DateTime.now(),
          );

          final updatedPlayers = List<GamePlayer>.from(room.players);
          updatedPlayers[existingPlayerIndex] = resetPlayer;

          final patchResponse = await http.patch(
            Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'),
            headers: _jsonHeaders,
            body: jsonEncode({
              'players': updatedPlayers.map((p) => p.toJson()).toList(),
              'lastActivityAt': DateTime.now().millisecondsSinceEpoch,
            }),
          );
          if (patchResponse.statusCode != 200) {
            // Silently ignore
          }
        }
        return; // Already in room, success
      }

      // Use room's default chips or first player's chips as fallback
      final defaultChips = (roomData['defaultChips'] as int?) ?? room.players.first.chips;
      final chips = startingChips ?? defaultChips;
      final isJoiningMidGame = room.status == RoomStatus.playing && room.phase != 'waiting_for_players';

      final newPlayer = GamePlayer(
        uid: userId,
        displayName: currentUserName,
        chips: chips,
        isReady: true,
        hasFolded: isJoiningMidGame,
        lastActiveAt: DateTime.now(),
        avatarIndex: UserPreferences.avatarIndex,
      );

      final updatedPlayers = [...room.players, newPlayer];

      final patchResponse = await http.patch(
        Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'),
        headers: _jsonHeaders,
        body: jsonEncode({
          'players': updatedPlayers.map((p) => p.toJson()).toList(),
          'lastActivityAt': DateTime.now().millisecondsSinceEpoch,
        }),
      );

      if (patchResponse.statusCode != 200) {
        throw Exception('Failed to join room');
      }

      // Verify the join was successful by re-reading the room
      await Future.delayed(const Duration(milliseconds: 50));
      final verifyResponse = await http.get(Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'));

      if (verifyResponse.statusCode == 200 && verifyResponse.body != 'null') {
        final verifyData = jsonDecode(verifyResponse.body) as Map<String, dynamic>;
        final verifyRoom = GameRoom.fromJson(verifyData, roomId);

        if (verifyRoom.players.any((p) => p.uid == userId)) {
          return; // Success!
        }

        // We're not in the room - our update was overwritten by another player
        await Future.delayed(Duration(milliseconds: 30 + (attempt * 50)));
        continue;
      }
    }

    throw Exception('Failed to join room after $maxRetries attempts (race condition)');
  }

  /// Leave a room
  Future<void> leaveRoom(String roomId) async {
    final userId = currentUserId;
    if (userId == null) return;

    final token = await getAuthToken();

    final response = await http.get(Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'));

    if (response.statusCode != 200 || response.body == 'null') return;

    final roomData = jsonDecode(response.body) as Map<String, dynamic>;
    final room = GameRoom.fromJson(roomData, roomId);

    // Find the leaving player
    final leavingPlayer = room.players.firstWhere(
      (p) => p.uid == userId,
      orElse: () => GamePlayer(uid: '', displayName: '', chips: 0),
    );

    // If player not found in room, nothing to do
    if (leavingPlayer.uid.isEmpty) return;

    // For quickplay/cash games, player keeps their remaining stack (saved by _saveChipsOnExit).
    // Only forfeit remaining stack for sit-and-go tournaments.
    final isSitAndGo = room.gameType == 'sitandgo';
    final forfeitedChips = isSitAndGo ? leavingPlayer.chips : 0;

    // Credit remaining chips back to player's balance
    // For cash games: credit full remaining stack
    // For sit-and-go: chips are forfeited (credit 0)
    final cashOutChips = isSitAndGo ? 0 : leavingPlayer.chips;
    if (cashOutChips > 0) {
      await CurrencyService.addChips(cashOutChips);
    }

    // Check if leaving player had the current turn
    final wasCurrentTurn = room.currentTurnPlayerId == userId;

    final updatedPlayers = room.players.where((p) => p.uid != userId).toList();

    if (updatedPlayers.isEmpty) {
      final deleteResponse = await http.delete(Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'));
      if (deleteResponse.statusCode != 200) {
        // Silently ignore
      }
    } else {
      final newHostId = room.hostId == userId ? updatedPlayers.first.uid : room.hostId;

      // CRITICAL: If game is in progress and only 1 player remains, they win!
      if (room.status == RoomStatus.playing && updatedPlayers.length == 1) {
        final winner = updatedPlayers.first;
        // Award the pot plus any forfeited chips (sit-and-go only)
        final totalWinnings = room.pot + forfeitedChips;
        final winnerWithPot = GamePlayer(
          uid: winner.uid,
          displayName: winner.displayName,
          chips: winner.chips + totalWinnings,
          cards: winner.cards,
          hasFolded: winner.hasFolded,
          hasActed: winner.hasActed,
          currentBet: winner.currentBet,
          totalContributed: winner.totalContributed,
          isReady: winner.isReady,
          lastActiveAt: winner.lastActiveAt,
          lastAction: winner.lastAction,
        );

        final patchResponse = await http.patch(
          Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'),
          headers: _jsonHeaders,
          body: jsonEncode({
            'players': [winnerWithPot.toJson()],
            'hostId': newHostId,
            'status': RoomStatus.finished,
            'phase': 'showdown',
            'pot': 0,
            'winnerId': winner.uid,
            'winningHandName': 'Opponent Left',
            'lastActivityAt': DateTime.now().millisecondsSinceEpoch,
          }),
        );
        if (patchResponse.statusCode != 200) {
          // Silently ignore
        }
        return;
      }

      // Game is in progress with 2+ players remaining
      if (room.status == RoomStatus.playing && updatedPlayers.length >= 2) {
        final newPot = room.pot + forfeitedChips;

        // Build the patch data
        final patchData = <String, dynamic>{
          'players': updatedPlayers.map((p) => p.toJson()).toList(),
          'hostId': newHostId,
          'pot': newPot,
          'lastActivityAt': DateTime.now().millisecondsSinceEpoch,
        };

        // CRITICAL: If the leaving player had the current turn, advance to next player
        if (wasCurrentTurn) {
          // Find the leaving player's old index to determine next player
          final oldIndex = room.players.indexWhere((p) => p.uid == userId);
          var nextIndex = oldIndex % updatedPlayers.length;
          int loopCount = 0;
          while ((updatedPlayers[nextIndex].hasFolded || updatedPlayers[nextIndex].chips == 0) &&
              loopCount < updatedPlayers.length) {
            nextIndex = (nextIndex + 1) % updatedPlayers.length;
            loopCount++;
          }
          patchData['currentTurnPlayerId'] = updatedPlayers[nextIndex].uid;
          patchData['turnStartTime'] = DateTime.now().millisecondsSinceEpoch;
        }

        final patchResponse = await http.patch(
          Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'),
          headers: _jsonHeaders,
          body: jsonEncode(patchData),
        );
        if (patchResponse.statusCode != 200) {
          // Silently ignore
        }
        return;
      }

      // Room is in waiting status or other - just remove player normally
      final patchResponse = await http.patch(
        Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'),
        headers: _jsonHeaders,
        body: jsonEncode({
          'players': updatedPlayers.map((p) => p.toJson()).toList(),
          'hostId': newHostId,
          'lastActivityAt': DateTime.now().millisecondsSinceEpoch,
        }),
      );
      if (patchResponse.statusCode != 200) {
        // Silently ignore
      }
    }
  }

  /// Toggle ready status
  Future<void> toggleReady(String roomId) async {
    final userId = currentUserId;
    if (userId == null) return;

    final token = await getAuthToken();

    final response = await http.get(Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'));

    if (response.statusCode != 200 || response.body == 'null') return;

    final roomData = jsonDecode(response.body) as Map<String, dynamic>;
    final room = GameRoom.fromJson(roomData, roomId);

    final myIndex = room.players.indexWhere((p) => p.uid == userId);
    if (myIndex == -1) return;

    final currentReady = room.players[myIndex].isReady;

    // Patch only our own ready status
    final patchResponse = await http.patch(
      Uri.parse('$databaseUrl/game_rooms/$roomId/players/$myIndex.json?auth=$token'),
      headers: _jsonHeaders,
      body: jsonEncode({'isReady': !currentReady}),
    );

    if (patchResponse.statusCode != 200) {
      // Silently ignore
    }
  }

  /// Update a player's chips (for buy-back/rebuy functionality)
  /// If player was removed from room, this will re-add them
  Future<void> updatePlayerChips(String roomId, String playerId, int newChips) async {
    final token = await getAuthToken();

    final response = await http.get(Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'));

    if (response.statusCode != 200 || response.body == 'null') {
      throw Exception('Failed to fetch room');
    }

    final roomData = jsonDecode(response.body) as Map<String, dynamic>;
    final room = GameRoom.fromJson(roomData, roomId);

    final playerIndex = room.players.indexWhere((p) => p.uid == playerId);

    if (playerIndex == -1) {
      // Player was removed - re-add them to the room

      final username = currentUserName;
      final avatarIndex = UserPreferences.avatarIndex;

      final newPlayer = GamePlayer(
        uid: playerId,
        displayName: username,
        chips: newChips,
        hasFolded: false,
        avatarIndex: avatarIndex,
      );

      // Add player back to the room
      final newPlayerIndex = room.players.length;
      final addResponse = await http.patch(
        Uri.parse('$databaseUrl/game_rooms/$roomId/players/$newPlayerIndex.json?auth=$token'),
        headers: _jsonHeaders,
        body: jsonEncode(newPlayer.toJson()),
      );

      if (addResponse.statusCode != 200) {
        throw Exception('Failed to re-add player to room');
      }

      return;
    }

    // Patch the player's chips
    final patchResponse = await http.patch(
      Uri.parse('$databaseUrl/game_rooms/$roomId/players/$playerIndex.json?auth=$token'),
      headers: _jsonHeaders,
      body: jsonEncode({
        'chips': newChips,
        'hasFolded': false, // Reset folded status for new hand
      }),
    );

    if (patchResponse.statusCode != 200) {
      throw Exception('Failed to update player chips');
    }
  }

  // ============================================================================
  // FETCHING & STREAMS
  // ============================================================================

  // Cache for room data to avoid unnecessary rebuilds
  final Map<String, String> _roomJsonCache = {};

  /// Listen to a specific room (polling-based with smart caching)
  /// Only emits when room data actually changes to prevent unnecessary rebuilds
  Stream<GameRoom?> watchRoom(String roomId) {
    return Stream.periodic(const Duration(milliseconds: 1000)).asyncMap((_) => _fetchRoomRaw(roomId)).where((result) {
      // Only emit if the raw JSON has changed
      final newJson = result.$1;
      final oldJson = _roomJsonCache[roomId];
      if (newJson == oldJson) {
        return false; // Skip this emission - no changes
      }
      _roomJsonCache[roomId] = newJson ?? '';
      return true;
    }).map((result) => result.$2);
  }

  /// Fetch room and return both raw JSON (for caching) and parsed room
  Future<(String?, GameRoom?)> _fetchRoomRaw(String roomId) async {
    final token = await getAuthToken();
    final response = await http
        .get(Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'))
        .timeout(const Duration(seconds: 10));

    if (response.statusCode != 200 || response.body == 'null') {
      return (null, null);
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return (response.body, GameRoom.fromJson(data, roomId));
  }

  /// Fetch a single room
  Future<GameRoom?> fetchRoom(String roomId) async {
    final token = await getAuthToken();

    final response = await http.get(Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'));

    if (response.statusCode != 200 || response.body == 'null') {
      return null;
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return GameRoom.fromJson(data, roomId);
  }

  /// Get available rooms stream
  Stream<List<GameRoom>> getAvailableRooms() {
    return Stream.periodic(const Duration(seconds: 2)).asyncMap((_) => fetchAvailableRooms('cash'));
  }

  /// Get available Sit & Go tournaments stream
  Stream<List<GameRoom>> getAvailableSitAndGoRooms() {
    return Stream.periodic(const Duration(seconds: 2)).asyncMap((_) => fetchAvailableRooms('sitandgo'));
  }

  /// Immediately fetch available cash game rooms
  Future<List<GameRoom>> fetchAvailableCashRooms() async {
    return fetchAvailableRooms('cash');
  }

  /// Immediately fetch available Sit & Go rooms
  Future<List<GameRoom>> fetchAvailableSitAndGoRoomsNow() async {
    return fetchAvailableRooms('sitandgo');
  }

  /// Leave ALL rooms the user is currently in (cleanup before joining new room)
  Future<void> leaveAllRooms() async {
    final userId = currentUserId;
    if (userId == null) return;

    final token = await getAuthToken();

    final response = await http.get(
      Uri.parse('$databaseUrl/game_rooms.json?auth=$token'),
    );

    if (response.statusCode != 200 || response.body == 'null') return;

    final data = jsonDecode(response.body) as Map<String, dynamic>;

    for (final entry in data.entries) {
      final roomId = entry.key;
      final roomData = Map<String, dynamic>.from(entry.value as Map);
      final room = GameRoom.fromJson(roomData, roomId);

      // Check if user is in this room
      if (room.players.any((p) => p.uid == userId)) {
        try {
          await leaveRoom(roomId);
        } catch (e) {
          // Silently ignore
        }
      }
    }
  }

  Future<List<GameRoom>> fetchAvailableRooms(String gameType) async {
    final token = await getAuthToken();
    final userId = currentUserId;

    // Fetch all rooms and filter client-side (more reliable than server-side filtering)
    final response = await http.get(
      Uri.parse('$databaseUrl/game_rooms.json?auth=$token'),
    );

    if (response.statusCode != 200 || response.body == 'null') {
      return [];
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final allRooms =
        data.entries.map((e) => GameRoom.fromJson(Map<String, dynamic>.from(e.value as Map), e.key)).toList();

    final filteredRooms = allRooms.where(
      (room) {
        // Sit & Go only allows joining waiting rooms
        // Cash/quickplay allows joining playing rooms too
        bool isJoinable;
        if (gameType == 'sitandgo') {
          isJoinable = room.status == RoomStatus.waiting;
        } else {
          isJoinable = room.status == RoomStatus.waiting || room.status == RoomStatus.playing;
        }
        return isJoinable &&
            !room.isFull &&
            room.gameType == gameType &&
            !room.isPrivate &&
            !room.players.any((p) => p.uid == userId);
      },
    ).toList();

    return filteredRooms;
  }

  /// Fetch joinable rooms by blind level
  /// Note: Call cleanupStaleRooms() separately if needed, not on every fetch
  Future<List<GameRoom>> fetchJoinableRoomsByBlind(int bigBlind, {String gameType = 'cash', int? maxPlayers}) async {
    // Note: Stale room cleanup now happens periodically, not on every fetch
    final token = await getAuthToken();
    final userId = currentUserId;

    final response = await http.get(
      Uri.parse('$databaseUrl/game_rooms.json?auth=$token'),
    );

    if (response.statusCode != 200 || response.body == 'null') {
      return [];
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final allRooms =
        data.entries.map((e) => GameRoom.fromJson(Map<String, dynamic>.from(e.value as Map), e.key)).toList();

    final joinableRooms = allRooms.where((room) {
      final isCorrectBlind = room.bigBlind == bigBlind;
      final isCorrectGameType = room.gameType == gameType;
      final isNotFull = !room.isFull;
      final isNotPrivate = !room.isPrivate;
      final userNotInRoom = !room.players.any((p) => p.uid == userId);

      bool isJoinable;
      if (gameType.startsWith('sitandgo')) {
        isJoinable = room.status == RoomStatus.waiting;
      } else {
        isJoinable = room.status == RoomStatus.waiting || room.status == RoomStatus.playing;
      }

      bool hasSpace;
      if (gameType.startsWith('sitandgo')) {
        hasSpace = room.players.length < (maxPlayers ?? room.maxPlayers);
      } else {
        hasSpace = room.players.length < 6;
      }

      return isCorrectBlind &&
          isCorrectGameType &&
          isNotFull &&
          isNotPrivate &&
          userNotInRoom &&
          isJoinable &&
          hasSpace;
    }).toList();

    // Sort by fullest first, then oldest
    joinableRooms.sort((a, b) {
      final playerCompare = b.players.length.compareTo(a.players.length);
      if (playerCompare != 0) return playerCompare;
      return a.createdAt.compareTo(b.createdAt);
    });

    return joinableRooms;
  }

  /// Check if all rooms for a given blind/gameType are full
  Future<bool> areAllRoomsFull(int bigBlind, String gameType) async {
    final token = await getAuthToken();
    final response = await http.get(
      Uri.parse('$databaseUrl/game_rooms.json?auth=$token'),
    );

    if (response.statusCode != 200 || response.body == 'null') {
      return true;
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final allRooms =
        data.entries.map((e) => GameRoom.fromJson(Map<String, dynamic>.from(e.value as Map), e.key)).toList();

    final matchingRooms = allRooms.where((room) {
      return room.bigBlind == bigBlind &&
          room.gameType == gameType &&
          !room.isPrivate &&
          (room.status == RoomStatus.waiting || room.status == RoomStatus.playing);
    }).toList();

    if (matchingRooms.isEmpty) return true;
    return matchingRooms.every((room) => room.players.length >= 6);
  }

  // ============================================================================
  // HEARTBEAT & CLEANUP
  // ============================================================================

  /// Send heartbeat to keep player active in room - verifies uid before patching
  Future<void> sendHeartbeat(String roomId) async {
    final userId = currentUserId;
    if (userId == null) return;

    final token = await getAuthToken();

    final response = await http.get(Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'));
    if (response.statusCode != 200 || response.body == 'null') return;

    final roomData = jsonDecode(response.body) as Map<String, dynamic>;
    final room = GameRoom.fromJson(roomData, roomId);

    final myIndex = room.players.indexWhere((p) => p.uid == userId);
    if (myIndex == -1) return;

    // Verify the player at this index is actually us before patching
    if (room.players[myIndex].uid != userId) {
      // Index mismatch - array likely changed, skip this heartbeat
      return;
    }

    await http.patch(
      Uri.parse('$databaseUrl/game_rooms/$roomId/players/$myIndex.json?auth=$token'),
      headers: _jsonHeaders,
      body: jsonEncode({'lastActiveAt': DateTime.now().toIso8601String()}),
    );

    // Also update room-level activity timestamp
    await http.patch(
      Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'),
      headers: _jsonHeaders,
      body: jsonEncode({'lastActivityAt': DateTime.now().millisecondsSinceEpoch}),
    );
  }

  /// Remove inactive players from a room
  Future<void> removeInactivePlayers(String roomId) async {
    final userId = currentUserId;
    final token = await getAuthToken();

    final response = await http.get(Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'));
    if (response.statusCode != 200 || response.body == 'null') return;

    final roomData = jsonDecode(response.body) as Map<String, dynamic>;
    final room = GameRoom.fromJson(roomData, roomId);

    // Allow any player to trigger cleanup (not just host)
    // This ensures inactive players are removed even if host disconnects
    if (!room.players.any((p) => p.uid == userId)) return;
    // Allow removal from both waiting and playing rooms
    if (room.status == RoomStatus.finished) return;

    final now = DateTime.now();
    // Reduced timeout to 10s for quicker disconnect detection (heartbeat is every 3s)
    const inactiveTimeoutSeconds = 10;
    final activePlayers = room.players.where((p) {
      // Bots are always considered active - they don't send heartbeats
      if (p.uid.startsWith('bot_')) {
        return true;
      }
      if (p.lastActiveAt == null) {
        return now.difference(room.createdAt).inSeconds < inactiveTimeoutSeconds;
      }
      return now.difference(p.lastActiveAt!).inSeconds < inactiveTimeoutSeconds;
    }).toList();

    if (activePlayers.length < room.players.length) {
      if (activePlayers.isEmpty) {
        final deleteResponse = await http.delete(Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'));
        if (deleteResponse.statusCode != 200) {
          // Silently ignore
        }
      } else {
        final newHostId = activePlayers.any((p) => p.uid == room.hostId) ? room.hostId : activePlayers.first.uid;

        // CRITICAL: If game is in progress and only 1 active player remains, they win!
        if (room.status == RoomStatus.playing && activePlayers.length == 1) {
          final winner = activePlayers.first;
          final winnerWithPot = GamePlayer(
            uid: winner.uid,
            displayName: winner.displayName,
            chips: winner.chips + room.pot,
            cards: winner.cards,
            hasFolded: winner.hasFolded,
            hasActed: winner.hasActed,
            currentBet: winner.currentBet,
            totalContributed: winner.totalContributed,
            isReady: winner.isReady,
            lastActiveAt: winner.lastActiveAt,
            lastAction: winner.lastAction,
          );

          final patchResponse = await http.patch(
            Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'),
            headers: _jsonHeaders,
            body: jsonEncode({
              'players': [winnerWithPot.toJson()],
              'hostId': newHostId,
              'status': RoomStatus.finished,
              'phase': 'showdown',
              'pot': 0,
              'winnerId': winner.uid,
              'winningHandName': 'Opponent Disconnected',
              'lastActivityAt': DateTime.now().millisecondsSinceEpoch,
            }),
          );
          if (patchResponse.statusCode != 200) {
            // Silently ignore
          }
          return;
        }

        // Calculate forfeited chips from removed players.
        // NOTE: Unlike voluntary leave (leaveRoom), disconnected players ALWAYS forfeit
        // their remaining stack to the pot, even in cash/quickplay games. This is intentional:
        // the disconnected player's _saveChipsOnExit never ran, so their buy-in was already
        // deducted from their local balance. If we don't add to pot, those chips vanish
        // from the economy entirely. Forfeiting to pot preserves total chip count.
        final removedPlayers = room.players.where((p) => !activePlayers.any((ap) => ap.uid == p.uid)).toList();
        final forfeitedChips = removedPlayers.fold<int>(0, (sum, p) => sum + p.chips);

        // If game is in progress, add forfeited chips to pot
        final newPot = room.status == RoomStatus.playing ? room.pot + forfeitedChips : room.pot;

        // Check if a removed player had the current turn
        final currentTurnRemoved = removedPlayers.any((p) => p.uid == room.currentTurnPlayerId);

        // Build patch data
        final patchData = <String, dynamic>{
          'players': activePlayers.map((p) => p.toJson()).toList(),
          'hostId': newHostId,
          'pot': newPot,
          'lastActivityAt': DateTime.now().millisecondsSinceEpoch,
        };

        // CRITICAL: If a removed player had the current turn, advance to next active player
        if (currentTurnRemoved && room.status == RoomStatus.playing) {
          final playersWhoCanAct = activePlayers.where((p) => !p.hasFolded && p.chips > 0).toList();
          if (playersWhoCanAct.isNotEmpty) {
            // Find the removed player's old index and map to next active player
            final oldIndex = room.players.indexWhere((p) => p.uid == room.currentTurnPlayerId);
            var nextIndex = oldIndex % activePlayers.length;
            int loopCount = 0;
            while ((activePlayers[nextIndex].hasFolded || activePlayers[nextIndex].chips == 0) &&
                loopCount < activePlayers.length) {
              nextIndex = (nextIndex + 1) % activePlayers.length;
              loopCount++;
            }
            patchData['currentTurnPlayerId'] = activePlayers[nextIndex].uid;
            patchData['turnStartTime'] = DateTime.now().millisecondsSinceEpoch;
          }
        }

        final patchResponse = await http.patch(
          Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'),
          headers: _jsonHeaders,
          body: jsonEncode(patchData),
        );
        if (patchResponse.statusCode != 200) {
          // Silently ignore
        }
      }
    }
  }

  /// Clean up stale rooms - uses lastActivityAt for accurate staleness detection
  Future<void> cleanupStaleRooms() async {
    final token = await getAuthToken();
    if (token == null) return;

    try {
      final response = await http.get(Uri.parse('$databaseUrl/game_rooms.json?auth=$token'));

      if (response.statusCode != 200 || response.body == 'null') return;

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final now = DateTime.now();

      for (final entry in data.entries) {
        final roomId = entry.key;
        final roomData = Map<String, dynamic>.from(entry.value as Map);
        final room = GameRoom.fromJson(roomData, roomId);

        // Use lastActivityAt if available, otherwise fall back to createdAt
        final lastActivityMs = roomData['lastActivityAt'] as int?;
        final lastActivity =
            lastActivityMs != null ? DateTime.fromMillisecondsSinceEpoch(lastActivityMs) : room.createdAt;

        bool shouldDelete = false;

        // Delete empty rooms
        if (room.players.isEmpty) {
          shouldDelete = true;
        }
        // Delete finished rooms older than 1 minute
        else if (room.status == RoomStatus.finished) {
          final timeSinceFinish = now.difference(lastActivity).inMinutes;
          if (timeSinceFinish >= 1) {
            shouldDelete = true;
          }
        }
        // Delete waiting rooms with no activity for 5 minutes
        else if (room.status == RoomStatus.waiting) {
          final inactiveTime = now.difference(lastActivity).inMinutes;
          if (inactiveTime >= 5) {
            shouldDelete = true;
          }
        }
        // Delete playing rooms with no activity for 30 minutes
        else if (room.status == RoomStatus.playing) {
          final inactiveTime = now.difference(lastActivity).inMinutes;
          if (inactiveTime > 30) {
            shouldDelete = true;
          }
        }

        if (shouldDelete) {
          final deleteResponse = await http.delete(Uri.parse('$databaseUrl/game_rooms/$roomId.json?auth=$token'));
          if (deleteResponse.statusCode != 200) {
            // Silently ignore
          }
        }
      }
    } catch (e) {
      // Silently ignore
    }
  }

  /// Delete ALL game rooms (for debugging/testing)
  Future<void> deleteAllRooms() async {
    final token = await getAuthToken();
    if (token == null) return;

    try {
      final deleteResponse = await http.delete(Uri.parse('$databaseUrl/game_rooms.json?auth=$token'));
      if (deleteResponse.statusCode == 200) {
        // Silently ignore
      } else {
        // Silently ignore
      }
    } catch (e) {
      // Silently ignore
    }
  }
}
