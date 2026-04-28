import '../services/user_preferences.dart';

/// Available avatars in the game
class GameAvatars {
  /// All available avatars with their unlock status
  /// First 3 are unlocked by default, rest require unlocking
  static const List<String> all = [
    '👤', // Default - always unlocked
    '🎭', // Unlocked
    '🎩', // Unlocked
    '👑', // Locked - Premium
    '🦊', // Locked - Level 10
    '🐺', // Locked - Level 20
    '🦁', // Locked - Level 30
    '🐲', // Locked - Level 40
    '🦅', // Locked - Win 100 games
    '🤖', // Locked - Play 500 hands
    '👻', // Locked - Halloween event
    '🎅', // Locked - Holiday event
  ];

  /// Number of avatars unlocked by default
  static const int defaultUnlocked = 3;

  /// Check if an avatar is unlocked based on player progress
  static bool isUnlocked(int index) {
    if (index < defaultUnlocked) return true;
    switch (index) {
      case 3:
        return UserPreferences.hasProPass;
      case 4:
        return UserPreferences.playerLevel >= 10;
      case 5:
        return UserPreferences.playerLevel >= 20;
      case 6:
        return UserPreferences.playerLevel >= 30;
      case 7:
        return UserPreferences.playerLevel >= 40;
      case 8:
        return UserPreferences.gamesWon >= 100;
      case 9:
        return UserPreferences.handsPlayed >= 500;
      default:
        return false;
    }
  }

  /// Get unlock requirement text for locked avatars
  static String getUnlockRequirement(int index) {
    switch (index) {
      case 3:
        return 'Get Pro Pass';
      case 4:
        return 'Reach Level 10';
      case 5:
        return 'Reach Level 20';
      case 6:
        return 'Reach Level 30';
      case 7:
        return 'Reach Level 40';
      case 8:
        return 'Win 100 games';
      case 9:
        return 'Play 500 hands';
      case 10:
        return 'Halloween Event';
      case 11:
        return 'Holiday Event';
      default:
        return 'Locked';
    }
  }
}
