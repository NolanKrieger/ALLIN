import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/tournament.dart';
import '../../services/tournament_service.dart';
import '../../utils/formatters.dart';
import '../tournament_lobby_screen.dart';
import '../tournament_waiting_screen.dart';

/// Home-tab tournament preview card. Shows live tournament count
/// and a preview of the next scheduled tournament with countdown.
class HomeTournamentCard extends StatefulWidget {
  const HomeTournamentCard({super.key});

  @override
  State<HomeTournamentCard> createState() => _HomeTournamentCardState();
}

class _HomeTournamentCardState extends State<HomeTournamentCard> {
  final TournamentService _tournamentService = TournamentService();
  List<TournamentSummary> _tournaments = [];
  StreamSubscription? _changedSub;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _load();
    _changedSub = _tournamentService.listChangedStream.listen((_) => _load());
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _changedSub?.cancel();
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final list = await _tournamentService.list();
    if (!mounted) return;
    setState(() => _tournaments = list);
  }

  TournamentSummary? get _liveTournament {
    try {
      return _tournaments.firstWhere(
        (t) =>
            t.status == TournamentStatus.running ||
            t.status == TournamentStatus.starting,
      );
    } catch (_) {
      return null;
    }
  }

  TournamentSummary? get _nextTournament {
    final upcoming = _tournaments
        .where((t) =>
            t.status == TournamentStatus.scheduled ||
            t.status == TournamentStatus.registering)
        .toList()
      ..sort((a, b) => a.scheduledStartAt.compareTo(b.scheduledStartAt));
    return upcoming.isNotEmpty ? upcoming.first : null;
  }

  @override
  Widget build(BuildContext context) {
    final live = _liveTournament;
    final next = _nextTournament;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
      child: GestureDetector(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const TournamentLobbyScreen()),
        ),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: live != null
                ? LinearGradient(
                    colors: [
                      const Color(0xFF7C3AED).withValues(alpha: 0.15),
                      const Color(0xFF4338CA).withValues(alpha: 0.08),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: live == null ? Colors.white.withValues(alpha: 0.03) : null,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: live != null
                  ? const Color(0xFF7C3AED).withValues(alpha: 0.3)
                  : Colors.white.withValues(alpha: 0.06),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.emoji_events_rounded,
                    color:
                        const Color(0xFFFFD700).withValues(alpha: 0.9),
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Tournaments',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (live != null) const _LivePill(),
                  if (live == null)
                    Icon(
                      Icons.chevron_right_rounded,
                      color: Colors.white.withValues(alpha: 0.3),
                      size: 24,
                    ),
                ],
              ),
              if (live != null) ...[
                const SizedBox(height: 12),
                _LiveRow(summary: live),
              ] else if (next != null) ...[
                const SizedBox(height: 4),
                _NextRow(summary: next),
              ] else ...[
                const SizedBox(height: 2),
                Padding(
                  padding: const EdgeInsets.only(left: 36),
                  child: Text(
                    'Multi-table MTT',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LivePill extends StatefulWidget {
  const _LivePill();

  @override
  State<_LivePill> createState() => _LivePillState();
}

class _LivePillState extends State<_LivePill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final intensity = 0.4 + (_controller.value * 0.4);
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: const Color(0xFFEF4444).withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: const Color(0xFFEF4444).withValues(alpha: intensity),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withValues(alpha: intensity),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              const Text(
                'LIVE',
                style: TextStyle(
                  color: Color(0xFFEF4444),
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LiveRow extends StatelessWidget {
  final TournamentSummary summary;
  const _LiveRow({required this.summary});

  @override
  Widget build(BuildContext context) {
    final left = summary.playersRemaining > 0
        ? summary.playersRemaining
        : summary.registeredCount;
    final isItm = summary.paidPlaces > 0 &&
        summary.playersRemaining > 0 &&
        summary.playersRemaining <= summary.paidPlaces;
    final isOnBubble = summary.paidPlaces > 0 &&
        summary.playersRemaining == summary.paidPlaces + 1;
    final isHeadsUp = summary.playersRemaining == 2;
    final isFinalTable = summary.playersRemaining > 2 &&
        summary.playersRemaining <= 9 &&
        summary.registeredCount > 9;

    Color? milestoneColor;
    String? milestoneLabel;
    if (isHeadsUp) {
      milestoneColor = const Color(0xFFEF4444);
      milestoneLabel = 'HEADS UP';
    } else if (isItm) {
      milestoneColor = const Color(0xFF22C55E);
      milestoneLabel = 'IN THE MONEY';
    } else if (isOnBubble) {
      milestoneColor = const Color(0xFFF59E0B);
      milestoneLabel = 'BUBBLE';
    } else if (isFinalTable) {
      milestoneColor = const Color(0xFFFFD700);
      milestoneLabel = 'FINAL TABLE';
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TournamentWaitingScreen(tournamentId: summary.id),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          summary.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (milestoneLabel != null) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: milestoneColor!.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                                color:
                                    milestoneColor.withValues(alpha: 0.4)),
                          ),
                          child: Text(
                            milestoneLabel,
                            style: TextStyle(
                              color: milestoneColor,
                              fontSize: 8,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$left/${summary.registeredCount} left · ${formatChips(summary.prizePool)} prize',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: Colors.white.withValues(alpha: 0.6),
            ),
          ],
        ),
      ),
    );
  }
}

class _NextRow extends StatelessWidget {
  final TournamentSummary summary;
  const _NextRow({required this.summary});

  @override
  Widget build(BuildContext context) {
    final remaining = summary.scheduledStartTime.difference(DateTime.now());
    final imminent = remaining.inMinutes < 5 && remaining.inSeconds > 0;
    return Padding(
      padding: const EdgeInsets.only(left: 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.schedule_rounded,
                size: 12,
                color: imminent
                    ? const Color(0xFFFFD700)
                    : Colors.white.withValues(alpha: 0.4),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  remaining.inSeconds <= 0
                      ? 'Starting soon: ${summary.name}'
                      : '${summary.name} in ${_formatRemaining(remaining)}',
                  style: TextStyle(
                    color: imminent
                        ? const Color(0xFFFFD700)
                        : Colors.white.withValues(alpha: 0.55),
                    fontSize: 12,
                    fontWeight: imminent ? FontWeight.w700 : FontWeight.w400,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (summary.firstPlacePrize > 0) ...[
            const SizedBox(height: 2),
            Row(
              children: [
                Icon(
                  Icons.workspace_premium_rounded,
                  size: 11,
                  color: const Color(0xFFFFD700).withValues(alpha: 0.7),
                ),
                const SizedBox(width: 4),
                Text(
                  '1st ${formatChips(summary.firstPlacePrize)}',
                  style: TextStyle(
                    color: const Color(0xFFFFD700).withValues(alpha: 0.85),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (summary.paidPlaces > 0) ...[
                  Text(
                    ' · top ${summary.paidPlaces} paid',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.4),
                      fontSize: 11,
                    ),
                  ),
                ],
                if (summary.registeredCount > 0) ...[
                  Text(
                    ' · ${summary.registeredCount} in',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.4),
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _formatRemaining(Duration d) {
    if (d.inHours >= 1) return '${d.inHours}h ${d.inMinutes % 60}m';
    if (d.inMinutes >= 1) return '${d.inMinutes}m';
    return '${d.inSeconds}s';
  }
}
