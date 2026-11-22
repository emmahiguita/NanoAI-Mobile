import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/features/account/application/account_providers.dart';
import 'package:nanoai/features/account/presentation/google_account_provider.dart';
import 'package:nanoai/features/browser/application/browser_credential_notifier.dart';
import 'package:nanoai/features/browser/application/browser_history_notifier.dart';
import 'package:nanoai/features/browser/application/browser_tab_notifier.dart';
import 'package:nanoai/features/browser/domain/browser_tab_model.dart';
import 'package:nanoai/features/browser/infrastructure/browser_google_web_session.dart';
import 'package:nanoai/features/browser/infrastructure/browser_scripts.dart';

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
      final title = await controller.getTitle();
      if (!isAlive()) return;
      final canBack = await controller.canGoBack();
      if (!isAlive()) return;
      final canForward = await controller.canGoForward();
      if (!isAlive()) return;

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
      final zoom =
          ref
              .read(browserTabProvider)
              .tabs
              .where((item) => item.id == tab.id)
              .firstOrNull
              ?.zoomLevel ??
          tab.zoomLevel;
      if (zoom != 1.0) {
        await controller.evaluateJavascript(
          source: BrowserScripts.setZoomLevelScript(zoom),
        );
      }
      if (!isAlive()) return;
      if (isDarkModeWeb) {
        await controller.evaluateJavascript(
          source: BrowserScripts.setDarkModeWebScript(true),
        );
      }
    } catch (_) {
      // Un sitio puede bloquear JavaScript; la página permanece navegable.
    }
  }
}
