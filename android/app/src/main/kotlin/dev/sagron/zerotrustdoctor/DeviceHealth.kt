package dev.sagron.zerotrustdoctor

import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.BatteryManager
import android.os.Build
import android.os.Environment
import android.os.PowerManager
import android.os.StatFs
import android.os.SystemClock
import android.provider.Settings
import java.net.Inet6Address

/**
 * Reads how the phone is doing: network, storage, memory, battery. It only
 * reads, with the two permissions in the manifest and nothing the user has
 * to grant. Each part is read by itself: one that fails is named under
 * "errors" and the others still come back.
 */
class DeviceHealth(private val context: Context) {

    fun read(): Map<String, Any?> {
        val errors = HashMap<String, String>()
        fun <T> part(name: String, block: () -> T): T? =
            try {
                block()
            } catch (e: Throwable) {
                errors[name] = e.toString()
                null
            }

        return mapOf(
            "system" to part("system.os") { system() },
            "disks" to part("system.disks") { disks() },
            "memory" to part("system.memory") { memory() },
            "network" to part("network.interfaces") { network() },
            "battery" to part("battery.state") { battery() },
            "errors" to errors,
        )
    }

    private fun system(): Map<String, Any?> = mapOf(
        "osName" to "Android ${Build.VERSION.RELEASE}",
        "osVersion" to Build.DISPLAY,
        "deviceName" to listOf(Build.MANUFACTURER, Build.MODEL)
            .filter { !it.isNullOrBlank() }.joinToString(" "),
        "uptimeSeconds" to SystemClock.elapsedRealtime() / 1000,
        "securityPatch" to Build.VERSION.SECURITY_PATCH,
        "autoTime" to globalInt(Settings.Global.AUTO_TIME)?.let { it == 1 },
    )

    private fun disks(): List<Map<String, Any?>> {
        val stat = StatFs(Environment.getDataDirectory().path)
        return listOf(
            mapOf(
                "name" to "storage",
                "totalBytes" to stat.totalBytes,
                "freeBytes" to stat.availableBytes,
            ),
        )
    }

    private fun memory(): Map<String, Any?> {
        val info = ActivityManager.MemoryInfo()
        (context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager).getMemoryInfo(info)
        return mapOf(
            "total" to info.totalMem,
            "available" to info.availMem,
            "low" to info.lowMemory,
        )
    }

    private fun network(): Map<String, Any?> {
        val manager = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        val out = HashMap<String, Any?>()
        out["airplaneMode"] = globalInt(Settings.Global.AIRPLANE_MODE_ON)?.let { it == 1 }
        out["dataSaver"] =
            manager.restrictBackgroundStatus == ConnectivityManager.RESTRICT_BACKGROUND_STATUS_ENABLED
        // Not on Android's public list of settings, but readable; a phone
        // that refuses leaves it out.
        out["privateDnsMode"] = runCatching {
            Settings.Global.getString(context.contentResolver, "private_dns_mode")
        }.getOrNull()

        val active = manager.activeNetwork
        val caps = active?.let { manager.getNetworkCapabilities(it) }
        if (active == null || caps == null) {
            out["transport"] = "none"
            return out
        }
        out["transport"] = when {
            caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> "wifi"
            caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> "cellular"
            caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> "ethernet"
            caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN) -> "vpn"
            else -> "other"
        }
        out["validated"] = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
        out["captivePortal"] = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_CAPTIVE_PORTAL)
        // A VPN is either the active network itself or sits on top of it.
        out["vpn"] = caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN) ||
            manager.allNetworks.any { network ->
                manager.getNetworkCapabilities(network)
                    ?.hasTransport(NetworkCapabilities.TRANSPORT_VPN) == true
            }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)
        ) {
            val signal = caps.signalStrength
            if (signal != NetworkCapabilities.SIGNAL_STRENGTH_UNSPECIFIED) out["wifiSignalDbm"] = signal
        }

        val link = manager.getLinkProperties(active)
        if (link != null) {
            out["privateDnsActive"] = link.isPrivateDnsActive
            out["dnsServers"] = link.dnsServers.mapNotNull { it.hostAddress }
            out["gateways"] = link.routes
                .filter { it.isDefaultRoute && it.gateway != null && it.gateway !is Inet6Address }
                .mapNotNull { it.gateway?.hostAddress }
                .distinct()
            out["interfaces"] = listOf(
                mapOf(
                    "name" to (link.interfaceName ?: "network"),
                    "up" to true,
                    "addresses" to link.linkAddresses
                        .map { it.address }
                        .filter { !it.isLoopbackAddress && !it.isLinkLocalAddress }
                        .mapNotNull { it.hostAddress },
                ),
            )
        }
        return out
    }

    /** Null on a device with no battery (a TV box, some tablets on mains). */
    private fun battery(): Map<String, Any?>? {
        // A "sticky" broadcast: asking with no receiver returns the last
        // battery state at once.
        val state: Intent? = context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val power = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        val out = HashMap<String, Any?>()
        out["powerSave"] = power.isPowerSaveMode
        if (state == null) return out
        if (!state.getBooleanExtra(BatteryManager.EXTRA_PRESENT, true)) return null
        val level = state.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
        val scale = state.getIntExtra(BatteryManager.EXTRA_SCALE, -1)
        if (level >= 0 && scale > 0) out["level"] = level * 100 / scale
        out["health"] = when (state.getIntExtra(BatteryManager.EXTRA_HEALTH, 0)) {
            BatteryManager.BATTERY_HEALTH_GOOD -> "good"
            BatteryManager.BATTERY_HEALTH_OVERHEAT -> "overheat"
            BatteryManager.BATTERY_HEALTH_DEAD -> "dead"
            BatteryManager.BATTERY_HEALTH_OVER_VOLTAGE -> "over_voltage"
            BatteryManager.BATTERY_HEALTH_UNSPECIFIED_FAILURE -> "failure"
            BatteryManager.BATTERY_HEALTH_COLD -> "cold"
            else -> "unknown"
        }
        val tenths = state.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, Int.MIN_VALUE)
        if (tenths != Int.MIN_VALUE) out["temperatureC"] = tenths / 10.0
        val status = state.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
        out["charging"] = status == BatteryManager.BATTERY_STATUS_CHARGING ||
            status == BatteryManager.BATTERY_STATUS_FULL
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val cycles = state.getIntExtra(BatteryManager.EXTRA_CYCLE_COUNT, -1)
            if (cycles > 0) out["cycles"] = cycles
        }
        return out
    }

    private fun globalInt(name: String): Int? =
        runCatching { Settings.Global.getInt(context.contentResolver, name) }.getOrNull()
}
