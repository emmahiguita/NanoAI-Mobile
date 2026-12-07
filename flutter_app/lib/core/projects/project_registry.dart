import 'package:path/path.dart' as p;

import 'project_indexer.dart';
import 'project_path_policy.dart';
import 'project_record.dart';
import 'project_store.dart';
import 'repo_audit_report.dart';
import 'repo_auditor.dart';

/// Registro persistente de proyectos conectados a Nano Desktop.
///
/// **QUÉ HACE:** Mantiene la lista de raíces autorizadas, el proyecto activo y
/// su índice; es la única frontera que decide qué rutas puede tocar el agente.
/// **CÓMO FUNCIONA:** Persiste JSON en `SharedPreferences`, indexa con
/// [ProjectIndexer] y audita con [RepoAuditor]. No guarda contenido de código.
/// **POR QUÉ:** Convierte “un chat” en un workspace real sin romper el modelo
/// de seguridad de rutas confinadas.
class ProjectRegistry {
  ProjectRegistry._();

  static final ProjectRegistry instance = ProjectRegistry._();

  final ProjectIndexer _indexer = const ProjectIndexer();
  final RepoAuditor _auditor = const RepoAuditor();
  final ProjectStore _store = ProjectStore();

  final List<NanoProject> _projects = [];
  String? _activeId;
  bool _initialized = false;
  Future<void>? _initializing;

  /// Carga la persistencia una sola vez; es idempotente.
  Future<void> init() {
    if (_initialized) return Future.value();
    return _initializing ??= _load().whenComplete(() => _initializing = null);
  }

  Future<void> _load() async {
    final snapshot = await _store.load();
    _projects
      ..clear()
      ..addAll(snapshot.projects);
    _activeId = snapshot.activeId;
    if (_activeId != null && !_projects.any((item) => item.id == _activeId)) {
      _activeId = null;
    }
    _initialized = true;
  }

  /// Proyectos registrados (solo lectura).
  List<NanoProject> get projects => List.unmodifiable(_projects);

  /// Proyecto activo, si existe.
  NanoProject? get active {
    final id = _activeId;
    if (id == null) return null;
    for (final project in _projects) {
      if (project.id == id) return project;
    }
    return null;
  }

  /// Bloque breve para el prompt de turno; vacío si no hay proyecto.
  String get promptBlock {
    final project = active;
    if (project == null) return '';
    final keys = project.keyFiles.take(6).join(', ');
    return 'Proyecto activo: "${project.name}" (${project.stack}) en ${project.rootPath}. '
        '${project.fileCount} archivos indexados. '
        '${keys.isEmpty ? '' : 'Archivos clave: $keys. '}'
        'Usa rutas relativas a la raíz y no salgas del proyecto.';
  }

  /// Conecta (o reabre) un proyecto existente y lo marca como activo.
  Future<NanoProject> open(String rawPath, {String? name}) async {
    await init();
    final root = await _store.canonicalRoot(rawPath);
    final index = await _indexer.index(root);
    final now = DateTime.now();
    final existingIndex = _projects.indexWhere((item) => item.rootPath == root);
    final existing = existingIndex >= 0 ? _projects[existingIndex] : null;
    final project = NanoProject(
      id: existing?.id ?? ProjectStore.idFor(root),
      name: (name ?? existing?.name ?? p.basename(root)).trim(),
      rootPath: root,
      stack: index.stack,
      createdAt: existing?.createdAt ?? now,
      lastOpenedAt: now,
      fileCount: index.fileCount,
      totalBytes: index.totalBytes,
      keyFiles: index.keyFiles,
      gitRemote: existing?.gitRemote ?? _store.readGitRemote(root),
      lastAuditAt: existing?.lastAuditAt,
      lastAuditScore: existing?.lastAuditScore,
    );
    if (existingIndex >= 0) {
      _projects[existingIndex] = project;
    } else {
      _projects.add(project);
    }
    _activeId = project.id;
    await _save();
    return project;
  }

  /// Reindexa el proyecto activo (o el indicado) y actualiza su resumen.
  Future<NanoProject> refresh([String? projectId]) async {
    await init();
    final project = _find(projectId) ?? active;
    if (project == null) {
      throw const ProjectPathException('No hay proyecto conectado.');
    }
    final index = await _indexer.index(project.rootPath);
    final updated = project.copyWith(
      stack: index.stack,
      fileCount: index.fileCount,
      totalBytes: index.totalBytes,
      keyFiles: index.keyFiles,
      lastOpenedAt: DateTime.now(),
      gitRemote: _store.readGitRemote(project.rootPath),
    );
    _replace(updated);
    await _save();
    return updated;
  }

  /// Ejecuta la auditoría determinista y persiste el score.
  Future<RepoAuditReport> audit([String? projectId]) async {
    await init();
    final project = _find(projectId) ?? active;
    if (project == null) {
      throw const ProjectPathException('Conecta un proyecto antes de auditarlo.');
    }
    final index = await _indexer.index(project.rootPath);
    final report = await _auditor.audit(project, index);
    _replace(project.copyWith(
      stack: index.stack,
      fileCount: index.fileCount,
      totalBytes: index.totalBytes,
      keyFiles: index.keyFiles,
      lastAuditAt: report.generatedAt,
      lastAuditScore: report.score,
    ));
    await _save();
    return report;
  }

  /// Cambia el proyecto activo por id.
  Future<void> setActive(String projectId) async {
    await init();
    if (!_projects.any((item) => item.id == projectId)) {
      throw const ProjectPathException('Proyecto no encontrado.');
    }
    _activeId = projectId;
    await _save();
  }

  /// Elimina un proyecto del registro (no borra archivos).
  Future<void> remove(String projectId) async {
    await init();
    _projects.removeWhere((item) => item.id == projectId);
    if (_activeId == projectId) _activeId = null;
    await _save();
  }

  /// Quita el proyecto activo sin borrar el registro.
  Future<void> clearActive() async {
    await init();
    _activeId = null;
    await _save();
  }

  /// Resuelve una ruta relativa/absoluta dentro del proyecto activo.
  String resolvePath(String requested, {String? projectId}) {
    final project = _find(projectId) ?? active;
    if (project == null) {
      throw const ProjectPathException(
        'Conecta un proyecto antes de leer o escribir archivos.',
      );
    }
    return ProjectPathPolicy.resolveInside(project.rootPath, requested);
  }

  NanoProject? _find(String? id) {
    if (id == null) return null;
    for (final project in _projects) {
      if (project.id == id) return project;
    }
    return null;
  }

  void _replace(NanoProject project) {
    final index = _projects.indexWhere((item) => item.id == project.id);
    if (index >= 0) _projects[index] = project;
  }
  Future<void> _save() => _store.save(_projects, _activeId);
}
