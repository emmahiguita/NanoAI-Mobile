// browser_menu_data_actions.part.dart — Acciones de Ahorro, DevTools, Impresión y Caché.
//
// QUÉ HACE:
// Ejecuta los casos de uso de ahorro de datos, panel acoplado DevTools, bóveda de contraseñas,
// exportación PDF, marcadores, compartir y limpieza selectiva de caché HTTP del menú.
//
// CÓMO FUNCIONA:
// Verifica `nanoPluginManagerProvider` antes de abrir el Inspector acoplado y limpia solo la
// caché temporal preservando sesiones vinculadas; las acciones musicales viven en su propio `part`.
//
// POR QUÉ EXISTE:
// Mantiene `browser_menu_action_handler.dart` modular y estrictamente bajo 199 líneas (SRP).

part of 'browser_menu_action_handler.dart';

extension _BrowserMenuDataActions on BrowserMenuActionHandler {
  /// Conmuta el Modo Música en YouTube en vivo sin recargar ni pausar la pista actual.
  Future<void> _toggleMusicMode() async {
    final next = !ref.read(browserPrivacyShieldProvider).audioOnlyMusicEnabled;
    await BrowserDataModeActions.toggleYouTubeMusicMode(
      context: context,
      ref: ref,
      enabled: next,
    );
    if (context.mounted) {
      final codec = BrowserWebkitBridge.required ? 'AAC' : 'Opus';
      _showFeedback(
        next
            ? 'Modo música activado (audio $codec 240p y vista limpia)'
            : 'Modo música desactivado',
      );
    }
  }

  /// Aplica el cambio de Ahorro de Datos al perfil de cada pestaña y recarga la activa.
  Future<void> _toggleDataSaver() async {
    final next = !ref.read(browserPrivacyShieldProvider).dataSaverEnabled;
    final shield = ref.read(browserPrivacyShieldProvider.notifier);
    await shield.setDataSaverEnabled(next);
    if (!context.mounted) return;
    await BrowserDataModeActions.syncAndReload(
      context: context,
      ref: ref,
      tabId: tab.id,
      controller: controller,
    );
    if (context.mounted) {
      _showFeedback(next ? 'Ahorro de datos activado' : 'Ahorro de datos desactivado');
    }
  }

  /// Activa el panel acoplado estilo Web DevTools respetando el estado del plugin en Nano.
  Future<void> _openDevToolsInspector() async {
    if (controller == null || !_hasNavigableUrl) {
      _showFeedback('Abre una página web para iniciar el Inspector DevTools');
      return;
    }
    final enabled = ref
        .read(nanoPluginManagerProvider.notifier)
        .isToolEnabled('browser.inspect_services');
    if (!enabled) {
      _showFeedback('Activa "DevTools & Análisis de Red" en el Centro de plugins');
      await NanoPluginCenterSheet.show(context);
      return;
    }
    ref.read(browserDevToolsTelemetryProvider).openDocked();
  }

  /// Limpia la caché HTTP temporal sin borrar cookies de sesión vinculadas.
  Future<void> _clearCache() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Borrar caché del navegador'),
        content: const Text(
          '¿Deseas liberar la caché temporal del navegador sin cerrar tus sesiones vinculadas?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(d).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(d).pop(true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await InAppWebViewController.clearAllCache();
      if (!context.mounted) return;
      _showFeedback('🧹 Caché temporal liberada (sesiones conservadas)');
    }
  }

  /// Abre la bóveda de contraseñas local para autocompletado seguro sobre HTTPS.
  void _openCredentials() {
    final uri = Uri.tryParse(tab.url);
    BrowserCredentialsSheet.show(
      context: context,
      currentDomain: uri != null && uri.host.isNotEmpty ? uri.host : null,
      onAutofill: (u, p) =>
          controller?.evaluateJavascript(source: BrowserScripts.buildAutofillScript(u, p)),
    );
  }

  /// Lanza la dirección actual en el navegador predeterminado del dispositivo.
  Future<void> _openInSystemBrowser() async {
    final url = await controller?.getUrl();
    if (!context.mounted) return;
    final uri = url?.uriValue ?? Uri.tryParse(tab.url);
    if (uri == null) return _showFeedback('Esta página no tiene un enlace web para abrir.');
    await BrowserSystemSessionNotice.open(context, uri);
  }

  /// Guarda o elimina la página actual en los marcadores persistentes del navegador.
  void _toggleBookmark() {
    if (!_hasNavigableUrl) return _showFeedback('Abre una página web para guardarla');
    final wasBm = ref.read(browserHistoryProvider).isBookmarked(tab.url);
    ref.read(browserHistoryProvider.notifier).toggleBookmark(tab.url, tab.title);
    _showFeedback(!wasBm ? '⭐ Marcador guardado en Favoritos' : 'Marcador eliminado');
  }

  /// Abre la cola de impresión / exportación PDF del sistema con feedback real.
  Future<void> _printPdf() async {
    if (controller == null || !_hasNavigableUrl) {
      return _showFeedback('Abre una página web para guardarla como PDF');
    }
    _showFeedback('🖨️ Abriendo vista de impresión / PDF...');
    await controller!.printCurrentPage();
  }

  /// Copia la URL activa eliminando parámetros de rastreo (`si`, `utm_*`, `fbclid`, `gclid`).
  Future<void> _copyCleanUrl() async {
    if (!_hasNavigableUrl) return _showFeedback('No hay enlace disponible para copiar');
    final clean = BrowserUrlSanitizer.clean(tab.url);
    await Clipboard.setData(ClipboardData(text: clean));
    if (!context.mounted) return;
    _showFeedback(
      clean != tab.url.trim()
          ? '📋 Enlace limpio copiado (sin rastreadores)'
          : '📋 Enlace copiado al portapapeles',
    );
  }

  /// Extrae el artículo principal y abre la hoja limpia de Vista de Lectura.
  Future<void> _openReaderMode() async {
    final ctrl = controller;
    if (ctrl == null) return _showFeedback('Abre una página web para usar la vista de lectura');
    final article = await BrowserReadabilityExtractor.extractFromController(ctrl);
    if (!context.mounted) return;
    if (article == null || !article.hasContent) {
      return _showFeedback('No se detectó un artículo de lectura en esta página');
    }
    await BrowserReaderModeSheet.show(context: context, article: article);
  }

  /// Comparte la URL limpia de rastreadores mediante la hoja nativa con respaldo al portapapeles.
  Future<void> _sharePage() async {
    if (!_hasNavigableUrl) return _showFeedback('No hay enlace disponible para compartir');
    final clean = BrowserUrlSanitizer.clean(tab.url);
    try {
      await SharePlus.instance.share(ShareParams(text: clean, subject: tab.title));
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: clean));
      if (context.mounted) _showFeedback('📋 Enlace limpio copiado al portapapeles');
    }
  }
}
