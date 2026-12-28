import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/reader/book_reader_models.dart';
import '../business/business_document_library.dart';
import '../business/business_document_paths.dart';

/// Persistencia local de configuración editorial, progreso, marcadores y notas por libro.
///
/// **QUÉ HACE:**
/// Guarda y recupera al instante la última página leída, total de páginas, marcadores,
/// subrayados/notas y preferencias visuales (tema claro/sepia/oscuro/AMOLED, tamaño, brillo).
///
/// **CÓMO FUNCIONA:**
/// Indexa cada libro mediante un hash SHA-256 acotado sobre su ruta canónica en `SharedPreferences`
/// y permite exportar todas las citas y notas como un cuaderno `.md` real en `BusinessDocumentLibrary`.
///
/// **POR QUÉ EXISTE:**
/// Preserva la posición exacta de lectura entre sesiones y orientaciones sin perder avances (< 130 líneas).
final class BookStudyStore {
  const BookStudyStore();

  static const _settingsKey = 'nano_book_reader_settings_v1';
  static const _recordPrefix = 'nano_book_study_v1_';

  static String keyForPath(String path) =>
      sha256.convert(utf8.encode(path)).toString().substring(0, 20);

  Future<BookReadingSettings> loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_settingsKey);
      if (raw == null || raw.isEmpty) return const BookReadingSettings();
      return BookReadingSettings.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } on Object {
      return const BookReadingSettings();
    }
  }

  Future<void> saveSettings(BookReadingSettings settings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
    } catch (_) {}
  }

  Future<BookStudyRecord> loadBook(String path) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_recordPrefix${keyForPath(path)}');
      if (raw == null || raw.isEmpty) return const BookStudyRecord();
      return BookStudyRecord.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } on Object {
      return const BookStudyRecord();
    }
  }

  Future<void> saveBook(String path, BookStudyRecord record) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_recordPrefix${keyForPath(path)}',
        jsonEncode(record.copyWith(updatedAtIso: DateTime.now().toIso8601String()).toJson()),
      );
    } catch (_) {}
  }

  /// Exporta marcadores, citas subrayadas y notas personales a un `.md` real en Biblioteca.
  Future<String> exportNotesToLibrary({
    required String bookTitle,
    required BookStudyRecord record,
    String business = 'General',
    String category = 'Documentos',
  }) async {
    final buf = StringBuffer()
      ..writeln('# Apuntes de lectura: $bookTitle')
      ..writeln()
      ..writeln('- Progreso registrado: página ${record.lastPage} de ${record.totalPages} '
          '(${(record.progressRatio * 100).round()}%)')
      ..writeln('- Exportado: ${DateTime.now().toLocal()}');

    if (record.bookmarks.isNotEmpty) {
      final sorted = [...record.bookmarks]..sort();
      buf
        ..writeln()
        ..writeln('## Marcadores')
        ..writeln('- Páginas marcadas: ${sorted.join(', ')}');
    }

    if (record.annotations.isNotEmpty) {
      buf
        ..writeln()
        ..writeln('## Subrayados y Notas');
      for (final a in record.annotations) {
        buf.writeln('\n### Página ${a.page}');
        if (a.quote.trim().isNotEmpty) buf.writeln('> ${a.quote.trim()}');
        if (a.note.trim().isNotEmpty) buf.writeln('\n**Nota:** ${a.note.trim()}');
      }
    }

    const library = BusinessDocumentLibrary();
    final safeBase = bookTitle.replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_');
    final fileName = 'notas_${safeBase.isEmpty ? 'libro' : safeBase}_${DateTime.now().millisecondsSinceEpoch}.md';
    final resolvedBiz = await library.resolveStorageBusiness(business);
    final dir = await library.folder(resolvedBiz, category);
    final targetPath = await checkedBusinessChild(dir, fileName);
    await File(targetPath).writeAsString(buf.toString(), encoding: utf8, flush: true);
    return targetPath;
  }
}
