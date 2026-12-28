/// Implementación de la fuente de datos remota para HuggingFace Hub (SRP & DIP).
library;

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'i_model_metadata_datasource.dart';

/// Resultado liviano de búsqueda en vivo de repositorios compatibles en Hugging Face.
class HuggingFaceRepoSummary {
  const HuggingFaceRepoSummary({
    required this.repoId,
    required this.downloads,
    required this.likes,
    required this.isLiteRt,
  });

  final String repoId;
  final int downloads;
  final int likes;
  final bool isLiteRt;
}

class HuggingFaceRemoteDataSource implements IModelRemoteMetadataDataSource {
  final http.Client _client;
  static const Duration _defaultTimeout = Duration(seconds: 6);

  HuggingFaceRemoteDataSource({http.Client? client})
    : _client = client ?? http.Client();

  @override
  Future<RemoteModelMetadataDto?> fetchModelMetadata(String repoId) async {
    try {
      final uri = Uri.https('huggingface.co', '/api/models/$repoId');
      final response = await _client.get(uri).timeout(_defaultTimeout);

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return RemoteModelMetadataDto.fromJson(json);
      }
    } catch (e) {
      if (kDebugMode) {
        print('HuggingFaceRemoteDataSource error para $repoId: $e');
      }
    }
    return null;
  }

  /// Busca repositorios públicos `.gguf` o `litert-community` ordenados por descargas.
  /// Permite descubrir modelos recién subidos desde la misma app sin listas paralelas.
  Future<List<HuggingFaceRepoSummary>> searchRepositories({
    String query = '',
    bool liteRtOnly = false,
    int limit = 20,
  }) async {
    try {
      final clean = query.trim();
      final params = <String, String>{
        'sort': 'downloads',
        'direction': '-1',
        'limit': '$limit',
        if (liteRtOnly) 'author': 'litert-community' else 'filter': 'gguf',
        if (clean.isNotEmpty) 'search': clean,
      };
      final uri = Uri.https('huggingface.co', '/api/models', params);
      final response = await _client.get(uri).timeout(_defaultTimeout);
      if (response.statusCode != 200) return const [];
      final raw = jsonDecode(response.body);
      if (raw is! List) return const [];
      final results = <HuggingFaceRepoSummary>[];
      for (final item in raw) {
        if (item is! Map) continue;
        final id = '${item['id'] ?? ''}'.trim();
        if (id.isEmpty || item['gated'] == true || item['private'] == true) {
          continue;
        }
        results.add(
          HuggingFaceRepoSummary(
            repoId: id,
            downloads: (item['downloads'] as num?)?.toInt() ?? 0,
            likes: (item['likes'] as num?)?.toInt() ?? 0,
            isLiteRt: liteRtOnly || id.startsWith('litert-community/'),
          ),
        );
      }
      return results;
    } catch (e) {
      debugPrint('[hf_search] error: $e');
      return const [];
    }
  }
}
