import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/tournament.dart';
import '../../services/tournament_service.dart';
import '../../utils/formatters.dart';

/// Compact heads-up display shown in MultiplayerGameScreen when the player
/// is at a tournament table. Shows current blind level, time-to-next-blind,
/// players remaining, and current placement projection.
class TournamentHud extends StatefulWidget {
  final String tournamentId;
  final String? myUid;
  const TournamentHud({super.key, required this.tournamentId, this.myUid});

  @override
  State<TournamentHud> createState() => _TournamentHudState();
}

class _TournamentHudState extends State<TournamentHud>
    with TickerProviderStateMixin {
  final TournamentService _tournamentService = TournamentService();
  Tournament? _tournament;
  StreamSubscription? _stateSub;
  StreamSubscription? _blindSub;
  Timer? _ticker;
  late final AnimationController _pulseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  )..repeat(reverse: true);
  late final AnimationController _blindUpController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  late final AnimationController _milestoneController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );

  int? _lastRemaining;
  String? _lastMilestoneKey;
  _Milestone? _activeMilestone;

  @override
  void initState() {
    super.initState();
    _load();
    _stateSub = _tournamentService.stateStream.listen((t) {
      if (t.id != widget.tournamentId) return;
      if (!mounted) return;
      _detectMilestone(t);
      setState(() => _tournament = t);
    });
    _blindSub = _tournamentService.blindUpStream.listen((_) {
      if (!mounted) return;
      setState(() {});
      _blindUpController.forward(from: 0);
    });
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  void _detectMilestone(Tournament t) {
    final remaining = t.playersRemaining;
    final paidPlaces = t.payoutPercentages.length;
    final total = t.players.length;
    final prev = _lastRemaining;
    _lastRemaining = remaining;
    if (prev == null || prev == remaining) return;
    if (t.status != TournamentStatus.running) return;

    _Milestone? next;
    if (remaining == 2 && prev > 2) {
      next = _Milestone.headsUp;
    } else if (paidPlaces > 0 &&
        remaining == paidPlaces &&
        prev == paidPlaces + 1) {
      next = _Milestone.itm;
    } else if (paidPlaces > 0 &&
        remaining == paidPlaces + 1 &&
        prev > paidPlaces + 1) {
      next = _Milestone.bubble;
    } else if (total > 9 && remaining == 9 && prev > 9) {
      next = _Milestone.finalTable;
    }

    if (next == null) return;
    final key = '${next.name}-$remaining';
    if (_lastMilestoneKey == key) return;
    _lastMilestoneKey = key;
    _activeMilestone = next;
    _milestoneController.forward(from: 0).then((_) {
      if (!mounted) return;
      setState(() => _activeMilestone = null);
    });
  }

  @override
  void dispose() {
    _stateSub?.cancel();
    _blindSub?.cancel();
    _ticker?.cancel();
    _pulseController.dispose();
    _blindUpController.dispose();
    _milestoneController.dispose();
    _tournamentService.unsubscribe(widget.tournamentId);
    super.dispose();
  }

  Future<void> _load() async {
    final t = await _tournamentService.get(widget.tournamentId);
    if (!mounted) return;
    setState(() => _tournament = t);
  }

  @override
  Widget build(BuildContext context) {
    final t = _tournament;
    if (t == null) return const SizedBox.shrink();

    final blind = t.activeBlind;
    final nextBlindEta = _nextBlindEta(t);
    final blindProgress = _blindProgress(t);
    final myPlace = _myProjectedPlace(t);
    final warnBlindUp =
        nextBlindEta != null && nextBlindEta.inSeconds > 0 && nextBlindEta.inSeconds <= 30;
    final paidPlaces = t.payoutPercentages.length;
    final remaining = t.playersRemaining;
    final isOnBubble =
        paidPlaces > 0 && remaining > paidPlaces && remaining <= paidPlaces + 1;
    final isItm = paidPlaces > 0 && remaining <= paidPlaces && remaining > 0;
    final myProjectedPrize =
        myPlace != null && myPlace >= 1 && myPlace <= paidPlaces
            ? (t.prizePool * t.payoutPercentages[myPlace - 1] / 100).round()
            : 0;
    final nextPayoutTo = _nextPayoutThreshold(t);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        _buildHud(t, blind, nextBlindEta, blindProgress, myPlace, warnBlindUp,
            paidPlaces, remaining, isOnBubble, isItm, myProjectedPrize,
            nextPayoutTo),
        if (_activeMilestone != null)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _milestoneController,
                builder: (_, __) {
                  final v = _milestoneController.value;
                  // Fade in 0-0.15, hold 0.15-0.85, fade out 0.85-1
                  final opacity = v < 0.15
                      ? v / 0.15
                      : v > 0.85
                          ? (1 - v) / 0.15
                          : 1.0;
                  final scale = 0.85 + (v < 0.5 ? v * 0.3 : 0.15);
                  return Center(
                    child: Opacity(
                      opacity: opacity.clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: scale,
                        child: _MilestoneBanner(milestone: _activeMilestone!),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildHud(
    Tournament t,
    BlindLevel? blind,
    Duration? nextBlindEta,
    double? blindProgress,
    int? myPlace,
    bool warnBlindUp,
    int paidPlaces,
    int remaining,
    bool isOnBubble,
    bool isItm,
    int myProjectedPrize,
    int? nextPayoutTo,
  ) {
    return AnimatedBuilder(
      animation: Listenable.merge([_pulseController, _blindUpController]),
      builder: (context, _) {
        final borderOpacity = warnBlindUp
            ? 0.4 + (_pulseController.value * 0.5)
            : 0.4;
        final flash = _blindUpController.value;
        Color borderColor;
        double borderWidth;
        if (flash > 0) {
          borderColor = Color.lerp(
                const Color(0xFFFFD700),
                const Color(0xFF7C3AED).withValues(alpha: 0.4),
                flash,
              ) ??
              const Color(0xFF7C3AED);
          borderWidth = 2.0 - flash;
        } else if (warnBlindUp) {
          borderColor =
              const Color(0xFFEF4444).withValues(alpha: borderOpacity);
          borderWidth = 1.5;
        } else if (isOnBubble) {
          borderColor =
              const Color(0xFFF59E0B).withValues(alpha: borderOpacity);
          borderWidth = 1.5;
        } else {
          borderColor = const Color(0xFF7C3AED).withValues(alpha: 0.4);
          borderWidth = 1;
        }

        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xCC1A1A2E), Color(0xCC0F0F1E)],
            ),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor, width: borderWidth),
            boxShadow: flash > 0
                ? [
                    BoxShadow(
                      color: const Color(0xFFFFD700)
                          .withValues(alpha: 0.4 * (1 - flash)),
                      blurRadius: 12,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    Icon(Icons.emoji_events,
                        color: const Color(0xFFFFD700)
                            .withValues(alpha: 0.9),
                        size: 16),
                    const SizedBox(width: 8),
                    if (blind != null)
                      _HudCell(
                        label: 'L${blind.level}',
                        value:
                            '${formatChips(blind.smallBlind)}/${formatChips(blind.bigBlind)}',
                      ),
                    if (nextBlindEta != null)
                      _HudCell(
                        label: 'NEXT',
                        value: _formatShort(nextBlindEta),
                        valueColor: warnBlindUp
                            ? const Color(0xFFEF4444)
                            : null,
                      ),
                    _HudCell(
                      label: 'LEFT',
                      value: '$remaining/${t.players.length}',
                    ),
                    if (myPlace != null)
                      _HudCell(
                        label: 'PLACE',
                        value: '#$myPlace',
                        valueColor: _placeColor(myPlace, remaining),
                      ),
                  ],
                ),
              ),
              if (paidPlaces > 0)
                _StatusStrip(
                  isItm: isItm,
                  isOnBubble: isOnBubble,
                  paidPlaces: paidPlaces,
                  remaining: remaining,
                  myProjectedPrize: myProjectedPrize,
                  nextPayoutTo: nextPayoutTo,
                ),
              if (blindProgress != null)
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(10),
                  ),
                  child: LinearProgressIndicator(
                    value: blindProgress,
                    minHeight: 2,
                    backgroundColor: Colors.white.withValues(alpha: 0.05),
                    valueColor: AlwaysStoppedAnimation(
                      warnBlindUp
                          ? const Color(0xFFEF4444)
                          : const Color(0xFF7C3AED),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  /// How many more players need to bust before the next pay jump (for ITM
  /// players) or before the bubble bursts (for non-ITM players).
  int? _nextPayoutThreshold(Tournament t) {
    final paidPlaces = t.payoutPercentages.length;
    final remaining = t.playersRemaining;
    if (paidPlaces == 0 || remaining <= 1) return null;
    // Not in money yet — show how many until ITM
    if (remaining > paidPlaces) {
      return remaining - paidPlaces;
    }
    // In money — next pay jump is one bust away
    return 1;
  }

  Duration? _nextBlindEta(Tournament t) {
    final blind = t.activeBlind;
    if (blind == null || t.blindLevelStartedAt == null) return null;
    final start = DateTime.fromMillisecondsSinceEpoch(t.blindLevelStartedAt!);
    final end = start.add(Duration(seconds: blind.durationSec));
    final remaining = end.difference(DateTime.now());
    if (remaining.isNegative) return Duration.zero;
    return remaining;
  }

  double? _blindProgress(Tournament t) {
    final blind = t.activeBlind;
    if (blind == null || t.blindLevelStartedAt == null || blind.durationSec <= 0) {
      return null;
    }
    final start = DateTime.fromMillisecondsSinceEpoch(t.blindLevelStartedAt!);
    final elapsed = DateTime.now().difference(start).inSeconds;
    return (elapsed / blind.durationSec).clamp(0.0, 1.0);
  }

  int? _myProjectedPlace(Tournament t) {
    if (widget.myUid == null) return null;
    final me = t.playerFor(widget.myUid!);
    if (me == null) return null;
    if (me.finishPlace != null) return me.finishPlace;
    return t.playersRemaining;
  }

  Color? _placeColor(int place, int remaining) {
    if (place == 1) return const Color(0xFFFFD700);
    if (place <= 3) return const Color(0xFF22C55E);
    if (remaining > 0 && place <= (remaining / 2).ceil()) {
      return const Color(0xFF3B82F6);
    }
    return null;
  }

  String _formatShort(Duration d) {
    final mins = d.inMinutes;
    final secs = d.inSeconds % 60;
    if (mins > 0) return '${mins}m';
    return '${secs}s';
  }
}

enum _Milestone { headsUp, itm, bubble, finalTable }

class _MilestoneBanner extends StatelessWidget {
  final _Milestone milestone;
  const _MilestoneBanner({required this.milestone});

  @override
  Widget build(BuildContext context) {
    final String label;
    final String sub;
    final List<Color> gradient;
    final IconData icon;
    final Color glow;
    switch (milestone) {
      case _Milestone.headsUp:
        label = 'HEADS UP';
        sub = '1 v 1 for the win';
        gradient = const [Color(0xFFEF4444), Color(0xFF991B1B)];
        glow = const Color(0xFFEF4444);
        icon = Icons.local_fire_department_rounded;
        break;
      case _Milestone.itm:
        label = 'IN THE MONEY';
        sub = 'Cash secured';
        gradient = const [Color(0xFF22C55E), Color(0xFF15803D)];
        glow = const Color(0xFF22C55E);
        icon = Icons.paid_rounded;
        break;
      case _Milestone.bubble:
        label = 'BUBBLE';
        sub = '1 from money';
        gradient = const [Color(0xFFF59E0B), Color(0xFFB45309)];
        glow = const Color(0xFFF59E0B);
        icon = Icons.warning_amber_rounded;
        break;
      case _Milestone.finalTable:
        label = 'FINAL TABLE';
        sub = '9 left';
        gradient = const [Color(0xFFFFD700), Color(0xFFB8860B)];
        glow = const Color(0xFFFFD700);
        icon = Icons.emoji_events_rounded;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: glow.withValues(alpha: 0.55),
            blurRadius: 24,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 22),
          const SizedBox(width: 10),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                ),
              ),
              Text(
                sub,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusStrip extends StatelessWidget {
  final bool isItm;
  final bool isOnBubble;
  final int paidPlaces;
  final int remaining;
  final int myProjectedPrize;
  final int? nextPayoutTo;

  const _StatusStrip({
    required this.isItm,
    required this.isOnBubble,
    required this.paidPlaces,
    required this.remaining,
    required this.myProjectedPrize,
    required this.nextPayoutTo,
  });

  @override
  Widget build(BuildContext context) {
    final Color stripColor;
    final IconData icon;
    final String label;

    if (isItm) {
      stripColor = const Color(0xFF22C55E);
      icon = Icons.paid_rounded;
      label = myProjectedPrize > 0
          ? 'IN THE MONEY · LOCKED ${formatChips(myProjectedPrize)}'
          : 'IN THE MONEY';
    } else if (isOnBubble) {
      stripColor = const Color(0xFFF59E0B);
      icon = Icons.warning_amber_rounded;
      label = 'BUBBLE · 1 from money';
    } else if (nextPayoutTo != null && nextPayoutTo! > 0) {
      stripColor = const Color(0xFF3B82F6);
      icon = Icons.emoji_events_outlined;
      label = '$nextPayoutTo to ITM · top $paidPlaces paid';
    } else {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: stripColor.withValues(alpha: 0.14),
        border: Border(
          top: BorderSide(color: stripColor.withValues(alpha: 0.3)),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, size: 12, color: stripColor),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: stripColor,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HudCell extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  const _HudCell({required this.label, required this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: valueColor ?? Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
