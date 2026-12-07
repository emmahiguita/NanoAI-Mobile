// browser_media_capture_sheet_view.part.dart — Filas, iconos y estado vacío de la hoja de captura.
//
// QUÉ HACE:
// Dibuja cada candidato (video/audio/foto) y el estado vacío con opción de reescanear.
//
// CÓMO FUNCIONA:
// Extiende el estado de la hoja para acceder a `_busy`, `_download` y `_scan` sin duplicarlos.
//
// POR QUÉ EXISTE:
// Mantiene `browser_media_capture_sheet.dart` por debajo de 199 líneas (SRP).

part of 'browser_media_capture_sheet.dart';

extension _BrowserMediaCaptureSheetView on _BrowserMediaCaptureSheetState {
  IconData _iconFor(BrowserMediaKind kind) => switch (kind) {
    BrowserMediaKind.video => CupertinoIcons.play_rectangle,
    BrowserMediaKind.audio => CupertinoIcons.music_note_2,
    BrowserMediaKind.image => CupertinoIcons.photo,
  };

  String _kindLabel(BrowserMediaKind kind) => switch (kind) {
    BrowserMediaKind.video => 'Video',
    BrowserMediaKind.audio => 'Audio',
    BrowserMediaKind.image => 'Foto',
  };

  /// Estado sin candidatos: explica el caso y permite repetir el escaneo.
  Widget _emptyState(ThemeData theme) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Column(
          children: [
            Icon(CupertinoIcons.tray,
                size: 30, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 8),
            Text(
              'No se encontró video, audio ni foto descargable en esta página.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: () {
                setState(() => _loading = true);
                _scan();
              },
              icon: const Icon(CupertinoIcons.refresh, size: 16),
              label: const Text('Volver a escanear'),
            ),
          ],
        ),
      );

  /// Fila con etiqueta legible, origen y botón de descarga verificado.
  Widget _tile(ThemeData theme, BrowserMediaCandidate candidate) {
    final uri = Uri.tryParse(candidate.url);
    final host = (uri != null && uri.host.isNotEmpty) ? uri.host : 'página';
    final title = (candidate.label?.trim().isNotEmpty ?? false)
        ? candidate.label!.trim()
        : '${_kindLabel(candidate.kind)} de $host';
    final scheme = candidate.isInlineScheme ? ' · streaming' : '';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(_iconFor(candidate.kind),
          color: theme.colorScheme.primary),
      title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${_kindLabel(candidate.kind)} · $host$scheme',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: IconButton(
        tooltip: 'Descargar',
        onPressed: _busy ? null : () => _download(candidate),
        icon: _busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(CupertinoIcons.arrow_down_circle_fill, size: 20),
      ),
    );
  }

  /// Ejecuta el resolver nativo de Búho AI y agrega las variantes a la lista existente.
  Future<void> _resolveWithBuho() async {
    if (_resolving) return;
    setState(() => _resolving = true);
    final page = Uri.tryParse(widget.tab.url);
    var resolved = const <BrowserMediaCandidate>[];
    if (page != null) {
      resolved = await BrowserMediaResolver.resolve(page);
    }
    if (!mounted) return;
    setState(() {
      _resolving = false;
      if (resolved.isNotEmpty) {
        final known = _items.map((item) => item.url).toSet();
        _items = [
          ..._items,
          ...resolved.where((item) => known.add(item.url)),
        ];
      }
    });
    if (resolved.isEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Búho AI no encontró un enlace descargable aquí.'),
        ),
      );
    }
  }

  /// Botón único que activa el resolver nativo sin salir de la hoja.
  Widget _resolveButton(ThemeData theme) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: TextButton.icon(
          onPressed: _resolving ? null : _resolveWithBuho,
          icon: _resolving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(CupertinoIcons.sparkles, size: 16),
          label: Text(
            _resolving ? 'Resolviendo con Búho AI…' : 'Resolver con Búho AI',
            style: theme.textTheme.labelLarge,
          ),
        ),
      );
}
