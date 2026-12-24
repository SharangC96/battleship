/// Standard 10×10 Battleship grid coordinate (`row`: 0..9, `col`: 0..9).
/// Displayed as `A1`–`J10` (`col` maps to A–J, `row` maps to 1–10).
class GridPos {
  const GridPos(this.row, this.col);

  final int row;
  final int col;

  static const int boardSize = 10;
  static const int totalCells = boardSize * boardSize;

  static const List<String> colLabels = [
    'A',
    'B',
    'C',
    'D',
    'E',
    'F',
    'G',
    'H',
    'I',
    'J',
  ];

  bool get isInBounds =>
      row >= 0 && row < boardSize && col >= 0 && col < boardSize;

  int get index => row * boardSize + col;

  String get label => '${colLabels[col]}${row + 1}';

  static GridPos fromIndex(int index) =>
      GridPos(index ~/ boardSize, index % boardSize);

  Map<String, dynamic> toJson() => {'r': row, 'c': col};

  static GridPos fromJson(Map<String, dynamic> json) =>
      GridPos(json['r'] as int, json['c'] as int);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GridPos && other.row == row && other.col == col;

  @override
  int get hashCode => Object.hash(row, col);

  @override
  String toString() => label;
}

enum ShipOrientation {
  horizontal,
  vertical;

  ShipOrientation get toggled => this == ShipOrientation.horizontal
      ? ShipOrientation.vertical
      : ShipOrientation.horizontal;

  String get shortLabel => this == ShipOrientation.horizontal ? 'H' : 'V';

  static ShipOrientation fromName(String? name) =>
      name == 'vertical' ? ShipOrientation.vertical : ShipOrientation.horizontal;
}

/// The classic Milton Bradley / Hasbro 5-ship fleet (17 total hull segments).
enum ShipType {
  carrier(label: 'Carrier', shortLabel: 'CV', length: 5),
  battleship(label: 'Battleship', shortLabel: 'BB', length: 4),
  cruiser(label: 'Cruiser', shortLabel: 'CA', length: 3),
  submarine(label: 'Submarine', shortLabel: 'SS', length: 3),
  destroyer(label: 'Destroyer', shortLabel: 'DD', length: 2);

  const ShipType({
    required this.label,
    required this.shortLabel,
    required this.length,
  });

  final String label;
  final String shortLabel;
  final int length;

  static int get totalFleetCells =>
      values.fold(0, (sum, ship) => sum + ship.length);

  static ShipType fromName(String name) =>
      values.firstWhere((e) => e.name == name);
}

/// A ship positioned on a player's 10×10 ocean grid.
class PlacedShip {
  const PlacedShip({
    required this.type,
    required this.origin,
    required this.orientation,
  });

  final ShipType type;
  final GridPos origin;
  final ShipOrientation orientation;

  List<GridPos> get cells => List.generate(type.length, (i) {
        return orientation == ShipOrientation.horizontal
            ? GridPos(origin.row, origin.col + i)
            : GridPos(origin.row + i, origin.col);
      });

  bool occupies(GridPos pos) {
    if (orientation == ShipOrientation.horizontal) {
      return pos.row == origin.row &&
          pos.col >= origin.col &&
          pos.col < origin.col + type.length;
    }
    return pos.col == origin.col &&
        pos.row >= origin.row &&
        pos.row < origin.row + type.length;
  }

  Map<String, dynamic> toJson() => {
        't': type.name,
        'o': origin.toJson(),
        'd': orientation.name,
      };

  static PlacedShip fromJson(Map<String, dynamic> json) => PlacedShip(
        type: ShipType.fromName(json['t'] as String),
        origin: GridPos.fromJson(json['o'] as Map<String, dynamic>),
        orientation: ShipOrientation.fromName(json['d'] as String?),
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlacedShip &&
          other.type == type &&
          other.origin == origin &&
          other.orientation == orientation;

  @override
  int get hashCode => Object.hash(type, origin, orientation);
}
