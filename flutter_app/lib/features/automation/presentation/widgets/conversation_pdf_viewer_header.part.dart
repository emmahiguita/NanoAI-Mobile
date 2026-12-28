// conversation_pdf_viewer_header.part.dart
//
// QUÉ HACE:
// Renderiza la cabecera contextual y la vista de error del visor PDF (`ConversationPdfViewer`).
//
// CÓMO FUNCIONA:
// - Usa tokens `ColorScheme` del tema activo para contraste claro/oscuro.
// - Traduce errores técnicos a mensajes legibles sin mostrar excepciones ni rutas de dispositivo.
//
// POR QUÉ:
// Separa la presentación de cabecera/errores de las operaciones de archivo (< 130 líneas).

part of 'conversation_pdf_viewer.dart';

extension _ConversationPdfViewerHeader on _ConversationPdfPreviewState {
  Widget _buildHeader(Uint8List? bytes) {
    final colors = Theme.of(context).colorScheme;
    final iconColor = colors.onSurface.withValues(alpha: 0.75);

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 8, 6),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: colors.outlineVariant, width: 0.8),
            ),
            child: Text(
              'PDF',
              style: TextStyle(
                fontFamily: 'JetBrainsMono',
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: colors.primary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _currentName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.onSurface,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (widget.source.isLocal && _localFile != null) ...[
            IconButton(
              tooltip: 'Abrir en lector completo de libros',
              icon: Icon(Icons.menu_book_rounded, color: colors.primary, size: 19),
              onPressed: () {
                final f = _localFile!;
                final stat = f.statSync();
                LibraryBookReaderScreen.show(
                  context,
                  document: BusinessDocument(f, stat.size, stat.modified, 'Documentos'),
                  onBookSaved: widget.onRenamed,
                );
              },
            ),
            IconButton(
              tooltip: 'Analizar documento con IA',
              icon: Icon(CupertinoIcons.sparkles, color: colors.primary, size: 18),
              onPressed: () => ConversationPdfAnalysisSheet.show(
                context,
                localFile: _localFile,
                documentName: _currentName,
              ),
            ),
          ],
          IconButton(
            tooltip: 'Renombrar documento',
            icon: Icon(CupertinoIcons.pencil, color: iconColor, size: 18),
            onPressed: _renameFile,
          ),
          if (bytes != null) ...[
            IconButton(
              tooltip: 'Imprimir documento',
              icon: Icon(CupertinoIcons.printer, color: iconColor, size: 18),
              onPressed: () => Printing.layoutPdf(
                name: _currentName,
                onLayout: (_) async => bytes,
              ),
            ),
            IconButton(
              tooltip: 'Compartir documento',
              icon: Icon(CupertinoIcons.share, color: iconColor, size: 18),
              onPressed: () => Printing.sharePdf(
                bytes: bytes,
                filename: _currentName.toLowerCase().endsWith('.pdf')
                    ? _currentName
                    : '$_currentName.pdf',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildError(Object? error) {
    final colors = Theme.of(context).colorScheme;
    final detail = switch (error) {
      StateError(:final message) => message,
      FormatException(:final message) => message,
      _ => 'Comprueba que el archivo exista e inténtalo de nuevo.',
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(CupertinoIcons.exclamationmark_triangle, color: colors.error, size: 34),
            const SizedBox(height: 10),
            const Text(
              'No se pudo visualizar el documento PDF',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              detail,
              textAlign: TextAlign.center,
              maxLines: 3,
              style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 14),
            NanoMetallicButton(
              label: 'Reintentar',
              icon: CupertinoIcons.refresh,
              onPressed: () => setState(() => _document = _loadDocument()),
            ),
          ],
        ),
      ),
    );
  }
}
