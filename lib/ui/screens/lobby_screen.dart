import 'package:material_ui/material_ui.dart';

import '../../models/game_config.dart';
import '../../multiplayer/game_controller.dart';
import '../theme.dart';
import 'game_screen.dart';

class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key, required this.controller});

  final GameController controller;

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  bool _navigatedToGame = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerChange);
  }

  void _handleControllerChange() {
    if (!mounted) return;
    if (widget.controller.state != null && !_navigatedToGame) {
      _navigatedToGame = true;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => GameScreen(controller: widget.controller),
        ),
      );
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final modeLabel = switch (c.mode) {
          GameMode.passAndPlay => 'Pass & Play Lobby',
          GameMode.bluetoothHost => 'Bluetooth Host Lobby',
          GameMode.bluetoothClient => 'Join Bluetooth Game',
        };

        return PopScope(
          onPopInvokedWithResult: (didPop, _) {
            if (didPop && !_navigatedToGame && c.isMultiplayer) {
              c.leaveSession();
            }
          },
          child: Scaffold(
            appBar: AppBar(
              title: Text(modeLabel),
              actions: [
                if (c.mode == GameMode.bluetoothClient)
                  IconButton(
                    tooltip: c.isScanning ? 'Stop scan' : 'Scan nearby',
                    icon: Icon(
                      c.isScanning
                          ? Icons.stop_circle_outlined
                          : Icons.refresh_rounded,
                    ),
                    onPressed: c.isScanning ? c.stopScan : c.scanForDevices,
                  ),
              ],
            ),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (c.lastError != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: BattleshipTheme.hitRed.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: BattleshipTheme.hitRed),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: BattleshipTheme.hitRed,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            c.lastError!,
                            style: const TextStyle(
                              color: BattleshipTheme.foam,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: c.clearError,
                        ),
                      ],
                    ),
                  ),

                if (c.statusMessage != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: BattleshipTheme.oceanSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: BattleshipTheme.gridBorder),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.bluetooth,
                          color: BattleshipTheme.sonar,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            c.statusMessage!,
                            style: const TextStyle(
                              color: BattleshipTheme.mist,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Join Bluetooth device picker
                if (c.mode == GameMode.bluetoothClient &&
                    !c.isConnectedToHost) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Paired & Nearby Devices',
                        style: TextStyle(
                          color: BattleshipTheme.foam,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: c.isScanning ? c.stopScan : c.scanForDevices,
                        icon: c.isScanning
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.search_rounded, size: 18),
                        label: Text(c.isScanning ? 'Stop' : 'Scan'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (c.discoveredDevices.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Icon(
                              Icons.bluetooth_searching_rounded,
                              color: BattleshipTheme.mist,
                              size: 32,
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Tap Scan to discover nearby phones hosting Battleship, '
                              'or pair devices first in Android Bluetooth settings.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: BattleshipTheme.mist,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ...c.discoveredDevices.map(
                      (device) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: Icon(
                            device.isPaired
                                ? Icons.bluetooth_connected_rounded
                                : Icons.bluetooth_rounded,
                            color: BattleshipTheme.sonar,
                          ),
                          title: Text(
                            device.name,
                            style: const TextStyle(
                              color: BattleshipTheme.foam,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            '${device.address}${device.isPaired ? ' • Paired' : ''}',
                            style: const TextStyle(
                              color: BattleshipTheme.mist,
                              fontSize: 12,
                            ),
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => c.connectToHostDevice(device),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                ],

                // Match settings (Host or Pass & Play)
                if (c.mode != GameMode.bluetoothClient)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Match Settings',
                            style: TextStyle(
                              color: BattleshipTheme.foam,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Standard 10×10 board • 5 ships (5, 4, 3, 3, 2)',
                            style: TextStyle(
                              color: BattleshipTheme.mist,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'Extra shot on hit',
                              style: TextStyle(
                                color: BattleshipTheme.foam,
                                fontSize: 13.5,
                              ),
                            ),
                            subtitle: const Text(
                              'Keep firing until you miss (off = standard rules)',
                              style: TextStyle(
                                color: BattleshipTheme.mist,
                                fontSize: 11.5,
                              ),
                            ),
                            activeThumbColor: BattleshipTheme.sonar,
                            value: c.rules.extraShotOnHit,
                            onChanged: (v) => c.updateRules(
                              c.rules.copyWith(extraShotOnHit: v),
                            ),
                          ),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'No adjacent ships',
                              style: TextStyle(
                                color: BattleshipTheme.foam,
                                fontSize: 13.5,
                              ),
                            ),
                            subtitle: const Text(
                              'Ships cannot touch during placement',
                              style: TextStyle(
                                color: BattleshipTheme.mist,
                                fontSize: 11.5,
                              ),
                            ),
                            activeThumbColor: BattleshipTheme.sonar,
                            value: c.rules.disallowAdjacentShips,
                            onChanged: (v) => c.updateRules(
                              c.rules.copyWith(disallowAdjacentShips: v),
                            ),
                          ),
                          if (c.mode == GameMode.passAndPlay)
                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              title: const Text(
                                'Privacy curtain between turns',
                                style: TextStyle(
                                  color: BattleshipTheme.foam,
                                  fontSize: 13.5,
                                ),
                              ),
                              subtitle: const Text(
                                'Hides fleet & radar during phone handoff',
                                style: TextStyle(
                                  color: BattleshipTheme.mist,
                                  fontSize: 11.5,
                                ),
                              ),
                              activeThumbColor: BattleshipTheme.sonar,
                              value: c.privacyCurtainEnabled,
                              onChanged: c.setPrivacyCurtainEnabled,
                            ),
                        ],
                      ),
                    ),
                  ),

                const SizedBox(height: 14),

                // Players roster
                Text(
                  'Admirals (${c.lobbyPlayers.length}/2)',
                  style: const TextStyle(
                    color: BattleshipTheme.foam,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 8),
                ...List.generate(c.lobbyPlayers.length, (i) {
                  final p = c.lobbyPlayers[i];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: i == 0
                            ? BattleshipTheme.sonar
                            : BattleshipTheme.brass,
                        child: Text(
                          p.name.isNotEmpty ? p.name[0].toUpperCase() : '?',
                          style: const TextStyle(
                            color: BattleshipTheme.abyss,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      title: Text(
                        p.name + (p.isHost ? ' (Host)' : ''),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: BattleshipTheme.foam,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        i == 0 ? 'Fires first' : 'Challenger',
                        style: const TextStyle(
                          color: BattleshipTheme.mist,
                          fontSize: 12,
                        ),
                      ),
                      trailing: c.mode == GameMode.passAndPlay
                          ? IconButton(
                              tooltip: 'Rename',
                              icon: const Icon(Icons.edit_rounded, size: 18),
                              onPressed: () => _renameDialog(i, p.name),
                            )
                          : null,
                    ),
                  );
                }),

                const SizedBox(height: 20),

                if (c.mode != GameMode.bluetoothClient)
                  FilledButton.icon(
                    onPressed: c.lobbyPlayers.length == 2
                        ? () {
                            if (c.startGame() && !_navigatedToGame) {
                              _navigatedToGame = true;
                              Navigator.of(context).pushReplacement(
                                MaterialPageRoute<void>(
                                  builder: (_) => GameScreen(controller: c),
                                ),
                              );
                            }
                          }
                        : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: BattleshipTheme.brass,
                      foregroundColor: BattleshipTheme.abyss,
                    ),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Start Battleship'),
                  )
                else if (c.isConnectedToHost)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Center(
                      child: Text(
                        'Waiting for host to start the match...',
                        style: TextStyle(
                          color: BattleshipTheme.brassLight,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _renameDialog(int index, String currentName) async {
    final textCtrl = TextEditingController(text: currentName);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BattleshipTheme.ocean,
        title: const Text(
          'Rename Admiral',
          style: TextStyle(color: BattleshipTheme.foam),
        ),
        content: TextField(
          controller: textCtrl,
          autofocus: true,
          style: const TextStyle(color: BattleshipTheme.foam),
          decoration: const InputDecoration(hintText: 'Enter player name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(textCtrl.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    textCtrl.dispose();
    if (result != null) {
      widget.controller.renameLobbyPlayer(index, result);
    }
  }
}
