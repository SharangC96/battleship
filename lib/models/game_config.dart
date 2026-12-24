enum GameMode {
  passAndPlay,
  bluetoothHost,
  bluetoothClient,
}

class PlayerProfile {
  const PlayerProfile({
    required this.id,
    required this.name,
    this.isHost = false,
  });

  final String id;
  final String name;
  final bool isHost;

  PlayerProfile copyWith({String? name, bool? isHost}) => PlayerProfile(
        id: id,
        name: name ?? this.name,
        isHost: isHost ?? this.isHost,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'isHost': isHost,
      };

  static PlayerProfile fromJson(Map<String, dynamic> json) => PlayerProfile(
        id: json['id'] as String,
        name: json['name'] as String? ?? 'Admiral',
        isHost: json['isHost'] as bool? ?? false,
      );
}

/// Optional house rules (defaults strictly match standard Battleship).
class BattleRules {
  const BattleRules({
    this.extraShotOnHit = false,
    this.disallowAdjacentShips = false,
    this.revealSunkShip = true,
  });

  /// Popular house rule: player keeps firing after scoring a hit or sink.
  /// Defaults to `false` (standard alternating 1-shot-per-turn rules).
  final bool extraShotOnHit;

  /// Optional rule preventing ships from touching even orthogonally/diagonally.
  /// Defaults to `false` (standard rules allow adjacent ships).
  final bool disallowAdjacentShips;

  /// Reveals a ship's full outline & name on the enemy radar once sunk.
  final bool revealSunkShip;

  BattleRules copyWith({
    bool? extraShotOnHit,
    bool? disallowAdjacentShips,
    bool? revealSunkShip,
  }) =>
      BattleRules(
        extraShotOnHit: extraShotOnHit ?? this.extraShotOnHit,
        disallowAdjacentShips:
            disallowAdjacentShips ?? this.disallowAdjacentShips,
        revealSunkShip: revealSunkShip ?? this.revealSunkShip,
      );

  Map<String, dynamic> toJson() => {
        'extraShotOnHit': extraShotOnHit,
        'disallowAdjacentShips': disallowAdjacentShips,
        'revealSunkShip': revealSunkShip,
      };

  static BattleRules fromJson(Map<String, dynamic> json) => BattleRules(
        extraShotOnHit: json['extraShotOnHit'] as bool? ?? false,
        disallowAdjacentShips: json['disallowAdjacentShips'] as bool? ?? false,
        revealSunkShip: json['revealSunkShip'] as bool? ?? true,
      );
}

class GameConfig {
  const GameConfig({
    required this.players,
    this.rules = const BattleRules(),
  });

  final List<PlayerProfile> players;
  final BattleRules rules;

  Map<String, dynamic> toJson() => {
        'players': players.map((p) => p.toJson()).toList(),
        'rules': rules.toJson(),
      };

  static GameConfig fromJson(Map<String, dynamic> json) => GameConfig(
        players: (json['players'] as List<dynamic>)
            .map((e) => PlayerProfile.fromJson(e as Map<String, dynamic>))
            .toList(),
        rules: BattleRules.fromJson(
          (json['rules'] as Map<String, dynamic>?) ?? const {},
        ),
      );
}
