import 'dart:async';
import 'package:flutter/material.dart';
import '../models/tournament.dart';
import '../services/tournament_service.dart';
import '../utils/formatters.dart';
import '../widgets/common/mobile_wrapper.dart';
import 'tournament_waiting_screen.dart';
import 'multiplayer_game_screen.dart';

enum _LobbyFilter { all, live, open, upcoming }

/// Lobby listing all upcoming and running tournaments.
class TournamentLobbyScreen extends StatefulWidget {
  const TournamentLobbyScreen({super.key});

  @override
  State<TournamentLobbyScreen> createState() => _TournamentLobbyScreenState();
}

class _TournamentLobbyScreenState extends State<TournamentLobbyScreen> {
  final TournamentService _tournamentService = TournamentService();
  List<TournamentSummary> _tournaments = [];
  bool _loading = true;
  _LobbyFilter _filter = _LobbyFilter.all;
  StreamSubscription? _changedSub;
  StreamSubscription? _seatedSub;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _loadTournaments();
    _changedSub = _tournamentService.listChangedStream.listen((_) {
      _loadTournaments();
    });
    _seatedSub = _tournamentService.seatedStream.listen(_handleSeated);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _changedSub?.cancel();
    _seatedSub?.cancel();
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _loadTournaments() async {
    final list = await _tournamentService.list();
    if (!mounted) return;
    setState(() {
      _tournaments = list;
      _loading = false;
    });
  }

