import 'package:flutter/material.dart';
import '../models/game_room.dart';
import '../services/friends_service.dart';
import '../services/user_preferences.dart';
import '../utils/helpers.dart';
import '../widgets/game/game_utils.dart';

// ============================================================================
// LEAVE CONFIRMATION DIALOG
// ============================================================================

/// Shows a leave confirmation dialog.
/// [room] is the current game room.
/// [onSaveChipsAndLeave] is called when the user confirms leaving.
void showLeaveConfirmation({
  required BuildContext context,
  required GameRoom room,
  required String? currentUserId,
  required Future<void> Function() onSaveChipsAndLeave,
}) {
  final isGameInProgress = room.status == 'playing';
  final myPlayer = room.players.firstWhere(
    (p) => p.uid == currentUserId,
    orElse: () => room.players.first,
  );
  final isSitAndGo = room.gameType.contains('sitandgo');
  final chipsAtStake = isSitAndGo ? myPlayer.chips : myPlayer.totalContributed;

  // Capture the navigator before showing dialog to avoid context issues
  final navigator = Navigator.of(context);

  showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: const Color(0xFF1A1A1A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Icon(
            isGameInProgress ? Icons.warning_amber : Icons.exit_to_app,
            color: isGameInProgress ? const Color(0xFFEF4444) : Colors.white,
            size: 28,
          ),
          const SizedBox(width: 12),
          const Text(
            'Leave Game?',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isGameInProgress) ...[
            Text(
              isSitAndGo ? 'You will forfeit all your chips!' : 'You will forfeit your current bet!',
              style: const TextStyle(
                color: Color(0xFFEF4444),
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.casino, color: Color(0xFFEF4444), size: 20),
                  const SizedBox(width: 8),
                  Text(
                    '${formatChips(chipsAtStake)} chips at stake',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ] else
            Text(
              'Are you sure you want to leave?',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(
            'STAY',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.7),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        TextButton(
          onPressed: () async {
            Navigator.pop(dialogContext); // Close dialog first
            await onSaveChipsAndLeave();
            navigator.pop(); // Leave screen using captured navigator
          },
          child: Text(
            isGameInProgress ? 'FORFEIT & LEAVE' : 'LEAVE',
            style: const TextStyle(
              color: Color(0xFFEF4444),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

// ============================================================================
// BUY-BACK DIALOG
// ============================================================================

/// Shows the buy-back dialog when a player busts out.
/// [onBuyBack] is called with the selected buy-in amount.
/// [onExit] is called when the player chooses to exit.
void showBuyBackDialog({
  required BuildContext context,
  required int minBuyIn,
  required int maxBuyIn,
  required VoidCallback onExit,
  required void Function(int amount) onBuyBack,
}) {
  final userBalance = UserPreferences.chips;
  final canBuyBack = userBalance >= minBuyIn;
  int selectedBuyIn = minBuyIn.clamp(minBuyIn, userBalance.clamp(minBuyIn, maxBuyIn));

  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Column(
          children: [
            Text('\u{1F480}', style: TextStyle(fontSize: 48)),
            SizedBox(height: 8),
            Text(
              'YOU BUSTED!',
              style: TextStyle(
                color: Colors.red,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // User balance display
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('\u{1F4B0}', style: TextStyle(fontSize: 24)),
                  const SizedBox(width: 8),
                  Text(
                    'Balance: ${_formatChipsLong(userBalance)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (canBuyBack) ...[
              Text(
                'Buy back in?',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 16),
              // Buy-in slider
              Text(
                _formatChipsLong(selectedBuyIn),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: const Color(0xFF00D46A),
                  inactiveTrackColor: Colors.white.withValues(alpha: 0.1),
                  thumbColor: const Color(0xFF00D46A),
                  overlayColor: const Color(0xFF00D46A).withValues(alpha: 0.2),
                ),
                child: Slider(
                  value: selectedBuyIn.toDouble(),
                  min: minBuyIn.toDouble(),
                  max: userBalance.clamp(minBuyIn, maxBuyIn).toDouble(),
                  onChanged: (value) {
                    setDialogState(() => selectedBuyIn = value.toInt());
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _formatChipsLong(minBuyIn),
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12),
                  ),
                  Text(
                    _formatChipsLong(userBalance.clamp(minBuyIn, maxBuyIn)),
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12),
                  ),
                ],
              ),
            ] else ...[
              const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 48),
              const SizedBox(height: 8),
              Text(
                'Not enough chips!\nNeed at least ${_formatChipsLong(minBuyIn)} to continue.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 14,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
        actions: [
          // Exit button
          TextButton(
            onPressed: () {
              Navigator.pop(context); // Close dialog
              onExit();
            },
            child: const Text('Exit', style: TextStyle(color: Colors.white54)),
          ),
          // Shop button (if can't afford)
          if (!canBuyBack)
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context); // Close dialog
                onExit();
                // Navigate to shop - this will be handled by home screen
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6366F1),
              ),
              child: const Text('Go to Shop', style: TextStyle(color: Colors.white)),
            ),
          // Buy back button (if can afford)
          if (canBuyBack)
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                onBuyBack(selectedBuyIn);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00D46A),
              ),
              child: const Text('Buy In', style: TextStyle(color: Colors.white)),
            ),
        ],
      ),
    ),
  );
}

