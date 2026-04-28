import 'dart:async';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/lucky_hand.dart';
import '../models/avatar.dart';

/// Service for managing user preferences stored locally
class UserPreferences {
  // --- Change notification stream ---
  static final StreamController<void> _statsChangedController =
      StreamController<void>.broadcast();

  /// Fires whenever any tracked stat is updated.
  /// Subscribe to this in widgets that display stats so they can rebuild.
  static Stream<void> get statsChanged => _statsChangedController.stream;

  static void _notifyStatsChanged() {
    _statsChangedController.add(null);
  }
  static const String _usernameKey = 'username';
  static const String _hasSetUsernameKey = 'has_set_username';
  static const String _cachedUidKey = 'cached_uid';
  static const String _cachedPasswordKey = 'cached_password';
  static const String _refreshTokenKey = 'refresh_token';
  static const String _chipsKey = 'chips';
  static const String _gemsKey = 'gems';
  static const String _avatarKey = 'selected_avatar';
  static const String _luckyHandDateKey = 'lucky_hand_date';
  static const String _luckyHandIndexKey = 'lucky_hand_index';
  static const String _luckyHandWinsKey = 'lucky_hand_wins_today';
  static const String _hasProPassKey = 'has_pro_pass';
  static const String _proPassTierKey = 'pro_pass_tier';
  static const String _proPassXpKey = 'pro_pass_xp';
  static const String _playerLevelKey = 'player_level';
  static const String _playerXpKey = 'player_xp';
  static const int _defaultChips = 1000; // Must match CurrencyService.defaultChips
  static const int _defaultGems = 100; // Must match CurrencyService.defaultGems

  // Stats keys
  static const String _gamesPlayedKey = 'games_played';
  static const String _gamesWonKey = 'games_won';
  static const String _handsPlayedKey = 'hands_played';
  static const String _handsWonKey = 'hands_won';
  static const String _highCardsKey = 'high_cards';
  static const String _onePairsKey = 'one_pairs';
  static const String _twoPairsKey = 'two_pairs';
  static const String _threeOfKindsKey = 'three_of_kinds';
  static const String _straightsKey = 'straights';
  static const String _flushesKey = 'flushes';
  static const String _fullHousesKey = 'full_houses';
  static const String _fourOfKindsKey = 'four_of_kinds';
  static const String _straightFlushesKey = 'straight_flushes';
  static const String _royalFlushesKey = 'royal_flushes';
  static const String _allInsWonKey = 'all_ins_won';
  static const String _biggestPotKey = 'biggest_pot';
  static const String _totalChipsWonKey = 'total_chips_won';
  static const String _sitAndGoWinsKey = 'sit_and_go_wins';
  static const String _currentWinStreakKey = 'current_win_streak';
  static const String _bestWinStreakKey = 'best_win_streak';
  static const String _dailyBonusClaimsKey = 'daily_bonus_claims';
  static const String _lastDailySpinKey = 'last_daily_spin';
  static const String _vibrationEnabledKey = 'vibration_enabled';
  static const String _eloRatingKey = 'elo_rating';
  static const String _sngGamesPlayedKey = 'sng_games_played';
  static const String _chipHistoryKey = 'chip_history';
  static const String _eloHistoryKey = 'elo_history';
  static const int _maxHistoryEntries = 500;

  // Achievement tracking keys
  static const String _wheelSpinsKey = 'wheel_spins';
  static const String _foldsCountKey = 'folds_count';
  static const String _multiplayerGamesKey = 'multiplayer_games';
  static const String _bluffWinsKey = 'bluff_wins';
  static const String _giftsSentKey = 'gifts_sent';
  static const String _playTimeMinutesKey = 'play_time_minutes';
  static const String _friendsCountKey = 'friends_count';

  static SharedPreferences? _prefs;
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();

  /// Cached random name for the session (so it doesn't change on every access)
  static String? _cachedRandomName;

