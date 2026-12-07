// document_library_rag.dart
//
// QUÉ HACE:
// Indexa de forma incremental y consulta con BM25 los documentos textuales de la Biblioteca.
//
// CÓMO FUNCIONA:
// - Omite binarios multimedia (imágenes/videos) y archivos > 25 MB para prevenir OOM al calcular SHA-256.
// - Depura del índice persistente las rutas borradas o renombradas cuando consulta toda la biblioteca.
//
// POR QUÉ:
// Protege RAM y almacenamiento persistente manteniendo recuperación real multi-documento (< 120 líneas).

import 'package:flutter/foundation.dart';
import '../business/business_document_library.dart';
import 'document_intelligence_engine.dart';
import 'document_rag_search.dart';
import 'document_vector_index.dart';

/// Coincidencia multi-documento recuperada desde [BusinessDocumentLibrary].
final class LibraryChunkHit {
  final String fileName;
  final String path;
  final DocumentChunkMatch match;

  const LibraryChunkHit({
    required this.fileName,
    required this.path,
    required this.match,
  });
}

/// Buscador RAG multi-documento sobre toda la biblioteca local con índice
/// BM25 incremental persistente en disco (`DocumentVectorIndex`).
final class DocumentLibraryRag {
  static const int _maxIndexableBytes = 25 * 1024 * 1024;

  DocumentLibraryRag({
    BusinessDocumentLibrary? library,
    DocumentIntelligenceEngine? engine,
    DocumentVectorIndex? index,
  }) : _library = library ?? const BusinessDocumentLibrary(),
       _engine = engine ?? DocumentIntelligenceEngine(),
       _index = index ?? DocumentVectorIndex();

  final BusinessDocumentLibrary _library;
  final DocumentIntelligenceEngine _engine;
  final DocumentVectorIndex _index;

  /// Indexa incrementalmente los archivos modificados y busca [query] con BM25.
  Future<List<LibraryChunkHit>> queryLibrary({
    required String query,
    String business = 'General',
    String category = BusinessDocumentLibrary.allCategory,
    int maxDocuments = 40,
    int topK = 6,
  }) async {
    await _index.load();
    final resolvedBusiness = await _library.resolveStorageBusiness(business);
    final allDocs = await _library.list(resolvedBusiness, category);
    final docs = allDocs.take(maxDocuments).toList();
    final allowedPaths = <String>{};
    var dirty = false;

    for (final doc in docs) {
      if (doc.isVideo || doc.isImage || doc.sizeBytes <= 0 || doc.sizeBytes > _maxIndexableBytes) {
        continue;
      }
      allowedPaths.add(doc.file.path);
      try {
        final check = await _index.checkFile(doc.file.path);
        if (check.upToDate) continue;
        final report = await _engine.analyzeFile(doc.file.path);
        final chunks = _splitChunks(report.rawText);
        if (chunks.isNotEmpty) {
          _index.upsertDocument(
            fileName: doc.name,
            path: doc.file.path,
            fileHash: check.hash,
            chunkTexts: chunks,
          );
          dirty = true;
        }
      } on Object catch (error) {
        debugPrint('DocumentLibraryRag: error indexando ${doc.name}: $error');
      }
    }

    if (category == BusinessDocumentLibrary.allCategory && allDocs.length <= maxDocuments) {
      if (_index.prunePaths(allDocs.map((d) => d.file.path).toSet())) {
        dirty = true;
      }
    }
    if (dirty) await _index.save();
    final results = _index.searchBm25(query, allowedPaths: allowedPaths, topK: topK);
    return [
      for (final r in results)
        LibraryChunkHit(
          fileName: r.chunk.fileName,
          path: r.chunk.path,
          match: DocumentChunkMatch(
            chunkIndex: r.chunk.chunkIndex,
            excerpt: r.chunk.text,
            score: r.score,
          ),
        ),
    ];
  }

  static List<String> _splitChunks(String text, {int size = 600}) {
    final clean = text.trim();
    if (clean.isEmpty) return const [];
    final out = <String>[];
    for (var i = 0; i < clean.length; i += size) {
      final end = (i + size < clean.length) ? i + size : clean.length;
      out.add(clean.substring(i, end).trim());
    }
    return out;
  }
}
