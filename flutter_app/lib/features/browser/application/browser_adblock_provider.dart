import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/browser_adblock_scripts.dart';
import '../infrastructure/browser_adblock_service.dart';
import '../infrastructure/browser_brave_bindings.dart';
import '../infrastructure/browser_service_worker_blocker.dart';
import '../infrastructure/google_session_cookie_bridge.dart';
import 'browser_privacy_shield_notifier.dart';
import 'browser_tab_notifier.dart';
import 'browser_webview_registry.dart';

/// Comparte una generación de Brave entre pestañas y actualiza vistas sin recargar.
final browserAdblockProvider = ChangeNotifierProvider<BrowserAdblockService>((
  ref,
) {
  var alive = true;
  final workers = BrowserServiceWorkerBlocker(
    source: (request) {
      if (!alive) return null;
      final headers = {
        for (final e in (request.headers ?? <String, String>{}).entries)
          e.key.toLowerCase(): e.value,
      };
      final source = Uri.tryParse(
        headers['referer'] ?? headers['origin'] ?? '',
      );
      final tabs = ref.read(browserTabProvider).tabs;
      final shield = ref.read(browserPrivacyShieldProvider);
      if (source == null || !const {'http', 'https'}.contains(source.scheme)) {
        // Peticiones desde ServiceWorker (ej. www.youtube.com/sw.js) pueden omitir Referer/Origin.
        final reqHost = request.url.uriValue.host.toLowerCase();
        if (shield.shieldEnabled &&
            (reqHost.contains('doubleclick.net') ||
                reqHost.contains('googlesyndication.com') ||
                reqHost.contains('googleadservices.com'))) {
          final ytTab = tabs.where((t) => t.url.contains('youtube.com')).firstOrNull;
          if (ytTab != null && shield.isEffectiveForUrl(ytTab.url)) return ytTab.url;
        }
        return null;
      }
      for (final tab in tabs) {
        final candidate = Uri.tryParse(tab.url);
        if (candidate == null ||
            !const {'http', 'https'}.contains(candidate.scheme)) {
          continue;
        }
        final sameSite = candidate.origin == source.origin ||
            (candidate.host.endsWith('youtube.com') &&
                source.host.endsWith('youtube.com'));
        if (sameSite && shield.isEffectiveForUrl(tab.url)) {
          return tab.url;
        }
      }
      return null;
    },
    onBlocked: (url) {
      if (!alive) return;
      final tabs = ref.read(browserTabProvider).tabs;
      final origin = Uri.tryParse(url)?.origin;
      final tab = tabs.where((t) => t.url == url).firstOrNull ??
          (origin == null
              ? null
              : tabs.where((t) => Uri.tryParse(t.url)?.origin == origin).firstOrNull);
      if (tab != null) {
        ref.read(browserPrivacyShieldProvider.notifier).recordBlocked(tab.id);
      }
    },
  );
  ref.onDispose(() {
    alive = false;
    unawaited(workers.dispose());
  });
  final service = BrowserAdblockService(
    prepareNetwork: () async {
      await Future.wait([
        workers.install(),
        GoogleSessionCookieBridge.removeLegacyIdentityCookie(),
      ]);
    },
    onRulesChanged: () async {
      if (!alive) return;
      final registry = ref.read(browserWebViewRegistryProvider);
      final tabs = ref.read(browserTabProvider).tabs;
      final shieldState = ref.read(browserPrivacyShieldProvider);
      final shield = ref.read(browserPrivacyShieldProvider.notifier);
      for (final tab in tabs) {
        if (!alive) return;
        final ctrl = registry.controllerFor(tab.id);
        await shield.syncController(ctrl, tab.url, profileId: tab.profileId);
        if (ctrl != null && shieldState.isEffectiveForUrl(tab.url)) {
          final cosmetic = BrowserBraveBindings.cosmeticForUrl(tab.url);
          if (cosmetic != null) {
            unawaited(
              ctrl.evaluateJavascript(
                source: BrowserAdblockScripts.buildDomainCosmeticScript(
                  cosmetic.selectors,
                  cosmetic.script,
                ),
              ),
            );
          }
        }
      }
    },
  );
  unawaited(service.initialize());
  return service;
});