  /// Initialize shared preferences
  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    // Migrate plaintext password to secure storage if needed
    final oldPassword = _prefs?.getString(_cachedPasswordKey);
    if (oldPassword != null && oldPassword.isNotEmpty) {
      await _secureStorage.write(key: _cachedPasswordKey, value: oldPassword);
      await _prefs?.remove(_cachedPasswordKey);
    }
  }

  /// Whether haptic vibration is enabled
  static bool get vibrationEnabled {
    return _prefs?.getBool(_vibrationEnabledKey) ?? true;
  }

  /// Set vibration enabled/disabled
  static Future<void> setVibrationEnabled(bool value) async {
    await _prefs?.setBool(_vibrationEnabledKey, value);
  }

  /// Check if user has Pro Pass (for dev testing)
  static bool get hasProPass {
    return _prefs?.getBool(_hasProPassKey) ?? false;
  }

  /// Set Pro Pass status (for dev testing)
  static Future<void> setProPass(bool value) async {
    await _prefs?.setBool(_hasProPassKey, value);
  }

  /// Get the selected avatar emoji
  static String get avatar {
    final index = _prefs?.getInt(_avatarKey) ?? 0;
    if (index >= 0 && index < GameAvatars.all.length) {
      return GameAvatars.all[index];
    }
    return GameAvatars.all[0];
  }

  /// Get the selected avatar index
  static int get avatarIndex {
    return _prefs?.getInt(_avatarKey) ?? 0;
  }

  /// Set the selected avatar by index
  static Future<void> setAvatar(int index) async {
    if (index >= 0 && index < GameAvatars.all.length && GameAvatars.isUnlocked(index)) {
      await _prefs?.setInt(_avatarKey, index);
    }
  }

  /// Check if user has set their username
  static bool get hasSetUsername {
    return _prefs?.getBool(_hasSetUsernameKey) ?? false;
  }

  /// Get the saved username, or generate a random one for testing
  static String get username {
    final saved = _prefs?.getString(_usernameKey);
    if (saved != null && saved.isNotEmpty) {
      return saved;
    }
    // Use cached random name if available, otherwise generate and cache one
    // This ensures the name stays consistent within a session
    _cachedRandomName ??= _generateRandomName();
    return _cachedRandomName!;
  }

  /// Save username
  static Future<void> setUsername(String username) async {
    await _prefs?.setString(_usernameKey, username);
    await _prefs?.setBool(_hasSetUsernameKey, true);
    _cachedRandomName = null; // Clear cached random name when real username is set
  }

  /// Clear username (for testing)
  static Future<void> clearUsername() async {
    await _prefs?.remove(_usernameKey);
    await _prefs?.setBool(_hasSetUsernameKey, false);
    _cachedRandomName = null; // Clear cached random name
  }

  /// Get cached Firebase UID
  static String? get cachedUid {
    return _prefs?.getString(_cachedUidKey);
  }

  /// Set cached Firebase UID
  static Future<void> setCachedUid(String uid) async {
    await _prefs?.setString(_cachedUidKey, uid);
  }

  /// Get cached password for auto-login (from secure storage)
  static Future<String?> getCachedPassword() async {
    try {
      return await _secureStorage.read(key: _cachedPasswordKey);
    } catch (e) {
      return null;
    }
  }

  /// Set cached password for auto-login (in secure storage)
  static Future<void> setCachedPassword(String password) async {
    try {
      await _secureStorage.write(key: _cachedPasswordKey, value: password);
    } catch (e) {
      // Secure storage failed - don't fall back to insecure storage
    }
  }

  /// Get cached refresh token for auto-login (from secure storage)
  static Future<String?> getRefreshToken() async {
    try {
      return await _secureStorage.read(key: _refreshTokenKey);
    } catch (e) {
      return null;
    }
  }

  /// Set cached refresh token for auto-login (in secure storage)
  static Future<void> setRefreshToken(String token) async {
    try {
      await _secureStorage.write(key: _refreshTokenKey, value: token);
    } catch (e) {
      // Secure storage failed
    }
  }

  /// Clear refresh token
  static Future<void> clearRefreshToken() async {
    try {
      await _secureStorage.delete(key: _refreshTokenKey);
    } catch (e) {
      // Ignore
    }
  }

  /// Clear all user data (when switching accounts)
  static Future<void> clearAllUserData() async {
    await _prefs?.remove(_usernameKey);
    await _prefs?.setBool(_hasSetUsernameKey, false);
    await _prefs?.remove(_cachedUidKey);
    try {
      await _secureStorage.delete(key: _cachedPasswordKey);
      await _secureStorage.delete(key: _refreshTokenKey);
    } catch (e) {
      // Ignore secure storage errors during cleanup
    }
    await _prefs?.setInt(_chipsKey, _defaultChips);
    await _prefs?.setInt(_gemsKey, _defaultGems);
    // Also clear stats, pro pass, avatar data for complete account switch
    await _prefs?.remove(_avatarKey);
    await _prefs?.remove(_hasProPassKey);
    await _prefs?.remove(_proPassTierKey);
    await _prefs?.remove(_proPassXpKey);
    await _prefs?.remove(_playerLevelKey);
    await _prefs?.remove(_playerXpKey);
    await _prefs?.remove(_gamesPlayedKey);
    await _prefs?.remove(_gamesWonKey);
    await _prefs?.remove(_handsPlayedKey);
    await _prefs?.remove(_handsWonKey);
    await _prefs?.remove(_highCardsKey);
    await _prefs?.remove(_onePairsKey);
    await _prefs?.remove(_twoPairsKey);
    await _prefs?.remove(_threeOfKindsKey);
    await _prefs?.remove(_straightsKey);
    await _prefs?.remove(_flushesKey);
    await _prefs?.remove(_fullHousesKey);
    await _prefs?.remove(_fourOfKindsKey);
    await _prefs?.remove(_straightFlushesKey);
    await _prefs?.remove(_royalFlushesKey);
    await _prefs?.remove(_allInsWonKey);
    await _prefs?.remove(_biggestPotKey);
    await _prefs?.remove(_totalChipsWonKey);
    await _prefs?.remove(_sitAndGoWinsKey);
    await _prefs?.remove(_currentWinStreakKey);
    await _prefs?.remove(_bestWinStreakKey);
    await _prefs?.remove(_dailyBonusClaimsKey);
    await _prefs?.remove(_lastDailySpinKey);
    await _prefs?.remove(_luckyHandDateKey);
    await _prefs?.remove(_luckyHandIndexKey);
    await _prefs?.remove(_luckyHandWinsKey);
    await _prefs?.remove(_eloRatingKey);
    await _prefs?.remove(_sngGamesPlayedKey);
    await _prefs?.remove(_chipHistoryKey);
    await _prefs?.remove(_eloHistoryKey);
    await _prefs?.remove(_wheelSpinsKey);
    await _prefs?.remove(_foldsCountKey);
    await _prefs?.remove(_multiplayerGamesKey);
    await _prefs?.remove(_bluffWinsKey);
    await _prefs?.remove(_giftsSentKey);
    await _prefs?.remove(_playTimeMinutesKey);
    await _prefs?.remove(_friendsCountKey);
    _cachedRandomName = null; // Clear cached random name
  }

  /// Generate a random fun name for testing
  static String _generateRandomName() {
    final adjectives = [
      'Lucky',
      'Wild',
      'Slick',
      'Crafty',
      'Bold',
      'Swift',
      'Clever',
      'Sly',
      'Sharp',
      'Cool',
      'Hot',
      'Ice',
      'Fire',
      'Thunder',
      'Shadow',
      'Golden',
      'Silver',
      'Iron',
      'Steel',
      'Diamond',
      'Royal',
      'Ace',
      'King',
      'Queen',
    ];

    final nouns = [
      'Shark',
      'Wolf',
      'Fox',
      'Eagle',
      'Tiger',
      'Lion',
      'Bear',
      'Hawk',
      'Viper',
      'Dragon',
      'Phoenix',
      'Maverick',
      'Bluffer',
      'Dealer',
      'Player',
      'Gambler',
      'Hustler',
      'Pro',
      'Champ',
      'Legend',
      'Boss',
      'Chief',
      'Duke',
    ];

    final random = Random();
    final adjective = adjectives[random.nextInt(adjectives.length)];
    final noun = nouns[random.nextInt(nouns.length)];
    final number = random.nextInt(99) + 1;

    return '$adjective$noun$number';
  }

  /// Get current chip balance
  static int get chips {
    return _prefs?.getInt(_chipsKey) ?? _defaultChips;
  }

  /// Set chip balance and record history snapshot
  static Future<void> setChips(int amount) async {
    await _prefs?.setInt(_chipsKey, amount);
    await _recordChipSnapshot(amount);
    _notifyStatsChanged();
  }

  /// Add chips to balance
  static Future<void> addChips(int amount) async {
    final current = chips;
    await setChips(current + amount);
  }

  /// Spend chips (deduct from balance)
  static Future<bool> spendChips(int amount) async {
    final current = chips;
    if (current < amount) return false;
    await setChips(current - amount);
    return true;
  }

  /// Get current gem balance
  static int get gems {
    return _prefs?.getInt(_gemsKey) ?? _defaultGems;
  }

  /// Set gem balance
  static Future<void> setGems(int amount) async {
    await _prefs?.setInt(_gemsKey, amount);
    _notifyStatsChanged();
  }

  /// Add gems to balance
  static Future<void> addGems(int amount) async {
    final current = gems;
    await setGems(current + amount);
  }

  // ============================================================================
  // DAILY LUCKY HAND SYSTEM
  // ============================================================================

  /// Get today's date as a string (YYYY-MM-DD)
  static String _getTodayString() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  /// Check if lucky hand needs to be refreshed for a new day
  static void _refreshLuckyHandIfNeeded() {
    final savedDate = _prefs?.getString(_luckyHandDateKey);
    final today = _getTodayString();

    if (savedDate != today) {
      // New day! Generate a new lucky hand
      final random = Random();
      final newIndex = random.nextInt(LuckyHandType.allHands.length);
      _prefs?.setString(_luckyHandDateKey, today);
      _prefs?.setInt(_luckyHandIndexKey, newIndex);
      _prefs?.setInt(_luckyHandWinsKey, 0); // Reset daily wins
    }
  }

  /// Get today's lucky hand
  static LuckyHandType get todaysLuckyHand {
    _refreshLuckyHandIfNeeded();
    final index = _prefs?.getInt(_luckyHandIndexKey) ?? 0;
    return LuckyHandType.allHands[index.clamp(0, LuckyHandType.allHands.length - 1)];
  }

  /// Get how many times the lucky hand has been won today
  static int get luckyHandWinsToday {
    _refreshLuckyHandIfNeeded();
    return _prefs?.getInt(_luckyHandWinsKey) ?? 0;
  }

  /// Record a lucky hand win and add bonus chips (percentage of current balance)
  static Future<int> recordLuckyHandWin() async {
    _refreshLuckyHandIfNeeded();
    final currentWins = luckyHandWinsToday;
    final bonus = todaysLuckyHand.calculateBonus(chips);

    await _prefs?.setInt(_luckyHandWinsKey, currentWins + 1);
    await addChips(bonus);

    return bonus;
  }

  /// Check if a hand name matches today's lucky hand
  static bool isLuckyHand(String handName) {
    final lucky = todaysLuckyHand.name.toLowerCase();
    final check = handName.toLowerCase();

    // Handle variations in naming
    if (lucky.contains('high card') && check.contains('high card')) return true;
    if (lucky.contains('one pair') && (check.contains('pair') && !check.contains('two'))) return true;
    if (lucky.contains('two pair') && check.contains('two pair')) return true;
    if (lucky.contains('three of a kind') && (check.contains('three') || check.contains('trips'))) return true;
    if (lucky.contains('straight') &&
        !lucky.contains('flush') &&
        check.contains('straight') &&
        !check.contains('flush')) {
      return true;
    }
    if (lucky.contains('flush') &&
        !lucky.contains('straight') &&
        !lucky.contains('royal') &&
        check.contains('flush') &&
        !check.contains('straight') &&
        !check.contains('royal')) {
      return true;
    }
    if (lucky.contains('full house') && check.contains('full house')) return true;
    if (lucky.contains('four of a kind') && (check.contains('four') || check.contains('quads'))) return true;
    if (lucky.contains('straight flush') &&
        !lucky.contains('royal') &&
        check.contains('straight flush') &&
        !check.contains('royal')) {
      return true;
    }
    if (lucky.contains('royal flush') && check.contains('royal')) return true;

    return lucky == check;
  }

  // ============================================================================
  // PRO PASS TIER & XP SYSTEM
  // ============================================================================

  /// Get current Pro Pass tier (1-50)
  static int get proPassTier {
    return _prefs?.getInt(_proPassTierKey) ?? 1;
  }

  /// Set Pro Pass tier
  static Future<void> setProPassTier(int tier) async {
    await _prefs?.setInt(_proPassTierKey, tier.clamp(1, 50));
    _notifyStatsChanged();
  }

  /// Get current Pro Pass XP
  static int get proPassXp {
    return _prefs?.getInt(_proPassXpKey) ?? 0;
  }

  /// Set Pro Pass XP
  static Future<void> setProPassXp(int xp) async {
    await _prefs?.setInt(_proPassXpKey, xp);
    _notifyStatsChanged();
  }

  /// Get XP required for a specific tier
  static int xpForTier(int tier) {
    // Progressive XP requirements: base 500 + 100 per tier
    return 500 + (tier * 100);
  }

  /// Add XP and handle tier ups
  static Future<int> addProPassXp(int amount) async {
    int currentXp = proPassXp + amount;
    int currentTier = proPassTier;
    int tiersGained = 0;

    // Check for tier ups
    while (currentTier < 50 && currentXp >= xpForTier(currentTier)) {
      currentXp -= xpForTier(currentTier);
      currentTier++;
      tiersGained++;
    }

    await setProPassXp(currentXp);
    await setProPassTier(currentTier);

    return tiersGained;
  }

  // ============================================================================
  // PLAYER LEVEL & XP (permanent progression, no cap)
  // ============================================================================

  /// Get current player level (default 1)
  static int get playerLevel {
    return _prefs?.getInt(_playerLevelKey) ?? 1;
  }

  /// Set player level
  static Future<void> setPlayerLevel(int level) async {
    await _prefs?.setInt(_playerLevelKey, level);
    _notifyStatsChanged();
  }

  /// Get current player XP (default 0)
  static int get playerXp {
    return _prefs?.getInt(_playerXpKey) ?? 0;
  }

  /// Set player XP
  static Future<void> setPlayerXp(int xp) async {
    await _prefs?.setInt(_playerXpKey, xp);
    _notifyStatsChanged();
  }

  /// XP required to advance from a given level: 100 + (level * 100)
  static int xpForLevel(int level) {
    return 100 + (level * 100);
  }

  /// Add player XP and handle automatic level-ups. Returns levels gained.
  static Future<int> addPlayerXp(int amount) async {
    int currentXp = playerXp + amount;
    int currentLevel = playerLevel;
    int levelsGained = 0;

    while (currentXp >= xpForLevel(currentLevel)) {
      currentXp -= xpForLevel(currentLevel);
      currentLevel++;
      levelsGained++;
    }

    await setPlayerXp(currentXp);
    await setPlayerLevel(currentLevel);

    return levelsGained;
  }

  // ============================================================================
  // ELO RATING
  // ============================================================================

  /// Get current ELO rating (default 1000)
  static int get eloRating => _prefs?.getInt(_eloRatingKey) ?? 1000;

  /// Set ELO rating and record history snapshot
  static Future<void> setEloRating(int rating) async {
    await _prefs?.setInt(_eloRatingKey, rating);
    await _recordEloSnapshot(rating);
    _notifyStatsChanged();
  }

  /// Get total SNG games played (local cache)
  static int get sngGamesPlayed => _prefs?.getInt(_sngGamesPlayedKey) ?? 0;

  /// Increment SNG games played
  static Future<void> incrementSngGamesPlayed() async {
    await _prefs?.setInt(_sngGamesPlayedKey, sngGamesPlayed + 1);
    _notifyStatsChanged();
  }

  // ============================================================================
  // HISTORY TRACKING (Chips & Elo progression graphs)
  // ============================================================================

  /// Record a chip balance snapshot with timestamp
  static Future<void> _recordChipSnapshot(int chipBalance) async {
    final history = _prefs?.getStringList(_chipHistoryKey) ?? [];
    final entry = '${DateTime.now().millisecondsSinceEpoch}:$chipBalance';
    history.add(entry);
    if (history.length > _maxHistoryEntries) {
      history.removeRange(0, history.length - _maxHistoryEntries);
    }
    await _prefs?.setStringList(_chipHistoryKey, history);
  }

  /// Record an elo rating snapshot with timestamp
  static Future<void> _recordEloSnapshot(int elo) async {
    final history = _prefs?.getStringList(_eloHistoryKey) ?? [];
    final entry = '${DateTime.now().millisecondsSinceEpoch}:$elo';
    history.add(entry);
    if (history.length > _maxHistoryEntries) {
      history.removeRange(0, history.length - _maxHistoryEntries);
    }
    await _prefs?.setStringList(_eloHistoryKey, history);
  }

  /// Parse a history entry "timestamp:value" into a (DateTime, int) pair
  static (DateTime, int)? _parseHistoryEntry(String entry) {
    final parts = entry.split(':');
    if (parts.length != 2) return null;
    final timestamp = int.tryParse(parts[0]);
    final value = int.tryParse(parts[1]);
    if (timestamp == null || value == null) return null;
    return (DateTime.fromMillisecondsSinceEpoch(timestamp), value);
  }

  /// Get chip history filtered by time range code ('7D', '1M', '6M', '1Y', 'ALL')
  static List<(DateTime, int)> getChipHistory(String timeRange) {
    return _getFilteredHistory(_chipHistoryKey, timeRange);
  }

  /// Get elo history filtered by time range code ('7D', '1M', '6M', '1Y', 'ALL')
  static List<(DateTime, int)> getEloHistory(String timeRange) {
    return _getFilteredHistory(_eloHistoryKey, timeRange);
  }

  static List<(DateTime, int)> _getFilteredHistory(String key, String timeRange) {
    final raw = _prefs?.getStringList(key) ?? [];
    final entries = <(DateTime, int)>[];
    for (final entry in raw) {
      final parsed = _parseHistoryEntry(entry);
      if (parsed != null) entries.add(parsed);
    }
    if (entries.isEmpty) return entries;

    final now = DateTime.now();
    final cutoff = switch (timeRange) {
      '7D' => now.subtract(const Duration(days: 7)),
      '1M' => now.subtract(const Duration(days: 30)),
      '6M' => now.subtract(const Duration(days: 180)),
      '1Y' => now.subtract(const Duration(days: 365)),
      _ => DateTime.fromMillisecondsSinceEpoch(0), // ALL
    };

    return entries.where((e) => e.$1.isAfter(cutoff)).toList();
  }

  // ============================================================================
  // GAME STATISTICS
  // ============================================================================

  // Games
  static int get gamesPlayed => _prefs?.getInt(_gamesPlayedKey) ?? 0;
  static int get gamesWon => _prefs?.getInt(_gamesWonKey) ?? 0;
  static double get winRate => gamesPlayed > 0 ? (gamesWon / gamesPlayed * 100) : 0.0;

  // Hands
  static int get handsPlayed => _prefs?.getInt(_handsPlayedKey) ?? 0;
  static int get handsWon => _prefs?.getInt(_handsWonKey) ?? 0;

  // Winning hands breakdown
  static int get highCards => _prefs?.getInt(_highCardsKey) ?? 0;
  static int get onePairs => _prefs?.getInt(_onePairsKey) ?? 0;
  static int get twoPairs => _prefs?.getInt(_twoPairsKey) ?? 0;
  static int get threeOfKinds => _prefs?.getInt(_threeOfKindsKey) ?? 0;
  static int get straights => _prefs?.getInt(_straightsKey) ?? 0;
  static int get flushes => _prefs?.getInt(_flushesKey) ?? 0;
  static int get fullHouses => _prefs?.getInt(_fullHousesKey) ?? 0;
  static int get fourOfKinds => _prefs?.getInt(_fourOfKindsKey) ?? 0;
  static int get straightFlushes => _prefs?.getInt(_straightFlushesKey) ?? 0;
  static int get royalFlushes => _prefs?.getInt(_royalFlushesKey) ?? 0;

  // Straight+ total
  static int get straightPlusTotal => straights + flushes + fullHouses + fourOfKinds + straightFlushes + royalFlushes;

  // Other stats
  static int get allInsWon => _prefs?.getInt(_allInsWonKey) ?? 0;
  static int get biggestPot => _prefs?.getInt(_biggestPotKey) ?? 0;
  static int get totalChipsWon => _prefs?.getInt(_totalChipsWonKey) ?? 0;
  static int get sitAndGoWins => _prefs?.getInt(_sitAndGoWinsKey) ?? 0;
  static int get currentWinStreak => _prefs?.getInt(_currentWinStreakKey) ?? 0;
  static int get bestWinStreak => _prefs?.getInt(_bestWinStreakKey) ?? 0;
  static int get dailyBonusClaims => _prefs?.getInt(_dailyBonusClaimsKey) ?? 0;

  // Achievement-specific stats
  static int get wheelSpins => _prefs?.getInt(_wheelSpinsKey) ?? 0;
  static int get foldsCount => _prefs?.getInt(_foldsCountKey) ?? 0;
  static int get multiplayerGames => _prefs?.getInt(_multiplayerGamesKey) ?? 0;
  static int get bluffWins => _prefs?.getInt(_bluffWinsKey) ?? 0;
  static int get giftsSent => _prefs?.getInt(_giftsSentKey) ?? 0;
  static int get playTimeMinutes => _prefs?.getInt(_playTimeMinutesKey) ?? 0;
  static int get friendsCount => _prefs?.getInt(_friendsCountKey) ?? 0;

  // --- Daily Spin ---

  /// Whether the user can spin today (hasn't spun yet today).
  static bool get canSpinToday {
    final lastSpin = _prefs?.getString(_lastDailySpinKey);
    if (lastSpin == null) return true;
    final lastDate = DateTime.tryParse(lastSpin);
    if (lastDate == null) return true;
    final now = DateTime.now();
    return now.year != lastDate.year || now.month != lastDate.month || now.day != lastDate.day;
  }

  /// Record that the user has spun today.
  static Future<void> recordDailySpin() async {
    await _prefs?.setString(_lastDailySpinKey, DateTime.now().toIso8601String());
    _notifyStatsChanged();
  }

  /// Record a game played
  static Future<void> recordGamePlayed({required bool won}) async {
    await _prefs?.setInt(_gamesPlayedKey, gamesPlayed + 1);
    if (won) {
      await _prefs?.setInt(_gamesWonKey, gamesWon + 1);
      final newStreak = currentWinStreak + 1;
      await _prefs?.setInt(_currentWinStreakKey, newStreak);
      if (newStreak > bestWinStreak) {
        await _prefs?.setInt(_bestWinStreakKey, newStreak);
      }
    } else {
      await _prefs?.setInt(_currentWinStreakKey, 0);
    }
    // Award XP for playing (these call _notifyStatsChanged internally)
    await addProPassXp(won ? 50 : 10);
    await addPlayerXp(won ? 50 : 10);
    _notifyStatsChanged();
  }

  /// Record a hand won with specific hand type
  static Future<void> recordHandWon(String handType, int potSize) async {
    await _prefs?.setInt(_handsPlayedKey, handsPlayed + 1);
    await _prefs?.setInt(_handsWonKey, handsWon + 1);
    await _prefs?.setInt(_totalChipsWonKey, totalChipsWon + potSize);

    if (potSize > biggestPot) {
      await _prefs?.setInt(_biggestPotKey, potSize);
    }

    // Record by hand type (skip for fold wins where hand wasn't evaluated)
    if (handType.isEmpty) return;
    final type = handType.toLowerCase();
    if (type.contains('royal')) {
      await _prefs?.setInt(_royalFlushesKey, royalFlushes + 1);
    } else if (type.contains('straight flush')) {
      await _prefs?.setInt(_straightFlushesKey, straightFlushes + 1);
    } else if (type.contains('four') || type.contains('quads')) {
      await _prefs?.setInt(_fourOfKindsKey, fourOfKinds + 1);
    } else if (type.contains('full house')) {
      await _prefs?.setInt(_fullHousesKey, fullHouses + 1);
    } else if (type.contains('flush')) {
      await _prefs?.setInt(_flushesKey, flushes + 1);
    } else if (type.contains('straight')) {
      await _prefs?.setInt(_straightsKey, straights + 1);
    } else if (type.contains('three') || type.contains('trips')) {
      await _prefs?.setInt(_threeOfKindsKey, threeOfKinds + 1);
    } else if (type.contains('two pair')) {
      await _prefs?.setInt(_twoPairsKey, twoPairs + 1);
    } else if (type.contains('pair')) {
      await _prefs?.setInt(_onePairsKey, onePairs + 1);
    } else {
      await _prefs?.setInt(_highCardsKey, highCards + 1);
    }

    // Award XP for winning hand
    await addProPassXp(5);
    await addPlayerXp(15);
    _notifyStatsChanged();
  }

  /// Record an all-in win
  static Future<void> recordAllInWon() async {
    await _prefs?.setInt(_allInsWonKey, allInsWon + 1);
    await addProPassXp(25);
    await addPlayerXp(25);
    _notifyStatsChanged();
  }

  /// Record a Sit & Go tournament win
  static Future<void> recordSitAndGoWin() async {
    await _prefs?.setInt(_sitAndGoWinsKey, sitAndGoWins + 1);
    await addProPassXp(100);
    await addPlayerXp(75);
    _notifyStatsChanged();
  }

  /// Record daily bonus claim
  static Future<void> recordDailyBonusClaim() async {
    await _prefs?.setInt(_dailyBonusClaimsKey, dailyBonusClaims + 1);
    await addProPassXp(20);
    await addPlayerXp(25);
    _notifyStatsChanged();
  }

  /// Record a wheel spin
  static Future<void> recordWheelSpin() async {
    await _prefs?.setInt(_wheelSpinsKey, wheelSpins + 1);
    _notifyStatsChanged();
  }

  /// Record a fold
  static Future<void> recordFold() async {
    await _prefs?.setInt(_foldsCountKey, foldsCount + 1);
    _notifyStatsChanged();
  }

  /// Record a multiplayer game played
  static Future<void> recordMultiplayerGame() async {
    await _prefs?.setInt(_multiplayerGamesKey, multiplayerGames + 1);
    _notifyStatsChanged();
  }

  /// Record a bluff win (won hand without showdown)
  static Future<void> recordBluffWin() async {
    await _prefs?.setInt(_bluffWinsKey, bluffWins + 1);
    _notifyStatsChanged();
  }

  /// Record a gift sent
  static Future<void> recordGiftSent() async {
    await _prefs?.setInt(_giftsSentKey, giftsSent + 1);
    _notifyStatsChanged();
  }

  /// Add play time in minutes
  static Future<void> addPlayTimeMinutes(int minutes) async {
    await _prefs?.setInt(_playTimeMinutesKey, playTimeMinutes + minutes);
    _notifyStatsChanged();
  }

  /// Update friends count (called when friends list changes)
  static Future<void> updateFriendsCount(int count) async {
    await _prefs?.setInt(_friendsCountKey, count);
    _notifyStatsChanged();
  }

  /// Get achievement progress for a specific achievement ID
  static int getAchievementProgress(String achievementId) {
    switch (achievementId) {
      // Hands
      case 'hands_won':
        return handsWon;
      case 'flush':
        return flushes;
      case 'straight':
        return straights;
      case 'full_house':
        return fullHouses;
      // Wins
      case 'games_won':
        return gamesWon;
      case 'win_streak':
        return bestWinStreak;
      case 'tournaments':
        return sitAndGoWins;
      case 'all_in':
        return allInsWon;
      // Chips
      case 'chip_earner':
        return totalChipsWon;
      case 'big_pot':
        return biggestPot;
      case 'daily_bonus':
        return dailyBonusClaims;
      case 'wheel_spin':
        return wheelSpins;
      // Social
      case 'friends':
        return friendsCount;
      case 'multiplayer':
        return multiplayerGames;
      case 'team':
        return proPassXp; // Team XP maps to Pro Pass XP earned
      case 'gifter':
        return giftsSent;
      // Skills
      case 'bluffer':
        return bluffWins;
      case 'folder':
        return foldsCount;
      // Special
      case 'level':
        return playerLevel;
      case 'play_time':
        return playTimeMinutes ~/ 60; // Convert minutes to hours
      default:
        return 0;
    }
  }
}
