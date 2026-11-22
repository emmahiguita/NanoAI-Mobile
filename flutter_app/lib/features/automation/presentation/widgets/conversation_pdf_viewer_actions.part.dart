part of 'conversation_pdf_viewer.dart';

extension _ConversationPdfViewerActions on _ConversationPdfPreviewState {
  Future<void> _renameFile() async {
    final controller = TextEditingController(text: _currentName);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final newName = await NanoGlassDialog.show<String>(
      context: context,
      title: 'Renombrar documento',
      subtitle: 'Modifica el nombre visible de este PDF',
      icon: CupertinoIcons.pencil,
      iconColor: const Color(0xFF38BDF8),
      content: TextField(
        controller: controller,
        autofocus: true,
        style: TextStyle(
          color: isDark ? Colors.white : const Color(0xFF0F172A),
          fontSize: 13.5,
        ),
        decoration: InputDecoration(
          hintText: 'Nombre del archivo',
          filled: true,
          fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(
              color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
              width: 0.8,
            ),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
      ),
      actions: [
        NanoMetallicButton(
          label: 'Cancelar',
          style: NanoMetallicButtonStyle.subtle,
          onPressed: () => Navigator.pop(context),
        ),
        NanoMetallicButton(
          label: 'Guardar',
          icon: CupertinoIcons.checkmark_alt,
          style: NanoMetallicButtonStyle.primary,
          onPressed: () => Navigator.pop(context, controller.text.trim()),
        ),
      ],
    );

    if (newName != null && newName.isNotEmpty && newName != _currentName) {
      if (widget.source.isLocal && widget.source.localFile != null) {
        final f = widget.source.localFile!;
        final targetExt = newName.toLowerCase().endsWith('.pdf') ? newName : '$newName.pdf';
        try {
          await f.rename('${f.parent.path}/$targetExt');
        } catch (_) {}
      }
      setState(() => _currentName = newName);
    }
  }

  Widget _buildHeader(Uint8List? bytes) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 8, 6),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                width: 0.8,
              ),
            ),
            child: const Text(
              'PDF',
              style: TextStyle(
                fontFamily: 'JetBrainsMono',
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: Color(0xFF38BDF8),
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
                color: onSurface,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (widget.source.isLocal)
            IconButton(
              tooltip: 'Analizar documento con IA',
              icon: const Icon(CupertinoIcons.sparkles, color: Color(0xFF38BDF8), size: 18),
              onPressed: () => ConversationPdfAnalysisSheet.show(
                context,
                localFile: widget.source.localFile,
                documentName: _currentName,
              ),
            ),
          IconButton(
            tooltip: 'Renombrar documento',
            icon: Icon(CupertinoIcons.pencil, color: onSurface.withValues(alpha: 0.75), size: 18),
            onPressed: _renameFile,
          ),
          if (bytes != null) ...[
            IconButton(
              tooltip: 'Imprimir documento',
              icon: Icon(CupertinoIcons.printer, color: onSurface.withValues(alpha: 0.75), size: 18),
              onPressed: () => Printing.layoutPdf(
                name: _currentName,
                onLayout: (_) async => bytes,
              ),
            ),
            IconButton(
              tooltip: 'Compartir documento',
              icon: Icon(CupertinoIcons.share, color: onSurface.withValues(alpha: 0.75), size: 18),
              onPressed: () => Printing.sharePdf(
                bytes: bytes,
                filename: _currentName.toLowerCase().endsWith('.pdf') ? _currentName : '$_currentName.pdf',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildError(Object? error) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(CupertinoIcons.exclamationmark_triangle, color: Colors.amber, size: 34),
          const SizedBox(height: 10),
          const Text('No se pudo visualizar el documento PDF', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text('$error', textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontSize: 12, color: Colors.grey)),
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
