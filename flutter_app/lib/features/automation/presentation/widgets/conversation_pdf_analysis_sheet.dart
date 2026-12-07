// conversation_pdf_analysis_sheet.dart
//
// QUÉ HACE:
// Ejecuta el análisis local de texto y datos estructurados sobre un documento PDF
// abierto en el visor del Centro de Mensajes y presenta un diálogo interactivo.
//
// CÓMO FUNCIONA:
// - Extrae el contenido de las páginas mediante `PdfTextExtractionService`.
// - Analiza tablas, métricas numéricas, totales financieros y precios con
//   `DocumentDataAnalyzer`.
// - Permite copiar el resumen ejecutivo y los datos al portapapeles en 1 toque.
//
// POR QUÉ:
// Integra análisis de documentos PDF y datos directamente en el Centro de
// Notificaciones y Mensajería manteniendo cada archivo bajo 200 líneas.

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../data/media/document_data_analyzer.dart';
import '../../engine/business/proposals/pdf_text_extraction_service.dart';
import 'nano_glass_dialog.dart';
import 'nano_metallic_button.dart';

/// Hoja modal de análisis inteligente de documentos PDF y datos tabulares.
abstract final class ConversationPdfAnalysisSheet {
  static const _extractor = PdfTextExtractionService();

  static Future<void> show(
    BuildContext context, {
    required File? localFile,
    required String documentName,
  }) async {
    if (localFile == null || !await localFile.exists()) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El análisis estructurado requiere un PDF local.'),
        ),
      );
      return;
    }

    String summaryText;
    try {
      final doc = await _extractor.readMessagePdf(localFile.path);
      final pagesText = [
        for (final p in doc.pages)
          if (p.text.trim().isNotEmpty)
            'Página ${p.page}${p.ocr ? ' (OCR)' : ''}:\n${p.text.trim()}',
      ].join('\n\n');

      if (pagesText.isEmpty) {
        summaryText =
            'No se detectó texto ni tablas legibles en las ${doc.totalPages} páginas del PDF.';
      } else {
        final analysis = DocumentDataAnalyzer.analyze(
          pagesText,
          documentName: documentName,
        );
        final header =
            'Páginas procesadas: ${doc.pages.length} de ${doc.totalPages}'
            '${doc.partial ? ' (lectura parcial)' : ''}.';
        final excerpt = pagesText.length > 1800
            ? '${pagesText.substring(0, 1800)}\n[Extracto truncado]'
            : pagesText;
        summaryText = [
          header,
          analysis.toPromptSummary(documentName: documentName),
          'Extracto textual:\n$excerpt',
        ].join('\n\n');
      }
    } catch (_) {
      summaryText = 'No se pudo completar la extracción local de este PDF.';
    }

    if (!context.mounted) return;
    final colors = Theme.of(context).colorScheme;
    final messenger = ScaffoldMessenger.of(context);
    await NanoGlassDialog.show<void>(
      context: context,
      title: 'Análisis de PDF y Datos',
      subtitle: documentName,
      icon: Icons.analytics_outlined,
      iconColor: colors.primary,
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 340),
        child: SingleChildScrollView(
          child: SelectableText(
            summaryText,
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
        ),
      ),
      actionsBuilder: (dialogContext) => [
        NanoMetallicButton(
          label: 'Cerrar',
          style: NanoMetallicButtonStyle.subtle,
          onPressed: () => Navigator.pop(dialogContext),
        ),
        NanoMetallicButton(
          label: 'Copiar análisis',
          icon: Icons.copy_rounded,
          style: NanoMetallicButtonStyle.primary,
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: summaryText));
            if (dialogContext.mounted) Navigator.pop(dialogContext);
            messenger.showSnackBar(
              const SnackBar(
                content: Text('Análisis copiado al portapapeles.'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          },
        ),
      ],
    );
  }
}
