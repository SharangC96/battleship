package com.battleship.battleship

import android.content.Context
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val PREFS_NAME = "battleship_prefs"
        private const val KEY_PLAYER_NAME = "player_name"
    }

    private var bluetoothBridge: BluetoothBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val bridge = BluetoothBridge(this)
        bluetoothBridge = bridge

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.battleship/bluetooth")
            .setMethodCallHandler(bridge)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "com.battleship/bluetooth_events")
            .setStreamHandler(bridge)

        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.battleship/preferences")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getSavedName" -> {
                        result.success(prefs.getString(KEY_PLAYER_NAME, null))
                    }
                    "saveName" -> {
                        val name = call.argument<String>("name")?.trim().orEmpty()
                        if (name.isNotEmpty()) {
                            prefs.edit().putString(KEY_PLAYER_NAME, name).apply()
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (bluetoothBridge?.onActivityResult(requestCode, resultCode) == true) {
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (bluetoothBridge?.onRequestPermissionsResult(requestCode, grantResults) == true) {
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onDestroy() {
        bluetoothBridge?.dispose()
        bluetoothBridge = null
        super.onDestroy()
    }
}
