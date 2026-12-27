import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/game_state.dart';
import '../../models/ship.dart';
import '../theme.dart';
import 'ship_painter.dart';

/// Interactive 10×10 naval ocean grid used for Setup placement (tap + drag-and-drop
/// with live ghost preview), Attack Radar, and My Fleet defense monitoring.
class SeaGridWidget extends StatefulWidget {
  const SeaGridWidget({
    super.key,
    required this.visibleShips,
    required this.shots,
    this.onCellTap,
    this.lastShotPos,
    this.highlightedShipType,
    this.isEnemyRadar = false,
    this.interactive = true,
    this.enableShipDragging = false,
    this.unplacedSelectedShip,
    this.placementOrientation = ShipOrientation.horizontal,
    this.onValidatePlacement,
    this.onShipDropped,
    this.onDragActiveChanged,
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

  /// Enables direct drag-and-drop repositioning with live snap-to-grid ghost preview.
  final bool enableShipDragging;

  /// If a ship from the dock is not yet on the grid, dragging on empty water previews/places it.
  final ShipType? unplacedSelectedShip;
  final ShipOrientation placementOrientation;

  final bool Function(ShipType type, GridPos origin, ShipOrientation orientation)?
      onValidatePlacement;
  final void Function(ShipType type, GridPos origin, ShipOrientation orientation)?
      onShipDropped;
  final ValueChanged<bool>? onDragActiveChanged;
  final String? title;

  @override
  State<SeaGridWidget> createState() => _SeaGridWidgetState();
}

class _SeaGridWidgetState extends State<SeaGridWidget> {
  ShipType? _draggingType;
  PlacedShip? _previewShip;
  bool _previewValid = true;
  int _grabRowOffset = 0;
  int _grabColOffset = 0;
  ShipOrientation _dragOrientation = ShipOrientation.horizontal;

  GridPos _clampOrigin(
    ShipType type,
    int row,
    int col,
    ShipOrientation orientation,
  ) {
    final maxRow = orientation == ShipOrientation.vertical
        ? GridPos.boardSize - type.length
        : GridPos.boardSize - 1;
    final maxCol = orientation == ShipOrientation.horizontal
        ? GridPos.boardSize - type.length
        : GridPos.boardSize - 1;
    return GridPos(row.clamp(0, maxRow), col.clamp(0, maxCol));
  }

  GridPos? _posFromLocal(Offset local, double cellW, double cellH) {
    if (cellW <= 0 || cellH <= 0) return null;
    final col = (local.dx / cellW).floor().clamp(0, GridPos.boardSize - 1);
    final row = (local.dy / cellH).floor().clamp(0, GridPos.boardSize - 1);
    return GridPos(row, col);
  }

  void _handlePanStart(DragStartDetails details, double cellW, double cellH) {
    if (!widget.interactive || !widget.enableShipDragging) return;
    final cell = _posFromLocal(details.localPosition, cellW, cellH);
    if (cell == null) return;

    PlacedShip? hit;
    for (final ship in widget.visibleShips) {
      if (ship.occupies(cell)) {
        hit = ship;
        break;
      }
    }

    if (hit != null) {
      final valid = widget.onValidatePlacement
              ?.call(hit.type, hit.origin, hit.orientation) ??
          true;
      setState(() {
        _draggingType = hit!.type;
        _dragOrientation = hit.orientation;
        _grabRowOffset = cell.row - hit.origin.row;
        _grabColOffset = cell.col - hit.origin.col;
        _previewShip = hit;
        _previewValid = valid;
      });
      widget.onDragActiveChanged?.call(true);
      HapticFeedback.selectionClick();
      return;
    }

    // If an unplaced ship is selected, allow drag-to-position on empty water.
    final unplaced = widget.unplacedSelectedShip;
    if (unplaced != null &&
        !widget.visibleShips.any((s) => s.type == unplaced)) {
      final orient = widget.placementOrientation;
      final rowOffset =
          orient == ShipOrientation.vertical ? unplaced.length ~/ 2 : 0;
      final colOffset =
          orient == ShipOrientation.horizontal ? unplaced.length ~/ 2 : 0;
      final origin = _clampOrigin(
        unplaced,
        cell.row - rowOffset,
        cell.col - colOffset,
        orient,
      );
      final valid =
          widget.onValidatePlacement?.call(unplaced, origin, orient) ?? true;
      setState(() {
        _draggingType = unplaced;
        _dragOrientation = orient;
        _grabRowOffset = rowOffset;
        _grabColOffset = colOffset;
        _previewShip =
            PlacedShip(type: unplaced, origin: origin, orientation: orient);
        _previewValid = valid;
      });
      widget.onDragActiveChanged?.call(true);
      HapticFeedback.selectionClick();
    }
  }

  void _handlePanUpdate(DragUpdateDetails details, double cellW, double cellH) {
    final type = _draggingType;
    if (type == null) return;
    final cell = _posFromLocal(details.localPosition, cellW, cellH);
    if (cell == null) return;

    final nextOrigin = _clampOrigin(
      type,
      cell.row - _grabRowOffset,
      cell.col - _grabColOffset,
      _dragOrientation,
    );
    if (_previewShip?.origin == nextOrigin) return;

    final valid = widget.onValidatePlacement
            ?.call(type, nextOrigin, _dragOrientation) ??
        true;
    setState(() {
      _previewShip = PlacedShip(
        type: type,
        origin: nextOrigin,
        orientation: _dragOrientation,
      );
      _previewValid = valid;
    });
    HapticFeedback.selectionClick();
  }

  void _handlePanEnd() {
    final ship = _previewShip;
    final valid = _previewValid;
    final hadDrag = _draggingType != null;
    if (ship != null && valid) {
      widget.onShipDropped?.call(ship.type, ship.origin, ship.orientation);
      HapticFeedback.lightImpact();
    }
    if (hadDrag) {
      setState(() {
        _draggingType = null;
        _previewShip = null;
        _previewValid = true;
      });
      widget.onDragActiveChanged?.call(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shotMap = <GridPos, ShotRecord>{
      for (final s in widget.shots) s.pos: s,
    };
    final sunkPosSet = <GridPos>{};
    for (final s in widget.shots) {
      if (s.outcome == ShotOutcome.sunk) {
        for (final ship in widget.visibleShips) {
          if (ship.occupies(s.pos)) {
            sunkPosSet.addAll(ship.cells);
          }
        }
      }
    }

    final previewCells = _previewShip?.cells.toSet() ?? const <GridPos>{};

    return AspectRatio(
      aspectRatio: 1.0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(4, 6, 8, 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: widget.isEnemyRadar
                ? const [Color(0xFF0A2438), Color(0xFF061522)]
                : const [Color(0xFF0C2A42), Color(0xFF081B2C)],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: widget.isEnemyRadar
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

            final gridStack = Stack(
              children: [
                // Grid background + cells
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Column(
                    children: List.generate(GridPos.boardSize, (row) {
                      return Expanded(
                        child: Row(
                          children: List.generate(GridPos.boardSize, (col) {
                            final pos = GridPos(row, col);
                            final isAlt = (row + col).isOdd;
                            final isPreviewCell = previewCells.contains(pos);
                            return Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: !widget.enableShipDragging &&
                                        widget.interactive &&
                                        widget.onCellTap != null
                                    ? () => widget.onCellTap!(pos)
                                    : null,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: isPreviewCell
                                        ? (_previewValid
                                            ? BattleshipTheme.readyGreen
                                                .withValues(alpha: 0.28)
                                            : BattleshipTheme.hitRed
                                                .withValues(alpha: 0.34))
                                        : (widget.isEnemyRadar
                                            ? (isAlt
                                                ? const Color(0xFF0E2D45)
                                                : const Color(0xFF0B2539))
                                            : (isAlt
                                                ? const Color(0xFF103452)
                                                : const Color(0xFF0D2B44))),
                                    border: Border.all(
                                      color: isPreviewCell
                                          ? (_previewValid
                                              ? BattleshipTheme.readyGreen
                                              : BattleshipTheme.hitRed)
                                          : (widget.isEnemyRadar
                                                  ? BattleshipTheme.sonar
                                                  : BattleshipTheme.gridBorder)
                                              .withValues(
                                            alpha: widget.isEnemyRadar
                                                ? 0.14
                                                : 0.35,
                                          ),
                                      width: isPreviewCell ? 1.2 : 0.55,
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
                ...widget.visibleShips.map((ship) {
                  final isHorizontal =
                      ship.orientation == ShipOrientation.horizontal;
                  final padX = cellW * (isHorizontal ? 0.04 : 0.06);
                  final padY = cellH * (isHorizontal ? 0.06 : 0.04);
                  final left = ship.origin.col * cellW + padX;
                  final top = ship.origin.row * cellH + padY;
                  final width =
                      (isHorizontal ? ship.type.length : 1) * cellW - padX * 2;
                  final height =
                      (isHorizontal ? 1 : ship.type.length) * cellH - padY * 2;
                  final isSunk = ship.cells.every(
                    (c) =>
                        sunkPosSet.contains(c) ||
                        (shotMap[c]?.isHitOrSunk ?? false),
                  );
                  final isHighlighted =
                      widget.highlightedShipType == ship.type;
                  final isBeingDragged = _draggingType == ship.type;

                  return Positioned(
                    left: left,
                    top: top,
                    width: width,
                    height: height,
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: isBeingDragged ? 0.25 : 1.0,
                        child: ShipWidget(
                          type: ship.type,
                          orientation: ship.orientation,
                          isSunk: isSunk,
                          isHighlighted: isHighlighted && !isBeingDragged,
                        ),
                      ),
                    ),
                  );
                }),

                // Live ghost preview ship while dragging
                if (_previewShip != null)
                  Builder(
                    builder: (_) {
                      final ship = _previewShip!;
                      final isHorizontal =
                          ship.orientation == ShipOrientation.horizontal;
                      final padX = cellW * (isHorizontal ? 0.04 : 0.06);
                      final padY = cellH * (isHorizontal ? 0.06 : 0.04);
                      return Positioned(
                        left: ship.origin.col * cellW + padX,
                        top: ship.origin.row * cellH + padY,
                        width: (isHorizontal ? ship.type.length : 1) * cellW -
                            padX * 2,
                        height: (isHorizontal ? 1 : ship.type.length) * cellH -
                            padY * 2,
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: 0.88,
                            child: ShipWidget(
                              type: ship.type,
                              orientation: ship.orientation,
                              isSunk: !_previewValid,
                              isHighlighted: _previewValid,
                            ),
                          ),
                        ),
                      );
                    },
                  ),

                // Shot markers overlay (misses, hits, sunk)
                ...widget.shots.map((shot) {
                  final isLast = widget.lastShotPos == shot.pos;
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
            );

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
                                color: widget.isEnemyRadar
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
                                    color: widget.isEnemyRadar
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
                        child: widget.enableShipDragging && widget.interactive
                            ? GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTapUp: (details) {
                                  final cell = _posFromLocal(
                                    details.localPosition,
                                    cellW,
                                    cellH,
                                  );
                                  if (cell != null) {
                                    widget.onCellTap?.call(cell);
                                  }
                                },
                                onPanStart: (d) =>
                                    _handlePanStart(d, cellW, cellH),
                                onPanUpdate: (d) =>
                                    _handlePanUpdate(d, cellW, cellH),
                                onPanEnd: (_) => _handlePanEnd(),
                                onPanCancel: _handlePanEnd,
                                child: gridStack,
                              )
                            : gridStack,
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
