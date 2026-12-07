import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'document_scanner_contracts.dart';
import 'docx_document_builder.dart';
import 'expense_splitter_service.dart';

export 'document_text_organizer.dart';

/// QUÉ HACE: Exporta los datos estructurados del documento (y opcionalmente la
///   división de gastos) a archivos locales JSON y CSV listos para compartir.
/// CÓMO FUNCIONA: Serializa UTF-8 limpio (con BOM para compatibilidad Excel en CSV)
///   en el directorio temporal de la app sin tocar ni modificar el archivo original.
/// POR QUÉ EXISTE: Implementa `DocumentExporter` (DIP) y ofrece salida interoperable
///   para contabilidad, hojas de cálculo y automatizaciones.
final class LocalDocumentExporter implements DocumentExporter {
  const LocalDocumentExporter();

  @override
  Future<File> exportJson(
    StructuredDocumentData data, {
    required String baseName,
    ExpenseSplitSummary? splitSummary,
  }) async {
    final payload = <String, Object?>{
      ...data.toJson(),
      if (splitSummary != null) 'expense_split': splitSummary.toJson(),
    };
    const encoder = JsonEncoder.withIndent('  ');
    final file = await _targetFile(baseName, 'json');
    return file.writeAsString(encoder.convert(payload), encoding: utf8);
  }

  @override
  Future<File> exportCsv(
    StructuredDocumentData data, {
    required String baseName,
    ExpenseSplitSummary? splitSummary,
  }) async {
    final buf = StringBuffer('\uFEFF');
    buf.writeln('Seccion,Campo_o_Item,Cantidad,Precio_Unitario,Total,Detalle');
    buf.writeln(_row(['Meta', 'Tipo', '', '', '', data.classification.kind.label]));
    if (data.merchant != null) buf.writeln(_row(['Meta', 'Comercio', '', '', '', data.merchant!]));
    if (data.taxId != null) buf.writeln(_row(['Meta', 'ID Fiscal', '', '', '', data.taxId!]));
    if (data.date != null) buf.writeln(_row(['Meta', 'Fecha', '', '', '', data.date!]));
    if (data.currency != null) buf.writeln(_row(['Meta', 'Moneda', '', '', '', data.currency!]));

    for (final item in data.items) {
      buf.writeln(_row([
        'Item',
        item.name,
        item.quantity.toStringAsFixed(2),
        item.unitPrice.toStringAsFixed(2),
        item.totalPrice.toStringAsFixed(2),
        item.sourceLine ?? '',
      ]));
    }

    if (data.subtotal != null) buf.writeln(_row(['Total', 'Subtotal', '', '', data.subtotal!.toStringAsFixed(2), '']));
    if (data.tax != null) buf.writeln(_row(['Total', 'Impuesto', '', '', data.tax!.toStringAsFixed(2), '']));
    if (data.discount != null) buf.writeln(_row(['Total', 'Descuento', '', '', data.discount!.toStringAsFixed(2), '']));
    if (data.total != null) buf.writeln(_row(['Total', 'Total', '', '', data.total!.toStringAsFixed(2), '']));

    for (final kv in data.keyValues.entries) {
      buf.writeln(_row(['Campo', kv.key, '', '', '', kv.value]));
    }

    if (splitSummary != null) {
      for (final share in splitSummary.shares) {
        buf.writeln(_row([
          'Division',
          share.personName,
          '',
          share.itemsSubtotal.toStringAsFixed(2),
          share.totalDue.toStringAsFixed(2),
          share.assignedItemNames.join(' | '),
        ]));
      }
    }

    final file = await _targetFile(baseName, 'csv');
    return file.writeAsString(buf.toString(), encoding: utf8);
  }

  /// Exporta el documento real (y sus ítems si aplica) en formato Word `.docx`.
  Future<File> exportDocx(
    String text, {
    required String baseName,
    StructuredDocumentData? data,
  }) async {
    final bytes = const DocxDocumentBuilder().buildBytes(text, data: data);
    final file = await _targetFile(baseName, 'docx');
    return file.writeAsBytes(bytes, flush: true);
  }

  /// Exporta el texto organizado en formato editable `.txt` o `.md`.
  Future<File> exportPlainText(
    String text, {
    required String baseName,
    String ext = 'txt',
  }) async {
    final file = await _targetFile(baseName, ext);
    return file.writeAsString(text, encoding: utf8);
  }

  Future<File> _targetFile(String baseName, String ext) async {
    final dir = await getTemporaryDirectory();
    final safe = baseName
        .replaceAll(RegExp(r'\.[^.]+$'), '')
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    final stamp = DateTime.now().millisecondsSinceEpoch;
    return File('${dir.path}/${safe.isEmpty ? 'documento' : safe}_$stamp.$ext');
  }

  String _row(List<String> cells) =>
      cells.map((c) => '"${c.replaceAll('"', '""')}"').join(',');
}
