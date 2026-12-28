import 'package:material_ui/material_ui.dart';

import '../../models/game_config.dart';
import '../../models/game_state.dart';
import '../../models/ship.dart';
import '../../multiplayer/game_controller.dart';
import '../theme.dart';
import '../widgets/battle_log_widget.dart';
import '../widgets/fleet_status_strip.dart';
import '../widgets/game_stats_card.dart';
import '../widgets/incoming_shot_dialog.dart';
import '../widgets/privacy_curtain.dart';
import '../widgets/rules_sheet.dart';
import '../widgets/sea_grid_widget.dart';
import '../widgets/ship_painter.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.controller});

  final GameController controller;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  bool _showEnemyRadarTab = true;
  bool _victoryOverlayDismissed = false;
  bool _isDraggingShip = false;
  GamePhase? _lastPhase;
  String? _lastShownIncomingShotKey;
  DialogRoute<IncomingShotAction>? _activeShotDialogRoute;

  void _maybeShowIncomingShotDialog(
    GameController c,
    GameState s,
    PlayerProfile viewer,
    PlayerProfile opponent,
    bool showPrivacy,
  ) {
    if (s.phase == GamePhase.setup) {
      _lastShownIncomingShotKey = null;
      return;
    }
    if (s.phase != GamePhase.battle || showPrivacy) return;

    final shot = s.lastShot;
    if (shot == null ||
        shot.shooterId == viewer.id ||
        shot.targetId != viewer.id) {
      return;
    }

    final key =
        '${shot.turnNumber}:${shot.shooterId}:${shot.targetId}:${shot.pos.row},${shot.pos.col}';
    if (key == _lastShownIncomingShotKey) return;
    _lastShownIncomingShotKey = key;

    ShipType? hitShipType;
    if (shot.isHitOrSunk) {
      for (final ship in s.fleetOf(viewer.id)) {
        if (ship.occupies(shot.pos)) {
          hitShipType = ship.type;
          break;
        }
      }
    }
    final isYourTurn = c.canActInBattle;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final liveState = c.state;
      final livePrivacy =
          c.mode == GameMode.passAndPlay && c.privacyCurtainVisible;
      if (liveState == null ||
          liveState.phase != GamePhase.battle ||
          livePrivacy) {
        return;
      }

      final nav = Navigator.of(context);
      final prevRoute = _activeShotDialogRoute;
      if (prevRoute != null && prevRoute.isActive) {
        nav.removeRoute(prevRoute);
      }

      final route = DialogRoute<IncomingShotAction>(
        context: context,
        barrierDismissible: true,
        barrierColor: Colors.black.withValues(alpha: 0.38),
        builder: (_) => IncomingShotDialog(
          shot: shot,
          opponentName: opponent.name,
          isYourTurn: isYourTurn,
          hitShipType: hitShipType,
        ),
      );
      _activeShotDialogRoute = route;
      nav.push(route).then((action) {
        if (_activeShotDialogRoute == route) {
          _activeShotDialogRoute = null;
        }
        if (!mounted || action == null) return;
        if (action == IncomingShotAction.viewMyFleet) {
          setState(() => _showEnemyRadarTab = false);
        } else if (action == IncomingShotAction.dismiss && isYourTurn) {
          setState(() => _showEnemyRadarTab = true);
        }
      });
    });
  }

  void _showRules() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const RulesSheet(),
    );
  }

  Future<void> _handleRadarTap(GridPos pos) async {
    final c = widget.controller;
    final s = c.state;
    final viewerId = c.viewerPlayerId;
    if (s == null || viewerId == null || !c.canActInBattle) return;

    final opponent = s.opponentOf(viewerId);
    if (s.shotAt(opponent.id, pos) != null) {
      return;
    }

    if (!c.hasChosenFireMode) {
      final choice = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: BattleshipTheme.ocean,
          title: const Text(
            'Confirm shots?',
            style: TextStyle(color: BattleshipTheme.foam),
          ),
          content: Text(
            'Do you want to confirm before firing at ${pos.label} every turn, '
            'or fire directly on tap?',
            style: const TextStyle(color: BattleshipTheme.mist),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Ask Every Time'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              style: FilledButton.styleFrom(
                backgroundColor: BattleshipTheme.sonar,
                foregroundColor: BattleshipTheme.abyss,
              ),
              child: const Text('Fire Directly'),
            ),
          ],
        ),
      );
      if (choice == null || !mounted) return;
      c.setFireModePreference(confirmEachShot: choice);
      if (choice) {
        final confirmed = await _confirmShotDialog(pos);
        if (!confirmed || !mounted) return;
      }
      c.fireAt(pos);
      return;
    }

    if (c.confirmBeforeFiring) {
      final confirmed = await _confirmShotDialog(pos);
      if (!confirmed || !mounted) return;
    }
    c.fireAt(pos);
  }

  Future<bool> _confirmShotDialog(GridPos pos) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BattleshipTheme.ocean,
        title: Text(
          'Fire at ${pos.label}?',
          style: const TextStyle(color: BattleshipTheme.foam),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: BattleshipTheme.hitRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('FIRE'),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _confirmLeave() async {
    final shouldLeave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BattleshipTheme.ocean,
        title: const Text(
          'Leave Match?',
          style: TextStyle(color: BattleshipTheme.foam),
        ),
        content: const Text(
          'Leaving will end your current game session.',
          style: TextStyle(color: BattleshipTheme.mist),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: BattleshipTheme.hitRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (shouldLeave == true && mounted) {
      await widget.controller.leaveSession();
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final s = c.state;
        if (s == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (_lastPhase != s.phase) {
          if (s.phase == GamePhase.setup) {
            _victoryOverlayDismissed = false;
            _showEnemyRadarTab = true;
          } else if (s.phase == GamePhase.battle) {
            _showEnemyRadarTab = true;
          }
          _lastPhase = s.phase;
        }

        final viewer = c.viewerProfile!;
        final opponent = c.opponentProfile!;
        final showPrivacy =
            c.mode == GameMode.passAndPlay && c.privacyCurtainVisible;

        _maybeShowIncomingShotDialog(c, s, viewer, opponent, showPrivacy);

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _confirmLeave();
          },
          child: Scaffold(
            appBar: AppBar(
              title: Text(
                s.phase == GamePhase.setup
                    ? 'Deploy Fleet'
                    : s.phase == GamePhase.finished
                        ? 'Battle Complete'
                        : 'Turn ${s.turnNumber}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: _confirmLeave,
              ),
              actions: [
                if (s.isGameOver && _victoryOverlayDismissed)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: TextButton.icon(
                      onPressed: () =>
                          setState(() => _victoryOverlayDismissed = false),
                      icon: const Icon(
                        Icons.emoji_events_rounded,
                        size: 16,
                        color: BattleshipTheme.brass,
                      ),
                      label: const Text(
                        'Results',
                        style: TextStyle(color: BattleshipTheme.brassLight),
                      ),
                    ),
                  ),
                IconButton(
                  tooltip: 'Rules',
                  icon: const Icon(Icons.help_outline_rounded),
                  onPressed: _showRules,
                ),
              ],
            ),
            body: Stack(
              children: [
                if (s.phase == GamePhase.setup)
                  _buildSetupView(c, s, viewer, opponent)
                else
                  _buildBattleView(c, s, viewer, opponent),

                // Victory overlay (dismissible to inspect final boards)
                if (s.isGameOver && !_victoryOverlayDismissed)
                  _buildVictoryOverlay(c, s, viewer),

                // Pass & Play handoff curtain
                if (showPrivacy)
                  PrivacyCurtain(
                    player: viewer,
                    subtitle: s.phase == GamePhase.setup
                        ? 'Position your 5 ships secretly'
                        : 'Your turn to fire on enemy waters',
                    buttonLabel: s.phase == GamePhase.setup
                        ? 'Reveal My Fleet Grid'
                        : 'Reveal My Radar & Fleet',
                    onReveal: c.revealPassAndPlayScreen,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Setup Phase
  // ---------------------------------------------------------------------------

  Widget _buildSetupView(
    GameController c,
    GameState s,
    PlayerProfile viewer,
    PlayerProfile opponent,
  ) {
    final fleet = c.viewerFleet;
    final isLocked = c.isViewerFleetReady;
    final placedTypes = fleet.map((ship) => ship.type).toSet();
    final canLock = c.isViewerFleetComplete && !isLocked;

    final selectedShip = c.selectedShipToPlace;
    final selectedIsPlaced =
        selectedShip != null && placedTypes.contains(selectedShip);
    final unplacedSelected =
        selectedShip != null && !placedTypes.contains(selectedShip)
            ? selectedShip
            : null;

    return SingleChildScrollView(
      key: ValueKey('setup-scroll-${viewer.id}'),
      physics: _isDraggingShip
          ? const NeverScrollableScrollPhysics()
          : const ClampingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Admiral header banner
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: BattleshipTheme.oceanSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isLocked
                        ? BattleshipTheme.readyGreen
                        : BattleshipTheme.sonar.withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isLocked
                          ? Icons.check_circle_rounded
                          : Icons.directions_boat_rounded,
                      color: isLocked
                          ? BattleshipTheme.readyGreen
                          : BattleshipTheme.sonar,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isLocked
                                ? '${viewer.name} — Fleet Locked!'
                                : '${viewer.name} — Position Your Fleet',
                            style: const TextStyle(
                              color: BattleshipTheme.foam,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            isLocked
                                ? 'Waiting for ${opponent.name} to finish deployment...'
                                : '${fleet.length}/5 placed • Drag to move • Tap ship to rotate',
                            style: const TextStyle(
                              color: BattleshipTheme.mist,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              if (c.lastError != null) ...[
                const SizedBox(height: 8),
                _errorBanner(c),
              ],

              const SizedBox(height: 12),

              // Controls row: Rotate, Randomize, Clear
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: isLocked ? null : c.toggleOrientation,
                      style: selectedIsPlaced
                          ? OutlinedButton.styleFrom(
                              side: const BorderSide(
                                color: BattleshipTheme.brass,
                                width: 1.5,
                              ),
                              foregroundColor: BattleshipTheme.brassLight,
                            )
                          : null,
                      icon: Icon(
                        selectedIsPlaced
                            ? Icons.rotate_right_rounded
                            : (c.placementOrientation ==
                                    ShipOrientation.horizontal
                                ? Icons.swap_horiz_rounded
                                : Icons.swap_vert_rounded),
                        size: 18,
                      ),
                      label: Text(
                        selectedIsPlaced
                            ? 'Rotate ${selectedShip.label}'
                            : (c.placementOrientation ==
                                    ShipOrientation.horizontal
                                ? 'Horizontal'
                                : 'Vertical'),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    onPressed: isLocked ? null : c.randomizeViewerFleet,
                    icon: const Icon(Icons.shuffle_rounded, size: 18),
                    label: const Text('Random'),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    tooltip: 'Clear fleet',
                    onPressed:
                        isLocked || fleet.isEmpty ? null : c.clearViewerFleet,
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // 10×10 Placement grid (direct drag-and-drop + tap to select/rotate/place)
              SeaGridWidget(
                visibleShips: fleet,
                shots: const [],
                highlightedShipType: c.selectedShipToPlace,
                interactive: !isLocked,
                enableShipDragging: !isLocked,
                unplacedSelectedShip: unplacedSelected,
                placementOrientation: c.placementOrientation,
                onValidatePlacement: c.canPlaceShipAt,
                onShipDropped: (type, origin, orientation) {
                  c.moveShipTo(
                    type,
                    origin,
                    orientation,
                    selectNextIfNew: !placedTypes.contains(type),
                  );
                },
                onDragActiveChanged: (active) {
                  if (_isDraggingShip != active) {
                    setState(() => _isDraggingShip = active);
                  }
                },
                onCellTap: c.placeOrPickShipAt,
              ),

              const SizedBox(height: 12),

              // Ship dock
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ShipType.values.map((ship) {
                  final isPlaced = placedTypes.contains(ship);
                  final isSelected = c.selectedShipToPlace == ship;
                  return ChoiceChip(
                    showCheckmark: false,
                    selected: isSelected,
                    onSelected: isLocked
                        ? null
                        : (_) => c.selectShipToPlace(
                              isSelected ? null : ship,
                            ),
                    selectedColor:
                        BattleshipTheme.brass.withValues(alpha: 0.28),
                    backgroundColor: BattleshipTheme.oceanSurface,
                    side: BorderSide(
                      color: isSelected
                          ? BattleshipTheme.brass
                          : (isPlaced
                              ? BattleshipTheme.readyGreen
                              : BattleshipTheme.gridBorder),
                      width: isSelected ? 1.8 : 1.0,
                    ),
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isPlaced)
                          const Padding(
                            padding: EdgeInsets.only(right: 4),
                            child: Icon(
                              Icons.check_rounded,
                              size: 13,
                              color: BattleshipTheme.readyGreen,
                            ),
                          ),
                        ShipIconWidget(
                          type: ship,
                          height: 14,
                          isHighlighted: isSelected,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${ship.label} (${ship.length})',
                          style: TextStyle(
                            color: isSelected
                                ? BattleshipTheme.brassLight
                                : BattleshipTheme.foam,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),

              const SizedBox(height: 16),

              FilledButton.icon(
                onPressed: canLock ? c.lockViewerFleetReady : null,
                style: FilledButton.styleFrom(
                  backgroundColor: BattleshipTheme.readyGreen,
                  foregroundColor: BattleshipTheme.abyss,
                ),
                icon: Icon(
                  isLocked ? Icons.hourglass_top_rounded : Icons.lock_rounded,
                ),
                label: Text(
                  isLocked
                      ? 'Waiting for Opponent...'
                      : 'Lock Fleet & Ready',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Battle & Finished Phase
  // ---------------------------------------------------------------------------

  Widget _buildBattleView(
    GameController c,
    GameState s,
    PlayerProfile viewer,
    PlayerProfile opponent,
  ) {
    final canFire = c.canActInBattle;
    final lastShot = s.lastShot;

    final enemyShots = s.shotsAgainst(opponent.id);
    final myShots = s.shotsAgainst(viewer.id);

    // Reveal full enemy fleet at Game Over; during battle only reveal sunk ships (if rule enabled).
    final visibleEnemyShips = s.isGameOver
        ? s.fleetOf(opponent.id)
        : (s.config.rules.revealSunkShip
            ? s.sunkShipsOf(opponent.id)
            : const <PlacedShip>[]);

    final enemySunkTypes =
        s.sunkShipsOf(opponent.id).map((ship) => ship.type).toSet();
    final mySunkTypes =
        s.sunkShipsOf(viewer.id).map((ship) => ship.type).toSet();

    final myHitCounts = <ShipType, int>{};
    for (final ship in s.fleetOf(viewer.id)) {
      myHitCounts[ship.type] =
          myShots.where((shot) => shot.isHitOrSunk && ship.occupies(shot.pos)).length;
    }

    final lastShotOnEnemy =
        lastShot?.targetId == opponent.id ? lastShot?.pos : null;
    final lastShotOnMe = lastShot?.targetId == viewer.id ? lastShot?.pos : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 760;

        final enemyGridCard = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _gridLabel(
              'ENEMY WATERS — ${opponent.name.toUpperCase()}',
              BattleshipTheme.sonar,
              trailing: canFire ? 'Tap to fire' : 'Tracking',
            ),
            const SizedBox(height: 6),
            SeaGridWidget(
              visibleShips: visibleEnemyShips,
              shots: enemyShots,
              lastShotPos: lastShotOnEnemy,
              isEnemyRadar: true,
              interactive: canFire,
              onCellTap: _handleRadarTap,
            ),
          ],
        );

        final myGridCard = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _gridLabel(
              'MY FLEET — ${viewer.name.toUpperCase()}',
              BattleshipTheme.brass,
              trailing: '${s.shipsRemaining(viewer.id)}/5 afloat',
            ),
            const SizedBox(height: 6),
            SeaGridWidget(
              visibleShips: s.fleetOf(viewer.id),
              shots: myShots,
              lastShotPos: lastShotOnMe,
              interactive: false,
            ),
          ],
        );

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isWide ? 980 : 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Active turn & last shot banner
                  _turnBanner(s, viewer, opponent, canFire, lastShot),

                  if (c.lastError != null) ...[
                    const SizedBox(height: 8),
                    _errorBanner(c),
                  ],

                  const SizedBox(height: 10),

                  // Fleet health strips
                  FleetStatusStrip(
                    label: 'ENEMY FLEET',
                    sunkTypes: enemySunkTypes,
                    accentColor: BattleshipTheme.sonar,
                  ),
                  const SizedBox(height: 6),
                  FleetStatusStrip(
                    label: 'MY FLEET',
                    sunkTypes: mySunkTypes,
                    hitCounts: myHitCounts,
                    accentColor: BattleshipTheme.brass,
                  ),

                  const SizedBox(height: 12),

                  if (isWide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: enemyGridCard),
                        const SizedBox(width: 20),
                        Expanded(child: myGridCard),
                      ],
                    )
                  else ...[
                    SegmentedButton<bool>(
                      style: ButtonStyle(
                        backgroundColor: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.selected)
                              ? BattleshipTheme.oceanSurface
                              : BattleshipTheme.abyss,
                        ),
                        foregroundColor: const WidgetStatePropertyAll(
                          BattleshipTheme.foam,
                        ),
                        side: const WidgetStatePropertyAll(
                          BorderSide(color: BattleshipTheme.gridBorder),
                        ),
                      ),
                      segments: const [
                        ButtonSegment<bool>(
                          value: true,
                          icon: Icon(Icons.gps_fixed_rounded, size: 16),
                          label: Text('Enemy Radar'),
                        ),
                        ButtonSegment<bool>(
                          value: false,
                          icon: Icon(Icons.directions_boat_rounded, size: 16),
                          label: Text('My Fleet'),
                        ),
                      ],
                      selected: {_showEnemyRadarTab},
                      onSelectionChanged: (selection) => setState(
                        () => _showEnemyRadarTab = selection.first,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _showEnemyRadarTab ? enemyGridCard : myGridCard,
                  ],

                  const SizedBox(height: 14),

                  BattleLogWidget(state: s),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _turnBanner(
    GameState s,
    PlayerProfile viewer,
    PlayerProfile opponent,
    bool canFire,
    ShotRecord? lastShot,
  ) {
    final color = s.isGameOver
        ? BattleshipTheme.brass
        : (canFire ? BattleshipTheme.sonar : BattleshipTheme.steel);
    final title = s.isGameOver
        ? '${s.playerById(s.winnerId!).name} Wins!'
        : (canFire
            ? 'Your Turn — Select a Target'
            : 'Waiting for ${opponent.name} to Fire...');

    String subtitle = s.config.rules.extraShotOnHit
        ? 'Streak rule ON: hits grant an extra shot'
        : 'Standard rules: 1 shot per turn';
    if (lastShot != null) {
      final shooter = s.playerById(lastShot.shooterId).name;
      final outcome = switch (lastShot.outcome) {
        ShotOutcome.miss => 'MISS',
        ShotOutcome.hit => 'HIT!',
        ShotOutcome.sunk => 'SUNK ${lastShot.sunkShip?.label ?? 'Ship'}!',
      };
      subtitle = 'Last salvo: $shooter fired ${lastShot.pos.label} — $outcome';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.75)),
      ),
      child: Row(
        children: [
          Icon(
            s.isGameOver
                ? Icons.emoji_events_rounded
                : (canFire
                    ? Icons.gps_fixed_rounded
                    : Icons.hourglass_bottom_rounded),
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: BattleshipTheme.foam,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: BattleshipTheme.mist,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _gridLabel(String text, Color color, {required String trailing}) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
            ),
          ),
        ),
        Text(
          trailing,
          style: const TextStyle(
            color: BattleshipTheme.mist,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _errorBanner(GameController c) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: BattleshipTheme.hitRed.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: BattleshipTheme.hitRed),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline,
            color: BattleshipTheme.hitRed,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              c.lastError!,
              style: const TextStyle(color: BattleshipTheme.foam, fontSize: 12.5),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 16),
            visualDensity: VisualDensity.compact,
            onPressed: c.clearError,
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Victory Overlay
  // ---------------------------------------------------------------------------

  Widget _buildVictoryOverlay(
    GameController c,
    GameState s,
    PlayerProfile viewer,
  ) {
    final winner = s.playerById(s.winnerId!);
    final didViewerWin =
        c.mode == GameMode.passAndPlay || winner.id == viewer.id;

    return Container(
      color: BattleshipTheme.abyss.withValues(alpha: 0.88),
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Card(
            color: BattleshipTheme.ocean,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: BattleshipTheme.brass, width: 1.8),
            ),
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      didViewerWin
                          ? Icons.emoji_events_rounded
                          : Icons.anchor_rounded,
                      size: 48,
                      color: didViewerWin
                          ? BattleshipTheme.brass
                          : BattleshipTheme.mist,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${winner.name} Wins!',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            color: BattleshipTheme.foam,
                            fontWeight: FontWeight.w900,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      didViewerWin
                          ? 'Enemy fleet completely sunk in ${s.shots.length} total salvos.'
                          : 'Your fleet was sunk. Better luck next sortie!',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: BattleshipTheme.mist,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 16),
                    GameStatsCard(state: s),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () =>
                                setState(() => _victoryOverlayDismissed = true),
                            child: const Text('View Final Boards'),
                          ),
                        ),
                        if (c.mode != GameMode.bluetoothClient) ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton(
                              onPressed: c.rematch,
                              style: FilledButton.styleFrom(
                                backgroundColor: BattleshipTheme.brass,
                                foregroundColor: BattleshipTheme.abyss,
                              ),
                              child: const Text('Rematch'),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () async {
                        await c.leaveSession();
                        if (mounted) {
                          Navigator.of(context)
                              .popUntil((route) => route.isFirst);
                        }
                      },
                      child: const Text(
                        'Return Home',
                        style: TextStyle(color: BattleshipTheme.mist),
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
  }
}
