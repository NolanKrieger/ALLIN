import 'package:flutter/material.dart';
import '../../models/team.dart';
import '../../services/team_service.dart';
import '../common/animated_buttons.dart';

class TeamChatDropdown extends StatelessWidget {
  final Team team;
  final TeamService teamService;
  final TextEditingController chatController;

  const TeamChatDropdown({
    super.key,
    required this.team,
    required this.teamService,
    required this.chatController,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Messages area
        Stack(
          children: [
            Container(
              height: 150,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: StreamBuilder<List<TeamChatMessage>>(
                stream: teamService.watchChatMessages(team.id),
                builder: (context, snapshot) {
                  if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.chat_bubble_outline_rounded,
                              color: Colors.white.withValues(alpha: 0.15), size: 28),
                          const SizedBox(height: 6),
                          Text(
                            'No messages yet',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 12),
                          ),
                        ],
                      ),
                    );
                  }
                  final messages = snapshot.data!;
                  return ListView.builder(
                    reverse: true,
                    itemCount: messages.length > 15 ? 15 : messages.length,
                    itemBuilder: (context, index) {
                      final msg = messages[messages.length - 1 - index];
                      final isMe = msg.senderUid == teamService.currentUserId;
                      return Padding(
                        padding: EdgeInsets.only(
                          bottom: 8,
                          left: isMe ? 24 : 0,
                          right: isMe ? 0 : 24,
                        ),
                        child: Column(
                          crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                          children: [
                            Text(
                              isMe ? 'You' : msg.senderName,
                              style: TextStyle(
                                color: isMe ? const Color(0xFF00D46A) : Colors.white.withValues(alpha: 0.5),
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: isMe
                                    ? const Color(0xFF00D46A).withValues(alpha: 0.15)
                                    : Colors.white.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.only(
                                  topLeft: Radius.circular(isMe ? 12 : 4),
                                  topRight: Radius.circular(isMe ? 4 : 12),
                                  bottomLeft: const Radius.circular(12),
                                  bottomRight: const Radius.circular(12),
                                ),
                              ),
                              child: Text(
                                msg.message,
                                style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12),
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
        // Chat input
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          child: _buildChatInput(),
        ),
      ],
    );
  }

  Widget _buildChatInput() {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: chatController,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              cursorColor: const Color(0xFF00D46A),
              decoration: InputDecoration(
                hintText: 'Message your team...',
                hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 13),
                border: InputBorder.none,
                filled: false,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                isDense: true,
              ),
              onSubmitted: (text) {
                if (text.trim().isNotEmpty) {
                  final message = text.trim();
                  chatController.clear();
                  teamService.sendChatMessage(team.id, message);
                }
              },
            ),
          ),
          AnimatedSendButton(
            onTap: () {
              if (chatController.text.trim().isNotEmpty) {
                final message = chatController.text.trim();
                chatController.clear();
                teamService.sendChatMessage(team.id, message);
              }
            },
          ),
        ],
      ),
    );
  }
}
