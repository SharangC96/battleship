import 'package:material_ui/material_ui.dart';

import '../../models/game_state.dart';
import '../../models/ship.dart';
import '../theme.dart';

/// Interactive 10×10 naval ocean grid used for Setup placement, Attack Radar,
/// and My Fleet defense monitoring.
class SeaGridWidget extends StatelessWidget {
  const SeaGridWidget({
    super.key,
    required this.visibleShips,
    required this.shots,
    this.onCellTap,
    this.lastShotPos,
    this.highlightedShipType,
    this.isEnemyRadar = false,
    this.interactive = true,
    this.title,
  });

  /// Ships to render on this grid (own fleet, sunk enemy ships, or full reveal at game over).
  final List<PlacedShip> visibleShips;

  /// Shots fired against this grid.
  final List<ShotRecord> shots;

  final ValueChanged<GridPos>? onCellTap;
  final GridPos? lastShotPos;
  final ShipType? highlightedShipType;
  final bool isEnemyRadar;
  final bool interactive;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final shotMap = <GridPos, ShotRecord>{
      for (final s in shots) s.pos: s,
    };
    final sunkPosSet = <GridPos>{};
    for (final s in shots) {
      if (s.outcome == ShotOutcome.sunk) {
        for (final ship in visibleShips) {
          if (ship.occupies(s.pos)) {
            sunkPosSet.addAll(ship.cells);
          }
        }
      }
    }

