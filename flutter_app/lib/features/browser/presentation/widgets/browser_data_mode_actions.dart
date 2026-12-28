import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/browser_privacy_shield_notifier.dart';
import '../../application/browser_tab_notifier.dart';
import '../../application/browser_webview_registry.dart';
import '../../infrastructure/browser_system_web_session.dart';
import '../../infrastructure/browser_youtube_music_mode_script.dart';

/// QUÉ HACE:
/// Propaga preferencias de datos y del Modo Música de YouTube entre todas las pestañas.
///
/// CÓMO FUNCIONA:
/// - `syncAndReload`: actualiza los controladores y recarga la pestaña origen (ahorro de datos/imágenes).
/// - `toggleYouTubeMusicMode`: persiste `audioOnlyMusicEnabled`, sincroniza los scripts de futuras
///   cargas e inyecta en caliente `BrowserYouTubeMusicModeScript` en cada pestaña de YouTube abierta
///   sin recargar ni interrumpir el audio activo.
///
/// POR QUÉ EXISTE:
/// Desacopla la persistencia y sincronización multi-pestaña de los botones de barra y menús (< 65 líneas).
abstract final class BrowserDataModeActions {
  /// Recarga la vista que inició el cambio si todavía conserva su controlador.
  static Future<void> syncAndReload({
    required BuildContext context,
    required WidgetRef ref,
    required String tabId,
    required InAppWebViewController? controller,
  }) async {
    if (!context.mounted) return;
    final registry = ref.read(browserWebViewRegistryProvider);
    final shield = ref.read(browserPrivacyShieldProvider.notifier);
    final tabs = ref.read(browserTabProvider).tabs;
    await Future.wait(
      tabs.map((tab) => shield.syncController(
        registry.controllerFor(tab.id), tab.url, profileId: tab.profileId,
      )),
    );
    if (context.mounted && identical(registry.controllerFor(tabId), controller)) {
      await controller?.reload();
    }
  }

  /// Activa o desactiva el Modo Música en YouTube en vivo sin cortar la reproducción.
  static Future<void> toggleYouTubeMusicMode({
    required BuildContext context,
    required WidgetRef ref,
    required bool enabled,
  }) async {
    final shield = ref.read(browserPrivacyShieldProvider.notifier);
    await shield.setAudioOnlyMusicEnabled(enabled);
    if (!context.mounted) return;
    final registry = ref.read(browserWebViewRegistryProvider);
    final tabs = ref.read(browserTabProvider).tabs;
    final script = BrowserYouTubeMusicModeScript.setEnabledScript(enabled);
    await Future.wait(
      tabs.map((tab) async {
        final ctrl = registry.controllerFor(tab.id);
        await shield.syncController(ctrl, tab.url, profileId: tab.profileId);
        // Usa la URL viva del controlador si existe para no perder navegaciones SPA en YouTube.
        final liveUri = ctrl != null ? (await ctrl.getUrl())?.uriValue : null;
        final uri = liveUri ?? Uri.tryParse(tab.url);
        if (ctrl != null && uri != null && BrowserSystemWebSession.isYouTube(uri)) {
          try {
            await ctrl.evaluateJavascript(source: script);
          } catch (_) {
            // La pestaña pudo cerrarse o navegar fuera mientras se aplicaba el script.
          }
        }
      }),
    );
  }
}
