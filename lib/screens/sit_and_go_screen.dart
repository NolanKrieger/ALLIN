import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../config/socket_config.dart';
import '../models/ranked_bracket.dart';
import '../services/auth_service.dart';
import '../services/game_service.dart';
import '../services/user_preferences.dart';
import '../utils/helpers.dart';
import '../widgets/common/mobile_wrapper.dart';
import 'sit_and_go_waiting_screen.dart';

class SitAndGoScreen extends StatefulWidget {
  const SitAndGoScreen({super.key});

  @override
  State<SitAndGoScreen> createState() => _SitAndGoScreenState();
}

class _SitAndGoScreenState extends State<SitAndGoScreen> {
  final AuthService _authService = AuthService();
  final GameService _gameService = GameService();

  bool _isLoading = false;
  bool _fillWithBots = false;
  int _selectedBuyInIndex = 1; // Default to medium buy-in
  static const int _tableSize = 6;

  // Buy-in levels for Sit & Go (entry fee + prize pool contribution)
  static const List<Map<String, dynamic>> _buyInLevels = [
    {'entry': 100, 'label': '\$100', 'startingChips': 1500},
    {'entry': 500, 'label': '\$500', 'startingChips': 1500},
    {'entry': 1000, 'label': '\$1K', 'startingChips': 1500},
    {'entry': 5000, 'label': '\$5K', 'startingChips': 1500},
    {'entry': 10000, 'label': '\$10K', 'startingChips': 1500},
    {'entry': 50000, 'label': '\$50K', 'startingChips': 1500},
  ];

  @override
  void initState() {
    super.initState();
    _ensureAuthenticated();
  }

