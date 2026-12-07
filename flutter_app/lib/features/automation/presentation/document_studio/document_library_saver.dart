import 'package:flutter/material.dart';

import '../../engine/business/business_document_library.dart';
import '../../engine/business/business_facts.dart';
import '../../engine/intelligence/document_draft_composer.dart';
import '../../engine/intelligence/document_intelligence_engine.dart';
import '../../engine/intelligence/scanner/document_scanner_contracts.dart';

/// Opciones de guardado disponibles al enviar un escaneo a la Biblioteca.
enum LibrarySaveMode { originalOnly, reportPdfOnly, both }

/// QUÉ HACE: Resuelve el negocio activo, sugiere la carpeta adecuada y guarda
///   el documento escaneado y/o su reporte PDF en `BusinessDocumentLibrary`.
/// CÓMO FUNCIONA: Lee `BusinessFactsStore`, resuelve el directorio real con
///   `resolveStorageBusiness`, lista carpetas existentes y muestra un diálogo
///   compacto para confirmar destino y modo de guardado.
/// POR QUÉ EXISTE: Conecta Document Intelligence Studio con la Biblioteca real
///   de Nano aplicando SRP y manteniendo `document_studio_screen.dart` < 200 líneas.
final class DocumentLibrarySaver {
  const DocumentLibrarySaver({
    BusinessDocumentLibrary library = const BusinessDocumentLibrary(),
    BusinessFactsStore factsStore = const BusinessFactsStore(),
    DocumentDraftComposer composer = const DocumentDraftComposer(),
  }) : _library = library,
       _factsStore = factsStore,
       _composer = composer;

  final BusinessDocumentLibrary _library;
  final BusinessFactsStore _factsStore;
  final DocumentDraftComposer _composer;

  /// Resuelve el identificador real de almacenamiento del negocio activo.
  Future<String> resolveActiveBusiness() async {
    final facts = await _factsStore.load();
    final preferred = facts.businessName.trim().isEmpty
        ? defaultBusinessFacts.businessName
        : facts.businessName.trim();
    return _library.resolveStorageBusiness(preferred);
  }

  /// Sugiere una carpeta existente de la Biblioteca según el tipo detectado.
  String suggestFolder(DocumentKind kind, List<String> folders) {
    if (folders.isEmpty) return 'Otros';
    final candidates = switch (kind) {
      DocumentKind.receipt ||
      DocumentKind.invoice ||
      DocumentKind.bankStatement => const ['Cotizaciones', 'Otros'],
      DocumentKind.contract || DocumentKind.identity => const ['Clientes', 'Otros'],
      _ => const ['Otros'],
    };
    for (final target in candidates) {
      final match = folders.where((f) => f.toLowerCase() == target.toLowerCase());
      if (match.isNotEmpty) return match.first;
    }
    return folders.first;
  }

  /// Exporta el texto real (editado u OCR) en PDF fiel dentro del negocio activo.
  Future<String> exportFaithfulPdfPath(
    DocumentIntelligenceReport report, {
    String? editedText,
  }) async {
    final biz = await resolveActiveBusiness();
    final file = await _composer.exportFaithfulTextToPdf(
      title: report.sourceName,
      text: (editedText != null && editedText.trim().isNotEmpty)
          ? editedText
          : report.rawText,
      business: biz,
      category: 'Otros',
    );
    return file.path;
  }

  /// Muestra el selector de carpeta y guarda el archivo/reporte en la Biblioteca.
  Future<String?> promptAndSave(
    BuildContext context, {
    required DocumentIntelligenceReport report,
    required String? sourcePath,
    String? editedText,
  }) async {
    final business = await resolveActiveBusiness();
    final folderInfos = await _library.listFolders(business);
    final folders = folderInfos.map((f) => f.name).toList();
    if (folders.isEmpty) folders.add('Otros');
    if (!context.mounted) return null;

    var selectedFolder = suggestFolder(report.structuredData.classification.kind, folders);
    var mode = sourcePath != null ? LibrarySaveMode.both : LibrarySaveMode.reportPdfOnly;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Guardar en Biblioteca'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedFolder,
                  decoration: const InputDecoration(labelText: 'Carpeta destino', border: OutlineInputBorder()),
                  items: [for (final f in folders) DropdownMenuItem(value: f, child: Text(f))],
                  onChanged: (v) {
                    if (v != null) setDlg(() => selectedFolder = v);
                  },
                ),
                if (sourcePath != null) ...[
                  const SizedBox(height: 14),
                  SegmentedButton<LibrarySaveMode>(
                    segments: const [
                      ButtonSegment(value: LibrarySaveMode.originalOnly, label: Text('Archivo')),
                      ButtonSegment(value: LibrarySaveMode.reportPdfOnly, label: Text('PDF')),
                      ButtonSegment(value: LibrarySaveMode.both, label: Text('Ambos')),
                    ],
                    selected: {mode},
                    onSelectionChanged: (s) => setDlg(() => mode = s.first),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Guardar')),
          ],
        ),
      ),
    );
    if (confirmed != true) return null;

    if (sourcePath != null &&
        (mode == LibrarySaveMode.originalOnly || mode == LibrarySaveMode.both)) {
      await _library.importFile(sourcePath, business, selectedFolder);
    }
    if (mode == LibrarySaveMode.reportPdfOnly || mode == LibrarySaveMode.both) {
      await _composer.exportFaithfulTextToPdf(
        title: report.sourceName,
        text: (editedText != null && editedText.trim().isNotEmpty)
            ? editedText
            : report.rawText,
        business: business,
        category: selectedFolder,
      );
    }
    return selectedFolder;
  }
}
