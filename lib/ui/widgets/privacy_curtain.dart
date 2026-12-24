import 'package:material_ui/material_ui.dart';

import '../../models/game_config.dart';
import '../theme.dart';

/// Hides the active player's fleet and radar in Pass & Play mode
/// so players can hand the phone around without peeking.
class PrivacyCurtain extends StatelessWidget {
  const PrivacyCurtain({
    super.key,
    required this.player,
    required this.subtitle,
    required this.buttonLabel,
    required this.onReveal,
  });

  final PlayerProfile player;
  final String subtitle;
  final String buttonLabel;
  final VoidCallback onReveal;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: BattleshipTheme.abyss.withValues(alpha: 0.97),
      width: double.infinity,
      height: double.infinity,
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 78,
            height: 78,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: BattleshipTheme.sonar.withValues(alpha: 0.14),
              border: Border.all(color: BattleshipTheme.sonar, width: 2.5),
            ),
            child: const Icon(
              Icons.visibility_off_rounded,
              color: BattleshipTheme.sonar,
              size: 36,
            ),
          ),
          const SizedBox(height: 22),
          Text(
            'Pass the phone to',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: BattleshipTheme.mist,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            player.name,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: BattleshipTheme.foam,
                  fontWeight: FontWeight.w900,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: BattleshipTheme.mist,
              fontSize: 13.5,
            ),
          ),
          const SizedBox(height: 28),
          FilledButton.icon(
            onPressed: onReveal,
            style: FilledButton.styleFrom(
              backgroundColor: BattleshipTheme.sonar,
              foregroundColor: BattleshipTheme.abyss,
            ),
            icon: const Icon(Icons.visibility_rounded),
            label: Text(buttonLabel),
          ),
        ],
      ),
    );
  }
}