  Future<void> _ensureAuthenticated() async {
    // On Windows, Firebase is disabled - skip auth
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) return;
    if (!_authService.isLoggedIn) {
      await _authService.signInAnonymously();
    }
  }

  Future<void> _registerForSitAndGo() async {
    // On Windows, Firebase Auth is disabled - skip auth check
    if (defaultTargetPlatform != TargetPlatform.windows && !_authService.isLoggedIn) {
      await _authService.signInAnonymously();
    }

    setState(() => _isLoading = true);

    try {
      // IMPORTANT: Leave any rooms we're currently in before joining a new one
      await _gameService.leaveAllRooms();

      final buyInLevel = _buyInLevels[_selectedBuyInIndex];
      final entry = buyInLevel['entry'] as int;
      final startingChips = buyInLevel['startingChips'] as int;

      String? roomId;

      if (SocketConfig.useSocketIO) {
        // Socket mode: server handles find-or-create matchmaking
        roomId = await _gameService.joinSitAndGo(
          buyIn: entry,
          startingChips: startingChips,
          maxPlayers: _tableSize,
          fillBots: _fillWithBots,
        );
      } else {
        // Legacy Firebase mode: client-side matchmaking
        for (int attempt = 0; attempt < 5; attempt++) {
          final rooms = await _gameService.fetchJoinableRoomsByBlind(
            entry,
            gameType: 'sitandgo_8max',
            maxPlayers: _tableSize,
          );

          if (rooms.isNotEmpty) {
            for (final room in rooms) {
              try {
                await _gameService.joinRoom(room.id, startingChips: startingChips);
                roomId = room.id;
                break;
              } catch (e) {
                // Room might have filled up, try next room
              }
            }
            if (roomId != null) break;
          }

          if (attempt < 4) {
            await Future.delayed(const Duration(milliseconds: 300));
          }
        }

        if (roomId == null) {
          final newRoom = await _gameService.createRoom(
            bigBlind: entry,
            startingChips: startingChips,
            gameType: 'sitandgo_8max',
            maxPlayers: _tableSize,
          );

          await Future.delayed(const Duration(milliseconds: 200));
          final rooms = await _gameService.fetchJoinableRoomsByBlind(
            entry,
            gameType: 'sitandgo_8max',
            maxPlayers: _tableSize,
          );

          final olderRoom = rooms.where((r) => r.id != newRoom.id && r.createdAt.isBefore(newRoom.createdAt)).toList();

          if (olderRoom.isNotEmpty) {
            await _gameService.leaveRoom(newRoom.id);
            try {
              await _gameService.joinRoom(olderRoom.first.id, startingChips: startingChips);
              roomId = olderRoom.first.id;
            } catch (e) {
              await _gameService.joinRoom(newRoom.id, startingChips: startingChips);
              roomId = newRoom.id;
            }
          } else {
            roomId = newRoom.id;
          }
        }
      }

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => SitAndGoWaitingScreen(
              roomId: roomId!,
              buyIn: entry,
              requiredPlayers: _tableSize,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        showFeedback(context, 'Failed to register: $e', type: FeedbackType.error);
      }
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Widget _buildEloIndicator() {
    final elo = UserPreferences.eloRating;
    final bracket = getBracketForElo(elo);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: bracket.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: bracket.color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(bracket.icon, color: bracket.color, size: 16),
          const SizedBox(width: 8),
          Text(
            '${bracket.name}  •  $elo ELO',
            style: TextStyle(
              color: bracket.color,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final buyInLevel = _buyInLevels[_selectedBuyInIndex];

    return MobileWrapper(
      child: Scaffold(
        backgroundColor: const Color(0xFF0A0A0A),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              children: [
                const SizedBox(height: 24),
                // Back button
                Align(
                  alignment: Alignment.centerLeft,
                  child: GestureDetector(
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
                ),

                const SizedBox(height: 32),

                // Title
                const Text(
                  'SIT & GO',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '6-Player Tables',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontSize: 14,
                  ),
                ),

                const SizedBox(height: 12),
                _buildEloIndicator(),

                const Spacer(),

                // Buy-in display
                Text(
                  buyInLevel['label'] as String,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 56,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'BUY-IN',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.4),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 4,
                  ),
                ),

                const SizedBox(height: 16),

                // Prize pool estimate
                Text(
                  'Prize Pool: ${buyInLevel['label']} × $_tableSize',
                  style: TextStyle(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.8),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),

                const SizedBox(height: 40),

                // Slider
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: const Color(0xFFEF4444),
                    inactiveTrackColor: Colors.white.withValues(alpha: 0.1),
                    thumbColor: const Color(0xFFEF4444),
                    overlayColor: const Color(0xFFEF4444).withValues(alpha: 0.1),
                    trackHeight: 4,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                  ),
                  child: Slider(
                    value: _selectedBuyInIndex.toDouble(),
                    min: 0,
                    max: (_buyInLevels.length - 1).toDouble(),
                    divisions: _buyInLevels.length - 1,
                    onChanged: (value) {
                      setState(() => _selectedBuyInIndex = value.round());
                    },
                  ),
                ),

                // Min/Max labels
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _buyInLevels.first['label'] as String,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.3),
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        _buyInLevels.last['label'] as String,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.3),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

                const Spacer(),

                // Dev: fill with bots toggle
                GestureDetector(
                  onTap: () => setState(() => _fillWithBots = !_fillWithBots),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: _fillWithBots
                          ? const Color(0xFFEF4444).withValues(alpha: 0.12)
                          : Colors.white.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _fillWithBots
                            ? const Color(0xFFEF4444).withValues(alpha: 0.3)
                            : Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.smart_toy_outlined,
                          color: _fillWithBots ? const Color(0xFFEF4444) : Colors.white.withValues(alpha: 0.4),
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
                            color: _fillWithBots ? const Color(0xFFEF4444) : Colors.white.withValues(alpha: 0.15),
                          ),
                          child: AnimatedAlign(
                            duration: const Duration(milliseconds: 150),
                            alignment: _fillWithBots ? Alignment.centerRight : Alignment.centerLeft,
                            child: Container(
                              width: 18,
                              height: 18,
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Register button
                GestureDetector(
                  onTap: _isLoading ? null : _registerForSitAndGo,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFEF4444), Color(0xFFDC2626)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Center(
                      child: _isLoading
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'REGISTER',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 2,
                              ),
                            ),
                    ),
                  ),
                ),

                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
