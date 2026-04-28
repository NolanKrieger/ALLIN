import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'dart:async';
import '../config/socket_config.dart';
import '../services/auth_service.dart';
import '../services/game_service.dart';
import '../services/currency_service.dart';
import '../services/socket_service.dart';
import '../models/blind_level.dart';
import '../utils/helpers.dart';
import '../widgets/common/mobile_wrapper.dart';
import 'multiplayer_game_screen.dart';

class QuickPlayScreen extends StatefulWidget {
  const QuickPlayScreen({super.key});

  @override
  State<QuickPlayScreen> createState() => _QuickPlayScreenState();
}

class _QuickPlayScreenState extends State<QuickPlayScreen> {
  final AuthService _authService = AuthService();
  final GameService _gameService = GameService();

  bool _isLoading = false;
  bool _fillWithBots = false;
  int _selectedBlindIndex = 1; // Default to second level
  int _chipBalance = 0;
  StreamSubscription<int>? _balanceSub;

  @override
  void initState() {
    super.initState();
    _ensureAuthenticated();
    _loadChipBalance();
    _balanceSub = SocketService().balanceStream.listen((balance) {
      if (mounted) {
        setState(() {
          _chipBalance = balance;
          _selectedBlindIndex = BlindLevels.getHighestAffordableIndex(_chipBalance);
        });
      }
    });
  }

  @override
  void dispose() {
    _balanceSub?.cancel();
    super.dispose();
  }

  void _loadChipBalance() {
    // Request fresh balance from server (responds via balance:update → UserPreferences)
    SocketService().requestBalance();
    setState(() {
      _chipBalance = CurrencyService.chips;
      // Auto-select the highest affordable blind level
      _selectedBlindIndex = BlindLevels.getHighestAffordableIndex(_chipBalance);
    });
  }

  /// Get the highest blind level index the user can afford
  int _getHighestAffordableIndex() {
    return BlindLevels.getHighestAffordableIndex(_chipBalance);
  }

  /// Check if user can afford a specific blind level
  bool _canAfford(int index) {
    return BlindLevels.canAfford(index, _chipBalance);
  }

  /// Show message when user tries to select unaffordable level
  void _showUnaffordableMessage(int attemptedIndex) {
    final level = BlindLevels.all[attemptedIndex];
    showFeedback(
      context,
      'Need ${CurrencyService.formatChips(level.buyIn)} chips for ${level.label} blinds. You have ${CurrencyService.formatChips(_chipBalance)}.',
      type: FeedbackType.warning,
    );
  }

