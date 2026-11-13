import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/features/browser/application/browser_external_app_behavior.dart';
import 'package:nanoai/features/browser/application/browser_privacy_shield_notifier.dart';
import 'package:nanoai/features/browser/application/browser_tab_notifier.dart';
import 'package:nanoai/features/browser/application/browser_webview_registry.dart';
import 'package:nanoai/features/browser/domain/browser_tab_model.dart';
import 'package:nanoai/features/browser/infrastructure/browser_pinch_zoom_engine.dart';
import 'package:nanoai/features/browser/presentation/widgets/browser_web_identity_coordinator.dart';
import 'package:nanoai/features/browser/presentation/widgets/browser_webview_js_handlers.dart';
import 'package:nanoai/features/browser/presentation/widgets/browser_webview_load_synchronizer.dart';
import 'package:nanoai/features/browser/presentation/widgets/browser_webview_navigation_guard.dart';
import 'package:nanoai/main.dart';

class BrowserWebViewLifecycleHandler {
  final BuildContext Function() getContext;
  final WidgetRef ref;
  BrowserTabModel tab;
  String? reportedUrl;
  int _loadGeneration = 0;
  Timer? _thumbnailTimer;
  bool isDarkModeWeb;
  final BrowserWebIdentityCoordinator identity;
  double currentZoom;
  final ValueChanged<double> onPageZoomChanged;
  final void Function(String domain, String user, String pass) onPromptSaveCredential;
  final VoidCallback onRenderProcessLost;
  final ValueChanged<InAppWebViewController>? onControllerCreated;
  final void Function(String url)? onExternalPrompt;
  final bool Function() isAlive;
  late final BrowserWebViewNavigationGuard navigation;
  BrowserWebViewLifecycleHandler({
    required this.getContext, required this.ref, required this.tab,
    required this.identity, required this.isDarkModeWeb, required this.currentZoom,
    required this.onPageZoomChanged, required this.onPromptSaveCredential,
    required this.onRenderProcessLost, required this.isAlive,
    this.onControllerCreated, this.onExternalPrompt,
  }) {
    navigation = BrowserWebViewNavigationGuard(
      context: getContext, ref: ref, tabId: tab.id, isAlive: isAlive,
      identity: identity, onExternalPrompt: onExternalPrompt,
      externalAppBehavior: () => ref.read(browserExternalAppBehaviorProvider),
    );
  }

  /// Conecta el controlador nativo con el registro de pestañas y canales JS/audio.
  void onWebViewCreated(InAppWebViewController ctrl) {
    if (!isAlive()) return;
    ref.read(browserWebViewRegistryProvider).attachController(tab.id, ctrl);
    onControllerCreated?.call(ctrl);
    BrowserWebViewJsHandlers.attachHandlers(
      ctrl: ctrl, isAlive: isAlive, onPromptSaveCredential: onPromptSaveCredential,
      onBlocked: (count) => ref.read(browserPrivacyShieldProvider.notifier)
          .recordBlocked(tab.id, count: count),
    );
    if (BrowserPinchZoomEngine.usesCssPinch) {
      BrowserWebViewJsHandlers.attachPinchZoomHandler(
        ctrl: ctrl,
        isAlive: () => isAlive() &&
            ref.read(browserWebViewRegistryProvider).controllerFor(tab.id) == ctrl,
        onZoom: (scale) {
          ref.read(browserTabProvider.notifier).updateTabById(tab.id, zoomLevel: scale);
          onPageZoomChanged(scale);
        },
      );
    }
    audioHandler.attachSource(tab.id, ctrl);
  }

  /// Ignora eventos de controladores reemplazados o todavía en preparación.
  bool owns(InAppWebViewController ctrl) => isAlive() &&
      identical(ref.read(browserWebViewRegistryProvider).controllerFor(tab.id), ctrl);

  /// Inicia carga de URL: preserva sesión de audio en navegación SPA dentro del mismo host.
  void onLoadStart(InAppWebViewController ctrl, WebUri? url) {
    if (url == null || !owns(ctrl)) return;
    final oldHost = Uri.tryParse(tab.url)?.host.toLowerCase() ?? '';
    final newHost = url.uriValue.host.toLowerCase();
    if (oldHost.isNotEmpty && newHost.isNotEmpty && oldHost != newHost) {
      audioHandler.clearSource(tab.id);
    }
    ++_loadGeneration;
    cancelThumbnail();
    final urlStr = reportedUrl = url.toString();
    if (!navigation.allowsLoad(ctrl, urlStr)) return;
    ref.read(browserPrivacyShieldProvider.notifier)
      ..resetTabCount(tab.id)
      ..syncController(ctrl, urlStr);
    ref.read(browserTabProvider.notifier).updateTabById(
      tab.id, url: urlStr, isLoading: true, progress: 0.1, clearError: true,
    );
  }

