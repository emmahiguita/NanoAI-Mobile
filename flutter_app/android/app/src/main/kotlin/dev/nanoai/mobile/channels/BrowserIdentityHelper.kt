package dev.nanoai.mobile.channels

import android.util.Log
import android.webkit.WebSettings
import android.webkit.WebView
import androidx.webkit.UserAgentMetadata
import androidx.webkit.WebSettingsCompat
import androidx.webkit.WebViewFeature

/**
 * Sincroniza User-Agent clásico y Client Hints (Sec-CH-UA) para evitar
 * contradicciones de identidad entre modo móvil y escritorio en WebView.
 *
 * QUÉ HACE:
 * - Preserva la versión real de Chromium instalada en Android.
 * - Ajusta metadatos y viewport sin alterar las cookies de la vista.
 *
 * POR QUÉ:
 * - Extraído de BrowserCompatibilityChannelHandler para cumplir SRP y límite < 200 líneas.
 */
internal class BrowserIdentityHelper {
    private data class IdentityState(val metadata: UserAgentMetadata)

    private val originalIdentities = mutableMapOf<String, IdentityState>()

    /** Aplica identidad Desktop o Mobile Chrome sobre las WebViews seleccionadas. */
    fun applyIdentity(
        targets: List<Pair<String, WebView>>,
        viewId: String,
        enabled: Boolean,
        forceMobileLayout: Boolean,
    ): Boolean {
        if (targets.isEmpty()) return false
        val supportsMetadata = WebViewFeature.isFeatureSupported(WebViewFeature.USER_AGENT_METADATA)
        val supportsReqWith = WebViewFeature.isFeatureSupported(WebViewFeature.REQUESTED_WITH_HEADER_ALLOW_LIST)
        for ((key, webView) in targets) {
            val settings = webView.settings
            if (supportsReqWith) {
                // Oculta `X-Requested-With: dev.nanoai.mobile` para permitir login Google dentro de Nano.
                WebSettingsCompat.setRequestedWithHeaderOriginAllowList(settings, emptySet())
            }
            if (supportsMetadata) {
                val original = originalIdentities.getOrPut(key) {
                    IdentityState(WebSettingsCompat.getUserAgentMetadata(settings))
                }
                val metadata = if (enabled) {
                    desktopMetadata(original.metadata)
                } else {
                    mobileChromeMetadata(original.metadata)
                }
                WebSettingsCompat.setUserAgentMetadata(settings, metadata)
            }
            val defaultUserAgent = WebSettings.getDefaultUserAgent(webView.context)
            val appliedUserAgent = if (enabled) {
                desktopUserAgent(defaultUserAgent)
            } else {
                mobileChromeUserAgent(defaultUserAgent)
            }
            settings.userAgentString = appliedUserAgent
            Log.d(TAG, "setDesktopIdentity viewId=$viewId enabled=$enabled forceMobile=$forceMobileLayout")
            val useNativeDesktopZoom = enabled && !forceMobileLayout
            settings.useWideViewPort = !forceMobileLayout
            settings.loadWithOverviewMode = !forceMobileLayout
            settings.builtInZoomControls = useNativeDesktopZoom
            settings.displayZoomControls = false
            settings.textZoom = 100
        }
        return true
    }

    /** Elimina metadatos cacheados de vistas WebView que ya fueron destruidas. */
    fun pruneStale(liveViewIds: Set<String>) {
        originalIdentities.keys.retainAll(liveViewIds)
    }

    fun clear() = originalIdentities.clear()

    private fun desktopMetadata(original: UserAgentMetadata): UserAgentMetadata {
        val desktopBrands = original.brandVersionList.map { brand ->
            if (brand.brand.contains("WebView", ignoreCase = true)) {
                UserAgentMetadata.BrandVersion.Builder(brand).setBrand("Google Chrome").build()
            } else {
                brand
            }
        }
        return UserAgentMetadata.Builder(original)
            .setBrandVersionList(desktopBrands)
            .setPlatform("Linux")
            .setPlatformVersion("")
            .setArchitecture("x86")
            .setModel("")
            .setMobile(false)
            .setBitness(64)
            .setWow64(false)
            .build()
    }

    private fun mobileChromeMetadata(original: UserAgentMetadata): UserAgentMetadata {
        val mobileBrands = original.brandVersionList.map { brand ->
            if (brand.brand.contains("WebView", ignoreCase = true)) {
                UserAgentMetadata.BrandVersion.Builder(brand).setBrand("Google Chrome").build()
            } else {
                brand
            }
        }
        return UserAgentMetadata.Builder(original)
            .setBrandVersionList(mobileBrands)
            .setPlatform("Android")
            .setMobile(true)
            .build()
    }

    private fun desktopUserAgent(defaultUserAgent: String): String =
        "Mozilla/5.0 (X11; Linux x86_64) " +
            "AppleWebKit/537.36 (KHTML, like Gecko) " +
            "Chrome/${chromeVersion(defaultUserAgent)} Safari/537.36"

    private fun chromeVersion(defaultUserAgent: String): String =
        Regex("Chrome/(\\d+(?:\\.\\d+){0,3})")
            .find(defaultUserAgent)
            ?.groupValues
            ?.get(1)
            ?: FALLBACK_CHROME_VERSION

    private fun mobileChromeUserAgent(defaultUserAgent: String): String {
        val normalized = defaultUserAgent
            .replace(Regex(";\\s*wv(?=[;)])", RegexOption.IGNORE_CASE), "")
            .replace(Regex("\\s+Version/[0-9.]+", RegexOption.IGNORE_CASE), "")
            .replace(Regex("\\s{2,}"), " ")
            .trim()
        return if (normalized.contains("Mobile Safari/", ignoreCase = true)) {
            normalized
        } else {
            normalized.replace(" Safari/", " Mobile Safari/")
        }
    }

    companion object {
        private const val TAG = "NanoBrowserIdentity"
        private const val FALLBACK_CHROME_VERSION = "135.0.0.0"
    }
}
