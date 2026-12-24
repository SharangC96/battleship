import 'dart:math';

import '../models/game_config.dart';
import '../models/game_state.dart';
import '../models/ship.dart';

class EngineResult {
  const EngineResult.ok(this.state) : error = null;
  const EngineResult.err(this.error) : state = null;

  final GameState? state;
  final String? error;

  bool get isOk => state != null && error == null;
}

/// Pure, side-effect-free rules engine for standard 2-player Battleship.
class GameEngine {
  GameEngine({Random? random}) : _random = random ?? Random();

  final Random _random;

  GameState newGame(GameConfig config) {
    assert(config.players.length == 2, 'Battleship requires exactly 2 players.');
    final fleets = <String, List<PlacedShip>>{};
    final ready = <String, bool>{};
    final sunk = <String, List<PlacedShip>>{};
    final stats = <String, PlayerStats>{};
    for (final p in config.players) {
      fleets[p.id] = const [];
      ready[p.id] = false;
      sunk[p.id] = const [];
      stats[p.id] = const PlayerStats();
    }
    return GameState(
      config: config,
      phase: GamePhase.setup,
      fleets: fleets,
      fleetReady: ready,
      sunkFleets: sunk,
      shots: const [],
      currentPlayerIndex: 0,
      turnNumber: 1,
      playerStats: stats,
    );
  }

  /// Checks whether [candidate] fits in bounds without colliding with other ships.
  /// If replacing an existing ship of the same [ShipType], pass [ignoreType].
  bool canPlaceShip(
    List<PlacedShip> fleet,
    PlacedShip candidate, {
    ShipType? ignoreType,
    bool disallowAdjacent = false,
  }) {
    final candidateCells = candidate.cells;
    for (final cell in candidateCells) {
      if (!cell.isInBounds) return false;
    }

    final occupied = <GridPos>{};
    for (final ship in fleet) {
      if (ship.type == ignoreType) continue;
      for (final cell in ship.cells) {
        occupied.add(cell);
      }
    }

    for (final cell in candidateCells) {
      if (occupied.contains(cell)) return false;
      if (disallowAdjacent) {
        for (var dr = -1; dr <= 1; dr++) {
          for (var dc = -1; dc <= 1; dc++) {
            if (dr == 0 && dc == 0) continue;
            final neighbor = GridPos(cell.row + dr, cell.col + dc);
            if (occupied.contains(neighbor)) return false;
          }
        }
      }
    }
    return true;
  }

  /// Returns true when all 5 standard ships are legally placed for [fleet].
  bool isFleetComplete(List<PlacedShip> fleet, {bool disallowAdjacent = false}) {
    if (fleet.length != ShipType.values.length) return false;
    final types = fleet.map((s) => s.type).toSet();
    if (types.length != ShipType.values.length) return false;
    for (final ship in fleet) {
      if (!canPlaceShip(
        fleet,
        ship,
        ignoreType: ship.type,
        disallowAdjacent: disallowAdjacent,
      )) {
        return false;
      }
    }
    return true;
  }