    return AspectRatio(
      aspectRatio: 1.0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(4, 6, 8, 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isEnemyRadar
                ? const [Color(0xFF0A2438), Color(0xFF061522)]
                : const [Color(0xFF0C2A42), Color(0xFF081B2C)],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isEnemyRadar
                ? BattleshipTheme.sonar.withValues(alpha: 0.45)
                : BattleshipTheme.gridBorder,
            width: 1.4,
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final axisSize = (constraints.maxWidth * 0.068).clamp(16.0, 24.0);
            final boardWidth = constraints.maxWidth - axisSize;
            final boardHeight = constraints.maxHeight - axisSize;
            final cellW = boardWidth / GridPos.boardSize;
            final cellH = boardHeight / GridPos.boardSize;

            return Column(
              children: [
                // Column labels A–J
                SizedBox(
                  height: axisSize,
                  child: Row(
                    children: [
                      SizedBox(width: axisSize),
                      ...List.generate(GridPos.boardSize, (col) {
                        return Expanded(
                          child: Center(
                            child: Text(
                              GridPos.colLabels[col],
                              style: TextStyle(
                                color: isEnemyRadar
                                    ? BattleshipTheme.sonarLight
                                    : BattleshipTheme.mist,
                                fontSize: (axisSize * 0.52).clamp(9.0, 11.5),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                // Rows 1–10 + grid surface
                Expanded(
                  child: Row(
                    children: [
                      SizedBox(
                        width: axisSize,
                        child: Column(
                          children: List.generate(GridPos.boardSize, (row) {
                            return Expanded(
                              child: Center(
                                child: Text(
                                  '${row + 1}',
                                  style: TextStyle(
                                    color: isEnemyRadar
                                        ? BattleshipTheme.sonarLight
                                        : BattleshipTheme.mist,
                                    fontSize: (axisSize * 0.5).clamp(8.5, 11.0),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                      Expanded(
                        child: Stack(
                          children: [
                            // Grid background + cells
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: Column(
                                children: List.generate(GridPos.boardSize, (row) {
                                  return Expanded(
                                    child: Row(
                                      children:
                                          List.generate(GridPos.boardSize, (col) {
                                        final pos = GridPos(row, col);
                                        final isAlt = (row + col).isOdd;
                                        return Expanded(
                                          child: GestureDetector(
                                            behavior: HitTestBehavior.opaque,
                                            onTap: interactive && onCellTap != null
                                                ? () => onCellTap!(pos)
                                                : null,
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: isEnemyRadar
                                                    ? (isAlt
                                                        ? const Color(0xFF0E2D45)
                                                        : const Color(0xFF0B2539))
                                                    : (isAlt
                                                        ? const Color(0xFF103452)
                                                        : const Color(0xFF0D2B44)),
                                                border: Border.all(
                                                  color: (isEnemyRadar
                                                          ? BattleshipTheme.sonar
                                                          : BattleshipTheme
                                                              .gridBorder)
                                                      .withValues(
                                                    alpha: isEnemyRadar
                                                        ? 0.14
                                                        : 0.35,
                                                  ),
                                                  width: 0.55,
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                      }),
                                    ),
                                  );
                                }),
                              ),
                            ),

                            // Ship hulls overlay
                            ...visibleShips.map((ship) {
                              final isHorizontal =
                                  ship.orientation == ShipOrientation.horizontal;
                              final padX = cellW * 0.12;
                              final padY = cellH * 0.12;
                              final left = ship.origin.col * cellW + padX;
                              final top = ship.origin.row * cellH + padY;
                              final width =
                                  (isHorizontal ? ship.type.length : 1) * cellW -
                                      padX * 2;
                              final height =
                                  (isHorizontal ? 1 : ship.type.length) * cellH -
                                      padY * 2;
                              final isSunk = ship.cells.every(
                                (c) =>
                                    sunkPosSet.contains(c) ||
                                    (shotMap[c]?.isHitOrSunk ?? false),
                              );
                              final isHighlighted =
                                  highlightedShipType == ship.type;

                              return Positioned(
                                left: left,
                                top: top,
                                width: width,
                                height: height,
                                child: IgnorePointer(
                                  child: Container(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: isHorizontal
                                            ? Alignment.topCenter
                                            : Alignment.centerLeft,
                                        end: isHorizontal
                                            ? Alignment.bottomCenter
                                            : Alignment.centerRight,
                                        colors: isSunk
                                            ? const [
                                                Color(0xFF991B1B),
                                                Color(0xFF5C1111),
                                              ]
                                            : const [
                                                Color(0xFF8AA0B8),
                                                Color(0xFF475569),
                                              ],
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        (isHorizontal ? height : width) * 0.45,
                                      ),
                                      border: Border.all(
                                        color: isHighlighted
                                            ? BattleshipTheme.brass
                                            : (isSunk
                                                ? BattleshipTheme.hitRed
                                                : BattleshipTheme.foam
                                                    .withValues(alpha: 0.45)),
                                        width: isHighlighted ? 2.2 : 1.2,
                                      ),
                                      boxShadow: isSunk
                                          ? [
                                              BoxShadow(
                                                color: BattleshipTheme.sunkCrimson
                                                    .withValues(alpha: 0.35),
                                                blurRadius: 6,
                                              ),
                                            ]
                                          : null,
                                    ),
                                    child: Center(
                                      child: Text(
                                        ship.type.shortLabel,
                                        style: TextStyle(
                                          color: BattleshipTheme.foam
                                              .withValues(alpha: 0.9),
                                          fontSize:
                                              (cellW.clamp(18.0, 44.0) * 0.32),
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),

                            // Shot markers overlay (misses, hits, sunk)
                            ...shots.map((shot) {
                              final isLast = lastShotPos == shot.pos;
                              return Positioned(
                                left: shot.pos.col * cellW,
                                top: shot.pos.row * cellH,
                                width: cellW,
                                height: cellH,
                                child: IgnorePointer(
                                  child: _ShotMarker(
                                    outcome: shot.outcome,
                                    isLast: isLast,
                                    cellSize: cellW,
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ShotMarker extends StatelessWidget {
  const _ShotMarker({
    required this.outcome,
    required this.isLast,
    required this.cellSize,
  });

  final ShotOutcome outcome;
  final bool isLast;
  final double cellSize;

  @override
  Widget build(BuildContext context) {
    final isMiss = outcome == ShotOutcome.miss;
    final coreSize = cellSize * (isMiss ? 0.34 : 0.48);

    return Stack(
      alignment: Alignment.center,
      children: [
        if (isLast)
          Container(
            width: cellSize * 0.9,
            height: cellSize * 0.9,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: isMiss
                    ? BattleshipTheme.sonarLight
                    : BattleshipTheme.brassLight,
                width: 2.0,
              ),
            ),
          ),
        if (isMiss)
          Container(
            width: coreSize,
            height: coreSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: BattleshipTheme.missSplash.withValues(alpha: 0.28),
              border: Border.all(
                color: BattleshipTheme.missSplash.withValues(alpha: 0.85),
                width: 1.6,
              ),
            ),
          )
        else
          Container(
            width: coreSize,
            height: coreSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(
                colors: [
                  Color(0xFFFDE047),
                  Color(0xFFEF4444),
                  Color(0xFF991B1B),
                ],
              ),
              border: Border.all(
                color: BattleshipTheme.foam.withValues(alpha: 0.75),
                width: 1.1,
              ),
              boxShadow: [
                BoxShadow(
                  color: BattleshipTheme.hitRed.withValues(alpha: 0.65),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
