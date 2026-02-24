import '../utils/date_parser.dart';

/// Friend request model
class FriendRequest {
  final String id;
  final String fromUserId;
  final String fromUsername;
  final String? fromAvatarUrl;
  final String toUserId;
  final DateTime createdAt;
  final FriendRequestStatus status;

  FriendRequest({
    required this.id,
    required this.fromUserId,
    required this.fromUsername,
    this.fromAvatarUrl,
    required this.toUserId,
    required this.createdAt,
    this.status = FriendRequestStatus.pending,
  });

  factory FriendRequest.fromJson(Map<String, dynamic> json) {
    return FriendRequest(
      id: json['id'] as String,
      fromUserId: json['fromUserId'] as String,
      fromUsername: json['fromUsername'] as String,
      fromAvatarUrl: json['fromAvatarUrl'] as String?,
      toUserId: json['toUserId'] as String,
      createdAt: parseFirestoreDateTime(json['createdAt']),
      status: FriendRequestStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => FriendRequestStatus.pending,
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'fromUserId': fromUserId,
      'fromUsername': fromUsername,
      'fromAvatarUrl': fromAvatarUrl,
      'toUserId': toUserId,
      'createdAt': createdAt.toIso8601String(),
      'status': status.name,
    };
  }
}

enum FriendRequestStatus {
  pending,
  accepted,
  declined,
}
