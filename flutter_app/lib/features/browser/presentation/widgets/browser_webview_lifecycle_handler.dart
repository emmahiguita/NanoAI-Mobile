import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/features/browser/application/browser_devtools_telemetry.dart';
import 'package:nanoai/features/browser/application/browser_external_app_behavior.dart';
import 'package:nanoai/features/browser/application/browser_history_notifier.dart';
import 'package:nanoai/features/browser/application/browser_privacy_shield_notifier.dart';
import 'package:nanoai/features/browser/application/browser_tab_notifier.dart';
import 'package:nanoai/features/browser/application/browser_webview_registry.dart';
import 'package:nanoai/features/browser/domain/browser_adblock_scripts.dart';
import 'package:nanoai/features/browser/domain/browser_service_inspector_script.dart';
import 'package:nanoai/features/browser/domain/browser_tab_model.dart';
import 'package:nanoai/features/browser/infrastructure/browser_brave_bindings.dart';
import 'package:nanoai/features/browser/infrastructure/browser_custom_cosmetic_store.dart';
import 'package:nanoai/features/browser/infrastructure/browser_scripts.dart';
import 'package:nanoai/features/browser/presentation/widgets/browser_web_identity_coordinator.dart';
import 'package:nanoai/features/browser/presentation/widgets/browser_webview_js_handlers.dart';
import 'package:nanoai/features/browser/presentation/widgets/browser_webview_load_synchronizer.dart';
import 'package:nanoai/features/browser/presentation/widgets/browser_webview_navigation_guard.dart';
import 'package:nanoai/main.dart';

part 'browser_webview_renderer_events.part.dart';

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
  final BrowserWebViewRegistry registry;
  late final BrowserWebViewNavigationGuard navigation;
  BrowserWebViewLifecycleHandler({
    required this.getContext, required this.ref, required this.tab,
    required this.identity, required this.isDarkModeWeb, required this.currentZoom,
    required this.onPageZoomChanged, required this.onPromptSaveCredential,
    required this.onRenderProcessLost, required this.isAlive,
    required this.registry, this.onControllerCreated, this.onExternalPrompt,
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
    ref.read(browserWebViewRegistryProvider).attachController(
      tab.id,
      ctrl,
      activeTabId: ref.read(browserTabProvider).activeTabId,
      profileId: tab.profileId,
    );
    onControllerCreated?.call(ctrl);
    final shield = ref.read(browserPrivacyShieldProvider.notifier);
    final devTools = ref.read(browserDevToolsTelemetryProvider);
    BrowserWebViewJsHandlers.attachHandlers(
      ctrl: ctrl, isAlive: () => owns(ctrl),
      onPromptSaveCredential: (domain, user, password) {
        if (!tab.hasIsolatedProfile) onPromptSaveCredential(domain, user, password);
      },
      onBlocked: (c) => shield.recordBlocked(tab.id, count: c),
      onDevToolsEvent: (ev) => devTools.onJsEvent(tab.id, ev),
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
    if (devTools.isCaptureActive) devTools.onNavigationComplete(tab.id);
  }

  /// Ignora eventos de controladores reemplazados sin consultar ancestros de `ref` si está desactivado.
  bool owns(InAppWebViewController ctrl) =>
      isAlive() && identical(registry.controllerFor(tab.id), ctrl);

  /// Aplica el filtro durante la carga inicial y descarta eventos de vistas reemplazadas.
  bool ownsOrIsCreating(InAppWebViewController ctrl) {
    if (!isAlive()) return false;
    final current = registry.controllerFor(tab.id);
    return identical(current, ctrl) || (current == null && !registry.isEvicted(tab.id));
  }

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
    final devTools = ref.read(browserDevToolsTelemetryProvider);
    devTools.onNavigationStart(tab.id);
    if (devTools.isCaptureActive) {
      unawaited(
        ctrl.evaluateJavascript(source: BrowserServiceInspector.interceptorScript),
      );
    }
    ref.read(browserPrivacyShieldProvider.notifier)
      ..resetTabCount(tab.id)
      ..syncController(ctrl, urlStr, profileId: tab.profileId);
    registry.setTabProgress(tab.id, 0.1);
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
      // Evita readback síncrono de GPU (`takeScreenshot`) durante reproducción activa
      // de vídeo/audio para no provocar caídas de FPS (67 ms jank) ni cortes de sonido.
      if (audioHandler.activeSourceId == tab.id &&
          audioHandler.playbackState.value.playing) {
        return;
      }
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
    if (owns(ctrl) && generation == _loadGeneration) {
      registry.setTabProgress(tab.id, 1.0);
      _injectDomainCosmetics(ctrl, url.toString());
      _scheduleThumbnail(ctrl);
      final devTools = ref.read(browserDevToolsTelemetryProvider);
      if (devTools.isCaptureActive) devTools.onNavigationComplete(tab.id);
    }
  }

  /// Aplica reglas cosméticas EasyList y reglas manuales del usuario si Escudos está activo.
  void _injectDomainCosmetics(InAppWebViewController ctrl, String rawUrl) {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) return;
    unawaited(BrowserCustomCosmeticStore.injectSavedRules(ctrl, rawUrl));
    if (!ref.read(browserPrivacyShieldProvider).isEffectiveForUrl(rawUrl)) return;
    final cosmetic = BrowserBraveBindings.cosmeticForUrl(rawUrl);
    if (cosmetic == null) return;
    final js = BrowserAdblockScripts.buildDomainCosmeticScript(cosmetic.selectors, cosmetic.script);
    unawaited(ctrl.evaluateJavascript(source: js));
  }
}