  Future<void> _ensureAuthenticated() async {
    // On Windows, Firebase is disabled - skip auth
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) return;
    if (!_authService.isLoggedIn) {
      await _authService.signInAnonymously();
    }
  }

  Future<void> _startGame() async {
    // On Windows, Firebase Auth is disabled - skip auth check
    if (defaultTargetPlatform != TargetPlatform.windows && !_authService.isLoggedIn) {
      await _authService.signInAnonymously();
    }

    final blindLevel = BlindLevels.all[_selectedBlindIndex];
    final buyIn = blindLevel.buyIn;

    // Check if user can afford the buy-in
    if (_chipBalance < buyIn) {
      if (mounted) {
        showFeedback(context, 'Not enough chips! You need ${CurrencyService.formatChips(buyIn)} but only have ${CurrencyService.formatChips(_chipBalance)}', type: FeedbackType.error);
      }
      return;
    }

    setState(() => _isLoading = true);

    try {
      final bigBlind = blindLevel.big;

      String? roomId;

      if (SocketConfig.useSocketIO) {
        // Socket mode: server validates buy-in and handles matchmaking
        // Server deducts chips — if insufficient, returns error
        roomId = await _gameService.quickPlay(bigBlind: bigBlind, startingChips: buyIn, fillBots: _fillWithBots);
      } else {
        // Legacy Firebase mode: client-side matchmaking
        // Clean up stale/finished rooms before matchmaking
        await _gameService.cleanupStaleRooms();

        // Step 1: Search for joinable rooms with retry
        for (int attempt = 0; attempt < 3 && roomId == null; attempt++) {
          if (attempt > 0) {
            await Future.delayed(const Duration(milliseconds: 200));
          }

          final rooms = await _gameService.fetchJoinableRoomsByBlind(bigBlind, gameType: 'quickplay');

          if (rooms.isNotEmpty) {
            for (final room in rooms) {
              try {
                await _gameService.joinRoom(room.id, startingChips: buyIn);
                roomId = room.id;
                break;
              } catch (e) {
                continue;
              }
            }
          }
        }

        // Step 2: If no room found after retries, create one
        if (roomId == null) {
          final room = await _gameService.createRoom(
            bigBlind: bigBlind,
            startingChips: buyIn,
            gameType: 'quickplay',
            maxPlayers: 6,
          );
          roomId = room.id;
          await Future.delayed(const Duration(milliseconds: 300));
        }
      }

      // ignore: unnecessary_null_comparison — defensive check for Firebase path
      if (roomId == null) {
        if (mounted) {
          showFeedback(context, 'Failed to find or create a room. Please try again.', type: FeedbackType.error);
        }
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      final confirmedRoomId = roomId;
      if (mounted) {
        final blindLevel = BlindLevels.all[_selectedBlindIndex];
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => MultiplayerGameScreen(
              roomId: confirmedRoomId,
              autoStart: true,
              allowRebuy: true,
              bigBlind: blindLevel.big,
              minBuyIn: blindLevel.buyIn,
              maxBuyIn: blindLevel.buyIn * 2,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        showFeedback(context, 'Failed to start game: $e', type: FeedbackType.error);
      }
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final blindLevel = BlindLevels.all[_selectedBlindIndex];
    final canAffordSelected = _canAfford(_selectedBlindIndex);
    final maxAffordableIndex = _getHighestAffordableIndex();

    return MobileWrapper(
      child: Scaffold(
        backgroundColor: const Color(0xFF0A0A0A),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              children: [
                const SizedBox(height: 24),
                // Back button and chip balance
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                      ),
                    ),
                    // Chip balance display
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.monetization_on, color: Colors.amber.withValues(alpha: 0.8), size: 18),
                          const SizedBox(width: 8),
                          Text(
                            CurrencyService.formatChips(_chipBalance),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const Spacer(flex: 2),

                // Blinds display
                Text(
                  blindLevel.label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 64,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'BLINDS',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.4),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 4,
                  ),
                ),

                const SizedBox(height: 24),

                // Buy-in display with affordability indicator
                Text(
                  '\$${blindLevel.buyInLabel}',
                  style: TextStyle(
                    color: canAffordSelected ? Colors.white.withValues(alpha: 0.6) : Colors.red.withValues(alpha: 0.8),
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (!canAffordSelected) ...[
                      Icon(Icons.lock, color: Colors.red.withValues(alpha: 0.6), size: 12),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      canAffordSelected ? 'BUY-IN' : 'INSUFFICIENT CHIPS',
                      style: TextStyle(
                        color:
                            canAffordSelected ? Colors.white.withValues(alpha: 0.3) : Colors.red.withValues(alpha: 0.5),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 3,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 48),

                // Slider - shows message when trying to select unaffordable levels
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: canAffordSelected ? Colors.white : Colors.red.withValues(alpha: 0.6),
                    inactiveTrackColor: Colors.white.withValues(alpha: 0.1),
                    thumbColor: canAffordSelected ? Colors.white : Colors.red.withValues(alpha: 0.8),
                    overlayColor: Colors.white.withValues(alpha: 0.1),
                    trackHeight: 4,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                  ),
                  child: Slider(
                    value: _selectedBlindIndex.toDouble(),
                    min: 0,
                    max: (BlindLevels.all.length - 1).toDouble(),
                    divisions: BlindLevels.all.length - 1,
                    onChanged: _isLoading ? null : (value) {
                      final newIndex = value.round();
                      // Show message if trying to select unaffordable level
                      if (newIndex > maxAffordableIndex) {
                        _showUnaffordableMessage(newIndex);
                        // Still clamp to max affordable
                        setState(() => _selectedBlindIndex = maxAffordableIndex);
                      } else {
                        setState(() => _selectedBlindIndex = newIndex);
                      }
                    },
                  ),
                ),

                // Min/Max labels with affordability indicators
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        BlindLevels.all.first.label,
                        style: TextStyle(
                          color:
                              _canAfford(0) ? Colors.white.withValues(alpha: 0.3) : Colors.red.withValues(alpha: 0.3),
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        maxAffordableIndex < BlindLevels.all.length - 1
                            ? 'Max: ${BlindLevels.all[maxAffordableIndex].label}'
                            : BlindLevels.all.last.label,
                        style: TextStyle(
                          color: maxAffordableIndex < BlindLevels.all.length - 1
                              ? Colors.amber.withValues(alpha: 0.5)
                              : Colors.white.withValues(alpha: 0.3),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

                const Spacer(flex: 2),

                // Dev: fill with bots toggle
                GestureDetector(
                  onTap: () => setState(() => _fillWithBots = !_fillWithBots),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: _fillWithBots
                          ? Colors.white.withValues(alpha: 0.12)
                          : Colors.white.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _fillWithBots
                            ? Colors.white.withValues(alpha: 0.3)
                            : Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.smart_toy_outlined,
                          color: _fillWithBots ? Colors.white : Colors.white.withValues(alpha: 0.4),
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Fill with bots',
                            style: TextStyle(
                              color: _fillWithBots ? Colors.white : Colors.white.withValues(alpha: 0.5),
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Container(
                          width: 40,
                          height: 22,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(11),
                            color: _fillWithBots ? Colors.white : Colors.white.withValues(alpha: 0.15),
                          ),
                          child: AnimatedAlign(
                            duration: const Duration(milliseconds: 150),
                            alignment: _fillWithBots ? Alignment.centerRight : Alignment.centerLeft,
                            child: Container(
                              width: 18,
                              height: 18,
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _fillWithBots ? const Color(0xFF0A0A0A) : Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Play button - disabled if can't afford
                GestureDetector(
                  onTap: (_isLoading || !canAffordSelected) ? null : _startGame,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    decoration: BoxDecoration(
                      color: canAffordSelected ? Colors.white : Colors.white.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Center(
                      child: _isLoading
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Color(0xFF0A0A0A),
                              ),
                            )
                          : Text(
                              canAffordSelected ? 'PLAY' : 'NOT ENOUGH CHIPS',
                              style: TextStyle(
                                color: const Color(0xFF0A0A0A),
                                fontSize: canAffordSelected ? 18 : 14,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 2,
                              ),
                            ),
                    ),
                  ),
                ),

                const SizedBox(height: 48),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
