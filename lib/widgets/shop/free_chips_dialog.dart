import 'package:flutter/material.dart';
import '../../services/ads_service.dart';
import '../../services/user_service.dart';
import '../../services/currency_service.dart';

/// "Out of chips?" dialog that offers a rewarded ad for free chips.
/// Usage: `FreeChipsDialog.show(context)` — returns `true` if chips granted.
class FreeChipsDialog extends StatefulWidget {
  const FreeChipsDialog({super.key});

  static Future<bool> show(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => const FreeChipsDialog(),
    );
    return result ?? false;
  }

  @override
  State<FreeChipsDialog> createState() => _FreeChipsDialogState();
}

class _FreeChipsDialogState extends State<FreeChipsDialog> {
  bool _watching = false;

  Future<void> _watchAd() async {
    if (_watching) return;
    setState(() => _watching = true);

    final earned = await AdsService.instance.showRewarded();
    if (!mounted) return;

    if (earned) {
      await UserService().addChips(AdsService.rewardedChipsAmount);
      if (!mounted) return;
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '+${CurrencyService.formatChips(AdsService.rewardedChipsAmount)} chips',
          ),
          backgroundColor: const Color(0xFF22C55E),
        ),
      );
    } else {
      setState(() => _watching = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No ads available right now')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final rewardText =
        CurrencyService.formatChips(AdsService.rewardedChipsAmount);

    return Dialog(
      backgroundColor: const Color(0xFF1A1A1E),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: const Color(0xFF22C55E).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(Icons.play_circle_fill_rounded,
                  color: Color(0xFF22C55E), size: 36),
            ),
            const SizedBox(height: 16),
            const Text(
              'Need Chips?',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Watch a short video for $rewardText free chips',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.6),
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _watching ? null : _watchAd,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF22C55E),
                  disabledBackgroundColor:
                      const Color(0xFF22C55E).withValues(alpha: 0.4),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: _watching
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2),
                      )
                    : Text(
                        'Watch Ad · +$rewardText chips',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                'Not now',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
