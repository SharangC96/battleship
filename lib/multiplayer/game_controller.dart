import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../engine/game_engine.dart';
import '../models/game_config.dart';
import '../models/game_state.dart';
import '../models/ship.dart';
import 'game_transport.dart';
import 'protocol.dart';

/// Coordinates game state across Pass & Play, Bluetooth Host, and Bluetooth Client modes.
class GameController extends ChangeNotifier {
  GameController({
    GameEngine? engine,
    GameTransport? transport,
    DateTime Function()? clock,
  })  : _engine = engine ?? GameEngine(),
        _transport = transport ?? BluetoothClassicTransport(),
        _clock = clock ?? DateTime.now {
    _localPlayerId = 'p-${Random().nextInt(1 << 20).toRadixString(16)}';
    _transportSub = _transport.events.listen(_onTransportEvent);
  }

  final GameEngine _engine;
  final GameTransport _transport;
  final DateTime Function() _clock;
  DateTime? _turnStartedAt;
  StreamSubscription<TransportEvent>? _transportSub;

  late final String _localPlayerId;
  String get localPlayerId => _localPlayerId;

  GameMode _mode = GameMode.passAndPlay;
  GameMode get mode => _mode;

  String _localName = 'Admiral 1';
  String get localName => _localName;

  BattleRules _rules = const BattleRules();
  BattleRules get rules => _rules;

  List<PlayerProfile> _lobbyPlayers = const [];
  List<PlayerProfile> get lobbyPlayers => _lobbyPlayers;

  /// Maps Bluetooth `clientId` -> `playerId` on host.
  final Map<String, String> _clientToPlayerId = {};

  final List<BluetoothPeerDevice> _discoveredDevices = [];
  List<BluetoothPeerDevice> get discoveredDevices =>
      List.unmodifiable(_discoveredDevices);

  bool _isScanning = false;
  bool get isScanning => _isScanning;

  bool _bluetoothReady = false;
  bool get bluetoothReady => _bluetoothReady;

  bool _isHosting = false;
  bool get isHosting => _isHosting;

  bool _isConnectedToHost = false;
  bool get isConnectedToHost => _isConnectedToHost;

  String? _statusMessage;
  String? get statusMessage => _statusMessage;

  String? _lastError;
  String? get lastError => _lastError;

  GameState? _state;
  GameState? get state => _state;

  /// Local ship placement draft used by a Bluetooth client before locking in,
  /// so enemy/host devices never see un-submitted ship coordinates.
  List<PlacedShip> _clientDraftFleet = const [];

  ShipType? _selectedShipToPlace = ShipType.carrier;
  ShipType? get selectedShipToPlace => _selectedShipToPlace;

  ShipOrientation _placementOrientation = ShipOrientation.horizontal;
  ShipOrientation get placementOrientation => _placementOrientation;

  /// Pass & Play setup tracker: 0 = player 0 placing ships, 1 = player 1 placing ships.
  int _passAndPlaySetupIndex = 0;

  /// In Pass & Play, hides the previous player's fleet & shots until Ready is tapped.
  bool _privacyCurtainVisible = false;
  bool get privacyCurtainVisible => _privacyCurtainVisible;

  bool _privacyCurtainEnabled = true;
  bool get privacyCurtainEnabled => _privacyCurtainEnabled;

  /// Optional one-time direct tap vs confirm-each-shot preference (mirrors Sequent).
  bool _hasChosenFireMode = false;
  bool get hasChosenFireMode => _hasChosenFireMode;

  bool _confirmBeforeFiring = false;
  bool get confirmBeforeFiring => _confirmBeforeFiring;

  bool get isMultiplayer => _mode != GameMode.passAndPlay;
  bool get isHost => _mode == GameMode.bluetoothHost;

  int? _consumeTurnElapsedMs() {
    final started = _turnStartedAt;
    if (started == null) return null;
    final elapsed = _clock().difference(started).inMilliseconds;
    return elapsed < 0 ? 0 : elapsed;
  }

