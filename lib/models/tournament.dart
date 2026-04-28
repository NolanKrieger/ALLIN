/// Tournament status lifecycle (mirrors poker-server TournamentStatus enum).
class TournamentStatus {
  static const scheduled = 'scheduled';
  static const registering = 'registering';
  static const starting = 'starting';
  static const running = 'running';
  static const finished = 'finished';
  static const cancelled = 'cancelled';
}

class BlindLevel {
  final int level;
  final int smallBlind;
  final int bigBlind;
  final int durationSec;

  BlindLevel({
    required this.level,
    required this.smallBlind,
    required this.bigBlind,
    required this.durationSec,
  });

  factory BlindLevel.fromJson(Map<String, dynamic> json) => BlindLevel(
        level: (json['level'] as num?)?.toInt() ?? 0,
        smallBlind: (json['smallBlind'] as num?)?.toInt() ?? 0,
        bigBlind: (json['bigBlind'] as num?)?.toInt() ?? 0,
        durationSec: (json['durationSec'] as num?)?.toInt() ?? 300,
      );
}

class TournamentPlayer {
  final String uid;
  final String displayName;
  final int avatarIndex;
  final int registeredAt;
  final String status; // registered | playing | eliminated
  final String? currentTableId;
  final int? finishPlace;
  final int prizeAwarded;

  TournamentPlayer({
    required this.uid,
    required this.displayName,
    required this.avatarIndex,
    required this.registeredAt,
    required this.status,
    this.currentTableId,
    this.finishPlace,
    this.prizeAwarded = 0,
  });

  factory TournamentPlayer.fromJson(Map<String, dynamic> json) =>
      TournamentPlayer(
        uid: json['uid'] as String? ?? '',
        displayName: json['displayName'] as String? ?? 'Player',
        avatarIndex: (json['avatarIndex'] as num?)?.toInt() ?? 0,
        registeredAt: (json['registeredAt'] as num?)?.toInt() ?? 0,
        status: json['status'] as String? ?? 'registered',
        currentTableId: json['currentTableId'] as String?,
        finishPlace: (json['finishPlace'] as num?)?.toInt(),
        prizeAwarded: (json['prizeAwarded'] as num?)?.toInt() ?? 0,
      );
}

/// Compact summary for the lobby list
class TournamentSummary {
  final String id;
  final String name;
  final int buyIn;
  final int startingChips;
  final int maxPlayers;
  final int minPlayers;
  final int registeredCount;
  final int prizePool;
  final int scheduledStartAt;
  final String status;
  final int paidPlaces;
  final int firstPlacePrize;
  final int playersRemaining;

  TournamentSummary({
    required this.id,
    required this.name,
    required this.buyIn,
    required this.startingChips,
    required this.maxPlayers,
    required this.minPlayers,
    required this.registeredCount,
    required this.prizePool,
    required this.scheduledStartAt,
    required this.status,
    this.paidPlaces = 0,
    this.firstPlacePrize = 0,
    this.playersRemaining = 0,
  });

  factory TournamentSummary.fromJson(Map<String, dynamic> json) =>
      TournamentSummary(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? 'Tournament',
        buyIn: (json['buyIn'] as num?)?.toInt() ?? 0,
        startingChips: (json['startingChips'] as num?)?.toInt() ?? 0,
        maxPlayers: (json['maxPlayers'] as num?)?.toInt() ?? 0,
        minPlayers: (json['minPlayers'] as num?)?.toInt() ?? 0,
        registeredCount: (json['registeredCount'] as num?)?.toInt() ?? 0,
        prizePool: (json['prizePool'] as num?)?.toInt() ?? 0,
        scheduledStartAt: (json['scheduledStartAt'] as num?)?.toInt() ?? 0,
        status: json['status'] as String? ?? 'scheduled',
        paidPlaces: (json['paidPlaces'] as num?)?.toInt() ?? 0,
        firstPlacePrize: (json['firstPlacePrize'] as num?)?.toInt() ?? 0,
        playersRemaining: (json['playersRemaining'] as num?)?.toInt() ?? 0,
      );

  DateTime get scheduledStartTime =>
      DateTime.fromMillisecondsSinceEpoch(scheduledStartAt);
}