  void _handleSeated(Map<String, dynamic> data) {
    if (!mounted) return;
    final roomId = data['roomId'] as String?;
    if (roomId == null) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => MultiplayerGameScreen(roomId: roomId),
      ),
    );
  }

  List<TournamentSummary> get _filtered {
    switch (_filter) {
      case _LobbyFilter.live:
        return _tournaments
            .where((t) =>
                t.status == TournamentStatus.running ||
                t.status == TournamentStatus.starting)
            .toList();
      case _LobbyFilter.open:
        return _tournaments
            .where((t) => t.status == TournamentStatus.registering)
            .toList();
      case _LobbyFilter.upcoming:
        return _tournaments
            .where((t) => t.status == TournamentStatus.scheduled)
            .toList();
      case _LobbyFilter.all:
        return _tournaments;
    }
  }

  int _countFor(_LobbyFilter f) {
    switch (f) {
      case _LobbyFilter.live:
        return _tournaments
            .where((t) =>
                t.status == TournamentStatus.running ||
                t.status == TournamentStatus.starting)
            .length;
      case _LobbyFilter.open:
        return _tournaments
            .where((t) => t.status == TournamentStatus.registering)
            .length;
      case _LobbyFilter.upcoming:
        return _tournaments
            .where((t) => t.status == TournamentStatus.scheduled)
            .length;
      case _LobbyFilter.all:
        return _tournaments.length;
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    return MobileWrapper(
      child: Scaffold(
        backgroundColor: const Color(0xFF0A0A0A),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: const Text(
            'Tournaments',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
          ),
          iconTheme: const IconThemeData(color: Colors.white),
          actions: [
            IconButton(
              icon: Icon(Icons.refresh_rounded,
                  color: Colors.white.withValues(alpha: 0.7)),
              onPressed: _loadTournaments,
              tooltip: 'Refresh',
            ),
          ],
        ),
        body: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    _buildFilterBar(),
                    Expanded(
                      child: filtered.isEmpty
                          ? _buildEmpty()
                          : RefreshIndicator(
                              onRefresh: _loadTournaments,
                              color: Colors.white,
                              backgroundColor: const Color(0xFF1F1F1F),
                              child: ListView.builder(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 12),
                                itemCount: filtered.length,
                                itemBuilder: (context, i) =>
                                    _TournamentCard(tournament: filtered[i]),
                              ),
                            ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildFilterBar() {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _FilterChip(
            label: 'All',
            count: _countFor(_LobbyFilter.all),
            active: _filter == _LobbyFilter.all,
            onTap: () => setState(() => _filter = _LobbyFilter.all),
          ),
          _FilterChip(
            label: 'Live',
            count: _countFor(_LobbyFilter.live),
            active: _filter == _LobbyFilter.live,
            activeColor: const Color(0xFFEF4444),
            onTap: () => setState(() => _filter = _LobbyFilter.live),
          ),
          _FilterChip(
            label: 'Open',
            count: _countFor(_LobbyFilter.open),
            active: _filter == _LobbyFilter.open,
            activeColor: const Color(0xFF22C55E),
            onTap: () => setState(() => _filter = _LobbyFilter.open),
          ),
          _FilterChip(
            label: 'Upcoming',
            count: _countFor(_LobbyFilter.upcoming),
            active: _filter == _LobbyFilter.upcoming,
            activeColor: const Color(0xFF3B82F6),
            onTap: () => setState(() => _filter = _LobbyFilter.upcoming),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    final nextScheduled = _tournaments
        .where((t) => t.status == TournamentStatus.scheduled)
        .toList()
      ..sort((a, b) => a.scheduledStartAt.compareTo(b.scheduledStartAt));
    final next = nextScheduled.isNotEmpty ? nextScheduled.first : null;
    final hint = _hintForFilter();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
      children: [
        Center(
          child: Icon(Icons.emoji_events_outlined,
              size: 72, color: Colors.white.withValues(alpha: 0.2)),
        ),
        const SizedBox(height: 16),
        Center(
          child: Text(
            hint,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        if (next != null) ...[
          const SizedBox(height: 24),
          _NextUpCard(
            summary: next,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => TournamentWaitingScreen(tournamentId: next.id),
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Center(
          child: TextButton.icon(
            onPressed: _loadTournaments,
            icon: const Icon(Icons.refresh_rounded, color: Color(0xFFFFD700)),
            label: const Text('Refresh',
                style: TextStyle(color: Color(0xFFFFD700))),
          ),
        ),
      ],
    );
  }

  String _hintForFilter() {
    switch (_filter) {
      case _LobbyFilter.live:
        return 'No live tournaments right now';
      case _LobbyFilter.open:
        return 'No tournaments open for registration';
      case _LobbyFilter.upcoming:
        return 'No upcoming tournaments scheduled';
      case _LobbyFilter.all:
        return 'No tournaments right now\nCheck back soon!';
    }
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final int count;
  final bool active;
  final Color? activeColor;
  final VoidCallback onTap;
  const _FilterChip({
    required this.label,
    required this.count,
    required this.active,
    required this.onTap,
    this.activeColor,
  });

  @override
  Widget build(BuildContext context) {
    final color = activeColor ?? const Color(0xFFFFD700);
    return Padding(
      padding: const EdgeInsets.only(right: 8, top: 4, bottom: 4),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: active
                ? color.withValues(alpha: 0.18)
                : Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: active
                  ? color.withValues(alpha: 0.5)
                  : Colors.white.withValues(alpha: 0.08),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: active ? color : Colors.white.withValues(alpha: 0.7),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: active
                      ? color.withValues(alpha: 0.25)
                      : Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    color:
                        active ? color : Colors.white.withValues(alpha: 0.6),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NextUpCard extends StatelessWidget {
  final TournamentSummary summary;
  final VoidCallback onTap;
  const _NextUpCard({required this.summary, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final remaining = summary.scheduledStartTime.difference(DateTime.now());
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFFFD700).withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: const Color(0xFFFFD700).withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.schedule_rounded,
                color: const Color(0xFFFFD700).withValues(alpha: 0.9),
                size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Next: ${summary.name}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    remaining.inSeconds <= 0
                        ? 'Starting now'
                        : 'Starts in ${_formatRemaining(remaining)}',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded,
                color: Colors.white.withValues(alpha: 0.5)),
          ],
        ),
      ),
    );
  }
}

class _TournamentCard extends StatelessWidget {
  final TournamentSummary tournament;
  const _TournamentCard({required this.tournament});

  @override
  Widget build(BuildContext context) {
    final start = tournament.scheduledStartTime;
    final remaining = start.difference(DateTime.now());
    final isLive = tournament.status == TournamentStatus.running ||
        tournament.status == TournamentStatus.starting;
    final capacity = tournament.maxPlayers > 0
        ? (tournament.registeredCount / tournament.maxPlayers).clamp(0.0, 1.0)
        : 0.0;
    final isFilling = !isLive && capacity >= 0.7;

    final liveCount = isLive
        ? (tournament.playersRemaining > 0
            ? tournament.playersRemaining
            : tournament.registeredCount)
        : tournament.registeredCount;
    final eliminationPctg = isLive && tournament.registeredCount > 0
        ? 1 - (tournament.playersRemaining / tournament.registeredCount)
        : 0.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isLive
              ? [const Color(0xFF7C3AED), const Color(0xFF4338CA)]
              : [const Color(0xFF1F1F1F), const Color(0xFF141414)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isFilling
              ? const Color(0xFF22C55E).withValues(alpha: 0.4)
              : Colors.white.withValues(alpha: 0.06),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                TournamentWaitingScreen(tournamentId: tournament.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tournament.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  _buildStatusPill(),
                ],
              ),
              if (tournament.firstPlacePrize > 0) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      Icons.workspace_premium_rounded,
                      size: 13,
                      color: const Color(0xFFFFD700).withValues(alpha: 0.9),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '1st: ${formatChips(tournament.firstPlacePrize)}',
                      style: const TextStyle(
                        color: Color(0xFFFFD700),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (tournament.paidPlaces > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        width: 1,
                        height: 10,
                        color: Colors.white.withValues(alpha: 0.15),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Top ${tournament.paidPlaces} paid',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.55),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  _Stat(
                    label: 'Buy-in',
                    value: tournament.buyIn == 0
                        ? 'FREE'
                        : formatChips(tournament.buyIn),
                  ),
                  _Stat(
                    label: 'Prize Pool',
                    value: formatChips(tournament.prizePool),
                    accent: const Color(0xFFFFD700),
                  ),
                  _Stat(
                    label: isLive ? 'Left' : 'Players',
                    value: isLive
                        ? '$liveCount/${tournament.registeredCount}'
                        : '${tournament.registeredCount}/${tournament.maxPlayers}',
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: isLive ? eliminationPctg : capacity,
                  minHeight: 4,
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                  valueColor: AlwaysStoppedAnimation(
                    isLive
                        ? Colors.white.withValues(alpha: 0.6)
                        : capacity >= 0.8
                            ? const Color(0xFF22C55E)
                            : capacity >= 0.5
                                ? const Color(0xFFFFD700)
                                : const Color(0xFF3B82F6),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    isLive ? Icons.bolt_rounded : Icons.schedule,
                    size: 14,
                    color: isLive
                        ? Colors.white.withValues(alpha: 0.85)
                        : Colors.white.withValues(alpha: 0.5),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isLive
                        ? (tournament.paidPlaces > 0 &&
                                tournament.playersRemaining > 0 &&
                                tournament.playersRemaining <=
                                    tournament.paidPlaces + 1
                            ? (tournament.playersRemaining <=
                                    tournament.paidPlaces
                                ? 'In the money'
                                : 'On the bubble')
                            : 'Live now')
                        : remaining.inSeconds <= 0
                            ? 'Starting...'
                            : 'Starts in ${_formatRemaining(remaining)}',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  if (isFilling) ...[
                    Icon(Icons.bolt_rounded,
                        size: 14, color: const Color(0xFF22C55E)),
                    const SizedBox(width: 2),
                    const Text(
                      'Filling fast',
                      style: TextStyle(
                        color: Color(0xFF22C55E),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusPill() {
    String label;
    Color color;
    switch (tournament.status) {
      case TournamentStatus.running:
        label = 'LIVE';
        color = const Color(0xFFEF4444);
        break;
      case TournamentStatus.starting:
        label = 'STARTING';
        color = const Color(0xFFF59E0B);
        break;
      case TournamentStatus.registering:
        label = 'OPEN';
        color = const Color(0xFF22C55E);
        break;
      default:
        label = 'SOON';
        color = const Color(0xFF3B82F6);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
            color: color,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1),
      ),
    );
  }
}

String _formatRemaining(Duration d) {
  if (d.inHours >= 1) return '${d.inHours}h ${d.inMinutes % 60}m';
  if (d.inMinutes >= 1) return '${d.inMinutes}m ${d.inSeconds % 60}s';
  return '${d.inSeconds}s';
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final Color? accent;
  const _Stat({required this.label, required this.value, this.accent});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: accent ?? Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
