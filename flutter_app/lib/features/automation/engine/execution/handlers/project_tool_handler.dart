import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../../../core/host/git_service.dart';
import '../../../../../core/projects/project_registry.dart';
import '../../../../../core/projects/project_path_policy.dart';
import '../tool_call.dart';

/// Ejecuta las tools de proyecto y Git (`nano.project.*`, `nano.git.*`).
///
/// **QUÉ HACE:** Conecta carpetas, lista proyectos, audita el repo y ejecuta
/// operaciones Git locales con rutas confinadas.
/// **CÓMO FUNCIONA:** Delega en [ProjectRegistry] y [GitService]; las escrituras
/// ya llegan aquí aprobadas por `PolicyEngine` cuando corresponde.
/// **POR QUÉ:** Da al escritorio el flujo “proyecto → auditoría → cambio” que
/// antes solo existía en la imaginación del prompt.
class ProjectToolHandler {
  const ProjectToolHandler();

  Future<String> execute(ToolCall call) async {
    final args = call.args ?? const <String, dynamic>{};
    try {
      return switch (call.tool) {
        'nano.project.open' => _open(call, args),
        'nano.project.list' => _list(),
        'nano.project.current' => _current(),
        'nano.project.audit' || 'nano.repo.audit' => _audit(args),
        'nano.git.status' => _gitStatus(args),
        'nano.git.diff' => _gitDiff(args),
        'nano.git.log' => _gitLog(args),
        'nano.git.branch' => _gitBranch(args),
        'nano.git.commit' => _gitCommit(call, args),
        'nano.git.clone' => _gitClone(args),
        _ => Future.value('[tool] Tool de proyecto desconocida: ${call.tool}'),
      };
    } on ProjectPathException catch (error) {
      return '[projectFail] ${error.message}';
    } on Object catch (error) {
      return '[projectFail] $error';
    }
  }

  Future<String> _open(ToolCall call, Map<String, dynamic> args) async {
    final raw = _text(args, ['path', 'root', 'dir']) ?? call.textArg ?? call.selectorArg;
    if (raw == null || raw.trim().isEmpty) {
      return '[project] nano.project.open requiere "path".';
    }
    final project = await ProjectRegistry.instance.open(
      raw,
      name: _text(args, ['name']),
    );
    return 'SUCCESS: proyecto "${project.name}" conectado.\n'
        '- id: ${project.id}\n'
        '- raíz: ${project.rootPath}\n'
        '- stack: ${project.stack}\n'
        '- archivos: ${project.fileCount} (${(project.totalBytes / 1024).toStringAsFixed(1)} KB)\n'
        '- clave: ${project.keyFiles.take(8).join(', ')}';
  }

  Future<String> _list() async {
    await ProjectRegistry.instance.init();
    final projects = ProjectRegistry.instance.projects;
    if (projects.isEmpty) {
      return 'No hay proyectos conectados. Usa nano.project.open con una ruta.';
    }
    final active = ProjectRegistry.instance.active?.id;
    return projects
        .map((project) =>
            '${project.id == active ? '* ' : '- '}${project.name} · ${project.rootPath} · ${project.stack} · ${project.fileCount} archivos')
        .join('\n');
  }

  Future<String> _current() async {
    await ProjectRegistry.instance.init();
    final project = ProjectRegistry.instance.active;
    if (project == null) return 'Sin proyecto activo.';
    return 'Proyecto activo: ${project.name}\n'
        '- id: ${project.id}\n'
        '- raíz: ${project.rootPath}\n'
        '- stack: ${project.stack}\n'
        '- archivos: ${project.fileCount}\n'
        '- Git: ${project.gitRemote ?? 'sin remoto'}';
  }

  Future<String> _audit(Map<String, dynamic> args) async {
    final report = await ProjectRegistry.instance.audit(_text(args, ['projectId', 'id']));
    return report.toMarkdown();
  }

  Future<String> _gitStatus(Map<String, dynamic> args) async {
    final result = await const GitService().status(_repoRoot(args));
    return result.ok ? 'SUCCESS: git status\n${result.output}' : '[gitFail] ${result.output}';
  }

  Future<String> _gitDiff(Map<String, dynamic> args) async {
    final staged = args['staged'] == true;
    final result = await const GitService().diff(_repoRoot(args), staged: staged);
    return result.ok ? 'SUCCESS: git diff\n${result.output}' : '[gitFail] ${result.output}';
  }

  Future<String> _gitLog(Map<String, dynamic> args) async {
    final limit = (args['limit'] as num?)?.toInt() ?? 10;
    final result = await const GitService().log(_repoRoot(args), limit: limit.clamp(1, 50));
    return result.ok ? 'SUCCESS: git log\n${result.output}' : '[gitFail] ${result.output}';
  }

  Future<String> _gitBranch(Map<String, dynamic> args) async {
    final result = await const GitService().branch(_repoRoot(args));
    return result.ok ? 'SUCCESS: git branch\n${result.output}' : '[gitFail] ${result.output}';
  }

  Future<String> _gitCommit(ToolCall call, Map<String, dynamic> args) async {
    final message = _text(args, ['message', 'text']) ?? call.text;
    if (message == null || message.trim().isEmpty) {
      return '[git] nano.git.commit requiere "message".';
    }
    final result = await const GitService().commit(_repoRoot(args), message);
    return result.ok ? 'SUCCESS: commit creado\n${result.output}' : '[gitFail] ${result.output}';
  }

  Future<String> _gitClone(Map<String, dynamic> args) async {
    final project = ProjectRegistry.instance.active;
    if (project == null) {
      return '[git] Conecta un proyecto antes de clonar (el destino se confina a su raíz).';
    }
    final url = _text(args, ['url', 'repo']);
    if (url == null) return '[git] nano.git.clone requiere "url".';
    final rawTarget = _text(args, ['target', 'destination', 'path']);
    final target = rawTarget == null
        ? p.join(project.rootPath, _repoName(url))
        : ProjectRegistry.instance.resolvePath(rawTarget);
    if (FileSystemEntity.typeSync(target) != FileSystemEntityType.notFound) {
      return '[git] El destino ya existe: $target';
    }
    final result = await const GitService().clone(url, target);
    if (!result.ok) return '[gitFail] ${result.output}';
    return '${result.output}\nAbre el repo con nano.project.open y ruta "$target".';
  }

  String _repoName(String url) {
    final clean = url.replaceAll(RegExp(r'\.git$'), '');
    final name = clean.split(RegExp(r'[/:]')).where((part) => part.isNotEmpty).last;
    return name.isEmpty ? 'repo' : name;
  }

  String _repoRoot(Map<String, dynamic> args) {
    final project = ProjectRegistry.instance.active;
    if (project == null) {
      throw const ProjectPathException('Conecta un proyecto antes de usar Git.');
    }
    final raw = _text(args, ['repoPath', 'path', 'repo']);
    if (raw == null || raw == '.' || raw == './') return project.rootPath;
    return ProjectRegistry.instance.resolvePath(raw);
  }

  String? _text(Map<String, dynamic> args, List<String> keys) {
    for (final key in keys) {
      final value = args[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }
}
