import 'dart:async';
import 'dart:io';
import 'shell_executor.dart';
import 'rootfs_manager.dart';
import 'proot_manager.dart';
import 'kali_manager.dart';
import 'docker_manager.dart';
import 'alpine_manager.dart';
import 'ubuntu_manager.dart';
import 'rootfs_env.dart';
import '../linux/distributions/alpine_distribution.dart';
import '../linux/distributions/ubuntu_distribution.dart';
import 'package:flutter/foundation.dart';
import '../../features/terminal/i_bin_executor.dart';

part 'terminal_dependency_factories.dart';

/// Comparte el entorno Linux entre pestañas. Cada PtyManager es dueño de su PTY.
class TerminalDependencies {
  static final TerminalDependencies instance = TerminalDependencies();

  TerminalDependencies({
    RootfsManager? rootfs,
    IBinExecutor? shell,
    ProotManager? proot,
    KaliManager? kali,
    DockerManager? docker,
    UbuntuDistribution? ubuntu,
    AlpineDistribution? alpine,
    ShellFactory? shellFactory,
    ProotFactory? prootFactory,
    KaliFactory? kaliFactory,
    DockerFactory? dockerFactory,
    UbuntuFactory? ubuntuFactory,
    AlpineFactory? alpineFactory,
  }) : _rootfs = rootfs,
       _shell = shell,
       _proot = proot,
       _kali = kali,
       _docker = docker,
       _ubuntu = ubuntu,
       _alpine = alpine,
       _shellFactory = shellFactory ?? _defaultShellFactory,
       _prootFactory = prootFactory ?? _defaultProotFactory,
       _kaliFactory = kaliFactory ?? _defaultKaliFactory,
       _dockerFactory = dockerFactory ?? _defaultDockerFactory,
       _ubuntuFactory = ubuntuFactory ?? _defaultUbuntuFactory,
       _alpineFactory = alpineFactory ?? _defaultAlpineFactory;

  /// Permite inyectar un entorno aislado del singleton de producción.
  @visibleForTesting
  TerminalDependencies.forTest()
    : _rootfs = null,
      _shell = null,
      _proot = null,
      _kali = null,
      _docker = null,
      _ubuntu = null,
      _alpine = null,
      _shellFactory = _defaultShellFactory,
      _prootFactory = _defaultProotFactory,
      _kaliFactory = _defaultKaliFactory,
      _dockerFactory = _defaultDockerFactory,
      _ubuntuFactory = _defaultUbuntuFactory,
      _alpineFactory = _defaultAlpineFactory;

  RootfsManager? _rootfs;
  IBinExecutor? _shell;
  ProotManager? _proot;
  KaliManager? _kali;
  DockerManager? _docker;
  UbuntuDistribution? _ubuntu;
  AlpineDistribution? _alpine;
  final ShellFactory _shellFactory;
  final ProotFactory _prootFactory;
  final KaliFactory _kaliFactory;
  final DockerFactory _dockerFactory;
  final UbuntuFactory _ubuntuFactory;
  final AlpineFactory _alpineFactory;

  RootfsManager? get rootfs => _rootfs;
  IBinExecutor? get shell => _shell;
  ProotManager? get proot => _proot;
  KaliManager? get kali => _kali;
  DockerManager? get docker => _docker;
  UbuntuDistribution? get ubuntu => _ubuntu;
  AlpineDistribution? get alpine => _alpine;

  bool get hasRootfs => _rootfs?.isInstalled == true;
  bool get hasShell => _shell?.initialized == true;
  String? get usrDir => _rootfs?.usrDir;
  String? get baseDir => _shell?.baseDir;

  /// Initialize rootfs manager (shared singleton, idempotent).
  Future<void> initRootfs() async {
    _rootfs ??= RootfsManager.instance;
    await _rootfs!.checkInstalled();
  }

  /// Initialize shell executor (requires rootfs).
  Future<void> initShell() async {
    if (_rootfs == null) await initRootfs();
    _shell ??= _shellFactory(_rootfs!);
    await _shell!.init();
  }

  /// Initialize proot (requires shell).
  Future<void> initProot() async {
    if (_shell == null) await initShell();
    _proot ??= _prootFactory(_shell!);
    await _proot!.init();
  }

  /// Initialize kali (requires proot + shell).
  Future<void> initKali() async {
    if (_proot == null) await initProot();
    _kali ??= _kaliFactory(proot: _proot!, shell: _shell!);
  }

  /// Initialize docker (requires proot + shell).
  Future<void> initDocker() async {
    if (_proot == null) await initProot();
    _docker ??= _dockerFactory(proot: _proot!, shell: _shell!);
  }

  /// Initialize ubuntu distro (requires proot + shell).
  Future<void> initUbuntu() async {
    if (_proot == null) await initProot();
    _ubuntu ??= _ubuntuFactory(proot: _proot!, shell: _shell!);
  }

  /// Initialize alpine distro (requires proot + shell).
  Future<void> initAlpine() async {
    if (_proot == null) await initProot();
    _alpine ??= _alpineFactory(proot: _proot!, shell: _shell!);
  }

  Completer<void>? _initCompleter;

  /// Las pestañas esperan el mismo inicio. Un fallo se entrega una sola vez
  /// por consumidor y permite reintentar al abrir otra sesión.
  Future<void> initAll({void Function(String msg)? onProgress}) {
    if (_initCompleter case final existing?) return existing.future;
    final completer = _initCompleter = Completer<void>();
    completer.complete(_initialize(onProgress));
    return completer.future;
  }

  /// Inicia primero los servicios que necesitan los entornos opcionales.
  Future<void> _initialize(void Function(String msg)? onProgress) async {
    try {
      for (final (name, init) in [
        ('rootfs', initRootfs),
        ('shell', initShell),
        ('proot', initProot),
        ('kali', initKali),
        ('docker', initDocker),
        ('ubuntu', initUbuntu),
        ('alpine', initAlpine),
      ]) {
        onProgress?.call('$name...');
        await init();
      }
    } catch (_) {
      _initCompleter = null;
      rethrow;
    }
  }

  /// Delega el entorno compartido a [RootfsEnv] para PTY, paquetes y Docker.
  Map<String, String> rootfsEnv({
    String? ldPreload,
    Map<String, String>? extra,
  }) {
    final usr = _rootfs?.usrDir ?? '';
    final base =
        _shell?.baseDir ?? _rootfs?.usrDir?.replaceAll('/usr', '') ?? '';
    return RootfsEnv.build(
      usr: usr,
      base: base,
      ldPreload: ldPreload,
      extra: extra,
      appPid: pid,
    );
  }

  void dispose() {
    _docker?.dispose();
    _shell?.killAll();
    _rootfs = null;
    _shell = null;
    _proot = null;
    _kali = null;
    _docker = null;
    _ubuntu = null;
    _alpine = null;
  }
}
