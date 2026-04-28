import 'package:flutter/material.dart';
import '../../models/team.dart';
import '../../services/team_service.dart';
import '../../utils/helpers.dart';

/// Dialog listing team invites the current user has received.
/// Provides inline accept/decline for each.
class PendingInvitesDialog extends StatefulWidget {
  final TeamService teamService;
  final List<TeamInvite> initialInvites;
  final Future<void> Function() onChanged;

  const PendingInvitesDialog({
    super.key,
    required this.teamService,
    required this.initialInvites,
    required this.onChanged,
  });

  @override
  State<PendingInvitesDialog> createState() => _PendingInvitesDialogState();
}

class _PendingInvitesDialogState extends State<PendingInvitesDialog> {
  late final List<TeamInvite> _invites = List.of(widget.initialInvites);
  final Set<String> _busyIds = <String>{};

  Future<void> _accept(TeamInvite invite) async {
    setState(() => _busyIds.add(invite.id));
    try {
      await widget.teamService.acceptTeamInvite(invite);
      if (!mounted) return;
      setState(() {
        _invites.removeWhere((i) => i.id == invite.id);
        _busyIds.remove(invite.id);
      });
      await widget.onChanged();
      if (!mounted) return;
      showFeedback(context, 'Joined ${invite.teamName}!',
          type: FeedbackType.success);
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busyIds.remove(invite.id));
      showFeedback(context, 'Error: $e', type: FeedbackType.error);
    }
  }

  Future<void> _decline(TeamInvite invite) async {
    setState(() => _busyIds.add(invite.id));
    try {
      await widget.teamService.declineTeamInvite(invite);
      if (!mounted) return;
      setState(() {
        _invites.removeWhere((i) => i.id == invite.id);
        _busyIds.remove(invite.id);
      });
      await widget.onChanged();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busyIds.remove(invite.id));
      showFeedback(context, 'Error: $e', type: FeedbackType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.7,
          maxWidth: 420,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFF161616),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: const Color(0xFFFFD700).withValues(alpha: 0.2),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeader(),
            Flexible(
              child: _invites.isEmpty ? _buildEmpty() : _buildList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFD700).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.mail_rounded,
              color: Color(0xFFFFD700),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Team Invites',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  _invites.isEmpty
                      ? 'Nothing pending'
                      : '${_invites.length} pending ${_invites.length == 1 ? "invite" : "invites"}',
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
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
              child: Icon(
                Icons.close_rounded,
                color: Colors.white.withValues(alpha: 0.5),
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.mark_email_read_rounded,
            color: Colors.white.withValues(alpha: 0.2),
            size: 48,
          ),
          const SizedBox(height: 12),
          Text(
            'No pending invites',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList() {
    return ListView.builder(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      itemCount: _invites.length,
      itemBuilder: (context, index) => _buildInviteCard(_invites[index]),
    );
  }

  Widget _buildInviteCard(TeamInvite invite) {
    final busy = _busyIds.contains(invite.id);
    final remaining = invite.expiresAt.difference(DateTime.now());
    final expiresText = remaining.inDays > 0
        ? 'Expires in ${remaining.inDays}d'
        : remaining.inHours > 0
            ? 'Expires in ${remaining.inHours}h'
            : 'Expires soon';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFFFD700).withValues(alpha: 0.15),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    invite.teamEmblem,
                    style: const TextStyle(fontSize: 22),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      invite.teamName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'from ${invite.fromUsername}',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.55),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      expiresText,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.35),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _InviteActionButton(
                  label: 'Decline',
                  onTap: busy ? null : () => _decline(invite),
                  background: Colors.white.withValues(alpha: 0.05),
                  foreground: Colors.white.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: _InviteActionButton(
                  label: busy ? 'Joining...' : 'Accept (1K chips)',
                  onTap: busy ? null : () => _accept(invite),
                  background: const Color(0xFF00D46A),
                  foreground: Colors.black,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InviteActionButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final Color background;
  final Color foreground;
  const _InviteActionButton({
    required this.label,
    required this.onTap,
    required this.background,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: disabled ? background.withValues(alpha: 0.5) : background,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
