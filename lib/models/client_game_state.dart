import 'game_room.dart';

/// Client-visible player state from the server (cards hidden for opponents).
class ClientPlayer {
  final String uid;
  final String displayName;
  final int chips;
  final int cardCount; // Number of cards (hidden)
  final bool hasFolded;
  final int currentBet;
  final int totalContributed;
  final bool isReady;
  final bool hasActed;
  final String? lastAction;
  final int avatarIndex;

  ClientPlayer({
    required this.uid,
    required this.displayName,
    required this.chips,
    this.cardCount = 0,
    this.hasFolded = false,
    this.currentBet = 0,
    this.totalContributed = 0,
    this.isReady = false,
    this.hasActed = false,
    this.lastAction,
    this.avatarIndex = 0,
  });

  factory ClientPlayer.fromJson(Map<String, dynamic> json) {
    return ClientPlayer(
      uid: json['uid'] as String? ?? '',
      displayName: json['displayName'] as String? ?? 'Player',
      chips: json['chips'] as int? ?? 0,
      cardCount: json['cardCount'] as int? ?? 0,
      hasFolded: json['hasFolded'] as bool? ?? false,
      currentBet: json['currentBet'] as int? ?? 0,
      totalContributed: json['totalContributed'] as int? ?? 0,
      isReady: json['isReady'] as bool? ?? false,
      hasActed: json['hasActed'] as bool? ?? false,
      lastAction: json['lastAction'] as String?,
      avatarIndex: json['avatarIndex'] as int? ?? 0,
    );
  }

  /// Convert to legacy GamePlayer for widget compatibility.
  /// Cards will be injected separately from the `game:your_cards` event.
  GamePlayer toLegacyPlayer({List<PlayingCard>? cards}) {
    return GamePlayer(
      uid: uid,
      displayName: displayName,
      chips: chips,
      cards: cards ?? [],
      hasFolded: hasFolded,
      currentBet: currentBet,
      totalContributed: totalContributed,
      isReady: isReady,
      hasActed: hasActed,
      lastAction: lastAction,
      avatarIndex: avatarIndex,
    );
  }
}

/// State received from the server (filtered - no deck, no opponent cards).
class ClientGameState {
  final String id;
  final String hostId;
  final List<ClientPlayer> players;
  final int maxPlayers;
  final int bigBlind;
  final int smallBlind;
  final String status;
  final String phase;
  final int pot;
  final int currentBet;
  final String? currentTurnPlayerId;
  final int dealerIndex;
  final List<PlayingCard> communityCards;
  final int createdAt;
  final String? winnerId;
  final List<String> winnerIds;
  final String? winningHandName;
  final String gameType;
  final int lastRaiseAmount;
  final bool isPrivate;
  final bool bbHasOption;
  final int? turnStartTime;
  final int turnTimeLimit;
  final bool isAllInRunout;
  final int defaultChips;
  final String? tournamentId;

  ClientGameState({
    required this.id,
    required this.hostId,
    required this.players,
    this.maxPlayers = 6,
    this.bigBlind = 100,
    this.smallBlind = 50,
    this.status = 'waiting',
    this.phase = 'preflop',
    this.pot = 0,
    this.currentBet = 0,
    this.currentTurnPlayerId,
    this.dealerIndex = 0,
    this.communityCards = const [],
    this.createdAt = 0,
    this.winnerId,
    this.winnerIds = const [],
    this.winningHandName,
    this.gameType = 'cash',
    this.lastRaiseAmount = 0,
    this.isPrivate = false,
    this.bbHasOption = true,
    this.turnStartTime,
    this.turnTimeLimit = 10,
    this.isAllInRunout = false,
    this.defaultChips = 1000,
    this.tournamentId,
  });

  factory ClientGameState.fromJson(Map<String, dynamic> json) {
    return ClientGameState(
      id: json['id'] as String? ?? '',
      hostId: json['hostId'] as String? ?? '',
      players: (json['players'] as List<dynamic>?)
              ?.map((p) => ClientPlayer.fromJson(Map<String, dynamic>.from(p as Map)))
              .toList() ??
          [],
      maxPlayers: json['maxPlayers'] as int? ?? 6,
      bigBlind: json['bigBlind'] as int? ?? 100,
      smallBlind: json['smallBlind'] as int? ?? 50,
      status: json['status'] as String? ?? 'waiting',
      phase: json['phase'] as String? ?? 'preflop',
      pot: json['pot'] as int? ?? 0,
      currentBet: json['currentBet'] as int? ?? 0,
      currentTurnPlayerId: json['currentTurnPlayerId'] as String?,
      dealerIndex: json['dealerIndex'] as int? ?? 0,
      communityCards: (json['communityCards'] as List<dynamic>?)
              ?.map((c) => PlayingCard.fromJson(Map<String, dynamic>.from(c as Map)))
              .toList() ??
          [],
      createdAt: json['createdAt'] as int? ?? 0,
      winnerId: json['winnerId'] as String?,
      winnerIds: (json['winnerIds'] as List<dynamic>?)?.cast<String>() ?? [],
      winningHandName: json['winningHandName'] as String?,
      gameType: json['gameType'] as String? ?? 'cash',
      lastRaiseAmount: json['lastRaiseAmount'] as int? ?? 0,
      isPrivate: json['isPrivate'] as bool? ?? false,
      bbHasOption: json['bbHasOption'] as bool? ?? true,
      turnStartTime: json['turnStartTime'] as int?,
      turnTimeLimit: json['turnTimeLimit'] as int? ?? 10,
      isAllInRunout: json['isAllInRunout'] as bool? ?? false,
      defaultChips: json['defaultChips'] as int? ?? 1000,
      tournamentId: json['tournamentId'] as String?,
    );
  }

  /// Convert to legacy GameRoom model for widget compatibility.
  /// [myCards] - Your private hole cards (from `game:your_cards` event).
  /// [showdownCards] - All players' cards revealed at showdown.
  /// [myUid] - Your user ID to inject cards for the correct player.
  GameRoom toLegacyGameRoom({
    String? myUid,
    List<PlayingCard>? myCards,
    Map<String, List<PlayingCard>>? showdownCards,
  }) {
    final legacyPlayers = players.map((cp) {
      List<PlayingCard>? cards;

      // At showdown, inject revealed cards
      if (showdownCards != null && showdownCards.containsKey(cp.uid)) {
        cards = showdownCards[cp.uid];
      }
      // Inject your own cards
      else if (myUid != null && cp.uid == myUid && myCards != null) {
        cards = myCards;
      }

      return cp.toLegacyPlayer(cards: cards);
    }).toList();

    return GameRoom(
      id: id,
      hostId: hostId,
      players: legacyPlayers,
      maxPlayers: maxPlayers,
      bigBlind: bigBlind,
      smallBlind: smallBlind,
      status: status,
      phase: phase,
      pot: pot,
      currentBet: currentBet,
      currentTurnPlayerId: currentTurnPlayerId,
      dealerIndex: dealerIndex,
      communityCards: communityCards,
      deck: const [], // Never sent from server
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdAt),
      winnerId: winnerId,
      gameType: gameType,
      lastRaiseAmount: lastRaiseAmount,
      isPrivate: isPrivate,
      bbHasOption: bbHasOption,
      winningHandName: winningHandName,
      turnStartTime: turnStartTime,
      turnTimeLimit: turnTimeLimit,
      tournamentId: tournamentId,
    );
  }
}
