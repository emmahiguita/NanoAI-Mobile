import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../application/browser_privacy_shield_notifier.dart';
import '../../application/browser_thermal_guard.dart';
import '../../infrastructure/browser_request_blocker.dart';
import 'browser_webview_lifecycle_handler.dart';

/// Conecta el contexto vivo de la pestaña con la decisión nativa de escudos y ahorro real.
abstract final class BrowserWebViewRequestHandler {
  /// Lee preferencias vigentes sin consultar al controlador bloqueando Android;
  /// incluye ahorro térmico automático cuando el sistema entra en carga moderada/alta.
  static Future<WebResourceResponse?> intercept(
    BrowserWebViewLifecycleHandler handler,
    InAppWebViewController controller,
    WebResourceRequest request,
  ) async {
    if (request.isForMainFrame == true || !handler.ownsOrIsCreating(controller)) {
      return null;
    }
    final state = handler.ref.read(browserPrivacyShieldProvider);
    final thermal = handler.ref.read(browserThermalGuardProvider);
    final pageUrl = handler.reportedUrl ?? handler.tab.url;
    return BrowserRequestBlocker.intercept(
      request,
      pageUrl: pageUrl,
      enabled: state.isEffectiveForUrl(pageUrl),
      dataSaver: state.dataSaverEnabled || thermal.isThermalEco,
      audioOnlyMusic: state.audioOnlyMusicEnabled,
      onBlocked: () => handler.ref
          .read(browserPrivacyShieldProvider.notifier)
          .recordBlocked(handler.tab.id),
      onDataSaved: () => handler.ref
          .read(browserPrivacyShieldProvider.notifier)
          .recordDataSaved(handler.tab.id),
    );
  }
}
