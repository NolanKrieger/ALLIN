import 'package:flutter/material.dart';
import '../models/game_room.dart';
import '../widgets/game/game_utils.dart';
import '../widgets/common/animated_buttons.dart';

// ============================================================================
// RAISE DIALOG
// ============================================================================

/// Shows the raise dialog with slider and quick bet buttons.
/// [onRaiseConfirmed] is called with the chosen raise amount.
void showRaiseDialog({
  required BuildContext context,
  required GameRoom room,
  required GamePlayer player,
  required Future<void> Function(int raiseAmount) onRaiseConfirmed,
}) {
  // Minimum raise is current bet + last raise amount (or big blind if first raise)
  final calculatedMinRaise = room.currentBet + (room.lastRaiseAmount > 0 ? room.lastRaiseAmount : room.bigBlind);
  final maxRaise = player.chips + player.currentBet;

  // Ensure minRaise doesn't exceed maxRaise (player might not have enough chips)
  final minRaise = calculatedMinRaise > maxRaise ? maxRaise : calculatedMinRaise;
  var raiseAmount = minRaise;

  // Don't show slider if player can only go all-in
  if (minRaise >= maxRaise) {
    // Just go all-in directly
    onRaiseConfirmed(maxRaise);
    return;
  }

  showDialog(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.8),
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Container(
            padding: const EdgeInsets.all(20),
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
                // Amount display
                Text(
                  formatChips(raiseAmount),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 48,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'RAISE TO',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.4),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 3,
                  ),
                ),
                const SizedBox(height: 32),
                // Slider
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: Colors.white,
                    inactiveTrackColor: Colors.white.withValues(alpha: 0.1),
                    thumbColor: Colors.white,
                    overlayColor: Colors.white.withValues(alpha: 0.1),
                    trackHeight: 4,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
                  ),
                  child: Slider(
                    value: raiseAmount.toDouble().clamp(minRaise.toDouble(), maxRaise.toDouble()),
                    min: minRaise.toDouble(),
                    max: maxRaise.toDouble(),
                    onChanged: (value) {
                      setDialogState(() => raiseAmount = value.toInt());
                    },
                  ),
                ),
                // Min/Max labels
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        formatChips(minRaise),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.3),
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        formatChips(maxRaise),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.3),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                // Quick bet buttons
                Row(
                  children: [
                    _buildQuickBetButton('\u00BD Pot', () {
                      setDialogState(() {
                        raiseAmount = ((room.pot / 2) + room.currentBet).toInt().clamp(minRaise, maxRaise);
                      });
                    }),
                    const SizedBox(width: 8),
                    _buildQuickBetButton('Pot', () {
                      setDialogState(() {
                        raiseAmount = (room.pot + room.currentBet).clamp(minRaise, maxRaise);
                      });
                    }),
                    const SizedBox(width: 8),
                    _buildQuickBetButton('All In', () {
                      setDialogState(() {
                        raiseAmount = maxRaise;
                      });
                    }),
                  ],
                ),
                const SizedBox(height: 24),
                // Action buttons
                Row(
                  children: [
                    Expanded(
                      child: AnimatedPressButton(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: Text(
                              'Cancel',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.6),
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AnimatedPressButton(
                        onTap: () {
                          Navigator.pop(context);
                          onRaiseConfirmed(raiseAmount);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Center(
                            child: Text(
                              'Raise',
                              style: TextStyle(
                                color: Color(0xFF0A0A0A),
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

// ============================================================================
// QUICK BET BUTTON (private helper)
// ============================================================================

Widget _buildQuickBetButton(String label, VoidCallback onTap) {
  return Expanded(
    child: AnimatedPressButton(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.1),
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    ),
  );
}
