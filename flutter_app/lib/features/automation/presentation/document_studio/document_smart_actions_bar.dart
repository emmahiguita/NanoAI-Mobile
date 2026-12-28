// document_smart_actions_bar.dart — Extracción de campos accionables (estilo Scanly / OSS-DocumentScanner).
//
// QUÉ HACE:
// Detecta automáticamente entidades reales dentro del texto escaneado (URLs, correos, teléfonos,
// NIT/Cédula/IDs y montos) y las muestra como chips tocables de 1 toque para copiar o abrir.
//
// CÓMO FUNCIONA:
// Aplica expresiones regulares deterministas sobre [rawText] (0 dependencias pesadas, 100% offline),
// deduplica resultados (máximo 8 chips) y usa [Clipboard] o [launchUrl] según el tipo de entidad.
//
// POR QUÉ EXISTE:
// Eleva el escáner documental de Nano por encima de escáneres pasivos permitiendo actuar al
// instante sobre los datos reales capturados, manteniendo `< 130` líneas (SRP).
library;

import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/models/chat_models.dart';
import '../../../../core/providers/chat_provider.dart';
import '../../engine/intelligence/document_intelligence_report.dart';
import '../../engine/intelligence/scanner/document_structured_exporter.dart';
import '../../engine/intelligence/scanner/expense_splitter_service.dart';
import 'document_library_saver.dart';

typedef _SmartEntity = ({IconData icon, String label, String value, Uri? launchUri});

/// Genera el archivo exportado según el formato elegido (`pdf`, `docx`, `csv`, `json`, `txt`, `md`).
Future<String> buildDocumentExportPath({
  required String format,
  required DocumentIntelligenceReport report,
  required String editedText,
  required LocalDocumentExporter exporter,
  required DocumentLibrarySaver librarySaver,
  ExpenseSplitSummary? splitSummary,
}) => switch (format) {
  'pdf' => librarySaver.exportFaithfulPdfPath(report, editedText: editedText),
  'docx' => exporter.exportDocx(editedText, baseName: report.sourceName, data: report.structuredData).then((f) => f.path),
  'csv' => exporter.exportCsv(report.structuredData, baseName: report.sourceName, splitSummary: splitSummary).then((f) => f.path),
  'json' => exporter.exportJson(report.structuredData, baseName: report.sourceName, splitSummary: splitSummary).then((f) => f.path),
  'txt' => exporter.exportPlainText(editedText, baseName: report.sourceName, ext: 'txt').then((f) => f.path),
  _ => exporter.exportPlainText(editedText, baseName: report.sourceName, ext: 'md').then((f) => f.path),
};

/// Copia texto escaneado al portapapeles con confirmación visual compacta.
void copyDocumentTextWithFeedback(BuildContext context, String raw) {
  final txt = raw.trim();
  if (txt.isEmpty) return;
  Clipboard.setData(ClipboardData(text: txt));
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('Texto escaneado copiado.'), duration: Duration(seconds: 2)),
  );
}

/// Abre el selector de archivos soportados por Document Intelligence Studio.
Future<String?> pickDocumentStudioFile() async {
  final res = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['pdf', 'docx', 'xlsx', 'pptx', 'csv', 'tsv', 'json', 'txt', 'md', 'png', 'jpg', 'jpeg'],
  );
  return res?.files.single.path;
}

/// Adjunta el texto real escaneado al Chat activo y regresa a la conversación.
String? attachScannedReportToChat({
  required BuildContext context,
  required ChatNotifier chatNotifier,
  required DocumentIntelligenceReport? report,
  required String editedText,
}) {
  final body = editedText.trim();
  if (report == null || body.isEmpty) {
    return 'No hay texto escaneado para enviar al Chat.';
  }
  final content =
      'Documento escaneado (${report.sourceName} · ${report.structuredData.classification.kind.label}):\n'
      '${report.executiveSummary}\n\n$body';
  chatNotifier.addAttachment(
    ChatAttachment(
      name: report.sourceName,
      content: content.length > 12000 ? '${content.substring(0, 12000)}\n…[recortado]' : content,
      kind: ChatAttachmentKind.document,
      sizeBytes: utf8.encode(content).length,
    ),
  );
  if (Navigator.of(context).canPop()) {
    Navigator.of(context).pop();
  } else {
    context.go('/chat');
  }
  return null;
}

/// Chips accionables de 1 toque (copiar/abrir) sobre datos reales extraídos del escaneo.
class DocumentSmartActionsBar extends StatelessWidget {
  const DocumentSmartActionsBar({super.key, required this.rawText});

  final String rawText;

  static final _urlRe = RegExp(r'https?://[^\s<>()]+', caseSensitive: false);
  static final _emailRe = RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}');
  static final _phoneRe = RegExp(r'(?:\+?\d{1,3}[\s.-]?)?(?:\(?\d{3}\)?[\s.-]?)\d{3}[\s.-]?\d{4}');
  static final _nitRe = RegExp(r'\b(?:NIT|CC|C\.C\.|RUT|RFC|DNI)[:\s#-]*([0-9.\-]{6,16})\b', caseSensitive: false);
  static final _moneyRe = RegExp(r'(?:\$|COP|USD|EUR)\s?[0-9][0-9.,]{2,15}');

  static List<_SmartEntity> extract(String text) {
    if (text.trim().isEmpty) return const [];
    final out = <_SmartEntity>[];
    final seen = <String>{};

    void add(IconData icon, String label, String raw, {Uri? uri}) {
      final clean = raw.trim();
      if (clean.isEmpty || !seen.add(clean.toLowerCase()) || out.length >= 8) return;
      out.add((icon: icon, label: label, value: clean, launchUri: uri));
    }

    for (final m in _nitRe.allMatches(text)) {
      add(Icons.badge_outlined, 'ID', m.group(0) ?? '');
    }
    for (final m in _moneyRe.allMatches(text)) {
      add(Icons.payments_outlined, 'Monto', m.group(0) ?? '');
    }
    for (final m in _emailRe.allMatches(text)) {
      final v = m.group(0) ?? '';
      add(Icons.mail_outline_rounded, 'Email', v, uri: Uri(scheme: 'mailto', path: v));
    }
    for (final m in _phoneRe.allMatches(text)) {
      final v = m.group(0) ?? '';
      final digits = v.replaceAll(RegExp(r'[^\d+]'), '');
      if (digits.length >= 7) {
        add(Icons.call_outlined, 'Tel', v, uri: Uri(scheme: 'tel', path: digits));
      }
    }
    for (final m in _urlRe.allMatches(text)) {
      final v = m.group(0) ?? '';
      add(Icons.open_in_new_rounded, 'Enlace', v, uri: Uri.tryParse(v));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final entities = extract(rawText);
    if (entities.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final item in entities)
            ActionChip(
              avatar: Icon(item.icon, size: 15, color: scheme.primary),
              label: Text(
                '${item.label}: ${item.value}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5),
              ),
              visualDensity: VisualDensity.compact,
              onPressed: () async {
                HapticFeedback.selectionClick();
                await Clipboard.setData(ClipboardData(text: item.value));
                if (!context.mounted) return;
                if (item.launchUri != null) {
                  final opened = await launchUrl(
                    item.launchUri!,
                    mode: LaunchMode.externalApplication,
                  );
                  if (opened || !context.mounted) return;
                }
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Copiado: ${item.value}'),
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
