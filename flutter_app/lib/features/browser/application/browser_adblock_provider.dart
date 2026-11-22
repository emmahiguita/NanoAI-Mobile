import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../infrastructure/browser_adblock_service.dart';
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
      if (source == null || !const {'http', 'https'}.contains(source.scheme)) {
        return null;
      }
      for (final tab in ref.read(browserTabProvider).tabs) {
        final candidate = Uri.tryParse(tab.url);
        if (candidate == null ||
            !const {'http', 'https'}.contains(candidate.scheme)) {
          continue;
        }
        if (candidate.origin == source.origin &&
            ref.read(browserPrivacyShieldProvider).isEffectiveForUrl(tab.url)) {
          return tab.url;
        }
      }
      return null;
    },
    onBlocked: (url) {
      if (!alive) return;
      final tabs = ref.read(browserTabProvider).tabs;
      final tab = tabs.where((t) => t.url == url).firstOrNull;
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
      final shield = ref.read(browserPrivacyShieldProvider.notifier);
      for (final tab in tabs) {
        if (!alive) return;
        await shield.syncController(registry.controllerFor(tab.id), tab.url);
      }
    },
  );
  unawaited(service.initialize());
  return service;
});
