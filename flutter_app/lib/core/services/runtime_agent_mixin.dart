import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart';
import 'runtime_channels.dart';

/// Operaciones del agente de accesibilidad y visión on-device (`com.nanoai/agent`).
mixin RuntimeAgentMixin on RuntimeChannelSupport {
  static const _agent = MethodChannel(NanoRuntimeChannels.agent);

  static bool get _isDesktop =>
      defaultTargetPlatform != TargetPlatform.android &&
      defaultTargetPlatform != TargetPlatform.iOS;

  /// true si el AgentAccessibilityService está conectado (en escritorio devuelve modo desktop).
  Future<Map<dynamic, dynamic>?> agentStatus() => _isDesktop
      ? Future.value(const {'connected': false, 'desktop': true})
      : invokeMapNullable(_agent, 'getStatus');

  /// Árbol de accesibilidad de la ventana activa como JSON.
  Future<List<dynamic>> agentDumpScreen() => _isDesktop
      ? Future.value(const [])
      : invokeListOrEmpty(_agent, 'dumpScreen');

  /// Snapshot enriquecido `{package, nodes:[{..., depth}]}` para Selector Engine.
  Future<Map<dynamic, dynamic>?> agentDumpSnapshot() => _isDesktop
      ? Future.value(const {'nodes': <Object?>[], 'desktop': true})
      : invokeMapNullable(_agent, 'dumpSnapshot');

  /// Snapshot atómico: jerarquía semántica + screenshot PNG opcional.
  Future<Map<dynamic, dynamic>?> agentDumpAtomicSnapshot({
    bool includeScreenshot = true,
  }) => _isDesktop
      ? Future.value(null)
      : invokeMapNullable(_agent, 'dumpAtomicSnapshot', {
          'includeScreenshot': includeScreenshot,
        });

  @Deprecated(
    'Usa NanoAgentExecutor / NanoSelectorEngine: resuelve con '
    'puntuación ponderada y aborta en ambigüedad.',
  )
  Future<List<dynamic>> agentFindText(String query, {int maxResults = 10}) =>
      invokeListOrEmpty(_agent, 'findText', {
        'query': query,
        'maxResults': maxResults,
      });

  @Deprecated(
    'Peligroso: coge el primer nodo con contains sin unicidad ni '
    'estado. Usa NanoAgentExecutor.tap() con NanoSelector.',
  )
  Future<bool> agentTapOnText(String text) =>
      invokeBool(_agent, 'tapOnText', {'text': text});

  /// Tap en coordenadas absolutas de pantalla.
  Future<bool> agentTapAt(int x, int y) =>
      invokeBool(_agent, 'tapAt', {'x': x, 'y': y});

  /// Click ligado a la identidad de un nodo observado (revalida antes de actuar).
  Future<Map<dynamic, dynamic>?> agentClickTarget({
    required String packageName,
    required String resourceId,
    required String className,
    required String text,
    required String description,
    required List<int> bounds,
  }) =>
      invokeMapNullable(_agent, 'clickTarget', {
        'packageName': packageName,
        'resourceId': resourceId,
        'className': className,
        'text': text,
        'description': description,
        'bounds': bounds,
      });

  Future<bool> agentLongPressAt(int x, int y, {int durationMs = 600}) =>
      invokeBool(_agent, 'longPressAt', {
        'x': x,
        'y': y,
        'durationMs': durationMs,
      });

  Future<bool> agentSwipe(
    int x1,
    int y1,
    int x2,
    int y2, {
    int durationMs = 300,
  }) =>
      invokeBool(_agent, 'swipe', {
        'x1': x1,
        'y1': y1,
        'x2': x2,
        'y2': y2,
        'durationMs': durationMs,
      });

  /// API heredada (rechazada en nativo si no hay target ligado).
  Future<bool> agentInputText(String text) =>
      invokeBool(_agent, 'inputText', {'text': text});

  /// Escribe [text] en el campo enfocado validando resourceId y bounds.
  Future<bool> agentInputTextAtTarget(
    String text, {
    required String targetResourceId,
    required List<int> targetBounds,
  }) =>
      invokeBool(_agent, 'inputText', {
        'text': text,
        'targetResourceId': targetResourceId,
        'targetBounds': targetBounds,
      });

  /// Pulsa la acción IME (Enter/Buscar/Ir) validando el package esperado.
  Future<Map<dynamic, dynamic>?> agentSubmitFocusedInput({
    String expectedPackageName = '',
  }) =>
      invokeMapNullable(_agent, 'submitFocusedInput', {
        'expectedPackageName': expectedPackageName,
      });

  /// back | home | recents | notifications | quick_settings.
  Future<bool> agentGlobalAction(String action) =>
      invokeBool(_agent, 'globalAction', {'action': action});

  /// Lanza una app por packageName (`clearTask` reinicia su pantalla inicial).
  Future<bool> agentLaunchPackage(String packageName, {bool clearTask = false}) =>
      invokeBool(_agent, 'launchPackage', {
        'packageName': packageName,
        if (clearTask) 'clearTask': true,
      });

  /// Etiquetado de imagen on-device (ML Kit).
  Future<List<dynamic>> visionLabel(Uint8List pngBytes) =>
      invokeListOrEmpty(_agent, 'visionLabel', {'png': pngBytes});

  /// Decodifica códigos QR desde una captura PNG usando ML Kit nativo.
  Future<List<dynamic>> agentScanQr(Uint8List pngBytes) =>
      invokeListOrEmpty(_agent, 'scanQr', {'png': pngBytes});

  /// Abre una captura local en Google Lens para escaneo externo asistido.
  Future<bool> agentOpenGoogleLens(String filePath) =>
      invokeBool(_agent, 'openGoogleLens', {'filePath': filePath});

  /// Inicia el Modo Escaneo QA abriendo [targetPackage] con HUD flotante opcional.
  Future<Map<dynamic, dynamic>?> agentStartFlowScan(
    String targetPackage, {
    bool showHud = true,
  }) =>
      invokeMapNullable(_agent, 'startFlowScan', {
        'targetPackage': targetPackage,
        'showHud': showHud,
      });

  /// Registra un checkpoint manual con el estado visible actual durante el escaneo.
  Future<Map<dynamic, dynamic>?> agentMarkFlowCheckpoint() =>
      invokeMapNullable(_agent, 'markFlowCheckpoint');

  /// Estado actual del buffer de escaneo (`recording`, `hasCompletedSession`, `stepCount`).
  Future<Map<dynamic, dynamic>?> agentFlowScanStatus() =>
      invokeMapNullable(_agent, 'getFlowScanStatus');

  /// Detiene y consume la sesión grabada devolviendo los pasos capturados.
  Future<Map<dynamic, dynamic>?> agentStopFlowScan() =>
      invokeMapNullable(_agent, 'stopFlowScan');

  /// Scroll semántico en el mayor contenedor scrollable con fallback a swipe.
  Future<bool> agentScrollNode(String direction) =>
      invokeBool(_agent, 'scrollNode', {'direction': direction});

  /// Gesto pinch zoom centrado en `(cx, cy)`.
  Future<bool> agentPinchZoom(int cx, int cy, {bool zoomIn = true, int spanPx = 220}) =>
      invokeBool(_agent, 'pinchZoom', {'cx': cx, 'cy': cy, 'zoomIn': zoomIn, 'spanPx': spanPx});

  /// Ajusta el primer slider visible (`ACTION_SET_PROGRESS`, API 24+).
  Future<bool> agentSetSliderProgress(double progress) =>
      invokeBool(_agent, 'setSliderProgress', {'progress': progress});

  /// Espera silencio de eventos de accesibilidad (sincronización reactiva sin `sleep`).
  Future<Map<dynamic, dynamic>?> agentWaitForScreenSettle({int quietMs = 260, int timeoutMs = 2200}) =>
      _isDesktop
          ? Future.value(const {'settled': true, 'elapsedMs': 0})
          : invokeMapNullable(_agent, 'waitForScreenSettle', {'quietMs': quietMs, 'timeoutMs': timeoutMs});

  /// Busca [query] desplazando la pantalla hasta [maxSwipes] veces.
  Future<Map<dynamic, dynamic>?> agentScrollToText(String query, {String direction = 'down', int maxSwipes = 5}) =>
      _isDesktop
          ? Future.value(const {'found': false, 'swipes': 0})
          : invokeMapNullable(_agent, 'scrollToText', {'query': query, 'direction': direction, 'maxSwipes': maxSwipes});
}
