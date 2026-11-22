import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:nanoai/core/platform/browser_web_compatibility_bridge.dart';

/// Evento emitido por el monitor nativo del proceso renderer de AndroidX WebKit.
class BrowserRendererEvent {
  final String tabId;
  final String viewId;
  final bool isUnresponsive;
  final String url;
  final bool canTerminate;

  const BrowserRendererEvent({
    required this.tabId,
    required this.viewId,
    required this.isUnresponsive,
    required this.url,
    required this.canTerminate,
  });

  factory BrowserRendererEvent.fromMap(Map<String, dynamic> map) =>
      BrowserRendererEvent(
        tabId: map['tabId']?.toString() ?? '',
        viewId: map['viewId']?.toString() ?? '',
        isUnresponsive: map['state']?.toString() == 'unresponsive',
        url: map['url']?.toString() ?? '',
        canTerminate: map['canTerminate'] == true,
      );
}

/// Coordina la supervisión nativa de bloqueos del renderer (`WebViewRenderProcessClient`).
///
/// QUÉ HACE:
/// - Registra el WebView de cada pestaña en `NanoRendererCrashMonitor.kt`.
/// - Enruta eventos `unresponsive` / `responsive` al listener específico de cada `tabId`.
/// - Expone `terminateRenderer(tabId)` para recuperar pestañas congeladas.
///
/// CÓMO SE CONECTA:
/// - `BrowserWebViewCreationHandler` llama `attach(...)` al crear el WebView.
/// - `_BrowserInstanceLifecycle` suscribe `registerTabListener(...)` y libera en `dispose`.
///
/// POR QUÉ:
/// - Permite ofrecer recuperación limpia sin congelar todo Nano Browser si una página entra en bucle.
class BrowserRendererMonitor {
  BrowserRendererMonitor._() {
    BrowserWebCompatibilityBridge.setRendererEventListener(_handleRawEvent);
  }

  static final BrowserRendererMonitor instance = BrowserRendererMonitor._();
  static const _bridge = BrowserWebCompatibilityBridge();

  final Map<String, void Function(BrowserRendererEvent)> _tabListeners = {};

  /// Adjunta el `WebViewRenderProcessClient` nativo al controlador recién creado.
  Future<bool> attach(
    InAppWebViewController controller, {
    required String tabId,
  }) => _bridge.attachRendererMonitor(controller, tabId: tabId);

  /// Suscribe un callback por pestaña para actualizar UI cuando el renderer se cuelgue o recupere.
  void registerTabListener(
    String tabId,
    void Function(BrowserRendererEvent event) listener,
  ) {
    _tabListeners[tabId] = listener;
  }

  /// Retira la suscripción y limpia las referencias nativas al desmontar o cerrar la pestaña.
  Future<void> detachTab(String tabId) async {
    _tabListeners.remove(tabId);
    await _bridge.detachRendererMonitor(tabId);
  }

  /// Termina el renderer congelado en Android para forzar su reconstrucción segura.
  Future<bool> terminateRenderer(String tabId) =>
      _bridge.terminateRenderer(tabId);

  void _handleRawEvent(Map<String, dynamic> raw) {
    final event = BrowserRendererEvent.fromMap(raw);
    if (event.tabId.isEmpty) return;
    _tabListeners[event.tabId]?.call(event);
  }
}
