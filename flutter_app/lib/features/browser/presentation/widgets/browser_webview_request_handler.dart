// browser_webview_request_handler.dart — Intercepción nativa y telemetría HTTP en tiempo real.
//
// QUÉ HACE:
// Conecta cada subrecurso interceptado por el motor WebView con Escudos Nano, Ahorro
// de Datos/Térmico y el bus [BrowserDevToolsTelemetry] en tiempo real.
//
// CÓMO FUNCIONA:
// Evalúa [BrowserRequestBlocker.intercept] y registra el método, cabeceras HTTP reales,
// tipo de recurso e indicador exacto de bloqueo (`Escudo Nano` / `Ahorro de Datos`).
//
// POR QUÉ EXISTE:
// Permite ver peticiones permitidas y bloqueadas a nivel de motor nativo (< 199 líneas).
library;

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../application/browser_devtools_telemetry.dart';
import '../../application/browser_network_policy_guard.dart';
import '../../application/browser_privacy_shield_notifier.dart';
import '../../application/browser_thermal_guard.dart';
import '../../infrastructure/browser_request_blocker.dart';
import 'browser_webview_lifecycle_handler.dart';

abstract final class BrowserWebViewRequestHandler {
  /// Lee preferencias vigentes, aplica bloqueos reales y reporta cabeceras a DevTools.
  static Future<WebResourceResponse?> intercept(
    BrowserWebViewLifecycleHandler handler,
    InAppWebViewController controller,
    WebResourceRequest request,
  ) async {
    if (!handler.ownsOrIsCreating(controller)) {
      return null;
    }
    final telemetry = handler.ref.read(browserDevToolsTelemetryProvider);
    final uri = request.url.uriValue;
    // Fast-pass inmediato para segmentos MSE de audio/vídeo sin DevTools activo.
    if (!telemetry.isCaptureActive &&
        request.isForMainFrame != true &&
        BrowserRequestBlocker.isFastPassMediaChunk(uri)) {
      return null;
    }
    if (request.isForMainFrame == true) {
      // Registra también el documento HTML principal en DevTools sin bloquearlo aquí.
      if (uri.scheme == 'http' || uri.scheme == 'https') {
        telemetry.onNativeRequestIntercepted(
          tabId: handler.tab.id,
          url: uri.toString(),
          method: request.method ?? 'GET',
          initiator: 'document',
          headers: request.headers,
        );
      }
      return null;
    }
    final state = handler.ref.read(browserPrivacyShieldProvider);
    final thermal = handler.ref.read(browserThermalGuardProvider);
    final netPolicy = handler.ref.read(browserNetworkPolicyProvider);
    final pageUrl = handler.reportedUrl ?? handler.tab.url;
    var blockedReason = '';

    final response = BrowserRequestBlocker.intercept(
      request,
      pageUrl: pageUrl,
      enabled: state.isEffectiveForUrl(pageUrl),
      dataSaver: state.dataSaverEnabled || thermal.isThermalEco || netPolicy.isMetered,
      audioOnlyMusic: state.audioOnlyMusicEnabled,
      onBlocked: () {
        blockedReason = 'Escudo Nano';
        handler.ref
            .read(browserPrivacyShieldProvider.notifier)
            .recordBlocked(handler.tab.id);
      },
      onDataSaved: () {
        blockedReason = 'Ahorro de Datos';
        handler.ref
            .read(browserPrivacyShieldProvider.notifier)
            .recordDataSaved(handler.tab.id);
      },
    );

    if (uri.scheme == 'http' || uri.scheme == 'https') {
      telemetry.onNativeRequestIntercepted(
        tabId: handler.tab.id,
        url: uri.toString(),
        method: request.method ?? 'GET',
        initiator: BrowserRequestBlocker.classifyKind(request, uri),
        headers: request.headers,
        blockedReason: blockedReason,
      );
    }
    return response;
  }
}