  /// Cancela el trabajo diferido al navegar, cerrar o reemplazar el WebView.
  void cancelThumbnail() {
    _thumbnailTimer?.cancel();
    _thumbnailTimer = null;
  }

  /// Agrupa las señales de carga e historial en una captura del documento vigente.
  void _scheduleThumbnail(InAppWebViewController ctrl) {
    cancelThumbnail();
    final generation = _loadGeneration;
    final address = reportedUrl;
    bool isCurrent() =>
        owns(ctrl) && generation == _loadGeneration && address == reportedUrl;
    _thumbnailTimer = Timer(const Duration(milliseconds: 700), () {
      _thumbnailTimer = null;
      if (!isCurrent()) return;
      unawaited(
        ref.read(browserWebViewRegistryProvider)
            .captureThumbnail(tab.id, ctrl, isCurrent: isCurrent),
      );
    });
  }

  /// Sincroniza zoom, identidades, estilo oscuro y captura miniatura de la página.
  Future<void> onLoadStop(InAppWebViewController ctrl, WebUri? url) async {
    if (!owns(ctrl) || url == null) return;
    final generation = _loadGeneration;
    await BrowserWebViewLoadSynchronizer(
      ref: ref, tab: tab, isDesktopMode: identity.usesDesktop(url.toString()),
      isDarkModeWeb: isDarkModeWeb, currentZoom: currentZoom,
      isAlive: () => owns(ctrl) && generation == _loadGeneration,
    ).synchronize(ctrl, url);
    if (owns(ctrl) && generation == _loadGeneration) _scheduleThumbnail(ctrl);
  }

  /// Registra fallos de red y SSL, ignorando las cargas canceladas por WebKit.
  void onReceivedError(InAppWebViewController ctrl, WebResourceRequest request, WebResourceError error) {
    if (!owns(ctrl) || !(request.isForMainFrame ?? true) ||
        error.type == WebResourceErrorType.CANCELLED ||
        error.description.startsWith('domain=WebKitErrorDomain, code=102,')) {
      return;
    }
    final failed = request.url.uriValue;
    reportedUrl = failed.scheme == 'http' || failed.scheme == 'https' ? failed.toString() : reportedUrl;
    ref.read(browserTabProvider.notifier).updateTabById(
      tab.id, url: reportedUrl, hasError: true, errorCode: error.type.toNativeValue(),
      errorMessage: error.description, isLoading: false, progress: 0.0,
    );
  }
  /// Muestra los fallos HTTP del documento principal.
  void onReceivedHttpError(InAppWebViewController ctrl, WebResourceRequest request, WebResourceResponse res) {
    if (!owns(ctrl) || !(request.isForMainFrame ?? true)) return;
    final code = res.statusCode ?? 0;
    if (code >= 400) {
      ref.read(browserTabProvider.notifier).updateTabById(
        tab.id, hasError: true, errorCode: code,
        errorMessage: res.reasonPhrase ?? 'Error HTTP $code', isLoading: false,
      );
    }
  }

  /// Actualiza los estados de historial (canGoBack/canGoForward) y actualiza miniatura en SPAs.
  void onUpdateVisitedHistory(InAppWebViewController ctrl, WebUri? url, bool? isReload) async {
    if (!owns(ctrl) || url == null) return;
    final generation = _loadGeneration;
    final urlStr = reportedUrl = url.toString();
    try {
      final canBack = await ctrl.canGoBack();
      final canFwd = await ctrl.canGoForward();
      if (!owns(ctrl) || generation != _loadGeneration || reportedUrl != urlStr) {
        return;
      }
      ref.read(browserTabProvider.notifier).updateTabById(
        tab.id, url: urlStr, canGoBack: canBack, canGoForward: canFwd,
      );
      _scheduleThumbnail(ctrl);
    } catch (_) {}
  }

  /// Recupera el estado ante la muerte del proceso render de Chromium (OOM de Android).
  void onRenderProcessGone(InAppWebViewController ctrl, RenderProcessGoneDetail detail) {
    if (!owns(ctrl)) return;
    _invalidateRenderer(detail.didCrash
        ? 'El proceso de la página se cerró inesperadamente.'
        : 'Android liberó el proceso de la página para recuperar memoria.');
    onRenderProcessLost();
  }

  /// WebKit puede recargar sobre la misma vista y conservar el historial nativo.
  void onWebContentProcessDidTerminate(InAppWebViewController ctrl) {
    if (owns(ctrl)) _invalidateRenderer('WebKit cerró la página. Pulsa Reintentar.');
  }

  /// Cancela trabajo de la página terminada y hace visible el reintento.
  void _invalidateRenderer(String message) {
    ++_loadGeneration;
    cancelThumbnail();
    audioHandler.clearSource(tab.id);
    ref.read(browserTabProvider.notifier).updateTabById(
      tab.id, hasError: true, errorMessage: message, isLoading: false, progress: 0,
    );
  }
}
