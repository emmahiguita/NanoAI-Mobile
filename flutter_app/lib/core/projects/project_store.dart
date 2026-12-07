import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'project_path_policy.dart';
import 'project_record.dart';

/// Persistencia local de proyectos en `SharedPreferences`.
///
/// **QUÉ HACE:** Carga/guarda la lista y el id activo, y lee el remoto Git sin
/// lanzar procesos.
/// **CÓMO FUNCIONA:** JSON acotado; nunca persiste contenido de archivos ni
/// credenciales embebidas en la URL del remoto.
/// **POR QUÉ:** Separa E/S de la lógica de dominio y mantiene cada archivo <200.
class ProjectStore {
  static const _projectsKey = 'nano.projects.v1';
  static const _activeKey = 'nano.projects.active';

  Future<({List<NanoProject> projects, String? activeId})> load() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      projects: _decode(prefs.getString(_projectsKey)),
      activeId: prefs.getString(_activeKey),
    );
  }

  Future<void> save(List<NanoProject> projects, String? activeId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _projectsKey,
      jsonEncode(projects.map((item) => item.toJson()).toList()),
    );
    if (activeId == null) {
      await prefs.remove(_activeKey);
    } else {
      await prefs.setString(_activeKey, activeId);
    }
  }

  /// Lee `origin` del `.git/config` sin exponer credenciales.
  String? readGitRemote(String root) {
    try {
      final config = File(p.join(root, '.git', 'config'));
      if (!config.existsSync()) return null;
      final match = RegExp(
        r'\[remote "origin"\][\s\S]*?url\s*=\s*(.+)',
      ).firstMatch(config.readAsStringSync());
      final url = match?.group(1)?.trim();
      if (url == null || url.isEmpty) return null;
      return url.replaceAll(RegExp(r'://[^/@]+@'), '://');
    } catch (_) {
      return null;
    }
  }

  /// Convierte una ruta en raíz canónica existente.
  Future<String> canonicalRoot(String rawPath) async {
    final normalized = ProjectPathPolicy.normalizeRoot(rawPath);
    final type = await FileSystemEntity.type(normalized);
    if (type != FileSystemEntityType.directory) {
      throw ProjectPathException('La carpeta no existe.', path: rawPath);
    }
    return Directory(normalized).resolveSymbolicLinks();
  }

  /// Id estable de 12 caracteres derivado de la raíz.
  static String idFor(String root) {
    final digest = sha1.convert(utf8.encode(root.toLowerCase()));
    return digest.toString().substring(0, 12);
  }

  List<NanoProject> _decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((item) => NanoProject.fromJson(Map<String, dynamic>.from(item)))
          .where((project) => project.rootPath.isNotEmpty)
          .toList(growable: true);
    } catch (_) {
      return const [];
    }
  }
}