  void _syncTurnTimerAfterTransition() {
    final s = _state;
    if (s == null || s.phase != GamePhase.battle) {
      _turnStartedAt = null;
      return;
    }
    if (_mode == GameMode.passAndPlay && _privacyCurtainVisible) {
      _turnStartedAt = null;
      return;
    }
    _turnStartedAt = _clock();
  }

  /// Player whose fleet & radar are currently displayed on this device.
  String? get viewerPlayerId {
    final s = state;
    if (s == null) return null;
    if (_mode == GameMode.passAndPlay) {
      if (s.phase == GamePhase.setup) {
        return s.config.players[_passAndPlaySetupIndex].id;
      }
      if (s.phase == GamePhase.finished) {
        return s.winnerId ?? s.config.players.first.id;
      }
      return s.currentPlayer.id;
    }
    return _localPlayerId;
  }

  PlayerProfile? get viewerProfile {
    final s = state;
    final id = viewerPlayerId;
    if (s == null || id == null) return null;
    return s.playerById(id);
  }

  PlayerProfile? get opponentProfile {
    final s = state;
    final id = viewerPlayerId;
    if (s == null || id == null) return null;
    return s.opponentOf(id);
  }

  List<PlacedShip> get viewerFleet {
    final s = state;
    final id = viewerPlayerId;
    if (s == null || id == null) return const [];
    if (_mode == GameMode.bluetoothClient &&
        s.phase == GamePhase.setup &&
        !s.isReady(id)) {
      return _clientDraftFleet;
    }
    return s.fleetOf(id);
  }

  bool get isViewerFleetReady {
    final s = state;
    final id = viewerPlayerId;
    if (s == null || id == null) return false;
    return s.isReady(id);
  }

  bool get isViewerFleetComplete {
    final s = state;
    if (s == null) return false;
    return _engine.isFleetComplete(
      viewerFleet,
      disallowAdjacent: s.config.rules.disallowAdjacentShips,
    );
  }

  bool get canActInBattle {
    final s = state;
    if (s == null || s.phase != GamePhase.battle) return false;
    if (_mode == GameMode.passAndPlay) return !_privacyCurtainVisible;
    return s.currentPlayer.id == _localPlayerId;
  }

  bool canPlaceShipAt(ShipType type, GridPos origin, ShipOrientation orientation) {
    final s = state;
    if (s == null || s.phase != GamePhase.setup) return false;
    return _engine.canPlaceShip(
      viewerFleet,
      PlacedShip(type: type, origin: origin, orientation: orientation),
      ignoreType: type,
      disallowAdjacent: s.config.rules.disallowAdjacentShips,
    );
  }

  // ---------------------------------------------------------------------------
  // Preferences & setup
  // ---------------------------------------------------------------------------

