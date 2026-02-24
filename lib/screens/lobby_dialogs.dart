import 'package:flutter/material.dart';
import '../models/stake_level.dart';
import '../utils/helpers.dart';
import '../utils/responsive_utils.dart';
import 'lobby_widgets.dart';

void showCashGameDialog(
  BuildContext context, {
  required List<StakeLevel> stakes,
  required Future<void> Function(StakeLevel) onJoin,
}) {
  showDialog(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: const Color(0xFF1A1A1A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Container(
        width: ResponsiveUtils.dialogWidth(context, maxWidth: 340),
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('\u{1F4B0}', style: TextStyle(fontSize: 28)),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Cash Games',
                    style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close, color: Colors.white.withValues(alpha: 0.5)),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text('Select your stakes', style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 14)),
            const SizedBox(height: 16),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: stakes.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final stake = stakes[index];
                  return StakeLevelCard(
                    stake: stake,
                    onTap: () {
                      Navigator.pop(context);
                      onJoin(stake);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

void showSitAndGoDialog(
  BuildContext context, {
  required List<SitAndGoBuyIn> buyIns,
  required Future<void> Function(SitAndGoBuyIn) onJoin,
}) {
  showDialog(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: const Color(0xFF1A1A1A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Container(
        width: ResponsiveUtils.dialogWidth(context, maxWidth: 340),
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('\u{1F3C6}', style: TextStyle(fontSize: 28)),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Sit & Go',
                    style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close, color: Colors.white.withValues(alpha: 0.5)),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '6 players \u2022 Winner takes all',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 14),
            ),
            const SizedBox(height: 16),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: buyIns.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final buyIn = buyIns[index];
                  return SitAndGoCard(
                    buyIn: buyIn,
                    onTap: () {
                      Navigator.pop(context);
                      onJoin(buyIn);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

void showTournamentDetailsDialog(BuildContext context, String tournamentId) {
  final tournaments = {
    'daily_freeroll': {
      'title': 'Daily Freeroll',
      'prize': '10,000',
      'buyIn': 'FREE',
      'players': '24/100',
      'startsIn': '15 min',
      'blinds': '10 min levels',
      'structure': 'No Limit Hold\'em',
    },
    'high_roller': {
      'title': 'High Roller',
      'prize': '500,000',
      'buyIn': '50,000',
      'players': '8/20',
      'startsIn': '1 hr',
      'blinds': '15 min levels',
      'structure': 'No Limit Hold\'em',
    },
    'weekend_major': {
      'title': 'Weekend Major',
      'prize': '1,000,000',
      'buyIn': '10,000',
      'players': '156/500',
      'startsIn': 'Sat 8PM',
      'blinds': '20 min levels',
      'structure': 'No Limit Hold\'em',
    },
  };

  final t = tournaments[tournamentId]!;

  showDialog(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: const Color(0xFF1A1A1A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Container(
        width: ResponsiveUtils.dialogWidth(context, maxWidth: 340),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFFD4AF37), Color(0xFFB8860B)]),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Center(child: Text('\u{1F3C6}', style: TextStyle(fontSize: 26))),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t['title']!,
                        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        t['structure']!,
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close, color: Colors.white.withValues(alpha: 0.5)),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _tournamentInfoRow('Prize Pool', '\u{1FA99} ${t['prize']}'),
            _tournamentInfoRow('Buy-in', t['buyIn']!),
            _tournamentInfoRow('Players', t['players']!),
            _tournamentInfoRow('Starts', t['startsIn']!),
            _tournamentInfoRow('Blind Levels', t['blinds']!),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Cancel', style: TextStyle(color: Colors.white)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      showFeedback(context, 'Registered for tournament!', type: FeedbackType.success);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4CAF50),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text(
                      'Register',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _tournamentInfoRow(String label, String value) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 14)),
        Text(
          value,
          style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}
