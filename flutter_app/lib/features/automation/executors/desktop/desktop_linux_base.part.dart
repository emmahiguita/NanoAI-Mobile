part of 'desktop_linux_automation_executor.dart';

/// Base compartida del ejecutor Linux de escritorio.
///
/// **QUÉ HACE:** Concentra proceso, confinamiento de rutas y helpers de
/// resultado; los mixins aportan FS, archivo, procesos y Git.
/// **CÓMO FUNCIONA:** Sin rootfs ni FFI Android: `dart:io` + [HostProcess].
/// **POR QUÉ:** Mantiene cada archivo bajo el límite y una sola política de rutas.
abstract class _DesktopLinuxBase implements ILinuxAutomationExecutor {
  _DesktopLinuxBase({
    HostProcess process = const HostProcess(),
    GitService? git,
    String? Function()? rootProvider,
  }) : _process = process,
       _git = git ?? GitService(process: process),
       _rootProvider = rootProvider;

  final HostProcess _process;
  final GitService _git;
  final String? Function()? _rootProvider;
  final Map<String, Process> _tracked = {};

  /// Raíz confinada: proveedor inyectado o proyecto activo.
  String? get rootPath {
    final custom = _rootProvider?.call();
    if (custom != null && custom.trim().isNotEmpty) return custom.trim();
    return ProjectRegistry.instance.active?.rootPath;
  }

  String _requireRoot() {
    final root = rootPath;
    if (root == null || root.isEmpty) {
      throw const ProjectPathException(
        'Conecta un proyecto antes de usar archivos, Git o procesos.',
      );
    }
    return root;
  }

  String _resolve(String path, {required bool write}) {
    final root = _requireRoot();
    final resolved = ProjectPathPolicy.resolveInside(
      root,
      path.trim().isEmpty ? '.' : path,
    );
    if (write && resolved == root) {
      throw const ProjectPathException('No se puede escribir sobre la raíz del proyecto.');
    }
    return resolved;
  }

  String _resolveRepo(String repo) {
    final value = repo.trim();
    return _resolve(value.isEmpty ? '.' : value, write: false);
  }

  LinuxActionResult<T> _ok<T>(
    T? data,
    String stdout,
    Duration elapsed,
    String condition,
  ) {
    return LinuxActionResult<T>(
      data: data,
      exitCode: 0,
      stdout: stdout,
      duration: elapsed,
      verification: LinuxVerificationDetail.satisfied(condition, stdout),
    );
  }

  LinuxActionResult<T> _fail<T>(
    String message,
    Duration elapsed,
    String condition,
  ) {
    return LinuxActionResult<T>(
      exitCode: 1,
      stderr: message,
      duration: elapsed,
      verification: LinuxVerificationDetail.failed(condition, message),
    );
  }

  @override
  bool get isAvailable =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  @override
  Future<void> init() async {}

  /// Expone la raíz normalizada para diagnósticos.
  String describeRoot() => p.normalize(_requireRoot());
}
