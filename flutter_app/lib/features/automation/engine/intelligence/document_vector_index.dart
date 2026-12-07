import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

/// Fragmento indexado en disco con metadatos de archivo y hash SHA-256.
final class IndexedDocumentChunk {
  final String fileName;
  final String path;
  final int chunkIndex;
  final String text;
  final String fileHash;

  const IndexedDocumentChunk({
    required this.fileName,
    required this.path,
    required this.chunkIndex,
    required this.text,
    required this.fileHash,
  });

  Map<String, dynamic> toJson() => {
    'fileName': fileName,
    'path': path,
    'chunkIndex': chunkIndex,
    'text': text,
    'fileHash': fileHash,
  };

  factory IndexedDocumentChunk.fromJson(Map<String, dynamic> m) =>
      IndexedDocumentChunk(
        fileName: m['fileName'] as String? ?? '',
        path: m['path'] as String? ?? '',
        chunkIndex: (m['chunkIndex'] as num?)?.toInt() ?? 1,
        text: m['text'] as String? ?? '',
        fileHash: m['fileHash'] as String? ?? '',
      );
}

/// Índice persistente incremental en JSON con ranking BM25 real (`k1=1.5, b=0.75`).
final class DocumentVectorIndex {
  DocumentVectorIndex({Directory? baseDir}) : _baseDir = baseDir;

  final Directory? _baseDir;
  final List<IndexedDocumentChunk> _chunks = [];
  bool _loaded = false;

  Future<File> _indexFile() async {
    final dir = _baseDir ?? await getApplicationDocumentsDirectory();
    return File('${dir.path}/nano_document_bm25_index.json');
  }

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final file = await _indexFile();
      if (!await file.exists()) return;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is List) {
        _chunks
          ..clear()
          ..addAll(decoded.whereType<Map<String, dynamic>>().map(IndexedDocumentChunk.fromJson));
      }
    } catch (_) {}
  }

  Future<void> save() async {
    try {
      final file = await _indexFile();
      await file.writeAsString(jsonEncode(_chunks.map((c) => c.toJson()).toList()));
    } catch (_) {}
  }

  /// Calcula SHA-256 del archivo; devuelve true si ya está indexado sin cambios.
  Future<({bool upToDate, String hash})> checkFile(String path) async {
    final bytes = await File(path).readAsBytes();
    final hash = sha256.convert(bytes).toString();
    final exists = _chunks.any((c) => c.path == path && c.fileHash == hash);
    return (upToDate: exists, hash: hash);
  }

  void upsertDocument({
    required String fileName,
    required String path,
    required String fileHash,
    required List<String> chunkTexts,
  }) {
    _chunks.removeWhere((c) => c.path == path);
    for (var i = 0; i < chunkTexts.length; i++) {
      _chunks.add(
        IndexedDocumentChunk(
          fileName: fileName,
          path: path,
          chunkIndex: i + 1,
          text: chunkTexts[i],
          fileHash: fileHash,
        ),
      );
    }
  }

  /// Elimina fragmentos huérfanos de archivos borrados o renombrados fuera del conjunto vigente.
  bool prunePaths(Set<String> validPaths) {
    final before = _chunks.length;
    _chunks.removeWhere((c) => !validPaths.contains(c.path));
    return _chunks.length != before;
  }

  /// Ranking BM25 sobre todos los fragmentos indexados (opcionalmente filtrado por rutas).
  List<({IndexedDocumentChunk chunk, double score})> searchBm25(
    String query, {
    Set<String>? allowedPaths,
    int topK = 6,
  }) {
    final qTokens = _tokens(query);
    if (qTokens.isEmpty) return const [];
    final pool = allowedPaths == null
        ? _chunks
        : _chunks.where((c) => allowedPaths.contains(c.path)).toList();
    if (pool.isEmpty) return const [];

    final docTokens = [for (final c in pool) _tokens(c.text)];
    final avgLen = docTokens.fold<int>(0, (s, t) => s + t.length) / pool.length;
    const k1 = 1.5;
    const b = 0.75;

    final df = <String, int>{};
    for (final qt in qTokens.toSet()) {
      df[qt] = docTokens.where((dt) => dt.contains(qt)).length;
    }

    final scored = <({IndexedDocumentChunk chunk, double score})>[];
    for (var i = 0; i < pool.length; i++) {
      final dt = docTokens[i];
      if (dt.isEmpty) continue;
      var score = 0.0;
      for (final qt in qTokens) {
        final tf = dt.where((t) => t == qt).length;
        if (tf == 0) continue;
        final nq = df[qt] ?? 0;
        final idf = math.log(1 + (pool.length - nq + 0.5) / (nq + 0.5));
        final denom = tf + k1 * (1 - b + b * (dt.length / (avgLen == 0 ? 1 : avgLen)));
        score += idf * ((tf * (k1 + 1)) / denom);
      }
      if (score > 0) scored.add((chunk: pool[i], score: score));
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.take(topK).toList();
  }

  static List<String> _tokens(String text) => text
      .toLowerCase()
      .split(RegExp(r'[^a-záéíóúñ0-9]+'))
      .where((w) => w.length >= 3)
      .toList();
}
