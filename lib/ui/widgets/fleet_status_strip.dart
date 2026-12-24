import 'package:material_ui/material_ui.dart';

import '../../models/ship.dart';
import '../theme.dart';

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
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(ship.length, (i) {
                        final isDamaged = sunk || i < hits;
                        return Container(
                          width: 7,
                          height: 7,
                          margin: const EdgeInsets.symmetric(horizontal: 0.9),
                          decoration: BoxDecoration(
                            color: sunk
                                ? BattleshipTheme.sunkCrimson
                                : (isDamaged
                                    ? BattleshipTheme.brass
                                    : BattleshipTheme.steelLight),
                            borderRadius: BorderRadius.circular(1.5),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      ship.shortLabel,
                      style: TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w700,
                        decoration: sunk ? TextDecoration.lineThrough : null,
                        color: sunk
                            ? BattleshipTheme.hitRed
                            : BattleshipTheme.mist,
                      ),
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
