// PrivacyNetAuditChannelHandler.kt — Auditor nativo Anti-Spyware, Privacidad y Red (sin root).
// QUÉ HACE: Inspecciona en Android real servicios de Accesibilidad activos, Device Admins, apps con
//   combinaciones de permisos tipo spyware/telemetría, DNS Privado (DoT), gateway Wi-Fi real (aún
//   con VPN activa) y contadores TrafficStats de tráfico acumulado.
// CÓMO FUNCIONA: Usa PackageManager, DevicePolicyManager, Settings.Secure/Global, ConnectivityManager
//   y TrafficStats de Android sin root, sin exploits y sin datos simulados.
// POR QUÉ EXISTE: Permite detectar spyware/bloatware y retención/secuestro DNS en el dispositivo propio.
package dev.nanoai.mobile.channels

import android.app.Activity
import android.app.admin.DevicePolicyManager
import android.content.Context
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.TrafficStats
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.net.Inet4Address

class PrivacyNetAuditChannelHandler(
    private val activity: Activity,
) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "dev.nanoai.mobile/privacy_net_audit"

        private val RISK_WEIGHTS = mapOf(
            "android.permission.READ_SMS" to 30,
            "android.permission.RECEIVE_SMS" to 25,
            "android.permission.READ_CALL_LOG" to 25,
            "android.permission.RECORD_AUDIO" to 20,
            "android.permission.ACCESS_BACKGROUND_LOCATION" to 20,
            "android.permission.ACCESS_FINE_LOCATION" to 15,
            "android.permission.SYSTEM_ALERT_WINDOW" to 15,
            "android.permission.PACKAGE_USAGE_STATS" to 15,
            "android.permission.CAMERA" to 10,
            "android.permission.RECEIVE_BOOT_COMPLETED" to 10,
            "android.permission.QUERY_ALL_PACKAGES" to 10,
        )
        private val IO = java.util.concurrent.Executors.newSingleThreadExecutor()
        private val MAIN = Handler(Looper.getMainLooper())
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "auditPrivacyAndNet") {
            result.notImplemented()
            return
        }
        IO.execute { // getInstalledPackages + etiquetas son E/S pesada: fuera del hilo principal.
            val r = runCatching { collectAudit() }
            MAIN.post {
                r.onSuccess { result.success(it) }.onFailure { result.error("PRIVACY_AUDIT_ERR", it.message ?: "Error", null) }
            }
        }
    }

    private fun collectAudit(): Map<String, Any?> {
        val ctx = activity.applicationContext
        val pm = ctx.packageManager
        val a11yRaw = runCatching {
            Settings.Secure.getString(ctx.contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES)
        }.getOrNull().orEmpty()
        val a11yServices = a11yRaw.split(':').map { it.trim() }.filter { it.isNotEmpty() }

        val dpm = ctx.getSystemService(Context.DEVICE_POLICY_SERVICE) as? DevicePolicyManager
        val deviceAdmins = runCatching {
            dpm?.activeAdmins?.map { it.flattenToShortString() } ?: emptyList()
        }.getOrDefault(emptyList())

        val dnsMode = runCatching {
            Settings.Global.getString(ctx.contentResolver, "private_dns_mode")
        }.getOrNull() ?: "opportunistic"
        val dnsHost = runCatching {
            Settings.Global.getString(ctx.contentResolver, "private_dns_specifier")
        }.getOrNull().orEmpty()

        val (wifiIp, wifiGw, wifiDns, vpnActive) = inspectNetworks(ctx)
        val (scannedCount, sideloadCount, riskyApps) = scanPackages(pm)

        return mapOf(
            "accessibilityServices" to a11yServices,
            "deviceAdmins" to deviceAdmins,
            "privateDnsMode" to dnsMode,
            "privateDnsHost" to dnsHost,
            "vpnActive" to vpnActive,
            "wifiIpv4" to wifiIp,
            "wifiGateway" to wifiGw,
            "wifiDns" to wifiDns,
            "totalRxMb" to (TrafficStats.getTotalRxBytes().coerceAtLeast(0L) / (1024 * 1024)),
            "totalTxMb" to (TrafficStats.getTotalTxBytes().coerceAtLeast(0L) / (1024 * 1024)),
            "mobileRxMb" to (TrafficStats.getMobileRxBytes().coerceAtLeast(0L) / (1024 * 1024)),
            "scannedUserApps" to scannedCount,
            "sideloadedApps" to sideloadCount,
            "riskyApps" to riskyApps,
        )
    }

    @Suppress("DEPRECATION")
    private fun inspectNetworks(ctx: Context): Quad {
        val cm = ctx.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            ?: return Quad("", "", emptyList(), false)
        var wifiIp = ""
        var wifiGw = ""
        var wifiDns = emptyList<String>()
        var vpnActive = false

        for (net in cm.allNetworks) {
            val caps = cm.getNetworkCapabilities(net) ?: continue
            if (caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN)) vpnActive = true
            if (caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) {
                val lp = cm.getLinkProperties(net) ?: continue
                wifiIp = lp.linkAddresses.mapNotNull { it.address as? Inet4Address }
                    .firstOrNull()?.hostAddress ?: wifiIp
                wifiGw = lp.routes.filter { it.isDefaultRoute }
                    .mapNotNull { it.gateway as? Inet4Address }
                    .firstOrNull()?.hostAddress ?: wifiGw
                wifiDns = lp.dnsServers.mapNotNull { it.hostAddress }
            }
        }
        return Quad(wifiIp, wifiGw, wifiDns, vpnActive)
    }

    @Suppress("DEPRECATION")
    private fun scanPackages(pm: PackageManager): Triple<Int, Int, List<Map<String, Any?>>> {
        val pkgs = runCatching {
            pm.getInstalledPackages(PackageManager.GET_PERMISSIONS)
        }.getOrDefault(emptyList())

        var userCount = 0
        var sideloadCount = 0
        val flagged = mutableListOf<Pair<Int, Map<String, Any?>>>()

        for (pkg in pkgs) {
            val appInfo = pkg.applicationInfo ?: continue
            val isSystem = (appInfo.flags and ApplicationInfo.FLAG_SYSTEM) != 0
            if (isSystem) continue
            userCount++

            val installer = resolveInstaller(pm, pkg.packageName)
            val isSideload = installer.isEmpty() ||
                (!installer.contains("vending") && !installer.contains("heytap") && !installer.contains("oppo"))
            if (isSideload) sideloadCount++

            val reqPerms = pkg.requestedPermissions ?: continue
            val reqFlags = pkg.requestedPermissionsFlags ?: IntArray(reqPerms.size)
            var score = if (isSideload) 20 else 0
            val grantedRisky = mutableListOf<String>()

            for (i in reqPerms.indices) {
                val p = reqPerms[i]
                val w = RISK_WEIGHTS[p] ?: continue
                val granted = (reqFlags[i] and android.content.pm.PackageInfo.REQUESTED_PERMISSION_GRANTED) != 0
                if (granted) {
                    score += w
                    grantedRisky.add(p.substringAfterLast('.'))
                }
            }

            if (score >= 35 && grantedRisky.isNotEmpty()) {
                val label = runCatching { pm.getApplicationLabel(appInfo).toString() }
                    .getOrDefault(pkg.packageName)
                flagged.add(
                    score to mapOf(
                        "name" to label,
                        "package" to pkg.packageName,
                        "score" to score.coerceAtMost(100),
                        "installer" to (installer.ifEmpty { "sideload/desconocido" }),
                        "grantedPerms" to grantedRisky,
                    ),
                )
            }
        }

        val top = flagged.sortedByDescending { it.first }.take(10).map { it.second }
        return Triple(userCount, sideloadCount, top)
    }

    @Suppress("DEPRECATION")
    private fun resolveInstaller(pm: PackageManager, pkg: String): String = runCatching {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            pm.getInstallSourceInfo(pkg).installingPackageName.orEmpty()
        } else {
            pm.getInstallerPackageName(pkg).orEmpty()
        }
    }.getOrDefault("")

    private data class Quad(
        val ip: String,
        val gw: String,
        val dns: List<String>,
        val vpn: Boolean,
    )
}
