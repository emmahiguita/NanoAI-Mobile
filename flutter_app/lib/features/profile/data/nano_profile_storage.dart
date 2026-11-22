import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../account/domain/account_profile.dart';
import '../../account/domain/auth_user.dart';
import '../models/nano_profile_data.dart';

/// Persistencia asíncrona del perfil visual y limpieza segura de archivos en disco.
///
/// - QUÉ HACE: Lee y guarda [NanoProfileData] sin I/O síncrono bloqueante, valida
///   rutas de imágenes de forma asíncrona y elimina archivos reemplazados.
/// - CÓMO SE CONECTA: `NanoProfilePage` lo invoca al cargar y al confirmar cambios
///   junto con `sessionGateProvider` para mantener sincronizado `AccountProfile`.
/// - POR QUÉ: Evita bloqueos del hilo UI (`existsSync`) y fugas de espacio en disco.
class NanoProfileStorage {
  static const _keyPrefix = 'nano.profile.v1';

  String _storageKey(String uid) =>
      uid.trim().isEmpty ? _keyPrefix : '${_keyPrefix}_${uid.trim()}';

  /// Carga datos locales del [uid] y completa vacíos con [account] y [user].
  Future<NanoProfileData> load({
    required AccountProfile account,
    required AuthUser user,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey(user.uid)) ?? prefs.getString(_keyPrefix);
    var local = const NanoProfileData();
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          local = NanoProfileData.fromJson(Map<String, dynamic>.from(decoded));
        }
      } catch (_) {}
    }

    final validPhotos = <NanoProfilePhoto>[];
    for (final photo in local.photos) {
      if (await _isValidMediaPath(photo.path)) validPhotos.add(photo);
    }
    final avatar = await _resolveMedia([local.avatarPath, account.photoUrl, user.photoUrl]);
    final cover = await _resolveMedia([local.coverPath, account.coverUrl]);

    return local.copyWith(
      name: _firstNonEmpty([local.name, account.displayName, user.displayName]),
      username: _firstNonEmpty([local.username, account.username]),
      bio: _firstNonEmpty([local.bio, account.bio]),
      location: _firstNonEmpty([
        local.location,
        [account.city, account.country].where((v) => v.trim().isNotEmpty).join(', '),
      ]),
      website: _firstNonEmpty([local.website, account.website]),
      avatarPath: avatar,
      clearAvatar: avatar == null,
      coverPath: cover,
      clearCover: cover == null,
      photos: validPhotos,
    );
  }

  /// Guarda [data] en `SharedPreferences` bajo la clave del usuario [uid].
  Future<void> save(NanoProfileData data, {String uid = ''}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey(uid), jsonEncode(data.toJson()));
  }

  /// Proyecta los cambios visuales de [data] en [base] para actualizar Drawer y Ajustes.
  AccountProfile mergeIntoAccount(AccountProfile base, NanoProfileData data) {
    final locParts = data.location
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    return base.copyWith(
      displayName: data.name.trim(),
      username: data.username.trim(),
      bio: data.bio.trim(),
      city: locParts.length >= 2 ? locParts.first : '',
      country: locParts.isEmpty ? '' : locParts.last,
      website: data.website.trim(),
      photoUrl: data.avatarPath,
      clearPhoto: data.avatarPath == null || data.avatarPath!.isEmpty,
      coverUrl: data.coverPath,
      clearCover: data.coverPath == null || data.coverPath!.isEmpty,
      galleryPhotos: data.photos.map((p) => p.path).toList(),
      updatedAt: DateTime.now(),
    );
  }

  /// Escribe bytes procesados (PNG recortado) en el directorio privado `nano_profile/`.
  Future<String> persistBytes(Uint8List bytes, String fileName) async {
    final dir = await _profileDir();
    final targetPath = '${dir.path}/$fileName';
    await File(targetPath).writeAsBytes(bytes, flush: true);
    return targetPath;
  }

  /// Copia una imagen externa preservando su extensión original (jpg/png/webp/heic).
  Future<String> persistImageFile(String sourcePath, String prefix) async {
    final dir = await _profileDir();
    final ext = _safeExtension(sourcePath);
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final targetPath = '${dir.path}/${prefix}_$stamp.$ext';
    await File(sourcePath).copy(targetPath);
    return targetPath;
  }

  /// Borra [path] solo si vive dentro de `nano_profile/` para nunca tocar archivos externos.
  Future<void> deleteManagedFile(String? path) async {
    if (path == null || path.isEmpty || _isRemoteUrl(path)) return;
    try {
      final dir = await _profileDir();
      final normDir = dir.path.replaceAll('\\', '/');
      final normPath = path.replaceAll('\\', '/');
      if (!normPath.startsWith('$normDir/')) return;
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  Future<Directory> _profileDir() async {
    final baseDir = await getApplicationSupportDirectory();
    final dir = Directory('${baseDir.path}/nano_profile');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<String?> _resolveMedia(List<String?> candidates) async {
    for (final raw in candidates) {
      final trimmed = raw?.trim();
      if (trimmed != null && trimmed.isNotEmpty && await _isValidMediaPath(trimmed)) {
        return trimmed;
      }
    }
    return null;
  }

  Future<bool> _isValidMediaPath(String path) async =>
      _isRemoteUrl(path) || await File(path).exists();

  bool _isRemoteUrl(String path) =>
      path.startsWith('http://') || path.startsWith('https://');

  String _safeExtension(String path) {
    final dot = path.lastIndexOf('.');
    if (dot == -1 || dot == path.length - 1) return 'jpg';
    final ext = path.substring(dot + 1).toLowerCase();
    return const {'jpg', 'jpeg', 'png', 'webp', 'heic'}.contains(ext) ? ext : 'jpg';
  }

  String _firstNonEmpty(List<String> values) =>
      values.firstWhere((v) => v.trim().isNotEmpty, orElse: () => '').trim();
}
