// browser_devtools_tabs.part.dart — Cabecera compacta y Consola JS/Nativa en vivo.
// QUÉ HACE: Construye la barra superior estilo DevTools web (selector táctil, pestañas M3
//   Expressive, plugins, refresco y cierre) y la Consola interactiva en tiempo real.
// CÓMO FUNCIONA: Extiende [_BrowserServiceInspectorSheetState] consumiendo los flujos
//   reactivos de [BrowserDevToolsTelemetry] y ejecutando REPL asíncrono (`await`).
// POR QUÉ EXISTE: Desacopla la barra superior y consola manteniendo `< 199` líneas (SRP).

part of 'browser_service_inspector_sheet.dart';

extension _BrowserDevToolsTabs on _BrowserServiceInspectorSheetState {
  /// Construye la cabecera compacta adaptada a modo vertical y horizontal móvil.
  Widget _buildHeaderBar({
    required ColorScheme scheme,
    required BrowserDevToolsTelemetry telemetry,
    required List<BrowserInspectedResource> net,
    required List<BrowserConsoleEntry> logs,
    required bool pickerOn,
    required String activeSection,
  }) {
    final errCount = logs.where((e) => e.isError).length;
    final sections = [
      ('network', 'Red (${net.length})'),
      ('elements', 'Elementos'),
      ('console', 'Consola (${logs.length}${errCount > 0 ? " · $errCount⚠" : ""})'),
      ('automation', 'Automatizar'),
      ('storage', 'Aplicación'),
      ('security', 'Seguridad'),
      ('pc7', 'PC7 Docs'),
    ];
    final isDesktop = defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux;
    return Row(
      children: [
        IconButton(
          visualDensity: VisualDensity.compact,
          color: pickerOn ? scheme.primary : scheme.onSurface,
          onPressed: _effectiveController == null ? null : _toggleElementPicker,
          icon: const Icon(Icons.ads_click_rounded, size: 18),
        ),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final s in sections)
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => _selectSection(s.$1),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: activeSection == s.$1 ? scheme.onSurface : Colors.transparent, width: 1.8))),
                      child: Text(s.$2, style: TextStyle(fontFamily: 'Inter', fontSize: 11.5, fontWeight: activeSection == s.$1 ? FontWeight.w600 : FontWeight.w400, color: activeSection == s.$1 ? scheme.onSurface : scheme.onSurfaceVariant)),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (isDesktop && _effectiveController != null)
          IconButton(
            tooltip: 'WebView2 DevTools nativo (Ctrl+Shift+I)',
            visualDensity: VisualDensity.compact,
            onPressed: _openNativeDesktopDevTools,
            icon: const Icon(Icons.developer_board_rounded, size: 17),
          ),
        IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: () => NanoPluginCenterSheet.show(context),
          icon: const Icon(Icons.extension_outlined, size: 17),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: _loadingSnap ? null : _refreshSnapshot,
          icon: const Icon(Icons.refresh_rounded, size: 17),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: () => widget.isDocked ? telemetry.closeDocked() : Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded, size: 18),
        ),
      ],
    );
  }

  /// Construye la Consola en vivo (JS + motor Chromium/WebKit) con filtros y REPL asíncrono.
  Widget _buildConsoleTab(List<BrowserConsoleEntry> entries) {
    final scheme = Theme.of(context).colorScheme;
    final filtered = entries.where((e) => switch (_consoleFilter) {
          'err' => e.isError,
          'warn' => e.isWarn,
          _ => true,
        }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () =>
                    ref.read(browserDevToolsTelemetryProvider).clearConsole(_effectiveTabId),
                icon: const Icon(Icons.block_rounded, size: 16),
              ),
              for (final f in [('all', 'Todo'), ('err', 'Errores'), ('warn', 'Avisos')])
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => _setConsoleFilter(f.$1),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: _consoleFilter == f.$1 ? scheme.onSurface.withValues(alpha: 0.11) : Colors.transparent,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(f.$2, style: TextStyle(fontFamily: 'Inter', fontSize: 11, fontWeight: _consoleFilter == f.$1 ? FontWeight.w600 : FontWeight.w400, color: _consoleFilter == f.$1 ? scheme.onSurface : scheme.onSurfaceVariant)),
                    ),
                  ),
                ),
              for (final expr in ['document.title', 'navigator.connection?.saveData', 'location.href'])
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () { _jsCtrl.text = expr; _evalConsoleJs(); },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                      decoration: BoxDecoration(color: scheme.onSurface.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(6)),
                      child: Text(expr, style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10, color: scheme.onSurfaceVariant)),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    'Consola en tiempo real · Sin registros para este filtro.',
                    style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: scheme.onSurfaceVariant),
                  ),
                )
              : ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (_, i) {
                    final e = filtered[filtered.length - 1 - i];
                    final c = e.isError
                        ? scheme.error
                        : (e.isWarn ? const Color(0xFFF59E0B) : scheme.onSurface);
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.22), width: 0.5))),
                      child: SelectableText(e.formattedLine, style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11, color: c)),
                    );
                  },
                ),
        ),
        Padding(
          padding: EdgeInsets.only(bottom: widget.isDocked ? MediaQuery.paddingOf(context).bottom + 4 : 2),
          child: SizedBox(
            height: 36,
            child: TextField(
              controller: _jsCtrl,
              style: const TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11.5),
              decoration: InputDecoration(
                hintText: '> Evaluar JS / await fetch(...) en vivo',
                isDense: true, filled: true,
                fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                suffixIcon: IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.play_arrow_rounded, size: 18), onPressed: _evalConsoleJs),
              ),
              onSubmitted: (_) => _evalConsoleJs(),
            ),
          ),
        ),
      ],
    );
  }
}
