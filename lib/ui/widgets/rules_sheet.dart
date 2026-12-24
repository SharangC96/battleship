import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Compact modal guide covering standard Battleship rules, optional house rules,
/// and offline Bluetooth Classic multiplayer.
class RulesSheet extends StatelessWidget {
  const RulesSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: BattleshipTheme.ocean,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: BattleshipTheme.gridBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'How to Play Battleship',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: BattleshipTheme.foam,
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 14),
            _section(
              Icons.directions_boat_rounded,
              'Standard Fleet (10×10 Grid)',
              'Each admiral commands 5 ships totaling 17 squares:\n'
                  '• Carrier (5)  • Battleship (4)\n'
                  '• Cruiser (3)  • Submarine (3)  • Destroyer (2)',
            ),
            _section(
              Icons.grid_on_rounded,
              'Setup Phase',
              'Place all 5 ships horizontally or vertically inside columns A–J and rows 1–10 without overlapping. '
                  'Use Randomize for a quick layout, then tap Ready to lock in your fleet. Ships are strictly hidden from your opponent.',
            ),
            _section(
              Icons.gps_fixed_rounded,
              'Battle Phase & Victory',
              'Players alternate firing 1 shot per turn at an un-targeted coordinate on enemy waters. '
                  'Shots report MISS, HIT, or SUNK (when every square of a ship is hit). '
                  'Sink all 5 enemy ships first to win!',
            ),
            _section(
              Icons.tune_rounded,
              'Optional House Rules',
              '• Extra shot on hit: Keep firing until you miss (off by default for standard rules).\n'
                  '• No adjacent ships: Prevent ships from touching even diagonally.\n'
                  '• Reveal sunk ship outline: Shows the full sunk hull silhouette on enemy radar.',
            ),
            _section(
              Icons.bluetooth_rounded,
              'Offline Bluetooth Play',
              'One phone hosts and the second joins over Bluetooth Classic (RFCOMM) — zero internet or Google Play Services required. '
                  'Anti-peek sync ensures un-sunk enemy ship coordinates are never sent over Bluetooth until sunk or game over. '
                  'Tip: If scanning finds nothing, pair the two phones once in Android Bluetooth settings and tap Host/Join again.',
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(IconData icon, String title, String body) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: BattleshipTheme.abyss,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: BattleshipTheme.gridBorder),
            ),
            child: Icon(icon, color: BattleshipTheme.sonar, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: BattleshipTheme.foam,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: const TextStyle(
                    color: BattleshipTheme.mist,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
