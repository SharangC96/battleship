import 'package:battleship/main.dart';
import 'package:battleship/models/game_config.dart';
import 'package:battleship/models/game_state.dart';
import 'package:battleship/models/ship.dart';
import 'package:battleship/multiplayer/game_controller.dart';
import 'package:battleship/multiplayer/game_transport.dart';
import 'package:battleship/ui/screens/game_screen.dart';
import 'package:battleship/ui/widgets/game_stats_card.dart';
import 'package:battleship/ui/widgets/sea_grid_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _NoopTransport implements GameTransport {
  @override
  Stream<TransportEvent> get events => const Stream.empty();
  @override
  Future<void> connectToHost(String address) async {}
  @override
  Future<void> disconnect() async {}
  @override
  void dispose() {}
  @override
  Future<List<BluetoothPeerDevice>> getPairedDevices() async => const [];
  @override
  Future<bool> isEnabled() async => false;
  @override
  Future<bool> isSupported() async => false;
  @override
  Future<bool> requestDiscoverable({int durationSeconds = 120}) async => false;
  @override
  Future<bool> requestEnable() async => false;
  @override
  Future<bool> requestPermissions() async => false;
  @override
  Future<void> sendToClient(String clientId, String line) async {}
  @override
  Future<void> sendToHost(String line) async {}
  @override
  Future<void> startDiscovery() async {}
  @override
  Future<void> startHost() async {}
  @override
  Future<void> stopDiscovery() async {}
  @override
  Future<void> stopHost() async {}
}

class _FixedStateController extends GameController {
  _FixedStateController(this._fixedState) : super(transport: _NoopTransport());

  final GameState _fixedState;

  @override
  GameState? get state => _fixedState;

  @override
  bool get privacyCurtainVisible => false;

  @override
  PlayerProfile? get viewerProfile => _fixedState.config.players.first;

  @override
  PlayerProfile? get opponentProfile => _fixedState.config.players.last;

  @override
  String? get viewerPlayerId => _fixedState.config.players.first.id;
}

