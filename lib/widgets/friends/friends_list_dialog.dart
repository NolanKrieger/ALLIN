import 'package:flutter/material.dart';
import '../../models/friend.dart';
import '../../services/friends_service.dart';
import '../../utils/helpers.dart';
import '../../utils/responsive_utils.dart';
import '../../widgets/common/skeleton_widgets.dart';
import 'add_friend_dialog.dart';

/// Friends List Dialog (for viewing all friends and inviting to games)
class FriendsListDialog extends StatefulWidget {
  final String? roomCode;
  final String? gameType;
  final String? stakeName;

  const FriendsListDialog({
    super.key,
    this.roomCode,
    this.gameType,
    this.stakeName,
  });

  @override
  State<FriendsListDialog> createState() => _FriendsListDialogState();
}

class _FriendsListDialogState extends State<FriendsListDialog> {
  final FriendsService _friendsService = FriendsService();
  List<Friend> _friends = [];
  bool _isLoading = true;
  final Set<String> _invitedFriends = {};

  bool get _isInviteMode => widget.roomCode != null;

  @override
  void initState() {
    super.initState();
    _loadFriends();
  }

  Future<void> _loadFriends() async {
    final friends = await _friendsService.getAllFriends();
    if (mounted) {
      setState(() {
        _friends = friends;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF1A1A1A),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      ),
      child: Container(
        width: ResponsiveUtils.dialogWidth(context, maxWidth: 380),
        constraints: const BoxConstraints(maxHeight: 500),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _isInviteMode ? 'Invite Friends' : 'Friends',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Colors.white54),
                  ),
                ],
              ),
            ),

            // Friends list
            Flexible(
              child: _isLoading
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SkeletonListTile(),
                          SkeletonListTile(),
                          SkeletonListTile(),
                          SkeletonListTile(),
                          SkeletonListTile(),
                        ],
                      ),
                    )
                  : _friends.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(40),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.people_outline, color: Colors.white.withValues(alpha: 0.3), size: 48),
                                const SizedBox(height: 12),
                                Text(
                                  'No friends yet',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.5),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                TextButton(
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                    showDialog(
                                      context: context,
                                      builder: (context) => const AddFriendDialog(),
                                    );
                                  },
                                  child: const Text(
                                    'Add Friends',
                                    style: TextStyle(color: Color(0xFFD4AF37)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                          itemCount: _friends.length,
                          itemBuilder: (context, index) {
                            final friend = _friends[index];
                            return _buildFriendItem(friend);
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFriendItem(Friend friend) {
    final isInvited = _invitedFriends.contains(friend.id);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Stack(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: Text(
                    friend.username.isNotEmpty ? friend.username[0].toUpperCase() : '?',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              if (friend.isOnline)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: const Color(0xFF4CAF50),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFF1A1A1A), width: 2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  friend.username,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
                Text(
                  friend.isOnline ? (friend.currentGame != null ? 'In Game' : 'Online') : 'Offline',
                  style: TextStyle(
                    color: friend.isOnline ? const Color(0xFF4CAF50) : Colors.white.withValues(alpha: 0.5),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (_isInviteMode) ...[
            GestureDetector(
              onTap: isInvited || !friend.isOnline
                  ? null
                  : () async {
                      setState(() => _invitedFriends.add(friend.id));
                      await _friendsService.sendGameInvite(
                        toUserId: friend.id,
                        roomCode: widget.roomCode!,
                        gameType: widget.gameType ?? 'Cash Game',
                        stakeName: widget.stakeName ?? 'Bronze',
                      );
                      if (mounted) {
                        showFeedback(context, 'Invite sent to ${friend.username}!', type: FeedbackType.success);
                      }
                    },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: isInvited
                      ? Colors.white.withValues(alpha: 0.1)
                      : friend.isOnline
                          ? const Color(0xFF4CAF50)
                          : Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isInvited ? 'Invited' : 'Invite',
                  style: TextStyle(
                    color: isInvited || !friend.isOnline ? Colors.white54 : Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ] else ...[
            if (friend.currentGame != null && friend.isOnline)
              GestureDetector(
                onTap: () {
                  Navigator.of(context).pop(friend.currentGame);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF9800),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Spectate',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert, color: Colors.white.withValues(alpha: 0.5)),
              color: const Color(0xFF2A2A2A),
              onSelected: (value) async {
                switch (value) {
                  case 'remove':
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        backgroundColor: const Color(0xFF1A1A1A),
                        title: const Text('Remove Friend', style: TextStyle(color: Colors.white)),
                        content: Text(
                          'Are you sure you want to remove ${friend.username} from your friends?',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(false),
                            child: const Text('Cancel'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(true),
                            child: const Text('Remove', style: TextStyle(color: Color(0xFFFF4444))),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await _friendsService.removeFriend(friend.id);
                      _loadFriends();
                    }
                    break;
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'remove',
                  child: Row(
                    children: [
                      Icon(Icons.person_remove, color: Color(0xFFFF4444), size: 20),
                      SizedBox(width: 8),
                      Text('Remove Friend', style: TextStyle(color: Colors.white)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
