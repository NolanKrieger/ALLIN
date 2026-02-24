import 'package:flutter/material.dart';
import '../../services/user_preferences.dart';
import '../../services/user_service.dart';
import '../../utils/helpers.dart';
import '../../utils/responsive_utils.dart';

/// Shows the battle pass dialog with tier list and XP progress.
///
/// [context] - The build context.
/// [mounted] - A function returning whether the calling widget is still mounted.
/// [onStateChanged] - Callback to trigger setState in the parent.
/// [onChipsChanged] - Optional callback when chips are changed.
void showBattlePassDialog(
  BuildContext context, {
  required bool Function() mounted,
  required VoidCallback onStateChanged,
  VoidCallback? onChipsChanged,
}) {
  showDialog(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.85),
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 600),
        decoration: BoxDecoration(
          color: const Color(0xFF141414),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.06))),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFF7C3AED).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Center(child: Icon(Icons.workspace_premium, color: Color(0xFF7C3AED), size: 24)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'Pro Pass',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: UserPreferences.hasProPass
                                    ? const Color(0xFF22C55E).withValues(alpha: 0.15)
                                    : Colors.white.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                UserPreferences.hasProPass ? 'ACTIVE' : 'FREE',
                                style: TextStyle(
                                  color: UserPreferences.hasProPass
                                      ? const Color(0xFF22C55E)
                                      : Colors.white.withValues(alpha: 0.5),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Exclusive benefits & rewards',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        const Text(
                          '28',
                          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          'days left',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Icon(Icons.close, color: Colors.white.withValues(alpha: 0.4), size: 22),
                  ),
                ],
              ),
            ),

            // XP Progress
            Padding(
              padding: const EdgeInsets.all(16),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: const Color(0xFF7C3AED).withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Center(
                                child: Text('${UserPreferences.proPassTier}',
                                    style: const TextStyle(
                                        color: Color(0xFF7C3AED), fontSize: 16, fontWeight: FontWeight.w700)),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Tier ${UserPreferences.proPassTier}',
                                    style: const TextStyle(
                                        color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
                                Text(
                                    '${UserPreferences.proPassXp} / ${UserPreferences.xpForTier(UserPreferences.proPassTier)} XP',
                                    style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 11)),
                              ],
                            ),
                          ],
                        ),
                        Text(
                          '+${UserPreferences.xpForTier(UserPreferences.proPassTier) - UserPreferences.proPassXp} XP to next',
                          style: const TextStyle(color: Color(0xFF22C55E), fontSize: 11, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: UserPreferences.xpForTier(UserPreferences.proPassTier) > 0
                            ? (UserPreferences.proPassXp / UserPreferences.xpForTier(UserPreferences.proPassTier))
                                .clamp(0.0, 1.0)
                            : 0.0,
                        backgroundColor: Colors.white.withValues(alpha: 0.08),
                        valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF7C3AED)),
                        minHeight: 6,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Tier List
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                itemCount: 50,
                itemBuilder: (context, index) {
                  final tier = index + 1;
                  final currentTier = UserPreferences.proPassTier;
                  final isUnlocked = tier <= currentTier;
                  final isCurrent = tier == currentTier;

                  return _buildTierRowSimple(
                    tier: tier,
                    isUnlocked: isUnlocked,
                    isCurrent: isCurrent,
                    freeReward: getTierFreeReward(tier),
                    premiumReward: getTierPremiumReward(tier),
                  );
                },
              ),
            ),

            // Bottom Button
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.06))),
              ),
              child: GestureDetector(
                onTap: () {
                  Navigator.pop(context);
                  showPremiumPassDialog(
                    context,
                    mounted: mounted,
                    onStateChanged: onStateChanged,
                    onChipsChanged: onChipsChanged,
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD4A543),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.workspace_premium, color: Colors.white, size: 20),
                      const SizedBox(width: 10),
                      const Text(
                        'Upgrade to Pro',
                        style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(width: 10),
                      const Icon(Icons.diamond, color: Color(0xFF00D4FF), size: 16),
                      const SizedBox(width: 4),
                      const Text('400',
                          style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
                    ],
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

Widget _buildTierRowSimple({
  required int tier,
  required bool isUnlocked,
  required bool isCurrent,
  required Map<String, dynamic> freeReward,
  required Map<String, dynamic> premiumReward,
}) {
  return Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: isCurrent ? const Color(0xFF7C3AED).withValues(alpha: 0.1) : Colors.white.withValues(alpha: 0.02),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(
        color: isCurrent ? const Color(0xFF7C3AED).withValues(alpha: 0.3) : Colors.white.withValues(alpha: 0.05),
      ),
    ),
    child: Row(
      children: [
        // Tier number
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color:
                isUnlocked ? const Color(0xFF22C55E).withValues(alpha: 0.15) : Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: isUnlocked
                ? const Icon(Icons.check, color: Color(0xFF22C55E), size: 18)
                : Text(
                    '$tier',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 12),
        // Free reward
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                freeReward['icon'] is IconData
                    ? Icon(freeReward['icon'] as IconData, color: Colors.white70, size: 18)
                    : Text(freeReward['icon'].toString(), style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        freeReward['label'] as String,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        'FREE',
                        style: TextStyle(
                          color: const Color(0xFF22C55E).withValues(alpha: 0.8),
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        // Premium reward
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF7C3AED).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFF7C3AED).withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                premiumReward['icon'] is IconData
                    ? Icon(premiumReward['icon'] as IconData, color: const Color(0xFFFFD700), size: 18)
                    : Text(premiumReward['icon'].toString(), style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        premiumReward['label'] as String,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Row(
                        children: [
                          Icon(Icons.workspace_premium, color: const Color(0xFFD4A543), size: 10),
                          const SizedBox(width: 2),
                          Text(
                            'PREMIUM',
                            style: TextStyle(
                              color: const Color(0xFFD4A543).withValues(alpha: 0.9),
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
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
        ),
      ],
    ),
  );
}

// ignore: unused_element
Widget buildInteractiveTierRow({
  required BuildContext context,
  required int tier,
  required bool isUnlocked,
  required bool isCurrent,
  required bool isPremiumReward,
  required bool canClaim,
  required Map<String, dynamic> freeReward,
  required Map<String, dynamic> premiumReward,
}) {
  return Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      gradient: isCurrent
          ? LinearGradient(
              colors: [
                const Color(0xFF6366F1).withValues(alpha: 0.2),
                const Color(0xFF8B5CF6).withValues(alpha: 0.1),
              ],
            )
          : null,
      color: isCurrent ? null : Colors.white.withValues(alpha: 0.03),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(
        color: isCurrent
            ? const Color(0xFF6366F1).withValues(alpha: 0.5)
            : isPremiumReward
                ? const Color(0xFFD4AF37).withValues(alpha: 0.3)
                : Colors.white.withValues(alpha: 0.08),
        width: isCurrent ? 2 : 1,
      ),
    ),
    child: Row(
      children: [
        // Tier Badge
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: isUnlocked
                ? const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)])
                : isCurrent
                    ? const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)])
                    : null,
            color: isUnlocked || isCurrent ? null : Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: isUnlocked && !isCurrent
                ? const Icon(Icons.check, color: Colors.white, size: 20)
                : Text(
                    '$tier',
                    style: TextStyle(
                      color: isCurrent ? Colors.white : Colors.white.withValues(alpha: 0.5),
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 12),

        // Free Reward
        Expanded(
          child: GestureDetector(
            onTap: () => showRewardDetails(context, freeReward, 'Free Reward', tier, isUnlocked),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: isUnlocked
                    ? const Color(0xFF10B981).withValues(alpha: 0.1)
                    : Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isUnlocked
                      ? const Color(0xFF10B981).withValues(alpha: 0.3)
                      : Colors.white.withValues(alpha: 0.08),
                ),
              ),
              child: Row(
                children: [
                  freeReward['icon'] is IconData
                      ? Icon(freeReward['icon'] as IconData, color: Colors.white70, size: 24)
                      : Text(freeReward['icon'].toString(), style: const TextStyle(fontSize: 22)),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        getRewardTitle(freeReward),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: isUnlocked ? 0.9 : 0.5),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'FREE',
                        style: TextStyle(
                          color: const Color(0xFF10B981).withValues(alpha: isUnlocked ? 0.8 : 0.4),
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),

        // Pro Reward
        Expanded(
          child: GestureDetector(
            onTap: () => showRewardDetails(context, premiumReward, 'Pro Reward', tier, isUnlocked),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                gradient: isPremiumReward
                    ? LinearGradient(
                        colors: [
                          const Color(0xFFD4AF37).withValues(alpha: 0.2),
                          const Color(0xFFD4AF37).withValues(alpha: 0.1),
                        ],
                      )
                    : null,
                color: isPremiumReward ? null : Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isPremiumReward
                      ? const Color(0xFFD4AF37).withValues(alpha: 0.4)
                      : Colors.white.withValues(alpha: 0.08),
                ),
              ),
              child: Row(
                children: [
                  premiumReward['icon'] is IconData
                      ? Icon(premiumReward['icon'] as IconData, color: const Color(0xFFFFD700), size: 24)
                      : Text(premiumReward['icon'].toString(), style: const TextStyle(fontSize: 22)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          getRewardTitle(premiumReward),
                          style: TextStyle(
                            color: isPremiumReward
                                ? const Color(0xFFD4AF37).withValues(alpha: isUnlocked ? 1.0 : 0.6)
                                : Colors.white.withValues(alpha: isUnlocked ? 0.9 : 0.5),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Row(
                          children: [
                            const Icon(Icons.workspace_premium, color: Color(0xFFFFD700), size: 10),
                            const SizedBox(width: 2),
                            Text(
                              'PREMIUM',
                              style: TextStyle(
                                color: const Color(0xFFD4AF37).withValues(alpha: isUnlocked ? 0.8 : 0.4),
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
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
          ),
        ),
      ],
    ),
  );
}

String getRewardTitle(Map<String, dynamic> reward) {
  final label = reward['label'] as String;
  if (label.contains('K')) return '$label Chips';
  if (label == 'XP') return 'Bonus XP';
  if (label == 'Card' || label == 'Skin') return 'Card Back';
  if (label == 'Dice' || label == 'Chip') return 'Table Theme';
  if (label == 'Emote') return 'Emote Pack';
  if (label == 'Frame') return 'Avatar Frame';
  if (label == 'Trail') return 'Card Trail';
  if (label == 'Epic' || label == 'Legend') return 'Legendary Item';
  if (label == 'Rare') return 'Rare Emote';
  if (label == 'VIP') return 'VIP Badge';
  if (int.tryParse(label) != null) return '$label Gems';
  return label;
}

void showRewardDetails(BuildContext context, Map<String, dynamic> reward, String type, int tier, bool isUnlocked) {
  final title = getRewardTitle(reward);
  final isPremium = type == 'Premium Reward';

  showDialog(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: ResponsiveUtils.dialogWidth(context, maxWidth: 300),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isPremium
                ? [const Color(0xFF2A1A0A), const Color(0xFF1A1A1A)]
                : [const Color(0xFF1A2A1A), const Color(0xFF1A1A1A)],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isPremium
                ? const Color(0xFFD4AF37).withValues(alpha: 0.4)
                : const Color(0xFF10B981).withValues(alpha: 0.4),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Reward Icon
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                gradient: isPremium
                    ? const LinearGradient(colors: [Color(0xFFD4AF37), Color(0xFFB8860B)])
                    : const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)]),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: (isPremium ? const Color(0xFFD4AF37) : const Color(0xFF10B981)).withValues(alpha: 0.4),
                    blurRadius: 16,
                  ),
                ],
              ),
              child: Center(
                child: reward['icon'] is IconData
                    ? Icon(reward['icon'] as IconData, color: Colors.white, size: 42)
                    : Text(reward['icon'].toString(), style: const TextStyle(fontSize: 40)),
              ),
            ),
            const SizedBox(height: 16),

            // Type Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: (isPremium ? const Color(0xFFD4AF37) : const Color(0xFF10B981)).withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                type.toUpperCase(),
                style: TextStyle(
                  color: isPremium ? const Color(0xFFD4AF37) : const Color(0xFF10B981),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Title
            Text(
              title,
              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'Tier $tier Reward',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13),
            ),
            const SizedBox(height: 20),

            // Status
            if (isUnlocked)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.check_circle, color: Color(0xFF10B981), size: 18),
                    const SizedBox(width: 8),
                    Text(
                      isPremium ? 'Requires Premium' : 'Claimed!',
                      style: const TextStyle(color: Color(0xFF10B981), fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.lock_outline, color: Colors.white54, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      'Reach Tier $tier to unlock',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 14),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),

            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Close', style: TextStyle(color: Colors.white.withValues(alpha: 0.5))),
            ),
          ],
        ),
      ),
    ),
  );
}

