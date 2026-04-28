import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../models/tournament.dart';
import '../services/tournament_service.dart';
import '../services/auth_service.dart';
import '../utils/formatters.dart';
import '../utils/helpers.dart';
import '../widgets/common/mobile_wrapper.dart';
import 'multiplayer_game_screen.dart';

class TournamentWaitingScreen extends StatefulWidget {
  final String tournamentId;
  const TournamentWaitingScreen({super.key, required this.tournamentId});

  @override
  State<TournamentWaitingScreen> createState() =>
      _TournamentWaitingScreenState();
}

class _TournamentWaitingScreenState extends State<TournamentWaitingScreen> {
  final TournamentService _tournamentService = TournamentService();
  final AuthService _authService = AuthService();
  Tournament? _tournament;
  bool _busy = false;
  StreamSubscription? _stateSub;
  StreamSubscription? _seatedSub;
  Timer? _ticker;

  String? get _myUid => _authService.currentUser?.uid;

  @override
  void initState() {
    super.initState();
    _load();
    _stateSub = _tournamentService.stateStream.listen((t) {
      if (t.id != widget.tournamentId) return;
      if (!mounted) return;
      setState(() => _tournament = t);
      _autoNavigateIfPlaying();
    });
    _seatedSub = _tournamentService.seatedStream.listen((data) {
      if (data['tournamentId'] != widget.tournamentId) return;
      _navigateToTable(data['roomId'] as String?);
    });
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _stateSub?.cancel();
    _seatedSub?.cancel();
    _ticker?.cancel();
    _tournamentService.unsubscribe(widget.tournamentId);
    super.dispose();
  }

  Future<void> _load() async {
    final t = await _tournamentService.get(widget.tournamentId);
    if (!mounted) return;
    setState(() => _tournament = t);
    _autoNavigateIfPlaying();
  }

  void _autoNavigateIfPlaying() {
    final t = _tournament;
    if (t == null || _myUid == null) return;
    final me = t.playerFor(_myUid!);
    if (me?.status == 'playing' && me?.currentTableId != null) {
      _navigateToTable(me!.currentTableId);
    }
  }

