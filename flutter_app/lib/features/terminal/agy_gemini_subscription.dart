// agy_gemini_subscription.dart — Detección bajo demanda de suscripción real en Gemini Web.
//
// QUÉ HACE:
// Inspecciona bajo demanda el plan y modelo visibles en la sesión autenticada
// de `gemini.google.com` del usuario y actualiza `AgyBridgeServer`.
//
// CÓMO FUNCIONA:
// Reutiliza `BrowserAiSessionManager` + `GeminiProvider.detectAccountTier`
// exclusivamente cuando el usuario solicita `/cuenta` o tras una consulta real
// a Gemini, evitando polling o aperturas automáticas en segundo plano.
//
// POR QUÉ EXISTE:
// Google OAuth no expone el nivel de suscripción (Pro/Ultra/Advanced); leerlo
// de forma pasiva desde la sesión real permite mostrar datos verificados sin simular.
library;

import '../browser_ai/application/browser_ai_provider_registry.dart';
import '../browser_ai/application/browser_ai_session_manager.dart';
import '../browser_ai/infrastructure/providers/gemini_provider.dart';
import 'agy_bridge_server.dart';

/// Sonda bajo demanda del plan real de Gemini en la sesión del navegador de Nano.
abstract final class AgyGeminiSubscriptionProbe {
  /// Consulta el plan/modelo real de Gemini en la sesión web y actualiza el bridge.
  ///
  /// Si [onlyIfSessionOpen] es `true`, solo inspecciona si ya hay un WebView de
  /// Gemini inicializado (cero coste extra). Si es `false`, abre/reutiliza el
  /// controlador headless acotado a un timeout corto.
  static Future<({String? plan, String? model})> probe({
    required BrowserAiSessionManager sessionManager,
    required BrowserAiProviderRegistry registry,
    bool onlyIfSessionOpen = false,
  }) async {
    final provider = registry.getProvider('gemini');
    if (provider is! GeminiProvider) return (plan: null, model: null);
    try {
      if (onlyIfSessionOpen && sessionManager.getSession('gemini') == null) {
        return (plan: null, model: null);
      }
      final ctrl = await sessionManager
          .getOrCreateController(provider)
          .timeout(const Duration(seconds: 6));
      if (ctrl == null) return (plan: null, model: null);
      final loggedIn = await provider
          .isLoggedIn(ctrl)
          .timeout(const Duration(seconds: 3));
      if (!loggedIn) return (plan: null, model: null);
      final info = await provider
          .detectAccountTier(ctrl)
          .timeout(const Duration(seconds: 3));
      if (info.plan != null || info.model != null) {
        AgyBridgeServer.instance.setSubscriptionInfo(
          plan: info.plan,
          model: info.model,
        );
      }
      return info;
    } catch (_) {
      return (plan: null, model: null);
    }
  }
}
