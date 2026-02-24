/// Friend model for the friends system
class Friend {
  final String id;
  final String username;
  final String? avatarUrl;
  final bool isOnline;
  final DateTime? lastOnline;
  final String? currentGame; // Room code if in a game
  final int rank;
  final int chips;

  Friend({
    required this.id,
    required this.username,
    this.avatarUrl,
    this.isOnline = false,
    this.lastOnline,
    this.currentGame,
    this.rank = 0,
    this.chips = 0,
  });

  factory Friend.fromJson(Map<String, dynamic> json) {
    return Friend(
      id: json['id'] as String,
      username: json['username'] as String,
      avatarUrl: json['avatarUrl'] as String?,
      isOnline: json['isOnline'] as bool? ?? false,
      lastOnline: json['lastOnline'] != null ? DateTime.parse(json['lastOnline'] as String) : null,
      currentGame: json['currentGame'] as String?,
      rank: json['rank'] as int? ?? 0,
      chips: json['chips'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'username': username,
      'avatarUrl': avatarUrl,
      'isOnline': isOnline,
      'lastOnline': lastOnline?.toIso8601String(),
      'currentGame': currentGame,
      'rank': rank,
      'chips': chips,
    };
  }
}
