import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/features/account/application/account_providers.dart';
import 'package:nanoai/features/account/presentation/google_account_provider.dart';
import 'package:nanoai/features/browser/application/browser_credential_notifier.dart';
import 'package:nanoai/features/browser/application/browser_history_notifier.dart';
import 'package:nanoai/features/browser/application/browser_privacy_shield_notifier.dart';
import 'package:nanoai/features/browser/application/browser_tab_notifier.dart';
import 'package:nanoai/features/browser/domain/browser_tab_model.dart';
import 'package:nanoai/features/browser/domain/browser_zoom_range.dart';
import 'package:nanoai/features/browser/infrastructure/browser_google_web_session.dart';
import 'package:nanoai/features/browser/infrastructure/browser_scripts.dart';
import 'package:nanoai/features/browser/infrastructure/browser_system_web_session.dart';
import 'package:nanoai/features/browser/infrastructure/browser_webkit_bridge.dart';
import 'package:nanoai/features/browser/infrastructure/browser_youtube_music_mode_script.dart';

/// Sincroniza el estado del navegador tras cargar una página.
///
/// Agrupa lecturas asíncronas del WebView y corta el flujo si la vista muere;
/// evita re-inyectar scripts que ya viven en `initialUserScripts`.
class BrowserWebViewLoadSynchronizer {
  const BrowserWebViewLoadSynchronizer({
    required this.ref,
    required this.tab,
    required this.isAlive,
    required this.isDesktopMode,
    required this.isDarkModeWeb,
    required this.currentZoom,
  });

  final WidgetRef ref;
  final BrowserTabModel tab;
  final bool Function() isAlive;
  final bool isDesktopMode;
  final bool isDarkModeWeb;
  final double currentZoom;

  Future<void> synchronize(
    InAppWebViewController controller,
    WebUri? url,
  ) async {
    if (!isAlive()) return;
    try {
      // Consultamos título y estado de historial en paralelo para reducir round-trips IPC.
      final results = await Future.wait<Object?>([
        controller.getTitle(),
        controller.canGoBack(),
        controller.canGoForward(),
      ]);
      if (!isAlive()) return;
      final title = results[0] as String?;
      final canBack = results[1]! as bool;
      final canForward = results[2]! as bool;

      if (url != null) {
        await _syncPage(controller, url, title, canBack, canForward);
      }
      if (!isAlive()) return;
      await _installPageScripts(controller);
    } on PlatformException {
      // Una vista nativa cerrada no debe dejar una excepción asíncrona sin manejar.
    }
  }

  /// Actualiza la pestaña y limita la sugerencia de cuenta al formulario oficial.
  Future<void> _syncPage(
    InAppWebViewController controller,
    WebUri url,
    String? title,
    bool canBack,
    bool canForward,
  ) async {
    final address = url.toString();
    ref.read(browserTabProvider.notifier).updateTabById(
      tab.id,
      url: address,
      title: title?.isNotEmpty == true ? title : null,
      isLoading: false,
      progress: 1.0,
      canGoBack: canBack,
      canGoForward: canForward,
    );
    // Una sesión aislada conserva su historial nativo y sus propias cookies.
    if (tab.hasIsolatedProfile) return;
    ref.read(browserHistoryProvider.notifier).recordVisit(address, title ?? '');
    unawaited(
      BrowserGoogleWebSession.syncFromController(controller, url: url),
    );

    final uri = url.uriValue;
    final host = uri.host;
    if (host.isEmpty || uri.scheme != 'https') return;

    if (url.uriValue.scheme == 'https' &&
        host == 'accounts.google.com' &&
        url.uriValue.port == 443) {
      final googleAcc = ref.read(googleAccountProvider);
      final email = googleAcc.email.trim().isNotEmpty
          ? googleAcc.email.trim()
          : ref.read(sessionGateProvider).user.email.trim();
      if (email.isNotEmpty) {
        await controller.evaluateJavascript(
          source: '''
(function() {
  try {
    if (location.origin !== 'https://accounts.google.com') return;
    const el = document.querySelector('input[type="email"], input[name="identifier"], #identifierId');
    if (el && !el.value) {
      el.focus();
      el.value = ${jsonEncode(email)};
      el.dispatchEvent(new Event('input', { bubbles: true }));
      el.dispatchEvent(new Event('change', { bubbles: true }));
    }
  } catch(e) {}
})();
''',
        );
      }
    }

    final credentials = await ref
        .read(browserCredentialProvider.notifier)
        .getCredentialsForDomain(host);
    if (!isAlive() || credentials.isEmpty) return;
    // No inyectar credenciales si una redirección cambió de origen durante la lectura.
    final current = await controller.getUrl();
    if (!isAlive() || current?.uriValue != uri) return;
    final autofill = BrowserScripts.buildAutofillScript(
      credentials.first.username,
      credentials.first.password,
    );
    await controller.evaluateJavascript(
      source: 'if (location.origin === ${jsonEncode(uri.origin)}) { $autofill }',
    );
  }

