import 'package:flutter/material.dart';
import '../../widgets/common/animated_buttons.dart';

class HomePlayModesSection extends StatelessWidget {
  final PageController playCardController;
  final int currentPlayMode;
  final bool isProUser;
  final ValueChanged<int> onPageChanged;
  final Widget Function(int index) buildPlayModeCardByIndex;

  const HomePlayModesSection({
    super.key,
    required this.playCardController,
    required this.currentPlayMode,
    required this.isProUser,
    required this.onPageChanged,
    required this.buildPlayModeCardByIndex,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      child: Column(
        children: [
          SizedBox(
            height: 140,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return PageView.builder(
                  key: ValueKey('playCards_$isProUser'),
                  controller: playCardController,
                  onPageChanged: onPageChanged,
                  itemCount: 4,
                  itemBuilder: (context, index) {
                    final isLast = index == 3;
                    return Padding(
                      padding: EdgeInsets.only(right: isLast ? 0 : 12),
                      child: buildPlayModeCardByIndex(index),
                    );
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(4, (index) {
              return AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: currentPlayMode == index ? 24 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: currentPlayMode == index ? Colors.white : Colors.white.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(4),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class PlayModeCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> gradient;
  final VoidCallback onTap;
  final bool isLocked;
  final Color? iconColor; // Optional tint for the icon (e.g. rank color)
  final Widget? trailing; // Optional widget shown in top-right instead of chevron

  const PlayModeCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.gradient,
    required this.onTap,
    this.isLocked = false,
    this.iconColor,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedTapButton(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isLocked ? [Colors.white.withValues(alpha: 0.05), Colors.white.withValues(alpha: 0.02)] : gradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          border: isLocked ? Border.all(color: Colors.white.withValues(alpha: 0.1)) : null,
        ),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Icon(
                        icon,
                        color: isLocked
                            ? Colors.white.withValues(alpha: 0.4)
                            : iconColor ?? Colors.white,
                        size: 32,
                      ),
                      if (trailing != null)
                        trailing!
                      else if (isLocked)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFD700).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'PRO',
                            style: TextStyle(
                              color: Color(0xFFFFD700),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      else
                        Icon(
                          Icons.chevron_right_rounded,
                          color: Colors.white.withValues(alpha: 0.6),
                          size: 28,
                        ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: isLocked ? Colors.white.withValues(alpha: 0.5) : Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: isLocked ? Colors.white.withValues(alpha: 0.3) : Colors.white.withValues(alpha: 0.8),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
