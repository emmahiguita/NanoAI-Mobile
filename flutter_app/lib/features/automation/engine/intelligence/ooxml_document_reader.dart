import 'dart:io';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// Lector nativo OOXML (`.docx`, `.xlsx`, `.pptx`) usando `archive` + `xml`
/// sin dependencias nativas externas ni riesgo de compilación.
final class OoxmlDocumentReader {
  const OoxmlDocumentReader();

  static const supportedExtensions = {'.docx', '.xlsx', '.pptx'};

  static bool isOoxmlPath(String path) {
    final lower = path.toLowerCase();
    return supportedExtensions.any(lower.endsWith);
  }

  /// Extrae texto estructurado de `.docx`, `.xlsx` o `.pptx`.
  Future<String> extractText(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      throw FileSystemException('Archivo OOXML no encontrado', path);
    }
    final bytes = await file.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes, verify: false);
    final lower = path.toLowerCase();

    if (lower.endsWith('.docx')) return _extractDocx(archive);
    if (lower.endsWith('.xlsx')) return _extractXlsx(archive);
    if (lower.endsWith('.pptx')) return _extractPptx(archive);
    return '';
  }

  String _extractDocx(Archive archive) {
    final docFile = _findEntry(archive, 'word/document.xml');
    if (docFile == null) return '';
    final doc = XmlDocument.parse(String.fromCharCodes(docFile.content as List<int>));
    final paragraphs = <String>[];
    for (final p in doc.findAllElements('w:p')) {
      final text = p.findAllElements('w:t').map((e) => e.innerText).join();
      final clean = text.trim();
      if (clean.isNotEmpty) paragraphs.add(clean);
    }
    return paragraphs.join('\n');
  }

  String _extractXlsx(Archive archive) {
    final shared = _readSharedStrings(archive);
    final sheets = archive.files
        .where((f) => f.isFile && f.name.startsWith('xl/worksheets/sheet') && f.name.endsWith('.xml'))
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));

    final out = StringBuffer();
    for (final sheet in sheets) {
      final doc = XmlDocument.parse(String.fromCharCodes(sheet.content as List<int>));
      final rows = <String>[];
      for (final row in doc.findAllElements('row')) {
        final cells = <String>[];
        for (final cell in row.findAllElements('c')) {
          final type = cell.getAttribute('t');
          final rawVal = cell.findElements('v').firstOrNull?.innerText ??
              cell.findAllElements('t').map((e) => e.innerText).join();
          if (type == 's') {
            final idx = int.tryParse(rawVal);
            cells.add(idx != null && idx < shared.length ? shared[idx] : rawVal);
          } else {
            cells.add(rawVal);
          }
        }
        if (cells.any((c) => c.trim().isNotEmpty)) {
          rows.add(cells.join(','));
        }
      }
      if (rows.isNotEmpty) {
        if (sheets.length > 1) out.writeln('--- ${sheet.name} ---');
        out.writeln(rows.join('\n'));
      }
    }
    return out.toString().trim();
  }

  String _extractPptx(Archive archive) {
    final slides = archive.files
        .where((f) => f.isFile && f.name.startsWith('ppt/slides/slide') && f.name.endsWith('.xml'))
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));

    final out = StringBuffer();
    for (var i = 0; i < slides.length; i++) {
      final doc = XmlDocument.parse(String.fromCharCodes(slides[i].content as List<int>));
      final texts = doc
          .findAllElements('a:t')
          .map((e) => e.innerText.trim())
          .where((t) => t.isNotEmpty)
          .toList();
      if (texts.isNotEmpty) {
        out.writeln('Diapositiva ${i + 1}: ${texts.join(' ')}');
      }
    }
    return out.toString().trim();
  }

  List<String> _readSharedStrings(Archive archive) {
    final entry = _findEntry(archive, 'xl/sharedStrings.xml');
    if (entry == null) return const [];
    final doc = XmlDocument.parse(String.fromCharCodes(entry.content as List<int>));
    return doc
        .findAllElements('si')
        .map((si) => si.findAllElements('t').map((t) => t.innerText).join())
        .toList();
  }

  ArchiveFile? _findEntry(Archive archive, String name) {
    for (final f in archive.files) {
      if (f.isFile && f.name == name) return f;
    }
    return null;
  }
}