  void setLocalName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    _localName = trimmed;
    notifyListeners();
  }

  void updateRules(BattleRules rules) {
    _rules = rules;
    if (_isHosting) _broadcastLobbyState();
    notifyListeners();
  }

  void setPrivacyCurtainEnabled(bool enabled) {
    _privacyCurtainEnabled = enabled;
    if (!enabled) {
      final wasHidden = _privacyCurtainVisible;
      _privacyCurtainVisible = false;
      if (wasHidden && _state?.phase == GamePhase.battle) {
        _turnStartedAt = _clock();
      }
    }
    notifyListeners();
  }

  void revealPassAndPlayScreen() {
    _privacyCurtainVisible = false;
    if (_state?.phase == GamePhase.battle && _turnStartedAt == null) {
      _turnStartedAt = _clock();
    }
    notifyListeners();
  }

  void setFireModePreference({required bool confirmEachShot}) {
    _hasChosenFireMode = true;
    _confirmBeforeFiring = confirmEachShot;
    notifyListeners();
  }

  void clearError() {
    _lastError = null;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Pass & Play setup
  // ---------------------------------------------------------------------------

  void preparePassAndPlay() {
    _mode = GameMode.passAndPlay;
    _isHosting = false;
    _isConnectedToHost = false;
    _statusMessage = null;
    _lastError = null;
    _lobbyPlayers = [
      PlayerProfile(id: 'local-0', name: _localName, isHost: true),
      const PlayerProfile(id: 'local-1', name: 'Admiral 2'),
    ];
    notifyListeners();
  }

  void renameLobbyPlayer(int index, String name) {
    if (index < 0 || index >= _lobbyPlayers.length) return;
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final list = List<PlayerProfile>.from(_lobbyPlayers);
    list[index] = list[index].copyWith(name: trimmed);
    _lobbyPlayers = list;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Bluetooth Classic Host / Join
  // ---------------------------------------------------------------------------

  Future<bool> _ensureBluetoothReady() async {
    final supported = await _transport.isSupported();
    if (!supported) {
      _bluetoothReady = false;
      _lastError =
          'Bluetooth Classic is not available on this device. You can still use Pass & Play!';
      notifyListeners();
      return false;
    }
    final permitted = await _transport.requestPermissions();
    if (!permitted) {
      _bluetoothReady = false;
      _lastError = 'Bluetooth permission is required for local multiplayer.';
      notifyListeners();
      return false;
    }
    final enabled = await _transport.isEnabled();
    if (!enabled) {
      final turnedOn = await _transport.requestEnable();
      if (!turnedOn) {
        _bluetoothReady = false;
        _lastError = 'Turn on Bluetooth to host or join a local game.';
        notifyListeners();
        return false;
      }
    }
    _bluetoothReady = true;
    _lastError = null;
    notifyListeners();
    return true;
  }

  Future<void> startBluetoothHost({required String hostName}) async {
    _mode = GameMode.bluetoothHost;
    _localName = hostName.trim().isEmpty ? 'Host' : hostName.trim();
    _clientToPlayerId.clear();
    _lobbyPlayers = [
      PlayerProfile(id: _localPlayerId, name: _localName, isHost: true),
    ];
    _statusMessage = 'Preparing Bluetooth host...';
    notifyListeners();

    if (!await _ensureBluetoothReady()) {
      _statusMessage = null;
      notifyListeners();
      return;
    }

    await _transport.requestDiscoverable(durationSeconds: 180);
    await _transport.startHost();
    _isHosting = true;
    _statusMessage = 'Waiting for opponent to connect via Bluetooth...';
    notifyListeners();
  }

  Future<void> prepareBluetoothJoin({required String playerName}) async {
    _mode = GameMode.bluetoothClient;
    _localName = playerName.trim().isEmpty ? 'Admiral' : playerName.trim();
    _isHosting = false;
    _isConnectedToHost = false;
    _discoveredDevices.clear();
    _statusMessage = 'Checking Bluetooth...';
    notifyListeners();

    if (!await _ensureBluetoothReady()) {
      _statusMessage = null;
      notifyListeners();
      return;
    }

    final paired = await _transport.getPairedDevices();
    for (final d in paired) {
      if (!_discoveredDevices.contains(d)) _discoveredDevices.add(d);
    }
    _statusMessage = 'Select your host device or scan for nearby phones.';
    notifyListeners();
  }

  Future<void> scanForDevices() async {
    if (!await _ensureBluetoothReady()) return;
    _isScanning = true;
    _statusMessage = 'Scanning for nearby Bluetooth devices...';
    notifyListeners();
    await _transport.startDiscovery();
  }

  Future<void> stopScan() async {
    _isScanning = false;
    await _transport.stopDiscovery();
    notifyListeners();
  }

  Future<void> connectToHostDevice(BluetoothPeerDevice device) async {
    await stopScan();
    _statusMessage = 'Connecting to ${device.name}...';
    _lastError = null;
    notifyListeners();
    await _transport.connectToHost(device.address);
  }

  Future<void> leaveSession() async {
    if (_isHosting) {
      await _transport.stopHost();
    } else if (_isConnectedToHost) {
      await _transport.sendToHost(
        WireMessage.leave(playerId: _localPlayerId).encodeLine(),
      );
      await _transport.disconnect();
    }
    await _transport.stopDiscovery();
    _isHosting = false;
    _isConnectedToHost = false;
    _isScanning = false;
    _clientToPlayerId.clear();
    _state = null;
    _clientDraftFleet = const [];
    _selectedShipToPlace = ShipType.carrier;
    _placementOrientation = ShipOrientation.horizontal;
    _passAndPlaySetupIndex = 0;
    _privacyCurtainVisible = false;
    _turnStartedAt = null;
    _statusMessage = null;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Game lifecycle
  // ---------------------------------------------------------------------------

  bool startGame() {
    if (_lobbyPlayers.length != 2) {
      _lastError = 'Need 2 players to start Battleship.';
      notifyListeners();
      return false;
    }
    if (_mode == GameMode.bluetoothClient) {
      _lastError = 'Only the host can start the match.';
      notifyListeners();
      return false;
    }

    final config = GameConfig(players: _lobbyPlayers, rules: _rules);
    _state = _engine.newGame(config);
    _clientDraftFleet = const [];
    _selectedShipToPlace = ShipType.carrier;
    _placementOrientation = ShipOrientation.horizontal;
    _passAndPlaySetupIndex = 0;
    _privacyCurtainVisible =
        _mode == GameMode.passAndPlay && _privacyCurtainEnabled;
    _lastError = null;
    _turnStartedAt = null;

    if (isHost) {
      _broadcastGameState(isStart: true);
    }
    notifyListeners();
    return true;
  }

  bool rematch() {
    final s = _state;
    if (s == null || _mode == GameMode.bluetoothClient) return false;
    _state = _engine.rematch(s);
    _clientDraftFleet = const [];
    _selectedShipToPlace = ShipType.carrier;
    _placementOrientation = ShipOrientation.horizontal;
    _passAndPlaySetupIndex = 0;
    _privacyCurtainVisible =
        _mode == GameMode.passAndPlay && _privacyCurtainEnabled;
    _lastError = null;
    _turnStartedAt = null;
    if (isHost) {
      _broadcastGameState(isStart: true);
    }
    notifyListeners();
    return true;
  }

  // ---------------------------------------------------------------------------
  // Setup phase actions
  // ---------------------------------------------------------------------------

  void selectShipToPlace(ShipType? type) {
    _selectedShipToPlace = type;
    _lastError = null;
    notifyListeners();
  }

  void toggleOrientation() {
    _placementOrientation = _placementOrientation.toggled;
    notifyListeners();
  }

  void _selectNextUnplacedShip(List<PlacedShip> fleet) {
    final placedTypes = fleet.map((s) => s.type).toSet();
    for (final t in ShipType.values) {
      if (!placedTypes.contains(t)) {
        _selectedShipToPlace = t;
        return;
      }
    }
    _selectedShipToPlace = null;
  }

  void placeOrPickShipAt(GridPos pos) {
    final s = _state;
    final id = viewerPlayerId;
    if (s == null || id == null || s.phase != GamePhase.setup || s.isReady(id)) {
      return;
    }

    // If user taps an already placed ship without a different ship selected (or
    // tapping the same ship), pick it up for easy repositioning.
    final existing = viewerFleet.where((ship) => ship.occupies(pos)).toList();
    if (existing.isNotEmpty && _selectedShipToPlace == null) {
      _selectedShipToPlace = existing.first.type;
      _placementOrientation = existing.first.orientation;
      _lastError = null;
      notifyListeners();
      return;
    }

    final type = _selectedShipToPlace;
    if (type == null) {
      _lastError = 'All ships placed! Tap a ship to move it or tap Ready.';
      notifyListeners();
      return;
    }

    if (_mode == GameMode.bluetoothClient) {
      final candidate = PlacedShip(
        type: type,
        origin: pos,
        orientation: _placementOrientation,
      );
      if (!_engine.canPlaceShip(
        _clientDraftFleet,
        candidate,
        ignoreType: type,
        disallowAdjacent: s.config.rules.disallowAdjacentShips,
      )) {
        _lastError = s.config.rules.disallowAdjacentShips
            ? 'Invalid position — ships must fit on the grid and cannot touch.'
            : 'Invalid position — ships must fit on the grid without overlapping.';
        notifyListeners();
        return;
      }
      final updated = List<PlacedShip>.from(_clientDraftFleet)
        ..removeWhere((ship) => ship.type == type)
        ..add(candidate);
      _clientDraftFleet = updated;
      _lastError = null;
      _selectNextUnplacedShip(updated);
      notifyListeners();
      return;
    }

    final res = _engine.placeShip(
      s,
      playerId: id,
      type: type,
      origin: pos,
      orientation: _placementOrientation,
    );
    if (!res.isOk) {
      _lastError = res.error;
    } else {
      _state = res.state;
      _lastError = null;
      _selectNextUnplacedShip(_state!.fleetOf(id));
    }
    notifyListeners();
  }

  void randomizeViewerFleet() {
    final s = _state;
    final id = viewerPlayerId;
    if (s == null || id == null || s.phase != GamePhase.setup || s.isReady(id)) {
      return;
    }

    if (_mode == GameMode.bluetoothClient) {
      _clientDraftFleet = _engine.generateRandomFleet(rules: s.config.rules);
      _selectedShipToPlace = null;
      _lastError = null;
      notifyListeners();
      return;
    }

    final res = _engine.randomizeFleet(s, playerId: id);
    if (res.isOk) {
      _state = res.state;
      _selectedShipToPlace = null;
      _lastError = null;
    } else {
      _lastError = res.error;
    }
    notifyListeners();
  }

  void clearViewerFleet() {
    final s = _state;
    final id = viewerPlayerId;
    if (s == null || id == null || s.phase != GamePhase.setup || s.isReady(id)) {
      return;
    }

    if (_mode == GameMode.bluetoothClient) {
      _clientDraftFleet = const [];
      _selectedShipToPlace = ShipType.carrier;
      _lastError = null;
      notifyListeners();
      return;
    }

    final res = _engine.clearFleet(s, playerId: id);
    if (res.isOk) {
      _state = res.state;
      _selectedShipToPlace = ShipType.carrier;
      _lastError = null;
    }
    notifyListeners();
  }

  void lockViewerFleetReady() {
    final s = _state;
    final id = viewerPlayerId;
    if (s == null || id == null || s.phase != GamePhase.setup) return;

    if (!isViewerFleetComplete) {
      _lastError = 'Place all 5 ships before locking in your fleet.';
      notifyListeners();
      return;
    }

    if (_mode == GameMode.bluetoothClient) {
      _transport.sendToHost(
        WireMessage.lockFleet(
          playerId: id,
          fleet: _clientDraftFleet,
        ).encodeLine(),
      );
      _lastError = null;
      _statusMessage = 'Fleet locked! Waiting for host...';
      notifyListeners();
      return;
    }

    final res = _engine.lockFleetReady(s, playerId: id);
    if (!res.isOk) {
      _lastError = res.error;
      notifyListeners();
      return;
    }

    _state = res.state;
    _lastError = null;

    if (_mode == GameMode.passAndPlay) {
      if (_state!.phase == GamePhase.setup) {
        _passAndPlaySetupIndex = 1;
        _selectedShipToPlace = ShipType.carrier;
        _placementOrientation = ShipOrientation.horizontal;
        _privacyCurtainVisible = _privacyCurtainEnabled;
      } else if (_state!.phase == GamePhase.battle) {
        _privacyCurtainVisible = _privacyCurtainEnabled;
        _syncTurnTimerAfterTransition();
      }
    } else if (isHost) {
      _syncTurnTimerAfterTransition();
      _broadcastGameState();
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Battle phase actions
  // ---------------------------------------------------------------------------

  void fireAt(GridPos target) {
    final s = _state;
    final id = viewerPlayerId;
    if (s == null || id == null || !canActInBattle) return;

    if (_mode == GameMode.bluetoothClient) {
      final opponent = s.opponentOf(id);
      if (s.shotAt(opponent.id, target) != null) {
        _lastError = '${target.label} has already been targeted.';
        notifyListeners();
        return;
      }
      _transport.sendToHost(
        WireMessage.fireShot(playerId: id, target: target).encodeLine(),
      );
      _lastError = null;
      notifyListeners();
      return;
    }

    _applyFireShotAuthoritative(playerId: id, target: target);
  }

  void _applyFireShotAuthoritative({
    required String playerId,
    required GridPos target,
    String? originClientId,
  }) {
    final s = _state;
    if (s == null) return;
    final prevTurnIndex = s.currentPlayerIndex;
    final res = _engine.fireShot(
      s,
      playerId: playerId,
      target: target,
      turnElapsedMs: _consumeTurnElapsedMs(),
    );
    if (!res.isOk) {
      if (originClientId != null) {
        _transport.sendToClient(
          originClientId,
          WireMessage.error(res.error!).encodeLine(),
        );
      } else {
        _lastError = res.error;
      }
      notifyListeners();
      return;
    }

    _state = res.state;
    _lastError = null;
    if (_mode == GameMode.passAndPlay &&
        _privacyCurtainEnabled &&
        _state!.phase == GamePhase.battle &&
        _state!.currentPlayerIndex != prevTurnIndex) {
      _privacyCurtainVisible = true;
    }
    _syncTurnTimerAfterTransition();
    if (isHost) _broadcastGameState();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Host broadcasts & transport events
  // ---------------------------------------------------------------------------

  void _broadcastLobbyState() {
    final msg = WireMessage.lobbyState(
      players: _lobbyPlayers,
      rules: _rules,
    ).encodeLine();
    for (final clientId in _clientToPlayerId.keys) {
      _transport.sendToClient(clientId, msg);
    }
  }

  void _broadcastGameState({bool isStart = false}) {
    final s = _state;
    if (s == null) return;
    for (final entry in _clientToPlayerId.entries) {
      final sanitized = s.sanitizeForPlayer(entry.value);
      final msg = isStart
          ? WireMessage.startGame(sanitizedState: sanitized)
          : WireMessage.stateSnapshot(sanitizedState: sanitized);
      _transport.sendToClient(entry.key, msg.encodeLine());
    }
  }

  void _onTransportEvent(TransportEvent event) {
    switch (event) {
      case DeviceFoundEvent(:final device):
        if (!_discoveredDevices.contains(device)) {
          _discoveredDevices.add(device);
          notifyListeners();
        }
      case DiscoveryFinishedEvent():
        _isScanning = false;
        _statusMessage = _discoveredDevices.isEmpty
            ? 'No nearby devices found. Pair phones in Android Settings and try again.'
            : 'Tap your host device to connect.';
        notifyListeners();
      case ClientConnectedEvent(:final clientId, :final deviceName):
        _statusMessage = '$deviceName connected. Waiting for player info...';
        _clientToPlayerId.putIfAbsent(clientId, () => 'bt-$clientId');
        notifyListeners();
      case ClientDisconnectedEvent(:final clientId):
        final pid = _clientToPlayerId.remove(clientId);
        if (pid != null && _state == null) {
          _lobbyPlayers = _lobbyPlayers.where((p) => p.id != pid).toList();
          _broadcastLobbyState();
        }
        _statusMessage = 'Opponent disconnected.';
        notifyListeners();
      case ConnectedToHostEvent(:final hostName):
        _isConnectedToHost = true;
        _statusMessage = 'Connected to $hostName!';
        _lastError = null;
        _transport.sendToHost(
          WireMessage.hello(playerId: _localPlayerId, name: _localName)
              .encodeLine(),
        );
        notifyListeners();
      case DisconnectedFromHostEvent():
        _isConnectedToHost = false;
        _statusMessage = 'Disconnected from host.';
        notifyListeners();
      case MessageReceivedEvent(:final senderId, :final line):
        _handleWireLine(senderId, line);
      case TransportErrorEvent(:final message):
        _lastError = message;
        notifyListeners();
    }
  }

  void _handleWireLine(String senderId, String line) {
    final msg = WireMessage.tryDecodeLine(line);
    if (msg == null) return;

    if (isHost) {
      switch (msg.type) {
        case WireMessageType.hello:
          final playerId = msg.payload['playerId'] as String? ?? 'bt-$senderId';
          final name = msg.payload['name'] as String? ?? 'Admiral';
          _clientToPlayerId[senderId] = playerId;
          final existing = _lobbyPlayers.any((p) => p.id == playerId);
          if (!existing && _lobbyPlayers.length < 2) {
            _lobbyPlayers = [
              ..._lobbyPlayers,
              PlayerProfile(id: playerId, name: name),
            ];
          }
          _statusMessage = '$name joined the lobby.';
          _broadcastLobbyState();
          notifyListeners();
        case WireMessageType.gameAction:
          final kindName = msg.payload['kind'] as String?;
          final playerId = _clientToPlayerId[senderId] ??
              (msg.payload['playerId'] as String? ?? '');
          if (kindName == GameActionKind.lockFleet.name && _state != null) {
            final fleetJson =
                (msg.payload['fleet'] as List<dynamic>?) ?? const [];
            final fleet = fleetJson
                .map((e) => PlacedShip.fromJson(e as Map<String, dynamic>))
                .toList();
            final res = _engine.lockFleetReady(
              _state!,
              playerId: playerId,
              submittedFleet: fleet,
            );
            if (res.isOk) {
              _state = res.state;
              _syncTurnTimerAfterTransition();
              _broadcastGameState();
            } else {
              _transport.sendToClient(
                senderId,
                WireMessage.error(res.error!).encodeLine(),
              );
            }
            notifyListeners();
          } else if (kindName == GameActionKind.fireShot.name && _state != null) {
            final target = GridPos.fromJson(
              msg.payload['target'] as Map<String, dynamic>,
            );
            _applyFireShotAuthoritative(
              playerId: playerId,
              target: target,
              originClientId: senderId,
            );
          }
        case WireMessageType.leave:
          final pid = _clientToPlayerId.remove(senderId);
          if (pid != null && _state == null) {
            _lobbyPlayers = _lobbyPlayers.where((p) => p.id != pid).toList();
            _broadcastLobbyState();
            notifyListeners();
          }
        default:
          break;
      }
      return;
    }

    // Client handling
    switch (msg.type) {
      case WireMessageType.lobbyState:
        _lobbyPlayers = (msg.payload['players'] as List<dynamic>)
            .map((p) => PlayerProfile.fromJson(p as Map<String, dynamic>))
            .toList();
        _rules = BattleRules.fromJson(
          (msg.payload['rules'] as Map<String, dynamic>?) ?? const {},
        );
        notifyListeners();
      case WireMessageType.startGame:
        _state = GameState.fromJson(
          msg.payload['state'] as Map<String, dynamic>,
        );
        _clientDraftFleet = const [];
        _selectedShipToPlace = ShipType.carrier;
        _placementOrientation = ShipOrientation.horizontal;
        _lastError = null;
        _statusMessage = null;
        notifyListeners();
      case WireMessageType.stateSnapshot:
        _state = GameState.fromJson(
          msg.payload['state'] as Map<String, dynamic>,
        );
        _lastError = null;
        if (_state!.phase == GamePhase.battle) {
          _statusMessage = null;
        }
        notifyListeners();
      case WireMessageType.error:
        _lastError = msg.payload['message'] as String? ?? 'Action rejected.';
        notifyListeners();
      default:
        break;
    }
  }

  @override
  void dispose() {
    _transportSub?.cancel();
    _transport.dispose();
    super.dispose();
  }
}
