import '../services/currency_service.dart';
import '../services/hand_evaluator.dart';

/// Format chips with K/M/B/T/Q suffixes for display.
/// Single source of truth - delegates to CurrencyService.
String formatChips(int amount) => CurrencyService.formatChips(amount);

/// Format chips with full comma-separated number (no abbreviation).
String formatChipsFull(int amount) => CurrencyService.formatChipsFull(amount);

/// Format gems for display.
String formatGems(int amount) => CurrencyService.formatGems(amount);

/// Format chips with K/M suffix (long form, e.g. "5K", "1.5M").
/// Used by practice game buy-in dialogs and cash-out screens.
String formatChipsLong(int chips) {
  if (chips >= 1000000) {
    return '${(chips / 1000000).toStringAsFixed(1)}M';
  } else if (chips >= 1000) {
    final k = chips / 1000;
    if (k == k.roundToDouble()) {
      return '${k.toInt()}K';
    }
    return '${k.toStringAsFixed(1)}K';
  }
  return chips.toString();
}

/// Format chips short form (always one decimal, e.g. "1.5M", "5.0K").
String formatChipsShort(int chips) {
  if (chips >= 1000000) {
    return '${(chips / 1000000).toStringAsFixed(1)}M';
  } else if (chips >= 1000) {
    return '${(chips / 1000).toStringAsFixed(1)}K';
  }
  return chips.toString();
}

/// Get short hand name for display (e.g. "Royal Flush", "Trips").
String getShortHandName(HandRank rank) {
  switch (rank) {
    case HandRank.royalFlush:
      return 'Royal Flush';
    case HandRank.straightFlush:
      return 'Str. Flush';
    case HandRank.fourOfAKind:
      return 'Quads';
    case HandRank.fullHouse:
      return 'Full House';
    case HandRank.flush:
      return 'Flush';
    case HandRank.straight:
      return 'Straight';
    case HandRank.threeOfAKind:
      return 'Trips';
    case HandRank.twoPair:
      return 'Two Pair';
    case HandRank.onePair:
      return 'Pair';
    case HandRank.highCard:
      return 'High Card';
  }
}
