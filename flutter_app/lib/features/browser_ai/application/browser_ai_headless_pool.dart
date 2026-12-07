// browser_ai_headless_pool.dart — Pool LRU endurecido de WebViews sin interfaz para IA web.
//
// QUÉ HACE:
// Administra hasta 2 instancias simultáneas de `HeadlessInAppWebView` con deduplicación de
// arranque concurrente (`_inFlight`) y validación estricta de `BrowserSecurityFirewall`.
//
// CÓMO FUNCIONA:
// Evita condiciones de carrera que duplicaban WebViews nativos (~150 MB c/u), expulsa el
// proveedor menos usado antes de abrir un tercero y bloquea esquemas locales/SSRF.
//
// POR QUÉ EXISTE:
// Permite consultas `@chatgpt`/`@deepseek` en segundo plano sin agotar RAM ni abrir brechas (< 165 líneas).
library;

import 'dart:async';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../browser/infrastructure/browser_security_firewall.dart';
import '../../browser/infrastructure/browser_universal_shield_adapter.dart';
import '../domain/browser_ai_provider.dart';
import 'browser_oauth_helper.dart';

class BrowserAiHeadlessPool {
  static const int maxActiveInstances = 2;

  final Map<String, HeadlessInAppWebView> _instances = {};
  final Map<String, InAppWebViewController> _controllers = {};
  final Map<String, Future<InAppWebViewController?>> _inFlight = {};
  final List<String> _lruOrder = [];
  bool _disposed = false;
  Future<void> _evictChain = Future<void>.value();

  void _touchLru(String providerId) {
    _lruOrder.remove(providerId);
    _lruOrder.add(providerId);
  }

  /// Retorna el controlador en segundo plano si ya está vivo y actualiza su prioridad LRU.
  InAppWebViewController? controllerFor(String providerId) {
    if (_disposed) return null;
    final ctrl = _controllers[providerId];
    if (ctrl != null) _touchLru(providerId);
    return ctrl;
  }

  /// Obtiene o arranca un `HeadlessInAppWebView` deduplicando llamadas simultáneas.
  Future<InAppWebViewController?> getOrCreate(BrowserAiProvider provider) {
    if (_disposed) return Future.value(null);
    final existing = controllerFor(provider.id);
    if (existing != null) return Future.value(existing);
    final pending = _inFlight[provider.id];
    if (pending != null) return pending;

    final boot = _spawnValidated(provider);
    _inFlight[provider.id] = boot;
    return boot.whenComplete(() => _inFlight.remove(provider.id));
  }

  Future<void> _reserveCapacity(String providerId) {
    final next = _evictChain.then((_) async {
      while (_instances.length >= maxActiveInstances && _lruOrder.isNotEmpty) {
        final victim = _lruOrder.removeAt(0);
        if (victim != providerId) await dispose(victim);
      }
    });
    _evictChain = next.catchError((_) {});
    return next;
  }

  Future<InAppWebViewController?> _spawnValidated(BrowserAiProvider provider) async {
    if (_disposed || !BrowserSecurityFirewall.evaluateUri(provider.defaultUrl).isAllowed) {
      return null;
    }
    await _reserveCapacity(provider.id);
    if (_disposed) return null;
    unawaited(BrowserUniversalShieldAdapter.ensureEngineReady());

    final created = Completer<InAppWebViewController?>();
    final loaded = Completer<void>();

    late final HeadlessInAppWebView headless;
    headless = HeadlessInAppWebView(
      initialUrlRequest: URLRequest(url: WebUri.uri(provider.defaultUrl)),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        domStorageEnabled: true,
        databaseEnabled: true,
        thirdPartyCookiesEnabled: true,
        cacheEnabled: true,
        allowFileAccess: false,
        allowContentAccess: false,
        allowFileAccessFromFileURLs: false,
        allowUniversalAccessFromFileURLs: false,
        useShouldOverrideUrlLoading: true,
        useShouldInterceptRequest: true,
        mixedContentMode: MixedContentMode.MIXED_CONTENT_NEVER_ALLOW,
        userAgent: BrowserOAuthHelper.safeMobileUserAgent,
        mediaPlaybackRequiresUserGesture: false,
      ),
      shouldInterceptRequest: (_, req) async =>
          BrowserUniversalShieldAdapter.interceptRequest(
            req,
            pageUrl: provider.defaultUrl.toString(),
          ),
      shouldOverrideUrlLoading: (_, action) async {
        final uri = action.request.url?.uriValue;
        if (uri == null || !BrowserSecurityFirewall.evaluateUri(uri).isAllowed) {
          return NavigationActionPolicy.CANCEL;
        }
        return NavigationActionPolicy.ALLOW;
      },
      onWebViewCreated: (controller) {
        // Ignora callbacks tardíos de instancias ya liberadas o reemplazadas.
        if (_disposed || !identical(_instances[provider.id], headless)) {
          if (!created.isCompleted) created.complete(null);
          return;
        }
        _controllers[provider.id] = controller;
        _touchLru(provider.id);
        if (!created.isCompleted) created.complete(controller);
      },
      onLoadStop: (_, _) {
        if (!loaded.isCompleted) loaded.complete();
      },
      onReceivedError: (_, _, _) {
        if (!loaded.isCompleted) loaded.complete();
      },
    );

    _instances[provider.id] = headless;
    _touchLru(provider.id);
    try {
      await headless.run();
      if (_disposed || !identical(_instances[provider.id], headless)) {
        await headless.dispose();
        return null;
      }
      final controller = await created.future.timeout(
        const Duration(seconds: 6),
        onTimeout: () => _controllers[provider.id],
      );
      if (_disposed || controller == null || !identical(_instances[provider.id], headless)) {
        await dispose(provider.id);
        return null;
      }
      await loaded.future.timeout(const Duration(seconds: 6), onTimeout: () {});
      await Future<void>.delayed(const Duration(milliseconds: 150));
      if (_disposed || !identical(_instances[provider.id], headless)) return null;
      return _controllers[provider.id];
    } catch (_) {
      await dispose(provider.id);
      return null;
    }
  }

  /// Libera determinísticamente el WebView oculto de un proveedor y su entrada LRU.
  Future<void> dispose(String providerId) async {
    _lruOrder.remove(providerId);
    _controllers.remove(providerId);
    final instance = _instances.remove(providerId);
    if (instance != null) {
      await instance.dispose();
    }
  }

  /// Libera todos los WebViews ocultos al destruir el contenedor de sesiones IA.
  Future<void> disposeAll() async {
    _disposed = true;
    final keys = List<String>.from(_instances.keys);
    for (final id in keys) {
      await dispose(id);
    }
  }
}