  void _navigateToTable(String? roomId) {
    if (roomId == null) return;
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => MultiplayerGameScreen(roomId: roomId),
      ),
    );
  }

  Future<void> _register({bool fillBots = false}) async {
    setState(() => _busy = true);
    final result = await _tournamentService.register(
      widget.tournamentId,
      fillBots: fillBots,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!result.success) {
      showFeedback(context, result.error ?? 'Registration failed',
          type: FeedbackType.error);
    } else {
      await _load();
      if (!mounted) return;
      showFeedback(context, 'Registered!', type: FeedbackType.success);
    }
  }

  Future<void> _unregister() async {
    setState(() => _busy = true);
    final result = await _tournamentService.unregister(widget.tournamentId);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!result.success) {
      showFeedback(context, result.error ?? 'Unregister failed',
          type: FeedbackType.error);
    } else {
      await _load();
      if (!mounted) return;
      showFeedback(context, 'Unregistered (refunded)',
          type: FeedbackType.success);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _tournament;
    return MobileWrapper(
      child: Scaffold(
        backgroundColor: const Color(0xFF0A0A0A),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(
            t?.name ?? 'Tournament',
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w700),
          ),
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: SafeArea(
          child: t == null
              ? const Center(child: CircularProgressIndicator())
              : _buildContent(t),
        ),
      ),
    );
  }

  Widget _buildContent(Tournament t) {
    final me = _myUid != null ? t.playerFor(_myUid!) : null;
    final isRegistered = me != null;
    final canRegister = !isRegistered &&
        (t.status == TournamentStatus.scheduled ||
            t.status == TournamentStatus.registering);
    final canUnregister = isRegistered &&
        (t.status == TournamentStatus.scheduled ||
            t.status == TournamentStatus.registering);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCountdown(t),
          const SizedBox(height: 20),
          _buildPrizeCard(t),
          const SizedBox(height: 16),
          _buildCapacityBar(t),
          const SizedBox(height: 16),
          _buildBlindStructure(t),
          const SizedBox(height: 16),
          _buildPayoutStructure(t),
          const SizedBox(height: 16),
          _buildRegisteredPlayers(t),
          const SizedBox(height: 24),
          if (canRegister) _buildRegisterButton(),
          if (canUnregister) _buildUnregisterButton(),
          if (!canRegister && !canUnregister) _buildStatusBanner(t),
        ],
      ),
    );
  }

  Widget _buildCountdown(Tournament t) {
    final remaining = t.scheduledStartTime.difference(DateTime.now());
    final isLive = t.status == TournamentStatus.running ||
        t.status == TournamentStatus.starting;
    final imminent =
        !isLive && remaining.inSeconds > 0 && remaining.inSeconds <= 60;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isLive
              ? [const Color(0xFF7C3AED), const Color(0xFF4338CA)]
              : imminent
                  ? [const Color(0xFFF59E0B), const Color(0xFFDC2626)]
                  : [const Color(0xFF1F1F1F), const Color(0xFF141414)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(
            isLive ? 'TOURNAMENT LIVE' : 'STARTS IN',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.7),
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 8),
          _CountdownText(
            text: isLive
                ? '${t.playersRemaining}/${t.players.length} REMAIN'
                : remaining.inSeconds <= 0
                    ? 'STARTING NOW'
                    : _formatRemaining(remaining),
            pulse: imminent,
          ),
        ],
      ),
    );
  }

  Widget _buildCapacityBar(Tournament t) {
    final capacity = t.maxPlayers > 0
        ? (t.players.length / t.maxPlayers).clamp(0.0, 1.0)
        : 0.0;
    final minPctg = t.maxPlayers > 0 ? (t.minPlayers / t.maxPlayers) : 0.0;
    final reachedMin = t.players.length >= t.minPlayers;
    final needed = (t.minPlayers - t.players.length).clamp(0, t.minPlayers);
    final isLive = t.status == TournamentStatus.running ||
        t.status == TournamentStatus.starting;
    if (isLive) return const SizedBox.shrink();

    return _SectionCard(
      title: 'CAPACITY',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  reachedMin
                      ? 'Ready to start at scheduled time'
                      : 'Needs $needed more to guarantee start',
                  style: TextStyle(
                    color: reachedMin
                        ? const Color(0xFF22C55E)
                        : Colors.white.withValues(alpha: 0.7),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '${t.players.length}/${t.maxPlayers}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(builder: (context, constraints) {
            return SizedBox(
              width: constraints.maxWidth,
              height: 8,
              child: Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  FractionallySizedBox(
                    widthFactor: capacity,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: reachedMin
                              ? const [
                                  Color(0xFF22C55E),
                                  Color(0xFF16A34A),
                                ]
                              : const [
                                  Color(0xFF3B82F6),
                                  Color(0xFF2563EB),
                                ],
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  if (minPctg > 0 && minPctg < 1)
                    Positioned(
                      left: constraints.maxWidth * minPctg - 1,
                      top: -2,
                      bottom: -2,
                      child: Container(
                        width: 2,
                        color: const Color(0xFFFFD700),
                      ),
                    ),
                ],
              ),
            );
          }),
          const SizedBox(height: 6),
          Row(
            children: [
              Container(width: 8, height: 2, color: const Color(0xFFFFD700)),
              const SizedBox(width: 4),
              Text(
                'Min ${t.minPlayers} to start',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPrizeCard(Tournament t) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          _CardStat(
            label: 'Buy-in',
            value: t.buyIn == 0 ? 'FREE' : formatChips(t.buyIn),
          ),
          _CardStat(label: 'Prize Pool', value: formatChips(t.prizePool)),
          _CardStat(
            label: 'Players',
            value: '${t.players.length}/${t.maxPlayers}',
          ),
        ],
      ),
    );
  }

  Widget _buildBlindStructure(Tournament t) {
    if (t.blindStructure.isEmpty) return const SizedBox.shrink();
    final cur = t.activeBlind;
    final isLive = t.status == TournamentStatus.running ||
        t.status == TournamentStatus.starting;

    Duration? timeLeftInLevel;
    double levelProgress = 0;
    if (isLive && cur != null && t.blindLevelStartedAt != null) {
      final start =
          DateTime.fromMillisecondsSinceEpoch(t.blindLevelStartedAt!);
      final end = start.add(Duration(seconds: cur.durationSec));
      final left = end.difference(DateTime.now());
      timeLeftInLevel = left.isNegative ? Duration.zero : left;
      if (cur.durationSec > 0) {
        final elapsed = DateTime.now().difference(start).inSeconds;
        levelProgress = (elapsed / cur.durationSec).clamp(0.0, 1.0);
      }
    }

    final next = cur != null &&
            t.currentBlindLevel + 1 < t.blindStructure.length
        ? t.blindStructure[t.currentBlindLevel + 1]
        : null;

    return _SectionCard(
      title: 'BLIND STRUCTURE',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isLive && cur != null)
            Container(
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFD700).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: const Color(0xFFFFD700).withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color:
                              const Color(0xFFFFD700).withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'NOW · L${cur.level}',
                          style: const TextStyle(
                            color: Color(0xFFFFD700),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${formatChips(cur.smallBlind)} / ${formatChips(cur.bigBlind)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (timeLeftInLevel != null)
                        Text(
                          _formatLevelTime(timeLeftInLevel),
                          style: TextStyle(
                            color: timeLeftInLevel.inSeconds <= 30
                                ? const Color(0xFFEF4444)
                                : Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: levelProgress,
                      minHeight: 3,
                      backgroundColor: Colors.white.withValues(alpha: 0.08),
                      valueColor: const AlwaysStoppedAnimation(
                          Color(0xFFFFD700)),
                    ),
                  ),
                  if (next != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Next · ${formatChips(next.smallBlind)} / ${formatChips(next.bigBlind)}',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.55),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240),
            child: SingleChildScrollView(
              child: Column(
                children: [
                  for (final lvl in t.blindStructure)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 40,
                            child: Text(
                              'L${lvl.level}',
                              style: TextStyle(
                                color: cur?.level == lvl.level
                                    ? const Color(0xFFFFD700)
                                    : Colors.white.withValues(alpha: 0.6),
                                fontWeight: cur?.level == lvl.level
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              '${formatChips(lvl.smallBlind)} / ${formatChips(lvl.bigBlind)}',
                              style: TextStyle(
                                color: cur != null && lvl.level < cur.level
                                    ? Colors.white.withValues(alpha: 0.4)
                                    : Colors.white,
                                decoration: cur != null && lvl.level < cur.level
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                          ),
                          Text(
                            '${(lvl.durationSec / 60).round()}m',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.5),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatLevelTime(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Widget _buildPayoutStructure(Tournament t) {
    if (t.payoutPercentages.isEmpty || t.prizePool == 0) {
      return const SizedBox.shrink();
    }
    final me = _myUid != null ? t.playerFor(_myUid!) : null;
    final isLive = t.status == TournamentStatus.running ||
        t.status == TournamentStatus.starting;
    final myPlace = me?.finishPlace ??
        (isLive && me != null && me.status != 'eliminated'
            ? t.playersRemaining
            : null);

    return _SectionCard(
      title: isLive
          ? 'PAYOUTS · TOP ${t.payoutPercentages.length} PAID'
          : 'PAYOUTS',
      child: Column(
        children: [
          for (int i = 0; i < t.payoutPercentages.length; i++)
            Builder(builder: (_) {
              final place = i + 1;
              final amount =
                  (t.prizePool * t.payoutPercentages[i] / 100).round();
              final isMe = myPlace != null && myPlace == place;
              final isAchieved =
                  isLive && t.playersRemaining < place;
              return Container(
                margin: const EdgeInsets.symmetric(vertical: 2),
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: isMe
                      ? const Color(0xFFFFD700).withValues(alpha: 0.12)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                  border: isMe
                      ? Border.all(
                          color: const Color(0xFFFFD700)
                              .withValues(alpha: 0.4))
                      : null,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 36,
                      child: Text(
                        '$place${_ordinalSuffix(place)}',
                        style: TextStyle(
                          color: isAchieved
                              ? Colors.white.withValues(alpha: 0.35)
                              : place == 1
                                  ? const Color(0xFFFFD700)
                                  : place == 2
                                      ? const Color(0xFFC0C0C0)
                                      : place == 3
                                          ? const Color(0xFFCD7F32)
                                          : Colors.white
                                              .withValues(alpha: 0.7),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Row(
                        children: [
                          Text(
                            formatChips(amount),
                            style: TextStyle(
                              color: isAchieved
                                  ? Colors.white.withValues(alpha: 0.35)
                                  : Colors.white,
                              decoration: isAchieved
                                  ? TextDecoration.lineThrough
                                  : null,
                              fontWeight: isMe
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                          if (isMe) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFD700)
                                    .withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'YOU',
                                style: TextStyle(
                                  color: Color(0xFFFFD700),
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Text(
                      '${t.payoutPercentages[i]}%',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.5),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildRegisteredPlayers(Tournament t) {
    final isLive = t.status == TournamentStatus.running ||
        t.status == TournamentStatus.starting;
    // Live: alive first (alphabetical), then eliminated by best finish.
    // Pre-game: registration order.
    final sorted = List.of(t.players)
      ..sort((a, b) {
        if (isLive) {
          final aOut = a.status == 'eliminated' ? 1 : 0;
          final bOut = b.status == 'eliminated' ? 1 : 0;
          if (aOut != bOut) return aOut - bOut;
          if (a.status == 'eliminated' && b.status == 'eliminated') {
            return (a.finishPlace ?? 999).compareTo(b.finishPlace ?? 999);
          }
          return a.displayName
              .toLowerCase()
              .compareTo(b.displayName.toLowerCase());
        }
        return a.registeredAt.compareTo(b.registeredAt);
      });
    final aliveCount =
        t.players.where((p) => p.status != 'eliminated').length;
    final title = isLive
        ? 'PLAYERS · $aliveCount LEFT / ${t.players.length}'
        : 'REGISTERED (${t.players.length})';

    return _SectionCard(
      title: title,
      child: t.players.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                children: [
                  Icon(Icons.group_add_rounded,
                      color: Colors.white.withValues(alpha: 0.3), size: 32),
                  const SizedBox(height: 8),
                  Text(
                    'Be the first to register!',
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.5),
                        fontSize: 14),
                  ),
                ],
              ),
            )
          : Wrap(
              spacing: 8,
              runSpacing: 8,
              children: sorted.map((p) {
                final isMe = p.uid == _myUid;
                final isOut = p.status == 'eliminated';
                final isPlaying = p.status == 'playing';
                return Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: isMe
                        ? const Color(0xFFFFD700).withValues(alpha: 0.18)
                        : Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isMe
                          ? const Color(0xFFFFD700).withValues(alpha: 0.5)
                          : Colors.transparent,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isOut) ...[
                        Icon(Icons.cancel_rounded,
                            size: 12,
                            color: Colors.white.withValues(alpha: 0.4)),
                        const SizedBox(width: 4),
                      ] else if (isPlaying) ...[
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: Color(0xFF22C55E),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        p.displayName,
                        style: TextStyle(
                            color: isOut
                                ? Colors.white.withValues(alpha: 0.4)
                                : Colors.white,
                            fontSize: 12,
                            decoration: isOut
                                ? TextDecoration.lineThrough
                                : null,
                            fontWeight: FontWeight.w600),
                      ),
                      if (isOut && p.finishPlace != null) ...[
                        const SizedBox(width: 4),
                        Text(
                          '#${p.finishPlace}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.35),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                      if (isOut && p.prizeAwarded > 0) ...[
                        const SizedBox(width: 4),
                        Text(
                          '· ${formatChips(p.prizeAwarded)}',
                          style: const TextStyle(
                            color: Color(0xFF22C55E),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }).toList(),
            ),
    );
  }

  Widget _buildRegisterButton() {
    return Column(
      children: [
        _PrimaryButton(
          label: _busy ? 'REGISTERING...' : 'REGISTER',
          onTap: _busy ? null : () => _register(),
          color: const Color(0xFF22C55E),
        ),
        if (kDebugMode || !kReleaseMode) ...[
          const SizedBox(height: 8),
          _PrimaryButton(
            label: 'REGISTER + FILL BOTS',
            onTap: _busy ? null : () => _register(fillBots: true),
            color: const Color(0xFF6366F1),
          ),
        ],
      ],
    );
  }

  Widget _buildUnregisterButton() {
    return _PrimaryButton(
      label: _busy ? 'UNREGISTERING...' : 'UNREGISTER',
      onTap: _busy ? null : _unregister,
      color: const Color(0xFFEF4444),
    );
  }

  Widget _buildStatusBanner(Tournament t) {
    String msg;
    switch (t.status) {
      case TournamentStatus.starting:
        msg = 'Tournament is starting...';
        break;
      case TournamentStatus.running:
        msg = 'Tournament in progress';
        break;
      case TournamentStatus.finished:
        msg = 'Tournament finished';
        break;
      case TournamentStatus.cancelled:
        msg = 'Tournament cancelled';
        break;
      default:
        msg = 'Registration unavailable';
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        child: Text(
          msg,
          style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8), fontSize: 14),
        ),
      ),
    );
  }
}

class _CountdownText extends StatefulWidget {
  final String text;
  final bool pulse;
  const _CountdownText({required this.text, required this.pulse});

  @override
  State<_CountdownText> createState() => _CountdownTextState();
}

class _CountdownTextState extends State<_CountdownText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textStyle = const TextStyle(
      color: Colors.white,
      fontSize: 32,
      fontWeight: FontWeight.w800,
      letterSpacing: 1,
    );

    if (!widget.pulse) {
      return Text(widget.text, style: textStyle);
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Transform.scale(
        scale: 1 + _controller.value * 0.06,
        child: Text(widget.text, style: textStyle),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;
  const _SectionCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _CardStat extends StatelessWidget {
  final String label;
  final String value;
  const _CardStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final Color color;
  const _PrimaryButton({required this.label, required this.onTap, required this.color});

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: disabled ? color.withValues(alpha: 0.3) : color,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
        ),
      ),
    );
  }
}

String _formatRemaining(Duration d) {
  if (d.inHours >= 1) return '${d.inHours}h ${d.inMinutes % 60}m';
  if (d.inMinutes >= 1) return '${d.inMinutes}m ${d.inSeconds % 60}s';
  return '${d.inSeconds}s';
}

String _ordinalSuffix(int n) {
  if (n >= 11 && n <= 13) return 'th';
  switch (n % 10) {
    case 1:
      return 'st';
    case 2:
      return 'nd';
    case 3:
      return 'rd';
    default:
      return 'th';
  }
}
