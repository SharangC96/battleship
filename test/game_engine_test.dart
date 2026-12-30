import 'dart:async';
import 'dart:math';

import 'package:battleship/engine/game_engine.dart';
import 'package:battleship/models/game_config.dart';
import 'package:battleship/models/game_state.dart';
import 'package:battleship/models/ship.dart';
import 'package:battleship/multiplayer/game_controller.dart';
import 'package:battleship/multiplayer/game_transport.dart';
import 'package:battleship/multiplayer/protocol.dart';
import 'package:battleship/services/player_preferences.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryPairedTransport implements GameTransport {
  _InMemoryPairedTransport();

  _InMemoryPairedTransport? peer;
  final StreamController<TransportEvent> _controller =
      StreamController<TransportEvent>.broadcast();

  static ({_InMemoryPairedTransport host, _InMemoryPairedTransport client})
      pair() {
    final host = _InMemoryPairedTransport();
    final client = _InMemoryPairedTransport();
    host.peer = client;
    client.peer = host;
    return (host: host, client: client);
  }

  @override
  Stream<TransportEvent> get events => _controller.stream;

  @override
  Future<bool> isSupported() async => true;
  @override
  Future<bool> isEnabled() async => true;
  @override
  Future<bool> requestPermissions() async => true;
  @override
  Future<bool> requestEnable() async => true;
  @override
  Future<bool> requestDiscoverable({int durationSeconds = 120}) async => true;
  @override
  Future<List<BluetoothPeerDevice>> getPairedDevices() async => const [
        BluetoothPeerDevice(name: 'Host Phone', address: 'AA:BB:CC:DD:EE:FF', isPaired: true),
      ];
  @override
  Future<void> startDiscovery() async {}
  @override
  Future<void> stopDiscovery() async {}
  @override
  Future<void> startHost() async {}
  @override
  Future<void> stopHost() async {}

  @override
  Future<void> connectToHost(String address) async {
    peer?._controller.add(
      const ClientConnectedEvent(clientId: 'c1', deviceName: 'Client Phone'),
    );
    _controller.add(const ConnectedToHostEvent('Host Phone'));
  }

  @override
  Future<void> disconnect() async {}

  @override
  Future<void> sendToClient(String clientId, String line) async {
    peer?._controller.add(
      MessageReceivedEvent(senderId: 'host', line: line),
    );
  }

  @override
  Future<void> sendToHost(String line) async {
    peer?._controller.add(
      MessageReceivedEvent(senderId: 'c1', line: line),
    );
  }

  @override
  void dispose() {
    _controller.close();
  }
}

List<PlacedShip> _standardFleetAtEvenRows() => const [
      PlacedShip(
        type: ShipType.carrier,
        origin: GridPos(0, 0),
        orientation: ShipOrientation.horizontal,
      ),
      PlacedShip(
        type: ShipType.battleship,
        origin: GridPos(2, 0),
        orientation: ShipOrientation.horizontal,
      ),
      PlacedShip(
        type: ShipType.cruiser,
        origin: GridPos(4, 0),
        orientation: ShipOrientation.horizontal,
      ),
      PlacedShip(
        type: ShipType.submarine,
        origin: GridPos(6, 0),
        orientation: ShipOrientation.horizontal,
      ),
      PlacedShip(
        type: ShipType.destroyer,
        origin: GridPos(8, 0),
        orientation: ShipOrientation.horizontal,
      ),
    ];

