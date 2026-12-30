import 'package:material_ui/material_ui.dart';

import '../../models/game_state.dart';
import '../theme.dart';

/// Post-game naval statistics card comparing both admirals (mirrors Sequent's GameStatsCard).
class GameStatsCard extends StatelessWidget {
  const GameStatsCard({super.key, required this.state});

  final GameState state;

  static String formatDurationMs(int ms) {
    if (ms <= 0) return '—';
    final totalSeconds = (ms / 1000).round();
    if (totalSeconds >= 60) {
      final mins = totalSeconds ~/ 60;
      final secs = (totalSeconds % 60).toString().padLeft(2, '0');
      return '${mins}m ${secs}s';
    }
    return '${(ms / 1000).toStringAsFixed(1)}s';
  }

  static String formatAvgMs(double ms) {
    if (ms <= 0) return '—';
    return '${(ms / 1000).toStringAsFixed(1)}s';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BattleshipTheme.abyss,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: BattleshipTheme.gridBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.bar_chart_rounded, color: BattleshipTheme.brass, size: 16),
              SizedBox(width: 6),
              Text(
                'BATTLE STATS',
                style: TextStyle(
                  color: BattleshipTheme.brassLight,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: const [
              Expanded(
                flex: 3,
                child: Text(
                  'ADMIRAL',
                  style: TextStyle(
                    color: BattleshipTheme.mist,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              _HeaderCell('SHOTS'),
              _HeaderCell('HIT%'),
              _HeaderCell('SUNK'),
              _HeaderCell('STREAK'),
              _HeaderCell('AVG'),
            ],
          ),
          const Divider(height: 12, color: BattleshipTheme.gridBorder),
          ...state.config.players.map((player) {
            final stats = state.playerStats[player.id] ?? const PlayerStats();
            final isWinner = state.winnerId == player.id;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            player.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isWinner
                                  ? BattleshipTheme.brassLight
                                  : BattleshipTheme.foam,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                        if (isWinner)
                          const Padding(
                            padding: EdgeInsets.only(left: 4),
                            child: Icon(
                              Icons.emoji_events_rounded,
                              size: 13,
                              color: BattleshipTheme.brass,
                            ),
                          ),
                      ],
                    ),
                  ),
                  _ValueCell('${stats.shotsFired}'),
                  _ValueCell('${stats.accuracyPercent.round()}%'),
                  _ValueCell('${stats.shipsSunk}'),
                  _ValueCell('${stats.longestStreak}'),
                  _ValueCell(formatAvgMs(stats.averageTurnMs)),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _HeaderCell extends StatelessWidget {
  const _HeaderCell(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: 2,
      child: Text(
        text,
        textAlign: TextAlign.right,
        style: const TextStyle(
          color: BattleshipTheme.mist,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _ValueCell extends StatelessWidget {
  const _ValueCell(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: 2,
      child: Text(
        text,
        textAlign: TextAlign.right,
        style: const TextStyle(
          color: BattleshipTheme.foam,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
