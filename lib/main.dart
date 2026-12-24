import 'package:material_ui/material_ui.dart';

import 'multiplayer/game_controller.dart';
import 'ui/screens/home_screen.dart';
import 'ui/theme.dart';

void main() {
  runApp(const BattleshipApp());
}

class BattleshipApp extends StatefulWidget {
  const BattleshipApp({super.key, this.controller});

  final GameController? controller;

  @override
  State<BattleshipApp> createState() => _BattleshipAppState();
}

class _BattleshipAppState extends State<BattleshipApp> {
  late final GameController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? GameController();
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Battleship',
      debugShowCheckedModeBanner: false,
      theme: BattleshipTheme.buildTheme(),
      home: HomeScreen(controller: _controller),
    );
  }
}
