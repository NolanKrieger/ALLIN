import 'package:shared_preferences/shared_preferences.dart';

/// Service for managing in-game currencies (chips and gems)
/// This is the SINGLE source of truth for local currency state.
/// Firestore sync is handled by UserService.
class CurrencyService {
  static const String _chipsKey = 'chips';
  static const String _gemsKey = 'gems';
  static const int defaultChips = 1000;
  static const int defaultGems = 100;

  static SharedPreferences? _prefs;

  /// Initialize currency service (call after UserPreferences.init())
  static Future<void> init(SharedPreferences prefs) async {
    _prefs = prefs;
  }

  // ============ CHIPS ============

  /// Get current chip balance
  static int get chips {
    return _prefs?.getInt(_chipsKey) ?? defaultChips;
  }

  /// Set chip balance directly
  static Future<void> setChips(int amount) async {
    await _prefs?.setInt(_chipsKey, amount.clamp(0, 999999999));
  }

  /// Add chips to balance (winnings, bonuses, purchases)
  static Future<void> addChips(int amount) async {
    if (amount <= 0) return;
    final current = chips;
    await setChips(current + amount);
  }

  /// Spend chips (buy-ins, purchases)
  /// Returns true if successful, false if insufficient balance
  static Future<bool> spendChips(int amount) async {
    if (amount <= 0) return true;
    final current = chips;
    if (current < amount) return false;
    await setChips(current - amount);
    return true;
  }

  /// Check if user can afford an amount
  static bool canAfford(int amount) {
    return chips >= amount;
  }

  // ============ GEMS ============

  /// Get current gem balance
  static int get gems {
    return _prefs?.getInt(_gemsKey) ?? defaultGems;
  }

  /// Set gem balance directly
  static Future<void> setGems(int amount) async {
    await _prefs?.setInt(_gemsKey, amount.clamp(0, 999999999));
  }

  /// Add gems to balance
  static Future<void> addGems(int amount) async {
    if (amount <= 0) return;
    final current = gems;
    await setGems(current + amount);
  }

  /// Spend gems
  /// Returns true if successful, false if insufficient balance
  static Future<bool> spendGems(int amount) async {
    if (amount <= 0) return true;
    final current = gems;
    if (current < amount) return false;
    await setGems(current - amount);
    return true;
  }

  /// Check if user can afford gems
  static bool canAffordGems(int amount) {
    return gems >= amount;
  }

  // ============ FORMATTING ============

  /// Format chips with K/M/B/T/Q suffixes for display
  static String formatChips(int amount) {
    if (amount >= 1000000000000000) {
      final q = amount / 1000000000000000;
      return '${q.toStringAsFixed(q % 1 == 0 ? 0 : 1)}Q';
    }
    if (amount >= 1000000000000) {
      final t = amount / 1000000000000;
      return '${t.toStringAsFixed(t % 1 == 0 ? 0 : 1)}T';
    }
    if (amount >= 1000000000) {
      final b = amount / 1000000000;
      return '${b.toStringAsFixed(b % 1 == 0 ? 0 : 1)}B';
    }
    if (amount >= 1000000) {
      final m = amount / 1000000;
      return '${m.toStringAsFixed(m % 1 == 0 ? 0 : 1)}M';
    }
    if (amount >= 10000) {
      final k = amount / 1000;
      return '${k.toStringAsFixed(k % 1 == 0 ? 0 : 1)}k';
    }
    return amount.toString();
  }

  /// Format gems for display
  static String formatGems(int amount) {
    if (amount >= 1000) {
      return '${(amount / 1000).toStringAsFixed(1)}K';
    }
    return amount.toString();
  }

  /// Format chips with full number (no abbreviation)
  static String formatChipsFull(int amount) {
    final str = amount.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(str[i]);
    }
    return buffer.toString();
  }

  // ============ RESET ============

  /// Reset to default values (for testing or new accounts)
  static Future<void> reset() async {
    await setChips(defaultChips);
    await setGems(defaultGems);
  }
}