class Tournament {
  final String id;
  final String name;
  final int buyIn;
  final int startingChips;
  final int maxPlayers;
  final int minPlayers;
  final int seatsPerTable;
  final int registrationOpenAt;
  final int scheduledStartAt;
  final List<BlindLevel> blindStructure;
  final List<int> payoutPercentages;
  final String status;
  final List<TournamentPlayer> players;
  final List<String> tableIds;
  final int currentBlindLevel;
  final int? blindLevelStartedAt;
  final int? startedAt;
  final int? finishedAt;
  final int prizePool;

  Tournament({
    required this.id,
    required this.name,
    required this.buyIn,
    required this.startingChips,
    required this.maxPlayers,
    required this.minPlayers,
    required this.seatsPerTable,
    required this.registrationOpenAt,
    required this.scheduledStartAt,
    required this.blindStructure,
    required this.payoutPercentages,
    required this.status,
    required this.players,
    required this.tableIds,
    required this.currentBlindLevel,
    this.blindLevelStartedAt,
    this.startedAt,
    this.finishedAt,
    required this.prizePool,
  });

  factory Tournament.fromJson(Map<String, dynamic> json) {
    return Tournament(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Tournament',
      buyIn: (json['buyIn'] as num?)?.toInt() ?? 0,
      startingChips: (json['startingChips'] as num?)?.toInt() ?? 0,
      maxPlayers: (json['maxPlayers'] as num?)?.toInt() ?? 0,
      minPlayers: (json['minPlayers'] as num?)?.toInt() ?? 0,
      seatsPerTable: (json['seatsPerTable'] as num?)?.toInt() ?? 6,
      registrationOpenAt:
          (json['registrationOpenAt'] as num?)?.toInt() ?? 0,
      scheduledStartAt: (json['scheduledStartAt'] as num?)?.toInt() ?? 0,
      blindStructure: (json['blindStructure'] as List<dynamic>?)
              ?.map((e) =>
                  BlindLevel.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList() ??
          [],
      payoutPercentages: (json['payoutPercentages'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          const [50, 30, 20],
      status: json['status'] as String? ?? 'scheduled',
      players: (json['players'] as List<dynamic>?)
              ?.map((e) => TournamentPlayer.fromJson(
                  Map<String, dynamic>.from(e as Map)))
              .toList() ??
          [],
      tableIds: (json['tableIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      currentBlindLevel: (json['currentBlindLevel'] as num?)?.toInt() ?? 0,
      blindLevelStartedAt: (json['blindLevelStartedAt'] as num?)?.toInt(),
      startedAt: (json['startedAt'] as num?)?.toInt(),
      finishedAt: (json['finishedAt'] as num?)?.toInt(),
      prizePool: (json['prizePool'] as num?)?.toInt() ?? 0,
    );
  }

  BlindLevel? get activeBlind {
    if (blindStructure.isEmpty) return null;
    final i = currentBlindLevel.clamp(0, blindStructure.length - 1);
    return blindStructure[i];
  }

  /// Players still in the tournament (not eliminated)
  int get playersRemaining =>
      players.where((p) => p.status != 'eliminated').length;

  /// Check if a uid is in the players list (registered or playing)
  bool isRegistered(String? uid) =>
      uid != null && players.any((p) => p.uid == uid);

  TournamentPlayer? playerFor(String uid) {
    try {
      return players.firstWhere((p) => p.uid == uid);
    } catch (_) {
      return null;
    }
  }

  DateTime get scheduledStartTime =>
      DateTime.fromMillisecondsSinceEpoch(scheduledStartAt);
}

/// Result placement returned in tournament:finished broadcast
class TournamentFinishPlacement {
  final String uid;
  final String displayName;
  final int place;
  final int prizeAwarded;
  final int eloDelta;
  final int newElo;

  TournamentFinishPlacement({
    required this.uid,
    required this.displayName,
    required this.place,
    required this.prizeAwarded,
    required this.eloDelta,
    required this.newElo,
  });

  factory TournamentFinishPlacement.fromJson(Map<String, dynamic> json) =>
      TournamentFinishPlacement(
        uid: json['uid'] as String? ?? '',
        displayName: json['displayName'] as String? ?? 'Player',
        place: (json['place'] as num?)?.toInt() ?? 0,
        prizeAwarded: (json['prizeAwarded'] as num?)?.toInt() ?? 0,
        eloDelta: (json['eloDelta'] as num?)?.toInt() ?? 0,
        newElo: (json['newElo'] as num?)?.toInt() ?? 1000,
      );
}
