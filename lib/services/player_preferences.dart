import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Lightweight persistence abstraction for local player settings (zero external plugins).
abstract class PlayerPreferences {
  Future<String?> loadPlayerName();
  Future<void> savePlayerName(String name);
}

/// Platform-backed preferences using Android SharedPreferences and iOS UserDefaults.
class NativePlayerPreferences implements PlayerPreferences {
  static const MethodChannel _channel =
      MethodChannel('com.battleship/preferences');

  @override
  Future<String?> loadPlayerName() async {
    try {
      final value = await _channel.invokeMethod<String>('getSavedName');
      final trimmed = value?.trim();
      return (trimmed != null && trimmed.isNotEmpty) ? trimmed : null;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } on FlutterError {
      return null;
    }
  }

  @override
  Future<void> savePlayerName(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    try {
      await _channel.invokeMethod<void>('saveName', {'name': trimmed});
    } on MissingPluginException {
      // No-op in tests / unsupported platforms.
    } on PlatformException {
      // Non-fatal; keep in-memory value.
    } on FlutterError {
      // No-op in pure Dart unit tests without ServicesBinding.
    }
  }
}
