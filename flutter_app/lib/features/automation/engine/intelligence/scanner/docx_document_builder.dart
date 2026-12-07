import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import 'document_scanner_contracts.dart';

/// QUÉ HACE: Construye archivos `.docx` (OOXML estándar) reales y editables
///   a partir del texto escaneado/editado y, si existen, ítems tabulares.
/// CÓMO FUNCIONA: Genera `[Content_Types].xml`, `_rels/.rels` y `word/document.xml`
///   con `XmlBuilder` (escape seguro de caracteres) y empaqueta en ZIP con `ZipEncoder`.
/// POR QUÉ EXISTE: Permite exportar documentos escaneados a formato Word editable
///   reutilizando `archive` y `xml` ya presentes en el proyecto.
final class DocxDocumentBuilder {
  const DocxDocumentBuilder();

  static const _wNs =
      'http://schemas.openxmlformats.org/wordprocessingml/2006/main';

  /// Genera los bytes binarios de un archivo `.docx` válido.
  Uint8List buildBytes(String text, {StructuredDocumentData? data}) {
    final archive = Archive()
      ..addFile(_utf8File('[Content_Types].xml', _contentTypesXml))
      ..addFile(_utf8File('_rels/.rels', _relsXml))
      ..addFile(
        _utf8File('word/document.xml', _buildDocumentXml(text, data: data)),
      );
    final encoded = ZipEncoder().encode(archive);
    return Uint8List.fromList(encoded);
  }

  ArchiveFile _utf8File(String name, String content) {
    final bytes = utf8.encode(content);
    return ArchiveFile(name, bytes.length, bytes);
  }

  String _buildDocumentXml(String text, {StructuredDocumentData? data}) {
    final builder = XmlBuilder();
    builder.processing(
      'xml',
      'version="1.0" encoding="UTF-8" standalone="yes"',
    );
    builder.element(
      'w:document',
      attributes: {'xmlns:w': _wNs},
      nest: () {
        builder.element(
          'w:body',
          nest: () {
            final lines = text.replaceAll('\r\n', '\n').split('\n');
            if (lines.isEmpty ||
                (lines.length == 1 && lines.first.trim().isEmpty)) {
              _addParagraph(builder, '');
            } else {
              for (final line in lines) {
                _addParagraph(builder, line);
              }
            }
            if (data != null && data.items.isNotEmpty) {
              _addParagraph(builder, '');
              _addParagraph(builder, '--- Detalle de ítems ---', bold: true);
              for (final item in data.items) {
                final row =
                    '${item.name}  |  Cant: ${item.quantity.toStringAsFixed(1)}  |  Unit: ${item.unitPrice.toStringAsFixed(2)}  |  Total: ${item.totalPrice.toStringAsFixed(2)}';
                _addParagraph(builder, row);
              }
            }
            builder.element('w:sectPr');
          },
        );
      },
    );
    return builder.buildDocument().toXmlString();
  }

  void _addParagraph(XmlBuilder builder, String text, {bool bold = false}) {
    builder.element(
      'w:p',
      nest: () {
        builder.element(
          'w:r',
          nest: () {
            if (bold) {
              builder.element('w:rPr', nest: () => builder.element('w:b'));
            }
            builder.element(
              'w:t',
              attributes: {'xml:space': 'preserve'},
              nest: () => builder.text(text),
            );
          },
        );
      },
    );
  }

  static const _contentTypesXml =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-packageprocessingml.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/word/document.xml" '
      'ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
      '</Types>';

  static const _relsXml =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" '
      'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" '
      'Target="word/document.xml"/>'
      '</Relationships>';
}
