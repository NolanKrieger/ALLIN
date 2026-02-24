import 'package:flutter/material.dart';
import '../config/socket_config.dart';
import '../models/stake_level.dart';
import '../services/auth_service.dart';
import '../services/game_service.dart';
import '../services/sit_and_go_service.dart';
import '../utils/async_action_mixin.dart';
import '../widgets/common/mobile_wrapper.dart';
import 'lobby_dialogs.dart';
import 'lobby_widgets.dart';
import 'multiplayer_game_screen.dart';
import 'sit_and_go_waiting_screen.dart';

class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key});

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  final AuthService _authService = AuthService();
  final GameService _gameService = GameService();
  final SitAndGoService _sitAndGoService = SitAndGoService();
  final TextEditingController _roomCodeController = TextEditingController();

  bool _isLoading = false;
  String? _error;
  String? _loadingAction;

  @override
  void initState() {
    super.initState();
    _ensureAuthenticated();
  }

  Future<void> _ensureAuthenticated() async {
    if (!_authService.isLoggedIn) {
      setState(() => _isLoading = true);
      try {
        await _authService.signInAnonymously();
        setState(() => _error = null);
      } catch (e) {
        setState(() => _error = 'Failed to connect. Please try again.');
      }
      setState(() => _isLoading = false);
    }
  }

  // ignore: unused_element - Reserved for future private room join feature
  Future<void> _joinRoom(String roomId) async {
    if (roomId.isEmpty) {
      setState(() => _error = 'Please enter a room code');
      return;
    }

    if (!_authService.isLoggedIn) {
      setState(() => _error = 'Not connected. Please try again.');
      return;
    }

    setState(() {
      _isLoading = true;
      _loadingAction = 'Joining room...';
      _error = null;
    });

    try {
      await _gameService.joinRoom(roomId);
      if (mounted) {
        Navigator.push(context, MaterialPageRoute(builder: (context) => MultiplayerGameScreen(roomId: roomId)));
      }
    } catch (e) {
      setState(() => _error = 'Room not found or full');
    }

    setState(() {
      _isLoading = false;
      _loadingAction = null;
    });
  }

  Future<void> _joinCashGame(StakeLevel stake) async {
    if (!_authService.isLoggedIn) {
      setState(() => _error = 'Not connected. Please try again.');
      return;
    }

    setState(() {
      _isLoading = true;
      _loadingAction = 'Finding ${stake.name} table...';
      _error = null;
    });

    try {
      // Try to find an available room at this stake level (filtered by blind and gameType)
      final rooms = await _gameService.fetchJoinableRoomsByBlind(stake.bigBlind, gameType: 'cash');

      if (rooms.isNotEmpty) {
        // Join the first available room at this stake
        final roomToJoin = rooms.first;
        await _gameService.joinRoom(roomToJoin.id, startingChips: stake.minBuyIn);
        if (mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => MultiplayerGameScreen(roomId: roomToJoin.id)),
          );
        }
      } else {
        // No rooms available at this stake, create one
        final room = await _gameService.createRoom(
          bigBlind: stake.bigBlind,
          startingChips: stake.minBuyIn,
          isPrivate: false,
          gameType: 'cash',
        );
        if (mounted) {
          Navigator.push(context, MaterialPageRoute(builder: (context) => MultiplayerGameScreen(roomId: room.id)));
        }
      }
    } catch (e) {
      setState(() => _error = 'Failed to join table: $e');
    }

    setState(() {
      _isLoading = false;
      _loadingAction = null;
    });
  }

  Future<void> _joinSitAndGo(SitAndGoBuyIn buyIn) async {
    if (!_authService.isLoggedIn) {
      setState(() => _error = 'Not connected. Please try again.');
      return;
    }

    setState(() {
      _isLoading = true;
      _loadingAction = 'Joining ${buyIn.name} tournament...';
      _error = null;
    });

    try {
      final actualBuyIn = buyIn.buyIn > 0 ? buyIn.buyIn : 100;
      final startingChips = buyIn.prizePool ~/ 2;

      String roomId;
      if (SocketConfig.useSocketIO) {
        // Socket mode: server handles matchmaking
        roomId = await _gameService.joinSitAndGo(
          buyIn: actualBuyIn,
          startingChips: startingChips,
          maxPlayers: 6,
        );
      } else {
        // Legacy Firebase mode
        roomId = await _sitAndGoService.joinSitAndGo(
          buyIn: actualBuyIn,
          startingChips: startingChips,
          maxPlayers: 6,
        );
      }

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => SitAndGoWaitingScreen(
              roomId: roomId,
              buyIn: actualBuyIn,
              requiredPlayers: 6,
            ),
          ),
        );
      }
    } catch (e) {
      setState(() => _error = 'Failed to join tournament: $e');
    }

    setState(() {
      _isLoading = false;
      _loadingAction = null;
    });
  }

  void _showCashGameDialogWrapper() {
    showCashGameDialog(
      context,
      stakes: cashGameStakes,
      onJoin: _joinCashGame,
    );
  }

  void _showSitAndGoDialogWrapper() {
    showSitAndGoDialog(
      context,
      buyIns: sitAndGoBuyIns,
      onJoin: _joinSitAndGo,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MobileWrapper(
      child: Scaffold(
        backgroundColor: const Color(0xFF0D0D0D),
        body: LoadingOverlay(
          isLoading: _isLoading,
          message: _loadingAction ?? 'Loading...',
          child: SafeArea(
            child: CustomScrollView(
                slivers: [
                  // Header
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                            ),
                          ),
                          const SizedBox(width: 16),
                          const Expanded(
                            child: Text(
                              'Multiplayer',
                              style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xFF4CAF50).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(color: Color(0xFF4CAF50), shape: BoxShape.circle),
                                ),
                                const SizedBox(width: 6),
                                const Text(
                                  '24 online',
                                  style: TextStyle(color: Color(0xFF4CAF50), fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Featured - Cash Games
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'CASH GAMES',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.4),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const SizedBox(height: 14),
                          // Cash Games - Featured
                          GestureDetector(
                            onTap: _showCashGameDialogWrapper,
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(22),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFFD4AF37), Color(0xFFB8860B)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFD4AF37).withValues(alpha: 0.3),
                                    blurRadius: 20,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 56,
                                    height: 56,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: const Center(child: Text('\u{1F4B0}', style: TextStyle(fontSize: 28))),
                                  ),
                                  const SizedBox(width: 18),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Cash Games',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 20,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Choose your stakes',
                                          style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 14),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 24),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Game Modes Section
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'GAME MODES',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.4),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                      ),
                    ),
                  ),

                  // Game Mode Cards
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        GameModeCard(
                          emoji: '\u{1F3C6}',
                          title: 'Sit & Go',
                          subtitle: '6 players tournament',
                          tag: 'Tournament',
                          tagColor: const Color(0xFFE91E63),
                          onTap: _showSitAndGoDialogWrapper,
                        ),
                      ]),
                    ),
                  ),

                  // Tournaments Section
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'TOURNAMENTS',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.4),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                      ),
                    ),
                  ),

                  // Tournament Cards
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        TournamentCard(
                          title: 'Weekend Major',
                          prize: '1,000,000',
                          players: '156/500',
                          startsIn: 'Sat 8PM',
                          buyIn: '10,000',
                          isWeekend: true,
                          isFeatured: true,
                          onTap: () => showTournamentDetailsDialog(context, 'weekend_major'),
                        ),
                      ]),
                    ),
                  ),

                  // Error Display
                  if (_error != null)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF4444).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFFF4444).withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline, color: Color(0xFFFF4444), size: 20),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(_error!, style: const TextStyle(color: Color(0xFFFF4444), fontSize: 14)),
                              ),
                              GestureDetector(
                                onTap: () => setState(() => _error = null),
                                child: Icon(Icons.close, color: Colors.white.withValues(alpha: 0.5), size: 18),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                  // Bottom spacing
                  const SliverToBoxAdapter(child: SizedBox(height: 40)),
                ],
              ),
            ),
          ),
        ),
      );
  }

  @override
  void dispose() {
    _roomCodeController.dispose();
    super.dispose();
  }
}
