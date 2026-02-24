import 'package:flutter/material.dart';
import '../widgets/common/mobile_wrapper.dart';
import '../widgets/common/animated_buttons.dart';
import 'game_flow_logic.dart';

/// Pre-game setup screen with blind level picker, bot count, buy-in slider.
/// This is a StatefulWidget with its own local state for UI interactions.
class GameSetupWidget extends StatefulWidget {
  final int selectedBlindIndex;
  final int numberOfBots;
  final String difficulty;
  final int buyInAmount;
  final ValueChanged<int> onBlindIndexChanged;
  final ValueChanged<int> onNumberOfBotsChanged;
  final ValueChanged<String> onDifficultyChanged;
  final ValueChanged<int> onBuyInAmountChanged;
  final VoidCallback onPlay;
  final String Function(int) formatChipsLong;

  const GameSetupWidget({
    super.key,
    required this.selectedBlindIndex,
    required this.numberOfBots,
    required this.difficulty,
    required this.buyInAmount,
    required this.onBlindIndexChanged,
    required this.onNumberOfBotsChanged,
    required this.onDifficultyChanged,
    required this.onBuyInAmountChanged,
    required this.onPlay,
    required this.formatChipsLong,
  });

  @override
  State<GameSetupWidget> createState() => _GameSetupWidgetState();
}

class _GameSetupWidgetState extends State<GameSetupWidget> {
  @override
  Widget build(BuildContext context) {
    // Practice mode: all blind levels are available, no real balance needed
    final selectedLevel = GameFlowLogicMixin.blindLevels[widget.selectedBlindIndex];
    final minBuyIn = selectedLevel['minBuyIn'] as int;
    const canAfford = true;
    final bigBlind = selectedLevel['bigBlind'] as int;
    final smallBlind = bigBlind ~/ 2;
    final maxAffordableIndex = GameFlowLogicMixin.blindLevels.length - 1;

    return MobileWrapper(
      child: Scaffold(
        backgroundColor: const Color(0xFF0A0A0A),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              children: [
                const SizedBox(height: 24),
                // Top bar with back button and balance
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    AnimatedPressButton(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                      ),
                    ),
                    // Practice mode badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF22C55E).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF22C55E).withValues(alpha: 0.3)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.smart_toy_rounded, color: Color(0xFF22C55E), size: 18),
                          SizedBox(width: 8),
                          Text(
                            'Practice',
                            style: TextStyle(
                              color: Color(0xFF22C55E),
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const Spacer(flex: 2),

                // Big centered blinds display
                Text(
                  '${widget.formatChipsLong(smallBlind)}/${widget.formatChipsLong(bigBlind)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 64,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'BLINDS',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.4),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 4,
                  ),
                ),

                const SizedBox(height: 24),

                // Practice chips display (fake chips, not tied to balance)
                Text(
                  '100K',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.6),
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'PRACTICE CHIPS',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.3),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 3,
                  ),
                ),

                const SizedBox(height: 48),

                // Slider for blind level selection
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: canAfford ? Colors.white : Colors.red.withValues(alpha: 0.6),
                    inactiveTrackColor: Colors.white.withValues(alpha: 0.1),
                    thumbColor: canAfford ? Colors.white : Colors.red.withValues(alpha: 0.8),
                    overlayColor: Colors.white.withValues(alpha: 0.1),
                    trackHeight: 4,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                  ),
                  child: Slider(
                    value: widget.selectedBlindIndex.toDouble(),
                    min: 0,
                    max: (GameFlowLogicMixin.blindLevels.length - 1).toDouble(),
                    divisions: GameFlowLogicMixin.blindLevels.length - 1,
                    onChanged: (value) {
                      final newIndex = value.round();
                      // Practice mode: all levels available
                      widget.onBlindIndexChanged(newIndex);
                      widget.onBuyInAmountChanged(GameFlowLogicMixin.blindLevels[newIndex]['minBuyIn'] as int);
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
                        GameFlowLogicMixin.blindLevels.first['name'] as String,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.3),
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        GameFlowLogicMixin.blindLevels.last['name'] as String,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.3),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 32),

                // Opponents and Difficulty in a row
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      // Opponents
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              'BOTS',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.4),
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 2,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AnimatedPressButton(
                                  onTap: widget.numberOfBots > 1 ? () => widget.onNumberOfBotsChanged(widget.numberOfBots - 1) : null,
                                  child: Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Icon(Icons.remove,
                                        color: widget.numberOfBots > 1 ? Colors.white : Colors.white24, size: 18),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  '${widget.numberOfBots}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                AnimatedPressButton(
                                  onTap: widget.numberOfBots < 7 ? () => widget.onNumberOfBotsChanged(widget.numberOfBots + 1) : null,
                                  child: Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Icon(Icons.add,
                                        color: widget.numberOfBots < 7 ? Colors.white : Colors.white24, size: 18),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // Vertical divider
                      Container(
                        width: 1,
                        height: 50,
                        color: Colors.white.withValues(alpha: 0.1),
                      ),
                      // Difficulty
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              'DIFFICULTY',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.4),
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 2,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: ['Easy', 'Medium', 'Hard'].asMap().entries.map((entry) {
                                final diff = entry.value;
                                final level = entry.key + 1;
                                final isSelected = widget.difficulty == diff;
                                return AnimatedPressButton(
                                  onTap: () => widget.onDifficultyChanged(diff),
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    margin: const EdgeInsets.symmetric(horizontal: 4),
                                    decoration: BoxDecoration(
                                      color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Center(
                                      child: Text(
                                        '$level',
                                        style: TextStyle(
                                          color: isSelected ? Colors.black : Colors.white.withValues(alpha: 0.5),
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const Spacer(flex: 2),

                // Play button
                SizedBox(
                  width: double.infinity,
                  child: AnimatedPressButton(
                    onTap: canAfford ? widget.onPlay : null,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      decoration: BoxDecoration(
                        color: canAfford ? const Color(0xFF00D46A) : Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Center(
                        child: Text(
                          canAfford ? 'PLAY' : 'NOT ENOUGH CHIPS',
                          style: TextStyle(
                            color: canAfford ? Colors.white : Colors.white38,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