void showPremiumPassDialog(
  BuildContext context, {
  required bool Function() mounted,
  required VoidCallback onStateChanged,
  VoidCallback? onChipsChanged,
}) {
  final bool alreadyHasPro = UserPreferences.hasProPass;
  final int currentGems = UserPreferences.gems;
  const int proCost = 400;
  final bool canAfford = currentGems >= proCost;

  showDialog(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85, maxWidth: 380),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFF2A1A0A),
              const Color(0xFF1A1A1A),
              const Color(0xFF1A1A1A),
            ],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFD4AF37).withValues(alpha: 0.4)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFD4AF37).withValues(alpha: 0.2),
              blurRadius: 30,
              spreadRadius: 2,
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header with crown
              Container(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFFD4AF37).withValues(alpha: 0.15),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: Column(
                  children: [
                    // Crown with glow
                    Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFD4AF37), Color(0xFFB8860B), Color(0xFFD4AF37)],
                        ),
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFD4AF37).withValues(alpha: 0.5),
                            blurRadius: 20,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: const Center(child: Icon(Icons.workspace_premium, color: Color(0xFFFFD700), size: 48)),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'ALLIN PRO',
                      style: TextStyle(
                        color: Color(0xFFD4AF37),
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Unlock the ultimate poker experience',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12),
                    ),
                  ],
                ),
              ),

              // Benefits Section
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  children: [
                    _buildPremiumBenefitCard(
                      icon: '⚡',
                      title: '2X XP BOOST',
                      description: 'Level up twice as fast on all games',
                      color: const Color(0xFF6366F1),
                    ),
                    const SizedBox(height: 10),
                    _buildPremiumBenefitCard(
                      icon: '🎴',
                      title: 'EXCLUSIVE CARD BACKS',
                      description: '5 premium animated card designs',
                      color: const Color(0xFF8B5CF6),
                    ),
                    const SizedBox(height: 10),
                    _buildPremiumBenefitCard(
                      icon: Icons.paid,
                      title: 'BONUS CHIPS',
                      description: 'Extra chips with every tier unlock',
                      color: const Color(0xFF10B981),
                    ),
                    const SizedBox(height: 10),
                    _buildPremiumBenefitCard(
                      icon: Icons.account_circle,
                      title: 'PREMIUM AVATAR FRAME',
                      description: 'Animated golden frame for your profile',
                      color: const Color(0xFFD4AF37),
                    ),
                    const SizedBox(height: 10),
                    _buildPremiumBenefitCard(
                      icon: Icons.chat_bubble,
                      title: 'EXCLUSIVE EMOTES',
                      description: '10 premium animated emotes',
                      color: const Color(0xFFEC4899),
                    ),
                    const SizedBox(height: 20),

                    // Reward Preview
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                      ),
                      child: Column(
                        children: [
                          Text(
                            'Premium Rewards Preview',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.7),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _buildMiniReward(Icons.diamond, '5K'),
                              _buildMiniReward(Icons.style, 'Epic'),
                              _buildMiniReward(Icons.theater_comedy, 'Rare'),
                              _buildMiniReward(Icons.auto_awesome, 'VIP'),
                              _buildMiniReward(Icons.emoji_events, 'Legend'),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Purchase Button - different based on pro status
                    if (alreadyHasPro)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF22C55E), Color(0xFF16A34A)],
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('✓', style: TextStyle(fontSize: 20, color: Colors.white)),
                            SizedBox(width: 8),
                            Text(
                              'Already Activated!',
                              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      )
                    else
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: canAfford
                                ? [const Color(0xFFD4AF37), const Color(0xFFB8860B)]
                                : [Colors.grey.shade700, Colors.grey.shade800],
                          ),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: canAfford
                              ? [
                                  BoxShadow(
                                    color: const Color(0xFFD4AF37).withValues(alpha: 0.4),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ]
                              : null,
                        ),
                        child: ElevatedButton(
                          onPressed: canAfford
                              ? () async {
                                  Navigator.pop(context);
                                  // Deduct gems and activate pro pass
                                  final newGems = currentGems - proCost;
                                  await UserPreferences.setGems(newGems);
                                  await UserService().setProPass(true);
                                  // Update Firestore gems
                                  await UserService().setGems(newGems);
                                  if (!mounted()) return;
                                  onStateChanged();
                                  onChipsChanged?.call();
                                  showFeedback(context, 'Pro Activated!', type: FeedbackType.success);
                                }
                              : () {
                                  Navigator.pop(context);
                                  showFeedback(context, 'Not enough gems! You need 400', type: FeedbackType.warning);
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.diamond, color: Color(0xFF00D4FF), size: 20),
                              const SizedBox(width: 8),
                              Text(
                                '400',
                                style: TextStyle(
                                  color: canAfford ? Colors.white : Colors.white.withValues(alpha: 0.5),
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '500',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: canAfford ? 0.6 : 0.3),
                                  fontSize: 14,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                              if (!canAfford) ...[
                                const SizedBox(width: 10),
                                Text(
                                  '(Need ${proCost - currentGems} more)',
                                  style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 11),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    if (!alreadyHasPro) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Limited time 20% discount!',
                        style: TextStyle(color: const Color(0xFFEF4444), fontSize: 11, fontWeight: FontWeight.w500),
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text('Maybe Later',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 13)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Widget _buildPremiumBenefitCard({
  required dynamic icon,
  required String title,
  required String description,
  required Color color,
}) {
  return Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: color.withValues(alpha: 0.2)),
    ),
    child: Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: icon is IconData
                ? Icon(icon, color: color, size: 22)
                : Text(icon.toString(), style: const TextStyle(fontSize: 20)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 11),
              ),
            ],
          ),
        ),
        Icon(Icons.check_circle, color: color, size: 18),
      ],
    ),
  );
}