// ============================================================================
// PLAYER PROFILE POPUP
// ============================================================================

/// Shows a player profile popup dialog.
void showPlayerProfile({
  required BuildContext context,
  required GamePlayer player,
}) {
  final friendsService = FriendsService();
  final isBot = player.uid.startsWith('bot_');

  showDialog(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.85),
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 320),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: const Color(0xFF0A0A0A),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.1),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Player avatar
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.1),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.2),
                  width: 2,
                ),
              ),
              child: Center(
                child: Text(
                  player.displayName.isNotEmpty ? player.displayName[0].toUpperCase() : '?',
                  style: const TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Player name
            Text(
              player.displayName,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            // Chips
            Text(
              '${formatChips(player.chips)} chips',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.6),
                fontSize: 14,
              ),
            ),
            if (isBot) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'BOT',
                  style: TextStyle(
                    color: Colors.orange,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            // Actions
            if (!isBot) ...[
              GestureDetector(
                onTap: () async {
                  Navigator.pop(context);
                  final success = await friendsService.sendFriendRequest(player.uid);
                  if (!context.mounted) return;
                  showFeedback(
                    context,
                    success ? 'Friend request sent!' : 'Failed to send request',
                    type: success ? FeedbackType.success : FeedbackType.error,
                  );
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6366F1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Center(
                    child: Text(
                      'Add Friend',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    'Close',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// ============================================================================
// WAITING FOR BUY-BACK SCREEN
// ============================================================================

/// Screen shown when one player has chips and waiting for the busted player to rebuy.
class WaitingForBuyBackScreen extends StatelessWidget {
  final GameRoom room;
  final GamePlayer lastPlayerWithChips;
  final String? currentUserId;

  const WaitingForBuyBackScreen({
    super.key,
    required this.room,
    required this.lastPlayerWithChips,
    required this.currentUserId,
  });

  @override
  Widget build(BuildContext context) {
    final isMe = lastPlayerWithChips.uid == currentUserId;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Trophy or waiting icon
                Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isMe ? const Color(0xFFFFD700) : Colors.white.withValues(alpha: 0.1),
                    boxShadow: isMe
                        ? [
                            BoxShadow(
                              color: const Color(0xFFFFD700).withValues(alpha: 0.5),
                              blurRadius: 30,
                              spreadRadius: 10,
                            ),
                          ]
                        : null,
                  ),
                  child: Icon(
                    isMe ? Icons.emoji_events : Icons.hourglass_empty,
                    size: 50,
                    color: isMe ? Colors.white : Colors.white60,
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  isMe ? 'YOU\'RE AHEAD!' : 'OPPONENT AHEAD',
                  style: TextStyle(
                    color: isMe ? const Color(0xFFFFD700) : Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Waiting for opponent to buy back in...',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 16,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 32),
                // Chip count display
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFFFD700).withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('\u{1F3B0}', style: TextStyle(fontSize: 24)),
                      const SizedBox(width: 12),
                      Text(
                        '${formatChips(lastPlayerWithChips.chips)} chips',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 48),
                // Leave table button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'LEAVE TABLE',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// PRIVATE HELPERS
// ============================================================================

// Format chips with commas for dialogs
String _formatChipsLong(int chips) {
  if (chips >= 1000000) {
    return '${(chips / 1000000).toStringAsFixed(1)}M';
  } else if (chips >= 1000) {
    return '${(chips / 1000).toStringAsFixed(0)}K';
  }
  return chips.toString();
}
