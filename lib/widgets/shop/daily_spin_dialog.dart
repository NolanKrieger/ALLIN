import 'package:flutter/material.dart';
import 'dart:math';
import '../../services/user_preferences.dart';
import '../../services/user_service.dart';
import 'gem_wheel_dialog.dart';

class DailySpinDialog extends StatefulWidget {
  const DailySpinDialog();

  @override
  State<DailySpinDialog> createState() => DailySpinDialogState();
}

class DailySpinDialogState extends State<DailySpinDialog> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  bool _isSpinning = false;
  bool _hasSpun = false;
  int _wonAmount = 0;

  final List<int> _prizes = [500, 1000, 2500, 5000, 1000, 10000, 500, 25000];
  final List<Color> _colors = [
    const Color(0xFF2A2A2A),
    const Color(0xFFD4AF37).withValues(alpha: 0.25),
    const Color(0xFF2A2A2A),
    const Color(0xFFD4AF37).withValues(alpha: 0.35),
    const Color(0xFF2A2A2A),
    const Color(0xFFD4AF37).withValues(alpha: 0.25),
    const Color(0xFF2A2A2A),
    const Color(0xFFD4AF37).withValues(alpha: 0.45),
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(duration: const Duration(seconds: 4), vsync: this);
    _animation = Tween<double>(begin: 0, end: 0).animate(_controller);
    // If the user already spun today, mark as already spun
    _hasSpun = !UserPreferences.canSpinToday;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _spin() {
    if (_isSpinning || _hasSpun) return;
    setState(() => _isSpinning = true);
    _controller.reset();

    final random = Random();
    final prizeIndex = random.nextInt(_prizes.length);
    final rotations = 5 + random.nextDouble() * 3;
    // Calculate angle so that segment prizeIndex lands at the TOP (where pointer is)
    // Wheel draws segment 0 at top (-pi/2), segments go clockwise
    // Transform.rotate with positive angle rotates clockwise visually
    // To land on segment N, we subtract so segment N aligns with the pointer at top
    final segmentAngle = 2 * pi / _prizes.length;
    // Subtract: rotate so segment N comes to top position
    final targetAngle = rotations * 2 * pi - (prizeIndex * segmentAngle) - (segmentAngle / 2);

    _animation = Tween<double>(
      begin: 0,
      end: targetAngle,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    _controller.forward().then((_) async {
      final wonChips = _prizes[prizeIndex];

      // Record the spin locally
      await UserPreferences.recordDailySpin();
      await UserPreferences.recordWheelSpin();

      // Use UserService as single source of truth (updates Firestore + local cache)
      try {
        await UserService().addChips(wonChips);
      } catch (_) {
        // Fallback: update locally if Firestore fails
        await UserPreferences.addChips(wonChips);
      }

      if (!mounted) return;
      setState(() {
        _isSpinning = false;
        _hasSpun = true;
        _wonAmount = wonChips;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF1A1A1A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
          maxWidth: 360,
        ),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.refresh_rounded, color: Colors.white.withValues(alpha: 0.7), size: 26),
                    const SizedBox(width: 10),
                    const Text(
                      'Daily Spin',
                      style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: 220,
                  height: 220,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 200,
                        height: 200,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white.withValues(alpha: 0.3), width: 2),
                        ),
                      ),
                      AnimatedBuilder(
                        animation: _animation,
                        builder: (context, child) => Transform.rotate(
                          angle: _animation.value,
                          child: CustomPaint(size: const Size(180, 180), painter: WheelPainter(_prizes, _colors)),
                        ),
                      ),
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1A1A1A),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                        ),
                        child: Center(
                            child: Icon(Icons.monetization_on_outlined,
                                color: Colors.white.withValues(alpha: 0.8), size: 22)),
                      ),
                      const Positioned(top: 0, child: WheelPointer()),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                if (_hasSpun)
                  Column(
                    children: [
                      Icon(Icons.check_circle_rounded, color: const Color(0xFF22C55E), size: 48),
                      const SizedBox(height: 12),
                      Text(
                        '+$_wonAmount',
                        style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'chips added',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 14),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white.withValues(alpha: 0.1),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Collect', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        ),
                      ),
                    ],
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _isSpinning ? Colors.grey : Colors.white.withValues(alpha: 0.1),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: _isSpinning ? null : _spin,
                      child: Text(
                        _isSpinning ? 'Spinning...' : 'SPIN FREE',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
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