void main() {
  testWidgets('Home -> Pass & Play -> Setup both fleets -> Battle firing',
      (WidgetTester tester) async {
    final controller = GameController(transport: _NoopTransport());
    await tester.pumpWidget(BattleshipApp(controller: controller));

    expect(find.text('BATTLESHIP'), findsOneWidget);
    expect(find.text('Host Bluetooth Game'), findsOneWidget);
    expect(find.text('Join Bluetooth Game'), findsOneWidget);
    expect(find.text('Extra shot on hit'), findsOneWidget);

    await tester.tap(find.text('Pass & Play (1 Device, 2 Players)'));
    await tester.pumpAndSettle();

    expect(find.text('Pass & Play Lobby'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Start Battleship'), 200);
    await tester.tap(find.text('Start Battleship'));
    await tester.pumpAndSettle();

    // Player 1 setup curtain
    expect(find.text('Reveal My Fleet Grid'), findsOneWidget);
    await tester.tap(find.text('Reveal My Fleet Grid'));
    await tester.pumpAndSettle();

    // Randomize & lock P1 fleet
    await tester.tap(find.text('Random'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Lock Fleet & Ready'), 200);
    await tester.tap(find.text('Lock Fleet & Ready'));
    await tester.pumpAndSettle();

    // Player 2 setup curtain
    expect(find.text('Admiral 2'), findsOneWidget);
    await tester.tap(find.text('Reveal My Fleet Grid'));
    await tester.pumpAndSettle();

    // Randomize & lock P2 fleet -> transitions to Battle
    await tester.tap(find.text('Random'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Lock Fleet & Ready'), 200);
    await tester.tap(find.text('Lock Fleet & Ready'));
    await tester.pumpAndSettle();

    // Battle start privacy curtain
    expect(find.text('Reveal My Radar & Fleet'), findsOneWidget);
    await tester.tap(find.text('Reveal My Radar & Fleet'));
    await tester.pumpAndSettle();

    expect(find.text('RECENT SALVOS'), findsOneWidget);
    expect(find.text('ENEMY FLEET'), findsOneWidget);
    expect(find.text('MY FLEET'), findsOneWidget);

    // First tap on Enemy Radar prompts for confirmation preference
    final grid = tester.widget<SeaGridWidget>(find.byType(SeaGridWidget).first);
    grid.onCellTap!(const GridPos(0, 0));
    await tester.pumpAndSettle();

    expect(find.text('Confirm shots?'), findsOneWidget);
    await tester.tap(find.text('Fire Directly'));
    await tester.pumpAndSettle();

    expect(controller.state!.shots.length, 1);
    expect(controller.state!.lastShot!.pos, const GridPos(0, 0));
  });

  testWidgets('Victory overlay shows stats and toggles View Final Boards',
      (WidgetTester tester) async {
    final config = const GameConfig(
      players: [
        PlayerProfile(id: 'p1', name: 'Sharang', isHost: true),
        PlayerProfile(id: 'p2', name: 'Sushmita'),
      ],
    );
    final finished = GameState(
      config: config,
      phase: GamePhase.finished,
      fleets: const {'p1': [], 'p2': []},
      fleetReady: const {'p1': true, 'p2': true},
      sunkFleets: const {'p1': [], 'p2': []},
      shots: const [
        ShotRecord(
          shooterId: 'p1',
          targetId: 'p2',
          pos: GridPos(2, 3),
          outcome: ShotOutcome.sunk,
          turnNumber: 17,
          sunkShip: ShipType.destroyer,
        ),
      ],
      currentPlayerIndex: 0,
      turnNumber: 17,
      playerStats: const {
        'p1': PlayerStats(
          shotsFired: 25,
          hits: 17,
          misses: 8,
          shipsSunk: 5,
          longestStreak: 4,
          totalTimeMs: 50000,
          turnsTaken: 25,
        ),
        'p2': PlayerStats(
          shotsFired: 24,
          hits: 11,
          misses: 13,
          shipsSunk: 2,
          longestStreak: 3,
          totalTimeMs: 72000,
          turnsTaken: 24,
        ),
      },
      winnerId: 'p1',
    );
    final controller = _FixedStateController(finished);

    await tester.pumpWidget(
      MaterialApp(home: GameScreen(controller: controller)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sharang Wins!'), findsWidgets);
    expect(find.text('BATTLE STATS'), findsOneWidget);
    expect(find.text('68%'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(GameStatsCard), matching: find.text('2.0s')),
      findsOneWidget,
    );

    await tester.tap(find.text('View Final Boards'));
    await tester.pumpAndSettle();
    expect(find.text('View Final Boards'), findsNothing);
    expect(find.text('Results'), findsOneWidget);

    await tester.tap(find.text('Results'));
    await tester.pumpAndSettle();
    expect(find.text('View Final Boards'), findsOneWidget);
  });

  testWidgets('Opponent shot pop-up displays MISS, HIT, and SUNK with turn info',
      (WidgetTester tester) async {
    const config = GameConfig(
      players: [
        PlayerProfile(id: 'p1', name: 'Sharang', isHost: true),
        PlayerProfile(id: 'p2', name: 'Sushmita'),
      ],
    );
    const p1Fleet = [
      PlacedShip(
        type: ShipType.carrier,
        origin: GridPos(1, 1),
        orientation: ShipOrientation.horizontal,
      ),
      PlacedShip(
        type: ShipType.destroyer,
        origin: GridPos(4, 3),
        orientation: ShipOrientation.horizontal,
      ),
    ];

    final baseState = GameState(
      config: config,
      phase: GamePhase.battle,
      fleets: const {'p1': p1Fleet, 'p2': []},
      fleetReady: const {'p1': true, 'p2': true},
      sunkFleets: const {'p1': [], 'p2': []},
      shots: const [],
      currentPlayerIndex: 1,
      turnNumber: 1,
      playerStats: const {'p1': PlayerStats(), 'p2': PlayerStats()},
    );

    final ctrl = _MutableStateController(baseState);
    await tester.pumpWidget(MaterialApp(home: GameScreen(controller: ctrl)));
    await tester.pumpAndSettle();

    // 1. Opponent MISS at B3 -> shows YOUR TURN and auto-dismisses at 1.2s
    ctrl.emitState(
      baseState.copyWith(
        shots: const [
          ShotRecord(
            shooterId: 'p2',
            targetId: 'p1',
            pos: GridPos(2, 1), // B3
            outcome: ShotOutcome.miss,
            turnNumber: 1,
          ),
        ],
        currentPlayerIndex: 0,
        turnNumber: 2,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('MISS!'), findsOneWidget);
    expect(find.text('YOUR TURN'), findsOneWidget);
    expect(find.text('B3'), findsWidgets);

    // Still visible before 1.2s elapses
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('MISS!'), findsOneWidget);

    // Automatically gone after 1.2s + route transition
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('MISS!'), findsNothing);

    // 2. Opponent HIT on Carrier at C2 -> My Fleet shortcut still works
    ctrl.emitState(
      baseState.copyWith(
        shots: const [
          ShotRecord(
            shooterId: 'p2',
            targetId: 'p1',
            pos: GridPos(1, 2), // C2
            outcome: ShotOutcome.hit,
            turnNumber: 3,
          ),
        ],
        currentPlayerIndex: 0,
        turnNumber: 4,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('HIT!'), findsOneWidget);
    expect(find.text('YOUR TURN'), findsOneWidget);
    expect(find.text('Your Carrier took a hit!'), findsOneWidget);
    // Still present at 1.4s (hit stays for 1.8s)
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.text('HIT!'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'My Fleet'));
    await tester.pumpAndSettle();
    expect(find.text('HIT!'), findsNothing);
    expect(find.text('MY FLEET — SHARANG'), findsOneWidget);

    // 3. Opponent SUNK on Destroyer under extraShotOnHit -> auto-dismisses at 2.5s
    ctrl.emitState(
      baseState.copyWith(
        shots: const [
          ShotRecord(
            shooterId: 'p2',
            targetId: 'p1',
            pos: GridPos(4, 4), // E5
            outcome: ShotOutcome.sunk,
            turnNumber: 5,
            sunkShip: ShipType.destroyer,
          ),
        ],
        sunkFleets: const {
          'p1': [
            PlacedShip(
              type: ShipType.destroyer,
              origin: GridPos(4, 3),
              orientation: ShipOrientation.horizontal,
            ),
          ],
          'p2': [],
        },
        currentPlayerIndex: 1,
        turnNumber: 5,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('SHIP SUNK!'), findsOneWidget);
    expect(find.text('Your Destroyer was sunk!'), findsOneWidget);
    expect(find.text('Sushmita shoots again'), findsOneWidget);

    // Still present at 2.0s (sunk stays for 2.5s)
    await tester.pump(const Duration(milliseconds: 1700));
    expect(find.text('SHIP SUNK!'), findsOneWidget);

    // Auto-dismissed after 2.5s + route transition
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(find.text('SHIP SUNK!'), findsNothing);
  });
}

class _MutableStateController extends GameController {
  _MutableStateController(this._current) : super(transport: _NoopTransport());

  GameState _current;

  void emitState(GameState next) {
    _current = next;
    notifyListeners();
  }

  @override
  GameState? get state => _current;

  @override
  bool get privacyCurtainVisible => false;

  @override
  PlayerProfile? get viewerProfile => _current.config.players.first;

  @override
  PlayerProfile? get opponentProfile => _current.config.players.last;

  @override
  String? get viewerPlayerId => _current.config.players.first.id;

  @override
  bool get canActInBattle =>
      _current.phase == GamePhase.battle &&
      _current.currentPlayer.id == _current.config.players.first.id;
}
