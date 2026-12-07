import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:nanoai/core/platform/browser_web_compatibility_bridge.dart';

import '../../application/browser_privacy_shield_notifier.dart';
import '../../application/browser_tab_notifier.dart';
import '../../application/browser_thermal_guard.dart';
import '../../application/browser_webview_registry.dart';
import '../../infrastructure/browser_navigation_privacy.dart';
import '../../infrastructure/browser_profile_manager.dart';
import '../../infrastructure/browser_renderer_monitor.dart';
import '../../infrastructure/browser_shield_controller_sync.dart';
import '../../infrastructure/browser_system_web_session.dart';
import '../../infrastructure/browser_webkit_bridge.dart';
import 'browser_webview_lifecycle_handler.dart';

/// Prepara perfil aislado, cookies nativas, monitor del renderer y carga inicial del WebView.
///
/// QUÉ HACE:
/// - Asigna `WebViewCompat.setProfile` antes de la primera navegación para pestañas privadas/agente.
/// - Refuerza `CookieManager.setAcceptThirdPartyCookies` y adjunta `WebViewRenderProcessClient`.
/// - Conserva intacta la preparación WebKit en iOS y la identidad Desktop/Mobile.
abstract final class BrowserWebViewCreationHandler {
  static const _compatibility = BrowserWebCompatibilityBridge();

  /// Conserva sesiones existentes; una vista nueva con perfil aislado enlaza su perfil antes de navegar.
  static Future<void> attach(
    InAppWebViewController controller, {
    required BrowserWebViewLifecycleHandler handler,
    required BrowserWebViewRegistry registry,
    required bool initialized,
    required bool prepareInitial,
    required bool pause,
  }) async {
    try {
      final shield = handler.ref.read(browserPrivacyShieldProvider);
      if (BrowserWebkitBridge.required) {
        await WidgetsBinding.instance.endOfFrame;
        if (!handler.isAlive()) return;
        await BrowserWebkitBridge.bind(
          controller,
          enabled: shield.isEffectiveForUrl(handler.tab.url),
        );
      } else {
        // 1. Perfil aislado MULTI_PROFILE en Android; escritorio usa WebView2 incognito nativo.
        if (Platform.isAndroid &&
            handler.tab.hasIsolatedProfile &&
            !initialized) {
          final bound = await BrowserProfileManager.instance.bindControllerToProfile(
            controller,
            handler.tab.profileId,
          );
          if (!bound) {
            if (handler.isAlive()) {
              handler.ref.read(browserTabProvider.notifier).updateTabById(
                handler.tab.id,
                hasError: true,
                isLoading: false,
                errorMessage: 'Este WebView no pudo abrir un perfil aislado.',
              );
            }
            return;
          }
        }
        // 2. Política nativa de cookies de terceros en el CookieManager del perfil activo.
        // En perfil estándar no bloqueamos el montaje/carga inicial esperando este IPC;
        // en perfiles aislados sí aseguramos que se aplique antes del primer request.
        final host = Uri.tryParse(handler.tab.url)?.host.toLowerCase() ?? '';
        final cookieFuture = _compatibility.setThirdPartyCookies(
          controller,
          allow: BrowserShieldControllerSync.allowsThirdPartyCookies(
            host,
            block: shield.blockThirdPartyCookies,
            level: shield.shieldLevel,
            cookieExceptions: shield.cookieExceptionHosts,
          ),
        );
        if (handler.tab.hasIsolatedProfile) {
          await cookieFuture;
          if (!handler.isAlive()) return;
        } else {
          unawaited(cookieFuture);
        }
        if (!handler.isAlive()) return;
        // 3. Monitor nativo de cuelgues del proceso renderer (WebViewRenderProcessClient).
        unawaited(
          BrowserRendererMonitor.instance.attach(
            controller,
            tabId: handler.tab.id,
          ),
        );
        // 4. Registra opciones iniciales ya inyectadas para omitir IPCs redundantes en onLoadStart.
        final thermal = handler.ref.read(browserThermalGuardProvider);
        unawaited(
          BrowserShieldControllerSync.sync(
            controller,
            url: handler.tab.url,
            effectiveShield: shield.isEffectiveForUrl(handler.tab.url),
            blockThirdPartyCookies: shield.blockThirdPartyCookies,
            antiFingerprinting: shield.antiFingerprintingEnabled,
            dataSaver: shield.dataSaverEnabled,
            audioOnlyMusic: shield.audioOnlyMusicEnabled,
            thermalEco: thermal.isThermalEco,
            batteryGuard: thermal.autoBatteryThermalGuardEnabled,
            blockImages: shield.blockImagesOnCellular,
            blockCookieBanners: shield.blockCookieBanners,
            shieldLevel: shield.shieldLevel,
            cookieExceptionHosts: shield.cookieExceptionHosts,
            profileId: handler.tab.profileId,
            seedOnly: true,
          ),
        );
      }
      if (!handler.isAlive()) return;
      // Publicar antes permitiría que otros dueños navegaran durante el bind.
      handler.onWebViewCreated(controller);
      // Nunca pausar una vista recién creada antes de que cargue su URL inicial.
      if (pause && initialized) {
        registry.pauseTab(handler.tab.id);
      } else {
        registry.resumeTab(handler.tab.id);
      }
      if (initialized) {
        final url = (await controller.getUrl())?.toString();
        if (!handler.isAlive()) return;
        if (url != null && url.isNotEmpty && url != 'about:blank') return;
      }
      final target = BrowserNavigationPrivacy.prepareAddress(
        handler.tab.url,
        handler.ref.read(browserPrivacyShieldProvider),
      );
      final address = BrowserSystemWebSession.initialYouTubeAddress(
        target,
        desktop: handler.identity.usesDesktop(target),
      );
      if (prepareInitial) {
        await handler.identity.loadInitial(controller, address);
      } else if (BrowserWebkitBridge.required ||
          initialized ||
          handler.tab.hasIsolatedProfile) {
        await controller.loadUrl(
          urlRequest: URLRequest(url: WebUri(address)),
        );
      }
    } catch (error) {
      if (!handler.isAlive()) return;
      debugPrint('Nano Browser: no se pudo preparar la vista ($error).');
      handler.ref.read(browserTabProvider.notifier).updateTabById(
            handler.tab.id,
            hasError: true,
            isLoading: false,
            errorMessage: 'No se pudo iniciar la página. Pulsa Reintentar.',
          );
    }
  }
}
