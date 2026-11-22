// QUÉ: decodifica la primera hoja XLSX a una DataTable conservando celdas vacías.
// CÓMO: lee OpenXML, shared strings y referencias A1 con límites anti zip-bomb.
// POR QUÉ: Excel es una fuente tabular; su adaptador pertenece a Data Studio.

import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:xml/xml.dart';
import '../domain/data_models.dart';
import 'tabular_values.dart';

abstract final class ExcelDataDecoder {
  static const maxCompressedBytes = 20 * 1024 * 1024;
  static const maxExpandedBytes = 100 * 1024 * 1024;

  static DataTable decodeXlsx({
    required Uint8List bytes,
    required String tableName,
  }) {
    if (bytes.length > maxCompressedBytes) {
      throw const FormatException('El XLSX supera el límite seguro de 20 MB.');
    }
    final archive = ZipDecoder().decodeBytes(bytes);
    final expanded = archive.fold<int>(0, (total, file) => total + file.size);
    if (expanded > maxExpandedBytes) {
      throw const FormatException(
        'El XLSX expandido supera el límite seguro de 100 MB.',
      );
    }
    final strings = _sharedStrings(archive);
    final sheet = _firstWorksheet(archive);
    if (sheet == null) {
      return DataTable(name: tableName, columns: const [], rows: const []);
    }

    final document = XmlDocument.parse(utf8.decode(sheet.content as List<int>));
    final grid = <List<Object?>>[];
    var width = 0;
    for (final row in document.findAllElements('row')) {
      final values = <Object?>[];
      var fallbackColumn = 0;
      for (final cell in row.findElements('c')) {
        final reference = cell.getAttribute('r');
        final column = reference == null
            ? fallbackColumn
            : _columnIndex(reference);
        if (column < 0 || column >= 16384) {
          throw const FormatException(
            'La hoja contiene una referencia de columna inválida.',
          );
        }
        if (column + 1 > width) width = column + 1;
        if (width * (grid.length + 1) > 2000000) {
          throw const FormatException(
            'La hoja es demasiado grande. Divide el archivo en tablas más pequeñas.',
          );
        }
        while (values.length <= column) {
          values.add(null);
        }
        values[column] = _cellValue(cell, strings);
        fallbackColumn = column + 1;
      }
      grid.add(values);
    }
    final firstDataRow = grid.indexWhere(
      (row) => row.any((value) => value != null && value != ''),
    );
    if (firstDataRow < 0) {
      return DataTable(name: tableName, columns: const [], rows: const []);
    }

    final content = grid.skip(firstDataRow);
    final header = content.first;
    final columns = TabularValues.headers(
      List<String>.generate(
        width,
        (index) =>
            index < header.length ? (header[index]?.toString() ?? '') : '',
      ),
    );
    final rows = <List<dynamic>>[
      for (final line in content.skip(1))
        [
          for (var index = 0; index < width; index++)
            index < line.length ? line[index] : null,
        ],
    ];
    return DataTable(
      name: tableName,
      columns: columns,
      rows: rows,
      columnTypes: TabularValues.types(columns, rows),
    );
  }

  /// Sigue el orden del libro, que puede diferir del orden físico del ZIP.
  static ArchiveFile? _firstWorksheet(Archive archive) {
    final workbook = archive.findFile('xl/workbook.xml');
    final links = archive.findFile('xl/_rels/workbook.xml.rels');
    if (workbook == null || links == null) {
      return archive.files
          .where(
            (file) =>
                file.name.startsWith('xl/worksheets/sheet') &&
                file.name.endsWith('.xml'),
          )
          .firstOrNull;
    }
    XmlDocument parse(ArchiveFile file) =>
        XmlDocument.parse(utf8.decode(file.content as List<int>));
    final targets = {
      for (final link in parse(links).findAllElements('Relationship'))
        if (link.getAttribute('Type')?.endsWith('/worksheet') == true &&
            link.getAttribute('TargetMode') != 'External')
          link.getAttribute('Id'): link.getAttribute('Target'),
    };
    for (final sheet in parse(workbook).findAllElements('sheet')) {
      final target =
          targets[sheet.getAttribute(
                'id',
                namespace:
                    'http://schemas.openxmlformats.org/officeDocument/2006/relationships',
              ) ??
              sheet.attributes
                  .where((attribute) => attribute.name.local == 'id')
                  .firstOrNull
                  ?.value];
      if (target == null) continue;
      final uri = Uri.parse('/xl/workbook.xml').resolve(target);
      if (uri.hasScheme || uri.hasAuthority || uri.pathSegments.isEmpty) {
        continue;
      }
      final file = archive.findFile(uri.pathSegments.join('/'));
      if (file != null) return file;
    }
    return null;
  }

  /// Respeta el tipo declarado para no convertir texto o identificadores.
  static Object? _cellValue(XmlElement cell, List<String> strings) {
    final raw = cell.findElements('v').firstOrNull?.innerText;
    final type = cell.getAttribute('t');
    if (type == 'inlineStr') {
      return cell
          .findAllElements('t')
          .map((element) => element.innerText)
          .join();
    }
    if (raw == null) return null;
    return switch (type) {
      's' => _sharedValue(raw, strings),
      'b' => raw.trim() == '1',
      null || 'n' => TabularValues.parse(raw.trim()),
      _ => raw,
    };
  }

  static String? _sharedValue(String value, List<String> strings) {
    final index = int.tryParse(value);
    return index != null && index >= 0 && index < strings.length
        ? strings[index]
        : null;
  }

  static List<String> _sharedStrings(Archive archive) {
    final matches = archive.where(
      (file) => file.name == 'xl/sharedStrings.xml',
    );
    if (matches.isEmpty) return const [];
    final document = XmlDocument.parse(
      utf8.decode(matches.first.content as List<int>),
    );
    return [
      for (final item in document.findAllElements('si'))
        item.findAllElements('t').map((node) => node.innerText).join(),
    ];
  }

  static int _columnIndex(String reference) {
    final letters = RegExp(
      r'^[A-Za-z]{1,3}(?=[1-9][0-9]*$)',
    ).stringMatch(reference)?.toUpperCase();
    if (letters == null) return -1;
    var result = 0;
    for (final code in letters.codeUnits) {
      result = result * 26 + code - 64;
    }
    return result - 1;
  }
}
