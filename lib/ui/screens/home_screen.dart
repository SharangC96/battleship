import 'package:material_ui/material_ui.dart';

import '../../multiplayer/game_controller.dart';
import '../theme.dart';
import '../widgets/rules_sheet.dart';
import 'lobby_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.controller});

  final GameController controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.controller.localName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _openLobby() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LobbyScreen(controller: widget.controller),
      ),
    );
  }

  void _showRules() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const RulesSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final rules = c.rules;
        return Scaffold(
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF0D2E4A),
                  BattleshipTheme.abyss,
                  Color(0xFF030B13),
                ],
              ),
            ),
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 20,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Fleet emblem dots
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _miniFleetBar(5),
                            const SizedBox(width: 6),
                            _miniFleetBar(4),
                            const SizedBox(width: 6),
                            _miniFleetBar(3),
                            const SizedBox(width: 6),
                            _miniFleetBar(3),
                            const SizedBox(width: 6),
                            _miniFleetBar(2),
                          ],
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'BATTLESHIP',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: BattleshipTheme.foam,
                            fontSize: 38,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Classic 10×10 Naval Combat • Offline Bluetooth & Pass & Play',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: BattleshipTheme.mist,
                            fontSize: 13,
                            letterSpacing: 0.3,
                          ),
                        ),
                        const SizedBox(height: 26),

                        // Player name card
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: TextField(
                              controller: _nameController,
                              style: const TextStyle(color: BattleshipTheme.foam),
                              decoration: InputDecoration(
                                labelText: 'Your display name',
                                labelStyle: const TextStyle(
                                  color: BattleshipTheme.mist,
                                ),
                                prefixIcon: const Icon(
                                  Icons.anchor_rounded,
                                  color: BattleshipTheme.sonar,
                                ),
                                filled: true,
                                fillColor: BattleshipTheme.abyss,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              onChanged: c.setLocalName,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Primary actions
                        FilledButton.icon(
                          onPressed: () {
                            c.setLocalName(_nameController.text);
                            c.startBluetoothHost(hostName: _nameController.text);
                            _openLobby();
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: BattleshipTheme.sonar,
                            foregroundColor: BattleshipTheme.abyss,
                          ),
                          icon: const Icon(Icons.bluetooth_audio_rounded),
                          label: const Text('Host Bluetooth Game'),
                        ),
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          onPressed: () {
                            c.setLocalName(_nameController.text);
                            c.prepareBluetoothJoin(
                              playerName: _nameController.text,
                            );
                            _openLobby();
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF2563EB),
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.bluetooth_searching_rounded),
                          label: const Text('Join Bluetooth Game'),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () {
                            c.setLocalName(_nameController.text);
                            c.preparePassAndPlay();
                            _openLobby();
                          },
                          icon: const Icon(
                            Icons.people_alt_rounded,
                            color: BattleshipTheme.brass,
                          ),
                          label: const Text('Pass & Play (1 Device, 2 Players)'),
                        ),
                        const SizedBox(height: 18),

                        // Rules options card
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Row(
                                  children: [
                                    Icon(
                                      Icons.tune_rounded,
                                      color: BattleshipTheme.brass,
                                      size: 18,
                                    ),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'House Rules (Standard Defaults)',
                                        style: TextStyle(
                                          color: BattleshipTheme.foam,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                _ruleSwitch(
                                  title: 'Extra shot on hit',
                                  subtitle:
                                      'Off = standard alternating 1-shot turns',
                                  value: rules.extraShotOnHit,
                                  onChanged: (v) => c.updateRules(
                                    rules.copyWith(extraShotOnHit: v),
                                  ),
                                ),
                                _ruleSwitch(
                                  title: 'No adjacent ships',
                                  subtitle:
                                      'Prevent ships from touching during setup',
                                  value: rules.disallowAdjacentShips,
                                  onChanged: (v) => c.updateRules(
                                    rules.copyWith(disallowAdjacentShips: v),
                                  ),
                                ),
                                _ruleSwitch(
                                  title: 'Reveal sunk ship outline',
                                  subtitle:
                                      'Show full enemy hull after all hits land',
                                  value: rules.revealSunkShip,
                                  onChanged: (v) => c.updateRules(
                                    rules.copyWith(revealSunkShip: v),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        TextButton.icon(
                          onPressed: _showRules,
                          icon: const Icon(
                            Icons.menu_book_rounded,
                            color: BattleshipTheme.brassLight,
                          ),
                          label: const Text(
                            'How to Play & Bluetooth Tips',
                            style: TextStyle(color: BattleshipTheme.brassLight),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _miniFleetBar(int length) {
    return Container(
      width: length * 7.0 + 4,
      height: 10,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF8AA0B8), Color(0xFF475569)],
        ),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: BattleshipTheme.sonar.withValues(alpha: 0.7),
          width: 1,
        ),
      ),
    );
  }

  Widget _ruleSwitch({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile.adaptive(
      dense: true,
      contentPadding: const EdgeInsets.only(right: 6),
      title: Text(
        title,
        style: const TextStyle(
          color: BattleshipTheme.foam,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: BattleshipTheme.mist, fontSize: 11.5),
      ),
      activeThumbColor: BattleshipTheme.sonar,
      value: value,
      onChanged: onChanged,
    );
  }
}
