import 'game_config.dart';
import 'ship.dart';

enum GamePhase {
  setup,
  battle,
  finished;

  static GamePhase fromName(String? name) =>
      values.firstWhere((e) => e.name == name, orElse: () => GamePhase.setup);
}

enum ShotOutcome {
  miss,
  hit,
  sunk;

  static ShotOutcome fromName(String name) =>
      values.firstWhere((e) => e.name == name);
}

class ShotRecord {
  const ShotRecord({
    required this.shooterId,
    required this.targetId,
    required this.pos,
    required this.outcome,
    required this.turnNumber,
    this.sunkShip,
  });

  final String shooterId;
  final String targetId;
  final GridPos pos;
  final ShotOutcome outcome;
  final int turnNumber;
  final ShipType? sunkShip;

  bool get isHitOrSunk => outcome != ShotOutcome.miss;

  Map<String, dynamic> toJson() => {
        's': shooterId,
        't': targetId,
        'p': pos.toJson(),
        'o': outcome.name,
        'n': turnNumber,
        if (sunkShip != null) 'k': sunkShip!.name,
      };

  static ShotRecord fromJson(Map<String, dynamic> json) => ShotRecord(
        shooterId: json['s'] as String,
        targetId: json['t'] as String,
        pos: GridPos.fromJson(json['p'] as Map<String, dynamic>),
        outcome: ShotOutcome.fromName(json['o'] as String),
        turnNumber: json['n'] as int? ?? 1,
        sunkShip: json['k'] != null
            ? ShipType.fromName(json['k'] as String)
            : null,
      );
}

class PlayerStats {
  const PlayerStats({
    this.shotsFired = 0,
    this.hits = 0,
    this.misses = 0,
    this.shipsSunk = 0,
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.totalTimeMs = 0,
    this.turnsTaken = 0,
  });

  final int shotsFired;
  final int hits;
  final int misses;
  final int shipsSunk;
  final int currentStreak;
  final int longestStreak;
  final int totalTimeMs;
  final int turnsTaken;

  double get accuracyPercent =>
      shotsFired == 0 ? 0 : (hits / shotsFired) * 100.0;

  double get averageTurnMs =>
      turnsTaken == 0 ? 0 : totalTimeMs / turnsTaken;

  PlayerStats recordShot({
    required bool isHit,
    required bool sankShip,
    int? turnElapsedMs,
  }) {
    final nextStreak = isHit ? currentStreak + 1 : 0;
    return PlayerStats(
      shotsFired: shotsFired + 1,
      hits: hits + (isHit ? 1 : 0),
      misses: misses + (isHit ? 0 : 1),
      shipsSunk: shipsSunk + (sankShip ? 1 : 0),
      currentStreak: nextStreak,
      longestStreak: nextStreak > longestStreak ? nextStreak : longestStreak,
      totalTimeMs: totalTimeMs + (turnElapsedMs ?? 0),
      turnsTaken: turnsTaken + (turnElapsedMs != null ? 1 : 0),
    );
  }

  Map<String, dynamic> toJson() => {
        'shots': shotsFired,
        'hits': hits,
        'misses': misses,
        'sunk': shipsSunk,
        'streak': currentStreak,
        'best': longestStreak,
        'ms': totalTimeMs,
        'turns': turnsTaken,
      };

  static PlayerStats fromJson(Map<String, dynamic> json) => PlayerStats(
        shotsFired: json['shots'] as int? ?? 0,
        hits: json['hits'] as int? ?? 0,
        misses: json['misses'] as int? ?? 0,
        shipsSunk: json['sunk'] as int? ?? 0,
        currentStreak: json['streak'] as int? ?? 0,
        longestStreak: json['best'] as int? ?? 0,
        totalTimeMs: json['ms'] as int? ?? 0,
        turnsTaken: json['turns'] as int? ?? 0,
      );
}

/// Complete authoritative game state for 2-player standard Battleship.
class GameState {
  const GameState({
    required this.config,
    required this.phase,
    required this.fleets,
    required this.fleetReady,
    required this.sunkFleets,
    required this.shots,
    required this.currentPlayerIndex,
    required this.turnNumber,
    required this.playerStats,
    this.winnerId,
  });

  final GameConfig config;
  final GamePhase phase;

  /// Placed ships keyed by playerId.
  /// On remote clients, opponent's entry is empty during setup/battle so
  /// hidden ship coordinates never leave the host device.
  final Map<String, List<PlacedShip>> fleets;

  /// Whether each player has locked in their 5-ship fleet during setup.
  final Map<String, bool> fleetReady;

  /// Ships that have been completely sunk (safe to expose to both players).
  final Map<String, List<PlacedShip>> sunkFleets;

  /// All shots fired in chronological order.
  final List<ShotRecord> shots;

  final int currentPlayerIndex;
  final int turnNumber;
  final Map<String, PlayerStats> playerStats;
  final String? winnerId;

  bool get isGameOver => phase == GamePhase.finished && winnerId != null;

  PlayerProfile get currentPlayer => config.players[currentPlayerIndex];

  PlayerProfile opponentOf(String playerId) =>
      config.players.firstWhere((p) => p.id != playerId);

