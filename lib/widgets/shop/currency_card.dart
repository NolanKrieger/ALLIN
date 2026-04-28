import 'package:flutter/material.dart';
import '../common/animated_buttons.dart';

// --- Currency Card ---
// Glassmorphic currency card with tap animation, matching the app's premium dark aesthetic.
class CurrencyCard extends StatelessWidget {
  final String emoji;
  final String amount;
  final String price;
  final Color color;
  final String? bonus;
  final bool isBest;
  final VoidCallback? onTap;

  const CurrencyCard({
    required this.emoji,
    required this.amount,
    required this.price,
    required this.color,
    this.bonus,
    this.isBest = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedTapButton(
      onTap: onTap ?? () {},
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isBest ? Colors.white.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.06),
          ),
        ),
        child: Column(
          children: [
            // Badge row
            if (isBest)
              _buildBadge('BEST', Colors.white.withValues(alpha: 0.1), Colors.white.withValues(alpha: 0.7))
            else if (bonus != null)
              _buildBadge(bonus!, const Color(0xFF22C55E).withValues(alpha: 0.15), const Color(0xFF22C55E))
            else
              const SizedBox(height: 18),

            const SizedBox(height: 4),
            _buildStackedEmoji(emoji, amount),
            const SizedBox(height: 6),
            Text(
              amount,
              style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            // Price button
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                price,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 11, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadge(String text, Color bgColor, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(color: textColor, fontSize: 10, fontWeight: FontWeight.w600),
      ),
    );
  }

  /// Build stacked emoji visual based on amount tier
  Widget _buildStackedEmoji(String emoji, String amount) {
    int stackCount = 1;
    final amountLower = amount.toLowerCase();
    if (amountLower.contains('m')) {
      final num = double.tryParse(amountLower.replaceAll('m', '').replaceAll(',', '')) ?? 1;
      if (num >= 100) {
        stackCount = 5;
      } else if (num >= 10) {
        stackCount = 4;
      } else if (num >= 1) {
        stackCount = 3;
      }
    } else if (amountLower.contains('k')) {
      final num = double.tryParse(amountLower.replaceAll('k', '').replaceAll(',', '')) ?? 1;
      if (num >= 10) {
        stackCount = 3;
      } else if (num >= 1) {
        stackCount = 2;
      }
    } else {
      final num = int.tryParse(amount.replaceAll(',', '')) ?? 0;
      if (num >= 1000) {
        stackCount = 3;
      } else if (num >= 500) {
        stackCount = 2;
      }
    }

    if (stackCount == 1) {
      return Text(emoji, style: const TextStyle(fontSize: 24));
    }

    return SizedBox(
      height: 30 + (stackCount - 1) * 3.0,
      width: 32 + (stackCount - 1) * 6.0,
      child: Stack(
        alignment: Alignment.center,
        children: List.generate(stackCount, (i) {
          return Positioned(
            left: i * 4.0,
            bottom: i * 2.0,
            child: Text(
              emoji,
              style: TextStyle(
                fontSize: 20,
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
