part of 'chat_screen.dart';

extension _ChatScreenAttachments on _ChatScreenState {
  /// Añade archivos o prepara una herramienta en el borrador para que el usuario la envíe.
  Future<void> _attachFile([BuildContext? anchorContext]) async {
    final selection = await NanoAttachSheet.show(anchorContext ?? context);
    if (selection == null || !mounted) return;
    if (selection.type == NanoAttachSelectionType.command &&
        selection.command != null) {
      if (selection.command == '@mapa') {
        await NanoSiataRadarSheet.show(context);
        return;
      }
      _insertToolCommand(selection.command!);
      return;
    }

    final picked = selection.attachment;
    if (picked == null) return;
    final notifier = ref.read(chatProvider.notifier);
    switch (picked.kind) {
      case NanoAttachKind.photo:
      case NanoAttachKind.gallery:
        final analyzed = await notifier.addPhotoAttachment(
          name: picked.name,
          path: picked.path,
          sizeBytes: picked.sizeBytes,
        );
        if (picked.kind == NanoAttachKind.photo) {
          try {
            await File(picked.path).delete();
          } catch (_) {}
        }
        if (!analyzed && mounted) {
          _showHonestError(
            'Foto adjuntada; el OCR local no encontró texto ni etiquetas.',
          );
        }
      case NanoAttachKind.video:
        notifier.addAttachment(
          ChatAttachment(
            name: picked.name,
            content:
                '[Archivo de video adjuntado: ${picked.name} (${_formatBytes(picked.sizeBytes)})]\n'
                'El modelo local actual no puede procesar video todavía; se envía como referencia.',
            kind: ChatAttachmentKind.video,
            sizeBytes: picked.sizeBytes,
            // Ruta original: el comando @video del chat la usa para editar.
            mediaPath: picked.path,
          ),
        );
      case NanoAttachKind.audio:
        await notifier.addAudioAttachment(
          name: picked.name,
          path: picked.path,
          sizeBytes: picked.sizeBytes,
        );
      case NanoAttachKind.document:
        await _attachTextDocument(picked, notifier);
      case NanoAttachKind.folder:
        await _attachProjectFolder(picked, notifier);
    }
  }

  /// Sin tope artificial de caracteres/bytes en escritorio PC; conservador en móvil.
  bool get _isDesktopAttach =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  void _commitDocumentAttachment(
    NanoAttachResult picked,
    ChatNotifier notifier,
    String rawContent, {
    String suffix = '…[truncado]',
  }) {
    final clipped =
        !_isDesktopAttach && rawContent.length > _ChatScreenState._maxAttachChars
        ? '${rawContent.substring(0, _ChatScreenState._maxAttachChars)}\n$suffix'
        : rawContent;
    notifier.addAttachment(ChatAttachment(
      name: picked.name, content: clipped,
      kind: ChatAttachmentKind.document, sizeBytes: picked.sizeBytes,
    ));
  }

  Future<void> _attachTextDocument(NanoAttachResult picked, ChatNotifier notifier) async {
    try {
      final selected = File(picked.path);
      if (picked.name.toLowerCase().endsWith('.pdf')) {
        await _attachPdfDocument(selected, picked, notifier);
        return;
      }
      if (OoxmlDocumentReader.isOoxmlPath(picked.path)) {
        await _attachOfficeDocument(picked, notifier);
        return;
      }
      if (!_isDesktopAttach && picked.sizeBytes > _ChatScreenState._maxAttachBytes) {
        _showHonestError('El archivo supera ${_ChatScreenState._maxAttachBytes ~/ 1024} KB.');
        return;
      }
      final bytes = await selected.readAsBytes();
      final text = utf8.decode(bytes, allowMalformed: true);
      if (text.trim().isEmpty || text.contains('\u0000') || _looksBinary(text)) {
        _showHonestError('El archivo no parece texto legible (.pdf, .docx, .xlsx, .csv, .txt).');
        return;
      }
      final analysis = DocumentDataAnalyzer.analyze(text, documentName: picked.name);
      final structured = analysis.hasStructuredInsights
          ? '${analysis.toPromptSummary(documentName: picked.name)}\n\n'
          : '';
      _commitDocumentAttachment(picked, notifier, '$structured$text');
    } catch (e) {
      if (mounted) _showHonestError('No se pudo leer el archivo: $e');
    }
  }

  /// Extrae texto y métricas estructuradas de documentos Office (.docx, .xlsx, .pptx).
  Future<void> _attachOfficeDocument(
    NanoAttachResult picked,
    ChatNotifier notifier,
  ) async {
    try {
      final extracted = (await const OoxmlDocumentReader().extractText(picked.path)).trim();
      if (extracted.isEmpty) {
        _showHonestError('El documento Office no contiene texto extraíble.');
        return;
      }
      final summary = DocumentDataAnalyzer.analyze(
        extracted,
        documentName: picked.name,
      ).toPromptSummary(documentName: picked.name);
      _commitDocumentAttachment(
        picked, notifier, 'Documento Office (${picked.name}):\n$summary\n\n$extracted',
      );
    } catch (e) {
      if (mounted) _showHonestError('No se pudo leer el documento Office: $e');
    }
  }

  /// Extrae texto nativo + OCR de PDF y adjunta el resumen analítico de datos.
  Future<void> _attachPdfDocument(
    File selected,
    NanoAttachResult picked,
    ChatNotifier notifier,
  ) async {
    if (picked.sizeBytes > 50 * 1024 * 1024) {
      _showHonestError('El PDF supera el límite de 50 MB.');
      return;
    }
    File? privateCopy;
    try {
      final cache = await getTemporaryDirectory();
      privateCopy = File('${cache.path}/nano_chat_${DateTime.now().microsecondsSinceEpoch}.pdf');
      await selected.copy(privateCopy.path);
      final document = await const PdfTextExtractionService().readMessagePdf(privateCopy.path);
      final readablePages = document.pages.where((p) => p.text.trim().isNotEmpty).toList();
      if (readablePages.isEmpty) {
        _showHonestError('No se pudo extraer texto del PDF.');
        return;
      }
      final coverage = document.partial
          ? 'Se leyeron ${readablePages.length} de ${document.totalPages} páginas (parcial).'
          : 'Se leyeron ${readablePages.length} páginas con contenido.';
      final extracted = readablePages
          .map((p) => 'Página ${p.page}${p.ocr ? ' (OCR)' : ''}:\n${p.text}')
          .join('\n\n');
      final analysis = DocumentDataAnalyzer.analyze(extracted, documentName: picked.name);
      final structured = analysis.hasStructuredInsights
          ? '\n${analysis.toPromptSummary(documentName: picked.name)}'
          : '';
      _commitDocumentAttachment(
        picked, notifier, 'PDF leído localmente. $coverage$structured\n\n$extracted',
        suffix: '…[texto recortado]',
      );
    } catch (e) {
      if (mounted) _showHonestError('No se pudo leer el PDF: $e');
    } finally {
      try {
        if (privateCopy != null && await privateCopy.exists()) await privateCopy.delete();
      } catch (_) {}
    }
  }

  static String _formatBytes(int b) => b < 1024
      ? '$b B'
      : b < 1048576
      ? '${(b / 1024).toStringAsFixed(1)} KB'
      : '${(b / 1048576).toStringAsFixed(1)} MB';

  bool _looksBinary(String text) {
    final sample = text.length > 512 ? text.substring(0, 512) : text;
    final ctrl = sample.codeUnits.where((c) => c < 9 || (c > 13 && c < 32)).length;
    return ctrl > sample.length / 100;
  }
}
