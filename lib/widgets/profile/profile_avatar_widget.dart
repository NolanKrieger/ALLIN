import 'package:flutter/material.dart';
import '../../models/avatar.dart';
import '../../services/user_preferences.dart';
import '../../utils/helpers.dart';
import '../../utils/responsive_utils.dart';

/// Shows the avatar picker dialog.
///
/// [context] - The build context.
/// [mounted] - A function returning whether the calling widget is still mounted.
/// [onAvatarSelected] - Callback when an avatar is selected, receives the avatar string.
void showAvatarPicker(
  BuildContext context, {
  required bool Function() mounted,
  required void Function(String avatar) onAvatarSelected,
}) {
  showDialog(
    context: context,
    builder: (dialogContext) => Dialog(
      backgroundColor: const Color(0xFF1A1A1A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Container(
        width: ResponsiveUtils.dialogWidth(dialogContext, maxWidth: 340),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Choose Avatar',
                  style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  icon: Icon(Icons.close, color: Colors.white.withValues(alpha: 0.5)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Select your profile avatar',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 14),
            ),
            const SizedBox(height: 20),
            // Avatar grid
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: GameAvatars.all.length,
              itemBuilder: (context, index) {
                final avatar = GameAvatars.all[index];
                final isUnlocked = GameAvatars.isUnlocked(index);
                final isSelected = UserPreferences.avatarIndex == index;

                return GestureDetector(
                  onTap: isUnlocked
                      ? () async {
                          await UserPreferences.setAvatar(index);
                          if (!mounted()) return;
                          onAvatarSelected(avatar);
                          Navigator.pop(dialogContext);
                        }
                      : () {
                          // Show unlock requirement
                          showFeedback(context, '🔒 ${GameAvatars.getUnlockRequirement(index)}', type: FeedbackType.info);
                        },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFF2196F3).withValues(alpha: 0.3)
                          : Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFF2196F3)
                            : isUnlocked
                                ? Colors.white.withValues(alpha: 0.1)
                                : Colors.white.withValues(alpha: 0.03),
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Text(
                          avatar,
                          style: TextStyle(
                            fontSize: 28,
                            color: isUnlocked ? null : Colors.grey,
                          ),
                        ),
                        // Lock overlay for locked avatars
                        if (!isUnlocked)
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Center(
                              child: Icon(Icons.lock, color: Colors.white54, size: 20),
                            ),
                          ),
                        // Checkmark for selected
                        if (isSelected)
                          Positioned(
                            top: 2,
                            right: 2,
                            child: Container(
                              width: 16,
                              height: 16,
                              decoration: const BoxDecoration(
                                color: Color(0xFF2196F3),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.check, color: Colors.white, size: 10),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            Text(
              '🔓 3 avatars unlocked • 🔒 ${GameAvatars.all.length - 3} locked',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12),
            ),
          ],
        ),
      ),
    ),
  );
}