  PlayerProfile playerById(String playerId) =>
      config.players.firstWhere((p) => p.id == playerId);

  ShotRecord? get lastShot => shots.isEmpty ? null : shots.last;

  List<ShotRecord> shotsBy(String shooterId) =>
      shots.where((s) => s.shooterId == shooterId).toList();

  List<ShotRecord> shotsAgainst(String targetId) =>
      shots.where((s) => s.targetId == targetId).toList();

  ShotRecord? shotAt(String targetId, GridPos pos) {
    for (final s in shots) {
      if (s.targetId == targetId && s.pos == pos) return s;
    }
    return null;
  }

  List<PlacedShip> fleetOf(String playerId) =>
      fleets[playerId] ?? const [];

  List<PlacedShip> sunkShipsOf(String playerId) =>
      sunkFleets[playerId] ?? const [];

  bool isReady(String playerId) => fleetReady[playerId] ?? false;

  int shipsRemaining(String playerId) =>
      ShipType.values.length - sunkShipsOf(playerId).length;

  /// Returns whether a ship owned by [ownerId] has all cells hit.
  bool isShipSunk(String ownerId, ShipType type) =>
      sunkShipsOf(ownerId).any((s) => s.type == type);

  /// Strips un-sunk opponent ship placements so clients cannot peek over Bluetooth.
  GameState sanitizeForPlayer(String viewerId) {
    if (phase == GamePhase.finished) {
      return this;
    }
    final sanitizedFleets = <String, List<PlacedShip>>{};
    for (final p in config.players) {
      sanitizedFleets[p.id] = p.id == viewerId
          ? List<PlacedShip>.from(fleets[p.id] ?? const [])
          : const [];
    }
    return copyWith(fleets: sanitizedFleets);
  }

  GameState copyWith({
    GameConfig? config,
    GamePhase? phase,
    Map<String, List<PlacedShip>>? fleets,
    Map<String, bool>? fleetReady,
    Map<String, List<PlacedShip>>? sunkFleets,
    List<ShotRecord>? shots,
    int? currentPlayerIndex,
    int? turnNumber,
    Map<String, PlayerStats>? playerStats,
    String? winnerId,
    bool clearWinner = false,
  }) =>
      GameState(
        config: config ?? this.config,
        phase: phase ?? this.phase,
        fleets: fleets ?? this.fleets,
        fleetReady: fleetReady ?? this.fleetReady,
        sunkFleets: sunkFleets ?? this.sunkFleets,
        shots: shots ?? this.shots,
        currentPlayerIndex: currentPlayerIndex ?? this.currentPlayerIndex,
        turnNumber: turnNumber ?? this.turnNumber,
        playerStats: playerStats ?? this.playerStats,
        winnerId: clearWinner ? null : (winnerId ?? this.winnerId),
      );

  Map<String, dynamic> toJson() => {
        'config': config.toJson(),
        'phase': phase.name,
        'fleets': fleets.map(
          (k, v) => MapEntry(k, v.map((s) => s.toJson()).toList()),
        ),
        'ready': fleetReady,
        'sunk': sunkFleets.map(
          (k, v) => MapEntry(k, v.map((s) => s.toJson()).toList()),
        ),
        'shots': shots.map((s) => s.toJson()).toList(),
        'turnIdx': currentPlayerIndex,
        'turnNum': turnNumber,
        'stats': playerStats.map((k, v) => MapEntry(k, v.toJson())),
        if (winnerId != null) 'winner': winnerId,
      };

  static GameState fromJson(Map<String, dynamic> json) {
    final fleetsRaw = (json['fleets'] as Map<String, dynamic>?) ?? const {};
    final readyRaw = (json['ready'] as Map<String, dynamic>?) ?? const {};
    final sunkRaw = (json['sunk'] as Map<String, dynamic>?) ?? const {};
    final statsRaw = (json['stats'] as Map<String, dynamic>?) ?? const {};
    return GameState(
      config: GameConfig.fromJson(json['config'] as Map<String, dynamic>),
      phase: GamePhase.fromName(json['phase'] as String?),
      fleets: fleetsRaw.map(
        (k, v) => MapEntry(
          k,
          (v as List<dynamic>)
              .map((s) => PlacedShip.fromJson(s as Map<String, dynamic>))
              .toList(),
        ),
      ),
      fleetReady: readyRaw.map((k, v) => MapEntry(k, v as bool)),
      sunkFleets: sunkRaw.map(
        (k, v) => MapEntry(
          k,
          (v as List<dynamic>)
              .map((s) => PlacedShip.fromJson(s as Map<String, dynamic>))
              .toList(),
        ),
      ),
      shots: ((json['shots'] as List<dynamic>?) ?? const [])
          .map((s) => ShotRecord.fromJson(s as Map<String, dynamic>))
          .toList(),
      currentPlayerIndex: json['turnIdx'] as int? ?? 0,
      turnNumber: json['turnNum'] as int? ?? 1,
      playerStats: statsRaw.map(
        (k, v) => MapEntry(k, PlayerStats.fromJson(v as Map<String, dynamic>)),
      ),
      winnerId: json['winner'] as String?,
    );
  }
}
