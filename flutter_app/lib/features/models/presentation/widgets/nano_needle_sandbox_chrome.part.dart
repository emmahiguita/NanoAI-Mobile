// nano_needle_sandbox_chrome.part.dart — Cabecera, presets y vista de error para NanoNeedleSandboxSheet.
// QUÉ HACE: Renderiza la barra superior, los chips de presets interactivos y el fallback sin red.
// CÓMO FUNCIONA: Extiende [_NanoNeedleSandboxSheetState] usando el ColorScheme activo de Material 3.
// POR QUÉ EXISTE: Separa el chrome visual de la instancia [InAppWebView] manteniendo ambos archivos < 200 líneas.
part of 'nano_needle_sandbox_sheet.dart';

extension _NanoNeedleSandboxChrome on _NanoNeedleSandboxSheetState {
  /// Construye la cabecera del sandbox con acciones de recarga, navegador externo y cierre.
  Widget _buildHeader(ColorScheme scheme, bool isDark) => Container(
    padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
    decoration: BoxDecoration(
      border: Border(
        bottom: BorderSide(
          color: isDark ? Colors.white10 : Colors.black12,
          width: 0.5,
        ),
      ),
    ),
    child: Row(
      children: [
        Icon(Icons.alt_route_rounded, size: 22, color: scheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Needle 3 · Cactus Compute',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
              Text(
                'Sandbox On-Device Tool Calling (8–29 MB)',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(CupertinoIcons.arrow_clockwise, size: 18),
          tooltip: 'Recargar sandbox',
          onPressed: () {
            _setError(false);
            _webViewController?.reload();
          },
        ),
        IconButton(
          icon: const Icon(CupertinoIcons.compass, size: 18),
          tooltip: 'Abrir en navegador',
          onPressed: _openExternal,
        ),
        IconButton(
          icon: const Icon(CupertinoIcons.xmark_circle_fill, size: 22),
          tooltip: 'Cerrar',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    ),
  );

  /// Muestra los chips de acceso rápido para copiar llamadas de herramientas de ejemplo.
  Widget _buildPresetChips() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    child: Row(
      children: [
        _chip('Noar Shell Tool', 'call: nano_terminal.exec(cmd="uname -a")'),
        _chip('JSON Clima', 'call: siata_weather(city="Medellin", layer="rain")'),
        _chip('Schema Extractor', 'extract: {intent: "search", query: "status"}'),
      ],
    ),
  );

  Widget _chip(String label, String payload) => Padding(
    padding: const EdgeInsets.only(right: 6),
    child: ActionChip(
      avatar: const Icon(Icons.copy_rounded, size: 14),
      label: Text(label, style: const TextStyle(fontSize: 11)),
      onPressed: () => _copyPreset(payload, label),
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
    ),
  );

  /// Presenta un estado de error claro con alternativa de apertura en navegador externo.
  Widget _buildErrorView(ColorScheme scheme) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.wifi_off_rounded, size: 48, color: scheme.error),
          const SizedBox(height: 12),
          const Text(
            'No se pudo cargar el sandbox interactivo.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: const Icon(Icons.open_in_new_rounded),
            label: const Text('Abrir en navegador externo'),
            onPressed: _openExternal,
          ),
        ],
      ),
    ),
  );
}
