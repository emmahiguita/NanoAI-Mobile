import 'dart:async';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../domain/browser_ai_provider.dart';
import 'browser_oauth_helper.dart';

/// Pool persistente de WebViews sin interfaz (`HeadlessInAppWebView`) por proveedor IA.
///
/// - QUÉ HACE: Ejecuta consultas `browser_ai` en segundo plano sin abrir `/browser`.
/// - CÓMO FUNCIONA: Mantiene un `HeadlessInAppWebView` vivo por `provider.id` que
///   comparte cookies/sesión nativas con el navegador principal.
/// - POR QUÉ: Evita saltar de pantalla al consultar `@chatgpt`/`@deepseek` cuando
///   ya hay sesión o acceso directo disponible.
class BrowserAiHeadlessPool {
  final Map<String, HeadlessInAppWebView> _instances = {};
  final Map<String, InAppWebViewController> _controllers = {};

  /// Retorna el controlador en segundo plano si ya está vivo.
  InAppWebViewController? controllerFor(String providerId) =>
      _controllers[providerId];

  /// Obtiene o arranca un `HeadlessInAppWebView` persistente para [provider].
  Future<InAppWebViewController?> getOrCreate(
    BrowserAiProvider provider,
  ) async {
    final existing = _controllers[provider.id];
    if (existing != null) return existing;

    final created = Completer<InAppWebViewController?>();
    final loaded = Completer<void>();

    final headless = HeadlessInAppWebView(
      initialUrlRequest: URLRequest(url: WebUri(provider.defaultUrl.toString())),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        domStorageEnabled: true,
        databaseEnabled: true,
        thirdPartyCookiesEnabled: true,
        cacheEnabled: true,
        userAgent: BrowserOAuthHelper.safeMobileUserAgent,
        mediaPlaybackRequiresUserGesture: false,
      ),
      onWebViewCreated: (controller) {
        _controllers[provider.id] = controller;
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
    await headless.run();

    final controller = await created.future.timeout(
      const Duration(seconds: 6),
      onTimeout: () => _controllers[provider.id],
    );
    if (controller == null) {
      await dispose(provider.id);
      return null;
    }

    // Espera acotada a que el DOM inicial del chat cargue antes de consultar.
    await loaded.future.timeout(const Duration(seconds: 6), onTimeout: () {});
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return controller;
  }

  /// Libera el WebView oculto de un proveedor (ej. al pasar a login visible).
  Future<void> dispose(String providerId) async {
    _controllers.remove(providerId);
    final instance = _instances.remove(providerId);
    if (instance != null) {
      await instance.dispose();
    }
  }

  /// Libera todos los WebViews ocultos al destruir el contenedor.
  Future<void> disposeAll() async {
    final keys = List<String>.from(_instances.keys);
    for (final id in keys) {
      await dispose(id);
    }
  }
}
