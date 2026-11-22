import 'nano_context_hub.dart';

/// Codec JSON para persistir y restaurar entidades de [NanoContextHub].
///
/// Separa la serialización del almacenamiento en disco para mantener
/// [FileNanoContextRepository] por debajo de 200 líneas y facilitar pruebas.
class NanoContextCodec {
  const NanoContextCodec._();

  /// Convierte un [NanoContextRecord] en mapa JSON serializable.
  static Map<String, Object?> recordToJson(NanoContextRecord r) => {
    'id': r.id,
    'text': r.text,
    'createdAt': r.createdAt.toUtc().toIso8601String(),
    if (r.projectId != null) 'projectId': r.projectId,
    if (r.role != null) 'role': r.role,
    if (r.metadata.isNotEmpty) 'metadata': r.metadata,
    'provenance': {
      'provider': r.provenance.provider,
      'sourceId': r.provenance.sourceId,
      'sourceKind': r.provenance.sourceKind.name,
      'capturedAt': r.provenance.capturedAt.toUtc().toIso8601String(),
      'authority': r.provenance.authority.name,
      if (r.provenance.conversationId != null)
        'conversationId': r.provenance.conversationId,
      if (r.provenance.originalUri != null)
        'originalUri': r.provenance.originalUri,
      if (r.provenance.contentHash != null)
        'contentHash': r.provenance.contentHash,
      if (r.provenance.metadata.isNotEmpty) 'metadata': r.provenance.metadata,
    },
    if (r.codeArtifacts.isNotEmpty)
      'codeArtifacts': r.codeArtifacts
          .map(
            (a) => {
              'content': a.content,
              if (a.language != null) 'language': a.language,
              if (a.probableFileName != null)
                'probableFileName': a.probableFileName,
              if (a.contentHash != null) 'contentHash': a.contentHash,
              if (a.metadata.isNotEmpty) 'metadata': a.metadata,
            },
          )
          .toList(growable: false),
  };

  /// Reconstruye un [NanoContextRecord] desde un mapa JSON; retorna `null` si es inválido.
  static NanoContextRecord? recordFromJson(Map<String, dynamic> raw) {
    final id = raw['id'] as String?;
    final text = raw['text'] as String?;
    final provRaw = raw['provenance'];
    if (id == null || id.isEmpty || text == null || provRaw is! Map) {
      return null;
    }
    final provider = provRaw['provider'] as String?;
    final sourceId = provRaw['sourceId'] as String?;
    if (provider == null ||
        provider.isEmpty ||
        sourceId == null ||
        sourceId.isEmpty) {
      return null;
    }

    final artifacts = <NanoCodeArtifact>[];
    final rawArtifacts = raw['codeArtifacts'];
    if (rawArtifacts is List) {
      for (final item in rawArtifacts) {
        if (item is Map && item['content'] is String) {
          artifacts.add(
            NanoCodeArtifact(
              content: item['content'] as String,
              language: item['language'] as String?,
              probableFileName: item['probableFileName'] as String?,
              contentHash: item['contentHash'] as String?,
              metadata: _stringMap(item['metadata']),
            ),
          );
        }
      }
    }

    return NanoContextRecord(
      id: id,
      text: text,
      createdAt: _parseDate(raw['createdAt']),
      projectId: raw['projectId'] as String?,
      role: raw['role'] as String?,
      metadata: _stringMap(raw['metadata']),
      codeArtifacts: List.unmodifiable(artifacts),
      provenance: NanoContextProvenance(
        provider: provider,
        sourceId: sourceId,
        sourceKind: _enumByName(
          NanoContextSourceKind.values,
          provRaw['sourceKind'] as String?,
          NanoContextSourceKind.memory,
        ),
        capturedAt: _parseDate(provRaw['capturedAt']),
        authority: _enumByName(
          NanoContextAuthority.values,
          provRaw['authority'] as String?,
          NanoContextAuthority.historical,
        ),
        conversationId: provRaw['conversationId'] as String?,
        originalUri: provRaw['originalUri'] as String?,
        contentHash: provRaw['contentHash'] as String?,
        metadata: _stringMap(provRaw['metadata']),
      ),
    );
  }

  /// Convierte una [NanoContextSelection] en mapa JSON.
  static Map<String, Object?> selectionToJson(NanoContextSelection s) => {
    'scopeId': s.scopeId,
    'recordIds': s.recordIds,
    'updatedAt': s.updatedAt.toUtc().toIso8601String(),
  };

  /// Reconstruye una [NanoContextSelection] desde JSON.
  static NanoContextSelection? selectionFromJson(Map<String, dynamic> raw) {
    final scopeId = raw['scopeId'] as String?;
    final idsRaw = raw['recordIds'];
    if (scopeId == null || scopeId.isEmpty || idsRaw is! List) return null;
    return NanoContextSelection(
      scopeId: scopeId,
      recordIds: List.unmodifiable(idsRaw.whereType<String>()),
      updatedAt: _parseDate(raw['updatedAt']),
    );
  }

  static DateTime _parseDate(Object? raw) => raw is String
      ? (DateTime.tryParse(raw)?.toUtc() ??
            DateTime.fromMillisecondsSinceEpoch(0, isUtc: true))
      : DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

  static T _enumByName<T extends Enum>(
    List<T> values,
    String? name,
    T fallback,
  ) {
    if (name == null) return fallback;
    for (final v in values) {
      if (v.name == name) return v;
    }
    return fallback;
  }

  static Map<String, Object?> _stringMap(Object? raw) => raw is Map
      ? Map<String, Object?>.unmodifiable(
          raw.map((k, v) => MapEntry(k.toString(), v)),
        )
      : const {};
}
