import 'package:flutter/material.dart';
import '../widgets/common/animated_buttons.dart';

/// Show the raise slider dialog for practice mode games.
void showPracticeRaiseDialog({
  required BuildContext context,
  required int minRaise,
  required int maxRaise,
  required int pot,
  required int currentBet,
  required String Function(int) formatChips,
  required void Function(String action, {int? amount}) onAction,
}) {
  // If min raise is greater than max, player can only go all-in
  if (minRaise >= maxRaise) {
    onAction('allin');
    return;
  }

  int raiseAmount = minRaise;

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
              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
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
                    onChanged: (value) => setDialogState(() => raiseAmount = value.toInt()),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(formatChips(minRaise), style: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 12)),
                      Text(formatChips(maxRaise), style: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 12)),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    _QuickBetButton(
                      label: '½ Pot',
                      onTap: () => setDialogState(() {
                        raiseAmount = ((pot / 2) + currentBet).toInt().clamp(minRaise, maxRaise);
                      }),
                    ),
                    const SizedBox(width: 8),
                    _QuickBetButton(
                      label: 'Pot',
                      onTap: () => setDialogState(() {
                        raiseAmount = (pot + currentBet).clamp(minRaise, maxRaise);
                      }),
                    ),
                    const SizedBox(width: 8),
                    _QuickBetButton(
                      label: 'All In',
                      onTap: () => setDialogState(() => raiseAmount = maxRaise),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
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
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 16, fontWeight: FontWeight.w600),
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
                          onAction('raise', amount: raiseAmount);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Center(
                            child: Text('Raise', style: TextStyle(color: Color(0xFF0A0A0A), fontSize: 16, fontWeight: FontWeight.w700)),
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

class _QuickBetButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _QuickBetButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: AnimatedPressButton(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
        ),
      ),
    );
  }
}
