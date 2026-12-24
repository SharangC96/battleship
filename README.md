# Battleship

<p align="center">
  <img src="docs/screenshots/hero_banner.jpg" alt="Battleship Naval Sonar Banner" width="100%" />
</p>

An offline 2-player **standard Battleship** naval combat game built with **Flutter (Android-first, portable to iOS)** — styled and architected just like [`sequent`](https://github.com/SharangC96/sequent). Play head-to-head over **Bluetooth Classic (RFCOMM)** with zero internet and no Google Play Services required, or use **Pass & Play** on a single phone with privacy handoff curtains.

## Screenshots

| Home | Fleet Setup | Enemy Radar | Victory & Stats |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/home.png" alt="Battleship Home Screen" width="200" /> | <img src="docs/screenshots/setup_fleet.png" alt="Battleship Fleet Deployment Grid" width="200" /> | <img src="docs/screenshots/battle_radar.png" alt="Battleship Enemy Radar and Recent Salvos" width="200" /> | <img src="docs/screenshots/victory_stats.png" alt="Battleship Victory Overlay and Stats" width="200" /> |

*App screenshots rendered directly from the Flutter widgets (`HomeScreen` and `GameScreen`).*

## Features

### Standard Battleship Rules (10×10)
- **Classic 5-ship fleet** (17 hull segments):
  - **Carrier** (5)
  - **Battleship** (4)
  - **Cruiser** (3)
  - **Submarine** (3)
  - **Destroyer** (2)
- **Setup Phase**: Tap a ship from the dock and tap any cell on the A1–J10 grid (with **Horizontal / Vertical** toggle, **Randomize**, **Clear**, and reposition support). Ships cannot overlap or go out of bounds.
- **Battle Phase**: Alternating **1 shot per turn** (standard rules). Every shot reports **MISS**, **HIT**, or **SUNK `<Ship>`** and updates the live **Recent Salvos** ledger and **Fleet Status** health strips.
- **Victory & Post-Game Reveal**: Sink all 5 enemy ships to win, revealing both fleets completely along with accuracy %, shots fired, ships sunk, longest hit streak, and average turn time. Includes **View Final Boards** and **Rematch**.

### Optional House Rules (off by default for standard play)
- **Extra shot on hit** — Keep firing until you miss.
- **No adjacent ships** — Prevent ships from touching during setup.
- **Reveal sunk ship outline** — Enabled by default so sunk enemy hulls appear on radar.

### Offline Local Multiplayer
- **Bluetooth Classic (RFCOMM)** host-client architecture in Kotlin (`BluetoothBridge.kt`) over Flutter `MethodChannel` / `EventChannel`:
  - No internet, Wi-Fi router, or Google Play Services required
  - Host-authoritative state synchronization using JSON-lines framing
  - **Dedicated RFCOMM UUID** so Battleship does not collide with Sequent
  - **2-player connection guard**
  - **Anti-peek sanitization**: un-sunk opponent ship coordinates are never sent over Bluetooth until sunk or game over
  - Proper runtime permission handling for Android 12+ (`BLUETOOTH_SCAN`, `BLUETOOTH_CONNECT`, `BLUETOOTH_ADVERTISE`) and legacy Android ≤ 11
- **Transport abstraction**: [`GameTransport`](lib/multiplayer/game_transport.dart) keeps networking decoupled from [`GameEngine`](lib/engine/game_engine.dart).

## Project Structure

```text
lib/
  main.dart
  models/        # GridPos, ShipType, PlacedShip, GameConfig, BattleRules, GameState
  engine/        # Pure standard Battleship GameEngine
  multiplayer/   # Wire protocol, GameTransport, BluetoothClassicTransport, GameController
  ui/            # Naval sonar theme, widgets, Home/Lobby/Game screens
android/app/src/main/kotlin/com/battleship/battleship/
  BluetoothBridge.kt
  MainActivity.kt
test/
  game_engine_test.dart
  widget_test.dart
```

## Development

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

## Download APK (GitHub Actions)

Workflows in [`.github/workflows/ci.yml`](.github/workflows/ci.yml) and [`.github/workflows/build-apk.yml`](.github/workflows/build-apk.yml) automatically analyze, test, and build an installable release/debug APK artifact (`battleship-android-release-apk`) on every push to `main`, pull request, or manual workflow dispatch.