Widget _buildMiniReward(dynamic icon, String label) {
  return Column(
    children: [
      Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              const Color(0xFFD4AF37).withValues(alpha: 0.3),
              const Color(0xFFD4AF37).withValues(alpha: 0.1),
            ],
          ),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFD4AF37).withValues(alpha: 0.3)),
        ),
        child: Center(
          child: icon is IconData
              ? Icon(icon, color: const Color(0xFFFFD700), size: 18)
              : Text(icon.toString(), style: const TextStyle(fontSize: 16)),
        ),
      ),
      const SizedBox(height: 4),
      Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 10)),
    ],
  );
}

// ignore: unused_element
Widget buildBattlePassTier({
  required int tier,
  required bool isUnlocked,
  required bool isCurrent,
  required bool isPremiumReward,
  required Map<String, dynamic> freeReward,
  required Map<String, dynamic> premiumReward,
}) {
  return Container(
    width: 72,
    decoration: BoxDecoration(
      gradient: isCurrent
          ? LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFF6366F1).withValues(alpha: 0.3),
                const Color(0xFF6366F1).withValues(alpha: 0.1),
              ],
            )
          : null,
      color: isCurrent ? null : Colors.white.withValues(alpha: 0.03),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: isCurrent
            ? const Color(0xFF6366F1).withValues(alpha: 0.5)
            : isPremiumReward
                ? const Color(0xFFD4AF37).withValues(alpha: 0.3)
                : Colors.white.withValues(alpha: 0.08),
        width: isCurrent ? 2 : 1,
      ),
    ),
    child: Column(
      children: [
        // Tier number header
        Container(
          padding: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: isUnlocked
                ? const Color(0xFF10B981).withValues(alpha: 0.2)
                : isCurrent
                    ? const Color(0xFF6366F1).withValues(alpha: 0.2)
                    : Colors.white.withValues(alpha: 0.05),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(11),
              topRight: Radius.circular(11),
            ),
          ),
          child: Center(
            child: Text(
              '$tier',
              style: TextStyle(
                color: isUnlocked
                    ? const Color(0xFF10B981)
                    : isCurrent
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.4),
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),

        // Free reward
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Container(
              decoration: BoxDecoration(
                color: isUnlocked ? Colors.white.withValues(alpha: 0.08) : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    freeReward['icon'] is IconData
                        ? Icon(freeReward['icon'] as IconData,
                            color: isUnlocked ? Colors.white70 : Colors.white.withValues(alpha: 0.3), size: 20)
                        : Text(
                            freeReward['icon'].toString(),
                            style: TextStyle(
                              fontSize: 18,
                              color: isUnlocked ? null : Colors.white.withValues(alpha: 0.3),
                            ),
                          ),
                    const SizedBox(height: 2),
                    Text(
                      freeReward['label'] as String,
                      style: TextStyle(
                        color: isUnlocked ? Colors.white.withValues(alpha: 0.7) : Colors.white.withValues(alpha: 0.3),
                        fontSize: 10,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Divider
        Container(
          height: 1,
          color: Colors.white.withValues(alpha: 0.08),
        ),

        // Premium reward
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Container(
              decoration: BoxDecoration(
                gradient: isPremiumReward
                    ? LinearGradient(
                        colors: [
                          const Color(0xFFD4AF37).withValues(alpha: 0.15),
                          const Color(0xFFD4AF37).withValues(alpha: 0.05),
                        ],
                      )
                    : null,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Stack(
                children: [
                  Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        premiumReward['icon'] is IconData
                            ? Icon(premiumReward['icon'] as IconData,
                                color: isUnlocked ? const Color(0xFFFFD700) : Colors.white.withValues(alpha: 0.3),
                                size: 20)
                            : Text(
                                premiumReward['icon'].toString(),
                                style: TextStyle(
                                  fontSize: 18,
                                  color: isUnlocked ? null : Colors.white.withValues(alpha: 0.3),
                                ),
                              ),
                        const SizedBox(height: 2),
                        Text(
                          premiumReward['label'] as String,
                          style: TextStyle(
                            color: isPremiumReward
                                ? const Color(0xFFD4AF37).withValues(alpha: isUnlocked ? 0.9 : 0.5)
                                : Colors.white.withValues(alpha: isUnlocked ? 0.7 : 0.3),
                            fontSize: 10,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (!isUnlocked)
                    Positioned(
                      top: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD4AF37).withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: const Icon(Icons.workspace_premium, color: Color(0xFFFFD700), size: 10),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

Map<String, dynamic> getTierFreeReward(int tier) {
  final rewards = [
    {'icon': Icons.paid, 'label': '500'},
    {'icon': Icons.auto_awesome, 'label': 'XP'},
    {'icon': Icons.paid, 'label': '1K'},
    {'icon': Icons.casino, 'label': 'Dice'},
    {'icon': Icons.paid, 'label': '2K'},
    {'icon': Icons.auto_awesome, 'label': 'XP'},
    {'icon': Icons.style, 'label': 'Card'},
    {'icon': Icons.paid, 'label': '3K'},
    {'icon': Icons.circle, 'label': 'Chip'},
    {'icon': Icons.paid, 'label': '5K'},
  ];
  return rewards[(tier - 1) % rewards.length];
}

Map<String, dynamic> getTierPremiumReward(int tier) {
  final rewards = [
    {'icon': Icons.diamond, 'label': '50'},
    {'icon': Icons.style, 'label': 'Skin'},
    {'icon': Icons.diamond, 'label': '100'},
    {'icon': Icons.theater_comedy, 'label': 'Emote'},
    {'icon': Icons.workspace_premium, 'label': 'Epic'},
    {'icon': Icons.diamond, 'label': '150'},
    {'icon': Icons.filter_frames, 'label': 'Frame'},
    {'icon': Icons.diamond, 'label': '200'},
    {'icon': Icons.stars, 'label': 'Trail'},
    {'icon': Icons.emoji_events, 'label': 'Legend'},
  ];
  return rewards[(tier - 1) % rewards.length];
}
