import 'package:flutter/material.dart';

import '../../engine/intelligence/scanner/document_scanner_contracts.dart';
import 'document_receipt_item_dialog.dart';
import 'document_studio_widgets.dart';

/// QUÉ HACE: Muestra y permite editar los datos estructurados extraídos de un
///   documento (tipo detectado, metadatos, ítems de recibo/factura y alertas).
/// CÓMO FUNCIONA: Renderiza chips de clasificación y validación aritmética en
///   vivo, delega la edición de ítems al diálogo SRP y ofrece exportación JSON/CSV/PDF.
/// POR QUÉ EXISTE: Permite verificar y corregir errores de OCR antes de dividir
///   gastos o exportar resultados estructurados.
class DocumentReceiptEditorCard extends StatelessWidget {
  const DocumentReceiptEditorCard({
    super.key,
    required this.data,
    required this.busy,
    required this.onDataChanged,
    required this.onExportJson,
    required this.onExportCsv,
    required this.onExportPdf,
    this.onSaveToLibrary,
  });

  final StructuredDocumentData data;
  final bool busy;
  final ValueChanged<StructuredDocumentData> onDataChanged;
  final VoidCallback onExportJson;
  final VoidCallback onExportCsv;
  final VoidCallback onExportPdf;
  final VoidCallback? onSaveToLibrary;

  Future<void> _editItem(BuildContext context, {ReceiptLineItem? existing}) async {
    final updated = await showReceiptItemEditorDialog(
      context,
      currentItems: data.items,
      existing: existing,
    );
    if (updated != null) onDataChanged(data.copyWith(items: updated));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final confPct = (data.classification.confidence * 100).round();
    final hasErrors = data.issues.any((i) => i.isError);

    return DocumentStudioCard(
      title: 'Extracción Estructurada (${data.classification.kind.label})',
      icon: Icons.receipt_long_rounded,
      accent: scheme.primary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              DocumentMetricPill(label: 'Confianza', value: '$confPct%', color: scheme.primary),
              if (data.merchant != null)
                DocumentMetricPill(label: 'Comercio', value: data.merchant!, color: scheme.onSurface),
              if (data.date != null)
                DocumentMetricPill(label: 'Fecha', value: data.date!, color: scheme.onSurface),
              if (data.taxId != null)
                DocumentMetricPill(label: 'ID Fiscal', value: data.taxId!, color: scheme.onSurface),
              if (data.total != null)
                DocumentMetricPill(
                  label: 'Total',
                  value: '${data.currency ?? ''} ${data.total!.toStringAsFixed(2)}'.trim(),
                  color: hasErrors ? scheme.error : Colors.green.shade700,
                ),
            ],
          ),
          if (data.issues.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final issue in data.issues)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      issue.isError ? Icons.error_outline_rounded : Icons.info_outline_rounded,
                      size: 16,
                      color: issue.isError ? scheme.error : scheme.tertiary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        issue.message,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: issue.isError ? scheme.error : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (data.isFinancial || data.items.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Text('Ítems (${data.items.length})',
                    style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => _editItem(context),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Agregar'),
                ),
              ],
            ),
            for (final item in data.items)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text('Cant: ${item.quantity.toStringAsFixed(1)} · Unit: ${item.unitPrice.toStringAsFixed(2)}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(item.totalPrice.toStringAsFixed(2),
                        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                    Semantics(
                      label: 'Editar ítem ${item.name}',
                      button: true,
                      child: IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        onPressed: () => _editItem(context, existing: item),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (!data.isFinancial && data.keyValues.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final e in data.keyValues.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('${e.key}: ${e.value}', style: theme.textTheme.bodySmall),
              ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: busy ? null : onExportJson,
                icon: const Icon(Icons.data_object_rounded, size: 18),
                label: const Text('JSON'),
              ),
              FilledButton.tonalIcon(
                onPressed: busy ? null : onExportCsv,
                icon: const Icon(Icons.table_chart_rounded, size: 18),
                label: const Text('CSV'),
              ),
              FilledButton.tonalIcon(
                onPressed: busy ? null : onExportPdf,
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                label: const Text('PDF'),
              ),
              if (onSaveToLibrary != null)
                FilledButton.icon(
                  onPressed: busy ? null : onSaveToLibrary,
                  icon: const Icon(Icons.folder_copy_rounded, size: 18),
                  label: const Text('Guardar en Biblioteca'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
