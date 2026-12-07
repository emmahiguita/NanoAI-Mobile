package dev.nanoai.mobile.services

import android.util.Log
import android.webkit.CookieManager
import android.webkit.WebView
import androidx.webkit.Profile
import androidx.webkit.ProfileStore
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature

/**
 * Administra perfiles aislados de Chromium WebView (MULTI_PROFILE) y la política
 * nativa de cookies de terceros por instancia.
 *
 * QUÉ HACE:
 * - Crea, asigna y destruye perfiles independientes (default, private-<id>, agent-<id>)
 *   usando AndroidX WebKit ProfileStore y WebViewCompat.setProfile.
 * - Aplica CookieManager.setAcceptThirdPartyCookies directamente sobre cada WebView vivo.
 *
 * CÓMO SE CONECTA:
 * - Invocado desde BrowserCompatibilityChannelHandler en el canal com.nanoai/browser_compatibility.
 *
 * POR QUÉ:
 * - Aísla sesiones privadas y de agentes sin destruir cookies ni caché del perfil principal.
 */
internal class NanoBrowserProfileManager {

    /** Indica si el WebView del dispositivo soporta múltiples perfiles aislados. */
    fun isMultiProfileSupported(): Boolean =
        WebViewFeature.isFeatureSupported(WebViewFeature.MULTI_PROFILE)

    /** Normaliza el nombre solicitado respetando el perfil canónico por defecto. */
    private fun resolveProfileName(rawName: String): String {
        val trimmed = rawName.trim()
        if (trimmed.isEmpty() || trimmed.equals("default", ignoreCase = true)) {
            return Profile.DEFAULT_PROFILE_NAME
        }
        return trimmed.replace(Regex("[^a-zA-Z0-9._-]"), "_").take(64)
    }

    /** Crea o abre un perfil aislado en ProfileStore sin afectar al perfil Default. */
    fun createProfile(rawName: String): Map<String, Any> {
        val name = resolveProfileName(rawName)
        if (!isMultiProfileSupported()) {
            return mapOf(
                "supported" to false,
                "created" to false,
                "profile" to name,
                "reason" to "MULTI_PROFILE no soportado por el WebView instalado",
            )
        }
        return try {
            val profile = ProfileStore.getInstance().getOrCreateProfile(name)
            mapOf(
                "supported" to true,
                "created" to true,
                "profile" to profile.name,
            )
        } catch (e: Throwable) {
            Log.w(TAG, "createProfile($name) fallo: ${e.message}")
            mapOf(
                "supported" to true,
                "created" to false,
                "profile" to name,
                "reason" to (e.message ?: "Error creando perfil"),
            )
        }
    }

    /** Destruye un perfil aislado (cookies, caché, storage, service workers). Nunca elimina Default. */
    fun destroyProfile(rawName: String): Map<String, Any> {
        val name = resolveProfileName(rawName)
        if (name == Profile.DEFAULT_PROFILE_NAME) {
            return mapOf(
                "supported" to isMultiProfileSupported(),
                "destroyed" to false,
                "profile" to name,
                "reason" to "No se permite eliminar el perfil por defecto",
            )
        }
        if (!isMultiProfileSupported()) {
            return mapOf(
                "supported" to false,
                "destroyed" to false,
                "profile" to name,
            )
        }
        return try {
            val store = ProfileStore.getInstance()
            store.getProfile(name)?.let { profile ->
                runCatching { profile.cookieManager.removeAllCookies(null) }
                runCatching { profile.cookieManager.flush() }
                runCatching { profile.webStorage.deleteAllData() }
            }
            val deleted = store.deleteProfile(name)
            Log.d(TAG, "destroyProfile($name) deleted=$deleted")
            mapOf(
                "supported" to true,
                "destroyed" to deleted,
                "profile" to name,
            )
        } catch (e: Throwable) {
            Log.w(TAG, "destroyProfile($name) fallo: ${e.message}")
            mapOf(
                "supported" to true,
                "destroyed" to false,
                "profile" to name,
                "reason" to (e.message ?: "Perfil aún en uso o no disponible"),
            )
        }
    }

    /** Asigna el perfil al WebView antes de su primera navegación; captura estado ya enlazado. */
    fun setActiveProfile(webView: WebView, rawName: String): Map<String, Any> {
        val name = resolveProfileName(rawName)
        if (!isMultiProfileSupported()) {
            return mapOf(
                "supported" to false,
                "applied" to false,
                "profile" to name,
            )
        }
        return try {
            val current = runCatching { WebViewCompat.getProfile(webView).name }.getOrNull()
            if (current == name) {
                return mapOf("supported" to true, "applied" to true, "profile" to name)
            }
            WebViewCompat.setProfile(webView, name)
            Log.d(TAG, "setActiveProfile($name) aplicado")
            mapOf("supported" to true, "applied" to true, "profile" to name)
        } catch (e: Throwable) {
            Log.w(TAG, "setActiveProfile($name) omitido: ${e.message}")
            mapOf(
                "supported" to true,
                "applied" to false,
                "profile" to name,
                "reason" to (e.message ?: "No se pudo reasignar el perfil del WebView"),
            )
        }
    }

    /** Lista los perfiles presentes en ProfileStore. */
    fun listProfiles(): List<String> {
        if (!isMultiProfileSupported()) return listOf(Profile.DEFAULT_PROFILE_NAME)
        return runCatching { ProfileStore.getInstance().allProfileNames }
            .getOrDefault(listOf(Profile.DEFAULT_PROFILE_NAME))
    }

    /** Aplica el bloqueo o permiso de cookies de terceros en el CookieManager del perfil activo. */
    fun setThirdPartyCookies(webView: WebView, allow: Boolean): Boolean {
        return try {
            val manager = resolveCookieManager(webView)
            manager.setAcceptCookie(true)
            manager.setAcceptThirdPartyCookies(webView, allow)
            true
        } catch (e: Throwable) {
            Log.w(TAG, "setThirdPartyCookies(allow=$allow) fallo: ${e.message}")
            false
        }
    }

    /** Limpia cookies únicamente del perfil indicado sin afectar al perfil principal. */
    fun clearProfileCookies(rawName: String): Boolean {
        val name = resolveProfileName(rawName)
        return try {
            val manager = if (name == Profile.DEFAULT_PROFILE_NAME) {
                CookieManager.getInstance()
            } else {
                // Nunca degradar al CookieManager global cuando se solicita limpiar un perfil aislado.
                if (!isMultiProfileSupported()) return false
                ProfileStore.getInstance().getProfile(name)?.cookieManager ?: return false
            }
            manager.removeAllCookies(null)
            manager.flush()
            true
        } catch (e: Throwable) {
            Log.w(TAG, "clearProfileCookies($name) fallo: ${e.message}")
            false
        }
    }

    private fun resolveCookieManager(webView: WebView): CookieManager {
        if (isMultiProfileSupported()) {
            val profileManager = runCatching { WebViewCompat.getProfile(webView).cookieManager }
                .getOrNull()
            if (profileManager != null) return profileManager
        }
        return CookieManager.getInstance()
    }

    companion object {
        private const val TAG = "NanoBrowserProfiles"
    }
}
