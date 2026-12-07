import 'package:flutter/foundation.dart';

/// Proyecto local registrado por Nano Desktop.
///
/// **QUÉ HACE:** Modela la raíz de un proyecto, su stack detectado y el resumen
/// del último indexado. Es la unidad sobre la que operan las tools `nano.project.*`.
/// **CÓMO FUNCIONA:** Es inmutable y se serializa a JSON para persistir en
/// `SharedPreferences`; no guarda credenciales ni contenido de archivos.
/// **POR QUÉ:** Da identidad estable y confinamiento de rutas al agente.
@immutable
class NanoProject {
  const NanoProject({
    required this.id,
    required this.name,
    required this.rootPath,
    required this.stack,
    required this.createdAt,
    required this.lastOpenedAt,
    this.fileCount = 0,
    this.totalBytes = 0,
    this.keyFiles = const [],
    this.gitRemote,
    this.lastAuditAt,
    this.lastAuditScore,
  });

  /// Identificador estable derivado de la ruta canónica.
  final String id;

  /// Nombre visible (por defecto, el nombre de la carpeta raíz).
  final String name;

  /// Ruta absoluta y canónica del proyecto.
  final String rootPath;

  /// Stack principal detectado (`flutter`, `node`, `rust`, `python`, `mixed`...).
  final String stack;

  final DateTime createdAt;
  final DateTime lastOpenedAt;
  final int fileCount;
  final int totalBytes;
  final List<String> keyFiles;

  /// Remoto Git configurado, si existe.
  final String? gitRemote;

  /// Última auditoría determinista ejecutada.
  final DateTime? lastAuditAt;
  final int? lastAuditScore;

  /// Devuelve una copia con los campos indicados reemplazados.
  NanoProject copyWith({
    String? name,
    String? stack,
    DateTime? lastOpenedAt,
    int? fileCount,
    int? totalBytes,
    List<String>? keyFiles,
    String? gitRemote,
    DateTime? lastAuditAt,
    int? lastAuditScore,
  }) {
    return NanoProject(
      id: id,
      name: name ?? this.name,
      rootPath: rootPath,
      stack: stack ?? this.stack,
      createdAt: createdAt,
      lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
      fileCount: fileCount ?? this.fileCount,
      totalBytes: totalBytes ?? this.totalBytes,
      keyFiles: keyFiles ?? this.keyFiles,
      gitRemote: gitRemote ?? this.gitRemote,
      lastAuditAt: lastAuditAt ?? this.lastAuditAt,
      lastAuditScore: lastAuditScore ?? this.lastAuditScore,
    );
  }

  /// Serializa el proyecto para persistencia local.
  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'rootPath': rootPath,
    'stack': stack,
    'createdAt': createdAt.toIso8601String(),
    'lastOpenedAt': lastOpenedAt.toIso8601String(),
    'fileCount': fileCount,
    'totalBytes': totalBytes,
    'keyFiles': keyFiles,
    'gitRemote': gitRemote,
    'lastAuditAt': lastAuditAt?.toIso8601String(),
    'lastAuditScore': lastAuditScore,
  };

  /// Reconstruye un proyecto desde JSON, tolerando campos ausentes o inválidos.
  factory NanoProject.fromJson(Map<String, dynamic> raw) {
    final root = (raw['rootPath'] as String?)?.trim() ?? '';
    final fallbackName = root.split(RegExp(r'[\\/]')).last;
    return NanoProject(
      id: (raw['id'] as String?)?.trim().isNotEmpty == true
          ? raw['id'] as String
          : root,
      name: (raw['name'] as String?)?.trim().isNotEmpty == true
          ? raw['name'] as String
          : fallbackName,
      rootPath: root,
      stack: (raw['stack'] as String?)?.trim().isNotEmpty == true
          ? raw['stack'] as String
          : 'unknown',
      createdAt: _date(raw['createdAt']) ?? DateTime.now(),
      lastOpenedAt: _date(raw['lastOpenedAt']) ?? DateTime.now(),
      fileCount: (raw['fileCount'] as num?)?.toInt() ?? 0,
      totalBytes: (raw['totalBytes'] as num?)?.toInt() ?? 0,
      keyFiles: (raw['keyFiles'] as List?)
              ?.whereType<String>()
              .where((value) => value.trim().isNotEmpty)
              .toList(growable: false) ??
          const [],
      gitRemote: (raw['gitRemote'] as String?)?.trim().isEmpty == true
          ? null
          : raw['gitRemote'] as String?,
      lastAuditAt: _date(raw['lastAuditAt']),
      lastAuditScore: (raw['lastAuditScore'] as num?)?.toInt(),
    );
  }

  static DateTime? _date(Object? value) {
    if (value is String && value.trim().isNotEmpty) {
      return DateTime.tryParse(value);
    }
    return null;
  }
}
