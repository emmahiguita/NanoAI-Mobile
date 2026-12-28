import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../../application/nano_share_coordinator.dart';
import '../../domain/nano_share_payload.dart';
import '../../engine/business/business_facts.dart';
import '../../engine/business/catalog_pdf_generator.dart';
import '../automation_visual_theme.dart';
import '../widgets/dialogs/dialog_container_shell.dart';

/// Genera, previsualiza y comparte el catálogo en PDF con datos reales del negocio.
class CatalogPdfPreviewDialog extends StatefulWidget {
  final BusinessFacts facts;
  const CatalogPdfPreviewDialog({super.key, required this.facts});

  static Future<void> show(BuildContext context, BusinessFacts facts) =>
      showDialog(context: context, useRootNavigator: true, builder: (_) => CatalogPdfPreviewDialog(facts: facts));

  @override
  State<CatalogPdfPreviewDialog> createState() => _CatalogPdfPreviewDialogState();
}

class _CatalogPdfPreviewDialogState extends State<CatalogPdfPreviewDialog> {
  bool _generating = false;

  Future<void> _shareCatalog() async {
    setState(() => _generating = true);
    try {
      final file = await CatalogPdfGenerator.generateAndSaveFile(facts: widget.facts);
      if (!mounted) return;
      final rootContext = Navigator.of(context, rootNavigator: true).context;
      Navigator.of(context).pop();
      if (!rootContext.mounted) return;
      await NanoShareCoordinator.showPicker(
        context: rootContext,
        payload: NanoSharePayload(
          title: 'Catálogo comercial',
          text: 'Catálogo oficial de productos',
          type: NanoShareContentType.document,
          mediaFile: XFile(file.path, mimeType: 'application/pdf', name: 'catalogo.pdf'),
        ),
      );
    } on Object {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('No fue posible compartir el catálogo en PDF.')),
        );
      }
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _previewAndPrint() async {
    setState(() => _generating = true);
    try {
      await Printing.layoutPdf(
        name: 'catalogo_comercial.pdf',
        onLayout: (_) => CatalogPdfGenerator.generatePdfBytes(facts: widget.facts),
      );
      if (mounted) Navigator.of(context).pop();
    } on Object {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('No fue posible abrir el PDF.')),
        );
      }
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final count = widget.facts.products.length;

    return DialogContainerShell(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                  decoration: BoxDecoration(
                    color: visual.accentSoft,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'PDF',
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                      color: visual.accent,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Catálogo en PDF',
                        style: TextStyle(color: visual.text, fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      Text(
                        '$count ${count == 1 ? "producto listo" : "productos listos"} para compartir',
                        style: TextStyle(color: visual.textMuted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(CupertinoIcons.xmark, size: 18),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: visual.accentSoft.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: visual.outline.withValues(alpha: 0.35), width: 0.8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Especificaciones del catálogo:',
                    style: TextStyle(color: visual.text, fontWeight: FontWeight.w600, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  Text('• Formato A4 profesional con precios en moneda local.',
                      style: TextStyle(color: visual.textMuted, fontSize: 11)),
                  Text('• Basado en productos y políticas guardadas en Nano.',
                      style: TextStyle(color: visual.textMuted, fontSize: 11)),
                  Text('• Compatible con el visor nativo de documentos de WhatsApp.',
                      style: TextStyle(color: visual.textMuted, fontSize: 11)),
                ],
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _generating ? null : _shareCatalog,
              icon: const Icon(CupertinoIcons.share, size: 16),
              label: _generating
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Compartir catálogo'),
              style: FilledButton.styleFrom(
                backgroundColor: visual.accent,
                foregroundColor: visual.onAccent,
                padding: const EdgeInsets.symmetric(vertical: 11),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _generating ? null : _previewAndPrint,
              icon: const Icon(CupertinoIcons.printer, size: 16),
              label: const Text('Previsualizar o imprimir'),
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 11)),
            ),
          ],
        ),
      ),
    );
  }
}
