package com.blownights.finder.gate

import android.Manifest
import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Bridge for lib/services/gate_beacon.dart, channel "blownights/gate_beacon": state, ask, turnOn, start, current, stop. */
class GateBeaconChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private var asking: MethodChannel.Result? = null

    init {
        MethodChannel(messenger, "blownights/gate_beacon").setMethodCallHandler { call, result ->
            when (call.method) {
                "state" -> result.success(state())
                "ask" -> ask(result)
                "turnOn" -> {
                    turnOn()
                    result.success(null)
                }
                "start" -> result.success(
                    GateBeaconService.start(
                        activity.applicationContext,
                        call.argument<String>("tag") ?: "",
                        call.argument<Number>("until")?.toLong() ?: 0L,
                        call.argument<String>("title") ?: "",
                        call.argument<String>("text") ?: "",
                        call.argument<String>("off") ?: "",
                    ),
                )
                "current" -> result.success(GateBeaconService.current)
                "stop" -> {
                    GateBeaconService.stop(activity.applicationContext)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun state(): String {
        val adapter = (activity.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager)?.adapter
        return when {
            adapter == null || !activity.packageManager.hasSystemFeature(PackageManager.FEATURE_BLUETOOTH_LE) -> "none"
            !allowed() -> "denied"
            !adapter.isEnabled -> "off"
            !adapter.isMultipleAdvertisementSupported -> "none" // only answers true with Bluetooth on
            else -> "on"
        }
    }

    /** Only advertising: unlike the friend finder, no scan and so no location permission before Android 12. */
    private fun allowed() = Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
        activity.checkSelfPermission(Manifest.permission.BLUETOOTH_ADVERTISE) == PackageManager.PERMISSION_GRANTED

    private fun ask(result: MethodChannel.Result) {
        if (allowed()) {
            result.success(true)
            return
        }
        asking?.success(false)
        asking = result
        val wanted = mutableListOf(Manifest.permission.BLUETOOTH_ADVERTISE)
        // The notification is optional: denying it doesn't block the beacon.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) wanted += Manifest.permission.POST_NOTIFICATIONS
        activity.requestPermissions(wanted.toTypedArray(), PERMISSION_REQUEST)
    }

    private fun turnOn() {
        try {
            activity.startActivity(Intent(BluetoothAdapter.ACTION_REQUEST_ENABLE))
        } catch (e: SecurityException) { // Android 12+ without BLUETOOTH_CONNECT (the friend finder asks for it, not this)
            activity.startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS))
        } catch (e: ActivityNotFoundException) {
            activity.startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS))
        }
    }

    /** Forwarded from MainActivity.onRequestPermissionsResult. */
    fun onPermissionsResult(requestCode: Int): Boolean {
        if (requestCode != PERMISSION_REQUEST) return false
        asking?.success(allowed())
        asking = null
        return true
    }

    companion object {
        private const val PERMISSION_REQUEST = 4714
    }
}
