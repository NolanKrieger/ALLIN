import 'package:flutter/material.dart';

// Currency card widget - Minimalist
class CurrencyCard extends StatelessWidget {
  final String emoji;
  final String amount;
  final String price;
  final Color color;
  final String? bonus;
  final bool isBest;

  const CurrencyCard({
    required this.emoji,
    required this.amount,
    required this.price,
    required this.color,
    this.bonus,
    this.isBest = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isBest ? Colors.white.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        children: [
          if (isBest)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                'BEST',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 10, fontWeight: FontWeight.w600),
              ),
            )
          else if (bonus != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF22C55E).withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                bonus!,
                style: const TextStyle(color: Color(0xFF22C55E), fontSize: 10, fontWeight: FontWeight.w600),
              ),
            )
          else
            const SizedBox(height: 16),
          _buildStackedEmoji(emoji, amount),
          const SizedBox(height: 4),
          Text(
            amount,
            style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              price,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 10, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  /// Build stacked emoji visual based on amount tier
  Widget _buildStackedEmoji(String emoji, String amount) {
    // Determine stack count based on amount
    int stackCount = 1;
    final amountLower = amount.toLowerCase();
    if (amountLower.contains('m')) {
      // Millions
      final num = double.tryParse(amountLower.replaceAll('m', '').replaceAll(',', '')) ?? 1;
      if (num >= 100) {
        stackCount = 5;
      } else if (num >= 10) {
        stackCount = 4;
      } else if (num >= 1) {
        stackCount = 3;
      }
    } else if (amountLower.contains('k')) {
      // Thousands
      final num = double.tryParse(amountLower.replaceAll('k', '').replaceAll(',', '')) ?? 1;
      if (num >= 10) {
        stackCount = 3;
      } else if (num >= 1) {
        stackCount = 2;
      }
    } else {
      // Plain numbers
      final num = int.tryParse(amount.replaceAll(',', '')) ?? 0;
      if (num >= 1000) {
        stackCount = 3;
      } else if (num >= 500) {
        stackCount = 2;
      }
    }

    if (stackCount == 1) {
      return Text(emoji, style: const TextStyle(fontSize: 22));
    }

    // Build stacked emojis with slight offset
    return SizedBox(
      height: 28 + (stackCount - 1) * 3.0,
      width: 30 + (stackCount - 1) * 6.0,
      child: Stack(
        alignment: Alignment.center,
        children: List.generate(stackCount, (i) {
          return Positioned(
            left: i * 4.0,
            bottom: i * 2.0,
            child: Text(
              emoji,
              style: TextStyle(
                fontSize: 18,
                shadows: [
                  Shadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    offset: const Offset(1, 1),
                    blurRadius: 2,
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}