  /// Aplica únicamente el estado dinámico (zoom distinto de 1.0 y tema oscuro web);
  /// el motor pinch-zoom y el viewport ya se inyectan mediante `initialUserScripts`.
  Future<void> _installPageScripts(InAppWebViewController controller) async {
    try {
      final currentTab = ref
          .read(browserTabProvider)
          .tabs
          .where((item) => item.id == tab.id)
          .firstOrNull;
      final isNativeDesktop =
          defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.linux;
      final rawZoom = isNativeDesktop
          ? currentZoom
          : (currentTab?.zoomLevel ?? tab.zoomLevel);
      final isGrid = currentTab?.isGridView ?? tab.isGridView;
      final normalized = BrowserZoomRange.normalize(rawZoom);
      // En Escritorio Android, escalas miniatura móviles (< 50%) se normalizan a 100%
      // para evitar encoger el lienzo 1024px/1280px al alternar desde móvil.
      final zoom = (!isNativeDesktop && isDesktopMode && normalized < 0.5)
          ? BrowserZoomRange.normal
          : normalized;
      if (!isNativeDesktop && (zoom - rawZoom).abs() > 0.0001) {
        ref.read(browserTabProvider.notifier).updateTabById(tab.id, zoomLevel: zoom);
      }
      final isMusicMode =
          ref.read(browserPrivacyShieldProvider).audioOnlyMusicEnabled;
      final pageUri = Uri.tryParse(currentTab?.url ?? tab.url);
      final isIos = defaultTargetPlatform == TargetPlatform.iOS;
      // Agrupamos viewport, grid, zoom, música y tema oscuro en un único evaluateJavascript
      // aislando cada bloque en try/catch para no abortar los siguientes.
      final batch = <String>[
        if (!isNativeDesktop)
          isDesktopMode
              ? BrowserScripts.desktopViewportAdapterScript
              : BrowserScripts.platformMobileViewportAdapterScript,
        if (isGrid && !isNativeDesktop && !isIos)
          BrowserZoomScripts.setGridModeScript(true),
        if (!isIos && ((zoom - 1.0).abs() > 0.0001 || isNativeDesktop))
          BrowserScripts.setZoomLevelScript(zoom),
        if (isMusicMode &&
            pageUri != null &&
            BrowserSystemWebSession.isYouTube(pageUri))
          BrowserYouTubeMusicModeScript.setEnabledScript(true),
        if (isDarkModeWeb) BrowserScripts.setDarkModeWebScript(true),
      ];
      if (isIos && (zoom - 1.0).abs() > 0.0001) {
        unawaited(BrowserWebkitBridge.applyPageZoom(controller, zoom));
      }
      await controller.evaluateJavascript(
        source: batch.map((s) => 'try {\n$s\n} catch (_) {}').join('\n'),
      );
    } catch (_) {
      // Un sitio puede bloquear JavaScript; la página permanece navegable.
    }
  }
}
