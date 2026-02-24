/// Game invite model
class GameInvite {
  final String id;
  final String fromUserId;
  final String fromUsername;
  final String roomCode;
  final String gameType;
  final String stakeName;
  final DateTime createdAt;
  final DateTime expiresAt;
  final GameInviteStatus status;

  GameInvite({
    required this.id,
    required this.fromUserId,
    required this.fromUsername,
    required this.roomCode,
    required this.gameType,
    required this.stakeName,
    required this.createdAt,
    required this.expiresAt,
    this.status = GameInviteStatus.pending,
  });

  factory GameInvite.fromJson(Map<String, dynamic> json) {
    return GameInvite(
      id: json['id'] as String,
      fromUserId: json['fromUserId'] as String,
      fromUsername: json['fromUsername'] as String,
      roomCode: json['roomCode'] as String,
      gameType: json['gameType'] as String,
      stakeName: json['stakeName'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      expiresAt: DateTime.parse(json['expiresAt'] as String),
      status: GameInviteStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => GameInviteStatus.pending,
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'fromUserId': fromUserId,
      'fromUsername': fromUsername,
      'roomCode': roomCode,
      'gameType': gameType,
      'stakeName': stakeName,
      'createdAt': createdAt.toIso8601String(),
      'expiresAt': expiresAt.toIso8601String(),
      'status': status.name,
    };
  }

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

enum GameInviteStatus {
  pending,
  accepted,
  declined,
  expired,
}
