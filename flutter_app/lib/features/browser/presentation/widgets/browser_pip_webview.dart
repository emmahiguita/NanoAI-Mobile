import 'dart:async';
import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/browser_adblock_provider.dart';
import '../../application/browser_privacy_shield_notifier.dart';
import '../../domain/browser_shield_user_scripts.dart';
import '../../infrastructure/browser_request_blocker.dart';
import '../../infrastructure/browser_webkit_bridge.dart';
import 'browser_adblock_status_view.dart';
import 'package:nanoai/features/browser/application/browser_pip_notifier.dart';
import 'package:nanoai/features/browser/domain/browser_pip_model.dart';
import 'package:nanoai/features/browser/infrastructure/browser_scripts.dart';
import 'package:nanoai/features/browser/infrastructure/browser_security_firewall.dart';

/// Superficie WebView dedicada al reproductor Picture-in-Picture.
///
/// - ¿Qué hace?: Renderiza el contenido web o de video en una instancia InAppWebView
///   protegida por el firewall SSRF, sincronizando el tiempo de reproducción.
/// - ¿Cómo funciona?: Se conecta al BrowserPipNotifier al crearse y evalúa el
///   viewport móvil y la sincronización de medios en onLoadStop.
/// - ¿Por qué?: Aplica SRP aislando el motor de renderizado web de la interfaz y
///   gestos de arrastre del overlay flotante.
class BrowserPipWebView extends ConsumerWidget {
  static final _pages = Expando<String>();
  final BrowserPipState pip;
  final BrowserPipNotifier notifier;

  const BrowserPipWebView({
    super.key,
    required this.pip,
    required this.notifier,
  });

  /// Comparte el motor con las pestañas y espera protección nativa antes del vídeo.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filters = ref.watch(browserAdblockProvider);
    if (!filters.ready) {
      return BrowserAdblockStatusView(
        error: filters.initializationError,
        onRetry: () => unawaited(filters.initialize()),
      );
    }
    final shield = ref.watch(
      browserPrivacyShieldProvider.select(
        (s) => (
          fingerprint: s.antiFingerprintingEnabled,
          dataSaver: s.dataSaverEnabled,
          enabled:
              !BrowserWebkitBridge.required || s.isEffectiveForUrl(pip.url),
        ),
      ),
    );
    final url = pip.url;
    if (url == null || url.isEmpty) {
      return const ColoredBox(
        color: Colors.black,
        child: Center(
          child: Text(
            'Sin contenido multimedia',
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ),
      );
    }

    return InAppWebView(
      key: const ValueKey('pip_webview_'),
      initialUrlRequest: BrowserWebkitBridge.required
          ? null
          : URLRequest(url: WebUri(url)),
      initialSettings: BrowserSecurityFirewall.defaultWebViewSettings
        ..useShouldInterceptRequest = true
        ..contentBlockers = BrowserWebkitBridge.required
            ? []
            : BrowserSecurityFirewall.defaultWebViewSettings.contentBlockers,
      initialUserScripts: UnmodifiableListView([
        if (shield.enabled)
          ...BrowserShieldUserScripts.build(
            antiFingerprinting: shield.fingerprint,
            dataSaver: shield.dataSaver,
          ),
        UserScript(
          source: BrowserScripts.audioServiceSyncScript,
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        ),
      ]),
      onWebViewCreated: (controller) async {
        if (!BrowserWebkitBridge.required) {
          notifier.attachPipController(controller);
        }
        if (BrowserWebkitBridge.required) {
          try {
            await WidgetsBinding.instance.endOfFrame;
            if (!context.mounted) return;
            await BrowserWebkitBridge.bind(
              controller,
              enabled: ref
                  .read(browserPrivacyShieldProvider)
                  .isEffectiveForUrl(url),
            );
            if (!context.mounted) return;
            notifier.attachPipController(controller);
            await controller.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
          } catch (_) {
            await controller.stopLoading();
          }
        }
      },
      onLoadStart: (controller, target) {
        _pages[controller] = target?.toString() ?? url;
        unawaited(filters.refresh());
      },
      shouldInterceptRequest: (controller, request) async {
        if (!context.mounted) return null;
        return BrowserRequestBlocker.intercept(
          request,
          pageUrl: _pages[controller] ?? url,
          enabled: true,
          onBlocked: () => unawaited(
            ref
                .read(browserPrivacyShieldProvider.notifier)
                .recordBlocked(pip.activeTabId ?? 'pip'),
          ),
        );
      },
      onLoadStop: (controller, _) async {
        try {
          await controller.evaluateJavascript(
            source: BrowserScripts.mobileViewportAdapterScript,
          );
        } catch (_) {}
        await notifier.synchronizePipPlayback();
      },
      shouldOverrideUrlLoading: (controller, action) async {
        final target = action.request.url?.toString();
        if (target == null || !BrowserSecurityFirewall.isAllowedUrl(target)) {
          return NavigationActionPolicy.CANCEL;
        }
        if (BrowserWebkitBridge.required &&
            action.isForMainFrame &&
            context.mounted) {
          await ref
              .read(browserPrivacyShieldProvider.notifier)
              .syncController(controller, target);
          if (!context.mounted) return NavigationActionPolicy.CANCEL;
        }
        return NavigationActionPolicy.ALLOW;
      },
      onPermissionRequest: (controller, request) async => PermissionResponse(
        resources: request.resources,
        action: PermissionResponseAction.DENY,
      ),
    );
  }
}