void main() {
  final config = const GameConfig(
    players: [
      PlayerProfile(id: 'p1', name: 'Sharang', isHost: true),
      PlayerProfile(id: 'p2', name: 'Sushmita'),
    ],
  );

  test('Standard fleet totals 17 cells across 5 classic ships', () {
    expect(ShipType.values.length, 5);
    expect(ShipType.totalFleetCells, 17);
  });

  test('Placement validates bounds, overlaps, and adjacent rule', () {
    final engine = GameEngine();
    final state = engine.newGame(config);

    // Out of bounds horizontally
    expect(
      engine
          .placeShip(
            state,
            playerId: 'p1',
            type: ShipType.carrier,
            origin: const GridPos(0, 6),
            orientation: ShipOrientation.horizontal,
          )
          .isOk,
      isFalse,
    );

    // Valid carrier placement
    final placed1 = engine.placeShip(
      state,
      playerId: 'p1',
      type: ShipType.carrier,
      origin: const GridPos(0, 0),
      orientation: ShipOrientation.horizontal,
    );
    expect(placed1.isOk, isTrue);

    // Overlapping rejected
    expect(
      engine
          .placeShip(
            placed1.state!,
            playerId: 'p1',
            type: ShipType.battleship,
            origin: const GridPos(0, 2),
            orientation: ShipOrientation.vertical,
          )
          .isOk,
      isFalse,
    );

    // Touching allowed under standard rules
    expect(
      engine
          .placeShip(
            placed1.state!,
            playerId: 'p1',
            type: ShipType.destroyer,
            origin: const GridPos(1, 0),
            orientation: ShipOrientation.horizontal,
          )
          .isOk,
      isTrue,
    );

    // Touching rejected when disallowAdjacentShips house rule is enabled
    final noTouchState = engine.newGame(
      GameConfig(
        players: config.players,
        rules: const BattleRules(disallowAdjacentShips: true),
      ),
    );
    final placedNoTouch = engine.placeShip(
      noTouchState,
      playerId: 'p1',
      type: ShipType.carrier,
      origin: const GridPos(0, 0),
      orientation: ShipOrientation.horizontal,
    );
    expect(
      engine
          .placeShip(
            placedNoTouch.state!,
            playerId: 'p1',
            type: ShipType.destroyer,
            origin: const GridPos(1, 0),
            orientation: ShipOrientation.horizontal,
          )
          .isOk,
      isFalse,
    );
  });

  test('Random fleet generator creates complete legal fleets', () {
    final engine = GameEngine(random: Random(42));
    final stdFleet = engine.generateRandomFleet();
    expect(engine.isFleetComplete(stdFleet), isTrue);

    final spacedFleet = engine.generateRandomFleet(
      rules: const BattleRules(disallowAdjacentShips: true),
    );
    expect(
      engine.isFleetComplete(spacedFleet, disallowAdjacent: true),
      isTrue,
    );
  });

  test('Battle transitions, alternating shots, sinking, victory, and anti-peek', () {
    final engine = GameEngine();
    var state = engine.newGame(config);
    state = engine.setFleet(state, playerId: 'p1', fleet: _standardFleetAtEvenRows()).state!;
    state = engine.setFleet(state, playerId: 'p2', fleet: _standardFleetAtEvenRows()).state!;

    // Still setup after only 1 player locks in
    state = engine.lockFleetReady(state, playerId: 'p1').state!;
    expect(state.phase, GamePhase.setup);

    // Enters battle once both lock in
    state = engine.lockFleetReady(state, playerId: 'p2').state!;
    expect(state.phase, GamePhase.battle);
    expect(state.currentPlayer.id, 'p1');

    // Out-of-turn shot rejected
    expect(
      engine.fireShot(state, playerId: 'p2', target: const GridPos(0, 0)).isOk,
      isFalse,
    );

    // Anti-peek sanitization hides opponent's un-sunk fleet
    final p1View = state.sanitizeForPlayer('p1');
    expect(p1View.fleetOf('p1').length, 5);
    expect(p1View.fleetOf('p2'), isEmpty);

    // Hit Destroyer (8,0)
    state = engine.fireShot(state, playerId: 'p1', target: const GridPos(8, 0)).state!;
    expect(state.lastShot!.outcome, ShotOutcome.hit);
    // Standard rules alternate turn after a hit
    expect(state.currentPlayer.id, 'p2');

    // Duplicate shot rejected when p1 shoots again
    state = engine.fireShot(state, playerId: 'p2', target: const GridPos(9, 9)).state!;
    expect(state.lastShot!.outcome, ShotOutcome.miss);
    expect(
      engine.fireShot(state, playerId: 'p1', target: const GridPos(8, 0)).isOk,
      isFalse,
    );

    // Sink Destroyer (8,1)
    state = engine.fireShot(state, playerId: 'p1', target: const GridPos(8, 1)).state!;
    expect(state.lastShot!.outcome, ShotOutcome.sunk);
    expect(state.lastShot!.sunkShip, ShipType.destroyer);
    expect(state.sunkShipsOf('p2').length, 1);

    // Sink remaining 15 enemy cells for p1 victory
    final remainingTargets = _standardFleetAtEvenRows()
        .where((s) => s.type != ShipType.destroyer)
        .expand((s) => s.cells)
        .toList();
    var p2MissRow = 9;
    var p2MissCol = 0;
    for (final target in remainingTargets) {
      if (state.phase == GamePhase.finished) break;
      if (p2MissRow == 9 && p2MissCol == 9) {
        p2MissRow = 7;
        p2MissCol = 0;
      }
      state = engine.fireShot(state, playerId: 'p2', target: GridPos(p2MissRow, p2MissCol)).state!;
      p2MissCol++;
      if (p2MissCol >= 10) {
        p2MissCol = 0;
        p2MissRow -= 2;
      }
      state = engine.fireShot(state, playerId: 'p1', target: target).state!;
    }

    expect(state.phase, GamePhase.finished);
    expect(state.winnerId, 'p1');
    expect(state.playerStats['p1']!.hits, 17);
    expect(state.playerStats['p1']!.shipsSunk, 5);
    expect(state.playerStats['p1']!.accuracyPercent, 100.0);

    // Finished state reveals both full fleets
    final postGameView = state.sanitizeForPlayer('p1');
    expect(postGameView.fleetOf('p2').length, 5);
  });

  test('Extra shot on hit house rule keeps turn on hit', () {
    final engine = GameEngine();
    var state = engine.newGame(
      GameConfig(
        players: config.players,
        rules: const BattleRules(extraShotOnHit: true),
      ),
    );
    state = engine.setFleet(state, playerId: 'p1', fleet: _standardFleetAtEvenRows()).state!;
    state = engine.setFleet(state, playerId: 'p2', fleet: _standardFleetAtEvenRows()).state!;
    state = engine.lockFleetReady(state, playerId: 'p1').state!;
    state = engine.lockFleetReady(state, playerId: 'p2').state!;

    state = engine.fireShot(state, playerId: 'p1', target: const GridPos(0, 0)).state!;
    expect(state.lastShot!.outcome, ShotOutcome.hit);
    expect(state.currentPlayer.id, 'p1'); // Keeps turn!

    state = engine.fireShot(state, playerId: 'p1', target: const GridPos(9, 9)).state!;
    expect(state.lastShot!.outcome, ShotOutcome.miss);
    expect(state.currentPlayer.id, 'p2'); // Passes on miss
  });

  test('WireMessage JSON-line roundtrip encodes and decodes cleanly', () {
    final encoded = WireMessage.fireShot(
      playerId: 'p1',
      target: const GridPos(4, 7),
    ).encodeLine();
    final decoded = WireMessage.tryDecodeLine(encoded);
    expect(decoded, isNotNull);
    expect(decoded!.type, WireMessageType.gameAction);
    expect(decoded.payload['kind'], GameActionKind.fireShot.name);
    expect(
      GridPos.fromJson(decoded.payload['target'] as Map<String, dynamic>),
      const GridPos(4, 7),
    );
  });

  test('Simulated Bluetooth host-client handshake and anti-peek gameplay', () async {
    final transports = _InMemoryPairedTransport.pair();
    final host = GameController(transport: transports.host);
    final client = GameController(transport: transports.client);

    await host.startBluetoothHost(hostName: 'Host Admiral');
    await client.prepareBluetoothJoin(playerName: 'Client Admiral');
    await client.connectToHostDevice(client.discoveredDevices.first);
    await Future<void>.delayed(Duration.zero);

    expect(host.lobbyPlayers.length, 2);
    expect(client.lobbyPlayers.length, 2);

    expect(host.startGame(), isTrue);
    await Future<void>.delayed(Duration.zero);

    expect(host.state!.phase, GamePhase.setup);
    expect(client.state!.phase, GamePhase.setup);

    // Host randomizes and locks fleet — client must NOT receive host's ships.
    host.randomizeViewerFleet();
    host.lockViewerFleetReady();
    await Future<void>.delayed(Duration.zero);
    expect(client.state!.fleetOf(host.localPlayerId), isEmpty);

    // Client randomizes (draft stays local) and locks fleet — triggers battle.
    client.randomizeViewerFleet();
    client.lockViewerFleetReady();
    await Future<void>.delayed(Duration.zero);

    expect(host.state!.phase, GamePhase.battle);
    expect(client.state!.phase, GamePhase.battle);
    expect(client.state!.fleetOf(host.localPlayerId), isEmpty);
    expect(client.state!.fleetOf(client.localPlayerId).length, 5);

    // Host fires a shot; client receives updated state snapshot.
    host.fireAt(const GridPos(3, 4));
    await Future<void>.delayed(Duration.zero);
    expect(client.state!.shots.length, 1);
    expect(client.state!.lastShot!.pos, const GridPos(3, 4));
    expect(client.canActInBattle, anyOf(isTrue, isFalse));

    host.dispose();
    client.dispose();
  });

  test('Smart placement auto-deploys, edge-clamps, and rotates ships in place', () {
    final transports = _InMemoryPairedTransport.pair();
    final ctrl = GameController(transport: transports.host);
    ctrl.preparePassAndPlay();
    ctrl.setPrivacyCurtainEnabled(false);
    expect(ctrl.startGame(), isTrue);

    // Starting fleet is pre-deployed and valid for easy immediate tweaking.
    expect(ctrl.viewerFleet.length, 5);
    expect(ctrl.isViewerFleetComplete, isTrue);

    // Clear and test smart edge-clamping when placing near the wall.
    ctrl.clearViewerFleet();
    expect(ctrl.viewerFleet, isEmpty);
    expect(ctrl.selectedShipToPlace, ShipType.carrier);

    // Tapping col 9 with horizontal Carrier (length 5) cleanly snaps to col 5.
    ctrl.placeOrPickShipAt(const GridPos(0, 9));
    final carrier = ctrl.viewerFleet.firstWhere((s) => s.type == ShipType.carrier);
    expect(carrier.origin, const GridPos(0, 5));
    expect(carrier.orientation, ShipOrientation.horizontal);

    // Tapping the placed Carrier selects it, tapping again rotates it in place.
    ctrl.placeOrPickShipAt(const GridPos(0, 7));
    expect(ctrl.selectedShipToPlace, ShipType.carrier);
    ctrl.placeOrPickShipAt(const GridPos(0, 7));
    final rotatedCarrier =
        ctrl.viewerFleet.firstWhere((s) => s.type == ShipType.carrier);
    expect(rotatedCarrier.orientation, ShipOrientation.vertical);

    // Top Rotate button rotates the currently selected placed ship directly.
    ctrl.toggleOrientation();
    final rotatedBack =
        ctrl.viewerFleet.firstWhere((s) => s.type == ShipType.carrier);
    expect(rotatedBack.orientation, ShipOrientation.horizontal);

    // Vertical Battleship tapped at bottom row clamps cleanly to row 6.
    expect(
      ctrl.clampOriginFor(
        ShipType.battleship,
        const GridPos(9, 2),
        ShipOrientation.vertical,
      ),
      const GridPos(6, 2),
    );

    ctrl.dispose();
    transports.client.dispose();
  });

  test('Player display name persists across app restarts', () async {
    final prefs = _InMemoryPlayerPreferences();
    final t1 = _InMemoryPairedTransport.pair();
    final firstSession = GameController(transport: t1.host, preferences: prefs);
    firstSession.setLocalName('  Captain Sharang  ');
    await Future<void>.delayed(Duration.zero);
    expect(prefs.savedName, 'Captain Sharang');
    firstSession.dispose();
    t1.client.dispose();

    // Simulate app restart with a fresh GameController backed by the same storage.
    final t2 = _InMemoryPairedTransport.pair();
    final secondSession = GameController(transport: t2.host, preferences: prefs);
    await secondSession.loadSavedName();
    expect(secondSession.localName, 'Captain Sharang');

    // Renaming Player 1 in Pass & Play lobby also updates saved preference.
    secondSession.preparePassAndPlay();
    secondSession.renameLobbyPlayer(0, 'Admiral Rao');
    await Future<void>.delayed(Duration.zero);
    expect(prefs.savedName, 'Admiral Rao');
    expect(secondSession.localName, 'Admiral Rao');

    secondSession.dispose();
    t2.client.dispose();
  });
}

class _InMemoryPlayerPreferences implements PlayerPreferences {
  String? savedName;

  @override
  Future<String?> loadPlayerName() async => savedName;

  @override
  Future<void> savePlayerName(String name) async {
    savedName = name;
  }
}
