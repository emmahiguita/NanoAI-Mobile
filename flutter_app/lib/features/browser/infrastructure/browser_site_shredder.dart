// browser_site_shredder.dart — Destrucción profunda de datos de un único sitio (Site Shred).
//
// QUÉ HACE:
// Borra cookies del dominio activo, `localStorage`, `sessionStorage`, `IndexedDB`, `CacheStorage`
// y `ServiceWorkers` registrados **exclusivamente** para el origen indicado, sin afectar otros
// sitios ni sesiones del usuario.
//
// CÓMO FUNCIONA:
// Combina `CookieManager.instance().deleteCookies` nativo con una limpieza JS aislada en el
// origen activo y devuelve un [BrowserShredReport] con los conteos reales.
//
// POR QUÉ EXISTE:
// Supera el botón *Shred* de Brave con reporte transparente y soporte Auto-Shred (< 100L, SRP).
library;

import 'dart:async';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:nanoai/core/platform/browser_web_compatibility_bridge.dart';

import 'browser_custom_cosmetic_store.dart';

/// Resumen real de los datos eliminados de un dominio.
typedef BrowserShredReport = ({
  String host,
  bool cookiesCleared,
  int indexedDbCount,
  int cacheCount,
  int serviceWorkersCount,
});

/// Utilidad aislada para destruir cookies y almacenamiento local de un solo sitio.
abstract final class BrowserSiteShredder {
  static const _compat = BrowserWebCompatibilityBridge();

  /// Destruye datos del sitio activo de [ctrl] si su dominio está marcado como Auto-Shred.
  static Future<void> shredIfAutoEnabled(
    InAppWebViewController? ctrl, {
    bool hasIsolatedProfile = false,
    String profileId = 'default',
  }) async {
    if (ctrl == null) return;
    try {
      await BrowserCustomCosmeticStore.ensureLoaded();
      final url = (await ctrl.getUrl())?.toString() ?? '';
      final host = BrowserCustomCosmeticStore.normalizeHost(Uri.tryParse(url)?.host ?? '');
      if (host.isNotEmpty && BrowserCustomCosmeticStore.shouldAutoShred(host)) {
        await shredOrigin(
          ctrl,
          url,
          hasIsolatedProfile: hasIsolatedProfile,
          profileId: profileId,
        );
      }
    } catch (_) {}
  }

  /// Limpia cookies y almacenamiento del origen respetando aislamiento MULTI_PROFILE.
  static Future<BrowserShredReport> shredOrigin(
    InAppWebViewController? ctrl,
    String rawUrl, {
    bool hasIsolatedProfile = false,
    String profileId = 'default',
  }) async {
    final uri = Uri.tryParse(rawUrl);
    final host = uri?.host.trim().toLowerCase() ?? '';
    if (uri == null || host.isEmpty || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return (host: host, cookiesCleared: false, indexedDbCount: 0, cacheCount: 0, serviceWorkersCount: 0);
    }

    var cookiesCleared = false;
    try {
      if (hasIsolatedProfile) {
        // Nunca invocar CookieManager.instance() en perfiles aislados para no borrar el perfil Default.
        await _compat.clearProfileCookies(profileId);
      } else {
        final origin = '${uri.scheme}://$host${uri.hasPort ? ":${uri.port}" : ""}';
        final bareDomain = host.replaceFirst(RegExp(r'^www\.'), '');
        await CookieManager.instance().deleteCookies(url: WebUri(origin), domain: host);
        if (bareDomain != host) {
          await CookieManager.instance().deleteCookies(url: WebUri(origin), domain: bareDomain);
        }
      }
      cookiesCleared = true;
    } catch (_) {}

    var idb = 0;
    var caches = 0;
    var sw = 0;
    if (ctrl != null) {
      try {
        final raw = await ctrl.evaluateJavascript(source: _shredJs).timeout(const Duration(seconds: 4));
        if (raw is Map) {
          idb = (raw['idb'] as num?)?.toInt() ?? 0;
          caches = (raw['caches'] as num?)?.toInt() ?? 0;
          sw = (raw['sw'] as num?)?.toInt() ?? 0;
        }
      } catch (_) {}
    }

    return (host: host, cookiesCleared: cookiesCleared, indexedDbCount: idb, cacheCount: caches, serviceWorkersCount: sw);
  }

  static const String _shredJs = '''
(async function(){
  var res = { idb: 0, caches: 0, sw: 0 };
  try { localStorage.clear(); } catch (_) {}
  try { sessionStorage.clear(); } catch (_) {}
  try {
    if (window.indexedDB && indexedDB.databases) {
      var dbs = await indexedDB.databases();
      for (var i = 0; i < dbs.length; i++) {
        if (dbs[i] && dbs[i].name) {
          try { indexedDB.deleteDatabase(dbs[i].name); res.idb++; } catch (_) {}
        }
      }
    }
  } catch (_) {}
  try {
    if (window.caches && caches.keys) {
      var keys = await caches.keys();
      for (var j = 0; j < keys.length; j++) {
        if (await caches.delete(keys[j])) res.caches++;
      }
    }
  } catch (_) {}
  try {
    if (navigator.serviceWorker && navigator.serviceWorker.getRegistrations) {
      var regs = await navigator.serviceWorker.getRegistrations();
      for (var k = 0; k < regs.length; k++) {
        if (await regs[k].unregister()) res.sw++;
      }
    }
  } catch (_) {}
  return res;
})();
''';
}
