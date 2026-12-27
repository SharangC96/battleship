import 'package:material_ui/material_ui.dart';

import '../../models/ship.dart';
import '../theme.dart';
import 'ship_painter.dart';

/// Compact fleet silhouette strip showing which of the 5 standard ships remain afloat vs sunk.
class FleetStatusStrip extends StatelessWidget {
  const FleetStatusStrip({
    super.key,
    required this.label,
    required this.sunkTypes,
    this.hitCounts = const {},
    this.accentColor = BattleshipTheme.sonar,
  });

  final String label;
  final Set<ShipType> sunkTypes;
  final Map<ShipType, int> hitCounts;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final remaining = ShipType.values.length - sunkTypes.length;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: BattleshipTheme.oceanSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BattleshipTheme.gridBorder),
      ),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: accentColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                ),
              ),
              Text(
                '$remaining/5 afloat',
                style: const TextStyle(
                  color: BattleshipTheme.mist,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 4,
              children: ShipType.values.map((ship) {
                final sunk = sunkTypes.contains(ship);
                final hits = hitCounts[ship] ?? 0;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ShipIconWidget(
                      type: ship,
                      height: 11,
                      isSunk: sunk,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(ship.length, (i) {
                        final isDamaged = sunk || i < hits;
                        return Container(
                          width: 6,
                          height: 4,
                          margin: const EdgeInsets.symmetric(horizontal: 0.7),
                          decoration: BoxDecoration(
                            color: sunk
                                ? BattleshipTheme.sunkCrimson
                                : (isDamaged
                                    ? BattleshipTheme.brass
                                    : BattleshipTheme.steelLight),
                            borderRadius: BorderRadius.circular(1),
                          ),
                        );
                      }),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
