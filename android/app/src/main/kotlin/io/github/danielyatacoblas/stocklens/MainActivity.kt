package io.github.danielyatacoblas.stocklens

import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import android.os.Build
import android.os.PowerManager
import android.os.SystemClock
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Device channel "stocklens/device": device facts, thermal status (API 29+),
 * battery temperature and PowerManager.getThermalHeadroom (API 30+).
 * Replaces the `thermal` plugin, whose build pins a JDK 17 toolchain.
 *
 * Android documents that calling it more than once every 10 s returns NaN,
 * so the last value is cached and served again inside that window.
 * Returns null when the API level is too low; NaN means "not supported".
 */
class MainActivity : FlutterActivity() {
    private var lastHeadroom: Double = Double.NaN
    private var lastHeadroomAt: Long = 0L

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getThermalHeadroom" -> {
                        val forecast = call.argument<Int>("forecastSeconds") ?: 10
                        result.success(readHeadroom(forecast))
                    }
                    "getThermalStatus" -> result.success(readThermalStatus())
                    "getBatteryTemperature" -> result.success(readBatteryTemperature())
                    "getDeviceInfo" -> result.success(
                        mapOf(
                            "manufacturer" to Build.MANUFACTURER,
                            "model" to Build.MODEL,
                            "sdkInt" to Build.VERSION.SDK_INT,
                            "release" to Build.VERSION.RELEASE,
                            "soc" to socName(),
                            "abis" to Build.SUPPORTED_ABIS.toList(),
                        )
                    )
                    else -> result.notImplemented()
                }
            }
    }

    private fun readHeadroom(forecastSeconds: Int): Double? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return null
        val now = SystemClock.elapsedRealtime()
        if (lastHeadroomAt != 0L && now - lastHeadroomAt < MIN_INTERVAL_MS) {
            return lastHeadroom
        }
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        lastHeadroom = pm.getThermalHeadroom(forecastSeconds).toDouble()
        lastHeadroomAt = now
        return lastHeadroom
    }

    /** PowerManager thermal status 0 (none) .. 6 (shutdown); -1 below API 29. */
    private fun readThermalStatus(): Int {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return -1
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        return pm.currentThermalStatus
    }

    /** Battery temperature in °C from the sticky battery broadcast, or null. */
    private fun readBatteryTemperature(): Double? {
        val intent = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
            ?: return null
        val tenths = intent.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, Int.MIN_VALUE)
        return if (tenths == Int.MIN_VALUE) null else tenths / 10.0
    }

    private fun socName(): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val parts = listOf(Build.SOC_MANUFACTURER, Build.SOC_MODEL)
                .filter { it.isNotBlank() && it != Build.UNKNOWN }
            if (parts.isNotEmpty()) return parts.joinToString(" ")
        }
        return Build.HARDWARE
    }

    companion object {
        private const val CHANNEL = "stocklens/device"
        private const val MIN_INTERVAL_MS = 10_000L
    }
}
