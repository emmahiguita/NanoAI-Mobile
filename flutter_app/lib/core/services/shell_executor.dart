import 'dart:async';
import 'rootfs_manager.dart';
import 'shell_bash_runner.dart';
import 'shell_bootstrapper.dart';
import 'shell_env_builder.dart';
import 'shell_process_runner.dart';
import 'shell_worker_runner.dart';
import '../../features/terminal/terminal_types.dart';
import '../../features/terminal/i_bin_executor.dart';

/// Fachada [IBinExecutor] para ejecución no-interactiva de comandos (batch/scripts).
///
/// Coordina arranque ([ShellBootstrapper]), entorno ([ShellEnvBuilder]),
/// streaming de procesos ([ShellProcessRunner]), bash ([ShellBashRunner]) y
/// workers aislados `:nanoshell` ([ShellWorkerRunner]).
class ShellExecutor implements IBinExecutor {
  late final RootfsManager _rootfs;
  late final ShellBootstrapper _bootstrapper;
  late final ShellEnvBuilder _envBuilder;
  late final ShellWorkerRunner _workerRunner;
  late final ShellProcessRunner _processRunner;
  late final ShellBashRunner _bashRunner;

  String? _baseDir;
  String? _assetBinDir;
  bool _initialized = false;

  @override
  bool get initialized => _initialized;

  @override
  String? get binDir =>
      _rootfs.isInstalled ? '${_rootfs.usrDir}/bin' : _assetBinDir;

  @override
  String? get usrDir => _rootfs.usrDir;

  @override
  String? get baseDir => _baseDir;

  /// Verifica si el binario `toybox` está disponible para ejecución en worker.
  bool get busyboxRealAvailable => _workerRunner.isToyboxAvailable();

  /// Indica si el rootfs está instalado en el dispositivo.
  bool get rootfsInstalled => _rootfs.isInstalled;

  /// Crea el ejecutor con colaboradores opcionales inyectables (DI).
  ShellExecutor({
    RootfsManager? rootfs,
    ShellBootstrapper? bootstrapper,
    ShellEnvBuilder? envBuilder,
    ShellWorkerRunner? workerRunner,
    ShellProcessRunner? processRunner,
    ShellBashRunner? bashRunner,
  }) {
    _rootfs = rootfs ?? RootfsManager();
    _bootstrapper = bootstrapper ?? ShellBootstrapper(_rootfs);
    _envBuilder = envBuilder ?? ShellEnvBuilder(_rootfs);
    _workerRunner = workerRunner ??
        ShellWorkerRunner(
          envBuilder: _envBuilder,
          getBaseDir: () => _baseDir,
          getAssetBinDir: () => _assetBinDir,
        );
    _processRunner = processRunner ??
        ShellProcessRunner(pkillRunner: (args) => toybox(args));
    _bashRunner = bashRunner ??
        ShellBashRunner(
          ensureInitialized: () => _initialized ? Future.value() : init(),
          getBaseDir: () => _baseDir,
          stream: stream,
        );
  }

  /// Inicializa rutas, limpia temporales, carga Nanoshell y verifica rootfs.
  @override
  Future<void> init() async {
    if (_initialized) return;
    final state = await _bootstrapper.bootstrap();
    _baseDir = state.baseDir;
    _assetBinDir = state.assetBinDir;
    _initialized = true;
  }

  /// Ejecuta un binario y emite stdout/stderr en tiempo real.
  @override
  Future<int> stream(
    String command,
    List<String> args, {
    String? workDir,
    Map<String, String>? env,
    void Function(String line)? onOut,
    void Function(String line)? onErr,
    Duration timeout = const Duration(seconds: 30),
    String? trackTag,
  }) async {
    if (!_initialized) await init();
    final base = _baseDir ?? ShellEnvBuilder.fallbackBaseDir;
    return _processRunner.stream(
      command: command,
      args: args,
      workDir: workDir ?? base,
      environment: _envBuilder.buildForStream(baseDir: base, extraEnv: env),
      onOut: onOut,
      onErr: onErr,
      timeout: timeout,
      trackTag: trackTag,
    );
  }

  /// Conveniencia: ejecuta [command] y devuelve la salida completa acumulada.
  Future<ShellResult> exec(
    String command,
    List<String> args, {
    String? workDir,
    Map<String, String>? env,
  }) =>
      _bashRunner.exec(command, args, workDir: workDir, env: env);

  /// Ejecuta un comando vía `/system/bin/sh -c` con sanitización y streaming.
  Future<int> bashStream(
    String cmd, {
    Map<String, String>? env,
    void Function(String line)? onOut,
    void Function(String line)? onErr,
    Duration timeout = const Duration(seconds: 120),
  }) =>
      _bashRunner.bashStream(
        cmd,
        env: env,
        onOut: onOut,
        onErr: onErr,
        timeout: timeout,
      );

  /// Ejecuta un comando vía `bash -c` capturando stdout/stderr completos.
  @override
  Future<ShellResult> bash(
    String cmd, {
    Map<String, String>? env,
    Duration timeout = const Duration(seconds: 120),
  }) =>
      _bashRunner.bash(cmd, env: env, timeout: timeout);

  /// Ejecuta un applet de BusyBox real en el worker `:nanoshell`.
  @override
  Future<ShellResult> toybox(
    List<String> args, {
    Map<String, String>? extraEnv,
    Duration? timeout,
  }) =>
      _workerRunner.execBusyBox(args, extraEnv: extraEnv, timeout: timeout);

  /// Ejecuta un binario del rootfs en el worker `:nanoshell`.
  @override
  Future<ShellResult> execRootfs(
    String binaryPath,
    List<String> args, {
    Map<String, String>? env,
    String? ldPreload,
    Duration? timeout,
  }) =>
      _workerRunner.execRootfs(
        binaryPath,
        args,
        env: env,
        ldPreload: ldPreload,
        timeout: timeout,
      );

  /// Ejecuta un binario del rootfs en el worker `:nanoshell` (nullable).
  @override
  Future<ShellResult?> execRootfsWorker(
    String binaryPath,
    List<String> args, {
    Map<String, String>? env,
    String? ldPreload,
    Duration timeout = const Duration(seconds: 120),
  }) =>
      _workerRunner.execRootfsWorker(
        binaryPath,
        args,
        env: env,
        ldPreload: ldPreload,
        timeout: timeout,
      );

  /// Mata un proceso lanzado con [stream] bajo [trackTag].
  @override
  bool killTracked(String tag) => _processRunner.killTracked(tag);

  /// Termina un proceso rastreado por [tag] con SIGTERM.
  @override
  bool killTag(String tag) => _processRunner.killTag(tag);

  /// Mata todos los procesos activos. Llamar en `dispose()`.
  @override
  void killAll() => _processRunner.killAll();
}
