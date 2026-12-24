import 'package:material_ui/material_ui.dart';

import '../../models/game_state.dart';
import '../theme.dart';

/// Compact scrollable ledger of recent shots fired during battle (mirrors Sequent's MoveLedgerWidget).
class BattleLogWidget extends StatelessWidget {
  const BattleLogWidget({
    super.key,
    required this.state,
    this.maxVisible = 6,
  });

  final GameState state;
  final int maxVisible;

  @override
  Widget build(BuildContext context) {
    final recent = state.shots.reversed.take(maxVisible).toList();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: BattleshipTheme.oceanDark,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: BattleshipTheme.gridBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                Icons.history_rounded,
                size: 14,
                color: BattleshipTheme.sonar,
              ),
              const SizedBox(width: 6),
              const Text(
                'RECENT SALVOS',
                style: TextStyle(
                  color: BattleshipTheme.mist,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                ),
              ),
              const Spacer(),
              Text(
                '${state.shots.length} total',
                style: const TextStyle(
                  color: BattleshipTheme.mist,
                  fontSize: 10.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (recent.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 4),
              child: Text(
                'No shots fired yet. Select a coordinate on enemy waters!',
                style: TextStyle(
                  color: BattleshipTheme.mist,
                  fontSize: 12,
                ),
              ),
            )
          else
            ...recent.map((shot) {
              final shooter = state.playerById(shot.shooterId).name;
              final badgeColor = switch (shot.outcome) {
                ShotOutcome.miss => BattleshipTheme.steel,
                ShotOutcome.hit => BattleshipTheme.brass,
                ShotOutcome.sunk => BattleshipTheme.sunkCrimson,
              };
              final outcomeLabel = switch (shot.outcome) {
                ShotOutcome.miss => 'MISS',
                ShotOutcome.hit => 'HIT',
                ShotOutcome.sunk => 'SUNK ${shot.sunkShip?.label.toUpperCase() ?? ''}',
              };
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2.5),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: BattleshipTheme.oceanSurface,
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: BattleshipTheme.gridBorder),
                      ),
                      child: Text(
                        shot.pos.label,
                        style: const TextStyle(
                          color: BattleshipTheme.foam,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        shooter,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: BattleshipTheme.foam,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: badgeColor, width: 0.9),
                      ),
                      child: Text(
                        outcomeLabel,
                        style: TextStyle(
                          color: shot.outcome == ShotOutcome.miss
                              ? BattleshipTheme.mist
                              : badgeColor,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                        ),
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
}
