import 'package:flutter/services.dart';
import 'user_preferences.dart';

/// Centralized haptic feedback service.
/// Checks user preferences before triggering vibration.
class HapticService {
  static bool get _enabled => UserPreferences.vibrationEnabled;

  /// Light impact — button taps, nav taps, tab switches
  static void light() {
    if (!_enabled) return;
    HapticFeedback.lightImpact();
  }

  /// Medium impact — game actions (call, check, raise)
  static void medium() {
    if (!_enabled) return;
    HapticFeedback.mediumImpact();
  }

  /// Heavy impact — fold, all-in, bust, win
  static void heavy() {
    if (!_enabled) return;
    HapticFeedback.heavyImpact();
  }

  /// Selection tick — wheel spins, slider changes
  static void selection() {
    if (!_enabled) return;
    HapticFeedback.selectionClick();
  }
}
