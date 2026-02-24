import 'package:flutter/material.dart';
import '../../models/friend.dart';
import '../../models/team.dart';
import '../../services/friends_service.dart';
import '../../services/team_service.dart';
import '../../utils/helpers.dart';

void showInviteFriendsPopup({
  required BuildContext context,
  required Team team,
  required TeamService teamService,
  required FriendsService friendsService,
}) {
  showDialog(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.8),
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.6,
          maxWidth: 400,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1A1A),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF00D46A).withValues(alpha: 0.2)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 0),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00D46A).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.person_add_rounded, color: Color(0xFF00D46A), size: 20),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Invite Friends',
                          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Select friends to invite to your team',
                          style: TextStyle(color: Colors.white54, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(Icons.close_rounded, color: Colors.white.withValues(alpha: 0.5), size: 20),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Friends list
            Flexible(
              child: FutureBuilder<List<Friend>>(
                future: friendsService.getAllFriends(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(40),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.people_outline_rounded, color: Colors.white.withValues(alpha: 0.2), size: 48),
                          const SizedBox(height: 12),
                          Text(
                            'No friends to invite',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 14),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Add friends first!',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 12),
                          ),
                        ],
                      ),
                    );
                  }
                  final friends = snapshot.data!;
                  // Filter out friends already in the team
                  final availableFriends = friends.where((f) => !team.isMember(f.id)).toList();

                  if (availableFriends.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(40),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_circle_outline_rounded,
                              color: Colors.white.withValues(alpha: 0.2), size: 48),
                          const SizedBox(height: 12),
                          Text(
                            'All friends are in your team!',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 14),
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    itemCount: availableFriends.length,
                    itemBuilder: (context, index) {
                      final friend = availableFriends[index];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            // Avatar
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: const Color(0xFF2A2A2A),
                                borderRadius: BorderRadius.circular(22),
                              ),
                              child: Center(
                                child: Text(
                                  friend.username.isNotEmpty ? friend.username[0].toUpperCase() : '?',
                                  style:
                                      const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            // Info
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    friend.username,
                                    style:
                                        const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500),
                                  ),
                                  Row(
                                    children: [
                                      Container(
                                        width: 6,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          color: friend.isOnline ? const Color(0xFF00D46A) : Colors.grey,
                                          borderRadius: BorderRadius.circular(3),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        friend.isOnline ? 'Online' : 'Offline',
                                        style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            // Invite button
                            GestureDetector(
                              onTap: () async {
                                try {
                                  await teamService.sendTeamInvite(team.id, friend.id);
                                  if (context.mounted) {
                                    showFeedback(context, 'Invite sent to ${friend.username}!', type: FeedbackType.success);
                                  }
                                } catch (e) {
                                  if (context.mounted) {
                                    showFeedback(context, 'Error: $e', type: FeedbackType.error);
                                  }
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF00D46A),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'Invite',
                                  style: TextStyle(color: Colors.black, fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