  /// Generates a valid random 5-ship fleet for [rules].
  List<PlacedShip> generateRandomFleet({
    BattleRules rules = const BattleRules(),
    Random? random,
  }) {
    final rng = random ?? _random;
    // Retry whole layout if disallowAdjacent causes a tight dead-end.
    for (var attempt = 0; attempt < 50; attempt++) {
      final placed = <PlacedShip>[];
      var failed = false;

      for (final type in ShipType.values) {
        final candidates = <PlacedShip>[];
        for (final orientation in ShipOrientation.values) {
          final maxRow = orientation == ShipOrientation.vertical
              ? GridPos.boardSize - type.length
              : GridPos.boardSize - 1;
          final maxCol = orientation == ShipOrientation.horizontal
              ? GridPos.boardSize - type.length
              : GridPos.boardSize - 1;
          for (var r = 0; r <= maxRow; r++) {
            for (var c = 0; c <= maxCol; c++) {
              final ship = PlacedShip(
                type: type,
                origin: GridPos(r, c),
                orientation: orientation,
              );
              if (canPlaceShip(
                placed,
                ship,
                disallowAdjacent: rules.disallowAdjacentShips,
              )) {
                candidates.add(ship);
              }
            }
          }
        }
        if (candidates.isEmpty) {
          failed = true;
          break;
        }
        placed.add(candidates[rng.nextInt(candidates.length)]);
      }

      if (!failed && placed.length == ShipType.values.length) {
        return placed;
      }
    }

    // Deterministic fallback standard fleet (non-adjacent).
    return const [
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
  }

  EngineResult placeShip(
    GameState state, {
    required String playerId,
    required ShipType type,
    required GridPos origin,
    required ShipOrientation orientation,
  }) {
    if (state.phase != GamePhase.setup) {
      return const EngineResult.err('Ships can only be placed during setup.');
    }
    if (state.isReady(playerId)) {
      return const EngineResult.err('Unlock your fleet before moving ships.');
    }
    final fleet = List<PlacedShip>.from(state.fleetOf(playerId));
    final candidate = PlacedShip(
      type: type,
      origin: origin,
      orientation: orientation,
    );
    if (!canPlaceShip(
      fleet,
      candidate,
      ignoreType: type,
      disallowAdjacent: state.config.rules.disallowAdjacentShips,
    )) {
      return EngineResult.err(
        state.config.rules.disallowAdjacentShips
            ? 'Invalid position — ships must fit on the grid and cannot touch.'
            : 'Invalid position — ships must fit on the grid without overlapping.',
      );
    }

    fleet.removeWhere((s) => s.type == type);
    fleet.add(candidate);
    final updatedFleets = Map<String, List<PlacedShip>>.from(state.fleets)
      ..[playerId] = fleet;
    return EngineResult.ok(state.copyWith(fleets: updatedFleets));
  }

  EngineResult removeShip(
    GameState state, {
    required String playerId,
    required ShipType type,
  }) {
    if (state.phase != GamePhase.setup) {
      return const EngineResult.err('Cannot modify ships after battle starts.');
    }
    if (state.isReady(playerId)) {
      return const EngineResult.err('Unlock your fleet before removing ships.');
    }
    final fleet = state.fleetOf(playerId).where((s) => s.type != type).toList();
    final updatedFleets = Map<String, List<PlacedShip>>.from(state.fleets)
      ..[playerId] = fleet;
    return EngineResult.ok(state.copyWith(fleets: updatedFleets));
  }

  EngineResult setFleet(
    GameState state, {
    required String playerId,
    required List<PlacedShip> fleet,
  }) {
    if (state.phase != GamePhase.setup) {
      return const EngineResult.err('Cannot change fleet after battle starts.');
    }
    if (state.isReady(playerId)) {
      return const EngineResult.err('Unlock your fleet before changing it.');
    }
    if (fleet.isNotEmpty &&
        !isFleetComplete(
          fleet,
          disallowAdjacent: state.config.rules.disallowAdjacentShips,
        )) {
      // Allow partial fleets only if non-overlapping.
      for (final ship in fleet) {
        if (!canPlaceShip(
          fleet,
          ship,
          ignoreType: ship.type,
          disallowAdjacent: state.config.rules.disallowAdjacentShips,
        )) {
          return const EngineResult.err('Invalid fleet layout.');
        }
      }
    }
    final updatedFleets = Map<String, List<PlacedShip>>.from(state.fleets)
      ..[playerId] = List<PlacedShip>.from(fleet);
    return EngineResult.ok(state.copyWith(fleets: updatedFleets));
  }

  EngineResult clearFleet(GameState state, {required String playerId}) =>
      setFleet(state, playerId: playerId, fleet: const []);

  EngineResult randomizeFleet(
    GameState state, {
    required String playerId,
    Random? random,
  }) {
    final generated = generateRandomFleet(
      rules: state.config.rules,
      random: random,
    );
    return setFleet(state, playerId: playerId, fleet: generated);
  }

  /// Locks in [playerId]'s fleet. Transitions to [GamePhase.battle] once both players are ready.
  EngineResult lockFleetReady(
    GameState state, {
    required String playerId,
    List<PlacedShip>? submittedFleet,
  }) {
    if (state.phase != GamePhase.setup) {
      return const EngineResult.err('Battle has already started.');
    }

    var working = state;
    if (submittedFleet != null) {
      if (!isFleetComplete(
        submittedFleet,
        disallowAdjacent: state.config.rules.disallowAdjacentShips,
      )) {
        return const EngineResult.err(
          'Place all 5 ships legally before locking your fleet.',
        );
      }
      final updatedFleets = Map<String, List<PlacedShip>>.from(state.fleets)
        ..[playerId] = List<PlacedShip>.from(submittedFleet);
      working = working.copyWith(fleets: updatedFleets);
    }

    final fleet = working.fleetOf(playerId);
    if (!isFleetComplete(
      fleet,
      disallowAdjacent: working.config.rules.disallowAdjacentShips,
    )) {
      return const EngineResult.err('Place all 5 ships before locking in.');
    }

    final updatedReady = Map<String, bool>.from(working.fleetReady)
      ..[playerId] = true;
    final allReady =
        working.config.players.every((p) => updatedReady[p.id] == true);

    return EngineResult.ok(
      working.copyWith(
        fleetReady: updatedReady,
        phase: allReady ? GamePhase.battle : GamePhase.setup,
        currentPlayerIndex: allReady ? 0 : working.currentPlayerIndex,
        turnNumber: allReady ? 1 : working.turnNumber,
      ),
    );
  }

  EngineResult fireShot(
    GameState state, {
    required String playerId,
    required GridPos target,
    int? turnElapsedMs,
  }) {
    if (state.phase != GamePhase.battle) {
      return const EngineResult.err('Cannot fire outside battle phase.');
    }
    if (state.currentPlayer.id != playerId) {
      return const EngineResult.err('Wait for your turn to fire.');
    }
    if (!target.isInBounds) {
      return const EngineResult.err('Target coordinate is out of bounds.');
    }
    final opponent = state.opponentOf(playerId);
    if (state.shotAt(opponent.id, target) != null) {
      return EngineResult.err('${target.label} has already been targeted.');
    }

    final opponentFleet = state.fleetOf(opponent.id);
    PlacedShip? hitShip;
    for (final ship in opponentFleet) {
      if (ship.occupies(target)) {
        hitShip = ship;
        break;
      }
    }

    final previousHitsAgainstOpponent = state
        .shotsAgainst(opponent.id)
        .where((s) => s.isHitOrSunk)
        .map((s) => s.pos)
        .toSet();

    ShotOutcome outcome = ShotOutcome.miss;
    ShipType? sunkShipType;
    final updatedSunk = Map<String, List<PlacedShip>>.from(state.sunkFleets);
    final opponentSunk = List<PlacedShip>.from(updatedSunk[opponent.id] ?? const []);

    if (hitShip != null) {
      final allHit = hitShip.cells.every(
        (c) => c == target || previousHitsAgainstOpponent.contains(c),
      );
      if (allHit) {
        outcome = ShotOutcome.sunk;
        sunkShipType = hitShip.type;
        if (!opponentSunk.any((s) => s.type == hitShip!.type)) {
          opponentSunk.add(hitShip);
        }
        updatedSunk[opponent.id] = opponentSunk;
      } else {
        outcome = ShotOutcome.hit;
      }
    }

    final record = ShotRecord(
      shooterId: playerId,
      targetId: opponent.id,
      pos: target,
      outcome: outcome,
      turnNumber: state.turnNumber,
      sunkShip: sunkShipType,
    );

    final updatedShots = [...state.shots, record];
    final updatedStats = Map<String, PlayerStats>.from(state.playerStats);
    final currentStats = updatedStats[playerId] ?? const PlayerStats();
    updatedStats[playerId] = currentStats.recordShot(
      isHit: hitShip != null,
      sankShip: sunkShipType != null,
      turnElapsedMs: turnElapsedMs,
    );

    final allSunk = opponentSunk.length == ShipType.values.length;
    if (allSunk) {
      return EngineResult.ok(
        state.copyWith(
          shots: updatedShots,
          sunkFleets: updatedSunk,
          playerStats: updatedStats,
          phase: GamePhase.finished,
          winnerId: playerId,
        ),
      );
    }

    final keepTurn =
        state.config.rules.extraShotOnHit && outcome != ShotOutcome.miss;
    final nextPlayerIndex = keepTurn
        ? state.currentPlayerIndex
        : (state.currentPlayerIndex + 1) % state.config.players.length;
    final nextTurnNumber = keepTurn ? state.turnNumber : state.turnNumber + 1;

    return EngineResult.ok(
      state.copyWith(
        shots: updatedShots,
        sunkFleets: updatedSunk,
        playerStats: updatedStats,
        currentPlayerIndex: nextPlayerIndex,
        turnNumber: nextTurnNumber,
      ),
    );
  }

  GameState rematch(GameState previous) => newGame(previous.config);
}
