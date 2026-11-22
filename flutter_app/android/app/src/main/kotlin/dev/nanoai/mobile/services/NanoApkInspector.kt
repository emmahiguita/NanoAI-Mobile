package dev.nanoai.mobile.services

import android.content.Context
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.os.Build
import java.io.File
import java.security.MessageDigest

/**
 * Inspecciona archivos descargados (especialmente APKs) sin instalarlos para
 * entregar un reporte real de seguridad y riesgo en Nano Download Guard.
 *
 * QUÉ HACE:
 * - Delega SHA-256 y detección de MIME real a [NanoFileSignatureSniffer].
 * - Para APKs, parsea manifiesto, paquete, versión, permisos peligrosos y huella SHA-256
 *   del certificado firmante mediante `PackageManager.getPackageArchiveInfo`.
 */
internal class NanoApkInspector(private val context: Context) {

    fun inspectFile(
        path: String,
        declaredMime: String,
        sourceUrl: String,
    ): Map<String, Any> {
        val file = File(path)
        if (!file.exists() || !file.isFile) {
            return mapOf("ok" to false, "error" to "Archivo no encontrado para inspección")
        }

        val sizeBytes = file.length()
        val sha256 = NanoFileSignatureSniffer.computeSha256(file)
        val realMime = NanoFileSignatureSniffer.sniffRealMime(file)
        val normalizedDeclared = declaredMime.substringBefore(';').trim().lowercase()
        val isApk = NanoFileSignatureSniffer.looksLikeApk(file, normalizedDeclared, realMime)
        val mimeMismatch = NanoFileSignatureSniffer.isMimeMismatch(normalizedDeclared, realMime, isApk)

        val warnings = mutableListOf<String>()
        var riskScore = 0
        if (sourceUrl.startsWith("http://", ignoreCase = true)) {
            warnings.add("Descargado por HTTP sin cifrado TLS.")
            riskScore += 2
        }
        if (mimeMismatch) {
            warnings.add("El tipo real ($realMime) no coincide con el declarado ($normalizedDeclared).")
            riskScore += 3
        }
        if (realMime == "application/x-executable" || realMime == "application/x-dosexec") {
            warnings.add("Binario ejecutable nativo detectado.")
            riskScore += 3
        }

        val result = mutableMapOf<String, Any>(
            "ok" to true,
            "filename" to file.name,
            "sizeBytes" to sizeBytes,
            "sha256" to sha256,
            "declaredMime" to normalizedDeclared,
            "realMime" to realMime,
            "mimeMismatch" to mimeMismatch,
            "isApk" to isApk,
            "sourceUrl" to sourceUrl,
            "inspectedAtMs" to System.currentTimeMillis(),
        )
        if (isApk) {
            val apkInfo = inspectApk(file, warnings)
            result["apk"] = apkInfo
            riskScore += (apkInfo["riskDelta"] as? Int) ?: 0
        }
        result["warnings"] = warnings
        result["riskLevel"] = when {
            riskScore >= 6 -> "CRITICAL"
            riskScore >= 4 -> "HIGH"
            riskScore >= 2 -> "MEDIUM"
            else -> "LOW"
        }
        return result
    }

    private fun inspectApk(file: File, warnings: MutableList<String>): Map<String, Any> {
        val pm = context.packageManager
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_PERMISSIONS or PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            @Suppress("DEPRECATION")
            PackageManager.GET_PERMISSIONS or PackageManager.GET_SIGNATURES
        }
        val info: PackageInfo? = runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.getPackageArchiveInfo(
                    file.absolutePath,
                    PackageManager.PackageInfoFlags.of(flags.toLong()),
                )
            } else {
                @Suppress("DEPRECATION")
                pm.getPackageArchiveInfo(file.absolutePath, flags)
            }
        }.getOrNull()

        if (info == null) {
            warnings.add("APK corrupto o manifiesto ilegible.")
            return mapOf("parsed" to false, "riskDelta" to 4)
        }

        val requested = info.requestedPermissions?.toList().orEmpty()
        val dangerous = requested.filter { it in HIGH_RISK_PERMISSIONS }
        val certHashes = extractCertSha256List(info)
        var delta = 1
        if (certHashes.isEmpty()) {
            warnings.add("APK sin firma criptográfica detectable.")
            delta += 4
        }
        if (dangerous.isNotEmpty()) {
            val names = dangerous.take(4).joinToString(", ") { it.substringAfterLast('.') }
            warnings.add("Solicita ${dangerous.size} permiso(s) de alto riesgo: $names.")
            delta += if (dangerous.size >= 3) 4 else 2
        }
        val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) info.longVersionCode
        else @Suppress("DEPRECATION") info.versionCode.toLong()
        return mapOf(
            "parsed" to true,
            "packageName" to info.packageName,
            "versionName" to (info.versionName ?: ""),
            "versionCode" to versionCode,
            "permissionCount" to requested.size,
            "dangerousPermissions" to dangerous.map { it.substringAfterLast('.') },
            "certSha256" to certHashes,
            "riskDelta" to delta,
        )
    }

    private fun extractCertSha256List(info: PackageInfo): List<String> {
        val rawSigs = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val signing = info.signingInfo
            when {
                signing == null -> emptyArray()
                signing.hasMultipleSigners() -> signing.apkContentsSigners
                else -> signing.signingCertificateHistory
            }
        } else {
            @Suppress("DEPRECATION")
            info.signatures ?: emptyArray()
        }
        val digest = MessageDigest.getInstance("SHA-256")
        return rawSigs.map { sig ->
            digest.reset()
            digest.digest(sig.toByteArray()).joinToString(":") { "%02X".format(it) }
        }
    }

    companion object {
        private val HIGH_RISK_PERMISSIONS = setOf(
            "android.permission.REQUEST_INSTALL_PACKAGES",
            "android.permission.BIND_ACCESSIBILITY_SERVICE",
            "android.permission.SYSTEM_ALERT_WINDOW",
            "android.permission.READ_SMS",
            "android.permission.RECEIVE_SMS",
            "android.permission.SEND_SMS",
            "android.permission.READ_CALL_LOG",
            "android.permission.RECORD_AUDIO",
            "android.permission.ACCESS_FINE_LOCATION",
            "android.permission.READ_CONTACTS",
            "android.permission.BIND_DEVICE_ADMIN",
            "android.permission.PACKAGE_USAGE_STATS",
        )
    }
}
