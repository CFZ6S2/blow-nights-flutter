package com.blownights.finder.gate

import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.bluetooth.le.AdvertiseCallback
import android.bluetooth.le.AdvertiseData
import android.bluetooth.le.AdvertiseSettings
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.ParcelUuid
import android.util.Log
import java.util.UUID

/**
 * Advertises a TCS Gate ticket's code while its event lasts, so the venue's phones (TCS Gate app) know who has left
 * (tcs-gate docs/SALIDAS_BLUETOOTH.md). Same payload as TCS Gate's own BeaconService: one service UUID, [PREFIX] and
 * the 8-byte code. Separate from the friend finder (finder/ProximityService.kt): each has its own advertising set and
 * its own notification, and either can run without the other. Ends by itself with the event.
 */
class GateBeaconService : Service() {
    private val main = Handler(Looper.getMainLooper())
    private var advertising: AdvertiseCallback? = null
    private var tag = ""
    private val end = Runnable { stopSelf() }

    // Bluetooth switched off and on during the event: carry on.
    private val onBluetooth = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.getIntExtra(BluetoothAdapter.EXTRA_STATE, -1)) {
                BluetoothAdapter.STATE_ON -> advertise()
                BluetoothAdapter.STATE_TURNING_OFF -> {
                    advertising = null
                    current = null
                }
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        registerReceiver(onBluetooth, IntentFilter(BluetoothAdapter.ACTION_STATE_CHANGED))
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        try {
            val note = notification(intent)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(NOTIFICATION_ID, note, ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE)
            } else {
                startForeground(NOTIFICATION_ID, note)
            }
        } catch (e: RuntimeException) { // restarted by Android without the permission, or not allowed from the background
            Log.w(TAG, "not started", e)
            stopSelf()
            return START_NOT_STICKY
        }
        val code = intent?.getStringExtra(CODE) ?: ""
        val left = (intent?.getLongExtra(UNTIL, 0L) ?: 0L) - System.currentTimeMillis()
        if (intent?.action == STOP || left <= 0 || uuidOf(code) == null) {
            stopSelf()
            return START_NOT_STICKY
        }
        main.removeCallbacks(end)
        main.postDelayed(end, left)
        if (code != tag) silence()
        tag = code
        advertise()
        return START_REDELIVER_INTENT
    }

    private val advertiser
        get() = (getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager)?.adapter?.bluetoothLeAdvertiser

    @SuppressLint("MissingPermission")
    private fun advertise() {
        val uuid = uuidOf(tag) ?: return
        if (advertising != null) return
        val callback = object : AdvertiseCallback() {
            override fun onStartSuccess(settingsInEffect: AdvertiseSettings) {
                current = tag
            }

            override fun onStartFailure(errorCode: Int) {
                Log.w(TAG, "advertising failed: $errorCode")
                advertising = null
                current = null
            }
        }
        val settings = AdvertiseSettings.Builder()
            .setAdvertiseMode(AdvertiseSettings.ADVERTISE_MODE_BALANCED)
            .setTxPowerLevel(AdvertiseSettings.ADVERTISE_TX_POWER_MEDIUM)
            .setConnectable(false)
            .build()
        val data = AdvertiseData.Builder()
            .setIncludeDeviceName(false)
            .setIncludeTxPowerLevel(false)
            .addServiceUuid(ParcelUuid(uuid))
            .build()
        try {
            val a = advertiser ?: return // Bluetooth is off: onBluetooth tries again
            advertising = callback
            a.startAdvertising(settings, data, callback)
        } catch (e: RuntimeException) {
            Log.w(TAG, "advertising not started", e)
            advertising = null
        }
    }

    @SuppressLint("MissingPermission")
    private fun silence() {
        val callback = advertising
        advertising = null
        current = null
        if (callback == null) return
        try {
            advertiser?.stopAdvertising(callback)
        } catch (e: RuntimeException) {
            Log.w(TAG, "advertising not stopped", e)
        }
    }

    private fun notification(intent: Intent?): Notification {
        val text = intent?.getStringExtra(TEXT) ?: ""
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(CHANNEL_ID, text.ifEmpty { "Blow Nights" }, NotificationManager.IMPORTANCE_LOW).apply { setShowBadge(false) },
            )
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val open = PendingIntent.getActivity(this, 0, packageManager.getLaunchIntentForPackage(packageName), PendingIntent.FLAG_IMMUTABLE)
        val stop = PendingIntent.getService(this, 1, Intent(this, GateBeaconService::class.java).setAction(STOP), PendingIntent.FLAG_IMMUTABLE)
        return builder
            .setContentTitle(intent?.getStringExtra(TITLE)?.ifEmpty { null } ?: "Blow Nights")
            .setContentText(text)
            .setSmallIcon(android.R.drawable.stat_sys_data_bluetooth)
            .setContentIntent(open)
            .setOngoing(true)
            .addAction(Notification.Action.Builder(null, intent?.getStringExtra(OFF)?.ifEmpty { null } ?: "Off", stop).build())
            .build()
    }

    override fun onDestroy() {
        main.removeCallbacks(end)
        unregisterReceiver(onBluetooth)
        silence()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    companion object {
        private const val TAG = "GateBeacon"
        private const val CHANNEL_ID = "gate_beacon"
        private const val NOTIFICATION_ID = 4713
        private const val STOP = "com.blownights.finder.STOP_GATE_BEACON"
        private const val CODE = "code"
        private const val UNTIL = "until"
        private const val TITLE = "title"
        private const val TEXT = "text"
        private const val OFF = "off"

        /** "TCSGATE" and a 1. Must match Presence.PREFIX in the TCS Gate app, which scans for nothing else. */
        private const val PREFIX = 0x5443534741544501L
        private val CODE_RE = Regex("^[0-9A-F]{16}$")

        private fun uuidOf(code: String): UUID? =
            if (CODE_RE.matches(code)) UUID(PREFIX, java.lang.Long.parseUnsignedLong(code, 16)) else null

        /** The code on air right now, or null. */
        @Volatile
        var current: String? = null
            private set

        fun start(context: Context, code: String, until: Long, title: String, text: String, off: String): Boolean {
            if (uuidOf(code) == null || until <= System.currentTimeMillis()) return false
            val intent = Intent(context, GateBeaconService::class.java)
                .putExtra(CODE, code).putExtra(UNTIL, until).putExtra(TITLE, title).putExtra(TEXT, text).putExtra(OFF, off)
            return try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) context.startForegroundService(intent) else context.startService(intent)
                true
            } catch (e: RuntimeException) {
                Log.w(TAG, "not started", e)
                false
            }
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, GateBeaconService::class.java))
        }
    }
}
