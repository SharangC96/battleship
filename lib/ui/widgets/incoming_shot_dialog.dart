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

/// Concise, auto-dismissing pop-up shown whenever the opponent fires at your fleet.
///
/// Uses outcome-weighted durations (`MISS`: 1.2s, `HIT`: 1.8s, `SHIP SUNK`: 2.5s),
/// a shrinking progress bar, tap-anywhere-to-dismiss, and a prominent `YOUR TURN`
/// callout when control passes to you.
class IncomingShotDialog extends StatefulWidget {
  const IncomingShotDialog({
    super.key,
    required this.shot,
    required this.opponentName,
    required this.isYourTurn,
    this.hitShipType,
    this.autoDismissDuration,
  });

  final ShotRecord shot;
  final String opponentName;
  final bool isYourTurn;
  final ShipType? hitShipType;
  final Duration? autoDismissDuration;

  static Duration autoDismissDurationFor(ShotOutcome outcome) => switch (outcome) {
        ShotOutcome.miss => const Duration(milliseconds: 1200),
        ShotOutcome.hit => const Duration(milliseconds: 1800),
        ShotOutcome.sunk => const Duration(milliseconds: 2500),
      };

  @override
  State<IncomingShotDialog> createState() => _IncomingShotDialogState();
}

class _IncomingShotDialogState extends State<IncomingShotDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _timerController;
  bool _popped = false;

  @override
  void initState() {
    super.initState();
    final duration = widget.autoDismissDuration ??
        IncomingShotDialog.autoDismissDurationFor(widget.shot.outcome);
    _timerController = AnimationController(vsync: this, duration: duration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _dismiss(IncomingShotAction.dismiss);
        }
      })
      ..forward();
  }

  void _dismiss(IncomingShotAction action) {
    if (_popped || !mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;
    _popped = true;
    Navigator.of(context).pop(action);
  }

  @override
  void dispose() {
    _timerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shot = widget.shot;
    final opponentName = widget.opponentName;
    final isYourTurn = widget.isYourTurn;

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

    final shipForBanner = shot.sunkShip ?? widget.hitShipType;
    final detailLine = switch (shot.outcome) {
      ShotOutcome.miss => '$opponentName missed your fleet.',
      ShotOutcome.hit => shipForBanner != null
          ? 'Your ${shipForBanner.label} took a hit!'
          : 'One of your ships was hit!',
      ShotOutcome.sunk => shipForBanner != null
          ? 'Your ${shipForBanner.label} was sunk!'
          : 'One of your ships was sunk!',
    };

    final turnColor =
        isYourTurn ? BattleshipTheme.readyGreen : BattleshipTheme.brassLight;

    return Dialog(
      backgroundColor: BattleshipTheme.ocean,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: accent, width: 1.8),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 330),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _dismiss(IncomingShotAction.dismiss),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Outcome icon badge
                    Container(
                      width: 60,
                      height: 60,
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
                      child: Icon(icon, color: accent, size: 30),
                    ),
                    const SizedBox(height: 12),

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

                    // Prominent turn banner
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: turnColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: turnColor.withValues(alpha: 0.78),
                          width: 1.4,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isYourTurn
                                ? Icons.gps_fixed_rounded
                                : Icons.hourglass_bottom_rounded,
                            size: 18,
                            color: turnColor,
                          ),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              isYourTurn
                                  ? 'YOUR TURN'
                                  : '$opponentName shoots again',
                              style: TextStyle(
                                color: turnColor,
                                fontSize: isYourTurn ? 16 : 13.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: isYourTurn ? 1.4 : 0.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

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
                            fontSize: 13,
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
                            border: Border.all(
                              color: accent.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Text(
                            shot.pos.label,
                            style: const TextStyle(
                              color: BattleshipTheme.foam,
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    Text(
                      detailLine,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: BattleshipTheme.foam,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    if (shipForBanner != null && shot.isHitOrSunk) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: BattleshipTheme.abyss.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: BattleshipTheme.gridBorder),
                        ),
                        child: ShipIconWidget(
                          type: shipForBanner,
                          height: 17,
                          isSunk: shot.outcome == ShotOutcome.sunk,
                          isHighlighted: shot.outcome == ShotOutcome.hit,
                        ),
                      ),
                    ],

                    if (shot.isHitOrSunk) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _dismiss(IncomingShotAction.viewMyFleet),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                        ),
                        icon: const Icon(Icons.directions_boat_rounded, size: 16),
                        label: const Text('My Fleet'),
                      ),
                    ],
                  ],
                ),
              ),

              // Shrinking auto-dismiss timer bar
              SizedBox(
                height: 4,
                width: double.infinity,
                child: ColoredBox(
                  color: BattleshipTheme.abyss,
                  child: AnimatedBuilder(
                    animation: _timerController,
                    builder: (_, _) {
                      final remaining =
                          (1.0 - _timerController.value).clamp(0.0, 1.0);
                      return Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: remaining,
                          heightFactor: 1.0,
                          child: ColoredBox(color: accent),
                        ),
                      );
                    },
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
