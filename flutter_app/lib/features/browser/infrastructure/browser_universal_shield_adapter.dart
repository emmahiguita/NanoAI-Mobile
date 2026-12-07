// browser_universal_shield_adapter.dart — Adaptador universal de Escudos Nano para todo WebView.
// QUÉ HACE: Expone intercepción de red (SSRF + Brave/EasyList + respaldo Dart), inyección
//           cosmética por dominio y arranque perezoso del motor FFI para cualquier WebView.
// CÓMO FUNCIONA: Reutiliza `BrowserRequestBlocker`, `BrowserBraveBindings` y
//                `BrowserAdblockScripts` sin acoplarse a Riverpod ni a las pestañas del Navegador.
// POR QUÉ EXISTE: Protege WebViews de automatización, IA headless y vídeo flotante (< 85 líneas).
library;

import 'dart:async';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../domain/browser_adblock_catalog.dart';
import '../domain/browser_adblock_scripts.dart';
import 'browser_brave_bindings.dart';
import 'browser_filter_store.dart';
import 'browser_request_blocker.dart';

/// Conector universal de Escudos Nano para WebViews fuera del módulo Navegador.
abstract final class BrowserUniversalShieldAdapter {
  static Future<void>? _booting;
  static bool _ready = false;

  /// Garantiza que el motor Rust/EasyList esté cargado aunque no se haya abierto Navegador.
  static Future<void> ensureEngineReady() {
    if (_ready) return Future.value();
    return _booting ??= _boot();
  }

  static Future<void> _boot() async {
    try {
      final base = BrowserAdblockCatalog.blockedDomains
          .map((d) => '||$d^')
          .join('\n');
      await BrowserBraveBindings.load(base, webkit: false);
      final snap = await BrowserFilterStore().read();
      await BrowserBraveBindings.load('$base\n${snap.rules}', webkit: false);
      _ready = true;
    } catch (_) {
      _booting = null;
    }
  }

  /// Script inicial de privacidad y cosmética general (`AT_DOCUMENT_START`).
  static UserScript shieldUserScript({bool antiFingerprinting = true}) => UserScript(
    groupName: 'nano_universal_shield',
    source: BrowserAdblockScripts.buildShieldScript(
      antiFingerprinting: antiFingerprinting,
    ),
    injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
  );

  /// Intercepta subrecursos aplicando firewall SSRF, EasyList FFI y respaldo local Dart.
  static WebResourceResponse? interceptRequest(
    WebResourceRequest request, {
    required String pageUrl,
    bool enabled = true,
  }) =>
      BrowserRequestBlocker.intercept(
        request,
        pageUrl: pageUrl,
        enabled: enabled,
        onBlocked: () {},
      );

  /// Inyecta cosmética base + reglas EasyList específicas del dominio actual.
  static Future<void> injectCosmetics(
    InAppWebViewController controller,
    String? rawUrl,
  ) async {
    try {
      await controller.evaluateJavascript(
        source: BrowserAdblockScripts.buildShieldScript(antiFingerprinting: true),
      );
      final url = rawUrl?.trim() ?? '';
      if (!url.startsWith('http://') && !url.startsWith('https://')) return;
      final cosmetic = BrowserBraveBindings.cosmeticForUrl(url);
      if (cosmetic == null) return;
      await controller.evaluateJavascript(
        source: BrowserAdblockScripts.buildDomainCosmeticScript(
          cosmetic.selectors,
          cosmetic.script,
        ),
      );
    } catch (_) {}
  }
}
