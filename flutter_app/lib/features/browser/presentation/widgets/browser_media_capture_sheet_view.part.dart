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
    BrowserMediaKind.audio => 'Música / Audio',
    BrowserMediaKind.image => 'Foto',
  };

  /// Filtros planos por categoría (Todo, Música, Video, Fotos) sin bordes pesados.
  Widget _filterBar(ThemeData theme) {
    final scheme = theme.colorScheme;
    final opts = <(BrowserMediaKind?, String)>[
      (null, 'Todo (${_items.length})'),
      (BrowserMediaKind.audio, 'Música (${_items.where((e) => e.kind == BrowserMediaKind.audio).length})'),
      (BrowserMediaKind.video, 'Video (${_items.where((e) => e.kind == BrowserMediaKind.video).length})'),
      (BrowserMediaKind.image, 'Fotos (${_items.where((e) => e.kind == BrowserMediaKind.image).length})'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final o in opts)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => setState(() => _filter = o.$1),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: _filter == o.$1 ? scheme.onSurface.withValues(alpha: 0.11) : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    o.$2,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11.5,
                      fontWeight: _filter == o.$1 ? FontWeight.w600 : FontWeight.w400,
                      color: _filter == o.$1 ? scheme.onSurface : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _filteredList(ThemeData theme) {
    final visible = _filter == null
        ? _items
        : _items.where((e) => e.kind == _filter).toList(growable: false);
    if (visible.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Text(
          'Sin elementos en esta categoría.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      );
    }
    return ListView.separated(
      shrinkWrap: true,
      itemCount: visible.length,
      separatorBuilder: (_, __) => Divider(
        height: 1,
        color: theme.colorScheme.outlineVariant.withValues(alpha: 0.22),
      ),
      itemBuilder: (context, index) => _tile(theme, visible[index]),
    );
  }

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
    final fmt = candidate.mimeType?.split('/').last.split(';').first.trim().toUpperCase() ?? '';
    final scheme = '${fmt.isEmpty ? '' : ' · $fmt'}${candidate.isInlineScheme ? ' · streaming' : ''}';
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
        icon: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: _activeUrl == candidate.url
              ? const SizedBox(key: ValueKey('dl'), width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.3))
              : _doneUrls.contains(candidate.url)
                  ? Icon(Icons.check_circle_rounded, key: const ValueKey('ok'), size: 22, color: theme.colorScheme.primary)
                  : const Icon(CupertinoIcons.arrow_down_circle_fill, key: ValueKey('idle'), size: 21),
        ),
      ),
    );
  }

  /// Ejecuta el resolver nativo de Búho AI y agrega las variantes a la lista existente.
  Future<void> _resolveWithBuho() async {
    if (_resolving) return;
    setState(() => _resolving = true);
    final page = Uri.tryParse((await widget.controller.getUrl())?.toString() ?? widget.tab.url);
    var resolved = const <BrowserMediaCandidate>[];
    if (page != null) {
      resolved = Platform.isIOS
          ? await BrowserMediaCapture.scan(widget.controller)
          : await BrowserMediaResolver.resolve(page);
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
      BrowserDialogHelper.showFeedback(
        context,
        'Búho AI no encontró un enlace descargable aquí.',
      );
    }
  }

  Widget _resolveButton(ThemeData theme) {
    final isIos = Platform.isIOS;
    final label = _resolving
        ? (isIos ? 'Reescaneando página…' : 'Resolviendo con Búho AI…')
        : (isIos ? 'Reescanear página' : 'Resolver con Búho AI');
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: TextButton.icon(
        onPressed: _resolving ? null : _resolveWithBuho,
        icon: _resolving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : Icon(isIos ? CupertinoIcons.refresh : CupertinoIcons.sparkles, size: 16),
        label: Text(label, style: theme.textTheme.labelLarge),
      ),
    );
  }
}
