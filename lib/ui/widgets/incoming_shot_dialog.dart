import 'package:material_ui/material_ui.dart';

import '../../models/game_state.dart';
import '../../models/ship.dart';
import '../theme.dart';
import 'ship_painter.dart';

/// User choice returned by [IncomingShotDialog].
enum IncomingShotAction {
  dismiss,
  viewMyFleet,
}

/// Dramatic, concise pop-up shown whenever the opponent fires at your fleet.
///
/// Communicates both the shot outcome (MISS / HIT / SUNK + coordinate + ship hit)
/// and whether it is now your turn to fire back.
class IncomingShotDialog extends StatelessWidget {
  const IncomingShotDialog({
    super.key,
    required this.shot,
    required this.opponentName,
    required this.isYourTurn,
    this.hitShipType,
  });

  final ShotRecord shot;
  final String opponentName;
  final bool isYourTurn;
  final ShipType? hitShipType;

  @override
  Widget build(BuildContext context) {
    final (accent, icon, heading) = switch (shot.outcome) {
      ShotOutcome.miss => (
          BattleshipTheme.sonar,
          Icons.water_drop_rounded,
          'MISS!',
        ),
      ShotOutcome.hit => (
          BattleshipTheme.brass,
          Icons.local_fire_department_rounded,
          'HIT!',
        ),
      ShotOutcome.sunk => (
          BattleshipTheme.sunkCrimson,
          Icons.warning_amber_rounded,
          'SHIP SUNK!',
        ),
    };

    final shipForBanner = shot.sunkShip ?? hitShipType;
    final detailLine = switch (shot.outcome) {
      ShotOutcome.miss => '$opponentName missed your fleet.',
      ShotOutcome.hit => shipForBanner != null
          ? 'Your ${shipForBanner.label} took a hit!'
          : 'One of your ships was hit!',
      ShotOutcome.sunk => shipForBanner != null
          ? 'Your ${shipForBanner.label} was sunk!'
          : 'One of your ships was sunk!',
    };

    return Dialog(
      backgroundColor: BattleshipTheme.ocean,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: accent, width: 1.8),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Outcome icon badge
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.withValues(alpha: 0.16),
                  border: Border.all(color: accent, width: 2.2),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.35),
                      blurRadius: 14,
                    ),
                  ],
                ),
                child: Icon(icon, color: accent, size: 34),
              ),
              const SizedBox(height: 14),

              Text(
                heading,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: shot.outcome == ShotOutcome.miss
                      ? BattleshipTheme.sonarLight
                      : (shot.outcome == ShotOutcome.hit
                          ? BattleshipTheme.brassLight
                          : BattleshipTheme.hitRed),
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),

              // Coordinate callout
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                children: [
                  Text(
                    '$opponentName fired at',
                    style: const TextStyle(
                      color: BattleshipTheme.mist,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: BattleshipTheme.abyss,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: accent.withValues(alpha: 0.7)),
                    ),
                    child: Text(
                      shot.pos.label,
                      style: const TextStyle(
                        color: BattleshipTheme.foam,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              Text(
                detailLine,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: BattleshipTheme.foam,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),

              if (shipForBanner != null && shot.isHitOrSunk) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: BattleshipTheme.abyss.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: BattleshipTheme.gridBorder),
                  ),
                  child: ShipIconWidget(
                    type: shipForBanner,
                    height: 18,
                    isSunk: shot.outcome == ShotOutcome.sunk,
                    isHighlighted: shot.outcome == ShotOutcome.hit,
                  ),
                ),
              ],

              const SizedBox(height: 14),

              // Turn indicator pill
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: (isYourTurn
                          ? BattleshipTheme.readyGreen
                          : BattleshipTheme.brass)
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: (isYourTurn
                            ? BattleshipTheme.readyGreen
                            : BattleshipTheme.brass)
                        .withValues(alpha: 0.7),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      isYourTurn
                          ? Icons.gps_fixed_rounded
                          : Icons.hourglass_bottom_rounded,
                      size: 16,
                      color: isYourTurn
                          ? BattleshipTheme.readyGreen
                          : BattleshipTheme.brassLight,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        isYourTurn
                            ? 'Your turn to fire!'
                            : '$opponentName gets another shot',
                        style: TextStyle(
                          color: isYourTurn
                              ? BattleshipTheme.readyGreen
                              : BattleshipTheme.brassLight,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              Row(
                children: [
                  if (shot.isHitOrSunk) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context)
                            .pop(IncomingShotAction.viewMyFleet),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text('My Fleet'),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.of(context)
                          .pop(IncomingShotAction.dismiss),
                      style: FilledButton.styleFrom(
                        backgroundColor: isYourTurn
                            ? BattleshipTheme.sonar
                            : BattleshipTheme.oceanSurface,
                        foregroundColor: isYourTurn
                            ? BattleshipTheme.abyss
                            : BattleshipTheme.foam,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(isYourTurn ? 'Fire Back' : 'OK'),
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
}
