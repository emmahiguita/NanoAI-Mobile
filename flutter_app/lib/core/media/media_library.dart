// media_library.dart — Índice persistente de medios producidos por Nano.
//
// QUÉ HACE: Registra videos, audios, voces e imágenes generadas con su ruta,
// el prompt que las originó, el proveedor y la fecha.
// CÓMO FUNCIONA: JSON acotado en el directorio de soporte de la app; escritura
// atómica (temporal + rename) y caché en memoria.
// POR QUÉ EXISTE: Permite órdenes de seguimiento ("hazlo vertical", "manda el
// último audio") sin obligar al usuario a repetir rutas absolutas.

import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Tipo de medio indexado.
enum MediaAssetKind { video, audio, voice, image }

/// Entrada inmutable del índice de medios.
class MediaAsset {
  const MediaAsset({
    required this.id,
    required this.kind,
    required this.path,
    required this.provider,
    required this.createdAt,
    this.prompt,
  });

  final String id;
  final MediaAssetKind kind;
  final String path;
  final String provider;
  final DateTime createdAt;
  final String? prompt;

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.name,
    'path': path,
    'provider': provider,
    'createdAt': createdAt.toIso8601String(),
    'prompt': prompt,
  };

  /// Entrada tolerante: descarta JSON inválido en vez de romper el índice.
  static MediaAsset? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final path = '${raw['path'] ?? ''}'.trim();
    final id = '${raw['id'] ?? ''}'.trim();
    final createdAt = DateTime.tryParse('${raw['createdAt'] ?? ''}');
    final kind = MediaAssetKind.values
        .where((value) => value.name == raw['kind'])
        .toList();
    if (path.isEmpty || id.isEmpty || createdAt == null || kind.isEmpty) {
      return null;
    }
    return MediaAsset(
      id: id,
      kind: kind.first,
      path: path,
      provider: '${raw['provider'] ?? 'local'}',
      createdAt: createdAt,
      prompt: (raw['prompt'] as String?)?.trim(),
    );
  }
}

/// Índice único del proceso; sobrevive reinicios y no borra archivos.
class MediaLibrary {
  MediaLibrary._();
  static final MediaLibrary instance = MediaLibrary._();

  static const int _maxEntries = 240;
  static const String _fileName = 'nano_media_library.json';

  List<MediaAsset>? _cache;
  String? _filePath;

  /// Ruta del JSON en el directorio de soporte de la aplicación.
  Future<String> _path() async {
    final cached = _filePath;
    if (cached != null) return cached;
    final dir = await getApplicationSupportDirectory();
    return _filePath = '${dir.path}${Platform.pathSeparator}$_fileName';
  }

  /// Carga perezosa y tolerante a archivos corruptos o ausentes.
  Future<List<MediaAsset>> _load() async {
    final cached = _cache;
    if (cached != null) return cached;
    final assets = <MediaAsset>[];
    try {
      final file = File(await _path());
      if (await file.exists()) {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is List) {
          for (final item in decoded) {
            final asset = MediaAsset.fromJson(item);
            if (asset != null) assets.add(asset);
          }
        }
      }
    } on Object {
      // Índice ilegible: se reconstruye vacío en la próxima escritura.
    }
    assets.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return _cache = assets;
  }

  /// Registra una salida nueva; recorta el historial a [_maxEntries].
  Future<MediaAsset> record({
    required MediaAssetKind kind,
    required String path,
    String provider = 'local',
    String? prompt,
  }) async {
    final assets = await _load();
    final now = DateTime.now();
    final asset = MediaAsset(
      id: '${now.microsecondsSinceEpoch}-${assets.length}',
      kind: kind,
      path: path,
      provider: provider,
      createdAt: now,
      prompt: prompt?.trim(),
    );
    assets.insert(0, asset);
    if (assets.length > _maxEntries) {
      assets.removeRange(_maxEntries, assets.length);
    }
    await _persist(assets);
    return asset;
  }

  /// Último medio del tipo pedido que aún existe en disco.
  Future<MediaAsset?> latest(MediaAssetKind kind) async {
    for (final asset in await _load()) {
      if (asset.kind != kind) continue;
      if (await File(asset.path).exists()) return asset;
    }
    return null;
  }

  /// Historial reciente para sugerencias del chat.
  Future<List<MediaAsset>> recent({int limit = 20, MediaAssetKind? kind}) async {
    final assets = await _load();
    return assets
        .where((asset) => kind == null || asset.kind == kind)
        .take(limit)
        .toList(growable: false);
  }

  /// Escritura atómica: un JSON truncado nunca reemplaza al índice anterior.
  Future<void> _persist(List<MediaAsset> assets) async {
    try {
      final file = File(await _path());
      final temp = File('${file.path}.tmp');
      await temp.writeAsString(
        jsonEncode(assets.map((asset) => asset.toJson()).toList()),
        flush: true,
      );
      await temp.rename(file.path);
    } on Object {
      // El historial es una comodidad: un fallo de disco no rompe la edición.
    }
  }
}
