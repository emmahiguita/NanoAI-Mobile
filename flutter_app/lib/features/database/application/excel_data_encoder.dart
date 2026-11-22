import 'dart:convert';

import 'package:archive/archive.dart';

import '../domain/data_models.dart';

/// Empaqueta una hoja de datos como Excel Open XML con valores tipados.
abstract final class ExcelDataEncoder {
  static const _spreadsheet =
      'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  static const _relationships =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  static const _packageRelationships =
      'http://schemas.openxmlformats.org/package/2006/relationships';
  static const mimeType =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

  /// Exporta todas las filas recibidas con cabecera fija y filtros de Excel.
  static List<int> encode(DataTable table) {
    if (table.columnCount == 0 ||
        table.columnCount > 16384 ||
        table.rowCount >= 1048576) {
      throw const FormatException(
        'La tabla supera las dimensiones admitidas por una hoja Excel.',
      );
    }
    final archive = Archive();
    void add(String path, String value) {
      final bytes = utf8.encode('<?xml version="1.0" encoding="UTF-8"?>$value');
      archive.addFile(ArchiveFile(path, bytes.length, bytes));
    }

    add(
      '[Content_Types].xml',
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
          '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
          '<Default Extension="xml" ContentType="application/xml"/>'
          '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
          '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
          '</Types>',
    );
    add('_rels/.rels', _relationship('officeDocument', 'xl/workbook.xml'));
    add(
      'xl/_rels/workbook.xml.rels',
      _relationship('worksheet', 'worksheets/sheet1.xml'),
    );
    add(
      'xl/workbook.xml',
      '<workbook xmlns="$_spreadsheet" xmlns:r="$_relationships">'
          '<bookViews><workbookView/></bookViews>'
          '<sheets><sheet name="Datos" sheetId="1" r:id="rId1"/></sheets></workbook>',
    );
    add('xl/worksheets/sheet1.xml', _worksheet(table));
    return ZipEncoder().encode(archive)!;
  }

  /// Define el enlace entre las partes estándar del libro.
  static String _relationship(String type, String target) =>
      '<Relationships xmlns="$_packageRelationships">'
      '<Relationship Id="rId1" Type="$_relationships/$type" Target="$target"/>'
      '</Relationships>';

  /// Construye la cuadrícula y conserva las referencias de las celdas vacías.
  static String _worksheet(DataTable table) {
    final columns = List.generate(table.columnCount, _columnLabel);
    final xml = StringBuffer(
      '<worksheet xmlns="$_spreadsheet"><sheetViews><sheetView workbookViewId="0">'
      '<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>'
      '</sheetView></sheetViews><sheetData>',
    );
    void writeRow(int number, List<dynamic> values) {
      xml.write('<row r="$number">');
      for (
        var column = 0;
        column < values.length && column < columns.length;
        column++
      ) {
        xml.write(_cell('${columns[column]}$number', values[column]));
      }
      xml.write('</row>');
    }

    writeRow(1, table.columns);
    for (final (index, row) in table.rows.indexed) {
      writeRow(index + 2, row);
    }
    xml.write(
      '</sheetData><autoFilter ref="A1:${columns.last}${table.rowCount + 1}"/></worksheet>',
    );
    return xml.toString();
  }

  /// Almacena texto literal, incluso si empieza por un operador de fórmula.
  static String _cell(String reference, Object? value) {
    if (value == null) return '';
    if (value is bool) {
      return '<c r="$reference" t="b"><v>${value ? 1 : 0}</v></c>';
    }
    if (value is num &&
        value.isFinite &&
        (value is! int || value.abs() < 1000000000000000)) {
      return '<c r="$reference"><v>$value</v></c>';
    }
    final raw = value.toString();
    if (raw.length > 32767) {
      throw const FormatException(
        'Una celda excede el límite de 32.767 caracteres de Excel.',
      );
    }
    final valid = String.fromCharCodes(
      raw.runes.where(
        (code) =>
            code == 9 ||
            code == 10 ||
            code == 13 ||
            code >= 32 && code <= 0xd7ff ||
            code >= 0xe000 && code <= 0xfffd ||
            code >= 0x10000,
      ),
    );
    if (valid != raw) {
      throw const FormatException(
        'Una celda contiene caracteres incompatibles con Excel.',
      );
    }
    final escaped = const HtmlEscape(
      HtmlEscapeMode.element,
    ).convert(valid).replaceAll('\r', '&#13;');
    return '<c r="$reference" t="inlineStr"><is><t xml:space="preserve">$escaped</t></is></c>';
  }

  /// Convierte el índice interno en una referencia Excel A, B, ..., AA.
  static String _columnLabel(int index) {
    var label = '';
    for (var value = index + 1; value > 0; value = (value - 1) ~/ 26) {
      label = String.fromCharCode(65 + (value - 1) % 26) + label;
    }
    return label;
  }
}
